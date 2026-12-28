import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Ui

// Ask nvim — a centered overlay that answers "how do I X in Neovim?" using
// the user's own config as ground truth.
//
// Replaces the pre-Quattro alacritty + gum popup. Running inside the shell
// means no terminal cold start, the theme comes from Color/Style for free,
// and the answer can stream in instead of blocking on a spinner.
//
// Conversation state lives here, not in the backend: turns[] is the visible
// transcript, sessionId ties follow-ups to one `claude --resume` session.
Item {
  id: root

  property var shell: null
  property var manifest: null
  readonly property string pluginId: (manifest && manifest.id) || "rami.nvim-ask"

  readonly property string pluginDir: Quickshell.env("HOME") + "/.config/omarchy/plugins/rami.nvim-ask"
  readonly property string queryBin: pluginDir + "/bin/nvim-ask-query"
  readonly property string historyPath: Quickshell.env("HOME") + "/.local/state/nvim-ask/history"

  property bool opened: false
  property bool streaming: false
  property string sessionId: ""
  property string pending: ""          // question awaiting its first chunk
  property string statusText: ""

  // Question history, newest last. Up/Down in the input walks it.
  property var history: []
  property int historyCursor: -1
  property string historyDraft: ""

  // ------------------------------------------------------------------ theme
  property string fontFamily: Style.font.family
  property color background: Color.menu.background
  property color foreground: Color.menu.text
  property color accent: Color.accent
  property color muted: Util.alpha(Color.menu.text, 0.55)
  property color borderColor: Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", borderColor, Math.max(1, Style.space(2)))
  property color scrim: Color.menu.scrim

  readonly property int pad: Style.spacing.panelPadding
  readonly property int gap: Style.spacing.rowGap

  ListModel { id: turns }   // { kind: "q" | "a", body: string }

  // ------------------------------------------------------------- lifecycle
  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }
    if (payload.fontFamily) root.fontFamily = payload.fontFamily

    root.opened = true
    root.statusText = ""
    Qt.callLater(function () { input.forceActiveFocus() })
  }

  function close() { root.opened = false }

  function dismiss() {
    root.stop()
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide(root.pluginId)
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  // A fresh conversation: new claude session, empty transcript.
  function reset() {
    root.stop()
    turns.clear()
    root.sessionId = ""
    root.pending = ""
    root.statusText = ""
    input.text = ""
    root.historyCursor = -1
  }

  function stop() {
    if (askProc.running) askProc.running = false
    root.streaming = false
  }

  function uuid4() {
    return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, function (c) {
      var r = Math.random() * 16 | 0
      return (c === "x" ? r : ((r & 0x3) | 0x8)).toString(16)
    })
  }

  // --------------------------------------------------------------- asking
  function submit() {
    var question = String(input.text || "").trim()
    if (!question || root.streaming) return

    var isFollowUp = root.sessionId !== ""
    if (!isFollowUp) root.sessionId = root.uuid4()

    turns.append({ kind: "q", body: question })
    turns.append({ kind: "a", body: "" })

    root.pending = question
    root.streaming = true
    root.statusText = "thinking…"
    input.text = ""
    root.historyCursor = -1
    root.rememberQuestion(question)

    askProc.command = [root.queryBin, isFollowUp ? "resume" : "new", root.sessionId, question]
    askProc.running = true
    Qt.callLater(root.scrollToBottom)
  }

  function appendToAnswer(chunk) {
    if (turns.count === 0) return
    var i = turns.count - 1
    turns.setProperty(i, "body", turns.get(i).body + chunk)
    root.statusText = "answering…"
    Qt.callLater(root.scrollToBottom)
  }

  function handleLine(line) {
    var msg
    try { msg = JSON.parse(String(line)) } catch (e) { return }

    if (msg.t === "chunk") {
      root.appendToAnswer(String(msg.v || ""))
    } else if (msg.t === "done") {
      // Non-streaming fallback: if no chunk ever landed, use the full result.
      if (turns.count > 0 && !turns.get(turns.count - 1).body)
        turns.setProperty(turns.count - 1, "body", String(msg.v || ""))
      root.streaming = false
      root.statusText = ""
      Qt.callLater(root.scrollToBottom)
    } else if (msg.t === "error") {
      if (turns.count > 0 && turns.get(turns.count - 1).kind === "a")
        turns.setProperty(turns.count - 1, "body", "**Failed.** " + String(msg.v || ""))
      root.streaming = false
      root.statusText = ""
    }
  }

  function lastAnswer() {
    for (var i = turns.count - 1; i >= 0; i--)
      if (turns.get(i).kind === "a" && turns.get(i).body) return turns.get(i).body
    return ""
  }

  function copyAnswer() {
    var text = root.lastAnswer()
    if (!text) return
    Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(text) + " | wl-copy"])
    root.statusText = "copied"
    copiedTimer.restart()
  }

  // -------------------------------------------------------------- history
  function rememberQuestion(question) {
    var next = root.history.filter(function (h) { return h !== question })
    next.push(question)
    if (next.length > 100) next = next.slice(next.length - 100)
    root.history = next

    Quickshell.execDetached(["bash", "-c",
      "mkdir -p " + Util.shellQuote(root.historyPath.substring(0, root.historyPath.lastIndexOf("/"))) +
      " && printf '%s\\n' " + Util.shellQuote(question) + " >> " + Util.shellQuote(root.historyPath)])
  }

  function recallOlder() {
    if (root.history.length === 0) return
    if (root.historyCursor === -1) {
      root.historyDraft = input.text
      root.historyCursor = root.history.length - 1
    } else if (root.historyCursor > 0) {
      root.historyCursor--
    } else return
    input.text = root.history[root.historyCursor]
    input.cursorPosition = input.text.length
  }

  function recallNewer() {
    if (root.historyCursor === -1) return
    if (root.historyCursor < root.history.length - 1) {
      root.historyCursor++
      input.text = root.history[root.historyCursor]
    } else {
      root.historyCursor = -1
      input.text = root.historyDraft
    }
    input.cursorPosition = input.text.length
  }

  Timer {
    id: copiedTimer
    interval: 1200
    onTriggered: if (!root.streaming) root.statusText = ""
  }

  // Seed history from disk once, so Up works on a cold shell.
  FileView {
    path: root.historyPath
    printErrors: false
    onLoaded: {
      var lines = String(text() || "").split("\n").filter(function (l) { return l.trim().length > 0 })
      var seen = ({})
      var out = []
      for (var i = lines.length - 1; i >= 0 && out.length < 100; i--) {
        if (seen[lines[i]]) continue
        seen[lines[i]] = true
        out.unshift(lines[i])
      }
      root.history = out
    }
    onLoadFailed: root.history = []
  }

  Process {
    id: askProc
    running: false
    stdout: SplitParser { onRead: function (line) { root.handleLine(line) } }
    onExited: function (code, status) {
      if (root.streaming) {
        root.streaming = false
        root.statusText = ""
      }
    }
  }

  function scrollToBottom() {
    if (transcript.contentHeight > transcript.height)
      transcript.contentY = transcript.contentHeight - transcript.height
  }

  // ----------------------------------------------------------------- view
  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "nvim-ask"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle { anchors.fill: parent; color: root.scrim }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: Math.min(Style.space(820), panel.width - Style.gapsOut * 6)
      height: Math.min(body.implicitHeight + root.pad * 2, panel.height * 0.78)
      radius: Style.cornerRadius
      color: root.background
      borderSpec: root.borderSpec
      padding: root.pad

      MouseArea { anchors.fill: parent; onClicked: {} }

      ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        spacing: root.gap

        // ---- header -------------------------------------------------
        RowLayout {
          Layout.fillWidth: true
          spacing: root.gap

          Text {
            text: "  Ask nvim"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          Item { Layout.fillWidth: true }

          Text {
            text: root.statusText
            color: root.statusText === "copied" ? root.accent : root.muted
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            visible: text.length > 0
          }
        }

        // ---- transcript ---------------------------------------------
        Flickable {
          id: transcript
          Layout.fillWidth: true
          Layout.preferredHeight: Math.min(column.implicitHeight, panel.height * 0.52)
          Layout.maximumHeight: panel.height * 0.52
          visible: turns.count > 0
          contentWidth: width
          contentHeight: column.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: column
            width: transcript.width
            spacing: root.gap

            Repeater {
              model: turns

              delegate: ColumnLayout {
                id: turnItem
                required property string kind
                required property string body
                required property int index

                Layout.fillWidth: true
                Layout.topMargin: kind === "q" && index > 0 ? root.gap : 0
                spacing: Style.spacing.labelGap

                Text {
                  Layout.fillWidth: true
                  visible: turnItem.kind === "q"
                  text: "❯ " + turnItem.body
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  wrapMode: Text.Wrap
                }

                Text {
                  Layout.fillWidth: true
                  visible: turnItem.kind === "a"
                  text: turnItem.body || (root.streaming ? "…" : "")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  textFormat: Text.MarkdownText
                  wrapMode: Text.Wrap
                  onLinkActivated: function (link) { Quickshell.execDetached(["xdg-open", link]) }
                }
              }
            }
          }
        }

        // ---- input ---------------------------------------------------
        TextField {
          id: input
          Layout.fillWidth: true
          foreground: root.foreground
          accent: root.accent
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          placeholderText: turns.count > 0
            ? "follow up…"
            : "e.g. copy the whole file / restart lsp / jump to a word"
          readOnly: root.streaming

          onAccepted: root.submit()

          Keys.priority: Keys.BeforeItem
          Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
              if (root.streaming) root.stop()
              else if (input.text.length > 0) input.text = ""
              else root.dismiss()
              event.accepted = true
            } else if (event.key === Qt.Key_Up) {
              root.recallOlder()
              event.accepted = true
            } else if (event.key === Qt.Key_Down) {
              root.recallNewer()
              event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Y) {
              root.copyAnswer()
              event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
              root.reset()
              event.accepted = true
            }
          }
        }

        // ---- hints ---------------------------------------------------
        Text {
          Layout.fillWidth: true
          text: "enter ask · ctrl+y copy · ctrl+l new · esc " + (root.streaming ? "stop" : "close")
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}

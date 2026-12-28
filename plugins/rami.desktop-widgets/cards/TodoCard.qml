pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import ".."

// Open tasks from Tuxedo's todo.md (todo.txt lines: "(A) 2026-10-15 text +project due:2026-10-17",
// done lines start with "x "). Click focuses Tuxedo, or opens it floating and centred.
Card {
  id: root

  property var cfg: ({})
  readonly property string file: String(cfg && cfg.file ? cfg.file : "~/todo.md").replace(/^~/, Quickshell.env("HOME"))
  property var tasks: []

  // Tuxedo's "Terminal" theme uses the terminal palette (tags yellow,
  // priorities A red / B yellow / C green); read it from the active Omarchy
  // theme so a theme switch recolours the card.
  property var palette: ({})
  readonly property color tagColor: palette.yellow || Color.accent
  function priColor(p) {
    var c = p === "A" ? palette.red : p === "B" ? palette.yellow : p === "C" ? palette.green : palette.blue
    return c || Color.accent
  }
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var out = {}, re = /^(red|yellow|green|blue)\s*=\s*"(#[0-9a-fA-F]{6})"/gm, m
      while ((m = re.exec(text())) !== null) out[m[1]] = m[2]
      root.palette = out
    }
  }

  FileView {
    path: root.file
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.tasks = root.parse(text())
  }

  function iso(d) { return Qt.formatDate(d, "yyyy-MM-dd") }

  function parse(text) {
    var today = iso(new Date()), out = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var l = lines[i].trim()
      if (!l || /^x\s/.test(l)) continue
      var pri = (/^\(([A-Z])\)\s+/.exec(l) || [])[1] || ""
      var due = (/(?:^|\s)due:(\d{4}-\d{2}-\d{2})/.exec(l) || [])[1] || ""
      // Every +project and @context, in the order written.
      var tags = (l.match(/(?:^|\s)[+@]\S+/g) || []).map(function(t) { return t.trim() }).join(" ")
      var text2 = l.replace(/^\([A-Z]\)\s+/, "").replace(/^\d{4}-\d{2}-\d{2}\s+/, "")
        .replace(/(?:^|\s)(due|t|rec):\S+/g, "").replace(/(?:^|\s)[+@]\S+/g, "").trim()
      var rank = !due ? 3 : (due < today ? 0 : (due === today ? 1 : 2))
      out.push({ text: text2, pri: pri, due: due, tags: tags, rank: rank })
    }
    out.sort(function(a, b) { return a.rank - b.rank || (a.pri || "Z").localeCompare(b.pri || "Z") || a.due.localeCompare(b.due) })
    return out
  }

  function dueLabel(t) {
    if (t.rank === 0) return "Overdue"
    if (t.rank === 1) return "Today"
    if (!t.due) return ""
    return Qt.formatDate(new Date(t.due + "T12:00:00"), "ddd")
  }

  function open() {
    var tops = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < tops.length; i++) {
      var c = tops[i].lastIpcObject
      if (c && c.class === "rami.tuxedo" && tops[i].wayland) { tops[i].wayland.activate(); return }
    }
    Quickshell.execDetached(["ghostty", "--class=rami.tuxedo", "--working-directory=" + Quickshell.env("HOME"), "-e", "tuxedo", "todo.md"])
  }

  readonly property int maxRows: cfg && cfg.max ? Number(cfg.max) : 4

  // Floating capsules, right-aligned and as wide as their text (up to the
  // column), like a stack of notifications.
  surface: false
  padding: 0

  ThemePalette { id: pal }

  Column {
    width: parent.width
    spacing: 8

    // Header in its own small pill, so it reads on light wallpapers too.
    Rectangle {
      anchors.right: parent.right
      width: head.implicitWidth + 28
      height: 30
      radius: height / 2
      color: Util.alpha(Color.background, 0.88)
      border.width: 1
      border.color: Util.alpha(Color.foreground, 0.10)

      Row {
        id: head
        anchors.centerIn: parent
        spacing: 8
        Text {
          renderType: Text.CurveRendering
          text: "Todo"
          color: Util.alpha(Color.foreground, 0.85)
          font.family: root.fontFamily
          font.pixelSize: 14
          font.weight: Font.Bold
        }
        Text {
          renderType: Text.CurveRendering
          text: root.tasks.length ? root.tasks.length : "All done"
          color: Color.accent
          font.family: root.fontFamily
          font.pixelSize: 14
          font.weight: Font.ExtraBold
        }
      }
    }

    Repeater {
      model: root.tasks.slice(0, root.maxRows)

      Rectangle {
        id: chip
        required property var modelData
        anchors.right: parent.right
        width: Math.min(parent.width, line.implicitWidth + 36)
        height: 40
        radius: height / 2
        color: Util.alpha(Color.background, 0.88)
        border.width: 1
        border.color: Util.alpha(Color.foreground, 0.10)

        RowLayout {
          id: line
          anchors.fill: parent
          anchors.leftMargin: 16
          anchors.rightMargin: 20
          spacing: 10

          Rectangle {
            Layout.preferredWidth: 9
            Layout.preferredHeight: 9
            radius: 4.5
            // A urgent, B the theme's yellow slot, C its green: a theme whose red
            // slot is a dull brown (miasma) still shows A loudly.
            color: chip.modelData.pri === "A" ? Color.urgent : chip.modelData.pri === "B" ? pal.yellow
              : chip.modelData.pri === "C" ? pal.green : Util.alpha(Color.foreground, 0.3)
          }
          Text {
            Layout.fillWidth: true
            renderType: Text.CurveRendering
            textFormat: Text.PlainText
            text: chip.modelData.text
            elide: Text.ElideRight
            color: Color.foreground
            font.family: root.fontFamily
            font.pixelSize: 14
            font.weight: Font.Medium
          }
          Text {
            visible: chip.modelData.tags !== ""
            renderType: Text.CurveRendering
            textFormat: Text.PlainText
            text: chip.modelData.tags
            color: Util.alpha(root.tagColor, 0.85)
            font.family: root.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
          }
          Text {
            visible: text !== ""
            renderType: Text.CurveRendering
            text: root.dueLabel(chip.modelData)
            color: chip.modelData.rank === 0 ? Color.urgent : (chip.modelData.rank === 1 ? pal.cyan : Util.alpha(Color.foreground, 0.45))
            font.family: root.fontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
          }
        }
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.open()
  }
}

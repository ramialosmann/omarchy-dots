import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Commons

// The island: a pill floating in line with the wings that morphs between:
//   idle   — the time (date on hover)
//   live   — the newest activity (Activities.qml) either side of the time; a
//            second one splits off into the bubble on the right
//   card   — that activity opened up with its controls, while hovered
//   osd    — volume, brightness and passing messages
//   notif  — drops down with the newest notification for a few seconds
//   cc     — grows into now-playing and the notification list
// Geometry only animates when the state changes; nothing loops.
Item {
  id: island

  required property var bar
  required property var sys
  required property var feed
  required property var activities
  property var media: null
  required property var tint
  property string screenName: ""
  property bool focusedScreen: false
  property bool expanded: false


  readonly property var player: media ? media.activePlayer : null
  readonly property bool playing: !!player && player.isPlaying
  property var drop: null

  property var osd: null
  readonly property string mode: expanded ? "cc" : (drop ? "notif" : (osd ? "osd" : (!first ? "idle" : (peek || goal ? "card" : "live"))))

  // The view on screen. It lags `mode`: empty while the old view fades out, then
  // the new one fades in as the shape opens. The clock stays through idle <-> live.
  property string shownMode: "idle"
  function isCompact(m) { return m === "idle" || m === "live" }
  onModeChanged: {
    if (!(isCompact(mode) && isCompact(shownMode))) shownMode = ""
    swap.restart()
  }
  Timer { id: swap; interval: Style.duration(120); onTriggered: { if (island.first) island.liveAct = island.first; island.shownMode = island.mode } }
  Component.onCompleted: { if (first) liveAct = first; shownMode = mode }

  // ---- activities. `liveAct` and `bubbleAct` outlive their activity while they fade.
  readonly property string first: activities.live[0] || ""
  readonly property string second: activities.live[1] || ""
  property string liveAct: "music"
  property string bubbleAct: "music"
  onFirstChanged: {
    if (first === "") return
    if (shownMode === "live" || shownMode === "card") { shownMode = ""; swap.restart() }
    else liveAct = first
  }
  onSecondChanged: if (second) bubbleAct = second
  function tone(id) { return id === "rec" ? Color.urgent : id === "mic" ? themeGreen : id === "timer" || id === "event" ? Color.accent : Color.foreground }

  // The football opens its card by itself for a goal.
  readonly property var match: activities.match
  readonly property bool goal: focusedScreen && first === "match" && !!match.moment

  // Resting the pointer on an activity opens its card (touch and hold on the phone).
  property bool peek: false
  Timer { id: peekTimer; interval: hover.hovered ? 350 : 250; onTriggered: island.peek = hover.hovered }
  Timer {
    interval: 1000; repeat: true; triggeredOnStart: true
    running: island.mode === "card" && island.liveAct === "music"
    onTriggered: if (island.player) island.player.positionChanged()   // MPRIS doesn't announce it
  }
  component Fade: NumberAnimation { duration: Style.duration(120) }

  // What the drop and OSD views draw: kept after `drop` / `osd` clear, so they
  // fade out with their content.
  property var dropView: null
  property var osdView: null
  onDropChanged: if (drop) dropView = drop
  onOsdChanged: if (osd) osdView = osd

  // Side padding of the one-line views, the same as inside the wings.
  readonly property real inset: Style.spacing.md * 2
  readonly property real pad: Style.spacing.popupPadding

  // Stock OSD icon names -> Material Symbols.
  function osdIcon(p) {
    if (p.material) return p.material
    var n = String(p.icon || "").toLowerCase(), v = Number(p.value || 0) / Math.max(1, Number(p.max || 100))
    if (n.indexOf("volume") === 0 || n === "mute" || n === "muted")
      return n.indexOf("mute") !== -1 || v <= 0 ? "volume_off" : (v < 0.5 ? "volume_down" : "volume_up")
    if (n.indexOf("mic") === 0) return n.indexOf("off") !== -1 || n.indexOf("mute") !== -1 ? "mic_off" : "mic"
    if (n === "brightness" || n === "display") return "light_mode"
    if (n === "keyboard") return "keyboard"
    if (n === "touchpad") return "touchpad_mouse"
    if (n.indexOf("media-play") === 0 || n.indexOf("player-play") === 0) return "play_arrow"
    if (n.indexOf("media-pause") === 0 || n.indexOf("player-pause") === 0) return "pause"
    if (n.indexOf("next") !== -1) return "skip_next"
    if (n.indexOf("previous") !== -1) return "skip_previous"
    if (n.indexOf("media") === 0 || n.indexOf("player") === 0) return "music_note"
    if (n === "reboot" || n === "restart") return "restart_alt"
    if (n === "shutdown" || n === "power" || n === "poweroff") return "power_settings_new"
    if (n === "logout" || n === "leave" || n === "sign-out") return "logout"
    return "info"
  }
  readonly property bool osdHasLevel: !!osdView && osdView.value !== undefined && osdView.value !== "" && !osdView.message
  readonly property real osdLevel: osdHasLevel ? Math.max(0, Math.min(1, Number(osdView.value) / Math.max(1, Number(osdView.max || 100)))) : 0
  Connections {
    target: island.bar
    function onOsd(payload) { island.showOsd(payload) }
    function onIslandToggle() { if (island.focusedScreen) island.expanded = !island.expanded }
  }
  Timer { id: osdTimer; onTriggered: island.osd = null }

  // Now-playing moments. Watching the player itself catches every source:
  // headphone buttons, playerctl shortcuts, Spotify's own UI.
  function showOsd(payload) {
    if (!focusedScreen) return
    osd = payload
    osdTimer.interval = Math.max(800, Number(payload.duration || 1400))
    osdTimer.restart()
  }
  property bool mediaPrimed: false
  Timer { interval: 2500; running: true; onTriggered: island.mediaPrimed = true }
  readonly property string trackSig: player ? (player.trackTitle || "") + "\u0001" + (player.trackArtist || "") : ""
  onTrackSigChanged: {
    if (!mediaPrimed || !player || !player.trackTitle || mode === "card") return
    showOsd({ art: player.trackArtUrl || "", material: "music_note",
              message: player.trackTitle + (player.trackArtist ? "  ·  " + player.trackArtist : ""), duration: 2600 })
  }
  onPlayingChanged: {
    if (!mediaPrimed || !player || !player.trackTitle || mode === "card") return
    showOsd({ material: playing ? "play_arrow" : "pause", message: player.trackTitle, duration: 1400 })
  }

  // Equaliser: new targets ~6x a second, each bar gliding to its target. This
  // does redraw continuously while music plays (only then); the scene is a few
  // rectangles, unlike the blurred widget cards that once made Spotify stutter.
  property var eq: [8, 14, 10, 16]
  Timer {
    interval: 170
    repeat: true
    running: island.playing && island.mode === "live" && island.liveAct === "music"
    onTriggered: island.eq = [4 + Math.random() * 10, 6 + Math.random() * 12, 4 + Math.random() * 12, 6 + Math.random() * 10]
    onRunningChanged: if (!running) island.eq = island.playing ? [8, 14, 10, 16] : [4, 4, 4, 4]
  }
  readonly property real baseH: bar.wingHeight
  // Fixed: a ColumnLayout rewrites its own implicitWidth from its children, so
  // sizing the island from it left the content wider than the shape.
  readonly property real ccWidth: 380
  readonly property int notifW: 460
  readonly property int cardW: 340

  // Omarchy's Color has no green; the theme's own lives in colors.toml. Color
  // changes on every theme switch, so re-read it then.
  property color themeGreen: Color.accent
  FileView {
    id: paletteFile
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"
    printErrors: false
    onLoaded: {
      var m = /^\s*(?:green|color2)\s*=\s*"(#[0-9A-Fa-f]{6})"/m.exec(text())
      if (m) island.themeGreen = m[1]
    }
  }
  Connections {
    target: Color
    function onAccentChanged() { paletteFile.reload() }
    function onBackgroundChanged() { paletteFile.reload() }
  }

  readonly property real osdMax: 420
  readonly property real targetW: mode === "cc" ? island.ccWidth + pad * 2
    : mode === "notif" ? notifW
    : mode === "osd" ? (osdHasLevel ? 300 : Math.min(osdMax, osdText.x + osdText.implicitWidth + inset))
    : mode === "card" ? cardW + pad * 2
    : mode === "live" ? clockLabel.implicitWidth + 2 * (inset + Math.max(20, liveAct === "music" ? 0 : liveAct === "match" ? awaySide.implicitWidth : tail.implicitWidth) + 18)
    : clockLabel.implicitWidth + inset * 2
  readonly property real targetH: mode === "cc" ? expandedView.y + expandedView.implicitHeight + pad
    : mode === "notif" ? dropRow.implicitHeight + pad * 2
    : mode === "card" ? card.implicitHeight + pad * 2
    : baseH

  // The list, one stack per app, newest first. A stack opened by a click stays
  // open until the panel closes.
  property var openStacks: []
  readonly property var stacks: {
    var out = [], byApp = {}
    feed.entries.forEach(function(e) {
      if (openStacks.indexOf(e.app) === -1 && byApp[e.app]) { byApp[e.app].all.push(e); return }
      byApp[e.app] = { all: [e] }
      out.push(byApp[e.app])
    })
    return out
  }
  function appName(entry) { return entry.app === "omarchy-action" ? "Omarchy" : entry.app || "Notification" }
  function ago(timestamp) {
    var m = Math.floor((clock.date.getTime() - timestamp) / 60000)
    return m < 1 ? "now" : m < 60 ? m + "m ago" : m < 1440 ? Math.floor(m / 60) + "h ago" : Qt.formatDateTime(new Date(timestamp), "ddd h:mm AP")
  }

  onExpandedChanged: { peek = false; openStacks = []; if (expanded) { drop = null; feed.markSeen() } }

  Connections {
    target: island.feed
    function onArrived(entry) {
      if (!island.focusedScreen || island.expanded) return
      island.drop = entry
      dropTimer.restart()
    }
  }
  Timer { id: dropTimer; interval: 6000; onTriggered: island.drop = null }

  width: shape.width
  height: shape.height
  // Swells a little under the pointer.
  scale: hover.hovered && isCompact(mode) ? 1.04 : 1
  Behavior on scale { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }

  // Opening runs ~2% past its size and settles; closing never overshoots.
  component Morph: NumberAnimation {
    property bool growing: false
    duration: Style.duration(growing ? 400 : 280)
    easing.type: growing ? Easing.OutBack : Easing.OutCubic
    easing.overshoot: 0.7
  }

  RectangularShadow {
    anchors.fill: shape
    radius: Style.cornerRadius
    offset.y: 8
    blur: 28
    color: Qt.rgba(0, 0, 0, 0.45)
    opacity: island.mode === "cc" || island.mode === "notif" || island.mode === "card" ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(280) } }
  }

  // The second activity: slides out from under the island, back in when it goes.
  property alias bubble: bubble
  Item {
    id: bubble
    property real out: island.second !== "" && island.isCompact(island.mode) ? 1 : 0
    Behavior on out { id: moveOut; Morph { growing: moveOut.targetValue > bubble.out; easing.overshoot: 1.2 } }
    width: island.baseH
    height: island.baseH
    x: shape.width - width + out * (width + Style.spacing.md)
    opacity: Math.min(1, out * 2)
    visible: out > 0
    Surface { anchors.fill: parent; tint: island.tint }
    Lead { anchors.centerIn: parent; act: island.bubbleAct }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: island.activities.next() }
  }

  Surface {
    id: shape
    width: island.targetW
    height: island.targetH
    tint: island.tint
    Behavior on width { id: moveW; Morph { growing: moveW.targetValue > shape.width } }
    Behavior on height { id: moveH; Morph { growing: moveH.targetValue > shape.height } }
  }

  Item {
    anchors.fill: shape
    clip: true

    HoverHandler { id: hover; onHoveredChanged: peekTimer.restart() }

    MouseArea {
      anchors.fill: parent
      enabled: island.mode !== "cc"
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onClicked: function(mouse) {
        // Right click dismisses the dropped notification.
        if (mouse.button === Qt.RightButton) {
          if (island.mode === "notif") { island.feed.dismiss(island.drop); island.drop = null }
          return
        }
        if (island.mode === "notif" && island.feed.open(island.drop)) { island.drop = null; return }
        island.expanded = true
      }
      // Scrolling moves between activities, as a swipe does.
      onWheel: function(wheel) {
        if (island.mode !== "live" || wheelPause.running) return
        wheelPause.start()
        island.activities.next()
      }
      Timer { id: wheelPause; interval: 400 }
    }

    // ---- the compact row: activity · clock · its time or an equaliser
    Item {
      id: compact
      width: parent.width
      height: island.baseH
      opacity: island.isCompact(island.shownMode) ? 1 : 0
      Behavior on opacity { Fade {} }

      Lead {
        id: lead
        visible: island.liveAct !== "match"
        act: island.liveAct
        opacity: island.mode === "live" && island.shownMode === "live" ? 1 : 0
        Behavior on opacity { Fade {} }
        x: island.inset
        anchors.verticalCenter: parent.verticalCenter
      }

      Row {
        anchors.centerIn: parent
        spacing: 6
        Label {
          id: clockLabel
          anchors.verticalCenter: parent.verticalCenter
          text: hover.hovered && island.mode === "idle"
            ? Qt.formatDateTime(clock.date, "ddd d MMM")
            : Qt.formatDateTime(clock.date, "h:mm AP")
          color: Color.foreground
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }
      }

      Side { side: "home"; x: island.inset }
      Side { id: awaySide; side: "away"; layoutDirection: Qt.RightToLeft; x: parent.width - width - island.inset }

      Label {
        id: tail
        visible: island.liveAct !== "music" && island.liveAct !== "match"
        opacity: lead.opacity
        anchors.right: parent.right
        anchors.rightMargin: island.inset
        anchors.verticalCenter: parent.verticalCenter
        text: island.activities.time(island.liveAct)
        color: island.tone(island.liveAct)
        font.pixelSize: Style.font.body
        font.weight: Font.DemiBold
      }

      // Still bars: animating them would be a surface commit every frame.
      Row {
        visible: island.liveAct === "music"
        opacity: lead.opacity
        anchors.right: parent.right
        anchors.rightMargin: island.inset
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
          model: 4
          Rectangle {
            required property int index
            width: 3; height: island.eq[index]; radius: 1.5
            color: Color.accent
            anchors.verticalCenter: parent.verticalCenter
            Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.InOutSine } }
          }
        }
      }
    }

    // ---- card: the activity with its controls
    Column {
      id: card
      opacity: island.shownMode === "card" ? 1 : 0
      visible: opacity > 0 || island.mode === "card"
      Behavior on opacity { Fade {} }
      x: island.pad
      y: island.pad
      width: island.cardW
      spacing: Style.spacing.xxl

      Column {
        visible: island.liveAct === "match"
        width: parent.width
        spacing: Style.spacing.lg
        Label {
          visible: text !== ""
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: island.match.headline
          color: island.match.moment && island.match.moment.kind === "goal" ? Color.accent : Color.foreground
          font.pixelSize: Style.font.body; font.weight: Font.Bold
        }
        Item {
          width: parent.width
          height: 66
          Team { side: "home"; anchors.left: parent.left }
          Column {
            anchors.centerIn: parent
            Label {
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: !island.match.game ? "" : island.match.game.state === "pre" ? "vs" : island.match.game.home.score + " – " + island.match.game.away.score
              font.pixelSize: Style.font.display * 1.5; font.weight: Font.Bold
            }
            Label {
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: island.match.clock
              color: Util.alpha(Color.foreground, 0.6)
              font.pixelSize: Style.font.bodySmall; font.weight: Font.DemiBold
            }
            Label {
              readonly property var g: island.match.game
              anchors.horizontalCenter: parent.horizontalCenter
              visible: !!g && g.home.pens >= 0
              text: visible ? "Penalties " + g.home.pens + " – " + g.away.pens : ""
              color: Util.alpha(Color.foreground, 0.6)
              font.pixelSize: Style.font.bodySmall
            }
          }
          Team { side: "away"; anchors.right: parent.right }
        }
        Row {
          visible: !!island.match.game && island.match.game.goals.length > 0
          width: parent.width
          Repeater {
            model: ["home", "away"]
            Label {
              required property string modelData
              width: parent.width / 2
              horizontalAlignment: modelData === "home" ? Text.AlignLeft : Text.AlignRight
              textFormat: Text.PlainText
              text: island.match.scorers(modelData).join("\n")
              elide: Text.ElideRight
              color: Util.alpha(Color.foreground, 0.6)
              font.pixelSize: Style.font.bodySmall
            }
          }
        }
      }

      RowLayout {
        visible: island.liveAct !== "match"
        width: parent.width
        spacing: Style.spacing.xxl
        Lead {
          act: island.liveAct
          size: 48
          MouseArea {
            anchors.fill: parent
            enabled: island.liveAct === "music" && !!island.player && island.player.canRaise
            cursorShape: Qt.PointingHandCursor
            onClicked: { island.player.raise(); island.peek = false }
          }
        }
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 2
          Label { Layout.fillWidth: true; text: island.activities.title(island.liveAct); elide: Text.ElideRight; font.pixelSize: Style.font.body; font.weight: Font.DemiBold }
          Label { Layout.fillWidth: true; text: island.activities.subtitle(island.liveAct); elide: Text.ElideRight; color: Util.alpha(Color.foreground, 0.6); font.pixelSize: Style.font.bodySmall }
        }
        Label {
          visible: island.liveAct !== "music"
          text: island.activities.time(island.liveAct)
          color: island.tone(island.liveAct)
          font.pixelSize: Style.font.display
          font.weight: Font.Medium
        }
        MediaButton { visible: island.liveAct === "music"; icon: "skip_previous"; onClicked: island.media.runAction("previous", false) }
        MediaButton { visible: island.liveAct === "music"; icon: island.playing ? "pause" : "play_arrow"; size: 28; onClicked: island.media.runAction("playPause", false) }
        MediaButton { visible: island.liveAct === "music"; icon: "skip_next"; onClicked: island.media.runAction("next", false) }
        MediaButton { visible: island.liveAct === "event" && !!island.activities.meeting && !!island.activities.meeting.link; icon: "videocam"; onClicked: { island.activities.join(); island.peek = false } }
        MediaButton { visible: island.liveAct === "event"; icon: "close"; onClicked: island.activities.closeEvent() }
        MediaButton { visible: island.liveAct === "timer"; icon: "close"; onClicked: island.activities.cancelTimer() }
        MediaButton { visible: island.liveAct === "rec"; icon: "stop_circle"; onClicked: island.activities.stopRecording() }
        MediaButton { visible: island.liveAct === "mic"; icon: island.sys.micMuted ? "mic_off" : "mic"; onClicked: island.sys.toggleMicMute() }
      }

      Row {
        readonly property real done: island.activities.progress(island.liveAct)
        readonly property bool music: island.liveAct === "music"
        id: track
        visible: done >= 0
        width: parent.width
        spacing: Style.spacing.lg
        Label { id: gone; visible: track.music; text: visible && island.player ? island.activities.mmss(island.player.position) : ""; color: Util.alpha(Color.foreground, 0.6); font.pixelSize: Style.font.caption }
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - (track.music ? gone.width + left.width + parent.spacing * 2 : 0)
          height: 5; radius: 2.5
          color: Util.alpha(Color.foreground, 0.15)
          Rectangle { width: parent.width * Math.max(0, track.done); height: parent.height; radius: parent.radius; color: island.tone(island.liveAct) }
          MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            enabled: track.music && !!island.player && island.player.canSeek
            cursorShape: Qt.PointingHandCursor
            onClicked: function(m) { island.player.position = Math.max(0, Math.min(1, (m.x - 8) / (width - 16))) * island.player.length }
          }
        }
        Label { id: left; visible: track.music; text: visible && island.player ? "-" + island.activities.mmss(island.player.length - island.player.position) : ""; color: Util.alpha(Color.foreground, 0.6); font.pixelSize: Style.font.caption }
      }
    }

    // ---- OSD: icon, level bar and percentage, or icon and a message
    Item {
      width: parent.width
      y: compact.y
      height: compact.height
      opacity: island.shownMode === "osd" ? 1 : 0
      visible: opacity > 0
      Behavior on opacity { Fade {} }

      ClippingRectangle {
        id: osdArt
        visible: !!island.osdView && !!island.osdView.art
        x: island.inset
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20; radius: Math.min(6, Style.cornerRadius)
        color: Util.alpha(Color.foreground, 0.1)
        Image {
          anchors.fill: parent
          source: island.osdView && island.osdView.art ? island.osdView.art : ""
          sourceSize.width: 40
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
        }
      }
      Icon {
        id: osdGlyph
        x: island.inset
        visible: !osdArt.visible
        anchors.verticalCenter: parent.verticalCenter
        name: island.osdView ? island.osdIcon(island.osdView) : ""
        filled: true
        size: 19
        color: Color.foreground
      }
      Rectangle {
        visible: island.osdHasLevel
        anchors.left: osdGlyph.right
        anchors.leftMargin: 12
        anchors.right: osdValue.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        radius: 3
        color: Util.alpha(Color.foreground, 0.15)
        Rectangle {
          width: parent.width * island.osdLevel
          height: parent.height
          radius: 3
          color: Color.foreground
          Behavior on width { NumberAnimation { duration: 90 } }
        }
      }
      Label {
        id: osdValue
        visible: island.osdHasLevel
        anchors.right: parent.right
        anchors.rightMargin: island.inset
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        horizontalAlignment: Text.AlignRight
        text: Math.round(island.osdLevel * 100)
        color: Color.foreground
        font.pixelSize: Style.font.bodySmall
        font.weight: Font.DemiBold
      }
      Label {
        id: osdText
        visible: !island.osdHasLevel
        anchors.left: osdArt.visible ? osdArt.right : osdGlyph.right
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, island.osdMax - x - island.inset)
        elide: Text.ElideRight
        text: island.osdView ? String(island.osdView.message || island.osdView.progressText || "") : ""
        color: Color.foreground
        font.pixelSize: Style.font.bodySmall
        font.weight: Font.DemiBold
      }
    }

    // ---- notification drop: app icon, "App · time", title, body (wraps 3 lines)
    Row {
      id: dropRow
      opacity: island.shownMode === "notif" ? 1 : 0
      visible: opacity > 0 || island.mode === "notif"   // laid out before it fades in
      Behavior on opacity { Fade {} }
      x: island.pad
      y: island.pad
      width: island.notifW - island.pad * 2
      spacing: Style.spacing.xxl

      NotifIcon { id: dropIcon; entry: island.dropView; size: 36; anchors.verticalCenter: parent.verticalCenter }
      NoteText {
        width: parent.width - dropIcon.width - parent.spacing
        anchors.verticalCenter: parent.verticalCenter
        entry: island.dropView
        lines: 3
      }
    }

    // ---- expanded: now playing, then every notification (scrolls)
    ColumnLayout {
      id: expandedView
      x: (parent.width - width) / 2
      y: island.baseH + 4
      width: island.ccWidth
      spacing: Style.spacing.xxl
      opacity: island.shownMode === "cc" ? 1 : 0
      visible: opacity > 0 || island.mode === "cc"   // laid out before it fades in
      Behavior on opacity { Fade {} }

      RowLayout {
        visible: !!island.player
        Layout.fillWidth: true
        spacing: 14

        ClippingRectangle {
          Layout.preferredWidth: 64
          Layout.preferredHeight: 64
          radius: Style.cornerRadius
          color: Util.alpha(Color.foreground, 0.08)
          Image {
            anchors.fill: parent
            source: island.player ? (island.player.trackArtUrl || "") : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 128
            asynchronous: true
          }
        }
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 2
          Label {
            Layout.fillWidth: true
            text: island.player ? (island.player.trackTitle || island.player.identity || "") : ""
            color: Color.foreground
            elide: Text.ElideRight
            font.pixelSize: Style.font.body
            font.weight: Font.DemiBold
          }
          Label {
            Layout.fillWidth: true
            text: island.player ? (island.player.trackArtist || "") : ""
            color: Util.alpha(Color.foreground, 0.6)
            elide: Text.ElideRight
            font.pixelSize: Style.font.bodySmall
          }
        }
        MediaButton { icon: "skip_previous"; onClicked: island.media.runAction("previous", false) }
        MediaButton { icon: island.playing ? "pause" : "play_arrow"; size: 30; onClicked: island.media.runAction("playPause", false) }
        MediaButton { icon: "skip_next"; onClicked: island.media.runAction("next", false) }
      }

      RowLayout {
        Layout.fillWidth: true
        Label {
          Layout.fillWidth: true
          text: "Notifications"
          color: Util.alpha(Color.foreground, 0.6)
          font.pixelSize: Style.font.bodySmall
          font.weight: Font.DemiBold
        }
        Rectangle {
          visible: island.feed.entries.length > 0
          implicitWidth: clearLabel.implicitWidth + Style.spacing.xl * 2
          implicitHeight: clearLabel.implicitHeight + Style.spacing.sm * 2
          radius: height / 2
          color: Util.alpha(Color.foreground, clearArea.containsMouse ? 0.16 : 0.08)
          Label { id: clearLabel; anchors.centerIn: parent; text: "Clear"; color: Util.alpha(Color.foreground, 0.8); font.pixelSize: Style.font.caption; font.weight: Font.Medium }
          MouseArea { id: clearArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: island.feed.clearAll() }
        }
      }

      Label {
        visible: island.feed.entries.length === 0
        Layout.fillWidth: true
        Layout.bottomMargin: 4
        text: "You're all caught up"
        color: Util.alpha(Color.foreground, 0.4)
        font.pixelSize: Style.font.bodySmall
      }

      ListView {
        id: notes
        visible: count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 360)
        clip: true
        spacing: Style.spacing.lg
        boundsBehavior: Flickable.StopAtBounds
        model: island.stacks

        delegate: Item {
          id: note
          required property var modelData
          readonly property var entry: modelData.all[0]
          readonly property int more: modelData.all.length - 1
          width: notes.width
          height: face.height + Math.min(more, 2) * 5

          // The edges of the notifications underneath.
          Repeater {
            model: Math.min(note.more, 2)
            Item {
              required property int index
              x: 10 * (index + 1)
              y: face.height + index * 5
              width: note.width - x * 2
              height: 5
              clip: true
              Rectangle { y: -15; width: parent.width; height: 20; radius: Style.cornerRadius; color: Util.alpha(Color.foreground, 0.06 - index * 0.025) }
            }
          }

          Rectangle {
            id: face
            width: parent.width
            height: Math.max(36, noteText.implicitHeight) + Style.spacing.xl * 2
            radius: Style.cornerRadius
            color: Util.alpha(Color.foreground, noteHover.hovered ? 0.12 : 0.08)
            Behavior on color { ColorAnimation { duration: 120 } }
            HoverHandler { id: noteHover; cursorShape: note.more || note.entry.execArgv ? Qt.PointingHandCursor : Qt.ArrowCursor }
            // A stack opens into its notifications, a single one opens its app.
            TapHandler {
              onTapped: {
                if (note.more) island.openStacks = island.openStacks.concat([note.entry.app])
                else if (island.feed.open(note.entry)) island.expanded = false
              }
            }
            // Right click dismisses the row, a stack as a whole.
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: note.modelData.all.forEach(function(e) { island.feed.dismiss(e) }) }

            NotifIcon { id: noteIcon; entry: note.entry; size: 36; x: Style.spacing.xl; anchors.verticalCenter: parent.verticalCenter }
            NoteText {
              id: noteText
              anchors.left: noteIcon.right
              anchors.leftMargin: Style.spacing.xl
              anchors.right: parent.right
              anchors.rightMargin: Style.spacing.xxl
              anchors.verticalCenter: parent.verticalCenter
              entry: note.entry
              more: note.more
              lines: 2
              metaShown: !noteHover.hovered
            }
            MediaButton {
              visible: noteHover.hovered
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: 4
              icon: "close"
              size: 15
              onClicked: note.modelData.all.forEach(function(e) { island.feed.dismiss(e) })
            }
          }
        }
      }
    }

    // Clock face in the expanded island's top row.
    Label {
      opacity: expandedView.opacity
      visible: opacity > 0
      anchors.horizontalCenter: parent.horizontalCenter
      y: compact.y + (compact.height - height) / 2
      text: Qt.formatDateTime(clock.date, "dddd d MMMM  ·  h:mm AP")
      color: Util.alpha(Color.foreground, 0.7)
      font.pixelSize: Style.font.bodySmall
      font.weight: Font.DemiBold
    }
  }

  SystemClock { id: clock; precision: SystemClock.Minutes }

  // Title with "app · how long ago" at the far end, then the body.
  component NoteText: Column {
    id: nt
    property var entry: null
    property int lines: 2
    property int more: 0
    property bool metaShown: true
    spacing: 2
    Item {
      width: parent.width
      height: ntTitle.implicitHeight
      Label {
        id: ntTitle
        width: parent.width - ntMeta.width - Style.spacing.lg
        text: nt.entry ? nt.entry.summary || island.appName(nt.entry) : ""
        elide: Text.ElideRight
        font.pixelSize: Style.font.body
        font.weight: Font.DemiBold
      }
      Label {
        id: ntMeta
        anchors.right: parent.right
        anchors.baseline: ntTitle.baseline
        width: Math.min(implicitWidth, parent.width / 2)
        opacity: nt.metaShown ? 1 : 0
        text: nt.entry ? island.appName(nt.entry) + "  ·  " + island.ago(nt.entry.timestamp) : ""
        elide: Text.ElideRight
        color: Util.alpha(Color.foreground, 0.5)
        font.pixelSize: Style.font.caption
      }
    }
    Label {
      width: parent.width
      visible: text !== ""
      text: nt.entry ? String(nt.entry.body || "").replace(/<[^>]*>/g, "") : ""
      color: Util.alpha(Color.foreground, 0.75)
      wrapMode: Text.Wrap
      maximumLineCount: nt.lines
      elide: Text.ElideRight
      font.pixelSize: Style.font.bodySmall
    }
    Label {
      visible: nt.more > 0
      text: nt.more + " more"
      color: Util.alpha(Color.foreground, 0.5)
      font.pixelSize: Style.font.caption
    }
  }

  // A notification's source icon: Omarchy's file:// image, else the app's
  // theme icon, else a bell tile. The theme provider returns the nearest icon file
  // to sourceSize, so ask big and let the mipmapped downscale stay sharp.
  component NotifIcon: Item {
    id: ni
    property var entry: null
    property real size: 36
    width: size; height: size
    readonly property string src: {
      var s = entry ? String(entry.image || entry.appIcon || "") || island.feed.appIconFor(entry) : ""
      if (!s) return ""
      return s.indexOf("://") !== -1 || s.charAt(0) === "/" ? s : "image://icon/" + s
    }
    Rectangle {
      anchors.fill: parent
      radius: Math.min(ni.size * 0.28, Style.cornerRadius)
      visible: img.status !== Image.Ready
      // A solid tile lit from above, like an app icon.
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.lighter(Color.accent, 1.25) }
        GradientStop { position: 1; color: Qt.darker(Color.accent, 1.25) }
      }
      Icon { anchors.centerIn: parent; name: "notifications"; filled: true; size: ni.size * 0.62; color: "white" }
    }
    ClippingRectangle {
      anchors.fill: parent
      radius: Math.min(ni.size * 0.28, Style.cornerRadius)
      color: "transparent"
      Image {
        id: img
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(256, 256)
        mipmap: true
        asynchronous: true
        source: ni.src
      }
    }
  }

  // What stands for an activity: the cover, or its icon.
  component Lead: Item {
    id: ld
    property string act: ""
    property real size: 20
    implicitWidth: size
    implicitHeight: size
    ClippingRectangle {
      anchors.fill: parent
      visible: ld.act === "music"
      radius: Math.min(ld.size * 0.3, Style.cornerRadius)
      color: Util.alpha(Color.foreground, 0.1)
      Image {
        anchors.fill: parent
        source: island.player ? (island.player.trackArtUrl || "") : ""
        sourceSize.width: ld.size * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
      }
    }
    Crest { anchors.fill: parent; visible: ld.act === "match"; side: island.match.game ? island.match.game.us : "home" }
    Icon {
      visible: ld.act !== "music" && ld.act !== "match"
      anchors.centerIn: parent
      name: island.activities.icon(ld.act)
      filled: true
      size: ld.size * (ld.size > 30 ? 0.75 : 0.95)
      color: island.tone(ld.act)
    }
  }

  // ---- football: crest and score either side of the clock, crest and name in the card.
  // `last` outlives the match while the island fades it out.
  property var last: null
  Connections { target: island.match; function onGameChanged() { if (island.match.game) island.last = island.match.game } }
  component Crest: Image {
    property string side: "home"
    // The feed keeps a second set of crests for dark backgrounds, but not for every club.
    readonly property string plain: island.last ? island.last[side].logo : ""
    property bool noDark: false
    onPlainChanged: noDark = false
    onStatusChanged: if (status === Image.Error && !noDark) noDark = true
    source: Color.background.hslLightness < 0.5 && !noDark ? plain.replace("/500/", "/500-dark/") : plain
    sourceSize.width: 96
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    mipmap: true
  }
  component Side: Row {
    property string side: "home"
    visible: island.liveAct === "match"
    opacity: island.mode === "live" && island.shownMode === "live" ? 1 : 0
    Behavior on opacity { Fade {} }
    anchors.verticalCenter: parent.verticalCenter
    spacing: 6
    Crest { side: parent.side; width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter }
    Label {
      anchors.verticalCenter: parent.verticalCenter
      visible: !!island.last && island.last.state !== "pre"
      text: island.last ? island.last[parent.side].score : ""
      font.pixelSize: Style.font.body; font.weight: Font.Bold
    }
  }
  component Team: Column {
    property string side: "home"
    width: 96
    spacing: 4
    Crest { side: parent.side; width: 44; height: 44; anchors.horizontalCenter: parent.horizontalCenter }
    Label {
      width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
      textFormat: Text.PlainText
      text: island.last ? island.last[parent.side].name : ""
      font.pixelSize: Style.font.bodySmall; font.weight: Font.DemiBold
    }
  }

  component MediaButton: Item {
    id: mb
    property string icon: ""
    property real size: 22
    signal clicked()
    implicitWidth: size + 10
    implicitHeight: size + 10
    Rectangle { anchors.fill: parent; radius: width / 2; color: mbArea.containsMouse ? Util.alpha(Color.foreground, 0.12) : "transparent" }
    Icon { anchors.centerIn: parent; name: mb.icon; size: mb.size; filled: true; color: Color.foreground }
    MouseArea { id: mbArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mb.clicked() }
  }
}

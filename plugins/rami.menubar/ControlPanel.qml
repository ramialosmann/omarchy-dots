import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.UPower
import qs.Commons

// The right pill's panel, laid out like macOS Control Centre: sliders, toggle
// tiles, power mode, then shortcuts to the three stock panels still used. The
// volume row opens the sound list in place of the main view; the Wi-Fi and
// Bluetooth chevrons open Omarchy's own panels.
Item {
  id: cc

  required property var bar
  required property var sys
  property var feed: null
  property string screenName: ""
  property bool shown: false

  signal closeRequested()

  property string view: "main"
  onShownChanged: {
    if (!shown) { view = "main"; return }
    brightRead.running = true
  }

  implicitWidth: 400
  implicitHeight: view === "main" ? mainView.implicitHeight : listFlick.height

  readonly property color ink: Color.foreground
  readonly property color dim: Util.alpha(Color.foreground, 0.6)
  readonly property color well: Util.alpha(Color.foreground, 0.08)

  // ---- brightness via Omarchy's own script (backlight or DDC)
  property int brightness: -1
  Process {
    id: brightRead
    command: ["omarchy-brightness-display", "--no-osd", "--monitor", cc.screenName]
    stdout: StdioCollector {
      onStreamFinished: { var n = parseInt(text); cc.brightness = isNaN(n) ? -1 : n }
    }
  }
  property int pendingBrightness: -1
  Timer {
    id: brightWrite
    interval: 90
    onTriggered: Quickshell.execDetached(["omarchy-brightness-display", "--no-osd", "--monitor", cc.screenName, cc.pendingBrightness + "%"])
  }

  // ================================================================ main view
  ColumnLayout {
    id: mainView
    width: parent.width
    visible: cc.view === "main"
    spacing: Style.spacing.xxl

    // ---- sliders
    RowLayout {
      Layout.fillWidth: true
      spacing: 6
      Slider {
        Layout.fillWidth: true
        icon: cc.sys.volIcon
        value: cc.sys.muted ? 0 : cc.sys.volume
        onMoved: function(v) { cc.sys.setVolume(v) }
        onIconClicked: cc.sys.toggleMute()
      }
      IconButton { icon: "chevron_right"; size: 20; onClicked: cc.view = "sound" }
    }
    Slider {
      Layout.fillWidth: true
      visible: cc.brightness >= 0
      icon: "light_mode"
      value: cc.brightness / 100
      onMoved: function(v) {
        cc.brightness = Math.max(1, Math.round(v * 100))
        cc.pendingBrightness = cc.brightness
        brightWrite.restart()
      }
    }

    // ---- tiles
    GridLayout {
      Layout.fillWidth: true
      columns: 2
      columnSpacing: Style.spacing.controlGap
      rowSpacing: Style.spacing.controlGap

      Tile {
        icon: cc.sys.wifiIcon; title: "Wi-Fi"; subtitle: cc.sys.networkLabel
        on: cc.sys.wifiOn; hasMore: !!cc.sys.wifiDevice
        onToggled: cc.sys.toggleWifi()
        onMore: { cc.closeRequested(); cc.bar.summonBarWidget("omarchy.network") }
      }
      // Stock panels own scanning, pairing, forgetting and passwords.
      Tile {
        icon: cc.sys.btIcon; title: "Bluetooth"; subtitle: cc.sys.btLabel
        on: cc.sys.btOn; hasMore: !!cc.sys.adapter
        onToggled: cc.sys.toggleBt()
        onMore: { cc.closeRequested(); cc.bar.summonBarWidget("omarchy.bluetooth") }
      }
      Tile {
        icon: cc.feed.focusMode ? "do_not_disturb_on" : "do_not_disturb_off"; title: "Focus"
        subtitle: cc.feed.focusMode ? "On" : "Off"; on: cc.feed.focusMode
        onToggled: cc.feed.setFocusMode(!cc.feed.focusMode)
      }
      Tile {
        readonly property var svc: cc.bar.firstParty("omarchy.nightlight")
        icon: "nightlight"; title: "Night Light"
        on: !!svc && svc.enabled; subtitle: on ? "On" : "Off"
        onToggled: if (svc) svc.setNightlight(!svc.enabled)
      }
      Tile {
        readonly property var svc: cc.bar.firstParty("omarchy.idle")
        icon: "coffee"; title: "Stay Awake"
        on: !!svc && svc.stayAwake; subtitle: on ? "On" : "Off"
        onToggled: if (svc) svc.setIdleEnabled(svc.stayAwake)
      }
      Tile {
        icon: cc.sys.batIcon; title: cc.sys.hasBattery ? cc.sys.batPercent + "%" : "Power"
        subtitle: cc.sys.batDetail || (cc.sys.charging ? "Charging" : "On battery")
        on: cc.sys.charging; interactive: false
      }
    }

    // ---- power mode
    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 34
      radius: Style.cornerRadius
      color: cc.well

      Rectangle {
        readonly property int at: seg.modes.findIndex(function(m) { return m.p === PowerProfiles.profile })
        visible: at >= 0
        x: seg.x + at * width
        y: seg.y
        width: seg.width / 3
        height: seg.height
        radius: Math.max(0, Style.cornerRadius - seg.anchors.margins)
        color: Util.alpha(Color.foreground, 0.16)
        Behavior on x { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      }
      Row {
        id: seg
        anchors.fill: parent
        anchors.margins: 3
        readonly property var modes: [
          { p: PowerProfile.PowerSaver, label: "Saver", icon: "eco" },
          { p: PowerProfile.Balanced, label: "Balanced", icon: "balance" },
          { p: PowerProfile.Performance, label: "Performance", icon: "bolt" }
        ]
        Repeater {
          model: seg.modes
          Item {
            id: segItem
            required property var modelData
            readonly property bool active: PowerProfiles.profile === modelData.p
            width: seg.width / 3
            height: seg.height
            Row {
              anchors.centerIn: parent
              spacing: 4
              Icon { name: segItem.modelData.icon; size: 15; filled: segItem.active; color: segItem.active ? cc.ink : cc.dim; anchors.verticalCenter: parent.verticalCenter }
              Label {
                anchors.verticalCenter: parent.verticalCenter
                text: segItem.modelData.label
                color: segItem.active ? cc.ink : cc.dim
                font.pixelSize: Style.font.bodySmall
              }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfiles.profile = segItem.modelData.p }
          }
        }
      }
    }

    // ---- shortcuts to the stock panels (hosted hidden in the right wing)
    RowLayout {
      Layout.fillWidth: true
      spacing: Style.spacing.controlGap
      Repeater {
        model: [
          { id: "omarchy.agents", icon: "smart_toy", label: "Agents" },
          { id: "omarchy.monitor", icon: "monitor_heart", label: "Monitor" },
          { id: "omarchy.background", icon: "wallpaper", label: "Wallpaper" }
        ]
        Rectangle {
          id: chip
          required property var modelData
          Layout.fillWidth: true
          Layout.preferredHeight: 32
          radius: Style.cornerRadius
          color: chipArea.containsMouse ? Util.alpha(Color.foreground, 0.14) : cc.well
          Row {
            anchors.centerIn: parent
            spacing: 6
            Icon { name: chip.modelData.icon; size: 16; color: cc.ink; anchors.verticalCenter: parent.verticalCenter }
            Label { text: chip.modelData.label; color: cc.ink; font.pixelSize: Style.font.bodySmall; anchors.verticalCenter: parent.verticalCenter }
          }
          MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { cc.closeRequested(); cc.bar.summonBarWidget(chip.modelData.id) }
          }
        }
      }
    }
  }

  // ================================================================ list view
  // Lists scroll once they outgrow the panel (sound with several devices and apps).
  Flickable {
    id: listFlick
    width: parent.width
    height: Math.min(listView.implicitHeight, 520)
    contentHeight: listView.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    visible: cc.view !== "main"

  ColumnLayout {
    id: listView
    width: parent.width
    spacing: 6

    RowLayout {
      Layout.fillWidth: true
      Layout.bottomMargin: 4
      IconButton { icon: "arrow_back"; onClicked: cc.view = "main" }
      Label {
        Layout.fillWidth: true
        text: "Sound"
        color: cc.ink
        font.pixelSize: Style.font.body
        font.weight: Font.DemiBold
      }
    }

    // ---- sound: every output and input with its own level, then each app (0-150%)
    SectionLabel { visible: cc.view === "sound"; text: "Output" }
    Repeater {
      model: cc.view === "sound" ? cc.sys.sinks : []
      NodeBlock {
        required property var modelData
        node: modelData; icon: "speaker"; label: cc.sys.nodeLabel(modelData)
        current: modelData === cc.sys.sink
        onPicked: cc.sys.useSink(modelData)
      }
    }
    SectionLabel { visible: cc.view === "sound" && cc.sys.sources.length > 0; text: "Input" }
    Repeater {
      model: cc.view === "sound" ? cc.sys.sources : []
      NodeBlock {
        required property var modelData
        node: modelData; icon: "mic"; label: cc.sys.nodeLabel(modelData)
        current: modelData === cc.sys.source
        onPicked: cc.sys.useSource(modelData)
      }
    }
    SectionLabel { visible: cc.view === "sound" && cc.sys.streams.length > 0; text: "Apps" }
    Repeater {
      model: cc.view === "sound" ? cc.sys.streams : []
      NodeBlock {
        required property var modelData
        node: modelData; icon: "graphic_eq"; appIcon: cc.sys.streamIcon(modelData)
        label: cc.sys.streamLabel(modelData)
        maximum: 1.5
        selectable: false
      }
    }

  }

  }

  // ================================================================ parts
  component SectionLabel: Label {
    Layout.fillWidth: true
    Layout.topMargin: 4
    color: cc.dim
    font.pixelSize: Style.font.bodySmall
    font.weight: Font.DemiBold
  }

  // A device or app: its name (click to make it the default, for devices),
  // then its own level slider with the percentage.
  component NodeBlock: ColumnLayout {
    id: nb
    property var node: null
    property string icon: ""
    property string appIcon: ""
    property string label: ""
    property bool current: false
    property bool selectable: true
    property real maximum: 1
    signal picked()
    readonly property real level: node && node.audio ? (node.audio.muted ? 0 : node.audio.volume) : 0
    Layout.fillWidth: true
    spacing: 4

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 30
      radius: Style.cornerRadius
      color: nbArea.containsMouse && nb.selectable ? Util.alpha(Color.foreground, 0.10) : "transparent"
      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        spacing: 8
        IconImage {
          id: appImg
          visible: nb.appIcon !== "" && status === Image.Ready
          Layout.preferredWidth: 18
          Layout.preferredHeight: 18
          source: nb.appIcon !== "" ? Quickshell.iconPath(nb.appIcon, true) : ""
        }
        Icon {
          visible: !appImg.visible
          name: nb.icon; size: 17; filled: nb.current
          color: nb.current ? Color.accent : cc.ink
        }
        Label {
          Layout.fillWidth: true
          text: nb.label
          color: cc.ink
          elide: Text.ElideRight
          font.pixelSize: Style.font.bodySmall
          font.weight: nb.current ? Font.DemiBold : Font.Normal
        }
        Label {
          text: Math.round(nb.level * 100) + "%"
          color: nb.level > 1 ? Color.urgent : cc.dim
          font.pixelSize: Style.font.caption
        }
        Icon { visible: nb.current; name: "check"; size: 15; color: Color.accent }
      }
      MouseArea { id: nbArea; anchors.fill: parent; hoverEnabled: true; enabled: nb.selectable; cursorShape: Qt.PointingHandCursor; onClicked: nb.picked() }
    }
    Slider {
      Layout.fillWidth: true
      implicitHeight: 26
      icon: nb.node && nb.node.audio && nb.node.audio.muted ? "volume_off" : "volume_up"
      value: nb.level / nb.maximum
      onMoved: function(v) { cc.sys.setNodeVolume(nb.node, v * nb.maximum, nb.maximum) }
      onIconClicked: if (nb.node && nb.node.audio) nb.node.audio.muted = !nb.node.audio.muted
    }
  }

  component IconButton: Item {
    id: ib
    property string icon: ""
    property real size: 22
    signal clicked()
    implicitWidth: size + 10
    implicitHeight: size + 10
    Rectangle { anchors.fill: parent; radius: width / 2; color: ibArea.containsMouse ? Util.alpha(Color.foreground, 0.12) : "transparent" }
    Icon { anchors.centerIn: parent; name: ib.icon; size: ib.size; filled: true; color: Color.foreground }
    MouseArea { id: ibArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
  }

  component Slider: Rectangle {
    id: sl
    property real value: 0
    property string icon: ""
    signal moved(real v)
    signal iconClicked()
    implicitHeight: 34
    radius: height / 2
    color: cc.well
    clip: true
    Rectangle {
      width: Math.max(sl.height, sl.width * Math.max(0, Math.min(1, sl.value)))
      height: sl.height
      radius: sl.radius
      color: Util.alpha(Color.foreground, 0.88)
      Behavior on width { enabled: !slArea.pressed; NumberAnimation { duration: 120 } }
    }
    MouseArea {
      id: slArea
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      function set(x) { sl.moved(Math.max(0, Math.min(1, x / sl.width))) }
      onPressed: function(m) { if (m.x < sl.height) sl.iconClicked(); else set(m.x) }
      onPositionChanged: function(m) { if (pressed && m.x >= sl.height) set(m.x) }
      onWheel: function(w) { sl.moved(Math.max(0, Math.min(1, sl.value + (w.angleDelta.y > 0 ? 0.05 : -0.05)))) }
    }
    Icon {
      x: (sl.height - width) / 2
      anchors.verticalCenter: parent.verticalCenter
      name: sl.icon
      size: 18
      filled: true
      color: Color.background
    }
  }

  component Tile: Rectangle {
    id: t
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool on: false
    property bool hasMore: false
    property bool interactive: true
    signal toggled()
    signal more()
    Layout.fillWidth: true
    Layout.preferredHeight: 58
    radius: Style.cornerRadius
    color: Util.alpha(Color.foreground, tileHover.hovered && t.interactive ? 0.12 : 0.08)
    Behavior on color { ColorAnimation { duration: 120 } }
    HoverHandler { id: tileHover }
    scale: tileArea.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    readonly property bool lit: t.on && t.interactive

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 6
      spacing: 10
      Rectangle {
        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        radius: 17
        color: t.lit ? Color.accent : Util.alpha(Color.foreground, 0.10)
        Behavior on color { ColorAnimation { duration: 160 } }
        Icon { anchors.centerIn: parent; name: t.icon; filled: t.on; size: 19; color: t.lit ? Color.background : Color.foreground; rotation: t.icon.indexOf("battery") === 0 ? 90 : 0 }
      }
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        Label { Layout.fillWidth: true; text: t.title; elide: Text.ElideRight; font.pixelSize: Style.font.bodySmall; font.weight: Font.DemiBold }
        Label { Layout.fillWidth: true; text: t.subtitle; color: cc.dim; elide: Text.ElideRight; font.pixelSize: Style.font.caption }
      }
      Icon {
        visible: t.hasMore
        name: "chevron_right"
        size: 20
        color: cc.dim
        MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: t.more() }
      }
    }
    MouseArea {
      id: tileArea
      anchors.fill: parent
      anchors.rightMargin: t.hasMore ? 34 : 0
      enabled: t.interactive
      cursorShape: Qt.PointingHandCursor
      onClicked: t.toggled()
    }
  }
}

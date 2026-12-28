import QtQuick
import qs.Commons

// The right wing: keyboard layout (only with several), notifications,
// network, bluetooth, volume and battery, in Material Symbols Rounded.
Row {
  id: root

  required property var sys
  required property var feed

  signal bellClicked()

  spacing: 10
  leftPadding: Style.spacing.md
  rightPadding: Style.spacing.md

  readonly property color ink: Util.alpha(Color.foreground, 0.88)

  // Click the layout label to cycle keyboard layouts.
  Item {
    visible: root.sys.kbLabel !== ""
    width: kb.implicitWidth + 8
    height: parent.height
    Rectangle { anchors.fill: parent; anchors.topMargin: 4; anchors.bottomMargin: 4; radius: Math.min(6, Style.cornerRadius); color: kbArea.containsMouse ? Util.alpha(Color.foreground, 0.12) : "transparent" }
    Label {
      id: kb
      anchors.centerIn: parent
      text: root.sys.kbLabel
      color: root.ink
      font.pixelSize: Style.font.bodySmall
      font.weight: Font.DemiBold
    }
    MouseArea {
      id: kbArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.sys.nextLayout()
    }
  }

  Item {
    width: bell.implicitWidth
    height: parent.height
    Icon {
      id: bell
      anchors.centerIn: parent
      name: root.feed.focusMode ? "notifications_paused" : "notifications"
      filled: root.feed.unread > 0
      color: root.ink
    }
    Rectangle {
      visible: root.feed.unread > 0
      width: 6; height: 6; radius: 3
      color: Color.accent
      x: bell.x + bell.width - 5
      y: bell.y + 2
    }
    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.bellClicked() }
  }

  Icon { visible: root.sys.micMuted; anchors.verticalCenter: parent.verticalCenter; name: "mic_off"; filled: true; color: Color.urgent }
  Icon { anchors.verticalCenter: parent.verticalCenter; name: root.sys.wifiIcon; filled: true; color: root.ink }
  Icon { anchors.verticalCenter: parent.verticalCenter; name: root.sys.btIcon; color: root.ink }
  Icon { anchors.verticalCenter: parent.verticalCenter; name: root.sys.volIcon; filled: true; color: root.ink }

  Row {
    visible: root.sys.hasBattery
    anchors.verticalCenter: parent.verticalCenter
    spacing: 5
    Label {
      anchors.verticalCenter: parent.verticalCenter
      text: root.sys.batPercent + "%"
      color: root.ink
      font.pixelSize: Style.font.bodySmall
      font.weight: Font.Medium
    }
    Battery { anchors.verticalCenter: parent.verticalCenter; percent: root.sys.batPercent; charging: root.sys.charging; ink: root.ink }
  }
}

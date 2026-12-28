import QtQuick
import qs.Commons

// The battery drawn to its exact level, macOS-style.
Item {
  id: root
  property int percent: 0
  property bool charging: false
  property color ink: Color.foreground
  readonly property color level: charging ? Color.accent : (percent < 20 ? Color.urgent : ink)

  implicitWidth: 27
  implicitHeight: 13
  Rectangle {
    id: shell
    width: 24; height: 13; radius: 4
    color: "transparent"
    border.width: 1
    border.color: Util.alpha(root.ink, 0.45)
    Rectangle {
      x: 2; y: 2
      width: Math.max(2, (parent.width - 4) * Math.min(100, root.percent) / 100)
      height: parent.height - 4
      radius: 2
      color: root.level
    }
  }
  Rectangle { x: 25; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 5; radius: 1; color: Util.alpha(root.ink, 0.45) }
}

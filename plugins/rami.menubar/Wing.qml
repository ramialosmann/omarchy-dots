import QtQuick
import qs.Commons

// A floating pill in the island's material, sized to its row of content.
Item {
  id: wing

  default property alias content: row.data
  required property var tint
  property real padding: Style.spacing.md

  implicitWidth: row.implicitWidth + padding * 2
  width: implicitWidth
  visible: row.implicitWidth > 0

  Behavior on implicitWidth { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

  Surface { anchors.fill: parent; tint: wing.tint }

  Row {
    id: row
    x: wing.padding
    height: parent.height
    spacing: 2
  }
}

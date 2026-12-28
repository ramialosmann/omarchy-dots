import QtQuick
import qs.Commons

// The material of the island and both wings: the album gradient (AlbumTint)
// inside a lit edge.
Item {
  id: root

  required property var tint

  component Fill: Rectangle {
    id: fill
    required property var colors
    anchors.fill: parent
    radius: Style.cornerRadius
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: fill.colors[0] }
      GradientStop { position: 0.25; color: fill.colors[1] }
      GradientStop { position: 0.5; color: fill.colors[2] }
      GradientStop { position: 0.75; color: fill.colors[3] }
      GradientStop { position: 1; color: fill.colors[4] }
    }
  }
  Fill { colors: root.tint.under }
  Fill { colors: root.tint.over; opacity: root.tint.mix }
  Edge {}
}

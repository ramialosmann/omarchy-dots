import QtQuick
import qs.Commons

// The edge of a floating surface: a hairline all round, lit along the top.
Rectangle {
  anchors.fill: parent
  radius: Style.cornerRadius
  color: "transparent"
  border.width: 1
  border.color: Util.alpha(Color.foreground, 0.10)
  Rectangle {
    x: parent.radius
    width: parent.width - x * 2
    height: 1
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: "transparent" }
      GradientStop { position: 0.5; color: Util.alpha(Color.foreground, 0.22) }
      GradientStop { position: 1; color: "transparent" }
    }
  }
}

import QtQuick
import qs.Commons

// The one material every widget uses: a dark floating pill with a hairline
// edge. Opaque enough to read on light and dark wallpapers alike.
Rectangle {
  radius: height / 2
  color: Util.alpha(Color.background, 0.88)
  border.width: 1
  border.color: Util.alpha(Color.foreground, 0.10)
}

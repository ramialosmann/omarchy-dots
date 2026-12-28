import QtQuick
import qs.Commons

// One Material Symbols Rounded glyph, named by its ligature ("wifi",
// "volume_up"). `filled` flips the font's FILL axis, the way macOS fills an
// active symbol.
Text {
  renderType: Text.CurveRendering
  property string name: ""
  property bool filled: false
  property real size: 18

  text: name
  color: Color.foreground
  font.family: "Material Symbols Rounded"
  font.pixelSize: size
  font.variableAxes: ({ "FILL": filled ? 1 : 0, "wght": 450, "opsz": Math.max(20, Math.min(48, size)) })
  verticalAlignment: Text.AlignVCenter
  horizontalAlignment: Text.AlignHCenter
}

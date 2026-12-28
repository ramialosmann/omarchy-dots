import QtQuick
import qs.Commons

// The bar's text. Icons keep their own fonts. Digits are fixed-width, so the
// clock and percentages don't shift as they change.
Text {
  renderType: Text.CurveRendering
  color: Color.foreground
  font.family: "Inter Variable"
  font.features: ({ "tnum": 1 })
  // Inter between its text and headline cuts: the text cut is spaced too loosely at these sizes.
  font.variableAxes: ({ "opsz": 22 })
}

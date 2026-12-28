pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Commons
import ".."

// Square analog clock: ticks sit on a square and each hand's length follows
// its angle, so the tips travel along the square's edges instead of a circle. The dial (ticks and numerals) is painted once and
// only repainted on resize or a theme change; the hands are plain rotating
// items, so each second costs a transform rather than a repaint.
Card {
  id: root

  property var cfg: ({})
  // The dial runs to the card's edge: it fills the whole card, whatever shape
  // the grid row gives it.
  padding: 6

  SystemClock {
    id: clock
    precision: SystemClock.Seconds
  }

  readonly property int hh: clock.date.getHours()
  readonly property int mm: clock.date.getMinutes()
  readonly property int ss: clock.date.getSeconds()

  // Minute and hour hands creep with the seconds, like a real movement,
  // instead of jumping once a minute.
  readonly property real secAngle: ss * 6
  readonly property real minAngle: mm * 6 + ss * 0.1
  readonly property real hourAngle: (hh % 12) * 30 + mm * 0.5

  Item {
    id: face
    width: parent.width
    height: parent.height
    implicitHeight: width

    readonly property real hw: width / 2
    readonly property real hh: height / 2
    readonly property real r: Math.min(hw, hh)

    // Distance from the centre to a rectangle of half-sides hx × hy along `deg`
    // (0 = 12 o'clock): the ray meets whichever edge it hits first.
    function toRect(hx, hy, deg) {
      var a = deg * Math.PI / 180, s = Math.abs(Math.sin(a)), c = Math.abs(Math.cos(a))
      return Math.min(s > 1e-6 ? hx / s : 1e9, c > 1e-6 ? hy / c : 1e9)
    }

    Canvas {
      id: dial
      anchors.fill: parent
      onWidthChanged: requestPaint()
      onCanvasSizeChanged: requestPaint()
      // A row can stretch the card after the first paint; repaint or the dial stays squashed.
      onHeightChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var cx = width / 2, cy = height / 2, r = Math.min(cx, cy)
        var fg = Color.foreground

        // Each tick is where its minute's ray meets the outer square, drawn
        // square-on to that edge so the marks line the sides like a ruler.
        for (var i = 0; i < 60; i++) {
          var deg = i * 6, a = deg * Math.PI / 180
          var major = i % 5 === 0
          var ex = face.hw - 3, ey = face.hh - 3
          var d = face.toRect(ex, ey, deg)
          var px = cx + Math.sin(a) * d, py = cy - Math.cos(a) * d
          var len = major ? 7 : 3
          var sa = Math.abs(Math.sin(a)), ca = Math.abs(Math.cos(a))
          var vertical = (ca > 1e-6 ? ey / ca : 1e9) <= (sa > 1e-6 ? ex / sa : 1e9)  // hits top/bottom edge
          var nx = vertical ? 0 : -Math.sign(Math.sin(a)) * len
          var ny = vertical ? Math.sign(Math.cos(a)) * len : 0
          ctx.beginPath()
          ctx.moveTo(px, py)
          ctx.lineTo(px + nx, py + ny)
          ctx.lineWidth = major ? 2 : 1
          ctx.lineCap = "round"
          ctx.strokeStyle = Qt.rgba(fg.r, fg.g, fg.b, major ? 0.6 : 0.22)
          ctx.stroke()
        }

        ctx.fillStyle = Qt.rgba(fg.r, fg.g, fg.b, 0.92)
        ctx.font = "600 " + Math.round(r * 0.19) + "px \"" + root.fontFamily + "\""
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        // Cardinal hours only; the major ticks mark the rest.
        var hours = [12, 3, 6, 9]
        for (var k = 0; k < hours.length; k++) {
          var n = hours[k]
          var an = n * Math.PI / 6, rn = face.toRect(face.hw - r * 0.3, face.hh - r * 0.3, n * 30)
          ctx.fillText(String(n), cx + Math.sin(an) * rn, cy - Math.cos(an) * rn)
        }
      }

      Connections {
        target: Color
        function onForegroundChanged() { dial.requestPaint() }
      }
      Connections {
        target: root
        function onFontFamilyChanged() { dial.requestPaint() }
      }
    }

    Text {
      renderType: Text.CurveRendering
      anchors.horizontalCenter: parent.horizontalCenter
      y: parent.height / 2 + face.r * 0.28
      text: root.hh < 12 ? "AM" : "PM"
      color: Util.alpha(Color.foreground, 0.5)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.letterSpacing: 1
    }

    // A hand is a full-face item rotating about its centre, with the visible
    // bar drawn from just behind the pivot out to `len`. Clockwise rotation
    // animation makes 59 -> 0 advance one step rather than spin backwards.
    component Hand: Item {
      id: hand
      property real angle: 0
      property real frac: 0           // fraction of the dial rectangle the tip runs along
      readonly property real len: face.toRect(face.hw * frac, face.hh * frac, rotation)
      property real tail: 0
      property real thickness: 3
      property color tint: Color.foreground
      property int duration: 0

      anchors.fill: parent
      rotation: angle
      Behavior on rotation {
        enabled: hand.duration > 0
        RotationAnimation {
          direction: RotationAnimation.Clockwise
          duration: hand.duration
          easing.type: Easing.OutCubic
        }
      }

      Rectangle {
        width: hand.thickness
        height: hand.len + hand.tail
        radius: width / 2
        color: hand.tint
        antialiasing: true
        x: parent.width / 2 - width / 2
        y: parent.height / 2 - hand.len
      }
    }

    Hand { angle: root.hourAngle;   frac: 0.5; tail: face.r * 0.08; thickness: 5; duration: 400 }
    Hand { angle: root.minAngle;    frac: 0.76; tail: face.r * 0.08; thickness: 3.5; duration: 400 }
    Hand { angle: root.secAngle;    frac: 0.86; tail: face.r * 0.18; thickness: 1.5
           tint: Color.accent; duration: 180 }

    Rectangle {
      anchors.centerIn: parent
      width: 9; height: 9; radius: 4.5
      color: Color.foreground
    }
    Rectangle {
      anchors.centerIn: parent
      width: 5; height: 5; radius: 2.5
      color: Color.accent
    }
  }
}

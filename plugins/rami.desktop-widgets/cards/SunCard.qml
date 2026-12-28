pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import ".."

// Sunrise, sunset, and where the day currently sits between them, drawn as
// an arc. Reuses the WeatherService payload — no second network call.
Card {
  id: root

  required property var service

  readonly property var daily: service.data ? service.data.daily : null
  readonly property bool ready: !!(daily && daily.sunrise && daily.sunrise.length > 0
    && daily.sunset && daily.sunset.length > 0)

  dimmed: !ready

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  // Open-Meteo returns wall-clock local times ("2026-08-30T06:10") in the
  // requested timezone, which is the machine's own — so parsing them without
  // a zone suffix is correct here.
  function parseLocal(s) {
    return s ? new Date(String(s)) : null
  }

  readonly property var sunrise: ready ? parseLocal(daily.sunrise[0]) : null
  readonly property var sunset: ready ? parseLocal(daily.sunset[0]) : null

  readonly property real progress: {
    if (!sunrise || !sunset) return 0
    var span = sunset.getTime() - sunrise.getTime()
    if (span <= 0) return 0
    var t = (clock.date.getTime() - sunrise.getTime()) / span
    return Math.max(0, Math.min(1, t))
  }

  readonly property bool daytime: {
    if (!sunrise || !sunset) return true
    var now = clock.date.getTime()
    return now >= sunrise.getTime() && now <= sunset.getTime()
  }

  // Qt.formatDateTime, not toLocaleString with an options object — QML has
  // no Intl and silently rejects that form.
  function hhmm(d) {
    return d && !isNaN(d.getTime()) ? Qt.formatDateTime(d, "h:mm AP") : "—"
  }

  ColumnLayout {
    width: parent.width
    spacing: Style.spacing.sm

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.spacing.sm

      Text {
        renderType: Text.CurveRendering
        Layout.fillWidth: true
        text: root.daytime ? "SUNSET" : "SUNRISE"
        color: Util.alpha(Color.foreground, 0.62)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.letterSpacing: 1.2
      }

      Text {
        renderType: Text.CurveRendering
        text: root.daytime ? "☀" : "☾"
        color: Color.accent
        font.pixelSize: Style.font.iconSmall
      }
    }

    Text {
      renderType: Text.CurveRendering
      text: root.daytime ? root.hhmm(root.sunset) : root.hhmm(root.sunrise)
      color: Color.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.display
      font.weight: Font.DemiBold
    }

    // The arc: a half-sine from sunrise to sunset with a marker riding it.
    Item {
      id: arc
      Layout.fillWidth: true
      Layout.preferredHeight: 46

      readonly property real inset: 6
      readonly property real usableWidth: width - inset * 2
      readonly property real horizonY: height - 12

      Canvas {
        id: sunCanvas
        anchors.fill: parent
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var steps = 48
          var amp = arc.horizonY - 4

          function pointAt(t) {
            return {
              x: arc.inset + arc.usableWidth * t,
              y: arc.horizonY - Math.sin(t * Math.PI) * amp
            }
          }

          // Full day path, faint.
          ctx.beginPath()
          for (var i = 0; i <= steps; i++) {
            var p = pointAt(i / steps)
            if (i === 0) ctx.moveTo(p.x, p.y); else ctx.lineTo(p.x, p.y)
          }
          ctx.strokeStyle = Qt.rgba(Color.foreground.r, Color.foreground.g,
                                    Color.foreground.b, 0.22)
          ctx.lineWidth = 1.5
          ctx.stroke()

          // Elapsed portion, in the accent colour.
          ctx.beginPath()
          var done = Math.max(1, Math.round(steps * root.progress))
          for (var j = 0; j <= done; j++) {
            var q = pointAt(j / steps)
            if (j === 0) ctx.moveTo(q.x, q.y); else ctx.lineTo(q.x, q.y)
          }
          ctx.strokeStyle = Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.9)
          ctx.lineWidth = 2
          ctx.stroke()

          // Horizon line.
          ctx.beginPath()
          ctx.moveTo(0, arc.horizonY)
          ctx.lineTo(arc.width, arc.horizonY)
          ctx.strokeStyle = Qt.rgba(Color.foreground.r, Color.foreground.g,
                                    Color.foreground.b, 0.14)
          ctx.lineWidth = 1
          ctx.stroke()
        }

        // Repaint whenever anything it draws from moves.
        Connections {
          target: root
          function onProgressChanged() { sunCanvas.requestPaint() }
        }
        Connections {
          target: Color
          function onAccentChanged() { sunCanvas.requestPaint() }
          function onForegroundChanged() { sunCanvas.requestPaint() }
        }
      }

      Rectangle {
        width: 8
        height: 8
        radius: 4
        color: Color.accent
        visible: root.ready && root.daytime
        x: arc.inset + arc.usableWidth * root.progress - width / 2
        y: arc.horizonY - Math.sin(root.progress * Math.PI) * (arc.horizonY - 4) - height / 2
      }
    }

    RowLayout {
      Layout.fillWidth: true

      Text {
        renderType: Text.CurveRendering
        text: root.hhmm(root.sunrise)
        color: Util.alpha(Color.foreground, 0.55)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }

      Item { Layout.fillWidth: true }

      Text {
        renderType: Text.CurveRendering
        text: root.hhmm(root.sunset)
        color: Util.alpha(Color.foreground, 0.55)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }
}

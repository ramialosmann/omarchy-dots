pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons
import ".."

// Current conditions in a capsule: glyph and temperature, condition, high/low.
Card {
  id: root

  required property var cfg
  required property var service

  surface: false
  padding: 0
  implicitHeight: 112

  readonly property var current: service.data ? service.data.current : null
  readonly property var daily: service.data ? service.data.daily : null
  readonly property bool ready: !!(current && daily && daily.temperature_2m_max)

  dimmed: !ready || service.stale

  // WMO weather codes -> Material Symbols.
  function describe(code, isDay) {
    var c = Number(code)
    if (c === 0) return { label: "Clear", icon: isDay ? "clear_day" : "clear_night" }
    if (c <= 2) return { label: "Partly cloudy", icon: isDay ? "partly_cloudy_day" : "partly_cloudy_night" }
    if (c === 3) return { label: "Overcast", icon: "cloud" }
    if (c <= 48) return { label: "Fog", icon: "foggy" }
    if (c <= 67) return { label: c <= 57 ? "Drizzle" : "Rain", icon: "rainy" }
    if (c <= 77) return { label: "Snow", icon: "weather_snowy" }
    if (c <= 82) return { label: "Showers", icon: "rainy" }
    if (c <= 86) return { label: "Snow showers", icon: "weather_snowy" }
    return { label: "Thunderstorm", icon: "thunderstorm" }
  }

  readonly property var condition: ready
    ? describe(current.weather_code, current.is_day === 1)
    : { label: "—", icon: "cloud" }

  function degrees(v) {
    return v === undefined || v === null ? "—" : Math.round(v) + "°"
  }

  Capsule {
    width: parent.width
    height: 112

    Column {
      anchors.centerIn: parent
      spacing: 2

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6

        Text {
          anchors.verticalCenter: parent.verticalCenter
          renderType: Text.CurveRendering
          text: root.condition.icon
          color: Color.accent
          font.family: "Material Symbols Rounded"
          font.pixelSize: 24
          font.variableAxes: ({ "FILL": 1, "wght": 500, "opsz": 24 })
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          renderType: Text.CurveRendering
          text: root.ready ? root.degrees(root.current.temperature_2m) : "—"
          color: Color.foreground
          font.family: root.fontFamily
          font.pixelSize: 34
          font.weight: Font.Black
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        renderType: Text.CurveRendering
        textFormat: Text.PlainText
        text: root.condition.label
        color: Util.alpha(Color.foreground, 0.85)
        font.family: root.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        renderType: Text.CurveRendering
        text: root.ready ? "H " + root.degrees(root.daily.temperature_2m_max[0])
          + "  L " + root.degrees(root.daily.temperature_2m_min[0]) : ""
        color: Util.alpha(Color.foreground, 0.45)
        font.family: root.fontFamily
        font.pixelSize: 11
        font.weight: Font.Bold
      }
    }
  }
}

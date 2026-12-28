pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs.Commons
import ".."

// One chip per device: glyph, name, a tiny level bar and the percentage.
// As wide as their text and flowing across the column, like the todo pills.
Card {
  id: root

  property var devices: []

  surface: false
  padding: 0
  active: devices.length > 0
  implicitHeight: col.implicitHeight

  function glyph(d) {
    if (d.state === UPowerDeviceState.Charging) return "bolt"
    switch (d.type) {
      case UPowerDeviceType.Headset:
      case UPowerDeviceType.Headphones: return "headphones"
      case UPowerDeviceType.Mouse: return "mouse"
      case UPowerDeviceType.Keyboard: return "keyboard"
      case UPowerDeviceType.Phone: return "smartphone"
    }
    return d.isLaptopBattery ? "laptop_chromebook" : "battery_full"
  }

  // shortcut: tidies the model names seen so far ("AULA-F75 5.0 KB", "X11mouse1");
  // extend the patterns if another device reports something odd.
  function name(d) {
    if (d.isLaptopBattery) return "This laptop"
    var m = String(d.model || "").replace(/\s+\d+(\.\d+)?\s*(KB|MS)?$/i, "").trim()
    if (m === "" || /^X11/i.test(m)) {
      switch (d.type) {
        case UPowerDeviceType.Mouse: return "Mouse"
        case UPowerDeviceType.Keyboard: return "Keyboard"
        case UPowerDeviceType.Headset:
        case UPowerDeviceType.Headphones: return "Headphones"
      }
      return "Device"
    }
    return m
  }

  Flow {
    id: col
    width: parent.width
    spacing: 8

    Repeater {
      model: root.devices

      Capsule {
        id: chip
        required property var modelData
        readonly property int percent: Math.round(Number(modelData.percentage || 0) * 100)
        readonly property bool charging: modelData.state === UPowerDeviceState.Charging
        readonly property color level: percent <= 20 && !charging ? Color.urgent : Color.accent

        height: 42
        width: line.implicitWidth + 36

        Row {
          id: line
          anchors.centerIn: parent
          spacing: 10

          Text {
            anchors.verticalCenter: parent.verticalCenter
            renderType: Text.CurveRendering
            text: root.glyph(chip.modelData)
            color: chip.charging ? Color.accent : Util.alpha(Color.foreground, 0.85)
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            font.variableAxes: ({ "FILL": 1, "wght": 500, "opsz": 20 })
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            renderType: Text.CurveRendering
            textFormat: Text.PlainText
            text: root.name(chip.modelData)
            color: Color.foreground
            font.family: root.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
          }
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 6
            radius: 3
            color: Util.alpha(Color.foreground, 0.14)
            Rectangle {
              width: Math.max(parent.height, parent.width * chip.percent / 100)
              height: parent.height
              radius: parent.radius
              color: chip.level
            }
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            renderType: Text.CurveRendering
            text: chip.percent + "%"
            color: Color.foreground
            font.family: root.fontFamily
            font.pixelSize: 13
            font.weight: Font.ExtraBold
            font.features: { "tnum": 1 }
          }
        }
      }
    }
  }
}

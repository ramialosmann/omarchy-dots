pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Commons
import ".."

// The time, large and heavy, in one capsule across the column. The date has
// its own capsule beside the weather. Same material as the todo/mail pills.
//
// No second timezone: QML's engine ships no Intl, so a named IANA zone cannot
// be converted — see README.
Card {
  id: root

  required property var cfg

  surface: false
  padding: 0
  implicitHeight: 112

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  readonly property bool h24: !!(cfg && cfg.format24h)

  Capsule {
    width: parent.width
    height: 112

    Row {
      id: row
      anchors.centerIn: parent
      spacing: 18

      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Text {
          id: time
          renderType: Text.CurveRendering
          text: Qt.formatTime(clock.date, root.h24 ? "HH:mm" : "h:mm")
          color: Color.foreground
          font.family: root.fontFamily
          font.pixelSize: 64
          font.weight: Font.Black
          font.letterSpacing: -1.5
          font.features: { "tnum": 1 }
        }
        Text {
          visible: !root.h24
          anchors.baseline: time.baseline
          renderType: Text.CurveRendering
          text: Qt.formatTime(clock.date, "AP")
          color: Color.accent
          font.family: root.fontFamily
          font.pixelSize: 17
          font.weight: Font.ExtraBold
          font.letterSpacing: 1
        }
      }
    }
  }
}

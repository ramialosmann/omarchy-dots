pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Commons
import ".."

// Today as a capsule: the date large, weekday (accent) and month beside it.
Card {
  id: root

  property var cfg: ({})

  surface: false
  padding: 0
  implicitHeight: 112

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  Capsule {
    width: parent.width
    height: 112

    Row {
      anchors.centerIn: parent
      spacing: 10

      Text {
        id: num
        anchors.verticalCenter: parent.verticalCenter
        renderType: Text.CurveRendering
        text: clock.date.getDate()
        color: Color.foreground
        font.family: root.fontFamily
        font.pixelSize: 46
        font.weight: Font.Black
        font.letterSpacing: -1
        font.features: { "tnum": 1 }
      }

      Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Text {
          renderType: Text.CurveRendering
          text: Qt.formatDate(clock.date, "ddd").toUpperCase()
          color: Color.accent
          font.family: root.fontFamily
          font.pixelSize: 13
          font.weight: Font.ExtraBold
          font.letterSpacing: 1.5
        }
        Text {
          renderType: Text.CurveRendering
          text: Qt.formatDate(clock.date, "MMM").toUpperCase()
          color: Util.alpha(Color.foreground, 0.5)
          font.family: root.fontFamily
          font.pixelSize: 12
          font.weight: Font.Bold
          font.letterSpacing: 1.5
        }
      }
    }
  }
}

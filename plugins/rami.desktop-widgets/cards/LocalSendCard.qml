pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons
import ".."

// LocalSend launcher. Shows whether LocalSend is running — i.e. whether
// phones and laptops on the network can send to this machine right now —
// and opens it on click (focusing the existing window if it is already up).
Card {
  id: root

  property bool running: false
  property bool hovered: false

  // pgrep every few seconds, only while the card is on screen. LocalSend
  // often lives in the tray, so "running" means reachable, not "window open".
  Process {
    id: probe
    command: ["pgrep", "-x", "localsend"]
    onExited: function(code) { root.running = code === 0 }
  }

  Timer {
    interval: 4000
    repeat: true
    running: root.visible
    triggeredOnStart: true
    onTriggered: if (!probe.running) probe.running = true
  }

  // Re-check shortly after a click so the status catches up with the launch.
  Timer {
    id: recheck
    interval: 1500
    onTriggered: if (!probe.running) probe.running = true
  }

  function open() {
    Quickshell.execDetached(["omarchy-launch-or-focus", "localsend"])
    recheck.restart()
  }

  surface: false
  padding: 0
  implicitHeight: 46

  ThemePalette { id: pal }

  Rectangle {
    id: cap
    anchors.right: parent.right
    width: line.implicitWidth + 30
    height: 46
    radius: height / 2
    color: root.hovered ? Util.alpha(Color.background, 0.92) : Util.alpha(Color.background, 0.88)
    border.width: 1
    border.color: Util.alpha(Color.foreground, root.hovered ? 0.18 : 0.10)
    scale: area.pressed ? 0.96 : 1.0
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Row {
      id: line
      anchors.verticalCenter: parent.verticalCenter
      x: 8
      spacing: 10

      Item {
        width: 30
        height: 30
        anchors.verticalCenter: parent.verticalCenter

        Image {
          id: icon
          anchors.fill: parent
          source: "file:///usr/share/icons/hicolor/512x512/apps/localsend.png"
          sourceSize.width: 64
          sourceSize.height: 64
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          visible: false
        }
        MultiEffect {
          anchors.fill: parent
          source: icon
          maskEnabled: true
          maskSource: iconMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 1.0
        }
        Rectangle {
          id: iconMask
          anchors.fill: parent
          radius: width / 2
          visible: false
          layer.enabled: true
        }
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        renderType: Text.CurveRendering
        text: "LocalSend"
        color: Color.foreground
        font.family: root.fontFamily
        font.pixelSize: 14
        font.weight: Font.Bold
      }

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: root.running ? pal.green : Util.alpha(Color.foreground, 0.3)
        Behavior on color { ColorAnimation { duration: 250 } }
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        renderType: Text.CurveRendering
        text: root.running ? "Ready" : "Off"
        color: Util.alpha(Color.foreground, 0.55)
        font.family: root.fontFamily
        font.pixelSize: 12
        font.weight: Font.DemiBold
      }
    }
  }

  MouseArea {
    id: area
    anchors.fill: cap
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: root.hovered = true
    onExited: root.hovered = false
    onClicked: root.open()
  }
}

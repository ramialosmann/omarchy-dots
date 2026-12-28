import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.Commons

// Tray icons of apps living in the background (Discord, Slack…). Left click
// activates the app, middle click its secondary action, right click asks the
// bar to show the app's menu.
Row {
  id: tray

  signal menuRequested(var item)

  readonly property var items: (SystemTray.items ? SystemTray.items.values : [])
    .filter(function(i) { return i.status !== Status.Passive })

  visible: items.length > 0
  spacing: 8
  leftPadding: Style.spacing.md

  Repeater {
    model: tray.items
    Item {
      id: slot
      required property var modelData
      width: 18
      height: tray.height
      // Decode big and mipmap down: the icon provider hands back the nearest small file otherwise.
      Image { anchors.centerIn: parent; width: 16; height: 16; sourceSize: Qt.size(64, 64); mipmap: true; smooth: true; source: slot.modelData.icon }
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(m) {
          if (m.button === Qt.RightButton || slot.modelData.onlyMenu) tray.menuRequested(slot.modelData)
          else if (m.button === Qt.MiddleButton) slot.modelData.secondaryActivate()
          else slot.modelData.activate()
        }
      }
    }
  }
}

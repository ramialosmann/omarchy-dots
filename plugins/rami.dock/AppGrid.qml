import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Spotlight: one search bar in the middle of the screen, the apps that match
// under it as you type. Keyboard only.
Item {
  id: root

  property var appLibrary: null
  property var dock: null

  property bool opened: false
  // The app waiting on the user to confirm uninstalling it.
  property var uninstallEntry: null
  property int selectedIndex: 0
  property var apps: []

  readonly property var selectedEntry: root.apps[root.selectedIndex] || null
  readonly property int maxRows: 7
  readonly property int barHeight: Style.space(56)
  readonly property int rowHeight: Style.space(46)
  readonly property int hintHeight: Style.space(32)
  readonly property int inset: Style.spacing.md

  function open() {
    input.text = ""
    root.rebuild()
    if (root.appLibrary) root.appLibrary.refreshIcons()
    root.opened = true
    Qt.callLater(function() { input.forceActiveFocus() })
  }

  function close() {
    root.opened = false
    root.uninstallEntry = null
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function rebuild() {
    var query = input.text.trim()
    root.apps = query && root.appLibrary ? root.appLibrary.sortedEntries(query).map(function(row) { return row.entry }) : []
    root.selectedIndex = 0
    list.positionViewAtBeginning()
  }

  function select(delta) {
    root.selectedIndex = Math.max(0, Math.min(root.apps.length - 1, root.selectedIndex + delta))
    list.positionViewAtIndex(root.selectedIndex, ListView.Contain)
  }

  function launch(entry) {
    if (!entry) return
    root.close()
    if (root.dock) root.dock.launchEntry(entry)
    else if (root.appLibrary) root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
  }

  function isPinned(entry) {
    return !!entry && !!root.dock && root.dock.isPinned(String(entry.id || ""))
  }

  function togglePin(entry) {
    if (entry && root.dock) root.dock.setPinned(String(entry.id || ""), !root.isPinned(entry))
  }

  function requestUninstall(entry) {
    if (!entry) return
    uninstallConfirm.selectedIndex = 1
    root.uninstallEntry = entry
  }

  function confirmUninstall() {
    var entry = root.uninstallEntry
    root.close()
    if (entry && root.appLibrary) root.appLibrary.remove(entry.id, root.appLibrary.entryName(entry))
  }

  Connections {
    target: root.appLibrary
    function onAppsChanged() { if (root.opened) root.rebuild() }
  }

  component Label: Text {
    textFormat: Text.PlainText
    renderType: Text.CurveRendering
    color: Commons.Color.menu.text
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-dock-apps"

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    BorderSurface {
      id: card
      // The bar stays put while the results open under it.
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.round(parent.height * 0.24)
      width: Math.min(parent.width - Style.gapsOut * 4, Style.space(620))
      height: root.barHeight + (input.text.trim() ? results.height : 0)
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Style.normalBorderWidth)

      MouseArea { anchors.fill: parent }

      Text {
        id: glass
        x: Style.spacing.xxl
        height: root.barHeight
        verticalAlignment: Text.AlignVCenter
        renderType: Text.CurveRendering
        text: "search"
        color: Commons.Color.menu.text
        opacity: 0.6
        font.family: "Material Symbols Rounded"
        font.pixelSize: Style.space(24)
      }

      FilterInput {
        id: input
        anchors.left: glass.right
        anchors.right: parent.right
        anchors.leftMargin: Style.spacing.lg
        anchors.rightMargin: Style.spacing.xxl
        height: root.barHeight
        verticalAlignment: Text.AlignVCenter
        color: Commons.Color.menu.text
        font.family: Style.font.menuFamily
        font.pixelSize: Style.space(21)
        keyHandler: keys
        onTextEdited: root.rebuild()

        Label {
          anchors.verticalCenter: parent.verticalCenter
          visible: !input.text && !input.preeditText
          text: Commons.I18n.t("dock.searchApps")
          opacity: 0.45
          font: input.font
        }
      }

      Item {
        id: keys
        Keys.onPressed: function(event) {
          if (root.uninstallEntry) {
            uninstallConfirm.handleKey(event)
            event.accepted = true
            return
          }
          var ctrl = event.modifiers & Qt.ControlModifier
          if (event.key === Qt.Key_Escape) {
            if (input.text) { input.text = ""; root.rebuild() }
            else root.close()
          } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) root.select(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) root.select(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.launch(root.selectedEntry)
          else if (ctrl && event.key === Qt.Key_D) root.togglePin(root.selectedEntry)
          else if (event.key === Qt.Key_Delete) root.requestUninstall(root.selectedEntry)
          else return
          event.accepted = true
        }
      }

      Column {
        id: results
        visible: input.text.trim() !== ""
        y: root.barHeight
        width: parent.width

        Rectangle { width: parent.width; height: 1; color: Util.alpha(Commons.Color.menu.text, 0.10) }
        Item { width: 1; height: root.inset }

        ListView {
          id: list
          x: root.inset
          width: parent.width - root.inset * 2
          height: Math.min(root.apps.length, root.maxRows) * root.rowHeight
          model: root.apps
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          delegate: Rectangle {
            id: row
            required property int index
            required property var modelData
            readonly property bool selected: index === root.selectedIndex

            width: list.width
            height: root.rowHeight
            radius: Style.cornerRadius
            color: selected ? Commons.Color.menu.selectedBackground : "transparent"

            Image {
              id: icon
              x: Style.spacing.lg
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(30)
              height: width
              sourceSize: Qt.size(width * 2, width * 2)
              source: root.appLibrary ? root.appLibrary.iconSource(row.modelData.icon) : ""
              fillMode: Image.PreserveAspectFit
              mipmap: true
            }

            Label {
              id: name
              anchors.left: icon.right
              anchors.leftMargin: Style.spacing.lg
              anchors.verticalCenter: parent.verticalCenter
              width: Math.min(implicitWidth, row.width * 0.6)
              text: root.appLibrary ? root.appLibrary.entryName(row.modelData) : ""
              font.pixelSize: Style.font.title
            }

            Label {
              anchors.left: name.right
              anchors.right: parent.right
              anchors.margins: Style.spacing.lg
              anchors.verticalCenter: parent.verticalCenter
              horizontalAlignment: Text.AlignRight
              readonly property string kind: root.appLibrary ? root.appLibrary.entrySubtext(row.modelData) : ""
              text: kind === name.text ? "" : kind
              opacity: 0.5
            }

            MouseArea {
              anchors.fill: parent
              onClicked: root.launch(row.modelData)
            }
          }
        }

        Label {
          visible: root.apps.length === 0
          x: Style.spacing.xxl
          width: parent.width - x * 2
          height: root.rowHeight
          verticalAlignment: Text.AlignVCenter
          text: Commons.I18n.t("dock.noAppsMatch").arg(input.text)
          opacity: 0.6
        }

        Label {
          visible: root.apps.length > 0
          width: parent.width - root.inset - Style.spacing.lg
          height: root.hintHeight
          horizontalAlignment: Text.AlignRight
          verticalAlignment: Text.AlignVCenter
          text: "Enter " + Commons.I18n.t("dock.open")
            + "      Ctrl D " + Commons.I18n.t(root.isPinned(root.selectedEntry) ? "dock.removeFromDock" : "dock.keepInDock")
            + "      Del " + Commons.I18n.t("dock.uninstall")
          opacity: 0.45
          font.pixelSize: Style.font.caption
        }
        Item { width: 1; height: root.apps.length > 0 ? 0 : root.inset }
      }
    }

    ConfirmDialog {
      id: uninstallConfirm
      anchors.fill: parent
      opened: !!root.uninstallEntry
      message: Commons.I18n.t("common.uninstallConfirm").arg(root.uninstallEntry && root.appLibrary ? root.appLibrary.entryName(root.uninstallEntry) : "")
      confirmText: Commons.I18n.t("common.uninstall")
      background: Commons.Color.menu.background
      foreground: Commons.Color.menu.text
      scrim: Commons.Color.menu.scrim
      selectedBackground: Commons.Color.menu.selectedBackground
      selectedText: Commons.Color.menu.selectedText
      fontFamily: Style.font.menuFamily
      onCanceled: root.uninstallEntry = null
      onConfirmed: root.confirmUninstall()
    }
  }
}

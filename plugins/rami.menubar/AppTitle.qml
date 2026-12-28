import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons

// The frontmost app's name in bold, the way macOS heads its menu bar. Empty on
// a bare workspace.
Item {
  id: root

  property var bar: null

  readonly property string appId: ToplevelManager.activeToplevel ? String(ToplevelManager.activeToplevel.appId || "") : ""
  readonly property var entry: appId !== "" && typeof DesktopEntries.heuristicLookup === "function" ? DesktopEntries.heuristicLookup(appId) : null
  // "org.localsend.localsend_app" -> "Localsend app" when no desktop entry matches.
  function pretty(id) {
    var s = id.split(".").pop().replace(/[-_]+/g, " ")
    return s.charAt(0).toUpperCase() + s.slice(1)
  }
  readonly property string title: appId === "" ? "" : (entry && entry.name ? entry.name : pretty(appId))

  visible: title !== ""
  implicitWidth: visible ? label.width + Style.spacing.md * 2 : 0
  implicitHeight: bar ? bar.barSize : Style.bar.sizeHorizontal

  Label {
    id: label
    anchors.verticalCenter: parent.verticalCenter
    x: Style.spacing.md
    width: Math.min(implicitWidth, 240)
    text: root.title
    elide: Text.ElideRight
    color: root.bar ? root.bar.barForeground : Color.bar.text
    font.pixelSize: Style.font.body
    font.weight: Font.DemiBold
  }
}

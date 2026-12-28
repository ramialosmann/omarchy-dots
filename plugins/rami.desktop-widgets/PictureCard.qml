pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// A card whose face is a picture drawn by the Skia renderer. A feed (feeds/*.qml)
// extends this with the data: it sets `kind` and `payload`, and handles `tapped`.
// The frame is larger than the card by `bleed` on every side, for shadows.
Item {
  id: card

  required property var renderer
  required property string kind
  property string rid: kind             // unique per screen, set by the host
  property var payload: ({})
  property bool active: true
  property var frame: null

  signal tapped(string name)
  signal rightTapped(string name)

  // The window's real scale (1.25 on the laptop), so text lands on device pixels.
  readonly property real density: QsWindow.window ? QsWindow.window.devicePixelRatio : 1

  implicitHeight: frame ? frame.h : 1

  // A change in data, theme, width or scale changes this string; an identical
  // string is not a change, so nothing is re-sent.
  readonly property string req: (renderer && renderer.alive && active && width > 0)
    ? JSON.stringify({ id: rid, kind: kind, w: Math.round(width), scale: density,
                       theme: renderer.theme, data: payload })
    : ""
  onReqChanged: if (req !== "") renderer.send(req)

  Connections {
    target: card.renderer
    function onFrame(id, f) { if (id === card.rid) card.frame = f }
  }

  Image {
    visible: card.frame !== null
    x: card.frame ? -card.frame.bleed : 0
    y: x
    width: card.frame ? card.frame.w + 2 * card.frame.bleed : 0
    height: card.frame ? card.frame.h + 2 * card.frame.bleed : 0
    source: card.frame ? "file://" + card.frame.image : ""
    cache: false          // every frame has a new name; do not keep old ones
    smooth: true
  }

  function hit(x, y) {
    var rs = card.frame ? card.frame.regions : []
    for (var i = rs.length - 1; i >= 0; i--) {
      var r = rs[i]
      if (x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h) return String(r.name)
    }
    return ""
  }

  MouseArea {
    anchors.fill: parent
    enabled: !!(card.frame && card.frame.regions.length > 0)
    hoverEnabled: enabled
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: card.hit(mouseX, mouseY) !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: function(m) {
      var name = card.hit(m.x, m.y)
      if (name === "") return
      if (m.button === Qt.RightButton) card.rightTapped(name)
      else card.tapped(name)
    }
  }
}

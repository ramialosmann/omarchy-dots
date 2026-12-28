pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons

// Shared chrome for every widget card. Colours come from the theme
// singletons, so switching Omarchy themes recolours the cards live — a card
// should never hardcode a colour. Solid surface, no glass.
Rectangle {
  id: card

  default property alias content: body.data
  // The one inset every card uses — as padding, or, for full-bleed cards
  // (photo, now-playing), as the margin of the content laid over the bleed.
  readonly property int inset: Math.round(Style.spacing.xxl * 1.5)
  property int padding: inset

  // Every card inherits this, so the whole grid restyles from one config key.
  // Icon glyphs deliberately keep the system font — they are Nerd Font
  // codepoints that a text face like Inter does not carry.
  property string fontFamily: Style.font.family

  // Surface alpha. Themes built around blur (event-horizon) want this well
  // below 1 so the compositor's blur shows through; a flat theme wants 1.
  // Only meaningful alongside the Hyprland layerrule that blurs this
  // surface's namespace — see README.
  property real surfaceOpacity: 0.45
  property bool dimmed: false          // set while data is stale or missing

  // A card that sets this false is dropped from the grid entirely. QtQuick
  // Layouts skip invisible items, so the cell closes up rather than leaving
  // a hole — that is what lets the now-playing card come and go cleanly.
  property bool active: true

  // Whole pixels: the grid snaps rows to integers, so a fractional height here
  // made the column taller than its window asked for, clipping the last card.
  implicitHeight: Math.ceil(body.implicitHeight + padding * 2)

  // Match Hyprland's decoration:rounding exactly, which Style.cornerRadius
  // mirrors — the cards should read as the same material as the windows.
  radius: Style.cornerRadius > 0 ? Style.cornerRadius : 20
  // false: no tile behind the content — shape widgets draw their own form.
  property bool surface: true
  color: surface ? Util.alpha(Color.background, card.surfaceOpacity) : "transparent"
  border.width: surface ? 1 : 0
  border.color: Util.alpha(Color.foreground, card.surfaceOpacity < 0.95 ? 0.16 : 0.10)

  opacity: dimmed ? 0.55 : 1.0
  Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

  Item {
    id: body
    anchors.fill: parent
    anchors.margins: card.padding

    // The children's *implicit* heights, deliberately not childrenRect.height.
    // A card whose content anchors-fill this item so it can push something to
    // the bottom would otherwise feed its own stretched height back into the
    // card's implicitHeight, and the two would chase each other in a loop.
    implicitHeight: {
      var h = 0
      for (var i = 0; i < children.length; i++) {
        h = Math.max(h, children[i].implicitHeight)
      }
      return h
    }
  }
}

pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.Ui
import qs.Commons
import Quickshell.Services.UPower
import "cards"
import "feeds"

// One small layer-shell window per group of cards, each sized to its cards.
//
// This used to be a single transparent surface covering the whole output.
// That cost a full-screen, double-buffered pixel buffer (~16 MB), and made
// Hyprland recomposite the entire screen on every widget update. A window per
// group costs only the card area and redraws only it.
Scope {
  id: panel

  property var screen: null
  required property var cfg
  // Services are null when no configured card uses them.
  property var weather: null
  property var claude: null
  // The Skia renderer (Renderer.qml). Kinds listed in cfg.skia are drawn by it;
  // everything else, and everything while it is down, uses the QML cards below.
  property var renderer: null
  // The timer's countdown (TimerState.qml), owned by the service so it outlives the cards.
  property var countdown: null

  function skia(kind) {
    var id = kind === "battery" ? "batteries" : kind
    return !!(renderer && renderer.alive && !renderer.broken[kind]
      && Array.isArray(cfg.skia) && cfg.skia.indexOf(id) !== -1)
  }
  function rid(kind) { return (screen ? screen.name : "") + "/" + kind }

  // Transparent border around each group so picture cards' shadows are not
  // clipped at the window edge. Taken out of the margins, so nothing moves.
  readonly property int bleed: 28

  // An empty input region: a window using it lets every click through.
  Region { id: noInput }

  // Falls back to the Omarchy font when config names nothing.
  readonly property string fontFamily: (cfg.font && cfg.font.family)
    ? String(cfg.font.family) : Style.font.family

  property int wallLuma: 0
  readonly property real baseOpacity: cfg.cardOpacity === undefined
    ? 0.28 : Math.max(0, Math.min(1, Number(cfg.cardOpacity)))
  // Glass on dark wallpapers, near-solid on light ones: cardOpacity up to luma 100,
  // ramping to 0.85 at luma 200 (enough for readable text over white).
  readonly property real cardOpacity: Math.max(baseOpacity,
    baseOpacity + (0.85 - baseOpacity) * Math.max(0, Math.min(1, (wallLuma - 100) / 100)))

  readonly property var interactiveKinds: ["nowplaying", "localsend", "todo", "mail", "timer", "gallery"]

  // The top-level config is the first group — unchanged from before groups
  // existed. `groups` adds more, each anchored on its own; anything a group
  // leaves out (columns, cardWidth, gap, margin, spans) falls back to the
  // top level.
  readonly property var groups: {
    var main = {
      anchor: cfg.anchor, columns: cfg.columns, cards: cfg.cards,
      spans: cfg.spans, margin: cfg.margin, cardWidth: cfg.cardWidth, gap: cfg.gap
    }
    var out = [main]
    var extra = Array.isArray(cfg.groups) ? cfg.groups : []
    for (var i = 0; i < extra.length; i++) {
      var g = extra[i] || {}
      out.push({
        anchor: g.anchor || "top-right",
        columns: g.columns !== undefined ? g.columns : cfg.columns,
        cards: g.cards || [],
        spans: g.spans || cfg.spans,
        margin: g.margin || cfg.margin,
        cardWidth: g.cardWidth || cfg.cardWidth,
        gap: g.gap !== undefined ? g.gap : cfg.gap
      })
    }
    return out
  }

  // How many columns a card occupies in a group. config spans override.
  function spanFor(id, group) {
    var cols = Math.max(1, Number(group.columns) || 2)
    var overrides = group.spans || ({})
    if (overrides[id] !== undefined) {
      return Math.max(1, Math.min(cols, Number(overrides[id])))
    }
    var wide = ["clock", "nowplaying", "localsend", "battery", "todo", "mail"]
    return wide.indexOf(id) !== -1 ? Math.min(2, cols) : 1
  }

  // Devices that get a battery card. The laptop battery must be present;
  // peripherals only need a real reading, because BlueZ headsets expose no
  // `present` field at all — filtering on it would hide them.
  readonly property var batteryDevices: {
    var all = UPower.devices ? UPower.devices.values : []
    var out = []
    for (var i = 0; i < all.length; i++) {
      var d = all[i]
      if (!d || d === UPower.displayDevice) continue
      if (d.type === UPowerDeviceType.LinePower) continue
      if (d.isLaptopBattery) {
        if (d.isPresent) out.push(d)
        continue
      }
      if (Number(d.percentage || 0) > 0) out.push(d)
    }
    // Laptop first, like the iPhone slot in Apple's Batteries widget.
    out.sort(function(a, b) {
      if (a.isLaptopBattery !== b.isLaptopBattery) return a.isLaptopBattery ? -1 : 1
      return String(a.model || "").localeCompare(String(b.model || ""))
    })
    return out
  }

  Variants {
    model: panel.groups

    PanelWindow {
      id: win
      required property var modelData

      readonly property var group: modelData
      readonly property string anchorName: String(group.anchor || "top-left")
      readonly property bool atTop: anchorName.indexOf("top") === 0
      readonly property bool atLeft: anchorName.indexOf("left") >= 0
      readonly property int columns: Math.max(1, Number(group.columns) || 2)
      readonly property real cardWidth: Number(group.cardWidth) || 190
      readonly property real gap: group.gap !== undefined ? Number(group.gap) : 12
      readonly property var margin: group.margin || ({ x: 24, y: 24 })
      readonly property int pad: Math.max(0, Math.min(panel.bleed, margin.x, margin.y))

      readonly property bool interactive: {
        var ids = group.cards || []
        for (var i = 0; i < ids.length; i++) {
          if (panel.interactiveKinds.indexOf(String(ids[i])) !== -1) return true
        }
        return false
      }

      screen: panel.screen
      color: "transparent"
      surfaceFormat.opaque: false

      anchors {
        top: win.atTop
        bottom: !win.atTop
        left: win.atLeft
        right: !win.atLeft
      }
      margins {
        top: win.atTop ? win.margin.y - win.pad : 0
        bottom: win.atTop ? 0 : win.margin.y - win.pad
        left: win.atLeft ? win.margin.x - win.pad : 0
        right: win.atLeft ? 0 : win.margin.x - win.pad
      }

      implicitWidth: grid.width + 2 * win.pad
      // A little slack below the grid so rounding can never clip the last card.
      implicitHeight: Math.max(1, Math.ceil(grid.implicitHeight) + 2) + 2 * win.pad

      // Above the wallpaper on Background, below any real window.
      WlrLayershell.namespace: "rami-desktop-widgets"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      // Normal + a zero zone: reserves nothing, but margins are measured from
      // the edge of the area the bar leaves free, so nothing sits under it.
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: 0

      // Groups of display-only cards let clicks through to the desktop.
      mask: win.interactive ? null : noInput

      GridLayout {
        id: grid

        x: win.pad
        y: win.pad
        columns: win.columns
        columnSpacing: win.gap
        rowSpacing: win.gap
        width: win.columns * win.cardWidth + (win.columns - 1) * win.gap

        Repeater {
          // The ids as configured. Not a list built from the battery devices: that one was new on
          // every battery reading, and a new model rebuilds every card.
          model: win.group.cards || []

          Loader {
            id: cell
            required property var modelData

            // "batteries" is one wide card holding every device's ring.
            readonly property string kind: String(modelData) === "batteries" ? "battery" : String(modelData)
            readonly property int span: panel.spanFor(kind, win.group)

            Layout.columnSpan: span
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: span * win.cardWidth + (span - 1) * win.gap
            Layout.preferredHeight: implicitHeight

            // Cards opt out by setting `active` false. Layouts skip invisible
            // items, so an inactive card costs no cell and leaves no gap.
            visible: item !== null && item.active

            // Declared inside the delegate so it can bind to this cell's device.
            Component {
              id: batteryCard
              BatteryCard {
                devices: panel.batteryDevices
                fontFamily: panel.fontFamily
                surfaceOpacity: panel.cardOpacity
              }
            }
            Component {
              id: batteryFeed
              BatteryFeed { renderer: panel.renderer; rid: panel.rid("battery"); devices: panel.batteryDevices }
            }

            sourceComponent: {
              switch (cell.kind) {
                case "clock": return panel.skia("clock") ? clockFeed
                  : (panel.cfg.clock && panel.cfg.clock.style === "digital") ? clockCard : analogClockCard
                case "calendar": return panel.skia("calendar") ? calendarFeed : calendarCard
                case "weather": return !panel.weather ? null : panel.skia("weather") ? weatherFeed : weatherCard
                case "sun": return panel.weather ? sunCard : null
                case "claude": return panel.claude ? claudeCard : null
                case "nowplaying": return panel.skia("nowplaying") ? nowPlayingFeed : nowPlayingCard
                case "localsend": return panel.skia("localsend") ? localSendFeed : localSendCard
                case "todo": return panel.skia("todo") ? todoFeed : todoCard
                case "mail": return panel.skia("mail") ? mailFeed : null
                case "battery": return panel.batteryDevices.length === 0 ? null : panel.skia("battery") ? batteryFeed : batteryCard
                case "gallery": return panel.skia("gallery") ? galleryFeed : null
                case "timer": return panel.skia("timer") ? timerFeed : null
                default:
                  console.warn("desktop-widgets: unknown card", cell.kind)
                  return null
              }
            }
          }
        }
      }
    }
  }

  Component { id: clockCard;   ClockCard { cfg: panel.cfg.clock; fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: weatherCard; WeatherCard { cfg: panel.cfg.weather; service: panel.weather; fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: sunCard;     SunCard { service: panel.weather; fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: claudeCard;  ClaudeUsageCard { service: panel.claude; fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: analogClockCard; AnalogClockCard { cfg: panel.cfg.clock || ({}); fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: calendarCard; CalendarCard { cfg: panel.cfg.calendar || ({}); fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: todoCard; TodoCard { cfg: panel.cfg.todo || ({}); fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: localSendCard; LocalSendCard { fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }
  Component { id: nowPlayingCard; NowPlayingCard { fontFamily: panel.fontFamily; surfaceOpacity: panel.cardOpacity } }

  // Skia-drawn versions: the feed gathers the data, render/widgets/<kind>.mjs draws it.
  Component { id: clockFeed; ClockFeed { renderer: panel.renderer; rid: panel.rid("clock") } }
  Component { id: galleryFeed; GalleryFeed { renderer: panel.renderer; rid: panel.rid("gallery"); cfg: panel.cfg.gallery || ({}) } }
  Component { id: timerFeed; TimerFeed { renderer: panel.renderer; rid: panel.rid("timer"); countdown: panel.countdown } }
  Component { id: calendarFeed; CalendarFeed { renderer: panel.renderer; rid: panel.rid("calendar"); cfg: panel.cfg.calendar || ({}) } }
  Component { id: weatherFeed; WeatherFeed { renderer: panel.renderer; rid: panel.rid("weather"); service: panel.weather; cfg: panel.cfg.weather || ({}) } }
  Component { id: nowPlayingFeed; NowPlayingFeed { renderer: panel.renderer; rid: panel.rid("nowplaying") } }
  Component { id: todoFeed; TodoFeed { renderer: panel.renderer; rid: panel.rid("todo"); cfg: panel.cfg.todo || ({}) } }
  Component { id: mailFeed; MailFeed { renderer: panel.renderer; rid: panel.rid("mail"); cfg: panel.cfg.mail || ({}) } }
  Component { id: localSendFeed; LocalSendFeed { renderer: panel.renderer; rid: panel.rid("localsend") } }
}

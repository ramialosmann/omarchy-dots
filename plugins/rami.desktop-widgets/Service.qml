pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import "services"

// Entry point for the desktop-widget framework.
//
// Omarchy has no `desktop-widget` plugin kind, so this registers as a
// `service` and declares its own layer-shell surfaces — the same route
// tenzin.live-wallpaper takes to paint the wallpaper. One WidgetHost is
// created per matching screen; everything it renders is driven from the
// config and the data services owned here, so the cards themselves stay
// dumb and cheap to add.
Item {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string pluginDir: home + "/.config/omarchy/plugins/rami.desktop-widgets"

  // Parsed config, with defaults applied. Deliberately a private file rather
  // than shell.json: the shell replaces user shell.json wholesale instead of
  // deep-merging it, and service plugins get no settings injection.
  property var cfg: defaults()

  function defaults() {
    return {
      outputs: [],
      anchor: "top-left",
      columns: 2,
      margin: { x: 24, y: 24 },
      cardWidth: 190,
      gap: 12,
      cardOpacity: 0.28,
      font: { family: "" },
      cards: ["clock"],
      spans: {},
      clock: { format24h: false, style: "analog" },
      calendar: { weekStartsOn: 1 },
      weather: { latitude: 0, longitude: 0, label: "", unit: "celsius" },
      claude: { windowHours: 5 },
      groups: []
    }
  }

  function applyConfig(raw) {
    var parsed = null
    try {
      parsed = JSON.parse(raw)
    } catch (e) {
      console.warn("desktop-widgets: config.json is not valid JSON, using defaults —", e)
    }
    var merged = defaults()
    if (parsed && typeof parsed === "object") {
      for (var key in parsed) {
        // One level of merge is enough: every nested value is a flat group,
        // so a partial config.json still inherits the rest of each group.
        if (merged[key] && typeof merged[key] === "object" && !Array.isArray(merged[key])
            && parsed[key] && typeof parsed[key] === "object" && !Array.isArray(parsed[key])) {
          var group = {}
          for (var a in merged[key]) group[a] = merged[key][a]
          for (var b in parsed[key]) group[b] = parsed[key][b]
          merged[key] = group
        } else if (parsed[key] !== undefined) {
          merged[key] = parsed[key]
        }
      }
    }
    cfg = merged
  }

  // Per-monitor overrides: config.perOutput["eDP-1"] is layered over the
  // top-level config for that screen only, so one output can use a different
  // grid (columns, card order, spans) without touching the others.
  function cfgFor(name) {
    var base = root.cfg
    var over = base.perOutput && base.perOutput[name] ? base.perOutput[name] : null
    if (!over) return base
    var out = {}
    for (var k in base) out[k] = base[k]
    for (var o in over) {
      var bv = base[o], ov = over[o]
      if (bv && typeof bv === "object" && !Array.isArray(bv)
          && ov && typeof ov === "object" && !Array.isArray(ov)) {
        var g = {}
        for (var a in bv) g[a] = bv[a]
        for (var b in ov) g[b] = ov[b]
        out[o] = g
      } else {
        out[o] = ov
      }
    }
    return out
  }

  FileView {
    path: root.pluginDir + "/config.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.applyConfig(text())
    onLoadFailed: function(error) {
      console.warn("desktop-widgets: no config.json (" + error + "), using defaults")
      root.cfg = root.defaults()
    }
    onFileChanged: reload()
  }

  // True if any listed card id appears anywhere a screen could render it:
  // the top-level cards, any group, or any per-monitor override of either.
  function uses() {
    var wanted = Array.prototype.slice.call(arguments)
    function scan(c) {
      if (!c) return false
      var lists = [c.cards || []]
      var groups = Array.isArray(c.groups) ? c.groups : []
      for (var g = 0; g < groups.length; g++) lists.push((groups[g] && groups[g].cards) || [])
      for (var l = 0; l < lists.length; l++)
        for (var w = 0; w < wanted.length; w++)
          if (lists[l].indexOf(wanted[w]) !== -1) return true
      return false
    }
    if (scan(root.cfg)) return true
    var per = root.cfg.perOutput || {}
    for (var name in per) if (scan(per[name])) return true
    return false
  }

  // Each data service exists only while a configured card needs it, so a card
  // removed from config.cards stops costing anything — no timers, no helper
  // processes. Re-adding the id to config.json starts it again.
  Loader {
    id: weatherLoader
    active: root.uses("weather", "sun")
    sourceComponent: WeatherService {
      latitude: root.cfg.weather.latitude
      longitude: root.cfg.weather.longitude
    }
  }

  Loader {
    id: claudeLoader
    active: root.uses("claude")
    sourceComponent: ClaudeUsageService {
      helper: root.pluginDir + "/bin/claude-usage"
      windowHours: root.cfg.claude.windowHours
    }
  }

  // The Skia renderer, started only when config.skia lists a card.
  Renderer {
    id: skiaRenderer
    pluginDir: root.pluginDir
    fontFamily: (root.cfg.font && root.cfg.font.family) ? String(root.cfg.font.family) : Style.font.family
    displayFamily: (root.cfg.font && root.cfg.font.display) ? String(root.cfg.font.display) : ""
    wanted: Array.isArray(root.cfg.skia) && root.cfg.skia.length > 0
  }

  TimerState { id: timerState }

  // Wallpaper brightness behind the columns (0-255). A cheap readlink every few
  // seconds notices a wallpaper change; only then is the image decoded.
  property int wallLuma: 0
  property string wallPath: ""

  Process {
    id: wallWatch
    command: ["readlink", "-f", root.home + "/.local/state/omarchy/current/background"]
    stdout: StdioCollector {
      onStreamFinished: {
        var p = text.trim()
        if (p !== "" && p !== root.wallPath) { root.wallPath = p; if (!wallMeasure.running) wallMeasure.running = true }
      }
    }
  }
  Process {
    id: wallMeasure
    command: [root.pluginDir + "/bin/wallpaper-luma"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { var j = JSON.parse(text); if (!j.error) root.wallLuma = Math.max(j.left, j.right) } catch (e) {}
      }
    }
  }
  Timer {
    interval: 4000; repeat: true; running: true; triggeredOnStart: true
    onTriggered: if (!wallWatch.running) wallWatch.running = true
  }

  // Quickshell.screens is the full output list; render only on the configured
  // one. An empty `output` means every screen.
  // Outputs in priority order: the first one that is actually connected wins.
  // Quickshell.screens changes on hotplug, so this re-evaluates on its own
  // when the external monitor comes or goes — no restart, no manual edit.
  Variants {
    model: {
      var all = Quickshell.screens
      var prefs = root.cfg.outputs

      // Back-compat: an older config.json with a single `output` string.
      if (!Array.isArray(prefs)) {
        prefs = root.cfg.output ? [String(root.cfg.output)] : []
      }
      // An empty list means every connected screen.
      if (prefs.length === 0) return all

      for (var i = 0; i < prefs.length; i++) {
        var hit = all.filter(function(s) { return s.name === String(prefs[i]) })
        if (hit.length > 0) return hit
      }
      // Nothing in the list is plugged in. Rendering on an unasked-for screen
      // would be worse than rendering nowhere.
      return []
    }

    WidgetHost {
      required property var modelData
      screen: modelData
      cfg: root.cfgFor(modelData.name)
      weather: weatherLoader.item
      claude: claudeLoader.item
      renderer: skiaRenderer
      countdown: timerState
      wallLuma: root.wallLuma
    }
  }
}

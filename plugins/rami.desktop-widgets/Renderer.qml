pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// The Skia renderer: a Node child process (render/renderer.mjs) that turns
// widget data into PNG frames. Cards write one JSON request per line to its
// stdin; it answers on stdout with the frame's file and click regions.
// When it is not running, WidgetHost falls back to the native QML cards.
Item {
  id: root

  property string pluginDir
  property string fontFamily: Style.font.family
  property string displayFamily: ""   // optional headline font (config.json font.display)
  property bool wanted: false           // any card configured to use it
  property bool alive: false            // process up and has said {ready}
  property var broken: ({})             // kinds whose draw threw: host falls back for those

  signal frame(string id, var f)

  readonly property string frameDir: Quickshell.env("XDG_RUNTIME_DIR") + "/rami-widgets/"

  ThemePalette { id: pal }

  // Sent with every request, so a theme switch redraws every card.
  readonly property var theme: ({
    bg: String(Color.background), fg: String(Color.foreground),
    accent: String(Color.accent), urgent: String(Color.urgent),
    red: String(pal.red), green: String(pal.green), yellow: String(pal.yellow),
    blue: String(pal.blue), magenta: String(pal.magenta), cyan: String(pal.cyan),
    font: fontFamily, display: displayFamily, radius: Style.cornerRadius,
    // Optional [weather] section of the theme's shell.toml; empty = the stock blue sky.
    weatherDay: Color.pick("weather.day", ""), weatherNight: Color.pick("weather.night", ""),
    weatherText: Color.pick("weather.text", ""), weatherHigh: Color.pick("weather.high", "")
  })

  function send(line) {
    if (alive) proc.write(line + "\n")
  }

  function handle(line) {
    var o = null
    try { o = JSON.parse(line) } catch (e) { return }
    if (!o) return
    if (o.ready) { alive = true; retry.interval = 2000; return }
    if (o.error) {
      console.warn("desktop-widgets: renderer failed on", o.kind, "—", o.error)
      var b = {}
      for (var k in broken) b[k] = true
      b[o.kind] = true
      broken = b
      return
    }
    // Only ever show files the renderer wrote into its own frame directory.
    if (String(o.image).indexOf(frameDir) !== 0 || !/\.png$/.test(o.image)) return
    frame(o.id, o)
  }

  onWantedChanged: proc.running = wanted
  Component.onCompleted: proc.running = wanted

  Process {
    id: proc
    stdinEnabled: true
    // The shell does not inherit fnm's PATH, so fall back to fnm's default alias.
    command: ["sh", "-c",
      'exec "$(command -v node || echo "$HOME/.local/share/fnm/aliases/default/bin/node")" "$1"',
      "sh", root.pluginDir + "/render/renderer.mjs"]
    stdout: SplitParser { onRead: function(line) { root.handle(line) } }
    stderr: SplitParser { onRead: function(line) { console.warn("desktop-widgets renderer:", line) } }
    onExited: {
      root.alive = false
      if (root.wanted) retry.restart()
    }
  }

  // Back off 2s → 30s so a missing Node does not spin.
  Timer {
    id: retry
    interval: 2000
    onTriggered: {
      interval = Math.min(30000, interval * 2)
      if (root.wanted) proc.running = true
    }
  }
}

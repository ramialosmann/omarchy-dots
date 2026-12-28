import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import "tint.js" as Tint

// The notch and both wings get a background gradient made from the album art, or
// from the wallpaper when nothing plays, and the active window border takes its
// main colour. A colourless picture gives the theme's flat background.
Item {
  id: root

  property var player: null
  readonly property bool playing: !!player && player.isPlaying
  // Spotify's 64px cover instead of the 640px one: the colours are the same and
  // it arrives about three times sooner.
  readonly property string cover: player
    ? String(player.trackArtUrl || "").replace("i.scdn.co/image/ab67616d0000b273", "i.scdn.co/image/ab67616d00004851") : ""

  // Held briefly after the music stops: on a skip Spotify reports a pause of up
  // to ~0.6 s, which would flash the theme's colours.
  property bool on: false
  onPlayingChanged: if (playing) { release.stop(); on = true } else release.restart()
  Timer { id: release; interval: 700; onTriggered: root.on = false }

  // Without music the wallpaper stands in for the cover.
  property string wallpaper: ""
  Process {
    id: wallpaperLink
    command: ["readlink", "-f", Quickshell.env("HOME") + "/.local/state/omarchy/current/background"]
    stdout: StdioCollector {
      onStreamFinished: {
        var path = text.trim()   // a video wallpaper has no colours to read: theme colours then
        root.wallpaper = /\.(png|jpe?g|webp|bmp|gif)$/i.test(path) ? "file://" + path.split("/").map(encodeURIComponent).join("/") : ""
      }
    }
  }
  Timer { interval: 2000; repeat: true; running: true; triggeredOnStart: true; onTriggered: wallpaperLink.running = true }

  // The picture the colours come from. A player that drops its cover between
  // two songs keeps the last one.
  property string art: ""
  function choose() { if (!on) art = wallpaper; else if (cover !== "") art = cover }
  onOnChanged: choose()
  onCoverChanged: choose()
  onWallpaperChanged: choose()

  readonly property var tint: art !== "" && !failed ? Tint.gradient(colors, Color.background) : null
  readonly property var stops: tint
    ? tint.stops.map(function(c) { return Qt.rgba(c.r, c.g, c.b, 1) })
    : [0, 1, 2, 3, 4].map(function() { return Color.background })

  // Crossfade: the bar draws `under` with `over` on top at opacity `mix`. Only
  // that opacity moves, so no gradient is rebuilt while it runs. Cut short, it
  // continues from the blend on screen.
  property var under: [0, 1, 2, 3, 4].map(function() { return Color.background })
  property var over: under
  property real mix: 1
  onStopsChanged: {
    if (over.every(function(c, i) { return Qt.colorEqual(c, stops[i]) })) return
    var t = mix, from = under, to = over
    fade.stop()
    under = from.map(function(c, i) {
      return Qt.rgba(c.r + (to[i].r - c.r) * t, c.g + (to[i].g - c.g) * t, c.b + (to[i].b - c.b) * t, 1)
    })
    mix = 0
    over = stops
    fade.start()
  }
  NumberAnimation { id: fade; target: root; property: "mix"; from: 0; to: 1; duration: Style.duration(450); easing.type: Easing.InOutSine }

  // ---- cover -> colours, remembered per cover: a song heard before switches at
  // once, with no download. Oldest covers go first past 400.
  property var colors: []
  property var cache: ({})
  FileView {
    id: cacheFile
    path: Quickshell.env("HOME") + "/.cache/rami-album-tint.json"
    blockLoading: true
    printErrors: false
    onLoaded: { try { root.cache = JSON.parse(text()) || ({}) } catch (e) {} }
  }
  function useCached() {
    var known = cache[art]
    if (!Array.isArray(known) || known.length > 2) return false
    failed = false
    colors = known.map(function(c) { return Qt.color(c) })
    return true
  }
  function remember(url, found) {
    cache[url] = found.map(String)
    var urls = Object.keys(cache)
    for (var i = 0; i < urls.length - 400; i++) delete cache[urls[i]]
    cacheFile.setText(JSON.stringify(cache))
  }

  property bool failed: false
  onArtChanged: fetch()
  function fetch() {
    if (art === "" || useCached() || thumb.running) return
    if (!/^(https|file):\/\//.test(art)) { failed = true; return }
    thumb.url = art
    thumb.running = true
  }
  // The picture as 48x48 RGB pixels in hex, for Tint.pick.
  Process {
    id: thumb
    property string url: ""
    command: ["sh", "-c", 'case $1 in https:*) curl -sf --proto =https --max-time 10 --max-filesize 5000000 -- "$1" ;; *) cat -- "$1" ;; esac'
      + ' | ffmpeg -v error -i - -frames:v 1 -vf scale=48:48:flags=area -f rawvideo -pix_fmt rgb24 - | od -An -v -tx1 | tr -d " \\n"',
      "sh", url.indexOf("file://") === 0 ? decodeURIComponent(url.slice(7)) : url]
    stdout: StdioCollector {
      onStreamFinished: {
        var ok = text.length === 48 * 48 * 6
        if (ok) root.remember(thumb.url, Tint.pick(text).map(function(c) { return Qt.rgba(c.r, c.g, c.b, 1) }))
        if (thumb.url === root.art) { if (ok) root.useCached(); else root.failed = true }
      }
    }
    onExited: if (url !== root.art) Qt.callLater(root.fetch)   // skipped on meanwhile
  }

  // ---- window border. Untinted value: _G.rami_active_border (hypr look.lua), else the theme's own.
  readonly property string border: tint
    ? '"rgb(' + String(Qt.rgba(tint.border.r, tint.border.g, tint.border.b, 1)).slice(1) + ')"' : ""
  onBorderChanged: paintBorder(border)
  function paintBorder(value) {
    Quickshell.execDetached(["hyprctl", "eval", value ? "hl.config({ general = { col = { active_border = " + value + " } } })"
      : "if _G.rami_active_border then hl.config({ general = { col = { active_border = _G.rami_active_border } } }) "
        + "else dofile(os.getenv('HOME') .. '/.local/state/omarchy/current/theme/hyprland.lua') end"])
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (event.name === "configreloaded" && root.tint) root.paintBorder(root.border) }
  }
  Component.onCompleted: { if (playing) on = true; choose() }
  Component.onDestruction: paintBorder("")
}

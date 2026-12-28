pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// One Open-Meteo call feeds both the weather card and the sunrise/sunset
// card — no API key, no account, and the sun arc costs zero extra network.
// The payload is written straight to a cache file so a cold start or a
// dropped connection renders stale-but-labelled data instead of a blank card.
Item {
  id: root

  property real latitude: 0
  property real longitude: 0
  property int refreshMinutes: 15

  readonly property string cachePath: (Quickshell.env("XDG_CACHE_HOME")
    || Quickshell.env("HOME") + "/.cache")
    + "/omarchy-desktop-widgets/weather.json"

  property var data: null
  property bool stale: true          // true until a live fetch lands
  property bool loading: fetchProc.running

  readonly property string url: "https://api.open-meteo.com/v1/forecast"
    + "?latitude=" + latitude + "&longitude=" + longitude
    + "&current=temperature_2m,weather_code,is_day"
    + "&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset,weather_code"
    + "&timezone=auto&forecast_days=1"

  // Set between a successful curl and the reload it triggers, so onLoaded can
  // tell a fresh payload from the one that was already sitting on disk.
  property bool expectingFresh: false

  onLatitudeChanged: refresh()
  onLongitudeChanged: refresh()

  function refresh() {
    if (!fetchProc.running) fetchProc.running = true
  }

  function ingest(raw) {
    var parsed = null
    try {
      parsed = JSON.parse(raw)
    } catch (e) {
      return false
    }
    // A truncated download still parses as nothing useful; require the two
    // sections both cards depend on before replacing good data with it.
    if (!parsed || !parsed.current || !parsed.daily) return false
    data = parsed
    return true
  }

  // curl over XMLHttpRequest: it inherits the user's proxy and DNS setup, and
  // matches how every other Omarchy plugin reaches the network. --create-dirs
  // means no shell is needed, so nothing here has to be quoted.
  Process {
    id: fetchProc
    command: ["curl", "-sfL", "--max-time", "20", "--create-dirs",
              "-o", root.cachePath, root.url]
    onExited: function(code) {
      if (code !== 0) {
        // Keep whatever is on screen; just stop claiming it is current.
        root.stale = true
        retryTimer.restart()
        return
      }
      root.expectingFresh = true
      cacheFile.reload()
    }
  }

  FileView {
    id: cacheFile
    path: root.cachePath
    printErrors: false
    onLoaded: {
      var ok = root.ingest(text())
      root.stale = !(ok && root.expectingFresh)
      root.expectingFresh = false
    }
    onLoadFailed: {
      root.stale = true
      root.expectingFresh = false
    }
  }

  Timer {
    interval: root.refreshMinutes * 60000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  // A failed fetch should not wait out the full refresh interval — coming
  // back from suspend or a dead wifi link is the common case.
  Timer {
    id: retryTimer
    interval: 60000
    repeat: false
    onTriggered: root.refresh()
  }

  // Paint the cached payload immediately rather than waiting on the network.
  Component.onCompleted: cacheFile.reload()
}

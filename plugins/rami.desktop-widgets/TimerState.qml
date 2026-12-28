import QtQuick
import Quickshell
import Quickshell.Io

// The one countdown. It lives here, owned by Service.qml, and not in the timer card: cards are
// rebuilt whenever the screen, the config or a battery device changes, and a countdown kept in
// one died with it. The file is what the bar's island shows (it empties the file to stop the
// timer) and what a restarted shell resumes from.
Item {
  id: root

  property int total: 0        // seconds
  property double end: 0       // ms since epoch; 0 = no timer
  property bool done: false    // rang, waiting for a tap
  // The clock's date is up to a second old when the timer starts, hence the clamp to `total`.
  readonly property int remaining: Math.max(0, Math.min(total, Math.round((end - clock.date.getTime()) / 1000)))
  readonly property bool blink: done && clock.date.getSeconds() % 2 === 1

  function start(minutes) {
    total = minutes * 60
    end = Date.now() + total * 1000
    done = false
    shared.setText(JSON.stringify({ end: end, total: total }))
  }
  function stop() {
    end = 0
    done = false
    shared.setText("{}")
  }

  FileView {
    id: shared
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/rami-timer.json"
    watchChanges: true
    printErrors: false
    blockWrites: true   // a few bytes; two writes in a row must land in order
    onFileChanged: reload()
    onLoaded: {
      var t = {}
      try { t = JSON.parse(text()) } catch (e) {}
      if (t.end > 0 && t.total > 0) { root.total = t.total; root.end = t.end }   // running, or it ended while the shell was down
      else if (!root.done) root.end = 0                                           // emptied by the island
    }
  }

  SystemClock { id: clock; precision: SystemClock.Seconds; enabled: root.end > 0 }

  // Checked against the wall clock each second, so it still rings after a suspend.
  readonly property bool passed: end > 0 && clock.date.getTime() >= end
  onPassedChanged: {
    if (!passed || done) return
    done = true
    shared.setText("{}")   // rung: nothing left for the island or a restart to pick up
    Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Timer", "Timer", Math.round(total / 60) + " min is up"])
    Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"])
  }
}

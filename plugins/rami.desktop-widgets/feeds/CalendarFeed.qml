import QtQuick
import Quickshell
import ".."

// Today's date and the next event with how long until it. Click opens renCal.
PictureCard {
  id: root
  property var cfg: ({})

  readonly property var now: clock.date
  readonly property var next: store.events.filter(function(e) { return e.end > now.getTime() })[0] || null

  kind: "calendar"
  onTapped: Quickshell.execDetached(["omarchy-launch-or-focus", "rencal"])
  payload: ({
    y: now.getFullYear(),
    m: now.getMonth(),
    d: now.getDate(),
    event: next ? { title: next.title, when: when(next), rel: rel(next), soon: next.start - now.getTime() < 3600000 } : null
  })

  SystemClock { id: clock; precision: SystemClock.Minutes }

  Events {
    id: store
    dir: String(root.cfg && root.cfg.dir ? root.cfg.dir : "~/.local/share/radicale/collections/collection-root/" + Quickshell.env("USER"))
      .replace(/^~/, Quickshell.env("HOME"))
  }

  function when(e) {
    var s = new Date(e.start), t = function(d) { return Qt.formatTime(d, "h:mm AP") }
    if (s.toDateString() === now.toDateString() || e.start < now.getTime())
      return e.allDay ? "All day" : t(s) + " – " + t(new Date(e.end))
    return Qt.formatDate(s, "ddd d MMM") + " · " + (e.allDay ? "All day" : t(s))
  }
  // How long until it starts: "Now", "in 45 min", "in 3 h", "Tomorrow", "in 3 days".
  function rel(e) {
    var ms = e.start - now.getTime(), s = new Date(e.start)
    var days = Math.round((new Date(s.getFullYear(), s.getMonth(), s.getDate())
                           - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000)
    if (e.allDay && days <= 0) return "Today"
    if (ms <= 0) return "Now"
    if (ms < 3600000) return "in " + Math.ceil(ms / 60000) + " min"
    return days === 0 ? "in " + Math.round(ms / 3600000) + " h" : days === 1 ? "Tomorrow" : "in " + days + " days"
  }
}

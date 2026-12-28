import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// What is going on right now, for the island: ids in `live`, newest first.
// The first one is in the island, the second in the bubble beside it.
//   music — playing, and for 10 s after a pause
//   timer — the next Omarchy reminder or the timer widget's countdown
//   event — the next calendar event, from 30 minutes before it starts until it ends
//   rec   — a screen recording
//   mic   — an app listening to a microphone (a call, dictation…)
//   match — the football (Match.qml); a goal brings it to the front
Item {
  id: root

  required property var sys
  property var player: null
  property string footballTeam: ""

  property var live: []
  function set(id, on) {
    if ((live.indexOf(id) !== -1) === on) return
    live = on ? [id].concat(live) : live.filter(function(x) { return x !== id })
  }
  function next() { if (live.length > 1) live = live.slice(1).concat([live[0]]) }

  property alias match: match
  Match {
    id: match
    team: root.footballTeam
    onShowingChanged: root.set("match", showing)
    onAnnounced: root.live = ["match"].concat(root.live.filter(function(x) { return x !== "match" }))
  }

  // ---- music
  readonly property bool playing: !!player && player.isPlaying
  onPlayingChanged: if (playing) { musicHold.stop(); set("music", true) } else musicHold.restart()
  onPlayerChanged: if (!player) set("music", false)
  Timer { id: musicHold; interval: 10000; onTriggered: root.set("music", false) }

  // ---- omarchy-reminder and the screen recorder announce every change here; the
  // stock indicators widget that usually answers isn't loaded under this bar.
  IpcHandler {
    target: "omarchy.indicators"
    function refresh(): void { root.refresh() }
  }
  function refresh() { reminderProc.running = true; recProc.running = true }
  Component.onCompleted: { refresh(); if (playing) set("music", true) }

  // ---- timer: whichever ends first
  property var reminders: []
  Process {
    id: reminderProc
    command: ["omarchy-reminder", "show", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        var list = []
        try { list = JSON.parse(text).reminders || [] } catch (e) {}
        root.reminders = list.map(function(r) {
          return { unit: r.unit, label: r.message || "Reminder", total: r.minutes * 60, end: Date.now() + r.remainingSeconds * 1000 }
        })
      }
    }
  }
  // Written by the desktop timer widget (feeds/TimerFeed.qml); emptied to stop it.
  property var widgetTimer: null
  FileView {
    id: timerFile
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/rami-timer.json"
    watchChanges: true
    printErrors: false
    blockWrites: true
    onFileChanged: reload()
    onLoaded: {
      var t = {}
      try { t = JSON.parse(text()) } catch (e) {}
      root.widgetTimer = t.end > Date.now() ? { unit: "", label: "Timer", total: t.total, end: t.end } : null
    }
  }
  // The next calendar event counts down from `eventLead` minutes before it starts. The reader
  // is the desktop widgets' (the events their calendar tile shows); without that plugin there
  // is simply no countdown.
  property int eventLead: 30
  property double eventSkip: 0   // events starting up to here were closed from the card
  Loader { id: calendar; source: "../rami.desktop-widgets/feeds/Events.qml" }
  SystemClock { id: minute; precision: SystemClock.Minutes }
  readonly property var eventTimer: {
    var list = calendar.item ? calendar.item.events : [], t = minute.date.getTime()
    for (var i = 0; i < list.length; i++) {
      var e = list[i]
      if (e.allDay || e.end <= t || e.start <= eventSkip) continue
      if (e.start - t > eventLead * 60000) break   // sorted by start: the rest are later still
      // `end` keeps it in the island through the meeting; it counts down to `start`, then says "now".
      return { label: e.title, total: eventLead * 60, start: e.start, end: e.end, link: e.link || "",
               sub: Qt.formatTime(new Date(e.start), "h:mm AP") + " – " + Qt.formatTime(new Date(e.end), "h:mm AP") }
    }
    return null
  }
  // Its own activity, so a running timer and an event sit side by side.
  readonly property var meeting: eventTimer && eventTimer.end > now ? eventTimer : null
  onMeetingChanged: set("event", !!meeting)
  function closeEvent() { if (meeting) eventSkip = meeting.start }
  function join() { if (meeting && meeting.link) Quickshell.execDetached(["xdg-open", meeting.link]) }

  readonly property var timer: reminders.concat(widgetTimer ? [widgetTimer] : [])
    .filter(function(t) { return t.end > now })
    .sort(function(a, b) { return a.end - b.end })[0] || null
  onTimerChanged: set("timer", !!timer)
  function cancelTimer() {
    if (!timer) return
    // Dropped here as well as in the file: this view is not told about its own write.
    if (timer.unit === "") { widgetTimer = null; timerFile.setText("{}") }
    else cancelProc.exec(["systemctl", "--user", "stop", timer.unit + ".timer"])
  }
  Process { id: cancelProc; onExited: root.refresh() }

  // ---- screen recording. shortcut: counts from when the bar first saw it, so a shell restart mid-recording starts at 0.
  property double recSince: 0
  Process {
    id: recProc
    command: ["omarchy-capture-screenrecording", "--status"]
    onExited: function(code) {
      if (code === 0 && root.live.indexOf("rec") === -1) root.recSince = Date.now()
      root.set("rec", code === 0)
    }
  }
  function stopRecording() { Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"]) }

  // ---- microphone: a capture stream linked to a real input. Level meters and
  // the screen recorder (it has its own activity) don't count.
  readonly property var quietApps: ["quickshell", "cava", "pavucontrol", "easyeffects", "gpu-screen-recorder", "wf-recorder"]
  readonly property var captures: (Pipewire.nodes ? Pipewire.nodes.values : []).filter(function(n) { return n.isStream && !n.isSink && n.audio })
  PwObjectTracker { objects: root.captures }
  readonly property var micStream: {
    var links = Pipewire.linkGroups ? Pipewire.linkGroups.values : []
    for (var i = 0; i < links.length; i++) {
      var from = links[i].source, to = links[i].target
      if (!from || !to || from.isStream || from.isSink || !to.isStream || to.isSink) continue
      var p = to.properties || {}
      if (quietApps.indexOf(String(p["application.process.binary"] || p["application.name"] || "").toLowerCase()) === -1) return to
    }
    return null
  }
  property double micSince: 0
  onMicStreamChanged: {
    if (micStream && live.indexOf("mic") === -1) micSince = Date.now()
    set("mic", !!micStream)
  }

  // ---- text. `now` ticks only while something on show counts time.
  property double now: Date.now()
  Timer {
    interval: 1000; repeat: true; triggeredOnStart: true
    running: root.live.some(function(id) { return id !== "music" && id !== "match" })
    onTriggered: root.now = Date.now()
  }
  function mmss(seconds) {
    var s = Math.max(0, Math.round(seconds)), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
    var two = function(n) { return (n < 10 ? "0" : "") + n }
    return h > 0 ? h + ":" + two(m) + ":" + two(s % 60) : m + ":" + two(s % 60)
  }
  function time(id) {
    if (id === "timer") return timer ? mmss((timer.end - now) / 1000) : "0:00"
    if (id === "event") return !meeting ? "" : now >= meeting.start ? "now" : mmss((meeting.start - now) / 1000)
    if (id === "rec") return mmss((now - recSince) / 1000)
    if (id === "mic") return mmss((now - micSince) / 1000)
    return ""
  }
  function icon(id) { return id === "timer" ? "timer" : id === "event" ? "event" : id === "mic" ? (sys.micMuted ? "mic_off" : "mic") : id === "rec" ? "radio_button_checked" : "music_note" }
  function title(id) {
    if (id === "music") return player ? player.trackTitle || player.identity || "" : ""
    if (id === "timer") return timer ? timer.label : ""
    if (id === "event") return meeting ? meeting.label : ""
    if (id === "mic") return micStream ? sys.streamLabel(micStream) : ""
    return "Screen recording"
  }
  function subtitle(id) {
    if (id === "music") return player ? player.trackArtist || "" : ""
    if (id === "timer") return timer ? Math.round(timer.total / 60) + " min" : ""
    if (id === "event") return meeting ? meeting.sub : ""
    if (id === "mic") return sys.micMuted ? "Microphone muted" : "Using the microphone"
    return "In progress"
  }
  // 0 to 1, or -1 for an activity with no known length.
  function progress(id) {
    if (id === "music") return player && player.lengthSupported && player.length > 0 ? Math.min(1, player.position / player.length) : -1
    if (id === "timer") return timer && timer.total > 0 ? Math.max(0, Math.min(1, (timer.end - now) / 1000 / timer.total)) : -1
    if (id === "event" && meeting)   // what is left of the wait, then of the meeting
      return Math.max(0, Math.min(1, now >= meeting.start ? (meeting.end - now) / (meeting.end - meeting.start) : (meeting.start - now) / 1000 / meeting.total))
    return -1
  }
}

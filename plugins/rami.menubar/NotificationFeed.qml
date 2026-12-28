import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Notifications come out of the notch only. While this bar is loaded Omarchy's
// own Do Not Disturb stays on, so stock toasts never show and Omarchy records
// each notification straight into history.json (notifications/Service.qml,
// storeRecord). We watch that file and announce each new entry. Omarchy 4.5
// keeps no images in history and has no "clear history" command, so dismissed
// entries are remembered here (rami-menubar.json) instead of deleted there.
//
// Our own "Focus" flag is the user's real DND; it is handed back to Omarchy
// when the bar unloads.
Item {
  id: feed

  property var shell: null
  readonly property var proxy: shell && typeof shell.firstPartyServiceFor === "function"
    ? shell.firstPartyServiceFor("omarchy.notifications") : null

  property bool focusMode: false
  property var entries: []          // newest first: {key, app, summary, body, appIcon, execArgv, originalId, timestamp}
  property var dismissed: ({})      // history key -> true, for entries hidden from the notch
  property real lastSeen: 0         // newest timestamp when the control centre was last opened
  property real newestKnown: -1
  readonly property int unread: entries.filter(function(e) { return e.timestamp > lastSeen }).length

  signal arrived(var entry)
  // One sound per notification shown in the notch (none in Focus: arrived isn't
  // emitted then). Files are in ~/.config/omarchy/sounds.
  function play(name) { Quickshell.execDetached(["pw-play", home + "/.config/omarchy/sounds/" + name + ".wav"]) }
  function soundFor(entry) {
    if (entry.appIcon === "battery-caution") return "battery"
    if (entry.app === "Claude Code") return entry.summary === "Claude is done" ? "done" : "ask"
    // Herdr's agent notifications jump to the agent when clicked; low urgency is "finished".
    if (entry.app === "Herdr" && entry.execArgv.indexOf("agent.focus") !== -1) return entry.urgency === 0 ? "done" : "ask"
    return "notify"
  }
  onArrived: function(entry) { play(soundFor(entry)) }

  readonly property bool locked: !!shell && shell.sessionLocked === true
  onLockedChanged: if (locked && !focusMode) play("lock")

  readonly property string home: Quickshell.env("HOME")
  readonly property string notificationsDir: home + "/.local/state/omarchy/notifications"
  readonly property string statePath: home + "/.local/state/omarchy/rami-menubar.json"

  function hush() { if (proxy && !proxy.doNotDisturb) proxy.setDoNotDisturb(true) }
  onProxyChanged: Qt.callLater(hush)
  // Omarchy re-hydrates DND from its own settings file at startup, which can
  // land after our hush; keep re-asserting it.
  Connections {
    target: feed.proxy
    ignoreUnknownSignals: true
    function onDoNotDisturbChanged() { Qt.callLater(feed.hush) }
  }
  Component.onCompleted: Qt.callLater(hush)
  Component.onDestruction: if (proxy) proxy.setDoNotDisturb(focusMode)

  function saveState() {
    stateFile.setText(JSON.stringify({ focus: focusMode, dismissed: Object.keys(dismissed) }) + "\n")
  }

  function setFocusMode(on) {
    focusMode = !!on
    saveState()
  }

  function markSeen() { if (entries.length) lastSeen = entries[0].timestamp }

  function hide(keys) {
    var next = ({})
    for (var k in dismissed) next[k] = true
    keys.forEach(function(key) { if (key) next[key] = true })
    dismissed = next
    entries = entries.filter(function(e) { return !dismissed[e.key] })
    saveState()
  }

  function dismiss(entry) { if (entry && entry.key) hide([entry.key]) }

  // ---- where each notification came from. bin/notify-origins watches the
  // D-Bus Notify calls and prints one JSON line per notification (id, sender
  // pid chain, desktop-entry / origin hints); it also logs them, which we
  // load at start so notifications from before a shell restart still resolve.
  property var originList: []
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/rami-menubar/origins.jsonl"
    printErrors: false
    onLoaded: {
      var lines = text().split("\n"), out = []
      for (var i = lines.length - 1; i >= 0 && out.length < 200; i--) {
        if (!lines[i].trim()) continue
        try { out.push(JSON.parse(lines[i])) } catch (e) {}
      }
      feed.originList = out.concat(feed.originList)
    }
  }
  Process {
    id: originsProc
    running: true
    command: [Qt.resolvedUrl("bin/notify-origins").toString().replace("file://", "")]
    stdout: SplitParser {
      onRead: function(line) {
        var o = null
        try { o = JSON.parse(line) } catch (e) { return }
        feed.originList = [o].concat(feed.originList).slice(0, 200)
      }
    }
    onExited: originsRestart.restart()
  }
  Timer { id: originsRestart; interval: 3000; onTriggered: originsProc.running = true }

  // Ids restart at 1 with the shell, so an id match also needs the same app
  // and a close timestamp; content+time covers a missed reply.
  function originFor(entry) {
    if (!entry) return null
    for (var i = 0; i < originList.length; i++) {
      var c = originList[i]
      if (c.app !== entry.app || Math.abs((c.ts || 0) - (entry.timestamp || 0)) > 5000) continue
      if (c.id === entry.originalId || c.summary === entry.summary) return c
    }
    return null
  }

  function squash(s) { return String(s || "").toLowerCase().replace(/[^a-z0-9]/g, "") }

  // The app's own icon, for a notification sent without one: by the desktop entry
  // it named, then its app name as an id, then as a title.
  function appIconFor(entry) {
    var o = originFor(entry), app = squash(entry.app)
    // An empty name would match some unrelated entry.
    var known = (o && o.desktopEntry && DesktopEntries.heuristicLookup(o.desktopEntry))
      || (app && DesktopEntries.heuristicLookup(entry.app))
      || (app && DesktopEntries.applications.values.find(function(e) { return squash(e.name) === app }))
    return known ? Quickshell.iconPath(known.icon, true) : ""
  }

  // Focus the window the notification came from: exact class, then the page
  // origin inside the class (Chrome PWAs: chrome-web.whatsapp.com__-Default),
  // then the sender's pid chain (terminal hooks), then the app name, else
  // launch the desktop entry.
  function focusFor(entry) {
    var o = originFor(entry)
    var tops = Hyprland.toplevels ? Hyprland.toplevels.values : []
    function cls(t) { return t.lastIpcObject ? String(t.lastIpcObject.class || "") : "" }
    function pick(pred) { for (var i = 0; i < tops.length; i++) if (pred(tops[i])) return tops[i]; return null }
    var t = null
    // Web apps first: Chrome links the site in the body. Only app windows
    // (chrome-… classes), never the plain browser.
    // shortcut: hosts whose main label is "google" (Gmail, Calendar) can't be told apart by label; add a host→class map if that bites.
    var m = /href="https?:\/\/([^\/"]+)/.exec(String((o && o.origin) ? 'href="https://' + o.origin + '/' : (entry.body || "")))
    var host = m ? m[1] : ""
    if (host) {
      var parts = host.split("."), label = squash(parts.length > 1 ? parts[parts.length - 2] : host)
      function isApp(x) { return cls(x).indexOf("chrome-") === 0 }
      t = pick(function(x) { return isApp(x) && cls(x).indexOf(host) !== -1 })
      if (!t && label) t = pick(function(x) { return isApp(x) && !!x.lastIpcObject && squash(x.lastIpcObject.title).indexOf(label) !== -1 })
    }
    if (!t && o) {
      if (o.wmClass || o.desktopEntry)
        t = pick(function(x) { var c = cls(x); return c !== "" && (c === o.wmClass || c === o.desktopEntry) })
      for (var p = 0; !t && o.pids && p < o.pids.length; p++)
        t = pick(function(x) { return !!x.lastIpcObject && x.lastIpcObject.pid === o.pids[p] })
    }
    var app = squash(entry.app)
    if (!t && app) t = pick(function(x) { var c = x.lastIpcObject || {}; return squash(c.class).indexOf(app) !== -1 || squash(c.title).indexOf(app) !== -1 })
    if (t && t.wayland) { t.wayland.activate(); return true }
    if (o && o.desktopEntry) { var de = DesktopEntries.heuristicLookup(o.desktopEntry); if (de) { de.execute(); return true } }
    return false
  }

  // Click: Omarchy's own notifications carry an argv to run; anything else
  // gets its sender window focused.
  function open(entry) {
    var argv = null
    try { argv = JSON.parse(String(entry && entry.execArgv || "")) } catch (e) {}
    if (Array.isArray(argv) && argv.length) Quickshell.execDetached(argv.map(String))
    else if (!focusFor(entry)) return false
    dismiss(entry)
    return true
  }

  function clearAll() { hide(entries.map(function(e) { return e.key })) }

  FileView {
    id: stateFile
    path: feed.statePath
    printErrors: false
    onLoaded: {
      try {
        var state = JSON.parse(text())
        feed.focusMode = state.focus === true
        var hidden = ({})
        if (Array.isArray(state.dismissed)) state.dismissed.forEach(function(key) { hidden[String(key)] = true })
        feed.dismissed = hidden
      } catch (e) {}
      historyFile.reload()
    }
  }

  // A stored row (notifications/Store.js STORED) as the notch's entry. Omarchy
  // stamps rows in seconds; entries and notify-origins work in milliseconds.
  function toEntry(row) {
    return {
      key: String(row.key || ""), app: String(row.app || ""), appIcon: String(row.appIcon || ""),
      summary: String(row.summary || ""), body: String(row.body || ""),
      execArgv: String(row.execArgv || ""), originalId: row.originalId, urgency: Number(row.urgency),
      timestamp: Math.round(Number(row.ts || 0) * 1000)
    }
  }

  function parseRows(text) {
    try { var rows = JSON.parse(text); return Array.isArray(rows) ? rows : null } catch (e) { return null }
  }

  // history.json: closed and silenced rows, newest first. Dismissed keys that
  // have aged out of history are dropped so the state file doesn't grow.
  FileView {
    id: historyFile
    path: feed.notificationsDir + "/history.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var rows = feed.parseRows(text())
      if (!rows) return
      var all = rows.map(feed.toEntry).filter(function(e) { return e.key !== "" })
      var kept = ({})
      all.forEach(function(e) { if (feed.dismissed[e.key]) kept[e.key] = true })
      feed.dismissed = kept
      var out = all.filter(function(e) { return !kept[e.key] })
      out.sort(function(a, b) { return b.timestamp - a.timestamp })
      feed.entries = out.slice(0, 12)
      var newest = out.length ? out[0].timestamp : 0
      if (feed.newestKnown < 0) feed.lastSeen = newest
      else if (newest > feed.newestKnown && !feed.focusMode) feed.arrived(out[0])
      feed.newestKnown = Math.max(feed.newestKnown, newest)
    }
  }

  // Toasts that bypass DND (Omarchy's own "omarchy-action" ones, critical
  // notify-send, verification codes) sit in live.json while on screen. Announce
  // each in the notch, then dismiss the stock toast so it moves into history.
  property var liveSeen: ({})
  FileView {
    path: feed.notificationsDir + "/live.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var rows = feed.parseRows(text())
      if (!rows) return
      var fresh = rows.map(feed.toEntry).filter(function(e) { return e.key !== "" && !feed.liveSeen[e.key] })
      if (!fresh.length) return
      fresh.forEach(function(e) { feed.liveSeen[e.key] = true })
      Quickshell.execDetached(["omarchy-shell", "-q", "notifications", "dismissAll"])
      fresh.sort(function(a, b) { return b.timestamp - a.timestamp })
      if (!feed.focusMode) feed.arrived(fresh[0])
      feed.newestKnown = Math.max(feed.newestKnown, fresh[0].timestamp)
    }
  }

  // shortcut: Omarchy replaces these files on save, and a watch can miss a burst
  // (stock Bar.qml says the same of its toggles watch); a slow reload keeps us honest.
  Timer { interval: 10000; running: true; repeat: true; onTriggered: historyFile.reload() }
}

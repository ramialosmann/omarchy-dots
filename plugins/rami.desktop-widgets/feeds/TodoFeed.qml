import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."

// Open tasks from Tuxedo's todo.md (todo.txt lines: "(A) 2026-10-15 text +project due:2026-10-17",
// done lines start with "x "). Click focuses Tuxedo, or opens it.
PictureCard {
  id: root
  property var cfg: ({})
  readonly property string file: String(cfg && cfg.file ? cfg.file : "~/todo.md").replace(/^~/, Quickshell.env("HOME"))
  readonly property int maxRows: cfg && cfg.max ? Number(cfg.max) : 4
  property var tasks: []

  kind: "todo"
  payload: ({
    count: tasks.length,
    tasks: tasks.slice(0, maxRows).map(function(t) {
      return { text: t.text, pri: t.pri, tags: t.tags, due: root.dueLabel(t), rank: t.rank }
    })
  })
  onTapped: open()

  FileView {
    path: root.file
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.tasks = root.parse(text())
  }

  function parse(text) {
    var today = Qt.formatDate(new Date(), "yyyy-MM-dd"), out = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var l = lines[i].trim()
      if (!l || /^x\s/.test(l)) continue
      var pri = (/^\(([A-Z])\)\s+/.exec(l) || [])[1] || ""
      var due = (/(?:^|\s)due:(\d{4}-\d{2}-\d{2})/.exec(l) || [])[1] || ""
      var tags = (l.match(/(?:^|\s)[+@]\S+/g) || []).map(function(t) { return t.trim() }).join(" ")
      var text2 = l.replace(/^\([A-Z]\)\s+/, "").replace(/^\d{4}-\d{2}-\d{2}\s+/, "")
        .replace(/(?:^|\s)(due|t|rec):\S+/g, "").replace(/(?:^|\s)[+@]\S+/g, "").trim()
      var rank = !due ? 3 : (due < today ? 0 : (due === today ? 1 : 2))
      out.push({ text: text2, pri: pri, due: due, tags: tags, rank: rank })
    }
    out.sort(function(a, b) { return a.rank - b.rank || (a.pri || "Z").localeCompare(b.pri || "Z") || a.due.localeCompare(b.due) })
    return out
  }

  function dueLabel(t) {
    if (t.rank === 0) return "Overdue"
    if (t.rank === 1) return "Today"
    if (!t.due) return ""
    return Qt.formatDate(new Date(t.due + "T12:00:00"), "ddd")
  }

  function open() {
    var tops = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < tops.length; i++) {
      var c = tops[i].lastIpcObject
      if (c && c.class === "rami.tuxedo" && tops[i].wayland) { tops[i].wayland.activate(); return }
    }
    Quickshell.execDetached(["ghostty", "--class=rami.tuxedo", "--working-directory=" + Quickshell.env("HOME"), "-e", "tuxedo", "todo.md"])
  }
}

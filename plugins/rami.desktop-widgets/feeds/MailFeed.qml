import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The newest mail in Flectar Mail's inbox, read (never written) from its local
// database every 20 s, so read and deleted mail updates too. Click opens Flectar Mail.
PictureCard {
  id: root
  property var cfg: ({})
  readonly property int maxRows: cfg && cfg.max ? Number(cfg.max) : 2
  property var mails: []
  property int unread: 0

  kind: "mail"
  payload: ({
    unread: unread,
    mails: mails.map(function(m) { return { from: m.sender, subject: m.subject, when: root.when(m.date) } })
  })
  onTapped: Quickshell.execDetached(["omarchy-launch-or-focus", "com.flectar.mail", "uwsm-app -- flectar-mail"])

  Process {
    id: reader
    command: ["sqlite3", "-readonly", "-json", Quickshell.env("HOME") + "/.local/share/flectar-mail/flectar-mail.db",
      "SELECT coalesce(nullif(m.from_name, ''), m.from_addr, '') AS sender, m.subject, m.date,"
      + " sum(NOT m.is_read) OVER () AS unread"
      + " FROM messages m JOIN folders f ON f.id = m.folder_id WHERE f.role = 'inbox'"
      + " ORDER BY m.date DESC LIMIT " + root.maxRows]
    stdout: StdioCollector {
      onStreamFinished: {
        var rows = []
        try { rows = JSON.parse(text || "[]") } catch (e) {}
        root.mails = rows
        root.unread = rows.length ? rows[0].unread : 0
      }
    }
  }
  Timer {
    interval: 20000; repeat: true; running: true; triggeredOnStart: true
    onTriggered: if (!reader.running) reader.running = true
  }

  function when(ts) {
    var d = new Date(ts), now = new Date()
    return d.toDateString() === now.toDateString() ? Qt.formatTime(d, "h:mm AP") : Qt.formatDate(d, "ddd")
  }
}

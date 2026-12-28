import QtQuick
import Quickshell
import Quickshell.Io
import "ics.js" as Ics

// Calendar events from Radicale's own store (a local CalDAV server; renCal syncs through it):
// every occurrence from the 1st of this month through the next 13 months, re-read each minute
// (a few KB). Used by CalendarFeed and by the bar's island (rami.menubar/Activities.qml).
Item {
  id: root
  property string dir: Quickshell.env("HOME") + "/.local/share/radicale/collections/collection-root/" + Quickshell.env("USER")
  property var events: []   // [{ title, start, end, allDay }] in ms, sorted by start

  Process {
    id: reader
    command: ["sh", "-c", "cat \"$0\"/*/*.ics 2>/dev/null", root.dir]
    stdout: StdioCollector {
      onStreamFinished: {
        var t = new Date()
        root.events = Ics.occurrences(text, new Date(t.getFullYear(), t.getMonth(), 1).getTime(),
                                      new Date(t.getFullYear(), t.getMonth() + 13, 1).getTime())
      }
    }
  }
  Timer {
    interval: 60000; repeat: true; running: true; triggeredOnStart: true
    onTriggered: if (!reader.running) reader.running = true
  }
}

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Whether LocalSend is running (reachable from phones on the network); click opens it.
PictureCard {
  id: root
  property bool running: false

  kind: "localsend"
  payload: ({ running: running })
  onTapped: {
    Quickshell.execDetached(["omarchy-launch-or-focus", "localsend"])
    recheck.restart()
  }

  Process {
    id: probe
    command: ["pgrep", "-x", "localsend"]
    onExited: function(code) { root.running = code === 0 }
  }
  Timer {
    interval: 4000; repeat: true; running: root.visible; triggeredOnStart: true
    onTriggered: if (!probe.running) probe.running = true
  }
  Timer { id: recheck; interval: 1500; onTriggered: if (!probe.running) probe.running = true }
}

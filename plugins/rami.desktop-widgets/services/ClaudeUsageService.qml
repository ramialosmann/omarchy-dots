pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// Drives bin/claude-usage, which aggregates token spend out of the local
// Claude Code transcripts. See that script for why this reports measured
// spend and never a rate-limit percentage.
Item {
  id: root

  required property string helper
  property int windowHours: 5
  property int refreshSeconds: 60

  property var data: null
  property string error: ""
  property bool loading: proc.running

  readonly property var block: data && data.block ? data.block : null
  readonly property var week: data && data.week ? data.week : null
  readonly property var hourly: data && data.hourly ? data.hourly : []

  onWindowHoursChanged: refresh()

  function refresh() {
    if (!proc.running) proc.running = true
  }

  Process {
    id: proc
    command: [root.helper, String(root.windowHours)]

    stdout: StdioCollector {
      onStreamFinished: {
        var parsed = null
        try {
          parsed = JSON.parse(text)
        } catch (e) {
          root.error = "unreadable output from claude-usage"
          return
        }
        if (parsed && parsed.error) {
          root.error = String(parsed.error)
          return
        }
        root.error = ""
        root.data = parsed
      }
    }

    onExited: function(code) {
      if (code !== 0 && !root.data) root.error = "claude-usage exited " + code
    }
  }

  Timer {
    interval: root.refreshSeconds * 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}

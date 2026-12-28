import QtQuick
import ".."

// The timer tile: a face for the plugin's one countdown (TimerState.qml). Tap: idle -> pick a
// length -> run -> done -> idle; a tap while it runs stops it. Drawn by render/widgets/timer.mjs.
PictureCard {
  id: card

  required property var countdown
  readonly property var presets: [5, 10, 15, 25, 45, 60]   // minutes
  property bool picking: false
  readonly property string mode: picking ? "pick" : countdown.done ? "done" : countdown.end > 0 ? "run" : "idle"

  kind: "timer"
  payload: ({ mode: mode, left: mode === "run" ? countdown.remaining : 0, total: countdown.total,
              presets: presets, blink: countdown.blink })

  onTapped: function(name) {
    var was = mode
    picking = false
    if (name.charAt(0) === "m") countdown.start(parseInt(name.slice(1)))
    else if (was === "idle") picking = true
    else if (was !== "pick") countdown.stop()
  }
}

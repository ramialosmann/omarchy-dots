import QtQuick
import Quickshell
import ".."

// Analog clock: hour, minute and second; the dial is drawn in render/widgets/clock.mjs.
// Once a second, like the old QML card: each tick is one small new frame.
// Click opens GNOME Clocks (world clocks, alarms, timers; themed by Omarchy's gtk.css).
PictureCard {
  kind: "clock"
  onTapped: Quickshell.execDetached(["omarchy-launch-or-focus", "org.gnome.clocks", "--", "flatpak", "run", "org.gnome.clocks"])
  payload: ({ h: clock.date.getHours(), m: clock.date.getMinutes(), s: clock.date.getSeconds() })

  SystemClock { id: clock; precision: SystemClock.Seconds }
}

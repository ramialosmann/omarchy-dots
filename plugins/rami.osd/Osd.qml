import QtQuick
import Quickshell

// Since 4.5 the shell handles volume/brightness keys in-process and calls
// shell.summon("omarchy.osd", payload) instead of running omarchy-osd. With
// omarchy.osd disabled that summon was dropped, so the notch never saw it.
// As the clone of omarchy.osd this receives those summons and hands the same
// payload to the notch's `osd` IPC target (rami.menubar/Bar.qml).
Item {
  function open(payloadJson) {
    Quickshell.execDetached(["omarchy-shell", "-q", "osd", "show", payloadJson || "{}"])
  }
  function close() {}
}

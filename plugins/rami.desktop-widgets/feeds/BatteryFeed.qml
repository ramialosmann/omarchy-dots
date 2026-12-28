import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import ".."

PictureCard {
  id: root
  property var devices: []

  kind: "battery"
  active: devices.length > 0

  // Phone battery from KDE Connect; null while the phone is unpaired or off the network.
  property var phone: null
  Process {
    id: phoneProbe
    command: ["sh", "-c", "d=$(kdeconnect-cli -a --id-name-only 2>/dev/null | head -1); [ -n \"$d\" ] && busctl --user get-property org.kde.kdeconnect /modules/kdeconnect/devices/${d%% *}/battery org.kde.kdeconnect.device.battery charge isCharging | tr '\\n' ' ' && echo \"${d#* }\""]
    stdout: StdioCollector {
      onStreamFinished: {
        var m = /^i (\d+) b (true|false) (.+)$/.exec(text.trim())
        root.phone = m ? { name: m[3], percent: Number(m[1]), charging: m[2] === "true", type: "phone" } : null
      }
    }
  }
  Timer {
    interval: 60000; repeat: true; running: root.visible; triggeredOnStart: true
    onTriggered: if (!phoneProbe.running) phoneProbe.running = true
  }

  function type(d) {
    switch (d.type) {
      case UPowerDeviceType.Headset:
      case UPowerDeviceType.Headphones: return "headphones"
      case UPowerDeviceType.Mouse: return "mouse"
      case UPowerDeviceType.Keyboard: return "keyboard"
      case UPowerDeviceType.Phone: return "phone"
    }
    return d.isLaptopBattery ? "laptop" : "other"
  }

  // shortcut: tidies the model names seen so far ("AULA-F75 5.0 KB", "X11mouse1");
  // extend the patterns if another device reports something odd.
  function name(d) {
    if (d.isLaptopBattery) return "This laptop"
    var m = String(d.model || "").replace(/\s+\d+(\.\d+)?\s*(KB|MS)?$/i, "").trim()
    if (m === "" || /^X11/i.test(m)) {
      var t = type(d)
      return t === "mouse" ? "Mouse" : t === "keyboard" ? "Keyboard" : t === "headphones" ? "Headphones" : "Device"
    }
    return m
  }

  // Laptop first, then the phone, so the phone keeps a slot when four devices are connected.
  payload: {
    var list = devices.map(function(d) {
      return {
        name: root.name(d),
        percent: Math.round(Number(d.percentage || 0) * 100),
        charging: d.state === UPowerDeviceState.Charging,
        type: root.type(d)
      }
    })
    if (phone) list.splice(1, 0, phone)
    return { devices: list }
  }
}

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// System state shared by the status wing and the control centre: one instance
// on the bar root, so both screens read the same objects.
Item {
  id: sys

  // ---- network
  readonly property var devices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: {
    var best = null
    for (var i = 0; i < devices.length; i++) {
      var d = devices[i]
      if (d.type !== DeviceType.Wifi) continue
      if (!best || (d.connected && !best.connected)) best = d
    }
    return best
  }
  readonly property bool wired: devices.some(function(d) { return d.type === DeviceType.Wired && d.connected })
  readonly property var wifiNetworks: wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
  readonly property var wifiNetwork: wifiNetworks.find(function(n) { return n.connected }) || null
  readonly property bool wifiOn: Networking.wifiEnabled
  readonly property string wifiIcon: {
    if (wired && !wifiNetwork) return "lan"
    if (!wifiOn) return "signal_wifi_off"
    if (!wifiNetwork) return "signal_wifi_bad"
    return ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][Math.round((wifiNetwork.signalStrength || 0) * 4)]
  }
  readonly property string networkLabel: wifiNetwork ? wifiNetwork.name : (wired ? "Ethernet" : (wifiOn ? "Not connected" : "Off"))
  function toggleWifi() { Networking.wifiEnabled = !Networking.wifiEnabled }

  // ---- bluetooth
  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool btOn: !!adapter && adapter.enabled
  readonly property var btDevices: Bluetooth.devices ? Bluetooth.devices.values : []
  readonly property var btConnected: btDevices.filter(function(d) { return d.connected })
  readonly property string btIcon: !btOn ? "bluetooth_disabled" : (btConnected.length ? "bluetooth_connected" : "bluetooth")
  readonly property string btLabel: !btOn ? "Off" : (btConnected.length ? btConnected[0].name : "On")
  function toggleBt() { if (adapter) adapter.enabled = !adapter.enabled }

  // Moments for the notch: a device connecting, the charger going in or out.
  // `primed` skips whatever is already true at startup.
  signal moment(string icon, string message)
  property bool primed: false
  Timer { interval: 3000; running: true; onTriggered: sys.primed = true }
  property var knownConnected: []
  onBtConnectedChanged: {
    var names = btConnected.map(function(d) { return d.address || d.name })
    if (primed) {
      for (var i = 0; i < btConnected.length; i++) {
        var d = btConnected[i]
        if (knownConnected.indexOf(d.address || d.name) !== -1) continue
        var pct = d.batteryAvailable ? "  ·  " + Math.round((d.battery || 0) * 100) + "%" : ""
        var audio = String(d.icon || "").indexOf("audio") !== -1
        moment(audio ? "headphones" : "bluetooth_connected", (d.name || "Device") + pct)
      }
    }
    knownConnected = names
  }
  onChargingChanged: if (primed) moment(charging ? "battery_charging_full" : "battery_full",
    (charging ? "Charging" : "On battery") + "  ·  " + batPercent + "%")

  // ---- audio (the tracker is what binds `audio` on the node)
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var sinks: nodes.filter(function(n) { return n.isSink && !n.isStream && n.audio })
  readonly property var sources: nodes.filter(function(n) { return !n.isSink && !n.isStream && n.audio })
  // Playback streams = apps. A speaker tuning's output is a stream too but not an
  // app (same filter as the stock audio panel).
  readonly property var streams: nodes.filter(function(n) {
    return n.isStream && n.isSink && n.audio && String(n.name || "").indexOf("omarchy_speaker_tuning") !== 0
  })
  PwObjectTracker { objects: sys.sinks.concat(sys.sources).concat(sys.streams) }
  function streamLabel(n) {
    var p = n && n.properties ? n.properties : {}
    var l = p["application.name"] || n.description || p["media.name"] || n.name || "App"
    return l.toLowerCase() === "spotify" ? "Spotify" : l
  }
  function streamIcon(n) {
    var p = n && n.properties ? n.properties : {}
    return p["application.icon-name"] || p["application.process.binary"] || ""
  }
  function setNodeVolume(n, v, max) {
    if (!n || !n.audio) return
    n.audio.muted = false
    n.audio.volume = Math.max(0, Math.min(max || 1, v))
  }
  function nodeLabel(n) { return n ? (n.description || n.nickname || n.name || "Unknown") : "" }
  function useSink(n) { Pipewire.preferredDefaultAudioSink = n }
  function useSource(n) { Pipewire.preferredDefaultAudioSource = n }

  readonly property real micVolume: source && source.audio ? source.audio.volume : 0
  readonly property bool micMuted: source && source.audio ? source.audio.muted : false
  function setMicVolume(v) {
    if (!source || !source.audio) return
    source.audio.muted = false
    source.audio.volume = Math.max(0, Math.min(1, v))
  }
  function toggleMicMute() { if (source && source.audio) source.audio.muted = !source.audio.muted }
  readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
  readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
  readonly property string volIcon: muted || volume <= 0.001 ? "volume_off" : (volume < 0.5 ? "volume_down" : "volume_up")
  function setVolume(v) {
    if (!sink || !sink.audio) return
    sink.audio.muted = false
    sink.audio.volume = Math.max(0, Math.min(1, v))
  }
  function toggleMute() { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }

  // ---- battery (UPower reports 0..1)
  readonly property var bat: UPower.displayDevice
  readonly property bool hasBattery: !!bat && bat.isPresent
  readonly property int batPercent: hasBattery ? Math.round(bat.percentage * 100) : 0
  readonly property bool charging: hasBattery && (bat.state === UPowerDeviceState.Charging
    || (bat.state === UPowerDeviceState.FullyCharged && !UPower.onBattery))
  readonly property string batIcon: charging ? "battery_charging_full"
    : (batPercent >= 95 ? "battery_full" : "battery_" + Math.round(batPercent / 100 * 6) + "_bar")
  readonly property string batDetail: {
    if (!hasBattery) return ""
    var secs = charging ? bat.timeToFull : bat.timeToEmpty
    if (!secs || secs <= 0) return charging ? "Charging" : ""
    var h = Math.floor(secs / 3600), m = Math.round((secs % 3600) / 60)
    return (h > 0 ? h + "h " : "") + m + "m " + (charging ? "until full" : "left")
  }

  // ---- keyboard layout, shown only when more than one is configured
  property string kbLabel: ""
  Process {
    id: kbProc
    running: true
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var kbs = JSON.parse(text).keyboards || []
          var main = kbs.find(function(k) { return k.main }) || kbs[0]
          var many = main && String(main.layout || "").indexOf(",") !== -1
          sys.kbLabel = many ? String(main.active_keymap || "").slice(0, 2).toUpperCase() : ""
        } catch (e) { sys.kbLabel = "" }
      }
    }
  }
  function nextLayout() { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]) }
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (event.name === "activelayout") kbProc.running = true }
  }
}

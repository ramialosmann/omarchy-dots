import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Ui

// Island-style replacement for omarchy.bar: a left wing (menu, app, spaces),
// the island in the middle (clock, live activity, control centre) and a right
// wing of status icons. The only stock widgets left are hosted through `Slot`,
// so this file still carries the host contract widgets call on `bar` (see
// /usr/share/omarchy/shell/plugins/bar/Bar.qml).
//
// shell.json `bar.layout` only feeds the hosted entries: the spaces widget
// (with its inline settings) and the hidden agents/monitor/background panels.
Item {
  id: root

  // ---- injected by the shell (only declared properties are set)
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var barWidgetRegistry: ({ widgets: ({}) })
  property var pluginRegistry: null
  property var barConfig: ({})
  property var shell: null
  property var manifest: null

  // ---- read by the rest of the shell (notifications, panels)
  property bool barHidden: false
  readonly property string position: "top"
  readonly property bool vertical: false
  readonly property int barSize: Style.bar.sizeHorizontal
  // Hosted panels (Wi-Fi, Bluetooth, agents, monitor) and tooltips; Nerd Font icons come in as fallback.
  property string fontFamily: "Inter Variable"

  // ---- read by hosted widgets
  readonly property var layoutConfig: {
    var l = barConfig && barConfig.layout ? barConfig.layout : {}
    return { left: Array.isArray(l.left) ? l.left : [], center: [], right: Array.isArray(l.right) ? l.right : [] }
  }
  readonly property bool transparent: !!(barConfig && barConfig.transparent === true)
  property color foreground: Color.bar.text
  // shortcut: transparent mode keeps the theme text colour instead of the stock
  // bar's wallpaper-contrast probe (omarchy-bar-text-color); port it if needed.
  property color barForeground: Color.bar.text
  property color background: Color.bar.background
  property color urgent: Color.bar.active
  property bool foregroundAnimationEnabled: true
  property bool centerSectionRevealHeld: false
  property bool centerHoverRevealSuppressed: false
  property var activePopout: null
  property var clickTargets: []
  property var moduleSlots: []
  property var pluginBarApis: ({})

  Behavior on background { ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }

  function entryId(entry) {
    if (typeof entry === "string") return entry
    return entry && entry.id ? String(entry.id) : ""
  }

  function entrySettings(entry) {
    var copy = {}
    if (entry && typeof entry === "object") for (var k in entry) if (k !== "id") copy[k] = entry[k]
    return copy
  }

  // ---- popouts and click targets
  function requestPopout(owner) {
    if (activePopout === owner) return
    if (activePopout) {
      if ("closeForPopoutSwitch" in activePopout) activePopout.closeForPopoutSwitch()
      else if ("close" in activePopout) activePopout.close()
    }
    activePopout = owner
  }
  function releasePopout(owner) { if (activePopout === owner) activePopout = null }

  function registerClickTarget(target) {
    if (!target || clickTargets.indexOf(target) !== -1) return
    clickTargets = clickTargets.concat([target])
  }
  function unregisterClickTarget(target) { clickTargets = clickTargets.filter(function(t) { return t !== target }) }

  function registerModuleSlot(slot) { if (moduleSlots.indexOf(slot) === -1) moduleSlots = moduleSlots.concat([slot]) }
  function unregisterModuleSlot(slot) { moduleSlots = moduleSlots.filter(function(s) { return s !== slot }) }

  function setCenterHoverRevealSuppressed(value) { centerHoverRevealSuppressed = !!value }
  function run(command) { if (command) Util.execDetached(command) }

  function targetWindow(target) { return target && target.QsWindow ? target.QsWindow.window : null }
  function targetBelongsToWindow(target, window) { return !!target && !!window && targetWindow(target) === window }

  function moduleWidgets(id) {
    var out = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var s = moduleSlots[i]
      if (s && s.activeItem && s.moduleName === String(id || "")) out.push(s.activeItem)
    }
    return out
  }

  function isPanel(item) {
    return !!item && typeof item.open === "function" && typeof item.close === "function" && item.opened !== undefined
  }

  // Panels in one region of one bar surface, in layout order — Tab/Shift-Tab
  // inside an open panel walks these.
  function panelSlots(region, window) {
    var out = []
    var entries = layoutConfig[region] || []
    for (var i = 0; i < entries.length; i++) {
      var id = entryId(entries[i])
      for (var j = 0; j < moduleSlots.length; j++) {
        var s = moduleSlots[j]
        if (!s || s.region !== region || s.moduleName !== id) continue
        if (window && targetWindow(s) !== window) continue
        if (!isPanel(s.activeItem) || !s.activeItem.visible || s.width <= 0) continue
        out.push(s)
        break
      }
    }
    return out
  }

  function switchPanelFrom(owner, direction) {
    var current = null
    for (var i = 0; i < moduleSlots.length; i++) if (moduleSlots[i] && moduleSlots[i].activeItem === owner) current = moduleSlots[i]
    if (!current) return false
    var slots = panelSlots(current.region, targetWindow(current))
    var at = slots.indexOf(current)
    if (slots.length < 2 || at < 0) return false
    var next = slots[(at + (direction < 0 ? -1 : 1) + slots.length) % slots.length]
    next.activeItem.open()
    return true
  }

  function panelWidgetIdAt(region, index) {
    var s = panelSlots(String(region || ""), null)[Math.round(Number(index)) - 1]
    return s ? s.moduleName : ""
  }

  // A hotkey acts on the copy that is open, else the one on the focused output.
  function findPanelWidget(id) {
    var focused = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""
    var first = null, onFocused = null
    for (var i = 0; i < moduleSlots.length; i++) {
      var s = moduleSlots[i]
      if (!s || s.moduleName !== String(id || "") || !isPanel(s.activeItem)) continue
      if (s.activeItem.opened === true) return s.activeItem
      var w = targetWindow(s)
      if (!onFocused && w && w.screen && w.screen.name === focused) onFocused = s.activeItem
      if (!first) first = s.activeItem
    }
    return onFocused || first
  }
  function summonBarWidget(id) { var it = findPanelWidget(id); if (!it) return false; it.open(); return true }
  function hideBarWidget(id) { var it = findPanelWidget(id); if (!it) return false; it.close(); return true }
  function isBarWidgetOpen(id) { var it = findPanelWidget(id); return !!it && it.opened === true }

  function toggleTransparency() {
    if (!shell || typeof shell.mutateShellConfig !== "function") return
    var next = !root.transparent
    shell.mutateShellConfig(function(config) {
      if (!config.bar || typeof config.bar !== "object") config.bar = {}
      config.bar.transparent = next
    })
  }

  // ---- third-party widgets get a scoped facade, as under the stock bar
  Component { id: apiComponent; PluginBarApi { } }

  function apiFor(pluginId, moduleName) {
    if (pluginBarApis[pluginId]) return pluginBarApis[pluginId]
    var pluginShell = shell && typeof shell.pluginShellForBarEntry === "function"
      ? shell.pluginShellForBarEntry(pluginId, moduleName) : null
    var api = apiComponent.createObject(root, {
      pluginId: pluginId,
      moduleName: moduleName,
      shell: pluginShell,
      _showTooltip: function(t, text) { root.showTooltip(t, text) },
      _hideTooltip: function(t) { root.hideTooltip(t) },
      _registerClickTarget: function(t) { root.registerClickTarget(t) },
      _unregisterClickTarget: function(t) { root.unregisterClickTarget(t) },
      _requestPopout: function(o) { root.requestPopout(o) },
      _releasePopout: function(o) { root.releasePopout(o) },
      _switchPanelFrom: function(o, d) { return root.switchPanelFrom(o, d) },
      _targetBelongsToWindow: function(t, w) { return root.targetBelongsToWindow(t, w) },
      _moduleWidgets: function(id) { return id === moduleName ? root.moduleWidgets(id) : [] },
      _run: function(c) { root.run(c) }
    })
    var props = ["foreground", "barForeground", "background", "urgent", "fontFamily", "position",
                 "vertical", "barSize", "transparent", "foregroundAnimationEnabled"]
    props.forEach(function(p) { api[p] = Qt.binding(function() { return root[p] }) })
    api.activePopout = Qt.binding(function() { return root.activePopout })
    api.layoutConfig = Qt.binding(function() { return JSON.parse(JSON.stringify(root.layoutConfig)) })
    var next = {}
    for (var k in pluginBarApis) next[k] = pluginBarApis[k]
    next[pluginId] = api
    pluginBarApis = next
    return api
  }

  // ---- tooltips (same timing as the stock bar)
  property var tooltipTarget: null
  property string tooltipText: ""
  property bool tooltipShown: false

  function hovered(t) { return !!t && t.visible !== false && t.opacity !== 0 && t.tooltipHovered === true }

  function showTooltip(target, text) {
    tooltipShown = false
    tooltipTarget = hovered(target) && text ? target : null
    tooltipText = tooltipTarget ? String(text) : ""
    if (tooltipTarget) tooltipTimer.restart()
  }
  function hideTooltip(target) {
    if (tooltipTarget !== target) return
    tooltipTimer.stop()
    tooltipTarget = null
    tooltipText = ""
    tooltipShown = false
  }

  Timer {
    id: tooltipTimer
    interval: 400
    onTriggered: if (root.hovered(root.tooltipTarget)) root.tooltipShown = true
  }
  Timer {
    interval: 100
    running: root.tooltipShown
    repeat: true
    onTriggered: if (!root.hovered(root.tooltipTarget)) root.hideTooltip(root.tooltipTarget)
  }

  // ---- `omarchy toggle bar` flag (ported from the stock bar)
  Process {
    id: barHiddenProbe
    running: true
    command: ["bash", "-c", "[[ -f $HOME/.local/state/omarchy/toggles/bar-off ]] && echo yes || echo no"]
    stdout: SplitParser { onRead: function(line) { root.barHidden = String(line).trim() === "yes" } }
  }
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/toggles"
    watchChanges: true
    printErrors: false
    onFileChanged: barHiddenProbe.running = true
  }
  IpcHandler {
    target: "omarchy.bar"
    function syncHidden(): void { barHiddenProbe.running = true }
  }

  // ---- OSD: the stock omarchy.osd plugin is disabled; volume, brightness and
  // media keys send their payload here instead and it shows in the notch.
  signal osd(var payload)
  signal islandToggle()
  IpcHandler {
    target: "osd"
    function show(payloadJson: string): string {
      try { root.osd(JSON.parse(payloadJson || "{}")) } catch (e) { return "error" }
      return "ok"
    }
    function close(): string { return "ok" }
    function state(): string { return "closed" }
    function ping(): string { return "ok" }
  }
  // For key bindings: `omarchy-shell island toggle` / `next`.
  IpcHandler {
    target: "island"
    function toggle(): void { root.islandToggle() }
    function next(): void { activityState.next() }
    function replay(): void { activityState.match.replay() }
  }
  Connections {
    target: notifFeed
    function onFocusModeChanged() {
      if (sysState.primed) root.osd({ material: notifFeed.focusMode ? "do_not_disturb_on" : "do_not_disturb_off", message: notifFeed.focusMode ? "Focus on" : "Focus off", duration: 1600 })
    }
  }
  Connections {
    target: sysState
    function onMoment(icon, message) { root.osd({ material: icon, message: message, duration: 2200 }) }
  }

  // ---- shared state for every screen
  Sys { id: sysState }
  Activities { id: activityState; sys: sysState; footballTeam: String(root.barConfig && root.barConfig.footballTeam || ""); player: root.media ? root.media.activePlayer : null }
  NotificationFeed { id: notifFeed; shell: root.shell }
  Connections { target: activityState.match; function onAnnounced(kind) { if (kind !== "off" && !notifFeed.focusMode) notifFeed.play(kind) } }
  AlbumTint { id: albumTint; player: root.media ? root.media.activePlayer : null }

  function serviceProxy(id) {
    return shell && typeof shell.firstPartyServiceFor === "function" ? shell.firstPartyServiceFor(id) : null
  }
  readonly property var media: serviceProxy("omarchy.media")
  readonly property var nightlight: serviceProxy("omarchy.nightlight")
  readonly property var idle: serviceProxy("omarchy.idle")
  function firstParty(id) { return id === "omarchy.nightlight" ? nightlight : (id === "omarchy.idle" ? idle : media) }

  // Hyprland's gaps_out, so the wings and their panels end where the windows do
  // (Style.gapsOut is half of it).
  property int edgeGap: 15
  Process {
    id: gapsProbe
    running: true
    command: ["hyprctl", "getoption", "general:gaps_out", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var n = parseInt((/"css": "(\d+)/.exec(text) || [])[1])
        if (!isNaN(n)) root.edgeGap = Math.max(Style.spacing.sm, n)
      }
    }
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (event.name === "configreloaded") gapsProbe.running = true }
  }

  readonly property int wingHeight: barSize + 2
  readonly property int zone: wingHeight + 8

  function entriesNamed(ids) {
    var all = (layoutConfig.left || []).concat(layoutConfig.right || [])
    return all.filter(function(e) { return ids.indexOf(entryId(e)) !== -1 })
  }

  // ---- hidden hosts for the stock panels still used (agents, monitor,
  // wallpaper). Stock panels place themselves below the window that hosts
  // their button, measured by its full height — under the 640px bar window
  // they landed at the bottom of the screen. This strip is exactly bar-high,
  // fully click-through, and parks the buttons under the right wing.
  Variants {
    model: Quickshell.screens
    delegate: Component {
      PanelWindow {
        required property var modelData
        screen: modelData
        anchors { top: true; left: true; right: true }
        implicitHeight: root.zone
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        surfaceFormat.opaque: false
        mask: Region {}
        WlrLayershell.namespace: "rami-menubar-host"
        WlrLayershell.layer: WlrLayer.Top
        Item {
          anchors.right: parent.right
          anchors.rightMargin: 60
          width: 0
          height: root.wingHeight
          y: 4
          clip: true
          Row {
            Repeater {
              model: root.entriesNamed(["omarchy.agents", "omarchy.monitor", "omarchy.background", "omarchy.network", "omarchy.bluetooth"])
              Slot { required property var modelData; entry: modelData; region: "right" }
            }
          }
        }
      }
    }
  }

  // ---- one surface per screen: wings + island, click-through elsewhere
  Variants {
    model: Quickshell.screens

    delegate: Component {
      PanelWindow {
        id: barWindow
        required property var modelData
        screen: modelData

        anchors { top: true; left: true; right: true }
        // Tall enough for the expanded island; only `zone` is reserved.
        implicitHeight: 640
        exclusionMode: root.barHidden ? ExclusionMode.Ignore : ExclusionMode.Normal
        exclusiveZone: root.barHidden ? 0 : root.zone
        margins.top: root.barHidden ? -implicitHeight : 0
        color: "transparent"
        surfaceFormat.opaque: false
        WlrLayershell.namespace: "rami-menubar"
        WlrLayershell.layer: WlrLayer.Top
        // The island and the right pill's panel are each other's exclusive.
        property bool panelOpen: false
        property var trayItem: null          // the tray app whose menu is open
        readonly property bool anyOpen: panelOpen || island.expanded || !!trayItem
        function closeAll() { panelOpen = false; island.expanded = false; trayItem = null }
        onPanelOpenChanged: if (panelOpen) { island.expanded = false; trayItem = null }
        onTrayItemChanged: { trayMenu.stack = []; if (trayItem) { panelOpen = false; island.expanded = false } }
        Connections {
          target: island
          function onExpandedChanged() { if (island.expanded) { barWindow.panelOpen = false; barWindow.trayItem = null } }
        }

        WlrLayershell.keyboardFocus: anyOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        mask: Region {
          Region { item: leftWing }
          Region { item: island }
          Region { item: island.bubble.visible ? island.bubble : null }
          Region { item: rightWing }
          Region { item: barWindow.panelOpen ? controlPanel : null }
          Region { item: barWindow.trayItem ? trayMenu : null }
        }

        HyprlandFocusGrab {
          windows: [barWindow]
          active: barWindow.anyOpen
          onCleared: barWindow.closeAll()
        }

        Item {
          anchors.fill: parent
          focus: barWindow.anyOpen
          Keys.onEscapePressed: barWindow.closeAll()

          Wing {
            id: leftWing
            tint: albumTint
            x: root.edgeGap
            y: 4
            height: root.wingHeight

            Item {
              width: logo.implicitWidth + Style.spacing.md * 2
              height: parent.height
              Highlight { on: logoHover.hovered }
              HoverHandler { id: logoHover }
              Text {
                renderType: Text.CurveRendering
                id: logo
                anchors.centerIn: parent
                text: "\uf31a"   // nf-linux-tux
                color: Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.body + 3
              }
              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(m) {
                  root.run(m.button === Qt.RightButton ? "xdg-terminal-exec"
                    : "omarchy-shell shell toggle omarchy.menu '{\"menu\":\"root\"}'")
                }
              }
            }

            // Workspaces before the app name: the name's width changes per window,
            // so anything after it would shift under the pointer.
            Repeater {
              model: root.entriesNamed(["tornikegomareli.spaces"])
              Slot { required property var modelData; entry: modelData; region: "left"; anchors.verticalCenter: parent.verticalCenter }
            }

            AppTitle { bar: root; anchors.verticalCenter: parent.verticalCenter }
          }

          Island {
            id: island
            anchors.horizontalCenter: parent.horizontalCenter
            y: 4
            bar: root
            sys: sysState
            feed: notifFeed
            activities: activityState
            media: root.media
            tint: albumTint
            screenName: barWindow.screen ? barWindow.screen.name : ""
            focusedScreen: !!Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === screenName
          }

          Wing {
            id: rightWing
            tint: albumTint
            anchors.right: parent.right
            anchors.rightMargin: root.edgeGap
            y: 4
            height: root.wingHeight

            Tray {
              height: parent.height
              onMenuRequested: function(item) { barWindow.trayItem = barWindow.trayItem === item ? null : item }
            }

            Item {
              width: icons.implicitWidth
              height: parent.height
              Highlight { on: iconsHover.hovered || barWindow.panelOpen }
              HoverHandler { id: iconsHover }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: barWindow.panelOpen = !barWindow.panelOpen
                onWheel: function(w) { sysState.setVolume(sysState.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05)) }
              }
              StatusIcons {
                id: icons
                height: parent.height
                sys: sysState
                feed: notifFeed
                onBellClicked: island.expanded = !island.expanded
              }
            }
          }
        }

        // A tray app's menu (right-click), under the right pill. Submenus push
        // onto `stack`; a QsMenuEntry is itself a menu handle.
        RectangularShadow {
          anchors.fill: trayMenu
          opacity: trayMenu.opacity
          scale: trayMenu.scale
          transformOrigin: Item.TopRight
          radius: Style.cornerRadius
          offset.y: 8
          blur: 28
          color: Qt.rgba(0, 0, 0, 0.45)
        }
        Rectangle {
          id: trayMenu
          property var stack: []
          anchors.right: parent.right
          anchors.rightMargin: root.edgeGap
          y: root.zone
          width: 250
          height: menuCol.implicitHeight + Style.spacing.sm * 2
          radius: Style.cornerRadius
          color: Color.background
          transformOrigin: Item.TopRight
          scale: barWindow.trayItem ? 1 : 0.92
          opacity: barWindow.trayItem ? 1 : 0
          visible: opacity > 0
          Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
          Behavior on opacity { NumberAnimation { duration: 140 } }

          Edge {}

          QsMenuOpener {
            id: menuOpener
            menu: trayMenu.stack.length ? trayMenu.stack[trayMenu.stack.length - 1]
              : (barWindow.trayItem ? barWindow.trayItem.menu : null)
          }

          Column {
            id: menuCol
            x: Style.spacing.sm; y: Style.spacing.sm
            width: parent.width - Style.spacing.sm * 2

            Rectangle {
              visible: trayMenu.stack.length > 0
              width: parent.width; height: Style.spacing.popupRowHeight; radius: Style.cornerRadius
              color: backArea.containsMouse ? Util.alpha(Color.foreground, 0.12) : "transparent"
              Row {
                x: Style.spacing.controlPaddingX; spacing: 6
                anchors.verticalCenter: parent.verticalCenter
                Icon { name: "arrow_back"; size: 16; color: Color.foreground; anchors.verticalCenter: parent.verticalCenter }
                Label { text: "Back"; color: Color.foreground; font.pixelSize: Style.font.bodySmall; anchors.verticalCenter: parent.verticalCenter }
              }
              MouseArea { id: backArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: trayMenu.stack = trayMenu.stack.slice(0, -1) }
            }

            Repeater {
              model: menuOpener.children
              Rectangle {
                id: entryRow
                required property var modelData
                readonly property bool sep: modelData.isSeparator
                width: parent.width
                height: sep ? 9 : Style.spacing.popupRowHeight
                radius: Style.cornerRadius
                color: entryArea.containsMouse ? Util.alpha(Color.foreground, 0.12) : "transparent"
                Rectangle { visible: entryRow.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Util.alpha(Color.foreground, 0.12) }
                Row {
                  visible: !entryRow.sep
                  x: Style.spacing.controlPaddingX; spacing: 8
                  anchors.verticalCenter: parent.verticalCenter
                  Icon { visible: entryRow.modelData.checkState === Qt.Checked; name: "check"; size: 16; color: Color.accent; anchors.verticalCenter: parent.verticalCenter }
                  Image { visible: String(entryRow.modelData.icon || "") !== ""; width: 16; height: 16; sourceSize: Qt.size(64, 64); mipmap: true; source: entryRow.modelData.icon; anchors.verticalCenter: parent.verticalCenter }
                  Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: entryRow.modelData.text
                    width: Math.min(implicitWidth, entryRow.width - 64)
                    elide: Text.ElideRight
                    color: entryRow.modelData.enabled ? Color.foreground : Util.alpha(Color.foreground, 0.4)
                    font.pixelSize: Style.font.bodySmall
                  }
                }
                Icon {
                  visible: !entryRow.sep && entryRow.modelData.hasChildren
                  name: "chevron_right"; size: 16
                  color: Util.alpha(Color.foreground, 0.6)
                  anchors.right: parent.right; anchors.rightMargin: 6
                  anchors.verticalCenter: parent.verticalCenter
                }
                MouseArea {
                  id: entryArea
                  anchors.fill: parent
                  enabled: !entryRow.sep && entryRow.modelData.enabled
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    if (entryRow.modelData.hasChildren) trayMenu.stack = trayMenu.stack.concat([entryRow.modelData])
                    else { entryRow.modelData.triggered(); barWindow.trayItem = null }
                  }
                }
              }
            }
          }
        }

        // The right pill's Control Centre, hanging under the pill.
        RectangularShadow {
          anchors.fill: controlPanel
          opacity: controlPanel.opacity
          scale: controlPanel.scale
          transformOrigin: Item.TopRight
          radius: Style.cornerRadius
          offset.y: 8
          blur: 28
          color: Qt.rgba(0, 0, 0, 0.45)
        }
        Rectangle {
          id: controlPanel
          anchors.right: parent.right
          anchors.rightMargin: root.edgeGap
          y: root.zone
          width: panelContent.implicitWidth + Style.spacing.popupPadding * 2
          height: panelContent.implicitHeight + Style.spacing.popupPadding * 2
          radius: Style.cornerRadius
          color: Color.background
          transformOrigin: Item.TopRight
          scale: barWindow.panelOpen ? 1 : 0.92
          opacity: barWindow.panelOpen ? 1 : 0
          visible: opacity > 0
          Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
          Behavior on opacity { NumberAnimation { duration: barWindow.panelOpen ? 200 : 140 } }
          Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

          Edge {}
          ControlPanel {
            id: panelContent
            x: Style.spacing.popupPadding
            y: Style.spacing.popupPadding
            width: implicitWidth
            bar: root
            sys: sysState
            feed: notifFeed
            screenName: barWindow.screen ? barWindow.screen.name : ""
            shown: barWindow.panelOpen
            onCloseRequested: barWindow.panelOpen = false
          }
        }

        PopupWindow {
          id: tooltipWindow
          visible: root.tooltipShown && root.tooltipText !== "" && root.targetBelongsToWindow(root.tooltipTarget, barWindow)
          color: "transparent"
          implicitWidth: Math.ceil(bubble.implicitWidth)
          implicitHeight: Math.ceil(bubble.implicitHeight)

          anchor {
            id: tooltipAnchor
            window: barWindow
            adjustment: PopupAdjustment.Slide
            edges: Edges.Top | Edges.Left
            gravity: Edges.Bottom | Edges.Right
            rect.width: 1
            rect.height: 1
            onAnchoring: {
              var t = root.tooltipTarget
              if (!root.targetBelongsToWindow(t, barWindow)) return
              var p = barWindow.contentItem.mapFromItem(t, t.width / 2 - tooltipWindow.implicitWidth / 2, t.height + 6)
              tooltipAnchor.rect.x = Math.round(p.x)
              tooltipAnchor.rect.y = Math.round(p.y)
            }
          }

          BorderSurface {
            id: bubble
            implicitWidth: tipLabel.implicitWidth + 20
            implicitHeight: tipLabel.implicitHeight + 14
            color: Color.tooltip.background
            borderSpec: Border.surfaceSpec("tooltip", "border", Color.tooltip.border, 1)
            radius: Style.cornerRadius
            Text {
              renderType: Text.CurveRendering
              id: tipLabel
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: root.tooltipText
              color: Color.tooltip.text
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }
  }

  // The pill behind a wing item while it is hovered or its panel is open.
  component Highlight: Rectangle {
    property bool on: false
    anchors.fill: parent
    anchors.topMargin: 3
    anchors.bottomMargin: 3
    radius: Math.max(0, Style.cornerRadius - 3)
    color: Util.alpha(Color.foreground, 0.10)
    opacity: on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
  }

  Component { id: appTitleComponent; AppTitle { } }

  // One layout entry: a native `menubar.*` item or a hosted registry widget.
  component Slot: Item {
    id: slot

    required property var entry
    property string region: ""
    readonly property string moduleName: root.entryId(entry)
    readonly property var moduleSettings: root.entrySettings(entry)
    readonly property bool isNative: moduleName.indexOf("menubar.") === 0
    readonly property var registryEntry: {
      var w = root.barWidgetRegistry ? root.barWidgetRegistry.widgets : null
      return !isNative && w && w[moduleName] ? w[moduleName] : null
    }
    readonly property bool firstParty: !!(registryEntry && registryEntry.metadata && registryEntry.metadata.firstParty === true)
    readonly property var activeItem: loader.item

    implicitWidth: activeItem && activeItem.visible ? activeItem.implicitWidth : 0
    implicitHeight: activeItem && activeItem.visible ? activeItem.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: root.registerModuleSlot(slot)
    Component.onDestruction: root.unregisterModuleSlot(slot)

    Loader {
      id: loader
      anchors.fill: parent
      sourceComponent: slot.moduleName === "menubar.app" ? appTitleComponent
        : (slot.registryEntry ? slot.registryEntry.component : null)
      onLoaded: { slot.injectProps(); Qt.callLater(slot.injectProps) }
    }

    // Same underline the stock bar draws under a widget whose panel is open.
    Rectangle {
      visible: opacity > 0
      opacity: root.activePopout && root.activePopout === slot.activeItem ? 0.9 : 0
      color: Color.accent
      radius: height / 2
      width: Math.max(Style.space(10), Math.round(slot.width * 0.55))
      height: Style.space(2)
      x: Math.round((slot.width - width) / 2)
      y: slot.height - height - Style.space(2)
      Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }

    onModuleSettingsChanged: injectProps()

    function injectProps() {
      var t = activeItem
      if (!t) return
      if ("bar" in t) t.bar = isNative || firstParty ? root : root.apiFor(moduleName, moduleName)
      if ("moduleName" in t) t.moduleName = moduleName
      if ("settings" in t) t.settings = moduleSettings
    }
  }
}

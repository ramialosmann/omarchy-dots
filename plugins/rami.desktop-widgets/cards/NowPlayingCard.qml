pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import qs.Commons
import ".."

// Now playing, in the manner of Apple Music's widget.
//
// Player choice: Spotify when it is playing, otherwise whatever is playing,
// otherwise the player you were last listening to (paused), otherwise an open
// Spotify. Sticking with the last-played player is what stops the card from
// jumping to some idle browser tab the moment you pause.
//
// MPRIS position does not update by itself in Quickshell: the player object
// only recomputes it when positionChanged() is emitted, which a 1 Hz timer
// does while playing. Nothing on this card animates continuously — see the
// Timer below for why that matters on a full-screen layer surface.
Card {
  id: root

  // ------------------------------------------------------------------ player

  readonly property var players: Mpris.players ? Mpris.players.values : []
  property var lastPlayer: null

  function nameOf(p) { return String(p.desktopEntry || p.identity || p.dbusName || "").toLowerCase() }
  function isSpotify(p) { return nameOf(p).indexOf("spotify") !== -1 }
  function hasTrack(p) { return !!p && String(p.trackTitle || "") !== "" }

  readonly property var player: {
    var ps = players
    var spotifyPlaying = null, playing = null
    for (var i = 0; i < ps.length; i++) {
      var p = ps[i]
      if (!p || !p.isPlaying || !hasTrack(p)) continue
      if (!spotifyPlaying && isSpotify(p)) spotifyPlaying = p
      if (!playing) playing = p
    }
    if (spotifyPlaying) return spotifyPlaying
    if (playing) return playing
    if (lastPlayer && ps.indexOf(lastPlayer) !== -1 && hasTrack(lastPlayer)) return lastPlayer
    for (var j = 0; j < ps.length; j++) {
      if (ps[j] && isSpotify(ps[j]) && hasTrack(ps[j])) return ps[j]
    }
    return null
  }

  readonly property bool playing: !!player && player.isPlaying

  onPlayerChanged: {
    if (player && player.isPlaying) lastPlayer = player
    refreshPosition()
  }
  onPlayingChanged: {
    if (playing) lastPlayer = player
    refreshPosition()
  }

  active: !!player

  readonly property string trackKey: player
    ? [player.trackTitle, player.trackArtist, player.trackArtUrl].join("\u0001") : ""
  readonly property string artUrl: player ? String(player.trackArtUrl || "") : ""
  readonly property string sourceName: {
    if (!player) return ""
    if (isSpotify(player)) return "SPOTIFY"
    return String(player.identity || player.desktopEntry || "MEDIA").toUpperCase()
  }

  // ---------------------------------------------------------------- position

  readonly property bool canSeek: !!player && player.canSeek && player.positionSupported
  readonly property real length: player && player.lengthSupported ? Math.max(0, player.length) : 0
  readonly property real livePosition: player && player.positionSupported ? Math.max(0, player.position) : 0

  // After a seek, hold the bar at the target until the player reports a
  // position near it, so it does not snap back for a beat while Spotify
  // catches up.
  property real seekHold: -1
  readonly property real position: seekHold >= 0 ? seekHold : Math.min(livePosition, length > 0 ? length : livePosition)

  onLivePositionChanged: {
    if (seekHold >= 0 && Math.abs(livePosition - seekHold) < 1.5) seekHold = -1
  }

  function refreshPosition() {
    if (player && player.positionSupported) player.positionChanged()
  }

  function seekTo(frac) {
    if (!canSeek || length <= 0) return
    var t = Math.max(0, Math.min(1, frac)) * length
    seekHold = t
    seekRelease.restart()
    player.position = t
  }

  Timer {
    id: seekRelease
    interval: 1200
    onTriggered: root.seekHold = -1
  }

  // Once a second, deliberately not per frame. The widget layer is a single
  // full-screen surface, so any continuous animation makes Qt hand Hyprland a
  // whole new 1920x1054 frame sixty times a second — enough on an iGPU to make
  // Spotify stutter. At 1 Hz the bar steps ~2px on a three-minute song.
  Timer {
    interval: 1000
    repeat: true
    running: root.visible && root.playing && !!root.player && root.player.positionSupported
    onTriggered: root.refreshPosition()
  }

  onTrackKeyChanged: {
    seekHold = -1
    refreshPosition()
    textSwap.restart()
  }

  function clock(sec) {
    sec = Math.max(0, Math.floor(sec))
    var h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60), s = sec % 60
    var ss = (s < 10 ? "0" : "") + s
    return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + ss : m + ":" + ss
  }

  // -------------------------------------------------------------- track text

  // What is on screen lags the real track by one short fade, so a change reads
  // as a transition instead of a flicker (Spotify also sends metadata twice).
  property string shownTitle: ""
  property string shownArtist: ""

  function syncText() {
    shownTitle = player ? String(player.trackTitle || "") : ""
    shownArtist = player ? String(player.trackArtist || "") : ""
  }

  Component.onCompleted: {
    syncText()
    refreshPosition()
  }

  SequentialAnimation {
    id: textSwap
    NumberAnimation { target: textBlock; property: "opacity"; to: 0; duration: 140; easing.type: Easing.InQuad }
    ScriptAction { script: root.syncText() }
    PropertyAction { target: textShift; property: "y"; value: 5 }
    ParallelAnimation {
      NumberAnimation { target: textBlock; property: "opacity"; to: 1; duration: 280; easing.type: Easing.OutCubic }
      NumberAnimation { target: textShift; property: "y"; to: 0; duration: 320; easing.type: Easing.OutCubic }
    }
  }

  // ------------------------------------------------------------------ layout

  // A round album disc inside a progress ring, the title centred under it and
  // a small dark capsule of controls. Clicking the disc plays/pauses.
  surface: false
  padding: 0

  ThemePalette { id: pal }

  readonly property real discSize: 164
  readonly property real artSize: 136
  readonly property real frac: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

  Item {
    id: frame
    width: parent.width
    implicitHeight: discWrap.height + 14 + textBlock.height + 14 + controls.height

    Item {
      id: discWrap
      width: root.discSize
      height: root.discSize
      anchors.horizontalCenter: parent.horizontalCenter

      // Track and progress ring.
      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeColor: Util.alpha(Color.foreground, 0.14)
          strokeWidth: 4
          fillColor: "transparent"
          PathAngleArc { centerX: root.discSize / 2; centerY: root.discSize / 2; radiusX: root.discSize / 2 - 3; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
          strokeColor: Color.accent
          strokeWidth: 4
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap
          PathAngleArc {
            centerX: root.discSize / 2; centerY: root.discSize / 2
            radiusX: root.discSize / 2 - 3; radiusY: radiusX
            startAngle: -90
            sweepAngle: Math.max(0.01, 360 * root.frac)
          }
        }
      }

      Item {
        id: artWrap
        width: root.artSize
        height: root.artSize
        anchors.centerIn: parent
        scale: root.playing ? 1.0 : 0.92
        Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }


        Item {
          anchors.fill: parent
          layer.enabled: true
          layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: artMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
          }

          // Placeholder for players with no artwork, or while it loads.
          Rectangle {
            anchors.fill: parent
            color: pal.blue
            Text {
              anchors.centerIn: parent
              renderType: Text.CurveRendering
              text: "music_note"
              color: Color.background
              font.family: "Material Symbols Rounded"
              font.pixelSize: 48
              font.variableAxes: ({ "FILL": 1, "wght": 500, "opsz": 48 })
            }
          }

          Item {
            id: artStack
            anchors.fill: parent
            property bool frontIsA: true

            function load(url) {
              var front = frontIsA ? artA : artB
              var back = frontIsA ? artB : artA
              if (url === "") {
                artA.source = ""; artB.source = ""
                return
              }
              if (String(front.source) === url && front.status !== Image.Error) return
              // Already loaded in the hidden slot (back to a previous track): setting
              // the same source fires no status change, so flip now or we stay stuck.
              if (String(back.source) === url && back.status === Image.Ready) { frontIsA = !frontIsA; return }
              back.source = url
            }

            Connections {
              target: root
              function onArtUrlChanged() { artStack.load(root.artUrl) }
            }
            Component.onCompleted: load(root.artUrl)

            Image {
              id: artA
              anchors.fill: parent
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              cache: true
              sourceSize.width: 320
              sourceSize.height: 320
              opacity: artStack.frontIsA && status === Image.Ready ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutQuad } }
              onStatusChanged: {
                if (status === Image.Ready && !artStack.frontIsA && String(source) === root.artUrl)
                  artStack.frontIsA = true
              }
            }

            Image {
              id: artB
              anchors.fill: parent
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              cache: true
              sourceSize.width: 320
              sourceSize.height: 320
              opacity: !artStack.frontIsA && status === Image.Ready ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutQuad } }
              onStatusChanged: {
                if (status === Image.Ready && artStack.frontIsA && String(source) === root.artUrl)
                  artStack.frontIsA = false
              }
            }
          }
        }

        Rectangle {
          id: artMask
          anchors.fill: parent
          radius: width / 2
          visible: false
          layer.enabled: true
        }

        MouseArea {
          anchors.fill: parent
          enabled: !!root.player && root.player.canTogglePlaying
          cursorShape: Qt.PointingHandCursor
          onClicked: root.player.togglePlaying()
        }
      }
    }

    // ---- title + artist, centred
    Item {
      id: textBlock
      anchors.top: discWrap.bottom
      anchors.topMargin: 14
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(parent.width, 300)
      height: titleMq.height + artistText.implicitHeight + 2

      TextMetrics {
        id: titleMetrics
        font.family: root.fontFamily
        font.pixelSize: 17
        font.weight: Font.Bold
        text: root.shownTitle
      }

      Item {
        id: textShift
        width: parent.width
        height: parent.height

        Marquee {
          id: titleMq
          width: Math.min(parent.width, Math.ceil(titleMetrics.advanceWidth) + 1)
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.shownTitle
          running: root.playing && root.visible
          textColor: Color.foreground
          family: root.fontFamily
          pixelSize: 17
          weight: Font.Bold
        }

        Text {
          id: artistText
          anchors.top: titleMq.bottom
          anchors.topMargin: 2
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          renderType: Text.CurveRendering
          textFormat: Text.PlainText
          text: root.shownArtist
          elide: Text.ElideRight
          color: Util.alpha(Color.foreground, 0.6)
          font.family: root.fontFamily
          font.pixelSize: 13
          font.weight: Font.Medium
        }
      }
    }

    // ---- controls capsule
    Rectangle {
      id: controls
      anchors.top: textBlock.bottom
      anchors.topMargin: 14
      anchors.horizontalCenter: parent.horizontalCenter
      width: controlRow.width + 16
      height: 46
      radius: height / 2
      color: Util.alpha(Color.background, 0.88)
      border.width: 1
      border.color: Util.alpha(Color.foreground, 0.10)

      Row {
        id: controlRow
        anchors.centerIn: parent
        spacing: 4

        Control {
          glyph: "󰒮"
          size: 20
          available: !!root.player && root.player.canGoPrevious
          onActivated: root.player.previous()
        }

        Item {
          id: playBtn
          width: 36
          height: 36
          anchors.verticalCenter: parent.verticalCenter
          readonly property bool available: !!root.player && root.player.canTogglePlaying
          scale: playArea.pressed ? 0.88 : 1.0
          Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
          opacity: available ? 1 : 0.35

          Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Color.accent
          }
          Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: root.playing ? 0 : 1
            renderType: Text.CurveRendering
            text: root.playing ? "󰏤" : "󰐊"
            color: Color.background
            font.family: Style.font.family
            font.pixelSize: 18
          }
          MouseArea {
            id: playArea
            anchors.fill: parent
            enabled: playBtn.available
            cursorShape: Qt.PointingHandCursor
            onClicked: root.player.togglePlaying()
          }
        }

        Control {
          glyph: "󰒭"
          size: 20
          available: !!root.player && root.player.canGoNext
          onActivated: root.player.next()
        }
      }
    }
  }

  // ------------------------------------------------------------- components

  component Control: Item {
    id: ctl
    property string glyph: ""
    property int size: 18
    property bool available: true
    property bool lit: false
    signal activated()

    width: 34
    height: 40
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    scale: area.pressed ? 0.82 : (area.containsMouse && available ? 1.1 : 1.0)
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

    Text {
      renderType: Text.CurveRendering
      anchors.centerIn: parent
      text: ctl.glyph
      color: ctl.lit ? Color.accent : Color.foreground
      font.family: Style.font.family
      font.pixelSize: ctl.size
      opacity: !ctl.available ? 0.28 : (area.containsMouse || ctl.lit ? 1.0 : 0.78)
      Behavior on opacity { NumberAnimation { duration: 150 } }
      Behavior on color { ColorAnimation { duration: 200 } }
    }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 4
      width: 4
      height: 4
      radius: 2
      color: Color.accent
      opacity: ctl.lit ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    MouseArea {
      id: area
      anchors.fill: parent
      hoverEnabled: true
      enabled: ctl.available
      cursorShape: Qt.PointingHandCursor
      onClicked: ctl.activated()
    }
  }

  // A line of text that scrolls only if it doesn't fit: it waits at the start,
  // glides left, and wraps seamlessly into a second copy. Edges fade while it
  // moves; at rest only the right edge fades, so the first letters stay crisp.
  component Marquee: Item {
    id: mq
    property string text: ""
    property bool running: false
    property color textColor: "white"
    property string family: ""
    property int pixelSize: 14
    property int weight: Font.Normal

    readonly property real gap: 36
    readonly property bool overflow: t1.implicitWidth > width + 0.5
    readonly property bool moving: strip.x < -0.5

    height: t1.implicitHeight
    clip: true

    layer.enabled: overflow
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: fade
      maskThresholdMin: 0.0
      maskSpreadAtMin: 0.0
    }

    Rectangle {
      id: fade
      anchors.fill: parent
      visible: false
      layer.enabled: true
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: mq.moving ? "transparent" : "white" }
        GradientStop { position: 0.07; color: "white" }
        GradientStop { position: 0.9; color: "white" }
        GradientStop { position: 1.0; color: "transparent" }
      }
    }

    Item {
      id: strip
      height: parent.height
      width: t1.implicitWidth * 2 + mq.gap

      Text {
        renderType: Text.CurveRendering
        id: t1
        text: mq.text
        color: mq.textColor
        font.family: mq.family
        font.pixelSize: mq.pixelSize
        font.weight: mq.weight
      }

      Text {
        renderType: Text.CurveRendering
        x: t1.implicitWidth + mq.gap
        visible: mq.overflow
        text: mq.text
        color: mq.textColor
        font.family: mq.family
        font.pixelSize: mq.pixelSize
        font.weight: mq.weight
      }
    }

    // One pass per track, and again whenever the pointer is over the title,
    // instead of looping forever — a perpetual scroll means perpetual full-
    // surface redraws. A pass ends back at x = 0 via the seamless second copy.
    SequentialAnimation {
      id: scroll
      loops: 1
      PropertyAction { target: strip; property: "x"; value: 0 }
      PauseAnimation { duration: 1800 }
      NumberAnimation {
        target: strip
        property: "x"
        to: -(t1.implicitWidth + mq.gap)
        duration: Math.max(1, (t1.implicitWidth + mq.gap) / 34 * 1000)
        easing.type: Easing.Linear
      }
      PropertyAction { target: strip; property: "x"; value: 0 }
      onFinished: if (hoverArea.containsMouse && mq.overflow) scroll.restart()
    }

    function kick() {
      if (mq.overflow && mq.running && !scroll.running) scroll.restart()
    }

    MouseArea {
      id: hoverArea
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
      onEntered: if (mq.overflow && !scroll.running) scroll.restart()
    }

    // Paused or no longer overflowing: ease back to the start.
    NumberAnimation {
      id: settle
      target: strip
      property: "x"
      to: 0
      duration: 450
      easing.type: Easing.OutCubic
    }

    onRunningChanged: {
      if (!running) { scroll.stop(); settle.restart() }
      else kick()
    }
    onOverflowChanged: if (!overflow) { scroll.stop(); strip.x = 0 } else kick()
    onTextChanged: {
      settle.stop()
      scroll.stop()
      strip.x = 0
      Qt.callLater(kick)
    }
  }
}

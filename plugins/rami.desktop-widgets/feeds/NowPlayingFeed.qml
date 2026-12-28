import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import ".."

// Now playing. Player choice: Spotify when it is playing, otherwise whatever is
// playing, otherwise the player you were last listening to (paused), otherwise
// an open Spotify — so the card does not jump to an idle browser tab on pause.
PictureCard {
  id: root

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

  onPlayerChanged: { if (player && player.isPlaying) lastPlayer = player; refreshPosition() }
  onPlayingChanged: { if (playing) lastPlayer = player; refreshPosition() }

  // MPRIS position only recomputes when positionChanged() is emitted.
  function refreshPosition() {
    if (player && player.positionSupported) player.positionChanged()
  }
  // Once a second: each redraw is a new frame for the compositor.
  Timer {
    interval: 1000; repeat: true
    running: root.visible && root.playing && !!root.player && root.player.positionSupported
    onTriggered: root.refreshPosition()
  }

  kind: "nowplaying"
  active: !!player
  payload: player ? ({
    title: String(player.trackTitle || ""),
    artist: String(player.trackArtist || ""),
    art: String(player.trackArtUrl || ""),
    pos: player.positionSupported ? Math.floor(Math.max(0, player.position)) : 0,
    len: player.lengthSupported ? Math.floor(Math.max(0, player.length)) : 0,
    playing: playing
  }) : ({})

  onTapped: function(name) {
    if (!player) return
    if (name === "toggle") player.togglePlaying()
    else if (name === "next") player.next()
    else if (name === "prev") player.previous()
  }
}

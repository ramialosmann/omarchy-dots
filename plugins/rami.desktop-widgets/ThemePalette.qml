import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// The active Omarchy theme's palette (colors.toml red.. / color1-7), so the
// shape widgets take their fills from the theme and recolour on a theme
// switch. Named by ANSI slot; what each slot looks like is the theme's call.
QtObject {
  id: pal

  property color red: Color.urgent
  property color green: Color.accent
  property color yellow: Color.accent
  property color blue: Color.accent
  property color magenta: Color.accent
  property color cyan: Color.accent
  property color white: Color.foreground

  property FileView file: FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var found = {}, re = /^(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"/gm, m
      while ((m = re.exec(text())) !== null) found[m[1]] = m[2]
      // A theme names a slot `red` or `color1` (some both). One it leaves out falls back to
      // its own accent, never to the previous theme's colour.
      var names = ["red", "green", "yellow", "blue", "magenta", "cyan", "white"]
      for (var i = 0; i < names.length; i++)
        pal[names[i]] = found[names[i]] || found["color" + (i + 1)]
          || (i === 6 ? found.foreground || Color.foreground : found.accent || Color.accent)
    }
  }
}

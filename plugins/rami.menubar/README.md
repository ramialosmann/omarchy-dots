# Menu Bar

A bar for Omarchy: menu, workspaces and app name on the left, an island in the middle, status icons on the right.

The island shows the time, music, timers, calendar events, screen recordings, microphone use, notifications and volume. Hover opens what is showing, scroll switches, click opens the notifications.

- `omarchy-shell island toggle` and `omarchy-shell island next` do the same from a key.
- Omarchy's Do Not Disturb stays on while this bar runs, so notifications show only in the island. The Focus tile is the real one.
- `rami.osd` sends volume and brightness here.
- Its colours come from the album cover, or from the wallpaper when nothing plays (`tint.js`).
- Football is off until `bar.footballTeam` in `shell.json` holds an ESPN team id. `omarchy-shell island replay` shows a finished match.

Back to Omarchy's bar: `omarchy bar use omarchy.bar`, then `omarchy plugin enable omarchy.osd`.

Tests: `node match.test.mjs`, `node tint.test.mjs`.

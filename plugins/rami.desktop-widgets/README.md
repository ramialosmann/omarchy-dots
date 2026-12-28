# Desktop Widgets

Cards pinned to the wallpaper, under every window. `config.json` in this folder sets them and reloads when saved; anything left out comes from `config.default.json`.

| Key | Meaning |
| --- | --- |
| `outputs` | Monitors in order of preference; the first one connected is used. `[]` means all |
| `cards` | `clock`, `weather`, `sun`, `calendar`, `batteries`, `gallery`, `timer`, `nowplaying`, `todo`, `mail`, `localsend`, `claude` |
| `groups` | More columns of cards, each with its own `anchor` |
| `anchor`, `columns`, `cardWidth`, `gap`, `margin`, `spans` | Layout |
| `perOutput` | Different settings for one monitor |
| `font.family`, `font.display` | Text and headline fonts. Empty means Omarchy's font |
| `clock.style` | `digital` works when `clock` is not in `skia` |
| `weather` | `latitude`, `longitude`, `label`, `unit` |
| `gallery.folder`, `todo.file`, `calendar.dir` | Where they read from. `calendar.dir` holds folders of `.ics` files |
| `skia` | Cards drawn by the Node renderer in `render/`. Without it they use a simpler look; gallery, timer and mail need it |

Weather comes from [Open-Meteo](https://open-meteo.com). Mail is read from Flectar Mail's local database, and Claude usage from `~/.claude/projects`. Neither leaves your computer.

Restart the shell after editing a card: `omarchy restart shell`.

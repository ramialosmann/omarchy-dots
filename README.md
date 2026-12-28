# Omarchy dots

My whole [Omarchy](https://omarchy.org) desktop in one install script. It asks about each piece, and you take only what you like.

![The desktop with the dock, the bar and the widgets, in the Dune theme](preview.jpg)

![Neovim, btop and a terminal with the title bars](windows.jpg)

## Install

Needs Omarchy 4.6 or newer.

```sh
git clone https://github.com/ramialosmann/omarchy-dots
cd omarchy-dots
./install.sh
```

`./install.sh --dry-run` asks the same questions, then only prints what it would do.

Every file it changes is backed up first. `./uninstall.sh` puts them all back and keeps the replaced ones in a folder it names.

Log out and back in once afterwards, because Hyprland only turns blur on when it starts.

## What it asks

| Piece | What you get |
| --- | --- |
| Look | Tight gaps, soft corners, blur, sliding workspaces |
| Keybindings | Workspace scrolling, screenshots, copy that works in Claude Code |
| Input | Natural touchpad scrolling, two-finger right click, fast key repeat, and your own list of keyboard layouts |
| Gestures | Three fingers move between workspaces and open the launcher or the island. Four carry the window along |
| Title bars | Mac style, on every window, in the theme's colours |
| Focus flash | A window lights up when the keyboard moves to it |
| Workspaces | A fixed range on each monitor: ten each, or your own number |
| Bar | Floating wings and an island with music, timers, calls, notifications and volume |
| Dock and launcher | A dock on the left with your apps, and a search bar on `Super+Alt+Space` |
| Lock screen | Clock top left, music, a small password field |
| Window switcher | `Alt+Tab` with a row of large icons |
| Other plugins | Herdr Theme, AI Usage and Ask Neovim |
| Widgets | Clock, weather, calendar, batteries, gallery, timer, now playing, sun, Claude usage |
| Apps | Each comes with its shortcut, window rule, dock icon and widget |
| Themes | [Dune](https://github.com/ramialosmann/omarchy-dune-theme) and [Doom](https://github.com/ramialosmann/omarchy-doom-theme) |

It can also set up [Herdr](https://github.com/ramialosmann/omarchy-herdr-dots) and [Neovim](https://github.com/ramialosmann/omarchy-nvim-dots) the way I use them.

## Keys

| Key | What it does |
| --- | --- |
| `Super+Tab` / `Super+Shift+Tab` | Next / previous workspace on this monitor |
| `Super+scroll`, or the thumb wheel | The same with the mouse |
| `Super+1`-`0`, `Super+F1`-`F10` | Workspaces 1-10 and 11-20, on any monitor. Add `Shift` to move the window |
| `Super+middle click` | Full width |
| `Super+Shift+S` | Screenshot |
| ``Super+` `` | Drop-down terminal |
| `Super+I` | Ask Neovim |
| `Super+H` / `Super+Shift+N` | Herdr / a new Herdr window |
| `Super+Shift+B` | Chrome |
| `Super+Shift+C` | Claude Desktop |
| `Super+Alt+C` | Calendar |
| `Super+O` | Obsidian |
| `Super+Shift+M`, `Super+Ctrl+Alt+arrows` | Spotifast and its controls |
| `Super+Shift+T` | Telegram Web |
| `Super+Alt+Tab` | Tuxedo todo list |

Some of these replace Omarchy's own. App shortcuts exist only for the apps you picked.

## Good to know

- Hyprland files go in `~/.config/hypr/omarchy-dots`, loaded by one line in your `hyprland.lua`.
- Widgets are set in `~/.config/omarchy/plugins/rami.desktop-widgets/config.json`.
- The island can follow a football team. Add `"footballTeam": "364"` to `bar` in `~/.config/omarchy/shell.json`, with your team's [ESPN id](https://site.api.espn.com/apis/site/v2/sports/soccer/eng.1/teams).
- Title bars and focus flash are built with `hyprpm`, which asks for your password. Run `hyprpm update` after each Hyprland update; until then they stay off. The title bars take the place of Omarchy's `omarchy-hyprland-titlebars` package, and `./uninstall.sh` installs it again.
- Swap any sound in `~/.config/omarchy/sounds` for your own `.wav` with the same name.
- The fonts are Inter and Doto, a dotted one for the widget headlines. If you have SF Pro or Ndot 55 Caps installed, it uses those.
- Spaces and Switcharoo are installed at the version my small patches fit, so `omarchy plugin update` won't update them.
- `test/run.sh` installs and uninstalls everything in a sandbox.

## Credits

Installed from their authors' repos:

- [Spaces](https://github.com/tornikegomareli/omarchy-spaces) by tornikegomareli
- [Switcharoo](https://github.com/gabrielvincent/omarchy-switcharoo) by gabrielvincent
- [Lock Screen Explorer](https://github.com/SirJul1337/omarchy-lock-explorer) by SirJul1337
- [AI Usage](https://github.com/Bappoz/omarchy-ai-usage) by Bappoz
- [hyprland-plugins](https://github.com/hyprwm/hyprland-plugins) by Hyprland, for the title bars and focus flash

[Doto](https://github.com/oliverlalan/Doto) by the Doto Project Authors is changed to capitals only, under the license in [`fonts/`](fonts/OFL.txt).

The lock sound is a [case click](https://freesound.org/people/Sadiquecat/sounds/835523) by Sadiquecat (CC0). Four more are fetched from Zedge when you install, and are not in this repo: [ask](https://www.zedge.net/notification-sounds/121a34a8-ab4c-4d92-98ba-3538e3bd8cfb), [battery](https://www.zedge.net/notification-sounds/22fb106a-6627-4ce4-a269-80fbbfa16073), [done](https://www.zedge.net/notification-sounds/d30f1b83-6ec3-48c4-b3fd-c612f41d8935) and [notify](https://www.zedge.net/notification-sounds/c486b34a-d39a-433c-bdf2-b1f7ce6484b9).

The dock started as a copy of Omarchy's own. Its license, and those of the two patched plugins, are in [`licenses/`](licenses).

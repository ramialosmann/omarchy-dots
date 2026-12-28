#!/usr/bin/env bash
# Runs install.sh and uninstall.sh in a sandbox with a throwaway home: needs bwrap, an Omarchy system and the network.
# gum, hyprctl, pacman and the commands that reach the desktop are stand-ins from test/bin.
set -euo pipefail
repo=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
work=$(mktemp -d); trap '[[ $BASHPID == "$$" ]] && rm -rf "$work"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

# Mirrors of every repo install.sh clones, updated side by side, so each run tests today's upstream without cloning it again.
cache=${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-dots-test; mkdir -p "$cache/npm"
grep -ohE 'https://github.com/[A-Za-z0-9_./-]+[A-Za-z0-9]' "$repo/install.sh" | sed 's/-$//' | grep -v 'omarchy-$' >"$work/urls"
echo https://github.com/ramialosmann/omarchy-dune-theme >>"$work/urls"
pids=()
while read -r url; do
  name=${url#https://github.com/}; name=${name%.git}
  { if [[ -d $cache/$name.git ]]; then git -C "$cache/$name.git" fetch -q --prune; else git clone -q --mirror "$url" "$cache/$name.git"; fi; } & pids+=($!)
done <"$work/urls"
for p in "${pids[@]}"; do wait "$p" || fail "couldn't fetch every repo"; done

box() { # home, command...
  local h=$1; shift
  bwrap --clearenv --ro-bind / / --dev /dev --proc /proc --tmpfs /run --ro-bind-try /run/systemd/resolve /run/systemd/resolve --tmpfs /tmp --tmpfs /var/cache --tmpfs /home \
    --bind "$h" /home/me --ro-bind "$repo" /home/repo --ro-bind "$cache" /home/cache --bind "$cache/npm" /home/npm \
    --setenv npm_config_cache /home/npm --setenv GIT_CONFIG_COUNT 1 --setenv GIT_CONFIG_KEY_0 url.file:///home/cache/.insteadOf --setenv GIT_CONFIG_VALUE_0 https://github.com/ \
    --unshare-pid --die-with-parent \
    --setenv HOME /home/me --setenv USER me --setenv LANG C.UTF-8 --setenv ANSWERS "$ANSWERS" \
    --setenv OMARCHY_PATH /usr/share/omarchy --setenv PATH /home/repo/test/bin:/usr/share/omarchy/bin:/usr/bin --chdir /home/repo "$@"
}
fresh() {
  rm -rf "$1"; mkdir -p "$1/.config/hypr" "$1/.config/omarchy" "$1/.config/nvim" "$1/.local/state/omarchy/current"
  cp /usr/share/omarchy/config/hypr/*.lua "$1/.config/hypr/"
  cp /usr/share/omarchy/config/omarchy/shell.json "$1/.config/omarchy/"
  echo "-- mine" >"$1/.config/nvim/init.lua"; echo tokyo-night >"$1/.local/state/omarchy/current/theme.name"
}
tree() { (cd "$1" && find . -path ./.local/state/omarchy-dots -prune -o \( -type f -o -type l \) ! -name calls ! -path './.npm/*' ! -path './.cache/*' ! -path './.config/nvim/.git/*' -print0 | sort -z | xargs -0 sha256sum); }

all='Keyboard layouts|us,ara
Workspaces per monitor|Choose a number
How many workspaces on eDP-1|5
How many workspaces on DP-1|10
Other plugins|Herdr Theme
Other plugins|AI Usage
Other plugins|Ask Neovim
City for the weather|Lisbon
Which one?|Lisbon, Lisbon District, Portugal
Folder|~/Pictures/cats
Themes|Dune'
for c in "Analog clock" Weather Calendar Batteries Gallery Timer "Now playing" Sun "Claude usage"; do all+=$'\n'"Desktop widgets|$c"; done
for a in Chrome "Claude Desktop" Herdr Neovim Obsidian LocalSend "Telegram Web" "Tuxedo (todo list, AUR)" "Flectar Mail (AUR)" "slk (Slack, AUR)" \
  "Spotifast (Spotify, AUR)" "renCal (calendar, AUR)"; do all+=$'\n'"Apps|$a"; done
none='Look|no
Keybindings|no
Input|no
Keyboard layouts|
Gestures|no
Title bars|no
Focus flash|no
Workspaces|Leave as is
Bar|no
Dock|no
Lock|no
Window|no
Other plugins|
Desktop widgets|
Apps|
Themes|'

(
ANSWERS=$none h=$work/none; fresh "$h"
box "$h" ./install.sh >/dev/null || fail "install with every answer no"
jq -e '(.plugins == []) and (.bar.id == null) and (.disabledPlugins == null)' "$h/.config/omarchy/shell.json" >/dev/null || fail "no still changed shell.json"
) & no=$!

ANSWERS=$all h=$work/all; fresh "$h"; before=$(tree "$h")
box "$h" ./install.sh --dry-run >"$work/dry" || fail "dry run"
[[ $(tree "$h") == "$before" && ! -e $h/.local/state/omarchy-dots && ! -e $h/calls ]] || fail "the dry run changed something"

box "$h" ./install.sh || fail "install"
j=$h/.config/omarchy/shell.json w=$h/.config/omarchy/plugins/rami.desktop-widgets
jq -e '.bar.id == "rami.menubar" and .disabledPlugins == ["omarchy.osd","omarchy.dock","omarchy.lock"]
  and ([.plugins[].id] | length == 8) and (.idle.lock == 300) and (.bar.layout.left | map(.id) | index("omarchy.menu"))
  and (.dock.pinned | index("herdr-app")) and (.dock.pinned | index("rencal") | not)' "$j" >/dev/null || fail "shell.json: $(cat "$j")"
jq -e '.cards == ["clock","weather","calendar","batteries","gallery","timer","sun","claude"] and .groups[0].cards == ["nowplaying","localsend","todo","mail"]
  and .weather.label == "Lisbon" and (.weather.latitude | floor == 38) and .gallery.folder == "~/Pictures/cats"' "$w/config.json" >/dev/null || fail "widget config: $(cat "$w/config.json")"
grep -q 'eDP-1", first = 1, count = 5' "$h/.config/hypr/omarchy-dots/workspace-ranges.lua" && grep -q 'DP-1", first = 6, count = 10' "$h/.config/hypr/omarchy-dots/workspace-ranges.lua" || fail "ranges"
[[ $(grep -c omarchy-dots "$h/.config/hypr/hyprland.lua") == 1 ]] || fail "hyprland.lua line"
[[ -f $h/.config/nvim/lua/core/keymaps.lua && -f $h/.config/herdr-app/keys.json ]] || fail "app setups"
jq -e '.font.display == "Doto Caps"' "$w/config.json" >/dev/null && [[ -s $h/.local/share/fonts/DotoCaps.ttf ]] || fail "widget font"
[[ -f $h/.config/hypr/omarchy-dots/dock.lua && -f $h/.config/hypr/omarchy-dots/theme-dune.lua ]] || fail "dock glass or Dune corners"
grep -q 'iconRow' "$h/.config/omarchy/plugins/io.github.gabrielvincent.switcharoo/Switcher.qml" || fail "patch"
for s in ask battery done notify lock goal conceded; do [[ -s $h/.config/omarchy/sounds/$s.wav ]] || fail "sound $s"; done
grep -q 'kb_layout = "us,ara", kb_variant = ",qwerty"' "$h/.config/hypr/omarchy-dots/keyboard.lua" || fail "keyboard layouts"
[[ -f $h/.config/hypr/omarchy-dots/titlebars.lua && -f $h/.config/hypr/omarchy-dots/focus.lua ]] && grep -q 'pkg-drop omarchy-hyprland-titlebars' "$h/calls" || fail "title bars"
verdict=$(box "$h" env XDG_RUNTIME_DIR=/run Hyprland --verify-config -c /home/me/.config/hypr/hyprland.lua 2>&1 || true)
[[ $verdict == *"config ok"* ]] || fail "Hyprland rejects the config: $(tail -5 <<<"$verdict")"
for p in "$h"/.config/omarchy/plugins/*/; do omarchy-plugin-validate "$p" || fail "manifest $p"; done
printf '%s\n' '{"id":"x","kind":"clock","w":160,"scale":1,"theme":{"bg":"#101010","fg":"#eeeeee","accent":"#ff8800","urgent":"#ff0000","radius":7},"data":{"h":10,"m":9,"s":0}}' |
  box "$h" sh -c 'mkdir -p /tmp/r; XDG_RUNTIME_DIR=/tmp/r timeout 60 node ~/.config/omarchy/plugins/rami.desktop-widgets/render/renderer.mjs' | grep -q '"image"' || fail "widget renderer"

installed=$(tree "$h"); echo "// edited" >>"$h/.config/omarchy/plugins/rami.osd/Osd.qml"; box "$h" ./install.sh >/dev/null || fail "second install"
[[ $(tree "$h") == "$installed" ]] || { diff <(echo "$installed") <(tree "$h") | head >&2; fail "a second run is not the same"; }

grep -q edited "$h"/.local/state/omarchy-dots/before-*/.config/omarchy/plugins/rami.osd/Osd.qml || fail "an edit was lost by the second run"
box "$h" ./uninstall.sh || fail "uninstall"
grep -q "pkg-add omarchy-hyprland-titlebars" "$h/calls" || fail "Omarchy's title bars are not back"
[[ $(tree "$h") == "$before" ]] || { diff <(echo "$before") <(tree "$h") | head >&2; fail "uninstall left a difference"; }

wait "$no" || fail "the all-no install"
echo "All good."

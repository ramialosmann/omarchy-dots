#!/usr/bin/env bash
# Asks about each piece of the desktop, then installs the ones you picked.
# Everything it touches is backed up first; uninstall.sh puts it back.
#   ./install.sh            ask, then install
#   ./install.sh --dry-run  ask, then only print what would happen
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
state=$HOME/.local/state/omarchy-dots
omarchy=$HOME/.config/omarchy
hypr=$HOME/.config/hypr
dry=
case ${1:-} in
  "") ;;
  --dry-run) dry=1 ;;
  *) echo "Usage: ./install.sh [--dry-run]" >&2; exit 1 ;;
esac

die() { echo "$*" >&2; exit 1; }
warn() { echo "! $*" >&2; }
for c in gum jq git curl omarchy-version omarchy-shell-config; do command -v "$c" >/dev/null || die "$c is missing. This needs Omarchy 4.6 or newer."; done
[[ $(printf '4.6\n%s\n' "$(omarchy-version)" | sort -V | head -1) == 4.6 ]] || die "This needs Omarchy 4.6 or newer."
[[ -f $hypr/hyprland.lua ]] || die "No ~/.config/hypr/hyprland.lua. This needs Omarchy's Lua config."

# ---- helpers. Every change goes through run, so --dry-run changes nothing.

run() { if [[ $dry ]]; then printf 'would run:'; printf ' %q' "$@"; echo; else "$@"; fi; }

earlier=$'\n'$(cat "$state/touched" 2>/dev/null || true)$'\n'
again=$state/before-$(date +%Y%m%d-%H%M%S)

# Back up a path under $HOME once, before its first change. A path that did not exist is only listed.
save() {
  local rel=${1#"$HOME"/}
  [[ $dry ]] && { echo "would change: ~/$rel"; return; }
  mkdir -p "$state/backup"
  local part=$rel
  while [[ $part != . ]]; do   # already covered by itself or by a folder above it
    if grep -qxF -- "$part" "$state/touched" 2>/dev/null; then
      # From an earlier run: keep what it has become since, in case you edited it.
      if [[ $part == "$rel" && -e $1 && $earlier == *$'\n'"$rel"$'\n'* && ! -e $again/$rel ]]; then
        mkdir -p "$again/$(dirname "$rel")"; cp -a --reflink=auto "$1" "$again/$rel"
      fi
      return
    fi
    part=$(dirname "$part")
  done
  if [[ -e $1 || -L $1 ]]; then
    mkdir -p "$state/backup/$(dirname "$rel")"
    cp -a "$1" "$state/backup/$rel"
  fi
  echo "$rel" >>"$state/touched"
}

put() { save "$2"; run mkdir -p "$(dirname "$2")"; run cp -rT "$1" "$2"; }

write() { # path, content
  save "$1"
  [[ $dry ]] && return
  mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" >"$1"
}

ask() { local s=0; gum confirm "$@" || s=$?; (( s < 2 )) || exit "$s"; return "$s"; }   # Ctrl+C is not a no
has() { [[ $'\n'$1$'\n' == *$'\n'"$2"$'\n'* ]]; }
pick() { local on=$1 header=$2; shift 2; gum choose --no-limit --selected="$on" --header "$header (space toggles, enter confirms)" "$@"; }

packages() { # add|aur, names...
  local how=$1 p missing=(); shift
  for p; do pacman -Q "$p" &>/dev/null || missing+=("$p"); done
  (( ${#missing[@]} )) || return 0
  if [[ $how == aur ]]; then run omarchy-pkg-aur-add "${missing[@]}"; else run omarchy-pkg-add "${missing[@]}"; fi || return 1
  [[ $dry ]] || printf '%s\n' "${missing[@]}" >>"$state/packages"
}

plugin() { # id, url: from its author's repo
  [[ -d $omarchy/plugins/$1 ]] && return
  save "$omarchy/plugins/$1"
  run omarchy-plugin-add "$2" --yes
}

sf_pro() { # path. Inter stands in for SF Pro, which can't be shipped; use the real one if you have it.
  [[ ! $dry && $(fc-list ':family=SF Pro' family) ]] || return 0
  { grep -rlZ '"Inter Variable"' "$1" --include='*.qml' --include='*.lua' --exclude-dir=node_modules || true; } |
    xargs -0r sed -i 's/"Inter Variable"/"SF Pro"/'
}

mine() { put "$here/plugins/$1" "$omarchy/plugins/$1"; sf_pro "$omarchy/plugins/$1"; }   # id, from this repo

patched() { # id, commit the patch was made for: a small local change to someone else's plugin
  local dir=$omarchy/plugins/$1 patch=$here/patches/$1.patch
  [[ $dry ]] && { echo "would patch: $1"; return; }
  git -C "$dir" apply --reverse --check "$patch" 2>/dev/null && return
  # Only a copy this script just added is moved to that commit; one you had stays at its version.
  [[ -e $state/backup/.config/omarchy/plugins/$1 ]] || ! grep -qxF ".config/omarchy/plugins/$1" "$state/touched" || git -C "$dir" reset -q --hard "$2"
  if git -C "$dir" apply --check "$patch" 2>/dev/null; then save "$dir"; git -C "$dir" apply "$patch"
  else warn "$1 has changed since the patch was made, so it keeps its own look."; fi
}

hypr_file() { put "$here/hypr/$1.lua" "$hypr/omarchy-dots/$1.lua"; }

# ---- questions

gum style --bold "Nothing changes until the last question."

ask "Look: tight gaps, soft corners, blur and slide animations?" && look=1 || look=
ask "Keybindings: workspace scrolling, screenshots and copy in Claude Code?" && keys=1 || keys=
ask "Input: natural touchpad scrolling, two-finger right click, fast key repeat and Num Lock on?" && input=1 || input=
layouts=$(gum input --header "Keyboard layouts, switched with Alt+Shift (empty keeps yours)" --placeholder "us,ara")
layouts=${layouts// /}
if [[ $layouts ]]; then
  variants=
  for l in ${layouts//,/ }; do
    [[ $l =~ ^[a-z]+$ && -f /usr/share/X11/xkb/symbols/$l ]] || die "'$l' is not a keyboard layout. They are listed in /usr/share/X11/xkb/symbols."
    [[ $l == ara ]] && variants+=qwerty,   # Arabic letters where a QWERTY keyboard has their sounds
    [[ $l == ara ]] || variants+=,
  done
fi
ask "Gestures: three fingers move between workspaces, four carry the window along?" && gestures=1 || gestures=
ask "Title bars: Mac style, on every window? Built on this computer, and replaces Omarchy's title bars" && titlebars=1 || titlebars=
ask "Focus flash: a window lights up when the keyboard moves to it? Also built on this computer" && focus=1 || focus=

monitors=$(hyprctl monitors -j 2>/dev/null | jq -r 'sort_by(.x)[].name') || monitors=
ranges=
if [[ $monitors ]]; then
  how=$(gum choose --header "Workspaces per monitor" "10 on each monitor" "Choose a number" "Leave as is")
  if [[ $how != "Leave as is" ]]; then
    first=1
    while read -r m <&3; do
      n=10
      if [[ $how == "Choose a number" ]]; then
        n=$(gum input --header "How many workspaces on $m?" --value 10)
        [[ $n =~ ^[1-9][0-9]?$ ]] || die "'$n' is not a number from 1 to 99."
      fi
      ranges+="  { output = \"$m\", first = $first, count = $n },"$'\n'
      first=$((first + n))
    done 3<<<"$monitors"
  fi
fi

ask "Bar: the floating island bar? (No keeps Omarchy's)" && bar=1 || bar=
ask "Dock: my dock and launcher? They are one plugin. (No keeps Omarchy's)" && dock=1 || dock=
ask "Lock screen: clock top left, music and a small password field?" && lock=1 || lock=
ask "Window switcher: Alt+Tab with a row of large icons?" && switcher=1 || switcher=

plugins=$(pick "*" "Other plugins" "Herdr Theme" "AI Usage" "Ask Neovim")

cards=$(pick "Analog clock,Weather,Calendar,Batteries,Gallery,Timer,Now playing" "Desktop widgets. Todo, Mail and LocalSend come with their apps" \
  "Analog clock" "Digital clock" "Weather" "Calendar" "Batteries" "Gallery" "Timer" "Now playing" "Sun" "Claude usage")
place='{"latitude":0,"longitude":0,"label":""}' folder="~/Pictures"
if has "$cards" Weather || has "$cards" Sun; then
  city=$(gum input --header "City for the weather" --placeholder "Lisbon")
  found=$(curl -fsSG --max-time 15 --retry 2 --retry-all-errors https://geocoding-api.open-meteo.com/v1/search --data-urlencode "name=$city" -d count=6 |
    jq -c '.results // [] | map({key: ([.name, .admin1, .country] | map(select(.)) | join(", ")), value: {latitude, longitude, label: .name}})') || found='[]'
  if [[ $found == '[]' ]]; then
    warn "Couldn't find '$city'. Weather and Sun are left out."
    cards=$(grep -vxE 'Weather|Sun' <<<"$cards" || true)
  else
    city=$(jq -r '.[].key' <<<"$found" | gum choose --header "Which one?")
    place=$(jq -c --arg c "$city" 'map(select(.key == $c))[0].value' <<<"$found")
  fi
fi
has "$cards" Gallery && folder=$(gum input --header "Folder with the gallery's pictures" --value "~/Pictures")

apps=$(pick "" "Apps: each brings its shortcut, window rule and widget. Missing ones are installed" \
  "Chrome" "Claude Desktop" "Herdr" "Neovim" "Obsidian" "LocalSend" "Telegram Web" \
  "Tuxedo (todo list, AUR)" "Flectar Mail (AUR)" "slk (Slack, AUR)" "Spotifast (Spotify, AUR)" "renCal (calendar, AUR)")
has "$apps" Herdr && ask "Use my Herdr setup? It replaces your keys, settings, layouts and mods" && herdr_dots=1 || herdr_dots=
has "$apps" Neovim && ask "Use my Neovim setup? It replaces ~/.config/nvim" && nvim_dots=1 || nvim_dots=
themes=$(pick "" "Themes. The last one is applied" "Dune" "Doom")

ask "Install all this now?" || { echo "Nothing changed."; exit 0; }

[[ $dry ]] || trap 'warn "Stopped before the end. ./uninstall.sh undoes what was done."' ERR

# ---- packages first: an app that fails to install brings nothing else with it

run mkdir -p "$state"
need=()
[[ $bar || $lock ]] && need+=(inter-font)
[[ $bar ]] && need+=(ttf-material-symbols-variable sound-theme-freedesktop ffmpeg)
[[ $cards ]] && need+=(python-pillow)
[[ $cards ]] && ! command -v npm >/dev/null && need+=(nodejs npm)
if (( ${#need[@]} )); then packages add "${need[@]}" || die "Couldn't install: ${need[*]}"; fi

pins=() app_cards=() entries='[]'
app() { # name in the list, hypr file or -, dock pin or -, packages command...
  local name=$1 file=$2 pin=$3; shift 3
  has "$apps" "$name" || return 0
  if (( $# )) && ! packages "$@"; then warn "$name didn't install, so its shortcut and widget are skipped."; return 1; fi
  [[ $file == - ]] || hypr_file "apps/$file"
  [[ $pin == - ]] || pins+=("$pin")
}
card() { [[ $cards ]] && app_cards+=("$1") || true; }

pins+=(omarchy-terminal)
app Chrome chrome google-chrome add google-chrome || true
app "Claude Desktop" claude claude-desktop add claude-desktop || true
app Herdr herdr herdr-app add herdr-app || herdr_dots=
app Neovim - - add neovim || nvim_dots=
app Obsidian obsidian obsidian add obsidian || true
app "Telegram Web" telegram - || true
has "$apps" LocalSend && app LocalSend localsend localsend add localsend && card localsend
if has "$apps" "Tuxedo (todo list, AUR)"; then
  command -v tuxedo >/dev/null && t=() || t=(aur tuxedo-bin)
  packages add ghostty && app "Tuxedo (todo list, AUR)" tuxedo - "${t[@]}" && card todo
fi
has "$apps" "Flectar Mail (AUR)" && app "Flectar Mail (AUR)" - com.flectar.mail aur flectar-mail-bin && card mail
if has "$apps" "slk (Slack, AUR)"; then
  command -v slk >/dev/null && t=() || t=(aur slk-bin)
  if app "slk (Slack, AUR)" - slk "${t[@]}" && [[ ! -f $HOME/.local/share/applications/slk.desktop ]]; then
    write "$HOME/.local/share/applications/slk.desktop" "[Desktop Entry]
Name=slk
Comment=Slack in the terminal
Exec=xdg-terminal-exec --app-id=TUI.slk -e slk
Type=Application
Icon=slack"
  fi
fi
has "$apps" "Spotifast (Spotify, AUR)" && app "Spotifast (Spotify, AUR)" spotifast spotifast aur spotifast-bin || true
has "$apps" "renCal (calendar, AUR)" && app "renCal (calendar, AUR)" rencal rencal aur rencal-bin || true

# ---- plugins

entry() { entries=$(jq -c --argjson e "$1" '. + [$e]' <<<"$entries"); }   # a plugins[] entry for shell.json
spaces=null replaced='{}'
replaces() { replaced=$(jq -c --arg id "$1" --arg stock "$2" '.[$id] = $stock' <<<"$replaced"); }

if [[ $bar ]]; then
  mine rami.menubar
  mine rami.osd
  plugin tornikegomareli.spaces https://github.com/tornikegomareli/omarchy-spaces.git
  patched tornikegomareli.spaces 03dca22bd304e5aca147942849f320e865d8e0cb
  for f in "$here"/sounds/*.wav; do put "$f" "$omarchy/sounds/${f##*/}"; done
  # The rest have no open licence, so they come from their own pages. A stock sound stands in for one that doesn't.
  while read -r name id stock; do
    out=$omarchy/sounds/$name.wav
    [[ -e $out ]] && continue
    save "$out"; run mkdir -p "$omarchy/sounds"
    run "$here/sounds/from-zedge.sh" "$id" "$out" </dev/null && continue
    warn "Couldn't fetch the $name sound, so it is a stock one."
    cp -L "/usr/share/sounds/freedesktop/stereo/$stock.oga" "$out"   # pw-play goes by content, not by name
  done <<<"ask 121a34a8-ab4c-4d92-98ba-3538e3bd8cfb window-question
battery 22fb106a-6627-4ce4-a269-80fbbfa16073 dialog-warning
done d30f1b83-6ec3-48c4-b3fd-c612f41d8935 complete
notify c486b34a-d39a-433c-bdf2-b1f7ce6484b9 message-new-instant"
  hypr_file bar; sf_pro "$hypr/omarchy-dots/bar.lua"
  # TOML can't be merged with jq, so a shell.toml of your own stays as it is.
  if [[ -e $omarchy/shell.toml ]] && ! cmp -s "$here/shell.toml" "$omarchy/shell.toml"; then warn "You have a shell.toml, so Omarchy's menus keep your colours."
  else put "$here/shell.toml" "$omarchy/shell.toml"; fi
  entry '{"id":"rami.osd"}'; replaces rami.osd omarchy.osd
  spaces='{"id":"tornikegomareli.spaces","activeStyle":"accent","animationSpeed":"fast","density":"compact","iconSize":19,"iconStyle":"color","labelStyle":"glyph","maxIcons":8,"perMonitor":true,"persistentWorkspaces":0,"previews":false,"showApps":"hover"}'
fi
if [[ $dock ]]; then
  mine rami.dock
  entry '{"id":"rami.dock"}'; replaces rami.dock omarchy.dock
fi
if [[ $lock ]]; then
  id=io.github.sirjul1337.lock-explorer
  plugin $id https://github.com/SirJul1337/omarchy-lock-explorer.git
  put "$here/lock/Mac.qml" "$omarchy/lock-designs/Mac.qml"; sf_pro "$omarchy/lock-designs/Mac.qml"
  entry '{"id":"io.github.sirjul1337.lock-explorer","design":"my-mac","keepDisplayOn":true,"openAs":"full","unlock":"fade"}'
  replaces $id omarchy.lock
fi
if [[ $switcher ]]; then
  plugin io.github.gabrielvincent.switcharoo https://github.com/gabrielvincent/omarchy-switcharoo.git
  patched io.github.gabrielvincent.switcharoo 0d2581d2bad2197e634715a23480bdb8534ad6c3
  hypr_file switcher
  entry '{"id":"io.github.gabrielvincent.switcharoo"}'
fi
if has "$plugins" "Herdr Theme"; then
  plugin io.github.ramialosmann.herdr-theme https://github.com/ramialosmann/omarchy-herdr-theme.git
  entry '{"id":"io.github.ramialosmann.herdr-theme"}'
fi
if has "$plugins" "AI Usage"; then
  plugin ai-usage.notch https://github.com/Bappoz/omarchy-ai-usage.git
  entry '{"id":"ai-usage.notch","animations":true,"autoHide":true,"edge":"right","enabledProviders":{"claude":true,"codex":false},"expandBehavior":"hover","monitor":"focused","offset":0.5,"pollingInterval":900,"settingsVersion":1,"showPercentage":true,"showProviderLabel":false,"showResetTimer":true,"size":"medium"}'
fi
if has "$plugins" "Ask Neovim"; then
  mine rami.nvim-ask
  hypr_file nvim-ask
  entry '{"id":"rami.nvim-ask"}'
fi
if [[ $cards ]]; then
  dir=$omarchy/plugins/rami.desktop-widgets
  mine rami.desktop-widgets
  npm ls --prefix "$dir/render" &>/dev/null || run npm ci --silent --prefix "$dir/render" || warn "The widget renderer didn't install. Gallery, Timer and Mail need it; the rest use a simpler look."
  # Doto stands in for Ndot, which can't be shipped; use the real one if you have it.
  display=Ndot55Caps
  if [[ ! $(fc-list ':family=Ndot55Caps' family) ]]; then
    display="Doto Caps"
    put "$here/fonts/DotoCaps.ttf" "$HOME/.local/share/fonts/DotoCaps.ttf"
    run fc-cache "$HOME/.local/share/fonts"
  fi
  config=$(jq --arg display "$display" --argjson place "$place" --arg folder "$folder" --arg picked "$cards" --args '
    ($picked | split("\n")) as $p
    | def ids($map): [$map[] | select(.[0] as $n | $p | index($n)) | .[1]];
    ids([["Analog clock","clock"],["Digital clock","clock"],["Weather","weather"],["Calendar","calendar"],["Batteries","batteries"],
         ["Gallery","gallery"],["Timer","timer"],["Sun","sun"],["Claude usage","claude"]]) as $left
    | .cards = ($left | reduce .[] as $c ([]; if index($c) then . else . + [$c] end))
    | .groups = [{anchor: "top-right", columns: 2, cards: (ids([["Now playing","nowplaying"]]) + $ARGS.positional)}]
    | if ($p | index("Analog clock")) then . else .clock.style = "digital" | .skia -= ["clock"] end
    | .font.display = $display | .weather += $place | .gallery.folder = $folder
  ' "${app_cards[@]}" <"$here/plugins/rami.desktop-widgets/config.default.json")
  write "$dir/config.json" "$config"
  hypr_file widgets
  entry '{"id":"rami.desktop-widgets"}'
fi

# ---- shell.json: one merge, through Omarchy's own helper (it writes atomically and reloads the shell)

pins=$(printf '%s\n' "${pins[@]}" | jq -Rnc '[inputs]')
merge='
  def in_bar($id): any(.bar.layout[]?[]?; (if type == "object" then .id else . end) == $id);
  .bar = (.bar // $defaults[0].bar)
  | reduce $entries[] as $e (.; if any(.plugins[]; .id == $e.id) then . else .plugins += [$e] end)
  | reduce ($replaced | to_entries[]) as $r (.;
      if (.disabledPlugins // []) | index($r.value) then . else .disabledPlugins += [$r.value] | .cloneSourceRestores += [$r.key] end)
  | if $spaces then .bar.id = "rami.menubar" | if in_bar($spaces.id) then . else .bar.layout.left += [$spaces] end else . end
  | if $dock then .dock = (.dock // {}) + {position: "left", autohide: false, pinned: $pins} else . end'
save "$omarchy/shell.json"
if [[ ! $dry ]]; then
  export OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}
  ( source omarchy-shell-config
    commit "$NORMALIZE | $merge" --slurpfile defaults "$DEFAULTS_FILE" --argjson entries "$entries" --argjson replaced "$replaced" \
      --argjson spaces "$spaces" --argjson dock "${dock:-null}" --argjson pins "$pins" )
fi

# ---- Hyprland: one line, before Omarchy's toggles so those still win

[[ $look ]] && hypr_file look
[[ $dock ]] && hypr_file dock
has "$themes" Dune && hypr_file theme-dune
[[ $input ]] && hypr_file input
[[ $layouts ]] && write "$hypr/omarchy-dots/keyboard.lua" "hl.config({ input = {
  kb_layout = \"$layouts\", kb_variant = \"${variants%,}\", kb_options = \"omarchy:shift_caps_compose,grp:alt_shift_toggle\",
} })"
[[ $gestures ]] && hypr_file gestures
if [[ $titlebars || $focus ]]; then
  built=/var/cache/hyprpm/$USER/hyprland-plugins
  if [[ -f $built/hyprbars.so && -f $built/hyprfocus.so ]] || { packages add hyprpm base-devel && echo "Building the Hyprland plugins. This takes a few minutes and asks for your password." &&
      run hyprpm update && run hyprpm add https://github.com/hyprwm/hyprland-plugins; }; then
    [[ $focus ]] && hypr_file focus
    if [[ $titlebars ]]; then
      hypr_file titlebars
      # Both are called hyprbars, and Hyprland can't load two.
      if pacman -Q omarchy-hyprland-titlebars &>/dev/null; then
        run omarchy-pkg-drop omarchy-hyprland-titlebars && { [[ $dry ]] || echo omarchy-hyprland-titlebars >"$state/dropped"; } ||
          warn "Omarchy's title bars are still installed, so mine stay off."
      fi
    fi
  else warn "The Hyprland plugins didn't build, so title bars and focus flash are skipped."; fi
fi
if [[ $keys ]]; then hypr_file keys; hypr_file console; fi
if [[ $ranges ]]; then
  hypr_file workspaces
  write "$hypr/omarchy-dots/workspace-ranges.lua" "return {
$ranges}"
fi
hypr_file init
line='require("hypr.omarchy-dots.init")'
if ! grep -qF "$line" "$hypr/hyprland.lua"; then
  save "$hypr/hyprland.lua"
  if grep -q '^require("default.hypr.toggles")' "$hypr/hyprland.lua"; then
    run sed -i "0,/^require(\"default.hypr.toggles\")/s//$line\n&/" "$hypr/hyprland.lua"
  else
    run sed -i "\$a $line" "$hypr/hyprland.lua"
  fi
fi

# ---- app setups and themes, from their own repos

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
if [[ $herdr_dots ]] && run git clone -q --depth 1 https://github.com/ramialosmann/omarchy-herdr-dots "$tmp/herdr"; then
  for f in keys.json settings.json layouts mods slow-command.zsh; do put "$tmp/herdr/$f" "$HOME/.config/herdr-app/$f"; done
  put "$tmp/herdr/bin/hp" "$HOME/.local/bin/hp"
fi
if [[ $nvim_dots ]] && run git clone -q https://github.com/ramialosmann/omarchy-nvim-dots "$tmp/nvim"; then
  save "$HOME/.config/nvim"
  run rm -rf "$HOME/.config/nvim"
  run mv "$tmp/nvim" "$HOME/.config/nvim"
fi
[[ $themes && ! $dry && ! -e $state/theme ]] && cp "$HOME/.local/state/omarchy/current/theme.name" "$state/theme" 2>/dev/null || true
for t in ${themes,,}; do
  # omarchy-theme-install deletes a theme of the same name, so one you already have is only applied.
  if [[ -d $omarchy/themes/$t ]]; then run omarchy-theme-set "$t"
  else save "$omarchy/themes/$t"; run omarchy-theme-install "https://github.com/ramialosmann/omarchy-$t-theme"; fi || warn "The $t theme didn't install."
done

if [[ $dry ]]; then echo "Dry run: nothing changed."; exit 0; fi
if [[ ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  hyprctl reload >/dev/null || true
  omarchy-restart-shell || true
fi
echo "Done. Log out and back in once for the blur. To undo everything: $here/uninstall.sh"

#!/usr/bin/env bash
# Puts back every file install.sh changed. Nothing is deleted: what was there until now moves to a folder it names.
#   ./uninstall.sh            ask, then restore
#   ./uninstall.sh --dry-run  only print what would happen
set -euo pipefail

state=$HOME/.local/state/omarchy-dots
dry=
case ${1:-} in
  "") ;;
  --dry-run) dry=1 ;;
  *) echo "Usage: ./uninstall.sh [--dry-run]" >&2; exit 1 ;;
esac
[[ -s $state/touched ]] || { echo "Nothing to undo."; exit 0; }

if [[ $dry ]]; then
  while read -r rel; do
    [[ -e $state/backup/$rel || -L $state/backup/$rel ]] && echo "would restore: ~/$rel" || echo "would remove: ~/$rel"
  done <"$state/touched"
  exit 0
fi
gum confirm "Put back everything as it was before install.sh?" || exit 0

old=$state/undone-$(date +%Y%m%d-%H%M%S)
mkdir -p "$old/files"
while read -r rel <&3; do
  if [[ -e $HOME/$rel || -L $HOME/$rel ]]; then
    mkdir -p "$old/files/$(dirname "$rel")"
    mv -T "$HOME/$rel" "$old/files/$rel"
  fi
  if [[ -e $state/backup/$rel || -L $state/backup/$rel ]]; then
    mkdir -p "$(dirname "$HOME/$rel")"
    cp -a "$state/backup/$rel" "$HOME/$rel"
  fi
done 3<"$state/touched"
rmdir "$HOME/.config/hypr/omarchy-dots/apps" "$HOME/.config/hypr/omarchy-dots" 2>/dev/null || true

theme=$(cat "$state/theme" 2>/dev/null || true)
[[ $theme ]] && { omarchy-theme-set "$theme" || echo "! Couldn't set the $theme theme again." >&2; }
if [[ -s $state/dropped ]]; then omarchy-pkg-add $(<"$state/dropped") || echo "! Couldn't install $(<"$state/dropped") again." >&2; fi
if [[ -s $state/packages ]]; then
  echo "Packages stay installed. To remove the ones install.sh added:"
  echo "  sudo pacman -Rns $(sort -u "$state/packages" | paste -sd' ')"
fi
for f in touched backup theme packages dropped; do [[ ! -e $state/$f ]] || mv "$state/$f" "$old/"; done

if [[ ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  hyprctl reload >/dev/null || true
  omarchy-restart-shell || true
fi
echo "Restored. The files from until now are in $old"

-- omarchy-dots: hyprland.lua loads this with one line. Only the files you picked are here;
-- delete one, or run uninstall.sh, to drop that piece.
local dir = os.getenv("HOME") .. "/.config/hypr/omarchy-dots/"

for _, name in ipairs({
  "look", "dock", "titlebars", "focus", "input", "keyboard", "gestures", "keys", "console", "workspaces", "bar", "switcher", "widgets", "nvim-ask",
  "apps/chrome", "apps/claude", "apps/herdr", "apps/localsend", "apps/obsidian",
  "apps/rencal", "apps/spotifast", "apps/telegram", "apps/tuxedo", "theme-dune",
}) do
  local file = io.open(dir .. name .. ".lua", "r")
  if file then
    file:close()
    dofile(dir .. name .. ".lua")
  end
end

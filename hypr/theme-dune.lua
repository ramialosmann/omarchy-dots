-- Dune: generous curves like the palace arcs, and film grain in the blur. Only while that theme is on.
-- A copy of the theme's look.lua, because Omarchy skips Lua files from installed themes.
local file = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme.name", "r")
local theme = file and file:read("l")
if file then file:close() end
if theme == "dune" then
  hl.config({ decoration = { rounding = 14, blur = { noise = 0.06 } } })
end

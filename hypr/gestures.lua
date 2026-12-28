-- Hyprland rejects a second gesture on the same fingers and direction, so Omarchy's go first.
if _G.omarchy_default_gestures ~= false then
  for _, g in ipairs({ { 3, "left" }, { 3, "right" }, { 3, "up" }, { 3, "down" }, { 4, "left" }, { 4, "right" }, { 4, "down" } }) do
    hl.gesture({ fingers = g[1], direction = g[2], action = "unset" })
  end
end

local function run(command)
  return function() hl.dispatch(hl.dsp.exec_cmd(command)) end
end

-- The workspace follows three fingers sideways. Up opens the launcher.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up", action = run("omarchy-shell -q omarchy.dock apps") })

-- Down opens the island, or Omarchy's menu if you kept its bar.
local island = io.open(os.getenv("HOME") .. "/.config/hypr/omarchy-dots/bar.lua", "r")
if island then
  island:close()
  hl.gesture({ fingers = 3, direction = "down", action = run("omarchy-shell -q island toggle") })
else
  hl.gesture({ fingers = 3, direction = "down", action = function() hl.dispatch(hl.dsp.global("omarchy:menu.root")) end })
end

-- Four fingers carry the window to the next workspace, the same way round. Down is fullscreen.
hl.gesture({ fingers = 4, direction = "left", action = function() hl.dispatch(hl.dsp.window.move({ workspace = "r+1" })) end })
hl.gesture({ fingers = 4, direction = "right", action = function() hl.dispatch(hl.dsp.window.move({ workspace = "r-1" })) end })
hl.gesture({ fingers = 4, direction = "down", action = "fullscreen" })

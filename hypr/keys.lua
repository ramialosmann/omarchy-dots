-- Shortcuts that don't belong to an app. Shortcuts for apps are in apps/.

o.rebind("SUPER + SHIFT + S", "Screenshot", "omarchy-capture-screenshot")

-- SUPER + middle click toggles full width (same as SUPER + ALT + F)
o.bind("SUPER + mouse:274", "Full width", hl.dsp.window.fullscreen({ mode = "maximized" }))

-- ── Workspaces ───────────────────────────────────────────────────────────────
-- Scroll workspaces on the FOCUSED monitor instead of globally, reversed so
-- wheel down = next and wheel up = previous (matches non-natural touchpad).

hl.unbind("SUPER + mouse_down") -- was: workspace e+1 (next non-empty globally)
hl.unbind("SUPER + mouse_up") -- was: workspace e-1 (prev non-empty globally)

o.bind("SUPER + mouse_up", "Previous workspace on monitor", hl.dsp.focus({ workspace = "m-1" }))
o.bind("SUPER + mouse_down", "Next workspace on monitor", hl.dsp.focus({ workspace = "m+1" }))
-- A mouse's thumb wheel switches workspaces on the focused monitor
o.bind("mouse_left", "Previous workspace on monitor", hl.dsp.focus({ workspace = "m-1" }))
o.bind("mouse_right", "Next workspace on monitor", hl.dsp.focus({ workspace = "m+1" }))
o.bind("SUPER + Prior", "Previous workspace on monitor", hl.dsp.focus({ workspace = "m-1" }))
o.bind("SUPER + Next", "Next workspace on monitor", hl.dsp.focus({ workspace = "m+1" }))

hl.unbind("SUPER + TAB") -- was: workspace e+1 (next non-empty globally)
hl.unbind("SUPER + SHIFT + TAB") -- was: workspace e-1 (prev non-empty globally)
o.bind("SUPER + TAB", "Next workspace on monitor", hl.dsp.focus({ workspace = "m+1" }))
o.bind("SUPER + SHIFT + TAB", "Previous workspace on monitor", hl.dsp.focus({ workspace = "m-1" }))

-- ── Copy in Claude Code ──────────────────────────────────────────────────────
-- Fullscreen Claude Code owns its mouse selection, so the terminal's own copy
-- (Ctrl+Shift+C, what stock SUPER+C sends to terminals) finds nothing. In a
-- terminal running Claude, send SUPER+C instead: Claude maps cmd+c to copy and
-- foot passes it through. Everything else keeps the stock universal copy.

-- Depth 2 = terminal -> shell -> claude. Herdr's panes don't live under its window.
local function runs_claude(pid, depth)
  if not pid or depth > 2 then return false end
  local f = io.open("/proc/" .. pid .. "/task/" .. pid .. "/children", "r")
  if not f then return false end
  local kids = f:read("a") or ""
  f:close()
  for kid in kids:gmatch("%d+") do
    local c = io.open("/proc/" .. kid .. "/comm", "r")
    local comm = c and c:read("l")
    if c then c:close() end
    if comm == "claude" or runs_claude(kid, depth + 1) then return true end
  end
  return false
end

-- Same down/up split as the stock clipboard.lua (avoids stuck synthetic keys).
local function send_once(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

hl.unbind("SUPER + C") -- was: Universal copy
o.bind("SUPER + C", "Universal copy", function()
  local w = hl.get_active_window()
  local terminal = false
  for _, tag in ipairs(w and w.tags or {}) do
    if tag:gsub("%*$", "") == "terminal" then terminal = true end
  end
  if not terminal then
    send_once("CTRL", "C")
  elseif runs_claude(w.pid, 1) then
    send_once("SUPER", "C")
  else
    send_once("CTRL SHIFT", "C")
  end
end)

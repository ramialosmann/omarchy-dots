-- A fixed range of workspaces per monitor, for connected monitors only, so an unplugged
-- display's workspaces don't pile onto another screen. SUPER + 1-0 are workspaces 1..10 everywhere.
--
-- persistent keeps empty ones: scrolling with m+1/m-1 only walks workspaces that exist.

-- Omarchy renumbers workspaces per monitor and its event handlers call o.workspaces.reconcile:
-- a no-op here switches that off.
if o.workspaces then
  o.workspaces.reconcile = function() end
end

for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  local id = tostring(workspace)
  hl.unbind("SUPER + " .. key)
  hl.unbind("SUPER + SHIFT + " .. key)
  hl.unbind("SUPER + SHIFT + ALT + " .. key)
  o.bind("SUPER + " .. key, "Switch to workspace " .. id, hl.dsp.focus({ workspace = id }))
  o.bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. id, hl.dsp.window.move({ workspace = id }))
  o.bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. id, hl.dsp.window.move({ workspace = id, follow = false }))
end

-- SUPER + F1..F10 reach workspaces 11..20, SHIFT moves the window there.
for index = 1, 10 do
  local workspace = tostring(index + 10)

  o.bind("SUPER + F" .. index, "Workspace " .. workspace, hl.dsp.focus({ workspace = workspace }))
  o.bind(
    "SUPER + SHIFT + F" .. index,
    "Move to workspace " .. workspace,
    hl.dsp.window.move({ workspace = workspace })
  )
end

-- { { output = "HDMI-A-1", first = 1, count = 10 }, ... }: written by install.sh, edit it there.
local ranges = dofile(os.getenv("HOME") .. "/.config/hypr/omarchy-dots/workspace-ranges.lua")

local connected = {}
local monitors = hl.get_monitors()
for i = 1, (type(monitors) == "table" and #monitors or 0) do
  if not monitors[i].disabled then
    connected[monitors[i].name] = true
  end
end

for _, range in ipairs(ranges) do
  if connected[range.output] then
    for offset = 0, range.count - 1 do
      hl.workspace_rule({
        workspace = tostring(range.first + offset),
        monitor = range.output,
        persistent = true,
        default = offset == 0,
      })
    end
  end
end

-- Hyprland doesn't re-run this file on hotplug, and Omarchy's monitor watcher
-- only reloads as part of its own modeless recovery. Reload on dock/undock so
-- the ranges above follow the monitors that are actually plugged in.
--
-- The subscriptions live in a global because bootstrap.lua clears package.loaded
-- on every reload, which would otherwise stack a new pair of handlers each time.
if _G.omarchy_dots_workspace_watchers then
  for _, subscription in ipairs(_G.omarchy_dots_workspace_watchers) do
    pcall(function()
      subscription:remove()
    end)
  end
end

local function reload_after_settling()
  hl.exec_cmd("sleep 1 && hyprctl reload")
end

_G.omarchy_dots_workspace_watchers = {
  hl.on("monitor.added", reload_after_settling),
  hl.on("monitor.removed", function()
    -- Hyprland leaves the removed output's workspaces on a "?" ghost; rehome them.
    hl.exec_cmd([[sleep 1 && hyprctl reload && sleep 0.5 && m=$(hyprctl monitors -j | jq -r '.[0].name') && for w in $(hyprctl workspaces -j | jq '.[] | select(.monitor=="?") | .id'); do hyprctl dispatch "hl.dsp.workspace.move({ workspace = \"$w\", monitor = \"$m\" })"; done]])
  end),
}

-- Keyboard focus changes flash the window you land on (hyprfocus, hyprpm build).
-- Flash, not shrink: shrink really resizes the window, so terminals would reflow.
local so = "/var/cache/hyprpm/" .. os.getenv("USER") .. "/hyprland-plugins/hyprfocus.so"
local f = io.open(so, "r")
if not f then return end
f:close()
hl.plugin.load(so)
-- Not up yet on the first pass; Hyprland reads the config again once it is.
if hl.get_config("plugin.hyprfocus.fade_opacity") == nil then return end

hl.animation({ leaf = "hyprfocusIn", enabled = true, speed = 0.8, bezier = "default" })
hl.animation({ leaf = "hyprfocusOut", enabled = true, speed = 2.5, bezier = "default" })
hl.config({
  plugin = {
    hyprfocus = {
      keyboard_focus_animation = "flash",
      -- Focus follows the mouse here, so flashing on it would flicker all day.
      mouse_focus_animation = "none",
      fade_opacity = 0.75,
    },
  },
})

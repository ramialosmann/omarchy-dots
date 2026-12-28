-- Gaps, borders, rounding, blur and animations.

-- Global: the notch's AlbumTint.qml goes back to this colour when the music stops.
_G.rami_active_border = "rgb(8a8a8a)"

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
hl.config({
  general = {
    -- Thinner border, grey on both states (overrides theme's accent color).
    border_size = 1,
    col = {
      active_border = _G.rami_active_border,
      inactive_border = "rgba(4a4a4aaa)",
    },

    -- Tight between windows, more breathing room at the screen edge.
    gaps_in = 7.5,
    gaps_out = 15,
  },

  -- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
  decoration = {
    -- Slightly softened corners — not round, not fully boxy.
    rounding = 7,

    -- Blur must be enabled when Hyprland STARTS. Turning it on later via
    -- `hyprctl reload` sets the flag but renders nothing, so a change here
    -- needs a logout or reboot to take effect — not just a reload.
    blur = {
      enabled = true,
      size = 3,
      passes = 4,
      noise = 0.02,
      contrast = 0.85,
      brightness = 0.13,
      vibrancy = 0.06,
      vibrancy_darkness = 0.70,
    },

    shadow = {
      enabled = false,
    },

    active_opacity = 1,
    inactive_opacity = 1,
  },
})

-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
-- Slide new workspaces in, fade old ones out. Omarchy disables the `workspaces`
-- animation by default, so the parent leaf is re-enabled here for the children.
hl.curve("myBezier", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })

hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "myBezier" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 6, bezier = "default", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 6, bezier = "default", style = "slidefade" })

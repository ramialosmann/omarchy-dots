-- Stock hyprbars (hyprpm build) on every window, tiled or floating, in place of
-- Omarchy's floating-only titlebars fork (package omarchy-hyprland-titlebars).
local function exists(path)
  local f = io.open(path, "r")
  if f then f:close() end
  return f ~= nil
end

-- Both plugins are named hyprbars and can't coexist: if an update reinstalls
-- Omarchy's, step aside rather than load two.
if exists("/usr/lib/omarchy-hyprland-titlebars/titlebars.so") then return end

local so = "/var/cache/hyprpm/" .. os.getenv("USER") .. "/hyprland-plugins/hyprbars.so"
if not exists(so) then return end
hl.plugin.load(so)
if not hl.plugin.hyprbars then return end

-- The theme's own colours, so the bars follow it.
local colors = { background = "#100f0f", foreground = "#cecdc3" }
local theme = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml", "r")
if theme then
  for line in theme:lines() do
    local name, value = line:match('^(%a+)%s*=%s*"(#%x%x%x%x%x%x)"')
    if colors[name] then colors[name] = value end
  end
  theme:close()
end
local function rgb(hex) return "rgb(" .. hex:sub(2) .. ")" end

local maximize = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']]

hl.config({
  plugin = {
    hyprbars = {
      enabled = true,
      -- 30 matches the titlebar height Omarchy's floating layout reserves.
      bar_height = 30,
      bar_color = rgb(colors.background),
      col = { text = rgb(colors.foreground) },
      bar_text_font = "monospace",
      bar_text_size = 12,
      bar_text_align = "center",
      bar_buttons_alignment = "left",
      bar_part_of_window = true,
      bar_precedence_over_border = true,
      bar_padding = 12,
      bar_button_padding = 8,
      -- macOS: glyphs appear only while hovering, lights go grey on unfocused windows.
      icon_on_hover = true,
      inactive_button_color = "rgb(555555)",
      on_double_click = maximize,
    },
  },
})

-- macOS traffic lights; left-aligned buttons are placed left to right.
for _, b in ipairs({
  { color = "rgb(ff5f57)", icon = "×", action = "hyprctl dispatch 'hl.dsp.window.close()'" },
  { color = "rgb(febc2e)", icon = "−", action = "omarchy-hyprland-window-minimize" },
  { color = "rgb(28c840)", icon = "+", action = maximize },
}) do
  hl.plugin.hyprbars.add_button({
    bg_color = b.color,
    fg_color = "rgba(000000aa)",
    size = 13,
    icon = b.icon,
    action = b.action,
  })
end

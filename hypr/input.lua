hl.config({
  input = {
    repeat_rate = 40,
    repeat_delay = 250,
    numlock_by_default = true,
    touchpad = {
      natural_scroll = true,
      -- Two-finger click is a right click.
      clickfinger_behavior = true,
      scroll_factor = 0.4,
    },
  },
  -- Faster wheel bindings, for switching workspaces with the thumb wheel. The default is 300 ms.
  binds = { scroll_event_delay = 100 },
})

o.window("(Alacritty|kitty|foot)", { scroll_touchpad = 1.5 })
o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

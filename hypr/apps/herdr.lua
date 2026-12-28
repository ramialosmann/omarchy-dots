o.rebind("SUPER + H", "Herdr", { launch = "herdr-app", focus = "^herdr-app$" })
o.rebind("SUPER + SHIFT + N", "New Herdr window", { launch = "herdr-app" })
-- Herdr counts as a terminal, so SUPER + C/V send Ctrl+Shift+C/V.
o.window("^herdr-app$", { tag = "+terminal" })

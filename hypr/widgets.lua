-- Blur behind the widget cards. ignore_alpha keeps it off their soft edges, which would turn dark and jagged.
hl.layer_rule({ match = { namespace = "rami-desktop-widgets" }, blur = true, ignore_alpha = 0.85 })

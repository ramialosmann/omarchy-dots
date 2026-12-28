o.rebind("SUPER + ALT + TAB", "Tuxedo Todo", "ghostty --class=rami.tuxedo --working-directory=" .. os.getenv("HOME") .. " -e tuxedo todo.md")
o.window("^rami\\.tuxedo$", { float = true, center = true, size = { 900, 620 } })

-- Super + Grave: seed the Quake console with a terminal instead of the default
-- agent (Claude Code). Omarchy's default/hypr/qconsole.lua launches it through
-- hl.exec_cmd when the console is first opened, so swap only that one call;
-- the agents panel, menu and Super + Ctrl + Shift + A still use the agent.
--
-- The original is kept in a global so a config reload doesn't wrap the wrapper.
_G.omarchy_dots_exec_cmd = _G.omarchy_dots_exec_cmd or hl.exec_cmd

hl.exec_cmd = function(cmd, opts)
  if type(cmd) == "string" and cmd:match("^omarchy%-agent") and opts and opts.workspace == "special:qconsole silent" then
    cmd = "xdg-terminal-exec"
  end
  return _G.omarchy_dots_exec_cmd(cmd, opts)
end

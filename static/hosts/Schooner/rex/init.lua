-- AtomicMegaNerd's Rex Lua Config
--
-- NOTE: After editing, run `rex config check` and then `rex config reload` to activate changes.

local amn = require("amn_rex_lib")

local onepassword_agent = os.getenv("HOME")
  .. "/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

amn.open_floating_tui_app({
  app = "lazygit",
  key = "alt+g",
})

amn.open_right_split_tui_app({
  app = "lazygit",
  key = "shift+alt+g",
})

amn.open_floating_tui_app({
  app = "btop",
  key = "alt+b",
})

amn.open_floating_tui_app({
  app = "fish",
  key = "alt+shift+f",
})

amn.new_rex_workspace({
  tab_names = { "Neovim", "Fish", "OpenCode" },
  key = "alt+n",
})

amn.new_remote_workspace({
  agent_socket = onepassword_agent,
  tab_names = { "Neovim", "Fish" },
  key = "alt+shift+n",
})

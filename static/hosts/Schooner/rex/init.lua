-- AtomicMegaNerd's Rex Lua Config
--
-- NOTE: After editing, run `rex config check` and then `rex config reload` to activate changes.

local amn = require("amn_rex_lib")

local onepassword_agent = os.getenv("HOME")
  .. "/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

amn.toggle_floating_tui_app({
  app = "lazygit",
  key = "alt+g",
})

amn.toggle_right_split_tui_app({
  app = "lazygit",
  key = "shift+alt+g",
})

amn.toggle_floating_tui_app({
  app = "btop",
  key = "alt+b",
})

amn.toggle_floating_tui_app({
  app = "fish",
  key = "alt+shift+f",
})

amn.new_rex_workspace({
  session_tabs = {
    { name = "Neovim", cmd = "nvim" },
    { name = "Fish" },
    { name = "OpenCode", cmd = "opencode" },
  },
  key = "alt+n",
})

amn.new_remote_workspace({
  agent_socket = onepassword_agent,
  paths = { "/home/rcd", "/home/rcd/Code/Configs/dotfiles" },
  session_tabs = {
    { name = "Neovim", cmd = "nvim" },
    { name = "Fish" },
  },
  key = "alt+shift+n",
})

-- AtomicMegaNerd's Rex Lua Config (workmbp)
--
-- NOTE: After editing, run `rex config check` and then `rex config reload` to activate changes.

local amn = require("amn_rex_lib")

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

-- The work key is in the macOS ssh-agent, unlocked from the keychain, so no
-- agent_socket is set: the action lends this machine's SSH_AUTH_SOCK.
amn.new_remote_workspace({
  tab_names = { "Neovim", "Fish" },
  key = "alt+shift+n",
})

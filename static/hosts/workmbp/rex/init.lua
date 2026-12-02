-- AtomicMegaNerd's Rex Lua Config (workmbp)
--
-- NOTE: After editing, run `rex config check` and then `rex config reload` to activate changes.

local amn = require("amn_rex_lib")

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

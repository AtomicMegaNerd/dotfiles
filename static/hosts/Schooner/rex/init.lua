-- AtomicMegaNerd's Rex Lua Config
--
-- NOTE: After editing, run `rex config check` and then `rex config reload` to activate changes.

local amn = require("amn_rex_lib")

local onepassword_agent = os.getenv("HOME")
  .. "/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

-- lazygit
amn.bind_key_to_open_block(amn.splits.floating, amn.shell_block("lazygit"), "alt+g")
amn.bind_key_to_open_block(amn.splits.right, amn.shell_block("lazygit"), "shift+alt+g")

-- btop
amn.bind_key_to_open_block(amn.splits.floating, amn.shell_block("btop"), "alt+b")

-- sbx
amn.bind_key_to_open_block(amn.splits.floating, amn.shell_block("sbx"), "alt+s")
amn.bind_key_to_open_block(amn.splits.right, amn.shell_block("sbx"), "shift+alt+s")
amn.bind_key_to_open_block(
  amn.splits.tab,
  amn.sbx_agent_block({
    {
      agent = "opencode",
      env_file = "/Users/rcd/Code/Configs/dotfiles/sbx/envs/opencode.sbxenv.yaml",
    },
    {
      agent = "pi",
      env_file = "/Users/rcd/Code/Configs/dotfiles/sbx/envs/pi.sbxenv.yaml",
    },
  }),
  "alt+a"
)

-- file browser
amn.bind_key_to_open_block(amn.splits.floating, amn.file_browser_block(), "alt+f")
amn.bind_key_to_open_block(amn.splits.right, amn.file_browser_block(), "alt+shift+f")

amn.new_remote_session({
  agent_socket = onepassword_agent,
  key = "alt+n",
})

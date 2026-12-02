-- AtomicMegaNerd's Rex Library.
local M = {}

-- The server process has neither the bundled CLI on PATH nor REX_BIN_DIR,
-- so actions that need the CLI run it by this absolute path.
local REX_BIN = (os.getenv("HOME") or "")
  .. "/Library/Application Support/com.superlogical.rex/RexServer"
  .. "/Versions/Current/Rex Server.app/Contents/MacOS/rex"

--- Return the invoking terminal's cwd, preferring the foreground process.
---@param ctx table Rex action context.
---@return string cwd
local function get_cwd(ctx)
  local process =
    assert(rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id }))
  local cwd = (process.foreground and process.foreground.cwd)
    or (process.child and process.child.cwd)
  if not cwd then
    error("Couldn't determine the focused terminal's working directory", 0)
  end
  return cwd
end

--- Bind a key to an action, erroring when the key is already in use.
---@param keybinding string
---@param action_name string
local function bind_if_available(keybinding, action_name)
  if #rex.bindings({ key = keybinding }) > 0 then
    error(("Rex keybinding %q is already in use"):format(keybinding), 0)
  end

  rex.bind(keybinding, action_name)
end

--- Build one shell window per tab name, at cwd when it is given.
---@param tab_names string[]
---@param cwd? string
---@return table initial_windows
local function build_shell_windows(tab_names, cwd)
  local initial_windows = {}

  for _, tab_name in ipairs(tab_names) do
    initial_windows[#initial_windows + 1] = {
      window_label = tab_name,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = tab_name,
        options = cwd and { cwd = cwd },
      }),
    }
  end

  return initial_windows
end

---@class TuiCfg
---@field kind string Names the action and block label, e.g. "floating".
---@field description string Palette text; "%s" is replaced with the app name.
---@field open fun(ctx: table, layout: table)

-- Per-kind pieces of a TUI app action. The public functions choose which
-- one to pass to bind_tui_app.
local FLOATING_CFG = {
  kind = "floating",
  description = "Open %s at the working directory in a floating pane.",
  open = function(_, layout)
    return rex.session.new_layer({
      bounds = { x = 0.1, y = 0.1, w = 0.8, h = 0.8 },
      layout = layout,
      focus = true,
    })
  end,
}

local RSPLIT_CFG = {
  kind = "rsplit",
  description = "Open %s at the working directory to the right of this pane.",
  open = function(ctx, layout)
    return rex.session.new_split({
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      layout = layout,
      focus = true,
    })
  end,
}

--- Define a keybinding and action that opens the app at the working
--- directory, placed per the cfg's kind.
---@param cfg TuiCfg
---@param app string
---@param key string
local function bind_tui_app(cfg, app, key)
  local label = cfg.kind .. "_" .. app
  local action_name = "open_" .. label

  rex.action({
    name = action_name,
    title = app,
    description = cfg.description:format(app),

    run = function(ctx)
      local cwd = get_cwd(ctx)

      local layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = label,
        options = {
          command = { app },
          cwd = cwd,
          interactive = true,
        },
      })

      return assert(cfg.open(ctx, layout))
    end,
  })

  bind_if_available(key, action_name)
end

--- Opens the app in a floating pane.
---@param opts { app: string, key: string }
function M.open_floating_tui_app(opts)
  bind_tui_app(FLOATING_CFG, opts.app, opts.key)
end

--- Opens the app in a new pane to the right of the invoking pane.
---@param opts { app: string, key: string }
function M.open_right_split_tui_app(opts)
  bind_tui_app(RSPLIT_CFG, opts.app, opts.key)
end

--- Define a keybinding to create a Rex workspace at the working directory.
---@param opts { tab_names: string[], key: string }
function M.new_rex_workspace(opts)
  local action_name = "new_rex_workspace"

  rex.action({
    name = action_name,
    title = "New Rex Workspace",
    description = "Create a Rex workspace at the working directory with a shell tab per name.",
    run = function(ctx)
      local cwd = get_cwd(ctx)

      return assert(rex.call("session.create", {
        label = cwd,
        initial_windows = build_shell_windows(opts.tab_names, cwd),
      }))
    end,
  })

  bind_if_available(opts.key, action_name)
end

--- Define a keybinding to create a new workspace on a remote Rex host and
--- forward this Mac's SSH agent to it. The action asks for the host. The
--- agent forwarded is opts.agent_socket, or this machine's SSH_AUTH_SOCK
--- when unset.
---@param opts { agent_socket?: string, tab_names: string[], key: string }
function M.new_remote_workspace(opts)
  local action_name = "new_remote_workspace"

  rex.action({
    name = action_name,
    title = "New Remote Workspace…",
    description = "Create a workspace on a remote host and forward the Mac's SSH agent.",
    run = function()
      local agent_socket = opts.agent_socket or os.getenv("SSH_AUTH_SOCK")
      if not agent_socket then
        error("No SSH agent socket to forward; set agent_socket or the server's SSH_AUTH_SOCK", 0)
      end

      local host = rex.ui.pick({
        title = "New remote workspace on",
        items = rex.servers(),
      })
      if not host then
        return
      end

      local remote = rex.server(host)

      local created = assert(remote.call("session.create", {
        label = host,
        initial_windows = build_shell_windows(opts.tab_names),
      }))

      assert(rex.exec.start({
        REX_BIN,
        "-S",
        host,
        "forward",
        "ssh-agent",
        "--agent",
        agent_socket,
        "--session",
        created.session_id,
      }, { detach = true, stdout = false, stderr = false }))

      return { host = host, session_id = created.session_id }
    end,
  })

  bind_if_available(opts.key, action_name)
end

return M

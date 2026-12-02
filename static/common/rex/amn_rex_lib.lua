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

--- Expand a leading ~ to the home directory, leaving other paths alone.
---@param path string
---@return string path
local function expand_home(path)
  if path:sub(1, 1) == "~" then
    return (os.getenv("HOME") or "") .. path:sub(2)
  end
  return path
end

--- Find the block named by label in this session, or nil when there is none.
---@param label string
---@return table|nil block
local function find_labeled_block(label)
  local listed = assert(rex.session.list_blocks({}))
  for _, block in ipairs(listed.blocks or {}) do
    if block.label == label then
      return block
    end
  end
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

--- Build one shell window per tab spec, at cwd when it is given. A tab's
--- cmd is typed into its shell on start, so the tab stays a shell and
--- keeps working when the program is restarted.
---@param session_tabs { name: string, cmd?: string }[]
---@param cwd? string
---@return table initial_windows
local function build_shell_windows(session_tabs, cwd)
  local initial_windows = {}

  for _, tab in ipairs(session_tabs) do
    local options = {}
    if cwd then
      options.cwd = cwd
    end
    if tab.cmd then
      options.initial_input = tab.cmd .. "\r"
    end

    initial_windows[#initial_windows + 1] = {
      window_label = tab.name,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = tab.name,
        options = options,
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
  description = "Toggle %s at the working directory in a floating pane.",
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
  description = "Toggle %s at the working directory to the right of this pane.",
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

--- Define a keybinding and action that toggles the app at the working
--- directory, placed per the cfg's kind: the key opens it, or closes the
--- pane the same label names.
---@param cfg TuiCfg
---@param app string
---@param key string
local function bind_tui_app(cfg, app, key)
  local label = cfg.kind .. "_" .. app
  local action_name = "toggle_" .. label

  rex.action({
    name = action_name,
    title = app,
    description = cfg.description:format(app),

    run = function(ctx)
      local block = find_labeled_block(label)
      if block ~= nil then
        return assert(
          rex.call("block.close", { session_id = ctx.session_id, block_id = block.block_id })
        )
      end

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

--- Toggles the app in a floating pane.
---@param opts { app: string, key: string }
function M.toggle_floating_tui_app(opts)
  bind_tui_app(FLOATING_CFG, opts.app, opts.key)
end

--- Toggles the app in a new pane to the right of the invoking pane.
---@param opts { app: string, key: string }
function M.toggle_right_split_tui_app(opts)
  bind_tui_app(RSPLIT_CFG, opts.app, opts.key)
end

--- Define a keybinding to create a Rex workspace, asking for its directory.
--- The prompt starts at ~, and an empty answer means the home directory.
---@param opts { session_tabs: { name: string, cmd?: string }[], key: string }
function M.new_rex_workspace(opts)
  local action_name = "new_rex_workspace"

  rex.action({
    name = action_name,
    title = "New Rex Workspace",
    description = "Ask for a directory and create a Rex workspace there, with a shell tab per name.",
    run = function()
      local path = rex.ui.input({
        title = "New workspace at",
        value = "~",
        confirm = "Create Workspace",
      })
      if path == nil then
        return
      end
      if path == "" then
        path = "~"
      end

      local cwd = expand_home(path)

      return assert(rex.call("session.create", {
        label = cwd,
        idempotency_key = (action_name .. ":" .. cwd):sub(1, 128),
        initial_windows = build_shell_windows(opts.session_tabs, cwd),
      }))
    end,
  })

  bind_if_available(opts.key, action_name)
end

--- Define a keybinding to create a new workspace on a remote Rex host and
--- forward this Mac's SSH agent to it. The action asks for the host, then
--- asks which of opts.paths, absolute directories on the host, to open
--- every tab at. The agent forwarded is opts.agent_socket, or this
--- machine's SSH_AUTH_SOCK when unset.
---@param opts { agent_socket?: string, paths: string[], session_tabs: { name: string, cmd?: string }[], key: string }
function M.new_remote_workspace(opts)
  local action_name = "new_remote_workspace"

  rex.action({
    name = action_name,
    title = "New Remote Workspace…",
    description = "Create a workspace at a directory you pick on a remote host and forward the Mac's SSH agent.",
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

      local path = rex.ui.pick({
        title = "New remote workspace at",
        items = opts.paths,
      })
      if not path then
        return
      end

      local remote = rex.server(host)

      local created = assert(remote.call("session.create", {
        idempotency_key = (action_name .. ":" .. host .. ":" .. path):sub(1, 128),
        initial_windows = build_shell_windows(opts.session_tabs, path),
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

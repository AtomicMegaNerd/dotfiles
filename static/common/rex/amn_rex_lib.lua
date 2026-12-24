-- AtomicMegaNerd's Rex Library.
local M = {}

-- Helpers, declared up front so the exported functions can be written
-- first and the file reads top-down as its public face.
local H = {}

--- The context an action's run receives. A field Rex doesn't know is absent.
---@class RexCtx
---@field session_id? string ID of the session the action runs in.
---@field block_id? string ID of the pane the action ran from.
---@field client_id? string ID of the client that triggered it.
---@field origin? string What triggered it: "key", "palette", an event name, ...
---@field server? string Label of the server that owns the action's session.

---@class ToggleTuiAppOpts
---@field app string
---@field key string

--- The floating flavor of the toggle: an overlay pane above the session.
---@param opts ToggleTuiAppOpts
function M.toggle_floating_tui_app(opts)
  H.bind_tui_app(H.FLOATING_CFG, opts.app, opts.key)
end

--- The split flavor: a new pane to the right of the invoking one.
---@param opts ToggleTuiAppOpts
function M.toggle_right_split_tui_app(opts)
  H.bind_tui_app(H.RSPLIT_CFG, opts.app, opts.key)
end

---@class SessionTab
---@field name string
---@field cmd? string Typed into the shell once it starts, not run as its program.

---@class NewWorkspaceOpts
---@field session_tabs SessionTab[]
---@field key string

--- Prompts for a directory (starting at ~) and opens one shell tab per spec there.
---@param opts NewWorkspaceOpts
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

      local cwd = H.expand_home(path)

      return assert(rex.call("session.create", {
        label = cwd,
        idempotency_key = (action_name .. ":" .. cwd):sub(1, 128),
        initial_windows = H.build_shell_windows(opts.session_tabs, cwd),
      }))
    end,
  })

  H.bind_if_available(opts.key, action_name)
end

---@class NewRemoteWorkspaceOpts
---@field agent_socket? string Agent socket to forward; SSH_AUTH_SOCK when unset.
---@field paths string[] Absolute, on the remote host.
---@field session_tabs SessionTab[]
---@field key string

--- Picks a host, then one of opts.paths, and lends this Mac's SSH agent to the new session.
---@param opts NewRemoteWorkspaceOpts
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
        initial_windows = H.build_shell_windows(opts.session_tabs, path),
      }))

      -- The server process's PATH is not the login shell's, so `rex`
      -- (no slash, looked up in PATH) needs the login PATH handed over.
      local proc = assert(rex.exec.start({
        "rex",
        "-S",
        host,
        "forward",
        "ssh-agent",
        "--agent",
        agent_socket,
        "--session",
        created.session_id,
      }, {
        detach = true,
        stdout = false,
        env = { PATH = rex.exec.login_path() },
      }))

      -- A healthy forward runs indefinitely; exiting within 5s means it failed.
      local early = proc:wait(5)
      if early then
        error(
          ("ssh-agent forward to %s failed (exit %d): %s"):format(host, early.code, early.stderr),
          0
        )
      end

      return { host = host, session_id = created.session_id }
    end,
  })

  H.bind_if_available(opts.key, action_name)
end

-- Helpers

--- The invoking terminal's foreground process's cwd (nvim, say) — the shell's is often stale.
---@param ctx RexCtx
---@return string cwd
H.get_cwd = function(ctx)
  local process =
    assert(rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id }))
  local cwd = process.foreground and process.foreground.cwd
  return assert(cwd, "Couldn't determine the focused terminal's working directory")
end

---@class TuiCfg
---@field kind string
---@field description string Palette text; "%s" is replaced with the app name.
---@field open fun(ctx: RexCtx, layout: table)

---@type TuiCfg
H.FLOATING_CFG = {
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

---@type TuiCfg
H.RSPLIT_CFG = {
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

--- The label is the toggle state: absent means open, present means close.
---@param cfg TuiCfg
---@param app string
---@param key string
H.bind_tui_app = function(cfg, app, key)
  local label = cfg.kind .. "_" .. app
  local action_name = "toggle_" .. label

  rex.action({
    name = action_name,
    title = app,
    description = cfg.description:format(app),

    ---@param ctx RexCtx
    run = function(ctx)
      local block = rex.block(label)
      if block ~= nil then
        return assert(block:close({}))
      end

      local cwd = H.get_cwd(ctx)

      local layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = label,
        options = {
          command = { app },
          cwd = cwd,
        },
      })

      return assert(cfg.open(ctx, layout))
    end,
  })

  H.bind_if_available(key, action_name)
end

--- Expand a leading ~ against HOME rather than hope the server does it.
---@param path string
---@return string path
H.expand_home = function(path)
  if path:sub(1, 1) == "~" then
    return assert(os.getenv("HOME"), "HOME is not set") .. path:sub(2)
  end
  return path
end

--- cmd is typed as initial_input, never the pane's program: quitting the program leaves a live shell in the tab.
---@param session_tabs SessionTab[]
---@param cwd? string
H.build_shell_windows = function(session_tabs, cwd)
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

--- Fail the reload rather than shadow an existing binding on the same key.
---@param keybinding string
---@param action_name string
H.bind_if_available = function(keybinding, action_name)
  if #rex.bindings({ key = keybinding }) > 0 then
    error(("Rex keybinding %q is already in use"):format(keybinding), 0)
  end

  rex.bind(keybinding, action_name)
end

return M

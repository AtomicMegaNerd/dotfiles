-- AtomicMegaNerd's Rex Library.

-- Module and Class definition ================================================
local M = {}
local H = {}
M.Sandbox = {}

-- Types ----------------------------------------------------------------------

--- The context an action's run receives. A field Rex doesn't know is absent.
---@class RexCtx
---@field session_id? string ID of the session the action runs in.
---@field block_id? string ID of the pane the action ran from.
---@field client_id? string ID of the client that triggered it.
---@field origin? string What triggered it: "key", "palette", an event name, ...
---@field server? string Label of the server that owns the action's session.

--- Rex supports different kinds of blocks (shell, fs.browser, etc.) which will
--- all have different options, flavor, etc. This type represents these different blocks
--- in our library
---@class RexBlock
---@field id string Each block needs its own unique ID regardless of kind
---@field description string A user friendly description
---@field flavor string The layout flavor to create.
---@field options fun(ctx: RexCtx): table<string, any>? The builder function that will return the
--- options for this type

--- What kind of split is this, floating, rsplit, etc?
---@class RexSplitKind
---@field name string The label prefix: "floating" or "rsplit".
---@field open fun(ctx: RexCtx, layout: table)

-- This represents the options we pass into a new remote Rex Session running on a different host
---@class NewRemoteSessionOpts
---@field agent_socket? string Agent socket to forward; SSH_AUTH_SOCK when unset.
---@field key string

--- A sandbox as `sbx list --json` reports it.
---@class AgentSandbox
---@field name string
---@field agent string
---@field status string
---@field effective_working_dir string

-- Splits and toggles ---------------------------------------------------------

---@type table<string, RexSplitKind>
M.splits = {
  --- This instance represents a floating pane over the active window.
  floating = {
    name = "floating",
    open = function(_, layout)
      return rex.session.new_layer({
        bounds = { x = 0.1, y = 0.1, w = 0.8, h = 0.8 },
        layout = layout,
        focus = true,
      })
    end,
  },

  --- This instance represents a split to the right of the active pane.
  right = {
    name = "rsplit",
    open = function(ctx, layout)
      return rex.session.new_split({
        anchor_id = ctx.block_id,
        direction = "horizontal",
        side = "after",
        layout = layout,
        focus = true,
      })
    end,
  },

  --- This instance represents a new tab (window) in the current session.
  tab = {
    name = "tab",
    open = function(_, layout)
      return rex.session.new_window({ layout = layout })
    end,
  },
}

--- Bind a key to open a Rex block using the specified kind of split. Opening
--- the block again when it already exists closes it.
---@param split RexSplitKind
---@param block RexBlock
---@param key string
function M.bind_key_to_open_block(split, block, key)
  local label = split.name .. "_" .. block.id
  local action_name = "toggle_" .. label

  rex.action({
    name = action_name,
    title = block.id,
    description = block.description,

    ---@param ctx RexCtx
    run = function(ctx)
      local existing_block = rex.block(label)
      if existing_block ~= nil then
        return assert(existing_block:close({}))
      end

      local opts = block.options(ctx)
      if opts == nil then
        return
      end

      local layout = rex.layout.block({
        flavor = block.flavor,
        label = label,
        options = opts,
      })
      return assert(split.open(ctx, layout))
    end,
  })

  H.bind_if_available(key, action_name)
end

-- Block constructors ---------------------------------------------------------

--- This builder function returns a shell block with the specified app executed
---@param app string
---@param args? string[] Extra command-line arguments, e.g. { "--headless" }.
---@return RexBlock
function M.shell_block(app, args)
  local id = app
  if args then
    id = app .. " " .. table.concat(args, " ")
  end
  return {
    id = id,
    flavor = "com.superlogical.terminal.shell",
    description = ("Open the app %s in the working directory."):format(app),
    options = function(ctx)
      -- command is an argv array; `unpack` spreads the args list into it,
      -- so { "nvim", unpack({ "--headless" }) } is { "nvim", "--headless" }.
      return { command = { app, unpack(args or {}) }, cwd = H.get_cwd(ctx) }
    end,
  }
end

--- This builder function returns a file browser block open at the specified path (defaults to the
--- working directory).
---@param path? string
---@return RexBlock
function M.file_browser_block(path)
  return {
    id = "files",
    flavor = "com.superlogical.fs.browser",
    description = ("Open the file browser at path %s."):format(path or "the working directory"),
    options = function(ctx)
      return { working_dir = path or H.get_cwd(ctx) }
    end,
  }
end

--- Parse the JSON text printed by `sbx list --json` into AgentSandbox objects.
---@param text string
---@return AgentSandbox[]
function M.Sandbox.parse(text)
  return assert(rex.json.decode(text))
end

--- This builder function returns a block that attaches to a sandboxed coding
--- agent (sbx) in a new tab.
---@return RexBlock
function M.sbx_agent_block()
  return {
    id = "sbx_agent",
    flavor = "com.superlogical.terminal.shell",
    description = "Attach to a sandboxed coding agent (sbx) in a new tab",
    options = function(ctx)
      local cwd = H.get_cwd(ctx)

      local listed = assert(rex.exec({ "fish", "-c", "sbx list --json" }))
      local sandboxes = M.Sandbox.parse(listed.stdout)

      local items = {}
      for _, box in ipairs(sandboxes) do
        if box.effective_working_dir == cwd then
          items[#items + 1] = { id = box.name, title = box.name, subtitle = box.agent }
        end
      end

      if #items == 0 then
        error(("no sandbox for %s — run sbxagent create <agent> first"):format(cwd), 0)
      end

      local name = rex.ui.pick({ title = "Sandbox", items = items })
      if not name then
        return nil
      end

      return { command = { "sbx", "run", "--name", name }, cwd = cwd }
    end,
  }
end

-- Remote sessions ------------------------------------------------------------

--- Pick a host, create a bare session on it, and lend this Mac's SSH agent to the new session.
---@param opts NewRemoteSessionOpts
function M.new_remote_session(opts)
  local action_name = "new_remote_session"

  rex.action({
    name = action_name,
    title = "New Remote Rex Session",
    description = "Create a remote Rex session with SSH forwarding enabled",
    run = function()
      local agent_socket = opts.agent_socket or os.getenv("SSH_AUTH_SOCK")
      if not agent_socket then
        error("No SSH agent socket to forward", 0)
      end

      local host = rex.ui.pick({
        title = "Server",
        items = rex.servers(),
      })
      if not host then
        return
      end

      local created = assert(rex.server(host).call("session.create", {
        initial_windows = {
          { layout = rex.layout.block({ flavor = "com.superlogical.terminal.shell" }) },
        },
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

-- Utilities ------------------------------------------------------------------

--- The invoking terminal's foreground process's cwd (nvim, say) — the shell's is often stale.
---@param ctx RexCtx
---@return string cwd
H.get_cwd = function(ctx)
  local process =
    assert(rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id }))
  local cwd = process.foreground and process.foreground.cwd
  return assert(cwd, "Couldn't determine the focused terminal's working directory")
end

--- Bind a key to an action, failing loudly with an error if the key is already bound.
---@param keybinding string
---@param action_name string
H.bind_if_available = function(keybinding, action_name)
  if #rex.bindings({ key = keybinding }) > 0 then
    error(("Rex keybinding %q is already in use"):format(keybinding), 0)
  end

  rex.bind(keybinding, action_name)
end

return M

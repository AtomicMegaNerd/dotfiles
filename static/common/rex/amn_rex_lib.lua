-- AtomicMegaNerd's Rex Library.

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
---@field description string A user friendly description
---@field flavor string The layout flavor to create.
---@field options fun(ctx: RexCtx): table<string, any>? The builder function that will return the
--- options for this type
---@field id? string Rex's id for the last block created from this recipe; nil until then.

--- What kind of split is this, floating, rsplit, etc?
---@class RexSplitKind
---@field open fun(ctx: RexCtx, layout: table)

-- This represents the options we pass into a new remote Rex Session running on a different host
---@class NewRemoteSessionOpts
---@field agent_socket string Agent socket to forward.
---@field key string

--- A sandbox as `sbx list --json` reports it.
---@class AgentSandbox
---@field name string
---@field agent string
---@field effective_working_dir string

--- The subset of the `rex` global that functions in this library use. Passed in
--- so tests can supply a mock.
---@class RexApi
---@field action fun(opts: { name: string, title: string, description: string, run: fun(ctx: RexCtx) })
---@field bind fun(key: string, action_name: string)
---@field json { decode: fun(text: string): table }
---@field block { call: fun(flavor: string, name: string, args: table): table }
---@field layout { block: fun(opts: { flavor: string, options: table }): table }
---@field exec RexExec
---@field ui { pick: fun(opts: { title: string, items: table }): string? }

--- `rex.exec` carries `.session`, which runs a command in the session's shell.
--- Its result carries the exit code, what the terminal showed, and `ok`.
---@class RexExec
---@field session fun(argv: string[]): { code: integer, output: string, ok: boolean }

-- Variables ------------------------------------------------------------------

--- The flavor of a shell terminal block, used by every block builder here.
local SHELL_FLAVOR = "com.superlogical.terminal.shell"

--- The sbx agents the flake provides: each has sbx/envs/<agent>.sbxenv.yaml.
local OPENCODE = "opencode"
local PI = "pi"
local AGENTS = { OPENCODE, PI }

-- Internal helpers, exported as M.H at the bottom so the test suite can reach
-- them. Declared up front so the public API below can reference it; the helper
-- functions themselves are defined at the bottom.
local H = {}
H.Sandbox = {}

-- Public API =================================================================

local M = {}

-- Splits and toggles ---------------------------------------------------------

---@type table<string, RexSplitKind>
M.splits = {
  --- This instance represents a floating pane over the active window.
  floating = {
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
    open = function(_, layout)
      return rex.session.new_window({
        layout = layout,
        focus = true,
      })
    end,
  },
}

--- Bind a key to open a Rex block using the specified kind of split. Pressing
--- the key again closes the block it opened.
--- `rex_api` defaults to the `rex` global; tests pass a mock.
---@param split RexSplitKind
---@param block RexBlock
---@param key string
---@param rex_api? RexApi
function M.bind_key_to_open_block(split, block, key, rex_api)
  assert(type(key) == "string" and #key > 0, "key must be a non-empty string")
  rex_api = rex_api or rex
  -- Rex action names are unique, lowercase [a-z0-9_]+ strings, so the key's
  -- separators become underscores.
  local action_name = "bind_block_to_" .. key:lower():gsub("%W", "_")

  rex_api.action({
    name = action_name,
    title = block.description,
    description = block.description,

    ---@param ctx RexCtx
    run = function(ctx)
      local pane = block.id and rex_api.block(block.id)
      if pane then
        pane:close()
        return
      end

      local opts = block.options(ctx)
      if opts == nil then
        return
      end

      local layout = rex_api.layout.block({
        flavor = block.flavor,
        options = opts,
      })
      local created = split.open(ctx, layout)
      if created == nil then
        return
      end

      block.id = created.block_ids[1]
    end,
  })

  rex_api.bind(key, action_name)
end

-- Block constructors ---------------------------------------------------------

--- This builder function returns a shell block with the specified app executed
---@param app string
---@param args? string[] Extra command-line arguments, e.g. { "--headless" }.
---@param rex_api? RexApi
---@return RexBlock
function M.shell_block(app, args, rex_api)
  rex_api = rex_api or rex
  return {
    flavor = SHELL_FLAVOR,
    description = ("Open the app %s in the working directory."):format(app),
    options = function(ctx)
      -- command is an argv array; `unpack` spreads the args list into it,
      return { command = { app, unpack(args or {}) }, cwd = H.get_cwd(ctx, rex_api) }
    end,
  }
end

--- This builder function returns a file browser block open at the working directory.
---@return RexBlock
function M.file_browser_block()
  return {
    flavor = "com.superlogical.fs.browser",
    description = "Open the file browser in the working directory.",
    options = function(ctx)
      return { working_dir = H.get_cwd(ctx, rex) }
    end,
  }
end

--- This builder function returns a block that attaches to a sandboxed coding
--- agent (sbx) in a new tab. When no sandbox exists for the working directory,
--- it offers to create one. `rex_api` defaults to the `rex` global; tests pass a mock.
---@param env_home string Directory holding each agent's <agent>.sbxenv.yaml.
---@param rex_api? RexApi
---@return RexBlock
function M.sbx_agent_block(env_home, rex_api)
  H.assert_required_sbx_env_files_present(env_home)

  rex_api = rex_api or rex
  return {
    flavor = SHELL_FLAVOR,
    description = "Attach to a sandboxed coding agent (sbx) in a new tab",
    options = function(ctx)
      local cwd = H.get_cwd(ctx, rex_api)

      local listed = assert(rex_api.exec.session({ "sbx", "list", "--json" }))
      assert(listed.ok, listed.output)
      local sandboxes = H.Sandbox.parse(listed.output, rex_api.json.decode)

      local items = {}
      for _, box in ipairs(sandboxes) do
        if box.effective_working_dir == cwd then
          items[#items + 1] = { id = box.name, title = box.name, subtitle = box.agent }
        end
      end

      local name
      if #items == 0 then
        name = H.create_sandbox(env_home, cwd, rex_api)
      else
        name = rex_api.ui.pick({ title = "Sandbox", items = items })
      end
      if name == nil then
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
      -- The user gets to pick any servers that are setup as Remote Hosts
      local host = rex.ui.pick({
        title = "Server",
        items = rex.servers(),
      })
      if not host then
        return
      end

      local created = rex.server(host).call("session.create", {
        initial_windows = {
          {
            layout = rex.layout.block({ flavor = SHELL_FLAVOR }),
          },
        },
      })

      local forward = ("exec rex -S %s forward ssh-agent --agent '%s' --session %s"):format(
        host,
        opts.agent_socket,
        created.session_id
      )

      rex.exec.start({ "fish", "-c", forward }, { detach = true })
    end,
  })
  rex.bind(opts.key, action_name)
end

-- Internal helpers -----------------------------------------------------------

--- Parse the JSON text printed by `sbx list --json` into AgentSandbox objects.
---@param text string
---@param decode fun(text: string): table
---@return AgentSandbox[]
function H.Sandbox.parse(text, decode)
  return assert(decode(text))
end

--- Raise unless every agent's env file exists in `env_home`.
---@param env_home string
function H.assert_required_sbx_env_files_present(env_home)
  for _, agent in ipairs(AGENTS) do
    local path = env_home .. agent .. ".sbxenv.yaml"
    local file = io.open(path)
    if file == nil then
      error("no sbx env file for agent " .. agent .. ": " .. path)
    end
    file:close()
  end
end

--- Ask which agent to run, create its sandbox named after the directory, and
--- return the sandbox's name. Returns nil when the user cancels. Raises with
--- sbx's output when the create command fails.
---@param env_home string
---@param cwd string
---@param rex_api RexApi
---@return string?
function H.create_sandbox(env_home, cwd, rex_api)
  local items = {}
  for _, agent in ipairs(AGENTS) do
    items[#items + 1] = { id = agent, title = agent }
  end

  local picked = rex_api.ui.pick({ title = "Agent", items = items })
  if picked == nil then
    return nil
  end

  local sandbox = cwd:match("[^/]+$") .. "-" .. picked
  local result = assert(rex_api.exec.session({
    "sbx",
    "env",
    "create",
    "--name",
    sandbox,
    "--env-arg",
    "workspace=" .. cwd,
    env_home .. picked .. ".sbxenv.yaml",
  }))
  assert(result.ok, result.output)

  return sandbox
end

--- The invoking terminal's foreground process's cwd (nvim, say) — the shell's is often stale.
---@param ctx RexCtx
---@param rex_api RexApi
---@return string cwd
function H.get_cwd(ctx, rex_api)
  local process =
    assert(rex_api.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id }))
  local foreground = assert(process.foreground, "no foreground process")
  return foreground.cwd
end

-- Export ---------------------------------------------------------------------

--- Internal helpers, exposed only so the test suite can reach them. Not part of
--- the public API and may change without notice.
M.H = H

return M

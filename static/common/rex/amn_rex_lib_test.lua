-- Run from this directory: rex do amn_rex_lib_test.lua

-- Module and setup ===========================================================

local lu = require("vendor.luaunit")
local amn = require("amn_rex_lib")

-- luaunit calls os.date(os.getenv("LUAUNIT_DATEFMT")), but Rex's os.date rejects nil.
-- Pretend the env var is set so luaunit's line works unmodified.
---@diagnostic disable: duplicate-set-field
local real_getenv = os.getenv
os.getenv = function(key)
  return key == "LUAUNIT_DATEFMT" and "%Y-%m-%d %H:%M:%S" or real_getenv(key)
end
---@diagnostic enable: duplicate-set-field

local CWD = "/Users/rcd/Code/Configs/dotfiles"

-- The real env files, relative to this script's directory (rex do runs from it).
local ENV_HOME = "../../../sbx/envs/"

-- Fixture names, as create_sandbox derives them: <cwd basename>-<agent>.
local AGENT = "opencode"
local SANDBOX = "dotfiles-opencode"
local OTHER_AGENT = "pi"
local OTHER_SANDBOX = "project-pi"
local OTHER_CWD = "/other/project"

-- Mocks ----------------------------------------------------------------------

--- Mock rex for get_cwd: block.call returns `call_result`.
---@param call_result table?
local function mock_rex_for_get_cwd(call_result)
  local mock_rex = {}
  mock_rex.block = {
    call = function()
      return call_result
    end,
  }
  return mock_rex
end

--- Mock rex for sbx_agent_block: the terminal reports the foreground process in
--- `cwd`, exec.session runs the commands (`sbx list` answers `listed`, the
--- create answers success), json decode answers `decoded`, and the picker
--- answers `picked_sandbox`.
---@param picked_sandbox string?
---@param listed table?
---@param decoded table?
local function mock_rex_for_sbx_agent_block(picked_sandbox, listed, decoded)
  local mock_rex = {}
  mock_rex.json = {
    decode = function()
      return decoded
    end,
  }
  mock_rex.block = {
    call = function()
      return { foreground = { cwd = CWD } }
    end,
  }
  mock_rex.exec = {
    session = function(argv)
      if argv[2] == "list" then
        return listed
      end
      return { code = 0, ok = true }
    end,
  }
  mock_rex.ui = {
    pick = function(opts)
      mock_rex.offered = opts.items
      return picked_sandbox
    end,
  }
  return mock_rex
end

--- Mock rex for create_sandbox: the picker answers `agent`, and exec.session
--- records the create command's argv and returns `exec_result`.
---@param agent string?
---@param exec_result table?
local function mock_rex_for_create_sandbox(agent, exec_result)
  local mock_rex = {}
  mock_rex.ui = {
    pick = function(opts)
      mock_rex.offered = opts.items
      return agent
    end,
  }
  mock_rex.exec = {
    session = function(argv)
      mock_rex.create_argv = argv
      return exec_result
    end,
  }
  return mock_rex
end

-- Tests ----------------------------------------------------------------------

TestShellBlock = lu.parameterizedTests({
  runs_app_with_no_args = { {
    app = "btop",
    command = { "btop" },
  } },
  runs_app_with_args = {
    {
      app = "nvim",
      args = { "--headless" },
      command = { "nvim", "--headless" },
    },
  },
}, function(_, case)
  local mock_rex = mock_rex_for_get_cwd({ foreground = { cwd = CWD } })
  local opts = amn.shell_block(case.app, case.args, mock_rex).options({ block_id = "b" })

  assert(opts)
  lu.assertEquals(opts.command, case.command)
  lu.assertEquals(opts.cwd, CWD)
end)

TestSbxAgentBlock = lu.parameterizedTests({
  attaches_to_picked_sandbox = {
    {
      picked_sandbox = SANDBOX,
      listed = {
        code = 0,
        ok = true,
        output = ('[{"name":"%s","agent":"%s","effective_working_dir":"%s"},{"name":"%s","agent":"%s","effective_working_dir":"%s"}]'):format(
          SANDBOX,
          AGENT,
          CWD,
          OTHER_SANDBOX,
          OTHER_AGENT,
          OTHER_CWD
        ),
      },
      decoded = {
        { name = SANDBOX, agent = AGENT, effective_working_dir = CWD },
        { name = OTHER_SANDBOX, agent = OTHER_AGENT, effective_working_dir = OTHER_CWD },
      },
    },
  },
  listing_never_ran = { {
    expect_error = true,
  } },
  listing_failed = {
    {
      listed = { code = 1, ok = false, output = "" },
      expect_error = true,
    },
  },
}, function(_, case)
  local mock_rex = mock_rex_for_sbx_agent_block(case.picked_sandbox, case.listed, case.decoded)
  local ok, opts = pcall(amn.sbx_agent_block(ENV_HOME, mock_rex).options, { block_id = "b" })

  if case.expect_error then
    lu.assertFalse(ok)
    return
  end

  assert(opts)
  lu.assertEquals(mock_rex.offered, {
    { id = SANDBOX, title = SANDBOX, subtitle = AGENT },
  })
  lu.assertEquals(opts.command, { "sbx", "run", "--name", case.picked_sandbox })
  lu.assertEquals(opts.cwd, CWD)
end)

TestSbxAgentBlockCreateThenAttach = {}

function TestSbxAgentBlockCreateThenAttach:test_creates_sandbox_then_attaches()
  local mock_rex = mock_rex_for_sbx_agent_block(AGENT, {
    code = 0,
    ok = true,
    output = "[]",
  }, {})

  local opts = amn.sbx_agent_block(ENV_HOME, mock_rex).options({ block_id = "b" })

  assert(opts)
  lu.assertEquals(opts.command, { "sbx", "run", "--name", SANDBOX })
  lu.assertEquals(opts.cwd, CWD)
end

TestSbxAgentBlockCancel = {}

function TestSbxAgentBlockCancel:test_cancelled_pick_opens_nothing()
  local mock_rex = mock_rex_for_sbx_agent_block(nil, {
    code = 0,
    ok = true,
    output = "[]",
  }, {})

  lu.assertIsNil(amn.sbx_agent_block(ENV_HOME, mock_rex).options({ block_id = "b" }))
end

TestSbxAgentBlockEnvFiles = {}

function TestSbxAgentBlockEnvFiles:test_missing_env_files_raise()
  lu.assertError(amn.sbx_agent_block, "/nonexistent/", nil)
end

TestGetCwd = lu.parameterizedTests({
  gets_foreground_process_cwd = { {
    call_result = { foreground = { cwd = CWD } },
  } },
  no_foreground_process = { {
    call_result = {},
    expect_error = true,
  } },
  terminal_call_failed = { {
    expect_error = true,
  } },
}, function(_, case)
  local mock_rex = mock_rex_for_get_cwd(case.call_result)
  local ok, cwd = pcall(amn.H.get_cwd, { block_id = "b" }, mock_rex)

  if case.expect_error then
    lu.assertFalse(ok)
    return
  end

  lu.assertEquals(cwd, CWD)
end)

TestCreateSandbox = lu.parameterizedTests({
  creates_sandbox_for_picked_agent = {
    {
      agent = AGENT,
      exec_result = { code = 0, ok = true },
    },
  },
  create_command_never_ran = {
    {
      agent = AGENT,
      expect_error = true,
    },
  },
  create_command_failed = {
    {
      agent = AGENT,
      exec_result = { code = 1, ok = false },
      expect_error = true,
    },
  },
}, function(_, case)
  local mock_rex = mock_rex_for_create_sandbox(case.agent, case.exec_result)
  local ok, sandbox = pcall(amn.H.create_sandbox, ENV_HOME, CWD, mock_rex)

  if case.expect_error then
    lu.assertFalse(ok)
    return
  end

  lu.assertEquals(sandbox, SANDBOX)
  lu.assertEquals(mock_rex.offered, {
    { id = AGENT, title = AGENT },
    { id = OTHER_AGENT, title = OTHER_AGENT },
  })
  lu.assertEquals(mock_rex.create_argv, {
    "sbx",
    "env",
    "create",
    "--name",
    SANDBOX,
    "--env-arg",
    "workspace=" .. CWD,
    ENV_HOME .. AGENT .. ".sbxenv.yaml",
  })
end)

TestCreateSandboxCancel = {}

function TestCreateSandboxCancel:test_cancelled_agent_pick_creates_nothing()
  local mock_rex = mock_rex_for_create_sandbox(nil)

  local sandbox = amn.H.create_sandbox(ENV_HOME, CWD, mock_rex)

  lu.assertIsNil(sandbox)
  lu.assertIsNil(mock_rex.create_argv)
end

os.exit(lu.LuaUnit.run())

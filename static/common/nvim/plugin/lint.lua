require("lint").linters_by_ft = {
  go = { "golangcilint" },
  yaml = { "yamllint" },
  markdown = { "markdownlint-cli2" },
  nix = { "statix", "deadnix" },
}

local linting = vim.api.nvim_create_augroup("Linting", { clear = true })

local function try_lint()
  require("lint").try_lint()
end

-- Lint when entering a buffer, after saving, and when leaving insert mode.
vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
  group = linting,
  callback = try_lint,
})

-- TextChanged fires on every change in normal mode, so debounce it instead of
-- spawning a linter process on each keystroke.
local debounce = assert(vim.uv.new_timer())
debounce:unref()
vim.api.nvim_create_autocmd("TextChanged", {
  group = linting,
  callback = function()
    debounce:stop()
    debounce:start(300, 0, vim.schedule_wrap(try_lint))
  end,
})

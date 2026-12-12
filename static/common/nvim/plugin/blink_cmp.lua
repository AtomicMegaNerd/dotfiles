local cmp = require("blink.cmp")
cmp.setup({
  keymap = { preset = "enter" },

  completion = {
    list = { selection = { preselect = true, auto_insert = true } },
    menu = {
      draw = {
        padding = 1,
        columns = { { "label" }, { "kind_icon", "kind" }, { "source_name" } },
      },
    },
    ghost_text = { enabled = false },
  },

  sources = {
    default = { "lsp", "path", "buffer" },
    per_filetype = {
      html = { "lsp", "path" },
      javascriptreact = { "lsp", "path" },
      markdown = { "lsp", "path" },
      typescriptreact = { "lsp", "path" },
    },
  },

  signature = { enabled = true },
})

-- Build the native fuzzy matcher only when blink actually changes, not on startup.
vim.api.nvim_create_autocmd("PackChanged", {
  callback = function(ev)
    local spec, kind = ev.data.spec, ev.data.kind
    if spec.name == "blink.cmp" and (kind == "install" or kind == "update") then
      require("blink.cmp").build():pwait(120000)
    end
  end,
})

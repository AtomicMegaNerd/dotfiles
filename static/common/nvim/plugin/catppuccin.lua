local catppuccin = require("catppuccin")
local env_flavor = vim.env.CATPPUCCIN_FLAVOR
local flavor = env_flavor and env_flavor ~= "" and env_flavor or "frappe"
catppuccin.setup({
  flavour = flavor,
  no_italic = true,
  integrations = {
    grug_far = true,
    mini = true,
    blink_cmp = true,
    fzf = true,
    render_markdown = true,
  },
  -- Make comments stand out a lot more
  -- The `all` key applies to every flavour; catppuccin deep-merges it under
  -- per-flavour overrides, so specific flavours can still win later.
  highlight_overrides = {
    all = function(c)
      return {
        Comment = { fg = c.teal },
      }
    end,
  },
})
vim.cmd.colorscheme("catppuccin-nvim")

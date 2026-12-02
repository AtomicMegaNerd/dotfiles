local grug = require("grug-far")
local map = vim.keymap.set

grug.setup({})

map({ "n", "v" }, "<leader>cg", function()
  grug.open({ transient = true })
end, { desc = "[C]ode [G]rug (Find)" })

local merge_tables = require('utils').merge_tables

local bufnr = vim.api.nvim_get_current_buf()
local opts = { buffer = bufnr, silent = true }

vim.keymap.set(
  "n",
  "ga",
  function()
    vim.cmd.RustLsp('codeAction') -- supports rust-analyzer's grouping
  end,
  opts
)
vim.keymap.set(
  "n",
  "K",  -- Override Neovim's built-in hover keymap with rustaceanvim's hover actions
  function()
    vim.cmd.RustLsp({'hover', 'actions'})
  end,
  opts
)
vim.keymap.set("n", "<leader>rt", function() vim.cmd.RustLsp("testables") end, merge_tables({desc = "Testables"}, opts))
vim.keymap.set("n", "<leader>rT", function() vim.cmd.RustLsp({ "testables", bang = true }) end, merge_tables({desc = "Rerun last testable"}, opts)) -- rerun last
vim.keymap.set("n", "<leader>rd", function() vim.cmd.RustLsp("debuggables") end, merge_tables({desc = "Debuggables"}, opts))
vim.keymap.set("n", "<leader>rD", function() vim.cmd.RustLsp({ "debuggables", bang = true }) end, merge_tables({desc = "Rerun last debuggables"}, opts))
vim.keymap.set("n", "<leader>rc", function() vim.cmd.RustLsp("debug") end, merge_tables({desc = "Debug at cursor (test/main) via dap"}, opts))
vim.keymap.set("n", "<leader>rC", function() vim.cmd.RustLsp({ "debug", bang = true }) end, merge_tables({desc = "Rerun last debug (any cursor position)"}, opts))
vim.keymap.set("n", "<leader>rr", function() vim.cmd.RustLsp("runnables") end, merge_tables({desc = "Runnablos"}, opts))

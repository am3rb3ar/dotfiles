return {
  "linux-cultist/venv-selector.nvim",
  ft = "python",
  keys = {
    { "<leader>cv", "<cmd>VenvSelect<cr>", desc = "Select Python Venv" },
  },
  opts = {
    -- Leave options and search empty unless you need custom search paths;
    -- PEP 723 / uv script environments are detected automatically.
  },
}

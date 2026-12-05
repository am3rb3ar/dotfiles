return {
  'mrcjkb/rustaceanvim',
  -- version = '^9',
  version = "*",
  lazy = false,
  dependencies = {
    "mfussenegger/nvim-dap",
  },
  init = function()
    -- Runs the command in a floating terminal instead of a bottom split.
    local float_buf, float_win
    local function floating_executor(command, args, cwd, opts)
      local shell = require("rustaceanvim.shell")
      local commands = {}
      if cwd then
        table.insert(commands, shell.make_cd_command(cwd))
      end
      table.insert(commands, shell.make_command_from_args(command, args))
      local full_command = shell.chain_commands(commands)

      if float_win and vim.api.nvim_win_is_valid(float_win) then
        vim.api.nvim_win_close(float_win, true)
      end
      if float_buf and vim.api.nvim_buf_is_valid(float_buf) then
        vim.api.nvim_buf_delete(float_buf, { force = true })
      end

      float_buf = vim.api.nvim_create_buf(false, true)
      local width = math.floor(vim.o.columns * 0.8)
      local height = math.floor(vim.o.lines * 0.7)
      float_win = vim.api.nvim_open_win(float_buf, true, {
        relative = "editor",
        width = width,
        height = height,
        row = math.floor((vim.o.lines - height) / 2) - 1,
        col = math.floor((vim.o.columns - width) / 2),
        style = "minimal",
        border = "rounded",
        title = " cargo ",
        title_pos = "center",
      })
      local buf = float_buf
      vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", { buffer = buf, nowait = true })
      vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, nowait = true })
      vim.fn.jobstart(full_command, { term = true, env = opts and opts.env })
    end
    local executor = { execute_command = floating_executor }

    vim.g.rustaceanvim = {
      tools = {
        executor = executor,
        test_executor = executor,
        crate_test_executor = executor,
      },
      dap = {
        -- Run the debuggee in the dap-ui console/REPL instead of nvim-dap's
        -- runInTerminal (codelldb's terminal-agent), which dies with
        -- `Error("EOF while parsing a value")` and takes the session with it.
        configuration = {
          type = "codelldb",
          request = "launch",
          name = "Rust debug",
          terminal = "console",
        },
      },
    }
  end,
  config = function(_, opts)
    if vim.fn.executable("rust-analyzer") == 0 then
      vim.notify(
        "**rust-analyzer** not found in PATH, please install it.\nhttps://rust-analyzer.github.io/",
        vim.log.levels.ERROR
      )
    end
  end
}

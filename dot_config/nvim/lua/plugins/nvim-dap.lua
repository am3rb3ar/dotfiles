-- https://www.johntobin.ie/blog/debugging_in_neovim_with_nvim-dap/
return {
  {
    'mfussenegger/nvim-dap',
    dependencies = {
      {
        "rcarriga/nvim-dap-ui",
        dependencies = {
          "nvim-neotest/nvim-nio",
          {
            "theHamsta/nvim-dap-virtual-text",
            opts = {},
          },
        },
        keys = require('config.keys').dap_ui_keymappings(),
      },
    },
    keys = require('config.keys').dap_keymaps(),
    opts = {},
    config = function(_, opts)
      local dap = require("dap")
      local dapui = require("dapui")
      dapui.setup(opts)

      -- Gutter icons (requires a Nerd Font).
      vim.api.nvim_set_hl(0, "DapBreakpoint", { link = "DiagnosticError", default = true })
      vim.api.nvim_set_hl(0, "DapBreakpointCondition", { link = "DiagnosticWarn", default = true })
      vim.api.nvim_set_hl(0, "DapLogPoint", { link = "DiagnosticInfo", default = true })
      vim.api.nvim_set_hl(0, "DapBreakpointRejected", { link = "DiagnosticHint", default = true })
      vim.api.nvim_set_hl(0, "DapStopped", { link = "DiagnosticOk", default = true })
      vim.api.nvim_set_hl(0, "DapStoppedLine", { link = "Visual", default = true })
      local signs = {
        DapBreakpoint = { text = "\u{f111}", texthl = "DapBreakpoint" },
        DapBreakpointCondition = { text = "\u{f059}", texthl = "DapBreakpointCondition" },
        DapLogPoint = { text = "\u{f075}", texthl = "DapLogPoint" },
        DapBreakpointRejected = { text = "\u{f057}", texthl = "DapBreakpointRejected" },
        DapStopped = { text = "\u{f054}", texthl = "DapStopped", linehl = "DapStoppedLine", numhl = "DapStopped" },
      }
      for name, def in pairs(signs) do
        vim.fn.sign_define(name, def)
      end

      -- Disable focus.nvim while any dap-ui window is visible; restore afterwards.
      local disabled_by_dapui = false
      local function sync_focus()
        local visible = false
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
          if ft:match("^dapui_") or ft == "dap-repl" then
            visible = true
            break
          end
        end
        if visible and not disabled_by_dapui then
          if vim.g.focus_disable ~= true and pcall(vim.cmd, "FocusDisable") then
            disabled_by_dapui = true
          end
        elseif not visible and disabled_by_dapui then
          disabled_by_dapui = false
          pcall(vim.cmd, "FocusEnable")
        end
      end
      local group = vim.api.nvim_create_augroup("dapui_focus_toggle", { clear = true })
      -- Run synchronously as dap-ui buffers are created, so focus.nvim can't
      -- resize the layout (and squash the console) before it is disabled.
      vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = { "dapui_*", "dap-repl" },
        callback = function(ev)
          vim.b[ev.buf].focus_disable = true
          sync_focus()
        end,
      })
      vim.api.nvim_create_autocmd({ "BufWinEnter", "WinClosed" }, {
        group = group,
        callback = function()
          vim.schedule(sync_focus)
        end,
      })
      dap.listeners.after.event_initialized["dapui_config"] = function()
        dapui.open({})
      end
      -- Intentionally no auto-close on terminated/exited: short programs would
      -- wipe their console output immediately. Close manually with <leader>du.
    end,
  },
  -- {
  --   "jay-babu/mason-nvim-dap.nvim",
  --   dependencies = {
  --     "mfussenegger/nvim-dap",
  --     "williamboman/mason.nvim",
  --   },
  --   cmd = { "DapInstall", "DapUninstall" },
  --   ---@type MasonNvimDapSettings
  --   opts = {
  --     handlers = {},
  --     automatic_installation = {
  --       -- These will be configured by separate plugins.
  --       exclude = {
  --         "python",
  --       },
  --     },
  --     ensure_installed = {
  --       -- "bash",
  --       -- "codelldb",
  --       -- "php",
  --       -- "python",
  --     },
  --   },
  -- },
  {
    "mfussenegger/nvim-dap-python",
    lazy = true,
    dependencies = {
      "mfussenegger/nvim-dap",
    },
    config = function()
      require("dap-python").setup("uv")
    end,
    keys = require('config.keys').python_dap_keymappings()
  },
}

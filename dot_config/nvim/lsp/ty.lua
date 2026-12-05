-- Merged on top of nvim-lspconfig's lsp/ty.lua.
-- ty has a uv integration that resolves the environment for PEP 723 scripts
-- (`# /// script` blocks). "scripts" restricts it to standalone scripts;
-- "on" would also use uv for project environments. Requires uv >= 0.12.3.
-- Init options are only read at startup, so use :LspRestart after changing.
---@type vim.lsp.Config
return {
  init_options = {
    experimental = {
      useUv = "scripts",
    },
  },
}

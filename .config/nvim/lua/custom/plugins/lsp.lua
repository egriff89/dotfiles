---@param lsp string
---@param config table
local function check_and_enable_lsp(lsp, config)
  vim.lsp.config(lsp, config)
  local bin = (config.cmd and config.cmd[1]) or lsp
  if vim.fn.executable(bin) == 1 then
    vim.lsp.enable(lsp, true)
  end
end

return {
  { 'folke/lazydev.nvim', ft = 'lua', opts = {} },

  { -- LSP Configuration & Plugins
    'neovim/nvim-lspconfig',
    dependencies = {
      -- Automatically install LSPs and related tools to stdpath for neovim
      'mason-org/mason.nvim',
      'mason-org/mason-lspconfig.nvim',
      'WhoIsSethDaniel/mason-tool-installer.nvim',
      'saghen/blink.cmp',

      -- Useful status updates for LSP.
      { 'j-hui/fidget.nvim', opts = {} },
    },
    config = function()
      vim.api.nvim_create_autocmd('LspAttach', {
        group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
        callback = function(event)
          local map = function(keys, func, desc)
            vim.keymap.set('n', keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
          end

          -- Jump to the definition of the word under your cursor.
          --  This is where a variable was first declared, or where a function is defined, etc.
          --  To jump back, press <C-T>.
          map('gd', require('telescope.builtin').lsp_definitions, '[G]oto [D]efinition')

          -- Find references for the word under your cursor.
          map('gr', require('telescope.builtin').lsp_references, '[G]oto [R]eferences')

          -- Jump to the implementation of the word under your cursor.
          --  Useful when your language has ways of declaring types without an actual implementation.
          map('gI', require('telescope.builtin').lsp_implementations, '[G]oto [I]mplementation')

          -- Jump to the type of the word under your cursor.
          --  Useful when you're not sure what type a variable is and you want to see
          --  the definition of its *type*, not where it was *defined*.
          map('<leader>D', require('telescope.builtin').lsp_type_definitions, 'Type [D]efinition')

          -- Fuzzy find all the symbols in your current document.
          --  Symbols are things like variables, functions, types, etc.
          map('<leader>ds', require('telescope.builtin').lsp_document_symbols, '[D]ocument [S]ymbols')

          -- Fuzzy find all the symbols in your current workspace
          --  Similar to document symbols, except searches over your whole project.
          map('<leader>ws', require('telescope.builtin').lsp_dynamic_workspace_symbols, '[W]orkspace [S]ymbols')

          -- Rename the variable under your cursor
          --  Most Language Servers support renaming across files, etc.
          map('<leader>rn', vim.lsp.buf.rename, '[R]e[n]ame')

          -- Execute a code action, usually your cursor needs to be on top of an error
          -- or a suggestion from your LSP for this to activate.
          map('<leader>ca', vim.lsp.buf.code_action, '[C]ode [A]ction')

          -- Opens a popup that displays documentation about the word under your cursor
          --  See `:help K` for why this keymap
          map('K', vim.lsp.buf.hover, 'Hover Documentation')

          map('gD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

          -- The following two autocommands are used to highlight references of the
          -- word under your cursor when your cursor rests there for a little while.
          --    See `:help CursorHold` for information about when this is executed
          --
          -- When you move your cursor, the highlights will be cleared (the second autocommand).
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if client and client.server_capabilities.documentHighlightProvider then
            vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
              buffer = event.buf,
              callback = vim.lsp.buf.document_highlight,
            })

            vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
              buffer = event.buf,
              callback = vim.lsp.buf.clear_references,
            })
          end

          if client and client.server_capabilities.inlayHintProvider then
            vim.lsp.inlay_hint.enable(true)
          end
        end,
      })

      -- Broadcast blink.cmp capabilities to all LSP servers
      local capabilities = require('blink.cmp').get_lsp_capabilities()
      vim.lsp.config('*', { capabilities = capabilities })

      --  Add any additional override configuration in the following tables.
      local servers = {
        bashls = {},
        fish_lsp = {},
        gopls = {},
        jsonls = {},
        ruff = {},
        tombi = {},
        pyrefly = {},

        ols = {
          init_options = {
            enable_hover = true,
            enable_snippets = true,
            enable_semantic_tokens = true,
            enable_document_symbols = true,
            collections = {
              { name = 'base', path = vim.fn.expand '$ODIN_ROOT/base' },
              { name = 'core', path = vim.fn.expand '$ODIN_ROOT/core' },
              { name = 'shared', path = vim.fn.expand '$ODIN_ROOT/shared' },
              { name = 'vendor', path = vim.fn.expand '$ODIN_ROOT/vendor' },
            },
            binary = {
              path = vim.fn.expand '$HOME/.local/bin/ols',
            },
          },
        },

        lua_ls = {
          settings = {
            Lua = {
              runtime = { version = 'LuaJIT' },
              workspace = { checkThirdParty = false },
              completion = {
                callSnippet = 'Replace',
              },
            },
          },
        },
      }

      for server_name, server_config in pairs(servers) do
        if next(server_config) ~= nil then
          vim.lsp.config(server_name, server_config)
        end
      end

      -- LSP servers built locally or not installed with Mason
      local servers_local = {
        ocamllsp = {},
        blood = {
          cmd = { 'blood', 'lsp' },
          filetypes = { 'blood' },
          root_dir = function(bufnr, on_dir)
            local name = vim.api.nvim_buf_get_name(bufnr)
            local root = vim.fs.root(name, 'workspace.blood') or vim.fs.root(name, 'package.blood') or vim.fs.root(name, '.git')
            if root then
              on_dir(root)
            end
          end,
        },
      }

      -- Verify and enable local servers
      for k, server in pairs(servers_local) do
        check_and_enable_lsp(k, server)
      end

      require('mason').setup()

      -- You can add other tools here that you want Mason to install
      -- for you, so that they are available from within Neovim.
      local ensure_installed = vim.tbl_keys(servers or {})
      vim.list_extend(ensure_installed, {
        'stylua', -- Used to format lua code
        'gofumpt',
        'goimports',
        'isort',
      })
      require('mason-tool-installer').setup { ensure_installed = ensure_installed }

      require('mason-lspconfig').setup {
        automatic_enable = true,
      }
    end,
  },
}

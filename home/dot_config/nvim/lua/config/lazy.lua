local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = {
    -- add LazyVim and import its plugins
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },
    -- Extras live in lazyvim.json (tracked; :LazyExtras edits it), not as imports here:
    -- LazyVim imports them inside lazyvim.plugins in the order they need (alpha before the
    -- default snacks_picker extra, neo-tree before edgy, dap.core before the languages).
    -- Imports listed here come after the default extras and broke alpha-nvim.
    -- Why each is on:
    --   lang.*: python, clangd, tex, markdown, yaml, json, toml, git
    --   ui.edgy: fixed side and bottom panels (terminal, trouble, help) like an IDE
    --   editor.neo-tree: file tree with Files, Buffers and Git tabs, in edgy's left panel
    --   dap.core: debugger; the python and clangd extras add debugpy and codelldb
    --   editor.harpoon2: pin the few files in use and jump to them with <leader>1..9
    --   coding.luasnip: LuaSnip instead of built-in snippets (auto-expanding, regex and
    --     math-only LaTeX snippets); own VS Code-style snippets go in snippets/
    --   ui.alpha: alpha-nvim start screen instead of snacks.dashboard
    --   ui.smear-cursor: cursor trail, Windows only (lua/plugins/smear-cursor.lua; kitty has its own)
    -- Alternatives the owner considered and may switch to later (2026-12-08):
    --   telescope instead of snacks.picker: the editor.telescope extra
    --   auto-session instead of persistence.nvim (no LazyVim extra): add rmagatti/auto-session
    --   in lua/plugins and disable folke/persistence.nvim
    -- import/override with your plugins
    { import = "plugins" },
  },
  defaults = {
    -- By default, only LazyVim plugins will be lazy-loaded. Your custom plugins will load during startup.
    -- If you know what you're doing, you can set this to `true` to have all your custom plugins lazy-loaded by default.
    lazy = false,
    -- It's recommended to leave version=false for now, since a lot the plugin that support versioning,
    -- have outdated releases, which may break your Neovim install.
    version = false, -- always use the latest git commit
    -- version = "*", -- try installing the latest stable version for plugins that support semver
  },
  install = { colorscheme = { "tokyonight", "habamax" } },
  checker = {
    enabled = true, -- check for plugin updates periodically
    notify = false, -- notify on update
  }, -- automatically check for plugin updates
  performance = {
    rtp = {
      -- disable some rtp plugins
      disabled_plugins = {
        "gzip",
        -- "matchit",
        -- "matchparen",
        -- "netrwPlugin",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})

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

-- The refactoring extra (refactoring.nvim 2) needs neovim 0.12: an older neovim would print an error at every
-- start. There, its two plugins are declared disabled instead, so the lock file keeps their pins.
local refactoring = vim.fn.has("nvim-0.12") == 1 and { import = "lazyvim.plugins.extras.editor.refactoring" }
  or { { "ThePrimeagen/refactoring.nvim", enabled = false }, { "lewis6991/async.nvim", enabled = false } }

require("lazy").setup({
  spec = {
    -- add LazyVim and import its plugins (with the extras of lazyvim.json)
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },
    refactoring,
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
  install = { colorscheme = { "tokyonight" } },
  checker = {
    enabled = true, -- look for plugin updates (a git fetch of every plugin)
    notify = false, -- no message: the status line shows the count
    frequency = 86400, -- once a day (the default is every hour)
    concurrency = 4, -- four fetches at a time (the default is all at once)
  },
  performance = {
    rtp = {
      -- disable some rtp plugins
      disabled_plugins = {
        "gzip",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})

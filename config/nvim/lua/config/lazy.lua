-- A NEW machine installs every plugin at the lock's pin. lazy.nvim installs in rounds: the plugins of a spec it cannot
-- read yet (LazyVim's own, before LazyVim is there) come in a second round, after the first round has rewritten the
-- lock from what was installed, so they would get their newest commits and the tracked lock would change. So
-- lazy.nvim and LazyVim are cloned here first, each at its pin in lazy-lock.json: the first round knows every spec.
local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
local function pin(name)
  local ok, lock = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(lockfile), "\n"))
  end)
  return ok and type(lock) == "table" and type(lock[name]) == "table" and lock[name].commit or nil
end

-- at_pin(name, repository, branch without a pin): the plugin's folder, cloned and at its pin if it was missing.
local function at_pin(name, repo, branch)
  local dir = vim.fn.stdpath("data") .. "/lazy/" .. name
  if (vim.uv or vim.loop).fs_stat(dir) then
    return dir
  end
  local commit = pin(name)
  local clone = { "git", "clone", "--filter=blob:none" }
  if not commit then
    vim.list_extend(clone, { "--branch=" .. branch })
  end
  vim.list_extend(clone, { "https://github.com/" .. repo .. ".git", dir })
  local out = vim.fn.system(clone)
  if vim.v.shell_error == 0 and commit then
    out = vim.fn.system({ "git", "-C", dir, "checkout", "--quiet", commit })
  end
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone " .. name .. ":\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
  return dir
end

local lazypath = at_pin("lazy.nvim", "folke/lazy.nvim", "stable")
at_pin("LazyVim", "LazyVim/LazyVim", "main")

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

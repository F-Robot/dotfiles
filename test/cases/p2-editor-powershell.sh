# test/cases/p2-editor-powershell.sh: the editor's fixes and the PowerShell setup. Sourced by test/run.sh (bash),
# which gives it $REPO, $T, expect, pass, fail and has. It reads the repository only.
CASE_EXPECT=12
p2_nvim="$REPO/config/nvim"

# ---- neovim ----
expect "neovim: no surround key starts with s, the key Flash owns (LazyVim's surround keys are gs...)" \
  '[ ! -e "$p2_nvim/lua/plugins/mini-surround.lua" ] && ! grep -rqE "= *\"s[adfFhnr]\"" "$p2_nvim/lua"'
expect "neovim: the plugin update checker runs once a day, four at a time, without a word" \
  'has "frequency = 86400" "$p2_nvim/lua/config/lazy.lua" && has "concurrency = 4" "$p2_nvim/lua/config/lazy.lua" && has "notify = false" "$p2_nvim/lua/config/lazy.lua"'
expect "neovim: the dead files are gone (lualine.lua repeated LazyVim's own clock; .neoconf.json served no plugin)" \
  '[ ! -e "$p2_nvim/lua/plugins/lualine.lua" ] && [ ! -e "$p2_nvim/.neoconf.json" ]'
expect "neovim: no map of a key neovim 0.11 has built in ([<Space> and ]<Space> add blank lines)" \
  '! grep -qiE "\"[][]<space>\"" "$p2_nvim/lua/config/keymaps.lua"'
expect "neovim: the YAML server's tags are spelled right" \
  '! grep -rq "mappping" "$p2_nvim/lua" && has "\"!FindInMap mapping\"" "$p2_nvim/lua/plugins/lsp.lua"'
expect "neovim: init.lua holds no commented clipboard of another system" \
  '! grep -qE "WslClipboard|clip\.exe|powershell\.exe" "$p2_nvim/init.lua"'
expect "neovim: gf and J are neovim's own again (format is <leader>cf, the line's diagnostics <leader>cd)" \
  '! grep -qE "map\([^)]*\"(gf|J)\"" "$p2_nvim/lua/config/keymaps.lua"'
expect "neovim: the autosave is kept as it was (on leaving insert mode and on every change)" \
  'has "\"InsertLeave\", \"TextChanged\"" "$p2_nvim/lua/config/autocmds.lua" && has "silent! update" "$p2_nvim/lua/config/autocmds.lua"'
expect "neovim: the extras markdown, test and debugger are on" \
  '(for p2_x in lang.markdown test.core dap.core; do has "\"lazyvim\.plugins\.extras\.$p2_x\"" "$p2_nvim/lazyvim.json" || exit 1; done)'
expect "neovim: the refactoring extra loads on neovim 0.12 and later (it needs 0.12); an older one keeps its plugins disabled, so no error at each start" \
  '! has "extras\.editor\.refactoring" "$p2_nvim/lazyvim.json" && has "has\(\"nvim-0\.12\"\) == 1 and \{ import = \"lazyvim\.plugins\.extras\.editor\.refactoring\" \}" "$p2_nvim/lua/config/lazy.lua" && has "\"ThePrimeagen/refactoring\.nvim\", enabled = false" "$p2_nvim/lua/config/lazy.lua" && has "\"lewis6991/async\.nvim\", enabled = false" "$p2_nvim/lua/config/lazy.lua"'
expect "neovim: neotest runs vitest through its adapter" \
  'grep -rq "marilari88/neotest-vitest" "$p2_nvim/lua/plugins" && grep -rq "\"neotest-vitest\"" "$p2_nvim/lua/plugins"'
expect "neovim: every plugin the new extras bring is pinned in lazy-lock.json, so a first start changes no tracked file" \
  '(for p2_p in markdown-preview.nvim render-markdown.nvim neotest neotest-vitest neotest-python nvim-nio nvim-dap nvim-dap-ui nvim-dap-virtual-text nvim-dap-python mason-nvim-dap.nvim refactoring.nvim async.nvim; do has "^  \"$p2_p\": \{" "$p2_nvim/lazy-lock.json" || exit 1; done)'

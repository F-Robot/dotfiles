# test/cases/p2-editor-powershell.sh: the editor's fixes and the PowerShell setup. Sourced by test/run.sh (bash),
# which gives it $REPO, $T, expect, pass, fail and has. It reads the repository only.
CASE_EXPECT=14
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
expect "neovim: a new machine's first start installs at the lock's pins: lazy.nvim and LazyVim are cloned at their pins before lazy.nvim's setup, so its first round knows every spec" \
  '(f="$p2_nvim/lua/config/lazy.lua"; s=$(grep -n "require(\"lazy\").setup" "$f" | head -1 | cut -d: -f1); a=$(grep -n "at_pin(\"lazy.nvim\"" "$f" | head -1 | cut -d: -f1); b=$(grep -n "at_pin(\"LazyVim\"" "$f" | head -1 | cut -d: -f1); [ -n "$s" ] && [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$s" ] && [ "$b" -lt "$s" ] && has "lazy-lock\.json" "$f")'
# The same first start, run: a made-up git first on the PATH writes down each call and makes each folder it is asked
# to clone (lazy.nvim's with a do-nothing setup), so no network is used. Where neovim is installed.
p2_fresh="neovim: on a first start, lazy.nvim and LazyVim are each cloned and then checked out at the lock's own commit"
p2_pin() { grep -F "\"$1\": {" "$p2_nvim/lazy-lock.json" | sed -E 's/.*"commit": "([0-9a-f]+)".*/\1/'; }
if command -v nvim >/dev/null 2>&1; then
  p2_nv="$(command -v nvim)"; p2_fx="$T/p2-fresh"; mkdir -p "$p2_fx/bin" "$p2_fx/config"
  ln -s "$p2_nvim" "$p2_fx/config/nvim"
  printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$*" >>"$P2_GIT_LOG"' \
    'if [ "$1" = clone ]; then for last; do :; done; mkdir -p "$last/lua/lazy"; echo "return { setup = function() end }" >"$last/lua/lazy/init.lua"; fi' \
    'exit 0' >"$p2_fx/bin/git"
  chmod +x "$p2_fx/bin/git"
  env -i HOME="$p2_fx" PATH="$p2_fx/bin:$BARE" P2_GIT_LOG="$p2_fx/git.log" XDG_CONFIG_HOME="$p2_fx/config" \
    XDG_DATA_HOME="$p2_fx/data" XDG_STATE_HOME="$p2_fx/state" XDG_CACHE_HOME="$p2_fx/cache" "$p2_nv" --headless +qa </dev/null >"$p2_fx/out" 2>&1
  p2_d="$p2_fx/data/nvim/lazy"
  expect "$p2_fresh" '[ -n "$(p2_pin lazy.nvim)" ] && [ -n "$(p2_pin LazyVim)" ] && ! grep -q -e "--branch" "$p2_fx/git.log" && grep -qxF -e "clone --filter=blob:none https://github.com/folke/lazy.nvim.git $p2_d/lazy.nvim" "$p2_fx/git.log" && grep -qxF -e "-C $p2_d/lazy.nvim checkout --quiet $(p2_pin lazy.nvim)" "$p2_fx/git.log" && grep -qxF -e "clone --filter=blob:none https://github.com/LazyVim/LazyVim.git $p2_d/LazyVim" "$p2_fx/git.log" && grep -qxF -e "-C $p2_d/LazyVim checkout --quiet $(p2_pin LazyVim)" "$p2_fx/git.log"'
else
  expect "$p2_fresh (SKIPPED: neovim is not installed here)" true
fi
expect "neovim: every plugin the new extras bring is pinned in lazy-lock.json, so a first start changes no tracked file" \
  '(for p2_p in markdown-preview.nvim render-markdown.nvim neotest neotest-vitest neotest-python nvim-nio nvim-dap nvim-dap-ui nvim-dap-virtual-text nvim-dap-python mason-nvim-dap.nvim refactoring.nvim async.nvim; do has "^  \"$p2_p\": \{" "$p2_nvim/lazy-lock.json" || exit 1; done)'

# ---- PowerShell (shell/powershell, install/link.ps1, test/powershell). These read files only; the Pester tests run
# PowerShell itself where it is installed. ----
p2_ps="$REPO/shell/powershell"
p2_exc="$p2_ps/parity-exceptions.tsv"
p2_profile_order() {   # env and path for every shell; then aliases, functions, keys, tools for a person; local.ps1 last
  local f="$p2_ps/profile.ps1" last=0 n w
  [ -f "$f" ] || return 1
  for w in "'env.ps1'" "'path.ps1'" 'if ($DOTFILES_IS_PERSON)' "'aliases.ps1'" "'functions.ps1'" "'keys.ps1'" "'tools.ps1'" "'local.ps1'"; do
    n="$(grep -n -F -- "$w" "$f" | head -1 | cut -d: -f1)"
    if [ -z "$n" ] || [ "$n" -le "$last" ]; then return 1; fi
    last="$n"
  done
}
p2_posix_names() {     # every alias and function a POSIX shell defines (a name that starts with _ is a file's own helper)
  cat "$REPO"/shell/shared/*.sh "$REPO"/shell/zsh/*.zsh "$REPO"/shell/bash/*.sh 2>/dev/null |
    sed -n -E -e 's/^[[:space:]]*alias[[:space:]]+([^=[:space:]]+)=.*/\1/p' \
      -e 's/^[[:space:]]*([A-Za-z0-9][A-Za-z0-9_.:-]*)[[:space:]]*\(\)[[:space:]]*\{.*/\1/p' | LC_ALL=C sort -u
}
p2_ps_names() {        # every name PowerShell defines (the alias table, the functions) or excepts with a reason
  { sed -n -E "s/.*Name = '([^']+)'.*/\1/p" "$p2_ps/aliases.ps1"
    sed -n -E 's/^[[:space:]]*function[[:space:]]+(global:)?([^[:space:]{(]+).*/\2/p' "$p2_ps/functions.ps1"
    grep -v '^#' "$p2_exc" | cut -f1; } 2>/dev/null | LC_ALL=C sort -u
}
p2_missing="$(LC_ALL=C comm -23 <(p2_posix_names) <(p2_ps_names) | tr '\n' ' ')"
p2_exports_of() { sed -n -E 's/^[[:space:]]*export[[:space:]]+([A-Za-z_][A-Za-z0-9_]*).*/\1/p' "$@" 2>/dev/null | LC_ALL=C sort -u; }
p2_sets_of() { { sed -n -E 's/.*\$env:([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=.*/\1/p' "$@"; grep -v '^#' "$p2_exc" | cut -f1; } 2>/dev/null | LC_ALL=C sort -u; }
if [ -f "$REPO/shell/shared/env-person.sh" ]; then   # every shell's exports in env.ps1; a person's in env-person.ps1
  p2_exports_missing="$(LC_ALL=C comm -23 <(p2_exports_of "$REPO/shell/shared/env.sh") <(p2_sets_of "$p2_ps/env.ps1") | tr '\n' ' ')$(LC_ALL=C comm -23 <(p2_exports_of "$REPO/shell/shared/env-person.sh") <(p2_sets_of "$p2_ps/env-person.ps1") | tr '\n' ' ')"
else                                                 # before the POSIX split is merged: env.sh's in either file
  p2_exports_missing="$(LC_ALL=C comm -23 <(p2_exports_of "$REPO/shell/shared/env.sh") <(p2_sets_of "$p2_ps/env.ps1" "$p2_ps/env-person.ps1") | tr '\n' ' ')"
fi
p2_marks_ps="$(grep -F "'CLAUDECODE'" "$p2_ps/profile.ps1" 2>/dev/null | grep -oE "'[A-Z_]+'" | tr -d "'" | LC_ALL=C sort -u | tr '\n' ' ')"
p2_marks_file="$REPO/shell/shared/agent.sh"; [ -f "$p2_marks_file" ] || p2_marks_file="$REPO/shell/shared/person.sh"
if [ -f "$p2_marks_file" ]; then
  p2_marks_posix="$(grep -F 'CLAUDECODE' "$p2_marks_file" | grep -oE '\$\{[A-Z_]+:-\}' | sed -E 's/\$\{([A-Z_]+):-\}/\1/' | LC_ALL=C sort -u | tr '\n' ' ')"
else
  p2_marks_posix="$p2_marks_ps"   # before the POSIX guard is merged: PowerShell's own list must name at least the one below
fi
p2_mark="# made by the dotfiles' install/link: edit the repository, not this file"
CASE_EXPECT=$((CASE_EXPECT + 16))

expect "PowerShell: the root file reads env and path for every shell, then aliases, functions, keys and tools for a person only, and local.ps1 last" \
  'p2_profile_order'
expect "PowerShell: its person guard names the same agents' marks as the POSIX shells, and DOTFILES_PERSON decides first and is then removed" \
  '[ -n "$p2_marks_ps" ] && [ "$p2_marks_ps" = "$p2_marks_posix" ] && case " $p2_marks_ps" in *" CLAUDECODE "*) true ;; *) false ;; esac && has "switch \(\\\$env:DOTFILES_PERSON\)" "$p2_ps/profile.ps1" && has "Remove-Item -Path Env:DOTFILES_PERSON" "$p2_ps/profile.ps1"'
expect "PowerShell: every alias and function name of the POSIX shells is in PowerShell, or in the exceptions list${p2_missing:+ (missing: $p2_missing)}" \
  '[ -z "$p2_missing" ] && [ -n "$(p2_posix_names)" ] && [ -f "$p2_ps/aliases.ps1" ] && [ -f "$p2_ps/functions.ps1" ]'
expect "PowerShell: every export of env.sh is set by env.ps1, and every one of env-person.sh by env-person.ps1, or in the exceptions list${p2_exports_missing:+ (missing: $p2_exports_missing)}" \
  '[ -z "$(echo $p2_exports_missing)" ] && [ -f "$p2_ps/env.ps1" ] && [ -f "$p2_ps/env-person.ps1" ]'
expect "PowerShell: each line of the exceptions list is a name, a tab and its reason" \
  '[ -s "$p2_exc" ] && ! grep -v "^#" "$p2_exc" | grep -qvE "^[^[:space:]]+	[^[:space:]].{9,}$"'
expect "PowerShell: every PowerShell file is plain ASCII (Windows PowerShell 5.1 reads a file without a byte order mark as ANSI)" \
  '[ -f "$p2_ps/profile.ps1" ] && [ -f "$REPO/install/link.ps1" ] && ! LC_ALL=C grep -l "[^[:print:][:space:]]" "$p2_ps"/*.ps1 "$REPO/install/link.ps1" "$REPO"/test/powershell/*.ps1 >/dev/null 2>&1'
expect "PowerShell: local.ps1 is ignored by git, and local.example.ps1 says what it may hold" \
  'git -C "$REPO" check-ignore -q local.ps1 && has "local\.ps1" "$p2_ps/local.example.ps1"'
expect "PowerShell: install/link.ps1 writes its stubs with install/link's own mark line, and never links Windows Terminal's settings.json (it rewrites that file itself)" \
  'has "^\\\$MARK = \"$p2_mark\"" "$REPO/install/link.ps1" && has "TerminalSettings" "$REPO/install/link.ps1" && ! grep -qE "To = .[^#]*settings\.json" "$REPO/install/link.ps1"'
p2_line_of() { grep -n -F -- "$1" "$2" 2>/dev/null | head -1 | cut -d: -f1; }
p2_atuin="$(p2_line_of "'init', 'powershell', '--disable-up-arrow'" "$p2_ps/tools.ps1")"
p2_psfzf="$(p2_line_of "Import-Module -Name PSFzf" "$p2_ps/tools.ps1")"
expect "PowerShell: ctrl-r has ONE owner: atuin's start code loads first, and PSFzf takes ctrl-r only when it did not" \
  '[ -n "$p2_atuin" ] && [ -n "$p2_psfzf" ] && [ "$p2_atuin" -lt "$p2_psfzf" ] && has "if \(\\\$dotfilesAtuin\) \{ Set-PsFzfOption -PSReadlineChordProvider .Ctrl\+t. \}" "$p2_ps/tools.ps1"'
expect "PowerShell: a .nvmrc chooses the node at every start, and again on each change of folder in a person's shell only (the Pester tests run it)" \
  'has "^function global:Update-DotfilesNode" "$p2_ps/path.ps1" && has "^[[:space:]]*Update-DotfilesNode$" "$p2_ps/path.ps1" && has "LocationChangedAction" "$p2_ps/path.ps1" && awk "/^[[:space:]]*if \\(\\\$DOTFILES_IS_PERSON\\) \\{/{p=1} p&&/LocationChangedAction/{f=1} END{exit !f}" "$p2_ps/path.ps1" && [ -f "$REPO/test/powershell/node.Tests.ps1" ]'
expect "PowerShell: a program's session loses a person's exports (env-person.ps1's names, read for a person only); RIPGREP_CONFIG_PATH is set nowhere but in a person's rg, for that one call" \
  'has "env-person\.ps1" "$p2_ps/profile.ps1" && has "Remove-Item -LiteralPath \"Env:" "$p2_ps/profile.ps1" && ! grep -q "^[[:space:]]*\\\$env:RIPGREP_CONFIG_PATH[[:space:]]*=" "$p2_ps/env.ps1" "$p2_ps/env-person.ps1" 2>/dev/null && has "^[[:space:]]*function global:rg" "$p2_ps/functions.ps1" && ! has "MANPAGER|FZF_DEFAULT_OPTS|^\\\$env:LESS " "$p2_ps/env.ps1"'
expect "PowerShell: in vi insert mode Tab opens the completion menu (MenuComplete; Shift+Tab goes back inside it) and Shift+Tab completes backwards" \
  'has "^[[:space:]]*Set-PSReadLineKeyHandler -ViMode Insert -Chord .Tab. -Function MenuComplete" "$p2_ps/keys.ps1" && has "^[[:space:]]*Set-PSReadLineKeyHandler -ViMode Insert -Chord .Shift\+Tab. -Function ViTabCompletePrevious" "$p2_ps/keys.ps1"'
# install/link.ps1 itself, where pwsh is installed: a made-up home with a profile of his in the way.
p2_link="PowerShell: install/link.ps1 -Check changes nothing, and a run and its -Undo leave the home as it was"
if command -v pwsh >/dev/null 2>&1; then
  p2_lh="$T/p2-link-home"; mkdir -p "$p2_lh/Documents/PowerShell"; echo 'Write-Output "his"' >"$p2_lh/Documents/PowerShell/Microsoft.PowerShell_profile.ps1"
  p2_link_run() { pwsh -NoProfile -NonInteractive -File "$REPO/install/link.ps1" -HomeDir "$p2_lh" -Platform Windows "$@" >>"$T/p2-link.out" 2>&1; }
  snapshot "$p2_lh" >"$T/p2-link.before"
  p2_link_run -Check; p2_c=$?; snapshot "$p2_lh" >"$T/p2-link.checked"
  p2_link_run; p2_r=$?; snapshot "$p2_lh" >"$T/p2-link.linked"
  p2_link_run -Undo; p2_u=$?; snapshot "$p2_lh" >"$T/p2-link.after"
  expect "$p2_link" '[ "$p2_c$p2_r$p2_u" = 000 ] && cmp -s "$T/p2-link.before" "$T/p2-link.checked" && ! cmp -s "$T/p2-link.before" "$T/p2-link.linked" && cmp -s "$T/p2-link.before" "$T/p2-link.after"'
else
  expect "$p2_link (SKIPPED: pwsh is not installed here)" true
fi
expect "PowerShell: a cached start code is used only while its first line holds the program's key (its resolved path, size and date), so a tool that moves is never served from a stale cache" \
  'has "dotfiles-cache-key: \{0\} \{1\} \{2\}" "$p2_ps/path.ps1" && has "Get-Content -LiteralPath \\\$file -TotalCount 1\) -ne \\\$key" "$p2_ps/path.ps1" && [ -f "$REPO/test/powershell/cache.Tests.ps1" ]'
expect "PowerShell: after local.ps1, a session that is not a person's takes away the aliases and functions it made or changed, and keeps its exports (the POSIX shells drop every alias after local.sh)" \
  'awk "/local\\.ps1/{l=1} l && /DOTFILES_IS_PERSON/{p=1} p && /Get-ChildItem -Path .*\\| Where-Object .*\\| Remove-Item -Force/{f=1} END{exit !f}" "$p2_ps/profile.ps1" && ! grep -qE "Remove-Item -LiteralPath \"(Alias|Function):\\$" "$p2_ps/profile.ps1"'
p2_pester="PowerShell: the Pester tests of test/powershell pass"
if ! command -v pwsh >/dev/null 2>&1; then
  p2_pester="$p2_pester (SKIPPED: pwsh is not installed here)"; p2_pester_run=skip
elif ! pwsh -NoProfile -NonInteractive -Command 'if (Get-Module -ListAvailable Pester | Where-Object { $_.Version -ge [version]"5.7.1" }) { exit 0 } else { exit 1 }' >/dev/null 2>&1; then
  p2_pester="$p2_pester (SKIPPED: no Pester 5.7.1 or later here)"; p2_pester_run=skip
else
  p2_pester_run=run
fi
expect "$p2_pester" \
  '[ "$p2_pester_run" = skip ] || pwsh -NoProfile -NonInteractive -File "$REPO/test/powershell/run.ps1" </dev/null >"$T/pester.out" 2>&1'

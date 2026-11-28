# shell/powershell/env.ps1: the same exports as shell/shared/env.sh, by name (test/cases/p2-editor-powershell.sh
# holds every name of env.sh here or in parity-exceptions.tsv). Plain settings only, the same on every machine. What
# belongs to one machine or one person (a token, a name, an address) lives in local.ps1, untracked.
$dotfilesEsc = [char]27

# Basics. The XDG folders are set on Windows too: neovim, git, lazygit and starship then read ~/.config there as
# they do on macOS and Linux (install/link.ps1 links the repository's configuration into it).
$env:EDITOR = 'nvim'
$env:PAGER = 'less'
$env:LANG = 'en_US.UTF-8'
if (-not $env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME = Join-Path $HOME '.config' }
if (-not $env:XDG_DATA_HOME) { $env:XDG_DATA_HOME = [System.IO.Path]::Combine($HOME, '.local', 'share') }
if (-not $env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME = Join-Path $HOME '.cache' }
if (-not $env:XDG_STATE_HOME) { $env:XDG_STATE_HOME = [System.IO.Path]::Combine($HOME, '.local', 'state') }

# starship reads ~/.config/starship.toml; where Windows allowed no link to it, it reads the repository's own file.
if (-not (Test-Path -LiteralPath (Join-Path $env:XDG_CONFIG_HOME 'starship.toml'))) {
  $env:STARSHIP_CONFIG = [System.IO.Path]::Combine($env:DOTFILES, 'config', 'starship.toml')
}

# node's version manager (its folder; nvm itself is a POSIX shell function: path.ps1 puts its default node on the PATH)
$env:NVM_DIR = Join-Path $HOME '.nvm'

# man
$env:MANWIDTH = '100'
$env:MANPAGER = 'nvim +Man!'

# npm's defaults for `npm init` (the author's name, email and address are personal: local.ps1)
$env:NPM_CONFIG_INIT_LICENSE = 'GPL-3.0'
$env:NPM_CONFIG_INIT_VERSION = '0.0.0'
$env:NPM_CONFIG_SIGN_GIT_TAG = 'true'

# The compiler's colours
$env:GCC_COLORS = 'error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# GnuPG: the terminal it asks on (macOS and Linux, when this shell has one); its own folder only where it exists
if (-not $DOTFILES_WINDOWS -and -not [Console]::IsInputRedirected -and (Get-Command -Name tty -CommandType Application -ErrorAction Ignore)) {
  $dotfilesTty = & tty 2>$null
  if ($LASTEXITCODE -eq 0 -and $dotfilesTty) { $env:GPG_TTY = $dotfilesTty }
  Remove-Variable -Name dotfilesTty
}
if (Test-Path -LiteralPath (Join-Path $env:XDG_CONFIG_HOME 'gnupg') -PathType Container) {
  $env:GNUPGHOME = Join-Path $env:XDG_CONFIG_HOME 'gnupg'
}

# fzf
$env:FZF_DEFAULT_COMMAND = 'fd --no-ignore'
$env:FZF_DEFAULT_COLORS = '--color=dark,fg:-1,bg:-1,hl:4,fg+:7,bg+:8,gutter:-1,hl+:4,info:8,border:8,prompt:4,pointer:3,marker:3,spinner:8,header:6'
$env:FZF_DEFAULT_OPTS = @(
  $env:FZF_DEFAULT_COLORS
  '--no-multi'
  '--no-mouse'
  "--height='40%'"
  "--margin='1,3'"
  "--layout='reverse'"
  "--info='inline'"
  '--no-separator'
  '--no-bold'
  "--bind='ctrl-f:half-page-down'"
  "--bind='ctrl-b:half-page-up'"
) -join ' '
$env:FZF_CTRL_T_COMMAND = 'fd --hidden --color always --type f'
$env:FZF_CTRL_T_OPTS = '--layout reverse --ansi'
$env:FZF_CTRL_R_OPTS = '--layout reverse --ansi'

# OpenCode
$env:OPENCODE_DISABLE_TERMINAL_TITLE = 'true'

# less
$env:LESS = @(
  '--ignore-case'
  '--tilde'
  '--chop-long-lines'
  '--status-column'
  '--LONG-PROMPT'
  '--jump-target=10'
  '--RAW-CONTROL-CHARS'
  '--clear-screen'
  '--tabs=4'
  '--shift=5'
) -join ' '
$env:LESSHISTFILE = '-'                                                    # no history file
$env:LESSKEYRC = [System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'less', 'lesskey')   # the key file, as written
$env:LESSKEYIN = $env:LESSKEYRC                                            # less (582 and later) reads it itself
$env:LESSKEY = "$($env:LESSKEYRC).lwc"                                     # compiled, for an older less
$env:LESS_TERMCAP_md = "$dotfilesEsc[01;34m"                               # bold on
$env:LESS_TERMCAP_me = "$dotfilesEsc[0m"                                   # every attribute off
$env:LESS_TERMCAP_mh = "$dotfilesEsc[2m"                                   # dim on
$env:LESS_TERMCAP_mr = "$dotfilesEsc[7m"                                   # reverse on
$env:LESS_TERMCAP_se = "$dotfilesEsc[27;0m"                                # standout off
$env:LESS_TERMCAP_so = "$dotfilesEsc[1;33m"                                # standout on
$env:LESS_TERMCAP_ue = "$dotfilesEsc[24;0m"                                # underline off
$env:LESS_TERMCAP_us = "$dotfilesEsc[4;1;38;5;250m"                        # underline on

# ripgrep reads its own file only through this variable (and complains at every run when the file is missing)
if (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'ripgrep', 'config'))) {
  $env:RIPGREP_CONFIG_PATH = [System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'ripgrep', 'config')
}

# Kits that are not on every machine: each only where its folder exists.
if (Test-Path -LiteralPath ([System.IO.Path]::Combine($HOME, 'Library', 'Android', 'sdk'))) {
  $env:ANDROID_HOME = [System.IO.Path]::Combine($HOME, 'Library', 'Android', 'sdk')
} elseif ($env:LOCALAPPDATA -and (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:LOCALAPPDATA, 'Android', 'Sdk')))) {
  $env:ANDROID_HOME = [System.IO.Path]::Combine($env:LOCALAPPDATA, 'Android', 'Sdk')
}
if (Test-Path -LiteralPath '/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home') {
  $env:JAVA_HOME = '/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home'
}
if (Test-Path -LiteralPath (Join-Path $env:XDG_DATA_HOME 'pnpm')) {
  $env:PNPM_HOME = Join-Path $env:XDG_DATA_HOME 'pnpm'
}
if (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'lua', 'luarocks-5.1.lua'))) {
  $dotfilesLua = [System.IO.Path]::Combine($HOME, '.local', 'lib', 'lua')
  $env:LUAROCKS_CONFIG = [System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'lua', 'luarocks-5.1.lua')
  $env:LUA_PATH = "$($env:LUA_PATH);$dotfilesLua/share/lua/5.1/?.lua;$dotfilesLua/share/lua/5.1/?/init.lua"
  $env:LUA_CPATH = "$dotfilesLua/lib/lua/5.1/?.so"
  Remove-Variable -Name dotfilesLua
}
Remove-Variable -Name dotfilesEsc

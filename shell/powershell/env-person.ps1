# shell/powershell/env-person.ps1: read for a PERSON only (profile.ps1), as shell/shared/env-person.sh is by the POSIX
# shells: what changes how a tool behaves (man through the editor, npm's defaults, the compiler's colours, fzf's lists
# and looks, less's options and keys, starship's file). A program's session (an agent's) keeps every tool's default:
# profile.ps1 removes every name this file sets when the session is not a person's, as an agent's program may carry
# them from a person's terminal. ripgrep's file is given by a person's rg (functions.ps1), never exported.
$dotfilesEsc = [char]27

# starship reads ~/.config/starship.toml; where Windows allowed no link to it, it reads the repository's own file.
if (-not (Test-Path -LiteralPath (Join-Path $env:XDG_CONFIG_HOME 'starship.toml'))) {
  $env:STARSHIP_CONFIG = [System.IO.Path]::Combine($env:DOTFILES, 'config', 'starship.toml')
}

# man
$env:MANWIDTH = '100'
$env:MANPAGER = 'nvim +Man!'

# npm's defaults for `npm init` (the author's name, email and address are personal: local.ps1)
$env:NPM_CONFIG_INIT_LICENSE = 'GPL-3.0'
$env:NPM_CONFIG_INIT_VERSION = '0.0.0'
$env:NPM_CONFIG_SIGN_GIT_TAG = 'true'

# The compiler's colours
$env:GCC_COLORS = 'error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# fzf: its lists hold hidden files too, leave .git out and keep git's own ignore files (so no node_modules)
$env:FZF_DEFAULT_COMMAND = 'fd --type f --hidden --exclude .git'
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
$env:FZF_CTRL_T_COMMAND = 'fd --type f --hidden --exclude .git --color always'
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
Remove-Variable -Name dotfilesEsc

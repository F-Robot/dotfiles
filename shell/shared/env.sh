# shell/shared/env.sh: read by BOTH shells (bash 3.2 and later, zsh). Plain exports only, the same on every
# machine. What belongs to one machine or one person (a token, a name, an address) lives in local.sh, untracked.

# Basics
export EDITOR='nvim'
export PAGER='less'
export LANG='en_US.UTF-8'
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# node's version manager
export NVM_DIR="$HOME/.nvm"

# man
export MANWIDTH='100'
export MANPAGER='nvim +Man!'

# npm's defaults for `npm init` (the author's name, email and address are personal: local.sh)
export NPM_CONFIG_INIT_LICENSE='GPL-3.0'
export NPM_CONFIG_INIT_VERSION='0.0.0'
export NPM_CONFIG_SIGN_GIT_TAG='true'

# The compiler's colours
export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# GnuPG: the terminal it asks on; its own folder only where that folder exists
if [ -n "${ZSH_VERSION:-}" ] && [ -n "${TTY:-}" ]; then
  export GPG_TTY="$TTY"                # zsh knows its terminal: no program to start
elif [ -t 0 ]; then
  GPG_TTY="$(tty)"
  export GPG_TTY
fi
if [ -d "$XDG_CONFIG_HOME/gnupg" ]; then
  export GNUPGHOME="$XDG_CONFIG_HOME/gnupg"
fi

# fzf: its lists hold hidden files too, leave .git out and keep git's own ignore files (so no node_modules)
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_DEFAULT_COLORS='--color=dark,fg:-1,bg:-1,hl:4,fg+:7,bg+:8,gutter:-1,hl+:4,info:8,border:8,prompt:4,pointer:3,marker:3,spinner:8,header:6'
export FZF_DEFAULT_OPTS="\
    $FZF_DEFAULT_COLORS \
    --no-multi \
    --no-mouse \
    --height='40%' \
    --margin='1,3' \
    --layout='reverse' \
    --info='inline' \
    --no-separator \
    --no-bold \
    --bind='ctrl-f:half-page-down' \
    --bind='ctrl-b:half-page-up'"
export FZF_CTRL_T_COMMAND='fd --type f --hidden --exclude .git --color always'
export FZF_CTRL_T_OPTS='--layout reverse --ansi'
export FZF_CTRL_R_OPTS='--layout reverse --ansi'

# ripgrep reads its own file only through this variable (and complains at every run when the file is missing)
if [ -f "$XDG_CONFIG_HOME/ripgrep/config" ]; then
  export RIPGREP_CONFIG_PATH="$XDG_CONFIG_HOME/ripgrep/config"
fi

# OpenCode
export OPENCODE_DISABLE_TERMINAL_TITLE='true'

# less
export LESS="\
    --ignore-case \
    --tilde \
    --chop-long-lines \
    --status-column \
    --LONG-PROMPT \
    --jump-target=10 \
    --RAW-CONTROL-CHARS \
    --clear-screen \
    --tabs=4 \
    --shift=5"
export LESSHISTFILE='-'                              # no history file
export LESSKEYRC="$XDG_CONFIG_HOME/less/lesskey"     # the key file, as written
export LESSKEYIN="$LESSKEYRC"                        # less (582 and later) reads the written file itself
export LESSKEY="$LESSKEYRC.lwc"                      # the key file, compiled (an older less; made by `lesskey`, not in the repository)
export LESS_TERMCAP_md=$'\e[01;34m'                  # bold on
export LESS_TERMCAP_me=$'\e[0m'                      # every attribute off
export LESS_TERMCAP_mh=$'\e[2m'                      # dim on
export LESS_TERMCAP_mr=$'\e[7m'                      # reverse on
export LESS_TERMCAP_se=$'\e[27;0m'                   # standout off
export LESS_TERMCAP_so=$'\e[1;33m'                   # standout on
export LESS_TERMCAP_ue=$'\e[24;0m'                   # underline off
export LESS_TERMCAP_us=$'\e[4;1;38;5;250m'           # underline on

# Kits that are not on every machine: each only where its folder exists.
if [ -d "$HOME/Library/Android/sdk" ]; then
  export ANDROID_HOME="$HOME/Library/Android/sdk"
fi
if [ -d /Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home ]; then
  export JAVA_HOME=/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home
fi
if [ -d "$XDG_DATA_HOME/pnpm" ]; then
  export PNPM_HOME="$XDG_DATA_HOME/pnpm"
fi
if [ -f "$XDG_CONFIG_HOME/lua/luarocks-5.1.lua" ]; then
  export LUAROCKS_CONFIG="$XDG_CONFIG_HOME/lua/luarocks-5.1.lua"
  export LUA_PATH="${LUA_PATH:-};$HOME/.local/lib/lua/share/lua/5.1/?.lua;$HOME/.local/lib/lua/share/lua/5.1/?/init.lua"
  export LUA_CPATH="$HOME/.local/lib/lua/lib/lua/5.1/?.so"
fi

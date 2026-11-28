# shell/shared/env-person.sh: read by both shells for a PERSON only (shell/shared/person.sh). Exports that change
# how a tool behaves: fzf's lists and looks, less's options and keys, man through the editor, npm's defaults, the
# compiler's colours. An agent's shell keeps every tool's default behaviour: shell/shared/agent.sh takes away
# these same names (keep its list equal to this file's exports).

# man, through the editor
export MANWIDTH='100'
export MANPAGER='nvim +Man!'

# npm's defaults for `npm init` (the author's name, email and address are personal: local.sh)
export NPM_CONFIG_INIT_LICENSE='GPL-3.0'
export NPM_CONFIG_INIT_VERSION='0.0.0'
export NPM_CONFIG_SIGN_GIT_TAG='true'

# The compiler's colours
export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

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

# ripgrep's own file is given to a person's rg by a function (shell/shared/functions.sh), not by an export: an
# agent's program would inherit the export and run its own searches with it.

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

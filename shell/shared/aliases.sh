# shell/shared/aliases.sh: read by BOTH shells, for a person. One copy of every alias both shells use. A system
# command is replaced only where its replacement is installed, so a machine without the tool keeps the plain
# command. rm (to the bin) is a function: shell/shared/functions.sh. git's: shell/shared/git.sh.

# Core
alias mv='mv -iv'                  # ask before writing over, say what moved
alias ln='ln -iv'
alias cp='cp -iv'                  # ask before writing over, say what was copied
alias mkdir='mkdir -p'
alias grep="grep --color='auto'"
alias du='du -d 1 --si'            # the sizes one level down
alias df='df -a --si'

# Short names
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias week='date +%V'              # the ISO week
alias stamp='date +%Y%m%d-%H%M%S'  # a time stamp for a file name
alias myip='curl -fsS https://ifconfig.me; echo'   # this network's public address (asks a public service)
alias v='$EDITOR'                  # read when used, so it never holds an empty editor
if has_cmd pnpm; then
  alias pn='pnpm'
  alias px='pnpx'
fi

# monioff: every screen to sleep now; the machine keeps running, and a key or the mouse wakes them. Made where its
# way is installed: macOS's pmset, else X11's xset (a Linux desktop on Xorg).
if has_cmd pmset; then
  alias monioff='pmset displaysleepnow'
elif has_cmd xset; then
  alias monioff='xset dpms force off'
fi

# lsd for ls
if has_cmd lsd; then
  alias ls='lsd'
  alias lt='ls --tree'
fi
alias ll='ls -l'
alias la='ls -a'
alias lla='ls -la'

# pm2, where it is installed
if has_cmd pm2; then
  alias pg="pm2 log"
  alias pl="pm2 list"
  alias pd="pm2 delete"
  alias pr="pm2 restart"
fi

# npm
alias ns="npm start"
alias ni="npm install"
alias nd="npm run dev"
alias nt="npm run test"
alias nb="npm run build"
alias ne="npm run deploy"

# bat for cat (Debian installs it under the name batcat; fd under the name fdfind)
if has_cmd bat; then
  alias cat='bat --paging=never --style=plain'      # bat's README: no pager when it stands in for cat
elif has_cmd batcat; then
  alias bat='batcat'
  alias cat='batcat --paging=never --style=plain'
fi
if ! has_cmd fd && has_cmd fdfind; then
  alias fd='fdfind'
fi

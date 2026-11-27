# shell/shared/aliases.sh: read by BOTH shells. One copy of every alias both shells use. A system command is
# replaced only where its replacement is installed, so a machine without the tool keeps the plain command.

# Core
if has_cmd trash; then
  alias rm='trash'                 # to the bin, not gone for good
fi
alias mv='mv -iv'                  # ask before writing over, say what moved
alias ln='ln -iv'
alias mkdir='mkdir -p'
alias grep="grep --color='auto'"
alias du='du -d 1 --si'            # the sizes one level down
alias df='df -a --si'

# Short names
alias v='$EDITOR'                  # read when used, so it never holds an empty editor
if has_cmd pnpm; then
  alias pn='pnpm'
  alias px='pnpx'
fi

# git
alias g='git'
alias ga="git add"
alias gd="git diff"
alias gt="git stash"
alias gb="git branch"
alias gs="git status"
alias gr="git restore"
alias ge="git checkout"
alias gp="git stash pop"
alias gc="git commit -m "
alias gps="git push origin"
alias gpl="git pull origin"
alias gl="git log --oneline"
alias gds="git diff --staged"
alias grs="git restore --staged"
alias grm="git rm -fr --cached ."
alias gca="git commit --amend -m"
alias gac="git add . && git commit -m"

# lsd for ls
if has_cmd lsd; then
  alias ls='lsd'
  alias lt='ls --tree'
fi
alias ll='ls -l'
alias la='ls -a'
alias lla='ls -la'

# pm2
alias pg="pm2 log"
alias pl="pm2 list"
alias pd="pm2 delete"
alias pr="pm2 restart"

# npm
alias ns="npm start"
alias ni="npm install"
alias nd="npm run dev"
alias nt="npm run test"
alias nb="npm run build"
alias ne="npm run deploy"

# bat for cat (Debian installs it under the name batcat; fd under the name fdfind)
if has_cmd bat; then
  alias cat='bat'
elif has_cmd batcat; then
  alias bat='batcat'
  alias cat='batcat'
fi
if ! has_cmd fd && has_cmd fdfind; then
  alias fd='fdfind'
fi

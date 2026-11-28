# shell/shared/git.sh: read by BOTH shells (bash 3.2 and later, zsh), in a person's shell only, after aliases.sh.
# git's short names and two pickers. No name hides a program (test/cases/p4-git-tools.sh checks each one against
# the PATH), and none throws work away in one word: discarding a change or untracking a file is typed out in full.

alias g='git'
alias ga='git add'
alias gd='git diff'
alias gds='git diff --staged'
alias gst='git status'
alias gb='git branch'
alias gsw='git switch'
alias gswc='git switch -c'
alias grs='git restore --staged'            # takes a file out of the next commit; the work on disk stays
alias gc='git commit -m '
alias gca='git commit --amend -m'
alias gac='git add . && git commit -m'
alias gt='git stash'
alias gp='git stash pop'
alias gps='git push origin'
alias gpl='git pull origin'
alias gf='git fetch'
alias gfa='git fetch --all'                 # every remote (a plain fetch takes the upstream only)
alias gl='git log --oneline'
alias glg='git log --graph --oneline --decorate'
alias gundo='git reset --soft HEAD~1'       # the last commit undone; its changes stay staged

# fbr: pick a branch (local or remote, the newest first) with fzf and switch to it
fbr() {
  if ! command -v fzf >/dev/null 2>&1; then
    echo "fbr: fzf is not installed" >&2
    return 127
  fi
  local pick
  pick="$(git for-each-ref --sort=-committerdate --format='%(refname)' refs/heads refs/remotes |
    grep -v '/HEAD$' | sed -e 's#^refs/heads/##' -e 's#^refs/remotes/#remote #' |
    fzf --no-multi --prompt='switch to> ')" || return
  case "$pick" in
    'remote '*) git switch --track "${pick#remote }" ;;
    *) git switch "$pick" ;;
  esac
}

# flog: browse the log with fzf, each commit's diff beside it; enter shows the whole commit through git's pager
flog() {
  if ! command -v fzf >/dev/null 2>&1; then
    echo "flog: fzf is not installed" >&2
    return 127
  fi
  git log --color=always --format='%C(auto)%h%d %s %C(dim)%ar%C(reset)' "$@" |
    fzf --ansi --no-sort --no-multi --prompt='commit> ' \
      --preview 'git show --color=always --stat --patch {1}' \
      --bind 'enter:execute(git show {1})'
}

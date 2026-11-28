# shell/shared/functions.sh: read by BOTH shells, for a person. Plain bash 3.2: no ${x,,}, no mapfile, no
# associative arrays. The git ones (fbr, flog) live in shell/shared/git.sh.

# rm: to the bin, not gone for good, where a `trash` command exists. rm's own flags (-r -f -i -d -v) mean nothing
# to the bin and are dropped, so `rm -rf folder` works (macOS's own trash refuses them). `command rm` is the real one.
if has_cmd trash; then
  rm() {
    while [ $# -gt 0 ]; do
      case $1 in
        --) shift; break ;;
        -[rRfidvI]*) shift ;;
        *) break ;;
      esac
    done
    [ $# -gt 0 ] || return 0
    trash "$@"
  }
fi

# rg: ripgrep with its own file (smart case, hidden files, no .git), for a person's searches only. Not an export:
# an agent's program would inherit it and run its own searches with it.
if [ -f "$XDG_CONFIG_HOME/ripgrep/config" ]; then
  rg() { RIPGREP_CONFIG_PATH="$XDG_CONFIG_HOME/ripgrep/config" command rg "$@"; }
fi

# mkcd <folder>: make a folder (and its parents) and go into it.
mkcd() { command mkdir -p -- "$1" && cd -- "$1"; }

# x <archive>...: unpack each archive into the current folder, by its ending.
x() {
  local _x
  for _x in "$@"; do
    case "$_x" in
      *.tar.gz | *.tgz) tar -xzf "$_x" ;;
      *.tar.bz2 | *.tbz2) tar -xjf "$_x" ;;
      *.tar.xz | *.txz) tar -xJf "$_x" ;;
      *.tar.zst) zstd -dc -- "$_x" | tar -xf - ;;
      *.tar) tar -xf "$_x" ;;
      *.zip) unzip -q -- "$_x" ;;
      *.gz) gunzip -k -- "$_x" ;;
      *.bz2) bunzip2 -k -- "$_x" ;;
      *.xz) unxz -k -- "$_x" ;;
      *.zst) zstd -d -- "$_x" ;;
      *.7z) 7z x -- "$_x" ;;
      *) echo "x: no unpacker known for $_x" >&2; return 1 ;;
    esac || return
  done
}

# port <number>: what listens on that TCP port.
port() {
  if has_cmd lsof; then
    lsof -nP -iTCP:"$1" -sTCP:LISTEN
  elif has_cmd ss; then
    ss -ltnp "sport = :$1"
  fi
}

# fkill [signal]: pick processes with fzf and send them a signal (TERM if none is named).
fkill() {
  local _pids
  _pids="$(ps -eo pid,user,comm | sed 1d | fzf -m --header "send ${1:-TERM} to" | awk '{print $1}')"
  [ -n "$_pids" ] || return 0
  # shellcheck disable=SC2086
  kill -s "${1:-TERM}" $_pids
}

# fcd [folder]: pick a folder below this one (or below the one named) with fzf and go there.
fcd() {
  local _d
  _d="$(fd --type d --hidden --exclude .git . "${1:-.}" | fzf)" && cd -- "$_d"
}

# serve [port]: this folder over http, for this machine only (127.0.0.1; python's server listens on every network
# by default).
serve() { python3 -m http.server --bind 127.0.0.1 "${1:-8000}"; }

# bak <file>...: a copy of each file beside it, stamped with the date and time.
bak() {
  local _s _f
  _s="$(date +%Y%m%d-%H%M%S)"
  for _f in "$@"; do
    command cp -p -- "$_f" "$_f.bak-$_s" || return
  done
}

# reload: start this shell again in place, with every file read anew.
reload() { exec "$DOTFILES_SHELL"; }

# gen-ssh-keygen-ed25519 <file name> <comment>: a new ed25519 key pair under ~/.ssh/keys.
gen-ssh-keygen-ed25519() {
  command mkdir -p "$HOME/.ssh/keys" && chmod 700 "$HOME/.ssh" "$HOME/.ssh/keys"
  ssh-keygen -t ed25519 -o -a 100 -f "$HOME/.ssh/keys/$1" -C "$2"
}

# gen-ssh-keygen-rsa <file name> <comment>: a new 4096-bit RSA key pair under ~/.ssh/keys.
gen-ssh-keygen-rsa() {
  command mkdir -p "$HOME/.ssh/keys" && chmod 700 "$HOME/.ssh" "$HOME/.ssh/keys"
  ssh-keygen -t rsa -o -a 100 -b 4096 -f "$HOME/.ssh/keys/$1" -C "$2"
}

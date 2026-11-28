# shell/shared/path.sh: read by BOTH shells. The PATH, built from what THIS machine has. DOTFILES_SHELL (zsh or
# bash) is set by the root file before this one is read.

# has_cmd <command>: true if the command exists. Used by every file after this one. (Not named `have`: the
# completion package of bash defines a function of that name and removes it again when it has loaded.)
has_cmd() { command -v "$1" >/dev/null 2>&1; }

# path_add <folder>: put a folder at the FRONT of the PATH if it exists; taken out first if it is already in it
# (macOS's login file moves the system folders in front of what an earlier file added).
path_add() {
  [ -d "$1" ] || return 0
  _pa=":$PATH:"
  while case "$_pa" in *":$1:"*) true ;; *) false ;; esac; do
    _pa="${_pa%%":$1:"*}:${_pa#*":$1:"}"
  done
  _pa="${_pa#:}"
  _pa="${_pa%:}"
  PATH="$1${_pa:+:$_pa}"
  unset _pa
}

# _cached_init <name> <binary> <command...>: a tool's start code, kept in the cache and made again when the tool's
# binary is newer than the cached copy (an upgrade). Saves one or two programs at every start.
_cached_init() {
  _ci_file="$XDG_CACHE_HOME/dotfiles/$1.$DOTFILES_SHELL"
  _ci_bin="$2"
  shift 2
  if [ ! -s "$_ci_file" ] || [ "$_ci_bin" -nt "$_ci_file" ]; then
    mkdir -p "${_ci_file%/*}" && "$@" >|"$_ci_file" 2>/dev/null
  fi
  if [ -s "$_ci_file" ]; then
    . "$_ci_file"
  fi
  unset _ci_file _ci_bin
}

path_add "$HOME/.local/bin"

# Homebrew, wherever this Mac has it (Apple silicon, then Intel). A machine without it skips this. Its shellenv is
# plain text, so it comes from the cache.
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$_brew" ]; then
    _cached_init brew-shellenv "$_brew" "$_brew" shellenv "$DOTFILES_SHELL"
    break
  fi
done
unset _brew

# Rust's tools (bat, fd, lsd and rg may live here), fzf's own folder, Docker's, pnpm's, Android's.
if [ -f "$HOME/.cargo/env" ]; then
  . "$HOME/.cargo/env"
fi
path_add "$HOME/.cargo/bin"              # cargo's env adds nothing when the folder is already in the PATH, wherever
path_add "$XDG_DATA_HOME/cargo/bin"      # an older Rust home, where a machine still has tools in it
path_add "$HOME/.fzf/bin"
path_add "$HOME/.docker/bin"
if [ -n "${PNPM_HOME:-}" ]; then
  path_add "$PNPM_HOME"
fi
if [ -n "${ANDROID_HOME:-}" ]; then
  path_add "$ANDROID_HOME/platform-tools"
  path_add "$ANDROID_HOME/emulator"
fi

export PATH

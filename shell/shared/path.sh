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

# _dots_line_editor: true when this shell can have a line editor, so key bindings mean something: it reads from a
# terminal (and in zsh, ZLE is on). zsh -i -c with no terminal keeps the zle option set but cannot use it; fzf's and
# atuin's start code then prints errors.
_dots_line_editor() {
  [ -t 0 ] || return 1
  if [ -n "${ZSH_VERSION:-}" ]; then
    [[ -o zle ]]
  fi
}

# _cached_init <name> <binary> <command...>: a tool's start code, kept in the cache (it saves one or two programs at
# every start) and made again whenever the binary is not the file that made it: found at another path (moved, or
# another copy now in front), or changed at that path, NEWER OR OLDER (a Homebrew bottle keeps its build's date,
# often older than the cache). The cache's first line names the binary's path; a file beside it carries the binary's
# date (touch -r), compared with the shell's own -nt and -ot, so no program starts unless the cache is made again.
# A start code may name its binary's absolute path (starship's does): a stale one runs a program that is gone.
_cached_init() {
  _ci_file="$XDG_CACHE_HOME/dotfiles/$1.$DOTFILES_SHELL"
  _ci_bin="$2"
  shift 2
  _ci_key=
  if [ -s "$_ci_file" ]; then
    IFS= read -r _ci_key <"$_ci_file" || :
  fi
  if [ "$_ci_key" != "# dotfiles-cache-key: $_ci_bin" ] || [ ! -e "$_ci_file.ref" ] \
     || [ "$_ci_bin" -nt "$_ci_file.ref" ] || [ "$_ci_bin" -ot "$_ci_file.ref" ]; then
    if _ci_out="$("$@" 2>/dev/null)" && [ -n "$_ci_out" ]; then
      command mkdir -p "${_ci_file%/*}" \
        && printf '# dotfiles-cache-key: %s\n%s\n' "$_ci_bin" "$_ci_out" >|"$_ci_file" \
        && command touch -r "$_ci_bin" "$_ci_file.ref"
    else
      command rm -f "$_ci_file" "$_ci_file.ref"     # no start code now: asked again at the next start
    fi
  fi
  if [ -s "$_ci_file" ]; then
    . "$_ci_file"
  fi
  unset _ci_file _ci_bin _ci_key _ci_out
}

path_add "$HOME/.local/bin"

# Homebrew, wherever this Mac has it (Apple silicon, then Intel). A machine without it skips this. Its shellenv is
# plain text, so it comes from the cache. DOTFILES_NO_BREW=1 leaves it out: the tests' made-up homes, whose made-up
# tools must not be found behind this machine's real ones.
if [ -z "${DOTFILES_NO_BREW:-}" ]; then
  for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$_brew" ]; then
      _cached_init brew-shellenv "$_brew" "$_brew" shellenv "$DOTFILES_SHELL"
      break
    fi
  done
  unset _brew
fi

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

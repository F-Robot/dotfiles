# shell/shared/path.sh: read by BOTH shells. The PATH, built from what THIS machine has. DOTFILES_SHELL (zsh or
# bash) is set by the root file before this one is read.

# has_cmd <command>: true if the command exists. Used by every file after this one. (Not named `have`: the
# completion package of bash defines a function of that name and removes it again when it has loaded.)
has_cmd() { command -v "$1" >/dev/null 2>&1; }

# path_add <folder>: put a folder at the front of the PATH if it exists and is not in it yet.
path_add() {
  if [ -d "$1" ]; then
    case ":$PATH:" in
      *":$1:"*) ;;
      *) PATH="$1:$PATH" ;;
    esac
  fi
}

path_add "$HOME/.local/bin"

# Homebrew, wherever this Mac has it (Apple silicon, then Intel). A machine without it skips this.
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$_brew" ]; then
    eval "$("$_brew" shellenv "$DOTFILES_SHELL")"
    break
  fi
done
unset _brew

# Rust's tools (bat, fd, lsd and rg may live here), fzf's own folder, Docker's, pnpm's, Android's.
if [ -f "$HOME/.cargo/env" ]; then
  . "$HOME/.cargo/env"
fi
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

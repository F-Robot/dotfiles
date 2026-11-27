# shell/shared/tools.sh: read by BOTH shells, interactive only. Starts each tool for the shell named in
# DOTFILES_SHELL. A tool that is not installed is skipped without a word.

# The prompt
if has_cmd starship; then
  eval "$(starship init "$DOTFILES_SHELL")"
fi

# fzf: its own shell integration (0.48 and later), else the file its older installer wrote in the home folder
if has_cmd fzf; then
  if fzf "--$DOTFILES_SHELL" >/dev/null 2>&1; then
    eval "$(fzf "--$DOTFILES_SHELL")"
  elif [ -f "$HOME/.fzf.$DOTFILES_SHELL" ]; then
    . "$HOME/.fzf.$DOTFILES_SHELL"
  fi
fi

# nvm (node): its own folder, else Homebrew's
if [ -s "$NVM_DIR/nvm.sh" ]; then
  . "$NVM_DIR/nvm.sh"
elif [ -n "${HOMEBREW_PREFIX:-}" ] && [ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ]; then
  . "$HOMEBREW_PREFIX/opt/nvm/nvm.sh"
fi
# (nvm's own completion is read by each shell's completion file: in zsh it must come after the completion
# system has started, or it starts that system a second time.)

# bun
if [ -d "$HOME/.bun" ]; then
  export BUN_INSTALL="$HOME/.bun"
  path_add "$BUN_INSTALL/bin"
fi

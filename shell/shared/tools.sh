# shell/shared/tools.sh: read by BOTH shells, for a person. Starts each tool for the shell named in
# DOTFILES_SHELL; a tool that is not installed is skipped without a word. Each start code comes from the cache
# (path.sh's _cached_init), made again when the tool is upgraded. node and bun: shell/shared/node.sh.

# The prompt. starship's init sets a right-hand prompt too, one more program at every prompt; while its
# configuration has no right_format, that prompt is empty, so it is not asked for.
if has_cmd starship; then
  _cached_init starship "$(command -v starship)" starship init "$DOTFILES_SHELL" --print-full-init
  if [ "$DOTFILES_SHELL" = zsh ] && ! grep -qs '^right_format' "${STARSHIP_CONFIG:-$XDG_CONFIG_HOME/starship.toml}"; then
    RPROMPT=''
  fi
fi

# fzf: its own shell integration (0.48 and later), else the file its older installer wrote in the home folder. Key
# bindings, so only with a line editor (path.sh's _dots_line_editor): with none, its code prints errors.
if has_cmd fzf && _dots_line_editor; then
  _cached_init fzf "$(command -v fzf)" fzf "--$DOTFILES_SHELL"
  if [ ! -s "$XDG_CACHE_HOME/dotfiles/fzf.$DOTFILES_SHELL" ] && [ -f "$HOME/.fzf.$DOTFILES_SHELL" ]; then
    . "$HOME/.fzf.$DOTFILES_SHELL"
  fi
fi
# (nvm's own completion is read by each shell's completion file: in zsh it must come after the completion
# system has started, or it starts that system a second time.)

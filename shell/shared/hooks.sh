# shell/shared/hooks.sh: read by BOTH shells for a person, after the completion system has started (zoxide's own
# README: its line "must be added after compinit is called") and before zsh's plugins. Each tool is skipped
# when it is not installed; each one's start code comes from the cache (path.sh's _cached_init).

# zoxide: `z <part of a folder's name>` jumps there; `zi` picks one with fzf.
if has_cmd zoxide; then
  _cached_init zoxide "$(command -v zoxide)" zoxide init "$DOTFILES_SHELL"
fi

# direnv: a folder's own environment, from its .envrc, loaded and unloaded as you enter and leave it (it runs at
# every prompt; in bash it keeps the last command's status for the prompt).
if has_cmd direnv; then
  _cached_init direnv "$(command -v direnv)" direnv hook "$DOTFILES_SHELL"
fi

# atuin: the history in a local database, searched with ctrl-r (it takes ctrl-r from fzf). The up arrow stays
# keys.zsh's search by what is typed. zsh only: in bash it needs a preexec framework this setup does not have. Key
# bindings, so only with a line editor.
if has_cmd atuin && [ "$DOTFILES_SHELL" = zsh ] && _dots_line_editor; then
  _cached_init atuin "$(command -v atuin)" atuin init zsh --disable-up-arrow
fi

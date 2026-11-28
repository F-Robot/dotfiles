# shell/zsh/plugins.zsh: the five zsh plugins. They are NOT in this repository: the link script fetches each at
# a fixed commit (install/zsh-plugins.tsv) into the folder below. A plugin that is not there is skipped.

typeset -g ZSH_PLUGINS="$XDG_DATA_HOME/zsh/plugins"

# fzf-tab: completion shown and picked through fzf. Its README: after compinit, before the plugins that wrap
# widgets (autosuggestions, highlighting). It replaces the completion menu, so the menu is off when it is here.
if [[ -r "$ZSH_PLUGINS/fzf-tab/fzf-tab.plugin.zsh" ]] && has_cmd fzf; then
  source "$ZSH_PLUGINS/fzf-tab/fzf-tab.plugin.zsh"
  zstyle ':completion:*' menu no
  # Tab moves down its list, shift+tab up: fzf-tab's own defaults at the pinned commit (lib/-ftb-fzf), said here so
  # a later pin keeps them.
  zstyle ':fzf-tab:*' fzf-bindings 'tab:down' 'btab:up'
fi

# zsh-autopair: insert or delete brackets, parens, quotes in pair.
if [[ -r "$ZSH_PLUGINS/autopair/autopair.zsh" ]]; then
  source "$ZSH_PLUGINS/autopair/autopair.zsh"
fi

# zsh-system-clipboard: the system clipboard and the line editor's registers kept the same.
if [[ -r "$ZSH_PLUGINS/system-clipboard/zsh-system-clipboard.zsh" ]]; then
  source "$ZSH_PLUGINS/system-clipboard/zsh-system-clipboard.zsh"
fi

# zsh-autosuggestions: suggestions as you type. From its README: no re-binding of every widget at every prompt
# ("a big boost to performance"; every widget is made before it loads: keys.zsh, hooks.sh, fzf-tab), none for a
# long line ("Recommended value is 20"), from the history first, then from the completion.
typeset -g ZSH_AUTOSUGGEST_MANUAL_REBIND=1
typeset -g ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=20
typeset -ga ZSH_AUTOSUGGEST_STRATEGY=(history completion)
if [[ -r "$ZSH_PLUGINS/autosuggestions/zsh-autosuggestions.zsh" ]]; then
  source "$ZSH_PLUGINS/autosuggestions/zsh-autosuggestions.zsh"
fi

# fast-syntax-highlighting: colours for the command line. Last, as it wraps what the others made.
if [[ -r "$ZSH_PLUGINS/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh" ]]; then
  source "$ZSH_PLUGINS/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh"
  FAST_HIGHLIGHT_STYLES[${FAST_THEME_NAME}unknown-token]='fg=red'
fi

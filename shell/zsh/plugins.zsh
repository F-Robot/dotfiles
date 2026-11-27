# shell/zsh/plugins.zsh: the four zsh plugins. They are NOT in this repository: the link script fetches each at
# a fixed commit (install/zsh-plugins.tsv) into the folder below. A plugin that is not there is skipped.

typeset -g ZSH_PLUGINS="$XDG_DATA_HOME/zsh/plugins"

# zsh-autopair: insert or delete brackets, parens, quotes in pair.
if [[ -r "$ZSH_PLUGINS/autopair/autopair.zsh" ]]; then
  source "$ZSH_PLUGINS/autopair/autopair.zsh"
fi

# zsh-system-clipboard: the system clipboard and the line editor's registers kept the same.
if [[ -r "$ZSH_PLUGINS/system-clipboard/zsh-system-clipboard.zsh" ]]; then
  source "$ZSH_PLUGINS/system-clipboard/zsh-system-clipboard.zsh"
fi

# zsh-autosuggestions: suggestions as you type.
if [[ -r "$ZSH_PLUGINS/autosuggestions/zsh-autosuggestions.zsh" ]]; then
  source "$ZSH_PLUGINS/autosuggestions/zsh-autosuggestions.zsh"
fi

# fast-syntax-highlighting: colours for the command line. Last, as it wraps what the others made.
if [[ -r "$ZSH_PLUGINS/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh" ]]; then
  source "$ZSH_PLUGINS/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh"
  FAST_HIGHLIGHT_STYLES[${FAST_THEME_NAME}unknown-token]='fg=red'
fi

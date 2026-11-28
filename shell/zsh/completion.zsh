# shell/zsh/completion.zsh: zsh's completion system, checked in full once a day, else started from its cache.

# Functions loaded when first used.
autoload -U compinit

# Binary modules.
foreach module (
    complete
    complist
    datetime
    parameter
    regex
    zle
    zleparameter
    zpty
    zutil
) {
    zmodload zsh/$module
}

# A folder of completion functions that a tool brings with it goes on fpath BEFORE the system starts.
if [[ -d "$HOME/.docker/completions" ]]; then
  fpath=("$HOME/.docker/completions" $fpath)
fi

# Start the completion system; the check of every file runs once in 24 hours (mh: hours; a bare m counts days).
typeset -g zcompdump="$XDG_DATA_HOME/zsh/zcompdump"
typeset -g comp_files=($zcompdump(Nmh-24))

if (( $#comp_files )) {
    compinit -i -C -d $zcompdump
} else {
    compinit -i -d $zcompdump
    command touch $zcompdump    # the check ran: the next 24 hours count from now, changed or not
}

# Compile the dump in the background when it is newer than its compiled form.
{
    if [[ -s "$zcompdump" && (! -s "${zcompdump}.zwc" || "$zcompdump" -nt "${zcompdump}.zwc") ]] {
        zcompile "$zcompdump"
    }
} &!

unset zcompdump comp_files

# A completion FILE that a tool brings with it is read AFTER the system has started: such a file calls compdef,
# which does not exist before compinit.
# nvm's own: read earlier, it starts the whole completion system itself, a second time.
if [[ -s "$NVM_DIR/bash_completion" ]]; then
  source "$NVM_DIR/bash_completion"
fi
# bun's own: read earlier, every start printed "command not found: compdef" and bun got no completion.
if [[ -s "${BUN_INSTALL:-$HOME/.bun}/_bun" ]]; then
  source "${BUN_INSTALL:-$HOME/.bun}/_bun"
fi

zstyle ':completion:*' menu select # Use completion menu for completion when available.
zstyle ':completion:*' rehash true # When new programs is installed, auto update without reloading.
zstyle ':completion:*' matcher-list 'm:{a-zA-Z-_}={A-Za-z_-}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors ${(s#:#)LS_COLORS} # Match dircolors with completion schema.
setopt COMPLETE_IN_WORD # Attempt to start completion from both ends of a word.
setopt GLOB_COMPLETE # Don't insert anything resulting from a glob pattern, show completion menu.
setopt NO_LIST_BEEP # Don't beep on an ambiguous completion.
setopt LIST_PACKED # Try to make the completion list smaller by drawing smaller columns.
setopt MENU_COMPLETE # Instead of listing possibilities, select the first match immediately.
compdef g='git' # git's completion for g (every other alias completes as the command it stands for).

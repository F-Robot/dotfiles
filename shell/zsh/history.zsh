# shell/zsh/history.zsh: where zsh keeps its history and how.

# zsh does not make its own data folder.
if [[ ! -d "$XDG_DATA_HOME/zsh" ]]; then
  command mkdir -p "$XDG_DATA_HOME/zsh"
fi

typeset -g HISTFILE="$XDG_DATA_HOME/zsh/zshhistory" # Where history logs are stored.
typeset -g HISTSIZE=10000000 # The maximum number of events stored in the internal history list.
typeset -g SAVEHIST=$HISTSIZE # The maximum number of history events to save in the history file.
setopt BANG_HIST # Treat the '!' character specially during expansion.
setopt EXTENDED_HISTORY # Save each command's epoch timestamps and the duration in seconds.
setopt HIST_EXPIRE_DUPS_FIRST # Expire duplicate entries first when trimming history.
setopt HIST_FIND_NO_DUPS # Don't display a line previously found.
setopt HIST_IGNORE_ALL_DUPS # Delete old recorded entry if new entry is a duplicate.
setopt HIST_IGNORE_DUPS # Don't record an entry that was just recorded again.
setopt HIST_IGNORE_SPACE # Don't record an entry starting with a space.
setopt HIST_REDUCE_BLANKS # Remove superfluous blanks before recording an entry.
setopt HIST_SAVE_NO_DUPS # Don't write duplicate entries in the history file.
setopt HIST_VERIFY # Don't execute the line directly instead perform history expansion.
setopt SHARE_HISTORY # Share history between all sessions: each line written at once, read by the others.
# (Not INC_APPEND_HISTORY with it: zsh's manual says that one "should be turned off if this option is in effect".)

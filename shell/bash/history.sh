# shell/bash/history.sh: bash's history.

HISTCONTROL=ignoreboth      # no line twice in a row, no line that starts with a space
HISTSIZE=1000000
HISTFILESIZE=2000000
shopt -s histappend         # add to the history file, do not write over it

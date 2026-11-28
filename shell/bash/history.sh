# shell/bash/history.sh: bash's history, and the bash 4 options macOS's own bash 3.2 does not have. Read last of
# the person's files: `history -a` must run after the prompt's own command, which reads the last command's status.

HISTCONTROL=ignoreboth      # no line twice in a row, no line that starts with a space
HISTSIZE=1000000
HISTFILESIZE=2000000
shopt -s histappend         # add to the history file, do not write over it
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }history -a"   # each command into the file at once

if [ "${BASH_VERSINFO[0]}" -ge 4 ]; then
  shopt -s autocd globstar cdspell   # a folder's name alone enters it; ** goes down every level; small typos in cd
fi

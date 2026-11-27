# shell/bash/options.sh: bash's own options.

# Vi mode at the prompt.
set -o vi

# Keep LINES and COLUMNS right after each command.
shopt -s checkwinsize

# shell/shared/person.sh: read by both root files of an interactive shell. Decides, once, whether a PERSON types at
# this shell or a program (an AI agent, an editor's task runner) runs commands through it. Such programs capture an
# interactive shell once and replay its aliases and options into every command, where `rm` that goes to the bin,
# `mv` that asks, `cat` that pages or `>` that refuses a file break what they meant. So everything that changes
# what a command does (aliases, functions, zsh's options and keys, the prompt, completion, the plugins) is read for
# a person only; the environment, the PATH and node for everyone.
#
#   DOTFILES_PERSON=1 or 0 in the environment decides it: 1 a person (the tests; a person in an editor's built-in
#   terminal), 0 not a person (a program that has a terminal and no mark of its own). It is then removed, so no
#   shell started from this one inherits it.
#   Otherwise: a person when stdin and stdout are both a terminal and no agent's documented mark is set.
DOTFILES_IS_PERSON=
case "${DOTFILES_PERSON:-}" in
  1) DOTFILES_IS_PERSON=1 ;;
  0) ;;
  *)
    if [ -t 0 ] && [ -t 1 ] && ! _dots_agent_marked; then    # the marks: shell/shared/agent.sh
      DOTFILES_IS_PERSON=1
    fi
    ;;
esac
unset DOTFILES_PERSON
if [ -z "$DOTFILES_IS_PERSON" ]; then
  _dots_forget_person_exports      # what the program that started this shell carried from a person's terminal
fi

# shell/shared/agent.sh: read FIRST by every shell (zsh's zshenv, bash's root file), a person's, a script's and an
# agent's. An AI agent is often started from a person's terminal, so its program carries that person's exports
# (man through the editor, less's and fzf's options, npm's defaults) into every command it runs, where they change
# what tools do. So where an agent's documented mark is set, every export of shell/shared/env-person.sh is taken
# away at once; an interactive shell that is not a person's does the same after its decision (the root files).

# _dots_agent_marked: true when an agent's documented mark is set: Claude Code's CLAUDECODE and
# CLAUDE_CODE_CHILD_SESSION, Gemini CLI's GEMINI_CLI, Codex's CODEX_SANDBOX, and AI_AGENT; or DOTFILES_PERSON=0.
_dots_agent_marked() {
  [ "${DOTFILES_PERSON:-}" = 0 ] \
    || [ -n "${CLAUDECODE:-}${CLAUDE_CODE_CHILD_SESSION:-}${GEMINI_CLI:-}${CODEX_SANDBOX:-}${AI_AGENT:-}" ]
}

# _dots_forget_person_exports: unset every name shell/shared/env-person.sh exports (a test keeps the two lists equal).
_dots_forget_person_exports() {
  unset MANWIDTH MANPAGER \
    NPM_CONFIG_INIT_LICENSE NPM_CONFIG_INIT_VERSION NPM_CONFIG_SIGN_GIT_TAG \
    GCC_COLORS \
    FZF_DEFAULT_COMMAND FZF_DEFAULT_COLORS FZF_DEFAULT_OPTS FZF_CTRL_T_COMMAND FZF_CTRL_T_OPTS FZF_CTRL_R_OPTS \
    OPENCODE_DISABLE_TERMINAL_TITLE \
    LESS LESSHISTFILE LESSKEYRC LESSKEYIN LESSKEY \
    LESS_TERMCAP_md LESS_TERMCAP_me LESS_TERMCAP_mh LESS_TERMCAP_mr LESS_TERMCAP_se LESS_TERMCAP_so \
    LESS_TERMCAP_ue LESS_TERMCAP_us \
    RIPGREP_CONFIG_PATH
}

if _dots_agent_marked; then
  _dots_forget_person_exports
fi

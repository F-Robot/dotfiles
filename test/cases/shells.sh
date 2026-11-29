# test/cases/shells.sh: the two POSIX shells (zsh and bash 3.2 or later). Read by test/run.sh, or run alone:
#   bash test/cases/shells.sh
# Every shell here starts in a MADE-UP home with made-up tools (a fake nvm, starship, trash, python3), on a bare
# PATH: nothing of the real home folder is read, nothing is installed, nothing goes to the network.

if [ "$(type -t expect 2>/dev/null)" != function ]; then          # run alone: the few helpers test/run.sh has
  set -u
  REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
  T="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-shells.XXXXXX")"; T="$(cd "$T" && pwd -P)"
  BARE=/usr/bin:/bin:/usr/sbin:/sbin
  ok=0; bad=0
  pass() { ok=$((ok+1)); echo "TEST OK   $*"; }
  fail() { bad=$((bad+1)); echo "TEST FAIL $*"; }
  expect() { if eval "$2"; then pass "$1"; else fail "$1"; fi; }
  has() { grep -qE -- "$1" "$2"; }
  _shells_alone=1
fi

# The bash under test: macOS's own 3.2 by default. DOTFILES_TEST_BASH names another (a bash 5, as Debian's is), so
# the same checks run under it on a Mac too.
TB="${DOTFILES_TEST_BASH:-/bin/bash}"

CASE_EXPECT=72

# ---- the made-up home and its tools ----
SH="$T/home-shells"; SB="$SH/fakebin"
mkdir -p "$SH/zdot" "$SB" "$SH/.config" "$SH/.cache"
printf 'source "%s/shell/zsh/zshenv"\n' "$REPO" >"$SH/zdot/.zshenv"
printf 'source "%s/shell/zsh/zshrc"\n' "$REPO" >"$SH/zdot/.zshrc"
# nvm: counts every time nvm.sh is read; "using" the default puts the made-up node 26 on the PATH, as nvm does
N26="$SH/.nvm/versions/node/v26.0.0/bin"; mkdir -p "$N26" "$SH/.nvm/alias"
printf '#!/bin/sh\necho v26.0.0\n' >"$N26/node"; chmod +x "$N26/node"
echo 26 >"$SH/.nvm/alias/default"
# More node versions installed beside 26: two of the 24 line (9 and 12, so a sort by letters would pick the wrong
# one), and folders whose .nvmrc asks for 24, for an alias of nvm, and for a version that is not installed.
for v in 24.9.0 24.12.0; do mkdir -p "$SH/.nvm/versions/node/v$v/bin"; printf '#!/bin/sh\necho v%s\n' "$v" >"$SH/.nvm/versions/node/v$v/bin/node"; chmod +x "$SH/.nvm/versions/node/v$v/bin/node"; done
mkdir -p "$SH/.nvm/alias/lts" "$SH/app/sub" "$SH/lts-app" "$SH/old-app"
echo 24 >"$SH/app/.nvmrc"; echo lts/krypton >"$SH/lts-app/.nvmrc"; echo v24.12.0 >"$SH/.nvm/alias/lts/krypton"; echo 22 >"$SH/old-app/.nvmrc"
cat >"$SH/.nvm/nvm.sh" <<'EOF'
echo read >>"$HOME/nvm-reads"
nvm() { echo "nvm $*"; }
NVM_BIN="$HOME/.nvm/versions/node/v26.0.0/bin"; PATH="$NVM_BIN:$PATH"; export NVM_BIN
EOF
# starship: counts its init runs; its init sets a left and a right prompt, as the real one does
cat >"$SB/starship" <<'EOF'
#!/bin/sh
echo "$*" >>"$HOME/starship-runs"
case "$*" in
  *init*zsh*) echo "PROMPT='> '; RPROMPT='\$(right)'" ;;
  *init*bash*) echo "PS1='> '" ;;
esac
EOF
# trash: records what it was given
printf '#!/bin/sh\nprintf "%%s|" "$@" >>"$HOME/trash-got"; echo >>"$HOME/trash-got"\n' >"$SB/trash"
# python3: records what serve asked of it
printf '#!/bin/sh\necho "$*" >"$HOME/python-got"\n' >"$SB/python3"
# cargo's env, as a careless installer writes it: it puts its folder in front every time, a repeat included
mkdir -p "$SH/.cargo/bin"; printf 'export PATH="$HOME/.cargo/bin:$PATH"\n' >"$SH/.cargo/env"
chmod +x "$SB"/*
FP="$SB:$BARE"
cd "$SH" || exit 1

# A person (the override the tests use), an agent (no terminal, no override), bash and zsh alike. DOTFILES_NO_BREW
# keeps this machine's Homebrew out of the made-up home, so the made-up tools are the ones found.
p_zsh() { env -i HOME="$SH" TERM=xterm-256color PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" DOTFILES_PERSON=1 zsh -i -c "$1"; }
a_zsh() { env -i HOME="$SH" TERM=xterm-256color PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" zsh -i -c "$1"; }
p_bash() { env -i HOME="$SH" TERM=xterm-256color PATH="$FP" DOTFILES_NO_BREW=1 DOTFILES_PERSON=1 "$TB" --rcfile "$REPO/shell/bash/bashrc" -i -c "$1"; }
a_bash() { env -i HOME="$SH" TERM=xterm-256color PATH="$FP" DOTFILES_NO_BREW=1 "$TB" --rcfile "$REPO/shell/bash/bashrc" -i -c "$1"; }
# in_tty <command...>: the command with a terminal on both ends (macOS's script and Linux's take other words).
# script echoes the end of its empty input as "^D" and ends lines with a carriage return: both taken out.
in_tty() {
  if script -q /dev/null true </dev/null >/dev/null 2>&1; then script -q /dev/null "$@" </dev/null
  else script -qec "$(printf '%q ' "$@")" /dev/null </dev/null; fi | tr -d '\r\010' | sed 's/^\^D//'
}

# ---- M1: a person's shell and an agent's ----
expect "M1: an agent's zsh (no terminal) has no alias and none of options.zsh, and still finds node" '[ "$(a_zsh "alias" 2>/dev/null | grep -cvE "^(run-help|which-command)=")" = 0 ] && [ "$(a_zsh "[[ -o noclobber || -o globdots ]] && print on || print off" 2>/dev/null)" = off ] && [ "$(a_zsh "node" 2>/dev/null)" = v26.0.0 ]'
expect "M1: an agent's bash (no terminal) has no alias and still finds node" '[ "$(a_bash "alias | wc -l" 2>/dev/null | tr -d " ")" = 0 ] && [ "$(a_bash "node" 2>/dev/null)" = v26.0.0 ]'
expect "M1: a person's zsh has the aliases and the options" '[ "$(p_zsh "alias ll >/dev/null && [[ -o noclobber ]] && print yes" 2>/dev/null)" = yes ]'
expect "M1: with a terminal, an agent's documented mark still means no alias; with none, the aliases are there" '[ "$(in_tty env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" CLAUDECODE=1 zsh -i -c "alias" 2>/dev/null | grep -cvE "^(run-help|which-command)=")" = 0 ] && [ "$(in_tty env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" zsh -i -c "alias ll >/dev/null && print yes" 2>/dev/null)" = yes ]'
expect "M1: node is on the PATH of a bash that runs a script and of a zsh script too (from the cache, nvm not read)" 'p_zsh "true" >/dev/null 2>&1; [ "$(env -i HOME="$SH" PATH="$FP" "$TB" -c ". \"$REPO/shell/bash/bashrc\"; node" 2>/dev/null)" = v26.0.0 ] && printf "node\n" >"$SH/run-node.zsh" && [ "$(env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" zsh "$SH/run-node.zsh" 2>/dev/null)" = v26.0.0 ]'
expect "M1: the override is not handed down to a child shell" '[ "$(p_zsh "zsh -fc \"print \\\${DOTFILES_PERSON:-unset}\"" 2>/dev/null)" = unset ]'

# ---- S1: nvm is read on its first use; the inits come from a cache ----
reads() { cat "$SH/nvm-reads" 2>/dev/null | wc -l | tr -d ' '; }
rm -f "$SH/nvm-reads" "$SH/starship-runs" "$SH/.cache/dotfiles/nvm-default-bin" "$SH/.cache/dotfiles/starship.zsh"
: >"$SH/nvm-reads"      # the fake nvm appends to it; a person's zsh (noclobber) creates no file on an append
p_zsh 'true' >/dev/null 2>&1; p_bash 'true' >/dev/null 2>&1; r1="$(reads)"
p_zsh 'true' >/dev/null 2>&1; p_bash 'true' >/dev/null 2>&1; r2="$(reads)"
expect "S1: no start reads nvm.sh (with or without the cache), and node 26 is on the PATH at once" '[ "$r1" = 0 ] && [ "$r2" = 0 ] && [ "$(p_zsh "node" 2>/dev/null)" = v26.0.0 ] && [ "$(p_bash "node" 2>/dev/null)" = v26.0.0 ]'
expect "S1: the first nvm command reads nvm and answers" '[ "$(p_zsh "nvm current" 2>/dev/null)" = "nvm current" ] && [ "$(reads)" = $((r2+1)) ]'
sleep 1; echo 24 >"$SH/.nvm/alias/default"; d24="$(p_zsh "node" 2>/dev/null)"; sleep 1; echo 26 >"$SH/.nvm/alias/default"
expect "S1: a changed nvm default makes the cache again at the next start, from the alias files (nvm not read)" '[ "$d24" = v24.12.0 ] && [ "$(p_zsh "node" 2>/dev/null)" = v26.0.0 ] && [ "$(reads)" = $((r2+1)) ]'
s1="$(grep -c 'init zsh' "$SH/starship-runs" 2>/dev/null)"; p_zsh 'true' >/dev/null 2>&1; s2="$(grep -c 'init zsh' "$SH/starship-runs" 2>/dev/null)"
expect "S1: starship's init is run once and then read from the cache" '[ "${s1:-0}" -ge 1 ] && [ "$s2" = "$s1" ]'
expect "S4: the right prompt is empty when starship's configuration has none" '[ -z "$(p_zsh "print -r -- \$RPROMPT" 2>/dev/null)" ]'

# ---- S2: the PATH ----
expect "S2: no folder twice in zsh's PATH, even when the PATH it starts with has repeats" '[ "$(env -i HOME="$SH" TERM=xterm PATH="$FP:$SH/.cargo/bin:/usr/bin" ZDOTDIR="$SH/zdot" DOTFILES_PERSON=1 zsh -i -c "print -l \$path" 2>/dev/null | sort | uniq -d | wc -l | tr -d " ")" = 0 ]'
expect "S2: path_add moves a folder that is already there to the front" '[ "$(env -i HOME="$SH" PATH="$FP" DOTFILES_PERSON=1 "$TB" --rcfile "$REPO/shell/bash/bashrc" -i -c "path_add /usr/bin; echo \${PATH%%:*}; echo \$PATH | tr : \"\n\" | grep -c ^/usr/bin\$" 2>/dev/null | tr "\n" " ")" = "/usr/bin 1 " ]'

# ---- S3: zsh's keys ----
k() { p_zsh "bindkey -M $1 '$2'" 2>/dev/null | awk '{print $2}'; }
expect "S3: insert mode: ctrl-a, ctrl-e, ctrl-k move and kill; ctrl-p and the up arrow search by what is typed" '[ "$(k viins ^A)" = beginning-of-line ] && [ "$(k viins ^E)" = end-of-line ] && [ "$(k viins ^K)" = kill-line ] && [ "$(k viins ^P)" = up-line-or-beginning-search ] && [ "$(k viins "^[[A")" = up-line-or-beginning-search ]'
expect "S3: v stays visual mode; ctrl-x ctrl-e edits the line; cs, ds and ys are surround" '[ "$(k vicmd v)" = visual-mode ] && [ "$(k viins ^X^E)" = edit-command-line ] && [ "$(k vicmd cs)" = change-surround ] && [ "$(k vicmd ds)" = delete-surround ] && [ "$(k vicmd ys)" = add-surround ]'
expect "S3: keys.zsh is read before tools.sh (the prompt wraps the cursor's vi hook, not the other way)" 'awk "/keys.zsh/{k=NR} /tools.sh/{t=NR} END{exit !(k && t && k<t)}" "$REPO/shell/zsh/zshrc"'

# ---- S4: the completion cache, the history ----
mkdir -p "$SH/.local/share/zsh"; p_zsh 'true' >/dev/null 2>&1
touch -t 202001010000 "$SH/.local/share/zsh/zcompdump"; p_zsh 'true' >/dev/null 2>&1
expect "S4: a completion dump older than 24 hours is checked and renewed (its date moves on)" '[ "$(find "$SH/.local/share/zsh/zcompdump" -mmin -5 | wc -l | tr -d " ")" = 1 ]'
expect "S4: SHARE_HISTORY on, INC_APPEND_HISTORY off (zsh's manual: one or the other)" '[ "$(p_zsh "[[ -o sharehistory && ! -o incappendhistory ]] && print yes" 2>/dev/null)" = yes ]'
expect "S4: every git alias completes like git (COMPLETE_ALIASES is off)" '[ "$(p_zsh "[[ -o completealiases ]] && print on || print off" 2>/dev/null)" = off ]'

# ---- M12: rm sends to the trash, rm's own flags and all ----
rm -f "$SH/trash-got"; p_zsh 'rm -rf one two; rm -f three; rm -- -odd' >/dev/null 2>&1; p_bash 'rm -r four' >/dev/null 2>&1
expect "M12: rm -rf, -f and -r reach the trash as plain names (zsh and bash)" '[ "$(cat "$SH/trash-got" 2>/dev/null | tr "\n" " ")" = "one|two| three| -odd| four| " ]'
expect "M12: an agent's rm is the system's rm" '[ "$(a_zsh "whence -w rm" 2>/dev/null)" = "rm: command" ]'

# ---- B1: functions and aliases ----
expect "B1: mkcd, x, port, fkill, fcd, serve, bak, reload exist in both shells; no function named path" '( for f in mkcd x port fkill fcd serve bak reload; do [ "$(p_zsh "whence -w $f" 2>/dev/null)" = "$f: function" ] && [ "$(p_bash "type -t $f" 2>/dev/null)" = function ] || exit 1; done ) && [ "$(p_zsh "whence -w path" 2>/dev/null)" != "path: function" ]'
rm -f "$SH/python-got"; p_zsh 'python3() { echo "$*" >"$HOME/python-got"; }; serve 9000' >/dev/null 2>&1   # a stand-in: a real Homebrew python may come first on the PATH
expect "B1: serve answers only this machine (bound to 127.0.0.1)" 'has "--bind 127.0.0.1" "$SH/python-got" && has "9000" "$SH/python-got"'
expect "B1: mkcd makes a folder and enters it" '[ "$(p_bash "mkcd \"$SH/made/by/mkcd\" && pwd -P" 2>/dev/null)" = "$SH/made/by/mkcd" ]'
expect "B1: the aliases .. ... .... cp week stamp myip in both shells; cp asks and says" '( for a in .. ... .... cp week stamp myip; do p_zsh "alias -- $a" >/dev/null 2>&1 && p_bash "alias -- $a" >/dev/null 2>&1 || exit 1; done ) && [ "$(p_bash "alias cp" 2>/dev/null)" = "alias cp='"'"'cp -iv'"'"'" ]'
expect "B1: the git aliases live in shell/shared/git.sh, read by both root files" '! grep -qE "^alias [a-z]+=[\"'"'"']git( |[\"'"'"'])" "$REPO/shell/shared/aliases.sh" && has "shared/git.sh" "$REPO/shell/zsh/zshrc" && has "shared/git.sh" "$REPO/shell/bash/bashrc"'

# ---- B3: bash's readline and prompt command ----
expect "B3: config/readline/inputrc includes the system's file first and keeps bash's own keys inside \$if Bash" '[ "$(grep -v "^#" "$REPO/config/readline/inputrc" | grep -v "^\$" | head -1)" = "\$include /etc/inputrc" ] && has "^\\\$if Bash" "$REPO/config/readline/inputrc"'
expect "B3: bash writes each command to its history file after starship has read the status (history -a comes last)" '[ "$(p_bash "echo \"\$PROMPT_COMMAND\"" 2>/dev/null | sed "s/.*; *//")" = "history -a" ]'

# ---- S12: the untracked local.sh ----
expect "S12: local.example.sh says what to export and where (DOTFILES_IS_PERSON for a person-only line)" 'has "DOTFILES_IS_PERSON" "$REPO/shell/local.example.sh" && has "chmod 600" "$REPO/shell/local.example.sh"'

# ---- node by the folder's .nvmrc, in every shell (an agent's included), nvm never read for it ----
p_zsh 'true' >/dev/null 2>&1                                       # the default's cache, as a first start makes it
printf 'node\n' >"$SH/run-node.zsh"
in_dir() { (cd "$1" && shift && "$@"); }
expect ".nvmrc: a zsh script started in a folder whose .nvmrc says 24 (or below it) runs the newest installed 24; outside it, the default" '[ "$(in_dir "$SH/app/sub" env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" zsh "$SH/run-node.zsh" 2>/dev/null)" = v24.12.0 ] && [ "$(in_dir "$SH" env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" zsh "$SH/run-node.zsh" 2>/dev/null)" = v26.0.0 ]'
expect ".nvmrc: a bash that runs a script in that folder runs 24 too" '[ "$(in_dir "$SH/app" env -i HOME="$SH" PATH="$FP" "$TB" -c ". \"$REPO/shell/bash/bashrc\"; node" 2>/dev/null)" = v24.12.0 ]'
expect ".nvmrc: an agent's interactive zsh started there runs 24" '[ "$(in_dir "$SH/app" env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" zsh -i -c node 2>/dev/null)" = v24.12.0 ]'
expect ".nvmrc: a person's zsh follows the folder as it moves (cd in: 24; cd out: the default)" '[ "$(p_zsh "cd \"$SH/app\"; node; cd \"$SH\"; node" 2>/dev/null | tr "\n" " ")" = "v24.12.0 v26.0.0 " ]'
expect ".nvmrc: a person's bash follows the folder at its next prompt" '[ "$(p_bash "cd \"$SH/app\"; eval \"\$PROMPT_COMMAND\"; node; cd \"$SH\"; eval \"\$PROMPT_COMMAND\"; node" 2>/dev/null | tr "\n" " ")" = "v24.12.0 v26.0.0 " ]'
expect ".nvmrc: an alias of nvm (lts/krypton) is followed to its version" '[ "$(in_dir "$SH/lts-app" env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" zsh "$SH/run-node.zsh" 2>/dev/null)" = v24.12.0 ]'
expect ".nvmrc: a version that is not installed: one line in a person's shell, nothing in an agent's, and the default stays" '[ "$(in_dir "$SH/old-app" env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" DOTFILES_PERSON=1 zsh -i -c node 2>"$SH/old.err")" = v26.0.0 ] && [ "$(grep -c "nvmrc" "$SH/old.err")" = 1 ] && grep -q "22" "$SH/old.err" && [ -z "$(in_dir "$SH/old-app" env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" zsh -i -c node 2>&1 >/dev/null | grep nvmrc)" ]'
expect ".nvmrc: nvm itself is never read to follow it" 'n0="$(reads)"; in_dir "$SH/app" env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" zsh "$SH/run-node.zsh" >/dev/null 2>&1; p_zsh "cd \"$SH/app\"; node" >/dev/null 2>&1; [ "$(reads)" = "$n0" ]'

# ---- a person's exports never reach an agent, made or inherited (the review's F1, S7) ----
PE="$(sed -n 's/^ *export \([A-Z_0-9]*\)=.*/\1/p' "$REPO/shell/shared/env-person.sh" | sort -u | tr '\n' ' ')"
expect "F1: env.sh exports none of env-person.sh's names, and nothing exports RIPGREP_CONFIG_PATH (an agent's own search reads it)" '( for n in $PE; do grep -qE "^ *export $n=" "$REPO/shell/shared/env.sh" && exit 1; done; exit 0 ) && ! grep -rqE "^ *export RIPGREP_CONFIG_PATH" "$REPO/shell"'
INH="MANPAGER=nvim LESS=-X NPM_CONFIG_SIGN_GIT_TAG=true FZF_DEFAULT_OPTS=--x RIPGREP_CONFIG_PATH=/x"
expect "F1: an agent's interactive zsh started WITH a person's exports ends without them" '[ -z "$(env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" CLAUDECODE=1 $INH zsh -i -c "print -r -- \$MANPAGER\$LESS\$NPM_CONFIG_SIGN_GIT_TAG\$FZF_DEFAULT_OPTS\$RIPGREP_CONFIG_PATH" 2>/dev/null)" ]'
expect "F1: an agent's command (a marked zsh -c, a bash that runs a script) ends without them too" '[ -z "$(env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" CLAUDECODE=1 $INH zsh -c "print -r -- \$MANPAGER\$LESS\$RIPGREP_CONFIG_PATH" 2>/dev/null)" ] && [ -z "$(env -i HOME="$SH" PATH="$FP" GEMINI_CLI=1 $INH "$TB" -c ". \"$REPO/shell/bash/bashrc\"; echo \$MANPAGER\$LESS" 2>/dev/null)" ]'
AL="$(sed -n '/^_dots_forget_person_exports()/,/^}/p' "$REPO/shell/shared/agent.sh" | tr ' \\' '\n\n' | grep -E '^[A-Z][A-Z_0-9]+$' | grep -v '^RIPGREP_CONFIG_PATH$' | sort -u | tr '\n' ' ')"
expect "F1: the names an agent loses (agent.sh) are exactly the names a person's shell exports (env-person.sh)" '[ -n "$PE" ] && [ "$AL" = "$PE" ]'
mkdir -p "$SH/.config/ripgrep"; : >"$SH/.config/ripgrep/config"
expect "F1: a person's rg reads ripgrep's file, through a function, with no export" '[ "$(p_zsh "whence -w rg" 2>/dev/null)" = "rg: function" ] && [ -z "$(p_zsh "print -r -- \${RIPGREP_CONFIG_PATH:-}" 2>/dev/null)" ]'

# ---- node's default without the cache, nvm never read (the review's F2) ----
rm -f "$SH/.cache/dotfiles/nvm-default-bin"; n0="$(reads)"
expect "F2: with no cache, a bash script and a zsh -c find the default's node, and nvm.sh is not read" '[ "$(in_dir "$SH" env -i HOME="$SH" PATH="$FP" "$TB" -c ". \"$REPO/shell/bash/bashrc\"; node" 2>/dev/null)" = v26.0.0 ] && rm -f "$SH/.cache/dotfiles/nvm-default-bin" && [ "$(in_dir "$SH" env -i HOME="$SH" PATH="$FP" ZDOTDIR="$SH/zdot" zsh -c node 2>/dev/null)" = v26.0.0 ] && [ "$(reads)" = "$n0" ]'

# ---- an optional tool's aliases only where the tool is (the review's L1) ----
expect "L1: no pm2 aliases where pm2 is not installed" '! p_zsh "alias pg" >/dev/null 2>&1 && ! p_bash "alias pl" >/dev/null 2>&1'

# ---- shift+tab goes back through the completion choices (his report of 28 Nov) ----
# rl_tab <bash>: what that bash binds Tab and shift+tab to in vi's insert mode after it reads the readline file.
rl_tab() {
  env -i HOME="$SH" TERM=xterm-256color PATH=/usr/bin:/bin INPUTRC="$REPO/config/readline/inputrc" "$1" --norc -i \
    -c 'bind -m vi-insert -p' 2>&1 | grep -E '^"\\C-i"|^"\\e\[Z"|warning|readline:'
}
# rl_menu_block: the Tab-cycling lines stand inside a "$if version >= 7.0" block, so an older readline skips them.
rl_menu_block() {
  awk '
    /^[ \t]*\$if version >= 7\.0/ { v = 1; next }
    /^[ \t]*\$endif/ { v = 0 }
    v && /^[ \t]*set menu-complete-display-prefix on/ { d = 1 }
    v && /^[ \t]*set keymap vi-insert/ { k = 1 }
    v && /^[ \t]*"\\C-i": menu-complete$/ { t = 1 }
    v && /^[ \t]*"\\e\[Z": menu-complete-backward$/ { b = 1 }
    END { exit !(d && k && t && b) }' "$REPO/config/readline/inputrc"
}
expect "shift+tab: zsh's completion menu goes back one choice, and in insert mode it starts the menu from the end" '[ "$(k menuselect "^[[Z")" = reverse-menu-complete ] && [ "$(k viins "^[[Z")" = reverse-menu-complete ]'
expect "shift+tab: with fzf-tab, its list moves down on Tab and up on shift+tab (said in plugins.zsh, inside fzf-tab's block)" 'awk "/fzf-tab.plugin.zsh/{f=1} f && /^fi/{f=0} f && /zstyle .:fzf-tab:\\*. fzf-bindings .tab:down. .btab:up./{ok=1} END{exit !ok}" "$REPO/shell/zsh/plugins.zsh"'
expect "shift+tab: the readline file cycles with Tab and goes back with shift+tab, in vi insert mode, inside a readline 7.0 block" 'rl_menu_block'
OB=""; for b in /bin/bash /usr/bin/bash; do [ -x "$b" ] && [ "$("$b" -c 'echo ${BASH_VERSINFO[0]}')" = 3 ] && OB="$b" && break; done
if [ -n "$OB" ]; then
  expect "shift+tab: macOS's bash 3.2 skips that block: Tab still lists the choices, no complaint" '[ "$(rl_tab "$OB")" = "\"\\C-i\": complete" ]'
else
  pass "shift+tab: macOS's bash 3.2 skips that block (SKIPPED: no bash 3.2 here)"
fi
NB=""; for b in /opt/homebrew/bin/bash /usr/local/bin/bash /usr/bin/bash /bin/bash; do [ -x "$b" ] && [ "$("$b" -c 'echo ${BASH_VERSINFO[0]}')" -ge 5 ] 2>/dev/null && NB="$b" && break; done
if [ -n "$NB" ]; then
  expect "shift+tab: a bash 5 binds Tab to menu-complete and shift+tab to menu-complete-backward, no complaint" '[ "$(rl_tab "$NB" | sort | tr "\n" " ")" = "\"\\C-i\": menu-complete \"\\e[Z\": menu-complete-backward " ]'
else
  pass "shift+tab: a bash 5 binds Tab to menu-complete and shift+tab to menu-complete-backward (SKIPPED: no bash 5 here)"
fi

# ---- L: local.sh's aliases are a person's: a shell that is not one drops every alias after reading it ----
# local.sh is read by every shell (its exports may hold a token a tool an agent runs needs), but an alias changes what
# an agent's command means. A made-up copy of the shell files with its own local.sh: this repository's own local.sh,
# where there is one, is never read by these checks.
LC="$T/local-copy"; mkdir -p "$LC"; cp -R "$REPO/shell" "$LC/shell"
printf "alias fromlocal='echo local'\n[ -n \"\${ZSH_VERSION:-}\" ] && alias -s txt=cat\nexport FROM_LOCAL_SH=yes\n" >"$LC/local.sh"; chmod 600 "$LC/local.sh"
mkdir -p "$SH/zdot-local"
printf 'source "%s/shell/zsh/zshenv"\n' "$LC" >"$SH/zdot-local/.zshenv"; printf 'source "%s/shell/zsh/zshrc"\n' "$LC" >"$SH/zdot-local/.zshrc"
l_env() { env -i HOME="$SH" TERM=xterm-256color PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot-local" "$@" 2>/dev/null | tr '\n' ' '; }
expect "L: an agent's zsh and bash (no terminal) keep no alias from local.sh (zsh: no suffix alias either), and keep its exports" '[ "$(l_env zsh -i -c "alias | grep -c .; alias -s | grep -c .; print -r -- \$FROM_LOCAL_SH")" = "0 0 yes " ] && [ "$(l_env "$TB" --rcfile "$LC/shell/bash/bashrc" -i -c "alias | grep -c .; echo \$FROM_LOCAL_SH")" = "0 yes " ]'
expect "L: a person's zsh and bash keep local.sh's alias (zsh: and its suffix alias)" '[ "$(l_env DOTFILES_PERSON=1 zsh -i -c "alias fromlocal; alias -s txt")" = "fromlocal='"'"'echo local'"'"' txt=cat " ] && [ "$(l_env DOTFILES_PERSON=1 "$TB" --rcfile "$LC/shell/bash/bashrc" -i -c "alias fromlocal")" = "alias fromlocal='"'"'echo local'"'"' " ]'

# ---- N: the chosen node first, and no stale node folder, whatever nvm itself or a parent shell left there ----
# `nvm install` and `nvm use` put their own node folder on the PATH; a shell started from another inherits its. When a
# shell places the folder's node (at its start, and after each change of folder in a person's shell), every other
# node folder of nvm's leaves the PATH: only the chosen one stands, and the default's behind everything (D below).
n_left_zsh() { p_zsh 'PATH="$HOME/.nvm/versions/node/v24.9.0/bin:$PATH:$HOME/.nvm/versions/node/v24.12.0/bin"; cd "$HOME/app"; print -rl -- $path | grep "/.nvm/versions/node/" | sed "s#.*/node/##; s#/bin##" | tr "\n" ","; node' 2>/dev/null | tr '\n' ' '; }
n_left_bash() { p_bash 'PATH="$HOME/.nvm/versions/node/v24.9.0/bin:$PATH:$HOME/.nvm/versions/node/v24.12.0/bin"; cd "$HOME/app"; _dots_node_hook; printf "%s\n" "$PATH" | tr ":" "\n" | grep "/.nvm/versions/node/" | sed "s#.*/node/##; s#/bin##" | tr "\n" ","; node' 2>/dev/null | tr '\n' ' '; }
n_child() { env -i HOME="$SH" PATH="$SH/.nvm/versions/node/v24.9.0/bin:$FP:$SH/.nvm/versions/node/v24.12.0/bin" ZDOTDIR="$SH/zdot" DOTFILES_NO_BREW=1 zsh -c 'print -rl -- $path | grep -c "/.nvm/versions/node/"; node' 2>/dev/null | tr '\n' ' '; }
expect "N: entering a .nvmrc folder leaves its node first and the default's folder last, and no other node folder, whatever an earlier nvm use put there (zsh and bash)" '[ "$(n_left_zsh)" = "v24.12.0,v26.0.0,v24.12.0 " ] && [ "$(n_left_bash)" = "v24.12.0,v26.0.0,v24.12.0 " ]'
expect "N: a shell started with node folders in its PATH (a parent's, nvm's) keeps ONE: its own folder's choice" '[ "$(n_child)" = "1 v26.0.0 " ]'

# nvm's node stays FIRST. An interactive zsh places it in its first file; the PATH file, read after, puts other
# folders in front (Homebrew's, cargo's). Where one of them holds a node of its own (a machine whose Homebrew has
# one), that node must not answer in place of the folder's choice.
printf '#!/bin/sh\necho v0.0.0-elsewhere\n' >"$SH/.cargo/bin/node"; chmod +x "$SH/.cargo/bin/node"
n_first() { in_dir "$SH/app" env -i HOME="$SH" TERM=xterm PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" zsh -i -c node 2>/dev/null; p_zsh node 2>/dev/null; a_bash node 2>/dev/null; p_bash node 2>/dev/null; }
expect "N: a node in a folder the PATH file puts in front does not answer in place of nvm's (an agent's zsh in a .nvmrc folder, a person's zsh, both bashes)" '[ "$(n_first | tr "\n" " ")" = "v24.12.0 v26.0.0 v26.0.0 v26.0.0 " ]'
rm -f "$SH/.cargo/bin/node"

# ---- D: a command installed with the default node is found where a .nvmrc picks another node ----
# A command installed globally under nvm's default (deps' npm rows: the hosting service's CLI and the rest) lives in
# the default's bin folder. In a folder whose .nvmrc picks another node, that node comes first and the default's
# folder stays LAST on the PATH: node, npm and npx are the folder's, and a command only the default has is found.
D_TOOL="$N26/dots-default-tool"
printf '#!/bin/sh\necho from-the-default\n' >"$D_TOOL"; chmod +x "$D_TOOL"
d_all() {
  in_dir "$SH/app" env -i HOME="$SH" PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" zsh -c 'node; dots-default-tool' 2>/dev/null
  in_dir "$SH/app" env -i HOME="$SH" TERM=xterm PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" zsh -i -c 'node; dots-default-tool' 2>/dev/null
  in_dir "$SH/app" env -i HOME="$SH" PATH="$FP" "$TB" -c ". \"$REPO/shell/bash/bashrc\"; node; dots-default-tool" 2>/dev/null
  p_zsh 'cd "$HOME/app"; node; dots-default-tool' 2>/dev/null
  p_bash 'cd "$HOME/app"; _dots_node_hook; node; dots-default-tool' 2>/dev/null
}
expect "D: in a .nvmrc folder that picks another node, a command installed with the default is found, behind the folder's node (a zsh script, an agent's zsh, a bash script, a person's zsh and bash)" '[ "$(d_all | tr "\n" " ")" = "v24.12.0 from-the-default v24.12.0 from-the-default v24.12.0 from-the-default v24.12.0 from-the-default v24.12.0 from-the-default " ]'
d_last() { p_zsh 'cd "$HOME/app"; print -r -- ${path[-1]:h:t}' 2>/dev/null; p_bash 'cd "$HOME/app"; _dots_node_hook; d="${PATH##*:}"; d="${d%/bin}"; printf "%s\n" "${d##*/}"' 2>/dev/null; }
expect "D: there the default's folder is the PATH's LAST, so it shadows no other folder's command (zsh and bash)" '[ "$(d_last | tr "\n" " ")" = "v26.0.0 v26.0.0 " ]'
d_back() { p_zsh 'cd "$HOME/app"; cd "$HOME"; print -rl -- $path | grep -c "/.nvm/versions/node/"; node; dots-default-tool' 2>/dev/null | tr '\n' ' '; }
expect "D: back in a folder with no .nvmrc, the default is the one node folder again, first, and the command still runs" '[ "$(d_back)" = "1 v26.0.0 from-the-default " ]'
# A .nvmrc that names the default's own version picks the default: one node folder, never the same one twice. A
# person's zsh globs with MARK_DIRS (options.zsh), so a folder found by a glob must lose its trailing slash first.
mkdir -p "$SH/app26"; echo 26 >"$SH/app26/.nvmrc"
d_same() { p_zsh 'cd "$HOME/app26"; print -rl -- $path | grep "/.nvm/versions/node/" | sed "s#.*/node/##" | tr "\n" ","' 2>/dev/null; p_bash 'cd "$HOME/app26"; _dots_node_hook; printf "%s\n" "$PATH" | tr ":" "\n" | grep "/.nvm/versions/node/" | sed "s#.*/node/##" | tr "\n" ","' 2>/dev/null; }
expect "D: a .nvmrc naming the default's version leaves ONE node folder, written once and plainly (zsh, whose globs mark folders, and bash)" '[ "$(d_same)" = "v26.0.0/bin,v26.0.0/bin," ]'
rm -f "$D_TOOL"

# ---- Z: a zsh that runs a script, or one command (a scheduled job, an ssh command) ----
# It reads zsh's first file only. That file gives it what bash's root file gives a script: the environment, the
# PATH (the home's own bin folder, cargo's, Homebrew's) and node; and, in zsh, node follows the script as it changes
# folder, so a command that goes into a .nvmrc folder does not run the node of the folder it started in.
mkdir -p "$SH/.local/bin"; printf '#!/bin/sh\necho local-tool\n' >"$SH/.local/bin/mytool"; chmod +x "$SH/.local/bin/mytool"
z_cmd() { env -i HOME="$SH" PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" zsh -c "$1" 2>&1 | tr '\n' ' '; }
printf 'mytool\nprint -r -- "$EDITOR"\n' >"$SH/run-tool.zsh"
expect "Z: a zsh command and a zsh script find a tool in the home's own bin folder and have the environment" '[ "$(z_cmd "mytool; print -r -- \$EDITOR")" = "local-tool nvim " ] && [ "$(env -i HOME="$SH" PATH="$FP" DOTFILES_NO_BREW=1 ZDOTDIR="$SH/zdot" zsh "$SH/run-tool.zsh" 2>&1 | tr "\n" " ")" = "local-tool nvim " ]'
expect "Z: such a zsh still has no alias, no person's option and none of a person's exports" '[ "$(z_cmd "alias | grep -cvE \"^(run-help|which-command)=\"; [[ -o noclobber ]] && print on || print off; print -r -- \${MANPAGER:-none}")" = "0 off none " ]'
expect "Z: a zsh command that changes folder runs the node of the folder it is in (into a .nvmrc folder: 24; out again: the default)" '[ "$(z_cmd "node; cd \"\$HOME/app\"; node; cd \"\$HOME\"; node")" = "v26.0.0 v24.12.0 v26.0.0 " ]'
expect "Z: no folder stands twice in such a zsh's PATH, even when it is started from another" '[ "$(z_cmd "zsh -c \"print -rl -- \\\$path\" | sort | uniq -d | grep -c .")" = "0 " ]'
rm -f "$SH/.local/bin/mytool" "$SH/run-tool.zsh"

# ---- C: a tool's cached start code follows the tool: moved, or replaced, whatever the file's date ----
# The made-up zoxide's start code names the file that made it, as starship's real one does (its init holds its own
# absolute path): a cache made by an old copy then runs a program that is no longer there.
cat >"$T/zoxide-fake" <<'EOF'
#!/bin/sh
echo "$*" >>"$HOME/zoxide-runs"
echo "_DOTS_Z='$0'"
EOF
z_from() { p_zsh 'print -r -- "$_DOTS_Z"' 2>/dev/null; p_bash 'printf "%s\n" "$_DOTS_Z"' 2>/dev/null; }
z_runs() { grep -c . "$SH/zoxide-runs" 2>/dev/null || true; }
rm -f "$SH/zoxide-runs" "$SH/.cache/dotfiles/zoxide."*
cp "$T/zoxide-fake" "$SB/zoxide"; chmod +x "$SB/zoxide"
z1="$(z_from | sort -u)"; zr1="$(z_runs)"; z_from >/dev/null; zr2="$(z_runs)"
expect "C: an unchanged tool keeps its cache: its start code runs once per shell, then never again" '[ "$z1" = "$SB/zoxide" ] && [ "$zr1" = 2 ] && [ "$zr2" = 2 ]'
mkdir -p "$SH/.local/bin"; cp "$T/zoxide-fake" "$SH/.local/bin/zoxide"; chmod +x "$SH/.local/bin/zoxide"; touch -t 202001010000 "$SH/.local/bin/zoxide"
z2="$(z_from | sort -u)"
expect "C: the tool found in another folder now, with an OLDER date than the cache: the cache is made again from it" '[ "$z2" = "$SH/.local/bin/zoxide" ]'
mv "$SH/.local/bin/zoxide" "$SH/.cargo/bin/zoxide"
z3="$(z_from | sort -u)"
expect "C: the same file moved with mv (its size and date kept): the cache is made again from its new place" '[ "$z3" = "$SH/.cargo/bin/zoxide" ]'
zr3="$(z_runs)"; { cat "$T/zoxide-fake"; echo '# a newer release'; } >"$SH/.cargo/bin/zoxide"; touch -t 201901010000 "$SH/.cargo/bin/zoxide"
z_from >/dev/null; zr4="$(z_runs)"
expect "C: the file replaced in place by one with an OLDER date (a Homebrew bottle keeps its build's date): made again" '[ "$zr4" = $((zr3 + 2)) ]'
printf '#!/bin/sh\necho "$*" >>"$HOME/zoxide-runs"\n' >"$SH/.cargo/bin/zoxide"; touch -t 201801010000 "$SH/.cargo/bin/zoxide"
z5="$(z_from | tr -d '\n')"
expect "C: a tool whose start code is now empty (a failing init) leaves no cache: the old code is not served again" '[ -z "$z5" ] && [ ! -e "$SH/.cache/dotfiles/zoxide.zsh" ] && [ ! -e "$SH/.cache/dotfiles/zoxide.bash" ]'
rm -f "$SB/zoxide" "$SH/.cargo/bin/zoxide" "$SH/zoxide-runs" "$SH/.cache/dotfiles/zoxide."*

# ---- G: key bindings only where there is a line editor (fzf's and atuin's start code needs one) ----
# (bash itself says one line when it starts interactive with no terminal, and bash 4 and later a second one before
# it, "cannot set terminal process group": both are bash's own, not these files'.)
# zsh -i -c with no terminal has no line editor: fzf's start code then prints "can't change option: zle", and in
# bash its `bind` lines print the terminal's meta-key escape. A person at a terminal has one.
printf '#!/bin/sh\necho "_DOTS_FZF=1"\n' >"$SB/fzf"; printf '#!/bin/sh\necho "_DOTS_ATUIN=1"\n' >"$SB/atuin"; chmod +x "$SB/fzf" "$SB/atuin"
rm -f "$SH/.cache/dotfiles/fzf."* "$SH/.cache/dotfiles/atuin."*
g_tty_zsh() { in_tty env -i HOME="$SH" TERM=xterm PATH="$FP" ZDOTDIR="$SH/zdot" DOTFILES_PERSON=1 DOTFILES_NO_BREW=1 zsh -i -c "$1" 2>/dev/null | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g' | tail -1 | tr -d '[:space:]'; }
g_tty_bash() { in_tty env -i HOME="$SH" TERM=xterm PATH="$FP" DOTFILES_PERSON=1 DOTFILES_NO_BREW=1 "$TB" --rcfile "$REPO/shell/bash/bashrc" -i -c "$1" 2>/dev/null | sed 's/\x1b\[[?0-9;]*[a-zA-Z]//g' | tail -1 | tr -d '[:space:]'; }
expect "G: a person's zsh with no line editor (zsh -i -c, no terminal) reads neither fzf's nor atuin's key bindings" '[ -z "$(p_zsh "print -r -- \$_DOTS_FZF\$_DOTS_ATUIN" 2>/dev/null)" ]'
expect "G: a person's zsh at a terminal reads both" '[ "$(g_tty_zsh "print -r -- \$_DOTS_FZF\$_DOTS_ATUIN")" = 11 ]'
expect "G: a person's bash with no terminal does not read fzf's key bindings; at a terminal it does" '[ -z "$(p_bash "printf %s \"\$_DOTS_FZF\"" 2>/dev/null)" ] && [ "$(g_tty_bash "printf %s \$_DOTS_FZF")" = 1 ]'
expect "G: with fzf installed, a person's zsh and bash with no terminal start with nothing on stderr or stdout" '[ -z "$(p_zsh "true" 2>&1)" ] && [ -z "$(p_bash "true" 2>&1 | grep -v -E "no job control in this shell|cannot set terminal process group")" ]'
rm -f "$SB/fzf" "$SB/atuin" "$SH/.cache/dotfiles/fzf."* "$SH/.cache/dotfiles/atuin."*

# ---- every shell file of this case parses in both shells ----
expect "the shells' files parse (bash 3.2 for the shared ones, zsh for all)" '( for f in "$REPO"/shell/shared/*.sh "$REPO"/shell/bash/*.sh "$REPO/shell/bash/bashrc"; do "$TB" -n "$f" || exit 1; done; for f in "$REPO"/shell/shared/*.sh "$REPO"/shell/zsh/*.zsh "$REPO/shell/zsh/zshrc"; do zsh -n "$f" || exit 1; done )'

cd "$REPO" || true
if [ "${_shells_alone:-}" = 1 ]; then
  echo "RESULT: $ok passed, $bad failed"
  [ "$bad" = 0 ]
fi

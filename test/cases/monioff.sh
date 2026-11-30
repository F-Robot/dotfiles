# test/cases/monioff.sh: monioff, every screen to sleep at once, in a person's zsh and bash. Sourced by test/run.sh,
# which gives it $REPO, $T, $BARE, expect and has. A made-up home and stand-ins only: the stand-ins of pmset and xset
# write down what they were asked and touch no screen, no PATH here holds the system's own pmset or xset, and each
# shell runs monioff only after the guard below has read monioff's own definition and found the stand-in's way in it.
# (PowerShell's monioff: test/powershell/profile.Tests.ps1.)
CASE_EXPECT=5
MO="$T/monioff"; mkdir -p "$MO/zdot" "$MO/pmset-bin" "$MO/xset-bin" "$MO/outside-bin" "$MO/system-bin"
printf 'source "%s/shell/zsh/zshenv"\n' "$REPO" >"$MO/zdot/.zshenv"
printf 'source "%s/shell/zsh/zshrc"\n' "$REPO" >"$MO/zdot/.zshrc"
printf '#!/bin/sh\nprintf "pmset %%s\\n" "$*" >>"$HOME/monioff-got"\n' >"$MO/pmset-bin/pmset"
printf '#!/bin/sh\nprintf "xset %%s\\n" "$*" >>"$HOME/monioff-got"\n' >"$MO/xset-bin/xset"
# A second stand-in, never on a PATH: it stands for a program a definition names by its full path.
printf '#!/bin/sh\nprintf "outside %%s\\n" "$*" >>"$HOME/monioff-outside"\n' >"$MO/outside-bin/pmset"
chmod +x "$MO/pmset-bin/pmset" "$MO/xset-bin/xset" "$MO/outside-bin/pmset"
# The system's own programs without pmset and xset (macOS keeps pmset in /usr/bin; a Linux may have xset there):
# a folder of links to every program of /usr/bin and /bin but those two.
ln -s /usr/bin/* "$MO/system-bin"/ 2>/dev/null
for mo_f in /bin/*; do [ -e "$MO/system-bin/${mo_f##*/}" ] || ln -s "$mo_f" "$MO/system-bin/"; done
rm -f "$MO/system-bin/pmset" "$MO/system-bin/xset"
MO_NONE="$MO/system-bin:/usr/sbin:/sbin"
# The guard, read by the shell under test. mo_safe <stand-in> is true only when monioff is an alias whose definition
# is one bare program name that resolves to that stand-in, then plain words: no path, no second command, no program
# started through another. So an edit that names the system's own pmset by its path is refused before anything runs.
cat >"$MO/guard.sh" <<'EOF'
mo_safe() {
  mo_nl='
'
  if [ -n "${ZSH_VERSION:-}" ]; then
    mo_d="${aliases[monioff]-}"
  else
    mo_d="$(alias monioff 2>/dev/null)"; mo_d="${mo_d#alias monioff=}"; mo_d="${mo_d#\'}"; mo_d="${mo_d%\'}"
  fi
  case "$mo_d" in '' | */* | *"$mo_nl"* | *[\;\&\|\$\`\(\)\<\>\\\"\'\{\}\*\?]*) return 1 ;; esac
  [ "$(command -v "${mo_d%% *}")" = "$1" ]
}
EOF
# mo_zsh / mo_bash <PATH> <command>: a person's shell from the made-up home on that PATH (Homebrew's folders left out).
mo_zsh() { env -i HOME="$MO" TERM=xterm-256color PATH="$1" DOTFILES_NO_BREW=1 ZDOTDIR="$MO/zdot" DOTFILES_PERSON=1 zsh -i -c "$2"; }
mo_bash() { env -i HOME="$MO" TERM=xterm-256color PATH="$1" DOTFILES_NO_BREW=1 DOTFILES_PERSON=1 "${DOTFILES_TEST_BASH:-/bin/bash}" --rcfile "$REPO/shell/bash/bashrc" -i -c "$2"; }
mo_got() { cat "$MO/monioff-got" 2>/dev/null | tr "\n" ";"; }

# The guard itself: each definition is set by hand and judged; monioff is never run here.
mo_try='. "$HOME/guard.sh"
for mo_def in "$HOME/outside-bin/pmset displaysleepnow" "pmset displaysleepnow; $HOME/outside-bin/pmset displaysleepnow" "command pmset displaysleepnow" "env pmset displaysleepnow" "pmset displaysleepnow"; do
  alias monioff="$mo_def"
  if mo_safe "$HOME/pmset-bin/pmset"; then printf "run;"; else printf "refused;"; fi
done'
rm -f "$MO/monioff-outside"
expect "monioff's run guard refuses a definition that leaves the stand-in (a full path, a second command, a program run through another) and accepts the repository's own (zsh and bash)" \
  '[ "$(mo_zsh "$MO/pmset-bin:$MO_NONE" "$mo_try" 2>/dev/null)" = "refused;refused;refused;refused;run;" ] && [ "$(mo_bash "$MO/pmset-bin:$MO_NONE" "$mo_try" 2>/dev/null)" = "refused;refused;refused;refused;run;" ] && [ ! -e "$MO/monioff-outside" ]'

rm -f "$MO/monioff-got"
mo_run='. "$HOME/guard.sh" && mo_safe "$HOME/pmset-bin/pmset" && monioff'
mo_zsh "$MO/pmset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1; mo_bash "$MO/pmset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1
expect "monioff: where pmset is (macOS), zsh's and bash's monioff ask it to put the screens to sleep now" \
  '[ "$(mo_got)" = "pmset displaysleepnow;pmset displaysleepnow;" ]'

rm -f "$MO/monioff-got"
mo_run='. "$HOME/guard.sh" && mo_safe "$HOME/xset-bin/xset" && [ -z "$(command -v pmset)" ] && monioff'
mo_zsh "$MO/xset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1; mo_bash "$MO/xset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1
expect "monioff: where xset is and pmset is not (Linux with X11), both shells' monioff ask xset to force the screens off" \
  '[ "$(mo_got)" = "xset dpms force off;xset dpms force off;" ]'

# Both on the PATH, as on a Mac with XQuartz (its xset folder is on the PATH): pmset, the Mac's own way, is the one.
rm -f "$MO/monioff-got"
mo_run='. "$HOME/guard.sh" && mo_safe "$HOME/pmset-bin/pmset" && [ "$(command -v xset)" = "$HOME/xset-bin/xset" ] && monioff'
mo_zsh "$MO/xset-bin:$MO/pmset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1; mo_bash "$MO/xset-bin:$MO/pmset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1
expect "monioff: where both pmset and xset are (a Mac with XQuartz), both shells take pmset, whatever the PATH's order" \
  '[ "$(mo_got)" = "pmset displaysleepnow;pmset displaysleepnow;" ]'

expect "monioff: where neither pmset nor xset is, neither shell makes the name (and both made their other names)" \
  '[ "$(mo_zsh "$MO_NONE" "whence -w mkcd monioff" 2>/dev/null | tr "\n" ";")" = "mkcd: function;monioff: none;" ] && [ "$(mo_bash "$MO_NONE" "type -t mkcd; type -t monioff; echo end" 2>/dev/null | tr "\n" ";")" = "function;end;" ]'

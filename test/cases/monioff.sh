# test/cases/monioff.sh: monioff, every screen to sleep at once, in a person's zsh and bash. Sourced by test/run.sh,
# which gives it $REPO, $T, $BARE, expect and has. A made-up home and stand-ins only: the stand-ins of pmset and xset
# write down what they were asked and touch no screen, no PATH here holds the system's own pmset or xset, and each
# shell runs monioff only after it has said that the program it would run is the stand-in. (PowerShell's monioff:
# test/powershell/profile.Tests.ps1.)
CASE_EXPECT=3
MO="$T/monioff"; mkdir -p "$MO/zdot" "$MO/pmset-bin" "$MO/xset-bin" "$MO/system-bin"
printf 'source "%s/shell/zsh/zshenv"\n' "$REPO" >"$MO/zdot/.zshenv"
printf 'source "%s/shell/zsh/zshrc"\n' "$REPO" >"$MO/zdot/.zshrc"
printf '#!/bin/sh\nprintf "pmset %%s\\n" "$*" >>"$HOME/monioff-got"\n' >"$MO/pmset-bin/pmset"
printf '#!/bin/sh\nprintf "xset %%s\\n" "$*" >>"$HOME/monioff-got"\n' >"$MO/xset-bin/xset"
chmod +x "$MO/pmset-bin/pmset" "$MO/xset-bin/xset"
# The system's own programs without pmset and xset (macOS keeps pmset in /usr/bin; a Linux may have xset there):
# a folder of links to every program of /usr/bin and /bin but those two.
ln -s /usr/bin/* "$MO/system-bin"/ 2>/dev/null
for mo_f in /bin/*; do [ -e "$MO/system-bin/${mo_f##*/}" ] || ln -s "$mo_f" "$MO/system-bin/"; done
rm -f "$MO/system-bin/pmset" "$MO/system-bin/xset"
MO_NONE="$MO/system-bin:/usr/sbin:/sbin"
# mo_zsh / mo_bash <PATH> <command>: a person's shell from the made-up home on that PATH (Homebrew's folders left out).
mo_zsh() { env -i HOME="$MO" TERM=xterm-256color PATH="$1" DOTFILES_NO_BREW=1 ZDOTDIR="$MO/zdot" DOTFILES_PERSON=1 zsh -i -c "$2"; }
mo_bash() { env -i HOME="$MO" TERM=xterm-256color PATH="$1" DOTFILES_NO_BREW=1 DOTFILES_PERSON=1 "${DOTFILES_TEST_BASH:-/bin/bash}" --rcfile "$REPO/shell/bash/bashrc" -i -c "$2"; }

rm -f "$MO/monioff-got"
mo_run='[ "$(command -v pmset)" = "$HOME/pmset-bin/pmset" ] && monioff'
mo_zsh "$MO/pmset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1; mo_bash "$MO/pmset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1
expect "monioff: where pmset is (macOS), zsh's and bash's monioff ask it to put the screens to sleep now" \
  '[ "$(cat "$MO/monioff-got" 2>/dev/null | tr "\n" ";")" = "pmset displaysleepnow;pmset displaysleepnow;" ]'

rm -f "$MO/monioff-got"
mo_run='[ "$(command -v xset)" = "$HOME/xset-bin/xset" ] && [ -z "$(command -v pmset)" ] && monioff'
mo_zsh "$MO/xset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1; mo_bash "$MO/xset-bin:$MO_NONE" "$mo_run" >/dev/null 2>&1
expect "monioff: where xset is and pmset is not (Linux with X11), both shells' monioff ask xset to force the screens off" \
  '[ "$(cat "$MO/monioff-got" 2>/dev/null | tr "\n" ";")" = "xset dpms force off;xset dpms force off;" ]'

expect "monioff: where neither pmset nor xset is, neither shell makes the name (and both made their other names)" \
  '[ "$(mo_zsh "$MO_NONE" "whence -w mkcd monioff" 2>/dev/null | tr "\n" ";")" = "mkcd: function;monioff: none;" ] && [ "$(mo_bash "$MO_NONE" "type -t mkcd; type -t monioff; echo end" 2>/dev/null | tr "\n" ";")" = "function;end;" ]'

#!/usr/bin/env bash
# test/run.sh: proves this repository in MADE-UP home folders. Nothing of the real home folder is read or
# changed, no window is opened, nothing is installed, nothing is fetched from the network.
#
#   test/run.sh            runs everything; ends with RESULT and exit 0 only if every check passed
#   test/run.sh --keep     leaves the made-up home folders in place to be read (their path is printed)
#
# What it proves:
#   1. every shell file parses (bash 3.2 and zsh);
#   2. install/link: --check changes nothing; a file, a folder or a LINK in the way is moved aside, never deleted;
#      a second run changes nothing; a home that starts with links where a real one has them is, after a run and
#      its --undo, the same byte for byte and link for link; a stub with a line added is never lost;
#   3. bash and zsh both start from the made-up home with no error line, on a bare PATH;
#   4. both shells hold the SAME shared aliases and the SAME shared exports;
#   5. no file of the repository (one git tracks, or one it would add: an untracked file that is not ignored)
#      holds a path of a machine, a secret pattern or an email address (and the patterns catch planted samples);
#   6. the one dependency list is well formed and both scripts can do everything it asks of them;
#   7. the session launcher, with a fake kitty and a fake CLI: ids made once and reused, the panes placed,
#      a second window refused, no start without a terminal, each team its own number, a record looked for where
#      it is and never by a pattern made of the home folder's path.
#   8. every case file under test/cases/ (one per piece of work) runs exactly the checks it declares.
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
EXPECT=69      # how many checks must run and pass: a check that vanishes is a failure
KEEP=0; [ "${1:-}" = --keep ] && KEEP=1
T="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-test.XXXXXX")"; T="$(cd "$T" && pwd -P)"
H="$T/home"; mkdir -p "$H"
ok=0; bad=0
pass() { ok=$((ok+1)); echo "TEST OK   $*"; }
fail() { bad=$((bad+1)); echo "TEST FAIL $*"; }
expect() { if eval "$2"; then pass "$1"; else fail "$1"; fi; }
has() { grep -qE -- "$1" "$2"; }
BARE=/usr/bin:/bin:/usr/sbin:/sbin
files() { git -C "$REPO" ls-files -co --exclude-standard; }      # what git tracks AND what it would add (untracked, not ignored)
lnk() { bash "$REPO/install/link" --no-plugins "$@"; }
# snapshot <folder>: every folder, every file by its checksum and every link by its target, in one sorted list
snapshot() {
  (cd "$1" && { find . -type d | sed 's/^/D /'
     find . -type l | while IFS= read -r p; do printf 'L %s -> %s\n' "$p" "$(readlink "$p")"; done
     find . -type f | while IFS= read -r p; do printf 'F %s %s\n' "$p" "$(shasum -a 256 "$p" | cut -c1-64)"; done; } | LC_ALL=C sort)
}
aside_count() { find "$1" "$1/.config" -maxdepth 1 -name '*.before-dotfiles-*' 2>/dev/null | wc -l | tr -d ' '; }

# ---- 1. every shell file parses ----
n=0; e=0
for f in "$REPO"/shell/shared/*.sh "$REPO"/shell/bash/*.sh "$REPO/shell/bash/bashrc" "$REPO/install/link" "$REPO/install/terminal-and-editor" "$REPO/deps/dependencies-debian.bash" "$REPO/test/run.sh"; do
  n=$((n+1)); /bin/bash -n "$f" 2>>"$T/syntax.err" || e=$((e+1)); done
for f in "$REPO"/shell/shared/*.sh "$REPO"/shell/zsh/*.zsh "$REPO/shell/zsh/zshrc" "$REPO/shell/zsh/zshenv" "$REPO/deps/dependencies-macos.zsh" "$REPO/bin/team"; do
  n=$((n+1)); zsh -n "$f" 2>>"$T/syntax.err" || e=$((e+1)); done
expect "every shell file parses ($n files; the shared ones in both shells)" '[ "$e" = 0 ]'

# ---- 2. install/link ----
echo "export OLD_HOME_LINE=1" >"$H/.zshrc"; mkdir -p "$H/.config/kitty"; echo "old" >"$H/.config/kitty/kitty.conf"; ln -s "$T/gone/.config/bash" "$H/.config/bash"
lnk --home "$H" --check >"$T/link-check.out" 2>&1
expect "install/link --check says what it would do and changes nothing" 'has "^WOULD  write ~/.zshrc" "$T/link-check.out" && has "Nothing was changed" "$T/link-check.out" && [ "$(cat "$H/.zshrc")" = "export OLD_HOME_LINE=1" ] && [ ! -e "$H/.bashrc" ] && [ ! -L "$H/.config/kitty" ] && [ ! -e "$H/.local" ]'
lnk --home "$H" >"$T/link.out" 2>&1
expect "the start files are stubs that read the repository" 'has "shell/zsh/zshrc" "$H/.zshrc" && has "shell/zsh/zshenv" "$H/.zshenv" && has "shell/bash/bashrc" "$H/.bashrc" && [ -f "$H/.bash_profile" ] && [ -f "$H/.profile" ] && [ "$(wc -l <"$H/.zshrc" | tr -d " ")" = 2 ]'
expect "what was in the way is moved aside, never deleted (the old .zshrc, the old kitty folder)" '[ "$(cat "$H"/.zshrc.before-dotfiles-*)" = "export OLD_HOME_LINE=1" ] && [ "$(cat "$H"/.config/kitty.before-dotfiles-*/kitty.conf)" = "old" ]'
expect "the configuration folders and the launcher are links into the repository" '[ "$(readlink "$H/.config/kitty")" = "$REPO/config/kitty" ] && [ "$(readlink "$H/.config/nvim")" = "$REPO/config/nvim" ] && [ "$(readlink "$H/.config/git")" = "$REPO/config/git" ] && [ "$(readlink "$H/.config/starship.toml")" = "$REPO/config/starship.toml" ] && [ "$(readlink "$H/.local/bin/team")" = "$REPO/bin/team" ]'
expect "a dead link of the old layout is moved aside as a link, not removed" '[ ! -L "$H/.config/bash" ] && [ "$(readlink "$H"/.config/bash.before-dotfiles-*)" = "$T/gone/.config/bash" ]'
expect "the run wrote its steps down in the home folder" '[ "$(ls "$H"/.local/state/dotfiles/link-*.tsv | wc -l | tr -d " ")" = 1 ] && has "^moved	$H/.zshrc	" "$H"/.local/state/dotfiles/link-*.tsv && has "^link	$H/.config/kitty	$REPO/config/kitty$" "$H"/.local/state/dotfiles/link-*.tsv'
lnk --home "$H" >"$T/link-again.out" 2>&1
expect "a second run changes nothing and writes no second record" 'has "SUMMARY: 0 change" "$T/link-again.out" && [ "$(ls -d "$H"/.zshrc.before-dotfiles-* | wc -l | tr -d " ")" = 1 ] && [ "$(ls "$H"/.local/state/dotfiles/link-*.tsv | wc -l | tr -d " ")" = 1 ]'

# A home that STARTS WITH LINKS where a real one has them (kitty, nvim, starship.toml into an older repository),
# a link to elsewhere, a dead link, start files with lines of their own, a folder in the way.
H4="$T/home4"; OLDREPO="$T/old-dotfiles"; mkdir -p "$H4/.config/git" "$OLDREPO/.config/kitty" "$OLDREPO/.config/nvim" "$T/elsewhere/less"
echo kitty-old >"$OLDREPO/.config/kitty/kitty.conf"; echo nvim-old >"$OLDREPO/.config/nvim/init.lua"; echo star-old >"$OLDREPO/starship.toml"; echo less-old >"$T/elsewhere/less/lesskey"
ln -s "$OLDREPO/.config/kitty" "$H4/.config/kitty"; ln -s "$OLDREPO/.config/nvim" "$H4/.config/nvim"; ln -s "$OLDREPO/starship.toml" "$H4/.config/starship.toml"
ln -s "$T/elsewhere/less" "$H4/.config/less"; ln -s "$T/gone/bash" "$H4/.config/bash"
printf 'source ~/.config/zsh/.zshrc\nexport A_LINE_OF_HIS=kept\n' >"$H4/.zshrc"; echo '. "$HOME/.cargo/env"' >"$H4/.zshenv"; printf '[core]\n\tpager = less\n' >"$H4/.config/git/config"
snapshot "$H4" >"$T/h4.before"
lnk --home "$H4" >"$T/h4-link.out" 2>&1; snapshot "$H4" >"$T/h4.linked"
expect "links in the way are moved aside AS LINKS (kitty, nvim, starship.toml, a link to elsewhere, a dead one)" '[ "$(readlink "$H4"/.config/kitty.before-dotfiles-*)" = "$OLDREPO/.config/kitty" ] && [ "$(readlink "$H4"/.config/nvim.before-dotfiles-*)" = "$OLDREPO/.config/nvim" ] && [ "$(readlink "$H4"/.config/starship.toml.before-dotfiles-*)" = "$OLDREPO/starship.toml" ] && [ "$(readlink "$H4"/.config/less.before-dotfiles-*)" = "$T/elsewhere/less" ] && [ "$(readlink "$H4"/.config/bash.before-dotfiles-*)" = "$T/gone/bash" ] && [ "$(readlink "$H4/.config/kitty")" = "$REPO/config/kitty" ]'
lnk --home "$H4" --undo --check >"$T/h4-undo-check.out" 2>&1; snapshot "$H4" >"$T/h4.linked2"
expect "--undo --check says what it would reverse (each link removed, each thing put back, nothing skipped) and changes nothing" 'has "^WOULD  remove the link ~/.config/kitty " "$T/h4-undo-check.out" && has "^WOULD  put ~/.config/kitty back" "$T/h4-undo-check.out" && has "^WOULD  put ~/.zshrc back" "$T/h4-undo-check.out" && ! has "^SKIP" "$T/h4-undo-check.out" && cmp -s "$T/h4.linked" "$T/h4.linked2"'
lnk --home "$H4" --undo >"$T/h4-undo.out" 2>&1; snapshot "$H4" >"$T/h4.after"
expect "a home that starts with links: after a run and its --undo it is the same, byte for byte and link for link" 'cmp -s "$T/h4.before" "$T/h4.after" && ! cmp -s "$T/h4.before" "$T/h4.linked" && [ "$(wc -l <"$T/h4.before" | tr -d " ")" -ge 10 ]'
expect "the old repository the links pointed into was never touched" '[ "$(cat "$OLDREPO/.config/kitty/kitty.conf")" = kitty-old ] && [ "$(cat "$OLDREPO/starship.toml")" = star-old ] && [ "$(cat "$T/elsewhere/less/lesskey")" = less-old ]'
lnk --home "$H4" --undo >"$T/h4-undo-again.out" 2>&1
expect "an --undo with no run recorded says so and changes nothing" 'has "nothing to undo" "$T/h4-undo-again.out" && snapshot "$H4" | cmp -s - "$T/h4.before"'

# A stub with a line added under it is no longer the script's own: it is never rewritten and never removed.
H5="$T/home5"; mkdir -p "$H5"; printf '%s\n%s\n%s\n' "# made by the dotfiles' install/link: edit the repository, not this file" 'source "/another/copy/shell/zsh/zshrc"' 'export ADDED_BY_AN_INSTALLER=1' >"$H5/.zshrc"
lnk --home "$H5" >"$T/h5.out" 2>&1
expect "a stub with a line added is moved aside WHOLE at a re-point, and said" 'has "ADDED_BY_AN_INSTALLER=1" "$H5"/.zshrc.before-dotfiles-* && has "is a stub with lines added under it" "$T/h5.out" && [ "$(wc -l <"$H5/.zshrc" | tr -d " ")" = 2 ] && has "$REPO/shell/zsh/zshrc" "$H5/.zshrc"'
H6="$T/home6"; mkdir -p "$H6"; echo "export BEFORE=1" >"$H6/.zshrc"
lnk --home "$H6" >/dev/null 2>&1; echo 'export ADDED_AFTER_THE_SWITCH=1' >>"$H6/.zshrc"; rm "$H6/.config/less"; ln -s "$T/elsewhere/less" "$H6/.config/less"
lnk --home "$H6" --undo >"$T/h6-undo.out" 2>&1
expect "--undo after he added a line to a stub and pointed a link elsewhere: the changed stub is moved beside and the old file is back; his link stays where he pointed it; nothing is removed" '[ "$(cat "$H6/.zshrc")" = "export BEFORE=1" ] && has "ADDED_AFTER_THE_SWITCH=1" "$H6"/.zshrc.after-dotfiles-* && [ "$(readlink "$H6/.config/less")" = "$T/elsewhere/less" ] && has "move ~/.zshrc beside as" "$T/h6-undo.out" && [ ! -e "$H6/.bashrc" ]'
H3="$T/home3"; mkdir -p "$H3"; printf '%s\n%s\n' "# made by the dotfiles' install/link: edit the repository, not this file" 'source "/another/copy/shell/zsh/zshrc"' >"$H3/.zshrc"
lnk --home "$H3" >"$T/repoint.out" 2>&1
expect "a stub that is exactly its two lines, written for another copy, is pointed at this one in place" 'has "point ~/.zshrc at this copy" "$T/repoint.out" && has "$REPO/shell/zsh/zshrc" "$H3/.zshrc" && [ -z "$(ls -d "$H3"/.zshrc.before-dotfiles-* 2>/dev/null)" ]'

# The switch-over as the README has it: a run from one copy of the repository, then a run from another copy.
H7="$T/home7"; mkdir -p "$H7/.config"; ln -s "$OLDREPO/.config/kitty" "$H7/.config/kitty"; echo "export MINE=1" >"$H7/.zshrc"; snapshot "$H7" >"$T/h7.before"
cp -R "$REPO" "$T/copy2"
lnk --home "$H7" >/dev/null 2>&1; a1="$(aside_count "$H7")"; sleep 1
bash "$T/copy2/install/link" --no-plugins --home "$H7" >"$T/h7-second.out" 2>&1
expect "a run from another copy of the repository points the stubs and the links at it in place, moving nothing more aside" '[ "$(aside_count "$H7")" = "$a1" ] && has "$T/copy2/shell/zsh/zshrc" "$H7/.zshrc" && [ "$(readlink "$H7/.config/kitty")" = "$T/copy2/config/kitty" ] && has "point the link ~/.config/kitty at this copy" "$T/h7-second.out"'
bash "$T/copy2/install/link" --no-plugins --home "$H7" --undo --check >"$T/h7-undo-check.out" 2>&1
expect "--undo --check with two runs recorded shows the newest and names the earlier one; it changes nothing" 'has "^WOULD  point the link ~/.config/kitty back at $REPO/config/kitty" "$T/h7-undo-check.out" && has "^then the run of .* would be reversed too" "$T/h7-undo-check.out" && [ "$(readlink "$H7/.config/kitty")" = "$T/copy2/config/kitty" ]'
bash "$T/copy2/install/link" --no-plugins --home "$H7" --undo >"$T/h7-undo.out" 2>&1
expect "ONE --undo reverses both runs: the home folder is back at its start, byte for byte and link for link" 'has "SUMMARY: 2 run\(s\) reversed" "$T/h7-undo.out" && snapshot "$H7" | cmp -s - "$T/h7.before"'
if [ ! -e "$REPO/zz-left-over-by-the-test" ]; then
  : >"$REPO/zz-left-over-by-the-test"; lnk --home "$H3" --check >"$T/leftover.out" 2>&1; rm -f "$REPO/zz-left-over-by-the-test"
fi
expect "install/link names a file that lies in the repository's folder and git does not track" 'has "^NOTE   zz-left-over-by-the-test lies in the repository.s folder and git does not track it" "$T/leftover.out"'
expect "kitty reads the splits layout the launcher needs, and its ten include files are there" 'has "^enabled_layouts splits,stack" "$REPO/config/kitty/config/window.conf" && [ "$(grep -c "^include " "$REPO/config/kitty/kitty.conf")" = 10 ] && ( for i in $(sed -n "s#^include \./##p" "$REPO/config/kitty/kitty.conf"); do [ -f "$REPO/config/kitty/$i" ] || exit 1; done )'

# ---- 3. both shells start clean ----
# DOTFILES_PERSON=1: these shells stand for a PERSON at a terminal (they have none here), so they get what a person
# gets: the aliases, the options, the completion. The guard itself, which keeps all that from an agent, is tested
# apart (test/cases), with and without a terminal.
run_zsh() { env -i HOME="$H" TERM=xterm-256color PATH="$BARE" DOTFILES_PERSON=1 zsh -i -c "$1"; }
run_bash() { env -i HOME="$H" TERM=xterm-256color PATH="$BARE" DOTFILES_PERSON=1 /bin/bash -i -c "$1"; }
mkdir -p "$H/.local/share/cargo/bin"                                                              # an older Rust home, as some machines have
mkdir -p "$H/.nvm"; echo 'NVM_COMPLETION_SAW=${#_comps[@]}' >"$H/.nvm/bash_completion"     # stands in for nvm's own completion file
mkdir -p "$H/.bun"; printf '%s\n' '_made_up_bun() { :; }' 'compdef _made_up_bun bun' >"$H/.bun/_bun"                     # stands in for bun's: it calls compdef, as the real one does
run_zsh 'print started' >"$T/zsh.out" 2>"$T/zsh.err"
expect "zsh starts from the made-up home with no error line" 'has "^started$" "$T/zsh.out" && [ ! -s "$T/zsh.err" ]'
run_bash 'echo started' >"$T/bash.out" 2>"$T/bash.err.all"; grep -v 'no job control in this shell' "$T/bash.err.all" >"$T/bash.err" || true
expect "bash starts from the made-up home with no error line (bash $(/bin/bash -c 'echo $BASH_VERSION'))" 'has "^started$" "$T/bash.out" && [ ! -s "$T/bash.err" ]'
expect "each shell found the repository by itself" '[ "$(run_zsh "print -r -- \$DOTFILES" 2>/dev/null)" = "$REPO" ] && [ "$(run_bash "echo \$DOTFILES" 2>/dev/null)" = "$REPO" ]'
echo 'export FROM_LOCAL=yes' >"$T/local.sh"
if [ ! -e "$REPO/local.sh" ]; then
  cp "$T/local.sh" "$REPO/local.sh"
  expect "both shells read the untracked local.sh last, and git does not see it" '[ "$(run_zsh "print \$FROM_LOCAL" 2>/dev/null)" = yes ] && [ "$(run_bash "echo \$FROM_LOCAL" 2>/dev/null)" = yes ] && [ -z "$(git -C "$REPO" status --porcelain -- local.sh)" ]'
  rm -f "$REPO/local.sh"
else
  expect "git does not see the local.sh that is here (it is this machine's: not touched by the test)" '[ -z "$(git -C "$REPO" status --porcelain -- local.sh)" ]'
fi
expect "a bash that runs a script gets the environment and the PATH, and no alias" '[ "$(env -i HOME="$H" PATH="$BARE" /bin/bash -c ". \"$H/.bashrc\"; echo \$EDITOR; alias | wc -l" 2>/dev/null | tr -d " \n")" = nvim0 ]'
expect "bun's completion file is read after the completion system has started: it registers, and no start prints an error" '[ "$(run_zsh "print -r -- \${_comps[bun]:-none}" 2>/dev/null)" = _made_up_bun ] && [ ! -s "$T/zsh.err" ]'
expect "the helper that asks whether a command exists has a name no completion package takes away" '[ "$(run_zsh "whence -w has_cmd" 2>/dev/null)" = "has_cmd: function" ] && [ "$(run_bash "type -t has_cmd" 2>/dev/null)" = function ] && ! run_zsh "whence -w have" 2>/dev/null | grep -q function && [ -z "$(run_bash "type -t have" 2>/dev/null)" ]'
expect "less is told where its key file is, as written (it reads the source itself); an older Rust folder is on the PATH where it exists" '[ "$(run_zsh "print -r -- \$LESSKEYIN" 2>/dev/null)" = "$H/.config/less/lesskey" ] && [ "$(run_bash "echo \$LESSKEYIN" 2>/dev/null)" = "$H/.config/less/lesskey" ] && run_zsh "print -r -- \$PATH" 2>/dev/null | grep -q "$H/.local/share/cargo/bin" && run_bash "echo \$PATH" 2>/dev/null | grep -q "$H/.local/share/cargo/bin"'
expect "nvm's own completion is read by both shells, and in zsh only after the completion system has started" '[ "$(run_zsh "print \${NVM_COMPLETION_SAW:-unread}" 2>/dev/null)" -gt 0 ] && [ "$(run_bash "echo \${NVM_COMPLETION_SAW:-unread}" 2>/dev/null)" = 0 ] && ! has "bash_completion\"" "$REPO/shell/shared/tools.sh"'

# ---- 4. the same shared aliases and exports in both shells ----
run_zsh 'for k in ${(ko)aliases}; do print -r -- "$k=${aliases[$k]}"; done' 2>/dev/null | grep -v -E '^(run-help|which-command|uuidgen)=' | sort >"$T/alias.zsh"
run_bash 'alias' 2>/dev/null | sed -e 's/^alias //' -e "s/='\\(.*\\)'\$/=\\1/" -e "s/'\\\\''/'/g" | grep -v -E '^(ex|cl|mk|cp)=' | sort >"$T/alias.bash"
expect "both shells hold the same shared aliases, name by name and value by value ($(wc -l <"$T/alias.zsh" | tr -d ' '))" '[ -s "$T/alias.zsh" ] && cmp -s "$T/alias.zsh" "$T/alias.bash"'
expect "zsh has its own alias and bash has its own four, and neither has the other's" 'run_zsh "alias uuidgen" >/dev/null 2>&1 && ! run_bash "alias uuidgen" >/dev/null 2>&1 && run_bash "alias ex && alias cp" >/dev/null 2>&1 && ! run_zsh "alias ex" >/dev/null 2>&1'
NAMES="$(sed -n 's/^ *export \([A-Z_0-9]*\)=.*/\1/p' "$REPO/shell/shared/env.sh" | grep -v '^GPG_TTY$' | sort -u | tr '\n' ' ')"
run_zsh "for n in $NAMES; do print -r -- \"\$n=\${(P)n}\"; done" 2>/dev/null >"$T/env.zsh"
run_bash "for n in $NAMES; do echo \"\$n=\${!n}\"; done" 2>/dev/null >"$T/env.bash"
expect "both shells hold the same shared exports ($(echo $NAMES | wc -w | tr -d ' ') names)" '[ -s "$T/env.zsh" ] && cmp -s "$T/env.zsh" "$T/env.bash" && has "^EDITOR=nvim$" "$T/env.zsh"'
expect "the alias v is read when used, so it is never empty" '[ "$(run_zsh "print -r -- \$aliases[v]" 2>/dev/null)" = "\$EDITOR" ]'
expect "an export for a kit this machine does not have is not made (no folder, no export)" '[ -z "$(run_zsh "print -r -- \${ANDROID_HOME:-}\${GNUPGHOME:-}" 2>/dev/null)" ]'

# ---- 5. no path of a machine, no secret, no address in a tracked file ----
# The patterns are put together here from pieces, so that this file does not hold what it looks for.
P_PATHS="/Us""ers/|/ho""me/[a-z]|/ro""ot/"
G="g""h"
P_SECRET="(${G}p_|${G}o_|${G}s_|${G}u_|${G}r_|git""hub_pat_|gl""pat-|np""m_[A-Za-z0-9]{20}|xo""x[baprs]-|s""k-[A-Za-z0-9_-]{16}|AK""IA[0-9A-Z]{16}|-----BEG""IN [A-Z ]*PRIVATE KEY|ey""J[A-Za-z0-9_-]{10,}\\.ey""J[A-Za-z0-9_-]{10,})"
P_KEYED="(tok""en|sec""ret|pass""w(or)?d|api[_-]?k""ey)[a-z0-9_]*[\"']?[[:space:]]*[=:][[:space:]]*[\"']?[A-Za-z0-9/+_-]{16,}"      # with -i: any case
P_EMAIL="[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\\.[a-z]{2,}"
scan() {   # stdin: file paths; out: one line for each finding (kind, file, line number: never the text itself)
  while IFS= read -r f; do
    grep -n -E "$P_PATHS" "$f" 2>/dev/null | sed "s|^\\([0-9]*\\):.*|PATH $f:\\1|"
    grep -n -E "$P_SECRET" "$f" 2>/dev/null | sed "s|^\\([0-9]*\\):.*|SECRET $f:\\1|"
    grep -n -i -E "$P_KEYED" "$f" 2>/dev/null | sed "s|^\\([0-9]*\\):.*|KEYED $f:\\1|"
    grep -n -o -E "$P_EMAIL" "$f" 2>/dev/null | grep -v "git@git""hub\\.com" | sed "s|^\\([0-9]*\\):.*|EMAIL $f:\\1|"
  done
}
S5="$T/samples"; mkdir -p "$S5"
{ echo "path = /Us""ers/someone/x"; echo "cd /ho""me/someone"; echo "HOME=/ro""ot/"
  echo "x = ${G}p_0123456789abcdefghij"; echo "y: ${G}s_0123456789abcdefghij"; echo "gl""pat-0123456789abcdefghij"; echo "np""m_0123456789abcdefghijABCD"
  echo "ey""J0123456789abcd.ey""J0123456789abcd.sig"; echo "local tok""en = \"abcdefghij0123456789\""; echo "api_k""ey: abcdefghij0123456789"
  echo "export SOME_SEC""RET_VALUE='abcdefghij0123456789'"; echo "Pass""word = abcdefghij0123456789"; echo "mail someone@exam""ple.com"; } >"$S5/planted.txt"
echo "$S5/planted.txt" | scan >"$T/samples.found"
expect "the patterns catch every planted sample (13 lines: paths, tokens of seven kinds, keys in any case, an address)" '[ "$(cut -d: -f2 "$T/samples.found" | sort -u | wc -l | tr -d " ")" = 13 ]'
files | grep -v '^config/nvim/LICENSE$' | sed "s|^|$REPO/|" | scan | sed "s|$REPO/||" >"$T/tree.found"
expect "no file git tracks or would add names a path of a machine (a home folder's, or the root user's)" '! has "^PATH " "$T/tree.found"'
expect "no file git tracks or would add holds a secret pattern or a key with a value, in any case" '! has "^(SECRET|KEYED) " "$T/tree.found"'
expect "no file git tracks or would add holds an email address" '! has "^EMAIL " "$T/tree.found"'
expect "git's settings carry no name and no email, and read their untracked local file" '! has "^\[user\]" "$REPO/config/git/config" && has "path = ./local.gitconfig" "$REPO/config/git/config" && git -C "$REPO" check-ignore -q config/git/local.gitconfig && git -C "$REPO" check-ignore -q local.sh'
expect "no terminal session file and no session id in the repository" '[ -z "$(files | grep -E "\.session$")" ] && ! files | while IFS= read -r f; do grep -l -E "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}" "$REPO/$f" 2>/dev/null; done | grep -q .'

# ---- 6. the one list and its two scripts ----
L="$REPO/deps/list.tsv"
expect "every row of the list has seven fields, a known group and a known need" '[ -z "$(awk -F"\t" "!/^#/ && NF>0 && (NF!=7 || \$2 !~ /^(core|shell|editor|apps|work)\$/ || \$6 !~ /^(required|optional)\$/)" "$L")" ] && [ "$(awk -F"\t" "!/^#/ && NF==7" "$L" | wc -l | tr -d " ")" -ge 35 ]'
expect "every way the list names is one the scripts know" '[ -z "$(awk -F"\t" "!/^#/ && NF==7 && \$4 !~ /^(brew:|cask:|npm:|special:|system\$|-\$)/" "$L")" ] && [ -z "$(awk -F"\t" "!/^#/ && NF==7 && \$5 !~ /^(apt:|npm:|special:|-\$)/" "$L")" ]'
miss=""
for s in $(awk -F'\t' '!/^#/ && NF==7 && $4 ~ /^special:/{split($4,a,":"); print a[2]}' "$L" | sort -u); do grep -q "^special_$s() " "$REPO/deps/dependencies-macos.zsh" || miss="$miss macos:$s"; done
for s in $(awk -F'\t' '!/^#/ && NF==7 && $5 ~ /^special:/{split($5,a,":"); print a[2]}' "$L" | sort -u); do grep -q "^special_$s() " "$REPO/deps/dependencies-debian.bash" || miss="$miss debian:$s"; done
expect "each script has a function for every special the list gives it" '[ -z "$miss" ]'
expect "no special function is left that the list no longer names" '[ -z "$(for s in $(sed -n "s/^special_\([a-z_]*\)() .*/\1/p" "$REPO/deps/dependencies-macos.zsh"); do awk -F"\t" -v s="special:$s" "index(\$4, s)==1{f=1} END{exit f?0:1}" "$L" || echo "macos:$s"; done; for s in $(sed -n "s/^special_\([a-z_]*\)() .*/\1/p" "$REPO/deps/dependencies-debian.bash"); do awk -F"\t" -v s="special:$s" "index(\$5, s)==1{f=1} END{exit f?0:1}" "$L" || echo "debian:$s"; done)" ]'
expect "the editor's rows hold both optional providers of its health check (node and python)" 'has "^node provider	editor	" "$L" && has "^python provider	editor	.*py:pynvim.*	optional	" "$L"'
DEPS_TEST=1 zsh "$REPO/deps/dependencies-macos.zsh" --check >"$T/deps-mac.out" 2>&1; rc_mac=$?
DEPS_TEST=1 /bin/bash "$REPO/deps/dependencies-debian.bash" --check >"$T/deps-deb.out" 2>&1; rc_deb=$?
expect "both scripts report with --check and install nothing" '[ "$rc_mac" -le 1 ] && [ "$rc_deb" -le 1 ] && has "^SUMMARY \(check\): .* Nothing was installed" "$T/deps-mac.out" && has "^SUMMARY \(check\): .* Nothing was installed" "$T/deps-deb.out"'
printf 'made-up tool\tshell\tno-such-command-xyz\tbrew:no-such\tapt:no-such\trequired\ta test row\nmade-up extra\teditor\tno-such-command-xyz\tbrew:no-such\tapt:no-such\toptional\ta test row\nmade-up module\tshell\tpy:sys\tbrew:no-such\tapt:no-such\trequired\ta test row\nmade-up lost module\tshell\tpy:no_such_module_xyz\tbrew:no-such\tapt:no-such\toptional\ta test row\n' >"$T/list-test.tsv"
DEPS_TEST=1 DEPS_LIST="$T/list-test.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$T/deps-mac-miss.out" 2>&1; m1=$?
DEPS_TEST=1 DEPS_LIST="$T/list-test.tsv" /bin/bash "$REPO/deps/dependencies-debian.bash" --check >"$T/deps-deb-miss.out" 2>&1; m2=$?
expect "a missing required row is named by both and makes --check fail; an optional one does not count" '[ "$m1" = 1 ] && [ "$m2" = 1 ] && has "^MISSING   made-up tool  \(brew:no-such\)" "$T/deps-mac-miss.out" && has "^MISSING   made-up tool  \(apt:no-such\)" "$T/deps-deb-miss.out" && has "1 missing, 2 optional" "$T/deps-mac-miss.out" && has "1 missing, 2 optional" "$T/deps-deb-miss.out"'
expect "a python module is looked for by importing it, in both scripts" 'has "^ok        made-up module$" "$T/deps-mac-miss.out" && has "^ok        made-up module$" "$T/deps-deb-miss.out" && has "^optional  made-up lost module" "$T/deps-mac-miss.out" && has "^optional  made-up lost module" "$T/deps-deb-miss.out"'
DEPS_TEST=1 DEPS_LIST="$T/list-test.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check --only editor >"$T/deps-only.out" 2>&1; m3=$?
expect "--only keeps to the groups named" '[ "$m3" = 0 ] && ! has "made-up tool" "$T/deps-only.out" && has "optional  made-up extra" "$T/deps-only.out"'

# ---- 7. the session launcher, with a fake kitty and a fake CLI ----
F="$T/fake"; mkdir -p "$F" "$T/project/docs" "$T/other"
cat >"$F/kitty" <<EOF
#!/bin/sh
echo "kitty \$*" >>"$F/log"
while [ \$# -gt 0 ]; do case "\$1" in --listen-on) touch "$F/open-\$(basename "\${2#unix:}")" ;; esac; shift; done
EOF
cat >"$F/kitten" <<EOF
#!/bin/sh
sock="\$(basename "\${3#unix:}")"
case "\$4" in
  ls) [ -e "$F/open-\$sock" ] ;;
  close-window) rm -f "$F/open-\$sock" ;;
  *) [ -e "$F/open-\$sock" ] && echo "kitten \$*" >>"$F/log" ;;
esac
EOF
chmod +x "$F/kitty" "$F/kitten"
team_in() { local hh="$1"; shift; env -i HOME="$hh" PATH="$BARE" TEAM_KITTY="$F/kitty" TEAM_KITTEN="$F/kitten" zsh "$REPO/bin/team" "$@"; }
team() { team_in "$H" "$@"; }
S="$H/.local/state/team"
SLUG="$(printf '%s' "$T/project" | sed 's/[^A-Za-z0-9]/-/g')"     # how the program names a folder's own project
printf 'pane lead lead -\nnonsense here\n' >"$T/bad.template"
team up broken "$T/project" --template "$T/bad.template" >"$T/team-bad-template.out" 2>&1; rb=$?
expect "a template with a line it does not know is refused BEFORE anything is made: no state, no number taken" '[ "$rb" = 1 ] && has "unknown line in the template" "$T/team-bad-template.out" && [ ! -e "$S/broken" ]'
team up app "$T/project" >"$T/team-up.out" 2>&1
expect "team up makes the team's state: its folder, its template, the number 1, an id for each session" '[ "$(cat "$S/app/folder")" = "$T/project" ] && [ "$(cat "$S/app/index")" = 1 ] && [ "$(wc -l <"$S/app/sessions.tsv" | tr -d " ")" = 5 ] && [ "$(awk -F"\t" "NF==2 && \$2 ~ /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\$/" "$S/app/sessions.tsv" | wc -l | tr -d " ")" = 5 ] && [ "$(cut -f2 "$S/app/sessions.tsv" | sort -u | wc -l | tr -d " ")" = 5 ]'
expect "the window is asked for with its own socket and the splits layout, and its first pane waits in the launcher" 'has "^kitty .*allow_remote_control=socket-only .*enabled_layouts=splits,stack --listen-on unix:.*kitty-team-app.sock .*--directory $T/project .*bin/team _pane app lead$" "$F/log"'
expect "five panes are placed row by row in three columns" '[ "$(grep -c "^kitten .* launch " "$F/log")" = 4 ] && has "launch --next-to=id:1 --location=vsplit --bias=66 .*_pane app builder-1$" "$F/log" && has "launch --next-to=id:2 --location=vsplit --bias=50 .*_pane app builder-2$" "$F/log" && has "launch --next-to=id:1 --location=hsplit --bias=50 .*_pane app builder-3$" "$F/log" && has "launch --next-to=id:2 --location=hsplit --bias=50 .*_pane app reviewer$" "$F/log"'
team up app >"$T/team-up-again.out" 2>&1; r2=$?
expect "a second window of an open team is refused" '[ "$r2" = 1 ] && has "already open" "$T/team-up-again.out"'
expect "team list shows the team open" 'team list 2>&1 | grep -qE "^app +number 1 +open +$T/project"'
team _pane app lead </dev/null >"$T/pane-notty.out" 2>&1; r3=$?
expect "a pane starts nothing without a terminal" '[ "$r3" = 1 ] && has "no terminal here; not starting app-lead" "$T/pane-notty.out"'
ID1="$(awk -F'\t' '$1=="lead"{print $2}' "$S/app/sessions.tsv")"
team _pane app lead --dry-key enter >"$T/pane-new.out" 2>&1
expect "the first start makes a NEW session with the saved id, its name, its model and the first words" 'has "^would run: claude --session-id $ID1 --name app-lead --model claude-fable-5-2 .You are app-lead, the lead of team app, in $T/project\.." "$T/pane-new.out" && has "^with: TEAM=app TEAM_SESSION=app-lead TEAM_ROLE=lead TEAM_INDEX=1 in $T/project$" "$T/pane-new.out"'
team _pane app lead --dry-key enter >"$T/pane-again.out" 2>&1
expect "a first start that died (no record of the id) is STARTED again with the same id, not resumed" 'has "^would run: claude --session-id $ID1 --name app-lead " "$T/pane-again.out" && ! has "\-\-resume" "$T/pane-again.out"'
mkdir -p "$H/.claude/projects/-some-other-folder"; : >"$H/.claude/projects/-some-other-folder/$ID1.jsonl"
team _pane app lead --dry-key enter >"$T/pane-elsewhere.out" 2>&1
expect "a record of the id under ANOTHER folder is not resumed from here, and no second session is started with that id" 'has "^would not start: the conversation of $ID1 exists under another folder \(-some-other-folder\)" "$T/pane-elsewhere.out" && ! has "would run" "$T/pane-elsewhere.out"'
rm -f "$H/.claude/projects/-some-other-folder/$ID1.jsonl"; mkdir -p "$H/.claude/projects/$SLUG"; : >"$H/.claude/projects/$SLUG/$ID1.jsonl"     # the program's own record, under this folder's project
team _pane app lead --dry-key enter >"$T/pane-resume.out" 2>&1
expect "once the program's own record of the id exists under this folder, Enter RESUMES by that id" 'has "^would run: claude --resume $ID1 --model claude-fable-5-2$" "$T/pane-resume.out"'
team _pane app lead --dry-key enter,n,enter,q >"$T/pane-keys.out" 2>&1
expect "the keys are asked again after each run: resume, then n (another id, saved), then that new id again, then a shell" '[ "$(grep -c "^would run: " "$T/pane-keys.out")" = 4 ] && [ "$(sed -n "1p" "$T/pane-keys.out")" = "would run: claude --resume $ID1 --model claude-fable-5-2" ] && NEWID="$(awk -F"\t" "\$1==\"lead\"{print \$2}" "$S/app/sessions.tsv")" && [ "$NEWID" != "$ID1" ] && [ "$(grep -c "^would run: claude --session-id $NEWID --name app-lead " "$T/pane-keys.out")" = 2 ] && [ "$(grep "^would run" "$T/pane-keys.out" | sed -n "4p")" = "would run: zsh -i" ]'
n1=0
for hh in "$T/home (2)" "$T/home#1" "$T/home with space"; do
  n1=$((n1+1)); mkdir -p "$hh"; team_in "$hh" up "odd$n1" "$T/project" >/dev/null 2>&1
  oid="$(awk -F'\t' '$1=="lead"{print $2}' "$hh/.local/state/team/odd$n1/sessions.tsv")"
  mkdir -p "$hh/.claude/projects/$SLUG"; : >"$hh/.claude/projects/$SLUG/$oid.jsonl"
  team_in "$hh" _pane "odd$n1" lead --dry-key enter >"$T/pane-odd$n1.out" 2>&1
  mkdir -p "$hh/.claude/projects/-elsewhere"; mv "$hh/.claude/projects/$SLUG/$oid.jsonl" "$hh/.claude/projects/-elsewhere/"
  team_in "$hh" _pane "odd$n1" lead --dry-key enter >"$T/pane-odd$n1-else.out" 2>&1
  echo "$oid" >"$T/odd$n1.id"
done
expect "a home folder whose path holds ( ) or # or a space: the record is still found, here and elsewhere" 'has "^would run: claude --resume $(cat "$T/odd1.id") " "$T/pane-odd1.out" && has "^would run: claude --resume $(cat "$T/odd2.id") " "$T/pane-odd2.out" && has "^would run: claude --resume $(cat "$T/odd3.id") " "$T/pane-odd3.out" && has "^would not start" "$T/pane-odd1-else.out" && has "^would not start" "$T/pane-odd2-else.out" && has "^would not start" "$T/pane-odd3-else.out"'
printf 'pane lead lead -\nrecord ~/records/{id}.rec\nstart hello {session}\n' >"$T/record.template"; printf 'pane lead lead -\nrecord ~/records/all.rec\n' >"$T/record-bad.template"
team up rec "$T/project" --template "$T/record.template" >/dev/null 2>&1; RID="$(awk -F'\t' '$1=="lead"{print $2}' "$S/rec/sessions.tsv")"
team _pane rec lead --dry-key enter >"$T/pane-rec1.out" 2>&1; mkdir -p "$H/records"; : >"$H/records/$RID.rec"; team _pane rec lead --dry-key enter >"$T/pane-rec2.out" 2>&1
team up rec2 "$T/project" --template "$T/record-bad.template" >"$T/record-bad.out" 2>&1; rr=$?
expect "a template can say where the program keeps its record; one without {id} is refused" 'has "^would run: claude --session-id $RID --name rec-lead .hello rec-lead.$" "$T/pane-rec1.out" && has "^would run: claude --resume $RID$" "$T/pane-rec2.out" && [ "$rr" = 1 ] && has "needs \{id\}" "$T/record-bad.out" && [ ! -e "$S/rec2" ]'
team down app >"$T/team-down.out" 2>&1
IDS_BEFORE="$(grep -v '^lead' "$S/app/sessions.tsv" | cut -f1,2 | sort)"
: >"$F/log"; team up app >"$T/team-up-3.out" 2>&1
expect "after team down, team up opens the window again with the same ids" 'has "window closed" "$T/team-down.out" && [ "$(grep -v "^lead" "$S/app/sessions.tsv" | cut -f1,2 | sort)" = "$IDS_BEFORE" ] && has "^kitty " "$F/log"'
team up second "$T/other" --template "$REPO/examples/team-eight-panes.template" >"$T/team-nofolder.out" 2>&1; r5=$?
expect "a pane whose folder is not there is refused at up, before anything is made" '[ "$r5" = 1 ] && has "the folder of the pane other is not there: $H/Documents/other-project" "$T/team-nofolder.out" && [ ! -e "$S/second" ]'
mkdir -p "$H/Documents/other-project"
: >"$F/log"; team up second "$T/other" --template "$REPO/examples/team-eight-panes.template" >"$T/team-up-second.out" 2>&1
expect "the next team gets the next number (refused ones took none), its own socket, and eight panes in four columns" '[ "$(cat "$S/second/index")" = 3 ] && [ "$(cat "$S/rec/index")" = 2 ] && has "kitty-team-second.sock" "$F/log" && [ "$(grep -c "^kitten .* launch " "$F/log")" = 7 ] && has "launch --next-to=id:1 --location=vsplit --bias=75 .*_pane second lead-2$" "$F/log" && has "launch --next-to=id:2 --location=vsplit --bias=66 .*_pane second builder-1$" "$F/log" && has "launch --next-to=id:3 --location=vsplit --bias=50 .*_pane second builder-2$" "$F/log" && has "launch --next-to=id:1 --location=hsplit --bias=50 .*_pane second builder-3$" "$F/log" && has "launch --next-to=id:4 --location=hsplit --bias=50 --keep-focus --title other --cwd $H/Documents/other-project .*_pane second other$" "$F/log"'
team _pane second other --dry-key enter >"$T/pane-other.out" 2>&1
expect "a pane with its own folder and no model starts there, with the default model" 'has "^would run: claude --session-id [0-9a-f-]{36} --name second-other .You are" "$T/pane-other.out" && ! has "\-\-model" "$T/pane-other.out" && has "TEAM_INDEX=3 in $H/Documents/other-project$" "$T/pane-other.out"'
team up Bad_Name "$T/project" >"$T/team-bad.out" 2>&1; r4=$?
expect "a name that is not small letters, digits and - is refused" '[ "$r4" = 1 ] && has "small letters, digits and -" "$T/team-bad.out" && [ ! -e "$S/Bad_Name" ]'

# ---- 8. the case files: test/cases/<piece>.sh, one file per piece of work ----
# Each file is SOURCED by this same bash, in name order, after every section above, so it has $REPO, $T, $H, $BARE,
# expect, pass, fail, has, lnk and snapshot to hand. It makes its own made-up homes under $T, never touches the real
# home folder, never calls exit, and sets CASE_EXPECT=<n> (how many checks it runs) before its first check. The count
# is checked here and added to EXPECT, so a check that vanishes from a case file fails as one above does.
for case_file in "$REPO"/test/cases/*.sh; do
  [ -f "$case_file" ] || continue
  case_name="test/cases/${case_file##*/}"
  CASE_EXPECT=""
  case_before=$((ok + bad))
  # shellcheck disable=SC1090
  . "$case_file"
  case_ran=$((ok + bad - case_before))
  if [ -z "$CASE_EXPECT" ]; then
    fail "$case_name sets CASE_EXPECT, how many checks it runs (it ran $case_ran)"
    continue
  fi
  EXPECT=$((EXPECT + CASE_EXPECT + 1))
  expect "$case_name ran the $CASE_EXPECT checks it declares (it ran $case_ran)" '[ "$case_ran" = "$CASE_EXPECT" ]'
done

echo "RESULT: $ok TEST OK, $bad TEST FAIL (expected $EXPECT checks)"
if [ "$KEEP" = 1 ]; then echo "kept: $T"; else rm -rf "${T:?}"; fi
[ "$bad" = 0 ] && [ "$ok" = "$EXPECT" ]

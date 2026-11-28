# test/cases/p5-deps.sh: the dependency list, its scripts, install/link's undo and the dots command. Read by
# test/run.sh, which gives it expect, has, lnk, snapshot, REPO, T, H and BARE. Every check runs in made-up home
# folders, with fake package managers where one is called: nothing is installed and nothing is fetched.

CASE_EXPECT=7

# ---- an --undo that cannot finish keeps its record, says FAILED, ends non-zero; the next --undo finishes it ----
H8="$T/home8"; mkdir -p "$H8/.config/kitty"; echo old >"$H8/.config/kitty/kitty.conf"; echo "export MINE=1" >"$H8/.zshrc"
snapshot "$H8" >"$T/h8.before"
lnk --home "$H8" >/dev/null 2>&1
chmod 555 "$H8/.config"                                           # nothing in ~/.config can be removed or put back now
lnk --home "$H8" --undo >"$T/h8-undo1.out" 2>&1; r81=$?
chmod 755 "$H8/.config"
expect "an --undo that cannot finish says FAILED, ends non-zero, and keeps its record as .undoing" '[ "$r81" != 0 ] && has "^FAILED " "$T/h8-undo1.out" && [ "$(ls "$H8"/.local/state/dotfiles/link-*.undoing 2>/dev/null | wc -l | tr -d " ")" = 1 ] && [ -z "$(ls "$H8"/.local/state/dotfiles/link-*.tsv 2>/dev/null)" ] && has "install/link --undo again" "$T/h8-undo1.out"'
cp "$H8"/.local/state/dotfiles/link-*.undoing "$T/h8.undoing" 2>/dev/null
lnk --home "$H8" --undo --check >"$T/h8-check.out" 2>&1
expect "--undo --check names the stopped undo it would finish, and changes nothing" 'has "^the stopped undo of the run .* would be finished" "$T/h8-check.out" && has "^WOULD  put ~/.config/kitty back" "$T/h8-check.out" && cmp -s "$T/h8.undoing" "$H8"/.local/state/dotfiles/link-*.undoing'
lnk --home "$H8" --undo >"$T/h8-undo2.out" 2>&1; r82=$?
expect "a second --undo finishes it: the home is back byte for byte and link for link, and no record is left" '[ "$r82" = 0 ] && ! has "^FAILED " "$T/h8-undo2.out" && snapshot "$H8" | cmp -s - "$T/h8.before"'

# ---- --check: a version floor in the check field, and where each tool found comes from ----
D9="$T/deps9"; mkdir -p "$D9/bin" "$D9/home/.cargo/bin"
p5_tool() { printf '#!/bin/sh\n[ "$1" = --version ] && echo "%s %s"\n' "$2" "$3" >"$1"; chmod +x "$1"; }
p5_tool "$D9/bin/p5-new" p5-new 2.4.1; p5_tool "$D9/bin/p5-old" p5-old 1.9.0; p5_tool "$D9/home/.cargo/bin/p5-cargo" p5-cargo 0.5.0
{ printf 'p5 new\tshell\tp5-new>=2.0.0\tbrew:p5-new\tapt:p5-new\trequired\ta test row\n'
  printf 'p5 old\tshell\tp5-old>=2.0.0\tbrew:p5-old\tapt:p5-old\trequired\ta test row\n'
  printf 'p5 cargo\tshell\tp5-cargo\tbrew:p5-cargo\tapt:p5-cargo\trequired\ta test row\n'; } >"$D9/list.tsv"
p5_deps9() { env -i HOME="$D9/home" PATH="$D9/bin:$D9/home/.cargo/bin:$BARE" DEPS_TEST=1 DEPS_LIST="$D9/list.tsv" "$@" --check; }
p5_deps9 zsh "$REPO/deps/dependencies-macos.zsh" >"$D9/mac.out" 2>&1; r91=$?
p5_deps9 /bin/bash "$REPO/deps/dependencies-debian.bash" >"$D9/deb.out" 2>&1; r92=$?
expect "--check gives a row with a floor its version and passes it when it reaches the floor (both scripts)" 'has "^ok        p5 new  2\.4\.1  " "$D9/mac.out" && has "^ok        p5 new  2\.4\.1  " "$D9/deb.out"'
expect "a tool older than its floor is OLD, with both versions, and makes --check fail (both scripts)" '[ "$r91" = 1 ] && [ "$r92" = 1 ] && has "^OLD       p5 old  1\.9\.0, 2\.0\.0 or later wanted" "$D9/mac.out" && has "^OLD       p5 old  1\.9\.0, 2\.0\.0 or later wanted" "$D9/deb.out"'
expect "--check says where a tool comes from, and that the list's way will not update it (both scripts)" 'has "^ok        p5 cargo  \(cargo: not brew:p5-cargo, so brew will not update it\)$" "$D9/mac.out" && has "^ok        p5 cargo  \(cargo: not apt:p5-cargo, so apt will not update it\)$" "$D9/deb.out"'
expect "the summary counts the tools found where the list does not put them: here both, a hand copy and cargo's (both scripts)" 'has "^SUMMARY \(check\): 2 there \(2 from elsewhere\)" "$D9/mac.out" && has "^SUMMARY \(check\): 2 there \(2 from elsewhere\)" "$D9/deb.out"'

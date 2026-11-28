# test/cases/p5-deps.sh: the dependency list, its scripts, install/link's undo and the dots command. Read by
# test/run.sh, which gives it expect, has, lnk, snapshot, REPO, T, H and BARE. Every check runs in made-up home
# folders, with fake package managers where one is called: nothing is installed and nothing is fetched.

CASE_EXPECT=3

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

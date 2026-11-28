# test/cases/kitty-icon.sh: kitty's app icon, the same as the system's Terminal (macOS).
# Sourced by test/run.sh (bash 3.2 or later): it has $REPO, $T, $BARE, expect, pass, fail and has to hand. Its homes
# are under $T; the real home folder is never touched.
CASE_EXPECT=7
KI="$T/kitty-icon"; mkdir -p "$KI"
ki() { env -i HOME="$KI/home" PATH="$BARE" XDG_CONFIG_HOME="$KI/config" "$@"; }

# The icon is Apple's artwork: each machine copies its own Terminal's, and git never holds it.
expect "git keeps kitty's own icon out of the repository, and the repository holds no .icns file" \
  'git -C "$REPO" check-ignore -q config/kitty/kitty.app.icns && git -C "$REPO" check-ignore -q config/kitty/kitty.app.png && [ -z "$(git -C "$REPO" ls-files | grep -iE "\.icns$")" ]'

printf 'first icon\n' >"$KI/Terminal.icns"
ki KITTY_ICON_SOURCE="$KI/Terminal.icns" sh "$REPO/install/kitty-icon" --check >"$KI/check.out" 2>&1; ki_check=$?
expect "--check says it would copy Terminal's icon for kitty, and changes nothing" \
  '[ "$ki_check" = 0 ] && has "^WOULD +copy " "$KI/check.out" && [ ! -e "$KI/config/kitty/kitty.app.icns" ]'

ki KITTY_ICON_SOURCE="$KI/Terminal.icns" sh "$REPO/install/kitty-icon" >"$KI/copy.out" 2>&1; ki_copy=$?
expect "it copies Terminal's icon into kitty's configuration folder as kitty.app.icns, which kitty applies at its start" \
  '[ "$ki_copy" = 0 ] && has "^copied " "$KI/copy.out" && cmp -s "$KI/Terminal.icns" "$KI/config/kitty/kitty.app.icns"'

ki KITTY_ICON_SOURCE="$KI/Terminal.icns" sh "$REPO/install/kitty-icon" >"$KI/again.out" 2>&1; ki_again=$?
printf 'second icon\n' >"$KI/Terminal.icns"
ki KITTY_ICON_SOURCE="$KI/Terminal.icns" sh "$REPO/install/kitty-icon" >"$KI/changed.out" 2>&1; ki_changed=$?
expect "run again it changes nothing; when Terminal's icon changes (a system update), the copy follows" \
  '[ "$ki_again" = 0 ] && has "^ok " "$KI/again.out" && ! has "^copied" "$KI/again.out" && [ "$ki_changed" = 0 ] && has "^copied " "$KI/changed.out" && cmp -s "$KI/Terminal.icns" "$KI/config/kitty/kitty.app.icns"'

ki KITTY_ICON_SOURCE="$KI/no-such.icns" sh "$REPO/install/kitty-icon" >"$KI/none.out" 2>&1; ki_none=$?
expect "with no Terminal icon to copy, it does nothing, says so in one line, and succeeds" \
  '[ "$ki_none" = 0 ] && [ "$(grep -c "" "$KI/none.out")" = 1 ] && has "^skip " "$KI/none.out" && [ ! -e "$KI/config/kitty/kitty.app.icns.new" ]'

# kitty's own first choice of folder: KITTY_CONFIG_DIRECTORY, when it is set, before XDG_CONFIG_HOME.
env -i HOME="$KI/home" PATH="$BARE" XDG_CONFIG_HOME="$KI/config2" KITTY_CONFIG_DIRECTORY="$KI/kcd" KITTY_ICON_SOURCE="$KI/Terminal.icns" sh "$REPO/install/kitty-icon" >"$KI/kcd.out" 2>&1; ki_kcd=$?
expect "with KITTY_CONFIG_DIRECTORY set, the icon goes there, as kitty looks, and nothing goes under XDG_CONFIG_HOME" \
  '[ "$ki_kcd" = 0 ] && cmp -s "$KI/Terminal.icns" "$KI/kcd/kitty.app.icns" && [ ! -e "$KI/config2" ]'

# This machine's own Terminal, read only: --check on a home of its own under $T.
if [ "$(uname -s)" = Darwin ] && [ -r /System/Applications/Utilities/Terminal.app/Contents/Resources/Terminal.icns ]; then
  env -i HOME="$KI/mac" PATH="$BARE" sh "$REPO/install/kitty-icon" --check >"$KI/mac.out" 2>&1; ki_mac=$?
  expect "on this Mac, --check finds Terminal's own icon and would copy it into ~/.config/kitty, changing nothing" \
    '[ "$ki_mac" = 0 ] && has "^WOULD +copy /System/Applications/Utilities/Terminal.app/Contents/Resources/Terminal.icns to $KI/mac/.config/kitty/kitty.app.icns" "$KI/mac.out" && [ ! -e "$KI/mac/.config" ]'
else
  pass "on this machine, --check finds Terminal's own icon (skipped: not a Mac with Terminal's icon)"
fi

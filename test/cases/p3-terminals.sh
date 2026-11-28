# test/cases/p3-terminals.sh: the terminals (kitty, Windows Terminal) and the team launcher.
# Sourced by test/run.sh (bash 3.2 or later): it has $REPO, $T, $BARE, expect, pass, fail and has to hand. It makes
# its own folders under $T/p3 and never touches the real home folder.
CASE_EXPECT=21
P3="$T/p3"; mkdir -p "$P3"
# The windows' sockets need a SHORT folder (a socket's whole path must fit 104 bytes on macOS), so not under $T,
# whose path can be long: a private folder of its own under /tmp, removed at the end of this file.
P3RUN="$(mktemp -d /tmp/p3run.XXXXXX)"
KC="$REPO/config/kitty"
FONTS="$KC/config/fonts.conf"
WT="$REPO/config/windows-terminal"

# ---- kitty ----
expect "kitty: the font features are given with the family (features=), and no bare font_features line is left" \
  'grep -qE "^font_family +family=\"FiraCode Nerd Font\" features=\"[^\"]+\"$" "$FONTS" && ! grep -q "^font_features" "$FONTS"'
expect "kitty: the dead scrollback.config is gone, and no kitty file writes to /tmp" \
  '[ ! -e "$KC/config/scrollback.config" ] && ! grep -rq "/tmp" "$KC"'
expect "kitty: 5000 lines of scrollback, and 8 MB of history kept for the pager" \
  'cat "$KC"/config/*.conf | grep -qx "scrollback_lines 5000" && cat "$KC"/config/*.conf | grep -qx "scrollback_pager_history_size 8"'
expect "kitty: cmd+w asks before it closes a pane where a program runs, and no key closes one without asking" \
  'grep -qx "map kitty_mod+w close_window_with_confirmation ignore-shell" "$KC/config/mappings.conf" && ! grep -qE "^map [^ ]+ close_window$" "$KC/config/mappings.conf"'
expect "kitty: the tab bar stays hidden" 'grep -qE "^tab_bar_min_tabs +999$" "$KC/config/tabbar.conf"'

# kitty's own loader, when kitty is on this machine: the whole configuration read with no bad line, the features
# on the family, no font_features entry, the scrollback (the pager's history in bytes). It runs with a home under $T.
p3_kitty=""
for k in kitty /Applications/kitty.app/Contents/MacOS/kitty "$HOME/.local/kitty.app/bin/kitty"; do
  if command -v "$k" >/dev/null 2>&1; then p3_kitty="$(command -v "$k")"; break; fi
done
if [ -z "$p3_kitty" ]; then
  pass "kitty's own loader reads the configuration cleanly (skipped: no kitty on this machine)"
else
  mkdir -p "$P3/kittyhome"
  P3_CONF="$KC/kitty.conf" HOME="$P3/kittyhome" KITTY_CONFIG_DIRECTORY="$P3/kittyhome" "$p3_kitty" +runpy '
import os
from kitty.config import load_config
bad = []
o = load_config(os.environ["P3_CONF"], accumulate_bad_lines=bad)
print("bad lines:", len(bad), *[b.line for b in bad])
print("font_features:", len(o.font_features))
print("family:", o.font_family.family)
print("features:", " ".join(str(f) for f in o.font_family.features))
print("scrollback:", o.scrollback_lines, o.scrollback_pager_history_size)
print("tab bar from:", o.tab_bar_min_tabs)
' >"$P3/kitty-load.out" 2>&1
  p3_want="$(sed -n 's/^font_family .* features="\([^"]*\)".*/\1/p' "$FONTS" | tr -d '+')"
  expect "kitty's own loader ($("$p3_kitty" --version 2>/dev/null | cut -d" " -f2)) reads the configuration with no bad line, the features on the family" \
    'has "^bad lines: 0$" "$P3/kitty-load.out" && has "^font_features: 0$" "$P3/kitty-load.out" && has "^family: FiraCode Nerd Font$" "$P3/kitty-load.out" && [ -n "$p3_want" ] && has "^features: $p3_want$" "$P3/kitty-load.out" && has "^scrollback: 5000 8388608$" "$P3/kitty-load.out" && has "^tab bar from: 999$" "$P3/kitty-load.out"'
fi

# ---- the team launcher ----
P3F="$P3/fake"; mkdir -p "$P3F" "$P3/home" "$P3/project"
cat >"$P3F/kitty" <<EOF
#!/bin/sh
while [ \$# -gt 0 ]; do case "\$1" in --listen-on) touch "$P3F/open-\$(basename "\${2#unix:}")" ;; esac; shift; done
EOF
cat >"$P3F/kitten" <<EOF
#!/bin/sh
sock="\$(basename "\${3#unix:}")"
case "\$4" in
  ls) [ -e "$P3F/open-\$sock" ] ;;
  close-window) rm -f "$P3F/open-\$sock" ;;
  *) [ -e "$P3F/open-\$sock" ] ;;
esac
EOF
chmod +x "$P3F/kitty" "$P3F/kitten"
p3_team() { env -i HOME="$P3/home" PATH="$BARE" XDG_RUNTIME_DIR="$P3RUN/run" TEAM_KITTY="$P3F/kitty" TEAM_KITTEN="$P3F/kitten" "$@"; }
p3_team zsh "$REPO/bin/team" up p3 "$P3/project" >"$P3/up.out" 2>&1
p3_team KITTY_LISTEN_ON="unix:$P3/the-window.sock" zsh "$REPO/bin/team" _pane p3 lead --dry-key enter >"$P3/pane.out" 2>&1
expect "the launcher passes no pane's program the window's socket (the team's password, checked below, guards the window)" \
  'has "^would run: " "$P3/pane.out" && has "^kitty socket for the program: none$" "$P3/pane.out" && ! grep -qF "the-window.sock" "$P3/pane.out"'
p3_team zsh "$REPO/bin/team" template >"$P3/template.out" 2>&1
expect "the launcher's default template starts a session with words that name no path" \
  'has "^start " "$P3/template.out" && ! grep "^start " "$P3/template.out" | grep -q "/"'
EX="$REPO/examples/team-eight-panes.template"
expect "the example template uses neutral names, no date, no machine's folder and a start line with no path" \
  '[ -z "$(awk "\$1==\"pane\"{print \$2}" "$EX" | grep -vE "^(lead-[0-9]+|builder-[0-9]+|reviewer|other)$")" ] && [ "$(grep -c "^pane " "$EX")" = 8 ] && ! grep -qE "20[0-9][0-9]|machine" "$EX" && ! grep "^start " "$EX" | grep -q "/"'

# ---- Windows Terminal: the same font, colours and keys as kitty, PowerShell 7 by default ----
python3 - "$WT" "$KC" >"$P3/wt.out" 2>&1 <<'EOF'
import json, os, re, sys
wt, kc = sys.argv[1], sys.argv[2]
def load(name):
    with open(os.path.join(wt, name), encoding="utf-8") as f:
        return json.load(f)
frag, settings = load("fragment.json"), load("settings.json")
# A profile of the fragment's own, named (no GUID: the repository holds none); the settings name it as the default.
PWSH = "pwsh"
kitty = {}
for line in open(os.path.join(kc, "config", "colors.conf"), encoding="utf-8"):
    m = re.match(r"^(\w+)\s+(#[0-9a-fA-F]{6})\s*$", line)
    if m:
        kitty[m.group(1)] = m.group(2).lower()
fonts = open(os.path.join(kc, "config", "fonts.conf"), encoding="utf-8").read()
m = re.search(r'^font_family .* features="([^"]*)"', fonts, re.M)
kfeat = sorted(f.lstrip("+") for f in m.group(1).split()) if m else []
names = ["black", "red", "green", "yellow", "blue", "purple", "cyan", "white"]
want = {"background": kitty.get("background"), "foreground": kitty.get("foreground"),
        "cursorColor": kitty.get("cursor"), "selectionBackground": kitty.get("selection_background")}
for i, n in enumerate(names):
    want[n] = kitty.get("color%d" % i)
    want["bright" + n[0].upper() + n[1:]] = kitty.get("color%d" % (i + 8))
ok_colours = all(
    any(s.get("name") == "Tokyo Night" and all((s.get(k) or "").lower() == v for k, v in want.items()) for s in doc.get("schemes", []))
    for doc in (frag,))
prof = [p for p in frag.get("profiles", []) if p.get("name") == PWSH and (p.get("commandline") or "").startswith("pwsh")]
font = (prof[0].get("font") or {}) if prof else {}
ok_font = (font.get("face") == "FiraCode Nerd Font" and sorted(font.get("features", {})) == kfeat and bool(kfeat)
           and all(v == 1 for v in font.get("features", {}).values()) and prof[0].get("colorScheme") == "Tokyo Night")
print("fragment colours:", "same" if ok_colours else "DIFFERENT")
print("fragment profile:", "pwsh, same font" if ok_font else "WRONG")
ids = [a.get("id") for a in settings.get("actions", [])]
keys = [k.get("keys") for k in settings.get("keybindings", [])]
bound = {k.get("keys"): k.get("id") for k in settings.get("keybindings", [])}
cmd = {a.get("id"): a.get("command") for a in settings.get("actions", [])}
def is_(keys_, action, **args):
    c = cmd.get(bound.get(keys_))
    if isinstance(c, str):
        return c == action and not args
    return isinstance(c, dict) and c.get("action") == action and all(c.get(k) == v for k, v in args.items())
ok_keys = (len(keys) == len(set(keys)) and all(k.get("id") in ids for k in settings.get("keybindings", []))
           and settings.get("defaultProfile") == PWSH
           and is_("ctrl+shift+t", "newTab") and is_("ctrl+shift+w", "closePane")
           and is_("ctrl+shift+enter", "splitPane", split="right") and is_("ctrl+shift+z", "togglePaneZoom")
           and is_("ctrl+shift+h", "moveFocus", direction="left") and is_("ctrl+shift+l", "moveFocus", direction="right")
           and is_("ctrl+shift+k", "moveFocus", direction="up") and is_("ctrl+shift+j", "moveFocus", direction="down"))
print("settings keys:", "same as kitty" if ok_keys else "WRONG")
EOF
expect "Windows Terminal: the fragment holds kitty's Tokyo Night colours, one by one" 'has "^fragment colours: same$" "$P3/wt.out"'
expect "Windows Terminal: the fragment's PowerShell 7 profile uses kitty's font with the same features" 'has "^fragment profile: pwsh, same font$" "$P3/wt.out"'
expect "Windows Terminal: PowerShell 7 is the default profile, and kitty's keys are bound where the terminal has them" 'has "^settings keys: same as kitty$" "$P3/wt.out"'

# ---- the team's remote-control password (L1): the socket's path is no secret, so a password guards the window ----
# A fake kitty that, like the window's first pane, hands the window's public key to the launcher; a fake kitten that
# logs every call with the key it was given.
P3K="$P3/keyed"; mkdir -p "$P3K/home" "$P3K/project"
cat >"$P3K/kitty" <<'EOF'
#!/bin/sh
echo "kitty $*" >>"@DIR@/kitty.log"
prev=""; team=""
for a in "$@"; do
  [ "$prev" = --listen-on ] && touch "@DIR@/open-$(basename "${a#unix:}")"
  [ "$prev" = _pane ] && team="$a"
  prev="$a"
done
[ -n "$team" ] && mkdir -p "$HOME/.local/state/team/$team" && echo "fake-key-$team" >"$HOME/.local/state/team/$team/public-key"
EOF
cat >"$P3K/kitten" <<'EOF'
#!/bin/sh
echo "kitten $* key=${KITTY_PUBLIC_KEY:-none}" >>"@DIR@/kitten.log"
sock=""; prev=""
for a in "$@"; do [ "$prev" = --to ] && sock="$(basename "${a#unix:}")"; prev="$a"; done
case " $* " in
  *" ls "*) [ -e "@DIR@/open-$sock" ] ;;
  *" close-window "*) rm -f "@DIR@/open-$sock" ;;
  *) [ -e "@DIR@/open-$sock" ] ;;
esac
EOF
sed -i.bak "s#@DIR@#$P3K#g" "$P3K/kitty" "$P3K/kitten"; chmod +x "$P3K/kitty" "$P3K/kitten"
p3k() { env -i HOME="$P3K/home" PATH="$BARE" XDG_RUNTIME_DIR="$P3RUN/run" TEAM_KITTY="$P3K/kitty" TEAM_KITTEN="$P3K/kitten" "$@"; }
p3k zsh "$REPO/bin/team" up keyed "$P3K/project" >"$P3K/up.out" 2>&1
KS="$P3K/home/.local/state/team/keyed"
p3_pw="$(cat "$KS/remote-control.password" 2>/dev/null)"
expect "each team gets its own remote-control password at its first up: mode 600 in its state, never printed" \
  'echo "$p3_pw" | grep -qE "^[0-9a-f]{48}$" && [ "$(ls -l "$KS/remote-control.password" | cut -c1-10)" = "-rw-------" ] && [ "$(ls -l "$KS/remote-control.conf" | cut -c1-10)" = "-rw-------" ] && grep -qx "remote_control_password \"$p3_pw\" ls launch focus-window set-window-title close-window" "$KS/remote-control.conf" && ! grep -qF "$p3_pw" "$P3K/up.out" && ! grep -qF "$p3_pw" "$P3K/kitty.log"'
expect "the window is started with password control, the password read from the team's file, not given on the command line" \
  'has "^kitty .*-o allow_remote_control=password -o include=$KS/remote-control.conf .*--listen-on unix:" "$P3K/kitty.log" && ! has "socket-only" "$P3K/kitty.log"'
expect "every command of the launcher gives kitten the team's password file and the window's public key" \
  '[ "$(grep -c "" "$P3K/kitten.log")" -ge 6 ] && [ -z "$(grep -v -- "--password-file $KS/remote-control.password .*key=fake-key-keyed$" "$P3K/kitten.log")" ]'
p3k KITTY_PUBLIC_KEY="key-from-the-pane" zsh "$REPO/bin/team" _pane keyed lead --dry-key enter >"$P3K/pane.out" 2>&1
expect "a pane hands the window's public key to the launcher, in the team's state with mode 600" \
  '[ "$(cat "$KS/public-key")" = "key-from-the-pane" ] && [ "$(ls -l "$KS/public-key" | cut -c1-10)" = "-rw-------" ]'
expect "a team's socket sits in the user's own short folder (XDG_RUNTIME_DIR here), made with mode 700" \
  'has "^kitty .*--listen-on unix:$P3RUN/run/kitty-team-keyed.sock " "$P3K/kitty.log" && [ "$(ls -ld "$P3RUN/run" | cut -c1-10)" = "drwx------" ]'
# The sockets' folder is refused, before anything is made, when it is open to other users or is a link.
mkdir -p "$P3RUN/open" "$P3RUN/mine"; chmod 755 "$P3RUN/open"; chmod 700 "$P3RUN/mine"; ln -s "$P3RUN/mine" "$P3RUN/link"
p3k XDG_RUNTIME_DIR="$P3RUN/open" zsh "$REPO/bin/team" up open "$P3K/project" >"$P3K/open.out" 2>&1; p3_open=$?
expect "a sockets' folder open to other users (mode 755) is refused, in one sentence, and nothing is made" \
  '[ "$p3_open" = 1 ] && [ "$(grep -c "" "$P3K/open.out")" = 1 ] && has "open to other users" "$P3K/open.out" && [ ! -e "$P3K/home/.local/state/team/open" ] && ! grep -q "kitty-team-open" "$P3K/kitty.log" && [ -z "$(ls -A "$P3RUN/open")" ]'
p3k XDG_RUNTIME_DIR="$P3RUN/link" zsh "$REPO/bin/team" up lnk "$P3K/project" >"$P3K/link.out" 2>&1; p3_link=$?
expect "a sockets' folder that is a link (even to a folder of mode 700) is refused, in one sentence, and nothing is made" \
  '[ "$p3_link" = 1 ] && [ "$(grep -c "" "$P3K/link.out")" = 1 ] && has "not this user.s own folder" "$P3K/link.out" && [ ! -e "$P3K/home/.local/state/team/lnk" ] && ! grep -q "kitty-team-lnk" "$P3K/kitty.log" && [ -z "$(ls -A "$P3RUN/mine")" ]'
# Without XDG_RUNTIME_DIR the folder is /tmp/team-<uid>. A name long enough to pass the system's limit there is
# refused at once, before anything is made (so this check creates nothing in /tmp either).
P3LONGNAME="$(printf 'a%.0s' $(seq 1 90))"
p3_t0=$(date +%s)
env -i HOME="$P3K/home" PATH="$BARE" TEAM_KITTY="$P3K/kitty" TEAM_KITTEN="$P3K/kitten" zsh "$REPO/bin/team" up "$P3LONGNAME" "$P3K/project" >"$P3K/long.out" 2>&1; p3_long=$?
p3_secs=$(( $(date +%s) - p3_t0 ))
expect "a socket path over the system's limit is refused at once, in one sentence, before a window or any state is made" \
  '[ "$p3_long" = 1 ] && [ "$p3_secs" -le 3 ] && [ "$(grep -c "" "$P3K/long.out")" = 1 ] && has "too long" "$P3K/long.out" && has "/tmp/team-$(id -u)/kitty-team-$P3LONGNAME.sock" "$P3K/long.out" && [ ! -e "$P3K/home/.local/state/team/$P3LONGNAME" ] && ! grep -q "kitty-team-$P3LONGNAME" "$P3K/kitty.log"'

# With kitty itself, when it is on this machine: a hidden window made by the launcher. A program that finds the socket
# but has no password is refused; with the launcher's password it still cannot read a pane. Then team down closes it.
p3_kitten=""
for k in kitten /Applications/kitty.app/Contents/MacOS/kitten "$HOME/.local/kitty.app/bin/kitten"; do
  if command -v "$k" >/dev/null 2>&1; then p3_kitten="$(command -v "$k")"; break; fi
done
if [ -z "$p3_kitty" ] || [ -z "$p3_kitten" ]; then
  pass "with kitty itself, a program without the password cannot drive the window (skipped: no kitty on this machine)"
else
  P3R="$P3/r"; mkdir -p "$P3R/home" "$P3R/project"
  p3r() { env -i HOME="$P3R/home" PATH="$BARE" XDG_RUNTIME_DIR="$P3RUN/run" TEAM_KITTY="$p3_kitty --detach --start-as=hidden -o macos_quit_when_last_window_closed=yes" TEAM_KITTEN="$p3_kitten" "$@"; }
  p3r zsh "$REPO/bin/team" up r "$P3R/project" >"$P3R/up.out" 2>&1
  RS="$P3R/home/.local/state/team/r"; RSOCK="unix:$P3RUN/run/kitty-team-r.sock"
  env -i HOME="$P3R/home" PATH="$BARE" "$p3_kitten" @ --to "$RSOCK" ls >"$P3R/nopw.out" 2>&1; p3_nopw=$?
  env -i HOME="$P3R/home" PATH="$BARE" KITTY_PUBLIC_KEY="$(cat "$RS/public-key" 2>/dev/null)" "$p3_kitten" @ --to "$RSOCK" --password-file "$RS/remote-control.password" get-text --match id:2 >"$P3R/gettext.out" 2>&1; p3_get=$?
  p3r zsh "$REPO/bin/team" list >"$P3R/list.out" 2>&1
  p3r zsh "$REPO/bin/team" down r >"$P3R/down.out" 2>&1
  sleep 1
  p3_left="$(pgrep -f -- "$P3R/home/" | tr '\n' ' ')"   # any kitty started for this test, wherever its socket went
  [ -n "$p3_left" ] && kill $p3_left 2>/dev/null   # a window the launcher could not close is not left behind
  expect "with kitty itself, a program without the password cannot drive the window, and the launcher's password cannot read a pane" \
    'has "^team r: 5 panes" "$P3R/up.out" && [ "$p3_nopw" != 0 ] && has "Remote control is disabled" "$P3R/nopw.out" && [ "$p3_get" != 0 ] && has "disallowed" "$P3R/gettext.out" && has "^r +number 1 +open" "$P3R/list.out" && has "window closed" "$P3R/down.out" && [ ! -e "$P3RUN/run/kitty-team-r.sock" ] && [ -z "$p3_left" ]'
fi

rm -rf "${P3RUN:?}"   # the sockets' folder of these checks

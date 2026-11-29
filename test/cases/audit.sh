# test/cases/audit.sh: the audit's checks (sourced by test/run.sh, section 8). Each one is red until its fix lands.
# Made-up homes under $T only. The names a check must never find are built from pieces, so this file names none.
CASE_EXPECT=12

A="$T/audit"; mkdir -p "$A"
# Stand-ins for the tools some aliases need, so an alias that would be made on a full machine is made here too.
AB="$A/bin"; mkdir -p "$AB"
for c in trash lsd bat pbcopy; do printf '#!/bin/sh\nexit 0\n' >"$AB/$c"; chmod +x "$AB/$c"; done
# in_tty <command…>: runs it with a terminal of its own (an agent's pty, or a person's), whatever this test has.
in_tty() {
  if [ "$(uname -s)" = Darwin ]; then script -q /dev/null "$@" </dev/null
  else script -qec "$(printf '%q ' "$@")" /dev/null </dev/null; fi
}
AH="$A/home"; mkdir -p "$AH"; lnk --home "$AH" >"$A/link.out" 2>&1
gitget() { git config --file "$REPO/config/git/config" --includes --get "$1" 2>/dev/null; }

# 1. kitty's font features: on the font's own line, never a bare font_features line (kitty reads its first word as a
#    font's PostScript name and applies the rest to no font).
FONTS="$REPO/config/kitty/config/fonts.conf"
expect "kitty's font features ride on the font's own line (font_family family=... features=...), and no bare font_features line is left" \
  '! grep -qE "^[[:space:]]*font_features[[:space:]]" "$FONTS" && grep -qE "^[[:space:]]*font_family[[:space:]].*family=.*features=" "$FONTS"'

# 2. and 3. git and delta.
expect "git's pager is delta, and its interactive diffs go through delta too (config/git/config with its includes)" \
  '[ "$(gitget core.pager | cut -d" " -f1)" = delta ] && gitget interactive.diffFilter | grep -q "delta --color-only"'
DG="$REPO/config/git/delta.gitconfig"
expect "delta's left column numbers the OLD file ({nm}) and its right column the new one ({np})" \
  'git config --file "$DG" --get delta.line-numbers-left-format | grep -q "{nm" && git config --file "$DG" --get delta.line-numbers-right-format | grep -q "{np"'

# 4. zsh's start: node's version manager is not read at a warm start (a stand-in that costs 200 ms, sets NVM_BIN as
#    nvm does, and leaves a mark when read), and the start stays under the budget. One start first may read it once,
#    to make whatever it keeps; the five measured starts after it must not.
mkdir -p "$AH/.nvm/alias" "$AH/.nvm/versions/node/v26.0.0/bin"
printf '#!/bin/sh\necho v26.0.0\n' >"$AH/.nvm/versions/node/v26.0.0/bin/node"; chmod +x "$AH/.nvm/versions/node/v26.0.0/bin/node"
printf 'v26.0.0\n' >"$AH/.nvm/alias/default"
printf '%s\n' 'sleep 0.2' ': >"$HOME/.nvm-was-read"' 'NVM_BIN="$NVM_DIR/versions/node/v26.0.0/bin"; export NVM_BIN; PATH="$NVM_BIN:$PATH"' 'nvm() { :; }' >"$AH/.nvm/nvm.sh"
env -i HOME="$AH" TERM=xterm-256color PATH="$BARE" DOTFILES_PERSON=1 zsh -i -c exit >/dev/null 2>&1
rm -f "$AH/.nvm-was-read"
starts=""
for i in 1 2 3 4 5; do
  s="$( { TIMEFORMAT=%R; time env -i HOME="$AH" TERM=xterm-256color PATH="$BARE" DOTFILES_PERSON=1 zsh -i -c exit >/dev/null 2>&1; } 2>&1 )"
  starts="$starts $(printf '%s' "$s" | awk '{printf "%d", $1 * 1000}')"
done
START_MS="$(printf '%s\n' $starts | sort -n | sed -n '3p')"
expect "a warm zsh start reads no nvm (a stand-in nvm.sh that costs 200 ms), in under 150 ms (median of five: ${START_MS} ms)" \
  '[ ! -e "$AH/.nvm-was-read" ] && [ "$START_MS" -lt 150 ]'

# 5. A shell an AI agent starts (CLAUDECODE=1), even with a terminal, gets none of a person's command-changing
#    aliases and none of zsh's behaviour-changing options.
agent_z="$(in_tty env -i HOME="$AH" TERM=xterm-256color PATH="$AB:$BARE" CLAUDECODE=1 zsh -i -c 'for a in rm mv cp du ls cat uuidgen; do (( ${+aliases[$a]} )) && print "ALIAS:$a"; done; for o in noclobber globdots markdirs nonomatch vi; do [[ -o $o ]] && print "OPTION:$o"; done; print END' 2>&1 | tr -d '\r')"
agent_b="$(in_tty env -i HOME="$AH" TERM=xterm-256color PATH="$AB:$BARE" CLAUDECODE=1 /bin/bash -i -c 'for a in rm mv cp du ls cat uuidgen; do alias "$a" >/dev/null 2>&1 && echo "ALIAS:$a"; done; echo END' 2>&1 | tr -d '\r')"
AGENT_GOT="$(printf '%s\n%s\n' "$agent_z" "$agent_b" | grep -oE '^.?(ALIAS|OPTION):[a-z]+' | sed 's/^[^A-Z]*//' | sort -u | tr '\n' ' ')"
expect "an AI agent's shell (CLAUDECODE=1, with a terminal) holds none of the aliases rm mv cp du ls cat uuidgen nor zsh's noclobber globdots markdirs nonomatch vi (it holds: ${AGENT_GOT:-none})" \
  'printf "%s" "$agent_z" | grep -q END && printf "%s" "$agent_b" | grep -q END && [ -z "$AGENT_GOT" ]'

# 6. An alias of an OPTIONAL tool (deps/list.tsv) exists only where that tool does.
# The list's need is its 6th field of 7, or its 8th of 9 (with the windows and pin fields).
OPTIONAL_CMDS="$(awk -F'\t' '!/^#/ { n = (NF == 9 ? $8 : (NF == 7 ? $6 : "")) } !/^#/ && n == "optional" {print $3}' "$REPO/deps/list.tsv" | tr '|' '\n' | grep -v ':' | sort -u)"
UNGUARDED="$(run_zsh 'for k v in "${(@kv)aliases}"; do print -r -- "$k ${${(z)v}[1]}"; done' 2>/dev/null |
  while read -r name cmd; do
    if printf '%s\n' "$OPTIONAL_CMDS" | grep -qx -- "$cmd" && ! PATH="$BARE" command -v "$cmd" >/dev/null 2>&1; then echo "$name"; fi
  done | sort | tr '\n' ' ')"
expect "no alias names an optional tool this machine does not have (unguarded: ${UNGUARDED:-none})" '[ -z "$UNGUARDED" ]'

# 7. install/link --undo that cannot finish: it says FAILED, ends non-zero and keeps its record; a second --undo
#    finishes from it, and the home is back byte for byte.
UH="$A/undo-home"; mkdir -p "$UH"; printf 'mine\n' >"$UH/.zshrc"
snapshot "$UH" >"$A/undo.before"
lnk --home "$UH" >"$A/undo-link.out" 2>&1
if [ "$(id -u)" = 0 ]; then
  pass "an --undo that cannot finish keeps its record (SKIPPED: as root a read-only folder does not stop a step)"
else
  chmod 555 "$UH"
  lnk --home "$UH" --undo >"$A/undo-1.out" 2>&1; UNDO1=$?
  chmod 755 "$UH"
  UNDO_RECORDS="$(ls "$UH/.local/state/dotfiles" 2>/dev/null | grep -cE '^link-.*\.(tsv|undoing)$')"
  lnk --home "$UH" --undo >"$A/undo-2.out" 2>&1; UNDO2=$?
  snapshot "$UH" >"$A/undo.after"
  expect "an --undo that cannot finish says FAILED, ends non-zero and keeps its record; a second --undo finishes it and the home is back byte for byte (first exit $UNDO1, records left $UNDO_RECORDS)" \
    '[ "$UNDO1" != 0 ] && grep -q FAILED "$A/undo-1.out" && [ "$UNDO_RECORDS" -ge 1 ] && [ "$UNDO2" = 0 ] && diff -q "$A/undo.before" "$A/undo.after" >/dev/null'
fi

# 8. The public rule. The words of this one person and his projects live in test/words.local, which git ignores,
#    so they never become public; every file git tracks or would add is read for them, and always for the
#    shapes of a team's own session names and its entry document.
WORDS="$REPO/test/words.local"
SHAPES="(mast""er-2|work""er-[0-9]|START""-HERE)"
SHAPE_HITS="$(files | while IFS= read -r f; do [ -f "$REPO/$f" ] && grep -qE "$SHAPES" "$REPO/$f" && echo "$f"; done | tr '\n' ' ')"
WORD_HITS=""; WORDS_SAID="no test/words.local: only the shapes were read"
if [ -r "$WORDS" ]; then
  grep -v -e '^[[:space:]]*$' -e '^#' "$WORDS" >"$A/words"
  WORDS_SAID="$(grep -c . "$A/words") words of test/words.local read"
  if [ -s "$A/words" ]; then
    WORD_HITS="$(files | while IFS= read -r f; do [ -f "$REPO/$f" ] && grep -qiF -f "$A/words" "$REPO/$f" && echo "$f"; done | tr '\n' ' ')"
  fi
fi
PUBLIC_HITS="$SHAPE_HITS$WORD_HITS"
expect "no file git tracks or would add holds a word of this person or his projects, nor a team's session name or entry document ($WORDS_SAID; files: ${PUBLIC_HITS:-none})" \
  '[ -z "$SHAPE_HITS" ] && [ -z "$WORD_HITS" ]'

# 9. local.sh readable by others: both shells warn, once each; at 600, not a word. In a COPY of the repository
#    (what git tracks or would add: never this folder's own local.sh).
CP="$A/copy"
files | while IFS= read -r f; do if [ -f "$REPO/$f" ]; then mkdir -p "$CP/${f%/*}"; cp -p "$REPO/$f" "$CP/$f"; fi; done
printf 'export FROM_COPY=1\n' >"$CP/local.sh"
LH="$A/local-home"; mkdir -p "$LH"; bash "$CP/install/link" --home "$LH" --no-plugins >/dev/null 2>&1
starts_say() { env -i HOME="$LH" TERM=xterm-256color PATH="$BARE" DOTFILES_PERSON=1 "$@" 2>&1 | grep -c 'local\.sh'; }
chmod 644 "$CP/local.sh"; Z644="$(starts_say zsh -i -c exit)"; B644="$(starts_say /bin/bash -i -c exit)"
chmod 600 "$CP/local.sh"; Z600="$(starts_say zsh -i -c exit)"; B600="$(starts_say /bin/bash -i -c exit)"
expect "local.sh readable by others makes each shell warn once, and at mode 600 neither says a word (zsh $Z644/$Z600, bash $B644/$B600)" \
  '[ "$Z644" = 1 ] && [ "$B644" = 1 ] && [ "$Z600" = 0 ] && [ "$B600" = 0 ]'

# 10. Dead files: what no tool reads any more, or what fights a tool's own keys.
expect "the dead files are gone: kitty's scrollback.config, neovim's lualine.lua, .neoconf.json and mini-surround.lua" \
  '[ ! -e "$REPO/config/kitty/config/scrollback.config" ] && [ ! -e "$REPO/config/nvim/lua/plugins/lualine.lua" ] && [ ! -e "$REPO/config/nvim/.neoconf.json" ] && [ ! -e "$REPO/config/nvim/lua/plugins/mini-surround.lua" ]'

# 11. lazygit (0.64 and later) rewrites config/lazygit/config.yml on its first run, inside this public repository,
#     unless the file already holds the keys it would write: git.pagers became git.diffRenderers, an entry's pager
#     became command (lazygit's own migratePagersToDiffRenderers).
LG="$REPO/config/lazygit/config.yml"
expect "lazygit's file holds the keys lazygit writes (git.diffRenderers with command:, no pagers: nor pager:), so its first run rewrites nothing" \
  'grep -qE "^[[:space:]]+diffRenderers:" "$LG" && grep -qE "^[[:space:]]+(- )?command:[[:space:]]*delta" "$LG" && ! grep -qE "^[[:space:]]+pagers:" "$LG" && ! grep -qE "^[[:space:]]+(- )?pager:" "$LG"'

# 12. The hosted Linux runner's sed is GNU's, which reads macOS's `sed -i ''` as an empty script followed by the edit as
#     a file name: the edit never happens there, and a check that needs it fails only on Linux. An in-place edit is
#     written portably: a new file from sed's output, or perl -pi. (This file names the form to find it, so it is left
#     out of the search.)
BSDSED="$(git -C "$REPO" grep -n -E "sed -i (''|\"\")" 2>/dev/null | grep -v '^test/cases/audit\.sh:' | head -3 | tr '\n' ' ')"
expect "no tracked file edits in place with macOS's sed -i '' (GNU sed on the hosted Linux runner reads it as a file name) (${BSDSED:-none})" \
  '[ -z "$BSDSED" ]'

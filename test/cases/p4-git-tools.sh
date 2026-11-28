# test/cases/p4-git-tools.sh: git, its short names, the small tools' own files, lazygit and starship.
# Read by test/run.sh with expect, pass, fail and has to hand, $REPO the repository and $T a made-up folder. It
# reads only the repository's files and folders it makes under $T; a tool that is not installed is said, not failed.
CASE_EXPECT=26
G="$REPO/config/git"
GITSH="$REPO/shell/shared/git.sh"
gitget() { git config --file "$G/config" --includes --get "$1" 2>/dev/null; }
installed() { command -v "$1" >/dev/null 2>&1; }

# ---- git ----
expect "git's own file no longer sets its pager to less, which overrode delta's" \
  '! has "^[[:space:]]*pager[[:space:]]*=[[:space:]]*less[[:space:]]*$" "$G/config"'
expect "git pages through delta, and git add -p shows delta's colours only" \
  '[ "$(gitget core.pager)" = delta ] && [ "$(gitget interactive.diffFilter)" = "delta --color-only" ]'
expect "delta's left column counts the OLD file's lines and the right one the new file's" \
  'l="$(gitget delta.line-numbers-left-format)"; r="$(gitget delta.line-numbers-right-format)"; case "$l" in *"{nm"*) case "$l$r" in *"{np"*"{np"*) false ;; *) case "$r" in *"{np"*) true ;; *) false ;; esac ;; esac ;; *) false ;; esac'
expect "no git file pads a value with an invisible non-breaking space (a value that needs spaces is quoted)" \
  '! grep -q "$(printf "\302\240")" "$G/config" "$G/delta.gitconfig"'
expect "a fetch fetches the upstream only (no fetch.all) and still prunes" \
  '[ -z "$(gitget fetch.all)" ] && [ "$(gitget fetch.prune)" = true ]'
expect "git remembers resolved conflicts, sorts branches by date and tags by version, colours moved lines, asks before autocorrecting" \
  '[ "$(gitget rerere.enabled)" = true ] && [ "$(gitget branch.sort)" = -committerdate ] && [ "$(gitget tag.sort)" = version:refname ] && [ -n "$(gitget diff.colorMoved)" ] && [ "$(gitget help.autocorrect)" = prompt ]'
expect "a rebase never stashes work on its own (no rebase.autoStash)" \
  '[ -z "$(gitget rebase.autoStash)" ]'
expect "git's own short commands: lg, last, amend, undo, wip and who" \
  '(for a in lg last amend undo wip who; do [ -n "$(gitget "alias.$a")" ] || exit 1; done)'
expect "the global ignore leaves out .DS_Store and editor swap files" \
  'has "^\.DS_Store$" "$G/ignore" && has "^\*\.swp$" "$G/ignore"'
expect "the diff and merge tools quote the file names git hands them (a path may hold a space)" \
  'case "$(gitget difftool.nvimdiff.cmd)" in *"\"\$LOCAL\" \"\$REMOTE\""*) ;; *) false ;; esac && case "$(gitget mergetool.nvimmerge.cmd)" in *"\"\$LOCAL\" \"\$BASE\" \"\$REMOTE\" \"\$MERGED\""*) ;; *) false ;; esac'
expect "this machine's own git file is read LAST, so a setting in it wins over the shared file" \
  '[ "$(grep -v "^[[:space:]]*$" "$G/config" | tail -1 | tr -d "[:space:]")" = "path=./local.gitconfig" ]'
expect "one .editorconfig, at the top of the repository (the one in config/git reached only that folder)" \
  '[ -f "$REPO/.editorconfig" ] && has "^root[[:space:]]*=[[:space:]]*true" "$REPO/.editorconfig" && [ ! -e "$G/.editorconfig" ]'

# ---- git's short names in the shell ----
expect "shell/shared/git.sh parses in bash, and in zsh where zsh is installed" \
  'bash -n "$GITSH" && { ! installed zsh || zsh -n "$GITSH"; }'
expect "no short name empties git's index or throws work away in one word (no grm, gr, ge)" \
  '[ -f "$GITSH" ] && ! has "^alias (grm|gr|ge)=" "$GITSH" && ! has "rm -[a-z]*r[a-z]* --cached" "$GITSH"'
expect "git status has a short name that hides no program: gst, never gs" \
  'has "^alias gst='"'"'git status'"'"'$" "$GITSH" && ! has "^alias gs=" "$GITSH"'
expect "no short name or function in git.sh hides a program on this PATH" \
  '[ -f "$GITSH" ] && (for n in $(sed -n -e "s/^alias \([^=]*\)=.*/\1/p" -e "s/^\([a-z][a-z0-9_]*\)() {.*/\1/p" "$GITSH"); do [ -z "$(type -P "$n")" ] || { echo "  $n hides $(type -P "$n")"; exit 1; }; done)'
mkdir -p "$T/p4bin"
for tool in git grep sed cut; do ln -s "$(command -v "$tool")" "$T/p4bin/$tool"; done
expect "fbr and flog say so, in both shells, when fzf is not installed (and run nothing)" \
  'o="$(PATH="$T/p4bin" "$(command -v bash)" -c ". \"$GITSH\"; fbr; echo \"rc=\$?\"; flog; echo \"rc=\$?\"" 2>&1)"; case "$o" in *"fbr: fzf is not installed"*"rc=127"*"flog: fzf is not installed"*"rc=127"*) ;; *) false ;; esac && { ! installed zsh || { o="$(PATH="$T/p4bin" "$(command -v zsh)" -f -c ". \"$GITSH\"; fbr; echo \"rc=\$?\"; flog; echo \"rc=\$?\"" 2>&1)"; case "$o" in *"fbr: fzf is not installed"*"rc=127"*"flog: fzf is not installed"*"rc=127"*) ;; *) false ;; esac; }; }'

# ---- fd and fzf ----
expect "fd's own ignore file leaves out .git (with --hidden, fd shows it otherwise)" \
  'has "^\.git/$" "$REPO/config/fd/ignore"'
expect "fzf's file lists leave out .git and node_modules (no more fd --no-ignore)" \
  'has "^export FZF_DEFAULT_COMMAND='"'"'fd --type f --hidden --exclude \.git'"'"'$" "$REPO/shell/shared/env-person.sh" && has "^export FZF_CTRL_T_COMMAND='"'"'fd --type f --hidden --exclude \.git " "$REPO/shell/shared/env-person.sh" && ! has "fd --no-ignore" "$REPO/shell/shared/env-person.sh"'
FD=""; installed fd && FD=fd; [ -z "$FD" ] && installed fdfind && FD=fdfind
mkdir -p "$T/p4fd/tree/.git" "$T/p4fd/xdg"; : >"$T/p4fd/tree/.git/HEAD"; : >"$T/p4fd/tree/kept.txt"
ln -s "$REPO/config/fd" "$T/p4fd/xdg/fd"
if [ -n "$FD" ]; then
  expect "fd, reading the repository's ignore file, lists nothing inside .git" \
    'o="$(XDG_CONFIG_HOME="$T/p4fd/xdg" "$FD" --hidden . "$T/p4fd/tree")"; case "$o" in *kept.txt*) case "$o" in *".git"*) false ;; *) true ;; esac ;; *) false ;; esac'
else pass "fd, reading the repository's ignore file, lists nothing inside .git (fd is not installed here: not run)"; fi

# ---- bat, ripgrep, lsd ----
if installed bat; then
  expect "bat's own file sets delta's theme (ansi), and bat takes it" \
    'has "^--theme=ansi$" "$REPO/config/bat/config" && [ "$(printf "x\n" | BAT_CONFIG_PATH="$REPO/config/bat/config" bat --paging=never --color=never 2>&1)" = x ]'
else expect "bat's own file sets delta's theme (ansi) (bat is not installed here: the file only)" 'has "^--theme=ansi$" "$REPO/config/bat/config"'; fi
mkdir -p "$T/p4rg"; printf 'a Needle here\n' >"$T/p4rg/kept.txt"
if installed rg; then
  expect "ripgrep's own file: smart case and .git left out, read through RIPGREP_CONFIG_PATH" \
    'has "^--smart-case$" "$REPO/config/ripgrep/config" && has "^--glob=!\.git/\*$" "$REPO/config/ripgrep/config" && [ "$(RIPGREP_CONFIG_PATH="$REPO/config/ripgrep/config" rg -l needle "$T/p4rg")" = "$T/p4rg/kept.txt" ]'
else expect "ripgrep's own file: smart case and .git left out (rg is not installed here: the file only)" 'has "^--smart-case$" "$REPO/config/ripgrep/config" && has "^--glob=!\.git/\*$" "$REPO/config/ripgrep/config"'; fi
if installed lsd; then
  expect "lsd's own file is one lsd reads without a word" \
    '[ -f "$REPO/config/lsd/config.yaml" ] && lsd --config-file "$REPO/config/lsd/config.yaml" -1 "$T/p4rg" >/dev/null 2>"$T/p4lsd.err" && [ ! -s "$T/p4lsd.err" ]'
else expect "lsd's own file is there (lsd is not installed here: not read)" '[ -f "$REPO/config/lsd/config.yaml" ]'; fi

# ---- lazygit ----
expect "lazygit's file uses git.diffRenderers, the key since 0.64, never git.pagers (an old key is rewritten in place)" \
  'has "^  diffRenderers:" "$REPO/config/lazygit/config.yml" && ! has "^[[:space:]]*pagers:" "$REPO/config/lazygit/config.yml"'
expect "lazygit opens files in nvim, shows nerd-font icons and the files as a tree" \
  'has "^  editPreset: nvim$" "$REPO/config/lazygit/config.yml" && has "^  nerdFontsVersion: \"3\"$" "$REPO/config/lazygit/config.yml" && has "^  showFileTree: true$" "$REPO/config/lazygit/config.yml"'

# ---- starship ----
if installed starship; then
  expect "starship's git status shows counts, and starship reads the file without a warning" \
    'has "^ahead = " "$REPO/config/starship.toml" && has "^behind = " "$REPO/config/starship.toml" && STARSHIP_CONFIG="$REPO/config/starship.toml" starship print-config >/dev/null 2>"$T/p4star.err" && [ ! -s "$T/p4star.err" ]'
else expect "starship's git status shows counts (starship is not installed here: not read)" 'has "^ahead = " "$REPO/config/starship.toml" && has "^behind = " "$REPO/config/starship.toml"'; fi

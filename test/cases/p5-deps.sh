# test/cases/p5-deps.sh: the dependency list, its scripts, install/link's undo and the dots command. Read by
# test/run.sh, which gives it expect, has, lnk, snapshot, REPO, T, H and BARE. Every check runs in made-up home
# folders, with fake package managers where one is called: nothing is installed and nothing is fetched.

CASE_EXPECT=83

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
{ printf 'p5 new\tshell\tp5-new>=2.0.0\tbrew:p5-new\tapt:p5-new\twinget:No.Such\t-\trequired\ta test row\n'
  printf 'p5 old\tshell\tp5-old>=2.0.0\tbrew:p5-old\tspecial:p5_old\twinget:No.Such\t-\trequired\ta test row\n'
  printf 'p5 cargo\tshell\tp5-cargo\tbrew:p5-cargo\tapt:p5-cargo\twinget:No.Such\t-\trequired\ta test row\n'; } >"$D9/list.tsv"
p5_deps9() { env -i HOME="$D9/home" PATH="$D9/bin:$D9/home/.cargo/bin:$BARE" DEPS_TEST=1 DEPS_LIST="$D9/list.tsv" "$@" --check; }
p5_deps9 zsh "$REPO/deps/dependencies-macos.zsh" >"$D9/mac.out" 2>&1; r91=$?
p5_deps9 /bin/bash "$REPO/deps/dependencies-debian.bash" >"$D9/deb.out" 2>&1; r92=$?
expect "--check gives a row with a floor its version and passes it when it reaches the floor (both scripts)" 'has "^ok        p5 new  2\.4\.1  " "$D9/mac.out" && has "^ok        p5 new  2\.4\.1  " "$D9/deb.out"'
expect "a tool older than its floor is OLD, with both versions, and makes --check fail (both scripts)" '[ "$r91" = 1 ] && [ "$r92" = 1 ] && has "^OLD       p5 old  1\.9\.0, 2\.0\.0 or later wanted" "$D9/mac.out" && has "^OLD       p5 old  1\.9\.0, 2\.0\.0 or later wanted" "$D9/deb.out"'
expect "--check says where a tool comes from, and that the list's way will not update it (both scripts)" 'has "^ok        p5 cargo  \(cargo: not brew:p5-cargo, so brew will not update it\)$" "$D9/mac.out" && has "^ok        p5 cargo  \(cargo: not apt:p5-cargo, so apt will not update it\)$" "$D9/deb.out"'
expect "the summary counts the tools found where the list does not put them: here both, a hand copy and cargo's (both scripts)" 'has "^SUMMARY \(check\): 2 there \(2 from elsewhere\)" "$D9/mac.out" && has "^SUMMARY \(check\): 2 there \(2 from elsewhere\)" "$D9/deb.out"'

# ---- Debian's specials, with a fake curl and a fake sudo: the driver Microsoft's way, gitleaks and delta from
# their releases, a checksum that does not match refused. Nothing is fetched and nothing runs as root. ----
D10="$T/deps10"; FX="$D10/fixtures"; FK="$D10/fake"; mkdir -p "$FX" "$FK" "$D10/home"
printf '#!/bin/sh\n# a fake curl: serves files from the fixtures by the last part of the address, and writes down each address\nout=""; url=""\nwhile [ $# -gt 0 ]; do case "$1" in -o) out="$2"; shift ;; http*) url="$1" ;; esac; shift; done\necho "$url" >>"%s/curl.log"\nf="%s/${url##*/}"\n[ -f "$f" ] || exit 22\nif [ -n "$out" ]; then cp "$f" "$out"; else cat "$f"; fi\n' "$D10" "$FX" >"$FK/curl"
printf '#!/bin/sh\n# a fake sudo: writes down what it was asked to run, runs nothing\necho "sudo $*" >>"%s/sudo.log"\n' "$D10" >"$FK/sudo"
chmod +x "$FK/curl" "$FK/sudo"
printf 'ID=debian\nVERSION_ID="13"\n' >"$D10/os-release"; echo yes >"$D10/answer"; : >"$FX/packages-microsoft-prod.deb"
mkdir -p "$D10/pack/delta-0.22.0-x86_64-unknown-linux-gnu"
printf '#!/bin/sh\necho "gitleaks version 8.30.1"\n' >"$D10/pack/gitleaks"; printf '#!/bin/sh\necho "delta 0.22.0"\n' >"$D10/pack/delta-0.22.0-x86_64-unknown-linux-gnu/delta"
chmod +x "$D10/pack/gitleaks" "$D10/pack/delta-0.22.0-x86_64-unknown-linux-gnu/delta"
(cd "$D10/pack" && tar -czf "$FX/gitleaks_8.30.1_linux_x64.tar.gz" gitleaks && tar -czf "$FX/delta-0.22.0-x86_64-unknown-linux-gnu.tar.gz" delta-0.22.0-x86_64-unknown-linux-gnu)
printf '%s  gitleaks_8.30.1_linux_x64.tar.gz\n' "$(shasum -a 256 "$FX/gitleaks_8.30.1_linux_x64.tar.gz" | cut -d' ' -f1)" >"$FX/gitleaks_8.30.1_checksums.txt"
{ printf 'sql server driver\twork\todbc:ODBC Driver 18\tspecial:msodbcsql\tspecial:msodbcsql\twinget:Microsoft.msodbcsql.18\t-\trequired\ta test row\n'
  printf 'gitleaks\twork\tgitleaks>=8.25.0\tbrew:gitleaks\tspecial:gitleaks\twinget:Gitleaks.Gitleaks\tv8.30.1\trequired\ta test row\n'
  printf 'git-delta\tshell\tdelta\tbrew:git-delta\tspecial:delta\twinget:dandavison.delta\t0.22.0\trequired\ta test row\n'; } >"$D10/list.tsv"
p5_deb10() { env -i HOME="$D10/home" PATH="$FK:$BARE" DEPS_TEST=1 DEPS_ARCH=x86_64 DEPS_LIST="$D10/list.tsv" DEPS_OS_RELEASE="$D10/os-release" DEPS_TTY="$D10/answer" /bin/bash "$REPO/deps/dependencies-debian.bash"; }
p5_deb10 >"$D10/run1.out" 2>&1
expect "Debian's driver comes from Microsoft's own package for the release, with the library its page names, the old list removed" 'has "^https://packages.microsoft.com/config/debian/13/packages-microsoft-prod.deb$" "$D10/curl.log" && ! has "microsoft.asc" "$D10/curl.log" && has "^sudo rm -f /etc/apt/sources.list.d/mssql-release.list$" "$D10/sudo.log" && has "^sudo dpkg -i " "$D10/sudo.log" && has "^sudo ACCEPT_EULA=Y apt-get install -y msodbcsql18 libgssapi-krb5-2$" "$D10/sudo.log"'
expect "Debian's gitleaks comes from its release at the row's version, checked against the project's own checksums" 'has "^https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz$" "$D10/curl.log" && has "gitleaks_8.30.1_checksums.txt$" "$D10/curl.log" && [ -x "$D10/home/.local/bin/gitleaks" ] && has "installed: gitleaks" "$D10/run1.out"'
expect "Debian's delta comes from its release at the row's version (Debian 12 has no git-delta package)" 'has "^https://github.com/dandavison/delta/releases/download/0.22.0/delta-0.22.0-x86_64-unknown-linux-gnu.tar.gz$" "$D10/curl.log" && [ -x "$D10/home/.local/bin/delta" ] && has "installed: git-delta" "$D10/run1.out"'
rm -f "$D10/home/.local/bin/gitleaks"; printf '%s  gitleaks_8.30.1_linux_x64.tar.gz\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$FX/gitleaks_8.30.1_checksums.txt"
p5_deb10 >"$D10/run2.out" 2>&1
expect "a download whose sha256 is not the one its project publishes is refused, and nothing is installed" 'has "is not the one its project publishes" "$D10/run2.out" && has "NOT installed: gitleaks" "$D10/run2.out" && [ ! -e "$D10/home/.local/bin/gitleaks" ]'

# ---- uv from its own installer at the row's version, and the Python tools through it (pre-commit, pynvim) ----
D11="$T/deps11"; mkdir -p "$D11/fake" "$D11/fixtures" "$D11/home"
printf '#!/bin/sh\nout=""; url=""\nwhile [ $# -gt 0 ]; do case "$1" in -o) out="$2"; shift ;; http*) url="$1" ;; esac; shift; done\necho "$url" >>"%s/curl.log"\nf="%s/${url##*/}"\n[ -f "$f" ] || exit 22\nif [ -n "$out" ]; then cp "$f" "$out"; else cat "$f"; fi\n' "$D11" "$D11/fixtures" >"$D11/fake/curl"
printf '#!/bin/sh\n# uv'"'"'s installer, made up: puts a uv in ~/.local/bin that writes down each call and makes the tool it installs\nmkdir -p "$HOME/.local/bin"\nprintf '"'"'#!/bin/sh\\necho "uv $*" >>"%s/uv.log"\\n[ "$1 $2" = "tool install" ] && printf "#!/bin/sh\\\\n" >"$HOME/.local/bin/$3" && chmod +x "$HOME/.local/bin/$3"\\n'"'"' >"$HOME/.local/bin/uv"\nchmod +x "$HOME/.local/bin/uv"\n' "$D11" >"$D11/fixtures/install.sh"
chmod +x "$D11/fake/curl"
{ printf 'uv\twork\tuv\tspecial:uv\tspecial:uv\twinget:astral-sh.uv\t0.13.10\trequired\ta test row\n'
  printf 'pre-commit\twork\tpre-commit\tspecial:uv_tool:pre-commit\tspecial:uv_tool:pre-commit\tspecial:uv_tool:pre-commit\t-\trequired\ta test row\n'; } >"$D11/list.tsv"
p5_env11() { env -i HOME="$D11/home" PATH="$D11/fake:$D11/home/.local/bin:$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D11/list.tsv" "$@"; }
p5_env11 zsh "$REPO/deps/dependencies-macos.zsh" >"$D11/mac.out" 2>&1
expect "macOS: uv comes from its own installer at the row's version, and pre-commit through uv tool install" 'has "^https://astral.sh/uv/0.13.10/install.sh$" "$D11/curl.log" && has "^uv tool install pre-commit$" "$D11/uv.log" && has "installed: uv" "$D11/mac.out" && has "installed: pre-commit" "$D11/mac.out"'
rm -rf "$D11/home"; mkdir -p "$D11/home"; : >"$D11/curl.log"; : >"$D11/uv.log"
p5_env11 /bin/bash "$REPO/deps/dependencies-debian.bash" >"$D11/deb.out" 2>&1
expect "Debian: the same: uv from its own installer at the row's version, then pre-commit through it" 'has "^https://astral.sh/uv/0.13.10/install.sh$" "$D11/curl.log" && has "^uv tool install pre-commit$" "$D11/uv.log" && has "installed: pre-commit" "$D11/deb.out"'
expect "the list holds pre-commit as a required row through uv, and the editor's python provider through uv on macOS" 'has "^pre-commit	work	pre-commit	special:uv_tool:pre-commit	special:uv_tool:pre-commit	special:uv_tool:pre-commit	-	required	" "$REPO/deps/list.tsv" && has "^python provider	editor	[^	]*	special:uv_tool:pynvim	" "$REPO/deps/list.tsv" && ! has "^special_pynvim\(\)" "$REPO/deps/dependencies-macos.zsh"'

# ---- the new links, in a copy of the repository that holds what they point at: the small tools' folders, readline's
# file, the dots command; and PowerShell's profile on macOS and Linux, a two-line stub like the shells' start files ----
C12="$T/copy-links"; H12="$T/home12"; mkdir -p "$H12"; cp -R "$REPO" "$C12"
mkdir -p "$C12/config/bat" "$C12/config/fd" "$C12/config/ripgrep" "$C12/config/lsd" "$C12/config/readline" "$C12/shell/powershell"
: >"$C12/config/readline/inputrc"; : >"$C12/shell/powershell/profile.ps1"; [ -e "$C12/bin/dots" ] || : >"$C12/bin/dots"
snapshot "$H12" >"$T/h12.before"
bash "$C12/install/link" --no-plugins --home "$H12" >"$T/h12.out" 2>&1
expect "the small tools' folders, readline's file and the dots command are links into the repository" '[ "$(readlink "$H12/.config/bat")" = "$C12/config/bat" ] && [ "$(readlink "$H12/.config/fd")" = "$C12/config/fd" ] && [ "$(readlink "$H12/.config/ripgrep")" = "$C12/config/ripgrep" ] && [ "$(readlink "$H12/.config/lsd")" = "$C12/config/lsd" ] && [ "$(readlink "$H12/.inputrc")" = "$C12/config/readline/inputrc" ] && [ "$(readlink "$H12/.local/bin/dots")" = "$C12/bin/dots" ]'
P12="$H12/.config/powershell/Microsoft.PowerShell_profile.ps1"
expect "PowerShell's profile is a two-line stub that dot-sources the repository's profile, in a folder made for it" '[ -f "$P12" ] && [ ! -L "$P12" ] && [ "$(wc -l <"$P12" | tr -d " ")" = 2 ] && [ "$(sed -n 2p "$P12")" = ". \"$C12/shell/powershell/profile.ps1\"" ]'
bash "$C12/install/link" --no-plugins --home "$H12" --undo >"$T/h12-undo.out" 2>&1
expect "their --undo leaves the home as it was, the profile's folder too" 'snapshot "$H12" | cmp -s - "$T/h12.before"'

# ---- dots: update, doctor, edit, reload. Fake package managers write down each call; nothing is installed. ----
D13="$T/dots13"; FK13="$D13/fake"; mkdir -p "$FK13" "$D13/home/.local/bin" "$D13/home/.config/uv"
for c in brew uv npm nvim bun git; do
  printf '#!/bin/sh\necho "%s $*${HOMEBREW_ACCEPT_EULA:+ (with HOMEBREW_ACCEPT_EULA)}" >>"%s/calls.log"\n' "$c" "$D13" >"$FK13/$c"; chmod +x "$FK13/$c"
done
printf '#!/bin/sh\necho "cargo $*" >>"%s/calls.log"\necho "error: rustup could not choose a version of cargo to run" >&2\nexit 1\n' "$D13" >"$FK13/cargo"; chmod +x "$FK13/cargo"
printf '#!/bin/sh\necho "npm $*" >>"%s/calls.log"\nexit 1\n' "$D13" >"$D13/npm-fails"; chmod +x "$D13/npm-fails"
printf '#!/bin/sh\necho "brew $*" >>"%s/calls.log"\necho "${HOMEBREW_NO_INSTALL_CLEANUP:-cleanup allowed}" >>"%s/brew-env.log"\n' "$D13" "$D13" >"$FK13/brew"
cp "$FK13/uv" "$D13/home/.local/bin/uv"; : >"$D13/home/.config/uv/uv-receipt.json"       # uv's installer's copy, with its receipt
mkdir -p "$D13/prefix"                                                # a made-up Homebrew prefix: no driver in it
p5_dots() { env -i HOME="$D13/home" PATH="$FK13:$D13/home/.local/bin:$BARE" HOMEBREW_PREFIX="$D13/prefix" DOTS_OS=macos /bin/bash "$REPO/bin/dots" "$@"; }
p5_dots update --dry-run >"$D13/dry.out" 2>&1; rd=$?
expect "dots update --dry-run says each step's command and runs none" '[ "$rd" = 0 ] && [ ! -s "$D13/calls.log" ] && has "brew update" "$D13/dry.out" && has "uv tool upgrade --all" "$D13/dry.out" && has "npm update -g" "$D13/dry.out"'
# ---- kitty's app icon, the same as Terminal's: dots update copies it again on macOS only (a system update may
# change Terminal's), and the terminal's installer runs install/kitty-icon after the links ----
env -i HOME="$D13/home" PATH="$FK13:$D13/home/.local/bin:$BARE" DOTS_OS=linux /bin/bash "$REPO/bin/dots" update --dry-run >"$D13/dry-linux.out" 2>&1
expect "dots update on macOS gives kitty Terminal's icon again (install/kitty-icon), and on Linux names no such step" 'has "kitty.s icon, the same as Terminal.s: sh $REPO/install/kitty-icon$" "$D13/dry.out" && ! has "kitty-icon" "$D13/dry-linux.out"'
expect "the terminal's installer runs install/kitty-icon after the links, with its --check" 'grep -q "^sh \"\$HERE/kitty-icon\" \$CHECK || rc=1$" "$REPO/install/terminal-and-editor" && [ "$(grep -n "kitty-icon\" \$CHECK" "$REPO/install/terminal-and-editor" | cut -d: -f1)" -gt "$(grep -n "link\" \$CHECK" "$REPO/install/terminal-and-editor" | cut -d: -f1)" ]'
p5_dots update >"$D13/update.out" 2>&1; ru=$?
expect "dots update updates through each manager there: Homebrew, uv and its tools, npm's global packages; the editor's plugins to the lock's commits" 'has "^brew update$" "$D13/calls.log" && has "^brew upgrade$" "$D13/calls.log" && has "^uv self update$" "$D13/calls.log" && has "^uv tool upgrade --all$" "$D13/calls.log" && has "^npm update -g$" "$D13/calls.log" && has "^nvim --headless \+Lazy! restore \+qa$" "$D13/calls.log" && ! has "Lazy! sync" "$D13/calls.log" && has "Lazy update" "$D13/update.out"'
expect "dots update never accepts a licence for the person, never removes (Homebrew keeps its old versions), and says what cargo cannot do instead of failing on it" '! has "HOMEBREW_ACCEPT_EULA" "$D13/calls.log" && ! has "uninstall|remove|cleanup|autoremove|prune|--force| rm |rm -" "$D13/calls.log" && [ -s "$D13/brew-env.log" ] && ! has "cleanup allowed" "$D13/brew-env.log" && ! has "^cargo install" "$D13/calls.log" && has "cargo" "$D13/update.out" && has "brew install lsd bat fd ripgrep" "$D13/update.out" && [ "$ru" = 0 ]'
cp "$D13/npm-fails" "$FK13/npm"; : >"$D13/calls.log"
p5_dots update >"$D13/update2.out" 2>&1; ru2=$?
expect "a step that fails is said, the next steps still run, and dots ends with the number of steps that failed" '[ "$ru2" = 1 ] && has "^FAILED +npm" "$D13/update2.out" && has "^nvim --headless" "$D13/calls.log" && has "1 step\(s\) failed" "$D13/update2.out"'
p5_dots nonsense >"$D13/bad.out" 2>&1; rb=$?; p5_dots >"$D13/usage.out" 2>&1
expect "dots with no command prints its usage; an unknown one is refused" '[ "$rb" = 2 ] && has "^usage: dots .*update.*doctor.*edit.*reload" "$D13/usage.out" && has "unknown command: nonsense" "$D13/bad.out"'

# ---- install/macos-defaults: says what it would set; it sets nothing without --apply, a terminal and a typed yes ----
D14="$T/defaults14"; mkdir -p "$D14/fake" "$D14/home"
printf '#!/bin/sh\necho "defaults $*" >>"%s/calls.log"\n[ "$1" = read ] && exit 1\nexit 0\n' "$D14" >"$D14/fake/defaults"; chmod +x "$D14/fake/defaults"
p5_def() { env -i HOME="$D14/home" PATH="$D14/fake:$BARE" /bin/bash "$REPO/install/macos-defaults" "$@" </dev/null; }
p5_def >"$D14/check.out" 2>&1; r141=$?
expect "install/macos-defaults alone says each setting it would make and changes nothing" '[ "$r141" = 0 ] && [ "$(grep -c "^WOULD " "$D14/check.out")" -ge 4 ] && ! has "^defaults write" "$D14/calls.log" && has "Nothing was changed" "$D14/check.out"'
p5_def --apply >"$D14/apply.out" 2>&1; r142=$?
expect "install/macos-defaults --apply without a terminal refuses and writes nothing" '[ "$r142" = 1 ] && ! has "^defaults write" "$D14/calls.log" && has "needs a terminal" "$D14/apply.out"'

# ---- the one list and its scripts (these checks came from test/run.sh's section 6 when the list grew to nine
# fields: name group check macos debian windows pin need why) ----
L="$REPO/deps/list.tsv"
expect "every row of the list has nine fields, a known group and a known need" '[ -z "$(awk -F"\t" "!/^#/ && NF>0 && (NF!=9 || \$2 !~ /^(core|shell|editor|apps|desktop|work)\$/ || \$8 !~ /^(required|optional)\$/)" "$L")" ] && [ "$(awk -F"\t" "!/^#/ && NF==9" "$L" | wc -l | tr -d " ")" -ge 40 ]'
expect "every way the list names is one the scripts know (macOS, Debian, Windows)" '[ -z "$(awk -F"\t" "!/^#/ && NF==9 && \$4 !~ /^(brew:|cask:|npm:|special:|psmodule:|system\$|-\$)/" "$L")" ] && [ -z "$(awk -F"\t" "!/^#/ && NF==9 && \$5 !~ /^(apt:|npm:|special:|psmodule:|-\$)/" "$L")" ] && [ -z "$(awk -F"\t" "!/^#/ && NF==9 && \$6 !~ /^(winget:|scoop:|npm:|special:|psmodule:|system\$|-\$)/" "$L")" ]'
miss9=""
for s in $(awk -F'\t' '!/^#/ && NF==9 && $4 ~ /^special:/{split($4,a,":"); print a[2]}' "$L" | sort -u); do grep -q "^special_$s() " "$REPO/deps/dependencies-macos.zsh" || miss9="$miss9 macos:$s"; done
for s in $(awk -F'\t' '!/^#/ && NF==9 && $5 ~ /^special:/{split($5,a,":"); print a[2]}' "$L" | sort -u); do grep -q "^special_$s() " "$REPO/deps/dependencies-debian.bash" || miss9="$miss9 debian:$s"; done
expect "each POSIX script has a function for every special the list gives it" '[ -z "$miss9" ]'
expect "no special function is left in a POSIX script that the list no longer names" '[ -z "$(for s in $(sed -n "s/^special_\([a-z_]*\)() .*/\1/p" "$REPO/deps/dependencies-macos.zsh"); do awk -F"\t" -v s="special:$s" "index(\$4, s)==1{f=1} END{exit f?0:1}" "$L" || echo "macos:$s"; done; for s in $(sed -n "s/^special_\([a-z_]*\)() .*/\1/p" "$REPO/deps/dependencies-debian.bash"); do awk -F"\t" -v s="special:$s" "index(\$5, s)==1{f=1} END{exit f?0:1}" "$L" || echo "debian:$s"; done)" ]'
expect "the editor's rows hold both optional providers of its health check (node and python)" 'has "^node provider	editor	" "$L" && has "^python provider	editor	.*py:pynvim.*	optional	" "$L"'
expect "every special that downloads or pipes into a shell names its version in the pin field, and every pin is a version" '[ -z "$(awk -F"\t" "!/^#/ && NF==9 && (\$4 ~ /^special:(nvm|node|uv|claude)\$/ || \$5 ~ /^special:(starship|fzf|lazygit|nvm|node|uv|bun|kitty|neovim|nerd_font|gitleaks|delta|tree_sitter|stylua|zoxide|atuin|yq|claude|awscli)\$/) && \$7 !~ /^(bun-)?v?[0-9]+\.[0-9]+(\.[0-9]+)?\$/" "$L")" ] && [ -z "$(awk -F"\t" "!/^#/ && NF==9 && \$7 != \"-\" && \$7 !~ /^(bun-)?v?[0-9]+\.[0-9]+(\.[0-9]+)?\$/" "$L")" ]'
expect "node is pinned to 26, the active long-term line, and its check names the same version as its pin" 'awk -F"\t" "\$1==\"node\" {f=1; ok=(\$7 ~ /^v26\./ && index(\$3, \$7 \"/bin/node\") > 0)} END{exit !(f && ok)}" "$L"'
DEPS_TEST=1 zsh "$REPO/deps/dependencies-macos.zsh" --check >"$T/p5-deps-mac.out" 2>&1; p5_rc_mac=$?
DEPS_TEST=1 /bin/bash "$REPO/deps/dependencies-debian.bash" --check >"$T/p5-deps-deb.out" 2>&1; p5_rc_deb=$?
expect "both POSIX scripts report with --check and install nothing" '[ "$p5_rc_mac" -le 1 ] && [ "$p5_rc_deb" -le 1 ] && has "^SUMMARY \(check\): .* Nothing was installed" "$T/p5-deps-mac.out" && has "^SUMMARY \(check\): .* Nothing was installed" "$T/p5-deps-deb.out" && ! has "^BAD ROW" "$T/p5-deps-mac.out" && ! has "^BAD ROW" "$T/p5-deps-deb.out"'
{ printf 'made-up tool\tshell\tno-such-command-xyz\tbrew:no-such\tapt:no-such\twinget:No.Such\t-\trequired\ta test row\n'
  printf 'made-up extra\teditor\tno-such-command-xyz\tbrew:no-such\tapt:no-such\twinget:No.Such\t-\toptional\ta test row\n'
  printf 'made-up module\tshell\tpy:sys\tbrew:no-such\tapt:no-such\twinget:No.Such\t-\trequired\ta test row\n'
  printf 'made-up lost module\tshell\tpy:no_such_module_xyz\tbrew:no-such\tapt:no-such\twinget:No.Such\t-\toptional\ta test row\n'; } >"$T/p5-list-test.tsv"
DEPS_TEST=1 DEPS_LIST="$T/p5-list-test.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$T/p5-miss-mac.out" 2>&1; p5_m1=$?
DEPS_TEST=1 DEPS_LIST="$T/p5-list-test.tsv" /bin/bash "$REPO/deps/dependencies-debian.bash" --check >"$T/p5-miss-deb.out" 2>&1; p5_m2=$?
expect "a missing required row is named by both and makes --check fail; an optional one does not count" '[ "$p5_m1" = 1 ] && [ "$p5_m2" = 1 ] && has "^MISSING   made-up tool  \(brew:no-such\)" "$T/p5-miss-mac.out" && has "^MISSING   made-up tool  \(apt:no-such\)" "$T/p5-miss-deb.out" && has "1 missing, 2 optional" "$T/p5-miss-mac.out" && has "1 missing, 2 optional" "$T/p5-miss-deb.out"'
expect "a python module is looked for by importing it, in both POSIX scripts" 'has "^ok        made-up module$" "$T/p5-miss-mac.out" && has "^ok        made-up module$" "$T/p5-miss-deb.out" && has "^optional  made-up lost module" "$T/p5-miss-mac.out" && has "^optional  made-up lost module" "$T/p5-miss-deb.out"'
# ---- the tests run the macOS script on Linux too, where /usr/bin/python3 is a real python and there is no
# xcode-select: Apple's doors to its command line tools are a macOS thing (a uname that says Linux, an xcode-select
# that fails); run where /usr/bin/python3 itself runs (not macOS, or Apple's tools installed) ----
D26="$T/door26"; mkdir -p "$D26/fake" "$D26/home"
printf '#!/bin/sh\necho Linux\n' >"$D26/fake/uname"; printf '#!/bin/sh\nexit 2\n' >"$D26/fake/xcode-select"; chmod +x "$D26/fake/uname" "$D26/fake/xcode-select"
printf 'made-up module\tshell\tpy:sys\tbrew:no-such\tapt:no-such\twinget:No.Such\t-\trequired\ta test row\n' >"$D26/list.tsv"
p5_door="on a system that is not macOS, the macOS script takes /usr/bin/python3 for a python, not for Apple's door (the hosted Linux run)"
if [ ! -x /usr/bin/python3 ] || { [ "$(uname -s)" = Darwin ] && ! xcode-select -p >/dev/null 2>&1; }; then p5_door="$p5_door (SKIPPED: /usr/bin/python3 does not run here)"; p5_door_run=skip
else p5_door_run=run; env -i HOME="$D26/home" PATH="$D26/fake:$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D26/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D26/mac.out" 2>&1; fi
expect "$p5_door" '[ "$p5_door_run" = skip ] || has "^ok        made-up module$" "$D26/mac.out"'
DEPS_TEST=1 DEPS_LIST="$T/p5-list-test.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check --only editor >"$T/p5-only.out" 2>&1; p5_m3=$?
expect "--only keeps to the groups named" '[ "$p5_m3" = 0 ] && ! has "made-up tool" "$T/p5-only.out" && has "optional  made-up extra" "$T/p5-only.out"'

# ---- Windows: deps/dependencies-windows.ps1 and bin/dots.ps1, read as text (pwsh parses them where it is
# installed; this machine's tests never fetch a PowerShell) ----
W="$REPO/deps/dependencies-windows.ps1"; WD="$REPO/bin/dots.ps1"
expect "the Windows script takes the same flags as its twins (-Check, -WithOptional, -Only) and reads the list's windows and pin fields" '[ -f "$W" ] && has "\[switch\]\\\$Check" "$W" && has "\[switch\]\\\$WithOptional" "$W" && has "\[string\]\\\$Only" "$W" && has "windows = \\\$f\[5\]" "$W" && has "pin = \\\$f\[6\]" "$W"'
missw=""
for s in $(awk -F'\t' '!/^#/ && NF==9 && $6 ~ /^special:/{split($6,a,":"); print a[2]}' "$REPO/deps/list.tsv" | sort -u); do grep -q "^function special_$s " "$W" 2>/dev/null || missw="$missw $s"; done
expect "the Windows script has a function for every special the list gives Windows, and none the list no longer names" '[ -f "$W" ] && [ -z "$missw" ] && [ -z "$(for s in $(sed -n "s/^function special_\([a-z_]*\) .*/\1/p" "$W"); do awk -F"\t" -v s="special:$s" "index(\$6, s)==1{f=1} END{exit f?0:1}" "$REPO/deps/list.tsv" || echo "$s"; done)" ]'
expect "neither Windows script accepts a licence or an agreement for the person" '[ -f "$W" ] && [ -f "$WD" ] && ! grep -q -i -E "accept-package-agreements|accept-source-agreements|ACCEPT_EULA|AcceptLicense" "$W" "$WD"'
expect "every installer the Windows script fetches and runs is at the row's pin" '[ -f "$W" ] && [ -z "$(grep -n -i -E "Invoke-RestMethod|\birm\b|Invoke-Expression|\biex\b" "$W" | grep -v "^[0-9]*: *#" | grep -v "\\\$Pin")" ]'
expect "dots.ps1 has update, doctor, edit and reload, and updates winget's packages only by the list's ids" '[ -f "$WD" ] && has "update" "$WD" && has "doctor" "$WD" && has "edit" "$WD" && has "reload" "$WD" && has "winget upgrade --id" "$WD" && ! has "winget upgrade --all" "$WD" && has "Lazy! restore" "$WD" && has "\[switch\]\\\$Plugins" "$WD"'
if command -v pwsh >/dev/null 2>&1; then
  p5_ps_parse() { pwsh -NoProfile -Command "\$e = \$null; [void][System.Management.Automation.Language.Parser]::ParseFile('$1', [ref]\$null, [ref]\$e); if (\$e) { \$e | ForEach-Object { \$_.Message }; exit 1 }" >/dev/null 2>&1; }
  expect "both Windows scripts parse in pwsh" '[ -f "$W" ] && [ -f "$WD" ] && p5_ps_parse "$W" && p5_ps_parse "$WD"'
else
  expect "both Windows scripts parse in pwsh (SKIPPED: no pwsh on this machine; only their text is checked)" '[ -f "$W" ] && [ -f "$WD" ]'
fi

# ---- dots reads node's pin from the list's pin field ----
mkdir -p "$D13/home/.nvm"; printf 'nvm() { echo "nvm $*" >>"%s/calls.log"; }\n' "$D13" >"$D13/home/.nvm/nvm.sh"
p5_dots update --dry-run >"$D13/dry-node.out" 2>&1
expect "dots update installs the node the list pins when it is not there (a dry run says nvm install with the pin)" 'has "nvm install $(awk -F"\t" "\$1==\"node\"{print \$7}" "$REPO/deps/list.tsv")" "$D13/dry-node.out"'

# ---- two node lines: 26 the default, the newest 24 beside it for a folder whose .nvmrc names 24 ----
expect "the list pins a second node, the 24 line, installed beside the default and never made it; its check names its pin" 'awk -F"\t" "\$1==\"node 24\" {f=1; ok=(\$7 ~ /^v24\./ && \$4 == \"special:node:beside\" && \$5 == \"special:node:beside\" && index(\$3, \$7 \"/bin/node\") > 0)} END{exit !(f && ok)}" "$REPO/deps/list.tsv"'
D15="$T/node15"; mkdir -p "$D15/home/.nvm"
printf 'nvm() { echo "nvm $*" >>"%s/nvm.log"; [ "$1" = install ] && mkdir -p "$NVM_DIR/versions/node/$2/bin" && : >"$NVM_DIR/versions/node/$2/bin/node"; return 0; }\n' "$D15" >"$D15/home/.nvm/nvm.sh"
{ printf 'node\tshell\tpath:.nvm/versions/node/v26.13.1/bin/node\tspecial:node\tspecial:node\t-\tv26.13.1\trequired\ta test row\n'
  printf 'node 24\tshell\tpath:.nvm/versions/node/v24.22.3/bin/node\tspecial:node:beside\tspecial:node:beside\t-\tv24.22.3\trequired\ta test row\n'; } >"$D15/list.tsv"
p5_env15() { env -i HOME="$D15/home" PATH="$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D15/list.tsv" "$@"; }
p5_env15 zsh "$REPO/deps/dependencies-macos.zsh" >"$D15/mac.out" 2>&1; cp "$D15/nvm.log" "$D15/nvm-mac.log" 2>/dev/null
rm -rf "$D15/home/.nvm/versions"; : >"$D15/nvm.log"
p5_env15 /bin/bash "$REPO/deps/dependencies-debian.bash" >"$D15/deb.out" 2>&1
expect "both POSIX scripts make the 26 the default and put the 24 beside it, never its default" 'has "^nvm install v26.13.1$" "$D15/nvm-mac.log" && has "^nvm alias default v26.13.1$" "$D15/nvm-mac.log" && has "^nvm install v24.22.3$" "$D15/nvm-mac.log" && ! has "alias default v24" "$D15/nvm-mac.log" && has "^nvm install v24.22.3$" "$D15/nvm.log" && ! has "alias default v24" "$D15/nvm.log" && has "installed: node 24" "$D15/deb.out"'
sed "s#$D15/nvm.log#$D13/calls.log#" "$D15/home/.nvm/nvm.sh" >"$D13/home/.nvm/nvm.sh"     # a new file: GNU sed has no -i ''
p5_dots update --dry-run >"$D13/dry-two.out" 2>&1
expect "dots update installs each pinned node that is not there, the default and the one beside it" 'has "nvm install v26.13.1" "$D13/dry-two.out" && has "nvm install v24.22.3" "$D13/dry-two.out" && ! has "alias default v24" "$D13/dry-two.out"'
mkdir -p "$D13/proj/sub" "$D13/home/.nvm/versions/node/v26.13.1/bin"; echo 24 >"$D13/proj/.nvmrc"
(cd "$D13/proj/sub" && p5_dots doctor >"$D13/doctor-nvmrc.out" 2>&1)
mkdir -p "$D13/home/.nvm/versions/node/v24.22.3/bin"
(cd "$D13/proj/sub" && p5_dots doctor >"$D13/doctor-nvmrc2.out" 2>&1)
expect "dots doctor says when the .nvmrc of this folder or one above names a node that is not installed, and when it is" 'has "^MISSING .*\.nvmrc.* names node 24, not installed: nvm install 24" "$D13/doctor-nvmrc.out" && has "^ok     .*\.nvmrc names node 24: v24.22.3 is installed" "$D13/doctor-nvmrc2.out"'

# ---- dots update: fzf's git copy follows the list's pin, never its main branch ----
mkdir -p "$D13/home/.fzf/.git"; printf '#!/bin/sh\necho "fzf-install $*" >>"%s/calls.log"\n' "$D13" >"$D13/home/.fzf/install"; chmod +x "$D13/home/.fzf/install"
: >"$D13/calls.log"; p5_dots update >"$D13/update-fzf.out" 2>&1
p5_fzf_pin="$(awk -F"\t" '$1=="fzf"{print $7}' "$REPO/deps/list.tsv")"
expect "dots update moves fzf's git copy to the list's pin (a tag), never pulls its main branch, then installs that version's binary" '[ -n "$p5_fzf_pin" ] && has "^git -C $D13/home/.fzf fetch --depth 1 origin tag $p5_fzf_pin$" "$D13/calls.log" && has "^git -C $D13/home/.fzf checkout --quiet $p5_fzf_pin$" "$D13/calls.log" && ! has "pull" "$D13/calls.log" && has "^fzf-install --bin$" "$D13/calls.log"'

# ---- dots update --plugins: the one way that moves the editor's plugin pins, and it says so ----
: >"$D13/calls.log"; p5_dots update --plugins >"$D13/update-plugins.out" 2>&1
expect "dots update --plugins moves the editor's plugins (Lazy! sync) and says the lock changed and must be committed" 'has "^nvim --headless \\+Lazy! sync \\+qa$" "$D13/calls.log" && ! has "Lazy! restore" "$D13/calls.log" && has "lazy-lock.json changed" "$D13/update-plugins.out" && has "commit" "$D13/update-plugins.out"'

# ---- PowerShell on macOS is Homebrew's formula (its cask is gone; only a preview cask is left) ----
expect "the powershell row takes Homebrew's powershell formula on macOS, not a cask" 'awk -F"\t" "\$1==\"powershell\" {f=1; ok=(\$4 == \"brew:powershell\")} END{exit !(f && ok)}" "$REPO/deps/list.tsv"'

# ---- Homebrew's tap trust and the driver's OpenSSL, through a fake Homebrew prefix: the person answers each ----
D16="$T/brew16"; P16="$D16/prefix"; FK16="$D16/fake"; mkdir -p "$FK16" "$D16/home" "$P16/opt/msodbcsql18" "$P16/Cellar/openssl@3/3.6.3" "$P16/Cellar/openssl@4/4.1.0"
p5_brew16_reset() { /bin/rm -f "$P16/opt/openssl"; ln -s ../Cellar/openssl@4/4.1.0 "$P16/opt/openssl"; : >"$D16/brew.log"; }
printf '#!/bin/sh\necho "brew $*" >>"%s/brew.log"\ncase "$1" in\n  untrust) [ $# = 1 ] && printf "Untrusted taps:\\n  microsoft/mssql-release\\nUntrusted formulae:\\n  microsoft/mssql-release/msodbcsql17\\n  microsoft/mssql-release/msodbcsql18\\n" ;;\n  list) printf "microsoft/mssql-release/msodbcsql18\\nwget\\n" ;;\nesac\nexit 0\n' "$D16" >"$FK16/brew"; chmod +x "$FK16/brew"
echo yes >"$D16/yes"; echo no >"$D16/no"
printf 'sql server driver\twork\tsh\tspecial:msodbcsql\t-\t-\t-\trequired\ta test row\n' >"$D16/list-ok.tsv"     # the driver's row, there already
printf 'sql server driver\twork\todbc:No Such Driver 99\tspecial:msodbcsql\t-\t-\t-\trequired\ta test row\n' >"$D16/list-driver.tsv"
p5_mac16() { env -i HOME="$D16/home" PATH="$FK16:$BARE" HOMEBREW_PREFIX="$P16" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$1" DEPS_TTY="$2" zsh "$REPO/deps/dependencies-macos.zsh" ${3:-}; }
p5_brew16_reset; p5_mac16 "$D16/list-ok.tsv" "$D16/yes" --check >"$D16/check.out" 2>&1; r161=$?
expect "--check says when the driver's OpenSSL link points to openssl@4, fails, and changes nothing" '[ "$r161" = 1 ] && has "openssl@4" "$D16/check.out" && has "SQL Server driver" "$D16/check.out" && [ "$(readlink "$P16/opt/openssl")" = ../Cellar/openssl@4/4.1.0 ]'
p5_brew16_reset; p5_mac16 "$D16/list-ok.tsv" "$D16/yes" >"$D16/yes.out" 2>&1
p5_link_yes="$(readlink "$P16/opt/openssl")"
p5_brew16_reset; p5_mac16 "$D16/list-ok.tsv" "$D16/no" >"$D16/no.out" 2>&1
expect "after its Homebrew steps the install offers the re-point to the newest openssl@3, made only on a yes, with the way back said" '[ "$p5_link_yes" = ../Cellar/openssl@3/3.6.3 ] && has "ln -sfn ../Cellar/openssl@4/4.1.0" "$D16/yes.out" && [ "$(readlink "$P16/opt/openssl")" = ../Cellar/openssl@4/4.1.0 ] && has "ln -sfn ../Cellar/openssl@3/3.6.3" "$D16/no.out"'
p5_brew16_reset; /bin/rm -rf "$P16/opt/msodbcsql18"; p5_mac16 "$D16/list-driver.tsv" "$D16/yes" >"$D16/drv-yes.out" 2>&1; cp "$D16/brew.log" "$D16/drv-yes.log"
p5_brew16_reset; p5_mac16 "$D16/list-driver.tsv" "$D16/no" >"$D16/drv-no.out" 2>&1; mkdir -p "$P16/opt/msodbcsql18"
expect "the driver's install trusts that one formula of Microsoft's tap, as Homebrew's Tap Trust says, only on a yes; never the whole tap" 'has "^brew tap microsoft/mssql-release https://github.com/Microsoft/homebrew-mssql-release$" "$D16/drv-yes.log" && has "^brew trust --formula microsoft/mssql-release/msodbcsql18$" "$D16/drv-yes.log" && has "^brew install microsoft/mssql-release/msodbcsql18$" "$D16/drv-yes.log" && ! has "^brew trust microsoft/mssql-release$" "$D16/drv-yes.log" && ! has "^brew (trust|install)" "$D16/brew.log"'
p5_dots16() { env -i HOME="$D16/home" PATH="$FK16:$BARE" HOMEBREW_PREFIX="$P16" DOTS_OS=macos DOTS_TTY="$1" /bin/bash "$REPO/bin/dots" "${@:2}"; }
p5_brew16_reset; p5_dots16 "$D16/yes" update >"$D16/dots-yes.out" 2>&1; p5_dots_link="$(readlink "$P16/opt/openssl")"; cp "$D16/brew.log" "$D16/dots-yes.log"
p5_brew16_reset; p5_dots16 "$D16/no" update >"$D16/dots-no.out" 2>&1
expect "dots update names an installed formula Homebrew skips as untrusted and trusts it, and re-points the driver's OpenSSL, each only on a yes" 'has "^brew trust --formula microsoft/mssql-release/msodbcsql18$" "$D16/dots-yes.log" && [ "$p5_dots_link" = ../Cellar/openssl@3/3.6.3 ] && ! has "^brew trust" "$D16/brew.log" && [ "$(readlink "$P16/opt/openssl")" = ../Cellar/openssl@4/4.1.0 ] && has "brew trust --formula microsoft/mssql-release/msodbcsql18" "$D16/dots-no.out" && ! has "msodbcsql17" "$D16/dots-no.out"'
p5_brew16_reset; p5_dots16 "$D16/yes" doctor >"$D16/doc-bad.out" 2>&1; p5_doc_link="$(readlink "$P16/opt/openssl")"
ln -sfn ../Cellar/openssl@3/3.6.3 "$P16/opt/openssl"; p5_dots16 "$D16/yes" doctor >"$D16/doc-ok.out" 2>&1
expect "dots doctor checks the driver's OpenSSL link whenever the driver is installed, and changes nothing" '[ "$p5_doc_link" = ../Cellar/openssl@4/4.1.0 ] && has "^PROBLEM .*openssl@4" "$D16/doc-bad.out" && has "^ok     the SQL Server driver.s OpenSSL" "$D16/doc-ok.out"'

# ---- the tools in daily use that were missing, and the desktop group (the work's apps) ----
expect "the list holds aws, fileicon and xleak, each from Homebrew on macOS, with its Windows id where winget has one" 'has "^awscli	work	aws	brew:awscli	special:awscli	winget:Amazon.AWSCLI	[0-9]" "$L" && has "^fileicon	shell	fileicon	brew:fileicon	-	-	-	" "$L" && has "^xleak	work	xleak	brew:xleak	-	winget:bgreenwell.xleak	-	optional	" "$L" && ! has "ast-grep/napi" "$L"'
expect "the desktop group holds the work's apps, each optional, a Homebrew cask, its app's path and its winget id" '[ "$(awk -F"\t" "\$2==\"desktop\" && \$8==\"optional\" && \$4 ~ /^cask:/ && \$3 ~ /^path:\/Applications\/.*\.app\|winget:/ && \$6 ~ /^winget:/" "$L" | wc -l | tr -d " ")" = 11 ] && [ -z "$(awk -F"\t" "\$2==\"desktop\" && \$8 != \"optional\"" "$L")" ]'
D17="$T/desktop17"; mkdir -p "$D17/fake" "$D17/home"
printf '#!/bin/sh\necho "brew $*" >>"%s/brew.log"\nexit 0\n' "$D17" >"$D17/fake/brew"; chmod +x "$D17/fake/brew"
{ printf 'made-up app\tdesktop\tpath:/Applications/No Such App.app|winget:No.Such\tcask:no-such-app\t-\twinget:No.Such\t-\toptional\ta test row\n'
  printf 'made-up extra\tshell\tno-such-command-xyz\tbrew:no-such\t-\t-\t-\toptional\ta test row\n'; } >"$D17/list.tsv"
env -i HOME="$D17/home" PATH="$D17/fake:$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D17/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --only desktop,shell >"$D17/only.out" 2>&1
expect "--only desktop installs the desktop group's optional apps; another group's optional rows still wait for --with-optional" 'has "^brew install --cask no-such-app$" "$D17/brew.log" && ! has "no-such$" "$D17/brew.log" && has "1 optional left out" "$D17/only.out"'
D18="$T/aws18"; mkdir -p "$D18/fake" "$D18/fixtures/aws" "$D18/home"
printf '#!/bin/sh\nout=""; url=""\nwhile [ $# -gt 0 ]; do case "$1" in -o) out="$2"; shift ;; http*) url="$1" ;; esac; shift; done\necho "$url" >>"%s/curl.log"\nf="%s/${url##*/}"\n[ -f "$f" ] || exit 22\nif [ -n "$out" ]; then cp "$f" "$out"; else cat "$f"; fi\n' "$D18" "$D18/fixtures" >"$D18/fake/curl"; chmod +x "$D18/fake/curl"
printf '#!/bin/sh\necho "install $*" >>"%s/install.log"\nwhile [ $# -gt 0 ]; do case "$1" in -b) mkdir -p "$2"; printf "#!/bin/sh\\n" >"$2/aws"; chmod +x "$2/aws"; shift ;; esac; shift; done\n' "$D18" >"$D18/fixtures/aws/install"; chmod +x "$D18/fixtures/aws/install"
(cd "$D18/fixtures" && zip -q -r awscli-exe-linux-x86_64-2.42.5.zip aws)
printf 'awscli\twork\taws\tbrew:awscli\tspecial:awscli\twinget:Amazon.AWSCLI\t2.42.5\trequired\ta test row\n' >"$D18/list.tsv"
env -i HOME="$D18/home" PATH="$D18/fake:$BARE" DEPS_TEST=1 DEPS_ARCH=x86_64 DEPS_LIST="$D18/list.tsv" /bin/bash "$REPO/deps/dependencies-debian.bash" >"$D18/out" 2>&1
expect "Debian's aws comes from Amazon's own v2 installer at the row's pin, into ~/.local without sudo" 'has "^https://awscli.amazonaws.com/awscli-exe-linux-x86_64-2.42.5.zip$" "$D18/curl.log" && has "^install -i $D18/home/.local/aws-cli -b $D18/home/.local/bin" "$D18/install.log" && has "installed: awscli" "$D18/out"'
expect "the Windows script finds an app by its winget id, and takes the desktop group's optional rows with -Only desktop" 'has "winget list --exact --id" "$W" && has "desktop" "$W"'

# ---- Pester: a floor, not an exact pin: 5.7.1, the hosted run's pin (6.2.0 is the version proven on a Mac) ----
expect "the pester row asks for Pester 5.7.1 or later in its check and its three ways" 'awk -F"\t" "\$1==\"pester\" {f=1; ok=(\$3==\"psmodule:Pester@5.7.1\" && \$4==\"psmodule:Pester@5.7.1\" && \$5==\"psmodule:Pester@5.7.1\" && \$6==\"psmodule:Pester@5.7.1\")} END{exit !(f && ok)}" "$REPO/deps/list.tsv"'

# ---- Ghostscript: the latest as a floor; which gs answers; a hand-built gs before Homebrew's is named, for a hand ----
expect "the ghostscript row asks for Homebrew's current release (10.08.0) or later" 'awk -F"\t" "\$1==\"ghostscript\" {f=1; ok=(\$3 ~ /^gs>=10\.08\.0\|/ && \$4==\"brew:ghostscript\")} END{exit !(f && ok)}" "$REPO/deps/list.tsv"'
D19="$T/gs19"; mkdir -p "$D19/hand" "$D19/prefix/bin" "$D19/home"
printf '#!/bin/sh\necho 10.06.0\n' >"$D19/hand/gs"; printf '#!/bin/sh\necho 10.08.0\n' >"$D19/prefix/bin/gs"; chmod +x "$D19/hand/gs" "$D19/prefix/bin/gs"
printf 'ghostscript\teditor\tgs>=10.08.0|gswin64c\tbrew:ghostscript\tapt:ghostscript\tscoop:ghostscript\t-\trequired\ta test row\n' >"$D19/list.tsv"
env -i HOME="$D19/home" PATH="$D19/hand:$D19/prefix/bin:$BARE" HOMEBREW_PREFIX="$D19/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D19/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D19/mac.out" 2>&1
expect "--check says which gs answers and its version, and names a gs before Homebrew's with the command to move it aside by hand" 'has "^OLD       ghostscript  10\.06\.0, 10\.08\.0 or later wanted" "$D19/mac.out" && has "^SHADOW    gs: $D19/hand/gs .*before Homebrew.s" "$D19/mac.out" && has "mv $D19/hand/gs $D19/hand/gs\.before-homebrew" "$D19/mac.out"'
# dots doctor runs the dependency check itself: it gets the same made-up list and no real Homebrew, as --check above
env -i HOME="$D19/home" PATH="$D19/hand:$D19/prefix/bin:$BARE" HOMEBREW_PREFIX="$D19/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D19/list.tsv" DOTS_OS=macos /bin/bash "$REPO/bin/dots" doctor >"$D19/doctor.out" 2>&1
expect "dots doctor says which gs answers, its version, and the gs before Homebrew's with the command to move it aside" 'has "^gs     $D19/hand/gs answers: Ghostscript 10\.06\.0" "$D19/doctor.out" && has "^SHADOW .*$D19/hand/gs" "$D19/doctor.out" && has "mv $D19/hand/gs $D19/hand/gs\.before-homebrew" "$D19/doctor.out" && [ -x "$D19/hand/gs" ]'
expect "dots doctor on macOS checks kitty's icon and changes nothing (install/kitty-icon --check)" 'has "kitty.s icon \(install/kitty-icon --check\): sh $REPO/install/kitty-icon --check$" "$D19/doctor.out" && [ ! -e "$D19/home/.config/kitty/kitty.app.icns" ]'
printf 'ghostscript\teditor\tgs>=10.08.0|gswin64c\tbrew:ghostscript\tapt:ghostscript\tscoop:ghostscript\t-\trequired\ta test row\n' >"$D19/list-deb.tsv"
env -i HOME="$D19/home" PATH="$D19/hand:$BARE" DEPS_TEST=1 DEPS_LIST="$D19/list-deb.tsv" /bin/bash "$REPO/deps/dependencies-debian.bash" --check >"$D19/deb.out" 2>&1; r19=$?
expect "on Debian an apt row below its floor is said (apt has no newer one) and does not fail the check" '[ "$r19" = 0 ] && has "^OLD       ghostscript  10\.06\.0, 10\.08\.0 or later wanted .*apt has no newer" "$D19/deb.out"'

# ---- after installing a node beside the default, the scripts go back to the default: npm rows land in it ----
expect "after the 24 is installed beside it, both POSIX scripts go back to the default node before the rows after it" 'awk "/^nvm install v24.22.3\$/{b=1; next} b && /^nvm use default\$/{ok=1} END{exit !ok}" "$D15/nvm-mac.log" && awk "/^nvm install v24.22.3\$/{b=1; next} b && /^nvm use default\$/{ok=1} END{exit !ok}" "$D15/nvm.log"'

# ---- a SHADOW line prints the mv ONLY when Homebrew's copy is installed; otherwise "first: brew install", no mv ----
D20="$T/gs20"; mkdir -p "$D20/hand" "$D20/prefix/bin" "$D20/home"
printf '#!/bin/sh\necho 10.06.0\n' >"$D20/hand/gs"; chmod +x "$D20/hand/gs"            # no gs in Homebrew's folder here
env -i HOME="$D20/home" PATH="$D20/hand:$D20/prefix/bin:$BARE" HOMEBREW_PREFIX="$D20/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D19/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D20/mac.out" 2>&1
env -i HOME="$D20/home" PATH="$D20/hand:$D20/prefix/bin:$BARE" HOMEBREW_PREFIX="$D20/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D19/list.tsv" DOTS_OS=macos /bin/bash "$REPO/bin/dots" doctor >"$D20/doctor.out" 2>&1
expect "with no Homebrew copy installed, a SHADOW line says first: brew install, and prints no mv (both the check and doctor)" 'has "^SHADOW .*$D20/hand/gs.*first: brew install ghostscript" "$D20/mac.out" && ! grep "^SHADOW" "$D20/mac.out" | grep -q " mv " && has "^SHADOW .*$D20/hand/gs.*first: brew install ghostscript" "$D20/doctor.out" && ! grep "^SHADOW" "$D20/doctor.out" | grep -q " mv "'

# ---- a folder named twice on the PATH gives one SHADOW line, not two ----
env -i HOME="$D19/home" PATH="$D19/hand:$D19/hand:$D19/prefix/bin:$BARE" HOMEBREW_PREFIX="$D19/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D19/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D19/twice.out" 2>&1
env -i HOME="$D19/home" PATH="$D19/hand:$D19/hand:$D19/prefix/bin:$BARE" HOMEBREW_PREFIX="$D19/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D19/list.tsv" DOTS_OS=macos /bin/bash "$REPO/bin/dots" doctor >"$D19/twice-doc.out" 2>&1
expect "a folder named twice on the PATH gives one SHADOW line (the check and doctor)" '[ "$(grep -c "^SHADOW .*$D19/hand/gs" "$D19/twice.out")" = 1 ] && [ "$(grep -c "^SHADOW gs: $D19/hand/gs" "$D19/twice-doc.out")" = 1 ]'

# ---- the check reads the person's PATH, not its own: a fake brew's shellenv puts Homebrew's folder FIRST in the
# script's own PATH, as the real one does; the hand-built gs before it on the person's PATH is still named ----
D21="$T/gs21"; mkdir -p "$D21/hand" "$D21/prefix/bin" "$D21/home"
printf '#!/bin/sh\necho 10.06.0\n' >"$D21/hand/gs"; printf '#!/bin/sh\necho 10.08.0\n' >"$D21/prefix/bin/gs"
printf '#!/bin/sh\n[ "$1" = shellenv ] && printf "export HOMEBREW_PREFIX=\\"%s\\"; export PATH=\\"%s/bin:\\$PATH\\";\\n"\nexit 0\n' "$D21/prefix" "$D21/prefix" >"$D21/prefix/bin/brew"
chmod +x "$D21/hand/gs" "$D21/prefix/bin/gs" "$D21/prefix/bin/brew"
env -i HOME="$D21/home" PATH="$D21/hand:$D21/prefix/bin:$BARE" DEPS_TEST=1 DEPS_BREW="$D21/prefix/bin/brew" DEPS_LIST="$D19/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D21/mac.out" 2>&1
expect "with Homebrew's folder first in the script's own PATH, the check still names the gs before it on the person's PATH" 'has "^ok        ghostscript  10\.08\.0  \(brew\)" "$D21/mac.out" && has "^SHADOW    gs: $D21/hand/gs .*before Homebrew.s" "$D21/mac.out"'
# ---- dots doctor writes no file of its own in the temporary folder ----
mkdir -p "$D21/tmp"
env -i HOME="$D21/home" PATH="$D21/hand:$D21/prefix/bin:$BARE" HOMEBREW_PREFIX="$D21/prefix" TMPDIR="$D21/tmp" DEPS_TEST=1 DEPS_BREW="$D21/prefix/bin/brew" DEPS_LIST="$D19/list.tsv" DOTS_OS=macos /bin/bash "$REPO/bin/dots" doctor >"$D21/doctor.out" 2>&1
expect "dots doctor writes no file of its own in the temporary folder (no guessable name; .NET's own folder, when pwsh runs, is not dots's)" '[ -z "$(ls -A "$D21/tmp" | grep -v "^\.dotnet$")" ] && has "^SHADOW .*$D21/hand/gs" "$D21/doctor.out"'

# ---- npm's rows are checked and installed under nvm's DEFAULT node, whatever folder the scripts run from: a
# made-up nvm that, sourced, uses the folder's .nvmrc (as the real one does) unless told --no-use ----
D22="$T/node22"; N22="$D22/home/.nvm"; mkdir -p "$N22/versions/node/v26.13.1/bin" "$N22/versions/node/v24.22.3/bin" "$N22/alias" "$D22/project"
echo v26.13.1 >"$N22/alias/default"; echo 24 >"$D22/project/.nvmrc"
printf '#!/bin/sh\n' >"$N22/versions/node/v26.13.1/bin/pm2"
printf '#!/bin/sh\necho "npm(26) $*" >>"%s/npm.log"\n' "$D22" >"$N22/versions/node/v26.13.1/bin/npm"
printf '#!/bin/sh\necho "npm(24) $*" >>"%s/npm.log"\n' "$D22" >"$N22/versions/node/v24.22.3/bin/npm"
chmod +x "$N22"/versions/node/*/bin/*
cat >"$N22/nvm.sh" <<'NVM'
nvm_put() { PATH="$NVM_DIR/versions/node/$1/bin:$PATH"; export PATH; }
nvm() {
  case "$1" in
    use) v="$2"; [ "$v" = default ] && v="$(cat "$NVM_DIR/alias/default")"; nvm_put "$v" ;;
    version-remote) : ;;
    *) : ;;
  esac
}
nvm_no_use=0; for a in "$@"; do [ "$a" = --no-use ] && nvm_no_use=1; done
if [ "$nvm_no_use" = 0 ]; then
  if [ -f .nvmrc ]; then nvm_put "$(ls "$NVM_DIR/versions/node" | grep "^v$(cat .nvmrc)" | tail -1)"; else nvm use default; fi
fi
NVM
printf 'pm2\tshell\tpm2\tnpm:pm2\tnpm:pm2\tnpm:pm2\t-\trequired\ta test row\n' >"$D22/list.tsv"
(cd "$D22/project" && env -i HOME="$D22/home" PATH="$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D22/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D22/mac.out" 2>&1)
(cd "$D22/project" && env -i HOME="$D22/home" PATH="$BARE" DEPS_TEST=1 DEPS_LIST="$D22/list.tsv" /bin/bash "$REPO/deps/dependencies-debian.bash" --check >"$D22/deb.out" 2>&1)
expect "run from a folder whose .nvmrc names another node, both POSIX scripts check npm's rows under nvm's default node" 'has "^ok        pm2" "$D22/mac.out" && has "^ok        pm2" "$D22/deb.out"'
(cd "$D22/project" && env -i HOME="$D22/home" PATH="$BARE" HOMEBREW_PREFIX="$D22/prefix" DOTS_OS=macos /bin/bash "$REPO/bin/dots" update >"$D22/dots.out" 2>&1)
expect "dots update, run from such a folder, updates npm's global packages under nvm's default node" 'has "^npm\(26\) update -g$" "$D22/npm.log" && ! has "^npm\(24\)" "$D22/npm.log"'

# ---- a bare Mac: no dotfiles shell yet, so ~/.local/bin is not on the PATH; the installers put uv and the
# assistant's CLI there, and the script must still find them after their install (and pre-commit behind uv) ----
D23="$T/bare23"; mkdir -p "$D23/fake" "$D23/fx" "$D23/home"
printf '#!/bin/sh\nurl=""; out=""\nwhile [ $# -gt 0 ]; do case "$1" in -o) out="$2"; shift ;; http*) url="$1" ;; esac; shift; done\necho "$url" >>"%s/curl.log"\nf="%s/$(printf "%%s" "$url" | tr "/:" "__")"\n[ -f "$f" ] || exit 22\nif [ -n "$out" ]; then cp "$f" "$out"; else cat "$f"; fi\n' "$D23" "$D23/fx" >"$D23/fake/curl"; chmod +x "$D23/fake/curl"
printf '#!/bin/sh\nmkdir -p "$HOME/.local/bin"\nprintf "#!/bin/sh\\n[ \\"\\$1 \\$2\\" = \\"tool install\\" ] && printf \\"#!/bin/sh\\\\\\\\n\\" >\\"\\$HOME/.local/bin/\\$3\\" && chmod +x \\"\\$HOME/.local/bin/\\$3\\"\\nexit 0\\n" >"$HOME/.local/bin/uv"; chmod +x "$HOME/.local/bin/uv"\necho "everything is installed!"\n' >"$D23/fx/https___astral.sh_uv_0.13.10_install.sh"
printf '#!/bin/sh\nmkdir -p "$HOME/.local/bin"; printf "#!/bin/sh\\n" >"$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"\necho "Installation complete!"\n' >"$D23/fx/https___claude.ai_install.sh"
{ printf 'uv\twork\tuv\tspecial:uv\tspecial:uv\twinget:astral-sh.uv\t0.13.10\trequired\ta test row\n'
  printf 'pre-commit\twork\tpre-commit\tspecial:uv_tool:pre-commit\tspecial:uv_tool:pre-commit\tspecial:uv_tool:pre-commit\t-\trequired\ta test row\n'
  printf 'claude\twork\tclaude\tspecial:claude\tspecial:claude\tspecial:claude\t2.1.332\trequired\ta test row\n'; } >"$D23/list.tsv"
env -i HOME="$D23/home" PATH="$D23/fake:$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D23/list.tsv" zsh "$REPO/deps/dependencies-macos.zsh" >"$D23/mac.out" 2>&1
expect "on a bare Mac (no ~/.local/bin on the PATH), uv, pre-commit behind it, and the assistant's CLI are found after their installers ran" 'has "installed: uv" "$D23/mac.out" && has "installed: pre-commit" "$D23/mac.out" && has "installed: claude" "$D23/mac.out" && ! has "NOT installed" "$D23/mac.out"'
# ---- ~/.local/bin goes at the END of the script's PATH: a made-up tool in both it and Homebrew's folder (already on
# the person's PATH) answers from Homebrew's, not from ~/.local/bin ----
mkdir -p "$D23/both/prefix/bin" "$D23/both/home/.local/bin"
printf '#!/bin/sh\n' >"$D23/both/prefix/bin/probe"; printf '#!/bin/sh\n' >"$D23/both/home/.local/bin/probe"
chmod +x "$D23/both/prefix/bin/probe" "$D23/both/home/.local/bin/probe"
printf 'probe\twork\tprobe\tbrew:probe\tapt:probe\tscoop:probe\t-\trequired\ta test row\n' >"$D23/both.tsv"
env -i HOME="$D23/both/home" PATH="$D23/both/prefix/bin:$BARE" HOMEBREW_PREFIX="$D23/both/prefix" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D23/both.tsv" zsh "$REPO/deps/dependencies-macos.zsh" --check >"$D23/both.out" 2>&1
expect "a tool in both ~/.local/bin and Homebrew's folder is Homebrew's copy: ~/.local/bin is added at the end of the PATH" 'has "^ok        probe .*\(brew\)$" "$D23/both.out" && ! has "by-hand" "$D23/both.out"'
# ---- the SQL Server driver needs a person at a terminal: with none, the summary says so, not "NOT installed" ----
printf 'sql server driver\twork\todbc:No Such Driver 99\tspecial:msodbcsql\tspecial:msodbcsql\twinget:Microsoft.msodbcsql.18\t-\trequired\ta test row\n' >"$D23/driver.tsv"
env -i HOME="$D23/home" PATH="$D23/fake:$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D23/driver.tsv" DEPS_TTY="$D23/no-terminal-here/tty" zsh "$REPO/deps/dependencies-macos.zsh" >"$D23/drv-mac.out" 2>&1
env -i HOME="$D23/home" PATH="$D23/fake:$BARE" DEPS_TEST=1 DEPS_LIST="$D23/driver.tsv" DEPS_TTY="$D23/no-terminal-here/tty" DEPS_OS_RELEASE=/dev/null /bin/bash "$REPO/deps/dependencies-debian.bash" >"$D23/drv-deb.out" 2>&1
expect "with no terminal, the driver's row says it needs a person, with the command to run in a terminal, and is not counted as NOT installed (both POSIX scripts)" 'has "needs a person" "$D23/drv-mac.out" && has "in a terminal" "$D23/drv-mac.out" && ! has "NOT installed: sql server driver" "$D23/drv-mac.out" && has "needs a person" "$D23/drv-deb.out" && ! has "NOT installed: sql server driver" "$D23/drv-deb.out"'
# ---- a PowerShell module comes from the PowerShell Gallery by name: a fresh pwsh asks Microsoft's artifact registry
# first (priority 40), which answers a version range with "Not Found" ----
printf '#!/bin/sh\necho "pwsh $*" >>"%s/pwsh.log"\nexit 1\n' "$D23" >"$D23/fake/pwsh"; chmod +x "$D23/fake/pwsh"
printf 'pester\teditor\tpsmodule:Pester@5.7.1\tpsmodule:Pester@5.7.1\tpsmodule:Pester@5.7.1\tpsmodule:Pester@5.7.1\t-\trequired\ta test row\n' >"$D23/pester.tsv"
env -i HOME="$D23/home" PATH="$D23/fake:$BARE" DEPS_TEST=1 DEPS_NO_BREW=1 DEPS_LIST="$D23/pester.tsv" zsh "$REPO/deps/dependencies-macos.zsh" >/dev/null 2>&1
env -i HOME="$D23/home" PATH="$D23/fake:$BARE" DEPS_TEST=1 DEPS_LIST="$D23/pester.tsv" /bin/bash "$REPO/deps/dependencies-debian.bash" >/dev/null 2>&1
expect "a PowerShell module is installed from the PowerShell Gallery by name (both POSIX scripts; the Windows script and dots.ps1 by their text)" '[ "$(grep -c "Install-PSResource -Name .Pester. -Version .\[5.7.1,). -Repository PSGallery" "$D23/pwsh.log")" = 2 ] && grep -q "Install-PSResource -Name \$name -Version \"\[\$min,)\" -Repository PSGallery" "$REPO/deps/dependencies-windows.ps1" && grep -q "Update-PSResource -Name \$m -Repository PSGallery" "$REPO/bin/dots.ps1"'

# ---- dots doctor names a plugin lock that differs from the repository's (a new machine's first editor start rewrote
# it), with the way back, and changes nothing itself: a copy of dots in a made-up repository whose lock is committed ----
D25="$T/lock25"; mkdir -p "$D25/repo/bin" "$D25/repo/config/nvim" "$D25/home"; R25="$(cd "$D25/repo" && pwd -P)"
cp "$REPO/bin/dots" "$R25/bin/dots"; printf '{ "lazy.nvim": { "branch": "main", "commit": "aaaa" } }\n' >"$R25/config/nvim/lazy-lock.json"
p5_git25() { env -i HOME="$D25/home" PATH="$PATH" git -C "$R25" -c user.name=test -c user.email=test "$@"; }   # the made-up home's git: no person's config
p5_git25 init -q && p5_git25 add -A && p5_git25 commit -q -m lock
p5_doc25() { env -i HOME="$D25/home" PATH="$BARE" DOTS_OS=macos /bin/bash "$R25/bin/dots" doctor >"$1" 2>&1; }
p5_doc25 "$D25/clean.out"
printf '{ "lazy.nvim": { "branch": "main", "commit": "bbbb" } }\n' >"$R25/config/nvim/lazy-lock.json"; cp "$R25/config/nvim/lazy-lock.json" "$D25/changed.json"
p5_doc25 "$D25/dirty.out"
expect "dots doctor says nothing of a plugin lock that is the repository's" '[ -s "$D25/clean.out" ] && ! has "^LOCK " "$D25/clean.out"'
expect "dots doctor names a plugin lock that differs from the repository's, in one line with the way back (git checkout, then Lazy! restore), and changes nothing" '[ "$(grep -c "^LOCK " "$D25/dirty.out")" = 1 ] && has "^LOCK   config/nvim/lazy-lock.json differs from the repository.s" "$D25/dirty.out" && has "git -C $R25 checkout -- config/nvim/lazy-lock.json, then nvim --headless \"\\+Lazy! restore\" \\+qa" "$D25/dirty.out" && cmp -s "$R25/config/nvim/lazy-lock.json" "$D25/changed.json" && [ -n "$(p5_git25 status --porcelain -- config/nvim/lazy-lock.json)" ]'

# ---- dots doctor's TWICE line leaves out a later copy that is the system's own (under /usr/bin or /bin: macOS's
# python3 and git), which no person can or should remove; a system copy that answers FIRST is still named ----
D27="$T/twice27"; mkdir -p "$D27/prefix/bin" "$D27/hand" "$D27/home"
printf '#!/bin/sh\n' >"$D27/prefix/bin/python3"; printf '#!/bin/sh\n' >"$D27/hand/python3"; chmod +x "$D27/prefix/bin/python3" "$D27/hand/python3"
p5_doc27() { env -i HOME="$D27/home" PATH="$1" HOMEBREW_PREFIX="$D27/prefix" DOTS_OS=macos /bin/bash "$REPO/bin/dots" doctor >"$2" 2>&1; }
p5_twice="dots doctor's TWICE line leaves out a later copy that is the system's own (/usr/bin/python3) and names the others"
p5_twice1="dots doctor's TWICE line still names a system copy that answers first, before the one it hides"
if [ -x /usr/bin/python3 ]; then p5_twice_run=run
  p5_doc27 "$D27/prefix/bin:$BARE" "$D27/brew-first.out"; p5_doc27 "$D27/hand:$D27/prefix/bin:$BARE" "$D27/hand-first.out"; p5_doc27 "$BARE:$D27/prefix/bin" "$D27/system-first.out"
else p5_twice="$p5_twice (SKIPPED: no /usr/bin/python3 here)"; p5_twice1="$p5_twice1 (SKIPPED: no /usr/bin/python3 here)"; p5_twice_run=skip; fi
expect "$p5_twice" '[ "$p5_twice_run" = skip ] || { [ -s "$D27/brew-first.out" ] && ! has "^TWICE  python3" "$D27/brew-first.out" && has "^TWICE  python3 is on the PATH more than once: $D27/hand/python3 $D27/prefix/bin/python3$" "$D27/hand-first.out"; }'
expect "$p5_twice1" '[ "$p5_twice_run" = skip ] || has "^TWICE  python3 is on the PATH more than once: /usr/bin/python3 $D27/prefix/bin/python3$" "$D27/system-first.out"'

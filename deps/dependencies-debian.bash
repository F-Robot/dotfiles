#!/usr/bin/env bash
# deps/dependencies-debian.bash: installs what deps/list.tsv names, on Debian and Ubuntu, with apt. Its twin for
# macOS is dependencies-macos.zsh: the same list, the same flags.
#
#   dependencies-debian.bash --check                reports what is there and what is missing; installs nothing
#   dependencies-debian.bash                        installs every REQUIRED row that is missing
#   dependencies-debian.bash --with-optional        the optional rows too
#   dependencies-debian.bash --only shell,editor    only those groups (core, shell, editor, apps, work)
#
# Safe to run twice: a row that is already there is skipped. It never removes or upgrades anything. apt asks for
# your password through sudo; Microsoft's driver has a licence that is put to you: this script accepts nothing
# for you. Programs that apt does not have, or has too old, go under ~/.local (no sudo).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIST="${DEPS_LIST:-$HERE/list.tsv}"
CHECK=0; OPTIONAL=0; ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --with-optional) OPTIONAL=1 ;;
    --only) ONLY=",$2,"; shift ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
if [ -z "${DEPS_TEST:-}" ] && ! command -v apt-get >/dev/null 2>&1; then
  echo "this script is for Debian and Ubuntu (apt); on macOS run dependencies-macos.zsh" >&2; exit 2
fi
[ -r "$LIST" ] || { echo "no list at $LIST" >&2; exit 2; }

have() { command -v "$1" >/dev/null 2>&1; }
say() { printf '%s\n' "$*"; }
BIN="$HOME/.local/bin"
case ":$PATH:" in *":$BIN:"*) ;; *) PATH="$BIN:$PATH" ;; esac
ARCH="${DEPS_ARCH:-$(uname -m)}"     # x86_64 or aarch64 (DEPS_ARCH: the tests name one)

# sha256 <file>: its sha256, by whichever tool this machine has.
sha256() { if have sha256sum; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
# fetch <address> <file> [<checksum file's address>]: download a file. When its project publishes a checksum file,
# the download's sha256 must be the one that file names for it, or the download is refused and removed.
fetch() {
  curl -fsSL -o "$2" "$1" || return 1
  [ -n "${3:-}" ] || return 0
  local sums want got base="${1##*/}"
  sums="$(curl -fsSL "$3")" || { say "    the checksums at $3 could not be read: refused"; rm -f "$2"; return 1; }
  want="$(printf '%s\n' "$sums" | awk -v n="$base" '$2==n || $2=="*"n {print $1; exit}')"
  if [ -z "$want" ]; then want="$(printf '%s\n' "$sums" | awk 'NR==1 && NF==1 {print $1}')"; fi    # a file of one hash alone
  got="$(sha256 "$2")"
  if [ -n "$want" ] && [ "$want" = "$got" ]; then return 0; fi
  say "    the sha256 of $base is not the one its project publishes ($3): refused"; rm -f "$2"; return 1
}

load_node() {
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # shellcheck disable=SC1091
  if [ -s "$NVM_DIR/nvm.sh" ]; then . "$NVM_DIR/nvm.sh" >/dev/null 2>&1; fi
}

# at_least <have> <want>: true if version <have> is <want> or newer, compared number by number (x.y.z).
at_least() {
  local h="$1.0.0" w="$2.0.0" i a b
  for i in 1 2 3; do
    a="${h%%.*}"; b="${w%%.*}"; h="${h#*.}"; w="${w#*.}"
    [ "${a:-0}" -gt "${b:-0}" ] && return 0
    [ "${a:-0}" -lt "${b:-0}" ] && return 1
  done
  return 0
}
# version_of <command>: the first x.y or x.y.z its --version prints (given 5 seconds, its input closed).
version_of() { perl -e 'alarm 5; exec @ARGV' -- "$1" --version </dev/null 2>/dev/null | grep -o -E '[0-9]+\.[0-9]+(\.[0-9]+)?' | sed -n '1p'; }

# present <the check field>: true if any one of its parts is there. A part <command>>=<version> is there only at
# that version or later. It leaves FOUND (the command found, if a command was), VER (its version, if the part
# had a floor) and OLD (what an older copy has, when that is all there is).
FOUND=""; VER=""; OLD=""
present() {
  local c rest="$1" cmd want got
  FOUND=""; VER=""; OLD=""
  while [ -n "$rest" ]; do
    c="${rest%%|*}"
    if [ "$c" = "$rest" ]; then rest=""; else rest="${rest#*|}"; fi
    case "$c" in
      path:/*) if [ -e "${c#path:}" ]; then return 0; fi ;;
      path:*)  if [ -e "$HOME/${c#path:}" ]; then return 0; fi ;;
      font:*)  if ls "$HOME"/.local/share/fonts/*/*"${c#font:}"* "$HOME"/.local/share/fonts/*"${c#font:}"* /usr/share/fonts/*/*"${c#font:}"* >/dev/null 2>&1; then return 0; fi ;;
      odbc:*)  if have odbcinst && odbcinst -q -d 2>/dev/null | grep -q -- "${c#odbc:}"; then return 0; fi ;;
      py:*)    if have python3 && python3 -c "import ${c#py:}" >/dev/null 2>&1; then return 0; fi ;;
      *'>='*)  cmd="${c%%>=*}"; want="${c#*>=}"
               if have "$cmd"; then
                 got="$(version_of "$cmd")"
                 if [ -n "$got" ] && at_least "$got" "$want"; then FOUND="$cmd"; VER="$got"; return 0; fi
                 OLD="${got:-an unknown version}, $want or later wanted"
               fi ;;
      *)       if have "$c"; then FOUND="$c"; return 0; fi ;;
    esac
  done
  return 1
}
# source_of <command>: who put the file it runs there.
source_of() {
  local p; p="$(command -v "$1" 2>/dev/null)"; p="$(readlink -f "$p" 2>/dev/null || printf '%s' "$p")"
  case "$p" in
    "$HOME"/.cargo/*|"$HOME"/.local/share/cargo/*) echo cargo ;;
    "$HOME"/.nvm/*) echo nvm ;;
    "$HOME"/.local/share/uv/*) echo uv ;;
    "$HOME"/.fzf/*) echo git ;;
    "$HOME"/.bun/*) echo bun ;;
    "$HOME"/.local/share/claude/*) echo claude ;;
    "$HOME"/.local/*) echo release ;;                          # what the specials below install, under ~/.local
    /usr/bin/*|/bin/*|/usr/sbin/*|/sbin/*|/usr/games/*) echo apt ;;
    *) echo by-hand ;;
  esac
}
# found_line <the debian field>: sets LINE, what follows the name on an ok line: the version, where it comes from,
# and a word when the list's way would not update that copy (an apt: row found anywhere but apt's folders).
ELSEWHERE=0; LINE=""
found_line() {
  local how="$1" src
  LINE=""; if [ -n "$VER" ]; then LINE="  $VER"; fi
  [ -n "$FOUND" ] || return 0
  src="$(source_of "$FOUND")"
  case "$how" in
    apt:*) if [ "$src" != apt ]; then ELSEWHERE=$((ELSEWHERE+1)); LINE="$LINE  ($src: not $how, so apt will not update it)"; return 0; fi ;;
  esac
  LINE="$LINE  ($src)"
}

# apt_install <package>...: the package lists are refreshed once, before the first install.
APT_UPDATED=0
apt_install() {
  if [ "$APT_UPDATED" = 0 ]; then sudo apt-get update || return 1; APT_UPDATED=1; fi
  sudo apt-get install -y "$@"
}

# ---- the specials: one function for each special:<name> the list gives to Debian ----
latest_release() {   # $1: owner/repository on GitHub; prints the newest release's tag
  curl -fsSL "https://api.github.com/repos/$1/releases/latest" | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | sed -n '1p'
}
special_starship() {
  mkdir -p "$BIN"
  curl -fsSL https://starship.rs/install.sh | sh -s -- --yes --bin-dir "$BIN"
}
special_fzf() {
  # apt's fzf is too old for `fzf --bash`; its own folder is where the shell files already look.
  if [ ! -d "$HOME/.fzf" ]; then git clone --depth 1 https://github.com/junegunn/fzf.git "$HOME/.fzf" || return 1; fi
  "$HOME/.fzf/install" --key-bindings --completion --no-update-rc
}
special_fd() {
  apt_install fd-find || return 1
  mkdir -p "$BIN"
  if ! have fd && have fdfind; then ln -s "$(command -v fdfind)" "$BIN/fd"; fi   # Debian names the program fdfind
}
special_lazygit() {
  local tag a tmp
  tag="$(latest_release jesseduffield/lazygit)"; [ -n "$tag" ] || return 1
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"; mkdir -p "$BIN"
  curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/$tag/lazygit_${tag#v}_Linux_$a.tar.gz" | tar -xz -C "$tmp" lazygit && install -m 755 "$tmp/lazygit" "$BIN/lazygit"
  local rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_nvm() {
  # PROFILE=/dev/null: nvm's installer must not write into the home's start files; shell/shared/tools.sh loads nvm.
  curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | PROFILE=/dev/null bash
}
special_node() {
  load_node
  have nvm || { say "    nvm is not loaded: the row above must succeed first"; return 1; }
  nvm install "$1" && nvm alias default "$1"
}
special_uv() {   # $1: the version, e.g. 0.13.10
  # uv's own per-version installer (it carries that version's checksums), so `uv self update` updates it.
  curl -LsSf "https://astral.sh/uv/${1:?the row names no version}/install.sh" | env UV_NO_MODIFY_PATH=1 sh
}
special_uv_tool() {   # $1: the Python tool
  # A Python tool in its own environment, its command in ~/.local/bin, where it stays (a tool run through uvx, a
  # commit hook's pre-commit for one, breaks when uv's cache is cleaned).
  have uv || { say "    uv is not there yet: its row must succeed first"; return 1; }
  uv tool install "$1"
}
special_bun() {
  local a tmp
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x64 ;; esac
  tmp="$(mktemp -d)"; mkdir -p "$HOME/.bun/bin"
  curl -fsSL -o "$tmp/bun.zip" "https://github.com/oven-sh/bun/releases/latest/download/bun-linux-$a.zip" && unzip -q -o "$tmp/bun.zip" -d "$tmp" && install -m 755 "$tmp/bun-linux-$a/bun" "$HOME/.bun/bin/bun"
  local rc=$?; rm -rf "${tmp:?}"; if [ $rc = 0 ]; then PATH="$HOME/.bun/bin:$PATH"; fi; return $rc
}
special_msodbcsql() {
  local id ver answer tmp rc os="${DEPS_OS_RELEASE:-/etc/os-release}"
  # shellcheck disable=SC1090
  id="$(. "$os" && echo "$ID")"; ver="$(. "$os" && echo "$VERSION_ID")"
  if [ "$id" = debian ]; then ver="${ver%%.*}"; fi
  say "    Microsoft's ODBC driver 18 has a licence: https://aka.ms/odbc18eula"
  printf '    Do you accept it? Type yes to install the driver: '
  read -r answer <"${DEPS_TTY:-/dev/tty}" || answer=""
  [ "$answer" = yes ] || { say "    not accepted: the driver is not installed"; return 1; }
  # Microsoft's own package writes the repository's list and its key together, the right key for each release (a
  # newer release's repository is signed by a newer key). A list an older version of this script wrote by hand
  # would name the same repository twice, so it goes first.
  tmp="$(mktemp -d)"
  fetch "https://packages.microsoft.com/config/$id/$ver/packages-microsoft-prod.deb" "$tmp/microsoft-prod.deb" || { rm -rf "${tmp:?}"; return 1; }
  sudo rm -f /etc/apt/sources.list.d/mssql-release.list
  sudo dpkg -i "$tmp/microsoft-prod.deb"; rc=$?; rm -rf "${tmp:?}"; [ "$rc" = 0 ] || return 1
  # libgssapi-krb5-2: the driver links it but its package does not declare it (Microsoft's install page)
  sudo apt-get update && sudo ACCEPT_EULA=Y apt-get install -y msodbcsql18 libgssapi-krb5-2
}
special_gitleaks() {   # $1: the version, e.g. v8.30.1
  # apt's gitleaks is too old for hooks that run `gitleaks git` with top-level [[allowlists]] (8.25.0 or later),
  # or missing: the release's own build, checked against the project's checksums, under ~/.local/bin.
  local v="${1:?the row names no version}" a tmp rc u
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x64 ;; esac
  u="https://github.com/gitleaks/gitleaks/releases/download/$v"
  tmp="$(mktemp -d)"; mkdir -p "$BIN"
  fetch "$u/gitleaks_${v#v}_linux_$a.tar.gz" "$tmp/g.tar.gz" "$u/gitleaks_${v#v}_checksums.txt" \
    && tar -xzf "$tmp/g.tar.gz" -C "$tmp" gitleaks && install -m 755 "$tmp/gitleaks" "$BIN/gitleaks"
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_delta() {   # $1: the version, e.g. 0.22.0
  # Debian 12 has no git-delta package: the release's own build on every Debian, so each machine has one version.
  # Its project publishes no checksum file.
  local v="${1:?the row names no version}" a d tmp rc
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  d="delta-$v-$a-unknown-linux-gnu"
  tmp="$(mktemp -d)"; mkdir -p "$BIN"
  fetch "https://github.com/dandavison/delta/releases/download/$v/$d.tar.gz" "$tmp/d.tar.gz" \
    && tar -xzf "$tmp/d.tar.gz" -C "$tmp" && install -m 755 "$tmp/$d/delta" "$BIN/delta"
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_claude() {
  curl -fsSL https://claude.ai/install.sh | bash
}
special_kitty() {
  # kitty's own installer: into ~/.local/kitty.app, no sudo; then its programs and its menu entry are linked.
  curl -fsSL https://sw.kovidgoyal.net/kitty/installer.sh | sh /dev/stdin launch=n || return 1
  mkdir -p "$BIN" "$HOME/.local/share/applications"
  ln -sf "$HOME/.local/kitty.app/bin/kitty" "$HOME/.local/kitty.app/bin/kitten" "$BIN/"
  cp "$HOME/.local/kitty.app/share/applications/kitty.desktop" "$HOME/.local/share/applications/"
  sed -i "s|Icon=kitty|Icon=$HOME/.local/kitty.app/share/icons/hicolor/256x256/apps/kitty.png|g; s|Exec=kitty|Exec=$HOME/.local/kitty.app/bin/kitty|g" "$HOME/.local/share/applications/kitty.desktop"
}
special_neovim() {
  # The editor's own build (apt's is older than this configuration needs), under ~/.local/opt, no sudo.
  local a tmp
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"; mkdir -p "$HOME/.local/opt" "$BIN"
  curl -fsSL "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-$a.tar.gz" | tar -xz -C "$tmp" || { rm -rf "${tmp:?}"; return 1; }
  if [ -e "$HOME/.local/opt/nvim" ]; then mv "$HOME/.local/opt/nvim" "$HOME/.local/opt/nvim.before-$(date +%Y%m%d-%H%M%S)"; fi
  mv "$tmp/nvim-linux-$a" "$HOME/.local/opt/nvim" && ln -sf "$HOME/.local/opt/nvim/bin/nvim" "$BIN/nvim"
  local rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_nerd_font() {
  local d="$HOME/.local/share/fonts/FiraCodeNerdFont" tmp
  tmp="$(mktemp -d)"; mkdir -p "$d"
  curl -fsSL -o "$tmp/FiraCode.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip && unzip -q -o "$tmp/FiraCode.zip" '*.ttf' -d "$d"
  local rc=$?; rm -rf "${tmp:?}"; if have fc-cache; then fc-cache -f "$d" >/dev/null 2>&1 || true; fi; return $rc
}

install_row() {   # $1: the debian field
  local how="$1" kind arg fn
  kind="${how%%:*}"; arg="${how#*:}"
  case "$kind" in
    apt)     # shellcheck disable=SC2086
             apt_install ${arg//,/ } ;;
    npm)     load_node; have npm || { say "    npm is not there yet: node's row must succeed first"; return 1; }; npm install -g "$arg" ;;
    special) fn="special_${arg%%:*}"
             if declare -F "$fn" >/dev/null; then
               if [ "$arg" != "${arg#*:}" ]; then "$fn" "${arg#*:}"; else "$fn"; fi
             else say "    no function $fn in this script"; return 1; fi ;;
    *)       say "    unknown way: $how"; return 1 ;;
  esac
}

load_node
missing=0; installed=0; failed=0; there=0; skipped=0
while IFS=$'\t' read -r name group check _mac how need why extra; do
  case "$name" in ''|\#*) continue ;; esac
  if [ -z "${why:-}" ] || [ -n "${extra:-}" ]; then say "BAD ROW (7 fields wanted): $name"; failed=$((failed+1)); continue; fi
  if [ -n "$ONLY" ] && [ "${ONLY#*,"$group",}" = "$ONLY" ]; then continue; fi
  if [ "$how" = - ]; then continue; fi                        # not for Debian
  if present "$check"; then
    there=$((there+1))
    if [ "$CHECK" = 1 ]; then found_line "$how"; say "ok        $name$LINE"; fi
    continue
  fi
  if [ "$need" = optional ] && [ "$OPTIONAL" = 0 ]; then
    skipped=$((skipped+1))
    if [ "$CHECK" = 1 ]; then
      if [ -n "$OLD" ]; then say "optional  $name  (old: $OLD; --with-optional installs it: $how)"
      else say "optional  $name  (missing; --with-optional installs it: $how)"; fi
    fi
    continue
  fi
  if [ "$CHECK" = 1 ]; then
    missing=$((missing+1))
    if [ -n "$OLD" ]; then say "OLD       $name  $OLD  ($how)"; else say "MISSING   $name  ($how)"; fi
    continue
  fi
  say "== $name ($how)"
  if install_row "$how" </dev/null && { hash -r; present "$check"; }; then installed=$((installed+1)); say "   installed: $name"
  else failed=$((failed+1)); say "   NOT installed: $name"; fi
done <"$LIST"

if [ "$CHECK" = 1 ]; then
  say "SUMMARY (check): $there there ($ELSEWHERE from elsewhere), $missing missing, $skipped optional and missing. Nothing was installed."
  [ "$missing" = 0 ]; exit
fi
say "SUMMARY: $there were there, $installed installed, $failed not installed, $skipped optional left out."
[ "$failed" = 0 ]

#!/usr/bin/env bash
# deps/dependencies-debian.bash: installs what deps/list.tsv names, on Debian and Ubuntu, with apt. Its twins are
# dependencies-macos.zsh and dependencies-windows.ps1: the same list, the same flags.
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
  # Sourced plainly, nvm uses the CURRENT FOLDER's .nvmrc: run from a project's folder, every npm row would be
  # checked and installed under that project's node. --no-use, then nvm's default: the node a new shell runs.
  if [ -s "$NVM_DIR/nvm.sh" ]; then . "$NVM_DIR/nvm.sh" --no-use >/dev/null 2>&1; nvm use default >/dev/null 2>&1; fi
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
  local c rest="$1" cmd want got p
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
      psmodule:*) p="${c#psmodule:}"; want=0.0; case "$p" in *@*) want="${p#*@}" ;; esac
               if have pwsh && pwsh -NoProfile -Command "if (Get-Module -ListAvailable -Name '${p%%@*}' | Where-Object { \$_.Version -ge [version]'$want' }) { exit 0 } else { exit 1 }" >/dev/null 2>&1; then return 0; fi ;;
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
# A special that downloads takes its version from the row's pin ($PIN), never "the latest", and checks the download
# against its project's checksums where the project publishes them (fetch, above).
gh_release() { printf 'https://github.com/%s/releases/download/%s' "$1" "${PIN:?the row names no pin}"; }
# install_bin <file> <name>: a program into ~/.local/bin, made executable.
install_bin() { mkdir -p "$BIN" && install -m 755 "$1" "$BIN/$2"; }
# ms_repo: Microsoft's own repository package for this release (the list and the right key for it), once.
ms_repo() {
  local id ver tmp rc os="${DEPS_OS_RELEASE:-/etc/os-release}"
  if [ -e /etc/apt/sources.list.d/microsoft-prod.list ] && [ -z "${DEPS_TEST:-}" ]; then return 0; fi
  # shellcheck disable=SC1090
  id="$(. "$os" && echo "$ID")"; ver="$(. "$os" && echo "$VERSION_ID")"
  if [ "$id" = debian ]; then ver="${ver%%.*}"; fi
  tmp="$(mktemp -d)"
  fetch "https://packages.microsoft.com/config/$id/$ver/packages-microsoft-prod.deb" "$tmp/microsoft-prod.deb" || { rm -rf "${tmp:?}"; return 1; }
  # A list an older version of this script wrote by hand would name the same repository twice: it goes first.
  sudo rm -f /etc/apt/sources.list.d/mssql-release.list
  sudo dpkg -i "$tmp/microsoft-prod.deb"; rc=$?; rm -rf "${tmp:?}"; [ "$rc" = 0 ] || return 1
  sudo apt-get update
}
special_starship() {
  local a tmp rc u; u="$(gh_release starship/starship)"
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/starship-$a-unknown-linux-musl.tar.gz" "$tmp/s.tar.gz" "$u/starship-$a-unknown-linux-musl.tar.gz.sha256" \
    && tar -xzf "$tmp/s.tar.gz" -C "$tmp" starship && install_bin "$tmp/starship" starship
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_fzf() {
  # apt's fzf is too old for `fzf --bash` (0.48.0); the release's binary, in ~/.local/bin.
  local a tmp rc u v; u="$(gh_release junegunn/fzf)"; v="${PIN#v}"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=amd64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/fzf-$v-linux_$a.tar.gz" "$tmp/f.tar.gz" "$u/fzf_${v}_checksums.txt" \
    && tar -xzf "$tmp/f.tar.gz" -C "$tmp" fzf && install_bin "$tmp/fzf" fzf
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_fd() {
  apt_install fd-find || return 1
  mkdir -p "$BIN"
  if ! have fd && have fdfind; then ln -s "$(command -v fdfind)" "$BIN/fd"; fi   # Debian names the program fdfind
}
special_lazygit() {
  local a tmp rc u v; u="$(gh_release jesseduffield/lazygit)"; v="${PIN#v}"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/lazygit_${v}_linux_$a.tar.gz" "$tmp/l.tar.gz" "$u/checksums.txt" \
    && tar -xzf "$tmp/l.tar.gz" -C "$tmp" lazygit && install_bin "$tmp/lazygit" lazygit
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_nvm() {   # the pin: nvm's installer, at that tag
  # PROFILE=/dev/null: nvm's installer must not write into the home's start files; shell/shared/tools.sh loads nvm.
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${PIN:?the row names no pin}/install.sh" | PROFILE=/dev/null bash
}
special_node() {   # the pin: the node version. Made nvm's default, or, with "beside", installed beside the default.
  load_node
  have nvm || { say "    nvm is not loaded: the row above must succeed first"; return 1; }
  nvm install "${PIN:?the row names no pin}" || return 1
  # nvm install also switches this script's own node to the one installed: a node beside the default hands the
  # rows after it (npm's) back to the default, so their packages land in the node a new shell runs.
  if [ "${1:-}" != beside ]; then nvm alias default "$PIN"; else nvm use default >/dev/null; fi
}
special_uv() {   # the pin: uv's version
  # uv's own per-version installer (it carries that version's checksums), so `uv self update` updates it.
  curl -LsSf "https://astral.sh/uv/${PIN:?the row names no pin}/install.sh" | env UV_NO_MODIFY_PATH=1 sh
}
special_uv_tool() {   # $1: the Python tool
  # A Python tool in its own environment, its command in ~/.local/bin, where it stays (a tool run through uvx, a
  # commit hook's pre-commit for one, breaks when uv's cache is cleaned).
  have uv || { say "    uv is not there yet: its row must succeed first"; return 1; }
  uv tool install "$1"
}
special_bun() {
  local a tmp rc u; u="$(gh_release oven-sh/bun)"
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x64 ;; esac
  tmp="$(mktemp -d)"; mkdir -p "$HOME/.bun/bin"
  fetch "$u/bun-linux-$a.zip" "$tmp/bun.zip" "$u/SHASUMS256.txt" && unzip -q -o "$tmp/bun.zip" -d "$tmp" \
    && install -m 755 "$tmp/bun-linux-$a/bun" "$HOME/.bun/bin/bun"
  rc=$?; rm -rf "${tmp:?}"; if [ $rc = 0 ]; then PATH="$HOME/.bun/bin:$PATH"; fi; return $rc
}
special_msodbcsql() {
  local answer
  # Its yes is a person's, at a terminal: with none (a run over ssh or from a script), it is left for a person.
  if ! { : <"${DEPS_TTY:-/dev/tty}"; } 2>/dev/null; then return 3; fi
  say "    Microsoft's ODBC driver 18 has a licence: https://aka.ms/odbc18eula"
  printf '    Do you accept it? Type yes to install the driver: '
  read -r answer <"${DEPS_TTY:-/dev/tty}" || answer=""
  [ "$answer" = yes ] || { say "    not accepted: the driver is not installed"; return 1; }
  ms_repo || return 1
  # libgssapi-krb5-2: the driver links it but its package does not declare it (Microsoft's install page)
  sudo ACCEPT_EULA=Y apt-get install -y msodbcsql18 libgssapi-krb5-2
}
special_powershell() {
  # Microsoft's repository has PowerShell for these releases on amd64; on another machine, its release by hand.
  case "$ARCH" in x86_64|amd64) ;; *) say "    Microsoft's repository has PowerShell for amd64 only: on $ARCH, see its install page"; return 1 ;; esac
  ms_repo && sudo apt-get install -y powershell
}
special_gh() {
  # GitHub's own repository (apt's gh is years behind), the way its install page says: its key, then its list.
  local tmp rc arch
  arch="$(dpkg --print-architecture 2>/dev/null || echo amd64)"
  tmp="$(mktemp -d)"
  fetch https://cli.github.com/packages/githubcli-archive-keyring.gpg "$tmp/gh.gpg" || { rm -rf "${tmp:?}"; return 1; }
  sudo mkdir -p -m 755 /etc/apt/keyrings && sudo install -m 644 "$tmp/gh.gpg" /etc/apt/keyrings/githubcli-archive-keyring.gpg
  rc=$?; rm -rf "${tmp:?}"; [ "$rc" = 0 ] || return 1
  printf 'deb [arch=%s signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main\n' "$arch" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null && sudo apt-get update && sudo apt-get install -y gh
}
special_gitleaks() {
  # apt's gitleaks is too old for hooks that run `gitleaks git` with top-level [[allowlists]] (8.25.0 or later),
  # or missing: the release's own build, checked against the project's checksums.
  local a tmp rc u v; u="$(gh_release gitleaks/gitleaks)"; v="${PIN#v}"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/gitleaks_${v}_linux_$a.tar.gz" "$tmp/g.tar.gz" "$u/gitleaks_${v}_checksums.txt" \
    && tar -xzf "$tmp/g.tar.gz" -C "$tmp" gitleaks && install_bin "$tmp/gitleaks" gitleaks
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_delta() {
  # Debian 12 has no git-delta package: the release's own build on every Debian. Its project publishes no checksums.
  local a d tmp rc u; u="$(gh_release dandavison/delta)"
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  d="delta-$PIN-$a-unknown-linux-gnu"
  tmp="$(mktemp -d)"
  fetch "$u/$d.tar.gz" "$tmp/d.tar.gz" && tar -xzf "$tmp/d.tar.gz" -C "$tmp" && install_bin "$tmp/$d/delta" delta
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_tree_sitter() {
  # nvim-treesitter wants 0.26.1 or later and "not npm"; apt's is older or missing. No checksums are published.
  local a tmp rc u; u="$(gh_release tree-sitter/tree-sitter)"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/tree-sitter-linux-$a.gz" "$tmp/t.gz" && gunzip -c "$tmp/t.gz" >"$tmp/tree-sitter" && install_bin "$tmp/tree-sitter" tree-sitter
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_stylua() {
  # apt has no stylua. No checksums are published.
  local a tmp rc u; u="$(gh_release JohnnyMorganz/StyLua)"
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/stylua-linux-$a.zip" "$tmp/s.zip" && unzip -q -o "$tmp/s.zip" -d "$tmp" && install_bin "$tmp/stylua" stylua
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_zoxide() {
  # Debian 12's zoxide is from 2020: the release's own build everywhere. No checksums are published.
  local a tmp rc u; u="$(gh_release ajeetdsouza/zoxide)"
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"
  fetch "$u/zoxide-${PIN#v}-$a-unknown-linux-musl.tar.gz" "$tmp/z.tar.gz" && tar -xzf "$tmp/z.tar.gz" -C "$tmp" zoxide \
    && install_bin "$tmp/zoxide" zoxide
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_atuin() {
  # Only Debian 13 has an atuin package: the release's own build everywhere, checked against its .sha256.
  local a f tmp rc u; u="$(gh_release atuinsh/atuin)"
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  f="atuin-$a-unknown-linux-gnu.tar.gz"; tmp="$(mktemp -d)"
  fetch "$u/$f" "$tmp/$f" "$u/$f.sha256" && tar -xzf "$tmp/$f" -C "$tmp" \
    && install_bin "$(find "$tmp" -type f -name atuin | sed -n '1p')" atuin
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_yq() {
  # Debian's own yq is another program, with other words: the release's binary. Its checksums file holds every
  # hash of each file in one line, in the order checksums_hashes_order names: the SHA-256 is read from there.
  local a tmp rc u n want got
  u="$(gh_release mikefarah/yq)"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=amd64 ;; esac
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/yq" "$u/yq_linux_$a" && curl -fsSL -o "$tmp/order" "$u/checksums_hashes_order" && curl -fsSL -o "$tmp/sums" "$u/checksums"
  rc=$?
  if [ "$rc" = 0 ]; then
    n="$(grep -n -x 'SHA-256' "$tmp/order" | cut -d: -f1)"
    want="$(awk -v f="yq_linux_$a" -v n="$n" '$1==f {print $(n+1); exit}' "$tmp/sums")"; got="$(sha256 "$tmp/yq")"
    if [ -n "$n" ] && [ -n "$want" ] && [ "$want" = "$got" ]; then install_bin "$tmp/yq" yq; rc=$?
    else say "    the sha256 of yq_linux_$a is not the one its project publishes: refused"; rc=1; fi
  fi
  rm -rf "${tmp:?}"; return $rc
}
special_awscli() {
  # apt's aws is old (Debian 12) or absent (Ubuntu 24.04): Amazon's own v2 installer at the row's pin, into
  # ~/.local, no sudo. Amazon signs the file with its key and publishes no checksum file.
  local a tmp rc
  case "$ARCH" in aarch64|arm64) a=aarch64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"
  fetch "https://awscli.amazonaws.com/awscli-exe-linux-$a-${PIN:?the row names no pin}.zip" "$tmp/aws.zip" \
    && unzip -q -o "$tmp/aws.zip" -d "$tmp" && "$tmp/aws/install" -i "$HOME/.local/aws-cli" -b "$BIN" --update
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_claude() {   # the pin: the version its installer installs (it checks its own download; then it updates itself)
  curl -fsSL https://claude.ai/install.sh | bash -s "${PIN:?the row names no pin}"
}
special_kitty() {
  # kitty's own build of the pinned release, into ~/.local/kitty.app (no sudo); then its programs and its menu entry.
  # Its project signs its files with a key, and publishes no checksums.
  local a tmp rc u; u="$(gh_release kovidgoyal/kitty)"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x86_64 ;; esac
  have xz || apt_install xz-utils || return 1                   # its archive is .txz
  tmp="$(mktemp -d)"
  fetch "$u/kitty-${PIN#v}-$a.txz" "$tmp/kitty.txz" || { rm -rf "${tmp:?}"; return 1; }
  if [ -e "$HOME/.local/kitty.app" ]; then mv "$HOME/.local/kitty.app" "$HOME/.local/kitty.app.before-$(date +%Y%m%d-%H%M%S)"; fi
  mkdir -p "$HOME/.local/kitty.app" && tar -xJf "$tmp/kitty.txz" -C "$HOME/.local/kitty.app"; rc=$?; rm -rf "${tmp:?}"
  [ "$rc" = 0 ] || return 1
  mkdir -p "$BIN" "$HOME/.local/share/applications"
  ln -sf "$HOME/.local/kitty.app/bin/kitty" "$HOME/.local/kitty.app/bin/kitten" "$BIN/"
  cp "$HOME/.local/kitty.app/share/applications/kitty.desktop" "$HOME/.local/share/applications/"
  sed -i "s|Icon=kitty|Icon=$HOME/.local/kitty.app/share/icons/hicolor/256x256/apps/kitty.png|g; s|Exec=kitty|Exec=$HOME/.local/kitty.app/bin/kitty|g" "$HOME/.local/share/applications/kitty.desktop"
}
special_neovim() {
  # The editor's own build of the pinned release (apt's is older than this configuration needs), under ~/.local/opt.
  # Its project publishes no checksum file.
  local a tmp rc u; u="$(gh_release neovim/neovim)"
  case "$ARCH" in aarch64|arm64) a=arm64 ;; *) a=x86_64 ;; esac
  tmp="$(mktemp -d)"; mkdir -p "$HOME/.local/opt" "$BIN"
  fetch "$u/nvim-linux-$a.tar.gz" "$tmp/n.tar.gz" && tar -xzf "$tmp/n.tar.gz" -C "$tmp" || { rm -rf "${tmp:?}"; return 1; }
  if [ -e "$HOME/.local/opt/nvim" ]; then mv "$HOME/.local/opt/nvim" "$HOME/.local/opt/nvim.before-$(date +%Y%m%d-%H%M%S)"; fi
  mv "$tmp/nvim-linux-$a" "$HOME/.local/opt/nvim" && ln -sf "$HOME/.local/opt/nvim/bin/nvim" "$BIN/nvim"
  rc=$?; rm -rf "${tmp:?}"; return $rc
}
special_nerd_font() {
  local d="$HOME/.local/share/fonts/FiraCodeNerdFont" tmp rc u; u="$(gh_release ryanoasis/nerd-fonts)"
  tmp="$(mktemp -d)"; mkdir -p "$d"
  fetch "$u/FiraCode.zip" "$tmp/FiraCode.zip" "$u/SHA-256.txt" && unzip -q -o "$tmp/FiraCode.zip" '*.ttf' -d "$d"
  rc=$?; rm -rf "${tmp:?}"; if have fc-cache; then fc-cache -f "$d" >/dev/null 2>&1 || true; fi; return $rc
}
# install_psmodule <module>[@<minimum version>]: a PowerShell module for this user, from the PowerShell Gallery,
# through pwsh 7.4 or later's own PSResourceGet; -TrustRepository trusts the Gallery for this one install.
install_psmodule() {
  local m="${1%%@*}" v=""
  case "$1" in *@*) v="${1#*@}" ;; esac
  have pwsh || { say "    pwsh is not there yet: the powershell row must succeed first"; return 1; }
  # -Repository PSGallery: a fresh pwsh asks Microsoft's artifact registry first, which answers a version range
  # with "Not Found".
  if [ -n "$v" ]; then pwsh -NoProfile -Command "Install-PSResource -Name '$m' -Version '[$v,)' -Repository PSGallery -Scope CurrentUser -TrustRepository"
  else pwsh -NoProfile -Command "Install-PSResource -Name '$m' -Repository PSGallery -Scope CurrentUser -TrustRepository"; fi
}

install_row() {   # $1: the debian field
  local how="$1" kind arg fn
  kind="${how%%:*}"; arg="${how#*:}"
  case "$kind" in
    apt)     # shellcheck disable=SC2086
             apt_install ${arg//,/ } ;;
    npm)     load_node; have npm || { say "    npm is not there yet: node's row must succeed first"; return 1; }; npm install -g "$arg" ;;
    psmodule) install_psmodule "$arg" ;;
    special) fn="special_${arg%%:*}"
             if declare -F "$fn" >/dev/null; then
               if [ "$arg" != "${arg#*:}" ]; then "$fn" "${arg#*:}"; else "$fn"; fi
             else say "    no function $fn in this script"; return 1; fi ;;
    *)       say "    unknown way: $how"; return 1 ;;
  esac
}

load_node
missing=0; installed=0; failed=0; there=0; skipped=0; needs=0
PIN=""
while IFS=$'\t' read -r name group check _mac how _win PIN need why extra; do
  case "$name" in ''|\#*) continue ;; esac
  if [ -z "${why:-}" ] || [ -n "${extra:-}" ]; then say "BAD ROW (9 fields wanted): $name"; failed=$((failed+1)); continue; fi
  if [ "$PIN" = - ]; then PIN=""; fi
  if [ -n "$ONLY" ] && [ "${ONLY#*,"$group",}" = "$ONLY" ]; then continue; fi
  if [ "$how" = - ]; then continue; fi                        # not for Debian
  if present "$check"; then
    there=$((there+1))
    if [ "$CHECK" = 1 ]; then found_line "$how"; say "ok        $name$LINE"; fi
    continue
  fi
  # An apt row below its floor: apt has no newer one to give, so it is said and does not count as missing.
  if [ -n "$OLD" ] && [ "${how#apt:}" != "$how" ]; then
    there=$((there+1)); say "OLD       $name  $OLD  ($how: apt has no newer one here; Debian's security updates patch it)"; continue
  fi
  if [ "$need" = optional ] && [ "$OPTIONAL" = 0 ] && ! { [ "$group" = desktop ] && [ "${ONLY#*,desktop,}" != "$ONLY" ]; }; then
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
  install_row "$how" </dev/null; rc=$?
  if [ "$rc" = 3 ]; then needs=$((needs+1)); say "   needs a person: run bash $HERE/dependencies-debian.bash --only $group in a terminal (it asks there)"
  elif [ "$rc" = 0 ] && { hash -r; present "$check"; }; then installed=$((installed+1)); say "   installed: $name"
  else failed=$((failed+1)); say "   NOT installed: $name"; fi
done <"$LIST"

if [ "$CHECK" = 1 ]; then
  say "SUMMARY (check): $there there ($ELSEWHERE from elsewhere), $missing missing, $skipped optional and missing. Nothing was installed."
  [ "$missing" = 0 ]; exit
fi
say "SUMMARY: $there were there, $installed installed, $failed not installed, $skipped optional left out.$(if [ "$needs" -gt 0 ]; then printf ' %s need a person: run this script in a terminal.' "$needs"; fi)"
[ "$failed" = 0 ]

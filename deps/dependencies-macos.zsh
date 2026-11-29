#!/bin/zsh
# deps/dependencies-macos.zsh: installs what deps/list.tsv names, on macOS, with Homebrew. Its twins are
# dependencies-debian.bash (Debian and Ubuntu) and dependencies-windows.ps1: the same list, the same flags.
#
#   dependencies-macos.zsh --check                  reports what is there and what is missing; installs nothing
#   dependencies-macos.zsh                          installs every REQUIRED row that is missing
#   dependencies-macos.zsh --with-optional          the optional rows too
#   dependencies-macos.zsh --only shell,editor      only those groups (core, shell, editor, apps, desktop, work);
#                                                   --only desktop installs the work's apps, all optional rows
#
# Safe to run twice: a row that is already there is skipped. It never removes or upgrades anything. Homebrew's
# own installer and Microsoft's driver ask the person (a password, a licence): this script answers nothing for them.
set -u
HERE="${0:A:h}"
ORIG_PATH=$PATH      # the person's own PATH, before this script puts Homebrew's first: what answers in their shell
# Where the installers of uv and the assistant's CLI put them. On a bare Mac (no dotfiles shell yet) it is not on the
# PATH, and a tool would be installed but not found: it goes at the END, so Homebrew's copies still answer first.
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$PATH:$HOME/.local/bin" ;; esac
LIST="${DEPS_LIST:-$HERE/list.tsv}"
CHECK=0; OPTIONAL=0; ONLY=""
while (( $# )); do
  case $1 in
    --check) CHECK=1 ;;
    --with-optional) OPTIONAL=1 ;;
    --only) ONLY=",$2,"; shift ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) print -u2 "unknown argument: $1"; exit 2 ;;
  esac
  shift
done
[[ "$(uname -s)" == Darwin || -n "${DEPS_TEST:-}" ]] || { print -u2 "this script is for macOS; on Debian or Ubuntu run dependencies-debian.bash"; exit 2 }
[[ -r "$LIST" ]] || { print -u2 "no list at $LIST"; exit 2 }

have() { command -v "$1" >/dev/null 2>&1 }
say() { print -r -- "$@" }

# Homebrew and node on the PATH of THIS script, wherever this Mac has them (DEPS_NO_BREW: a test leaves it out).
load_brew() {
  local b
  [[ -n ${DEPS_NO_BREW:-} ]] && return 1
  local test_brew=""; [[ -n ${DEPS_TEST:-} ]] && test_brew=${DEPS_BREW:-}     # the tests name a made-up brew
  for b in $test_brew /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x $b ]]; then eval "$($b shellenv zsh)"; return 0; fi
  done
  return 1
}
load_node() {
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # Sourced plainly, nvm uses the CURRENT FOLDER's .nvmrc: run from a project's folder, every npm row would be
  # checked and installed under that project's node. --no-use, then nvm's default: the node a new shell runs.
  if [[ -s "$NVM_DIR/nvm.sh" ]]; then source "$NVM_DIR/nvm.sh" --no-use >/dev/null 2>&1; nvm use default >/dev/null 2>&1; fi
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
version_of() { perl -e 'alarm 5; exec @ARGV' -- "$1" --version </dev/null 2>/dev/null | grep -o -E '[0-9]+\.[0-9]+(\.[0-9]+)?' | sed -n '1p' }

# present <the check field>: true if any one of its parts is there. A part <command>>=<version> is there only at
# that version or later. It leaves FOUND (the command found, if a command was), VER (its version, if the part
# had a floor) and OLD (what an older copy has, when that is all there is).
FOUND=""; VER=""; OLD=""
present() {
  local c p cmd want got
  FOUND=""; VER=""; OLD=""
  for c in ${(s:|:)1}; do
    case $c in
      path:/*) [[ -e ${c#path:} ]] && return 0 ;;
      path:*)  [[ -e "$HOME/${c#path:}" ]] && return 0 ;;
      font:*)  p=${c#font:}
               [[ -n "$(print -l "$HOME"/Library/Fonts/*${p}*(N) /Library/Fonts/*${p}*(N))" ]] && return 0 ;;
      odbc:*)  have odbcinst && odbcinst -q -d 2>/dev/null | grep -q -- "${c#odbc:}" && return 0 ;;
      py:*)    usable python3 && python3 -c "import ${c#py:}" >/dev/null 2>&1 && return 0 ;;
      psmodule:*) p=${c#psmodule:}; want=0.0; [[ $p == *@* ]] && want=${p#*@}
               have pwsh && pwsh -NoProfile -Command "if (Get-Module -ListAvailable -Name '${p%%@*}' | Where-Object { \$_.Version -ge [version]'$want' }) { exit 0 } else { exit 1 }" >/dev/null 2>&1 && return 0 ;;
      *'>='*)  cmd=${c%%>=*}; want=${c#*>=}
               if usable $cmd; then
                 got=$(version_of $cmd)
                 if [[ -n $got ]] && at_least $got $want; then FOUND=$cmd; VER=$got; return 0; fi
                 OLD="${got:-an unknown version}, $want or later wanted"
               fi ;;
      *)       usable $c && { FOUND=$c; return 0 } ;;
    esac
  done
  return 1
}
# source_of <command>: who put the file it runs there (zsh's :A resolves the links; no process is started).
source_of() {
  local p=${$(command -v $1 2>/dev/null):A}
  case $p in
    ${HOMEBREW_PREFIX:-/opt/homebrew}/*|/usr/local/Cellar/*) print brew ;;
    $HOME/.cargo/*|$HOME/.local/share/cargo/*) print cargo ;;
    $HOME/.nvm/*) print nvm ;;
    $HOME/.local/share/uv/*) print uv ;;
    $HOME/.fzf/*) print git ;;
    $HOME/.bun/*) print bun ;;
    $HOME/.local/share/claude/*) print claude ;;
    $HOME/.local/bin/uv|$HOME/.local/bin/uvx) if [[ -e $HOME/.config/uv/uv-receipt.json ]]; then print "uv's installer"; else print by-hand; fi ;;
    /usr/bin/*|/bin/*|/usr/sbin/*|/sbin/*|/System/*|/Library/Apple/*) print macos ;;
    /Applications/*) print app ;;
    *) print by-hand ;;
  esac
}
# found_line <the macos field>: sets LINE, what follows the name on an ok line: the version, where it comes from,
# and a word when the list's way would not update that copy (a brew: or cask: row found anywhere but Homebrew).
ELSEWHERE=0; LINE=""
found_line() {
  local how=$1 src
  LINE=""; [[ -n $VER ]] && LINE="  $VER"
  [[ -n $FOUND ]] || return 0
  src=$(source_of $FOUND)
  if [[ $src == app && $how == cask:* && -d ${HOMEBREW_PREFIX:-/opt/homebrew}/Caskroom/${how#cask:} ]]; then src=brew; fi
  if [[ $how == (brew|cask):* && $src != brew ]]; then
    ELSEWHERE=$((ELSEWHERE+1)); LINE="$LINE  ($src: not $how, so brew will not update it)"
  else
    LINE="$LINE  ($src)"
  fi
}
# usable <command>: it exists and can run. /usr/bin/cc, git, make and python3 are there on every Mac, but only as
# doors to Apple's command line tools: without those tools they do nothing but ask to install them. On another
# system (the tests run this script on Linux too) they are the programs themselves.
IS_MACOS=0; [[ "$(uname -s)" == Darwin ]] && IS_MACOS=1
usable() {
  have $1 || return 1
  if (( IS_MACOS )) && [[ "$(command -v $1)" == /usr/bin/(cc|gcc|clang|git|make|python3) ]] && ! xcode-select -p >/dev/null 2>&1; then return 1; fi
  return 0
}

# ---- the specials: one function for each special:<name> the list gives to macOS ----
special_xcode_tools() {
  if xcode-select -p >/dev/null 2>&1; then return 0; fi
  say "    Apple's command line tools: a window opens; click Install, wait for it, then run this script again."
  xcode-select --install || true
  return 1
}
special_nvm() {   # the pin: nvm's installer, at that tag
  # PROFILE=/dev/null: nvm's installer must not write into the home's start files; shell/shared/tools.sh loads nvm.
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${PIN:?the row names no pin}/install.sh" | PROFILE=/dev/null bash
}
special_node() {   # the pin: the node version. Made nvm's default, or, with "beside", installed beside the default.
  load_node
  have nvm || { say "    nvm is not loaded: the row above must succeed first"; return 1 }
  nvm install "${PIN:?the row names no pin}" || return 1
  # nvm install also switches this script's own node to the one installed: a node beside the default hands the
  # rows after it (npm's) back to the default, so their packages land in the node a new shell runs.
  if [[ ${1:-} != beside ]]; then nvm alias default "$PIN"; else nvm use default >/dev/null; fi
}
special_msodbcsql() {
  # Homebrew loads a non-official tap's code only once it is trusted (its Tap Trust page, since Homebrew 6): the
  # documented way trusts the one formula needed, never the whole tap; the person says yes to it. Homebrew then
  # shows Microsoft's licence and asks the person again: it is never accepted for them.
  local answer
  # Its yes is a person's, at a terminal: with none (a run over ssh or from a script), it is left for a person.
  if ! { : <"${DEPS_TTY:-/dev/tty}" } 2>/dev/null; then return 3; fi
  say "    Microsoft's ODBC driver comes from Microsoft's own Homebrew tap, which Homebrew loads only once you trust it."
  say "    This trusts that one formula, microsoft/mssql-release/msodbcsql18, not the whole tap."
  printf '    Type yes to trust it and install the driver (Homebrew then shows Microsoft'"'"'s licence and asks you): '
  read -r answer <"${DEPS_TTY:-/dev/tty}" 2>/dev/null || answer=""
  [[ $answer == yes ]] || { say "    not trusted: the driver is not installed"; return 1 }
  brew tap microsoft/mssql-release https://github.com/Microsoft/homebrew-mssql-release \
    && brew trust --formula microsoft/mssql-release/msodbcsql18 && brew install microsoft/mssql-release/msodbcsql18
}
special_claude() {   # the pin: the version its installer installs (it checks its own download; then it updates itself)
  curl -fsSL https://claude.ai/install.sh | bash -s "${PIN:?the row names no pin}"
}
special_uv() {   # the pin: uv's version
  # uv's own installer, the same on both POSIX systems, so `uv self update` updates it. The per-version installer
  # carries that version's checksums. UV_NO_MODIFY_PATH: shell/shared/path.sh already puts ~/.local/bin on the PATH.
  curl -LsSf "https://astral.sh/uv/${PIN:?the row names no pin}/install.sh" | env UV_NO_MODIFY_PATH=1 sh
}
special_uv_tool() {   # $1: the Python tool
  # A Python tool in its own environment, its command in ~/.local/bin, where it stays: Homebrew's python refuses a
  # plain pip install, and a tool run through uvx (a commit hook's pre-commit, for one) breaks when uv's cache is
  # cleaned. For pynvim, pynvim-python is what the editor looks for.
  have uv || { say "    uv is not there yet: its row must succeed first"; return 1 }
  uv tool install "$1"
}

# install_psmodule <module>[@<minimum version>]: a PowerShell module for this user, from the PowerShell Gallery,
# through pwsh 7.4 or later's own PSResourceGet. -TrustRepository trusts the Gallery for this one install, which
# this row asked for; no licence is accepted for the person.
install_psmodule() {
  local m=${1%%@*} v=""
  [[ $1 == *@* ]] && v=${1#*@}
  have pwsh || { say "    pwsh is not there yet: the powershell row must succeed first"; return 1 }
  # -Repository PSGallery: a fresh pwsh asks Microsoft's artifact registry first (its priority 40, the Gallery's 50),
  # which answers a version range with "Not Found".
  if [[ -n $v ]]; then pwsh -NoProfile -Command "Install-PSResource -Name '$m' -Version '[$v,)' -Repository PSGallery -Scope CurrentUser -TrustRepository"
  else pwsh -NoProfile -Command "Install-PSResource -Name '$m' -Repository PSGallery -Scope CurrentUser -TrustRepository"; fi
}

# driver_openssl <check|offer>: Microsoft's SQL Server driver loads OpenSSL (1.0 to 3) from Homebrew's unversioned
# opt/openssl link. When Homebrew points that link to openssl@4 (it does once openssl@4 arrives), the driver's
# encrypted login fails. check: says so. offer: asks the person to point it to the newest openssl@3, and says the
# way back. Homebrew may point it again at a later install; dots doctor checks it.
driver_openssl() {
  local p=${HOMEBREW_PREFIX:-/opt/homebrew} cur v answer
  [[ -d $p/opt/msodbcsql18 ]] || return 0
  cur=$(readlink "$p/opt/openssl" 2>/dev/null) || cur=""
  [[ $cur == *openssl@4* ]] || return 0
  v=$(ls "$p/Cellar/openssl@3" 2>/dev/null | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
  say "PROBLEM   the SQL Server driver: it loads OpenSSL 1.0 to 3 from $p/opt/openssl, which points to openssl@4 ($cur): its encrypted login fails"
  if [[ -z $v ]]; then say "          the fix: brew install openssl@3, then run this again"; return 1; fi
  say "          the fix: ln -sfn ../Cellar/openssl@3/$v $p/opt/openssl   (the way back: ln -sfn $cur $p/opt/openssl)"
  [[ $1 == offer ]] || return 1
  printf '          Type yes to point it to openssl@3 %s now: ' "$v"
  read -r answer <"${DEPS_TTY:-/dev/tty}" 2>/dev/null || answer=""
  if [[ $answer == yes ]]; then
    ln -sfn "../Cellar/openssl@3/$v" "$p/opt/openssl" || return 1
    say "          done: it points to openssl@3 $v (pwsh and dotnet use openssl@4 by its own path and are not touched)"
    return 0
  fi
  say "          not changed"; return 1
}

# shadow_report <command> <the macos field>: each copy of a brew: or cask: row's command in a folder that comes BEFORE
# Homebrew's on the person's PATH answers instead of Homebrew's. Each is named with its version. The command to move
# it aside (by the person's hand: this script never moves or removes it) is printed ONLY when Homebrew's own copy is
# installed, so it answers after the move; otherwise the line says to install Homebrew's first, and prints no move,
# so no printed line can leave a tool missing.
shadow_report() {
  local cmd=$1 how=$2 hb=${HOMEBREW_PREFIX:-/opt/homebrew}/bin d i=0 hbi=0 ver sud inst
  local -a dirs; dirs=(${(us.:.)ORIG_PATH})          # each folder once, in its first place
  for d in $dirs; do i=$((i+1)); if [[ $d == $hb ]]; then hbi=$i; break; fi; done
  (( hbi > 1 )) || return 0
  for d in ${dirs[1,hbi-1]}; do
    [[ -x $d/$cmd && ! -d $d/$cmd ]] || continue
    ver=$(version_of $d/$cmd)
    if [[ ! -x $hb/$cmd ]]; then
      inst="brew install ${how#brew:}"; [[ $how == cask:* ]] && inst="brew install --cask ${how#cask:}"
      say "SHADOW    $cmd: $d/$cmd${ver:+ ($ver)} answers, and Homebrew's is not installed: first: $inst (then run this again)"
      continue
    fi
    sud=""; [[ -w $d ]] || sud="sudo "
    say "SHADOW    $cmd: $d/$cmd${ver:+ ($ver)} answers before Homebrew's $hb/$cmd. To let Homebrew's answer, move it aside by hand: ${sud}mv $d/$cmd $d/$cmd.before-homebrew"
  done
}

install_row() {   # $1: the macos field
  local how=$1 kind arg
  kind=${how%%:*}; arg=${how#*:}
  case $kind in
    brew)    brew install $arg ;;
    cask)    brew install --cask $arg ;;
    npm)     load_node; have npm || { say "    npm is not there yet: node's row must succeed first"; return 1 }; npm install -g $arg ;;
    psmodule) install_psmodule "$arg" ;;
    special) if (( ${+functions[special_${arg%%:*}]} )); then
               if [[ $arg == *:* ]]; then special_${arg%%:*} "${arg#*:}"; else special_${arg%%:*}; fi
             else say "    no function special_${arg%%:*} in this script"; return 1; fi ;;
    system)  say "    it comes with macOS; if it is missing, update macOS"; return 1 ;;
    *)       say "    unknown way: $how"; return 1 ;;
  esac
}

load_brew || true
load_node
missing=0; installed=0; failed=0; there=0; skipped=0; DRIVER_ROW=0; needs=0
needs_brew=0
typeset -a rows
rows=("${(@f)$(grep -v -E '^[[:space:]]*(#|$)' "$LIST")}")

# Homebrew first, if any row to install needs it.
if (( ! CHECK )) && ! have brew; then
  for row in $rows; do
    parts=("${(@ps:\t:)row}")
    [[ ${parts[4]} == (brew|cask):* ]] && needs_brew=1
  done
  if (( needs_brew )); then
    say "Homebrew is not installed. Its own installer runs now and asks for your Mac's password."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"   # the list's one unpinned installer: Homebrew publishes it at no version || { say "Homebrew was not installed; nothing else was tried."; exit 1 }
    load_brew || { say "Homebrew is installed but not found; open a new terminal and run this script again."; exit 1 }
  fi
fi

for row in $rows; do
  parts=("${(@ps:\t:)row}")
  if (( ${#parts} != 9 )); then say "BAD ROW (${#parts} fields, 9 wanted): ${parts[1]}"; failed=$((failed+1)); continue; fi
  name=${parts[1]}; group=${parts[2]}; check=${parts[3]}; how=${parts[4]}; PIN=${parts[7]}; need=${parts[8]}
  [[ $PIN == - ]] && PIN=""
  if [[ -n $ONLY && $ONLY != *,$group,* ]]; then continue; fi
  if [[ $how == - ]]; then continue; fi                      # not for macOS
  SHADOW_CMD=""; c1=${check%%|*}; c1=${c1%%>=*}
  if [[ $how == (brew|cask):* && $c1 != *:* ]]; then SHADOW_CMD=$c1; fi
  [[ $how == special:msodbcsql ]] && DRIVER_ROW=1            # the driver's OpenSSL link is checked after the rows
  if present "$check"; then
    there=$((there+1))
    if (( CHECK )); then found_line "$how"; say "ok        $name$LINE"; fi
    [[ -n $SHADOW_CMD ]] && shadow_report $SHADOW_CMD $how
    continue
  fi
  if [[ $need == optional ]] && (( ! OPTIONAL )) && ! [[ $group == desktop && $ONLY == *,desktop,* ]]; then
    skipped=$((skipped+1))
    if (( CHECK )); then
      if [[ -n $OLD ]]; then say "optional  $name  (old: $OLD; --with-optional installs it: $how)"
      else say "optional  $name  (missing; --with-optional installs it: $how)"; fi
    fi
    continue
  fi
  if (( CHECK )); then
    missing=$((missing+1))
    if [[ -n $OLD ]]; then say "OLD       $name  $OLD  ($how)"; else say "MISSING   $name  ($how)"; fi
    [[ -n $SHADOW_CMD ]] && shadow_report $SHADOW_CMD $how
    continue
  fi
  say "== $name ($how)"
  install_row "$how"; rc=$?
  if (( rc == 3 )); then
    needs=$((needs+1)); say "   needs a person: run zsh ${0:A} --only $group in a terminal (it asks there)"
  elif (( rc == 0 )) && { hash -r; load_brew; present "$check" }; then installed=$((installed+1)); say "   installed: $name"
  else failed=$((failed+1)); say "   NOT installed: $name"; fi
done

if (( CHECK )); then
  if (( DRIVER_ROW )); then driver_openssl check || missing=$((missing+1)); fi
  say "SUMMARY (check): $there there ($ELSEWHERE from elsewhere), $missing missing, $skipped optional and missing. Nothing was installed."
  (( missing == 0 )); exit
fi
if (( DRIVER_ROW )); then driver_openssl offer || failed=$((failed+1)); fi
say "SUMMARY: $there were there, $installed installed, $failed not installed, $skipped optional left out.$( (( needs )) && print -n " $needs need a person: run this script in a terminal.")"
(( failed == 0 ))

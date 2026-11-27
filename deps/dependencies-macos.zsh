#!/bin/zsh
# deps/dependencies-macos.zsh: installs what deps/list.tsv names, on macOS, with Homebrew. Its twin for Debian
# and Ubuntu is dependencies-debian.bash: the same list, the same flags.
#
#   dependencies-macos.zsh --check                  reports what is there and what is missing; installs nothing
#   dependencies-macos.zsh                          installs every REQUIRED row that is missing
#   dependencies-macos.zsh --with-optional          the optional rows too
#   dependencies-macos.zsh --only shell,editor      only those groups (core, shell, editor, apps, work)
#
# Safe to run twice: a row that is already there is skipped. It never removes or upgrades anything. Homebrew's
# own installer and Microsoft's driver ask the person (a password, a licence): this script answers nothing for them.
set -u
HERE="${0:A:h}"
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

# Homebrew and node on the PATH of THIS script, wherever this Mac has them.
load_brew() {
  local b
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x $b ]]; then eval "$($b shellenv zsh)"; return 0; fi
  done
  return 1
}
load_node() {
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [[ -s "$NVM_DIR/nvm.sh" ]]; then source "$NVM_DIR/nvm.sh" >/dev/null 2>&1; fi
}

# present <the check field>: true if any one of its parts is there.
present() {
  local c p
  for c in ${(s:|:)1}; do
    case $c in
      path:/*) [[ -e ${c#path:} ]] && return 0 ;;
      path:*)  [[ -e "$HOME/${c#path:}" ]] && return 0 ;;
      font:*)  p=${c#font:}
               [[ -n "$(print -l "$HOME"/Library/Fonts/*${p}*(N) /Library/Fonts/*${p}*(N))" ]] && return 0 ;;
      odbc:*)  have odbcinst && odbcinst -q -d 2>/dev/null | grep -q -- "${c#odbc:}" && return 0 ;;
      py:*)    usable python3 && python3 -c "import ${c#py:}" >/dev/null 2>&1 && return 0 ;;
      *)       usable $c && return 0 ;;
    esac
  done
  return 1
}
# usable <command>: it exists and can run. /usr/bin/cc, git, make and python3 are there on every Mac, but only as
# doors to Apple's command line tools: without those tools they do nothing but ask to install them.
usable() {
  have $1 || return 1
  if [[ "$(command -v $1)" == /usr/bin/(cc|gcc|clang|git|make|python3) ]] && ! xcode-select -p >/dev/null 2>&1; then return 1; fi
  return 0
}

# ---- the specials: one function for each special:<name> the list gives to macOS ----
special_xcode_tools() {
  if xcode-select -p >/dev/null 2>&1; then return 0; fi
  say "    Apple's command line tools: a window opens; click Install, wait for it, then run this script again."
  xcode-select --install || true
  return 1
}
special_nvm() {
  # PROFILE=/dev/null: nvm's installer must not write into the home's start files; shell/shared/tools.sh loads nvm.
  curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | PROFILE=/dev/null bash
}
special_node() {
  load_node
  have nvm || { say "    nvm is not loaded: the row above must succeed first"; return 1 }
  nvm install "$1" && nvm alias default "$1"
}
special_msodbcsql() {
  say "    Microsoft's ODBC driver: Homebrew shows Microsoft's licence and asks YOU to accept it."
  brew tap microsoft/mssql-release https://github.com/Microsoft/homebrew-mssql-release && brew install msodbcsql18
}
special_claude() {
  curl -fsSL https://claude.ai/install.sh | bash
}
special_pynvim() {
  # Homebrew has no formula for it and its python refuses a plain pip install: uv keeps it in its own environment
  # and puts pynvim-python on the PATH, which is what the editor looks for.
  have uv || { say "    uv is not there yet: its row must succeed first"; return 1 }
  uv tool install pynvim
}

install_row() {   # $1: the macos field
  local how=$1 kind arg
  kind=${how%%:*}; arg=${how#*:}
  case $kind in
    brew)    brew install $arg ;;
    cask)    brew install --cask $arg ;;
    npm)     load_node; have npm || { say "    npm is not there yet: node's row must succeed first"; return 1 }; npm install -g $arg ;;
    special) if (( ${+functions[special_${arg%%:*}]} )); then
               if [[ $arg == *:* ]]; then special_${arg%%:*} "${arg#*:}"; else special_${arg%%:*}; fi
             else say "    no function special_${arg%%:*} in this script"; return 1; fi ;;
    system)  say "    it comes with macOS; if it is missing, update macOS"; return 1 ;;
    *)       say "    unknown way: $how"; return 1 ;;
  esac
}

load_brew || true
load_node
missing=0; installed=0; failed=0; there=0; skipped=0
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
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || { say "Homebrew was not installed; nothing else was tried."; exit 1 }
    load_brew || { say "Homebrew is installed but not found; open a new terminal and run this script again."; exit 1 }
  fi
fi

for row in $rows; do
  parts=("${(@ps:\t:)row}")
  if (( ${#parts} != 7 )); then say "BAD ROW (${#parts} fields, 7 wanted): ${parts[1]}"; failed=$((failed+1)); continue; fi
  name=${parts[1]}; group=${parts[2]}; check=${parts[3]}; how=${parts[4]}; need=${parts[6]}
  if [[ -n $ONLY && $ONLY != *,$group,* ]]; then continue; fi
  if [[ $how == - ]]; then continue; fi                      # not for macOS
  if present "$check"; then there=$((there+1)); (( CHECK )) && say "ok        $name"; continue; fi
  if [[ $need == optional ]] && (( ! OPTIONAL )); then
    skipped=$((skipped+1)); (( CHECK )) && say "optional  $name  (missing; --with-optional installs it: $how)"; continue
  fi
  if (( CHECK )); then missing=$((missing+1)); say "MISSING   $name  ($how)"; continue; fi
  say "== $name ($how)"
  if install_row "$how" && { hash -r; load_brew; present "$check" }; then installed=$((installed+1)); say "   installed: $name"
  else failed=$((failed+1)); say "   NOT installed: $name"; fi
done

if (( CHECK )); then
  say "SUMMARY (check): $there there, $missing missing, $skipped optional and missing. Nothing was installed."
  (( missing == 0 )); exit
fi
say "SUMMARY: $there were there, $installed installed, $failed not installed, $skipped optional left out."
(( failed == 0 ))

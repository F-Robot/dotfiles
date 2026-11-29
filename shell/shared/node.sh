# shell/shared/node.sh: read by BOTH shells, interactive or not (zsh's zshenv reads it for zsh scripts too), so a
# script and an agent find node as a person does. Self-contained: it needs nothing read before it. nvm itself is
# NEVER read here: it is read the first time `nvm` is typed.
#
# 1. THE DEFAULT. Reading nvm.sh and choosing nvm's default takes most of a shell's start (a quarter of a second
#    here), so nvm's `default` is followed through its alias files to the newest installed match, as nvm would,
#    and kept in a cache. Any shell makes the cache again when nvm's aliases or its installed versions are newer
#    than it (right after `nvm install` or a new default, an agent's script finds the new node at once).
# 2. THE FOLDER'S .nvmrc. A .nvmrc in the folder the shell starts in, or in any folder above it, chooses the node
#    instead, read the way nvm reads it (comments and key=value lines left out; one version line) and matched
#    against the INSTALLED versions only: N, N.M or N.M.P takes the newest installed that is it or starts with it;
#    node or stable the newest of all; lts/<name>, lts/* or another alias is followed through nvm's alias files.
#    After each change of folder it is done again: in every zsh (its chpwd hook), a script's too; in bash at the
#    next prompt, so in an interactive bash only (a bash script keeps the node it started with). A version that is
#    not installed changes nothing and says one line in a person's shell, nothing in any other.
# 3. FIRST ON THE PATH. Read a second time (zsh's two files both read it, each after the PATH file), it puts nvm's node
#    folder first again, so a node in Homebrew's or cargo's folder never answers in its place.
# 4. THE DEFAULT'S FOLDER LAST. Where a .nvmrc picks another node, the default's bin folder stays at the END of the
#    PATH: node, npm and npx are the folder's, and a command installed globally under the default (the npm rows of
#    the dependency list) is still found. No other node folder of nvm's stays on the PATH.
# bun's folder goes on the PATH here too.

# _dots_path_out <folder>: take a folder out of the PATH, wherever and however often it is there.
_dots_path_out() {
  _po=":$PATH:"
  while case "$_po" in *":$1:"*) true ;; *) false ;; esac; do
    _po="${_po%%":$1:"*}:${_po#*":$1:"}"
  done
  _po="${_po#:}"
  PATH="${_po%:}"
  unset _po
}

# _dots_path_out_nodes: take every node folder of nvm's ($NVM_DIR/versions/node/*/bin) out of the PATH: the one
# `nvm install` or `nvm use` put there, a parent shell's, an older one of ours. Folders that are not nvm's stay.
_dots_path_out_nodes() {
  _pn_rest="$PATH:"
  _pn_new=
  while [ -n "$_pn_rest" ]; do
    _pn_dir="${_pn_rest%%:*}"
    _pn_rest="${_pn_rest#*:}"
    case "$_pn_dir" in
      '' | "$NVM_DIR"/versions/node/*/bin) ;;
      *) _pn_new="${_pn_new:+$_pn_new:}$_pn_dir" ;;
    esac
  done
  PATH="$_pn_new"
  unset _pn_rest _pn_new _pn_dir
}

# _dots_node_place <bin>: <bin> first on the PATH and every other node folder of nvm's out, but the default's, which
# goes LAST when <bin> is another node (4 above).
_dots_node_place() {
  _dots_path_out_nodes
  PATH="$1${PATH:+:$PATH}"
  if [ -n "${_DOTS_NODE_DEFAULT_BIN:-}" ] && [ "$_DOTS_NODE_DEFAULT_BIN" != "$1" ]; then
    PATH="$PATH:$_DOTS_NODE_DEFAULT_BIN"
  fi
  export PATH
}

# _dots_node_resolve <version>: the bin folder of the newest INSTALLED node that matches, or nothing.
_dots_node_resolve() {
  [ -n "${ZSH_VERSION:-}" ] && setopt localoptions nullglob
  _nr_want="${1#v}"
  _nr_hops=0
  while :; do
    case "$_nr_want" in
      node | stable) _nr_want=; break ;;
      lts/* | default | [a-z]*)
        if [ "$_nr_hops" -lt 3 ] && [ -r "$NVM_DIR/alias/$_nr_want" ]; then
          read -r _nr_want <"$NVM_DIR/alias/$_nr_want" || :
          _nr_want="${_nr_want#v}"
          _nr_hops=$((_nr_hops + 1))
        else
          unset _nr_want _nr_hops
          return 1
        fi
        ;;
      *) break ;;
    esac
  done
  _nr_best=
  _nr_bm=-1; _nr_bn=-1; _nr_bp=-1
  for _nr_dir in "$NVM_DIR"/versions/node/v*; do
    _nr_dir="${_nr_dir%/}"              # a person's zsh globs with MARK_DIRS: no slash after the folder's name
    [ -x "$_nr_dir/bin/node" ] || continue
    _nr_v="${_nr_dir##*/v}"
    if [ -n "$_nr_want" ]; then
      case "$_nr_v" in
        "$_nr_want" | "$_nr_want".*) ;;
        *) continue ;;
      esac
    fi
    _nr_m="${_nr_v%%.*}"; _nr_r="${_nr_v#*.}"; _nr_n="${_nr_r%%.*}"; _nr_p="${_nr_r#*.}"; _nr_p="${_nr_p%%[!0-9]*}"
    case "$_nr_m$_nr_n$_nr_p" in *[!0-9]* | '') continue ;; esac
    if [ "$_nr_m" -gt "$_nr_bm" ] || { [ "$_nr_m" -eq "$_nr_bm" ] && { [ "$_nr_n" -gt "$_nr_bn" ] || { [ "$_nr_n" -eq "$_nr_bn" ] && [ "$_nr_p" -gt "$_nr_bp" ]; }; }; }; then
      _nr_best="$_nr_dir/bin"; _nr_bm="$_nr_m"; _nr_bn="$_nr_n"; _nr_bp="$_nr_p"
    fi
  done
  [ -n "$_nr_best" ] && printf '%s\n' "$_nr_best"
  _nr_ok=$?
  unset _nr_want _nr_hops _nr_best _nr_bm _nr_bn _nr_bp _nr_dir _nr_v _nr_m _nr_r _nr_n _nr_p
  return "$_nr_ok"
}

# _dots_node_follow: choose the node for the folder the shell is in now. Sets _DOTS_NVMRC_NOTE when a .nvmrc asks
# for a version that is not installed (the root files and the folder hook say it, in a person's shell only).
_dots_node_follow() {
  _nf_dir="$PWD"
  _nf_file=
  while [ -n "$_nf_dir" ]; do
    if [ -r "$_nf_dir/.nvmrc" ]; then _nf_file="$_nf_dir/.nvmrc"; break; fi
    [ "$_nf_dir" = / ] && break
    _nf_dir="${_nf_dir%/*}"
    [ -z "$_nf_dir" ] && _nf_dir=/
  done
  _nf_want=
  if [ -n "$_nf_file" ]; then
    _nf_lines=0
    while IFS= read -r _nf_line || [ -n "$_nf_line" ]; do
      _nf_line="${_nf_line%%[#]*}"            # [#]: zsh's extended globbing reads a bare # as an operator
      _nf_line="${_nf_line#"${_nf_line%%[![:space:]]*}"}"
      _nf_line="${_nf_line%"${_nf_line##*[![:space:]]}"}"
      case "$_nf_line" in '' | *=*) continue ;; esac
      _nf_want="$_nf_line"
      _nf_lines=$((_nf_lines + 1))
    done <"$_nf_file"
    [ "$_nf_lines" = 1 ] || _nf_want=
  fi
  _nf_bin="${_DOTS_NODE_DEFAULT_BIN:-}"
  if [ -n "$_nf_want" ]; then
    if _nf_found="$(_dots_node_resolve "$_nf_want")"; then
      _nf_bin="$_nf_found"
    else
      _DOTS_NVMRC_NOTE="node $_nf_want ($_nf_file) is not installed: nvm install $_nf_want"
    fi
  fi
  if [ "$_nf_bin" != "${_DOTS_NODE_BIN:-}" ]; then
    if [ -n "$_nf_bin" ]; then
      _dots_node_place "$_nf_bin"         # the chosen first, no stale node folder, the default's last
      export NVM_BIN="$_nf_bin"
    elif [ -n "${_DOTS_NODE_BIN:-}" ]; then
      _dots_path_out "$_DOTS_NODE_BIN"
    fi
    export PATH
    _DOTS_NODE_BIN="$_nf_bin"
  fi
  unset _nf_dir _nf_file _nf_want _nf_lines _nf_line _nf_bin _nf_found
}

# _dots_node_hook: after a change of folder, follow it; in a person's shell, say a missing version. It keeps the
# last command's status, so a prompt drawn after it still shows the right one.
_dots_node_hook() {
  _nh_status=$?
  if [ "$PWD" != "${_DOTS_NODE_PWD:-}" ]; then
    _DOTS_NODE_PWD="$PWD"
    _dots_node_follow
    if [ -n "${_DOTS_NVMRC_NOTE:-}" ] && [ -n "${DOTFILES_IS_PERSON:-}" ]; then
      printf 'dotfiles: %s\n' "$_DOTS_NVMRC_NOTE" >&2
    fi
    unset _DOTS_NVMRC_NOTE
  fi
  return "$_nh_status"
}

if [ -z "${_DOTS_NODE_READ:-}" ]; then
  _DOTS_NODE_READ=1
  : "${NVM_DIR:=$HOME/.nvm}"
  _nv_cache="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/nvm-default-bin"
  _nv_sh=
  if [ -s "$NVM_DIR/nvm.sh" ]; then
    _nv_sh="$NVM_DIR/nvm.sh"
  elif [ -n "${HOMEBREW_PREFIX:-}" ] && [ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ]; then
    _nv_sh="$HOMEBREW_PREFIX/opt/nvm/nvm.sh"
  fi
  if [ -n "$_nv_sh" ]; then
    _nv_bin=
    # valid unless nvm's aliases or versions changed after it (the same second counts as before: bash 3.2's -nt
    # compares whole seconds)
    if [ -s "$_nv_cache" ] \
       && ! [ "$NVM_DIR/alias" -nt "$_nv_cache" ] \
       && ! [ "$NVM_DIR/alias/default" -nt "$_nv_cache" ] \
       && ! [ "$NVM_DIR/versions/node" -nt "$_nv_cache" ]; then
      read -r _nv_bin <"$_nv_cache"
    fi
    if [ -z "$_nv_bin" ] || [ ! -x "$_nv_bin/node" ]; then
      if _nv_bin="$(_dots_node_resolve default)"; then
        mkdir -p "${_nv_cache%/*}" && printf '%s\n' "$_nv_bin" >|"$_nv_cache"
      else
        _nv_bin=                       # no default set, or it names a version that is not installed
      fi
    fi
    _DOTS_NVM_SH="$_nv_sh"
    # nvm <anything>: read nvm itself now, then run the command
    nvm() {
      unset -f nvm
      . "$_DOTS_NVM_SH"
      nvm "$@"
    }
    _DOTS_NODE_DEFAULT_BIN="$_nv_bin"
    _DOTS_NODE_BIN=
    [ -n "$_nv_bin" ] && _dots_path_out "$_nv_bin"     # placed again just below, as the default or not at all
    export NVM_DIR
    _DOTS_NODE_PWD="$PWD"
    _dots_node_follow
    # Node follows each change of folder. In zsh every shell does, a script's too (its chpwd hook): a command that
    # goes into a .nvmrc folder runs that folder's node. bash has no such hook: it follows at its next prompt, so
    # only an interactive bash does (a bash script keeps the node it started with: start it in the folder).
    if [ -n "${ZSH_VERSION:-}" ]; then
      autoload -Uz add-zsh-hook && add-zsh-hook chpwd _dots_node_hook
    else
      case $- in
        *i*) PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_dots_node_hook" ;;
      esac
    fi
    unset _nv_bin
  fi
  unset _nv_cache _nv_sh
  if [ -d "$HOME/.bun/bin" ]; then
    export BUN_INSTALL="$HOME/.bun"
    case ":$PATH:" in
      *":$BUN_INSTALL/bin:"*) ;;
      *) PATH="$BUN_INSTALL/bin:$PATH"; export PATH ;;
    esac
  fi
elif [ -n "${_DOTS_NODE_BIN:-}" ]; then
  # Read again (zsh's interactive file reads this one a second time, AFTER the PATH file put other folders in
  # front: Homebrew's, cargo's). A node of theirs must not answer in place of the folder's choice: nvm's node first,
  # and the default's folder last again.
  _dots_node_place "$_DOTS_NODE_BIN"
fi

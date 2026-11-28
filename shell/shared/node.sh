# shell/shared/node.sh: read by BOTH shells, interactive or not (zsh's zshenv reads it for zsh scripts too), so a
# script and an agent find node as a person does. Self-contained: it needs nothing read before it. nvm itself is
# never read here, except once, in an interactive shell, to make the default's cache.
#
# 1. THE DEFAULT. Reading nvm.sh and choosing nvm's default takes most of a shell's start (a quarter of a second
#    here), so the default node's folder goes on the PATH from a cache, and nvm is read the first time `nvm` is
#    typed. An interactive shell makes the cache again, the slow way and once, when nvm's aliases or its installed
#    versions are newer than the cache.
# 2. THE FOLDER'S .nvmrc. A .nvmrc in the folder the shell starts in, or in any folder above it, chooses the node
#    instead, read the way nvm reads it (comments and key=value lines left out; one version line) and matched
#    against the INSTALLED versions only: N, N.M or N.M.P takes the newest installed that is it or starts with it;
#    node or stable the newest of all; lts/<name>, lts/* or another alias is followed through nvm's alias files.
#    A person's shell does it again after each change of folder (zsh's chpwd, bash's prompt). A version that is not
#    installed changes nothing and says one line in a person's shell, nothing in any other.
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
    [ -n "${_DOTS_NODE_BIN:-}" ] && _dots_path_out "$_DOTS_NODE_BIN"
    if [ -n "$_nf_bin" ]; then
      _dots_path_out "$_nf_bin"
      PATH="$_nf_bin${PATH:+:$PATH}"
      export NVM_BIN="$_nf_bin"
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
    if [ -n "$_nv_bin" ] && [ -x "$_nv_bin/node" ]; then
      _DOTS_NVM_SH="$_nv_sh"
      # nvm <anything>: read nvm itself now, then run the command
      nvm() {
        unset -f nvm
        . "$_DOTS_NVM_SH"
        nvm "$@"
      }
    else
      _nv_bin=
      case $- in
        *i*)
          . "$_nv_sh"
          if [ -n "${NVM_BIN:-}" ] && [ -x "$NVM_BIN/node" ]; then
            _nv_bin="$NVM_BIN"
            mkdir -p "${_nv_cache%/*}" && printf '%s\n' "$NVM_BIN" >|"$_nv_cache"
          fi
          ;;
      esac
    fi
    _DOTS_NODE_DEFAULT_BIN="$_nv_bin"
    _DOTS_NODE_BIN=
    [ -n "$_nv_bin" ] && _dots_path_out "$_nv_bin"     # placed again just below, as the default or not at all
    export NVM_DIR
    _DOTS_NODE_PWD="$PWD"
    _dots_node_follow
    # A person's shell follows each change of folder (an interactive shell gets the hook; it speaks for a person).
    case $- in
      *i*)
        if [ -n "${ZSH_VERSION:-}" ]; then
          autoload -Uz add-zsh-hook && add-zsh-hook chpwd _dots_node_hook
        else
          PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_dots_node_hook"
        fi
        ;;
    esac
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
fi

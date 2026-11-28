# shell/shared/node.sh: read by BOTH shells, interactive or not (zsh's zshenv reads it for zsh scripts too), so a
# script and an agent find node as a person does. Self-contained: it needs nothing read before it.
#
# Reading nvm.sh and choosing nvm's default takes most of a shell's start (a quarter of a second here), so the
# default node's folder goes on the PATH from a cache, and nvm itself is read the first time `nvm` is typed. An
# interactive shell makes the cache again, the slow way and once, when nvm's aliases or its installed versions are
# newer than the cache. bun's folder goes on the PATH here too.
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
      case ":$PATH:" in
        *":$_nv_bin:"*) ;;
        *) PATH="$_nv_bin:$PATH" ;;
      esac
      export PATH NVM_DIR
      export NVM_BIN="$_nv_bin"
      _DOTS_NVM_SH="$_nv_sh"
      # nvm <anything>: read nvm itself now, then run the command
      nvm() {
        unset -f nvm
        . "$_DOTS_NVM_SH"
        nvm "$@"
      }
    else
      case $- in
        *i*)
          . "$_nv_sh"
          if [ -n "${NVM_BIN:-}" ] && [ -x "$NVM_BIN/node" ]; then
            mkdir -p "${_nv_cache%/*}" && printf '%s\n' "$NVM_BIN" >|"$_nv_cache"
          fi
          ;;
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
fi

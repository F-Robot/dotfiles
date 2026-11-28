# shell/shared/env.sh: read by EVERY shell (bash 3.2 and later, zsh; a person's, a script's, an agent's). Plain
# exports only, the same on every machine, and none that changes how a tool behaves: those are a person's only
# (shell/shared/env-person.sh), so an agent's shell keeps every tool's default. What belongs to one machine or one
# person (a token, a name, an address) lives in local.sh, untracked.

# Basics
export EDITOR='nvim'
export PAGER='less'
export LANG='en_US.UTF-8'
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# node's version manager
export NVM_DIR="$HOME/.nvm"

# GnuPG: the terminal it asks on; its own folder only where that folder exists
if [ -n "${ZSH_VERSION:-}" ] && [ -n "${TTY:-}" ]; then
  export GPG_TTY="$TTY"                # zsh knows its terminal: no program to start
elif [ -t 0 ]; then
  GPG_TTY="$(tty)"
  export GPG_TTY
fi
if [ -d "$XDG_CONFIG_HOME/gnupg" ]; then
  export GNUPGHOME="$XDG_CONFIG_HOME/gnupg"
fi

# Kits that are not on every machine: each only where its folder exists.
if [ -d "$HOME/Library/Android/sdk" ]; then
  export ANDROID_HOME="$HOME/Library/Android/sdk"
fi
if [ -d /Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home ]; then
  export JAVA_HOME=/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home
fi
if [ -d "$XDG_DATA_HOME/pnpm" ]; then
  export PNPM_HOME="$XDG_DATA_HOME/pnpm"
fi
if [ -f "$XDG_CONFIG_HOME/lua/luarocks-5.1.lua" ]; then
  export LUAROCKS_CONFIG="$XDG_CONFIG_HOME/lua/luarocks-5.1.lua"
  export LUA_PATH="${LUA_PATH:-};$HOME/.local/lib/lua/share/lua/5.1/?.lua;$HOME/.local/lib/lua/share/lua/5.1/?/init.lua"
  export LUA_CPATH="$HOME/.local/lib/lua/lib/lua/5.1/?.so"
fi

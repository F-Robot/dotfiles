# shell/powershell/env.ps1: read by EVERY PowerShell session (a person's, a script's, an agent's), as shell/shared/env.sh
# is by every POSIX shell: plain settings only, the same on every machine, and none that changes how a tool behaves
# (those are a person's: env-person.ps1). test/cases/p2-editor-powershell.sh holds every name of env.sh here. What
# belongs to one machine or one person (a token, a name, an address) lives in local.ps1, untracked.

# Basics. The XDG folders are set on Windows too: neovim, git, lazygit and starship then read ~/.config there as
# they do on macOS and Linux (install/link.ps1 links the repository's configuration into it).
$env:EDITOR = 'nvim'
$env:PAGER = 'less'
$env:LANG = 'en_US.UTF-8'
if (-not $env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME = Join-Path $HOME '.config' }
if (-not $env:XDG_DATA_HOME) { $env:XDG_DATA_HOME = [System.IO.Path]::Combine($HOME, '.local', 'share') }
if (-not $env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME = Join-Path $HOME '.cache' }
if (-not $env:XDG_STATE_HOME) { $env:XDG_STATE_HOME = [System.IO.Path]::Combine($HOME, '.local', 'state') }

# node's version manager (its folder; nvm itself is a POSIX shell function: path.ps1 puts its default node on the PATH)
$env:NVM_DIR = Join-Path $HOME '.nvm'

# GnuPG: the terminal it asks on (macOS and Linux, when this shell has one); its own folder only where it exists
if (-not $DOTFILES_WINDOWS -and -not [Console]::IsInputRedirected -and (Get-Command -Name tty -CommandType Application -ErrorAction Ignore)) {
  $dotfilesTty = & tty 2>$null
  if ($LASTEXITCODE -eq 0 -and $dotfilesTty) { $env:GPG_TTY = $dotfilesTty }
  Remove-Variable -Name dotfilesTty
}
if (Test-Path -LiteralPath (Join-Path $env:XDG_CONFIG_HOME 'gnupg') -PathType Container) {
  $env:GNUPGHOME = Join-Path $env:XDG_CONFIG_HOME 'gnupg'
}

# Kits that are not on every machine: each only where its folder exists.
if (Test-Path -LiteralPath ([System.IO.Path]::Combine($HOME, 'Library', 'Android', 'sdk'))) {
  $env:ANDROID_HOME = [System.IO.Path]::Combine($HOME, 'Library', 'Android', 'sdk')
} elseif ($env:LOCALAPPDATA -and (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:LOCALAPPDATA, 'Android', 'Sdk')))) {
  $env:ANDROID_HOME = [System.IO.Path]::Combine($env:LOCALAPPDATA, 'Android', 'Sdk')
}
if (Test-Path -LiteralPath '/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home') {
  $env:JAVA_HOME = '/Library/Java/JavaVirtualMachines/zulu-17.jdk/Contents/Home'
}
if (Test-Path -LiteralPath (Join-Path $env:XDG_DATA_HOME 'pnpm')) {
  $env:PNPM_HOME = Join-Path $env:XDG_DATA_HOME 'pnpm'
}
if (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'lua', 'luarocks-5.1.lua'))) {
  $dotfilesLua = [System.IO.Path]::Combine($HOME, '.local', 'lib', 'lua')
  $env:LUAROCKS_CONFIG = [System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'lua', 'luarocks-5.1.lua')
  $env:LUA_PATH = "$($env:LUA_PATH);$dotfilesLua/share/lua/5.1/?.lua;$dotfilesLua/share/lua/5.1/?/init.lua"
  $env:LUA_CPATH = "$dotfilesLua/lib/lua/5.1/?.so"
  Remove-Variable -Name dotfilesLua
}

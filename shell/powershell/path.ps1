# shell/powershell/path.ps1: the PATH, built from what THIS machine has (shell/shared/path.sh's folders, in
# PowerShell's words), and node's default and bun's folder (shell/shared/node.sh's). For every shell.

# Add-DotfilesPath <folder>: put a folder at the front of the PATH if it exists and is not in it yet (path_add).
function global:Add-DotfilesPath([string]$Folder) {
  if (-not $Folder -or -not (Test-Path -LiteralPath $Folder -PathType Container)) { return }
  $sep = [System.IO.Path]::PathSeparator
  if (@($env:PATH -split [regex]::Escape($sep)) -notcontains $Folder) { $env:PATH = $Folder + $sep + $env:PATH }
}

# Get-DotfilesInit <name> <program> <arguments>: the start code a program prints for PowerShell, kept in the cache
# and made again when the program changes (its date and size), as path.sh's _cached_init does for the POSIX shells.
# Returns the cached file, or nothing when the program is missing or prints nothing. The caller dot-sources it.
function global:Get-DotfilesInit([string]$Name, [string]$Program, [string[]]$Arguments) {
  $cmd = Get-Command -Name $Program -CommandType Application -ErrorAction Ignore | Select-Object -First 1
  if (-not $cmd) { return }
  $item = Get-Item -LiteralPath $cmd.Source
  if ($item.LinkType -and $item.PSObject.Methods['ResolveLinkTarget']) {
    $target = $item.ResolveLinkTarget($true)
    if ($target) { $item = $target }
  }
  $dir = Join-Path $env:XDG_CACHE_HOME 'dotfiles'
  $file = Join-Path $dir ('pwsh-{0}-{1}-{2}.ps1' -f $Name, $item.LastWriteTimeUtc.Ticks, $item.Length)
  if (-not (Test-Path -LiteralPath $file)) {
    $text = & $cmd.Source @Arguments 2>$null | Out-String
    if ($LASTEXITCODE -ne 0 -or -not $text.Trim()) { return }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Get-ChildItem -LiteralPath $dir -Filter "pwsh-$Name-*.ps1" -ErrorAction Ignore | Remove-Item -Force -ErrorAction Ignore
    [System.IO.File]::WriteAllText($file, $text, [System.Text.UTF8Encoding]::new($true))   # a BOM: 5.1 reads it right
  }
  $file
}

Add-DotfilesPath ([System.IO.Path]::Combine($HOME, '.local', 'bin'))

# Homebrew, wherever this Mac has it (Apple silicon, then Intel). A machine without it skips this.
foreach ($dotfilesBrew in '/opt/homebrew/bin/brew', '/usr/local/bin/brew') {
  if (-not $DOTFILES_WINDOWS -and (Test-Path -LiteralPath $dotfilesBrew)) {
    $dotfilesInit = Get-DotfilesInit -Name 'brew' -Program $dotfilesBrew -Arguments @('shellenv', 'pwsh')
    if ($dotfilesInit) { . $dotfilesInit }
    break
  }
}
Remove-Variable -Name dotfilesBrew, dotfilesInit -ErrorAction Ignore

# Rust's tools (bat, fd, lsd and rg may live here), fzf's own folder, Docker's, pnpm's, Android's.
Add-DotfilesPath ([System.IO.Path]::Combine($HOME, '.cargo', 'bin'))
Add-DotfilesPath ([System.IO.Path]::Combine($env:XDG_DATA_HOME, 'cargo', 'bin'))   # an older Rust home
Add-DotfilesPath ([System.IO.Path]::Combine($HOME, '.fzf', 'bin'))
Add-DotfilesPath ([System.IO.Path]::Combine($HOME, '.docker', 'bin'))
if ($env:PNPM_HOME) { Add-DotfilesPath $env:PNPM_HOME }
if ($env:ANDROID_HOME) {
  Add-DotfilesPath (Join-Path $env:ANDROID_HOME 'platform-tools')
  Add-DotfilesPath (Join-Path $env:ANDROID_HOME 'emulator')
}

# node: nvm is a POSIX shell function, so PowerShell puts nvm's DEFAULT node on the PATH without it. First the folder
# the POSIX shells keep in the cache (shell/shared/node.sh); else the newest installed version that the default alias
# names (a number such as 26, or a whole version); else the newest installed one. On Windows, nvm-windows puts its own
# node on the PATH when it installs.
$dotfilesNodes = [System.IO.Path]::Combine($env:NVM_DIR, 'versions', 'node')
if (-not $DOTFILES_WINDOWS -and (Test-Path -LiteralPath $dotfilesNodes)) {
  $dotfilesBin = $null
  $dotfilesCache = [System.IO.Path]::Combine($env:XDG_CACHE_HOME, 'dotfiles', 'nvm-default-bin')
  if (Test-Path -LiteralPath $dotfilesCache) {
    $dotfilesBin = (Get-Content -LiteralPath $dotfilesCache -TotalCount 1)
    if (-not $dotfilesBin -or -not (Test-Path -LiteralPath (Join-Path $dotfilesBin 'node'))) { $dotfilesBin = $null }
  }
  if (-not $dotfilesBin) {
    $dotfilesWant = ''
    $dotfilesAlias = [System.IO.Path]::Combine($env:NVM_DIR, 'alias', 'default')
    if (Test-Path -LiteralPath $dotfilesAlias) { $dotfilesWant = ([string](Get-Content -LiteralPath $dotfilesAlias -TotalCount 1)).Trim().TrimStart('v') }
    $dotfilesVersions = @(Get-ChildItem -LiteralPath $dotfilesNodes -Directory -Filter 'v*' |
      Where-Object { $_.Name -match '^v\d+\.\d+\.\d+$' } |
      Sort-Object -Property { [version]$_.Name.TrimStart('v') } -Descending)
    $dotfilesPick = $dotfilesVersions | Where-Object { $dotfilesWant -match '^\d' -and ($_.Name.TrimStart('v') -eq $dotfilesWant -or $_.Name.TrimStart('v').StartsWith("$dotfilesWant.")) } | Select-Object -First 1
    if (-not $dotfilesPick) { $dotfilesPick = $dotfilesVersions | Select-Object -First 1 }
    if ($dotfilesPick) { $dotfilesBin = Join-Path $dotfilesPick.FullName 'bin' }
  }
  if ($dotfilesBin) {
    Add-DotfilesPath $dotfilesBin
    $env:NVM_BIN = $dotfilesBin
  }
}
Remove-Variable -Name dotfilesNodes, dotfilesBin, dotfilesCache, dotfilesWant, dotfilesAlias, dotfilesVersions, dotfilesPick -ErrorAction Ignore

# bun
if (Test-Path -LiteralPath (Join-Path $HOME '.bun')) {
  $env:BUN_INSTALL = Join-Path $HOME '.bun'
  Add-DotfilesPath (Join-Path $env:BUN_INSTALL 'bin')
}

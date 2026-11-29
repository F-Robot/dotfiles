# shell/powershell/path.ps1: the PATH, built from what THIS machine has (shell/shared/path.sh's folders, in
# PowerShell's words), and node's default and bun's folder (shell/shared/node.sh's). For every shell.

# Add-DotfilesPath <folder>: put a folder at the front of the PATH if it exists and is not in it yet (path_add).
function global:Add-DotfilesPath([string]$Folder) {
  if (-not $Folder -or -not (Test-Path -LiteralPath $Folder -PathType Container)) { return }
  $sep = [System.IO.Path]::PathSeparator
  if (@($env:PATH -split [regex]::Escape($sep)) -notcontains $Folder) { $env:PATH = $Folder + $sep + $env:PATH }
}

# Get-DotfilesInit <name> <program> <arguments>: the start code a program prints for PowerShell, kept in the cache
# (pwsh-<name>.ps1) and used only while its first line holds the program's KEY: its path with every link resolved,
# its size and its date (whole seconds since 1970, UTC). A tool moved elsewhere (mv keeps size and date), or an
# older-dated copy that takes its place, makes the start code again, so the cache never names a program that is gone.
# The same key as the POSIX shells' cache. Returns the cached file, or nothing when the program is missing or prints
# nothing. The caller dot-sources it.
function global:Get-DotfilesInit([string]$Name, [string]$Program, [string[]]$Arguments) {
  $cmd = Get-Command -Name $Program -CommandType Application -ErrorAction Ignore | Select-Object -First 1
  if (-not $cmd) { return }
  $item = Get-Item -LiteralPath $cmd.Source
  if ($item.LinkType -and $item.PSObject.Methods['ResolveLinkTarget']) {
    $target = $item.ResolveLinkTarget($true)
    if ($target) { $item = $target }
  }
  $key = '# dotfiles-cache-key: {0} {1} {2}' -f $item.FullName, $item.Length,
    [System.DateTimeOffset]::new($item.LastWriteTimeUtc).ToUnixTimeSeconds()
  $dir = Join-Path $env:XDG_CACHE_HOME 'dotfiles'
  $file = Join-Path $dir "pwsh-$Name.ps1"
  if (-not (Test-Path -LiteralPath $file) -or [string](Get-Content -LiteralPath $file -TotalCount 1) -ne $key) {
    $text = & $cmd.Source @Arguments 2>$null | Out-String
    if ($LASTEXITCODE -ne 0 -or -not $text.Trim()) { return }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Get-ChildItem -LiteralPath $dir -Filter "pwsh-$Name-*.ps1" -ErrorAction Ignore | Remove-Item -Force -ErrorAction Ignore   # the old form
    [System.IO.File]::WriteAllText($file, "$key`n$text", [System.Text.UTF8Encoding]::new($true))   # a BOM: 5.1 reads it right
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

# node: nvm is a POSIX shell function, so PowerShell chooses nvm's node WITHOUT loading nvm, from the folders installed
# under $NVM_DIR/versions/node, by nvm's own rules (the same as shell/shared/node.sh's):
#   - the folder's .nvmrc, looked for from the current folder up to the root (nvm_find_up);
#   - read as nvm_process_nvmrc reads it: comments (#) stripped, lines trimmed, empty and key=value lines skipped, and
#     the ONE bare line left is the version (none or two: the file is invalid and changes nothing);
#   - N, N.M or N.M.P (a leading v dropped): the NEWEST installed version that is it or starts with it and a dot;
#     node or stable: the newest installed; lts/*, lts/<name> or another alias: $NVM_DIR/alias/<it>, read again;
#   - with no .nvmrc, or one naming a version not installed: the DEFAULT, nvm's `default` followed through its alias
#     files to the newest installed match, kept in the cache the POSIX shells share (shell/shared/node.sh), taken
#     from it while it is newer than nvm's aliases and versions, made again otherwise; none when nvm's default is not
#     installed (never the newest instead). A person's shell says in one line, on stderr, what is missing.
# The chosen bin goes first on the PATH, NVM_BIN names it, and no other node folder of nvm's stays on the PATH but the
# default's, kept LAST when another node is chosen (a command installed with the default is still found). Every
# shell chooses at its start; a person's shell chooses again on each change of folder. On Windows, nvm-windows puts
# its own node on the PATH.
function global:Resolve-DotfilesNode([string]$Want) {   # a version or an alias: the installed bin folder, or nothing
  $nodes = [System.IO.Path]::Combine($env:NVM_DIR, 'versions', 'node')
  for ($step = 0; $step -lt 4 -and $Want; $step++) {
    $Want = $Want.Trim()
    $installed = @(Get-ChildItem -LiteralPath $nodes -Directory -ErrorAction Ignore |
      Where-Object { $_.Name -match '^v\d+\.\d+\.\d+$' -and (Test-Path -LiteralPath ([System.IO.Path]::Combine($_.FullName, 'bin', 'node'))) } |
      Sort-Object -Property { [version]$_.Name.Substring(1) } -Descending)
    $bare = $Want -replace '^v', ''
    if ($bare -match '^\d+(\.\d+){0,2}$') {
      $pick = $installed | Where-Object { $_.Name.Substring(1) -eq $bare -or $_.Name.Substring(1).StartsWith("$bare.") } | Select-Object -First 1
      if ($pick) { return (Join-Path $pick.FullName 'bin') }
      return
    }
    if ($Want -eq 'node' -or $Want -eq 'stable') {
      if ($installed) { return (Join-Path $installed[0].FullName 'bin') }
      return
    }
    $alias = [System.IO.Path]::Combine([string[]](@($env:NVM_DIR, 'alias') + $Want.Split('/')))
    if (-not (Test-Path -LiteralPath $alias -PathType Leaf)) { return }
    $Want = [string](Get-Content -LiteralPath $alias -TotalCount 1)
  }
}
function global:Find-DotfilesNvmrc([string]$Folder) {   # the first .nvmrc from this folder up to the root
  while ($Folder) {
    $file = Join-Path $Folder '.nvmrc'
    if (Test-Path -LiteralPath $file -PathType Leaf) { return $file }
    $parent = Split-Path -Parent $Folder
    if (-not $parent -or $parent -eq $Folder) { return }
    $Folder = $parent
  }
}
function global:Read-DotfilesNvmrc([string]$File) {     # the one bare version line, or nothing (an invalid file)
  $bare = @(Get-Content -LiteralPath $File | ForEach-Object { ($_ -replace '#.*$', '').Trim() } |
    Where-Object { $_ -and $_ -notmatch '=' })
  if ($bare.Count -eq 1) { return $bare[0] }
}
function global:Update-DotfilesNode {
  $nodes = [System.IO.Path]::Combine($env:NVM_DIR, 'versions', 'node')
  $bin = $global:DotfilesNodeDefault
  $here = (Get-Location -PSProvider FileSystem).ProviderPath
  $rc = Find-DotfilesNvmrc $here
  if ($rc) {
    $want = Read-DotfilesNvmrc $rc
    if ($want) {
      $found = Resolve-DotfilesNode $want
      if ($found) { $bin = $found }
      elseif ($DOTFILES_IS_PERSON) { [Console]::Error.WriteLine("dotfiles: node $want ($rc) is not installed: nvm install $want") }
    }
  }
  if (-not $bin -or $bin -eq $global:DotfilesNodeBin) { return }
  $sep = [System.IO.Path]::PathSeparator
  $rest = @($env:PATH -split [regex]::Escape($sep) | Where-Object { $_ -and -not $_.StartsWith($nodes + [System.IO.Path]::DirectorySeparatorChar) })
  $parts = @($bin) + $rest
  # the default's folder LAST when another node is chosen: a command installed with the default is still found
  if ($global:DotfilesNodeDefault -and $global:DotfilesNodeDefault -ne $bin) { $parts += $global:DotfilesNodeDefault }
  $env:PATH = $parts -join $sep
  $env:NVM_BIN = $bin
  $global:DotfilesNodeBin = $bin
}

if (-not $DOTFILES_WINDOWS -and (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:NVM_DIR, 'versions', 'node')))) {
  $global:DotfilesNodeDefault = $null
  $global:DotfilesNodeBin = $null
  $dotfilesCache = [System.IO.Path]::Combine($env:XDG_CACHE_HOME, 'dotfiles', 'nvm-default-bin')
  if (Test-Path -LiteralPath $dotfilesCache -PathType Leaf) {
    # taken while no alias or version of nvm's is newer than it (the same second counts as before, as node.sh has it)
    $dotfilesWhen = (Get-Item -LiteralPath $dotfilesCache).LastWriteTimeUtc
    $dotfilesNewer = @('alias', 'alias/default', 'versions/node') |
      ForEach-Object { Get-Item -LiteralPath ([System.IO.Path]::Combine([string[]](@($env:NVM_DIR) + $_.Split('/')))) -ErrorAction Ignore } |
      Where-Object { $_.LastWriteTimeUtc -gt $dotfilesWhen }
    $dotfilesBin = [string](Get-Content -LiteralPath $dotfilesCache -TotalCount 1)
    if (-not $dotfilesNewer -and $dotfilesBin -and (Test-Path -LiteralPath (Join-Path $dotfilesBin 'node'))) { $global:DotfilesNodeDefault = $dotfilesBin }
  }
  if (-not $global:DotfilesNodeDefault) {
    $global:DotfilesNodeDefault = Resolve-DotfilesNode 'default'
    if ($global:DotfilesNodeDefault) {
      New-Item -ItemType Directory -Path (Split-Path -Parent $dotfilesCache) -Force | Out-Null
      [System.IO.File]::WriteAllText($dotfilesCache, $global:DotfilesNodeDefault + "`n")
    }
  }
  Update-DotfilesNode

  # A person's shell chooses again on each change of folder (PowerShell's own event for it; zoxide adds its handler
  # to the same event, so both are kept). Once per shell, so reload adds no second one.
  if ($DOTFILES_IS_PERSON) {
    if (-not $global:DotfilesNodeHooked -and $ExecutionContext.InvokeCommand.PSObject.Properties['LocationChangedAction']) {
      $ExecutionContext.InvokeCommand.LocationChangedAction = [System.Delegate]::Combine(
        $ExecutionContext.InvokeCommand.LocationChangedAction,
        [System.EventHandler[System.Management.Automation.LocationChangedEventArgs]] { Update-DotfilesNode })
      $global:DotfilesNodeHooked = $true
    }
  }
}
Remove-Variable -Name dotfilesCache, dotfilesBin, dotfilesWhen, dotfilesNewer -ErrorAction Ignore

# bun
if (Test-Path -LiteralPath (Join-Path $HOME '.bun')) {
  $env:BUN_INSTALL = Join-Path $HOME '.bun'
  Add-DotfilesPath (Join-Path $env:BUN_INSTALL 'bin')
}

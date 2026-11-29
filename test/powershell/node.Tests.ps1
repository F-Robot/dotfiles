# test/powershell/node.Tests.ps1: a .nvmrc chooses the node, as nvm reads it, with nvm never loaded. A made-up NVM_DIR
# (v24.1.0, v24.11.1, v26.0.0; the default 26) and made-up project folders; a NEW pwsh reads the profile in each.
# nvm's layout is the POSIX one, so these run on macOS and Linux.

BeforeAll {
  $Repo = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..'))
  $ProfileFile = [System.IO.Path]::Combine($Repo, 'shell', 'powershell', 'profile.ps1')
  $Pwsh = (Get-Process -Id $PID).Path
  $Sep = [System.IO.Path]::PathSeparator

  $T = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-pester-node-' + [guid]::NewGuid().ToString('N'))
  $H = Join-Path $T 'home'
  $Nvm = Join-Path $H '.nvm'
  foreach ($v in 'v24.1.0', 'v24.11.1', 'v26.0.0') {
    $bin = [System.IO.Path]::Combine($Nvm, 'versions', 'node', $v, 'bin')
    New-Item -ItemType Directory -Path $bin -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $bin 'node') -Value '#!/bin/sh'
  }
  New-Item -ItemType Directory -Path ([System.IO.Path]::Combine($Nvm, 'alias', 'lts')) -Force | Out-Null
  Set-Content -LiteralPath ([System.IO.Path]::Combine($Nvm, 'alias', 'default')) -Value '26'
  Set-Content -LiteralPath ([System.IO.Path]::Combine($Nvm, 'alias', 'lts', '*')) -Value 'lts/x'
  Set-Content -LiteralPath ([System.IO.Path]::Combine($Nvm, 'alias', 'lts', 'x')) -Value 'v24.1'
  function Bin([string]$Version) { [System.IO.Path]::Combine($Nvm, 'versions', 'node', $Version, 'bin') }

  # The projects: app (24, with a comment), app/src (below it), other (none), lts (lts/*), old (22: not installed),
  # bad (two bare lines: invalid), keyed (a key=value line beside the version).
  $P = Join-Path $T 'projects'
  foreach ($d in 'app/src', 'other', 'lts', 'old', 'bad', 'keyed') { New-Item -ItemType Directory -Path (Join-Path $P $d) -Force | Out-Null }
  Set-Content -LiteralPath (Join-Path $P 'app/.nvmrc') -Value "  24  # the app's own`n"
  Set-Content -LiteralPath (Join-Path $P 'lts/.nvmrc') -Value 'lts/*'
  Set-Content -LiteralPath (Join-Path $P 'old/.nvmrc') -Value 'v22'
  Set-Content -LiteralPath (Join-Path $P 'bad/.nvmrc') -Value "24`n26"
  Set-Content -LiteralPath (Join-Path $P 'keyed/.nvmrc') -Value "# pinned`nlts=false`nv24.1.0"

  # Invoke-Node: a new pwsh starts in $Folder, reads the profile, runs $Then, and prints the PATH's node folders
  # (in order) and NVM_BIN as JSON. Its other output is returned too.
  function Invoke-Node {
    param([string]$Folder, [switch]$Person, [string]$Then = '', [string]$HomeDir = $H, [string]$Cache = (Join-Path $H 'cache'))
    # NVM_DIR is the home's .nvm, as env.ps1 (like env.sh) sets it: another nvm is another home
    $set = @{ HOME = $HomeDir; USERPROFILE = $HomeDir; NVM_DIR = (Join-Path $HomeDir '.nvm'); XDG_CONFIG_HOME = (Join-Path $HomeDir '.config')
      XDG_DATA_HOME = (Join-Path $HomeDir 'data'); XDG_CACHE_HOME = $Cache; XDG_STATE_HOME = (Join-Path $HomeDir 'state')
      DOTFILES_PERSON = $(if ($Person) { '1' } else { $null }); CLAUDECODE = $(if ($Person) { $null } else { '1' })
      PATH = '/usr/bin:/bin:/usr/sbin:/sbin' }
    $saved = @{}
    foreach ($k in $set.Keys) { $saved[$k] = [System.Environment]::GetEnvironmentVariable($k); [System.Environment]::SetEnvironmentVariable($k, $set[$k]) }
    try {
      $probe = '[pscustomobject]@{ Nodes = @($env:PATH -split [regex]::Escape([string][System.IO.Path]::PathSeparator) | Where-Object { $_ -like "*versions*node*" }); NvmBin = $env:NVM_BIN } | ConvertTo-Json -Compress'
      $command = ". '" + $ProfileFile.Replace("'", "''") + "'`n" + $Then + "`n" + $probe
      $out = @(& $Pwsh -NoProfile -NonInteractive -WorkingDirectory $Folder -Command $command 2>&1)
    } finally {
      foreach ($k in $saved.Keys) { [System.Environment]::SetEnvironmentVariable($k, $saved[$k]) }
    }
    [pscustomobject]@{ Result = ($out | Select-Object -Last 1 | ConvertFrom-Json); Other = (($out | Select-Object -SkipLast 1) -join "`n") }
  }
}

AfterAll { Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction Ignore }

Describe 'a .nvmrc chooses the node (macOS and Linux)' -Skip:($IsWindows) {
  It 'with no .nvmrc above the folder: the default (alias/default 26), once on the PATH, and kept in the cache' {
    $cache = Join-Path $T 'cache-a'
    $r = Invoke-Node (Join-Path $P 'other') -Cache $cache
    Get-Content -LiteralPath ([System.IO.Path]::Combine($cache, 'dotfiles', 'nvm-default-bin')) | Should -Be (Bin 'v26.0.0')
    $r.Result.Nodes | Should -Be @(Bin 'v26.0.0')
    $r.Result.NvmBin | Should -Be (Bin 'v26.0.0')
  }

  It "a .nvmrc of 24 (with a comment): the NEWEST installed 24 first on the PATH, and the default's folder last" {
    $r = Invoke-Node (Join-Path $P 'app')
    $r.Result.Nodes | Should -Be @((Bin 'v24.11.1'), (Bin 'v26.0.0'))
    $r.Result.NvmBin | Should -Be (Bin 'v24.11.1')
  }

  It "there the default's folder is the PATH's LAST, so a command installed with the default is found and shadows no other" {
    $then = 'Write-Output ("last " + @($env:PATH -split [regex]::Escape([string][System.IO.Path]::PathSeparator))[-1])'
    $r = Invoke-Node (Join-Path $P 'app') -Then $then
    $r.Other | Should -Be ('last ' + (Bin 'v26.0.0'))
  }

  It 'a folder below it is ruled by the same .nvmrc' {
    (Invoke-Node ([System.IO.Path]::Combine($P, 'app', 'src'))).Result.Nodes | Should -Be @((Bin 'v24.11.1'), (Bin 'v26.0.0'))
  }

  It 'lts/* goes through the aliases nvm keeps (alias/lts/* is lts/x, alias/lts/x is v24.1)' {
    (Invoke-Node (Join-Path $P 'lts')).Result.Nodes | Should -Be @((Bin 'v24.1.0'), (Bin 'v26.0.0'))
  }

  It 'a key=value line and comments beside the version are skipped, as nvm skips them' {
    (Invoke-Node (Join-Path $P 'keyed')).Result.Nodes | Should -Be @((Bin 'v24.1.0'), (Bin 'v26.0.0'))
  }

  It 'an invalid .nvmrc (two versions) changes nothing: the default' {
    (Invoke-Node (Join-Path $P 'bad')).Result.Nodes | Should -Be @(Bin 'v26.0.0')
  }

  It "a version that is not installed: the default stays, and an agent's shell says nothing" {
    $r = Invoke-Node (Join-Path $P 'old')
    $r.Result.Nodes | Should -Be @(Bin 'v26.0.0')
    $r.Other | Should -BeNullOrEmpty
  }

  It "a version that is not installed: a person's shell says so in one line" {
    $r = Invoke-Node (Join-Path $P 'old') -Person
    $r.Result.Nodes | Should -Be @(Bin 'v26.0.0')
    $r.Other | Should -Match ('dotfiles: node v22 \(' + [regex]::Escape((Join-Path $P 'old/.nvmrc')) + '\) is not installed: nvm install v22')
  }

  It 'a cache newer than nvm''s aliases and versions is taken as it is; an older one is made again' {
    $cache = Join-Path $T 'cache-b'
    $file = [System.IO.Path]::Combine($cache, 'dotfiles', 'nvm-default-bin')
    New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force | Out-Null
    Set-Content -LiteralPath $file -Value (Bin 'v24.1.0')
    (Get-Item -LiteralPath $file).LastWriteTime = (Get-Date).AddHours(1)
    (Invoke-Node (Join-Path $P 'other') -Cache $cache).Result.Nodes | Should -Be @(Bin 'v24.1.0')
    (Get-Item -LiteralPath $file).LastWriteTime = (Get-Date).AddYears(-1)
    (Invoke-Node (Join-Path $P 'other') -Cache $cache).Result.Nodes | Should -Be @(Bin 'v26.0.0')
    Get-Content -LiteralPath $file | Should -Be (Bin 'v26.0.0')
  }

  It 'a default naming a version that is not installed puts NO node on the PATH (never the newest instead)' {
    $otherHome = Join-Path $T 'home-other'
    $other = Join-Path $otherHome '.nvm'
    New-Item -ItemType Directory -Path ([System.IO.Path]::Combine($other, 'versions', 'node', 'v20.0.0', 'bin')), ([System.IO.Path]::Combine($other, 'alias')) -Force | Out-Null
    Set-Content -LiteralPath ([System.IO.Path]::Combine($other, 'versions', 'node', 'v20.0.0', 'bin', 'node')) -Value '#!/bin/sh'
    Set-Content -LiteralPath ([System.IO.Path]::Combine($other, 'alias', 'default')) -Value '18'
    $r = Invoke-Node (Join-Path $P 'other') -HomeDir $otherHome -Cache (Join-Path $T 'cache-c')
    $r.Result.Nodes | Should -BeNullOrEmpty
  }

  It "in a person's shell, each change of folder chooses again, and no stale node folder stays on the PATH" {
    $then = 'Set-Location -LiteralPath ''' + (Join-Path $P 'app') + '''; $global:a = $env:NVM_BIN; Set-Location -LiteralPath ''' + (Join-Path $P 'other') + ''''
    $r = Invoke-Node (Join-Path $P 'lts') -Person -Then ($then + '; Write-Output "was $global:a"')
    $r.Other | Should -Match ([regex]::Escape('was ' + (Bin 'v24.11.1')))
    $r.Result.Nodes | Should -Be @(Bin 'v26.0.0')
  }
}

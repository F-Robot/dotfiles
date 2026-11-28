# deps/dependencies-windows.ps1: installs what deps/list.tsv names, on Windows: winget first, scoop where winget
# lacks a tool. Its twins are dependencies-macos.zsh and dependencies-debian.bash: the same list, the same flags.
#
#   dependencies-windows.ps1 -Check                reports what is there and what is missing; installs nothing
#   dependencies-windows.ps1                       installs every REQUIRED row that is missing
#   dependencies-windows.ps1 -WithOptional         the optional rows too
#   dependencies-windows.ps1 -Only shell,editor    only those groups (core, shell, editor, apps, desktop, work);
#                                                  -Only desktop installs the work's apps, all optional rows
#
# It runs in Windows PowerShell 5.1, which comes with Windows (so it can install pwsh itself), and in pwsh 7. Safe
# to run twice: a row that is already there is skipped. It never removes or upgrades anything. winget and scoop put
# every agreement and licence to the person (the SQL Server driver's among them): this script accepts none of them.
# scoop is not installed by this script: a row that needs it says where its own installer is.
[CmdletBinding()]
param([switch]$Check, [switch]$WithOptional, [string]$Only = '', [switch]$Help)
Set-StrictMode -Version 2.0

if ($Help) { Get-Content -LiteralPath $PSCommandPath | Select-Object -Skip 1 -First 11 | ForEach-Object { $_ -replace '^# ?', '' }; exit 0 }
$onWindows = ($env:OS -eq 'Windows_NT')
if (-not $onWindows -and -not $env:DEPS_TEST) {
  Write-Host 'this script is for Windows; on macOS run dependencies-macos.zsh, on Debian or Ubuntu dependencies-debian.bash'
  exit 2
}
$List = if ($env:DEPS_LIST) { $env:DEPS_LIST } else { Join-Path $PSScriptRoot 'list.tsv' }
if (-not (Test-Path -LiteralPath $List)) { Write-Host "no list at $List"; exit 2 }

function Say([string]$text) { Write-Host $text }
function Have([string]$name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

# AtLeast <have> <want>: true if version <have> is <want> or newer.
function AtLeast([string]$have, [string]$want) {
  try { return ([version]$have -ge [version]$want) } catch { return $false }
}
# VersionOf <command>: the first x.y or x.y.z its --version prints.
function VersionOf([string]$name) {
  $out = (& $name --version 2>$null | Out-String)
  if ($out -match '(\d+\.\d+(\.\d+)?)') { return $Matches[1] }
  return ''
}

# Present <the check field>: true if any one of its parts is there. A part <command>>=<version> is there only at
# that version or later. It leaves Found (the command found), Ver (its version, for a part with a floor) and Old
# (what an older copy has, when that is all there is).
$script:Found = ''; $script:Ver = ''; $script:Old = ''
function Present([string]$field) {
  $script:Found = ''; $script:Ver = ''; $script:Old = ''
  foreach ($c in $field.Split('|')) {
    if ($c -like 'path:*') {
      $p = $c.Substring(5)
      if (-not [System.IO.Path]::IsPathRooted($p)) { $p = Join-Path $HOME $p }
      if (Test-Path -LiteralPath $p) { return $true }
      continue
    }
    if ($c -like 'font:*') {
      $n = $c.Substring(5)
      foreach ($d in @((Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'), (Join-Path $env:WINDIR 'Fonts'))) {
        if ((Test-Path -LiteralPath $d) -and (Get-ChildItem -LiteralPath $d -Filter "*$n*" -ErrorAction SilentlyContinue)) { return $true }
      }
      continue
    }
    if ($c -like 'odbc:*') {
      $n = $c.Substring(5)
      if ((Have 'Get-OdbcDriver') -and (Get-OdbcDriver -Name "*$n*" -ErrorAction SilentlyContinue)) { return $true }
      continue
    }
    if ($c -like 'py:*') {
      $m = $c.Substring(3)
      foreach ($py in @('python', 'py')) {
        if (Have $py) { & $py -c "import $m" 2>$null | Out-Null; if ($LASTEXITCODE -eq 0) { return $true } }
      }
      continue
    }
    if ($c -like 'winget:*') {
      # An app: installed when winget lists its id as installed.
      $id = $c.Substring(7)
      if (Have 'winget') { & winget list --exact --id $id --source winget 2>$null | Out-Null; if ($LASTEXITCODE -eq 0) { return $true } }
      continue
    }
    if ($c -like 'psmodule:*') {
      $spec = $c.Substring(9); $name = $spec; $min = '0.0'
      if ($spec -like '*@*') { $name, $min = $spec -split '@', 2 }
      if (Get-Module -ListAvailable -Name $name | Where-Object { $_.Version -ge [version]$min }) { return $true }
      continue
    }
    if ($c -like '*>=*') {
      $cmd, $want = $c -split '>=', 2
      if (Have $cmd) {
        $got = VersionOf $cmd
        if ($got -and (AtLeast $got $want)) { $script:Found = $cmd; $script:Ver = $got; return $true }
        if ($got) { $script:Old = "$got, $want or later wanted" } else { $script:Old = "an unknown version, $want or later wanted" }
      }
      continue
    }
    if (Have $c) { $script:Found = $c; return $true }
  }
  return $false
}

# SourceOf <command>: who put the file it runs there.
function SourceOf([string]$name) {
  $cmd = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $cmd -or -not $cmd.Source) { return 'by-hand' }
  $p = $cmd.Source
  if ($p -like (Join-Path $env:USERPROFILE 'scoop\*')) { return 'scoop' }
  if ($p -like (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\*')) { return 'winget' }
  if ($p -like (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\*')) { return 'an app alias' }
  if ($p -like (Join-Path $env:APPDATA 'npm\*')) { return 'npm' }
  if ($p -like (Join-Path $env:USERPROFILE '.local\bin\*')) { return 'its own installer' }
  if ($p -like (Join-Path $env:WINDIR '*')) { return 'windows' }
  if ($p -like "$env:ProgramFiles*") { return 'an installer' }
  return 'by-hand'
}
# FoundLine <the windows field>: what follows the name on an ok line: the version, where it comes from, and a word
# when the list's way would not update that copy (a scoop: row found anywhere but scoop's folder).
$script:Elsewhere = 0
function FoundLine([string]$how) {
  $line = ''
  if ($script:Ver) { $line = "  $($script:Ver)" }
  if (-not $script:Found) { return $line }
  $src = SourceOf $script:Found
  if ($how -like 'scoop:*' -and $src -ne 'scoop') {
    $script:Elsewhere++
    return "$line  ($src`: not $how, so scoop will not update it)"
  }
  return "$line  ($src)"
}

# The PATH again from the registry, so a program just installed is found in this same run.
function Update-PathFromRegistry {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
  return $true
}

# ---- the specials: one function for each special:<name> the list gives to Windows ----
function special_uv_tool ([string]$tool) {
  # A Python tool in its own environment, its command in uv's tool folder, where it stays (a tool run through uvx,
  # a commit hook's pre-commit for one, breaks when uv's cache is cleaned).
  if (-not (Have 'uv')) { Say '    uv is not there yet: its row must succeed first'; return $false }
  & uv tool install $tool | Out-Host
  return ($LASTEXITCODE -eq 0)
}
function special_claude {
  # The assistant's own installer for Windows, at the row's pin (it checks its own download, then updates itself).
  if (-not $Pin) { Say '    the row names no pin'; return $false }
  & ([scriptblock]::Create((Invoke-RestMethod -Uri 'https://claude.ai/install.ps1'))) $Pin | Out-Host
  return $?
}

# InstallPsModule <module>[@<minimum version>]: a PowerShell module for this user, from the PowerShell Gallery.
# pwsh 7.4 and later: PSResourceGet, trusting the Gallery for this one install. Windows PowerShell 5.1:
# PowerShellGet's Install-Module, which asks the person whether to trust the Gallery.
function InstallPsModule([string]$spec) {
  $name = $spec; $min = ''
  if ($spec -like '*@*') { $name, $min = $spec -split '@', 2 }
  if (Have 'Install-PSResource') {
    # -Repository PSGallery: a fresh pwsh asks Microsoft's artifact registry first, which answers a range with Not Found.
    if ($min) { Install-PSResource -Name $name -Version "[$min,)" -Repository PSGallery -Scope CurrentUser -TrustRepository } else { Install-PSResource -Name $name -Repository PSGallery -Scope CurrentUser -TrustRepository }
  } elseif ($name -eq 'Pester') {
    # Windows ships an old Pester signed by another publisher: Pester's own page says to skip that check.
    Install-Module -Name $name -MinimumVersion $min -Scope CurrentUser -SkipPublisherCheck
  } elseif ($min) {
    Install-Module -Name $name -MinimumVersion $min -Scope CurrentUser
  } else {
    Install-Module -Name $name -Scope CurrentUser
  }
  return $?
}

function InstallRow([string]$how) {
  $kind, $arg = $how -split ':', 2
  switch ($kind) {
    'winget' {
      if (-not (Have 'winget')) { Say '    winget is not here: it comes with Windows (App Installer, from the Microsoft Store)'; return $false }
      & winget install --id $arg --exact --source winget | Out-Host
      return ($LASTEXITCODE -eq 0)
    }
    'scoop' {
      if (-not (Have 'scoop')) { Say '    scoop is not here: install it as https://scoop.sh says (no administrator), then run this script again'; return $false }
      if ($arg -like '*/*') {
        $bucket = $arg.Split('/')[0]
        $known = @(& scoop bucket list | ForEach-Object { if ($_.PSObject.Properties['Name']) { $_.Name } else { "$_" } })
        if ($known -notcontains $bucket) { & scoop bucket add $bucket | Out-Host }
      }
      & scoop install $arg | Out-Host
      return ($LASTEXITCODE -eq 0)
    }
    'npm' {
      if (-not (Have 'npm')) { Say "    npm is not there yet: node's row must succeed first"; return $false }
      & npm install -g $arg | Out-Host
      return ($LASTEXITCODE -eq 0)
    }
    'psmodule' { return (InstallPsModule $arg) }
    'special' {
      $name, $a = $arg -split ':', 2
      $fn = "special_$name"
      if (-not (Get-Command $fn -CommandType Function -ErrorAction SilentlyContinue)) { Say "    no function $fn in this script"; return $false }
      if ($a) { return (& $fn $a) } else { return (& $fn) }
    }
    'system' { Say '    it comes with Windows; if it is missing, update Windows'; return $false }
    default { Say "    unknown way: $how"; return $false }
  }
}

$Pin = ''
$missing = 0; $installed = 0; $failed = 0; $there = 0; $skipped = 0
$onlySet = ''
if ($Only) { $onlySet = ",$Only," }
$rows = @(Get-Content -LiteralPath $List -Encoding UTF8 | Where-Object { $_ -and $_ -notmatch '^\s*#' })
foreach ($row in $rows) {
  $f = $row.Split("`t")
  if ($f.Count -ne 9) { Say "BAD ROW ($($f.Count) fields, 9 wanted): $($f[0])"; $failed++; continue }
  $r = @{ name = $f[0]; group = $f[1]; check = $f[2]; windows = $f[5]; pin = $f[6]; need = $f[7] }
  if ($onlySet -and $onlySet -notlike "*,$($r.group),*") { continue }
  if ($r.windows -eq '-') { continue }                      # not for Windows
  $Pin = ''
  if ($r.pin -ne '-') { $Pin = $r.pin }
  if (Present $r.check) {
    $there++
    if ($Check) { Say ('ok        ' + $r.name + (FoundLine $r.windows)) }
    continue
  }
  if ($r.need -eq 'optional' -and -not $WithOptional -and -not ($r.group -eq 'desktop' -and $onlySet -like '*,desktop,*')) {
    $skipped++
    if ($Check) {
      if ($script:Old) { Say "optional  $($r.name)  (old: $($script:Old); -WithOptional installs it: $($r.windows))" }
      else { Say "optional  $($r.name)  (missing; -WithOptional installs it: $($r.windows))" }
    }
    continue
  }
  if ($Check) {
    $missing++
    if ($script:Old) { Say "OLD       $($r.name)  $($script:Old)  ($($r.windows))" } else { Say "MISSING   $($r.name)  ($($r.windows))" }
    continue
  }
  Say "== $($r.name) ($($r.windows))"
  if ((InstallRow $r.windows) -and (Update-PathFromRegistry) -and (Present $r.check)) { $installed++; Say "   installed: $($r.name)" }
  else { $failed++; Say "   NOT installed: $($r.name)" }
}

if ($Check) {
  Say "SUMMARY (check): $there there ($($script:Elsewhere) from elsewhere), $missing missing, $skipped optional and missing. Nothing was installed."
  if ($missing -eq 0) { exit 0 } else { exit 1 }
}
Say "SUMMARY: $there were there, $installed installed, $failed not installed, $skipped optional left out."
if ($failed -eq 0) { exit 0 } else { exit 1 }

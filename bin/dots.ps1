# bin/dots.ps1: this machine and its dotfiles, in one command, on Windows (Windows PowerShell 5.1 and pwsh 7).
# The twin of bin/dots on macOS and Linux.
#
#   dots.ps1 update [-DryRun] [-Plugins]
#                               updates what each manager here keeps, for the list's own rows only: winget's
#                               packages one by one by their ids (never all of winget), scoop's, uv's tools and
#                               Pythons, npm's global packages, the PowerShell modules, the editor's plugins. It removes
#                               nothing and accepts no agreement or licence for you. -DryRun says each command.
#   dots.ps1 doctor [-Full]     one report, nothing changed: the dependency check, install/link.ps1 -Check where it is,
#                               the editor's health summary; -Full adds the PowerShell tests (Pester, test/powershell).
#   dots.ps1 edit               the repository in the editor.
#   dots.ps1 reload             what to type to read the profile again.
#
# Each step is one line. A step that fails says FAILED and the next ones still run; it ends with the number of steps
# that failed (0: all went well).
[CmdletBinding()]
param([Parameter(Position = 0)][string]$Command = '', [switch]$DryRun, [switch]$Full, [switch]$Plugins)
Set-StrictMode -Version 2.0
$Repo = Split-Path -Parent $PSScriptRoot
$List = Join-Path $Repo 'deps\list.tsv'
$script:failed = 0; $script:steps = 0

function Say([string]$text) { Write-Host $text }
function Have([string]$name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }
# Step <what, in words> <a script block>: one step, said in one line; a failure is counted, never the end.
function Step([string]$what, [scriptblock]$run) {
  $script:steps++
  if ($DryRun) { Say "WOULD  ${what}: $($run.ToString().Trim())"; return }
  Say "==     ${what}"
  $global:LASTEXITCODE = 0
  try { & $run | Out-Host; $ok = $? -and ($LASTEXITCODE -eq 0) } catch { $ok = $false }
  if ($ok) { Say "done   $what" } else { Say "FAILED $what"; $script:failed++ }
}
# The list's rows: name, check, windows way.
function Rows {
  Get-Content -LiteralPath $List -Encoding UTF8 | Where-Object { $_ -and $_ -notmatch '^\s*#' } | ForEach-Object {
    $f = $_.Split("`t")
    if ($f.Count -eq 9) { [pscustomobject]@{ Name = $f[0]; Check = $f[2]; Windows = $f[5] } }
  }
}

function Update {
  $rows = @(Rows)
  # winget: each of the list's packages by its id, never `winget upgrade` of everything; agreements stay with you.
  if (Have 'winget') {
    foreach ($r in $rows | Where-Object { $_.Windows -like 'winget:*' }) {
      $id = $r.Windows.Substring(7)
      Step "winget's $id" ([scriptblock]::Create("winget upgrade --id $id --exact --source winget"))
    }
  }
  # scoop: its own list, then each of the list's scoop rows.
  if (Have 'scoop') {
    Step "scoop's list" { scoop update }
    foreach ($r in $rows | Where-Object { $_.Windows -like 'scoop:*' }) {
      $n = ($r.Windows.Substring(6) -split '/')[-1]
      Step "scoop's $n" ([scriptblock]::Create("scoop update $n"))
    }
  }
  # uv: its tools and its Pythons (uv itself is winget's, above).
  if (Have 'uv') {
    Step "uv's tools" { uv tool upgrade --all }
    Step "uv's Pythons" { uv python upgrade }
  }
  if (Have 'npm') { Step "npm's global packages" { npm update -g } }
  # The list's PowerShell modules.
  foreach ($r in $rows | Where-Object { $_.Windows -like 'psmodule:*' }) {
    $m = ($r.Windows.Substring(9) -split '@')[0]
    if (Get-Module -ListAvailable -Name $m) {
      if (Have 'Update-PSResource') { Step "the module $m" ([scriptblock]::Create("Update-PSResource -Name $m -Repository PSGallery -Scope CurrentUser")) }
      else { Step "the module $m" ([scriptblock]::Create("Update-Module -Name $m")) }
    }
  }
  # The editor's plugins; the lock file in the repository changes with them.
  if (Have 'nvim') {
    if ($Plugins) {
      Step "the editor's plugins, moved" { nvim --headless '+Lazy! sync' +qa }
      if (-not $DryRun) { Say 'NOTE   config/nvim/lazy-lock.json changed: look at its diff, then commit it (the plugins'' pins move only by a commit)' }
    } else {
      # Each plugin at the commit the repository's lock names; the lock is never rewritten here.
      Step "the editor's plugins, at the lock's commits" { nvim --headless '+Lazy! restore' +qa }
      if (-not $DryRun) { Say "NOTE   to move the editor's plugins: dots.ps1 update -Plugins, then commit the lock" }
    }
  }
  Finish
}

function Doctor {
  $hostExe = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName   # this same PowerShell, 5.1 or 7
  Step 'the dependency check' ([scriptblock]::Create("& '$hostExe' -NoProfile -ExecutionPolicy Bypass -File '$(Join-Path $Repo 'deps\dependencies-windows.ps1')' -Check"))
  $link = Join-Path $Repo 'install\link.ps1'
  if (Test-Path -LiteralPath $link) { Step 'the links (install/link.ps1 -Check)' ([scriptblock]::Create("& '$link' -Check")) }
  if ((Have 'nvim') -and -not $DryRun) {
    $f = Join-Path $env:TEMP "dots-health.$PID.txt"
    & nvim --headless '+checkhealth' "+w! $f" +qa 2>$null | Out-Null
    if (Test-Path -LiteralPath $f) {
      $w = @(Select-String -LiteralPath $f -Pattern 'WARNING').Count; $e = @(Select-String -LiteralPath $f -Pattern 'ERROR').Count
      Say "health  the editor: $w warning(s), $e error(s); the whole report: $f"
    }
  }
  if ($Full) { Step "the repository's PowerShell tests" ([scriptblock]::Create("Invoke-Pester -Path '$(Join-Path $Repo 'test\powershell')'")) }
  Finish
}

function Finish {
  if ($DryRun) { Say "SUMMARY: $($script:steps) step(s) would run. Nothing was changed."; exit 0 }
  if ($script:failed -eq 0) { Say "SUMMARY: $($script:steps) step(s), all done." } else { Say "SUMMARY: $($script:failed) step(s) failed of $($script:steps): see FAILED above." }
  exit $script:failed
}

switch ($Command) {
  'update' { Update }
  'doctor' { Doctor }
  'edit'   { Set-Location -LiteralPath $Repo; $ed = if ($env:EDITOR) { $env:EDITOR } else { 'nvim' }; & $ed . }
  'reload' { Say 'To read the profile again in this window, type: . $PROFILE   (a new window reads it too)' }
  ''       { Say 'usage: dots.ps1 (update|doctor|edit|reload) [-DryRun|-Full]' }
  default  { Say "unknown command: $Command"; Say 'usage: dots.ps1 (update|doctor|edit|reload) [-DryRun|-Full]'; exit 2 }
}

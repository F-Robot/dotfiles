# shell/powershell/profile.ps1: THE ROOT FILE FOR POWERSHELL (pwsh 7.4 and later; Windows PowerShell 5.1 reads it
# too, where that costs nothing). PowerShell's own profile is a two-line stub that dot-sources this file: install/link
# writes it on macOS and Linux, install/link.ps1 on Windows. First the environment and the PATH, for every shell;
# then, for a person at a terminal only, a person's exports, the aliases, the functions, the keys and the tools (a
# program's session loses those exports instead); last this machine's untracked local.ps1. The repository finds its
# own place: no path of any machine is written here.
# Every file here is plain ASCII: Windows PowerShell 5.1 reads a file without a byte order mark as ANSI.

$env:DOTFILES = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..'))
$DOTFILES_SHELL = 'pwsh'
# Windows? ($IsWindows is pwsh's own; Windows PowerShell 5.1 has no such variable and runs on Windows only.)
$DOTFILES_WINDOWS = if ($PSVersionTable.PSVersion.Major -lt 6) { $true } else { [bool]$IsWindows }

# A PERSON, or a program (an AI agent, an editor's task runner) that runs commands through this shell? The same rule
# as shell/shared/person.sh: DOTFILES_PERSON=1 or 0 decides it, and is then removed so no shell started from this
# one inherits it; otherwise a person when stdin and stdout are both a terminal and no agent's documented mark is
# set. Everything that changes what a command does (aliases, functions, keys, the prompt) is read for a person only.
$DOTFILES_IS_PERSON = $false
switch ($env:DOTFILES_PERSON) {
  '1' { $DOTFILES_IS_PERSON = $true }
  '0' { }
  default {
    $dotfilesAgentMarks = @('CLAUDECODE', 'CLAUDE_CODE_CHILD_SESSION', 'GEMINI_CLI', 'CODEX_SANDBOX', 'AI_AGENT') |
      Where-Object { [System.Environment]::GetEnvironmentVariable($_) }
    if (-not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected -and -not $dotfilesAgentMarks) {
      $DOTFILES_IS_PERSON = $true
    }
    Remove-Variable -Name dotfilesAgentMarks
  }
}
Remove-Item -Path Env:DOTFILES_PERSON -ErrorAction Ignore

. (Join-Path $PSScriptRoot 'env.ps1')
. (Join-Path $PSScriptRoot 'path.ps1')

if ($DOTFILES_IS_PERSON) {
  . (Join-Path $PSScriptRoot 'env-person.ps1')
  . (Join-Path $PSScriptRoot 'aliases.ps1')
  . (Join-Path $PSScriptRoot 'functions.ps1')
  . (Join-Path $PSScriptRoot 'keys.ps1')     # before tools.ps1: vi mode resets every key, and the tools add theirs
  . (Join-Path $PSScriptRoot 'tools.ps1')
} else {
  # What the program that started this session may carry from a person's terminal goes: every name env-person.ps1
  # sets, and ripgrep's file (shell/shared/agent.sh's _dots_forget_person_exports, in PowerShell's words).
  $dotfilesNames = @([regex]::Matches([System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'env-person.ps1')),
      '(?m)^\s*\$env:([A-Za-z_][A-Za-z0-9_]*)\s*=') | ForEach-Object { $_.Groups[1].Value }) + 'RIPGREP_CONFIG_PATH'
  foreach ($dotfilesName in $dotfilesNames) { Remove-Item -LiteralPath "Env:$dotfilesName" -ErrorAction Ignore }
  Remove-Variable -Name dotfilesNames, dotfilesName -ErrorAction Ignore
}

# This machine's own lines (tokens, a name, an address, a path of this machine). Not in git. A session that is not a
# person's keeps their exports only: every alias and function local.ps1 makes, changes or removes is put back as it
# was (the POSIX shells drop every alias after local.sh), so an agent's commands mean what they say. Items are removed
# by piping them, never by a path made of their name: a name such as .. would be read as the drive itself.
$dotfilesLocal = Join-Path $env:DOTFILES 'local.ps1'
if (Test-Path -LiteralPath $dotfilesLocal) {
  if ($DOTFILES_IS_PERSON) {
    . $dotfilesLocal
  } else {
    # A COPY of each item (name, kind, definition, options): PowerShell's own objects are live, and a function that
    # local.ps1 redefines would show its new definition through the old object too.
    $dotfilesCopy = { param($i) [pscustomobject]@{ Name = $i.Name; CommandType = [string]$i.CommandType; Definition = [string]$i.Definition; Options = $i.Options } }
    $dotfilesBefore = @{}
    foreach ($dotfilesItem in @(Get-ChildItem -Path Alias:, Function:)) { $dotfilesBefore["$($dotfilesItem.CommandType) $($dotfilesItem.Name)"] = & $dotfilesCopy $dotfilesItem }
    . $dotfilesLocal
    $dotfilesAfter = @{}
    foreach ($dotfilesItem in @(Get-ChildItem -Path Alias:, Function:)) { $dotfilesAfter["$($dotfilesItem.CommandType) $($dotfilesItem.Name)"] = & $dotfilesCopy $dotfilesItem }
    foreach ($dotfilesKey in @($dotfilesAfter.Keys)) {       # made or changed by local.ps1: taken away
      $dotfilesOld = $dotfilesBefore[$dotfilesKey]
      if ($dotfilesOld -and $dotfilesOld.Definition -eq $dotfilesAfter[$dotfilesKey].Definition) { continue }
      $dotfilesItem = $dotfilesAfter[$dotfilesKey]
      try {
        Get-ChildItem -Path "$($dotfilesItem.CommandType):" | Where-Object { $_.Name -eq $dotfilesItem.Name } | Remove-Item -Force -ErrorAction Stop
      } catch { Write-Warning "profile.ps1: $($dotfilesItem.Name) from local.ps1 could not be taken away: $($_.Exception.Message)" }
    }
    foreach ($dotfilesKey in @($dotfilesBefore.Keys)) {      # changed or removed by local.ps1: as it was before
      $dotfilesOld = $dotfilesBefore[$dotfilesKey]
      if ($dotfilesAfter[$dotfilesKey] -and $dotfilesAfter[$dotfilesKey].Definition -eq $dotfilesOld.Definition) { continue }
      try {
        if ($dotfilesOld.CommandType -eq 'Alias') {
          Set-Alias -Name $dotfilesOld.Name -Value $dotfilesOld.Definition -Option $dotfilesOld.Options -Scope Global -Force
        } else {
          . ([scriptblock]::Create("function global:$($dotfilesOld.Name) {`n$($dotfilesOld.Definition)`n}"))
        }
      } catch { Write-Warning "profile.ps1: $($dotfilesOld.Name) could not be put back: $($_.Exception.Message)" }
    }
    Remove-Variable -Name dotfilesCopy, dotfilesBefore, dotfilesAfter, dotfilesItem, dotfilesKey, dotfilesOld -ErrorAction Ignore
  }
}
Remove-Variable -Name dotfilesLocal -ErrorAction Ignore

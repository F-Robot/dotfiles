# shell/powershell/profile.ps1: THE ROOT FILE FOR POWERSHELL (pwsh 7.4 and later; Windows PowerShell 5.1 reads it
# too, where that costs nothing). PowerShell's own profile is a two-line stub that dot-sources this file: install/link
# writes it on macOS and Linux, install/link.ps1 on Windows. First the environment and the PATH, for every shell;
# then, for a person at a terminal only, the aliases, the functions, the keys and the tools; last this machine's
# untracked local.ps1. The repository finds its own place: no path of any machine is written here.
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
  . (Join-Path $PSScriptRoot 'aliases.ps1')
  . (Join-Path $PSScriptRoot 'functions.ps1')
  . (Join-Path $PSScriptRoot 'keys.ps1')     # before tools.ps1: vi mode resets every key, and the tools add theirs
  . (Join-Path $PSScriptRoot 'tools.ps1')
}

# This machine's own lines (tokens, a name, an address, a path of this machine). Not in git.
if (Test-Path -LiteralPath (Join-Path $env:DOTFILES 'local.ps1')) {
  . (Join-Path $env:DOTFILES 'local.ps1')
}

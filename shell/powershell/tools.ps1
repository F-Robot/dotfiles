# shell/powershell/tools.ps1: for a person. Starts each tool for PowerShell; a tool that is not installed is skipped
# without a word. Each start code comes from the cache (path.ps1's Get-DotfilesInit), made again when the tool is
# upgraded. Read after keys.ps1 (vi mode resets every key; fzf and atuin add theirs here) and zoxide last, as its
# README asks.

# The prompt
$dotfilesInit = Get-DotfilesInit -Name 'starship' -Program 'starship' -Arguments @('init', 'powershell', '--print-full-init')
if ($dotfilesInit) { . $dotfilesInit }

# fzf's keys, through the PSFzf module where it is installed: ctrl-t a file, ctrl-r the history (unless atuin, below,
# takes ctrl-r). Only with a console: PSFzf binds PSReadLine keys.
if (-not [Console]::IsOutputRedirected -and (Get-DotfilesProgram 'fzf')) {
  Import-Module -Name PSFzf -ErrorAction Ignore
  if (Get-Module -Name PSFzf) {
    if (Get-DotfilesProgram 'atuin') {
      Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t'
    } else {
      Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
    }
  }
}

# atuin: the history, searched on ctrl-r (the arrows stay the search by what is typed, as in keys.ps1)
$dotfilesInit = Get-DotfilesInit -Name 'atuin' -Program 'atuin' -Arguments @('init', 'powershell', '--disable-up-arrow')
if ($dotfilesInit) { . $dotfilesInit }

# direnv: a folder's own environment, from its .envrc
$dotfilesInit = Get-DotfilesInit -Name 'direnv' -Program 'direnv' -Arguments @('hook', 'pwsh')
if ($dotfilesInit) { . $dotfilesInit }

# zoxide: z <part of a folder's name>, zi to pick one with fzf (last: it hooks the prompt and the folder changes)
$dotfilesInit = Get-DotfilesInit -Name 'zoxide' -Program 'zoxide' -Arguments @('init', 'powershell')
if ($dotfilesInit) { . $dotfilesInit }

Remove-Variable -Name dotfilesInit -ErrorAction Ignore

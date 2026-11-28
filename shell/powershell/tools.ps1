# shell/powershell/tools.ps1: for a person. Starts each tool for PowerShell; a tool that is not installed is skipped
# without a word. Each start code comes from the cache (path.ps1's Get-DotfilesInit), made again when the tool is
# upgraded. Read after keys.ps1 (vi mode resets every key; fzf and atuin add theirs here) and zoxide last, as its
# README asks.

# The prompt
$dotfilesInit = Get-DotfilesInit -Name 'starship' -Program 'starship' -Arguments @('init', 'powershell', '--print-full-init')
if ($dotfilesInit) { . $dotfilesInit }

# The keys of the history and of fzf bind PSReadLine keys: only with a console. ctrl-r has ONE owner: atuin where
# its start code loads (it binds ctrl-r; --disable-up-arrow leaves the arrows to the search by what is typed, as
# keys.ps1 and zsh have them), else fzf's history through PSFzf.
$dotfilesAtuin = $null
if (-not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
  $dotfilesAtuin = Get-DotfilesInit -Name 'atuin' -Program 'atuin' -Arguments @('init', 'powershell', '--disable-up-arrow')
  if ($dotfilesAtuin) { . $dotfilesAtuin }

  # fzf's keys, through the PSFzf module where it is installed: ctrl-t a file, and ctrl-r unless atuin took it
  if (Get-DotfilesProgram 'fzf') {
    Import-Module -Name PSFzf -ErrorAction Ignore
    if (Get-Module -Name PSFzf) {
      if ($dotfilesAtuin) { Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' }
      else { Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r' }
    }
  }
}

# direnv: a folder's own environment, from its .envrc
$dotfilesInit = Get-DotfilesInit -Name 'direnv' -Program 'direnv' -Arguments @('hook', 'pwsh')
if ($dotfilesInit) { . $dotfilesInit }

# zoxide: z <part of a folder's name>, zi to pick one with fzf (last: it hooks the prompt and the folder changes)
$dotfilesInit = Get-DotfilesInit -Name 'zoxide' -Program 'zoxide' -Arguments @('init', 'powershell')
if ($dotfilesInit) { . $dotfilesInit }

Remove-Variable -Name dotfilesInit, dotfilesAtuin -ErrorAction Ignore

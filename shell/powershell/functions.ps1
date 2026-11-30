# shell/powershell/functions.ps1: for a person. The POSIX shells' functions by name (shell/shared/functions.sh and
# git.sh, and zsh's uuidgen), in PowerShell's words. Each is global, so reload (which reads the profile again from
# inside a function) keeps them.

# rm: to the bin, not gone for good, where a `trash` program exists. rm's own flags (-r -f -i -d -v) mean nothing to
# the bin and are dropped, so `rm -rf folder` works. Without trash, rm stays what it was (PowerShell's Remove-Item on
# Windows, the system's rm elsewhere).
if (Get-Command -Name trash -CommandType Application -ErrorAction Ignore) {
  if (Get-Alias -Name rm -ErrorAction Ignore) { Remove-Item -LiteralPath Alias:rm -Force }
  function global:rm {
    $rest = @()
    $flags = $true
    foreach ($a in $args) {
      if ($flags -and $a -eq '--') { $flags = $false; continue }
      if ($flags -and "$a" -match '^-[rRfidvI]+$') { continue }
      $flags = $false
      $rest += $a
    }
    if ($rest.Count -eq 0) { return }
    & (Get-DotfilesProgram 'trash').Source @rest
  }
}

# rg: ripgrep with its own file (smart case, hidden files, no .git), for a person's searches only: the file is given
# for that one call, never exported, since an agent's program would inherit an export and search with it.
if (Test-Path -LiteralPath ([System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'ripgrep', 'config'))) {
  function global:rg {
    $before = $env:RIPGREP_CONFIG_PATH
    $env:RIPGREP_CONFIG_PATH = [System.IO.Path]::Combine($env:XDG_CONFIG_HOME, 'ripgrep', 'config')
    try { & (Get-DotfilesProgram 'rg').Source @args }
    finally {
      if ($null -eq $before) { Remove-Item -LiteralPath Env:RIPGREP_CONFIG_PATH -ErrorAction Ignore } else { $env:RIPGREP_CONFIG_PATH = $before }
    }
  }
}

# mkcd <folder>: make a folder (and its parents) and go into it.
function global:mkcd([string]$Folder) {
  New-Item -ItemType Directory -Path $Folder -Force | Out-Null
  Set-Location -LiteralPath $Folder
}

# x <archive>...: unpack each archive into the current folder, by its ending.
function global:x {
  foreach ($f in $args) {
    switch -Regex ($f) {
      '\.(tar\.gz|tgz|tar\.bz2|tbz2|tar\.xz|txz|tar)$' { & (Get-DotfilesProgram 'tar').Source -xf $f; break }
      '\.tar\.zst$' { & (Get-DotfilesProgram 'tar').Source --zstd -xf $f; break }
      '\.zip$' { Expand-Archive -LiteralPath $f -DestinationPath . ; break }
      '\.gz$' { & (Get-DotfilesProgram 'gunzip').Source -k -- $f; break }
      '\.bz2$' { & (Get-DotfilesProgram 'bunzip2').Source -k -- $f; break }
      '\.xz$' { & (Get-DotfilesProgram 'unxz').Source -k -- $f; break }
      '\.zst$' { & (Get-DotfilesProgram 'zstd').Source -d -- $f; break }
      '\.7z$' { & (Get-DotfilesProgram '7z').Source x -- $f; break }
      default { Write-Error "x: no unpacker known for $f"; return }
    }
  }
}

# port <number>: what listens on that TCP port.
function global:port([int]$Number) {
  if ($DOTFILES_WINDOWS) {
    Get-NetTCPConnection -State Listen -LocalPort $Number -ErrorAction Ignore |
      Select-Object -Property LocalAddress, LocalPort, OwningProcess,
        @{ Name = 'Process'; Expression = { (Get-Process -Id $_.OwningProcess -ErrorAction Ignore).ProcessName } }
  } elseif (Get-DotfilesProgram 'lsof') {
    & (Get-DotfilesProgram 'lsof').Source -nP "-iTCP:$Number" -sTCP:LISTEN
  } elseif (Get-DotfilesProgram 'ss') {
    & (Get-DotfilesProgram 'ss').Source -ltnp "sport = :$Number"
  }
}

# fkill [-Force]: pick processes with fzf and stop them (-Force: at once, as kill -KILL does).
function global:fkill([switch]$Force) {
  $picked = Get-Process | ForEach-Object { '{0,8} {1}' -f $_.Id, $_.ProcessName } |
    & (Get-DotfilesProgram 'fzf').Source -m --header 'stop'
  foreach ($line in @($picked)) {
    if ($line) { Stop-Process -Id ([int](($line.Trim() -split '\s+')[0])) -Force:$Force }
  }
}

# fcd [folder]: pick a folder below this one (or below the one named) with fzf and go there.
function global:fcd([string]$Folder = '.') {
  $d = & (Get-DotfilesProgram 'fd').Source --type d --hidden --exclude .git . $Folder | & (Get-DotfilesProgram 'fzf').Source
  if ($d) { Set-Location -LiteralPath $d }
}

# serve [port]: this folder over http, for this machine only (127.0.0.1; python's server listens on every network by
# default).
function global:serve([int]$Port = 8000) {
  $py = @('python3', 'python') | ForEach-Object { Get-DotfilesProgram $_ } | Select-Object -First 1
  & $py.Source -m http.server --bind 127.0.0.1 $Port
}

# bak <file>...: a copy of each file beside it, stamped with the date and time.
function global:bak {
  $s = Get-Date -Format yyyyMMdd-HHmmss
  foreach ($f in $args) { Copy-Item -LiteralPath $f -Destination "$f.bak-$s" -ErrorAction Stop }
}

# reload: read the profile again, with every file read anew (PowerShell cannot start itself again in place).
function global:reload {
  . ([System.IO.Path]::Combine($env:DOTFILES, 'shell', 'powershell', 'profile.ps1'))
}

# gen-ssh-keygen-ed25519 <file name> <comment>: a new ed25519 key pair under ~/.ssh/keys.
function global:gen-ssh-keygen-ed25519([string]$Name, [string]$Comment) {
  $keys = [System.IO.Path]::Combine($HOME, '.ssh', 'keys')
  New-Item -ItemType Directory -Path $keys -Force | Out-Null
  if (-not $DOTFILES_WINDOWS) { & chmod 700 (Join-Path $HOME '.ssh') $keys }
  & (Get-DotfilesProgram 'ssh-keygen').Source -t ed25519 -o -a 100 -f (Join-Path $keys $Name) -C $Comment
}

# gen-ssh-keygen-rsa <file name> <comment>: a new 4096-bit RSA key pair under ~/.ssh/keys.
function global:gen-ssh-keygen-rsa([string]$Name, [string]$Comment) {
  $keys = [System.IO.Path]::Combine($HOME, '.ssh', 'keys')
  New-Item -ItemType Directory -Path $keys -Force | Out-Null
  if (-not $DOTFILES_WINDOWS) { & chmod 700 (Join-Path $HOME '.ssh') $keys }
  & (Get-DotfilesProgram 'ssh-keygen').Source -t rsa -o -a 100 -b 4096 -f (Join-Path $keys $Name) -C $Comment
}

# monioff: every screen to sleep now; the machine keeps running, and a key or the mouse wakes them. Made only where
# its way exists. Windows: its own way, with nothing to install: WM_SYSCOMMAND (0x0112) with SC_MONITORPOWER (0xF170)
# and 2 (off) to every top-level window (HWND_BROADCAST, 0xFFFF), POSTED: it returns at once, so a window that does
# not answer cannot hang the shell, as a sent message would. The type is made at the first call, so a start pays
# nothing for it. macOS and Linux: the POSIX shells' programs, pmset, else X11's xset.
if ($DOTFILES_WINDOWS) {
  function global:monioff {
    if (-not ('DotfilesMonitor.User32' -as [type])) {
      Add-Type -Namespace DotfilesMonitor -Name User32 -MemberDefinition '[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);'
    }
    [void][DotfilesMonitor.User32]::PostMessage([IntPtr]0xFFFF, 0x0112, [IntPtr]0xF170, [IntPtr]2)
  }
} elseif (Get-DotfilesProgram 'pmset') {
  function global:monioff { & (Get-DotfilesProgram 'pmset').Source displaysleepnow }
} elseif (Get-DotfilesProgram 'xset') {
  function global:monioff { & (Get-DotfilesProgram 'xset').Source dpms force off }
}

# fbr: pick a branch (local or remote, the newest first) with fzf and switch to it.
function global:fbr {
  if (-not (Get-DotfilesProgram 'fzf')) { Write-Error 'fbr: fzf is not installed'; return }
  $pick = git for-each-ref --sort=-committerdate '--format=%(refname)' refs/heads refs/remotes |
    Where-Object { $_ -notmatch '/HEAD$' } |
    ForEach-Object { $_ -replace '^refs/heads/', '' -replace '^refs/remotes/', 'remote ' } |
    & (Get-DotfilesProgram 'fzf').Source --no-multi '--prompt=switch to> '
  if (-not $pick) { return }
  if ($pick -like 'remote *') { git switch --track $pick.Substring(7) } else { git switch $pick }
}

# flog: browse the log with fzf, each commit's diff beside it; enter shows the whole commit through git's pager.
function global:flog {
  if (-not (Get-DotfilesProgram 'fzf')) { Write-Error 'flog: fzf is not installed'; return }
  git log --color=always '--format=%C(auto)%h%d %s %C(dim)%ar%C(reset)' @args |
    & (Get-DotfilesProgram 'fzf').Source --ansi --no-sort --no-multi '--prompt=commit> ' `
      --preview 'git show --color=always --stat --patch {1}' --bind 'enter:execute(git show {1})'
}

# uuidgen: a new UUID, in small letters, straight to the clipboard (zsh's alias of that name).
function global:uuidgen {
  Set-Clipboard -Value ([guid]::NewGuid().ToString().ToLowerInvariant())
}

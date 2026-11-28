# install/link.ps1: puts this repository in charge of a WINDOWS home folder (PowerShell 7, or Windows PowerShell 5.1).
# install/link does the same on macOS and Linux, and writes PowerShell's profile there.
#
#   install/link.ps1 -Check      says what it WOULD do; changes nothing
#   install/link.ps1             does it
#   install/link.ps1 -Undo       THE WAY BACK: reverses every run, step by step (add -Check to see it first)
#   options: -TerminalSettings (also copy Windows Terminal's own settings, once)
#            -HomeDir <folder> (another home folder: the tests; on macOS and Linux this script runs only with it)
#
# What it does:
#   1. PowerShell's profiles (PowerShell 7's and Windows PowerShell's) become two-line stubs that read
#      shell/powershell/profile.ps1, with install/link's own mark;
#   2. ~/.config/nvim, git, lazygit, less, ripgrep and starship.toml, and bat's, fd's and lsd's folders under
#      AppData\Roaming, become links into config/. A symbolic link where Windows allows one (Developer Mode, or an
#      administrator); else a folder becomes a junction, and starship.toml is read through STARSHIP_CONFIG, which the
#      profile sets. Never a copy;
#   3. Windows Terminal's fragment (its PowerShell profile and colours) is linked into its fragments folder, or
#      copied there where no link is allowed (a later run replaces a copy that differs, moving the old one aside);
#   4. with -TerminalSettings, Windows Terminal's own settings.json is COPIED once from config/windows-terminal:
#      Windows Terminal rewrites that file itself, so it is never linked into the repository.
#
# IT NEVER DELETES OR OVERWRITES ANYTHING OF YOURS. A file, a folder or a link in the way is MOVED beside itself as
# <name>.before-dotfiles-<date and time>. Only this script's own two-line stubs and its links into another copy of
# this repository are rewritten in place. Every run writes its steps down (<LocalAppData>\dotfiles\link-<date and
# time>.tsv); -Undo reverses them, last first, for every recorded run, the newest first. A record is deleted only
# once every one of its steps is reversed: an -Undo that fails says FAILED, keeps the record, exits 1, and can be run
# again. At an undo, something of yours where a stub, a link or a copy of the run was is moved beside as
# <name>.after-dotfiles-<date and time>, never removed.
param(
  [switch]$Check,
  [switch]$Undo,
  [switch]$TerminalSettings,
  [string]$HomeDir = '',
  [string]$Platform = 'Windows'      # the tests name it; Windows is the only layout this script writes
)
$ErrorActionPreference = 'Stop'
$MARK = "# made by the dotfiles' install/link: edit the repository, not this file"
$OnWindows = if ($PSVersionTable.PSVersion.Major -lt 6) { $true } else { [bool]$IsWindows }
$Repo = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..'))

if ($Platform -ne 'Windows') { Write-Output "unknown platform: $Platform (this script writes the Windows layout)"; exit 2 }
if (-not $OnWindows -and -not $HomeDir) {
  Write-Output 'On macOS and Linux, install/link does this (it writes PowerShell''s profile there too). This script runs there only with -HomeDir <a made-up home folder>: the tests.'
  exit 2
}
$RealHome = -not $HomeDir
if ($RealHome) { $HomeDir = $HOME }
if (-not (Test-Path -LiteralPath $HomeDir -PathType Container)) { Write-Output "no such home folder: $HomeDir"; exit 2 }
$Target = [System.IO.Path]::GetFullPath($HomeDir).TrimEnd('\', '/')

function Join-Parts([string]$Root, [string]$Relative) {
  [System.IO.Path]::GetFullPath([System.IO.Path]::Combine([string[]](@($Root) + $Relative.Split('/'))))
}
if ($RealHome) {
  $Documents = [System.Environment]::GetFolderPath('MyDocuments')
  $LocalData = $env:LOCALAPPDATA
  $RoamingData = $env:APPDATA
} else {
  $Documents = Join-Parts $Target 'Documents'
  $LocalData = Join-Parts $Target 'AppData/Local'
  $RoamingData = Join-Parts $Target 'AppData/Roaming'
}
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$State = Join-Path $LocalData 'dotfiles'
$Rec = Join-Path $State "link-$Stamp.tsv"
$script:changes = 0
$script:opened = $false

# Say: one line for the person, written to the host, NEVER to the pipeline: a function that says a line and returns
# true or false (Doing) would otherwise return the line too, and `if (Doing ...)` would take it for true.
function Say([string]$Words) { Write-Host $Words }
function Show([string]$Path) {
  if ($Path.StartsWith($Target, [System.StringComparison]::OrdinalIgnoreCase)) { return '~' + $Path.Substring($Target.Length) }
  $Path
}
function Get-Entry([string]$Path) { Get-Item -LiteralPath $Path -Force -ErrorAction Ignore }
function Test-There([string]$Path) { $null -ne (Get-Entry $Path) }
function Test-IsLink([string]$Path) {
  $e = Get-Entry $Path
  $null -ne $e -and ($e.LinkType -eq 'SymbolicLink' -or $e.LinkType -eq 'Junction')
}
function Get-LinkTarget([string]$Path) {
  $e = Get-Entry $Path
  if ($null -eq $e) { return $null }
  if ($e.PSObject.Properties['LinkTarget']) { return [string]$e.LinkTarget }
  [string](@($e.Target)[0])                                   # Windows PowerShell 5.1
}
function Test-SamePath([string]$A, [string]$B) {
  if (-not $A -or -not $B) { return $false }
  $a1 = [System.IO.Path]::GetFullPath($A).TrimEnd('\', '/')
  $b1 = [System.IO.Path]::GetFullPath($B).TrimEnd('\', '/')
  if ($OnWindows) { return $a1 -ieq $b1 }
  $a1 -ceq $b1
}
function Test-OwnStub([string]$Path) {    # exactly the two lines this script (or install/link) writes, and no more
  $e = Get-Entry $Path
  if ($null -eq $e -or $e.PSIsContainer -or (Test-IsLink $Path)) { return $false }
  $lines = @(Get-Content -LiteralPath $Path)
  $lines.Count -eq 2 -and $lines[0] -eq $MARK
}
function Write-Stub([string]$Path, [string]$Line) {
  [System.IO.File]::WriteAllText($Path, "$MARK`n$Line`n", [System.Text.UTF8Encoding]::new($true))   # a BOM: 5.1 reads it right
}
function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Remove-Link([string]$Path) {     # the link only, never what it points at
  $e = Get-Entry $Path
  if ($OnWindows -and $e.PSIsContainer) { [System.IO.Directory]::Delete($Path, $false) } else { [System.IO.File]::Delete($Path) }
}
function New-Beside([string]$Path, [string]$Kind) {
  $to = "$Path.$Kind-dotfiles-$Stamp"
  $n = 2
  while (Test-There $to) { $to = "$Path.$Kind-dotfiles-$Stamp-$n"; $n++ }
  $to
}

# ================= -Undo: every recorded run, reversed, the newest first =================
if ($Undo) {
  $runs = @(Get-ChildItem -LiteralPath $State -Filter 'link-*.tsv' -ErrorAction Ignore | Sort-Object -Property Name -Descending)
  if ($runs.Count -eq 0) { Say "no run of install/link.ps1 is recorded in $(Show $Target): nothing to undo"; exit 0 }
  $script:gone = @{}          # with -Check nothing is removed: what a step WOULD have removed is remembered here
  $script:failed = 0
  function There([string]$Path) { (Test-There $Path) -and -not $script:gone.ContainsKey($Path) }
  function Un([string]$What, [scriptblock]$Do, [string]$Removes = '') {
    $script:changes++
    if ($Check) { Say "WOULD  $What"; if ($Removes) { $script:gone[$Removes] = $true }; return }
    try { & $Do; Say "done   $What" } catch { $script:failed++; Say "FAILED $What ($($_.Exception.Message))" }
  }
  function Keep-Beside([string]$Path) {   # something of YOURS stands where the run's stub, link or copy was
    $to = New-Beside $Path 'after'
    Un "move $(Show $Path) beside as $(Split-Path -Leaf $to) (it is yours: not what the run made there, or changed since)" { Move-Item -LiteralPath $Path -Destination $to } $Path
  }
  $nruns = 0
  foreach ($run in $runs) {
    $nruns++
    $steps = @(Get-Content -LiteralPath $run.FullName)
    if ($Check -and $nruns -gt 1) {
      Say "then the run of $($run.BaseName -replace '^link-', '') would be reversed too ($($steps.Count - 1) steps)"
      continue
    }
    Say "undoing the run of $($run.BaseName -replace '^link-', '')"
    $before = $script:failed
    $dirs = @()
    for ($i = $steps.Count - 1; $i -ge 0; $i--) {
      $f = $steps[$i] -split "`t"
      $kind = $f[0]; $a = if ($f.Count -gt 1) { $f[1] } else { '' }; $b = if ($f.Count -gt 2) { $f[2] } else { '' }
      switch ($kind) {
        # What the run made is removed ONLY while it is still what the run made.
        'link' {
          if ((Test-IsLink $a) -and (Test-SamePath (Get-LinkTarget $a) $b) -and (There $a)) {
            Un "remove the link $(Show $a) (this run made it)" { Remove-Link $a } $a
          }
        }
        'stub' {
          if ((Test-OwnStub $a) -and (There $a)) { Un "remove the stub $(Show $a) (this run wrote it)" { Remove-Item -LiteralPath $a -Force } $a }
        }
        'copied' {
          if (There $a) {
            if (-not (Test-IsLink $a) -and -not (Get-Entry $a).PSIsContainer -and (Get-Hash $a) -eq $b) {
              Un "remove the copy $(Show $a) (this run made it, and it is unchanged)" { Remove-Item -LiteralPath $a -Force } $a
            } else { Keep-Beside $a }
          }
        }
        # What the run moved aside is put back; what stands in its place by now is moved beside first.
        'moved' {
          if (-not (Test-There $b)) { Say "SKIP   $(Split-Path -Leaf $b) is gone: nothing to put back at $(Show $a)" }
          else {
            if (There $a) { Keep-Beside $a }
            Un "put $(Show $a) back" { Move-Item -LiteralPath $b -Destination $a }
          }
        }
        'repoint-stub' {
          if (Test-OwnStub $a) { Un "point the stub $(Show $a) back where it pointed" { Write-Stub $a $b } }
          else { Say "SKIP   $(Show $a) is no longer this script's two-line stub: left as it is" }
        }
        'repoint-link' {
          if (Test-IsLink $a) { Un "point the link $(Show $a) back at $b" { Remove-Link $a; New-Item -ItemType SymbolicLink -Path $a -Target $b | Out-Null } }
          else { Say "SKIP   $(Show $a) is no longer a link: left as it is" }
        }
        'dir' { $dirs += $a }
      }
    }
    if ($Check) {
      foreach ($d in $dirs) { if (Test-There $d) { $script:changes++; Say "WOULD  remove the folder $(Show $d) if it is empty by then (this run made it)" } }
      continue
    }
    if ($script:failed -gt $before) {
      Say "FAILED the run of $($run.BaseName -replace '^link-', ''): its record is kept ($(Show $run.FullName)); remove the cause and run -Undo again"
      continue
    }
    Remove-Item -LiteralPath $run.FullName -Force                # every step reversed: its record goes, then its folders
    foreach ($d in $dirs) {                                      # the deepest first: the record keeps them in the order made
      if ((Test-Path -LiteralPath $d -PathType Container) -and -not (Get-ChildItem -LiteralPath $d -Force)) {
        Un "remove the empty folder $(Show $d) (this run made it)" { Remove-Item -LiteralPath $d -Force }
      }
    }
  }
  if ($Check) { Say "SUMMARY (check): $nruns run(s) recorded; $script:changes step(s) of the newest would be reversed. Nothing was changed."; exit 0 }
  if ($script:failed -gt 0) { Say "SUMMARY: FAILED, $script:failed step(s) could not be reversed; the records of those runs are kept."; exit 1 }
  Say "SUMMARY: $nruns run(s) reversed, $script:changes step(s). Open a new terminal."
  exit 0
}

# ================= the run =================
function Rec([string]$Kind, [string]$A, [string]$B = $null) {
  $line = if ($null -ne $B -and $B -ne '') { "$Kind`t$A`t$B" } else { "$Kind`t$A" }
  [System.IO.File]::AppendAllText($Rec, "$line`n")
}
function Open-Record {          # the record is made at the first real step; the folders made for it are its first lines
  if ($script:opened) { return }
  $made = @()
  $missing = @()
  $d = $State
  while (-not (Test-Path -LiteralPath $d -PathType Container)) { $missing = @($d) + $missing; $d = Split-Path -Parent $d }
  foreach ($m in $missing) { New-Item -ItemType Directory -Path $m | Out-Null; $made += $m }
  [System.IO.File]::WriteAllText($Rec, "home`t$Target`n")
  foreach ($m in $made) { Rec 'dir' $m }
  $script:opened = $true
}
function Doing([string]$What) {  # true if the step is to be done now (and the record is open); with -Check it only says
  $script:changes++
  if ($Check) { Say "WOULD  $What"; return $false }
  Open-Record
  $true
}
function Make-Dir([string]$Path) {
  if (Test-Path -LiteralPath $Path -PathType Container) { return }
  Make-Dir (Split-Path -Parent $Path)
  $w = "make the folder $(Show $Path)"
  if (Doing $w) { New-Item -ItemType Directory -Path $Path | Out-Null; Rec 'dir' $Path; Say "done   $w" }
}
function Aside([string]$Path) {  # what is in the way (a file, a folder or a link) is moved beside itself: never deleted
  $to = New-Beside $Path 'before'
  $w = "move $(Show $Path) aside as $(Split-Path -Leaf $to)"
  if (Doing $w) { Move-Item -LiteralPath $Path -Destination $to; Rec 'moved' $Path $to; Say "done   $w" }
}

# ---- 1. PowerShell's profiles: two-line stubs ----
function Set-Stub([string]$Path, [string]$Line) {
  if (Test-OwnStub $Path) {
    $old = @(Get-Content -LiteralPath $Path)[1]
    if ($old -eq $Line) { Say "ok     $(Show $Path) reads the repository"; return }
    $w = "point $(Show $Path) at this copy of the repository"       # this script's stub, for ANOTHER copy
    if (Doing $w) { Write-Stub $Path $Line; Rec 'repoint-stub' $Path $old; Say "done   $w" }
    return
  }
  if (Test-There $Path) {
    $e = Get-Entry $Path
    if (-not $e.PSIsContainer -and -not (Test-IsLink $Path) -and (@(Get-Content -LiteralPath $Path -TotalCount 1)[0] -eq $MARK)) {
      Say "NOTE   $(Show $Path) is a stub with lines added under it: it is moved aside WHOLE; move those lines into local.ps1"
    }
    Aside $Path
  }
  Make-Dir (Split-Path -Parent $Path)
  $w = "write $(Show $Path)"
  if (Doing $w) { Write-Stub $Path $Line; Rec 'stub' $Path; Say "done   $w" }
}
$profileLine = ". '" + (Join-Parts $Repo 'shell/powershell/profile.ps1').Replace("'", "''") + "'"
if (-not (Test-Path -LiteralPath (Join-Parts $Repo 'shell/powershell/profile.ps1'))) { Say 'SKIP   shell/powershell/profile.ps1 is not in the repository' }
else {
  Set-Stub (Join-Parts $Documents 'PowerShell/Microsoft.PowerShell_profile.ps1') $profileLine          # PowerShell 7
  Set-Stub (Join-Parts $Documents 'WindowsPowerShell/Microsoft.PowerShell_profile.ps1') $profileLine   # Windows PowerShell 5.1
}

# ---- 2 and 3. the links ----
#   At        the place: home/..., local/... (LocalAppData) or roaming/... (AppData\Roaming)
#   To        the path inside the repository
#   Otherwise what is done where Windows allows no symbolic link: junction (a folder), env (read through a variable
#             the profile sets), copy (placed there, and replaced when it differs), stub (a two-line script)
$Links = @(
  @{ At = 'home/.config/nvim'; To = 'config/nvim'; Otherwise = 'junction' }
  @{ At = 'home/.config/git'; To = 'config/git'; Otherwise = 'junction' }
  @{ At = 'home/.config/lazygit'; To = 'config/lazygit'; Otherwise = 'junction' }
  @{ At = 'home/.config/less'; To = 'config/less'; Otherwise = 'junction' }
  @{ At = 'home/.config/ripgrep'; To = 'config/ripgrep'; Otherwise = 'junction' }
  @{ At = 'home/.config/starship.toml'; To = 'config/starship.toml'; Otherwise = 'env' }
  @{ At = 'roaming/bat'; To = 'config/bat'; Otherwise = 'junction' }
  @{ At = 'roaming/fd'; To = 'config/fd'; Otherwise = 'junction' }
  @{ At = 'roaming/lsd'; To = 'config/lsd'; Otherwise = 'junction' }
  @{ At = 'local/Microsoft/Windows Terminal/Fragments/dotfiles/dotfiles.json'; To = 'config/windows-terminal/fragment.json'; Otherwise = 'copy' }
  @{ At = 'home/.local/bin/dots.ps1'; To = 'bin/dots.ps1'; Otherwise = 'stub' }
)
function Resolve-At([string]$At) {
  $root, $rest = $At -split '/', 2
  switch ($root) { 'home' { Join-Parts $Target $rest } 'local' { Join-Parts $LocalData $rest } 'roaming' { Join-Parts $RoamingData $rest } }
}
function New-Link([string]$At, [string]$To, [string]$Otherwise) {
  try { New-Item -ItemType SymbolicLink -Path $At -Target $To | Out-Null; Rec 'link' $At $To; return 'link' }
  catch { if (-not $OnWindows) { throw } }
  switch ($Otherwise) {               # Windows allows no symbolic link here (no Developer Mode, not an administrator)
    'junction' { New-Item -ItemType Junction -Path $At -Target $To | Out-Null; Rec 'link' $At $To; return 'junction' }
    'copy' { Copy-Item -LiteralPath $To -Destination $At; Rec 'copied' $At (Get-Hash $At); return 'copy' }
    'stub' { Write-Stub $At ("& '" + $To.Replace("'", "''") + "' @args"); Rec 'stub' $At; return 'stub' }
    default { return 'env' }
  }
}
foreach ($l in $Links) {
  $at = Resolve-At $l.At
  $to = Join-Parts $Repo $l.To
  if (-not (Test-There $to)) { Say "SKIP   $($l.To) is not in the repository"; continue }
  if (Test-IsLink $at) {
    $cur = Get-LinkTarget $at
    if (Test-SamePath $cur $to) { Say "ok     $(Show $at) is linked"; continue }
    $suffix = [System.IO.Path]::Combine([string[]]$l.To.Split('/'))
    if ($cur.EndsWith($suffix) -and (Test-Path -LiteralPath (Join-Parts $cur.Substring(0, $cur.Length - $suffix.Length) 'install/link.ps1'))) {
      $w = "point the link $(Show $at) at this copy of the repository (it pointed at $cur)"   # a link into ANOTHER copy
      if (Doing $w) { Remove-Link $at; New-Item -ItemType SymbolicLink -Path $at -Target $to | Out-Null; Rec 'repoint-link' $at $cur; Say "done   $w" }
      continue
    }
    Aside $at                        # a link of yours: moved aside like a file, so -Undo puts it back
  } elseif (Test-There $at) {
    if ($l.Otherwise -eq 'copy' -and -not (Get-Entry $at).PSIsContainer -and (Get-Hash $at) -eq (Get-Hash $to)) {
      Say "ok     $(Show $at) is a copy of $($l.To), the same as the repository's"; continue
    }
    if ($l.Otherwise -eq 'stub' -and (Test-OwnStub $at)) { Say "ok     $(Show $at) reads the repository"; continue }
    Aside $at
  }
  Make-Dir (Split-Path -Parent $at)
  $w = "link $(Show $at) to $($l.To)"
  if (Doing $w) {
    $how = New-Link $at $to $l.Otherwise
    switch ($how) {
      'link' { Say "done   $w" }
      'junction' { Say "done   $w (a junction: Windows allows no symbolic link here)" }
      'copy' { Say "done   $w (a COPY: Windows allows no link here; a later run replaces it when the repository's changes)" }
      'stub' { Say "done   $w (a two-line script that runs the repository's: Windows allows no link here)" }
      'env' { Say "NOTE   $(Show $at) is not linked (Windows allows no link here): the profile points STARSHIP_CONFIG at $($l.To)" }
    }
  }
}

# ---- 4. Windows Terminal's own settings: a copy, once, only when asked ----
$from = Join-Parts $Repo 'config/windows-terminal/settings.json'
$folders = @((Join-Parts $LocalData 'Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState'), (Join-Parts $LocalData 'Microsoft/Windows Terminal'))
if (-not $TerminalSettings) {
  Say "NOTE   Windows Terminal's own settings (the default profile, the keys) are copied once with -TerminalSettings, never linked"
} elseif (-not (Test-Path -LiteralPath $from)) {
  Say 'SKIP   config/windows-terminal/settings.json is not in the repository'
} else {
  $folder = $folders | Where-Object { Test-Path -LiteralPath $_ -PathType Container } | Select-Object -First 1
  if (-not $folder) { Say "SKIP   Windows Terminal's settings folder is not here: is Windows Terminal installed?" }
  else {
    $s = Join-Path $folder 'settings.json'
    if ((Test-There $s) -and -not (Test-IsLink $s) -and (Get-Hash $s) -eq (Get-Hash $from)) { Say "ok     $(Show $s) is the repository's settings" }
    else {
      if (Test-There $s) { Aside $s }
      $w = "copy config/windows-terminal/settings.json to $(Show $s) (a copy, once: Windows Terminal rewrites its own file)"
      if (Doing $w) { Copy-Item -LiteralPath $from -Destination $s; Rec 'copied' $s (Get-Hash $s); Say "done   $w" }
    }
  }
}

if (-not (Test-Path -LiteralPath (Join-Path $Repo 'local.ps1'))) {
  Say 'NOTE   there is no local.ps1 yet: copy shell/powershell/local.example.ps1 to local.ps1 and put this machine''s tokens there'
}
if ($Check) { Say "SUMMARY (check): $script:changes change(s) would be made. Nothing was changed."; exit 0 }
Say "SUMMARY: $script:changes change(s) made. Open a new terminal to use them."
if ($script:opened) { Say "       The way back: install/link.ps1 -Undo   (the steps are written in $(Show $Rec))" }
exit 0

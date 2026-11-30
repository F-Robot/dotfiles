# test/powershell/profile.Tests.ps1: shell/powershell/profile.ps1, read by a NEW pwsh whose home folder is made up.
# The child's output is not a terminal, so without DOTFILES_PERSON it is a program's shell, as an agent's is.

BeforeAll {
  $Repo = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..'))
  $ProfileFile = [System.IO.Path]::Combine($Repo, 'shell', 'powershell', 'profile.ps1')
  $Pwsh = (Get-Process -Id $PID).Path
  $Bare = if ($IsWindows) { "$env:SystemRoot\System32;$env:SystemRoot" } else { '/usr/bin:/bin:/usr/sbin:/sbin' }
  $Marks = 'DOTFILES_PERSON', 'CLAUDECODE', 'CLAUDE_CODE_CHILD_SESSION', 'GEMINI_CLI', 'CODEX_SANDBOX', 'AI_AGENT'
  # What the probes ask the child once the profile is read.
  $Probe = @'
[pscustomobject]@{
  Dotfiles  = $env:DOTFILES
  Editor    = $env:EDITOR
  XdgConfig = $env:XDG_CONFIG_HOME
  Person    = $DOTFILES_IS_PERSON
  PersonEnv = [bool]$env:DOTFILES_PERSON
  FromLocal = $env:FROM_LOCAL
  Ga        = [string](Get-Command -Name ga -CommandType Function -ErrorAction Ignore).Definition
  Gc        = [string](Get-Command -Name gc -ErrorAction Ignore).CommandType
  Mkcd      = [bool](Get-Command -Name mkcd -CommandType Function -ErrorAction Ignore)
  Up        = [bool](Get-Command -Name '..' -CommandType Function -ErrorAction Ignore)
  ManPager  = $env:MANPAGER
  Less      = $env:LESS
  RgConfig  = $env:RIPGREP_CONFIG_PATH
  Rg        = [bool](Get-Command -Name rg -CommandType Function -ErrorAction Ignore)
}
'@

  # Invoke-Child: a new pwsh reads the profile, then prints the probe as one line of JSON. The home folder and the
  # XDG folders are made up; every agent's mark is cleared unless -Environment sets it.
  function Invoke-Child {
    param([hashtable]$Environment = @{}, [switch]$BarePath, [string]$Probe = $Probe)
    $h = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-pester-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $h | Out-Null
    $set = @{
      HOME            = $h
      USERPROFILE     = $h
      XDG_CONFIG_HOME = Join-Path $h '.config'
      XDG_DATA_HOME   = Join-Path $h 'data'
      XDG_CACHE_HOME  = Join-Path $h 'cache'
      XDG_STATE_HOME  = Join-Path $h 'state'
    }
    foreach ($m in $Marks) { $set[$m] = $null }
    if ($BarePath) { $set['PATH'] = $Bare }
    foreach ($k in $Environment.Keys) { $set[$k] = $Environment[$k] }
    $saved = @{}
    foreach ($k in $set.Keys) {
      $saved[$k] = [System.Environment]::GetEnvironmentVariable($k)
      [System.Environment]::SetEnvironmentVariable($k, $set[$k])
    }
    $errFile = Join-Path $h 'stderr.txt'
    try {
      $command = ". '" + $ProfileFile.Replace("'", "''") + "'`n" + $Probe + $(if ($Probe -match 'ConvertTo-Json') { '' } else { ' | ConvertTo-Json -Compress' })
      $out = & $Pwsh -NoProfile -NonInteractive -Command $command 2> $errFile
      $code = $LASTEXITCODE
    } finally {
      foreach ($k in $saved.Keys) { [System.Environment]::SetEnvironmentVariable($k, $saved[$k]) }
    }
    $errText = ''                                # an if that casts an empty file's content to [string] gives $null
    if (Test-Path -LiteralPath $errFile) { $errText = "$(Get-Content -LiteralPath $errFile -Raw)" }
    Remove-Item -LiteralPath $h -Recurse -Force -ErrorAction Ignore
    [pscustomobject]@{
      Result = ($out | Select-Object -Last 1 | ConvertFrom-Json)
      Errors = $errText.Trim()
      Code   = $code
      Out    = (@($out | Select-Object -SkipLast 1) -join "`n")
    }
  }
}

Describe 'the PowerShell files' {
  It 'every PowerShell file of the repository parses' {
    $files = @(Get-ChildItem -Path ([System.IO.Path]::Combine($Repo, 'shell', 'powershell')), $PSScriptRoot -Filter '*.ps1') +
      @(Get-Item -LiteralPath ([System.IO.Path]::Combine($Repo, 'install', 'link.ps1')))
    $files.Count | Should -BeGreaterOrEqual 10
    foreach ($f in $files) {
      $errors = $null
      [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
      $errors | Should -BeNullOrEmpty -Because $f.Name
    }
  }
}

Describe 'the profile' {
  It "for a program (an agent's shell): the environment and the PATH, none of a person's names, and no error" {
    $r = Invoke-Child -Environment @{ CLAUDECODE = '1' }
    $r.Errors | Should -BeNullOrEmpty
    $r.Code | Should -Be 0
    $r.Result.Dotfiles | Should -Be $Repo
    $r.Result.Editor | Should -Be 'nvim'
    $r.Result.Person | Should -BeFalse
    $r.Result.Ga | Should -BeNullOrEmpty
    $r.Result.Mkcd | Should -BeFalse
    $r.Result.Gc | Should -Be 'Alias'      # PowerShell's own gc (Get-Content) is left alone
  }

  It 'for a person: the aliases and the functions, and DOTFILES_PERSON is removed so no child inherits it' {
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1' }
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Person | Should -BeTrue
    $r.Result.PersonEnv | Should -BeFalse
    $r.Result.Ga | Should -Match 'git'
    $r.Result.Ga | Should -Match 'add'
    $r.Result.Gc | Should -Be 'Function'   # git commit -m, as in the POSIX shells
    $r.Result.Mkcd | Should -BeTrue
    $r.Result.Up | Should -BeTrue
  }

  It "a program's session loses a person's exports it inherited (an agent started from a person's terminal); a person's has them" {
    $agent = Invoke-Child -Environment @{ CLAUDECODE = '1'; MANPAGER = 'inherited'; LESS = 'inherited'; RIPGREP_CONFIG_PATH = 'inherited' }
    $agent.Result.ManPager | Should -BeNullOrEmpty
    $agent.Result.Less | Should -BeNullOrEmpty
    $agent.Result.RgConfig | Should -BeNullOrEmpty
    $person = Invoke-Child -Environment @{ DOTFILES_PERSON = '1' }
    $person.Result.ManPager | Should -Be 'nvim +Man!'
    $person.Result.Less | Should -Match 'ignore-case'
  }

  It "ripgrep's file is never exported: a person's rg is a function that gives it for one call, where the file exists" {
    $h = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-pester-rg-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path ([System.IO.Path]::Combine($h, 'ripgrep')) -Force | Out-Null
    Set-Content -LiteralPath ([System.IO.Path]::Combine($h, 'ripgrep', 'config')) -Value '--smart-case'
    try {
      $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; XDG_CONFIG_HOME = $h }
      $r.Result.Rg | Should -BeTrue
      $r.Result.RgConfig | Should -BeNullOrEmpty
      (Invoke-Child -Environment @{ CLAUDECODE = '1'; XDG_CONFIG_HOME = $h }).Result.Rg | Should -BeFalse
    } finally { Remove-Item -LiteralPath $h -Recurse -Force -ErrorAction Ignore }
  }

  It 'DOTFILES_PERSON=0 makes a shell a program''s, even with no agent''s mark' {
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '0' }
    $r.Result.Person | Should -BeFalse
    $r.Result.Ga | Should -BeNullOrEmpty
  }

  It "with only the system's own folders on the PATH, every missing tool is skipped without a word" {
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1' } -BarePath
    $r.Errors | Should -BeNullOrEmpty
    $r.Code | Should -Be 0
    $r.Result.Person | Should -BeTrue
  }

  It 'the XDG folders are kept where the environment sets them' {
    $r = Invoke-Child -Environment @{ CLAUDECODE = '1' }
    $r.Result.XdgConfig | Should -Match 'dotfiles-pester-[0-9a-f]+[/\\]\.config$'
  }

  It "in a person's console, vi insert mode's Tab opens the completion menu and Shift+Tab completes backwards" -Skip:($IsWindows) {
    # keys.ps1 binds keys only with a console: the child runs under script(1), which gives it a terminal.
    $h = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-pester-keys-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $h | Out-Null
    $out = Join-Path $h 'keys.json'
    $command = "`$env:DOTFILES_PERSON = '1'; . '" + $ProfileFile.Replace("'", "''") + "'; " +
      "Get-PSReadLineKeyHandler -Bound | Where-Object { `$_.Key -eq 'Tab' -or `$_.Key -eq 'Shift+Tab' } | " +
      "Select-Object -Property Key, Function | ConvertTo-Json -Compress | Set-Content -LiteralPath '" + $out.Replace("'", "''") + "'"
    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($command))
    try {
      # script(1) gets an empty PIPE on stdin: macOS's script dies ("tcgetattr/ioctl: Operation not supported on
      # socket") when it inherits a socket, as an agent's shell has one.
      if ($IsMacOS) { '' | & script -q /dev/null $Pwsh -NoProfile -EncodedCommand $encoded | Out-Null }
      else { '' | & script -q -c "$Pwsh -NoProfile -EncodedCommand $encoded" /dev/null | Out-Null }
      $keys = @(Get-Content -LiteralPath $out -Raw | ConvertFrom-Json)
      ($keys | Where-Object Key -EQ 'Tab').Function | Should -Be 'MenuComplete'
      ($keys | Where-Object Key -EQ 'Shift+Tab').Function | Should -Be 'ViTabCompletePrevious'
    } finally { Remove-Item -LiteralPath $h -Recurse -Force -ErrorAction Ignore }
  }

  It "a program's session keeps local.ps1's exports but loses the aliases and functions it makes or changes; a person's keeps them" {
    $local = Join-Path $Repo 'local.ps1'
    if (Test-Path -LiteralPath $local) {
      Set-ItResult -Skipped -Because "this machine's own local.ps1 is here: not touched by the test"
      return
    }
    $probe = @'
[pscustomobject]@{
  FromLocal = $env:FROM_LOCAL
  Fn        = [bool](Get-Command -Name local-fn -CommandType Function -ErrorAction Ignore)
  Al        = [bool](Get-Alias -Name local-al -ErrorAction Ignore)
  Gc        = [string](Get-Alias -Name gc -ErrorAction Ignore).Definition
} | ConvertTo-Json -Compress
'@
    try {
      Set-Content -LiteralPath $local -Value @(
        "`$env:FROM_LOCAL = 'yes'"
        "function global:local-fn { 'from local' }"
        "Set-Alias -Name local-al -Value Get-Date -Scope Global"
        "Set-Alias -Name gc -Value Get-Date -Scope Global -Option AllScope -Force"
      )
      $agent = Invoke-Child -Environment @{ CLAUDECODE = '1' } -Probe $probe
      $agent.Errors | Should -BeNullOrEmpty
      $agent.Result.FromLocal | Should -Be 'yes'
      $agent.Result.Fn | Should -BeFalse
      $agent.Result.Al | Should -BeFalse
      $agent.Result.Gc | Should -Be 'Get-Content'      # PowerShell's own gc, put back
      $person = Invoke-Child -Environment @{ DOTFILES_PERSON = '1' } -Probe $probe
      $person.Result.FromLocal | Should -Be 'yes'
      $person.Result.Fn | Should -BeTrue
      $person.Result.Al | Should -BeTrue
    } finally {
      Remove-Item -LiteralPath $local -Force -ErrorAction Ignore
    }
  }

  It "a program's session puts back a function of the profile's that local.ps1 changes and one it removes; a person's keeps local.ps1's" {
    $local = Join-Path $Repo 'local.ps1'
    if (Test-Path -LiteralPath $local) { Set-ItResult -Skipped -Because "this machine's own local.ps1 is here: not touched by the test"; return }
    $probe = @'
[pscustomobject]@{
  AddPath = [string](Get-Command -Name Add-DotfilesPath -CommandType Function -ErrorAction Ignore).Definition
  HasInit = [bool](Get-Command -Name Get-DotfilesInit -CommandType Function -ErrorAction Ignore)
} | ConvertTo-Json -Compress
'@
    try {
      Set-Content -LiteralPath $local -Value @("function global:Add-DotfilesPath { 'changed by local' }", 'Remove-Item -Path Function:Get-DotfilesInit')
      $agent = Invoke-Child -Environment @{ CLAUDECODE = '1' } -Probe $probe
      $agent.Errors | Should -BeNullOrEmpty
      $agent.Result.AddPath | Should -Match 'PathSeparator'          # the profile's own definition, back
      $agent.Result.HasInit | Should -BeTrue
      $person = Invoke-Child -Environment @{ DOTFILES_PERSON = '1' } -Probe $probe
      $person.Result.AddPath | Should -Match 'changed by local'
      $person.Result.HasInit | Should -BeFalse
    } finally { Remove-Item -LiteralPath $local -Force -ErrorAction Ignore }
  }

  It "an item local.ps1 makes that cannot be taken away gives a program's session one warning naming it, never an error" {
    $local = Join-Path $Repo 'local.ps1'
    if (Test-Path -LiteralPath $local) { Set-ItResult -Skipped -Because "this machine's own local.ps1 is here: not touched by the test"; return }
    try {
      Set-Content -LiteralPath $local -Value "New-Item -Path Function: -Name local-const -Value { 'c' } -Options Constant | Out-Null"
      $agent = Invoke-Child -Environment @{ CLAUDECODE = '1' }
      $agent.Errors | Should -BeNullOrEmpty
      $agent.Out | Should -Match 'local-const'
      $agent.Code | Should -Be 0
    } finally { Remove-Item -LiteralPath $local -Force -ErrorAction Ignore }
  }

  It 'reads the untracked local.ps1 last, and git does not see it' {
    $local = Join-Path $Repo 'local.ps1'
    if (Test-Path -LiteralPath $local) {
      Set-ItResult -Skipped -Because "this machine's own local.ps1 is here: not touched by the test"
      return
    }
    try {
      Set-Content -LiteralPath $local -Value "`$env:FROM_LOCAL = 'yes'"
      $r = Invoke-Child -Environment @{ CLAUDECODE = '1' }
      $r.Result.FromLocal | Should -Be 'yes'
      if (Get-Command -Name git -CommandType Application -ErrorAction Ignore) {
        & git -C $Repo status --porcelain -- local.ps1 | Should -BeNullOrEmpty
      }
    } finally {
      Remove-Item -LiteralPath $local -Force -ErrorAction Ignore
    }
  }
}

# monioff: every screen to sleep at once. Stand-ins of pmset and xset write down what they were asked and touch no
# screen; no PATH here holds the system's own pmset or xset, and the child runs monioff only after the guard
# (Test-MoSafe) has read monioff's own definition and found the stand-in's way in it. Windows' own way is never run on
# Windows here; elsewhere its call goes to user32.dll, which macOS and Linux do not have.
Describe 'monioff' {
  BeforeAll {
    $Mo = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-monioff-' + [guid]::NewGuid().ToString('N'))
    $MoPmset = Join-Path $Mo 'pmset-bin'
    $MoXset = Join-Path $Mo 'xset-bin'
    $MoOutside = Join-Path $Mo 'outside-bin'
    $MoSystem = Join-Path $Mo 'system-bin'
    $MoWin = Join-Path $Mo 'win-bin'
    if ($IsWindows) {
      # Programs named pmset and xset on a Windows PATH, for the order test: read, never run.
      New-Item -ItemType Directory -Path $MoWin | Out-Null
      Set-Content -LiteralPath (Join-Path $MoWin 'pmset.cmd') -Value '@exit /b 0'
      Set-Content -LiteralPath (Join-Path $MoWin 'xset.cmd') -Value '@exit /b 0'
    } else {
      New-Item -ItemType Directory -Path $MoPmset, $MoXset, $MoOutside, $MoSystem | Out-Null
      Set-Content -LiteralPath (Join-Path $MoPmset 'pmset') -Value '#!/bin/sh', 'printf "pmset %s\n" "$*" >>"$HOME/monioff-got"'
      Set-Content -LiteralPath (Join-Path $MoXset 'xset') -Value '#!/bin/sh', 'printf "xset %s\n" "$*" >>"$HOME/monioff-got"'
      # A second stand-in, never on a PATH: it stands for a program a definition names by its full path.
      Set-Content -LiteralPath (Join-Path $MoOutside 'pmset') -Value '#!/bin/sh', 'printf "outside %s\n" "$*" >>"$HOME/monioff-outside"'
      & /bin/chmod 755 (Join-Path $MoPmset 'pmset') (Join-Path $MoXset 'xset') (Join-Path $MoOutside 'pmset')
      # The system's own programs without pmset and xset: links to every program of /usr/bin and /bin but those two.
      & /bin/sh -c 'ln -s /usr/bin/* "$1"/ 2>/dev/null; for f in /bin/*; do [ -e "$1/${f##*/}" ] || ln -s "$f" "$1/"; done; rm -f "$1/pmset" "$1/xset"' sh $MoSystem
    }
    $MoNone = "${MoSystem}:/usr/sbin:/sbin"
    # The guard, read by the child. Test-MoSafe <program> <stand-in> is true only when monioff is a function whose
    # whole body is the repository's one line for that program (its bare name through Get-DotfilesProgram, then plain
    # words) and that name resolves to the stand-in. A path, a second command or another way to start a program is
    # refused before anything runs.
    $MoGuard = @'
function Test-MoSafe([string]$Program, [string]$StandIn) {
  $f = Get-Command -Name monioff -CommandType Function -ErrorAction Ignore
  if (-not $f) { return $false }
  if ($f.Definition.Trim() -cnotmatch ('^& \(Get-DotfilesProgram ''' + $Program + '''\)\.Source( [a-z]+)+$')) { return $false }
  [string](Get-DotfilesProgram $Program).Source -eq $StandIn
}

'@
    # The probe: monioff only when the guard says its definition runs the stand-in named.
    $MoProbe = $MoGuard + @'
$ran = $false
if (Test-MoSafe 'PROGRAM' 'STANDIN') { monioff; $ran = $true }
[pscustomobject]@{
  Made = [bool](Get-Command -Name monioff -CommandType Function -ErrorAction Ignore)
  Ran  = $ran
  Got  = "$(Get-Content -LiteralPath (Join-Path $HOME 'monioff-got') -Raw -ErrorAction Ignore)".Trim()
  Xset = [string](Get-DotfilesProgram 'xset').Source
}
'@
  }
  AfterAll { Remove-Item -LiteralPath $Mo -Recurse -Force -ErrorAction Ignore }

  It "the run guard refuses a definition that leaves the stand-in (a full path, a second command, a program found another way) and accepts the repository's own" -Skip:$IsWindows {
    $probe = $MoGuard + @'
$verdicts = foreach ($body in @(
    "& 'OUTSIDE' displaysleepnow",
    "& (Get-DotfilesProgram 'pmset').Source displaysleepnow; & 'OUTSIDE' displaysleepnow",
    "& (Get-Command -Name pmset -CommandType Application).Source displaysleepnow",
    "& (Get-DotfilesProgram 'pmset').Source displaysleepnow")) {
  . ([scriptblock]::Create("function global:monioff {`n$body`n}"))
  if (Test-MoSafe 'pmset' 'STANDIN') { 'run' } else { 'refused' }
}
[pscustomobject]@{
  Verdicts = $verdicts -join ';'
  Outside  = Test-Path -LiteralPath (Join-Path $HOME 'monioff-outside')
}
'@
    $probe = $probe.Replace('OUTSIDE', (Join-Path $MoOutside 'pmset')).Replace('STANDIN', (Join-Path $MoPmset 'pmset'))
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; PATH = "${MoPmset}:$MoNone" } -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Verdicts | Should -Be 'refused;refused;refused;run'
    $r.Result.Outside | Should -BeFalse
  }

  It 'on macOS and Linux, where pmset is: asks pmset to put the screens to sleep now' -Skip:$IsWindows {
    $probe = $MoProbe.Replace('PROGRAM', 'pmset').Replace('STANDIN', (Join-Path $MoPmset 'pmset'))
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; PATH = "${MoPmset}:$MoNone" } -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Ran | Should -BeTrue
    $r.Result.Got | Should -Be 'pmset displaysleepnow'
  }

  It 'on macOS and Linux, where xset is and pmset is not: asks xset to force the screens off' -Skip:$IsWindows {
    $probe = $MoProbe.Replace('PROGRAM', 'xset').Replace('STANDIN', (Join-Path $MoXset 'xset'))
    $probe = $probe.Replace('$ran = $false', '$ran = $false; if (Get-Command -Name pmset -CommandType Application -ErrorAction Ignore) { throw "pmset is on this PATH" }')
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; PATH = "${MoXset}:$MoNone" } -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Ran | Should -BeTrue
    $r.Result.Got | Should -Be 'xset dpms force off'
  }

  It "on macOS, where both pmset and xset are (XQuartz): pmset, whatever the PATH's order" -Skip:$IsWindows {
    $probe = $MoProbe.Replace('PROGRAM', 'pmset').Replace('STANDIN', (Join-Path $MoPmset 'pmset'))
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; PATH = "${MoXset}:${MoPmset}:$MoNone" } -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Xset | Should -Be (Join-Path $MoXset 'xset')
    $r.Result.Ran | Should -BeTrue
    $r.Result.Got | Should -Be 'pmset displaysleepnow'
  }

  It 'on macOS and Linux, where neither pmset nor xset is: the name is not made' -Skip:$IsWindows {
    $probe = '[pscustomobject]@{ Made = [bool](Get-Command -Name monioff -ErrorAction Ignore); Mkcd = [bool](Get-Command -Name mkcd -CommandType Function -ErrorAction Ignore) }'
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; PATH = $MoNone } -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Mkcd | Should -BeTrue
    $r.Result.Made | Should -BeFalse
  }

  It "a program's session (an agent's) has no monioff, even where pmset is" -Skip:$IsWindows {
    $probe = '[pscustomobject]@{ Made = [bool](Get-Command -Name monioff -ErrorAction Ignore) }'
    $r = Invoke-Child -Environment @{ CLAUDECODE = '1'; PATH = "${MoPmset}:$MoNone" } -Probe $probe
    $r.Result.Made | Should -BeFalse
  }

  It "on Windows, Windows' own way comes before a pmset or xset on the PATH (read, never run)" {
    $probe = @'
$DOTFILES_WINDOWS = $true
. ([System.IO.Path]::Combine($env:DOTFILES, 'shell', 'powershell', 'functions.ps1'))
[pscustomobject]@{
  Pmset = [bool](Get-DotfilesProgram 'pmset')
  Xset  = [bool](Get-DotfilesProgram 'xset')
  Def   = [string](Get-Command -Name monioff -CommandType Function -ErrorAction Ignore).Definition
}
'@
    $path = if ($IsWindows) { $MoWin + [System.IO.Path]::PathSeparator + $Bare } else { "${MoPmset}:${MoXset}:$MoNone" }
    $r = Invoke-Child -Environment @{ DOTFILES_PERSON = '1'; PATH = $path } -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Pmset | Should -BeTrue
    $r.Result.Xset | Should -BeTrue
    $r.Result.Def | Should -Match 'PostMessage'
    $r.Result.Def | Should -Not -Match 'pmset|xset'
  }

  It "Windows' way: one WM_SYSCOMMAND SC_MONITORPOWER 2 to every top-level window, posted (never sent, so a window that does not answer cannot hang it)" {
    # On Windows the name is read and never run. Elsewhere the Windows way is read with $DOTFILES_WINDOWS set and run:
    # its type compiles and its call reaches user32.dll, which this system does not have, so no screen is touched.
    $probe = @'
$DOTFILES_WINDOWS = $true
. ([System.IO.Path]::Combine($env:DOTFILES, 'shell', 'powershell', 'functions.ps1'))
$inner = ''
$def = [string](Get-Command -Name monioff -CommandType Function -ErrorAction Ignore).Definition
# Run only Windows' own way, and only where it cannot reach a screen: no pmset or xset on this PATH, no user32.dll.
$safe = $def -match 'PostMessage' -and $def -notmatch 'pmset|xset' -and
  -not (Get-Command -Name pmset, xset -CommandType Application -ErrorAction Ignore)
if (-not $IsWindows -and $PSVersionTable.PSVersion.Major -ge 6 -and $safe) {
  try { monioff } catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $inner = $e.GetType().Name + ': ' + $e.Message + ' | ' + $e.StackTrace }
}
$t = 'DotfilesMonitor.User32' -as [type]
[pscustomobject]@{
  Def    = $def
  Params = if ($t) { @($t.GetMethod('PostMessage').GetParameters().ParameterType.Name) -join ',' } else { '' }
  Inner  = $inner
}
'@
    $environment = @{ DOTFILES_PERSON = '1' }
    if (-not $IsWindows) { $environment['PATH'] = $MoNone }
    $r = Invoke-Child -Environment $environment -Probe $probe
    $r.Errors | Should -BeNullOrEmpty
    $r.Result.Def | Should -Match 'PostMessage\(\[IntPtr\]0xFFFF, 0x0112, \[IntPtr\]0xF170, \[IntPtr\]2\)'
    $r.Result.Def | Should -Match 'DllImport\("user32\.dll"\)'
    $r.Result.Def | Should -Not -Match 'SendMessage'
    if (-not $IsWindows) {
      $r.Result.Params | Should -Be 'IntPtr,UInt32,IntPtr,IntPtr'
      # The call stopped while the library was looked for: .NET's own "not found", or PowerShell's resolver failing
      # first for a type made in memory (it has no folder to look in). Either way no library was loaded.
      $r.Result.Inner | Should -Match '(?s)^DllNotFoundException: .*user32|ResolveUnmanagedDll.*PostMessage'
    }
  }
}

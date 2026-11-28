# test/powershell/cache.Tests.ps1: path.ps1's start-code cache (Get-DotfilesInit) follows the PROGRAM, not only its
# date: a tool moved with its date kept (mv), or replaced by an older-dated copy elsewhere (a package manager's
# bottle), makes the cache again. A made-up tool prints its own path as PowerShell code; a NEW pwsh reads the profile
# as a program's shell (the cache is made for every shell) and runs that code from the cache.

BeforeAll {
  $Repo = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..'))
  $ProfileFile = [System.IO.Path]::Combine($Repo, 'shell', 'powershell', 'profile.ps1')
  $Pwsh = (Get-Process -Id $PID).Path
  $T = Join-Path ([System.IO.Path]::GetTempPath()) ('dotfiles-pester-cache-' + [guid]::NewGuid().ToString('N'))
  $H = Join-Path $T 'home'
  New-Item -ItemType Directory -Path $H | Out-Null

  # three places for the same tool: A; B an exact copy WITH A's date (as mv keeps it); C a copy a year older
  foreach ($d in 'A', 'B', 'C') { New-Item -ItemType Directory -Path (Join-Path $T $d) | Out-Null }
  $tool = @'
#!/bin/sh
printf '%s\n' "\$env:FAKE_FROM = '$0'"
'@
  $A = [System.IO.Path]::Combine($T, 'A', 'fake-tool')
  $B = [System.IO.Path]::Combine($T, 'B', 'fake-tool')
  $C = [System.IO.Path]::Combine($T, 'C', 'fake-tool')
  [System.IO.File]::WriteAllText($A, $tool.Replace("`r`n", "`n") + "`n")
  & chmod 755 $A
  Copy-Item -LiteralPath $A -Destination $B
  Copy-Item -LiteralPath $A -Destination $C
  (Get-Item -LiteralPath $B).LastWriteTimeUtc = (Get-Item -LiteralPath $A).LastWriteTimeUtc
  (Get-Item -LiteralPath $C).LastWriteTimeUtc = (Get-Item -LiteralPath $A).LastWriteTimeUtc.AddYears(-1)
  & chmod 755 $B $C

  # Invoke-Cache: a new pwsh, with only $Folder before the system's own folders on the PATH, asks the cache for the
  # tool's start code and runs it. Returns the path the code names and the cache files made for the tool.
  function Invoke-Cache([string]$Folder) {
    $set = @{ HOME = $H; USERPROFILE = $H; XDG_CACHE_HOME = (Join-Path $H 'cache'); CLAUDECODE = '1'
      DOTFILES_PERSON = $null; PATH = "$Folder" + [System.IO.Path]::PathSeparator + '/usr/bin:/bin' }
    $saved = @{}
    foreach ($k in $set.Keys) { $saved[$k] = [System.Environment]::GetEnvironmentVariable($k); [System.Environment]::SetEnvironmentVariable($k, $set[$k]) }
    try {
      $command = ". '" + $ProfileFile.Replace("'", "''") + "'`n" + @'
$file = Get-DotfilesInit -Name 'fake' -Program 'fake-tool' -Arguments @()
if ($file) { . $file }
[pscustomobject]@{
  From  = $env:FAKE_FROM
  Files = @(Get-ChildItem -LiteralPath (Join-Path $env:XDG_CACHE_HOME 'dotfiles') -Filter 'pwsh-fake*' | ForEach-Object Name)
  Key   = [string](Get-Content -LiteralPath $file -TotalCount 1)
} | ConvertTo-Json -Compress
'@
      $out = & $Pwsh -NoProfile -NonInteractive -Command $command 2>&1
    } finally {
      foreach ($k in $saved.Keys) { [System.Environment]::SetEnvironmentVariable($k, $saved[$k]) }
    }
    $out | Select-Object -Last 1 | ConvertFrom-Json
  }
}

AfterAll { Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction Ignore }

Describe "the start-code cache follows the program (macOS and Linux)" -Skip:($IsWindows) {
  It 'the first start writes ONE file whose first line is the key: the resolved path, the size, the date; a file of the older form goes' {
    $old = [System.IO.Path]::Combine($H, 'cache', 'dotfiles', 'pwsh-fake-639027192550000000-8720944.ps1')   # size and date in its name
    New-Item -ItemType Directory -Path (Split-Path -Parent $old) -Force | Out-Null
    Set-Content -LiteralPath $old -Value "`$env:FAKE_FROM = 'the older form'"
    $r = Invoke-Cache (Join-Path $T 'A')
    $r.Files | Should -Be @('pwsh-fake.ps1')
    $r.From | Should -Be $A
    $r.Files.Count | Should -Be 1
    $r.Key | Should -Be ('# dotfiles-cache-key: {0} {1} {2}' -f $A, (Get-Item -LiteralPath $A).Length,
      [System.DateTimeOffset]::new((Get-Item -LiteralPath $A).LastWriteTimeUtc).ToUnixTimeSeconds())
  }

  It 'the same file moved elsewhere with its date and size (as mv keeps them): the cache is made again' {
    $r = Invoke-Cache (Join-Path $T 'B')
    $r.From | Should -Be $B
    $r.Files.Count | Should -Be 1
  }

  It "an OLDER-dated copy elsewhere (a package manager's bottle): the cache is made again" {
    $r = Invoke-Cache (Join-Path $T 'C')
    $r.From | Should -Be $C
    $r.Files.Count | Should -Be 1
  }

  It 'back to the first place: the cache follows it back' {
    (Invoke-Cache (Join-Path $T 'A')).From | Should -Be $A
  }

  It 'the SAME path, a new size with the date kept (an upgrade in place): the cache is made again' {
    $when = (Get-Item -LiteralPath $A).LastWriteTimeUtc
    [System.IO.File]::AppendAllText($A, "# a longer copy`n")
    (Get-Item -LiteralPath $A).LastWriteTimeUtc = $when
    (Invoke-Cache (Join-Path $T 'A')).Key | Should -Be ('# dotfiles-cache-key: {0} {1} {2}' -f $A, (Get-Item -LiteralPath $A).Length,
      [System.DateTimeOffset]::new($when).ToUnixTimeSeconds())
  }

  It 'through a LINK (as /opt/homebrew/bin reaches its Cellar): the key names the file the link reaches, and re-pointing the link with its own date kept makes the cache again' {
    $L = Join-Path $T 'L'
    New-Item -ItemType Directory -Path $L -Force | Out-Null
    $link = Join-Path $L 'fake-tool'
    & ln -s $C $link
    $r = Invoke-Cache $L
    $r.From | Should -Be $link                                      # the program runs by the name found on the PATH
    $r.Key | Should -Match ('^# dotfiles-cache-key: ' + [regex]::Escape($C) + ' ')
    & touch -h -r $link (Join-Path $T 'link-time')                  # keep the link's own date
    & ln -sfn $B $link
    & touch -h -r (Join-Path $T 'link-time') $link
    (Invoke-Cache $L).Key | Should -Match ('^# dotfiles-cache-key: ' + [regex]::Escape($B) + ' ')
  }

  It 'the SAME path and size, another date (a copy put back from elsewhere): the cache is made again' {
    (Get-Item -LiteralPath $A).LastWriteTimeUtc = (Get-Item -LiteralPath $A).LastWriteTimeUtc.AddDays(-3)
    (Invoke-Cache (Join-Path $T 'A')).Key | Should -Be ('# dotfiles-cache-key: {0} {1} {2}' -f $A, (Get-Item -LiteralPath $A).Length,
      [System.DateTimeOffset]::new((Get-Item -LiteralPath $A).LastWriteTimeUtc).ToUnixTimeSeconds())
  }
}

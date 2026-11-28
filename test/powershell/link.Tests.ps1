# test/powershell/link.Tests.ps1: install/link.ps1 in MADE-UP home folders, laid out as Windows lays a home out
# (-Platform Windows: on macOS and Linux the same steps run with symbolic links). It runs from a copy of the
# repository, where Windows Terminal's two files are made up if the repository has none yet.

BeforeAll {
  $Repo = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..'))
  $Pwsh = (Get-Process -Id $PID).Path
  $Mark = "# made by the dotfiles' install/link: edit the repository, not this file"
  $Temp = [System.IO.Path]::GetTempPath()

  $Copy = Join-Path $Temp ('dotfiles-pester-repo-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $Copy | Out-Null
  Copy-Item -Path (Join-Path $Repo '*') -Destination $Copy -Recurse        # hidden entries (.git) are not copied
  $Copy = (Resolve-Path -LiteralPath $Copy).ProviderPath
  $wt = [System.IO.Path]::Combine($Copy, 'config', 'windows-terminal')
  New-Item -ItemType Directory -Path $wt -Force | Out-Null
  if (-not (Test-Path -LiteralPath (Join-Path $wt 'fragment.json'))) { Set-Content -LiteralPath (Join-Path $wt 'fragment.json') -Value '{ "profiles": [] }' }
  if (-not (Test-Path -LiteralPath (Join-Path $wt 'settings.json'))) { Set-Content -LiteralPath (Join-Path $wt 'settings.json') -Value '{ "defaultProfile": "made-up" }' }
  $Link = [System.IO.Path]::Combine($Copy, 'install', 'link.ps1')

  function New-Home {
    $h = Join-Path $Temp ('dotfiles-pester-home-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $h | Out-Null
    (Resolve-Path -LiteralPath $h).ProviderPath
  }
  function In-Home([string]$HomeDir, [string]$Relative) { [System.IO.Path]::Combine([string[]](@($HomeDir) + $Relative.Split('/'))) }   # [string[]]: else the parts are joined with spaces
  function Invoke-Link([string]$HomeDir, [string[]]$More = @()) {
    $out = & $Pwsh -NoProfile -NonInteractive -File $Link -HomeDir $HomeDir -Platform Windows @More 2>&1 | Out-String
    [pscustomobject]@{ Out = $out; Code = $LASTEXITCODE }
  }
  # Every folder, every file by its checksum and every link by its target, in one sorted list.
  function Get-Snapshot([string]$Root) {
    Get-ChildItem -LiteralPath $Root -Recurse -Force | Sort-Object -Property FullName | ForEach-Object {
      $rel = $_.FullName.Substring($Root.Length)
      if ($_.LinkType) { "L $rel -> $($_.LinkTarget)" }
      elseif ($_.PSIsContainer) { "D $rel" }
      else { "F $rel $((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash)" }
    }
  }
  $Pwsh7Profile = 'Documents/PowerShell/Microsoft.PowerShell_profile.ps1'
  $Pwsh5Profile = 'Documents/WindowsPowerShell/Microsoft.PowerShell_profile.ps1'
  $Fragment = 'AppData/Local/Microsoft/Windows Terminal/Fragments/dotfiles/dotfiles.json'
  $StoreSettings = 'AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json'
}

AfterAll {
  Remove-Item -LiteralPath $Copy -Recurse -Force -ErrorAction Ignore
}

Describe 'install/link.ps1: one home folder, through a check, a run, a second run and the way back' {
  BeforeAll {
    $H = New-Home
    New-Item -ItemType Directory -Path (In-Home $H 'Documents/PowerShell') | Out-Null
    Set-Content -LiteralPath (In-Home $H $Pwsh7Profile) -Value 'Write-Output "a line of his"'
    New-Item -ItemType Directory -Path (In-Home $H '.config/nvim') -Force | Out-Null
    Set-Content -LiteralPath (In-Home $H '.config/nvim/init.lua') -Value '-- his old editor'
    $Before = Get-Snapshot $H
  }
  AfterAll { Remove-Item -LiteralPath $H -Recurse -Force -ErrorAction Ignore }

  It '-Check says what it would do and changes nothing' {
    $r = Invoke-Link $H '-Check'
    $r.Code | Should -Be 0
    $r.Out | Should -Match 'WOULD  write ~[/\\]Documents[/\\]PowerShell[/\\]Microsoft\.PowerShell_profile\.ps1'
    $r.Out | Should -Match 'Nothing was changed'
    (Get-Snapshot $H) -join "`n" | Should -Be ($Before -join "`n")
  }

  It "a run writes both profiles as two-line stubs that read the repository's profile, with install/link's mark" {
    $r = Invoke-Link $H
    $r.Code | Should -Be 0
    foreach ($p in $Pwsh7Profile, $Pwsh5Profile) {
      $lines = @(Get-Content -LiteralPath (In-Home $H $p))
      $lines.Count | Should -Be 2 -Because $p
      $lines[0] | Should -Be $Mark
      $lines[1] | Should -Be (". '" + [System.IO.Path]::Combine($Copy, 'shell', 'powershell', 'profile.ps1') + "'")
    }
  }

  It 'what was in the way (his profile, his editor folder) is moved aside, never deleted' {
    $aside = @(Get-ChildItem -LiteralPath (In-Home $H 'Documents/PowerShell') -Filter 'Microsoft.PowerShell_profile.ps1.before-dotfiles-*')
    $aside.Count | Should -Be 1
    Get-Content -LiteralPath $aside[0].FullName | Should -Be 'Write-Output "a line of his"'
    $oldNvim = @(Get-ChildItem -LiteralPath (In-Home $H '.config') -Filter 'nvim.before-dotfiles-*')
    Get-Content -LiteralPath (Join-Path $oldNvim[0].FullName 'init.lua') | Should -Be '-- his old editor'
  }

  It "the configuration folders are links into the repository, and Windows Terminal's fragment is in its own folder" {
    foreach ($name in 'nvim', 'git', 'lazygit', 'less') {
      (Get-Item -LiteralPath (In-Home $H ".config/$name") -Force).LinkTarget | Should -Be ([System.IO.Path]::Combine($Copy, 'config', $name))
    }
    (Get-Item -LiteralPath (In-Home $H '.config/starship.toml') -Force).LinkTarget | Should -Be ([System.IO.Path]::Combine($Copy, 'config', 'starship.toml'))
    (Get-Item -LiteralPath (In-Home $H $Fragment) -Force).LinkTarget | Should -Be ([System.IO.Path]::Combine($Copy, 'config', 'windows-terminal', 'fragment.json'))
  }

  It "Windows Terminal's own settings are not touched without -TerminalSettings, and the run says how to have them" {
    Test-Path -LiteralPath (In-Home $H $StoreSettings) | Should -BeFalse
    $r = Invoke-Link $H '-Check'
    $r.Out | Should -Match '-TerminalSettings'
  }

  It 'the run wrote its steps down under the local state folder' {
    $records = @(Get-ChildItem -LiteralPath (In-Home $H 'AppData/Local/dotfiles') -Filter 'link-*.tsv')
    $records.Count | Should -Be 1
    (Get-Content -LiteralPath $records[0].FullName) -match "^moved`t" | Should -Not -BeNullOrEmpty
  }

  It 'a second run changes nothing and writes no second record' {
    $r = Invoke-Link $H
    $r.Out | Should -Match 'SUMMARY: 0 change'
    @(Get-ChildItem -LiteralPath (In-Home $H 'AppData/Local/dotfiles') -Filter 'link-*.tsv').Count | Should -Be 1
  }

  It '-Undo -Check says what it would reverse and changes nothing' {
    $now = Get-Snapshot $H
    $r = Invoke-Link $H '-Undo', '-Check'
    $r.Out | Should -Match 'WOULD  remove the stub ~[/\\]Documents[/\\]PowerShell[/\\]Microsoft\.PowerShell_profile\.ps1'
    $r.Out | Should -Match 'WOULD  put ~[/\\]Documents[/\\]PowerShell[/\\]Microsoft\.PowerShell_profile\.ps1 back'
    (Get-Snapshot $H) -join "`n" | Should -Be ($now -join "`n")
  }

  It '-Undo puts the home folder back as it was, byte for byte and link for link' {
    $r = Invoke-Link $H '-Undo'
    $r.Code | Should -Be 0
    $r.Out | Should -Match 'SUMMARY: 1 run\(s\) reversed'
    (Get-Snapshot $H) -join "`n" | Should -Be ($Before -join "`n")
  }

  It 'an -Undo with no run recorded says so and changes nothing' {
    $r = Invoke-Link $H '-Undo'
    $r.Out | Should -Match 'nothing to undo'
    (Get-Snapshot $H) -join "`n" | Should -Be ($Before -join "`n")
  }
}

Describe "install/link.ps1: Windows Terminal's own settings, a one-time copy" {
  It 'with -TerminalSettings its settings.json is COPIED from the repository, never linked, and his own file is moved aside; -Undo puts his back' {
    $H = New-Home
    try {
      $s = In-Home $H $StoreSettings
      New-Item -ItemType Directory -Path (Split-Path -Parent $s) -Force | Out-Null
      Set-Content -LiteralPath $s -Value '{ "his": true }'
      $before = Get-Snapshot $H
      $r = Invoke-Link $H '-TerminalSettings'
      $r.Code | Should -Be 0
      $item = Get-Item -LiteralPath $s -Force
      $item.LinkType | Should -BeNullOrEmpty
      (Get-FileHash -LiteralPath $s).Hash | Should -Be (Get-FileHash -LiteralPath ([System.IO.Path]::Combine($Copy, 'config', 'windows-terminal', 'settings.json'))).Hash
      @(Get-ChildItem -LiteralPath (Split-Path -Parent $s) -Filter 'settings.json.before-dotfiles-*').Count | Should -Be 1
      $again = Invoke-Link $H '-TerminalSettings'
      $again.Out | Should -Match 'SUMMARY: 0 change'
      Invoke-Link $H '-Undo' | Out-Null
      (Get-Snapshot $H) -join "`n" | Should -Be ($before -join "`n")
    } finally {
      Remove-Item -LiteralPath $H -Recurse -Force -ErrorAction Ignore
    }
  }

  It 'a copy he has changed since is never removed by -Undo: it is moved beside' {
    $H = New-Home
    try {
      $s = In-Home $H $StoreSettings
      New-Item -ItemType Directory -Path (Split-Path -Parent $s) -Force | Out-Null
      Invoke-Link $H '-TerminalSettings' | Out-Null
      Add-Content -LiteralPath $s -Value ' '
      $r = Invoke-Link $H '-Undo'
      $r.Code | Should -Be 0
      Test-Path -LiteralPath $s | Should -BeFalse
      @(Get-ChildItem -LiteralPath (Split-Path -Parent $s) -Filter 'settings.json.after-dotfiles-*').Count | Should -Be 1
    } finally {
      Remove-Item -LiteralPath $H -Recurse -Force -ErrorAction Ignore
    }
  }
}

Describe 'install/link.ps1: an -Undo that fails half way' {
  It 'keeps its record, says FAILED and exits 1; run again once the cause is gone, it finishes' -Skip:($IsWindows) {
    $H = New-Home
    try {
      $before = Get-Snapshot $H
      Invoke-Link $H | Out-Null
      $folder = In-Home $H 'Documents/PowerShell'
      & chmod 555 $folder
      $r = Invoke-Link $H '-Undo'
      $r.Code | Should -Be 1
      $r.Out | Should -Match 'FAILED'
      @(Get-ChildItem -LiteralPath (In-Home $H 'AppData/Local/dotfiles') -Filter 'link-*.tsv').Count | Should -Be 1
      & chmod 755 $folder
      $again = Invoke-Link $H '-Undo'
      $again.Code | Should -Be 0
      (Get-Snapshot $H) -join "`n" | Should -Be ($before -join "`n")
    } finally {
      & chmod -R u+w $H 2>$null
      Remove-Item -LiteralPath $H -Recurse -Force -ErrorAction Ignore
    }
  }
}

Describe 'install/link.ps1 on macOS and Linux' {
  It 'refuses the real home folder there (install/link does it) and changes nothing' -Skip:($IsWindows) {
    $out = & $Pwsh -NoProfile -NonInteractive -File $Link -Check 2>&1 | Out-String
    $LASTEXITCODE | Should -Be 2
    $out | Should -Match 'install/link'
  }
}

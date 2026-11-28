# test/powershell/run.ps1: runs every Pester test of this folder (Pester 5 or later) and exits 0 only if all passed.
#   pwsh -NoProfile -File test/powershell/run.ps1
# test/run.sh calls it where pwsh and Pester are installed; the hosted run calls it on Windows, macOS and Linux.
# Like test/run.sh, the tests work in MADE-UP home folders: nothing of the real home folder is read or changed.
$ErrorActionPreference = 'Stop'
Import-Module -Name Pester -MinimumVersion 5.0.0
$config = New-PesterConfiguration
$config.Run.Path = $PSScriptRoot
$config.Run.Exit = $true
$config.Output.Verbosity = 'Detailed'
Invoke-Pester -Configuration $config

# shell/powershell/aliases.ps1: for a person. The POSIX shells' aliases by name (shell/shared/aliases.sh and
# git.sh, bash's and zsh's own): test/cases/p2-editor-powershell.sh holds every POSIX name here, in functions.ps1 or
# in parity-exceptions.tsv. A PowerShell alias takes no arguments, so each name is a small function that runs its
# command with the words typed after it, calling the PROGRAM of that name (never one of PowerShell's own aliases).
#
#   Name   the name typed
#   Run    the command; a list is tried in order and the first whose program exists is taken
#   Need   a program that must exist for the name to be made (a replacement such as lsd, bat, trash)
#   Unless a program whose presence means the name is not needed (Debian's batcat and fdfind stand-ins)
#   Code   PowerShell's own words, in place of Run
# An entry with neither Need nor a list in Run is made always, as the POSIX shells make it. A name PowerShell already
# uses for one of its own aliases (gc, gl, gp, gps, ni) is taken over in a person's shell, as in the POSIX shells.
$dotfilesAliases = @(
  # Core: the program of that name, asking before writing over and saying what it did (macOS and Linux have these
  # programs; Windows keeps PowerShell's own mv, ln, mkdir, cp)
  @{ Name = 'mv'; Run = @('mv -iv') }
  @{ Name = 'ln'; Run = @('ln -iv') }
  @{ Name = 'mkdir'; Run = @('mkdir -p') }
  @{ Name = 'cp'; Run = @('cp -iv') }
  @{ Name = 'grep'; Run = @('grep --color=auto') }
  @{ Name = 'du'; Run = @('du -d 1 --si') }               # the sizes one level down
  @{ Name = 'df'; Run = @('df -a --si') }
  @{ Name = '..'; Code = 'Set-Location -Path ..' }
  @{ Name = '...'; Code = 'Set-Location -Path ../..' }
  @{ Name = '....'; Code = 'Set-Location -Path ../../..' }

  # Short names
  @{ Name = 'v'; Code = '& $env:EDITOR @args' }           # read when used, so it never holds an empty editor
  @{ Name = 'pn'; Run = 'pnpm'; Need = 'pnpm' }
  @{ Name = 'px'; Run = 'pnpx'; Need = 'pnpm' }
  @{ Name = 'week'; Code = 'Get-Date -UFormat %V' }        # the ISO week
  @{ Name = 'stamp'; Code = 'Get-Date -Format yyyyMMdd-HHmmss' }   # a time stamp for a file name
  @{ Name = 'myip'; Run = @('curl -fsS https://ifconfig.me/ip') }  # this network's public address (asks a public service)

  # git (shell/shared/git.sh)
  @{ Name = 'g'; Run = 'git' }
  @{ Name = 'ga'; Run = 'git add' }
  @{ Name = 'gd'; Run = 'git diff' }
  @{ Name = 'gds'; Run = 'git diff --staged' }
  @{ Name = 'gst'; Run = 'git status' }
  @{ Name = 'gb'; Run = 'git branch' }
  @{ Name = 'gsw'; Run = 'git switch' }
  @{ Name = 'gswc'; Run = 'git switch -c' }
  @{ Name = 'grs'; Run = 'git restore --staged' }         # takes a file out of the next commit; the work on disk stays
  @{ Name = 'gc'; Run = 'git commit -m' }
  @{ Name = 'gca'; Run = 'git commit --amend -m' }
  @{ Name = 'gac'; Code = 'git add .; if ($LASTEXITCODE -eq 0) { git commit -m @args }' }
  @{ Name = 'gt'; Run = 'git stash' }
  @{ Name = 'gp'; Run = 'git stash pop' }
  @{ Name = 'gps'; Run = 'git push origin' }
  @{ Name = 'gpl'; Run = 'git pull origin' }
  @{ Name = 'gf'; Run = 'git fetch' }
  @{ Name = 'gfa'; Run = 'git fetch --all' }              # every remote (a plain fetch takes the upstream only)
  @{ Name = 'gl'; Run = 'git log --oneline' }
  @{ Name = 'glg'; Run = 'git log --graph --oneline --decorate' }
  @{ Name = 'gundo'; Run = 'git reset --soft HEAD~1' }    # the last commit undone; its changes stay staged

  # lsd for ls, where it is installed; else the system's ls (macOS and Linux)
  @{ Name = 'ls'; Run = 'lsd'; Need = 'lsd' }
  @{ Name = 'lt'; Run = 'lsd --tree'; Need = 'lsd' }
  @{ Name = 'll'; Run = @('lsd -l', 'ls -l') }
  @{ Name = 'la'; Run = @('lsd -a', 'ls -a') }
  @{ Name = 'lla'; Run = @('lsd -la', 'ls -la') }

  # pm2, where it is installed
  @{ Name = 'pg'; Run = 'pm2 log'; Need = 'pm2' }
  @{ Name = 'pl'; Run = 'pm2 list'; Need = 'pm2' }
  @{ Name = 'pd'; Run = 'pm2 delete'; Need = 'pm2' }
  @{ Name = 'pr'; Run = 'pm2 restart'; Need = 'pm2' }

  # npm
  @{ Name = 'ns'; Run = 'npm start' }
  @{ Name = 'ni'; Run = 'npm install' }
  @{ Name = 'nd'; Run = 'npm run dev' }
  @{ Name = 'nt'; Run = 'npm run test' }
  @{ Name = 'nb'; Run = 'npm run build' }
  @{ Name = 'ne'; Run = 'npm run deploy' }

  # bat for cat, with no pager when it stands in for cat (Debian installs it as batcat, and fd as fdfind)
  @{ Name = 'cat'; Run = @('bat --paging=never --style=plain', 'batcat --paging=never --style=plain') }
  @{ Name = 'bat'; Run = 'batcat'; Need = 'batcat'; Unless = 'bat' }
  @{ Name = 'fd'; Run = 'fdfind'; Need = 'fdfind'; Unless = 'fd' }

  # bash's own short names
  @{ Name = 'ex'; Code = 'exit' }
  @{ Name = 'cl'; Code = 'Clear-Host' }
  @{ Name = 'mk'; Code = 'New-Item -ItemType Directory -Force -Path $args | Out-Null' }
)

# A program by name (never a function or an alias of that name), found when the name is used.
function global:Get-DotfilesProgram([string]$Name) {
  Get-Command -Name $Name -CommandType Application -TotalCount 1 -ErrorAction Ignore | Select-Object -First 1
}

foreach ($dotfilesAlias in $dotfilesAliases) {
  $dotfilesCode = $dotfilesAlias.Code
  if (-not $dotfilesCode) {
    if ($dotfilesAlias.Need -and -not (Get-DotfilesProgram $dotfilesAlias.Need)) { continue }
    if ($dotfilesAlias.Unless -and (Get-DotfilesProgram $dotfilesAlias.Unless)) { continue }
    $dotfilesRun = $null
    $dotfilesChoices = @($dotfilesAlias.Run)
    if ($dotfilesChoices.Count -eq 1 -and $dotfilesAlias.Run -is [string]) {
      $dotfilesRun = $dotfilesAlias.Run                          # made always, as the POSIX shells make it
    } else {
      foreach ($dotfilesChoice in $dotfilesChoices) {
        if (Get-DotfilesProgram ($dotfilesChoice -split ' ', 2)[0]) { $dotfilesRun = $dotfilesChoice; break }
      }
    }
    if (-not $dotfilesRun) { continue }
    $dotfilesWords = $dotfilesRun -split ' ', 2
    $dotfilesCode = "& (Get-DotfilesProgram '$($dotfilesWords[0])').Source"
    if ($dotfilesWords.Count -gt 1) { $dotfilesCode += ' ' + $dotfilesWords[1] }
    $dotfilesCode += ' @args'
  }
  # PowerShell's own alias of that name goes first (an alias wins over a function). Get-Alias asks for the exact
  # name, so a name such as .. is never read as a path.
  if (Get-Alias -Name $dotfilesAlias.Name -ErrorAction Ignore) {
    Remove-Item -LiteralPath "Alias:$($dotfilesAlias.Name)" -Force
  }
  . ([scriptblock]::Create("function global:$($dotfilesAlias.Name) {`n$dotfilesCode`n}"))
}
Remove-Variable -Name dotfilesAliases, dotfilesAlias, dotfilesCode, dotfilesRun, dotfilesChoices, dotfilesChoice, dotfilesWords -ErrorAction Ignore

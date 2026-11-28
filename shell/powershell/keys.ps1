# shell/powershell/keys.ps1: for a person. PSReadLine's keys, as shell/zsh/keys.zsh sets zsh's: vi mode; in insert
# mode the few emacs keys everyone types; the history searched by what is already typed; the line in the editor; the
# cursor a beam in insert mode and a block in normal mode; predictions from the history as you type. Read before
# tools.ps1, because setting vi mode resets every key and the tools (fzf's, atuin's) add theirs after it.
# zsh's surround and text objects (cs, ds, ys, ci") have no PSReadLine function: they are zsh's only.
if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }   # no line editor without a console
if (-not (Get-Module -Name PSReadLine)) { Import-Module -Name PSReadLine -ErrorAction Ignore }
if (-not (Get-Module -Name PSReadLine)) { return }

try {
  Set-PSReadLineOption -EditMode Vi -HistoryNoDuplicates -HistorySearchCursorMovesToEnd

  # The cursor tells the mode (PowerShell 7; Windows PowerShell 5.1 has no handler for it).
  if ($PSVersionTable.PSVersion.Major -ge 7) {
    Set-PSReadLineOption -ViModeIndicator Script -ViModeChangeHandler {
      if ($args[0] -eq 'Command') { [Console]::Write("$([char]27)[2 q") } else { [Console]::Write("$([char]27)[6 q") }
    }
    [Console]::Write("$([char]27)[6 q")      # a new line starts in insert mode
  }

  # Predictions from the history, shown in the line (PSReadLine 2.2 and later; pwsh 7.4 has it).
  $dotfilesReadLine = (Get-Module -Name PSReadLine).Version
  if ($dotfilesReadLine -ge [version]'2.2.0') {
    Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView
  } elseif ($dotfilesReadLine -ge [version]'2.1.0') {
    Set-PSReadLineOption -PredictionSource History
  }
  Remove-Variable -Name dotfilesReadLine

  # Insert mode: line start and end, delete to the end, the history by what is already typed.
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+a' -Function BeginningOfLine
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+e' -Function EndOfLine
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+k' -Function KillLine
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+p' -Function HistorySearchBackward
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+n' -Function HistorySearchForward
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'UpArrow' -Function HistorySearchBackward
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'DownArrow' -Function HistorySearchForward
  Set-PSReadLineKeyHandler -ViMode Command -Chord 'k' -Function HistorySearchBackward
  Set-PSReadLineKeyHandler -ViMode Command -Chord 'j' -Function HistorySearchForward

  # The line in the editor: ctrl-x ctrl-e in both modes.
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Ctrl+x,Ctrl+e' -Function ViEditVisually
  Set-PSReadLineKeyHandler -ViMode Command -Chord 'Ctrl+x,Ctrl+e' -Function ViEditVisually

  # Completion, forward and back, as the POSIX shells have it: Tab opens the menu of completions (MenuComplete; in
  # that menu Tab and the arrows move on, Shift+Tab moves back), and Shift+Tab outside it completes backwards
  # (ViTabCompletePrevious: TabCompletePrevious, ending the edit group first so undo stays whole). Where this
  # PSReadLine has no MenuComplete, Tab keeps vi insert mode's own ViTabCompleteNext.
  if ([Microsoft.PowerShell.PSConsoleReadLine].GetMethod('MenuComplete')) {
    Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Tab' -Function MenuComplete
  }
  Set-PSReadLineKeyHandler -ViMode Insert -Chord 'Shift+Tab' -Function ViTabCompletePrevious
} catch {
  Write-Warning "keys.ps1: $($_.Exception.Message)"
}

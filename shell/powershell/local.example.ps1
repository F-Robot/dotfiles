# shell/powershell/local.example.ps1: what PowerShell's ONE untracked file may hold. Copy it to
# <the repository>/local.ps1 and fill it in on each machine. local.ps1 is named in .gitignore: git never sees it.
# The profile reads it last, for a person and a program alike, so a line here wins over the shared files. Keep it
# readable by you alone (on macOS and Linux: chmod 600 local.ps1).
#
# Tokens and keys (never in a tracked file):
#   $env:SOME_SERVICE_TOKEN = '...'
#
# Who you are, for `npm init`:
#   $env:NPM_CONFIG_INIT_AUTHOR_NAME = '...'
#   $env:NPM_CONFIG_INIT_AUTHOR_EMAIL = '...'
#   $env:NPM_CONFIG_INIT_AUTHOR_URL = '...'
#
# Lines that name a path of this machine only (an application's inner folder):
#   function global:some-tool { & 'C:\Program Files\Some\some-tool.exe' @args }
#
# git's name and email are not here: they live in config/git/local.gitconfig, untracked too.

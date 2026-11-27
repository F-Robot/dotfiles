# shell/local.example.sh: what the ONE untracked file may hold. Copy it to <the repository>/local.sh and fill it
# in on each machine. local.sh is named in .gitignore: git never sees it. Both shells read it last, so a line
# here wins over the shared files. Keep it readable by you alone: chmod 600 local.sh
#
# Tokens and keys (never in a tracked file):
#   export SOME_SERVICE_TOKEN='...'
#
# Who you are, for `npm init`:
#   export NPM_CONFIG_INIT_AUTHOR_NAME='...'
#   export NPM_CONFIG_INIT_AUTHOR_EMAIL='...'
#   export NPM_CONFIG_INIT_AUTHOR_URL='...'
#
# Lines that name a path of this machine only (an application's inner folder, one plugin's version):
#   alias some-tool='/Applications/Some.app/Contents/MacOS/some-tool'
#
# git's name and email are not here: they live in config/git/local.gitconfig, untracked too.

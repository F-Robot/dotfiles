#!/usr/bin/env bash
# test/bare.sh: test/run.sh as a bare machine runs it, as the hosted runners do: no Homebrew, nothing under /usr/local,
# no kitty, PATH=/usr/bin:/bin, a made-up home (so no git identity and none of this machine's settings), and stdin
# from /dev/null. A check that passes here only because this machine has a tool, or reads its real Homebrew, fails.
#
#   bash test/bare.sh        exits with test/run.sh's status
#
# macOS: the tools are hidden with the system's sandbox-exec (still shipped, though Apple calls it deprecated); where
# it is missing, this says so and stops. Linux: run.sh runs with the bare PATH and home only (a container or a fresh
# runner is the bare machine there).
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
H="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-bare.XXXXXX")" || exit 2
trap 'rm -rf "${H:?}"' EXIT
case "$(uname -s)" in
  Darwin)
    if ! command -v sandbox-exec >/dev/null 2>&1; then echo "test/bare.sh: no sandbox-exec on this Mac: cannot hide the tools"; exit 2; fi
    sandbox-exec -p '(version 1)(allow default)(deny file-read* (subpath "/opt/homebrew") (subpath "/usr/local") (subpath "/Applications/kitty.app"))' \
      env -i HOME="$H" PATH=/usr/bin:/bin TMPDIR="${TMPDIR:-/tmp}" /bin/bash "$REPO/test/run.sh" </dev/null ;;
  *)
    env -i HOME="$H" PATH=/usr/bin:/bin TMPDIR="${TMPDIR:-/tmp}" bash "$REPO/test/run.sh" </dev/null ;;
esac

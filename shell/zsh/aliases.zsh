# shell/zsh/aliases.zsh: aliases written in zsh's own words, which bash cannot read.

# A new UUID, in small letters, straight to the clipboard (macOS).
if has_cmd pbcopy; then
  alias uuidgen='print -n ${$(command uuidgen):l} | pbcopy'
fi

# shell/zsh/keys.zsh: zsh's keys, for a person. Vi mode is on (options.zsh): insert mode gets the few emacs keys
# everyone types, normal mode gets surround and text objects, and the cursor shows the mode. Read before tools.sh,
# so the prompt's own vi hook wraps the cursor's (starship keeps an existing hook and calls it first).

autoload -Uz edit-command-line up-line-or-beginning-search down-line-or-beginning-search
zle -N edit-command-line
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

# Insert mode: the line's start and end, kill to its end, the history by what is already typed.
bindkey -M viins '^A' beginning-of-line '^E' end-of-line '^K' kill-line
bindkey -M viins '^P' up-line-or-beginning-search '^N' down-line-or-beginning-search
bindkey -M viins '^[[A' up-line-or-beginning-search '^[OA' up-line-or-beginning-search
bindkey -M viins '^[[B' down-line-or-beginning-search '^[OB' down-line-or-beginning-search
bindkey -M vicmd 'k' up-line-or-beginning-search 'j' down-line-or-beginning-search

# Shift+tab (the terminal sends ESC [ Z): in the completion menu, back one choice; at the prompt, the menu from its
# last choice. The menu's keymap comes with zsh/complist, loaded here because completion.zsh is read after this file.
zmodload zsh/complist
bindkey -M menuselect '^[[Z' reverse-menu-complete
bindkey -M viins '^[[Z' reverse-menu-complete

# The line in the editor: ctrl-x ctrl-e in both modes. `v` stays visual mode (the clipboard plugin's `y` needs
# it). No alt-key in insert mode: ESC would wait for a second key before normal mode.
bindkey -M viins '^X^E' edit-command-line
bindkey -M vicmd '^X^E' edit-command-line

# Surround and text objects: zsh's own functions, bound as its manual shows (section "ZLE Functions").
# KEYTIMEOUT stays at its 10 (options.zsh): cs, ds and ys share their first key with c, d and y.
autoload -Uz surround select-bracketed select-quoted
zle -N delete-surround surround
zle -N add-surround surround
zle -N change-surround surround
bindkey -M vicmd 'cs' change-surround 'ds' delete-surround 'ys' add-surround
bindkey -M visual 'S' add-surround
zle -N select-bracketed
zle -N select-quoted
for _km in viopp visual; do
  for _c in {a,i}${(s..)^:-'()[]{}<>bB'}; do
    bindkey -M $_km -- $_c select-bracketed
  done
  for _c in {a,i}{\',\",\`}; do
    bindkey -M $_km -- $_c select-quoted
  done
done
unset _km _c

# The cursor tells the mode: a beam in insert mode, a block in normal mode.
_dots_cursor() {
  if [[ $KEYMAP == vicmd ]]; then
    print -n '\e[2 q'
  else
    print -n '\e[6 q'
  fi
}
zle-keymap-select() { _dots_cursor; }
zle-line-init() { _dots_cursor; }
zle -N zle-keymap-select
zle -N zle-line-init

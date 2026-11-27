# Dotfiles

One repository for the shell (zsh and bash), the terminal (kitty), the editor (neovim), git, and the launcher that
opens a team of sessions in one kitty window. It works from wherever it is cloned: no file in it names a path of
one machine, a person or a secret.

```
shell/shared/   env.sh  path.sh  aliases.sh  functions.sh  tools.sh      read by BOTH shells
shell/zsh/      zshrc (the root file)  zshenv  options  history  completion  plugins  aliases
shell/bash/     bashrc (the root file)  options  history  completion  aliases
shell/local.example.sh      what the one untracked file, local.sh, may hold
config/         kitty/  nvim/  git/  lazygit/  less/  starship.toml
deps/           list.tsv (the ONE list)  dependencies-macos.zsh  dependencies-debian.bash
install/        link  terminal-and-editor  zsh-plugins.tsv
bin/            team (the session launcher)
examples/       team templates
test/           run.sh
```

## How the shell is put together

Each shell has ONE root file. It reads the shared files first, then its own, then `local.sh`:

| | zsh (`shell/zsh/zshrc`) | bash (`shell/bash/bashrc`) |
|---|---|---|
| shared, the same text for both | `env.sh` (exports), `path.sh` (the PATH), `aliases.sh`, `functions.sh`, `tools.sh` (the prompt, fzf, nvm, bun) | the same five files |
| its own | options, history, completion, the four plugins, one alias in zsh's own words | options, history, completion, four short aliases bash always had |
| last | `local.sh` | `local.sh` |

The home folder's `.zshrc`, `.zshenv`, `.bashrc`, `.bash_profile` and `.profile` are two-line stubs that read these
files. `install/link` writes them. A tool that is not installed is skipped without a word, so the same files start
clean on a bare machine and on a full one.

`local.sh` (at the repository's top, named in `.gitignore`) is the only place for a token, your name for `npm init`,
or a line that names a path of one machine. git's name and email live in `config/git/local.gitconfig`, untracked too.

## A new Mac, from zero

Type each line in the Terminal app. Where a step asks for your password or a licence, it is asking you: nothing is
answered for you.

1. Apple's command line tools (they bring git). A window opens: click Install and wait.

   ```
   xcode-select --install
   ```

2. This repository. Its address is on its GitHub page, under the green Code button.

   ```
   git clone <the repository's address> ~/.dotfiles
   ```

3. See what the machine lacks, then install it (Homebrew first, by its own installer).

   ```
   ~/.dotfiles/deps/dependencies-macos.zsh --check
   ~/.dotfiles/deps/dependencies-macos.zsh
   ```

4. The terminal, the editor and the font, and every link and stub.

   ```
   ~/.dotfiles/install/terminal-and-editor
   ```

5. This machine's own lines.

   ```
   cp ~/.dotfiles/shell/local.example.sh ~/.dotfiles/local.sh
   chmod 600 ~/.dotfiles/local.sh
   git config --file ~/.dotfiles/config/git/local.gitconfig user.name "Your Name"
   git config --file ~/.dotfiles/config/git/local.gitconfig user.email "you@your-mail"
   ```

   Then open `~/.dotfiles/local.sh` and put your tokens there.

6. Open kitty. Open `nvim` once and wait: it fetches its plugins and its tools by itself.

7. Prove it.

   ```
   ~/.dotfiles/test/run.sh
   ```

## A new Debian or Ubuntu machine

```
sudo apt-get update && sudo apt-get install -y git
git clone <the repository's address> ~/.dotfiles
bash ~/.dotfiles/deps/dependencies-debian.bash --check
bash ~/.dotfiles/deps/dependencies-debian.bash
bash ~/.dotfiles/install/terminal-and-editor
```

Then steps 5 to 7 above. To make zsh the login shell: `chsh -s "$(command -v zsh)"`. Programs that apt does not have,
or has too old for this setup (starship, fzf, lazygit, neovim, kitty, the font), go under `~/.local`, without sudo.

Said plainly: the Debian script reads the same list and passes the same tests as the macOS one, but it was written
and checked on a Mac. Its first run on a real Debian machine is still to come; run it with `--check` first.

## The dependencies

`deps/list.tsv` is the one list. Each row says what a tool is for and how to get it on each system. Both scripts
read it, take the same flags, and can be run twice:

```
--check             report what is there and what is missing; install nothing
(no flag)           install every required row that is missing
--with-optional     the optional rows too
--only core,shell   only those groups: core, shell, editor, apps, work
```

The editor's rows come from its own health check (`nvim --headless "+checkhealth"`), read line by line: what it
found and uses is required; what it only warns about (LaTeX and Mermaid pictures, the node provider) is optional;
what belongs to a run with no screen is left out.

To add a tool: add ONE row. If neither Homebrew nor apt has it, name a `special:` and write the function
`special_<name>` in each script; `test/run.sh` fails while one is missing.

## A team of sessions: `team`

```
team up app ~/Documents/some-project     one kitty window: a lead, three builders, a reviewer
team up data ~/Documents/another-one     a second window, a second team, its own sessions
team list                                the teams on this machine and which are open
team down app                            closes the window; the sessions stay resumable
team template                            prints the default template, to copy and change
```

- A team is a name, a folder and a template (which panes, their roles and models, the layout, the first words a new
  session is given). `examples/team-eight-panes.template` is the eight-pane window of November 2026.
- The first `up` makes an id for each session. The ids live in `~/.local/state/team/<name>/`, outside every
  repository. A new machine has none: its first `up` makes new ids and new sessions.
- A pane does not remember whether it ever started. Before each start it looks whether the program's own record of
  that id exists: if it does, Enter RESUMES it; if it does not (a first start, or one that died before its first
  words, as before a sign-in), Enter STARTS a new session with the same id. The pane says which, before the key.
- Each pane waits for one key, read from the terminal only: Enter, `n` (a new session under the same name) or `q`
  (a plain shell). No script can start a second copy of a live session.
- Try it first with a throwaway name and folder (`team up try /tmp/some-folder`), so its first real run touches no
  session you care about.
- `TEAM_KITTY`, `TEAM_KITTEN` and `team _pane <team> <session> --dry-key <key>` exist for `test/run.sh` only.
- Each pane's program gets `TEAM`, `TEAM_SESSION`, `TEAM_ROLE` and `TEAM_INDEX` (1 for the first team made on the
  machine, 2 for the second), so a project can give each team its own ports.

## Moving an existing machine to this layout

This is for a machine that ran the old layout (configuration under `.config/` in this repository, zsh's files in
`~/.config/zsh`).

```
~/.dotfiles/install/link --check        what would change; nothing is changed
~/.dotfiles/install/link                does it
~/.dotfiles/install/link --undo         THE WAY BACK: reverses every run; the home folder is as it was
```

`link` never deletes or overwrites anything of yours. A file, a folder or a link that is in its way (the old
`~/.zshrc`, the old `~/.config/git`, the old links at `~/.config/kitty` and `~/.config/nvim`) is moved beside itself
as `<name>.before-dotfiles-<date and time>`. Each run writes its steps down in `~/.local/state/dotfiles/`, and
`--undo` reverses exactly those steps, for every run, the newest first: what a run made is removed, what it moved
aside is put back. If you changed something after the switch (a line added to a stub, a link pointed elsewhere), an
undo moves it beside as `<name>.after-dotfiles-<date and time>` or leaves it where it is; it removes nothing of
yours. A stub is only ever rewritten in place while it is exactly its two lines. After the switch:

1. Open `~/.zshrc.before-dotfiles-*` and move what is yours into `local.sh`: the token line, and any alias that
   names a fixed path. bun, nvm, cargo and fzf need no line of yours: `shell/shared/tools.sh` starts them.
2. git's name and email were copied into `config/git/local.gitconfig` for you, without being shown.
3. Open a NEW terminal. The terminals that are already open keep the old setup until they are closed.
4. `~/.config/zsh` is no longer read. Its four plugin folders were fetched again, at the same commits, into
   `~/.local/share/zsh/plugins`.
5. `link` names any file that lies in the repository's folder and that git does not track (a terminal session
   file left by the old layout, for one). Move it out: the test reads such a file too.

## What changed from the old layout (November 2026)

- bash had no working setup on a Mac (no file in the home folder read it, and two of its five files were switched
  off). It now starts like zsh: the same prompt, fzf, nvm, aliases and exports.
- The aliases and the exports existed twice and had drifted. There is one copy now. In bash, the alias `du` used
  flags that fail on macOS and `ps` hid the real `ps`: both are gone; `cat` is `bat` on both systems.
- `alias v` was empty in a first shell; vi mode and fzf were set up twice; exports pointed at folders that did not
  exist (GnuPG, Android, Java, Docker, pnpm, Lua). Each is now made only where its folder exists.
- The zsh configuration, git's settings, lazygit's and less's are in the repository. The plugins are fetched, not
  copied.
- Two bash options that were written but switched off are on: `checkwinsize` and `histappend`.
- Left exactly as it was: `config/kitty/config/scrollback.config`, which `kitty.conf` does not include.

## Inspired by

[Kutsan](https://github.com/kutsan/dotfiles)

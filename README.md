# Dotfiles

One repository for three shells (zsh, bash and PowerShell), two terminals (kitty, and Windows Terminal on Windows),
the editor (neovim), git and its small tools, the dependencies of a whole machine, and a launcher that opens a team of
sessions in one kitty window. It works from wherever it is cloned: no file in it names a path of one machine, a person
or a secret.

```
shell/shared/      read by bash AND zsh:
                   agent.sh (read first) env.sh path.sh node.sh person.sh            for EVERY shell
                   env-person.sh aliases.sh git.sh functions.sh tools.sh hooks.sh    for a PERSON only
shell/zsh/         zshrc (the root file)  zshenv  options  keys  history  completion  plugins  aliases
shell/bash/        bashrc (the root file)  options  history  completion  aliases
shell/powershell/  profile.ps1 (the root file) and its files: the same names as bash and zsh
shell/local.example.sh            what the one untracked file, local.sh, may hold (local.example.ps1 for PowerShell)
config/            kitty/  windows-terminal/  nvim/  git/  lazygit/  less/  readline/  bat/  fd/  ripgrep/  lsd/
                   starship.toml
deps/              list.tsv (the ONE list)  dependencies-macos.zsh  dependencies-debian.bash  dependencies-windows.ps1
install/           link  link.ps1  terminal-and-editor  macos-defaults  zsh-plugins.tsv
bin/               team (the session launcher)  dots and dots.ps1 (the machine's own care)
examples/          team templates
test/              run.sh and cases/ (bash, every system)  powershell/ (Pester)
```

## How the shell is put together

Each shell has ONE root file. What every shell needs comes first; what changes how commands behave is read for a
person at a terminal only; the untracked `local.sh` comes last.

| | zsh (`shell/zsh/zshrc`) | bash (`shell/bash/bashrc`) |
|---|---|---|
| every shell, a script's and an AI agent's too (zsh's `zshenv`: also a scheduled job, an ssh command) | `agent.sh`, `env.sh` (exports), `path.sh` (the PATH), `node.sh` (node and bun) | the same four |
| a person only | `env-person.sh`, options, `keys.zsh`, `aliases.sh`, `git.sh`, `functions.sh`, `tools.sh` (the prompt, fzf), history, completion, `hooks.sh` (zoxide, direnv, atuin), the five plugins, one alias in zsh's own words | `env-person.sh`, options, `aliases.sh`, `git.sh`, `functions.sh`, `tools.sh`, completion, `hooks.sh`, history, three short aliases bash always had |
| last | `local.sh` | `local.sh` |

The home folder's `.zshrc`, `.zshenv`, `.bashrc`, `.bash_profile` and `.profile` (and PowerShell's profile) are
two-line stubs that read these files. `install/link` writes them. A tool that is not installed is skipped without a
word, so the same files start clean on a bare machine and on a full one. Each tool's start code (the prompt, fzf,
Homebrew's shellenv, zoxide, direnv, atuin) is kept in `~/.cache/dotfiles/` and made again when the tool is
upgraded: a shell starts in about 65 ms (zsh) and 40 ms (bash) on a full Mac. To make every cache again, delete that
folder.

### A person's shell, and an agent's

AI agents (Claude Code, Gemini CLI, Codex and others) run their commands through a shell, often one started from a
person's terminal. There, an `rm` that goes to the bin, an `mv` that asks, a `cat` that pages, a `>` that refuses an
existing file, or `man` that opens the editor, change what the command meant. So:

- **A person** is a shell with a terminal on both ends (stdin and stdout) and none of the agents' documented marks:
  `CLAUDECODE`, `CLAUDE_CODE_CHILD_SESSION`, `GEMINI_CLI`, `CODEX_SANDBOX`, `AI_AGENT`.
- **Anything else** (an agent, an editor's task runner, a script) gets the environment, the PATH and node, and keeps
  every tool's default behaviour. A person's exports that it inherited from the terminal it was started in (`LESS`,
  `MANPAGER`, fzf's and npm's options) are taken away at its start.
- `DOTFILES_PERSON=1` before a shell starts makes it a person's (for an editor's built-in terminal), `0` an agent's
  (for an agent that has a terminal and no mark of its own, which would otherwise count as a person). The shell then
  removes the variable, so nothing started from it inherits it.
- After switching a machine to these files, restart every agent that is running: each keeps the shell it captured
  when it started.
- `local.sh` is read by every shell. A line meant for a person only goes inside
  `if [ -n "$DOTFILES_IS_PERSON" ]; then … fi`; a token goes to the one program that needs it, not to every program
  (see `shell/local.example.sh`). A person's shell says so at its start when `local.sh` can be read by others:
  `chmod 600 local.sh`.

### node

node comes from nvm, but nvm itself is never read when a shell starts (it took most of the start): it is read the
first time `nvm` is typed.

- **The default:** nvm's `default` alias, followed through nvm's alias files to the newest installed match, kept in
  the cache and made again whenever nvm's aliases or installed versions change. Every shell, an agent's script's
  too, finds it at once.
- **A folder's `.nvmrc`:** in the folder a shell starts in, or any folder above it, it chooses the node instead,
  read as nvm reads it (comments and `key=value` lines left out, one version line) and matched against the INSTALLED
  versions only: `24` takes the newest installed 24, `lts/<name>` and other aliases are followed, `node` takes the
  newest of all. zsh chooses again at each change of folder, in a person's shell and in a script or an ssh command
  alike; bash does so at its next prompt, so a bash SCRIPT keeps the node of the folder it started in (start it in
  the folder, or run `nvm use` after the `cd`). A version that is not installed changes
  nothing and says one line in a person's shell (`dotfiles: node 22 (…/.nvmrc) is not installed: nvm install 22`),
  nothing in an agent's. Where a `.nvmrc` picks another node, the default's folder stays LAST on the PATH: `node`,
  `npm` and `npx` are the folder's, and a command installed globally with the default (the npm rows of
  `deps/list.tsv`) is still found.
- Two nodes are pinned in `deps/list.tsv`: the active long-term line (26) as the default, and the newest of the 24
  line beside it, never the default, for projects whose `.nvmrc` names 24. `dots update` installs a pinned node that
  is missing.

### Keys and short names (a person's shell)

- **zsh's vi mode:** in insert mode ctrl-a and ctrl-e go to the line's start and end, ctrl-k kills to its end,
  ctrl-p, ctrl-n and the arrows search the history by what is already typed; ctrl-x ctrl-e edits the line in the
  editor; in normal mode `v` is visual mode, `cs` `ds` `ys` change, delete and add a surround, `ci"` `ca(` and the like
  select inside quotes and brackets. The cursor is a beam in insert mode and a block in normal mode. bash's vi keys
  are readline's: `config/readline/inputrc`, linked as `~/.inputrc`, includes the system's own file first.
- **Tab and shift+tab:** in zsh, Tab shows the choices through fzf (fzf-tab), Tab moves down the list and shift+tab
  up; without fzf-tab, zsh's own menu, where shift+tab goes back one choice (and at the prompt starts from the last).
  In bash 4.4 and later the first Tab puts in what every choice shares and lists them, each next Tab puts in the
  next choice, shift+tab the one before; macOS's own bash 3.2 keeps its one Tab that lists. PowerShell does the same.
- **`rm`** sends to the bin where a `trash` command exists, with `-rf`, `-r` and `-f` (rm's flags mean nothing to the
  bin and are dropped); `command rm` is the real one. `mv`, `cp` and `ln` ask before writing over and say what they
  did. `cat` is `bat` without its pager.
- **Functions:** `mkcd` (make a folder and go in), `x` (unpack any archive), `port <n>` (what listens on it),
  `fkill` and `fcd` (pick a process or a folder with fzf), `serve [port]` (this folder over http, for this machine
  only), `bak <file>` (a stamped copy beside it), `reload`; `rg` reads ripgrep's own file (smart case, hidden files,
  no `.git`).
- **Aliases:** `..` `...` `....`; `week` (the ISO week), `stamp` (a time stamp for a file name), `myip` (asks a
  public service); `monioff` (every screen to sleep now, the machine still running; a key or the mouse wakes them:
  pmset on macOS, X11's xset on Linux, Windows' own call in PowerShell on Windows); `ls` is lsd where it is
  installed (`ll`, `la`, `lla`, `lt` for the tree); npm's short names (`ns` `ni` `nd` `nt` `nb` `ne`), and pm2's
  (`pg` `pl` `pd` `pr`) where pm2 is installed.
- **git's short names** (`shell/shared/git.sh`): `g` `ga` `gd` `gds` `gst` (status: `gs` is Ghostscript's)
  `gb` `gsw` `gswc` `grs` `gc` `gca` `gac` `gt` `gp` `gps` `gpl` `gf` `gfa` `gl` `glg` `gundo`, and `fbr` and `flog` to
  pick a branch or a commit with fzf. Inside git: `git lg`, `last`, `amend`, `undo`, `wip`, `who`.
- **Tools:** zoxide (`z <part of a folder's name>`, `zi`), direnv (a folder's own environment from its `.envrc`),
  atuin (the history in a local database on ctrl-r; the up arrow stays the search by what is typed).

## git, and the small tools

- git pages through delta, side by side with line numbers (`n` and `N` jump between files); it prunes on fetch,
  remembers resolved conflicts (rerere), lists branches by date and tags by version, colours moved lines, and asks
  before it runs a corrected command. This machine's `config/git/local.gitconfig` (untracked: name, email, signing
  key) is read last and wins.
- bat, fd, ripgrep and lsd have their own files under `config/`; fzf's lists leave out `.git` and every ignored
  folder (no `node_modules`).
- lazygit (0.64 or later) uses nerd-font icons, the editor and delta; ctrl-f in it fetches every remote.
- starship shows git's counts and a command's duration from 2 seconds; its clock is as it was.
- One `.editorconfig` at the top.

## The terminals

- **kitty:** the font's OpenType features apply (they are given with the family); 5000 lines of scrollback, plus
  8 MB more for the pager (`kitty_mod+/`); `kitty_mod+w` asks before it closes a pane where a program runs; the tab
  bar stays hidden.
  On macOS its app icon is the system Terminal's: `install/kitty-icon` (run by `install/terminal-and-editor`, and
  again by `dots update` when a system update changed it) copies Terminal's own icon into kitty's configuration
  folder as `kitty.app.icns`, which kitty applies at every start. It is Apple's artwork: git never holds it, and
  each Mac copies its own. After kitty quits, the Dock may show the old icon until it renews its cache.
- **Windows Terminal** (`config/windows-terminal/`): `fragment.json` adds a `pwsh` profile (PowerShell 7, FiraCode
  Nerd Font with kitty's features, Tokyo Night) and is linked into Windows Terminal's fragments folder, or copied
  there where Windows allows no link (a later run replaces a copy that differs, moving the old one aside).
  `settings.json` is a starting file, copied once and never linked (Windows Terminal rewrites its own settings): it
  makes `pwsh` the default and binds kitty's keys with ctrl+shift (`t` new tab, `w` close the pane, `enter` split,
  `z` zoom, `h` `j` `k` `l` focus, `y` `e` `u` `d` `g` scroll).

## PowerShell

`shell/powershell/profile.ps1` (pwsh 7.4 and later on Windows, macOS and Linux; Windows PowerShell 5.1 reads the same
files) holds the same exports, aliases and functions as bash and zsh, by name;
`shell/powershell/parity-exceptions.tsv` lists the few only the POSIX shells have, each with its reason, and a test
keeps the two sides equal. The same person-or-agent rule applies; in a person's shell PowerShell's own short aliases
`gc`, `gl`, `gp`, `gps` and `ni` give way to the git and npm names. The same `.nvmrc` rule chooses node. Machine-only
lines go into the untracked `local.ps1`.

## The editor

neovim with LazyVim. Surround is `gs…` (Flash keeps `s`); `gf` and `J` are neovim's own (format is `<leader>cf`, the
line's diagnostics `<leader>cd`); tests run in the editor through neotest with vitest; the debugger is `<leader>d…`;
refactoring (`<leader>r…`) comes with neovim 0.12; the plugin update check runs once a day. The plugins' versions are
the ones `config/nvim/lazy-lock.json` names.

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

   Coming from another machine that ran these files: bring that machine's two untracked files NOW, before any
   other step writes those names, into the same places in the new clone, `~/.dotfiles/local.sh` and
   `~/.dotfiles/config/git/local.gitconfig`, and give both mode 600 (`chmod 600 <file>`). Then skip step 5.

3. See what the machine lacks, then install it. Homebrew comes first, by its own installer, which asks for your
   password; Microsoft's SQL Server driver asks you to accept its licence. Without a flag every REQUIRED row of
   `deps/list.tsv` is installed (the terminal, the editor and the font among them, and both nodes);
   `--with-optional` adds the optional rows (atuin, zoxide, direnv, PowerShell and its modules, and the others the
   list marks optional). It can be run again at any time: what is there is skipped.

   ```
   ~/.dotfiles/deps/dependencies-macos.zsh --check
   ~/.dotfiles/deps/dependencies-macos.zsh --with-optional
   ```

4. The terminal, the editor and the font (already there after step 3: this step skips them), then every link and
   stub, and the zsh plugins at their pinned commits. `--check` first says what it would do.

   ```
   ~/.dotfiles/install/terminal-and-editor --check
   ~/.dotfiles/install/terminal-and-editor
   ```

5. This machine's own lines (a machine set up from another one has them already: see step 2).

   ```
   cp ~/.dotfiles/shell/local.example.sh ~/.dotfiles/local.sh
   chmod 600 ~/.dotfiles/local.sh
   git config --file ~/.dotfiles/config/git/local.gitconfig user.name "Your Name"
   git config --file ~/.dotfiles/config/git/local.gitconfig user.email "you@your-mail"
   chmod 600 ~/.dotfiles/config/git/local.gitconfig
   ```

   Then open `~/.dotfiles/local.sh` and put your tokens there, as its comments say.

6. Close the Terminal app and open kitty: the new shell reads these files. Open `nvim` once and wait: it fetches its
   plugins and its tools by itself.

7. Prove it: one report of the machine (nothing changed), then the tests.

   ```
   dots doctor
   ~/.dotfiles/test/run.sh
   ```

`install/macos-defaults` holds five settings (fast key repeat, a held key that repeats, every file's extension in
Finder, screenshots in `~/Pictures/Screenshots`); alone it says each one and changes nothing; with `--apply` it makes
them after you type yes, and each names its undo. Nothing else runs it.

## A new Debian or Ubuntu machine

```
sudo apt-get update && sudo apt-get install -y git
git clone <the repository's address> ~/.dotfiles
bash ~/.dotfiles/deps/dependencies-debian.bash --check
bash ~/.dotfiles/deps/dependencies-debian.bash
bash ~/.dotfiles/install/terminal-and-editor
```

Then steps 5 to 7 above. To make zsh the login shell: `chsh -s "$(command -v zsh)"`. What apt lacks, or has too old
for this setup (git-delta on Debian 12, gitleaks, fzf, neovim, kitty, tree-sitter, a newer zoxide), comes from the
projects' own releases at the list's pins, into `~/.local/bin`, without sudo. The SQL Server driver and PowerShell
come from Microsoft's own repository package for the release; gh from GitHub's own repository.

Said plainly: the Debian script reads the same list and passes the same tests as the macOS one, but its first run on
a real Debian machine is still to come; run it with `--check` first.

## A new Windows machine

In Windows PowerShell (it can install pwsh itself). Windows has no git of its own, so winget brings it first; open a
new window after it, so `git` is found:

```
winget install --id Git.Git --exact
git clone <the repository's address> $HOME\.dotfiles
powershell -ExecutionPolicy Bypass -File $HOME\.dotfiles\deps\dependencies-windows.ps1 -Check
powershell -ExecutionPolicy Bypass -File $HOME\.dotfiles\deps\dependencies-windows.ps1
pwsh -File $HOME\.dotfiles\install\link.ps1 -Check
pwsh -File $HOME\.dotfiles\install\link.ps1
```

Configuration folders become symbolic links with Developer Mode or as an administrator, else junctions; nothing is
ever copied, except Windows Terminal's fragment where no link is allowed. Windows Terminal's own settings come only
with `-TerminalSettings`, as a one-time copy. The tools read `~/.config` through `XDG_CONFIG_HOME`, which the profile
sets. `-Undo` is the way back.

## The dependencies

`deps/list.tsv` is the one list, read by three scripts: `deps/dependencies-macos.zsh` (Homebrew),
`deps/dependencies-debian.bash` (apt, and the projects' own releases where apt has none or an old one) and
`deps/dependencies-windows.ps1` (winget, then scoop). Each row has nine fields: name, group, check, the way on
macOS, on Debian and on Windows, a pin, required or optional, and why.

- **The check** can carry a floor: `gitleaks>=8.25.0` is there only at that version or later. An older copy is
  reported OLD with both versions, and counts as missing.
- **The pin** is the exact version a script downloads or pipes into a shell. It moves only in the list, by hand.
  Where the project publishes checksums, the download is checked against them. Homebrew's own installer is the one
  exception: Homebrew publishes it at no version.
- **`--check`** (`-Check` on Windows) installs nothing. For each tool it says its version where the row has a floor,
  where it comes from (Homebrew, cargo, nvm, uv, a release under `~/.local`, the system, by hand), and when the
  list's way would not update that copy.

Without `--check` each script installs the required rows that are missing; `--with-optional` (`-WithOptional`) adds
the optional ones; `--only shell,editor` (`-Only`) keeps to some groups. No script accepts a licence or an agreement
for you. To add a tool: add ONE row; if no package manager has it, name a `special:` and write its function in each
script that names it (the tests fail if one is missing).

## dots

`dots` (`bin/dots`, linked as `~/.local/bin/dots`; `bin/dots.ps1` on Windows) looks after the machine:

- `dots update` updates what each manager keeps: Homebrew, the list's apt packages, cargo's tools, uv and its tools,
  npm's global packages, the pinned nodes, bun, fzf at the list's pin, the editor's plugins at the commits
  `config/nvim/lazy-lock.json` names. It removes nothing (`brew cleanup` is yours to run), accepts no licence and
  moves no pin. `--dry-run` says each command and runs none; `--plugins` is the one way that moves the editor's
  plugins (the lock changes, and its diff is yours to commit).
- `dots doctor` reports, changing nothing: the dependency check, `install/link --check`, the zsh plugins at their
  pinned commits, a command found twice on the PATH, whether a folder's `.nvmrc` node is installed, the editor's
  health; `--full` adds the tests.
- `dots edit` opens the repository in the editor; `dots reload` says how to read the files again.

Each step is one line; a failed step says FAILED, the rest still run, and the exit status is the number that failed.

## A team of sessions: `team`

```
team up app ~/Documents/some-project     one kitty window: a lead, three builders, a reviewer
team up data ~/Documents/another-one     a second window, a second team, its own sessions
team list                                the teams on this machine and which are open
team down app                            closes the window; the sessions stay resumable
team template                            prints the default template, to copy and change
```

- A team is a name, a folder and a template (which panes, their roles and models, the layout, the first words a new
  session is given). `examples/team-eight-panes.template` is an eight-pane window with neutral names; a real team's
  template lives outside the repository and is copied into the team's state at its first `team up`
  (`--template <file>`).
- The layout is `grid`, `columns <n>`, or `rows` with one word per row giving its panes' widths: `layout rows 2,1,1
  1,1,1,1` is a first pane two wide beside two of one, then a row of four; the panes fill the rows in the template's
  order.
- The first `up` makes an id for each session. The ids live in `~/.local/state/team/<name>/`, outside every
  repository. A new machine has none: its first `up` makes new ids and new sessions.
- A pane does not remember whether it ever started. Before each start it looks whether the program's own record of
  that id exists: if it does, Enter RESUMES it; if it does not, Enter STARTS a new session with the same id. The pane
  says which, before the key.
- Each pane waits for one key, read from the terminal only: Enter, `n` (a new session under the same name) or `q`
  (a plain shell). No script can start a second copy of a live session.
- The launcher alone drives the window. Each team's window answers only to the team's own remote-control password,
  made at its first `up`, kept in the team's state folder (mode 600), read by kitty from a file (never on a command
  line), never printed or written to a repository, and allowing only what the launcher does (`ls`, `launch`,
  `focus-window`, `set-window-title`, `close-window`). A pane's program does not get the window's socket.
- The window's socket lives in `$XDG_RUNTIME_DIR` where the system has one (Linux), else in `/tmp/team-<user id>`
  (macOS): a folder the launcher makes with mode 700 and refuses if it is a link, someone else's, or open to others.
  kitty ignores a socket path longer than the system allows (103 characters on macOS, 107 on Linux), so `team up`
  refuses, at once and before it makes anything, a team whose socket path would be too long.
- This needs kitty 0.50 or later: older versions let a crafted request get past password-based remote control. And
  it is not a wall against a program running as the same user that sets out to break it (that program can read
  the password file); it stops a program from driving the window by accident or by finding its socket.
- Try it first with a throwaway name and folder (`team up try /tmp/some-folder`).
- `TEAM_KITTY`, `TEAM_KITTEN` and `team _pane <team> <session> --dry-key <key>` exist for the tests only.
- Each pane's program gets `TEAM`, `TEAM_SESSION`, `TEAM_ROLE` and `TEAM_INDEX` (1 for the first team made on the
  machine, 2 for the second), so a project can give each team its own ports.

## Moving an existing machine to this layout

```
~/.dotfiles/install/link --check        what would change; nothing is changed
~/.dotfiles/install/link                does it
~/.dotfiles/install/link --undo         THE WAY BACK: reverses every run; the home folder is as it was
```

"As it was" leaves out what the shells made by themselves since, all of it caches that are safe to delete:
`~/.cache/dotfiles/` (each tool's start code, node's default) and zsh's `~/.local/share/zsh/zcompdump*`.

`link` never deletes or overwrites anything of yours. A file, a folder or a link in its way is moved beside itself
as `<name>.before-dotfiles-<date and time>`. Each run writes its steps down in `~/.local/state/dotfiles/`, and
`--undo` reverses exactly those steps, for every run, the newest first. If something of yours changed after the
switch, an undo moves it beside as `<name>.after-dotfiles-<date and time>` or leaves it; it removes nothing of yours.
A stub is only ever rewritten in place while it is exactly its two lines. If a step of an undo fails (a permission, a
full disk, a name in the way), it says FAILED, stops there, keeps its record as `link-<stamp>.undoing` and ends
non-zero: fix what it names and run `install/link --undo` again, and it goes on from that step.

Links it makes: the configuration folders under `~/.config` (kitty, nvim, git, lazygit, less, bat, fd, ripgrep, lsd,
starship.toml), `~/.inputrc`, `~/.local/bin/team` and `dots`, and PowerShell's profile as a two-line stub. After the
switch: move what is yours from `~/.zshrc.before-dotfiles-*` into `local.sh`; open a NEW terminal (the open ones keep
the old setup until they are closed); restart every AI agent that is running.

## The tests

```
~/.dotfiles/test/run.sh                            bash, on every system: made-up home folders, nothing real touched
pwsh -NoProfile -File test/powershell/run.ps1      PowerShell (Pester 5.7.1 or later); run.sh calls it where both are
```

`test/run.sh` reads one case file per part of the repository from `test/cases/`, each declaring how many checks it
runs. One check reads words the repository must never hold from the untracked `test/words.local`.

## Inspired by

[Kutsan](https://github.com/kutsan/dotfiles)

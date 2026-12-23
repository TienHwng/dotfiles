# Keys

`Ctrl+A ?` opens this sheet in any tmux/psmux pane. `q` closes it, `/` searches, `j`/`k` scroll.
Every key below comes from this repository's config; LazyVim lists all of its own with
`Space s k`.

## Terminal window (kitty on Linux, WezTerm on Windows)

| Keys | Does |
|---|---|
| `Ctrl+C` | copy the selection, or interrupt when nothing is selected |
| `Ctrl+F` | search the scrollback |
| `Ctrl+Shift+PgUp` / `PgDn` | scroll a page |
| `Ctrl+=` / `Ctrl+-` / `Ctrl+0` | bigger / smaller / normal text |
| `Ctrl+click` | open a link |
| `Shift+drag` | select text with the terminal, not tmux |
| `Alt+drag` | move the window (Windows: WezTerm has no title bar) |
| `Win+Up` / `Win+Down` | maximize / restore (Windows) |
| `Alt+Enter` | full screen on and off (WezTerm) |
| `Meta+F` | maximize on and off (KDE) |

## tmux / psmux (prefix `Ctrl+A`, then the key)

| Keys | Does |
|---|---|
| `Ctrl+h` `Ctrl+j` `Ctrl+k` `Ctrl+l` | move to the pane or Neovim split on that side (no prefix) |
| prefix `\|` | split side by side |
| prefix `-` | split one above the other |
| prefix `c` | new window, in the current folder |
| prefix `1`..`9` / `n` / `p` | go to window N / next / previous |
| prefix `Tab` | the window you were in before |
| prefix `h` `j` `k` `l` | resize the pane by 5 (press the key again at once to repeat, no prefix) |
| prefix `m` or `z` | zoom the pane to the whole window and back |
| prefix `x` | close the pane |
| prefix `,` | rename the window |
| prefix `Ctrl+l` | clear the screen (plain `Ctrl+l` moves panes) |
| prefix `Alt+c` | make the current folder the session's folder for new windows |
| prefix `r` | reload tmux.conf |
| prefix `d` | detach, which ends the session here (destroy-unattached) |
| prefix `?` | this sheet; tmux's own full list is `:list-keys` |

Copy mode: prefix `[`, move with vi keys, `v` starts a selection, `Ctrl+v` makes it a
rectangle, `y` copies, `q` leaves. The mouse wheel scrolls too.

## Neovim (LazyVim, leader `Space`)

Press `Space` and wait: a menu shows every key that follows.

| Keys | Does |
|---|---|
| `Space Space` | find a file |
| `Space /` | search the text of every file |
| `Space ,` | open buffers |
| `Space f r` | recent files |
| `Space e` | file tree (neo-tree) |
| `Space s k` | search every key |
| `Space s r` | search and replace across files |
| `H` / `L` | previous / next buffer |
| `Space b d` | close the buffer |
| `Space -` / `Space \|` | split below / to the right |
| `s` / `S` | jump anywhere on screen (flash) / by syntax node |
| `gcc` | comment the line on and off (`gc` with a selection) |
| `gd` / `gr` / `K` | go to definition / references / documentation |
| `Space c a` / `Space c r` / `Space c f` | code action / rename / format |
| `Space x x` | errors and warnings (Trouble) |
| `Space H` / `Space h` / `Space 1`..`9` | harpoon: mark the file / menu / go to mark N |
| `Space d b` / `Space d c` | debugger: breakpoint / run, continue |
| `Space g g` | lazygit |
| `Space f t` | a terminal inside Neovim |
| `Space l` / `Space c m` | plugins (Lazy) / tools (Mason) |
| `Space q q` | quit everything |

## Shell

| Keys or command | Does |
|---|---|
| `Tab` | complete; PowerShell shows a menu |
| `Ctrl+R` | search the command history (fzf on Linux) |
| `Ctrl+T` | pick a file with fzf and insert it (Linux) |
| `Alt+C` | pick a folder with fzf and go there (Linux) |
| `cd name` / `cdi` | jump to a folder you have visited (zoxide, Linux) / pick one |
| `nvim **` then `Tab` | fzf completion for paths (Linux) |
| `ll` / `lt` | list with details / as a tree (eza, Linux) |
| `fk` | fix the last command (thefuck, Linux) |
| `ff` | fastfetch (Linux) |

## dots

| Command | Does |
|---|---|
| `dots sync` | pull new commits from GitHub, after showing them |
| `dots status` | how this machine stands against the repository |
| `dots capture` | save what you changed on this machine back into the repository |
| `dots doctor` | health checks |
| `dots bench` | how long the terminal takes to start, compared with last time |
| `dots update` | upgrade apps and fonts |
| `dots help` | every command |

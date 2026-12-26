# Using `dots`

`dots` is the one command for setting up and maintaining a machine from this repository.
This guide shows what to type for everyday jobs, then lists every command, step, data file
and environment variable. Design details are in [design.md](design.md).

---

## 1. Basics

| | CachyOS / Arch | Windows 11 |
|---|---|---|
| Where `dots` comes from | `~/.local/bin/dots`, a link to `scripts/unix/dots` | a function in the PowerShell 7 profile that runs `scripts\windows\dots.ps1` |
| Before the `shell-setup` step made it available | `~/.local/share/chezmoi/scripts/unix/dots` | `pwsh -File $env:USERPROFILE\.local\share\chezmoi\scripts\windows\dots.ps1` |
| Option spelling | `--dry-run`, `--non-interactive`, `--skip STEP` | `-DryRun`, `-NonInteractive`, `-Skip step,...` |
| Repository | `~/.local/share/chezmoi` | `%USERPROFILE%\.local\share\chezmoi` |

Every command that changes something shows a preview (a list or a diff) and asks first.
`--dry-run` / `-DryRun` only shows the preview. `dots help` prints the short reference.
Prompts use `gum` when it is installed; `DOTS_NO_GUM=1` switches to plain prompts.

---

## 2. Everyday jobs

### A notification says the repository changed

At login and every 6 hours the machine checks GitHub (it never applies anything by itself).
Click **Sync now**, or run:

```bash
dots sync
```

It shows the new commits, asks before pulling, then runs only the steps whose files changed
(for example a new package runs `apps`, a KDE change runs `desktop-settings`), each with its preview.
If it refuses because the repository has local changes, run `dots capture` first.

### See how this machine stands

```bash
dots status
```

Branch, commits behind or ahead of GitHub, files changed locally, chezmoi drift, timer or task.

```bash
dots doctor
```

Health checks: required tools, shell setup, the manifest, the SSH agent, the sync timer or task,
the Plasma packages (Kuro splash), Git hooks, `chezmoi doctor`.

```bash
dots bench
```

How long the terminal takes to start, part by part: the shell with its config (zsh, or pwsh with
the profile), fastfetch, Neovim, and a whole new tmux/psmux window up to the prompt (Windows also
times pwsh with no profile, the floor). Each is the median of 3 runs (`--runs N` / `-Runs N`),
compared with the last run (`same`, `+120 ms`, `-300 ms`). Run it before and after changing the
shell, tmux or Neovim config, with heavy programs closed. History:
`~/.local/state/dots/bench.tsv` on Linux, `%LOCALAPPDATA%\dots\bench.tsv` on Windows. It never
touches your own tmux/psmux sessions: it starts and kills its own server, `dots-bench`.

```bash
dots theme              # which Catppuccin flavor is on, and the others
dots theme latte        # switch: latte (light), frappe, macchiato, mocha (the darkest, default)
```

One colour theme for the terminal apps on both machines. Switching says what it changes, shows
the diff of the files it renders, asks, writes them, reloads a running tmux/psmux and kitty,
then asks to commit `home/.chezmoidata/theme.yaml` and push it, so the other machine follows at
its next `dots sync`. What follows the flavor: tmux/psmux (`~/.config/tmux/theme.conf`), kitty
(`current-theme.conf`), WezTerm and Neovim (they read `~/.config/dots/theme`; WezTerm reloads at
once, Neovim at its next start or `:colorscheme catppuccin-<flavor>`), Windows Terminal, the
PowerShell input colours (new windows), fastfetch (it uses the terminal's colours). Not the
oh-my-posh prompt, which keeps its own colours. Preview with `--dry-run` / `-DryRun`; undo with
`dots theme <the old flavor>`. Do not use `kitten themes`: the next apply writes the file back.

### You changed something on this machine and want to keep it

```bash
dots capture
```

One list of everything that differs from the repository. Pick what to keep:

| Kind | What it is | What happens when picked |
|---|---|---|
| `file` | a file changed in the repository (on Linux dotfiles are links into it, so editing `~/.zshrc` lands here) | staged |
| `re-add` | a dotfile chezmoi copied and you edited (Windows, and templates or private files on Linux) | copied back with `chezmoi re-add` |
| `kde` | a KDE setting in `kde.yaml` whose value changed | the new value is written into `kde.yaml` |
| `kde-pkg` | the Kuro splash (or another Plasma package) changed, e.g. after *Get New* | the installed copy replaces `kde/…` |
| `kde-panel` | the panel on the main screen differs from `kde.yaml` (you moved it, resized it, added a widget) | the running panel is written into `kde.panel`; widget settings already listed there are kept |
| `registry` | a Windows registry value in `windows.yaml` that changed | the new value is written into `windows.yaml` |
| `packages` | apps installed outside the manifest | a second list: add them to the manifest, or uninstall them |

Then it shows the diff, asks for a commit message, commits to `main` and pushes. Answering no
leaves your edits in place and commits nothing. `dots capture --dry-run` only lists.

### You changed a KDE setting that the repository does not track yet

```bash
dots capture kde --discover
```

It takes a snapshot of the KDE config files, asks you to change the setting in System
Settings, takes a second snapshot, and lists every key that changed. Pick the ones to keep,
then choose "every machine" or "only this one".

### Install an app on every machine

Install it as usual, then run `dots capture` and add it from the `packages` list. Or edit
`home/.chezmoidata/packages.yaml` yourself and run `dots apps`. The other machines get it
at their next `dots sync`.

### Something on the desktop looks wrong

Run `dots doctor`, then the step it names, for example:

```bash
dots desktop-settings
```

`dots <step>` runs one bootstrap step on its own, with its preview. `dots desktop-settings` restores
the KDE settings (or Windows HKCU values) and reinstalls the Kuro splash if it is missing,
changed, or made of links that Plasma refuses.

### System settings (GRUB, Plymouth, SDDM, pacman; Windows clock, Fast Startup, NVIDIA App)

```bash
dots system-settings
```

Shows a preview as you, then asks; on Linux it applies with `sudo`, on Windows in an
administrator window (UAC). It never runs without you at the keyboard.

### Keep apps and fonts up to date

```bash
dots update
```

Lists the pending package upgrades and asks, then the fonts. `--packages` or `--fonts` limits
it to one part. Repository changes come with `dots sync`, not here.

### Before reinstalling an OS

```bash
dots backup --destination /run/media/$USER/<drive>
```

A tarball of the repository (with uncommitted work) and the local chezmoi configs, which hold
your Git name and email. Put it somewhere that survives the reinstall. Everything committed is
already on GitHub.

### Set up a freshly installed OS

- **CachyOS / Arch:** download and read `scripts/unix/bootstrap.sh`, then run it. It installs
  the prerequisites and chezmoi, clones the repository, and starts `dots bootstrap`.
- **Windows:** in Windows PowerShell:

  ```powershell
  irm https://raw.githubusercontent.com/TienHwng/dotfiles/main/scripts/windows/bootstrap.ps1 -OutFile $env:TEMP\dots-bootstrap.ps1
  notepad $env:TEMP\dots-bootstrap.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File $env:TEMP\dots-bootstrap.ps1
  ```

`dots bootstrap` walks through the steps in section 4. For each one: preview, then
**run / skip / quit**. Running it again on a configured machine is safe; finished steps report
nothing to change.

---

## 3. Command reference

| Command | Linux | Windows | What it does | Changes things? |
|---|---|---|---|---|
| `bootstrap` | `--dry-run --non-interactive --skip STEP` | `-DryRun -NonInteractive -Skip a,b` | All steps in order, each previewed and confirmed. Non-interactive runs skip `system-settings`. | yes, per step |
| `<step>` | `dots desktop-settings [--dry-run]` | `dots desktop-settings [-DryRun]` | One step on its own (section 4). | yes, asks |
| `sync` | `--check [--notify]` | `-Check [-Notify]` | Pull new commits after showing them, then the steps their files need. `--check` only fetches and prints `behind N, ahead M`; `--notify` adds the desktop notification (the timer uses it). | yes, asks |
| `status` | | | Branch, behind/ahead, local edits, chezmoi drift, timer or task. | no |
| `capture` | `--dry-run`, `kde --discover` | `-DryRun` | Write chosen local changes back into the repository, commit to `main`, push. | yes, asks |
| `apps` | `--dry-run`, `--diff` | `-DryRun`, `-Diff` | Install missing apps from the manifest (the `apps` step); `--diff` lists packages installed outside it and listed but missing. | yes, asks |
| `system-settings` | `--dry-run` | `-DryRun` | System-level settings with sudo / admin (section 2; the `system-settings` step). | yes, asks |
| `doctor` | | | Health checks; exits non-zero when a required check fails. | no |
| `theme` | `[<flavor>] --dry-run --non-interactive` | `[<flavor>] -DryRun -NonInteractive` | Show the Catppuccin flavor, or switch tmux/psmux, kitty, WezTerm, Windows Terminal, PowerShell and Neovim to another; reloads tmux and kitty, then commits and pushes `theme.yaml`. | yes, asks |
| `bench` | `--runs N --dry-run` | `-Runs N -DryRun` | Time the shell, fastfetch, Neovim and a new tmux/psmux window (median of N runs), compared with the last run. | only its history file |
| `update` | `--packages --fonts --dry-run` | `-Packages -Fonts -DryRun` | Upgrade what is installed: Linux lists pending upgrades (`checkupdates`, AUR) then `paru -Syu` and the missing manifest packages; Windows upgrades the manifest's WinGet and Scoop packages and goes on past one that fails (an app that is running, say); both reinstall the Nerd Fonts they installed (fonts from a package or put in by hand are left alone). Neither option means both. Never pulls the repository (that is `sync`). | yes, asks |
| `backup` | `--destination DIR --dry-run` | `-Destination PATH -DryRun` | Tarball of the repository and local chezmoi configs (default `~/dotfiles-backups`, or `DOTFILES_BACKUP_DIR`). | writes the backup |
| `cleanup` | `--yes --dry-run` | `-Yes -DryRun` | Clear package-manager and chezmoi caches (Linux also the chezmoi binary in `~/.local/bin`). | yes, asks unless `--yes` |
| `help` | | | Short reference. | no |

---

## 4. Bootstrap steps

In this order; `dots <step>` runs one of them alone. Before its preview, every step prints
what it does to this computer, what it leaves alone, and how to undo it:

```text
[desktop-settings] Change Windows settings for your user account (Explorer, dark mode)
  What it does to this computer:
    - Writes the user registry values from home/.chezmoidata/windows.yaml (HKCU: show file extensions, show hidden files, dark mode for apps), only the ones that differ; the preview shows old -> new.
    - Restarts Explorer when an Explorer value changes: the taskbar disappears for a moment and open File Explorer windows close.
  It does not change settings for the whole computer (system-settings does).
  To undo: set the option back in Settings or in File Explorer options.
  Preview, nothing has changed yet:
```

The names say what each step changes; until 2026-11-03 they were `packages`, `git`,
`accounts`, `shell`, `apply`, `desktop`, `sync` and `system`. An old name fails and names the
new one. `dots sync` (pull the repository) is still a command; only the step that turns on
the automatic check is now `auto-check`. The `bootstrap.sh` / `bootstrap.ps1` skip flags kept
their old spelling (`--skip-packages`, `-SkipApply`, ...).

| Step | What it changes | Linux | Windows | Reads |
|---|---|---|---|---|
| `apps` | installs apps and CLI tools | paru (repositories and AUR) | winget, then Scoop, then PowerShell Gallery modules | `packages.yaml` |
| `git-config` | writes `~/.gitconfig` | checks Git name and email, renders `~/.gitconfig` | same | local chezmoi config |
| `github-login` | signs in to GitHub | `gh auth login` over HTTPS; Bitwarden SSH agent check | same | `.chezmoidata.yaml` (`accounts.ssh`) |
| `fonts` | installs fonts | Nerd Fonts from the release archives | Scoop `nerd-fonts` | `packages.yaml` (`nerdFonts`) |
| `shell-setup` | sets up the shell | zsh as login shell | `XDG_CONFIG_HOME` and the PowerShell 7 profile stub | `.chezmoidata.yaml` |
| `dotfiles` | writes config files in your home folder | chezmoi diff, then apply (`home/`), then the zsh plugin repositories | chezmoi diff, then apply | `home/` |
| `desktop-settings` | changes desktop settings | Kuro splash (copied from `kde/`), global theme, KDE keys (lock screen video included), fcitx5 input methods, the main screen's panel (rebuilt when it differs) | HKCU registry values, Explorer restart | `kde.yaml` / `windows.yaml` |
| `wallpaper` | downloads and sets the wallpaper | clone or update `TienHwng/wallpapers`, set it on Plasma | same into `~\Pictures\wallpapers` (next to your own `Pictures\WALLPAPER`), set it on Windows | `.chezmoidata.yaml` (`wallpapers`) |
| `auto-check` | turns on the update check | enable `dots-sync.timer` | register the `\dots\dots-sync` task and the *Sync now* protocol | |
| `system-settings` | changes machine-wide settings | boot theme packages, the battery charge limit (asusctl), then `/etc` from `root/` with sudo (GRUB, Plymouth, SDDM, pacman), GRUB and initramfs hooks | HKLM values (UTC clock, Fast Startup off), OpenSSH agent off, NVIDIA App, in an admin window | `root/`, `windows.yaml` |

---

## 5. Where settings live

Change the data, commit (or let `dots capture` do it), and the matching step applies it.

| To change | Edit | Applied by |
|---|---|---|
| Apps and CLI tools | `home/.chezmoidata/packages.yaml` | `apps` |
| Dotfiles (zsh, nvim, kitty, git, …) | files under `home/` (on Linux, editing `~/…` edits them directly) | `dotfiles` |
| KDE settings, the main screen's panel, Plasma packages, fcitx5 | `home/.chezmoidata/kde.yaml`, `kde/` | `desktop-settings` |
| Windows registry, NVIDIA App pin | `home/.chezmoidata/windows.yaml` | `desktop-settings` (HKCU), `system-settings` (HKLM) |
| Wallpaper repository and current picture | `home/.chezmoidata.yaml` (`wallpapers`) | `wallpaper` |
| Steps to turn off on this machine | `home/.chezmoidata.yaml` (`features`) | |
| GRUB, Plymouth, SDDM themes | `root/.chezmoidata/boot.yaml` | `system-settings` |
| Battery charge limit (ASUS) | `root/.chezmoidata/hardware.yaml` | `system-settings` |
| pacman options | `root/etc/pacman.d/dots.conf` | `system-settings` |
| Your Git name and email | `~/.config/chezmoi/chezmoi.toml` (local, never committed) | `git-config` |

### The key sheet

`Ctrl+A`, then `?`, in any tmux or psmux pane opens a list of this setup's keys (terminal, tmux,
Neovim, shell, `dots`); `q` closes it. The text is `home/dot_config/dots/keys.md`: update it when
a key changes.

### The terminal on Windows (WezTerm + psmux)

Windows runs the same chain as Linux, with WezTerm in kitty's place: WezTerm starts psmux (tmux
for Windows) with your `tmux.conf`, psmux opens pwsh, and fastfetch shows in the first pane.
`$env:DOTS_NO_TMUX = '1'` before `wezterm start` gives a plain pwsh. Inside psmux its logo is ASCII art, since Windows cannot pass a real picture
through psmux yet: pick it with `DOTS_FASTFETCH_LOGO` (`kuro`, the default, `night`, `hwng` or `tnka`: the files in
`~/.config/fastfetch/logo/ascii`; see below). So the tmux keys, bar and `Ctrl+h/j/k/l` between Neovim and panes are the same as
on Linux (prefix `Ctrl+A`). WezTerm itself only has kitty's keys:

| Keys | Does |
|---|---|
| `Ctrl+C` | copy the selection, else interrupt |
| `Ctrl+F` | search the scrollback |
| `Ctrl+Shift+PgUp` / `PgDn` | scroll a page |
| `Ctrl+=` `-` `0` | font size |
| `Ctrl`+click | open a link |
| `Alt`+drag | move the window (there is no title bar) |
| drag an edge or corner | resize the window |
| `Win+Up` / `Win+Down` | maximize / restore, then minimize (Windows' own keys) |
| `Alt+Enter` | full screen on and off |

`$env:DOTS_NO_TMUX = 1` before starting WezTerm (or in a WezTerm `set_environment_variables`)
gives a plain pwsh without psmux.

To look at a fastfetch logo, then keep it (close every WezTerm window and open it again; `$null`
in place of the name goes back to `kuro`):

```powershell
$env:DOTS_FASTFETCH_LOGO = 'tnka'; $env:DOTS_FASTFETCH = '1'; pwsh -NoLogo
```

```powershell
[Environment]::SetEnvironmentVariable('DOTS_FASTFETCH_LOGO', 'tnka', 'User')
```

### Tiling windows on Windows (komorebi, whkd, YASB)

`dots` does **not** install these three; it only keeps their configs ready, so installing them
one day starts with safe settings: `~/komorebi.json`, `~/komorebi.bar.json`, `~/.config/whkdrc`
and `~/.config/yasb/`. Without the programs the files do nothing. To try them:

```powershell
winget install LGUG2Z.komorebi LGUG2Z.whkd AmN.yasb
```

```powershell
komorebic fetch-app-specific-configuration
```

```powershell
komorebic start --whkd
```

- The second command downloads komorebi's rules for programs that tile badly into
  `~/applications.json` (`dots` puts an empty one there so that komorebi starts at all, and never
  overwrites it). Do not run `komorebic quickstart`; if you do, answer `N` to every "overwrite".
- Every key is `Ctrl+Win+Alt` and one more: `h` `j` `k` `l` focus, arrows move the window, `1`..`8`
  workspace, `F1`..`F8` send the window there, `q` close, `t` float, `f` one window alone, `z` all
  keys off and on. The rest is in `~/.config/whkdrc`.
- To stop: `komorebic stop --whkd`. If windows stay hidden after a crash: `komorebic restore-windows`.
- FancyZones (PowerToys) also arranges windows; turn it off while komorebi runs.
- komorebi and whkd are free for personal use only.

---

## 6. Environment variables

| Variable | Effect |
|---|---|
| `DOTS_NO_GUM=1` | Plain prompts instead of `gum`. |
| `NON_INTERACTIVE=1` | Never prompt (CI); `sync`, `capture` and `system-settings` refuse to run. |
| `DOTFILES_HEADLESS=1` | Skip `gui: true` packages (WSL, servers). |
| `DOTFILES_VENDOR` | Override the detected hardware maker (`vendor:` packages). |
| `DOTFILES_PLATFORM` | Override the detected package platform (`arch`, `apt`, `brew`). |
| `DOTFILES_OS_ID` | Override the distribution ID from `/etc/os-release` (`cachyos` adds the CachyOS-only packages). |
| `DOTFILES_BACKUP_DIR` | Default destination of `dots backup`. |
| `TERMINAL` | Terminal the *Sync now* button opens on Linux (default kitty, then konsole). |
| `DOTS_FASTFETCH_LOGO` | ASCII logo of fastfetch on Windows: `kuro` (default), `night`, `hwng`, `tnka`. |
| `DOTS_NO_TMUX=1` | kitty (zsh) or WezTerm (pwsh) opens a plain shell instead of tmux / psmux. |

---

## 7. When something goes wrong

| Symptom | Do this |
|---|---|
| `dots sync` refuses: local changes | `dots capture` (or `git -C ~/.local/share/chezmoi stash`), then `dots sync` |
| `dots sync`: cannot fast-forward | the repository has local commits; push them or rebase by hand |
| Kuro splash missing | `dots doctor`, then `dots desktop-settings`; the journal says why (`journalctl --user -o cat \| grep -a -i kuro`) |
| Vietnamese typing or another KDE setting lost | `dots desktop-settings` |
| No notification about new commits | `dots doctor`, then `dots auto-check` |
| `dots capture` says "Captures commit to main" | `git -C ~/.local/share/chezmoi switch main` |
| A step failed | `dots` stops there with an error; fix what it says and run `dots <step>` or `dots bootstrap` again (every step is safe to repeat), or skip it |
| Not sure what a command would do | add `--dry-run` / `-DryRun` |

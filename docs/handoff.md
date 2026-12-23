# Handoff: continuing on Windows

For an AI agent (Claude Code) that the owner opens on **Windows 11**, after weeks of work
done from CachyOS. Same laptop, dual boot; the Windows NVMe is BitLocker-encrypted, so
nothing is shared between the two OSes except this GitHub repository. Read this file first,
then [memory.md](memory.md) (also loaded through [../CLAUDE.md](../CLAUDE.md)),
[README.md](README.md), and the parts of [design.md](design.md) you touch. The owner should not have to explain anything again.

Last updated: 2026-12-23 (state of the Windows laptop, checked read-only).

---

## 1. Working with the owner

See [memory.md](memory.md) section 1 (loaded through `CLAUDE.md`): reply in Vietnamese,
commit straight to `main` and push, no co-author line, docs in the same commit, ask only for
the owner's decisions, the owner runs admin steps. On Windows, validate with the Pester and
analyzer commands in section 5 before pushing, then check the CI run (`gh run list`).

## 2. Where things stand

Every roadmap phase P0–P7 is written and tested in CI. What has run for real (Windows column
checked 2026-12-23 with `dots status` and the dry runs of the steps):

| Area | CachyOS | Windows |
|---|---|---|
| Bootstrap, packages, dotfiles (P1–P3) | Daily use | Daily use: apps, fonts, profile and dotfiles in place. Never run on a fresh install |
| Wallpaper (P4) | Done | Not run (`Pictures\wallpapers` does not exist) |
| KDE keys / HKCU registry (P5a/P5b) | Done | Explorer values match; `AppsUseLightTheme` is still 1 (light apps) |
| `dots system-settings` (P5b/P5c/P6) | Done 2026-10-29: 8 theme packages, pacman drop-in, broken `IgnorePkg` line gone, rescue GRUB entry removed, GRUB/Plymouth/SDDM fine after reboot | Nothing left to change: UTC clock, Fast Startup off, OpenSSH agent off, NVIDIA App 11.0.9.603 |
| Sync timer / task (P7a) | Timer enabled | Not registered (run `dots auto-check`) |
| Capture (P7b) | Dry-run only | Not run |
| Kuro splash | Moved to `kde/plasma/look-and-feel/a2n.kuro`, copied as real files by the desktop-settings step (Plasma refused the chezmoi symlinks, so the theme had vanished) | Not applicable |
| Bitwarden SSH agent (PoC-3) | Not installed yet | Desktop app and `bw` installed; the agent not checked |

The authoritative list of open items is the "Deferred owner tasks" table in
[roadmap.md](roadmap.md). The Windows part of it is section 3 below.

First Windows session (2026-10-29), read-only checks before any `dots` step ran:

- The repository was a plain clone in `Documents\Code\Tools\dotfiles`; the owner chose the
  chezmoi default `%USERPROFILE%\.local\share\chezmoi` (one clone only). No chezmoi config,
  Scoop, gum, jq or Scheduled Task yet; `gh` logged in over HTTPS; chezmoi installed with
  winget for the tests.
- Already as `dots system-settings` wants it: `RealTimeIsUniversal=1`, `HiberbootEnabled=0`,
  `ssh-agent` disabled, NVIDIA App 11.0.9.565 installed.
- PoC-4: `Documents` is not redirected (`C:\Users\Hwng\Documents`), OneDrive runs.
- Armoury Crate came from the BIOS as the Store package `B9ECED6F.ArmouryCrate`; the manifest
  entry now carries `appx:` so the apps step does not reinstall it.
- The owner's hand-made `Microsoft.PowerShell_profile.ps1` (Catppuccin, Terminal-Icons,
  PSReadLine, fastfetch) moved into the shared profile; the owner deletes that file after
  the `shell-setup` and `dotfiles` steps.
- `C:\Users\Hwng\Pictures\WALLPAPER` is a personal folder (not a clone), and Windows paths
  ignore case, so the `wallpaper` step refused `Pictures\wallpaper`. Since 2026-11-03 the
  Windows clone goes to `Pictures\wallpapers` (`wallpapers.dirWindows`, owner's choice).
- Open, for the owner: winget already has CLI tools the manifest takes from Scoop (`GitHub.cli`, `junegunn.fzf`, `Neovim.Neovim`,
  `7zip.7zip`, `JanDeDobbeleer.OhMyPosh`, `Fastfetch-cli.Fastfetch`).

## 3. What to do on Windows, in order

The owner starts from the README quick start in **Windows PowerShell 5.1** (downloads
`bootstrap.ps1`, which installs chezmoi and clones this
repository to `%USERPROFILE%\.local\share\chezmoi`, and hands over to `dots.ps1 bootstrap`, whose `apps` step
installs Git, gum, jq and PowerShell 7).
Then they open Claude Code in that folder. From there:

1. **Check the clone.** `git -C $env:USERPROFILE\.local\share\chezmoi status -sb` should be
   `main...origin/main`. If bootstrap stopped early, run it again; every step is idempotent.
2. **Walk `dots bootstrap` with the owner** (`pwsh`, then `dots bootstrap`; the `dots`
   function comes from the shared profile after the `shell-setup` step, before that use
   `pwsh -File scripts\windows\dots.ps1 bootstrap`). Each step prints what it will do to
   the computer before its preview (since 2026-11-03); the steps were renamed then too. Steps
   and what to check:
   - `apps`: winget, Scoop, then PowerShell Gallery modules. Armoury Crate from the BIOS
     shows as installed (Store package, `appx:` in the manifest). Since 2026-12-09 Scoop
     also brings btop, eza, delta, yazi and lazygit (lazygit from the `extras` bucket), the
     terminal tools the owner uses on CachyOS; their configs are Linux-only for now.
   - `git-config`, `github-login`: `gh auth login` over HTTPS. Bitwarden is optional for now (PoC-3 is
     deferred); if the owner skips it, the github-login step warns and continues.
   - `fonts`, `shell-setup` (`XDG_CONFIG_HOME`, profile stub), `dotfiles`.
   - Terminal check (2026-12-09): `apps` installs psmux (winget `marlocarlo.psmux`), `fonts`
     installs Meslo. Open WezTerm: it should start psmux with the Linux tmux bar on top and
     fastfetch in the first pane; `Ctrl+A |` splits, `Ctrl+h/j/k/l` crosses Neovim splits and
     panes. To check: psmux's `config-warnings.log` for
     tmux.conf lines psmux ignores; that
     smart-splits finds `tmux.exe` (psmux ships it). Not tested on Windows yet.
   - `desktop-settings`: HKCU values from `home/.chezmoidata/windows.yaml` (file extensions, hidden
     files, dark apps); Explorer restarts.
   - `wallpaper`: clones the private `TienHwng/wallpapers` into `~\Pictures\wallpapers` through the gh
     credential helper and sets `space2.jpg`.
   - `auto-check`: registers the Scheduled Task `\dots\dots-sync` and the `dots-sync:` protocol.
     Test with `Start-ScheduledTask -TaskPath '\dots\' -TaskName dots-sync` after a commit
     exists that Windows does not have yet: a toast with *Sync now* should appear and open
     Windows Terminal running `dots sync`.
   - `system-settings` (UAC): HKLM `RealTimeIsUniversal=1` and `HiberbootEnabled=0`, OpenSSH
     Authentication Agent disabled, NVIDIA App from the pinned download.
3. **Run `dots system-settings` a second time**: it must report nothing to change, and the NVIDIA App
   as installed. This also confirms the uninstall entry name `NVIDIA app` that
   `install-nvidia-app.ps1` looks for; if detection fails, find the real `DisplayName` with
   `Get-ItemProperty HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\* | ? DisplayName -like 'NVIDIA*'`
   and fix the pattern.
4. **PoC-4:** done 2026-10-29, `Documents` is not redirected.
5. **Clock:** after a reboot into CachyOS and back, both clocks must agree (UTC hardware clock).
6. **Win11Debloat (the last open P5c item).** Sit with the owner and go through the current
   Windows settings to pick the switches; they only remember "show hidden files" and "show
   file extensions", which are already HKCU values in `windows.yaml`. Facts already gathered:
   release tag `2026.08.24` (its only asset is `Get.ps1`, so pin the tag's source archive
   `https://github.com/Raphire/Win11Debloat/archive/refs/tags/2026.08.24.zip`, SHA-256
   `00d1487b2e9b9691653774cc781ed3844e4b2fd5b0d91c32f6f78aa8c7892bd4`), upstream defaults
   are 17 switches (`Config/DefaultSettings.json`), app removal is `-RemoveApps` with
   `Config/Apps.json`. Design rules: explicit switch list stored in the repository, plus
   `-Silent -CreateRestorePoint`; never `-RunDefaults`, never `irm | iex`; run it as step 4 of
   the Windows admin step (design L5). Tweaks that are plain registry values can go into
   `windows.yaml` instead.
7. **Neovim is LazyVim now (2026-12-08).** `home/dot_config/nvim` is shared through
   `XDG_CONFIG_HOME`. On first start it installs plugins, Mason tools and language servers.
   nvim-treesitter compiles parsers and needs a C compiler on `PATH` (for example Scoop `gcc`
   or `zig`); if parsers fail, add one to the manifest's Scoop list. `verible` may have no
   Windows build in Mason; remove it from `lua/plugins/languages.lua` on Windows if it errors.
   The debugger extra fetches debugpy and codelldb through Mason (check `:Mason`); the
   fcitx5 input method plugin is skipped on Windows by design.
8. **A real picture as the fastfetch logo inside psmux (waiting, 2026-12-10).** psmux 3.4.0
   (winget, the latest release) cannot show images: the inbox console host under every pane
   drops sixel. psmux's main branch can: `set -g sixel on` (or `auto`: WezTerm's DA1 lists
   sixel) and `set -s conpty-host auto`, which hosts panes on the OpenConsole 1.25 that VS Code
   ships (also cuts pwsh keystroke latency from about 17 ms to 3 ms; WezTerm's own OpenConsole is
   too old). Untested here. When a release has them: add both where only psmux reads them
   (`~/.psmux.conf` before it sources tmux.conf: `conpty-host` is psmux-only and Linux tmux would
   reject it), and let the profile draw
   `config.jsonc`'s picture with `chafa -f sixels` instead of the ASCII art. The owner chose to
   wait rather than build psmux from source. The old `arndawg.tmux-windows` cannot do it either:
   its panes also run on the inbox console host.
   Already done without waiting (2026-12-10, not yet approved by the owner): psmux 3.4.0 reads
   `PSMUX_CONPTY_DIR`, and `wezterm.lua` points it at VS Code's ConPTY folder when one exists
   (`newer_conpty_dir`; `DOTS_NO_CONPTY=1` turns it off). Checked: panes then run on that
   OpenConsole.exe; a missing folder only makes psmux fall back to the inbox host.
9. **Capture once for real:** `dots capture -DryRun`, then `dots capture` if something should
   go back (winget/Scoop packages outside the manifest are offered too).
10. **Waiting for the owner (2026-12-10).** The key sheet (`prefix ?` opening
   `~/.config/dots/keys.md` in Neovim) was approved and committed on 2026-12-23; on CachyOS it is
   untested (`dots sync` links the new file, then `prefix r`, `prefix ?`). Committed on approval:
   `dots bench`, the faster profile, WezTerm starting psmux, the ConPTY above. Built on Windows
   2026-12-10, waiting for the owner's approval: `dots theme` (tmux colours moved to
   `theme.conf.tmpl`; kitty's `current-theme.conf` is a template, so a copy on Linux: run
   `dots theme` there once and check kitty and tmux look the same as before), and the
   platform work (plain Arch skips the `cachyos` list; Ubuntu adds Homebrew on Linux for what
   apt lacks; macOS gets kitty -> tmux -> zsh with brew). On CachyOS after approval:
   `dots apps --dry-run` must list the same packages as before (151 on HwngPC, compared as a
   set on Windows), `exec zsh` must start clean (the new Homebrew and Oh My Zsh lookups do
   nothing there), and the zsh plugin shims must still load. Ubuntu and macOS never ran it.
11. **Record the results:** update the deferred table and phase rows in `docs/roadmap.md`, and
   section 2 of this file; commit to `main` and push. Report to the owner in Vietnamese.

## 4. Decisions already made

See [memory.md](memory.md) section 3. Do not re-ask them.

## 5. Commands on Windows

```powershell
cd $env:USERPROFILE\.local\share\chezmoi
pwsh -NoProfile -File scripts\windows\dots.ps1 help
pwsh -NoProfile -File scripts\windows\dots.ps1 bootstrap -DryRun -NonInteractive
# Tests and lint (install once: Install-Module Pester -RequiredVersion 5.7.1 -Scope CurrentUser;
# Install-Module PSScriptAnalyzer -RequiredVersion 1.24.0 -Scope CurrentUser)
pwsh -NoProfile -Command "Import-Module Pester -RequiredVersion 5.7.1; Invoke-Pester tests/windows"
pwsh -NoProfile -Command "Invoke-ScriptAnalyzer -Path scripts/windows -Recurse -Settings ./PSScriptAnalyzerSettings.psd1"
```

## 6. Traps already hit

See [memory.md](memory.md) section 5 (PowerShell 5.1 stderr, ASCII sources, `exit 0`,
case-insensitive names, dot-sourced `param()` blocks, JSON arrays on 5.1, Pester and
`Read-Host`, WinRT toasts only on 5.1).

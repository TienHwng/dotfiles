# Design

Target design of the repository. Status tags are defined in [README.md](README.md).
Phases (`Pn`) are defined in [roadmap.md](roadmap.md).

---

## 1. Agreed requirements

These decisions were made with the owner. Do not change them without asking.

| Topic | Decision |
|---|---|
| Starting point | The owner installs the OS by hand. `dots` runs inside a freshly installed, networked OS. |
| Sync model | Restore after reinstall **and** periodic sync: a timer fetches, notifies, and the owner reviews a diff before applying. Nothing is applied silently. |
| Scope | Dotfiles/CLI, GUI app settings, desktop/OS settings, system-level settings. Personal data is out of scope. |
| Cross-OS sharing | Only cross-platform app configs: git, VS Code, Neovim, PowerShell 7, oh-my-posh, fonts, wallpapers. |
| Platforms | Primary: Windows 11, CachyOS. Planned: Arch Linux, Ubuntu desktop (KDE), Ubuntu WSL, macOS, NixOS. Fedora: dropped. |
| Machines | Today: one dual-boot laptop (see reference hardware). Later: more physical machines. Anything that differs per machine (GPU, laptop vs desktop, displays) comes from machine data (hostname, `hasNvidia`, `isLaptop`, …), never from hard-coded values. |
| Windows usage | Admin rights; also used for gaming. Game launchers (e.g. Steam) are installed from the manifest; signing in is a manual checklist item; game saves are personal data and out of scope. |
| Editors | VS Code only, with its own Settings Sync; its settings are not in the repository. Cursor is not used. |
| Prompt | oh-my-posh on zsh and PowerShell 7, one theme for both (today the built-in `montys`). |
| Terminal | Same chain on both OSes: terminal → tmux → shell → fastfetch in the first pane. Linux: kitty → tmux (`.zshrc` starts it) → zsh. Windows: WezTerm (decided 2026-12-09) in kitty's place only (`wezterm.lua` copies `kitty.conf` and `mapping.conf`) → psmux, a native tmux for Windows (winget `marlocarlo.psmux`, the manifest's `tmux` entry), started by the PowerShell profile and reading the same `~/.config/tmux/tmux.conf` through `~/.psmux.conf` → pwsh. `.config/tmux` and `.config/fastfetch` are deployed on both OSes. Windows Terminal stays installed (the *Sync now* button opens it); its look follows WezTerm (the Catppuccin flavor, Meslo 11; WezTerm itself uses 10) through `modify_settings.json`, which sets only those keys and keeps everything else Windows Terminal wrote [Implemented]. Outside WezTerm the fastfetch logo is ASCII art (no kitty image protocol). |
| Packages | One manifest with per-OS name mapping for cross-platform apps; niche apps in per-manager lists. Windows uses **winget** (GUI/system apps) and **Scoop** (CLI tools, Nerd Fonts). No Chocolatey. |
| Windows OS settings | Registry tweaks, debloat/privacy, CLI tools and fonts, NVIDIA and ASUS tools. |
| Interaction | Step-by-step with confirmation, driven by a terminal UI (TUI). |
| Capturing local changes | A TUI lists drift and lets the owner pick what goes back into the repository. |
| Apps with their own sync | VS Code Settings Sync, browsers, Steam, Discord use their own sync. The repository only installs them. |
| Repository | One public GitHub repository (`TienHwng/dotfiles`). System-level config lives in the same repository under `root/` with its own chezmoi instance. |
| System-level apply | A separate `dots` step that always shows a diff and asks. |
| Secrets | Bitwarden. |
| Wallpapers | ~755 MB: a separate **private** repository, plain Git (no LFS: no file is near the 100 MB limit and the set rarely changes), pulled by chezmoi. |
| Backup | `dots backup` keeps a tarball of the repository working tree plus the untracked local chezmoi configs. Restoring a machine is `dots bootstrap`. |

### Reference hardware

ASUS ROG Strix G512LI laptop: Intel i7-10750H, 16 GB RAM, Intel UHD + NVIDIA GTX 1650 Ti
Mobile (Turing, hybrid graphics), two 1920×1080 displays at scale 1 (internal eDP 144 Hz,
external HDMI 200 Hz). Dual-boot with **each OS on its own NVMe and its own ESP**.
The Windows partition uses **BitLocker**, so Linux cannot read it. All shared content
must travel through git or the network, never through the disk.

---

## 2. Architecture

```text
                       ┌──────────────────────────────────┐
                       │ dots  (TUI: Bash + PowerShell 7) │  ← the only entry point
                       └────────────────┬─────────────────┘
   ┌───────────┬───────────┬────────────┼────────────┬────────────┬───────────┐
   ▼           ▼           ▼            ▼            ▼            ▼           ▼
 L1 Identity L2 Packages L3 Dotfiles  L4 Desktop   L5 System    L6 Assets   L7 Sync
 gh +        manifest →  chezmoi      user scope:  chezmoi-root wallpaper   timer +
 Bitwarden   paru/winget (home/)      KDE keys,    (root/),     repo,       capture
             /scoop/apt               HKCU         HKLM,        fonts
                                                   debloat
   └───────────┴───────────┴────────────┴────────────┴────────────┴───────────┘
              machine data: home/.chezmoidata/*.yaml + chezmoi built-ins + prompts
```

Layer `L0` is `dots` itself. Every layer reads the same machine data. chezmoi is the
data source for scripts too: scripts call `chezmoi data --format json` and parse it with
`jq` (Bash) or `ConvertFrom-Json` (PowerShell). No `yq` or extra PowerShell module is needed.

This replaces the earlier service/provider architecture. Do not create
`scripts/<service>/<provider>.sh` directories.

---

## 3. Layers

### L0 — `dots` CLI and bootstrap

| Item | Status |
|---|---|
| `scripts/unix/bootstrap.sh`: prerequisites, chezmoi, repository init, then `dots bootstrap` | `[Implemented]` |
| `scripts/unix/dots` (Bash) with gum prompts and a plain-prompt fallback (`DOTS_NO_GUM=1`); `~/.local/bin/dots` symlink from `home/dot_local/bin/symlink_dots.tmpl` | `[Implemented]` |
| `scripts/windows/bootstrap.ps1`: chezmoi, repository init, then `dots.ps1 bootstrap` | `[Implemented]` |
| `scripts/windows/dots.ps1` with the same commands and steps (gum or `Read-Host`); `dots` function in the shared PowerShell profile | `[Implemented]` |

`dots` exists twice with the same interface: `scripts/unix/dots` (Bash) and
`scripts/windows/dots.ps1` (runs on Windows PowerShell 5.1, which a fresh Windows has, and
PowerShell 7; options are PowerShell-style: `-DryRun`, `-NonInteractive`, `-Skip a,b`). The TUI uses
[gum](https://github.com/charmbracelet/gum), available from pacman, winget, and Scoop.

#### Command reference

| Command | Behaviour | Status |
|---|---|---|
| `dots bootstrap` | Runs L1→L7 in order. Each step: describe → preview/diff → confirm → run. Each step can be skipped or the run stopped. A step that fails stops the run with an error (a dry run in Bash only warns and goes on). Restoring a machine = this command. | `[Implemented]` (Bash and PowerShell): steps apps, git-config (renders `~/.gitconfig`), github-login, fonts, shell-setup, dotfiles (everything except externals), desktop-settings (KDE keys on Linux, HKCU values on Windows), wallpaper (fetches the wallpaper external, sets the wallpaper), auto-check (timer or Scheduled Task), and system-settings (sudo or admin, last; skipped by `-NonInteractive`). Step names say what the step changes (renamed 2026-11-03 from packages, git, accounts, shell, apply, desktop, sync, system; an old name fails and names the new one). The describe part prints, before the preview, what the step does to this computer as a list, what it does not touch, and how to undo it (`Get-StepDetail` / `print_step_detail`; values such as the wallpaper folder come from chezmoi data). The git-config step renders the gh credential helper so `gh auth login` in github-login does not offer to edit `~/.gitconfig`, and github-login comes before anything that clones a private repository; previews run the step with `--dry-run --non-interactive` (apply uses `chezmoi diff`); `--dry-run`, `--non-interactive`, `--skip STEP`; ends with `chezmoi doctor` and the manual checklist |
| `dots <step>` | One bootstrap step on its own (`dots desktop-settings`, `dots wallpaper`, …), with the same preview and question; `--dry-run` / `-DryRun`. | `[Implemented]` (Bash and PowerShell) |
| `dots sync` | Refuses local changes (Linux dotfiles are symlinks into the repository: commit them with `dots capture` first), fetches, shows `git log` and `git diff --stat` of the new commits, asks, `git merge --ff-only`, then runs the steps whose files changed (`packages.yaml` → apps + fonts, `kde.yaml` → desktop-settings, `windows.yaml` → desktop-settings + system-settings on Windows, `.chezmoidata.yaml`/externals → dotfiles + wallpaper, other `home/` files → dotfiles, `kde/` → desktop-settings and `root/`/`pkgbuilds/` → system-settings on Linux), each with its preview and question. Never non-interactive. | `[Implemented]` (Bash and PowerShell) |
| `dots sync --check [--notify]` | Fetch only (no prompts, 60 s timeout); print `behind N, ahead M`. `--notify`: one notification per upstream commit (stamp in `~/.local/state/dots/notified` or `%LOCALAPPDATA%\dots\notified`) with a *Sync now* button. Used by the timer and the Scheduled Task. | `[Implemented]` (`sync.sh`, `sync.ps1`) |
| `dots capture` | One picker (`gum filter --no-limit`, numbered fallback) over what differs from the repository; the chosen items are written back, then `git diff`, a message, commit to `main` and push. Refuses non-interactive runs, other branches, and an already staged index. `--dry-run` only lists. | `[Implemented]` (`capture.sh`: files, re-add, KDE keys, packages; `capture.ps1`: files, re-add, registry values, packages) |
| `dots apps` | The `apps` step: install missing packages from the manifest after showing the list. | `[Implemented]` (Bash and PowerShell) |
| `dots apps --diff` | List packages installed on the machine but absent from the manifest (packages built from `pkgbuilds/` count as known), and manifest packages not installed. `dots capture` offers adding the extras to the manifest or uninstalling them. | `[Implemented]` (Bash `--diff`/`--extra`; PowerShell `dots apps -Diff` through `package-diff.ps1`: `winget export` and Scoop's `apps` folder) |
| `dots system-settings` | System-level step (L5). Always shows a diff. Needs sudo (Linux) or admin (Windows). Never runs non-interactively. | `[Implemented]` (Linux: `setup-system.sh`, boot theme packages then the `root/` instance with sudo; Windows): previews `setup-system.ps1 -DryRun` as the user, asks, then runs it in an administrator window (UAC) unless already elevated; also the last `bootstrap` step, skipped by `-NonInteractive` unless `-DryRun`. |
| `dots status` | Branch, commits behind/ahead (after a quick fetch), files changed in the repository, chezmoi drift, timer or task state. | `[Implemented]` (Bash and PowerShell) |
| `dots theme` | One Catppuccin flavor (latte, frappe, macchiato, mocha) for every terminal app on both OSes. Data: `theme.flavor` in `home/.chezmoidata/theme.yaml`, palettes in `catppuccin.yaml` (copied from the catppuccin/nvim palettes), `.chezmoitemplates/rgb` for `r;g;b`. Rendered: `~/.config/tmux/theme.conf` (every colour of the bar, borders, menus; `tmux.conf` sources it and keeps only the layout, so it stays a symlink on Linux), kitty `current-theme.conf`, Windows Terminal's scheme (`modify_settings.json`), the profile's PSReadLine/`$PSStyle`/ASCII-logo colours, and the one-word `~/.config/dots/theme` that `wezterm.lua` and Neovim's `colorscheme.lua` read (WezTerm watches it). The command previews with `chezmoi diff --override-data(-file)`, writes the `flavor:` line, applies those targets, reloads tmux/psmux (`source-file`) and kitty (`SIGUSR1`), then commits only `theme.yaml` to `main` and pushes (`dots sync` on the other machine runs the `dotfiles` step for it). Not themed: the oh-my-posh prompt. | `[Implemented]` (Bash and PowerShell, 2026-12-10; the Bash side tested with Bats in Git Bash on Windows, not yet on CachyOS; kitty untested) |
| `dots bench` | Startup times of the terminal chain (shell with its config, fastfetch, Neovim, a new tmux/psmux window up to a settled screen), median of N runs, compared with the previous run from a TSV history; its own `-L dots-bench` server only. | `[Implemented]` (Bash and PowerShell, 2026-12-10; the Linux side checked with stand-in commands on Windows, not yet run on CachyOS) |
| `dots doctor` | `chezmoi doctor` plus checks: required tools, Bitwarden agent reachable, sync timer enabled. | `[Implemented]` (Bash and PowerShell). PowerShell also checks the shell setup. Bash: Plasma packages (installed, real files, same as `kde/`, the splash in `ksplashrc` installed, no "Path traversal" refusals in the journal since the last install), required tools (git, chezmoi), optional tools (gum, gitleaks, fzf), manifest readable, Git hooks, system instance config, `chezmoi doctor` (warnings only), the Bitwarden agent and the sync timer or task |
| `dots update` | Upgrade what is installed, each part listed first and confirmed: packages (Linux: `checkupdates` + `paru -Qua`, then `paru -Syu` and the missing manifest packages; Windows: `install-packages.ps1 -Upgrade` for the manifest's WinGet and Scoop packages) and fonts (reinstalled from the latest release; fonts a package or a hand install provides are left alone). Neither `--packages` nor `--fonts` means both. It never pulls or applies the repository; an earlier version ran `chezmoi update`, which applied without asking. | `[Implemented]` (Bash and PowerShell) |
| `dots backup` | Tarball of the repository working tree (including uncommitted work) plus the user and system local chezmoi configs, to a chosen directory. The destination MUST survive the reinstall: an external drive or a cloud folder. Do not rely on the other OS's disk (the Windows disk is BitLocker-encrypted). `dots backup` warns when the destination is on the same disk as the running OS. Run it before wiping a machine. | `[Implemented]` (Bash and PowerShell, `backup.sh`/`backup.ps1`; on Linux the system config is saved as `chezmoi-system.toml`) |
| `dots cleanup` | Remove package-manager and chezmoi caches (on Linux also the chezmoi binary in `~/.local/bin`). | `[Implemented]` (Bash and PowerShell, `cleanup.sh`/`cleanup.ps1`) |

Every mutating command MUST accept `--dry-run` (Bash) / `-DryRun` (PowerShell).

#### First command on a new machine

The script is downloaded, reviewed, then run. It is never piped straight into a shell.

```bash
# CachyOS
curl -fsSLo /tmp/dots-bootstrap.sh https://raw.githubusercontent.com/TienHwng/dotfiles/main/scripts/unix/bootstrap.sh
less /tmp/dots-bootstrap.sh && bash /tmp/dots-bootstrap.sh
```

```powershell
# Windows 11 (Windows PowerShell 5.1 can run this first step)
irm https://raw.githubusercontent.com/TienHwng/dotfiles/main/scripts/windows/bootstrap.ps1 -OutFile $env:TEMP\dots-bootstrap.ps1
notepad $env:TEMP\dots-bootstrap.ps1; & $env:TEMP\dots-bootstrap.ps1
```

The Unix bootstrap script installs the prerequisites and chezmoi, runs `chezmoi init
TienHwng/dotfiles` (public, no auth needed), then hands over to `dots bootstrap`, passing
`--dry-run`, `--non-interactive`, and `--skip-*` through. gum arrives with the apps
step; until then `dots` uses plain prompts.

### L1 — Identity and secrets

| Item | Status |
|---|---|
| Git/SSH identity prompts stored in local chezmoi config | `[Implemented]` |
| `gh` credential helper rendered by `home/dot_gitconfig.tmpl` on every OS when `gh` is on `PATH` | `[Implemented]` |
| `github-login` step: `gh auth login` (HTTPS), Bitwarden SSH agent check, offer to add the key to GitHub, `bw` status | `[Implemented]` |
| `.accounts.ssh.agent`: `bitwarden` (default) or `file` (passphrase-protected key on disk, for headless machines) | `[Implemented]` |
| `~/.ssh/config` and `environment.d` point at the Bitwarden agent (Linux) | `[Implemented]` |
| Bitwarden CLI installed and `[bitwarden] unlock = "auto"` in the chezmoi config | `[Implemented]` |
| Templates that read secrets with `bitwarden*` functions | `[Future]`: no secret is needed yet |
| PoC-3: the agent with git/ssh on a real CachyOS and Windows install | Deferred by the owner (2026-10-28) |

- **GitHub access is HTTPS through `gh`** (owner's choice; remotes stay `https://`).
  `gh auth login --git-protocol https --web` (browser device flow). The git template renders
  `gh auth git-credential` as the credential helper for `https://github.com` and
  `https://gist.github.com` on every OS whenever `gh` is on `PATH` (forward slashes, quoted
  only when the path has spaces, as gh writes it; Windows keeps Git Credential Manager for
  other hosts). This lets git clone private repositories **before** any SSH key exists. Do
  **not** run `gh auth setup-git`: it writes `~/.gitconfig` directly, which the template owns.
  Because the helper is already gh's, `gh auth login` does not ask to set it up; that is why
  the `git-config` step renders `~/.gitconfig` before the `github-login` step logs in.
- **Commit signing:** off (owner's choice).
- **Tokens and API keys:** none are needed yet. When one is, a template calls
  `bitwardenFields` / `bitwarden` (`bitwarden.unlock = "auto"` already makes chezmoi run
  `bw unlock` only when `BW_SESSION` is not set). Account: bitwarden.com (US), the `bw`
  default. Before the first such template lands, the `bw login` check MUST move into a step
  that runs before `dotfiles`, or apply fails on a fresh machine.
- **SSH keys live in the Bitwarden vault** and are served by the Bitwarden desktop SSH agent
  (desktop ≥ 2025.1.2). Private keys never touch the disk.
  - Windows: the *OpenSSH Authentication Agent* service must be disabled. The github-login step
    detects it and points to `dots system-settings`, which disables it (L5).
    Windows OpenSSH (`ssh`, `ssh-add` on `PATH`) talks to Bitwarden's pipe; Git's bundled ssh
    is not used because git talks HTTPS.
  - Linux: the Flatpak build does not support the agent. Use the native package (`bitwarden`
    in the manifest). Socket: `~/.bitwarden-ssh-agent.sock`.
  - `home/dot_ssh/private_config.tmpl` sets `IdentityAgent` to that socket on Linux and lists
    no `IdentityFile`; `home/dot_config/environment.d/ssh-agent.conf.tmpl` sets `SSH_AUTH_SOCK`
    for `ssh-add` and other agent clients.
- `setup-accounts.sh/.ps1` (`--ssh-agent`/`-SshAgent` overrides the data): in `bitwarden` mode
  they check that the agent answers (`ssh-add -L`: 0 keys listed, 1 none, 2 no agent) and holds
  a key, then run `ssh -T git@github.com`; an unknown single key is offered for upload with
  `gh ssh-key add` (needs the `admin:public_key` scope). Interactive runs wait and retry;
  `NON_INTERACTIVE=1` fails when the agent is missing or empty. In `file` mode they keep the old
  behaviour; `--allow-unencrypted-key` stays as the explicit escape hatch.

### L2 — Packages

| Item | Status |
|---|---|
| Manifest `home/.chezmoidata/packages.yaml` (replaced `packages/*.txt`) | `[Implemented]` |
| `scripts/package-list.tmpl` renderer, `manifest_list` (Bash) / `Get-ManifestList` (PowerShell) | `[Implemented]` |
| `install-packages.sh` (paru, apt, brew) and `install-packages.ps1` (winget, then Scoop, then PowerShell Gallery modules) read the manifest | `[Implemented]` |
| `appx:` key: a winget app installed as a Store package winget cannot match (Armoury Crate from the BIOS) counts as installed | `[Implemented]` |
| `install-packages.sh --diff` report (arch, apt, brew) | `[Implemented]` |
| Fonts (`nerdFonts` list) read from the manifest | `[Implemented]` |
| Fedora backend | Removed |
| Add to the manifest or uninstall from the `dots capture` package picker (Linux and Windows), Windows `-Diff` | `[Implemented]` |

Manifest format (`home/.chezmoidata/packages.yaml`):

```yaml
packages:
  # Apps under several managers: one entry, one key per manager that installs it
  mapped:
    - name: neovim
      arch: neovim
      brew: neovim              # no apt key: Ubuntu takes it from Homebrew (aptBrew)
      scoop: neovim             # Windows CLI tools come from Scoop
    - name: wezterm
      gui: true                 # skipped when DOTFILES_HEADLESS=1 (WSL, servers)
      winget: wez.wezterm
    - name: armoury-crate
      vendor: ASUS              # only where the machine's manufacturer contains "ASUS"
      winget: Asus.ArmouryCrate
      appx: B9ECED6F.ArmouryCrate  # installed when this Store package is (winget cannot match it)
  # Packages for one manager only
  arch: [paru, kitty, plymouth]
  apt: [build-essential]
  brew: []
  brewCask: []
  winget: [Microsoft.PowerShell]
  scoop: []                   # "bucket/app" adds the bucket first
  psModules: [Terminal-Icons]   # PowerShell Gallery, per user, for the PowerShell 7 profile
  nerdFonts: [JetBrainsMono]    # Linux: release archive; Windows: Scoop nerd-fonts/<name>-NF
```

How a list is read:

- `scripts/package-list.tmpl` prints, for the list named by `DOTFILES_PACKAGE_LIST`, the
  matching key of every `mapped` entry, then the list of the same name. Run it with
  `chezmoi --source <repo> execute-template`, so scripts need chezmoi but no YAML/JSON
  parser, and PowerShell needs no JSON quoting. Bash wraps it in `manifest_list` (dedupes),
  PowerShell in `Get-ManifestList`.
- An unknown list name renders nothing; an unset `DOTFILES_PACKAGE_LIST` fails.
- `vendor` entries are hardware-specific: they render only when `DOTFILES_VENDOR` contains
  the value, ignoring case. `manifest_list` fills it from `/sys/class/dmi/id/sys_vendor` and
  `Get-ManifestList` from `Win32_ComputerSystem.Manufacturer` (e.g. `ASUSTeK COMPUTER INC.`),
  unless it is already set; so VMs and CI runners skip them.
- In a dry run without chezmoi (fresh machine), the install scripts warn and stop instead of failing.

Rules:

- Manager per platform: CachyOS/Arch → `arch` (paru, `--needed`, never as root);
  Windows → `winget` for GUI/system apps, `scoop` for CLI tools and fonts. Both skip
  packages that are already installed; `-Upgrade` upgrades them instead. Scoop is installed
  per user on first use and refuses an elevated shell. `psModules` install through `pwsh`
  (`Install-Module -Scope CurrentUser`), so they land in PowerShell 7's module folder even
  when `dots` runs under 5.1. A winget entry with `appx:` counts as installed when that Store
  package is, for the install step and `dots apps -Diff` alike, and is never upgraded
  through winget (it updates itself).
  CachyOS also installs the `cachyos` list (packages from its own repository; `ID=cachyos` in
  `/etc/os-release`, `DOTFILES_OS_ID` overrides), so plain Arch is not stopped by packages
  paru cannot find `[Implemented]`. Ubuntu installs `apt`, then Homebrew on Linux for
  `aptBrew`: the `brew` key of every mapped entry without an `apt` key, the tools apt lacks
  or ships too old (Neovim 0.9 on 24.04, LazyVim needs 0.11; oh-my-posh, fastfetch, gum, uv,
  lazygit, yazi, gitleaks); Homebrew is installed first when missing, into
  `/home/linuxbrew/.linuxbrew` (owner's choice 2026-12-10, over per-tool install scripts)
  `[Implemented, untested on Ubuntu]`. macOS → `brew` + `brewCask` `[Implemented, untested]`.
  Planned: `flatpak`/`snap` for Ubuntu GUI apps; NixOS → `nix`. A new manager is a new key,
  with no structural change.
- Put an app in `mapped` as soon as it is installed by two or more managers.
- Packages are **not** installed by chezmoi `run_onchange_` scripts, because every step
  must be confirmed.
- `install-packages.sh --diff` (`make packages-unix-diff`) is read-only. "Explicitly
  installed but not in the manifest" compares with `pacman -Qqe` / `apt-mark showmanual` /
  `brew leaves` + casks; "in the manifest but not installed" compares with every installed
  package (`pacman -Qq`, `dpkg-query`, `brew list`), so dependencies count as installed.
- `tests/manifest.bats` checks that every mapped entry has a unique name and at least one
  package, rendering, the headless and vendor filters, `--diff`, and the font list.

### L3 — Dotfiles (user instance, `home/`)

| Item | Status |
|---|---|
| chezmoi source in `home/` via `.chezmoiroot`, templates for git and SSH | `[Implemented]` |
| OS-aware `.chezmoiignore` | `[Implemented]` |
| Windows targets, `XDG_CONFIG_HOME`, PowerShell profile stub | `[Implemented]` |

- **One config path on both OSes:** on Windows, set the user environment variable
  `XDG_CONFIG_HOME=%USERPROFILE%\.config`. Neovim, oh-my-posh, WezTerm/Alacritty, and git then read
  `~/.config`, so `home/dot_config/nvim` etc. are shared unchanged.
- **`.chezmoiignore` is OS-aware** `[Implemented]`. `.zshrc`, `.oh-my-zsh` and kitty are
  managed on Linux and macOS; Linux-only targets (hypr, fontconfig, `environment.d`, systemd
  units, the system instance config) are ignored on every other OS; tmux and fastfetch are
  shared with Windows; KDE `*rc` files and `.local/share/plasma` are ignored everywhere (managed per key and
  as Plasma packages); Windows-only targets (`AppData`,
  `Documents/PowerShell`, `.wslconfig`, `.config/powershell`, `.config/wezterm`, `.psmux.conf`) are ignored everywhere except Windows.
  `tests/chezmoiignore.bats` checks the managed set per OS by overriding `.chezmoi.os`
  (`chezmoi --override-data '{"chezmoi":{"os":"windows"}}' managed`). New OS-specific files
  MUST be added to the matching list.

- **Windows copies files.** `home/.chezmoi.toml.tmpl` sets `mode = "symlink"` everywhere
  except Windows, where symlinks need Developer Mode or admin rights.
- **PowerShell profile:** OneDrive "Known Folder Move" can relocate `Documents`, so the repo
  does not hard-code `Documents/PowerShell`. The `shell-setup` step (`setup-shell.ps1`) sets
  `XDG_CONFIG_HOME` and writes a small stub to the real `$PROFILE.CurrentUserAllHosts`
  (`[Environment]::GetFolderPath('MyDocuments')\PowerShell\profile.ps1`) that dot-sources the
  chezmoi-managed `~/.config/powershell/profile.ps1`. A different existing file there is moved
  to `profile.ps1.bak-<timestamp>` first. The shared profile defines the `dots` function. That profile starts oh-my-posh with the same theme
  name as `.zshrc` (`OMP_THEME_NAME`, default `montys`), then (each only when present)
  Terminal-Icons (imported on the first idle moment after the prompt, PowerShell.OnIdle, since it
  takes 0.6 s), PSReadLine predictions in a list with Tab menu completion, Catppuccin Mocha
  colours for PSReadLine and `$PSStyle` (written into the profile; the Catppuccin module is no
  longer used), and fastfetch. WezTerm starts `psmux new-session -e DOTS_FASTFETCH=1 ;
  set-option destroy-unattached on` itself (`default_prog`, when `psmux.exe` is on `PATH` and
  `DOTS_NO_TMUX` is unset), which saves a pwsh start; the profile keeps the same start as a
  fallback for an interactive pwsh in WezTerm outside psmux. `~/.psmux.conf` keeps one spare shell
  (`warm-pool-size 1`) instead of three, since each spare loads the profile while the first pane
  does. Startup measured 2026-12-10, a cold psmux session to the prompt: 8.0 s before, 3.4 s after.
  fastfetch then runs in the session's first pane (`DOTS_FASTFETCH`, cleared from the
  session) with an ASCII art logo (`~/.config/fastfetch/logo/ascii/<name>.txt`, `DOTS_FASTFETCH_LOGO`:
  `kuro` by default, `night`, `hwng`, `tnka`, coloured Catppuccin Mocha by the profile), since the console host under every pane
  drops image escapes and psmux 3.4.0 draws no sixel, and in any window outside psmux. fastfetch
  runs once: the number of lines it prints, needed to centre the logo, is cached in
  `%LOCALAPPDATA%\dots\fastfetch-lines.txt` and counted again only when `config.jsonc` or
  fastfetch changes. A real picture
  inside psmux waits for a psmux release with sixel and `conpty-host` [Future]. The profile also reports the current folder with OSC 7 from `LocationChangedAction`. The modules come from
  the manifest's `psModules`, fastfetch from the manifest (Scoop on Windows; moved in from the owner's hand-made
  `Microsoft.PowerShell_profile.ps1` on 2026-10-29; the shell-setup step still warns while that file
  exists).
- Windows-only app configs, when one is managed, live under `home/AppData/…`.
- komorebi, whkd and YASB (tiling on Windows) have managed configs but are **not** in the package
  manifest: `home/komorebi.json`, `home/komorebi.bar.json`, `home/dot_config/whkdrc`,
  `home/dot_config/yasb/`, and `home/create_applications.json` (an empty rules file, since komorebi
  0.1.41 exits when the one it names is missing; `create_` never overwrites the downloaded one).
  Every whkd key is `Ctrl+Win+Alt+<key>`, because whkd takes a key away from every program;
  `tests/windows/Tiling.Tests.ps1` keeps it so. Their colours do not follow `dots theme`.
  `[Implemented]` (configs only; never run with the programs)
- Apps with their own sync are not configured here. `dots bootstrap` ends by printing
  "sign in to sync" reminders for them.
- zsh plugins: `.zshrc` enables `zsh-autosuggestions` and `zsh-syntax-highlighting` through
  shims in `home/dot_oh-my-zsh/custom/plugins` that source the Arch packages, and
  `zsh-history-substring-search`, `auto-notify` (MichaelAquilina/zsh-auto-notify) and
  `you-should-use` (MichaelAquilina/zsh-you-should-use) as `git-repo` externals in
  `.chezmoiexternal.toml.tmpl` (Linux only; the AUR packages are unmaintained or unvoted).
  The `dotfiles` step applies `~/.oh-my-zsh/custom/plugins` as a second target, because its
  main apply excludes externals for the private wallpaper repository. `oh-my-zsh-git`, the two
  plugin packages and `zsh-theme-powerlevel10k` are in the manifest. `.zshrc` pins
  `ZSH_CUSTOM` to `~/.oh-my-zsh/custom`, so the plugins load when Oh My Zsh itself comes from
  `/usr/share`.

### L4 — Desktop settings, user scope

#### KDE Plasma `[Implemented]` (P5a)

Plasma rewrites its `*rc` files constantly, so managing them whole made the repository show
noise. They are now managed **per key from data**; the whole files left the chezmoi source
and are listed in `home/.chezmoiignore` on every OS so nobody adds them back.

```yaml
# home/.chezmoidata/kde.yaml
kde:
  lookAndFeel: org.kde.breezetwilight.desktop      # plasma-apply-lookandfeel --apply
  settings:                                        # one entry per key, every machine
    - { file: kwinrc, group: [NightColor], key: Active, value: "true" }
    - { file: kglobalshortcutsrc, group: [services, kitty.desktop], key: _launch, value: "Meta+T" }
  machines:                                        # keyed by .chezmoi.hostname
    HwngPC:
      settings:                                    # this machine only
        - { file: kcminputrc, group: [Libinput, "1267", "12410", "ELAN1203:00 04F3:307A Touchpad"], key: NaturalScroll, value: "true" }
```

- Current keys (owner's picks): custom global shortcuts (Meta+U shut down, Meta+S /
  Meta+Shift+S walk through activities, Meta+A activity switcher, Meta+Q close, Meta+F maximize,
  Meta+T kitty, Meta+B browser, Meta+1..9 desktops, Tiles editor unbound), KWin (fcitx5 Wayland
  input method, Night Color, nine desktops), look (Breeze Twilight, contrast, Vivaldi as browser and as
  the `mimeapps.list` handler for http/https/html), touchpad and mouse (`kcminputrc`, per
  device, only on `HwngPC`), power (display stays on while on AC), the Kuro splash
  (`ksplashrc` keys; the theme itself is a Plasma package, see below), the lock screen
  (`kscreenlockerrc`: the SDDM Silent theme's `rei.mp4` played by the Smart Video Wallpaper
  Reborn plugin from the manifest), and the fcitx5 input methods (`kde.fcitx5`: layout, list,
  default).
- Plasma packages `[Implemented]` (splash and global themes from the KDE Store) are listed in
  `kde.packages` (`path`, `id`) and kept in the repository at `kde/<path>/<id>`; today the Kuro
  splash (`a2n.kuro`, GPLv3). The desktop-settings step copies the repository copy as real files to
  `~/.local/share/<path>/<id>` when the installed one is missing, differs, or contains
  symlinks. Why not chezmoi: in symlink mode the theme files were links into the repository,
  and KPackage rejects any package file that resolves outside the package directory
  ("Path traversal attempt detected"), so the splash disappeared and the owner had to
  reinstall it with *Get New* (2026-10-29). Why not `kpackagetool6`: Kuro's metadata declares
  `KPackageStructure: Plasma/LookAndFeel/Splash`, which `kpackagetool6` cannot load, so
  `--upgrade` fails ("not installed"). `.local/share/plasma` is ignored by chezmoi;
  `dots capture` offers an installed copy that changed (a *Get New* update) and copies it
  into `kde/`.
- Choosing a global theme in System Settings resets the splash to the theme's own (Breeze,
  the default, so `ksplashrc` ends up empty). Whole-file capture once saved that empty file;
  per key, the `desktop-settings` step applies the theme first and then sets the splash back.
- fcitx5 rewrites `fcitx5/profile` from memory, so a running fcitx5 gets the list over D-Bus
  (`org.fcitx.Fcitx.Controller1.SetInputMethodGroupInfo`, then `SetCurrentIM` for the
  default), as fcitx5-configtool does; without one the step writes the profile keys.
- `scripts/kde-settings.tmpl` renders one line per key (file, groups joined by the ASCII unit
  separator, key, value), like `package-list.tmpl` does for packages.
- Machine-specific keys `[Implemented]`: keys tied to one machine's hardware (a laptop's
  touchpad, a mouse by vendor and product id) go under `kde.machines.<hostname>.settings`,
  keyed by `.chezmoi.hostname`. The template renders the shared `kde.settings` first, then the
  current machine's entries; a machine entry with the same file, groups and key replaces the
  shared one, so a machine can also change a shared value. Other machines never see them.
  `setup-desktop.sh` reads only the rendered lines and does not know about machines. Tests
  set the hostname with `[data.chezmoi] hostname` in the isolated chezmoi config.
- The `desktop-settings` step of `dots` (`scripts/unix/setup-desktop.sh`, after `dotfiles` so the splash
  theme exists, before `wallpaper`) reads each key with `kreadconfig6`, prints
  `file [group] key: current -> new` for the ones that differ, then applies the global theme
  first (it rewrites colors) and writes each key with `kwriteconfig6 --notify` (nested groups:
  repeated `--group`). It reloads KWin with `qdbus6 org.kde.KWin /KWin reconfigure` when a
  `kwinrc` key changed. Global shortcuts (`kglobalshortcutsrc`) also go to the running
  kglobalaccel over D-Bus (`setForeignShortcutKeys`, keys as Qt key codes from `qt_key_code`;
  the changed ones are freed first so they can trade keys) and work at once: written only to
  the file, kglobalaccel, which keeps them in memory, saves its own copy over them. A shortcut
  it cannot take (kglobalaccel not running, an unknown key name), input devices and power
  settings take effect after the next login (Plasma 6 runs kglobalaccel inside KWin, with no
  service to restart). Without Plasma 6 the step does nothing.
  First it removes links in `~/.config` that dangle into `home/` (whole `*rc` files that
  chezmoi symlinked before P5a): `kwriteconfig6` writes nothing through them yet exits 0.
  The owner chose a dots step over a `run_onchange_` script so every change is previewed and
  confirmed. Gate: `features.desktop`.
- `dots capture` compares managed keys (`kreadconfig6`) with the YAML and writes a chosen
  current value back into the entry that applies on this host (`kde.machines.<host>` before
  the shared list).
- `dots capture kde --discover` `[Implemented]` flattens `~/.config/*rc`, `kdeglobals` and
  `mimeapps.list` (minus the globs in `kde.discover.ignore`: applets, panels, activities,
  `*staterc`), waits while the owner changes settings in System Settings, flattens them
  again, and offers every new or changed key (values decoded with `kreadconfig6`; localized
  keys and deletions are left out). Chosen keys are appended to `kde.settings` or to
  `kde.machines.<host>.settings` (created when missing), then committed like any capture.
- The panel on the main screen `[Implemented]` is `kde.panel` in `kde.yaml`: properties
  (location, height, hiding, floating, lengthMode, alignment, opacity) and widgets in order,
  each a plugin id or `{ type, config: { Group: { key: value } } }` with the widget keys to
  keep. `scripts/unix/lib/kde-panel.sh` reads the running panel on screen 0 through
  `qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript` (keys of the `General` and
  `Appearance` groups) and describes both as lines: the properties `kde.yaml` sets, every
  widget's type, and the widget keys `kde.yaml` lists (other keys never count). The
  `desktop-settings` step prints the lines that differ and, after the step's question, removes
  the panels on screen 0 and builds `kde.panel` with a plasmashell script; widget keys it does
  not list go back to their defaults. Without an answer from plasmashell it warns and leaves the
  panel alone. `dots capture` offers a `kde-panel` item that writes the running panel back over
  the `kde.panel` block, keeping the listed widget keys (a new widget gets none). A second
  screen's panels and `plasma-org.kde.plasma.desktop-appletsrc` itself stay manual: the file
  holds per-machine ids and Plasma rewrites it.
- Display layout (KScreen: arrangement, refresh rate, scale) is per machine and per monitor,
  so it is not synced. Values that must be fixed per machine go into machine data
  (`kde.machines` for KDE keys).
- Themes, icons, cursors (~11 MB) stay in the repository or come from packages.

#### Windows user registry (HKCU) `[Implemented]`

```yaml
# home/.chezmoidata/windows.yaml
windows:
  registry:
    user:      # HKCU, applied in L4, no admin
      - { path: 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', name: HideFileExt, type: DWord, value: 0 }
      - { path: 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', name: Hidden, type: DWord, value: 1 }
      - { path: 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', name: AppsUseLightTheme, type: DWord, value: 0 }
    machine:   # HKLM, applied in L5, admin
      - { path: 'HKLM:\SYSTEM\CurrentControlSet\Control\TimeZoneInformation', name: RealTimeIsUniversal, type: DWord, value: 1 }
      - { path: 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power', name: HiberbootEnabled, type: DWord, value: 0 }
```

The Windows side of the `desktop-settings` step is `scripts/windows/setup-registry.ps1 -Scope user`
(`-Scope machine` serves `dots system-settings`). It reads the list with
`chezmoi execute-template '{{ .windows.registry.<scope> | toJson }}'` from the checkout,
prints `path name: current (kind) -> new (kind)` for every value whose data or kind differs,
then writes each with `New-ItemProperty -Force` (creating the key if needed), so a value
stored with another kind is replaced. Types: `DWord`, `QWord`, `String`, `ExpandString`.
Explorer restarts when a key under `\Explorer\` changed. Gate: `features.desktop`. Do
**not** use the DSC v3
`Microsoft.Windows/Registry` resource: Microsoft documents it as a proof of concept, not for
production.

### L5 — System level

#### Linux: system instance (`root/`)

| Item | Status |
|---|---|
| `root/` source, applied manually via `chezmoi-root`/`cmr` in `home/dot_zshrc` | `[Implemented]` |
| Separate config/state directory, root cache, source ownership restored after each `cmr` | `[Implemented]` |
| System config rendered by the user instance from `home/dot_config/chezmoi-root/chezmoi.toml.tmpl` | `[Implemented]` |
| `cmr` review flow (status + diff + confirm), `cmr edit` (edit repo copy as the user, diff, confirm), `cmr capture` (fzf pick of files changed in `/`, `re-add`, templates listed for manual edit) | `[Implemented]` |
| `dots system-settings` on Linux (`scripts/unix/setup-system.sh`): boot theme packages, then status + diff + confirm + apply of `root/` with sudo | `[Implemented]` |
| `root/.chezmoidata/boot.yaml`, GRUB/SDDM/Plymouth templates, pacman drop-in, `run_onchange_after_` hooks, `pkgbuilds/boot-themes` | `[Implemented]` |
| Battery charge limit per machine (`root/.chezmoidata/hardware.yaml`, `hardware.machines.<host>.chargeLimit`), set by `dots system-settings` with `asusctl battery limit` when it differs (ASUS; asusd keeps it across boots, no sudo); `asusctl` and `rog-control-center` are `vendor: ASUS` manifest entries | `[Implemented]` |
| Machine data from the user config copied into the system config | `[Planned]` (no system file needs it yet) |

1. **Separate state.** chezmoi keeps `chezmoistate.boltdb` next to its config file, so the
   system config lives in its own directory, `~/.config/chezmoi-root/chezmoi.toml`. `cmr`
   runs plain `sudo` (not `sudo -E`, preserving only `EDITOR`/`VISUAL`) with
   `--cache=/var/cache/chezmoi-root`, so nothing root-owned lands in the user's home.
   Because `add`/`edit`/`re-add` run as root and create root-owned files in `root/`, `cmr`
   chowns the source back to the user after every command; git does not track ownership and
   chezmoi sets target ownership from the process that writes it, so this is safe.
   `cmr cd` changes directory in the current shell instead of spawning a root shell.
2. **Machine data.** System values live in `root/.chezmoidata/boot.yaml` (GRUB timeout,
   theme, menu resolution and kernel command line, per-distro menu name and first kernel, Plymouth and SDDM
   themes). The user instance renders `~/.config/chezmoi-root/chezmoi.toml` from
   `home/dot_config/chezmoi-root/chezmoi.toml.tmpl`; copying identity data into its `[data]`
   table waits until a system file needs it.
   Read-only lookups that `cmr` runs as the user (`source-path`) pass a throwaway
   `--persistent-state`, because the real state file is root-owned.
   Note: with an empty state file (first run after the move), chezmoi cannot tell that `/` was
   edited by hand and reports ` M` instead of `MM`; review `cmr diff` before the first apply.
3. **Templates per distro/machine.** `root/.chezmoiignore` gates files by distro, so planned
   distros (e.g. Ubuntu, which uses `update-grub`) can be added later.
4. **Prefer drop-ins** (`/etc/sddm.conf.d/`, `/etc/mkinitcpio.conf.d/`, `sysctl.d`,
   `modprobe.d`, systemd `*.d/`). pacman (owner's choice): the options the owner sets
   (`Color`, `ILoveCandy`, `VerbosePkgLists`, `DisableDownloadTimeout`, `ParallelDownloads`;
   no `IgnorePkg` since 2026-12-07) live in `/etc/pacman.d/dots.conf`;
   `root/etc/modify_pacman.conf` is a `chezmoi:modify-template` that keeps the distribution's
   `pacman.conf`, puts `Include = /etc/pacman.d/dots.conf` right after `[options]`, and drops
   `[options]` lines for keys that `dots.conf` sets. The distribution keeps the repository
   sections (CachyOS picks `v3`/`v4`/`znver4` per CPU). Whole files stay where no drop-in
   exists: `/etc/default/grub` and `/etc/grub.d/40_custom` (GRUB has no defaults drop-in on
   Arch), `/etc/sddm.conf` (owned by no package), `/etc/plymouth/plymouthd.conf` (two lines).
   `40_custom` holds Shutdown and Reboot only; the owner dropped the machine-specific rescue
   entry.
5. **Never write to `/usr`.** Files there belong to packages. The 11 Plymouth themes that AUR
   packages in the manifest install (`plymouth-theme-*-git`) left `root/`. The 8 themes no
   package ships (7 GRUB themes, Plymouth `arch-mac-style`) are one split PKGBUILD,
   `pkgbuilds/boot-themes` (one package per theme; the owner keeps all 8). `dots system-settings`
   builds it with `makepkg --nodeps` as the user and installs it with
   `sudo pacman -U --needed --overwrite '<theme dir>/*'`, which lets the packages take over
   files the system instance wrote there before P6. Bump `pkgrel` after changing a theme.
6. **Post-apply hooks** (`root/.chezmoiscripts/run_onchange_after_*.sh.tmpl`, with a hash of
   the rendered source in a comment): `grub-mkconfig -o /boot/grub/grub.cfg` when the GRUB
   defaults or `40_custom` change; `mkinitcpio -P` (or `dracut --regenerate-all --force`) when
   `plymouthd.conf` changes, because the theme is copied into the initramfs.
7. **Policy:** `dots system-settings` is an opt-in, last bootstrap step, interactive only, always with a
   diff: `scripts/unix/setup-system.sh` refuses a real run with `NON_INTERACTIVE=1` or `CI`
   set, and `dots bootstrap --non-interactive` skips the step. `--dry-run` previews as the user
   with a throwaway state file (so hooks always show as pending) and runs no sudo.
   `tests/ownership.bats` allows only `setup-system.sh` to name the system source and forbids
   workflows from calling it; `tests/system.bats` checks the refusals with mocked
   `sudo`/`makepkg`/`pacman`/`chezmoi`. `cmr` in `home/dot_zshrc` stays the manual path
   (`cmr edit`, `cmr capture`).

#### Linux: hardware (reference laptop)

- NVIDIA driver: `chwd` on CachyOS. The GTX 1650 Ti (Turing) supports the open kernel modules.
- Keep **hybrid (PRIME offload)** mode. Use `asusctl` + `rog-control-center` for power
  profiles, fans, and LEDs. Do not depend on `supergfxctl` (reported as being phased out,
  with regressions on recent kernels).
- NVIDIA kernel parameters live in the GRUB template behind a `hasNvidia` data flag.

#### Windows: admin step `[Implemented: P5b]`, NVIDIA App and ASUS tools `[Implemented: P5c]`, debloat `[Planned: P5c]`

Order inside `dots system-settings` on Windows:

1. HKLM values from `windows.registry.machine`. Two of them exist for dual-boot:
   - `RealTimeIsUniversal=1`: Windows reads the hardware clock as UTC, like Linux (owner's
     choice; Linux keeps the default UTC clock).
   - Fast Startup off (`HiberbootEnabled=0`): avoids a half-hibernated Windows.
   `RealTimeIsUniversal` is a DWord (an earlier draft said QWord; DWord is what Windows 10/11
   read). Both take effect after a restart.
2. Disable the OpenSSH Authentication Agent service so the Bitwarden agent works (L1); only
   when `.accounts.ssh.agent` is `bitwarden`.

3. NVIDIA App, only when a GPU with PCI vendor `10DE` is present and no NVIDIA App is
   installed (uninstall entry `NVIDIA app`). Microsoft's winget repository does not carry it
   (its validation runs in Windows Sandbox, which has no NVIDIA GPU), and the owner rejected
   the third-party `winget-extras` source. So `windows.nvidia.app` in `windows.yaml` pins
   version, URL (`us.download.nvidia.com`) and SHA-256; `install-nvidia-app.ps1` downloads,
   checks the hash and a valid `NVIDIA Corporation` Authenticode signature, then runs the
   installer with its own window. The app then updates itself and the driver, so the pin
   only matters for fresh machines.

Steps 1–3 are `scripts/windows/setup-system.ps1`. `dots system-settings` runs it with `-DryRun` as the
user (reading HKLM and the service needs no admin), asks, then starts it elevated with
`Start-Process -Verb RunAs -Wait` (`-PauseOnExit` keeps that window open) unless the shell is
already elevated. Step 4 is planned; step 5 belongs to the apps step.

4. Debloat/privacy with [Win11Debloat](https://github.com/Raphire/Win11Debloat), **pinned to a
   release, checksum-verified**, run with an explicit parameter list stored in the repository
   plus `-Silent -CreateRestorePoint`. Never `-RunDefaults` blindly; never `irm | iex`. The
   release has no asset besides `Get.ps1`, so the pin is the tag's source archive
   (`archive/refs/tags/<tag>.zip`) and its SHA-256. The owner picks the switches after looking
   at the Windows machine; the two they named (hidden files, file extensions) are already HKCU
   values in `windows.yaml`.
5. ASUS tools: the owner keeps Armoury Crate over G-Helper (2026-10-29). It is the
   `Asus.ArmouryCrate` winget entry in the manifest with `vendor: ASUS`, so the apps step
   installs it only on ASUS hardware (L2), not in `dots system-settings`.
6. WSL `[Planned: platform]`: `wsl --install -d Ubuntu`, then run the Unix bootstrap inside;
   `home/dot_wslconfig` is applied on Windows only.

### L6 — Assets

| Item | Status |
|---|---|
| Nerd Fonts via the manifest `nerdFonts` list (Linux: release archives; Windows: Scoop) | `[Implemented]` |
| Linux: fontconfig drop-in `~/.config/fontconfig/conf.d/60-meslo-fallback.conf` sends glyphs Meslo lacks (46 Vietnamese letters) to JetBrainsMono Nerd Font | `[Implemented]` |
| Wallpaper repository + chezmoi external + `wallpaper` step that sets it (KDE, Windows) | `[Implemented]` |
| Repository `TienHwng/wallpapers` created (private) and filled; `~/Pictures/wallpaper` on CachyOS is now its clone (old upstream clone kept as `~/Pictures/wallpaper.upstream`) | Done (2026-10-28) |

- Private repository `TienHwng/wallpapers` (owner's choice over using the public upstream or a
  public fork). The images come from the public `mylinuxforwork/wallpaper` repository
  (GPL-2.0), so its `LICENSE` and a source note stay in the repository.
- Plain Git, **no Git LFS** (owner's decision): 223 images, 754 MB, 3.4 MB on average, the
  largest 26.6 MB. Nothing is near GitHub's 100 MB file limit, the set rarely changes, and LFS
  would add a bandwidth quota (10 GiB/month on Free, about 0.75 GB per clone), storage that
  keeps counting deleted objects, and a `git-lfs` + filter prerequisite on every machine.
  Revisit only if a file approaches 100 MB or images are replaced often (history growth).
- Data (`home/.chezmoidata.yaml`): `features.wallpapers`, `wallpapers.repo`, `wallpapers.dir`
  (`Pictures/wallpaper`), `wallpapers.dirWindows` (`Pictures/wallpapers`: Windows paths ignore
  case, so `Pictures/wallpaper` there is the owner's own `Pictures\WALLPAPER` folder; decided
  2026-11-03), `wallpapers.current` (`space2.jpg`).
- `home/.chezmoiexternal.toml.tmpl` declares a `git-repo` external at `wallpapers.dir` (`wallpapers.dirWindows` on Windows)
  (`clone --depth 1`, `pull --ff-only`, `refreshPeriod = "168h"`) when `features.wallpapers`
  is on. The `dotfiles` step of `dots` excludes externals (`--exclude externals`); the
  `wallpaper` step (`setup-wallpaper.sh/.ps1`) runs `chezmoi apply <dir>` after `github-login`,
  so the private clone has gh's credentials. A plain `chezmoi apply` also fetches it.
- chezmoi runs `git pull` in whatever repository already sits at that path. The wallpaper step
  therefore stops when the directory is a clone of another repository and asks the owner to
  move it away.
- Authentication comes from the `gh` credential helper in the git template (L1).
- Setting the wallpaper: the file name lives in data (`wallpapers.current`). KDE uses
  `plasma-apply-wallpaperimage`. Windows calls `SystemParametersInfo`
  (`SPI_SETDESKWALLPAPER`, saved to the profile) from PowerShell. Hyprland (hyprpaper) is not
  handled. The SDDM login background and the lock screen are part of L5.
- Fonts: Scoop bucket `nerd-fonts` on Windows (per-user, no admin); packages on Arch.

### L7 — Sync `[Implemented: P7a]` and capture `[Implemented: P7b]`

**Repository → machine:**

- Linux: the systemd **user** timer `dots-sync.timer` (2 minutes after the user manager starts,
  i.e. at login, then every 6 hours) runs `dots-sync.service`:
  `dots sync --check --notify`. `notify-send --action=sync='Sync now'` waits for a click;
  *Sync now* opens `$TERMINAL`, kitty or konsole (`--hold`) running `dots sync`; the service has
  `KillMode=process`, or systemd would stop that terminal when the check ends. Unit files
  live in `home/dot_config/systemd/user/` (Linux-only in `.chezmoiignore`); the `auto-check` step
  (`setup-sync.sh`) enables the timer.
- Windows: the Scheduled Task `\dots\dots-sync` (at logon after 2 minutes, then every 6
  hours) runs `conhost.exe --headless powershell.exe -File sync.ps1 -Check -Notify`, so no
  console flashes. The toast uses Windows' own WinRT API from Windows PowerShell 5.1 (the
  owner chose it over the BurntToast module; PowerShell 7 has no WinRT projection, so
  `sync.ps1` re-runs itself under `powershell.exe` for the toast). Its *Sync now* button
  opens the `dots-sync:` URL protocol (HKCU\Software\Classes), which starts Windows Terminal
  with PowerShell 7 running `dots sync`. The `auto-check` step (`setup-sync.ps1`) registers both.
- Neither applies anything. On the dual-boot machine the other OS learns about changes at its
  next login.

**Machine → repository (`dots capture`):** one picker over every source. Packages would
swamp it (CachyOS lists 200+ distribution packages outside the manifest), so they are one
item that opens a second picker.

| Source | Detected by | Action when chosen |
|---|---|---|
| Repository files | `git status --porcelain` (on Linux dotfiles are symlinks into the repository, so edits land here) | `git add` |
| Copied dotfiles | `chezmoi status`, first column `M` (edited since chezmoi wrote them: Windows copy mode, templates and private files on Linux) | `chezmoi re-add`, then `git add` the source; templates are listed for a manual edit |
| Plasma packages (Linux) | `diff -r` of `~/.local/share/<path>/<id>` against `kde/<path>/<id>` for each `kde.packages` entry (installed copies with dangling links are skipped) | Copy the installed package (links followed) over the repository copy |
| KDE keys (Linux) | `kreadconfig6` vs `scripts/kde-settings.tmpl` | Rewrite `value:` of that one-line entry in `kde.yaml` (the host's machine entry first) |
| Registry (Windows) | `Get-RegistryCurrent` vs `windows.yaml` (same kind only) | Rewrite `value:` of that entry in `windows.yaml` |
| Packages | `install-packages.sh --extra` (Arch, apt; packages from `pkgbuilds/` count as known) / `package-diff.ps1` (`winget export`, Scoop apps; fonts as `<font>-NF`) | Add to the manifest (appended to the platform, `winget` or `scoop` list; an empty `[]` becomes a block list), or uninstall (`paru -Rns` / `apt-get remove` / `winget uninstall` / `scoop uninstall`) |

Only the chosen items are staged; the rest stays in the working tree. Then show `git diff`,
ask for a commit message, commit to `main`, and push (owner's choice: captures are small
changes, which go straight to `main`). Answering no unstages everything. It replaced the `chezmoi push` wrapper in `home/dot_zshrc`, which now points to
`dots capture`.

---

## 4. Repository layout

`[Implemented]` paths exist today; the rest are `[Planned]`.

```text
.
├── .chezmoiroot                    # contains "home"           [Implemented]
├── .github/workflows/validate.yml  # CI                         [Implemented]
├── CLAUDE.md                       # agent guide                [Implemented]
├── docs/                           # this documentation         [Implemented]
├── home/                           # user chezmoi source        [Implemented]
│   ├── .chezmoi.toml.tmpl          # identity prompts           [Implemented]
│   ├── .chezmoidata.yaml           # defaults, features.*       [Implemented]
│   ├── .chezmoidata/               # packages.yaml, kde.yaml, windows.yaml [Implemented]
│   ├── .chezmoiexternal.toml.tmpl  # wallpaper repo             [Implemented]
│   ├── .chezmoiignore              # OS-aware                   [Implemented]
│   ├── .chezmoiscripts/            # run_onchange_ scripts      [Planned]
│   ├── dot_config/                 # nvim, kitty, wezterm, ...  [Implemented]
│   │   ├── chezmoi-root/           # system instance config     [Implemented]
│   │   └── systemd/user/           # dots-sync timer + service  [Implemented]
│   ├── dot_config/powershell/      # shared pwsh profile (Windows) [Implemented]
│   ├── AppData/                    # Windows Terminal settings, per key [Implemented]
│   └── dot_wslconfig               # Windows-only               [Planned: platform]
├── root/                           # system chezmoi source      [Implemented]
├── kde/plasma/look-and-feel/      # Plasma packages (Kuro splash), copied by the desktop-settings step [Implemented]
├── pkgbuilds/boot-themes/         # 7 GRUB + 1 Plymouth theme   [Implemented]
├── scripts/
│   ├── package-list.tmpl           # renders one manifest list [Implemented]
│   ├── unix/                       # bootstrap.sh, install-*.sh, setup-*.sh, update.sh,
│   │                               # backup.sh, cleanup.sh, lib/common.sh  [Implemented]
│   │                               # dots, sync.sh, capture.sh, setup-system.sh [Implemented]
│   └── windows/                    # dots.ps1, *.ps1 steps, lib/Common.ps1 [Implemented]
│                                   # sync.ps1, capture.ps1, setup-system.ps1 [Implemented]
├── tests/                          # bats, template validation, windows/*.Tests.ps1 (Pester) [Implemented]
├── PSScriptAnalyzerSettings.psd1   # analyzer rules for scripts/windows [Implemented]
├── Justfile, Makefile              # identical recipes          [Implemented]
└── temp/, misc/                    # gitignored scratch
```

---

## 5. Flows

### 5.1 Freshly installed Windows 11 (owner already installed the OS and signed in)

1. Download and run `bootstrap.ps1` → installs chezmoi into `~\.local\bin` → `chezmoi init
   TienHwng/dotfiles` → `dots.ps1 bootstrap` in the same window (Git, gum, jq and PowerShell 7 come
   with its `apps` step).
2. L1: `gh auth login`; install Bitwarden desktop → **manual step with instructions**: sign in,
   enable the SSH agent.
3. L2: winget + Scoop: list → confirm → install.
4. L3: `chezmoi diff` → confirm → `chezmoi apply` (sets `XDG_CONFIG_HOME`, writes the profile stub).
5. L4: HKCU values (diff table → confirm).
6. L6: pull wallpapers, install fonts, set the wallpaper.
7. L5 (admin, UAC window): HKLM values, Fast Startup off, UTC clock, disable OpenSSH agent
   service, NVIDIA App; later Win11Debloat (P5c). Armoury Crate comes with L2 on ASUS hardware.
8. L7: register the Scheduled Task and the `dots-sync:` protocol (the `auto-check` step).
9. Print the manual checklist: VS Code Settings Sync, browser, Steam, Discord.

### 5.2 Freshly installed CachyOS

Same order. L2 uses paru; L4 applies KDE keys; L5 is `dots system-settings` → boot theme packages →
system instance diff → apply → hooks (GRUB, initramfs); L7 enables the systemd user timer.

### 5.3 Planned platforms

| Platform | Differences |
|---|---|
| Arch Linux | Same as CachyOS without the `cachyos` package list `[Implemented, untested]`; NVIDIA driver chosen without `chwd`. |
| Ubuntu desktop (KDE) | `apt`, then Homebrew on Linux for what apt lacks (`aptBrew`); bootstrap installs git, curl and unzip with apt; Oh My Zsh is a chezmoi external in `~/.local/share/oh-my-zsh` (no package), the zsh plugin shims also look in `/usr/share/<plugin>` and Homebrew's `share` `[Implemented, untested]`. Still planned: `flatpak`/`snap`; Bitwarden from Snap or .deb (not Flatpak); `update-grub`, `update-initramfs -u`; `ubuntu-drivers install`. Kubuntu 26.04 ships Plasma 6.6: verify KDE keys. |
| Ubuntu WSL | Started from the Windows flow. Only L2 (skip `gui: true`), L3 (ignore GUI files), L7. SSH through the Windows agent (`npiperelay`/`wsl-ssh-agent`) or `ssh.exe`. |
| macOS | The Linux chain: kitty → tmux → zsh (owner's choice 2026-12-10): `.zshrc`, `.oh-my-zsh` and `.config/kitty` are managed on macOS too (`.chezmoiignore`); Linux system files are not. `brew` + `brewCask` (kitty, Bitwarden) from the manifest; `.zshrc` loads `brew shellenv`; Oh My Zsh comes from the chezmoi external; bootstrap asks for the Xcode Command Line Tools when git or curl is missing; `dots theme` renders kitty there too. No sync timer (systemd only; a launchd agent is not built) `[Implemented, untested: no Mac]`. |
| NixOS | `nix` key in the manifest; KDE settings may move to plasma-manager. |

---

## 6. Security

- The repository is **public**. It MUST NOT contain secrets, private keys, tokens, Wi-Fi/VPN
  credentials, or machine identity. Identity stays in the untracked local chezmoi config.
- Sensitive values are rendered from Bitwarden at apply time.
- gitleaks runs as a pre-commit hook (`.githooks/pre-commit`, enabled with `make hooks`) and
  scans the full history in CI and in `make validate` (`make secrets`) `[Implemented]`.
- Third-party scripts and installers are pinned to a version and checksum-verified. No
  `irm | iex` or `curl | sh` inside automated flows.
- Review `root/` before committing: no network configuration or credentials.

---

## 7. Testing and CI

| Check | Status |
|---|---|
| Bats tests with isolated `$HOME` and mocked binaries | `[Implemented]` |
| ShellCheck, shfmt (`-i 2 -ci -bn`), Bash syntax | `[Implemented]` |
| Template rendering in a temporary HOME (`tests/validate-templates.sh`) | `[Implemented]` |
| PowerShell parse check | `[Implemented]` |
| Ownership tests (`tests/ownership.bats`) | `[Implemented]` |
| gitleaks (pre-commit hook, `make secrets`, CI history scan) | `[Implemented]` |
| Manifest tests (`tests/manifest.bats`): unique names, at least one package per mapped entry, rendering, headless and vendor filters, `--diff` | `[Implemented]` |
| Pester (`tests/windows`, `make test-windows`) + PSScriptAnalyzer (`make lint-windows`) for `scripts/windows` | `[Implemented]` |
| `windows-latest` job: config rendered with fake prompt values, analyzer, Pester, `bootstrap.ps1 -DryRun -NonInteractive` on Windows PowerShell 5.1 and PowerShell 7 | `[Implemented]` |
| `archlinux` container job, as a regular user: Bats tests, template render, `bootstrap.sh --dry-run --non-interactive` (every step) with fake prompt values, HOME unchanged | `[Implemented]` |
| Ownership test: no script runs `git lfs install` or `gh auth setup-git` | `[Implemented]` |
| Ownership test: only `setup-system.sh` names the system source, never from a workflow; `tests/system.bats` | `[Implemented]` |

Tests MUST never provision the real machine.

---

## 8. Rules for contributors and AI agents

MUST:

- Read [README.md](README.md) (index), then this file, before changing behaviour.
- Keep every mutating path behind `run_or_print` / `run_root_or_print` (Bash) or
  `Invoke-NativeCommand -DryRun` (PowerShell, `lib/Common.ps1`), so a dry run creates or
  modifies nothing.
- Keep `NON_INTERACTIVE=1` prompt-free: `confirm` returns its default, sudo/doas get `-n`,
  missing identity or SSH key is a hard failure.
- Keep templates as the only writers of `~/.gitconfig` and `~/.ssh/config`.
- When adding a template variable, update `home/.chezmoidata.yaml` defaults and the
  `--override-data` / `--promptString` lists in `tests/validate-templates.sh` and
  `tests/ownership.bats`.
- Put lists (packages, KDE keys, registry values) in `home/.chezmoidata/*.yaml`, never inside scripts.
- Add the `if [[ "${BASH_SOURCE[0]}" == "$0" ]]` main guard before unit-testing a script's functions.
- Pass ShellCheck and `shfmt -i 2 -ci -bn`. PowerShell uses 4-space indentation.
- Use the shared logging helpers: Bash `log_step`, `log_success`, `log_warn`, `log_error`, `die`;
  PowerShell `Write-Step`, `Write-Success`, `Write-ToolWarning`, `Stop-Tool`.
- Update the status tag in these documents in the same change that implements a feature.

MUST NOT:

- Install or reinstall an operating system, partition disks, or touch other OS partitions.
- Apply the system instance from CI, tests, or non-interactive runs.
- Run paru/makepkg as root.
- Write into `/usr` outside a package.
- Run `git lfs install`, `gh auth setup-git`, `git config --global`, or anything else that writes files owned by templates.
- Add Chocolatey, Fedora support, or service/provider directories.
- Build `[Future]` items unless the owner asks.

# Roadmap

What exists today, what to build next, and what is still uncertain.
Status tags are defined in [README.md](README.md); designs are in [design.md](design.md).

---

## 1. Current state (`[Implemented]`)

| Area | What exists |
|---|---|
| Dotfiles | chezmoi source in `home/` (`.chezmoiroot`), templates for `~/.gitconfig` and `~/.ssh/config`, identity prompts in `home/.chezmoi.toml.tmpl` |
| Bootstrap (CachyOS/Arch) | `scripts/unix/bootstrap.sh` installs prerequisites and chezmoi, then runs `dots bootstrap` (packages via paru, git, accounts, fonts, shell, apply, wallpaper, each previewed and confirmed) |
| Maintenance | `update.sh`, `backup.sh` (repo tarball + local chezmoi config), `cleanup.sh` (caches) |
| Package data | Manifest `home/.chezmoidata/packages.yaml` read through `scripts/package-list.tmpl`; `install-packages.sh --diff` report |
| Windows | `scripts/windows/bootstrap.ps1` → `dots.ps1 bootstrap` (winget for GUI apps, Scoop for CLI tools and Nerd Fonts, `XDG_CONFIG_HOME`, profile stub → `~/.config/powershell/profile.ps1` with oh-my-posh); Pester + PSScriptAnalyzer + `windows-latest` CI; in daily use on the laptop, not yet run on a fresh Windows install |
| Terminal | `dots theme` (one Catppuccin flavor for every terminal app on both OSes, from `theme.yaml`), `dots bench` (start-up times) |
| System config | `dots system-settings` on Linux: `pkgbuilds/boot-themes` packages, then `root/` (GRUB and SDDM templates, Plymouth theme, pacman drop-in, grub-mkconfig/initramfs hooks) with sudo; `cmr` stays the manual path |
| Quality | Bats and Pester tests, template validation, ShellCheck, shfmt, PSScriptAnalyzer, ownership tests, gitleaks, GitHub Actions (Ubuntu, Arch Linux container, Windows jobs) |
| Commands | `just` / `make` recipes: `bootstrap-unix[-dry]`, `packages-*`, `update-*`, `bootstrap-windows`, `preview`, `doctor`, `syntax`, `test`, `lint`, `templates`, `secrets`, `hooks`, `validate`, `test-windows`, `lint-windows` |

Known gaps in the current state:

- No template reads a Bitwarden secret yet (none is needed).

Deferred owner tasks (the owner postponed these; ask before closing the related phase):

| Since | Task | Closes |
|---|---|---|
| 2026-10-28 | Run `dots.ps1 bootstrap` on the Windows install (PoC-4 checked 2026-10-29: `Documents` is not redirected, `C:\Users\Hwng\Documents`) | P2 |
| 2026-10-28 | PoC-3: install Bitwarden desktop + `bw`, enable the SSH agent, `chezmoi apply`, run the github-login step, `ssh -T git@github.com` (CachyOS and Windows) | P3 |
| 2026-10-28 | On Windows, check that the `wallpaper` step clones `TienHwng/wallpapers` and sets `space2.jpg` | P4 |
| 2026-10-28 | On Windows, run the `desktop-settings` step and `dots system-settings` twice: the second run reports nothing to change; after a reboot into CachyOS and back, both clocks agree | P5b |
| 2026-10-29 | On the Windows machine, go through the current settings with Claude and pick the Win11Debloat switches (the owner recalls only hidden files and file extensions, already in `windows.yaml`) | P5c |
| 2026-10-29 | Run the `auto-check` step on Windows (done on CachyOS: timer enabled); push a commit from the other machine and check that the notification appears and *Sync now* opens `dots sync` | P7a |

---

## 2. Phases

Each phase is one pull request and MUST keep `make validate` green. Primary platforms
(Windows 11, CachyOS) come first; other platforms follow in section 3.

| Phase | Content | Done when |
|---|---|---|
| **P0 Safety** ✅ | OS-aware `.chezmoiignore` (+ `tests/chezmoiignore.bats`); gitleaks pre-commit hook, `make secrets`, CI history scan; system instance config/state in `~/.config/chezmoi-root/`, `cmr` restores source ownership | Done: the managed set for Windows contains no Linux-only file; gitleaks scans pass |
| **P1 Manifest + `dots` (CachyOS)** ✅ | **(a) done:** manifest `home/.chezmoidata/packages.yaml` replaces `packages/*.txt`; install and font scripts read it through `scripts/package-list.tmpl`; `install-packages.sh --diff`; Fedora backend removed; `tests/manifest.bats`. **(b) done:** `dots` (Bash, gum with plain fallback) with `bootstrap`, `packages [--diff]`, `doctor`, `update`, `backup`, `cleanup`; `bootstrap.sh` hands its steps to `dots bootstrap`; `~/.local/bin/dots` symlink; `tests/dots.bats`; archlinux container CI job | A fresh CachyOS VM gets every package from the manifest through `dots bootstrap` |
| **P2 Windows parity** (code done) | **Done:** chezmoi copy mode on Windows, `XDG_CONFIG_HOME`, PowerShell profile stub + shared profile (oh-my-posh, `dots`), winget (GUI) + Scoop (CLI, Nerd Fonts) from the manifest, `dots.ps1` (`bootstrap.ps1` hands over to it), Pester, PSScriptAnalyzer, `windows-latest` CI job. **Left:** the acceptance run on a fresh Windows VM/Sandbox, PoC-4 | A fresh Windows VM/Sandbox completes L2–L3 through `dots.ps1 bootstrap` |
| **P3 Secrets** (code done) | **Done:** `github-login` step: `gh auth login` over HTTPS, gh credential helper on every OS, Bitwarden SSH agent check and key upload, `bw` status; `.accounts.ssh.agent` (`bitwarden`/`file`); ssh config and `environment.d` point at the agent; Bitwarden desktop and CLI in the manifest; `[bitwarden] unlock = "auto"`. **Left:** PoC-3 on real CachyOS and Windows installs (deferred by the owner on 2026-10-28, to revisit later); secret templates when a secret is needed | `ssh -T git@github.com` works with no private key on disk, on both primary OSes |
| **P4 Assets** (code done) | **Done:** wallpaper data and `git-repo` external (plain Git, no LFS), `wallpaper` step (`setup-wallpaper.sh/.ps1`: fetch, refuse a foreign clone, set the wallpaper on KDE and Windows), `git-config` step renders `~/.gitconfig` and `github-login` moved before `dotfiles`, `home/Documents` and `home/Pictures` leftovers removed. private `TienHwng/wallpapers` created and filled, CachyOS clone migrated. **Left:** the acceptance run on Windows (same wallpaper after `dots.ps1 bootstrap`) | Same wallpaper shows on Windows and CachyOS after bootstrap |
| **P5a KDE settings** (code done) | `home/.chezmoidata/kde.yaml` + `desktop-settings` step (`setup-desktop.sh`: current → new per key, `plasma-apply-lookandfeel`, `kwriteconfig6 --notify`, KWin reconfigure); whole `*rc` files removed from the source and ignored; `tests/desktop.bats`. Added 2026-12-09: the main screen's panel as `kde.panel` (compared and rebuilt through plasmashell, captured back) | `git status` stays clean after a day of KDE use |
| **P5b Windows registry + admin step** (code done) | **Done:** `home/.chezmoidata/windows.yaml`; `setup-registry.ps1` (current → new per value, `New-ItemProperty -Force`, Explorer restart) as the Windows `desktop-settings` step (HKCU: file extensions, hidden files, dark apps); `setup-system.ps1` + `dots system-settings` and a last `system-settings` bootstrap step (HKLM `RealTimeIsUniversal=1` DWord, `HiberbootEnabled=0`; OpenSSH Authentication Agent stopped and disabled in `bitwarden` mode); previews as the user, applies in a UAC window, skipped by `-NonInteractive`; `tests/windows/System.Tests.ps1`. **Left:** the acceptance run on Windows | Windows tweaks re-apply idempotently |
| **P5c Windows debloat + drivers** (started) | **Done:** NVIDIA App in `dots system-settings` (`install-nvidia-app.ps1`: only with an NVIDIA GPU and no app yet; installer pinned in `windows.nvidia.app` with SHA-256 and checked for an NVIDIA signature, since winget does not carry it); on the laptop (2026-10-29) the dry run reports `NVIDIA App 11.0.9.565` as installed, and detection ignores components such as `NVIDIA App driver settings`. Armoury Crate kept over G-Helper (owner's choice): `vendor: ASUS` manifest entry, so only ASUS hardware installs it; the BIOS installs it as the Store package `B9ECED6F.ArmouryCrate`, which winget cannot match to `Asus.ArmouryCrate`, so the entry carries `appx:` and counts as installed (checked on the laptop 2026-10-29). **Left:** Win11Debloat (pinned tag archive + SHA-256, explicit switches; switches wait for the owner) | A fresh Windows install ends up debloated with Armoury Crate (ASUS) and the NVIDIA driver |
| **P6 Linux system** ✅ | **Done:** `dots system-settings` + last bootstrap step on Linux (`setup-system.sh`: refuses `NON_INTERACTIVE`/CI, dry-run without sudo); `root/.chezmoidata/boot.yaml`; GRUB and SDDM templates, `plymouthd.conf`, `40_custom` without the rescue entry; pacman options as the drop-in `/etc/pacman.d/dots.conf` included by a modify-template (fixes the broken `IgnorePkg` line); `grub-mkconfig` and initramfs hooks; `root/usr` gone: 11 Plymouth themes come from AUR packages, the other 8 themes are `pkgbuilds/boot-themes`; `tests/system.bats`, ownership test updated. Ran on CachyOS on 2026-10-29: theme packages installed, pacman drop-in in place, rescue entry gone, GRUB/Plymouth/SDDM fine after reboot | `dots system-settings` shows a correct diff and applies it; CI still never touches `root/` |
| **P7a Sync** (code done) | **Done:** `dots sync` (refuses local changes, shows the commits, `merge --ff-only`, then runs the steps whose files changed), `dots sync --check [--notify]` (`sync.sh`/`sync.ps1`: fetch only, one notification per upstream commit with a *Sync now* button), `dots status`, `auto-check` bootstrap step: systemd user timer `dots-sync.timer` (2 min after login, every 6 h) / Scheduled Task `\dots\dots-sync` via `conhost --headless` plus the `dots-sync:` protocol for the button; built-in Windows toast (no BurntToast); doctor checks; `tests/sync.bats`, `tests/windows/Sync.Tests.ps1`. **Left:** real runs on both OSes | A commit pushed from one machine raises a notification on the other at its next login |
| **P7b Capture** (code done) | **Done:** `dots capture` (`capture.sh`, `capture.ps1`): one picker over repository files, chezmoi copies edited by hand (`re-add`; templates listed), KDE keys (value written into the host's entry of `kde.yaml`), registry values (`windows.yaml`), and on Linux a second picker for packages outside the manifest (`install-packages.sh --extra`, appended to the platform list); stages only the chosen items, shows the diff, commits to `main`, pushes; `chezmoi push` wrapper retired; `tests/capture.bats`, `tests/windows/Capture.Tests.ps1`. Also done: `dots capture kde --discover`, add or uninstall from the package picker, Windows packages (`package-diff.ps1`, `dots apps -Diff`). **Left:** real use | A KDE setting change reaches the repository in three commands or fewer |

---

## 3. Planned platforms

Start only after P7, unless the owner reorders.

| Platform | Main work |
|---|---|
| Arch Linux | **Done 2026-12-10 (untested):** CachyOS-only packages moved to the `cachyos` list. **Left:** validate the CachyOS path without `chwd`; NVIDIA driver selection |
| Ubuntu desktop (KDE) | **Done 2026-12-10 (untested):** apt keys filled in, Homebrew on Linux for what apt lacks (`aptBrew`), bootstrap installs git/curl/unzip, Oh My Zsh external, plugin paths. **Left:** `flatpak`/`snap` keys; GRUB/initramfs differences; Bitwarden Snap/.deb; verify KDE keys on Plasma 6.6; a first real run |
| Ubuntu WSL | WSL step in the Windows flow; WSL detection (`.chezmoi.kernel.osrelease` contains `microsoft`); SSH agent bridge |
| macOS | **Done 2026-12-10 (untested, no Mac):** brew keys filled in, kitty → tmux → zsh as on Linux, `brew shellenv` in `.zshrc`, Oh My Zsh external. **Left:** a launchd agent for the sync check; a first real run |
| NixOS | `nix` manifest key; consider plasma-manager for KDE settings |

---

## 4. Future features (`[Future]`)

Do not build these unless the owner asks.

| Feature | Note |
|---|---|
| `winget configure` | Optional `.dsc.yaml` export of the Windows setup |
| Self-update and release automation | Only if the repository is used by others |

Dropped ideas: GUI installer, telemetry, plugin system, service/provider architecture,
Fedora support, Chocolatey.

---

## 5. Open decisions (ask the owner before the related phase)

| Decision | Options | Needed by |
|---|---|---|
| Machine data keys | Final names and values for `hasNvidia`, `isLaptop`, display-related keys once a second physical machine exists | Second machine |

## 6. Proofs of concept to run before the related phase

| ID | Question | How to check | Fallback |
|---|---|---|---|
| PoC-1 (P4) | ~~Does a chezmoi `git-repo` external fetch LFS objects?~~ Dropped: the wallpaper repository does not use LFS. | — | — |
| PoC-2 (P5) | Does `kwriteconfig6` take effect without logging out? | Partly answered: KWin keys reload with `qdbus6 org.kde.KWin /KWin reconfigure`; global shortcuts go live through kglobalaccel's `setForeignShortcutKeys` over D-Bus (2026-12-10; the file alone is overwritten from kglobalaccel's memory). Still to watch: look-and-feel and `kdeglobals` keys live | The step prints a notice for shortcuts |
| PoC-3 (P3) | Does the Bitwarden SSH agent work on CachyOS (native package) and Windows together with git? | `ssh-add -l`, `git push`. **Deferred** by the owner (2026-10-28); steps in README "Machine-specific values and secrets" | Render a key from Bitwarden to disk with mode 600 |
| PoC-4 (P2) | Does the PowerShell profile stub land in the right place when OneDrive redirects `Documents`? | Toggle Known Folder Move in a VM | Set the profile path via environment variable |
| PoC-5 (P5) | Are the pinned Win11Debloat parameters stable across releases? | Read release notes on every bump | Move the needed tweaks into `windows.yaml` |
| PoC-6 (P6) | Does the NVIDIA dGPU runtime-suspend at idle on Wayland with recent CachyOS kernels? | `cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status` | Runtime PM options via `modprobe.d` in `root/` |

## 7. Risks

| Risk | Mitigation |
|---|---|
| Wallpaper repository grows if images are replaced often (plain Git keeps history) | Shallow clones keep machines small; move to LFS only if a file nears 100 MB or churn grows |
| A secret is committed to the public repository | gitleaks pre-commit and CI; Bitwarden-only secrets |
| `supergfxctl` breakage on new kernels | Not used; stay on hybrid mode with `asusctl` |
| Plasma updates rename keys | Capture compares managed keys and reports missing ones |
| Windows feature updates revert registry tweaks | `dots system-settings` is idempotent and can be re-run |

---

## Sources

- chezmoi: [Bitwarden functions](https://chezmoi.io/reference/templates/bitwarden-functions), [Install packages declaratively](https://chezmoi.io/user-guide/advanced/install-packages-declaratively/), [Include files from elsewhere](https://www.chezmoi.io/user-guide/include-files-from-elsewhere/)
- Bitwarden: [SSH Agent](https://bitwarden.com/help/ssh-agent/)
- GitHub: [Git LFS billing](https://docs.github.com/en/billing/concepts/product-billing/git-lfs), [Repository limits](https://docs.github.com/en/enterprise-server@3.19/repositories/creating-and-managing-repositories/repository-limits)
- Windows: [WinGet Configuration](https://learn.microsoft.com/windows/package-manager/configuration), [DSC v3 Registry resource (proof of concept)](https://learn.microsoft.com/en-us/powershell/dsc/reference/tools/registry/config/get?view=dsc-3.0), [Win11Debloat automation](https://github.com/Raphire/Win11Debloat/wiki/Automation), [G-Helper](https://g-helper.com/armoury-crate-alternative/)
- KDE: [plasma-manager](https://github.com/pjones/plasma-manager), [kconfig-to-commands](https://deltona.readthedocs.io/en/latest/commands/admin/kconfig-to-commands.html), [Kubuntu 26.04 (Plasma 6.6)](https://ubuntuhandbook.org/index.php/2026/03/kubuntu-26-04-confirmed-lts/)
- ASUS Linux: [supergfxctl manual](https://asus-linux.org/manual/supergfxctl-manual/), [CachyOS forum: hybrid GPU](https://discuss.cachyos.org/t/fresh-install-kde-plasma-dual-amd-nvidia-graphics-laptop-how-to-switch-gpu/21521), [supergfxctl#178](https://gitlab.com/asus-linux/supergfxctl/-/issues/178)

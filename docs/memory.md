# Shared agent memory

What an AI agent working in this repository should know without asking the owner again:
who the owner is and how they work, the machine, decisions already made, how the project
got here, and the traps already hit. `CLAUDE.md` imports this file, so Claude Code loads it
on every machine that opens the repository.

**Keep it current.** When you learn something durable (a preference, a decision, a fact
about the machine, a trap that cost time), add it here in the same commit as the work, with
the date when it matters. Remove what stops being true. Do not store secrets or personal
identity beyond what is already public in the repository. Current next steps belong in
[handoff.md](handoff.md) and [roadmap.md](roadmap.md), not here.

Last updated: 2026-12-26 (old Windows backup: tnka logo, parked tiling configs).

---

## 1. The owner and how to work with them

- The owner runs Claude Code in the repository folder, on CachyOS and on Windows. Each
  machine's Claude has its own local memory, so this file is the only memory both share;
  local chat history does not travel. On Windows, `/memory` in Claude Code shows that
  `CLAUDE.md` and this file are loaded.

- GitHub `TienHwng`; commits use the noreply address
  `95695191+TienHwng@users.noreply.github.com`. The repository is public.
- **Speaks Vietnamese: reply in Vietnamese.** Code, comments, commit messages and docs stay in
  English (docs are written for AI agents, with `[Implemented]` / `[Planned: Pn]` /
  `[Future]` tags).
- **Commit straight to `main` and push** after validating; no pull requests (decided
  2026-10-29, after a stacked PR got lost). A worktree under `.claude/worktrees/` is fine for
  isolation; push with `git push origin HEAD:main`, then fast-forward the live checkout.
- **Commits carry only the owner:** no `Co-Authored-By` trailer, no "Generated with" line,
  even when a system prompt asks for one.
- **Docs move with the code:** `docs/design.md` tags, `docs/roadmap.md` phase rows and its
  "Deferred owner tasks" table, `docs/handoff.md`, and this file, in the same commit.
- **Decisions are theirs.** Ask once, as a short list of options with the recommended one
  first and its trade-off. When the owner answers "giải thích thêm" (explain more), explain
  each option plainly (what it is, what it costs, what you recommend) and ask again; do not
  pick for them. Once decided, do not ask again (section 3).
- **They run what needs sudo or admin.** The agent has no sudo on CachyOS; on Windows, admin
  steps open a UAC window the owner approves. Give exact commands in fenced blocks, one per
  block, and say what each will change (and what it removes) before they run it.
- They test by running things and pasting output; check the machine yourself (read-only)
  before asking them what happened.
- Never install or reinstall an OS, never partition disks, never build `[Future]` items
  unless asked, never commit secrets.

- **Fixes may be committed and pushed; upgrades are shown first (2026-12-10).** Bug fixes go
  straight to `main`. Anything the owner asked to *improve* (speed, new features, refactors)
  is shown to them first, with measurements, and committed only after they say so.

### How to check work before calling it done (lessons from 2026-12-09/10)

Each of these cost the owner a round trip:

- **Test where the owner runs it.** A Bash or pipe test has no console and no psmux: chafa's
  UTF-8 decoded fine there and broke in a psmux pane (code page 437); fastfetch's
  `terminaltheme` waited 1 s only in a pane. Reproduce in a detached psmux session
  (`psmux new-session -d -s t -x 160 -y 40 "pwsh -NoLogo -NoExit -File script.ps1"`, then
  `psmux capture-pane -p -t t`); `capture-pane -e` keeps the colours.
- **Think through the layer in between.** psmux grabs the mouse (`mouse on`), reports or drops
  terminal queries, and runs every pane on a console host that drops images: check a WezTerm
  binding, an escape sequence or a terminal query against it before shipping.
- **Reproduce a visual bug, then bisect.** Neovim's stray characters came from smear-cursor:
  found by capturing the screen with the plugin on and off, not by guessing.
- **Measure before and after a speed change** (`Measure-Command`, `fastfetch --stat`, removing
  one module at a time) and report numbers.
- **Ask what the owner wants before undoing a look.** The Acrylic blur was removed as a "grey
  bug"; the owner wanted the blur.
- **Shared caches break when two shells start at once** (Terminal-Icons): recover, do not just
  delete once.
- **Say what was not tested**, and on which OS; Linux changes made from Windows are untested.

## 2. The machine

- One laptop, hostname **`HwngPC`** (`.chezmoi.hostname`): ASUS ROG Strix G512LI, Intel
  i7-10750H, 16 GB, Intel UHD + NVIDIA GTX 1650 Ti (hybrid, PRIME offload), two 1080p screens.
- **Dual boot:** CachyOS (KDE Plasma 6 on Wayland, GRUB, Plymouth, SDDM) and Windows 11. The
  Windows NVMe is BitLocker-encrypted, so the OSes share nothing but GitHub. Windows reads the
  hardware clock as UTC.
- CachyOS uses the `x86-64-v3` repositories. The kernel and the NVIDIA driver update with
  everything else: the owner dropped their `IgnorePkg` hold on 2026-12-07 (kernel 7.3.7, NVIDIA
  620.85). Both NVMe drives sit behind Intel RST remapping, so every kernel must ship the
  `intel-nvme-remap` driver (built in on CachyOS 7.3; CachyOS issue #1054 was a kernel that
  lacked it and could not boot). A rescue kernel sits
  in `/boot/rescue-7.2.4`; its GRUB entry was dropped from the repository (machine-specific).
- Live state on CachyOS (2026-10-29): GRUB theme `blackice`, Plymouth `cuts`, SDDM `silent`,
  splash `a2n.kuro` (Kuro the cat), global theme Breeze Twilight, fcitx5 with Vietnamese input
  (lotus by default), terminal kitty, shell zsh with oh-my-posh theme `montys`, browser
  Vivaldi. The `dots-sync.timer` is enabled; the 8 boot theme packages are installed.
- Tools on CachyOS: PowerShell 7.6 with Pester 5.7.1 and PSScriptAnalyzer 1.24.0 (CurrentUser
  scope), so `make test-windows` and `make lint-windows` run there; `gum` is not installed, so
  `dots` prompts in plain text; `gh` is logged in over HTTPS.
- The repository lives at `~/.local/share/chezmoi` (chezmoi **symlink** mode on Linux: most
  dotfiles are links into the repository) and `%USERPROFILE%\.local\share\chezmoi` on Windows
  (**copy** mode; the owner chose the default over `Documents\Code\Tools\dotfiles` on
  2026-10-29: one clone only, out of OneDrive's reach).
- Windows (2026-10-29): Armoury Crate is the BIOS-installed Store package
  `B9ECED6F.ArmouryCrate` (winget cannot match it to `Asus.ArmouryCrate`); NVIDIA App
  11.0.9.565 installed; `Documents` not redirected; many apps and some CLI tools already came
  from winget before `dots`; `Pictures\WALLPAPER` is the owner's own picture folder. Wallpapers are a clone of the private
  `TienHwng/wallpapers` at `~/Pictures/wallpaper` on Linux and `~\Pictures\wallpapers` on
  Windows (`wallpapers.dirWindows`, 2026-11-03), next to that folder, never in it.

## 3. Decisions already made (do not re-ask)

- **Scope:** restore the environment after the owner reinstalls an OS by hand, plus ongoing
  sync. Never install the OS. Personal data is out of scope. Apps with their own sync (VS Code
  Settings Sync, browsers, Steam, Discord) are only installed.
- **Platforms:** primary Windows 11 and CachyOS; planned Arch, Ubuntu KDE, Ubuntu WSL, macOS,
  NixOS, in that order; Fedora dropped.
- **One CLI, `dots`:** every step previews and asks; settings are applied by `dots` steps,
  never by `run_onchange_` scripts. KDE keys and registry values are managed per key, never as
  whole files.
- **Steps say what they do (2026-11-03).** Before its preview, every step prints what it will
  do to this computer (a list), what it does not touch, and how to undo it
  (`Get-StepDetail` in `dots.ps1`, `print_step_detail` in `scripts/unix/dots`); a new step
  needs that text on both OSes. Step names describe the change: `apps`, `git-config`,
  `github-login`, `fonts`, `shell-setup`, `dotfiles`, `desktop-settings`, `wallpaper`,
  `auto-check`, `system-settings` (were `packages`, `git`, `accounts`, `fonts`, `shell`,
  `apply`, `desktop`, `wallpaper`, `sync`, `system`). No aliases: an old name fails and
  names the new one. `dots sync` stays the pull command; the bootstrap `--skip-*` flags kept
  their old spelling.
- **Packages:** one manifest with per-OS names. Windows: winget for GUI apps, Scoop for CLI
  tools and Nerd Fonts, no Chocolatey. Arch: `paru -S --needed`. Hardware tools carry
  `vendor:` (Armoury Crate only on ASUS).
- **Windows apps (2026-12-23):** the owner picked 22 from everything installed on the laptop
  (`packages.yaml`). Left out on purpose, so do not offer them again: Google Drive, Antigravity,
  Prism Launcher, Visual Studio and its Build Tools, Unity Hub, ruff, verible, Python 3.12 and
  3.14, MobaXterm, WinSCP, TigerVNC, Raspberry Pi Imager. Not in winget, installed by hand:
  Vivado/Vitis, Questa Sim, STM32CubeProgrammer, TeX Live, Office 2021, HoYoPlay, Wuthering Waves.
- **Other platforms (2026-12-10):** Ubuntu installs with apt, then Homebrew on Linux for the
  tools apt lacks or ships too old (the `aptBrew` list: mapped entries with `brew` but no `apt`;
  Neovim has no apt key on purpose). macOS uses the Linux chain, kitty → tmux → zsh, with brew.
  CachyOS-only packages live in the `cachyos` list so plain Arch installs. None of this has run
  on a real Ubuntu, Arch or Mac yet.
- **Shells and tools:** PowerShell 7 on Windows (scripts still run on 5.1), oh-my-posh theme
  `montys` on both OSes, no Cursor, VS Code with its own sync.
- **Terminal (2026-12-09):** the same chain on both OSes: terminal → tmux → shell → fastfetch.
  Linux: kitty → tmux (from `.zshrc`). Windows: **WezTerm in kitty's place only**
  (`wezterm.lua` copies kitty: the Catppuccin flavor, Meslo 10 with JetBrainsMono fallback,
  0.05 opacity on a dark Acrylic blur, no title bar, kitty keys) → **psmux** (native tmux for
  Windows, winget `marlocarlo.psmux`), started by the PowerShell profile and reading the owner's
  `tmux.conf` through `~/.psmux.conf`. The first Windows attempt (2026-12-09) rebuilt tmux inside
  WezTerm (leader key, tab bar) and never used the riced tmux.conf; the owner wanted the real
  one. Meslo is in `nerdFonts` for both OSes. No cursor trail in WezTerm. Windows Terminal stays
  installed for the *Sync now* button. Its look matches WezTerm since 2026-12-10 (the owner
  opened it and found Dark+ at 12 pt): `modify_settings.json` sets the Catppuccin scheme
  and Meslo 11 per key (WezTerm went to 10 on 2026-12-10), since Windows Terminal rewrites the file itself. fastfetch's Windows build cannot load chafa as a library (it
  bundles only `lua55.dll`), so inside psmux the profile renders the logo with `chafa.exe` itself.
- **Theme (2026-12-10):** one Catppuccin flavor for all terminal apps on both OSes, chosen with
  `dots theme <flavor>` and stored as `theme.flavor` in `home/.chezmoidata/theme.yaml` (committed
  and pushed by the command, so both machines match). Colours never sit in `tmux.conf` again: they
  live in the template `tmux/theme.conf.tmpl`, so `tmux.conf` stays a plain file (a symlink on
  Linux). kitty's `current-theme.conf` became a template, so on Linux it is a copy now, not a link.
  The oh-my-posh prompt (`montys`) keeps its own colours.
- **Neovim: LazyVim (2026-12-08)**, replacing an untouched kickstart.nvim that broke on any
  plugin update and configured only Lua. `home/dot_config/nvim` is the LazyVim starter; extras
  are listed in the tracked `lazyvim.json` (`:LazyExtras` edits it through the symlink), and
  `lua/config/lazy.lua` explains why each is on. Extras: lang python, clangd, tex, markdown,
  yaml, json, toml, git; `ui.edgy`; `editor.neo-tree` (file tree with Files/Buffers/Git tabs, in
  edgy's left panel, replacing `snacks.explorer`; edgy's slide animation is off in `ui.lua`: the
  30 fps default felt like lag, and sped up it looked no different from none); `dap.core` (debugpy, codelldb);
  `editor.harpoon2`; `coding.luasnip` (LaTeX snippets in `luasnippets/tex.lua`: math ones fire
  only inside math, detected by vimtex, and not after a `\`; autosnippets on in
  `lua/plugins/luasnip.lua`; `mk`/`dm` stay off in verbatim, listings and `\texttt{}`);
  `ui.alpha` (start screen, replacing `snacks.dashboard`); `ui.smear-cursor` on Windows only and
  never inside psmux, where it left stray characters on screen (`lua/plugins/smear-cursor.lua`;
  kitty draws its own trail). Kept by choice: snacks.picker,
  blink.cmp, mini.pairs, ts-comments, mini.icons, snacks.indent, persistence.nvim; telescope and
  auto-session are noted in `lazy.lua` as possible later switches. Bash and SystemVerilog
  (verible) in `lua/plugins/languages.lua`; im-select.nvim in `lua/plugins/im-select.lua`
  (fcitx5 to `keyboard-us` on leaving insert mode, the previous input method back on entering
  it; skipped without `fcitx5-remote`); Catppuccin Mocha to match kitty and tmux.
  `lazy-lock.json` stays in the repository. Ctrl+h/j/k/l cross Neovim splits and tmux panes
  (2026-12-09): smart-splits.nvim 3 with its separate `backend-tmux` plugin
  (`lua/plugins/smart-splits.lua`) and matching `bind -n C-h ...` lines in `tmux.conf`; both
  stop at the edge; prefix Ctrl+l clears the shell. Also offered for tmux/nvim, the owner
  picks later: a project switcher (sesh), popups, tmux-resurrect, tmux-thumbs, more LazyVim
  extras (test, overseer, yanky, inc-rename, dial, mini-files), claudecode.nvim.
- **ASUS on Linux (2026-12-09):** `asusctl` and ROG Control Center (`vendor: ASUS`); battery
  charge limit 80% on HwngPC (`root/.chezmoidata/hardware.yaml`, set by `dots system-settings`
  through asusd, no sudo; `asusctl battery oneshot` for a full charge before a trip). Meta+V
  already opens the clipboard history (KDE default). Klassy, rounded corners, Timeshift, a
  drop-down kitty on F12, Krohnkite and Atuin were offered: the owner reads up first and asks
  later.
- **Office and PDF (2026-12-09):** Okular, LibreOffice and its Vietnamese interface pack
  (`libreoffice-fresh-vi`; the interface still follows the `en_US` locale until switched in
  Tools > Options > Language Settings) on Arch only; Windows installs neither (the owner's
  choice).
- **KDE panel (2026-12-09):** only the main screen's panel is managed, as `kde.panel` in
  `kde.yaml` (`scripts/unix/lib/kde-panel.sh`): `dots desktop-settings` compares it with the
  running panel and rebuilds it (remove, then build) after asking; `dots capture` writes the
  running one back. The second screen has no panel, by choice. The whole
  `plasma-org.kde.plasma.desktop-appletsrc` stays ignored.
- **Old Windows backup (2026-12-26)**, `C:\.Backup\Working On\back up\User - Hung`, reviewed: the
  fastfetch logo `tnka` came in next to the others (the owner wants more logos to choose from,
  never one replacing another). komorebi, whkd and YASB: configs only, parked in the repository and
  **not** in the manifest; the owner may install them one day and nothing may break then, so all
  whkd keys are `Ctrl+Win+Alt` (their UniKey switches on Ctrl+Shift, Windows' input language on
  Alt+Shift). The rest of that folder (wezterm, cava, jgit, cagent) is obsolete.
- **Identity:** Git over HTTPS through `gh`, no commit signing. Bitwarden (bitwarden.com, US)
  serves SSH keys through its SSH agent; no secret templates yet. Testing the agent (PoC-3) is
  deferred by the owner.
- **Wallpapers:** private repository `TienHwng/wallpapers`, plain Git (LFS dropped), default
  `space2.jpg`.
- **Windows system:** UTC hardware clock (`RealTimeIsUniversal=1`), Fast Startup off, OpenSSH
  Authentication Agent off; NVIDIA App from nvidia.com pinned by version, SHA-256 and signature
  (not in official winget; the third-party `winget-extras` source was rejected); keep Armoury
  Crate (not G-Helper); Win11Debloat switches to be chosen together on Windows (the owner only
  remembers "show hidden files" and "show file extensions", already HKCU values).
- **Linux system:** a second chezmoi instance for `/` (`root/`), applied only by `dots system-settings`;
  all 8 boot themes no package ships are packaged in `pkgbuilds/boot-themes`; pacman options
  live in a drop-in; Plymouth themes that AUR packages ship come from the manifest.
- **Lock screen (2026-11-28):** the SDDM Silent video (`/usr/share/sddm/themes/silent/backgrounds/rei.mp4`)
  as the lock screen wallpaper, through the AUR plugin `plasma6-wallpapers-smart-video-wallpaper-reborn`
  and two `kscreenlockerrc` keys in `kde.yaml`. If it is not good enough, the owner may later
  want Silent's QML ported into a lock-screen-only look-and-feel package (not started).
- **Plasma packages:** the Kuro splash is kept in `kde/plasma/look-and-feel/a2n.kuro` and
  copied as real files by the desktop step; never as chezmoi symlinks (section 5).
- **Sync:** check at login and every 6 hours, notify only, with a *Sync now* button; Windows
  toast through the built-in API (no BurntToast). `dots capture` commits to `main` and pushes.
- **Repository changes arrive only through `dots sync`** (shows the commits, asks).
  `dots update` only upgrades installed packages and fonts; it used to run `chezmoi update`,
  which pulled and applied without asking (changed 2026-10-29).
- **Docs:** English, flat `docs/` (README index, vision, design, roadmap, usage, handoff,
  memory). `docs/usage.md` is the owner's guide to `dots`; update it with every command change.

## 4. How the project got here

- 2025-10 to 2026-08: a plain chezmoi backup of the owner's CachyOS setup (whole KDE `*rc`
  files, a `root/` snapshot applied by hand with `cmr`, 48 MB of themes under `root/usr`).
- 2026-10-28: the owner asked for one tool covering both OSes. Docs rewritten into vision,
  design and roadmap; phases P0 (safety) to P4 (wallpapers) built, with Pester, Bats, and
  Ubuntu, Arch and Windows CI.
- 2026-10-29: P5 (KDE keys, Windows registry, `dots system` on both OSes, NVIDIA App, Armoury
  Crate), P6 (Linux system instance, boot theme packages, pacman drop-in) and P7 (`dots sync`,
  the timer and task, `dots capture`, KDE key discovery, Windows packages). The owner ran
  `dots system` and enabled the timer on CachyOS. The work moved from PRs to direct commits.
  The Kuro splash had vanished because Plasma refuses symlinked package files; it moved out of
  the chezmoi source into `kde/`, copied by the desktop step.
- 2026-10-29 to 2026-11-03, first Windows session: Store-package (`appx:`) detection,
  PowerShell Gallery modules, the shared PowerShell profile, LF line endings through
  `.gitattributes`; the owner asked for each step to say what it does to the computer and
  for clearer step names (section 3).
- Next: the Windows run-through ([handoff.md](handoff.md)), then the planned platforms.

### KDE breakages so far (all on CachyOS, all from chezmoi symlink mode, on since 2026-07-28)

Symlink mode makes most dotfiles links into the repository. KDE does not cope with that, and
it failed three times in three different ways. None of them came from a CachyOS update:
`kpackage` 6.31 arrived on 2026-10-16, and the splash still worked at the 2026-10-29 09:38
login.

1. **Splash reset (before 2026-10-28).** Picking a global theme in System Settings resets
   the splash to the theme's own (Breeze), which empties `ksplashrc`. The repository then
   held the whole `ksplashrc`, captured empty, so every apply wrote the empty file back.
   Fixed in P5a: KDE settings are per-key values in `kde.yaml`
   (`ksplashrc` `Theme=a2n.kuro`, `Engine=KSplashQML`), and whole `*rc` files are ignored.
2. **Dangling `*rc` links (2026-10-28/29).** After P5a removed the whole `*rc` files from
   the source, `~/.config/kwinrc` and friends were still links to files that no longer
   existed. `kwriteconfig6` writes nothing through a dangling link yet exits 0, so KWin lost
   the fcitx5 input method and Vietnamese typing stopped. Fixed: the desktop step deletes
   links in `~/.config` that dangle into `home/` (commit `a2b4533`).
3. **Splash refused (2026-10-29).** The owner had installed Kuro with *Get New* on
   2026-08-26 (real files). A `chezmoi apply` at 09:52 on 2026-10-29 replaced them with links
   into the repository, and from the next login (16:07) `ksplashqml` logged "Path traversal
   attempt detected … is not inside …" and showed no splash. KPackage refuses package files
   that resolve outside the package directory. The owner reinstalled Kuro with *Get New* at
   20:42. Fixed: the theme lives in `kde/`, the desktop step copies it as real files,
   chezmoi ignores `.local/share/plasma`, and `dots doctor` watches for it (commits
   `0d46c1a`, `b08842f`, `feee2e1`).

The user journal keeps only a few boots (2026-10-28 onwards on 2026-10-29), so look early.
`/var/log/pacman.log` has the full update history (`grep '] upgraded kpackage '`).

## 5. Traps already hit

General:

- **chezmoi symlink mode vs apps that read or rewrite files.** Plasma rewrites `*rc` files
  (links become real files, the repository stops seeing changes). KPackage refuses package
  files that are symlinks out of the package directory (journal: "Path traversal attempt
  detected: … is not inside …"), so a linked splash theme simply vanished and the owner had to
  reinstall it with *Get New*. Manage such things per key (`kde.yaml`) or as packages copied
  as real files from `kde/`, never as linked files. `kpackagetool6 --upgrade` fails for Kuro
  (its `KPackageStructure` is `Plasma/LookAndFeel/Splash`), so the desktop step copies.
- Guards against the splash breaking again: chezmoi ignores `.local/share/plasma`
  (`tests/chezmoiignore.bats`), the desktop step reinstalls a package that is missing,
  differs or contains symlinks (`tests/desktop.bats`), and `dots doctor` checks the packages,
  the splash in `ksplashrc`, and the journal for "Path traversal" refusals. If it breaks
  anyway: `dots doctor`, then `dots desktop-settings`; if the owner reinstalls it with *Get New*,
  `dots capture` keeps that copy.
- **Fonts (2026-12-07).** Meslo Nerd Font lacks 46 Vietnamese letters (ả, ấ, ổ, ử, ...);
  JetBrainsMono Nerd Font has all of them, FiraCode lacks 94. VS Code (synced by Settings Sync,
  not the repository) uses JetBrainsMono for the editor and terminal; kitty keeps Meslo, and the
  fontconfig drop-in `conf.d/60-meslo-fallback.conf` makes JetBrainsMono its first fallback. KDE
  System Settings rewrites `~/.config/fontconfig/fonts.conf`, so never manage that file whole.
- **KWin reconfigure is not enough (2026-12-08).** `qdbus6 org.kde.KWin /KWin reconfigure` does
  not load an effect just enabled in `kwinrc [Plugins]` (use `/Effects loadEffect <name>`) nor
  add desktops after `[Desktops] Number` grows (use `/VirtualDesktopManager createDesktop`); both
  apply at the next login, and the desktop step says so. Nine desktops (copied from a friend's
  setup, with Meta+1..9) make the panel's Pager widget sprawl; the owner's panel has no Pager.
- **Global shortcuts written only to `kglobalshortcutsrc` never last (2026-12-09/10).** KWin's
  kglobalaccel keeps them in memory and saves the whole file whenever one changes and at logout:
  rebuilding the panel (the menu registers Alt+F1) reverted eight `kde.yaml` shortcuts, and
  after the rerun the logout reverted them again. The desktop step now also sends each one to
  kglobalaccel (`busctl ... setForeignShortcutKeys 'asa(ai)'`, Qt key codes: modifiers
  Shift 0x02000000, Ctrl 0x04000000, Alt 0x08000000, Meta 0x10000000 plus the key; read them
  back with `shortcutKeys`), freeing the changed ones first since kglobalaccel refuses a key
  another action holds. They work at once, no login.
- **A widget added by plasmashell script reads its settings once (2026-12-09).** Settings written
  with `writeConfig` after `addWidget` stayed in the file but the task manager showed no
  launchers until `reloadConfig()`; the menu's Alt+F1 is the widget's `globalShortcut`, not a
  config key.
- **A new file in the chezmoi source is not live until `chezmoi apply` (2026-12-09).** Symlink
  mode links each file, not the folder: `~/.config/nvim/lua/plugins/` held no link to a new
  plugin spec, so `Lazy! install` silently installed nothing. Apply the new target first.
- **smart-splits.nvim 3 ships no multiplexer support (2026-12-09):** the tmux side is the plugin
  `smart-splits-nvim/backend-tmux` (`main = "smart-splits-backend-tmux"`), named in
  `mux.backend`; options moved under `move`/`mux`. Testing tmux bindings needs a real client:
  `tmux send-keys` types into the pane and skips the root key table (`send-keys -c <client> -K`).
- **LazyVim extras belong in `lazyvim.json`, not in `lazy.lua` imports (2026-12-08).** LazyVim
  sorts the extras it reads from `lazyvim.json` together with its default extras (alpha before
  the default `snacks_picker`, neo-tree before edgy, `dap.core` first). Imports written in
  `lazy.lua` load after the defaults: `ui.alpha` then failed at start ("attempt to call field
  'button'"), shown only as a notification. Check start-up with a real terminal
  (`script -qc nvim`) and `Snacks.notifier.get_history()`; headless runs never show the start screen.
- **Neovim headless installs (2026-12-08).** mason-lspconfig skips `ensure_installed` when
  Neovim runs headless, so `nvim --headless` installs plugins and Mason tools but no language
  servers; the first real start installs them (or install them through `mason-registry`:
  `get_package(name):install({}, callback)` and `vim.wait` for the callback; `:MasonInstall`
  is not defined yet in `+cmd` arguments, and exiting early aborts the install).
  `Lazy! sync` updates every plugin and rewrites the tracked `lazy-lock.json`; use
  `Lazy! restore` to install exactly the locked versions. LazyVim installs the tree-sitter CLI
  through Mason; parsers need a C compiler (gcc on CachyOS; on Windows, see handoff.md).
- When the owner reports something broken, look in the journal first
  (`journalctl --user -o cat | grep -a -i <name>`); the cause is usually logged.
- `chezmoi diff` never clones `git-repo` externals; the apply step excludes externals (the
  wallpaper repository needs the gh login first) and applies the zsh plugin externals as a
  separate target.
- A pull request merged into a branch that was already merged never reaches `main` (PR #6);
  check `git merge-base --is-ancestor` when something "merged" seems missing.
- `/boot/grub/grub.cfg` is readable by root only: ask the owner, or check through `dots`.
- The agent's own `git pull` of the live checkout means the sync timer has nothing to report;
  to test notifications, change something on GitHub first.

Bash and tools:

- **`cmd || ...` turns `set -e` off inside `cmd`, functions included (2026-12-23).**
  `run_steps ... || return 0` made `dots bootstrap` go on after a failed step, print "Bootstrap
  complete" and exit 0; `git-config` even wrote a `~/.gitconfig` with no name. `run_steps` now
  calls `step_failed` (die) itself, and commands in `run_step` that must stop it need `|| return`.
- **Tab-separated records lose values that hold a tab (2026-12-23).** KDE shortcuts with two keys
  are `Alt+F4<TAB>Meta+Q,...`: `dots capture` wrote only `Alt+F4` back into `kde.yaml`. The
  payload now carries `TAB_MARK` instead, and YAML gets `\t`.
- `git status --porcelain` quotes names with spaces or accents; use `-z` (Bash) or
  `ConvertFrom-GitPath` (PowerShell, where the console code page garbles raw UTF-8).
- A `Type=oneshot` systemd service kills what it started when it ends, a terminal opened with `&`
  and `disown` too: `dots-sync.service` sets `KillMode=process` for the *Sync now* terminal
  (2026-12-23, from systemd's documented behaviour; not yet clicked on CachyOS).
- `awk -v` expands backslashes; pass values through `ENVIRON` when they may contain them.
- `printf '- ...'` takes the format for an option: use `printf -- '- ...'`.
- `scripts/unix/lib/common.sh` is Bash; source it from `bash`, not from the owner's zsh.
- `kreadconfig6` decodes KConfig escapes that the raw `*rc` file keeps; read values through it.
- In Bats, keep the commands that a test must not see out of `PATH` with mocks, and use
  `DOTS_TTY` for answers when stdin carries data.

PowerShell:

- Windows PowerShell 5.1 turns native stderr into a terminating error under
  `$ErrorActionPreference = 'Stop'`: set `Continue` locally around native calls.
- Keep `.ps1` sources ASCII (5.1 reads BOM-less files as ANSI).
- End scripts with `exit 0`: probes leave a non-zero `$LASTEXITCODE`.
- Variable names are case-insensitive: a `$Step` parameter and a `$step` loop variable are the
  same variable. A scriptblock passed to a function resolves its variables in that function
  first: a `$command` read inside `Invoke-PackageCommand -Command { ... }` is the scriptblock.
- Dot-sourcing a script with a `param()` block rebinds those parameters in the caller, and its
  functions then read those copies, not `$script:` ones a test sets: keep a script's request in
  `$script:` variables (`theme.ps1`) when tests must change it.
- PowerShell 7 reads `"$to?"` as the variable `to?` (unset, an error under StrictMode): write
  `"$($to)?"`. Windows PowerShell 5.1 strips the double quotes inside a JSON argument to a native
  command: pass JSON through a file (`chezmoi --override-data-file`).
- On 5.1, `ConvertFrom-Json` emits a JSON array as one object: enumerate it.
- Pester `Mock Read-Host` can break after another test file defined a global `Read-Host`:
  wrap prompts in a small function and mock that.
- Step functions may write to the pipeline: never use their output as a return value.
- A `switch` runs every clause that matches, not just the first: `dots apps` matched both
  `'apps'` and the step clause and installed twice. End such clauses with `break`.
- Windows paths ignore case: `Pictures\wallpaper` is the owner's existing `Pictures\WALLPAPER`,
  so the Windows clone lives at `Pictures\wallpapers` (`wallpapers.dirWindows`).
- Git for Windows sets `core.autocrlf=true` system-wide, so the bootstrap clone got CRLF files;
  once the `git-config` step (then `git`) rendered `~/.gitconfig` (`autocrlf=false`), 28 files showed as modified
  and `dots sync` refused to run (2026-10-29). Fixed with `* text=auto eol=lf` in
  `.gitattributes`; keep it.
- On a fresh Windows, the owner's first bootstrap stopped early: the `shell-setup` step (then `shell`)
  never ran, so `dots` was undefined in pwsh. `dots doctor` shows it ("Profile stub");
  `dots shell-setup` fixes it.
- `dots` asks `[Y]es / [s]kip / [q]uit` and Enter means yes. The owner wants to understand each
  step before accepting: run the dry-run first and explain what it changes on this machine.
- A child `pwsh` on Windows takes `$HOME` from the profile folder, not `$env:HOME`: tests
  that run a script in a child process are not isolated from the real profile there.
- WinRT toasts work only in Windows PowerShell 5.1; PowerShell 7 has no WinRT projection.
- **WezTerm smoothness (2026-12-09).** The default `max_fps` 60 felt laggy on the 200 Hz external
  screen; `wezterm.lua` sets 200. `front_end = "WebGpu"` drew the window opaque grey on Windows
  (no 0.85 opacity), so the default OpenGL stays. psmux adds a second ConPTY hop to every key (its panes run on the inbox console host,
  which holds pwsh keys about 16 ms; `wezterm.lua` sets `PSMUX_CONPTY_DIR` to VS Code's newer
  OpenConsole when present, 2026-12-10; a send-keys harness could not resolve the difference);
  compare with `$env:DOTS_NO_TMUX = '1'; wezterm start` when judging lag.
- **Slow WezTerm start on Windows (2026-12-10): 8 s to the prompt.** Causes, measured in a psmux
  pane: fastfetch's `terminaltheme` waited 1.1 s for a reply psmux never passes on, and fastfetch
  ran twice; psmux's three spare shells (`warm-pool-size`, default 3) load the whole profile at
  the same moment as the first pane, making everything 2-4x slower; Terminal-Icons 0.6 s,
  Catppuccin 0.2 s, `Get-Module -ListAvailable` scans; WezTerm started a pwsh only to start psmux.
  Now 3.4 s. What is left: pwsh itself 0.7 s, oh-my-posh 0.35 s (it caches its own init script
  already), fastfetch 0.5 s. Measure with a cold psmux server on its own socket
  (`SHELL= psmux -L bench new-session -d ...`, poll `capture-pane` for the prompt).
- **WezTerm opacity (2026-12-10).** At kitty's 0.85 on top of Acrylic nothing behind the window
  could be made out (Acrylic blurs harder than KWin and tints), nor at 0.7. Once the tint was
  dark the owner tried 0.9 to 0.05 and kept 0.05 (the blur does the work). Acrylic's blur
  strength cannot be set; the Windows 10 blur (accent policy) turned the window opaque. Windows
  shows a solid grey instead of the blur while the window is unfocused; no WezTerm option.
- **No real picture inside psmux yet (2026-12-10).** The owner chose ASCII art logos
  (`fastfetch/logo/ascii`) until a psmux release has sixel and `conpty-host`; see handoff.md.
- **WezTerm blur (2026-12-09).** Plain 0.85 opacity let text in windows underneath show through
  sharp, which the owner found hard to read: kitty blurs what is behind. So `wezterm.lua` uses
  `win32_system_backdrop = "Acrylic"` (blur) with the 0.85 opacity. Acrylic adds a Windows tint:
  light grey while `AppsUseLightTheme=1` (Windows had it; `windows.yaml` wants 0, applied by
  `dots desktop-settings`). `win32_acrylic_accent_color` made no visible difference in a test.
  The tint follows each window's own `DWMWA_USE_IMMERSIVE_DARK_MODE` flag, which WezTerm sets
  from the app mode and offers no option for; the owner wanted WezTerm dark without changing
  Windows (2026-12-10), so `wezterm.lua` runs `~/.config/wezterm/dark-backdrop.ps1` on
  `window-config-reloaded` to set the flag from the flavor (backdrop 121 grey -> 57). Check it
  with `DwmGetWindowAttribute(hwnd, 20)`: screen captures of a window behind VS Code show VS Code.
- **Neovim on Windows, first setup (2026-12-09).** Errors on every `:` command ("Query error at
  113:4. Invalid node type \"tab\"", from noice's cmdline highlighting) came from tree-sitter
  parsers older than the queries after `Lazy! restore`; they rebuild only once Mason's
  `tree-sitter-cli` exists. Mason installs kept ending "Installation was aborted": several nvim
  windows were open at once, and headless runs quit early. An aborted install leaves links
  (`mason/bin/codelldb.cmd`, `mason/opt/lldb`) that block the next one ("is already linked");
  delete them and install again. The language servers were never installed by
  mason-lspconfig on Windows; they were installed through `mason-registry` (bashls, clangd,
  jsonls, marksman, pyright, ruff, taplo, texlab, verible, yamlls; verible has a Windows build).
- **psmux panes load the profile from `-Command` (2026-12-09).** psmux starts each pane as
  `pwsh -NoProfile -NoExit -Command "... . $PROFILE.CurrentUserAllHosts ..."`, so a check for
  `-Command` in the arguments took every pane for a script and skipped fastfetch. The profile
  counts `-NoExit` as interactive. Terminal-Icons rewrites its cache
  (`%APPDATA%\powershell\Community\Terminal-Icons\*.xml`) on every import; one came out
  half-written (2026-12-09 23:17) and every shell then failed with "Import-Clixml: Element 'En'
  ... was not found". The profile deletes the cache and imports again when the import fails.
- **psmux warns about tmux-only options (2026-12-10).** psmux reads the Linux `tmux.conf` and
  printed 8 "unknown option" warnings at every start (`terminal-features`, `extended-keys`,
  `display-panes-*`, `menu-*`; also logged in `~/.psmux/config-warnings.log`). psmux ignores
  `set -q`, but honours `%if`: those lines sit in `%if "#{m:*psmux*,#{socket_path}}"` / `%else`
  blocks (psmux's socket is under `~/.psmux`). Put any new tmux-only option in such a block.
  **Neither branch may be empty (2026-12-11):** psmux accepts an empty `%if` branch, real tmux
  3.8 calls it a syntax error and stops reading the whole file, so on CachyOS tmux came up
  without the theme, keys or options after the pull. The psmux branch holds `set -g @psmux 1`;
  `tests/tmux.bats` parses `tmux.conf` and every rendered `theme.conf` with the real tmux.
- **Two `tmux.exe` on Windows (2026-12-09).** The owner had installed `arndawg.tmux-windows`
  (winget, 2026-07-12) before psmux; its `tmux.exe` came first on `PATH`, so `tmux ls` inside a
  psmux session said "no server running on /tmp/psmux-<pid>/default" (it reads psmux's `$TMUX`
  but cannot talk to its server). psmux ships its own `tmux.exe`; only it may be on `PATH`
  (Neovim's smart-splits calls `tmux` too). Check with `where.exe tmux`.
- **chafa logo garbled in psmux (2026-12-09).** PowerShell decodes a native command's output
  with `[Console]::OutputEncoding`, code page 437 in a psmux pane, so chafa's UTF-8 blocks came
  back as "Γûê"; tests without a console decoded fine. The profile sets UTF-8 around the call.
  A real photo (kitty icat on Linux) is not possible inside psmux: ConPTY drops image escapes.
- **WezTerm mouse bindings vs psmux (2026-12-09).** With `mouse on`, psmux reports the mouse and
  WezTerm then only matches bindings with `mouse_reporting = true`: Alt+drag went to psmux
  (copy mode) instead of moving the window. `wezterm.lua` lists each drag binding both ways.
- **Scoop cannot install a Nerd Font installed by hand (2026-12-09).** The owner's JetBrainsMono
  and Meslo were already in `%LOCALAPPDATA%\Microsoft\Windows\Fonts`; `scoop install
  nerd-fonts/JetBrainsMono-NF` failed copying a file an open app held, and `dots fonts` stopped.
  `install-fonts.ps1` now skips a font Windows has registered (`Test-NerdFontRegistered`, also
  under `-Force`). Windows registers Nerd Fonts as `JetBrainsMono NF ...` as well as
  `MesloLGS Nerd Font ...`. Never `scoop uninstall` such a half-installed font: its uninstaller
  deletes the same file names from the user Fonts folder.

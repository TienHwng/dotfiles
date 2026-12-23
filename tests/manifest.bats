#!/usr/bin/env bats
# shellcheck disable=SC2016

load test_helper

setup() {
  setup_isolated_home
}

manifest_list() {
  bash -c 'source "$1"; manifest_list "$2"' _ "$PROJECT_ROOT/scripts/unix/lib/common.sh" "$1"
}

@test "every mapped manifest entry has a unique name and at least one package" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run chezmoi --source "$PROJECT_ROOT" execute-template \
    '{{ range .packages.mapped }}{{ .name }}|{{ len (omit . "name" "gui") }}{{ "\n" }}{{ end }}'
  [ "$status" -eq 0 ]
  [ -n "$output" ]

  local line
  while IFS= read -r line; do
    if [[ "$line" == '|'* || "$line" == *'|0' ]]; then
      echo "Invalid mapped entry: $line"
      return 1
    fi
  done <<<"$output"

  duplicates="$(cut -d'|' -f1 <<<"$output" | sort | uniq -d)"
  [ -z "$duplicates" ]
}

@test "manifest lists combine mapped entries and per-manager lists without duplicates" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run manifest_list arch
  [ "$status" -eq 0 ]
  [[ "$output" == *$'\ngit\n'* || "$output" == $'git\n'* ]]
  [[ "$output" == *'paru'* ]]
  [ -z "$(sort <<<"$output" | uniq -d)" ]

  run manifest_list winget
  [ "$status" -eq 0 ]
  [[ "$output" == *'Git.Git'* ]]
  [[ "$output" == *'Microsoft.PowerShell'* ]]
  [[ "$output" != *'ripgrep'* ]]

  # Windows CLI tools come from Scoop, not WinGet
  run manifest_list scoop
  [ "$status" -eq 0 ]
  [[ "$output" == *'ripgrep'* ]]
  [[ "$output" == *'oh-my-posh'* ]]

  run manifest_list nerdFonts
  [ "$status" -eq 0 ]
  [ "$output" = $'JetBrainsMono\nMeslo' ]
}

@test "Ubuntu takes from Homebrew what apt lacks, and CachyOS packages stay off plain Arch" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  # aptBrew: the brew key of mapped entries with no apt key (Neovim: apt's is too old)
  run manifest_list aptBrew
  [ "$status" -eq 0 ]
  [[ "$output" == *'neovim'* ]]
  [[ "$output" == *'oh-my-posh'* ]]
  [[ "$output" == *'fastfetch'* ]]
  [[ "$output" != *'ripgrep'* ]]
  run manifest_list apt
  [[ "$output" != *'neovim'* ]]
  [[ "$output" == *'ripgrep'* ]]

  run manifest_list cachyos
  [ "$status" -eq 0 ]
  [[ "$output" == *'claude-code'* ]]
  run manifest_list arch
  [[ "$output" != *'claude-code'* ]]
  [[ "$output" != *'cachy-update'* ]]

  run env DOTFILES_PLATFORM=arch DOTFILES_OS_ID=arch DOTFILES_VENDOR= \
    "$PROJECT_ROOT/scripts/unix/install-packages.sh" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" != *'claude-code'* ]]
  run env DOTFILES_PLATFORM=arch DOTFILES_OS_ID=cachyos DOTFILES_VENDOR= \
    "$PROJECT_ROOT/scripts/unix/install-packages.sh" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *'claude-code'* ]]

  # apt first, then Homebrew (installed first when missing; GitHub's Ubuntu runners have it)
  run env DOTFILES_PLATFORM=apt DOTFILES_VENDOR= \
    "$PROJECT_ROOT/scripts/unix/install-packages.sh" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *'apt-get install -y'* ]]
  [[ "$output" == *'brew install neovim'* ]]
  [[ "${output%%brew install*}" == *'apt-get install -y'* ]]
}

@test "headless machines skip GUI entries" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run manifest_list arch
  [[ "$output" == *'wl-clipboard'* ]]

  run env DOTFILES_HEADLESS=1 bash -c 'source "$1"; manifest_list arch' _ \
    "$PROJECT_ROOT/scripts/unix/lib/common.sh"
  [ "$status" -eq 0 ]
  [[ "$output" != *'wl-clipboard'* ]]
  [[ "$output" == *'neovim'* ]]
}

@test "vendor entries render only on that vendor's hardware" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run env DOTFILES_VENDOR='ASUSTeK COMPUTER INC.' bash -c 'source "$1"; manifest_list winget' _ \
    "$PROJECT_ROOT/scripts/unix/lib/common.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *'Asus.ArmouryCrate'* ]]

  for vendor in 'Dell Inc.' ''; do
    run env DOTFILES_VENDOR="$vendor" bash -c 'source "$1"; manifest_list winget' _ \
      "$PROJECT_ROOT/scripts/unix/lib/common.sh"
    [ "$status" -eq 0 ]
    [[ "$output" != *'Asus.ArmouryCrate'* ]]
    [[ "$output" == *'Git.Git'* ]]
  done
}

@test "an unknown manifest list renders nothing and a missing list name fails" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run manifest_list no-such-list
  [ "$status" -eq 0 ]
  [ -z "$output" ]

  run bash -c 'chezmoi --source "$1" execute-template <"$1/scripts/package-list.tmpl"' _ "$PROJECT_ROOT"
  [ "$status" -ne 0 ]
  [[ "$output" == *'DOTFILES_PACKAGE_LIST is not set'* ]]
}

@test "package diff reports extra and missing packages without installing" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'
  mock_bin="$BATS_TEST_TMPDIR/diff-bin"
  marker="$BATS_TEST_TMPDIR/paru-executed"
  mkdir -p "$mock_bin"
  cat >"$mock_bin/pacman" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  -Qqe) printf '%s\n' git neovim leftover-app ;;
  -Qq) printf '%s\n' git neovim leftover-app fzf ;;
esac
EOF
  printf '#!/usr/bin/env bash\ntouch %q\n' "$marker" >"$mock_bin/paru"
  chmod +x "$mock_bin/pacman" "$mock_bin/paru"

  run env PATH="$mock_bin:$PATH" DOTFILES_PLATFORM=arch \
    "$PROJECT_ROOT/scripts/unix/install-packages.sh" --diff

  [ "$status" -eq 0 ]
  [ ! -e "$marker" ]
  extra_section="$(sed -n '/Explicitly installed/,/In the manifest/p' <<<"$output")"
  missing_section="$(sed -n '/In the manifest but not installed/,$p' <<<"$output")"
  [[ "$extra_section" == *'  leftover-app'* ]]
  [[ "$extra_section" != *'  git'* ]]
  [[ "$missing_section" == *'  paru'* ]]
  [[ "$missing_section" != *'  fzf'* ]]
}

@test "package extras leave out packages built from pkgbuilds/" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'
  mock_bin="$BATS_TEST_TMPDIR/extra-bin"
  mkdir -p "$mock_bin"
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" git grub-theme-blackice plymouth-theme-arch-mac-style leftover-app\n' >"$mock_bin/pacman"
  chmod +x "$mock_bin/pacman"

  run env PATH="$mock_bin:$PATH" DOTFILES_PLATFORM=arch \
    "$PROJECT_ROOT/scripts/unix/install-packages.sh" --extra

  [ "$status" -eq 0 ]
  [ "$output" = 'leftover-app' ]
}

@test "font dry-run reads Nerd Fonts from the manifest and skips system fonts" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'
  mock_bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$mock_bin"
  # fontconfig knows Meslo from a distribution package, not JetBrainsMono
  printf '#!/usr/bin/env bash\nprintf "MesloLGS Nerd Font Mono\\nDejaVu Sans\\n"\n' >"$mock_bin/fc-list"
  chmod +x "$mock_bin/fc-list"

  run env PATH="$mock_bin:$PATH" "$PROJECT_ROOT/scripts/unix/install-fonts.sh" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *'install Nerd Font JetBrainsMono'* ]]
  [[ "$output" == *'Meslo is already installed (system font)'* ]]
  [[ "$output" != *'install Nerd Font Meslo'* ]]

  # --force (dots update) leaves the package's font alone, and reinstalls only our own copy
  run env PATH="$mock_bin:$PATH" "$PROJECT_ROOT/scripts/unix/install-fonts.sh" --force --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *'Meslo is already installed (system font)'* ]]

  mkdir -p "$XDG_DATA_HOME/fonts/NerdFonts/Meslo"
  run env PATH="$mock_bin:$PATH" "$PROJECT_ROOT/scripts/unix/install-fonts.sh" --force --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *'install Nerd Font Meslo'* ]]
}

#!/usr/bin/env bats

load test_helper

setup() {
  setup_isolated_home
}

managed_for_os() {
  chezmoi --source "$PROJECT_ROOT" --override-data "{\"chezmoi\":{\"os\":\"$1\"}}" \
    managed --include=files,symlinks
}

@test "Linux-only targets are never managed on Windows" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run managed_for_os windows
  [ "$status" -eq 0 ]
  [[ "$output" == *'.config/nvim/init.lua'* ]]
  [[ "$output" == *'.gitconfig'* ]]
  [[ "$output" == *'.config/powershell/profile.ps1'* ]]
  # psmux reads the Linux tmux.conf through .psmux.conf; fastfetch shares its config
  [[ "$output" == *'.config/tmux/tmux.conf'* ]]
  [[ "$output" == *'.psmux.conf'* ]]
  [[ "$output" == *'.config/fastfetch/config.jsonc'* ]]
  # Tiling configs, parked: the programs are not installed
  [[ "$output" == *'.config/whkdrc'* ]]
  [[ "$output" == *'.config/yasb/config.yaml'* ]]
  [[ "$output" == *'komorebi.json'* ]]
  [[ "$output" == *'AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json'* ]]

  local linux_only
  for linux_only in .zshrc .oh-my-zsh .config/fontconfig .config/kitty .config/hypr .config/kwinrc \
    .config/kdeglobals .config/chezmoi-root .local/share/plasma .local/bin/dots; do
    if [[ "$output" == *"$linux_only"* ]]; then
      echo "Linux-only target managed on Windows: $linux_only"
      return 1
    fi
  done
}

@test "Linux keeps its shell and system instance targets but no Windows ones, KDE rc files or Plasma packages" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run managed_for_os linux
  [ "$status" -eq 0 ]
  [[ "$output" == *'.zshrc'* ]]
  [[ "$output" != *'.config/kwinrc'* ]]
  [[ "$output" != *'.config/kglobalshortcutsrc'* ]]
  [[ "$output" != *'.local/share/plasma'* ]]
  [[ "$output" == *'.config/chezmoi-root/chezmoi.toml'* ]]
  [[ "$output" == *'.config/nvim/init.lua'* ]]
  [[ "$output" == *'.local/bin/dots'* ]]
  [[ "$output" != *'.config/powershell'* ]]
  [[ "$output" != *'.psmux.conf'* ]]
  [[ "$output" != *'AppData'* ]]
  [[ "$output" == *'.config/tmux/tmux.conf'* ]]
  [[ "$output" != *'.config/wezterm'* ]]
  [[ "$output" != *'komorebi'* ]]
  [[ "$output" != *'applications.json'* ]]
  [[ "$output" != *'.config/whkdrc'* ]]
  [[ "$output" != *'.config/yasb'* ]]
}

@test "macOS gets zsh and kitty like Linux, but no Linux system files or Windows ones" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run managed_for_os darwin
  [ "$status" -eq 0 ]
  [[ "$output" == *'.zshrc'* ]]
  [[ "$output" == *'.config/kitty/kitty.conf'* ]]
  [[ "$output" == *'.config/tmux/tmux.conf'* ]]
  [[ "$output" == *'.oh-my-zsh/custom/plugins/zsh-autosuggestions'* ]]
  [[ "$output" != *'.config/chezmoi-root'* ]]
  [[ "$output" != *'.config/hypr'* ]]
  [[ "$output" != *'.config/systemd'* ]]
  [[ "$output" != *'.config/fontconfig'* ]]
  [[ "$output" != *'.config/powershell'* ]]
  [[ "$output" != *'AppData'* ]]
  [[ "$output" != *'komorebi'* ]]
  [[ "$output" != *'applications.json'* ]]
  [[ "$output" != *'.config/whkdrc'* ]]
  [[ "$output" != *'.config/yasb'* ]]
}

@test "Windows Terminal settings: the look is set per key and the owner's other keys stay" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'
  command -v jq >/dev/null || skip 'jq is not installed'

  local template
  template="$(cat "$PROJECT_ROOT/home/AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/modify_settings.json")"
  local current='{"copyOnSelect": true, // a comment
    "profiles": {"defaults": {"opacity": 80},
      "list": [{"guid": "{574e775e-4f2a-5b96-ac1e-a2962a402336}", "colorScheme": "Dark+", "name": "PowerShell"},
               {"guid": "{0caa0dad-35be-5f56-a8ff-afceeeaa6101}", "colorScheme": "Campbell"}]},
    "schemes": [{"name": "Catppuccin Mocha", "background": "#000000"}, {"name": "Mine"}]}'

  run chezmoi --source "$PROJECT_ROOT" execute-template --with-stdin "$template" <<<"$current"
  [ "$status" -eq 0 ]
  [ "$(jq -r '.copyOnSelect' <<<"$output")" = true ]
  [ "$(jq -r '.profiles.defaults.opacity' <<<"$output")" = 80 ]
  [ "$(jq -r '.profiles.defaults.colorScheme' <<<"$output")" = 'Catppuccin Mocha' ]
  [ "$(jq -r '.profiles.defaults.font.size' <<<"$output")" = 11 ]
  [ "$(jq -r '.profiles.list[0].colorScheme' <<<"$output")" = 'Catppuccin Mocha' ]
  [ "$(jq -r '.profiles.list[0].name' <<<"$output")" = PowerShell ]
  [ "$(jq -r '.profiles.list[1].colorScheme' <<<"$output")" = Campbell ]
  [ "$(jq -r '[.schemes[].name] | join(",")' <<<"$output")" = 'Mine,Catppuccin Mocha' ]
  [ "$(jq -r '.schemes[] | select(.name == "Catppuccin Mocha") | .background' <<<"$output")" = '#1e1e2e' ]

  # A fresh Windows has no settings.json yet
  run chezmoi --source "$PROJECT_ROOT" execute-template --with-stdin "$template" </dev/null
  [ "$status" -eq 0 ]
  [ "$(jq -r '.profiles.defaults.colorScheme' <<<"$output")" = 'Catppuccin Mocha' ]
}

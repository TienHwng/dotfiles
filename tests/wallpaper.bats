#!/usr/bin/env bats

load test_helper

setup() {
  setup_isolated_home
  WALLPAPER="$PROJECT_ROOT/scripts/unix/setup-wallpaper.sh"
  mock_bin="$BATS_TEST_TMPDIR/bin"
  plasma_marker="$BATS_TEST_TMPDIR/plasma-executed"
  mkdir -p "$mock_bin"
  printf '#!/usr/bin/env bash\ntouch %q\n' "$plasma_marker" >"$mock_bin/plasma-apply-wallpaperimage"
  chmod +x "$mock_bin/plasma-apply-wallpaperimage"
}

@test "wallpaper dry-run prints the clone and the KDE command without running them" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run env PATH="$mock_bin:$PATH" "$WALLPAPER" --dry-run

  [ "$status" -eq 0 ]
  [[ "$output" == *'Cloning wallpapers from https://github.com/TienHwng/wallpapers.git'* ]]
  [[ "$output" == *"apply --verbose $HOME/Pictures/wallpaper"* ]]
  [[ "$output" == *"plasma-apply-wallpaperimage $HOME/Pictures/wallpaper/space2.jpg"* ]]
  [ ! -e "$HOME/Pictures" ]
  [ ! -e "$plasma_marker" ]
}

@test "wallpaper step refuses a directory that is a clone of another repository" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'
  git init -q "$HOME/Pictures/wallpaper"
  git -C "$HOME/Pictures/wallpaper" remote add origin https://github.com/someone/wallpaper.git

  run env PATH="$mock_bin:$PATH" "$WALLPAPER" --dry-run

  [ "$status" -ne 0 ]
  [[ "$output" == *'is not a clone of https://github.com/TienHwng/wallpapers.git'* ]]
  [[ "$output" == *'someone/wallpaper.git'* ]]
}

@test "wallpaper step updates its own clone" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'
  git init -q "$HOME/Pictures/wallpaper"
  git -C "$HOME/Pictures/wallpaper" remote add origin https://github.com/TienHwng/wallpapers

  run env PATH="$mock_bin:$PATH" "$WALLPAPER" --dry-run

  [ "$status" -eq 0 ]
  [[ "$output" == *"Updating wallpapers in $HOME/Pictures/wallpaper"* ]]
}

@test "the wallpaper external renders only when the feature is on" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  run chezmoi --source "$PROJECT_ROOT/home" execute-template <"$PROJECT_ROOT/home/.chezmoiexternal.toml.tmpl"
  [ "$status" -eq 0 ]
  [[ "$output" == *'["Pictures/wallpaper"]'* ]]
  [[ "$output" == *'type = "git-repo"'* ]]

  run chezmoi --source "$PROJECT_ROOT/home" --override-data '{"features":{"wallpapers":false}}' \
    execute-template <"$PROJECT_ROOT/home/.chezmoiexternal.toml.tmpl"
  [ "$status" -eq 0 ]
  [[ "$output" != *'Pictures/wallpaper'* ]]
}

@test "zsh externals: plugins on Linux and macOS, Oh My Zsh itself only where no package ships it" {
  command -v chezmoi >/dev/null || skip 'chezmoi is not installed'

  externals() {
    chezmoi --source "$PROJECT_ROOT/home" --override-data "$1" execute-template \
      <"$PROJECT_ROOT/home/.chezmoiexternal.toml.tmpl"
  }

  local data
  for data in '{"chezmoi":{"os":"linux","osRelease":{"id":"cachyos"}}}' \
    '{"chezmoi":{"os":"linux","osRelease":{"id":"ubuntu"}}}' '{"chezmoi":{"os":"darwin"}}'; do
    run externals "$data"
    [ "$status" -eq 0 ]
    for plugin in auto-notify you-should-use zsh-history-substring-search; do
      [[ "$output" == *"[\".oh-my-zsh/custom/plugins/$plugin\"]"* ]]
    done
  done

  # Arch and CachyOS have the oh-my-zsh-git package; Ubuntu and macOS get the clone
  run externals '{"chezmoi":{"os":"linux","osRelease":{"id":"cachyos"}}}'
  [[ "$output" != *'.local/share/oh-my-zsh'* ]]
  run externals '{"chezmoi":{"os":"linux","osRelease":{"id":"arch"}}}'
  [[ "$output" != *'.local/share/oh-my-zsh'* ]]
  run externals '{"chezmoi":{"os":"linux","osRelease":{"id":"ubuntu"}}}'
  [[ "$output" == *'[".local/share/oh-my-zsh"]'* ]]
  run externals '{"chezmoi":{"os":"darwin"}}'
  [[ "$output" == *'[".local/share/oh-my-zsh"]'* ]]

  run externals '{"chezmoi":{"os":"windows"}}'
  [ "$status" -eq 0 ]
  [[ "$output" != *'oh-my-zsh'* ]]

  grep -qx '.oh-my-zsh' "$PROJECT_ROOT/home/.chezmoiignore"
  # shellcheck disable=SC2016 # the literal zshrc lines
  grep -qF 'ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"' "$PROJECT_ROOT/home/dot_zshrc"
  # shellcheck disable=SC2016
  grep -qF '"$HOME/.local/share/oh-my-zsh"' "$PROJECT_ROOT/home/dot_zshrc"
}

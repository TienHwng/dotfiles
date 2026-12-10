#!/usr/bin/env bats

load test_helper

setup() {
  setup_isolated_home
  DOTS="$PROJECT_ROOT/scripts/unix/dots"
}

# A throwaway copy of the repository (scripts and theme.yaml) with a bare origin, and a chezmoi
# mock that records its arguments, so a real switch can run without touching this checkout
make_repo() {
  REPO="$BATS_TEST_TMPDIR/repo"
  ORIGIN="$BATS_TEST_TMPDIR/origin.git"
  mkdir -p "$REPO/scripts" "$REPO/home/.chezmoidata"
  cp -R "$PROJECT_ROOT/scripts/unix" "$REPO/scripts/unix"
  cp "$PROJECT_ROOT/home/.chezmoidata/theme.yaml" "$REPO/home/.chezmoidata/theme.yaml"
  sed -i.bak 's/^\([[:space:]]*flavor:[[:space:]]*\)[a-z]*/\1mocha/' "$REPO/home/.chezmoidata/theme.yaml"
  rm -f "$REPO/home/.chezmoidata/theme.yaml.bak"
  printf 'other\n' >"$REPO/other.txt"

  git init --quiet --bare "$ORIGIN"
  git -C "$REPO" init --quiet --initial-branch=main
  git -C "$REPO" config user.name Test
  git -C "$REPO" config user.email test@example.test
  git -C "$REPO" add -A
  git -C "$REPO" commit --quiet -m init
  git -C "$REPO" remote add origin "$ORIGIN"
  git -C "$REPO" push --quiet origin main

  MOCK_BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$MOCK_BIN"
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >>%q\n' "$BATS_TEST_TMPDIR/chezmoi.log" >"$MOCK_BIN/chezmoi"
  chmod +x "$MOCK_BIN/chezmoi"
}

@test "dots theme shows the flavor and refuses unknown ones" {
  run "$DOTS" theme
  [ "$status" -eq 0 ]
  [[ "$output" == *'Current flavor: '* ]]
  [[ "$output" == *'latte'* ]]

  run "$DOTS" theme purple
  [ "$status" -ne 0 ]
  [[ "$output" == *'Unknown flavor: purple'* ]]

  run "$DOTS" theme latte mocha
  [ "$status" -ne 0 ]
  [[ "$output" == *'One flavor at a time'* ]]
}

@test "dots theme dry-run previews and writes nothing" {
  make_repo
  before_home="$(find "$HOME" -mindepth 1 -print | sort)"
  before_yaml="$(cat "$REPO/home/.chezmoidata/theme.yaml")"

  run env PATH="$MOCK_BIN:$PATH" "$REPO/scripts/unix/theme.sh" latte --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *'dots theme: mocha -> latte'* ]]
  [[ "$output" == *'Undo: dots theme mocha'* ]]
  [[ "$output" == *'+ chezmoi apply'* ]]
  [[ "$output" == *'commit'* ]]
  [ "$before_home" = "$(find "$HOME" -mindepth 1 -print | sort)" ]
  [ "$before_yaml" = "$(cat "$REPO/home/.chezmoidata/theme.yaml")" ]
  # Only the preview ran
  grep -q -- '--override-data {"theme":{"flavor":"latte"}}' "$BATS_TEST_TMPDIR/chezmoi.log"
  run grep -q '^apply' "$BATS_TEST_TMPDIR/chezmoi.log"
  [ "$status" -ne 0 ]
  [ "$(git -C "$REPO" rev-list --count HEAD)" -eq 1 ]
}

@test "dots theme switches, applies the theme files, and commits only theme.yaml" {
  make_repo
  # Something else staged must stay out of the theme commit
  printf 'changed\n' >"$REPO/other.txt"
  git -C "$REPO" add other.txt

  run env PATH="$MOCK_BIN:$PATH" NON_INTERACTIVE=1 "$REPO/scripts/unix/theme.sh" frappe
  [ "$status" -eq 0 ]
  [[ "$output" == *'Theme: Catppuccin frappe'* ]]
  grep -Eq '^[[:space:]]*flavor:[[:space:]]*frappe$' "$REPO/home/.chezmoidata/theme.yaml"
  grep -q "^apply $HOME/.config/dots/theme $HOME/.config/tmux/theme.conf" "$BATS_TEST_TMPDIR/chezmoi.log"

  [ "$(git -C "$REPO" log -1 --format=%s)" = 'theme: Catppuccin frappe' ]
  [ "$(git -C "$REPO" show --name-only --format= HEAD)" = 'home/.chezmoidata/theme.yaml' ]
  [ "$(git -C "$ORIGIN" rev-parse main)" = "$(git -C "$REPO" rev-parse HEAD)" ]
  # other.txt is still staged, not committed
  [ "$(git -C "$REPO" diff --cached --name-only)" = 'other.txt' ]

  run env PATH="$MOCK_BIN:$PATH" "$REPO/scripts/unix/theme.sh" frappe
  [ "$status" -eq 0 ]
  [[ "$output" == *'Already frappe'* ]]
}

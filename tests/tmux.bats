#!/usr/bin/env bats

load test_helper

# tmux stops reading a file at a syntax error, so one bad line drops the whole config (theme,
# keys). psmux accepts things tmux refuses, such as an empty %if branch (2026-12-11), so the
# Windows run-through cannot catch them: parse both files with the real tmux here.

setup() {
  setup_isolated_home
  command -v tmux >/dev/null 2>&1 || skip 'tmux is not installed'
  SOCKET="dots-test-$$"
}

teardown() {
  tmux -L "$SOCKET" kill-server >/dev/null 2>&1 || true
}

parse_with_tmux() {
  run tmux -L "$SOCKET" -f /dev/null start-server \; source-file "$1"
  [ "$status" -eq 0 ]
  [[ "$output" != *'error'* ]]
}

# Renders theme.conf for a flavor where tmux.conf sources it (~/.config/tmux, isolated HOME)
render_theme() {
  mkdir -p "$HOME/.config/tmux"
  chezmoi --source "$PROJECT_ROOT" --override-data "{\"theme\":{\"flavor\":\"$1\"}}" \
    execute-template <"$PROJECT_ROOT/home/dot_config/tmux/theme.conf.tmpl" >"$HOME/.config/tmux/theme.conf"
}

@test 'tmux parses tmux.conf and the rendered theme.conf without errors, for every flavor' {
  command -v chezmoi >/dev/null 2>&1 || skip 'chezmoi is not installed'
  local flavor
  for flavor in latte frappe macchiato mocha; do
    render_theme "$flavor"
    parse_with_tmux "$HOME/.config/tmux/theme.conf"
    parse_with_tmux "$PROJECT_ROOT/home/dot_config/tmux/tmux.conf"
    tmux -L "$SOCKET" kill-server >/dev/null 2>&1 || true
  done
}

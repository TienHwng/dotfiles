#!/usr/bin/env bash
# dots bench: how long the terminal chain takes to start on this machine, so a change that
# makes it slower shows up. Each item runs --runs times and the median counts. Results are kept
# in ${XDG_STATE_HOME:-~/.local/state}/dots/bench.tsv and each run is compared with the last one.
#   zsh        an interactive zsh with .zshrc, without tmux and fastfetch
#   fastfetch  fastfetch on its own
#   nvim       Neovim (LazyVim) started headless and quit
#   tmux       a new tmux server and session up to a settled screen: what a new kitty window
#              waits for. It runs on its own server (-L dots-bench), never on yours.
# It only measures: --dry-run lists what it would run and writes nothing.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
# shellcheck source=scripts/unix/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

DRY_RUN=0
RUNS=3
BENCH_SOCKET='dots-bench'
# name|label|command it needs
BENCH_ITEMS=(
  'zsh|zsh with .zshrc|zsh'
  'fastfetch|fastfetch|fastfetch'
  'nvim|Neovim, headless|nvim'
  'tmux|New tmux window to prompt|tmux'
)

usage() {
  cat <<'EOF'
Usage:
  dots bench [--runs N] [--dry-run]

Times zsh, fastfetch, Neovim and a new tmux window (median of N runs, default 3),
compared with the last run. Results: ${XDG_STATE_HOME:-~/.local/state}/dots/bench.tsv.
EOF
}

history_path() {
  printf '%s/dots/bench.tsv\n' "${XDG_STATE_HOME:-$HOME/.local/state}"
}

# Microseconds since the epoch, without a fork (bash 5)
now_us() {
  local now="${EPOCHREALTIME/[.,]/}"
  printf '%s\n' "$now"
}

# Median of the numbers given as arguments, rounded down to an integer
median() {
  local -a sorted
  (($#)) || return 1
  mapfile -t sorted < <(printf '%s\n' "$@" | sort -n)
  local count=${#sorted[@]} middle=$((${#sorted[@]} / 2))
  if ((count % 2)); then
    printf '%s\n' "${sorted[middle]}"
  else
    printf '%s\n' $(((sorted[middle - 1] + sorted[middle]) / 2))
  fi
}

# "+120 ms" / "-300 ms" / "same" against the previous value, "" without one; within 10% or
# 30 ms counts as the same
format_change() {
  local now="$1" before="${2:-}" delta abs limit
  [[ -n "$before" ]] || return 0
  delta=$((now - before))
  abs=${delta#-}
  limit=$((before / 10))
  ((limit < 30)) && limit=30
  if ((abs < limit)); then
    printf 'same\n'
  elif ((delta > 0)); then
    printf '+%s ms\n' "$delta"
  else
    printf '%s ms\n' "$delta"
  fi
}

# The last value recorded for an item, or nothing
last_value() {
  local path="$1" name="$2"
  [[ -f "$path" ]] || return 0
  awk -F '\t' -v name="$name" 'NF == 3 && $2 == name && $3 ~ /^[0-9]+$/ { value = $3 } END { if (value != "") print value }' "$path"
}

# Milliseconds a command takes, its output thrown away
time_command() {
  local start end
  start="$(now_us)"
  "$@" >/dev/null 2>&1 || true
  end="$(now_us)"
  printf '%s\n' $(((end - start) / 1000))
}

# An interactive zsh as a terminal opens it, but without tmux (DOTS_NO_TMUX) and fastfetch
# (no KITTY_WINDOW_ID, no DOTS_FASTFETCH)
time_zsh() {
  time_command env -u KITTY_WINDOW_ID -u TMUX -u DOTS_FASTFETCH DOTS_NO_TMUX=1 zsh -i -c exit
}

# A cold tmux server and session up to the moment its screen stops changing for half a second
# (fastfetch drawn, prompt up); prints nothing when it never settles within 30 s
time_tmux() {
  local start now same_since='' screen previous='' settled=''
  tmux -L "$BENCH_SOCKET" kill-server >/dev/null 2>&1 || true
  start="$(now_us)"
  env -u TMUX tmux -L "$BENCH_SOCKET" new-session -d -s bench -x 160 -y 45 -e DOTS_FASTFETCH=1 >/dev/null 2>&1 || {
    tmux -L "$BENCH_SOCKET" kill-server >/dev/null 2>&1 || true
    return 0
  }
  while :; do
    now="$(now_us)"
    (((now - start) / 1000 < 30000)) || break
    screen="$(tmux -L "$BENCH_SOCKET" capture-pane -p -t bench 2>/dev/null || true)"
    if [[ -n "${screen//[[:space:]]/}" && "$screen" == "$previous" ]]; then
      if [[ -z "$same_since" ]]; then
        same_since=$(((now - start) / 1000))
      elif (((now - start) / 1000 - same_since >= 500)); then
        settled="$same_since"
        break
      fi
    else
      same_since=''
    fi
    previous="$screen"
    sleep 0.05
  done
  tmux -L "$BENCH_SOCKET" kill-server >/dev/null 2>&1 || true
  [[ -z "$settled" ]] || printf '%s\n' "$settled"
}

measure() {
  case "$1" in
    zsh) time_zsh ;;
    fastfetch) time_command fastfetch ;;
    nvim) time_command nvim --headless '+qa' ;;
    tmux) time_tmux ;;
  esac
}

main() {
  while (($#)); do
    case "$1" in
      --dry-run) DRY_RUN=1 ;;
      --runs)
        if [[ ! "${2:-}" =~ ^[0-9]+$ ]] || (($2 < 1 || $2 > 20)); then
          die '--runs takes a number from 1 to 20'
        fi
        RUNS="$2"
        shift
        ;;
      -h | --help)
        usage
        return 0
        ;;
      *) die "Unknown option: $1" ;;
    esac
    shift
  done

  local item name label needs path
  path="$(history_path)"
  if ((DRY_RUN)); then
    log_step "dots bench would run each of these $RUNS time(s) and keep the median"
    for item in "${BENCH_ITEMS[@]}"; do
      IFS='|' read -r name label needs <<<"$item"
      if has "$needs"; then
        printf '  %-10s %s\n' "$name" "$label"
      else
        printf '  %-10s %s (not installed, skipped)\n' "$name" "$label"
      fi
    done
    printf '  Results would be added to %s\n' "$path"
    return 0
  fi

  local -a names=() labels=() values=() samples
  local i value result
  log_step "Measuring the terminal chain, $RUNS run(s) each (the machine should be idle)"
  for item in "${BENCH_ITEMS[@]}"; do
    IFS='|' read -r name label needs <<<"$item"
    if ! has "$needs"; then
      log_warn "$label: $needs is not installed, skipped"
      continue
    fi
    printf '  %s...' "$label"
    samples=()
    for ((i = 0; i < RUNS; i++)); do
      value="$(measure "$name")"
      [[ -z "$value" ]] || samples+=("$value")
    done
    if ((${#samples[@]} == 0)); then
      printf ' did not settle within 30 s\n'
      continue
    fi
    result="$(median "${samples[@]}")"
    printf ' %s ms\n' "$result"
    names+=("$name")
    labels+=("$label")
    values+=("$result")
  done

  if ((${#names[@]} == 0)); then
    log_warn 'Nothing was measured'
    return 0
  fi

  local before change stamp
  printf '\n%-30s %10s %10s %10s\n' 'What' 'Now' 'Last run' 'Change'
  for i in "${!names[@]}"; do
    before="$(last_value "$path" "${names[i]}")"
    change="$(format_change "${values[i]}" "$before")"
    printf '%-30s %10s %10s %10s\n' "${labels[i]}" "${values[i]} ms" "${before:+$before ms}" "$change"
  done

  mkdir -p "$(dirname -- "$path")"
  stamp="$(date '+%Y-%m-%dT%H:%M')"
  for i in "${!names[@]}"; do
    printf '%s\t%s\t%s\n' "$stamp" "${names[i]}" "${values[i]}" >>"$path"
  done
  printf '\nSaved to %s. Close other heavy programs for steadier numbers.\n' "$path"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

#!/usr/bin/env bash
# dots theme: one Catppuccin flavor for every terminal app on every machine. The choice is the
# `flavor:` line of home/.chezmoidata/theme.yaml; the palettes are in catppuccin.yaml. Changing it
# renders the files that carry colours (tmux theme.conf, kitty current-theme.conf, the one-word
# ~/.config/dots/theme that WezTerm and Neovim read), reloads what runs (tmux, kitty), then
# commits theme.yaml to main and pushes it, so the other machine follows at its next dots sync.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
# shellcheck source=scripts/unix/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

DRY_RUN=0
NON_INTERACTIVE="${NON_INTERACTIVE:-0}"
BRANCH=main
ROOT_DIR="$(repo_root)"
THEME_YAML="$ROOT_DIR/home/.chezmoidata/theme.yaml"
FLAVORS=(latte frappe macchiato mocha)

usage() {
  cat <<'EOF'
Usage:
  dots theme                         Show the current flavor and the others
  dots theme <flavor> [--dry-run] [--non-interactive]
                                     Switch every terminal app to that flavor

Flavors (Catppuccin): latte (light), frappe, macchiato, mocha (darkest, the default).
The flavor is the `flavor:` line of home/.chezmoidata/theme.yaml. Switching shows the diff of
the files it renders, asks, writes them, reloads tmux and kitty, then offers to commit and push
theme.yaml so the other machine follows at its next `dots sync`.
EOF
}

current_flavor() {
  local flavor
  flavor="$(sed -n 's/^[[:space:]]*flavor:[[:space:]]*\([a-z]*\).*/\1/p' "$THEME_YAML" | head -n 1)"
  printf '%s\n' "${flavor:-mocha}"
}

is_flavor() {
  local flavor
  for flavor in "${FLAVORS[@]}"; do
    [[ "$flavor" == "$1" ]] && return 0
  done
  return 1
}

# Targets that carry the theme on this OS (kitty's config is managed on Linux and macOS)
theme_targets() {
  printf '%s\n' "$HOME/.config/dots/theme" "$HOME/.config/tmux/theme.conf"
  if [[ "$(uname -s)" == Linux || "$(uname -s)" == Darwin ]]; then
    printf '%s\n' "$HOME/.config/kitty/current-theme.conf"
  fi
}

print_theme_detail() {
  local from="$1" to="$2" target
  log_step "dots theme: $from -> $to"
  printf '%s\n' 'What it does to this computer:'
  printf -- '- writes flavor: %s into home/.chezmoidata/theme.yaml\n' "$to"
  printf -- '- renders these files with chezmoi:\n'
  while IFS= read -r target; do
    printf -- '    %s\n' "${target/#$HOME/\~}"
  done < <(theme_targets)
  printf -- '- reloads running tmux servers (source-file) and kitty windows (SIGUSR1); WezTerm\n'
  printf -- '  reloads itself; Neovim takes it at its next start (:colorscheme catppuccin-%s now)\n' "$to"
  printf -- '- then asks to commit theme.yaml to %s and push it\n' "$BRANCH"
  printf '%s\n' 'What it does not touch: the oh-my-posh prompt colours, fastfetch (it uses the'
  printf '%s\n' "terminal's colours), anything outside those files."
  printf 'Undo: dots theme %s\n' "$from"
}

reload_apps() {
  if has tmux && tmux list-sessions >/dev/null 2>&1; then
    run_or_print tmux source-file "$HOME/.config/tmux/tmux.conf"
  fi
  if has pkill && pgrep -x kitty >/dev/null 2>&1; then
    run_or_print pkill -USR1 -x kitty
  fi
}

write_flavor() {
  local to="$1" tmp
  if [[ "$DRY_RUN" == '1' ]]; then
    printf '+ set flavor: %s in %s\n' "$to" "$THEME_YAML"
    return 0
  fi
  tmp="$(mktemp)"
  sed "s/^\([[:space:]]*flavor:[[:space:]]*\)[a-z]*/\1$to/" "$THEME_YAML" >"$tmp"
  grep -Eq "^[[:space:]]*flavor:[[:space:]]*$to([^a-z]|$)" "$tmp" || {
    rm -f "$tmp"
    die "Could not write flavor: $to into $THEME_YAML"
  }
  cat "$tmp" >"$THEME_YAML"
  rm -f "$tmp"
}

commit_theme() {
  local to="$1" message="theme: Catppuccin $1"
  if [[ "$DRY_RUN" == '1' ]]; then
    print_command git -C "$ROOT_DIR" commit -m "$message" -- home/.chezmoidata/theme.yaml
    print_command git -C "$ROOT_DIR" push origin "$BRANCH"
    return 0
  fi
  if [[ "$(git -C "$ROOT_DIR" branch --show-current)" != "$BRANCH" ]]; then
    log_warn "The repository is not on $BRANCH; theme.yaml stays uncommitted."
    return 0
  fi
  if ! confirm "Commit theme.yaml to $BRANCH and push it, so the other machine follows?" yes; then
    log_warn 'theme.yaml stays changed in the repository; dots sync refuses to pull until it is committed or reverted.'
    return 0
  fi
  # Only theme.yaml goes in, whatever else is staged
  git -C "$ROOT_DIR" commit --quiet -m "$message" -- home/.chezmoidata/theme.yaml
  git -C "$ROOT_DIR" push --quiet origin "$BRANCH" \
    || die "Committed, but the push failed; push later with: git -C $ROOT_DIR push origin $BRANCH"
  log_success "Committed and pushed: $message"
}

main() {
  local to='' from target
  local -a targets

  while (($#)); do
    case "$1" in
      --dry-run) DRY_RUN=1 ;;
      --non-interactive) NON_INTERACTIVE=1 ;;
      -h | --help)
        usage
        return 0
        ;;
      -*) die "Unknown theme option: $1" ;;
      *)
        [[ -z "$to" ]] || die "One flavor at a time (got $to and $1)"
        to="$1"
        ;;
    esac
    shift
  done
  export DRY_RUN NON_INTERACTIVE

  [[ -f "$THEME_YAML" ]] || die "Missing $THEME_YAML"
  from="$(current_flavor)"

  if [[ -z "$to" ]]; then
    printf 'Current flavor: %s\n' "$from"
    printf 'Others: '
    local flavor
    for flavor in "${FLAVORS[@]}"; do
      [[ "$flavor" == "$from" ]] || printf '%s ' "$flavor"
    done
    printf '\nSwitch with: dots theme <flavor> (--dry-run to preview)\n'
    return 0
  fi

  is_flavor "$to" || die "Unknown flavor: $to (one of: ${FLAVORS[*]})"
  if [[ "$to" == "$from" ]]; then
    log_success "Already $to; nothing to change."
    return 0
  fi
  require_command chezmoi

  print_theme_detail "$from" "$to"
  mapfile -t targets < <(theme_targets)
  log_step 'Preview'
  chezmoi diff --override-data "{\"theme\":{\"flavor\":\"$to\"}}" "${targets[@]}" || true

  if [[ "$DRY_RUN" != '1' ]] && ! confirm "Switch to $to?" yes; then
    log_warn 'Nothing changed.'
    return 0
  fi

  write_flavor "$to"
  run_or_print chezmoi apply "${targets[@]}"
  reload_apps
  commit_theme "$to"
  if [[ "$DRY_RUN" == '1' ]]; then
    log_success "Dry run: nothing changed."
  else
    for target in "${targets[@]}"; do
      [[ -e "$target" ]] || log_warn "Not written: $target"
    done
    log_success "Theme: Catppuccin $to"
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

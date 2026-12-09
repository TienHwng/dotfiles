#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
# shellcheck source=scripts/unix/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/unix/lib/kde-panel.sh
source "$SCRIPT_DIR/lib/kde-panel.sh"

DRY_RUN=0

usage() {
  cat <<'EOF'
Usage:
  ./scripts/unix/setup-desktop.sh [--dry-run]

Applies the KDE Plasma settings from home/.chezmoidata/kde.yaml: Plasma packages kept in
kde/ (copied as real files), the global theme (plasma-apply-lookandfeel), each listed key
(kwriteconfig6; global shortcuts also through kglobalaccel, so they work at once), the fcitx5
input method list (over D-Bus when fcitx5 runs, else its profile) and the panel on the main screen (rebuilt through plasmashell when it differs). Prints
current -> new for everything that differs; with --dry-run it changes nothing.
EOF
}

# The Qt key code of one key such as Meta+Shift+L, as kglobalaccel takes it over D-Bus: the
# modifier flags plus the key. Fails for a key name it does not know.
qt_key_code() {
  local spec="$1" name prefix code mods=0 mod
  name="${spec##*+}"
  prefix="${spec%+*}"
  if [[ -z "$name" ]]; then # the key is "+" itself
    name='+'
    prefix="${spec%++}"
  fi
  [[ "$prefix" == "$spec" ]] && prefix=''
  local -a mod_list=()
  [[ -n "$prefix" ]] && IFS='+' read -r -a mod_list <<<"$prefix"
  for mod in "${mod_list[@]}"; do
    case "$mod" in
      Shift) mods=$((mods | 0x02000000)) ;;
      Ctrl) mods=$((mods | 0x04000000)) ;;
      Alt) mods=$((mods | 0x08000000)) ;;
      Meta) mods=$((mods | 0x10000000)) ;;
      Num) mods=$((mods | 0x20000000)) ;;
      *) return 1 ;;
    esac
  done
  case "$name" in
    ?) code="$(printf '%d' "'${name^^}")" ;;
    F[1-9] | F[1-3][0-9]) code=$((0x01000030 + ${name#F} - 1)) ;;
    Space) code=$((0x20)) ;;
    Esc) code=$((0x01000000)) ;;
    Tab) code=$((0x01000001)) ;;
    Backspace) code=$((0x01000003)) ;;
    Return) code=$((0x01000004)) ;;
    Enter) code=$((0x01000005)) ;;
    Ins) code=$((0x01000006)) ;;
    Del) code=$((0x01000007)) ;;
    Pause) code=$((0x01000008)) ;;
    Print) code=$((0x01000009)) ;;
    Home) code=$((0x01000010)) ;;
    End) code=$((0x01000011)) ;;
    Left) code=$((0x01000012)) ;;
    Up) code=$((0x01000013)) ;;
    Right) code=$((0x01000014)) ;;
    Down) code=$((0x01000015)) ;;
    PgUp) code=$((0x01000016)) ;;
    PgDown) code=$((0x01000017)) ;;
    Battery) code=$((0x010000fe)) ;;
    *) return 1 ;;
  esac
  printf '%d\n' $((mods | code))
}

# busctl arguments for kglobalaccel's setForeignShortcutKeys: the action, then the active keys
# (the value's first field, tab-separated, "none" for none). $1 component, $2 action, $3 value.
shortcut_dbus_args() {
  local active="${3%%,*}" key code
  local -a keys=() codes=()
  [[ "$active" == 'none' ]] && active=''
  [[ -n "$active" ]] && IFS=$'\t' read -r -a keys <<<"$active"
  for key in "${keys[@]}"; do
    code="$(qt_key_code "$key")" || return 1
    codes+=(4 "$code" 0 0 0)
  done
  printf '%s\n' 'asa(ai)' 4 "$1" "$2" '' '' "${#keys[@]}" "${codes[@]}"
}

while (($#)); do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --non-interactive) shift ;;
    -h | --help)
      usage
      exit 0
      ;;
    *) die "Unknown option: $1" ;;
  esac
done

export DRY_RUN

ROOT_DIR="$(repo_root)"

if ! has kwriteconfig6 || ! has kreadconfig6; then
  log_warn 'KDE Plasma 6 is not installed (kwriteconfig6/kreadconfig6 missing); nothing to do.'
  exit 0
fi
if ! has chezmoi; then
  [[ "$DRY_RUN" == '1' ]] || die 'chezmoi is required to read home/.chezmoidata/kde.yaml.'
  log_warn 'chezmoi is unavailable; the desktop-settings step cannot be previewed in this dry-run.'
  exit 0
fi

# Read from this checkout: on a fresh machine's dry-run chezmoi has no source directory yet
settings="$(chezmoi --source "$ROOT_DIR" execute-template <"$ROOT_DIR/scripts/kde-settings.tmpl")"
look_and_feel="$(chezmoi --source "$ROOT_DIR/home" execute-template '{{ .kde.lookAndFeel }}')"
# layout<TAB>input methods (space-separated)<TAB>default; empty when kde.yaml has no fcitx5
fcitx5_wanted="$(chezmoi --source "$ROOT_DIR/home" execute-template \
  '{{ with .kde.fcitx5 }}{{ .layout }}{{ "\t" }}{{ join " " .inputMethods }}{{ "\t" }}{{ .default }}{{ end }}')"

# path<TAB>id per Plasma package kept in kde/
packages="$(chezmoi --source "$ROOT_DIR/home" execute-template \
  '{{ range .kde.packages }}{{ .path }}{{ "\t" }}{{ .id }}{{ "\n" }}{{ end }}')"

changes=0
kwin_changed=0
login_needed=0

# Before P5a chezmoi symlinked whole *rc files into the source; those files left it, so on an
# older machine the links dangle. kwriteconfig6 then writes nothing yet exits 0, and KWin loses
# keys such as the fcitx5 input method. Remove the links so the writes below create real files.
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
for link in "$config_dir"/*; do
  [[ -L "$link" && ! -e "$link" ]] || continue
  [[ "$(readlink -- "$link")" == "$ROOT_DIR/home/"* ]] || continue
  printf '  %s: dangling link into the chezmoi source, removing it\n' "${link##*/}"
  run_or_print rm -- "$link"
done

# Plasma packages: copy the repository copy when the installed one is missing, differs, or
# contains symlinks. Plasma rejects package files that link outside the package ("Path
# traversal attempt detected"), which is how chezmoi symlink mode lost the Kuro splash.
pending_packages=()
while IFS=$'\t' read -r path id; do
  [[ -n "$path" ]] || continue
  source_dir="$ROOT_DIR/kde/$path/$id"
  target_dir="${XDG_DATA_HOME:-$HOME/.local/share}/$path/$id"
  [[ -d "$source_dir" ]] || die "kde.packages lists $id but $source_dir is missing."
  if [[ ! -e "$target_dir" && ! -L "$target_dir" ]]; then
    reason='<not installed>'
  elif [[ -L "$target_dir" || -n "$(find "$target_dir" -type l -print -quit)" ]]; then
    reason='symlinks Plasma refuses'
  elif ! diff -rq "$source_dir" "$target_dir" >/dev/null 2>&1; then
    reason='installed copy differs (dots capture keeps the installed one)'
  else
    continue
  fi
  printf '  package %s: %s -> kde/%s/%s\n' "$id" "$reason" "$path" "$id"
  pending_packages+=("$source_dir"$'\t'"$target_dir")
  changes=$((changes + 1))
done <<<"$packages"

current_theme="$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage)"
theme_changed=0
if [[ -n "$look_and_feel" && "$current_theme" != "$look_and_feel" ]]; then
  printf '  global theme: %s -> %s\n' "${current_theme:-<unset>}" "$look_and_feel"
  theme_changed=1
  changes=$((changes + 1))
fi

# fcitx5 input methods, read from its profile (fcitx5 saves it every few minutes and on exit)
fcitx5_changed=0
profile=(--file fcitx5/profile --group Groups/0)
current_ims=()
if [[ -n "$fcitx5_wanted" ]]; then
  IFS=$'\t' read -r im_layout im_list im_default <<<"$fcitx5_wanted"
  for ((i = 0; ; i++)); do
    im="$(kreadconfig6 --file fcitx5/profile --group "Groups/0/Items/$i" --key Name)"
    [[ -n "$im" ]] || break
    current_ims+=("$im")
  done
  current_im="$(kreadconfig6 "${profile[@]}" --key 'Default Layout'): ${current_ims[*]} (default $(kreadconfig6 "${profile[@]}" --key DefaultIM))"
  wanted_im="$im_layout: $im_list (default $im_default)"
  if [[ "$current_im" != "$wanted_im" ]]; then
    printf '  fcitx5 input methods: %s -> %s\n' "$current_im" "$wanted_im"
    fcitx5_changed=1
    changes=$((changes + 1))
  fi
fi

# The panel on the main screen (kde.panel): compare the running one, read through plasmashell
panel_changed=0
panel_wanted="$(panel_wanted_json "$ROOT_DIR")"
if [[ -n "$panel_wanted" ]]; then
  panel_current=''
  if has jq && has qdbus6; then
    panel_current="$(panel_current_json 2>/dev/null || true)"
  fi
  if [[ -z "$panel_current" ]]; then
    log_warn 'plasmashell does not answer (or jq is missing); the panel is left alone.'
  else
    panel_diff="$(diff <(panel_lines "$panel_wanted" <<<"$panel_current") \
      <(panel_lines "$panel_wanted" <<<"$panel_wanted") || true)"
    if [[ -n "$panel_diff" ]]; then
      printf '  panel on the main screen (removed, then built again from kde.yaml):\n'
      grep -E '^[<>]' <<<"$panel_diff" | sed -e 's/^< /    - /' -e 's/^> /    + /'
      panel_changed=1
      changes=$((changes + 1))
    fi
  fi
fi

# Collect the keys that differ: file, groups, key, value per entry
pending=()
while IFS=$'\t' read -r file groups key value; do
  [[ -n "$file" ]] || continue
  group_args=()
  IFS=$'\x1f' read -r -a group_list <<<"$groups"
  for group in "${group_list[@]}"; do
    group_args+=(--group "$group")
  done

  current="$(kreadconfig6 --file "$file" "${group_args[@]}" --key "$key")"
  [[ "$current" == "$value" ]] && continue

  printf '  %s [%s] %s: %s -> %s\n' "$file" "${groups//$'\x1f'/][}" "$key" "${current:-<unset>}" "$value"
  pending+=("$file"$'\t'"$groups"$'\t'"$key"$'\t'"$value")
  changes=$((changes + 1))
  [[ "$file" == 'kwinrc' ]] && kwin_changed=1
  [[ "$file" =~ ^(kcminputrc|powerdevilrc)$ ]] && login_needed=1
  # KWin's reconfigure neither adds virtual desktops nor loads an effect that was just enabled
  if [[ "$file" == 'kwinrc' ]]; then
    [[ "$groups" == 'Desktops' && "$key" == 'Number' ]] && login_needed=1
    [[ "$groups" == 'Plugins' && "$key" == *Enabled ]] && login_needed=1
  fi
done <<<"$settings"

if ((changes == 0)); then
  log_success 'KDE settings already match kde.yaml'
  exit 0
fi
log_step "$changes KDE setting(s) differ from kde.yaml"

# Packages first: the global theme and ksplashrc may name them
for entry in "${pending_packages[@]}"; do
  IFS=$'\t' read -r source_dir target_dir <<<"$entry"
  run_or_print rm -rf -- "$target_dir"
  run_or_print mkdir -p -- "$(dirname -- "$target_dir")"
  run_or_print cp -r -- "$source_dir" "$target_dir"
done

# The global theme rewrites colors in kdeglobals, so it goes first
if ((theme_changed)); then
  if has plasma-apply-lookandfeel; then
    run_or_print plasma-apply-lookandfeel --apply "$look_and_feel"
  else
    log_warn "plasma-apply-lookandfeel not found; pick $look_and_feel in System Settings."
  fi
fi

# Plasma has no call to edit a panel in place: remove it and build kde.yaml's. Widget settings
# kde.yaml does not list go back to their defaults. This comes before the keys: the menu's new
# shortcut makes kglobalaccel save kglobalshortcutsrc from memory, which drops shortcuts
# written to the file since the last login.
if ((panel_changed)); then
  if [[ "$DRY_RUN" == '1' ]]; then
    printf '+ qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript %s\n' \
      '<script: remove the panel on screen 0, build kde.panel>'
  else
    qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
      "$(panel_build_script "$panel_wanted")" >/dev/null
  fi
fi

for entry in "${pending[@]}"; do
  IFS=$'\t' read -r file groups key value <<<"$entry"
  group_args=()
  IFS=$'\x1f' read -r -a group_list <<<"$groups"
  for group in "${group_list[@]}"; do
    group_args+=(--group "$group")
  done
  run_or_print kwriteconfig6 --notify --file "$file" "${group_args[@]}" --key "$key" "$value"
done

# A global shortcut written only to kglobalshortcutsrc is lost: kglobalaccel keeps the shortcuts
# in memory and saves them over the file whenever one changes and at logout. So each one also
# goes to the running kglobalaccel, like System Settings does, and works at once. A shortcut it
# cannot take (kglobalaccel not running, a key name qt_key_code does not know) waits for a login.
kglobalaccel_owner="$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
  org.freedesktop.DBus NameHasOwner s org.kde.kglobalaccel 2>/dev/null || true)"
live_shortcuts=()
for entry in "${pending[@]}"; do
  IFS=$'\t' read -r file groups key value <<<"$entry"
  [[ "$file" == 'kglobalshortcutsrc' ]] || continue
  component="${groups##*$'\x1f'}" # [services][kitty.desktop] is the component kitty.desktop
  if [[ "$kglobalaccel_owner" == 'b true' ]] && shortcut_dbus_args "$component" "$key" "$value" >/dev/null; then
    live_shortcuts+=("$component"$'\t'"$key"$'\t'"$value")
  else
    login_needed=1
  fi
done
# kglobalaccel refuses a key another action holds, and the shortcuts here often trade keys
# (Meta+Q goes from the activity switcher to closing windows): free them all, then assign
for pass in free assign; do
  for entry in "${live_shortcuts[@]}"; do
    IFS=$'\t' read -r component key value <<<"$entry"
    [[ "$pass" == 'free' ]] && value='none'
    mapfile -t dbus_list < <(shortcut_dbus_args "$component" "$key" "$value")
    run_or_print busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel \
      setForeignShortcutKeys "${dbus_list[@]}"
  done
done

# A running fcitx5 keeps the list in memory and saves it over the profile, so it gets the list
# over D-Bus like fcitx5-configtool does; otherwise the profile is written for its next start.
if ((fcitx5_changed)); then
  read -r -a ims <<<"$im_list"
  fcitx5_owner="$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus NameHasOwner s org.fcitx.Fcitx5 2>/dev/null || true)"
  if [[ "$fcitx5_owner" == 'b true' ]]; then
    entries=()
    for im in "${ims[@]}"; do
      entries+=("$im" '')
    done
    run_or_print busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 \
      SetInputMethodGroupInfo 'ssa(ss)' Default "$im_layout" "${#ims[@]}" "${entries[@]}"
    run_or_print busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 \
      SetCurrentIM s "$im_default"
  else
    run_or_print kwriteconfig6 --file fcitx5/profile --group GroupOrder --key 0 Default
    run_or_print kwriteconfig6 "${profile[@]}" --key Name Default
    run_or_print kwriteconfig6 "${profile[@]}" --key 'Default Layout' "$im_layout"
    run_or_print kwriteconfig6 "${profile[@]}" --key DefaultIM "$im_default"
    for i in "${!ims[@]}"; do
      run_or_print kwriteconfig6 --file fcitx5/profile --group "Groups/0/Items/$i" --key Name "${ims[$i]}"
    done
    for ((i = ${#ims[@]}; i < ${#current_ims[@]}; i++)); do
      run_or_print kwriteconfig6 --file fcitx5/profile --group "Groups/0/Items/$i" --key Name --delete
    done
  fi
fi

if ((kwin_changed)) && has qdbus6 && qdbus6 org.kde.KWin >/dev/null 2>&1; then
  run_or_print qdbus6 org.kde.KWin /KWin reconfigure
fi
if ((login_needed)); then
  log_warn 'Global shortcuts, input devices, power settings, the number of virtual desktops and KWin effects take effect after the next login.'
fi

log_success 'KDE settings step complete'

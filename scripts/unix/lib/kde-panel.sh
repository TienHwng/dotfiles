# shellcheck shell=bash
# The Plasma panel on the main screen (screen 0), kept as kde.panel in kde.yaml (L4). Plasma
# stores panels in plasma-org.kde.plasma.desktop-appletsrc, a file it rewrites with
# per-machine ids, so the panel is read and rebuilt through plasmashell's scripting API
# instead. Used by setup-desktop.sh (compare, rebuild) and capture.sh (write the running panel
# back). Needs jq; plasmashell answers over D-Bus through qdbus6.

# Panel properties in the order they are shown and written
PANEL_PROPS='["location","height","hiding","floating","lengthMode","alignment","opacity"]'

# shellcheck disable=SC2016 # jq programs, not shell expansions
PANEL_JQ_DEFS='
def props: '"$PANEL_PROPS"';
# a widget is a type string or { type, shortcut, config: { group: { key: value } } }
def norm: if . == null then null else .widgets = ((.widgets // []) | map(if type == "string" then { type: . } else . end)) end;
# a scalar as YAML: bare when it is a plain word, else JSON-quoted
def q: if type == "string" and test("^[A-Za-z0-9_.-]+$") and (test("^(true|false|null|yes|no|on|off|[0-9.]+)$") | not) then . else tojson end;
def qs: tostring | if test("^[A-Za-z0-9_.-]+$") then . else tojson end;
# the config keys kde.yaml lists for widget $i, when the running widget there has the same type
def wanted_config($w; $i; $type): ($w.widgets[$i] // {}) as $ww | if $ww.type == $type then ($ww.config // {}) else {} end;
# whether kde.yaml sets a shortcut for widget $i of this type
def wanted_shortcut($w; $i; $type): ($w.widgets[$i] // {}) as $ww | $ww.type == $type and ($ww.shortcut != null);
'

# kde.panel as JSON, or nothing when kde.yaml has no panel. $1: the repository root
panel_wanted_json() {
  chezmoi --source "$1/home" execute-template '{{ with .kde.panel }}{{ toJson . }}{{ end }}'
}

# The running panel on screen 0 as JSON ({location, ..., widgets: [{type, shortcut, config}]}), "null"
# when that screen has none; fails when plasmashell does not answer
panel_current_json() {
  local script
  script='var out = null;
var ps = panels();
for (var i = 0; i < ps.length && out === null; i++) {
  var p = ps[i];
  if (p.screen != 0) continue;
  out = { location: p.location, height: p.height, hiding: p.hiding, floating: p.floating,
          lengthMode: p.lengthMode, alignment: p.alignment, opacity: p.opacity, widgets: [] };
  var ws = p.widgets();
  for (var j = 0; j < ws.length; j++) {
    // configGroups does not name the groups reliably, so read the ones widgets use
    var w = ws[j], config = {}, groups = ["General", "Appearance"];
    for (var g = 0; g < groups.length; g++) {
      w.currentConfigGroup = [groups[g]];
      var keys = w.configKeys, values = {};
      for (var k = 0; k < keys.length; k++) values[keys[k]] = String(w.readConfig(keys[k], ""));
      if (keys.length) config[groups[g]] = values;
    }
    out.widgets.push({ type: w.type, shortcut: String(w.globalShortcut || ""), config: config });
  }
}
print(JSON.stringify(out));'
  qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$script"
}

# One line per property, widget and widget key: the properties kde.yaml sets, every widget's
# type, and the config keys kde.yaml lists for that widget. $1: kde.yaml's panel (JSON);
# stdin: the panel to describe (kde.yaml's or the running one). Lines of both compare as text.
panel_lines() {
  jq -r --argjson w "$1" "$PANEL_JQ_DEFS"'
    ($w | norm) as $w | norm as $c
    | if $c == null then empty else
        (props[] as $k | select($w[$k] != null) | "\($k): \($c[$k] | tostring)"),
        ($c.widgets | to_entries[] | .key as $i | .value as $cw
          | "widget \($i + 1): \($cw.type)",
            (select(wanted_shortcut($w; $i; $cw.type)) | "widget \($i + 1) shortcut: \($cw.shortcut // "")"),
            (wanted_config($w; $i; $cw.type) | to_entries[] | .key as $g | .value | keys_unsorted[] as $k
              | "widget \($i + 1) [\($g)] \($k): \(($cw.config // {})[$g][$k] // "" | tostring)"))
      end'
}

# The kde.yaml block ("  panel:" and below) for the running panel on stdin: every property,
# every widget with its global shortcut when it has one, and the config keys kde.yaml lists for
# a widget of the same type at the same place (new widgets get no config). $1: kde.yaml's
# panel (JSON), may be "null"
panel_yaml() {
  jq -r --argjson w "${1:-null}" "$PANEL_JQ_DEFS"'
    ($w | norm) as $w | norm as $c
    | "  panel:",
      (props[] as $k | select($c[$k] != null) | "    \($k): \($c[$k] | q)"),
      "    widgets:",
      ($c.widgets | to_entries[] | .key as $i | .value as $cw
        | wanted_config($w; $i; $cw.type) as $keep
        | ($cw.shortcut // "") as $sc
        | if ($keep | length) == 0 and $sc == "" then "      - \($cw.type)"
          else "      - type: \($cw.type)",
               (select($sc != "") | "        shortcut: \($sc | q)"),
               (select($keep | length > 0) | "        config:"),
               ($keep | to_entries[] | .key as $g
                 | "          \($g | qs): { "
                   + ([.value | keys_unsorted[] as $k | "\($k | qs): \(($cw.config // {})[$g][$k] // "" | q)"] | join(", "))
                   + " }")
          end)'
}

# A plasmashell script that removes the panels on screen 0 and builds kde.yaml's panel there.
# $1: kde.yaml's panel (JSON)
panel_build_script() {
  local wanted
  wanted="$(jq -c "$PANEL_JQ_DEFS"' norm' <<<"$1")"
  printf 'var wanted = %s;\n' "$wanted"
  cat <<'EOF'
var old = panels();
for (var i = 0; i < old.length; i++) {
  if (old[i].screen == 0) old[i].remove();
}
var p = new Panel();
if (wanted.location !== undefined) p.location = String(wanted.location);
if (wanted.height !== undefined) p.height = Number(wanted.height);
if (wanted.hiding !== undefined) p.hiding = String(wanted.hiding);
if (wanted.floating !== undefined) p.floating = String(wanted.floating) == "true";
if (wanted.lengthMode !== undefined) p.lengthMode = String(wanted.lengthMode);
if (wanted.alignment !== undefined) p.alignment = String(wanted.alignment);
if (wanted.opacity !== undefined) p.opacity = String(wanted.opacity);
for (var j = 0; j < wanted.widgets.length; j++) {
  var spec = wanted.widgets[j];
  var w = p.addWidget(spec.type);
  var config = spec.config || {};
  for (var group in config) {
    w.currentConfigGroup = [group];
    for (var key in config[group]) w.writeConfig(key, String(config[group][key]));
  }
  // a widget reads its settings when it starts: without this the task manager kept no launchers
  w.reloadConfig();
  if (spec.shortcut) w.globalShortcut = String(spec.shortcut);
}
EOF
}

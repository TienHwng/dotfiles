-- ~/.config/wezterm/wezterm.lua
-- The Windows counterpart of kitty + tmux on CachyOS (home/dot_config/kitty, home/dot_config/tmux):
-- tmux does not run natively on Windows, so WezTerm's own tabs, panes and leader key play its part.
--   kitty: Catppuccin Mocha, MesloLGS Nerd Font Mono 11 with JetBrainsMono for the Vietnamese
--          letters Meslo lacks, 0.85 opacity, no title bar, beam cursor, padding 10,
--          Ctrl+C copies a selection, Ctrl+F searches, Ctrl+=/-/0 zoom, Ctrl+click opens links.
--   tmux:  leader Ctrl+A, | and - split, h/j/k/l resize (repeatable), m zooms, Tab last tab,
--          c new tab, [ copy mode (vi keys), r reloads; the bar sits on top with slanted
--          Catppuccin blocks: session, tabs (zoom mark, activity dot), directory, host, date, clock.
-- Not available here: kitty's cursor trail (Neovim draws one with smear-cursor on Windows) and
-- tmux's per-pane title lines.

local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder()

local is_windows = wezterm.target_triple:find("windows") ~= nil

-- Catppuccin Mocha
local c = {
  crust = "#11111b",
  base = "#1e1e2e",
  surface0 = "#313244",
  surface1 = "#45475a",
  overlay0 = "#6c7086",
  text = "#cdd6f4",
  subtext0 = "#a6adc8",
  lavender = "#b4befe",
  mauve = "#cba6f7",
  pink = "#f5c2e7",
  blue = "#89b4fa",
  green = "#a6e3a1",
  yellow = "#f9e2af",
  peach = "#fab387",
  red = "#f38ba8",
}

-- Nerd Font glyphs, the same ones tmux.conf uses
local g = {
  open = "\u{e0ba}", -- lower-right triangle: a block starts
  close = "\u{e0bc}", -- upper-left triangle: a block ends
  session = "\u{f0018}",
  zoom = "\u{f0293}",
  folder = "\u{f024b}",
  host = "\u{f048b}",
  date = "\u{f00ed}",
  clock = "\u{f0954}",
  dot = "\u{25cf}",
}

-- ── Look (kitty.conf) ───────────────────────────────────────────────────────
config.color_scheme = "Catppuccin Mocha"
config.font = wezterm.font_with_fallback({
  "MesloLGS Nerd Font Mono",
  "JetBrainsMono Nerd Font",
})
config.font_size = 11.0
config.default_cursor_style = "BlinkingBar"
-- Plain opacity, no Windows Acrylic: Acrylic tints the window flat grey and hides the wallpaper,
-- while kitty's light blur still shows it
config.window_background_opacity = 0.85
config.macos_window_background_blur = 20
-- Start at a size fastfetch fits in: the first pane prints before the window can be resized
config.initial_cols = 140
config.initial_rows = 38
config.window_decorations = "RESIZE"
config.window_padding = { left = 10, right = 10, top = 10, bottom = 10 }
config.window_close_confirmation = "NeverPrompt"
config.enable_kitty_graphics = true
config.scrollback_lines = 50000
-- Text in inactive panes is dimmed a little, so the active one stands out (tmux window-style)
config.inactive_pane_hsb = { saturation = 0.9, brightness = 0.75 }
config.colors = {
  split = c.overlay0,
  tab_bar = { background = c.base },
}

if is_windows then
  config.default_prog = { "pwsh.exe", "-NoLogo" }
end

-- fastfetch runs in the first pane of a window only (zshrc does the same with tmux on Linux):
-- the profile reads DOTS_FASTFETCH, and tabs and splits opened below set it to 0.
config.set_environment_variables = { DOTS_FASTFETCH = "1" }
local quiet = { DOTS_FASTFETCH = "0" }

-- ── Keys ────────────────────────────────────────────────────────────────────
-- Copy the selection if there is one, otherwise send Ctrl+C (kitty copy_or_interrupt)
local copy_or_interrupt = wezterm.action_callback(function(window, pane)
  if window:get_selection_text_for_pane(pane) ~= "" then
    window:perform_action(act.CopyTo("Clipboard"), pane)
    window:perform_action(act.ClearSelection, pane)
  else
    window:perform_action(act.SendKey({ key = "c", mods = "CTRL" }), pane)
  end
end)

-- Resize once, then keep resizing with h/j/k/l until another key (tmux bind -r)
local function resize(direction)
  return act.Multiple({
    act.AdjustPaneSize({ direction, 5 }),
    act.ActivateKeyTable({ name = "resize_pane", one_shot = false, timeout_milliseconds = 1000 }),
  })
end

config.leader = { key = "a", mods = "CTRL", timeout_milliseconds = 1500 }
config.keys = {
  -- kitty mapping.conf
  { key = "c", mods = "CTRL", action = copy_or_interrupt },
  { key = "f", mods = "CTRL", action = act.Search("CurrentSelectionOrEmptyString") },
  { key = "f", mods = "CTRL|SHIFT", action = act.Search("CurrentSelectionOrEmptyString") },
  { key = "PageUp", mods = "CTRL|SHIFT", action = act.ScrollByPage(-1) },
  { key = "PageDown", mods = "CTRL|SHIFT", action = act.ScrollByPage(1) },
  { key = "=", mods = "CTRL", action = act.IncreaseFontSize },
  { key = "+", mods = "CTRL|SHIFT", action = act.IncreaseFontSize },
  { key = "-", mods = "CTRL", action = act.DecreaseFontSize },
  { key = "_", mods = "CTRL|SHIFT", action = act.DecreaseFontSize },
  { key = "0", mods = "CTRL", action = act.ResetFontSize },

  -- tmux.conf, behind the leader Ctrl+A
  { key = "a", mods = "LEADER|CTRL", action = act.SendKey({ key = "a", mods = "CTRL" }) },
  { key = "|", mods = "LEADER|SHIFT", action = act.SplitPane({ direction = "Right", command = { set_environment_variables = quiet } }) },
  { key = "-", mods = "LEADER", action = act.SplitPane({ direction = "Down", command = { set_environment_variables = quiet } }) },
  { key = "c", mods = "LEADER", action = act.SpawnCommandInNewTab({ set_environment_variables = quiet }) },
  { key = "r", mods = "LEADER", action = act.ReloadConfiguration },
  { key = "h", mods = "LEADER", action = resize("Left") },
  { key = "j", mods = "LEADER", action = resize("Down") },
  { key = "k", mods = "LEADER", action = resize("Up") },
  { key = "l", mods = "LEADER", action = resize("Right") },
  { key = "m", mods = "LEADER", action = act.TogglePaneZoomState },
  { key = "z", mods = "LEADER", action = act.TogglePaneZoomState },
  { key = "Tab", mods = "LEADER", action = act.ActivateLastTab },
  { key = "n", mods = "LEADER", action = act.ActivateTabRelative(1) },
  { key = "p", mods = "LEADER", action = act.ActivateTabRelative(-1) },
  { key = "[", mods = "LEADER", action = act.ActivateCopyMode },
  { key = "x", mods = "LEADER", action = act.CloseCurrentPane({ confirm = true }) },
  { key = "LeftArrow", mods = "LEADER", action = act.ActivatePaneDirection("Left") },
  { key = "DownArrow", mods = "LEADER", action = act.ActivatePaneDirection("Down") },
  { key = "UpArrow", mods = "LEADER", action = act.ActivatePaneDirection("Up") },
  { key = "RightArrow", mods = "LEADER", action = act.ActivatePaneDirection("Right") },
  {
    key = ",",
    mods = "LEADER",
    action = act.PromptInputLine({
      description = "Rename tab",
      action = wezterm.action_callback(function(window, _, line)
        if line and line ~= "" then
          window:active_tab():set_title(line)
        end
      end),
    }),
  },
}
for i = 1, 9 do
  table.insert(config.keys, { key = tostring(i), mods = "LEADER", action = act.ActivateTab(i - 1) })
end

config.key_tables = {
  resize_pane = {
    { key = "h", action = act.AdjustPaneSize({ "Left", 5 }) },
    { key = "j", action = act.AdjustPaneSize({ "Down", 5 }) },
    { key = "k", action = act.AdjustPaneSize({ "Up", 5 }) },
    { key = "l", action = act.AdjustPaneSize({ "Right", 5 }) },
    { key = "Escape", action = act.PopKeyTable },
  },
}

-- Links open with Ctrl+click only (kitty show_hyperlink_targets ctrl); a plain click selects
config.mouse_bindings = {
  {
    event = { Up = { streak = 1, button = "Left" } },
    mods = "NONE",
    action = act.CompleteSelection("ClipboardAndPrimarySelection"),
  },
  { event = { Up = { streak = 1, button = "Left" } }, mods = "CTRL", action = act.OpenLinkAtMouseCursor },
  { event = { Down = { streak = 1, button = "Left" } }, mods = "CTRL", action = act.Nop },
}

-- ── Bar on top, drawn like tmux.conf ────────────────────────────────────────
config.use_fancy_tab_bar = false
config.tab_bar_at_bottom = false
config.hide_tab_bar_if_only_one_tab = false
config.show_new_tab_button_in_tab_bar = false
config.tab_max_width = 32
config.status_update_interval = 1000

-- One slanted block: the opening triangle, the text, the closing triangle
local function block(bg, fg, text, bold)
  return {
    { Background = { Color = c.base } },
    { Foreground = { Color = bg } },
    { Text = g.open },
    { Background = { Color = bg } },
    { Foreground = { Color = fg } },
    { Attribute = { Intensity = bold and "Bold" or "Normal" } },
    { Text = text },
    { Attribute = { Intensity = "Normal" } },
    { Background = { Color = c.base } },
    { Foreground = { Color = bg } },
    { Text = g.close },
  }
end

local function append(list, items)
  for _, item in ipairs(items) do
    table.insert(list, item)
  end
  return list
end

local function basename(path)
  return (path:gsub("[/\\]+$", ""):match("([^/\\]+)$")) or path
end

local function current_dir(pane)
  local cwd = pane:get_current_working_dir()
  if not cwd then
    return nil
  end
  -- A Url object in newer WezTerm, a file:// string in older ones
  local path = type(cwd) == "userdata" and cwd.file_path or tostring(cwd):gsub("^file://[^/]*", "")
  path = path:gsub("%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end)
  return basename(path)
end

-- Tabs: grey blocks, a lavender one for the active tab; zoom mark and activity dot
wezterm.on("format-tab-title", function(tab)
  local title = tab.tab_title
  if not title or title == "" then
    title = (basename(tab.active_pane.title):gsub("%.exe$", ""))
  end
  local index = tostring(tab.tab_index + 1)
  local zoomed = tab.active_pane.is_zoomed and (" " .. g.zoom) or ""

  if tab.is_active then
    return block(c.lavender, c.crust, " " .. index .. " " .. title .. zoomed .. " ", true)
  end

  local busy = false
  for _, p in ipairs(tab.panes) do
    if p.has_unseen_output then
      busy = true
    end
  end
  return {
    { Background = { Color = c.base } },
    { Foreground = { Color = c.surface0 } },
    { Text = g.open },
    { Background = { Color = c.surface0 } },
    { Foreground = { Color = c.overlay0 } },
    { Text = " " .. index .. " " },
    { Foreground = { Color = c.subtext0 } },
    { Text = title .. zoomed },
    { Foreground = { Color = c.peach } },
    { Text = busy and (" " .. g.dot) or "" },
    { Text = " " },
    { Background = { Color = c.base } },
    { Foreground = { Color = c.surface0 } },
    { Text = g.close },
  }
end)

-- Left: the workspace in mauve, peach while the leader is held, green in copy mode.
-- Right: directory, host, date in grey blocks, the clock in green.
wezterm.on("update-status", function(window, pane)
  local accent = c.mauve
  if window:leader_is_active() then
    accent = c.peach
  elseif window:active_key_table() == "copy_mode" or window:active_key_table() == "search_mode" then
    accent = c.green
  end
  local workspace = window:active_workspace()
  window:set_left_status(wezterm.format({
    { Background = { Color = accent } },
    { Foreground = { Color = c.crust } },
    { Attribute = { Intensity = "Bold" } },
    { Text = " " .. g.session .. " " .. workspace .. " " },
    { Attribute = { Intensity = "Normal" } },
    { Background = { Color = c.base } },
    { Foreground = { Color = accent } },
    { Text = g.close .. " " },
  }))

  local right = {}
  local dir = current_dir(pane)
  if dir then
    append(right, block(c.surface0, c.blue, " " .. g.folder .. " " .. dir .. " "))
  end
  append(right, block(c.surface0, c.pink, " " .. g.host .. " " .. wezterm.hostname() .. " "))
  append(right, block(c.surface0, c.yellow, " " .. g.date .. " " .. wezterm.strftime("%a %d/%m") .. " "))
  append(right, {
    { Background = { Color = c.base } },
    { Foreground = { Color = c.green } },
    { Text = g.open },
    { Background = { Color = c.green } },
    { Foreground = { Color = c.crust } },
    { Attribute = { Intensity = "Bold" } },
    { Text = " " .. g.clock .. " " .. wezterm.strftime("%H:%M") .. " " },
  })
  window:set_right_status(wezterm.format(right))
end)

return config

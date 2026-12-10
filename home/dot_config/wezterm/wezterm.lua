-- ~/.config/wezterm/wezterm.lua
-- WezTerm is kitty's stand-in on Windows, and only kitty's: on Linux kitty starts zsh, whose
-- .zshrc opens tmux; here WezTerm starts pwsh, whose profile opens psmux, the native tmux for
-- Windows, with the same tmux.conf (bar, prefix Ctrl+A, keys, Ctrl+h/j/k/l with Neovim) and then
-- fastfetch. So this file copies kitty.conf and mapping.conf and nothing of tmux:
--   Catppuccin (the flavor dots theme picked), MesloLGS Nerd Font Mono 11 with JetBrainsMono
--   for the Vietnamese letters Meslo lacks, 0.05 opacity, no title bar, beam cursor, padding 10,
--   no close prompt, Ctrl+C copies a selection, Ctrl+F searches, Ctrl+Shift+PgUp/PgDn scroll,
--   Ctrl+=/-/0 zoom, Ctrl+click opens links.
-- Not available here: kitty's cursor trail (Neovim draws one with smear-cursor on Windows) and
-- the exact colour of kitty's blur: Windows Acrylic adds its own tint (made dark below), and
-- Windows drops the blur for a solid grey while the window is not focused.

local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder()

local is_windows = wezterm.target_triple:find("windows") ~= nil

-- ── Look (kitty.conf) ───────────────────────────────────────────────────────
-- The Catppuccin flavor `dots theme` picked, from ~/.config/dots/theme (one word: latte, frappe,
-- macchiato or mocha); WezTerm reloads when that file changes. Mocha when it is missing.
local flavors = { latte = "Latte", frappe = "Frappe", macchiato = "Macchiato", mocha = "Mocha" }
local theme_file = wezterm.home_dir .. "/.config/dots/theme"
local flavor = "mocha"
local f = io.open(theme_file, "r")
if f then
  local word = (f:read("*l") or ""):match("^%s*(%a+)")
  f:close()
  if word and flavors[word] then
    flavor = word
  end
  wezterm.add_to_config_reload_watch_list(theme_file)
end
config.color_scheme = "Catppuccin " .. flavors[flavor]
config.font = wezterm.font_with_fallback({
  "MesloLGS Nerd Font Mono",
  "JetBrainsMono Nerd Font",
})
config.font_size = 11.0
config.default_cursor_style = "BlinkingBar"
-- 0.05, not kitty's 0.85: Acrylic already blurs and tints what is behind the window, so the
-- colour scheme's background is only a trace on top; the owner tried 0.9, 0.5, 0.25, 0.1 and
-- 0.05 once the tint was dark (2026-12-10). At 0.85 and 0.7 under the old light tint nothing
-- behind could be made out. The older Windows 10 blur (SetWindowCompositionAttribute) turned
-- the window opaque when tried.
config.window_background_opacity = 0.05
-- Blur what is behind the window, like kitty's background_blur, so text in a window underneath
-- does not show through. Plain opacity without it showed that text sharp and hard to read.
config.win32_system_backdrop = "Acrylic"
-- The flavor's crust (catppuccin.yaml), as kitty's background tint
local crust = { latte = "#dce0e8", frappe = "#232634", macchiato = "#181926", mocha = "#11111b" }
config.win32_acrylic_accent_color = crust[flavor]
-- Acrylic's tint follows each window's dark-mode flag, which WezTerm leaves at the Windows app
-- mode: with light apps the blur came out milky grey. dark-backdrop.ps1 sets the flag from the
-- flavor instead (dark for all but Latte), for WezTerm alone; Windows keeps its own mode. It
-- runs in the background whenever a window's config loads (a new window, a theme change).
if is_windows then
  local backdrop_script = wezterm.home_dir .. "/.config/wezterm/dark-backdrop.ps1"
  wezterm.on("window-config-reloaded", function()
    local args = {
      "powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
      "-WindowStyle", "Hidden", "-File", backdrop_script, "-ProcessId", tostring(wezterm.procinfo.pid()),
    }
    if flavor == "latte" then
      table.insert(args, "-Light")
    end
    wezterm.background_child_process(args)
  end)
end
config.macos_window_background_blur = 20
-- Start at a size fastfetch fits in: the first pane prints before the window can be resized, and
-- what does not fit scrolls into psmux's history, out of sight. fastfetch prints 40 lines, then
-- the prompt takes 2 and psmux's bar 1: 38 rows hid the top 5 (2026-12-10).
config.initial_cols = 140
config.initial_rows = 45
config.window_decorations = "RESIZE"
config.window_padding = { left = 10, right = 10, top = 10, bottom = 10 }
config.window_close_confirmation = "NeverPrompt"
config.enable_kitty_graphics = true
-- Smoothness: WezTerm draws at most 60 frames a second by default, which looks laggy on the
-- 200 Hz external screen. The front end stays the default OpenGL: WebGpu (tried 2026-12-09)
-- drew the window opaque grey on Windows, losing the 0.85 opacity.
config.max_fps = 200
config.animation_fps = 60
-- tmux (psmux) draws the bar, as on Linux; WezTerm's own tabs stay hidden until there are two
config.enable_tab_bar = true
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false

-- Whether an executable is in a folder on PATH, read once when the config loads
local function on_path(exe)
  for dir in (os.getenv("PATH") or ""):gmatch("[^;]+") do
    local f = io.open(dir .. "\\" .. exe, "rb")
    if f then
      f:close()
      return true
    end
  end
  return false
end

local function file_exists(path)
  local f = io.open(path, "rb")
  if f then
    f:close()
    return true
  end
  return false
end

-- A newer ConPTY (OpenConsole.exe + conpty.dll) for psmux's panes. psmux runs each pane on the
-- Windows inbox console host, which holds every key typed into pwsh for about 16 ms; OpenConsole
-- 1.22+ does not (psmux docs: 16.7 ms -> 2.3 ms). VS Code ships one, so psmux borrows it through
-- PSMUX_CONPTY_DIR. A folder that disappears (VS Code updated) only makes psmux fall back to the
-- inbox host, so a stale path costs speed, never a broken pane.
local function newer_conpty_dir()
  local roots = {
    (os.getenv("LOCALAPPDATA") or "") .. "\\Programs\\Microsoft VS Code",
    (os.getenv("ProgramFiles") or "C:\\Program Files") .. "\\Microsoft VS Code",
  }
  local tail = "resources/app/node_modules.asar.unpacked/node-pty/build/Release/conpty"
  for _, root in ipairs(roots) do
    -- VS Code keeps each version in its own folder; a direct layout is older releases
    local ok, dirs = pcall(wezterm.glob, "*/" .. tail, root)
    local found = ok and dirs or {}
    table.insert(found, tail)
    for _, rel in ipairs(found) do
      local dir = root .. "\\" .. rel:gsub("/", "\\")
      if file_exists(dir .. "\\OpenConsole.exe") and file_exists(dir .. "\\conpty.dll") then
        return dir
      end
    end
  end
  return nil
end

if is_windows then
  -- An explicit PSMUX_CONPTY_DIR in the environment wins; DOTS_NO_CONPTY=1 keeps the inbox host
  if os.getenv("PSMUX_CONPTY_DIR") == nil and os.getenv("DOTS_NO_CONPTY") == nil then
    local conpty = newer_conpty_dir()
    if conpty then
      config.set_environment_variables = { PSMUX_CONPTY_DIR = conpty }
    end
  end

  -- WezTerm starts psmux itself, as .zshrc does on kitty: each window its own session, gone when
  -- the window closes, fastfetch in its first pane. Starting it straight from here, not from the
  -- PowerShell profile, saves a whole pwsh start (0.4 s or more). DOTS_NO_TMUX=1 in the
  -- environment, or no psmux, keeps a plain pwsh, whose profile still opens psmux if it can.
  if os.getenv("DOTS_NO_TMUX") == nil and on_path("psmux.exe") then
    config.default_prog = {
      "psmux.exe", "new-session", "-e", "DOTS_FASTFETCH=1",
      ";", "set-option", "destroy-unattached", "on",
    }
  else
    config.default_prog = { "pwsh.exe", "-NoLogo" }
  end
  -- If psmux or pwsh fails to start, keep the window and its error instead of closing it
  config.exit_behavior = "CloseOnCleanExit"
end

-- ── Keys (mapping.conf) ─────────────────────────────────────────────────────
-- Copy the selection if there is one, otherwise send Ctrl+C (kitty copy_or_interrupt)
local copy_or_interrupt = wezterm.action_callback(function(window, pane)
  if window:get_selection_text_for_pane(pane) ~= "" then
    window:perform_action(act.CopyTo("Clipboard"), pane)
    window:perform_action(act.ClearSelection, pane)
  else
    window:perform_action(act.SendKey({ key = "c", mods = "CTRL" }), pane)
  end
end)

config.keys = {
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

-- No title bar and no tab bar (psmux draws the bar), so Alt+drag moves the window, as
-- Meta+drag does on KDE. It is listed twice: psmux turns on mouse reporting (tmux.conf
-- `mouse on`), and while a program in the pane reports the mouse WezTerm only looks at bindings
-- marked mouse_reporting = true, so without it the drag went to psmux, which entered copy mode.
-- Ctrl+Shift+drag, also tried, did not move the window with psmux running (2026-12-09).
for _, reporting in ipairs({ false, true }) do
  table.insert(config.mouse_bindings, {
    event = { Drag = { streak = 1, button = "Left" } },
    mods = "ALT",
    mouse_reporting = reporting,
    action = act.StartWindowDrag,
  })
end

return config

-- Catppuccin Mocha, the palette kitty and tmux use. The background is transparent so kitty's
-- frosted glass (background_opacity + background_blur) shows through, floats included.
return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    opts = {
      flavour = "mocha",
      transparent_background = true,
      float = { transparent = true, solid = false },
      term_colors = true,
      styles = {
        comments = { "italic" },
        keywords = { "italic" },
      },
      custom_highlights = function(c)
        return {
          -- rounded borders in lavender, like tmux's active pane
          FloatBorder = { fg = c.lavender, bg = "NONE" },
          FloatTitle = { fg = c.mauve, bg = "NONE", style = { "bold" } },
          WinSeparator = { fg = c.surface1, bg = "NONE" },
          -- the current line number stands out, the line itself only faintly
          CursorLineNr = { fg = c.mauve, style = { "bold" } },
          CursorLine = { bg = c.surface0 },
          Visual = { bg = c.surface1, style = { "bold" } },
          -- the dashboard: logo from mauve to blue, shortcuts in peach
          AlphaHeader1 = { fg = c.mauve },
          AlphaHeader2 = { fg = c.pink },
          AlphaHeader3 = { fg = c.flamingo },
          AlphaHeader4 = { fg = c.lavender },
          AlphaHeader5 = { fg = c.sapphire },
          AlphaHeader6 = { fg = c.blue },
          AlphaButtons = { fg = c.text },
          AlphaShortcut = { fg = c.peach, style = { "bold" } },
          AlphaFooter = { fg = c.overlay1, style = { "italic" } },
        }
      end,
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "catppuccin-mocha",
    },
  },
}

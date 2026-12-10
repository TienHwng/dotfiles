-- Catppuccin, the palette kitty, WezTerm and tmux use, in the flavor `dots theme` picked: one
-- word in ~/.config/dots/theme (latte, frappe, macchiato, mocha), Mocha when it is missing.
-- The background is transparent so kitty's frosted glass (background_opacity + background_blur)
-- shows through, floats included. A new flavor shows in the next Neovim, or now with
-- :colorscheme catppuccin-<flavor>.
local flavor = "mocha"
local ok, lines = pcall(vim.fn.readfile, vim.fn.expand("~/.config/dots/theme"), "", 1)
if ok and lines[1] then
  local word = vim.trim(lines[1])
  if vim.tbl_contains({ "latte", "frappe", "macchiato", "mocha" }, word) then
    flavor = word
  end
end

return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    opts = {
      flavour = flavor,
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
      colorscheme = "catppuccin-" .. flavor,
    },
  },
}

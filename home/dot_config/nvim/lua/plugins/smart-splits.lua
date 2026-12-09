-- Ctrl+h/j/k/l move between Neovim splits and, at the edge of Neovim, on to the next tmux pane
-- (tmux.conf sends the keys to Neovim while the pane's @pane-is-vim is set, which the tmux
-- backend does at start). Without tmux (Windows, a plain kitty window) they move between splits
-- only, like LazyVim's own <C-w>h... maps they replace. Not lazy: tmux must see @pane-is-vim at
-- once. smart-splits 3 ships no backends; the tmux one is its own plugin.
return {
  "smart-splits-nvim/smart-splits.nvim",
  lazy = false,
  dependencies = { { "smart-splits-nvim/backend-tmux", main = "smart-splits-backend-tmux" } },
  opts = {
    -- at the edge, stay put instead of wrapping to the other side
    move = { at_edge = "stop" },
    -- outside tmux there is no backend to find, and that is fine
    mux = { backend = "smart-splits-backend-tmux", warn_if_unusable = false },
  },
  keys = {
    { "<C-h>", function() require("smart-splits").move_cursor_left() end, desc = "Go to the left split or pane" },
    { "<C-j>", function() require("smart-splits").move_cursor_down() end, desc = "Go to the lower split or pane" },
    { "<C-k>", function() require("smart-splits").move_cursor_up() end, desc = "Go to the upper split or pane" },
    { "<C-l>", function() require("smart-splits").move_cursor_right() end, desc = "Go to the right split or pane" },
  },
}

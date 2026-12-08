-- The cursor leaves a short smear as it moves (the ui.smear-cursor extra). Only on Windows:
-- on Linux kitty draws the same trail itself (cursor_trail in kitty.conf), and both at once
-- would draw it twice. Windows Terminal has no such effect.
return {
  "sphamba/smear-cursor.nvim",
  cond = vim.g.neovide == nil and vim.fn.has("win32") == 1,
}

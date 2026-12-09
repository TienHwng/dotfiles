-- The cursor leaves a short smear as it moves (the ui.smear-cursor extra). Only on Windows:
-- on Linux kitty draws the same trail itself (cursor_trail in kitty.conf), and both at once
-- would draw it twice. Windows Terminal has no such effect. Off inside tmux (psmux): the smear
-- left stray block characters and letters on the screen there (2026-12-09), with the inbox
-- console host and with OpenConsole alike, so it only runs in a plain terminal window.
return {
  "sphamba/smear-cursor.nvim",
  cond = vim.g.neovide == nil and vim.fn.has("win32") == 1 and vim.env.TMUX == nil,
}

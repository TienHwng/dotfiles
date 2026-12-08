-- Vietnamese typing: switch fcitx5 to the English keyboard on leaving insert mode (Telex would
-- turn normal-mode keys such as `dd` into `đ`) and back to the previous input method (lotus) on
-- entering it. Skipped where fcitx5-remote is absent (Windows, servers).
return {
  "keaising/im-select.nvim",
  cond = vim.fn.executable("fcitx5-remote") == 1,
  event = "VeryLazy",
  opts = {
    default_im_select = "keyboard-us",
    default_command = "fcitx5-remote",
    set_default_events = { "InsertLeave", "CmdlineLeave" },
    set_previous_events = { "InsertEnter" },
  },
}

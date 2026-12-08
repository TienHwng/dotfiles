-- Languages LazyVim has no extra for: Bash (the repository's scripts) and Verilog/SystemVerilog
-- (Vivado projects). Mason installs the servers and tools on first start.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        bashls = {},
        verible = {},
      },
    },
  },
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "shellcheck", "shfmt" } },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "bash", "systemverilog" } },
  },
  {
    -- shfmt with the repository's style (2 spaces, indented case, binary ops at line start)
    "stevearc/conform.nvim",
    opts = {
      formatters = {
        shfmt = { prepend_args = { "-i", "2", "-ci", "-bn" } },
      },
    },
  },
}

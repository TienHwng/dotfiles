-- Looks: the dashboard logo, a statusline of rounded pills like the tmux bar, and rounded
-- borders on completion menus and LSP popups. Colours come from colorscheme.lua.
local logo = {
  [[██╗  ██╗██╗    ██╗███╗   ██╗ ██████╗ ]],
  [[██║  ██║██║    ██║████╗  ██║██╔════╝ ]],
  [[███████║██║ █╗ ██║██╔██╗ ██║██║  ███╗]],
  [[██╔══██║██║███╗██║██║╚██╗██║██║   ██║]],
  [[██║  ██║╚███╔███╔╝██║ ╚████║╚██████╔╝]],
  [[╚═╝  ╚═╝ ╚══╝╚══╝ ╚═╝  ╚═══╝ ╚═════╝ ]],
}

return {
  {
    "goolord/alpha-nvim",
    optional = true,
    opts = function(_, dashboard)
      local header = vim.list_extend({ "" }, logo)
      vim.list_extend(header, { "", "      " .. os.date("%A, %d/%m/%Y") })
      dashboard.section.header.val = header
      -- one colour per logo line: mauve at the top fading to blue at the bottom. Every line
      -- needs an entry, blank ones too: alpha reads a list of lists only when the first
      -- entry holds a highlight.
      local hl = { { { "AlphaFooter", 0, -1 } } }
      for i = 1, #logo do
        hl[#hl + 1] = { { "AlphaHeader" .. i, 0, -1 } }
      end
      hl[#hl + 1] = { { "AlphaFooter", 0, -1 } }
      hl[#hl + 1] = { { "AlphaFooter", 0, -1 } }
      dashboard.section.header.opts.hl = hl
    end,
  },

  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.options.component_separators = { left = "", right = "" }
      opts.options.section_separators = { left = "", right = "" }
      -- round outer ends: the mode pill on the left, the clock pill on the right
      opts.sections.lualine_a = {
        { "mode", separator = { left = "", right = "" }, padding = { left = 0, right = 1 } },
      }
      opts.sections.lualine_z = {
        {
          function()
            return " " .. os.date("%H:%M")
          end,
          separator = { left = "", right = "" },
          padding = { left = 1, right = 0 },
        },
      }
    end,
  },

  {
    "saghen/blink.cmp",
    optional = true,
    opts = {
      completion = {
        menu = { border = "rounded" },
        documentation = { window = { border = "rounded" } },
      },
      signature = { window = { border = "rounded" } },
    },
  },

  {
    "folke/noice.nvim",
    optional = true,
    opts = {
      presets = { lsp_doc_border = true },
    },
  },

  -- Side panels (neo-tree, outline...) open at once. edgy's default slide (30 fps, 120 cells a
  -- second) took 0.3 s and looked like lag; sped up to 0.05 s it looked no different from none
  {
    "folke/edgy.nvim",
    optional = true,
    opts = { animate = { enabled = false } },
  },
}

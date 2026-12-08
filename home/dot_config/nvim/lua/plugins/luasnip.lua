-- LuaSnip (the coding.luasnip extra) with snippets written in Lua under luasnippets/<filetype>.lua
-- and autosnippets on: they expand as soon as their trigger is typed, without Tab
return {
  "L3MON4D3/LuaSnip",
  opts = {
    enable_autosnippets = true,
    -- select text, press Tab, then expand a snippet that wraps it (LS_SELECT_RAW)
    store_selection_keys = "<Tab>",
  },
  config = function(_, opts)
    require("luasnip").setup(opts)
    require("luasnip.loaders.from_lua").lazy_load({ paths = { vim.fn.stdpath("config") .. "/luasnippets" } })
  end,
}

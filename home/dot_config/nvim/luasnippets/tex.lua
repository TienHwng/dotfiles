-- LaTeX snippets. Math snippets expand only inside math ($...$, \[...\], equation, align...),
-- detected by vimtex, so typing the same letters in prose does nothing.
-- Autosnippets (`auto`) expand as soon as the trigger is typed; the others need Tab.

local function in_math()
  return vim.fn["vimtex#syntax#in_mathzone"]() == 1
end
-- code where words like `mkdir` show up: verbatim, \verb, lstlisting, minted (vimtex syntax
-- zones) and an unclosed \texttt{ earlier on the line
local function in_code(line_to_cursor)
  if vim.fn["vimtex#syntax#in"]("tex\\(Verb\\|Lst\\|Minted\\)Zone") == 1 then
    return true
  end
  local last
  for pos in line_to_cursor:gmatch("()\\texttt{") do
    last = pos
  end
  if not last then
    return false
  end
  local rest = line_to_cursor:sub(last)
  local _, opens = rest:gsub("{", "")
  local _, closes = rest:gsub("}", "")
  return opens > closes
end
local function in_text(line_to_cursor)
  return not in_math() and not in_code(line_to_cursor)
end
-- in math, and the trigger is not the end of a command typed by hand (\sum, \hat, \pm...)
local function in_math_not_command(line_to_cursor, matched_trigger)
  return in_math() and line_to_cursor:sub(-#matched_trigger - 1, -#matched_trigger - 1) ~= "\\"
end

local snippets, autosnippets = {}, {}

-- add a snippet: opts.auto puts it in autosnippets, opts.math / opts.text set where it works
local function add(trig, body, opts)
  opts = opts or {}
  local context = { trig = trig, wordTrig = opts.wordTrig ~= false, desc = opts.desc }
  if opts.pattern then
    context.trigEngine = "pattern"
  end
  if opts.math then
    context.condition = in_math_not_command
  elseif opts.text then
    context.condition = in_text
  end
  table.insert(opts.auto and autosnippets or snippets, s(context, body))
end

-- Environments and document structure (Tab) ---------------------------------------------------
add("beg", fmta("\\begin{<>}\n\t<>\n\\end{<>}", { i(1), i(0), rep(1) }), { desc = "environment" })
add("enum", fmta("\\begin{enumerate}\n\t\\item <>\n\\end{enumerate}", { i(0) }), { desc = "enumerate" })
add("item", fmta("\\begin{itemize}\n\t\\item <>\n\\end{itemize}", { i(0) }), { desc = "itemize" })
add("ali", fmta("\\begin{align*}\n\t<>\n\\end{align*}", { i(0) }), { desc = "align*" })
add("eq", fmta("\\begin{equation}\n\t<>\n\\end{equation}", { i(0) }), { desc = "equation" })
add(
  "fig",
  fmta(
    [[
\begin{figure}[htbp]
	\centering
	\includegraphics[width=<>\linewidth]{<>}
	\caption{<>}
	\label{fig:<>}
\end{figure}]],
    { i(1, "0.8"), i(2), i(3), i(4) }
  ),
  { desc = "figure" }
)
add("sec", fmta("\\section{<>}", { i(1) }), { desc = "section" })
add("ssec", fmta("\\subsection{<>}", { i(1) }), { desc = "subsection" })
add(
  "bf",
  fmta("\\textbf{<>}", { d(1, function(_, snip)
    return sn(nil, i(1, snip.env.LS_SELECT_RAW))
  end) }),
  { desc = "bold (wraps the selection)" }
)
add(
  "it",
  fmta("\\textit{<>}", { d(1, function(_, snip)
    return sn(nil, i(1, snip.env.LS_SELECT_RAW))
  end) }),
  { desc = "italic (wraps the selection)" }
)

-- Entering math (auto, in prose only) -----------------------------------------------------------
add("mk", fmta("$<>$", { i(1) }), { auto = true, text = true, desc = "inline math" })
add("dm", fmta("\\[\n\t<>\n\\]", { i(0) }), { auto = true, text = true, desc = "display math" })

-- Inside math (auto) ----------------------------------------------------------------------------
local math_auto = {
  -- fractions, roots, powers, indices
  { "ff", fmta("\\frac{<>}{<>}", { i(1), i(2) }) },
  { "//", fmta("\\frac{<>}{<>}", { i(1), i(2) }) },
  { "sq", fmta("\\sqrt{<>}", { i(1) }) },
  { "sr", t("^2") },
  { "cb", t("^3") },
  { "td", fmta("^{<>}", { i(1) }) },
  { "__", fmta("_{<>}", { i(1) }) },
  { "invs", t("^{-1}") },
  -- relations and arrows
  { "!=", t("\\neq ") },
  { "<=", t("\\le ") },
  { ">=", t("\\ge ") },
  { "~~", t("\\approx ") },
  { "->", t("\\to ") },
  { "=>", t("\\implies ") },
  { "iff", t("\\iff ") },
  { "inn", t("\\in ") },
  { "notin", t("\\notin ") },
  { "sub=", t("\\subseteq ") },
  -- operators and symbols
  { "**", t("\\cdot ") },
  { "xx", t("\\times ") },
  { "...", t("\\ldots ") },
  { "ooo", t("\\infty") },
  { "pm", t("\\pm ") },
  { "AA", t("\\forall ") },
  { "EE", t("\\exists ") },
  { "pdv", fmta("\\frac{\\partial <>}{\\partial <>}", { i(1), i(2) }) },
  -- big operators
  { "sum", fmta("\\sum_{<>}^{<>} ", { i(1, "i=1"), i(2, "n") }) },
  { "prod", fmta("\\prod_{<>}^{<>} ", { i(1, "i=1"), i(2, "n") }) },
  { "lim", fmta("\\lim_{<> \\to <>} ", { i(1, "n"), i(2, "\\infty") }) },
  { "dint", fmta("\\int_{<>}^{<>} <> \\,d<>", { i(1, "a"), i(2, "b"), i(3), i(4, "x") }) },
  -- brackets that grow with their content
  { "lr(", fmta("\\left( <> \\right)", { i(1) }) },
  { "lr[", fmta("\\left[ <> \\right]", { i(1) }) },
  { "lr{", fmta("\\left\\{ <> \\right\\}", { i(1) }) },
  { "lr|", fmta("\\left| <> \\right|", { i(1) }) },
  -- decorations and fonts
  { "hat", fmta("\\hat{<>}", { i(1) }) },
  { "bar", fmta("\\overline{<>}", { i(1) }) },
  { "vec", fmta("\\vec{<>}", { i(1) }) },
  { "tt", fmta("\\text{<>}", { i(1) }) },
  { "mcal", fmta("\\mathcal{<>}", { i(1) }) },
  { "RR", t("\\mathbb{R}") },
  { "NN", t("\\mathbb{N}") },
  { "ZZ", t("\\mathbb{Z}") },
  { "QQ", t("\\mathbb{Q}") },
  { "CC", t("\\mathbb{C}") },
}
for _, m in ipairs(math_auto) do
  add(m[1], m[2], { auto = true, math = true, wordTrig = false })
end

-- Greek letters: ;a -> \alpha, ;D -> \Delta ...
-- stylua: ignore
local greek = {
  a = "alpha", b = "beta", g = "gamma", G = "Gamma", d = "delta", D = "Delta", e = "epsilon",
  z = "zeta", h = "eta", q = "theta", Q = "Theta", k = "kappa", l = "lambda", L = "Lambda",
  m = "mu", n = "nu", x = "xi", p = "pi", P = "Pi", r = "rho", s = "sigma", S = "Sigma",
  t = "tau", f = "phi", F = "Phi", c = "chi", y = "psi", Y = "Psi", o = "omega", O = "Omega",
}
for key, name in pairs(greek) do
  add(";" .. key, t("\\" .. name), { auto = true, math = true, wordTrig = false })
end

-- Subscripts: x1 -> x_1, then x_12 -> x_{12}
add(
  "(%a)(%d)",
  f(function(_, snip)
    return snip.captures[1] .. "_" .. snip.captures[2]
  end),
  { auto = true, math = true, pattern = true, wordTrig = false, desc = "subscript" }
)
add(
  "(%a)_(%d%d)",
  f(function(_, snip)
    return snip.captures[1] .. "_{" .. snip.captures[2] .. "}"
  end),
  { auto = true, math = true, pattern = true, wordTrig = false, desc = "two-digit subscript" }
)

return snippets, autosnippets

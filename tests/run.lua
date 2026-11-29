-- Smoke tests. Run from repo root:  nvim --headless -u NONE -l tests/run.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local failures = 0
local function check(name, cond, msg)
  if cond then
    io.stdout:write("ok   " .. name .. "\n")
  else
    failures = failures + 1
    io.stdout:write("FAIL " .. name .. (msg and (": " .. msg) or "") .. "\n")
  end
end

local function fg(group)
  local h = vim.api.nvim_get_hl(0, { name = group, link = false })
  return h.fg and ("#%06x"):format(h.fg)
end
local function bg(group)
  local h = vim.api.nvim_get_hl(0, { name = group, link = false })
  return h.bg and ("#%06x"):format(h.bg)
end

-- loads without errors
local ok, err = pcall(vim.cmd.colorscheme, "tanuki-night")
check("colorscheme loads", ok, err)
check("colors_name", vim.g.colors_name == "tanuki-night")
check(
  "version is semver",
  type(require("tanuki-night").version) == "string" and require("tanuki-night").version:match("^%d+%.%d+%.%d+$") ~= nil
)

-- GitLab dark mapping
local c = require("tanuki-night").colors()
check("Normal bg", bg("Normal") == c.bg)
check("Normal fg", fg("Normal") == c.fg)
check("@keyword purple", fg("@keyword") == c.purple)
check("@function blue", fg("@function") == c.blue)
check("@type yellow", fg("@type") == c.yellow)
check("@string green", fg("@string") == c.green)
check("@string.escape orange", fg("@string.escape") == c.orange and fg("SpecialChar") == c.orange)
check("@number orange", fg("@number") == c.orange)
check("@comment grey", fg("@comment") == c.comment)
check("C modifier yellow", fg("@keyword.modifier.c") == c.yellow)
check("CursorLineNr GitLab purple", bg("CursorLineNr") == c.cursorline_nr_bg)
check("LSP semantic tokens cleared", vim.tbl_isempty(vim.api.nvim_get_hl(0, { name = "@lsp.type.variable" })))
check("terminal colors", vim.g.terminal_color_1 == c.red)

-- options
require("tanuki-night").setup({ transparent = true, styles = { comments = { italic = true } } })
vim.cmd.colorscheme("tanuki-night")
check("transparent", bg("Normal") == nil)
check("italic comments", vim.api.nvim_get_hl(0, { name = "Comment", link = false }).italic == true)
require("tanuki-night").setup({
  on_colors = function(col)
    col.red = "#ff0000"
  end,
})
vim.cmd.colorscheme("tanuki-night")
check("on_colors", fg("@constant") == "#ff0000")
require("tanuki-night").setup({})

-- tanuki-day (GitLab "Light")
ok, err = pcall(vim.cmd.colorscheme, "tanuki-day")
check("day loads", ok, err)
check("day colors_name", vim.g.colors_name == "tanuki-day")
check("day background", vim.o.background == "light")
local d = require("tanuki-night").colors("day")
local function bold(group)
  return vim.api.nvim_get_hl(0, { name = group, link = false }).bold == true
end
check("day Normal", bg("Normal") == "#ffffff" and fg("Normal") == d.fg)
check("day keyword bold text color", fg("@keyword") == d.fg and bold("@keyword"))
check("day function #900 bold", fg("@function") == "#990000" and bold("@function"))
check("day type #458 bold", fg("@type") == "#445588" and bold("@type"))
check("day string #d14", fg("@string") == "#dd1144")
check("day escape #d14 like strings", fg("@string.escape") == "#dd1144")
check("day number #099", fg("@number") == "#009999")
check("day comment #998 italic", fg("@comment") == "#999988")
check("day param #0086b3", fg("@variable.parameter") == "#0086b3")
check("day C static is a type", fg("@keyword.modifier.c") == "#445588")
check("day #define meta", fg("@tanuki.preproc") == "#999999" and bold("@tanuki.preproc"))
check("day diff added", bg("DiffAdd") == "#ecfdf0")
check("day terminal black is dark", vim.g.terminal_color_0 == d.fg)

-- :set background switches between the two
vim.o.background = "dark"
check("bg=dark -> night", vim.g.colors_name == "tanuki-night" and bg("Normal") == c.bg)
vim.o.background = "light"
check("bg=light -> day", vim.g.colors_name == "tanuki-day")
check(
  "night leaves @tanuki.* empty",
  (function()
    vim.cmd.colorscheme("tanuki-night")
    return vim.tbl_isempty(vim.api.nvim_get_hl(0, { name = "@tanuki.preproc" }))
  end)()
)

-- extras load
check("lualine theme", pcall(require, "lualine.themes.tanuki-night"))
check("lualine day theme", pcall(require, "lualine.themes.tanuki-day"))
check("nvchad theme parses", loadfile("extras/nvchad/tanuki-night.lua") ~= nil)
check("nvchad day theme parses", loadfile("extras/nvchad/tanuki-day.lua") ~= nil)

-- base46's <leader>tt applies the new theme's groups over the old ones without
-- `hi clear`, so a group only one theme sets keeps that theme's color after the
-- toggle (day's #3a383d @function.call.c made scanf() near-invisible in night).
do
  package.loaded.base46 = {
    override_theme = function(m)
      return m
    end,
  }
  local function polish(style)
    local all = {}
    for _, section in pairs(dofile("extras/nvchad/tanuki-" .. style .. ".lua").polish_hl) do
      for k, v in pairs(section) do
        all[k] = v
      end
    end
    return all
  end
  local themes = { night = polish("night"), day = polish("day") }
  for _, pair in ipairs({ { "day", "night" }, { "night", "day" } }) do
    local stale = {}
    for k in pairs(themes[pair[1]]) do
      if not themes[pair[2]][k] then
        stale[#stale + 1] = k
      end
    end
    table.sort(stale)
    check(("nvchad %s -> %s leaves no stale groups"):format(pair[1], pair[2]), #stale == 0, table.concat(stale, ", "))
  end
  local call_c, call = themes.night["@function.call.c"], themes.night["@function.call"]
  check(
    "nvchad night @function.call.c falls back to @function.call",
    call_c and call_c.fg == call.fg and call_c.bold == call.bold
  )
  package.loaded.base46 = nil
end

-- nearest xterm-256 colors (used for cterm colors in colors/*.vim)
do
  local to_256 = require("tanuki-night.util").to_256
  check("to_256 black and white", to_256("#000000") == 16 and to_256("#ffffff") == 231)
  check("to_256 grey stays grey", to_256("#808080") == 244)
  check("to_256 tinted stays tinted", to_256("#ecfdf0") == 194 and to_256("#283627") < 232)
  check("to_256 avoid", to_256("#ffffff", 231) ~= 231 and to_256("#ffffff", { [231] = true }) ~= 231)
end

-- every group spec is valid, every link target exists
for _, style in ipairs({ "night", "day" }) do
  local hl = require("tanuki-night").highlights(style)
  local bad = {}
  for name, spec in pairs(hl) do
    local target = type(spec) == "string" and spec or (type(spec) == "table" and spec.link)
    if type(spec) ~= "string" and type(spec) ~= "table" then
      bad[#bad + 1] = name
    elseif target and not hl[target] and vim.tbl_isempty(vim.api.nvim_get_hl(0, { name = target })) then
      bad[#bad + 1] = name .. "->" .. target
    end
  end
  check(style .. " group specs valid", #bad == 0, table.concat(bad, ", "))
end

-- :checkhealth tanuki-night
do
  local health = require("tanuki-night.health")
  local defaults = require("tanuki-night.config").defaults
  local unknown = health.unknown_options({
    transparent = true,
    on_colors = function() end,
    styles = { comments = { italic = true }, coments = {} },
    transparant = true,
  }, defaults)
  check("health finds unknown options", table.concat(unknown, ",") == "styles.coments,transparant")
  check("health accepts valid options", #health.unknown_options(require("tanuki-night.config").options, defaults) == 0)

  vim.cmd.colorscheme("tanuki-night")
  local ok, err = pcall(vim.cmd, "silent checkhealth tanuki-night")
  -- newer Neovim fills the report asynchronously, so wait for it
  local buf, report = vim.api.nvim_get_current_buf(), ""
  vim.wait(10000, function()
    report = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    return report:find("Treesitter") ~= nil
  end, 50)
  check("checkhealth runs", ok, err)
  check(
    "checkhealth sections",
    report:find("Neovim") and report:find("Colors") and report:find("Configuration") and report:find("Treesitter"),
    report
  )
  vim.cmd("bwipeout!")
end

-- every @tanuki.* capture used in queries/ has a tanuki-day group
do
  local day = require("tanuki-night").highlights("day")
  local missing = {}
  for _, file in ipairs(vim.fn.glob("queries/*/highlights.scm", true, true)) do
    for line in io.lines(file) do
      if not line:match("^%s*;") then
        for cap in line:gmatch("@(tanuki[%w%._]*)") do
          local name, found = cap, false
          while name do -- Neovim falls back from @a.b.c to @a.b to @a
            if day["@" .. name] then
              found = true
              break
            end
            name = name:match("^(.*)%.[^.]+$")
          end
          if not found and not vim.tbl_contains(missing, cap) then
            missing[#missing + 1] = cap
          end
        end
      end
    end
  end
  check("day colors every @tanuki capture", #missing == 0, table.concat(missing, ", "))
end

io.stdout:write(("\n%d failure(s)\n"):format(failures))
if failures > 0 then
  os.exit(1)
end

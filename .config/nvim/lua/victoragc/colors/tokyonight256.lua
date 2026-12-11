-- Generate a 256-colour approximation of TokyoNight from TokyoNight's own
-- palette and highlight groups. Used when the terminal does not advertise
-- 24-bit RGB (COLORTERM=truecolor / NVIM_TRUECOLOR=1).
local M = {}

local levels = { 0, 95, 135, 175, 215, 255 }
local palette = {}
local cache = {}

local function build_palette()
	if #palette > 0 then return end
	for _, r in ipairs(levels) do
		for _, g in ipairs(levels) do
			for _, b in ipairs(levels) do
				palette[#palette + 1] = { r, g, b }
			end
		end
	end
	for i = 0, 23 do
		local v = 8 + i * 10
		palette[#palette + 1] = { v, v, v }
	end
end

---Return the nearest xterm-256 colour index for an RGB colour.
---Only indices 16-255 are used, so the result does not depend on the
---terminal's configurable ANSI 0-15 palette.
---@param hex string|number|nil
---@return integer|nil
function M.cterm(hex)
	if type(hex) == 'number' then hex = ('#%06x'):format(hex) end
	if type(hex) ~= 'string' or hex == 'NONE' then return nil end

	hex = hex:lower()
	if cache[hex] then return cache[hex] end
	build_palette()

	local r = tonumber(hex:sub(2, 3), 16)
	local g = tonumber(hex:sub(4, 5), 16)
	local b = tonumber(hex:sub(6, 7), 16)
	if not (r and g and b) then return nil end

	local best, best_dist = 16, math.huge
	for i, c in ipairs(palette) do
		local dr, dg, db = r - c[1], g - c[2], b - c[3]
		local dist = dr * dr + dg * dg + db * db
		if dist < best_dist then
			best, best_dist = 15 + i, dist
			if dist == 0 then break end
		end
	end

	cache[hex] = best
	return best
end

local underlines = {
	undercurl = true,
	underdouble = true,
	underdotted = true,
	underdashed = true,
}

local attrs = {
	'bold',
	'italic',
	'underline',
	'undercurl',
	'underdouble',
	'underdotted',
	'underdashed',
	'strikethrough',
	'reverse',
	'inverse',
	'standout',
	'nocombine',
	'blink',
	'dim',
	'conceal',
	'overline',
}

---Convert a TokyoNight highlight definition to a cterm-only definition.
---@param spec table|string
---@return table
function M.hl(spec)
	if type(spec) == 'string' then return { link = spec } end
	if spec.link then return { link = spec.link } end

	local out = {}
	local fg = M.cterm(spec.fg)
	local bg = M.cterm(spec.bg)
	if fg then out.ctermfg = fg end
	if bg then out.ctermbg = bg end

	for _, attr in ipairs(attrs) do
		if spec[attr] then
			if underlines[attr] then
				out.underline = true
			elseif attr == 'inverse' then
				out.reverse = true
			else
				out[attr] = true
			end
		end
	end

	return out
end

---Apply a single highlight with 256-colour quantisation.
---@param name string
---@param spec table|string
function M.hi(name, spec)
	local ok, converted = pcall(M.hl, spec)
	if ok then pcall(vim.api.nvim_set_hl, 0, name, converted) end
end

function M.load()
	local ok, err = pcall(function()
		require('tokyonight').setup { transparent = not vim.g.neovide }

		local opts = require('tokyonight.config').options
		local colors = require('tokyonight.colors').setup(opts)
		local groups = require('tokyonight.groups').setup(colors, opts)

		vim.o.termguicolors = false
		if vim.o.background ~= 'dark' then vim.o.background = 'dark' end
		if vim.g.colors_name then vim.cmd 'hi clear' end
		vim.g.colors_name = 'tokyonight-256'

		for name, spec in pairs(groups) do
			M.hi(name, spec)
		end

		local term = colors.terminal
		if term then
			local map = {
				{ 0, term.black },
				{ 8, term.black_bright },
				{ 1, term.red },
				{ 9, term.red_bright },
				{ 2, term.green },
				{ 10, term.green_bright },
				{ 3, term.yellow },
				{ 11, term.yellow_bright },
				{ 4, term.blue },
				{ 12, term.blue_bright },
				{ 5, term.magenta },
				{ 13, term.magenta_bright },
				{ 6, term.cyan },
				{ 14, term.cyan_bright },
				{ 7, term.white },
				{ 15, term.white_bright },
			}
			for _, item in ipairs(map) do
				local idx = M.cterm(item[2])
				if idx then vim.g['terminal_color_' .. item[1]] = tostring(idx) end
			end
		end
	end)

	if not ok then
		vim.notify('tokyonight256: ' .. tostring(err), vim.log.levels.WARN)
		vim.cmd.colorscheme 'habamax'
	end
end

return M

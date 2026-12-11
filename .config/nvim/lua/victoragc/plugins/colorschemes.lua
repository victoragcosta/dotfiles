require 'url'

vim.pack.add {
	github 'folke/tokyonight.nvim',
}

---@diagnostic disable-next-line: missing-fields
require('tokyonight').setup {
	transparent = not vim.g.neovide,
}

if vim.g.truecolor == true then
	vim.cmd.colorscheme 'tokyonight-night'

	-- Tabline
	vim.cmd.hi 'TabLineHead guibg=#7aa2f7 guifg=#15161e'
	vim.cmd.hi 'TabLineIn guibg=#8e9db5 guifg=#15161e'
else
	-- TokyoNight is truecolor-only. Generate a 256-colour approximation
	-- from its own palette instead of falling back to another theme.
	local tn256 = require 'victoragc.colors.tokyonight256'
	tn256.load()

	-- Tabline
	tn256.hi('TabLineHead', { fg = '#15161e', bg = '#7aa2f7' })
	tn256.hi('TabLineIn', { fg = '#15161e', bg = '#8e9db5' })
end

-- You can configure highlights by doing something like:
vim.cmd.hi 'Comment gui=none'

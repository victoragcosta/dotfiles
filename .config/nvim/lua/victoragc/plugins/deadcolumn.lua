require 'url'

vim.pack.add {
	-- Shows a colored column when you get close to it or past it
	github 'Bekaboo/deadcolumn.nvim',
}
require('deadcolumn').setup {
	-- The built-in `scope = 'visible'` does `unpack()` over every visible line,
	-- which errors with "too many results to unpack" on huge buffers such as
	-- CodeCompanion transcripts. Keep the `visible` behaviour without unpack.
	scope = function()
		local lines = vim.api.nvim_buf_get_lines(
			0,
			vim.fn.line 'w0' - 1,
			vim.fn.line 'w$',
			false
		)

		local max = 0
		for _, line in ipairs(lines) do
			local width
			if type(line) == 'string' then
				width = vim.fn.strdisplaywidth(line)
			else
				width = #line
			end

			if width > max then
				max = width
			end
		end

		return max
	end,
	modes = function(mode)
		return mode:find '^[nictRss\x13]' ~= nil
	end,
	extra = {
		follow_tw = '+1',
	},
}

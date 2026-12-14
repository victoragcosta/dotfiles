-- Load and save the CodeCompanion chat layout so the choice survives between
-- nvim and neovide sessions. The file lives under `stdpath('state')`, which
-- both share.
local M = {}

local LAYOUTS = { 'buffer', 'vertical', 'horizontal', 'float', 'tab' }

local STATE_DIR = vim.fs.joinpath(vim.fn.stdpath 'state', 'codecompanion')
local STATE_FILE = vim.fs.joinpath(STATE_DIR, 'layout.json')

---@param layout any
---@return boolean
local function is_layout(layout)
	return type(layout) == 'string' and vim.tbl_contains(LAYOUTS, layout)
end

---Load the persisted default layout, or nil when the file is missing or invalid.
---@return string|nil
function M.load()
	local ok, lines = pcall(vim.fn.readfile, STATE_FILE)
	if not ok or not lines or #lines == 0 then
		return nil
	end

	local decoded_ok, state = pcall(vim.json.decode, table.concat(lines, '\n'))
	if not decoded_ok or type(state) ~= 'table' then
		return nil
	end

	if is_layout(state.layout) then
		return state.layout
	end
	return nil
end

---Save the default layout for future sessions.
---@param layout string
function M.save(layout)
	if not is_layout(layout) then
		vim.notify(
			('Unknown CodeCompanion layout: %s'):format(tostring(layout)),
			vim.log.levels.ERROR,
			{ title = 'CodeCompanion' }
		)
		return
	end

	local ok, err = pcall(function()
		vim.fn.mkdir(STATE_DIR, 'p')
		vim.fn.writefile({ vim.json.encode { layout = layout } }, STATE_FILE)
	end)
	if not ok then
		vim.notify(
			('Could not save CodeCompanion layout: %s'):format(err),
			vim.log.levels.WARN,
			{ title = 'CodeCompanion' }
		)
	end
end

return M

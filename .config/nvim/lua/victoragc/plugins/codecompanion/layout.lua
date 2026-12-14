-- Change the CodeCompanion chat window layout at runtime and remember the
-- choice across sessions.
--
-- `display.chat.window.layout` is the default CodeCompanion reads when a chat
-- hides or opens, so the visible chat is hidden while the old default is
-- still in place, then the config is updated and the chat reopened in the new
-- layout. The choice is stored under `stdpath('state')`, shared by nvim and
-- neovide.
local M = {}

local LAYOUTS = { 'buffer', 'vertical', 'horizontal', 'float', 'tab' }

local STATE_DIR = vim.fs.joinpath(vim.fn.stdpath 'state', 'codecompanion')
local STATE_FILE = vim.fs.joinpath(STATE_DIR, 'layout.json')

---@param layout any
---@return boolean
local function is_layout(layout)
	return type(layout) == 'string' and vim.tbl_contains(LAYOUTS, layout)
end

---@return table
local function config()
	return require 'codecompanion.config'
end

---The window options a chat currently opens with.
---@param chat CodeCompanion.Chat
---@return table
local function effective_window(chat)
	local window = config().display.chat.window
	if not chat.ui.window_opts then
		return vim.deepcopy(window)
	end
	return vim.tbl_deep_extend('force', {}, window, chat.ui.window_opts)
end

---The chat under the cursor, else the most recently used chat.
---@return CodeCompanion.Chat|nil
local function current_chat()
	local cc = require 'codecompanion'
	return cc.buf_get_chat(0) or cc.last_chat()
end

---Close the window left behind when leaving the `tab` layout: CodeCompanion's
---tab hide only switches to the previous tab.
---@param chat CodeCompanion.Chat
local function close_tab_window(chat)
	local winnr = chat.ui.winnr
	if
		winnr
		and vim.api.nvim_win_is_valid(winnr)
		and vim.api.nvim_win_get_buf(winnr) == chat.bufnr
	then
		pcall(vim.api.nvim_win_close, winnr, true)
	end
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

---Change the layout of the current chat and the default for new chats.
---@param layout string
---@return boolean
function M.set(layout)
	if not is_layout(layout) then
		vim.notify(
			('Unknown CodeCompanion layout: %s'):format(tostring(layout)),
			vim.log.levels.ERROR,
			{ title = 'CodeCompanion' }
		)
		return false
	end

	local cfg = config()
	local chat = current_chat()
	local old_layout = chat and effective_window(chat).layout
	local was_visible = chat ~= nil and chat.ui:is_visible()
	local needs_move = was_visible and old_layout ~= layout

	if needs_move then
		-- `UI:hide` uses the current config to decide how to close the
		-- window, so hide before updating the default.
		chat.ui:hide()
		if old_layout == 'tab' then
			close_tab_window(chat)
		end
	end

	cfg.display.chat.window.layout = layout
	if chat then
		chat.ui.window_opts = vim.tbl_deep_extend(
			'force',
			chat.ui.window_opts or {},
			{ layout = layout }
		)
	end

	M.save(layout)

	if needs_move then
		chat.ui:open()
	end

	vim.notify(
		('CodeCompanion layout: %s'):format(layout),
		vim.log.levels.INFO,
		{ title = 'CodeCompanion' }
	)
	return true
end

---Pick a layout with the UI select and apply it.
function M.choose()
	local current = config().display.chat.window.layout
	vim.ui.select(LAYOUTS, {
		prompt = 'CodeCompanion chat layout',
		format_item = function(layout)
			if layout == current then
				return layout .. ' (current)'
			end
			return layout
		end,
	}, function(choice)
		if choice then
			M.set(choice)
		end
	end)
end

vim.api.nvim_create_user_command('CodeCompanionLayout', function(opts)
	if opts.args == '' then
		M.choose()
	else
		M.set(opts.args)
	end
end, {
	desc = 'Change the CodeCompanion chat layout',
	nargs = '?',
	complete = function(arg_lead)
		return vim.tbl_filter(function(layout)
			return vim.startswith(layout, arg_lead)
		end, LAYOUTS)
	end,
})

return M

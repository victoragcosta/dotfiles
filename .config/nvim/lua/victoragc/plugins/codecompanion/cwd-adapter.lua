-- Point the default CodeCompanion chat and inline adapters at the folder the
-- next interaction starts in.
--
-- CodeCompanion's own `opts.per_project_config` is read once, when `setup()`
-- runs, and a directory only matches when it is the cwd itself (see
-- |codecompanion-configuration-other-options|). That misses a `:cd` into a
-- work repo later in the session, which is exactly when the wrong API key
-- would be picked. Keeping the config field current is what per-project config
-- does internally, only it is re-evaluated on every directory change here.
local M = {}

-- Longest matching prefix wins, so a narrower directory can be added later
-- without reordering. Work trees bill the work key; everything else uses the
-- personal key, which is the one with credit.
local DIR_ADAPTERS = {
	{ dir = '~/taike', adapter = 'deepseek_work' },
}

local DEFAULT_ADAPTER = 'deepseek'

---@param path string
---@return string
local function normalize(path)
	return vim.fs.normalize(vim.fn.expand(path))
end

---The adapter that should be the default for `cwd`.
---@param cwd? string
---@return string
function M.for_cwd(cwd)
	cwd = normalize(cwd or vim.fn.getcwd())

	local adapter, longest = DEFAULT_ADAPTER, -1
	for _, entry in ipairs(DIR_ADAPTERS) do
		local dir = normalize(entry.dir)
		if
			(cwd == dir or cwd:sub(1, #dir + 1) == dir .. '/') and #dir > longest
		then
			adapter, longest = entry.adapter, #dir
		end
	end

	return adapter
end

---Make the folder's adapter the default for new interactions.
---
---Existing chats keep the adapter they were created with: a conversation is
---tied to the key that produced it. `:CodeCompanionChat` starts a new one.
---@param cwd? string
function M.apply(cwd)
	local adapter = M.for_cwd(cwd)
	local config = require 'codecompanion.config'

	if
		config.interactions.chat.adapter == adapter
		and config.interactions.inline.adapter == adapter
	then
		return
	end

	config.interactions.chat.adapter = adapter
	config.interactions.inline.adapter = adapter
end

function M.setup()
	M.apply()

	vim.api.nvim_create_autocmd('DirChanged', {
		group = vim.api.nvim_create_augroup(
			'victoragc-codecompanion-adapter',
			{ clear = true }
		),
		desc = 'Use the CodeCompanion adapter for the current folder',
		callback = function()
			M.apply(vim.v.event.cwd)
		end,
	})
end

return M

-- No built-in command exists for this: codecompanion-history generates a
-- title on submit and can refresh it every N prompts, but exposes no way to
-- ask for a fresh one on demand. Call its generator directly.
local M = {}

---Regenerate the title of the most recent chat and persist it to history.
function M.regenerate()
	local cc = require 'codecompanion'
	local chat = cc.last_chat()

	if not chat or vim.tbl_isempty(chat.messages or {}) then
		vim.notify(
			'No CodeCompanion chat to title',
			vim.log.levels.WARN,
			{ title = 'CodeCompanion' }
		)
		return
	end

	local opts = require('codecompanion.config').extensions.history.opts or {}
	local generator =
		require('codecompanion._extensions.history.title_generator').new {
			auto_generate_title = true,
			title_generation_opts = opts.title_generation_opts,
		}

	-- With an existing title, `is_refresh = true` uses the recent conversation
	-- and asks for a title that reflects where the chat ended up. Without one,
	-- fall back to the first user message.
	local has_title = chat.opts.title ~= nil and chat.opts.title ~= ''

	vim.notify(
		'Regenerating chat title...',
		vim.log.levels.INFO,
		{ title = 'CodeCompanion' }
	)

	generator:generate(chat, function(title)
		if not title or title == '' then
			return
		end

		-- Progress feedback emitted before the real title arrives.
		if title == 'Refreshing title...' or title == 'Deciding title...' then
			return
		end

		chat.opts.title = title
		chat:set_title(title)

		local history = cc.extensions.history
		if history then
			history.save_chat(chat)
		end
	end, has_title)
end

vim.api.nvim_create_user_command(
	'CodeCompanionRegenerateTitle',
	M.regenerate,
	{ desc = 'Regenerate the current CodeCompanion chat title' }
)

return M

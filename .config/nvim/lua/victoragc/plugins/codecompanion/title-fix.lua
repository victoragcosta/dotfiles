-- codecompanion-history titles a new chat from the first message it considers
-- a user message. Its filter predates CodeCompanion v20 and looks for tags in
-- `message.opts.tag`, but v20 stores them in `message._meta.tag` and context in
-- `message.context.id`. Rules files are added on `on_created` as hidden
-- user-role messages, ahead of anything typed, so the first "user message" is
-- `machine.md` and every chat gets named after its first heading
-- ("NixOS Machine Facts").
--
-- Fixed upstream by PR #79; drop this file once that lands (or once the
-- plugin reads the v20 message shape):
-- https://github.com/ravitemer/codecompanion-history.nvim/pull/79
local function is_title_context(message)
	local meta = message._meta or {}
	local opts = message.opts or {}
	local context = message.context or {}

	return meta.tag ~= nil
		or context.id ~= nil
		or opts.tag ~= nil
		or opts.reference ~= nil
		or opts.context_id ~= nil
end

local title_generator =
	require 'codecompanion._extensions.history.title_generator'

if not title_generator._victoragc_meta_tag_fix then
	local generate = title_generator.generate

	---@param chat table
	---@param callback fun(title: string|nil)
	---@param is_refresh? boolean
	function title_generator:generate(chat, callback, is_refresh)
		local messages = chat.messages or {}
		chat.messages = vim.tbl_filter(function(message)
			return not is_title_context(message)
		end, messages)

		local ok, err = pcall(generate, self, chat, callback, is_refresh)

		chat.messages = messages

		if not ok then
			error(err)
		end
	end

	-- `should_generate` uses the same stale filter to count user messages
	-- for `title_generation_opts.refresh_every_n_prompts`, so the rules blob
	-- throws that count off too.
	function title_generator:_count_user_messages(chat)
		local count = 0

		for _, message in ipairs(chat.messages or {}) do
			if
				message.role == 'user'
				and type(message.content) == 'string'
				and vim.trim(message.content) ~= ''
				and not is_title_context(message)
			then
				count = count + 1
			end
		end

		return count
	end

	title_generator._victoragc_meta_tag_fix = true
end

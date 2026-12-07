-- Helpers for continuing a chat on a different adapter. CodeCompanion refuses
-- to swap adapters once the conversation contains tool calls or reasoning
-- payloads, because that state is vendor-specific, so this module either forks
-- the chat (same adapter shape) or starts a new chat seeded with a plain-text
-- transcript.
local M = {}

-- Detect vendor-specific state up front so we can fall back to a text handoff
-- instead of failing.
---@param chat table
---@return boolean
local function chat_has_vendor_state(chat)
	for _, message in ipairs(chat.messages or {}) do
		if
			message.reasoning ~= nil
			or (message.tools and message.tools.calls ~= nil)
		then
			return true
		end
	end
	return false
end

-- CodeCompanion appends a synthetic result for every tool call that never
-- returned (`Chat:_complete_orphaned_tool_calls`). When the matching assistant
-- message is gone from the history, OpenAI-compatible APIs reject the whole
-- request with "Messages with role 'tool' must be a response to a preceding
-- message with 'tool_calls'", and every submit fails the same way. Forking
-- copies the history verbatim, so drop the unpaired results first.
---@param messages table[]
---@return table[] kept
---@return integer dropped
local function prune_orphaned_tool_messages(messages)
	local call_ids = {}
	for _, message in ipairs(messages) do
		for _, call in ipairs((message.tools or {}).calls or {}) do
			if call.id then
				call_ids[call.id] = true
			end
		end
	end

	local kept, dropped = {}, 0
	for _, message in ipairs(messages) do
		local call_id = message.tools and message.tools.call_id
		if message.role == 'tool' and call_id and not call_ids[call_id] then
			dropped = dropped + 1
		else
			table.insert(kept, message)
		end
	end

	return kept, dropped
end

-- How much of the target adapter's context window the handoff transcript may
-- use. CodeCompanion compacts at 85% of the window, so leave some headroom for
-- the reply and for the following turns. Set to 0.85 for the absolute maximum.
local TRANSCRIPT_CONTEXT_FRACTION = 0.7
local TRANSCRIPT_MIN_TOKENS = 16000
local TRANSCRIPT_FALLBACK_WINDOW = 128000

---Tokens available for the transcript on `adapter`.
---@param adapter table
---@return number
local function transcript_budget(adapter)
	local ok, context_window = pcall(function()
		return require('codecompanion.adapters.shared').context_window(adapter)
	end)

	if not ok or not context_window then
		context_window = TRANSCRIPT_FALLBACK_WINDOW
	end

	return math.max(
		math.floor(context_window * TRANSCRIPT_CONTEXT_FRACTION),
		TRANSCRIPT_MIN_TOKENS
	)
end

---Flatten the conversation into plain text any adapter can accept, keeping as
---much as fits in the target's context window.
---@param chat table
---@param adapter table
---@return string transcript
---@return number estimated_tokens
local function chat_transcript(chat, adapter)
	local tokens = require 'codecompanion.utils.tokens'
	local budget = transcript_budget(adapter)

	local entries = {}
	local used = 0

	-- Walk backwards so the most recent turns are always kept.
	for i = #(chat.messages or {}), 1, -1 do
		local message = chat.messages[i]
		local visible = message.opts == nil or message.opts.visible ~= false
		local content = type(message.content) == 'string' and message.content or ''
		content = vim.trim(content)

		local calls = {}
		for _, call in ipairs((message.tools or {}).calls or {}) do
			local fn = call['function']
			if fn and fn.name then
				local args = fn.arguments or '{}'
				if #args > 200 then
					args = args:sub(1, 200) .. '...'
				end
				table.insert(calls, ('[tool] %s(%s)'):format(fn.name, args))
			end
		end

		if visible and message.role ~= 'system' then
			local parts = {}
			if #calls > 0 then
				table.insert(parts, table.concat(calls, '\n'))
			end
			if content ~= '' then
				table.insert(parts, content)
			end

			if #parts > 0 then
				local entry = ('### %s\n\n%s'):format(
					message.role,
					table.concat(parts, '\n\n')
				)
				local cost = tokens.calculate(entry)

				if used + cost > budget then
					local room = budget - used
					if room > 0 then
						local keep = math.floor(#entry * (room / cost))
						if keep > 0 then
							table.insert(
								entries,
								1,
								'[Earlier part omitted]\n\n' .. entry:sub(-keep)
							)
						end
					end
					used = budget
					break
				end

				table.insert(entries, 1, entry)
				used = used + cost
			end
		end
	end

	return table.concat(entries, '\n\n'), used
end

---Open the same adapter picker used by the in-chat `ga` keymap.
---@param chat table
---@param on_select fun(adapter: string)
local function select_adapter(chat, on_select)
	require('codecompanion.adapters.ui').select_adapter {
		current = chat.adapter.name,
		on_choice = function(selected)
			if selected then
				on_select(selected)
			end
		end,
	}
end

---Start a new chat on `adapter`, seeded with a text-only transcript.
---@param chat table
---@param adapter string
---@return table|nil new_chat
---@return number used_tokens
local function start_handoff_chat(chat, adapter)
	local target = require('codecompanion.adapters').resolve(adapter)
	local transcript, used = chat_transcript(chat, target)

	local notice = ('Previous conversation (%s, ~%d tokens) is attached as context. Continue from where you left off.'):format(
		chat.adapter.name,
		used
	)

	local new_chat = require('codecompanion.interactions.chat').new {
		adapter = target,
		title = 'Handoff: ' .. (chat.title or ('Chat ' .. chat.id)),
		messages = {
			{
				-- Hidden from the buffer but still sent to the LLM on every
				-- turn, so multi-megabyte transcripts do not slow rendering.
				role = 'user',
				content = ('<previous_conversation adapter="%s">\n%s\n</previous_conversation>'):format(
					chat.adapter.name,
					transcript
				),
				opts = { visible = false },
			},
			{ role = 'user', content = notice },
		},
	}
	if not new_chat then
		return nil, 0
	end

	new_chat:set_title(new_chat.title)
	return new_chat, used
end

-- Fork the current chat into a new buffer and immediately open the adapter
-- picker, so the same conversation can continue on another provider.
function M.fork_chat_and_change_adapter()
	local cc = require 'codecompanion'
	local chat = cc.last_chat()

	if not chat or vim.tbl_isempty(chat.messages or {}) then
		vim.notify(
			'No CodeCompanion chat to fork',
			vim.log.levels.WARN,
			{ title = 'CodeCompanion' }
		)
		return
	end

	select_adapter(chat, function(adapter)
		-- Forking onto the current adapter needs no swap, so it keeps the real
		-- message history (tool calls included) instead of a text transcript.
		local same_adapter = adapter == chat.adapter.name

		-- The swap would be rejected, so carry the conversation over as text.
		if not same_adapter and chat_has_vendor_state(chat) then
			local _, used = start_handoff_chat(chat, adapter)
			vim.notify(
				('Started a new chat on %s with a ~%d token transcript (adapter swaps are blocked after tool calls)'):format(
					adapter,
					used or 0
				),
				vim.log.levels.INFO,
				{ title = 'CodeCompanion' }
			)
			return
		end

		local fork =
			require 'codecompanion.interactions.chat.slash_commands.builtin.fork'
		local fork_config =
			require('codecompanion.config').interactions.chat.slash_commands.fork

		-- The fork deep-copies `chat.messages`, so prune unpaired tool results
		-- in place for the duration of the fork and always restore them.
		local original_messages = chat.messages
		local pruned_messages, dropped =
			prune_orphaned_tool_messages(original_messages)
		if dropped > 0 then
			chat.messages = pruned_messages
		end

		local ok, err = pcall(function()
			fork
				.new({ Chat = chat, config = fork_config })
				:output('Fork of: ' .. (chat.title or ('Chat ' .. chat.id)))
		end)

		chat.messages = original_messages

		if not ok then
			error(err)
		end

		if dropped > 0 then
			vim.notify(
				('Forked without %d unpaired tool result(s)'):format(dropped),
				vim.log.levels.WARN,
				{ title = 'CodeCompanion' }
			)
		end

		local forked = cc.last_chat()
		if forked and forked ~= chat and not same_adapter then
			forked:change_adapter { adapter = adapter }
		end
	end)
end

return M

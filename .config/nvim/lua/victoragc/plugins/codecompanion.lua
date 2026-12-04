require 'url'

vim.pack.add { github 'nvim-lua/plenary.nvim' }
-- Already installed in its own file
-- vim.pack.add { github 'nvim-treesitter/nvim-treesitter' }
vim.pack.add {
	{
		src = github 'olimorris/codecompanion.nvim',
		version = vim.version.range '^20.0.0',
	},
	{
		src = github 'ravitemer/codecompanion-history.nvim',
	},
	{
		-- Fork carrying the CodeCompanion v19/v20 tool-handler fix (upstream
		-- PR #279). Upstream declares `function(agent, args, _,
		-- output_handler)` while CodeCompanion calls
		-- `(tools, action, { input = ..., output_cb = ... })`, so the 4th
		-- argument is always nil and every MCP tool call dies before it
		-- reaches the hub. Drop this fork once #279 is merged.
		src = github 'bahaaza/mcphub.nvim',
	},
}

-- MCP servers: `~/.config/mcphub/servers.json` (stowed from
-- `dotfiles/.config/mcphub`) is the machine-wide baseline. A project adds its
-- own `.mcphub/servers.json`, merged over the global config by server name, so
-- credentials and project-specific commands stay out of this file.
--
-- The native file is listed first: only the first match defines the workspace,
-- and the remaining entries let repositories that already ship VS Code, Cursor
-- or Claude configs work without changes.
require('mcphub').setup {
	-- Auto-approve MCP tool calls on every server. Without this, mcphub asks
	-- before each call even though the CodeCompanion chat runs in auto mode.
	auto_approve = true,
	workspace = {
		enabled = true,
		look_for = {
			'.mcphub/servers.json',
			'.vscode/mcp.json',
			'.cursor/mcp.json',
			'.mcp.json',
		},
	},
}

-- Somewhere in your config
require('codecompanion').setup {
	rules = {
		-- Machine facts (no python3, Node 22 available, Nix escape hatch, ...)
		-- are sent as context in every new chat, including CodeCompanion
		-- agents. The `default` group still picks up project files such as
		-- AGENTS.md/CLAUDE.md.
		personal = {
			description = 'Facts about this machine for every chat',
			files = {
				{ path = '~/.config/nvim/rules', files = '*.md' },
			},
		},
		opts = {
			chat = {
				autoload = { 'default', 'personal' },
			},
			-- Inline edits get the same machine facts. Rules sent this way
			-- don't count towards the context limit.
			inline = {
				autoload = { 'default', 'personal' },
			},
		},
	},
	display = {
		chat = {
			-- Move the title into the winbar, which also right-aligns the
			-- active adapter as `name · model`. The winbar stays put as the
			-- conversation scrolls, so it's always clear which adapter a
			-- chat (or a forked handoff) is on. Note this removes the H1
			-- from the top of the chat buffer.
			title = {
				position = 'winbar',
			},
		},
	},
	interactions = {
		background = {
			-- Every background request (titles, the tool judge, ...) uses the
			-- personal DeepSeek key: it has credit, `deepseek_work` does not.
			adapter = 'deepseek',
			gates = {
				judge = {
					enabled = true,
					-- The judge decodes the reply as JSON. DeepSeek can't form
					-- OpenAI-style `json_schema` responses, so the adapter emits
					-- `response_format = { type = "json_object" }` instead and
					-- the prompt pins the shape the judge expects.
					opts = {
						system_prompt = function(default)
							return default
								.. '\n\nRespond with raw json only, using exactly this shape:\n'
								.. '{"safe": true, "reason": "short explanation"}'
						end,
					},
				},
			},
		},
		chat = {
			tools = {
				['web_search'] = {
					opts = {
						adapter = 'duckduckgo',
					},
				},
				['read_file'] = {
					opts = {
						require_approval_before = false,
					},
				},
				-- The default is a function, which the session serialiser can't encode
				['grep_search'] = {
					enabled = true,
					opts = {
						require_approval_before = false,
					},
				},
				-- `protect` (the default) forces an approval prompt in auto mode
				-- before the judge can run, so clear it and let the judge vet
				-- deletions. The approval gate must stay on for the judge to
				-- run; unsafe deletions still fall back to a prompt.
				['delete_file'] = {
					opts = {
						protect = false,
						require_approval_before = true,
						judge = true,
					},
				},
				['edit_file'] = {
					opts = {
						-- Apply edits without asking before or confirming after
						require_approval_before = false,
						require_confirmation_after = false,
					},
				},
				['run_command'] = {
					opts = {
						judge = true,
						-- Commands which can run without approval in auto mode.
						-- Matching is prefix-based, so these also allow extra arguments.
						safe_commands = {
							-- Filesystem / navigation
							'ls',
							'pwd',
							'tree',
							'stat',
							'file',
							'wc',
							'head',
							'tail',
							'cat',
							'diff',
							'du',
							'df',
							'which',

							-- Search
							'rg',
							'grep',

							-- Git (read-only subcommands)
							'git status',
							'git diff',
							'git log',
							'git show',
							'git blame',
							'git describe',
							'git rev-parse',
							'git rev-list',
							'git reflog',
							'git shortlog',
							'git ls-files',
							'git ls-tree',
							'git cat-file',
							'git grep',
							'git merge-base',
							'git check-ignore',
							'git stash list',
							'git remote -v',
							'git config --get',
							'git worktree list',

							-- Node / project scripts
							'node --version',
							'pnpm --version',
							'pnpm list',
							'pnpm why',
							'pnpm outdated',
							'pnpm licenses list',
							'pnpm store path',
							'pnpm config get',
							'pnpm type-check',
							'pnpm typecheck',
							'pnpm lint',
							'pnpm lint:eslint',
							'pnpm lint:prettier',
							'pnpm codegen',
							'pnpm prisma generate',
							'pnpm prisma validate',
							'pnpm format',
							'pnpm format:eslint',
							'pnpm format:prettier',
							'pnpm exec tsc --noEmit',

							-- Nix (inspection only)
							'nix config show',
							'nix flake metadata',
							'nix flake show',
							'nix profile list',
							'nix search',
							'nix store path-info',

							-- Diagnostics
							'whoami',
							'id',
							'ps aux',
							'ss -tulpn',
							'ip addr show',
							'ip route show',
							'jq',
							'sha256sum',
							'md5sum',
						},
					},
				},
				opts = {
					-- mcphub registers one tool group per MCP server. Adding the
					-- `context7` group here gives every new chat the docs tools
					-- (`resolve_library_id`, `query_docs`) without `@context7`.
					default_tools = { 'context7' },
					-- safe_commands is only honoured in auto mode. Anything not
					-- on the list is vetted by the judge and only prompts if
					-- the judge rejects it or can't reach a verdict.
					approval_mode = 'auto',
				},
			},
			adapter = 'deepseek_work',
			opts = {
				context_management = {
					compaction = {
						-- Summarise with DeepSeek even when another adapter is active.
						adapter = 'deepseek',
					},
				},
			},
		},
		inline = { adapter = 'deepseek_work' },
	},
	-- Servers are managed by mcphub (see the `require('mcphub').setup` call
	-- above and the extension below). Declaring `mcp.servers` here as well
	-- would register every tool twice.
	extensions = {
		history = {
			enabled = true,
			opts = {
				-- `gs` is CodeCompanion's system prompt toggle, so use `gS`
				-- for the manual save action instead.
				save_chat_keymap = 'gS',
				auto_save = true,
				-- Titles and summaries default to the chat adapter
				-- (`deepseek_work`, which has no credit), so pin them to the
				-- personal DeepSeek adapter.
				title_generation_opts = {
					adapter = 'deepseek',
					model = 'deepseek-v4-flash',
				},
				summary = {
					generation_opts = {
						adapter = 'deepseek',
						model = 'deepseek-v4-flash',
					},
				},
			},
		},
		mcphub = {
			callback = 'mcphub.extensions.codecompanion',
			opts = {
				-- Expose `@mcp`, `@<server>` and `@<server>__<tool>` groups.
				make_tools = true,
				-- Must be explicit: mcphub defaults this to `true`, but 6.2.0
				-- registers resources through
				-- `config.interactions.chat.variables`, which CodeCompanion v20
				-- removed, so `true` throws `pairs(nil)` on every
				-- servers_updated/resource_list_changed.
				make_vars = false,
				-- MCP prompts become `/mcp:<prompt>` slash commands.
				make_slash_commands = true,
			},
		},
	},
	adapters = {
		http = {
			deepseek = function()
				return require('codecompanion.adapters').extend('deepseek', {
					-- The winbar (and other UI) shows `formatted_name`, and
					-- `deepseek_work` extends this same base adapter, so
					-- without distinct names both chats would read
					-- "DeepSeek". `name` stays the registry key.
					formatted_name = 'DeepSeek (personal)',
					env = {
						api_key = 'file:~/dotfiles/.deepseek_api_key.local',
					},
					-- Background tasks request a structured response. DeepSeek
					-- supports `json_object`, not OpenAI's `json_schema`, so
					-- translate the request instead of sending a schema.
					opts = { can_form_structured_outputs = true },
					handlers = {
						-- codecompanion-history reads the legacy flat
						-- `chat_output` handler directly (title_generator and
						-- summary_generator), while v20 deepseek only exposes
						-- `handlers.response.parse_chat`. Bridge the two, wrapping
						-- the response in an args table: v20's `call_handler`
						-- invokes new-style handlers as `handler(adapter, args)`,
						-- and deepseek's `parse_chat` reads `args.data`.
						chat_output = function(self, data, tools)
							return require('codecompanion.adapters').call_handler(
								self,
								'parse_chat',
								{ data = data, tools = tools }
							)
						end,
						request = {
							-- v20 passes handler arguments as a table:
							-- { schema = ... }. Only add the format when a schema
							-- was actually requested (judge, core titles).
							build_structured_output = function(_, args)
								if not args or not args.schema then
									return nil
								end
								return { response_format = { type = 'json_object' } }
							end,
						},
					},
				})
			end,
			deepseek_work = function()
				return require('codecompanion.adapters').extend('deepseek', {
					-- See the note on `deepseek` above.
					formatted_name = 'DeepSeek (work)',
					env = {
						api_key = 'file:~/dotfiles/.deepseek_api_key_work.local',
					},
				})
			end,
			chatgpt = function()
				return require('codecompanion.adapters').extend('openai', {
					name = 'chatgpt',
					formatted_name = 'ChatGPT',
					env = {
						api_key = 'file:~/dotfiles/.chatgpt_api_key.local',
					},
				})
			end,
			gemini = function()
				return require('codecompanion.adapters').extend('gemini', {
					env = {
						api_key = 'file:~/dotfiles/.gemini_api_key.local',
					},
				})
			end,
		},
	},
}

-- CodeCompanion refuses to swap adapters once the conversation contains tool
-- calls or reasoning payloads, because that state is vendor-specific. Detect
-- it up front so we can fall back to a text handoff instead of failing.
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
local function fork_chat_and_change_adapter()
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

vim.keymap.set('n', '<leader>cf', fork_chat_and_change_adapter, {
	desc = 'Fork CodeCompanion chat and change adapter',
})

-- The history extension binds `gh` inside chat buffers, which is of no use
-- before a chat is open.
vim.keymap.set('n', '<leader>ch', '<cmd>CodeCompanionHistory<cr>', {
	noremap = true,
	silent = true,
	desc = 'Open CodeCompanion chat [h]istory',
})

vim.keymap.set(
	{ 'n', 'v' },
	'<C-a>',
	'<cmd>CodeCompanionActions<cr>',
	{ noremap = true, silent = true, desc = 'Open CodeCompanion [a]ctions' }
)
vim.keymap.set(
	{ 'n', 'v' },
	'<leader>cr',
	'<cmd>CodeCompanionCodeReview<cr>',
	{ noremap = true, silent = true, desc = 'Open [C]odeCompanion code [r]eview' }
)
vim.keymap.set(
	{ 'n', 'v' },
	'<leader>cc',
	'<cmd>CodeCompanionChat Toggle<cr>',
	{
		noremap = true,
		silent = true,
		desc = 'Toggle [C]ode[C]ompanion chat window',
	}
)
vim.keymap.set('v', 'ga', '<cmd>CodeCompanionChat Add<cr>', {
	noremap = true,
	silent = true,
	desc = '[A]dd visual selection to current CodeCompanion chat',
})

-- Expand 'cc' into 'CodeCompanion' in the command line
vim.cmd [[cab cc CodeCompanion]]

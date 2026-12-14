local adapters = require 'victoragc.plugins.codecompanion.adapters'
local layout = require 'victoragc.plugins.codecompanion.layout'
local tools = require 'victoragc.plugins.codecompanion.tools'

return {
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
			-- No split by default: a chat takes over the window it opens in,
			-- `}`/`{` swap chats in that window, and hiding a chat brings back
			-- the alternate buffer, i.e. the code you were reading. The choice
			-- can be changed at runtime and persisted (see layout.lua).
			window = {
				layout = layout.load() or 'buffer',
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
								.. '\n\nOn `/tmp`: other agents keep scratch files there, so enumerating it leaks '
								.. 'files the caller never knew about. Treat writing into `/tmp` and reading or '
								.. 'running a path the command names explicitly (e.g. `cat /tmp/x.log`, '
								.. '`node /tmp/probe.js`) as safe. Treat listing or searching the directory — '
								.. '`ls /tmp`, `tree /tmp`, `rg ... /tmp`, `find /tmp`, `cat /tmp/*` — as unsafe: '
								.. 'answer safe=false and say why.'
								.. '\n\nRespond with raw json only, using exactly this shape:\n'
								.. '{"safe": true, "reason": "short explanation"}'
						end,
					},
				},
			},
		},
		chat = {
			tools = tools,
			-- Fallback only: `cwd-adapter.lua` replaces this with the adapter
			-- for the folder (`deepseek_work` under `~/taike`, `deepseek`
			-- everywhere else) once setup has run. Keeping the fallback on the
			-- personal key means a chat opened before that point still has
			-- credit.
			adapter = 'deepseek',
			opts = {
				context_management = {
					compaction = {
						-- Summarise with DeepSeek even when another adapter is active.
						adapter = 'deepseek',
					},
				},
			},
			slash_commands = {
				-- Agent memory is `<cwd>/memories` (see `tools.lua` for the
				-- `/rules` mount). Review it here; the float keeps the chat
				-- in its window, and oil is already the file manager.
				memory = {
					description = "Review this project's agent memories",
					callback = function()
						local root = require('codecompanion.memory').get_root()
						vim.fn.mkdir(root, 'p')
						require('oil').open_float(root)
					end,
				},
			},
		},
		-- Matches the chat default; `cwd-adapter.lua` keeps both in sync with
		-- the current folder.
		inline = { adapter = 'deepseek' },
	},
	-- Servers are managed by mcphub (see `codecompanion.lua` for the setup call
	-- and the extension below). Declaring `mcp.servers` here as well would
	-- register every tool twice.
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
	adapters = adapters,
}

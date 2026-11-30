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
}

-- Somewhere in your config
require('codecompanion').setup {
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
					-- safe_commands is only honoured in auto mode. Unsafe commands
					-- still prompt because run_command has `judge = false`.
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
	mcp = {
		servers = {
			-- These wrappers come from nix-config/home/programs/mcp-servers.nix
			-- and inherit Neovim's cwd, so project-specific servers see the
			-- right directory.
			next = { cmd = { 'mcp-next' } },
			shadcn = { cmd = { 'mcp-shadcn' } },
			mongo = { cmd = { 'mcp-mongo' } },
		},
		opts = {
			-- Auto-start these and add their tools to every chat.
			-- Toggle servers at runtime with the /mcp slash command.
			default_servers = { 'mongo', 'shadcn', 'next' },
		},
	},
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
	},
	adapters = {
		http = {
			deepseek = function()
				return require('codecompanion.adapters').extend('deepseek', {
					env = {
						api_key = 'file:~/dotfiles/.deepseek_api_key.local',
					},
					-- Background tasks request a structured response. DeepSeek
					-- supports `json_object`, not OpenAI's `json_schema`, so
					-- translate the request instead of sending a schema.
					opts = { can_form_structured_outputs = true },
					handlers = {
						-- codecompanion-history still reads the legacy flat
						-- `chat_output` handler for titles and summaries. v20
						-- renamed it to `response.parse_chat` and passes args as a
						-- table, so bridge the two.
						chat_output = function(self, data)
							return require('codecompanion.adapters').call_handler(
								self,
								'parse_chat',
								{
									data = data,
								}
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
		if adapter == chat.adapter.name then
			vim.notify(
				('Already using the %s adapter'):format(adapter),
				vim.log.levels.INFO,
				{ title = 'CodeCompanion' }
			)
			return
		end

		local fork =
			require 'codecompanion.interactions.chat.slash_commands.builtin.fork'
		local fork_config =
			require('codecompanion.config').interactions.chat.slash_commands.fork

		fork
			.new({ Chat = chat, config = fork_config })
			:output('Fork of: ' .. (chat.title or ('Chat ' .. chat.id)))

		local forked = cc.last_chat()
		if forked and forked ~= chat then
			forked:change_adapter { adapter = adapter }
		end
	end)
end

vim.keymap.set('n', '<leader>cf', fork_chat_and_change_adapter, {
	desc = 'Fork CodeCompanion chat and change adapter',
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

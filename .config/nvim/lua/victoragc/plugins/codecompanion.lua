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

-- Configuration lives next to this file in `codecompanion/`:
--   setup.lua     the table passed to `codecompanion.setup`
--   tools.lua     `interactions.chat.tools` (safe commands, approvals)
--   adapters.lua  DeepSeek personal/work, ChatGPT and Gemini
--   cwd-adapter.lua  default chat/inline adapter per folder
--   layout.lua    change/persist the chat layout (<leader>cl,
--                 :CodeCompanionLayout)
--   title-fix.lua workaround for codecompanion-history PR #79
--   title.lua     force a fresh title (<leader>ct,
--                 :CodeCompanionRegenerateTitle)
--   handoff.lua   transcript/fork logic behind <leader>cf
--   keymaps.lua   CodeCompanion keymaps and the `cc` abbreviation
require('codecompanion').setup(require 'victoragc.plugins.codecompanion.setup')

-- The path-aware searches are opt-in through the `agent` and `files` groups
-- rather than `default_tools`. Append them here, after `setup`: the config is
-- merged with `vim.tbl_deep_extend`, which merges the `tools` lists by index,
-- so declaring the groups in `tools.lua` would replace `create_file` and
-- friends instead of extending them.
for _, group in ipairs { 'agent', 'files' } do
	local group_config =
		require('codecompanion.config').interactions.chat.tools.groups[group]
	for _, tool in ipairs { 'grep_search_path', 'file_search_path' } do
		if not vim.tbl_contains(group_config.tools, tool) then
			table.insert(group_config.tools, tool)
		end
	end
end

-- After `setup`, so `codecompanion.interactions.chat.tools` is loaded. A
-- decoded tool call missing a required argument (DeepSeek often sends
-- `command` instead of `cmd`) otherwise crashes `run_command`'s setup in
-- `vim.split` and aborts the whole tool run.
require 'victoragc.plugins.codecompanion.tools-guard'

-- Every outgoing HTTP body is forced to valid UTF-8 before it is encoded. One
-- stray byte from a tool result otherwise makes the provider reject the
-- request with "invalid unicode code point", and the message that carries it
-- stays in the history, so every later submit fails too.
require 'victoragc.plugins.codecompanion.utf8-guard'

-- After `setup`, so it can replace the fallback adapter in `setup.lua`.
require('victoragc.plugins.codecompanion.cwd-adapter').setup()

require 'victoragc.plugins.codecompanion.title-fix'

require 'victoragc.plugins.codecompanion.keymaps'

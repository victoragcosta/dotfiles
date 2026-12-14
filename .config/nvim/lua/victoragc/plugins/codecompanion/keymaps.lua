local handoff = require 'victoragc.plugins.codecompanion.handoff'
local layout = require 'victoragc.plugins.codecompanion.layout'
local title = require 'victoragc.plugins.codecompanion.title'

vim.keymap.set('n', '<leader>cf', handoff.fork_chat_and_change_adapter, {
	desc = 'Fork CodeCompanion chat and change adapter',
})
vim.keymap.set('n', '<leader>ct', title.regenerate, {
	desc = 'Regenerate CodeCompanion chat title',
})
vim.keymap.set('n', '<leader>cl', layout.choose, {
	desc = 'Change CodeCompanion chat layout',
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

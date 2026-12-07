-- `interactions.chat.tools` for CodeCompanion: per-tool overrides plus the
-- defaults applied to every new chat.
return {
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
}

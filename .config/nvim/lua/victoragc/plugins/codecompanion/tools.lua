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
	-- In auto mode permission rules run before `protect` and the judge:
	-- `always_allow` executes without asking, while `always_deny` and
	-- `always_confirm` are matched first. That is how the rules below
	-- allow the whole project and still carve secrets out of it, which
	-- glob syntax alone can't express.
	--
	-- With these globs every path gets a permission decision (allowed
	-- inside the project, asked outside it), so the judge no longer
	-- runs for deletions in auto mode. It stays as the safety net if
	-- these rules are loosened, and still vets commands.
	['delete_file'] = {
		opts = {
			protect = false,
			require_approval_before = true,
			judge = true,
			permissions = {
				-- Never worth losing: the git store itself
				always_deny = {
					'**/.git',
					'**/.git/**',
				},
				-- Credentials and local keys. Confirm rather than deny,
				-- so a rotated key or a `.env.example` can still be
				-- removed after a prompt.
				always_confirm = {
					'**/.env',
					'**/.env.*',
					'**/*.local',
					'**/*.key',
					'**/*.pem',
					'**/*.p12',
					'**/*.pfx',
					'**/id_rsa*',
					'**/id_ed25519*',
					'**/id_ecdsa*',
					'**/.netrc',
					'**/.npmrc',
					'**/.pypirc',
					'**/.git-credentials',
					-- Resolved symlink targets are matched too, so a link
					-- in the project to one of these still asks.
					'**/.ssh/**',
					'**/.gnupg/**',
					'**/.aws/**',
					'**/secrets/**',
				},
				-- Everything in the project: `*` is the top level and
				-- `*/**` everything below it. A bare `**` would mean
				-- the whole machine.
				always_allow = { '*', '*/**' },
			},
		},
	},
	['edit_file'] = {
		opts = {
			-- Apply edits without asking before or confirming after
			require_approval_before = false,
			require_confirmation_after = false,
		},
	},
	-- Memory lives in `<cwd>/memories`, so it is per-project: whatever has
	-- to be visible from every directory belongs in `machine.md` instead.
	-- Writes under `/memories` run unattended; edits to the mounted rules
	-- ask first, because rules become part of every future system prompt.
	['memory'] = {
		opts = {
			---@param tool CodeCompanion.Tools.Tool
			---@return boolean
			require_approval_before = function(tool)
				local args = tool.args or {}
				if args.command == 'view' then
					return false
				end

				---@param path any
				---@return boolean
				local function under_rules(path)
					return type(path) == 'string' and vim.startswith(path, '/rules')
				end

				return under_rules(args.path) or under_rules(args.old_path) or under_rules(args.new_path)
			end,
			-- Rules are autoloaded from `setup.lua`; mounting them here only
			-- lets agents read a rule on demand, or propose an edit.
			whitelist = {
				{ path = '~/.config/nvim/rules', as = '/rules' },
			},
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
		-- `memory` lists `<cwd>/memories` in the tool prompt, so every chat
		-- knows what this project already learned.
		default_tools = { 'context7', 'memory' },
		-- safe_commands is only honoured in auto mode. Anything not
		-- on the list is vetted by the judge and only prompts if
		-- the judge rejects it or can't reach a verdict.
		approval_mode = 'auto',
	},
}

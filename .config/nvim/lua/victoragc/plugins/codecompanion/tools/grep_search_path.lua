-- `grep_search`, but rooted at an arbitrary path instead of the cwd.
--
-- Adapted from CodeCompanion v20.5.0's builtin `grep_search`
-- (`interactions/chat/tools/builtin/grep_search.lua`): same ripgrep flags and
-- JSON parsing, plus a `path` argument and a `permission_target` gate so the
-- permission rules vet the directory being searched. The builtin always runs
-- ripgrep against `vim.fn.getcwd()`, so it cannot look into Neovim's trees,
-- other checkouts or `/tmp`.
--
-- Results are `absolute/path:line`, ready to hand to `read_file`.
local helpers = require('codecompanion.interactions.chat.tools.builtin.helpers')
local log = require('codecompanion.utils.log')
local markdown = require('codecompanion.utils.markdown')

local fmt = string.format

---@param path string|nil
---@return string
local function resolve_root(path)
	if type(path) ~= 'string' or path == '' then
		return vim.fn.getcwd()
	end
	return vim.fs.abspath(vim.fs.normalize(path))
end

---@param args table
---@param opts table
---@return string[]
local function build_command(args, opts)
	local root = resolve_root(args.path)
	local max_results = opts.max_results or 100
	local cmd = { 'rg', '--json', '--line-number', '--no-heading', '--with-filename' }

	if not args.is_regexp then
		table.insert(cmd, '--fixed-strings')
	end
	table.insert(cmd, '--ignore-case')

	if opts.respect_gitignore == false then
		table.insert(cmd, '--no-ignore')
	end

	if args.include_pattern and args.include_pattern ~= '' then
		table.insert(cmd, '--glob')
		table.insert(cmd, args.include_pattern)
	end

	-- Limit per file; the total is capped while parsing
	table.insert(cmd, '--max-count')
	table.insert(cmd, tostring(math.min(max_results, 50)))

	table.insert(cmd, '-e')
	table.insert(cmd, args.query)
	table.insert(cmd, root)

	return cmd
end

---@param opts { result: vim.SystemCompleted, max_results: number }
---@return { status: 'success'|'error', data: string|string[] }
local function parse_output(opts)
	local result = opts.result

	-- ripgrep exits 1 when there are no matches; that is not an error
	if result.code == 1 then
		return { status = 'success', data = 'No matches found for the query' }
	end
	if result.code ~= 0 then
		local message = (result.stderr or ''):match('^[^\n]*') or 'Unknown error'
		log:error('[grep_search_path] rg exited with %d: %s', result.code, message)
		return { status = 'error', data = 'Search failed: ' .. message }
	end

	local matches = {}
	for line in (result.stdout or ''):gmatch('[^\n]+') do
		if #matches >= opts.max_results then
			break
		end
		local ok, data = pcall(vim.json.decode, line)
		if ok and data.type == 'match' then
			table.insert(matches, fmt('%s:%d', data.data.path.text, data.data.line_number))
		end
	end

	if #matches == 0 then
		return { status = 'success', data = 'No matches found for the query' }
	end
	return { status = 'success', data = matches }
end

---@class CodeCompanion.Tool.GrepSearchPath: CodeCompanion.Tools.Tool
return {
	name = 'grep_search_path',
	kind = 'search',
	cmds = {
		---@param self CodeCompanion.Tool.GrepSearchPath
		---@param args table
		---@param opts { input: any, output_cb: fun(msg: table), register_job: fun(job: vim.SystemObj) }
		---@return { status: 'success'|'error', data: string|string[] }|nil
		function(self, args, opts)
			if not args.query or args.query == '' then
				return { status = 'error', data = 'Query parameter is required and cannot be empty' }
			end
			if vim.fn.executable('rg') ~= 1 then
				return { status = 'error', data = 'ripgrep (rg) is not installed or not in PATH' }
			end

			local tool_opts = self.tool.opts or {}
			local cmd = build_command(args, tool_opts)
			log:debug('[grep_search_path] Running: %s', table.concat(cmd, ' '))

			local cb = vim.schedule_wrap(opts.output_cb)
			opts.register_job(vim.system(cmd, { text = true, timeout = 30000 }, function(result)
				cb(parse_output({ result = result, max_results = tool_opts.max_results or 100 }))
			end))
		end,
	},
	schema = {
		type = 'function',
		['function'] = {
			name = 'grep_search_path',
			description = 'Search for text in an arbitrary directory, defaulting to the working directory. '
				.. 'Use it when the files live outside the project the chat runs in: Neovim sources and plugins, '
				.. 'the Neovim config, other checkouts, `/tmp`. Results are `absolute_path:line_number` entries. '
				.. 'Prefer the builtin `grep_search` for the project itself.',
			parameters = {
				type = 'object',
				properties = {
					query = {
						type = 'string',
						description = 'The pattern to search for. A regex or plain text; plain text by default',
					},
					path = {
						type = 'string',
						description = 'Directory or file to search, absolute or `~`-relative. Defaults to the cwd',
					},
					is_regexp = {
						type = 'boolean',
						description = 'Whether `query` is a regex. False by default',
					},
					include_pattern = {
						type = 'string',
						description = 'Only search files matching this glob, e.g. `*.lua`',
					},
					max_results = {
						type = 'number',
						description = 'Maximum number of matches to return. Defaults to the tool setting',
					},
				},
				required = { 'query' },
			},
		},
	},
	gates = {
		---Vet the directory being searched, not the cwd.
		---
		---Returning nil for the cwd keeps this tool silent where the builtin
		---would be: permission checks treat the cwd itself as outside it
		---(`is_path_within_cwd` compares against the cwd plus a slash), which
		---would otherwise prompt on every search that omits `path`.
		---@param self CodeCompanion.Tool.GrepSearchPath
		---@return { path: string }|nil
		permission_target = function(self)
			local path = self.args and self.args.path
			if type(path) ~= 'string' or path == '' then
				return nil
			end
			local root = resolve_root(path)
			if root == vim.fs.normalize(vim.fn.getcwd()) then
				return nil
			end
			return { path = root }
		end,
	},
	output = {
		---@param self CodeCompanion.Tool.GrepSearchPath
		---@param meta { tools: CodeCompanion.Tools }
		---@return string
		cmd_string = function(self, meta)
			return fmt('%s in %s', self.args.query or '', resolve_root(self.args.path))
		end,

		---@param self CodeCompanion.Tool.GrepSearchPath
		---@param stdout table
		---@param meta { tools: CodeCompanion.Tools, cmd: table }
		---@return nil
		success = function(self, stdout, meta)
			local chat = meta.tools.chat
			local data = stdout[1]
			local root = vim.fn.fnamemodify(resolve_root(self.args.path), ':~')
			local header

			if type(data) == 'table' then
				header = fmt('Searched `%s` for `%s`, %d results\n%s', root, self.args.query, #data, markdown.form_codeblock(vim.iter(stdout):flatten():join('\n')))
			else
				header = fmt('Searched `%s` for `%s`, no results', root, self.args.query)
			end

			chat:add_tool_output(self, {
				content = fmt(
					'<grepSearchTool>%s\n\nThe output format is {absolute_filepath}:{line_number}.</grepSearchTool>',
					header
				),
			})
		end,

		---@param self CodeCompanion.Tool.GrepSearchPath
		---@param stderr table
		---@param meta { tools: CodeCompanion.Tools, cmd: table }
		---@return nil
		error = function(self, stderr, meta)
			local errors = vim.iter(stderr):flatten():join('\n')
			log:debug('[grep_search_path] Error output: %s', errors)
			meta.tools.chat:add_tool_output(self, {
				content = fmt(
					'Searched `%s` for `%s`, error:\n\n%s',
					resolve_root(self.args.path),
					self.args.query,
					markdown.form_codeblock(errors, { ft = 'txt' })
				),
			})
		end,

		---@param self CodeCompanion.Tool.GrepSearchPath
		---@param meta { tools: CodeCompanion.Tools, cmd: string, opts: table }
		---@return nil
		rejected = function(self, meta)
			local message = 'The user rejected the search outside the working directory'
			meta = vim.tbl_extend('force', { message = message }, meta or {})
			helpers.rejected(self, meta)
		end,
	},
}

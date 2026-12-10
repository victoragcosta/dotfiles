-- `file_search`, but rooted at an arbitrary path instead of the cwd.
--
-- Adapted from CodeCompanion v20.5.0's builtin `file_search`
-- (`interactions/chat/tools/builtin/file_search.lua`): same glob matching via
-- `vim.glob`, plus a `path` argument and a `permission_target` gate so the
-- permission rules vet the directory being walked. The builtin only walks
-- `vim.fn.getcwd()`.
--
-- Returns absolute paths, ready to hand to `read_file`.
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

---Search a directory for files matching a glob
---@param opts { args: table, max_results?: number }
---@return { status: 'success'|'error', data: string|string[] }
local function search(opts)
	local query = opts.args.query
	if not query or query == '' then
		return { status = 'error', data = 'Query parameter is required and cannot be empty' }
	end

	local root = resolve_root(opts.args.path)
	if vim.fn.isdirectory(root) ~= 1 then
		return { status = 'error', data = fmt('Not a directory: %s', root) }
	end

	local ok, glob_pattern = pcall(vim.glob.to_lpeg, query)
	if not ok then
		return { status = 'error', data = fmt("Invalid glob pattern '%s': %s", query, glob_pattern) }
	end

	local max_results = opts.args.max_results or opts.max_results or 200

	local found = vim.fs.find(function(name, path)
		local full_path = vim.fs.joinpath(path, name)
		local relative_path = vim.fs.relpath(root, full_path)
		if not relative_path then
			return false
		end
		return glob_pattern:match(relative_path) ~= nil
	end, {
		limit = max_results,
		type = 'file',
		path = root,
	})

	if #found == 0 then
		return { status = 'success', data = fmt("No files found matching pattern '%s'", query) }
	end
	return { status = 'success', data = found }
end

---@class CodeCompanion.Tool.FileSearchPath: CodeCompanion.Tools.Tool
return {
	name = 'file_search_path',
	kind = 'search',
	cmds = {
		---@param self CodeCompanion.Tool.FileSearchPath
		---@param args table
		---@return { status: 'success'|'error', data: string|string[] }
		function(self, args)
			local tool_opts = self.tool.opts or {}
			return search({ args = args, max_results = tool_opts.max_results })
		end,
	},
	schema = {
		type = 'function',
		['function'] = {
			name = 'file_search_path',
			description = 'Search for files by glob pattern in an arbitrary directory, defaulting to the working directory. '
				.. 'Use it when the files live outside the project the chat runs in: Neovim sources and plugins, '
				.. 'the Neovim config, other checkouts, `/tmp`. Glob patterns match from the root of the given path, '
				.. 'and results are absolute paths. Prefer the builtin `file_search` for the project itself.',
			parameters = {
				type = 'object',
				properties = {
					query = {
						type = 'string',
						description = 'Glob pattern matched against paths relative to `path`, e.g. `**/*.lua`',
					},
					path = {
						type = 'string',
						description = 'Directory to search, absolute or `~`-relative. Defaults to the cwd',
					},
					max_results = {
						type = 'number',
						description = 'Maximum number of files to return. Defaults to the tool setting',
					},
				},
				required = { 'query' },
			},
		},
	},
	gates = {
		---Vet the directory being walked, not the cwd.
		---
		---Returning nil for the cwd keeps this tool silent where the builtin
		---would be: permission checks treat the cwd itself as outside it
		---(`is_path_within_cwd` compares against the cwd plus a slash), which
		---would otherwise prompt on every search that omits `path`.
		---@param self CodeCompanion.Tool.FileSearchPath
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
		---@param self CodeCompanion.Tool.FileSearchPath
		---@param meta { tools: CodeCompanion.Tools }
		---@return string
		cmd_string = function(self, meta)
			return fmt('%s in %s', self.args.query or '', resolve_root(self.args.path))
		end,

		---@param self CodeCompanion.Tool.FileSearchPath
		---@param stdout table
		---@param meta { tools: CodeCompanion.Tools, cmd: table }
		---@return nil
		success = function(self, stdout, meta)
			local chat = meta.tools.chat
			local data = stdout[1]
			local root = vim.fn.fnamemodify(resolve_root(self.args.path), ':~')

			local content
			if type(data) == 'table' then
				content = fmt(
					'Searched `%s` for `%s`, %d results\n%s',
					root,
					self.args.query,
					#data,
					markdown.form_codeblock(vim.iter(stdout):flatten():join('\n'))
				)
			else
				content = fmt('Searched `%s` for `%s`, no results', root, self.args.query)
			end

			chat:add_tool_output(self, { content = fmt('<fileSearchTool>%s</fileSearchTool>', content) })
		end,

		---@param self CodeCompanion.Tool.FileSearchPath
		---@param stderr table
		---@param meta { tools: CodeCompanion.Tools, cmd: table }
		---@return nil
		error = function(self, stderr, meta)
			local errors = vim.iter(stderr):flatten():join('\n')
			log:debug('[file_search_path] Error output: %s', errors)
			meta.tools.chat:add_tool_output(self, {
				content = fmt(
					'Searched `%s` for `%s`, error:\n\n%s',
					resolve_root(self.args.path),
					self.args.query,
					markdown.form_codeblock(errors, { ft = 'txt' })
				),
			})
		end,

		---@param self CodeCompanion.Tool.FileSearchPath
		---@param meta { tools: CodeCompanion.Tools, cmd: string, opts: table }
		---@return nil
		rejected = function(self, meta)
			local message = 'The user rejected the search outside the working directory'
			meta = vim.tbl_extend('force', { message = message }, meta or {})
			helpers.rejected(self, meta)
		end,
	},
}

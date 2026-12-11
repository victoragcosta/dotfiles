-- Guard against malformed tool calls in CodeCompanion v20.5.0.
--
-- `tools/init.lua` decodes the LLM's `function.arguments` into `tool.args` but
-- never checks them against `schema.function.parameters.required`, and
-- `handlers` set in the config table are not merged into path-based tools
-- (`_resolve_and_prepare_tool` only merges `opts`). So this can't be fixed
-- from `tools.lua`.
--
-- Two DeepSeek quirks used to reach the same crash or a useless prompt:
--
--   * DeepSeek often sends the command in `command` (or wraps the call in
--     the Claude-Code shape `{"tool_name": ..., "tool_input": {"command":
--     ...}}`) instead of `{"cmd": "..."}`. `run_command`'s setup then does
--     `vim.split(args.cmd, " ")` with nil and throws `expected string, got
--     nil`. It also appends empty placeholder calls next to real ones.
--   * A truncated stream (thinking tokens count towards `max_tokens`) can
--     stop after the tool name, leaving `arguments` as `""`, which
--     `tools/init.lua` turns into `{}`.
--
-- The Lua error aborts the whole tool run, and `Orchestrator:error()` calls
-- `setup_next_tool()`, which re-runs `setup` on the next queued tool and
-- throws again — hence the burst of identical tracebacks per message.
--
-- Wrapping `Tools._resolve_and_prepare_tool`:
--   1. accepts exactly one shape for `run_command` and reports any other
--      shape, including a blank or missing `cmd`, to the LLM as a tool error
--      that shows the shape to use;
--   2. reports a call that is still missing a required argument to the LLM
--      as a tool error (the same way a JSON decode failure is handled)
--      instead of letting it reach the tool's setup;
--   3. skips the post-write diff review for files created under `/tmp`, since
--      that option is not path-aware (see the note at the end of the file);
--   4. routes every command that names `/tmp` to the judge, by clearing the
--      allow list, so enumerating the directory is judged instead of run.
--
-- Required fields that allow JSON null (`flag` is `anyOf string|null`) are
-- exempt: `remove_nulls` strips nulls before we see the args, so their
-- absence is legitimate.
local Tools = require('codecompanion.interactions.chat.tools')

---@param prop table The schema of a single property
---@return boolean
local function allows_null(prop)
	if type(prop) ~= 'table' then
		return false
	end
	if prop.type == 'null' or (type(prop.type) == 'table' and vim.tbl_contains(prop.type, 'null')) then
		return true
	end
	for _, sub in ipairs(prop.anyOf or prop.oneOf or {}) do
		if allows_null(sub) then
			return true
		end
	end
	return false
end

---@param prepared CodeCompanion.Tools.Tool
---@return string[] required_fields
local function enforceable_required(prepared)
	local params = vim.tbl_get(prepared, 'schema', 'function', 'parameters') or {}
	local props = params.properties or {}

	local fields = {}
	for _, key in ipairs(params.required or {}) do
		if not allows_null(props[key]) then
			table.insert(fields, key)
		end
	end
	return fields
end

local original = Tools._resolve_and_prepare_tool

---Does the command name a path under `/tmp`?
---@param cmd any
---@return boolean
local function mentions_tmp(cmd)
	if type(cmd) ~= 'string' then
		return false
	end
	if cmd:find('/tmp/', 1, true) then
		return true
	end
	-- `/tmp` as the whole token, before or after a separator or quote
	local boundary = "[%s;&|<>`()'\"]"
	return cmd:match('^/tmp$') ~= nil
		or cmd:match('^/tmp' .. boundary) ~= nil
		or cmd:match(boundary .. '/tmp$') ~= nil
		or cmd:match(boundary .. '/tmp' .. boundary) ~= nil
end

local RUN_COMMAND_SHAPE = '{"cmd": "<complete shell command>", "flag": null}'

---Validate `run_command` against its one accepted shape.
---
---The schema names the command `cmd`, but DeepSeek often renames it to
---`command` or wraps the call in a `tool_name`/`tool_input` envelope. Guessing
---what an alias meant hides the mistake; instead, tell the model exactly what
---it did wrong and what the call should look like. The error stays in its
---context, so one correction covers the rest of the conversation.
---@param args table|string The decoded tool arguments
---@return string|nil problem
local function invalid_run_command(args)
	if type(args) ~= 'table' then
		return string.format(
			'You called the `run_command` tool with something other than a JSON object. Its only accepted shape is `%s`. Re-issue the call as one JSON object with that shape.',
			RUN_COMMAND_SHAPE
		)
	end

	local is_array = false
	for key in pairs(args) do
		if type(key) == 'number' then
			is_array = true
			break
		end
	end
	if is_array then
		return string.format(
			'You called the `run_command` tool with a JSON array instead of an object. Its only accepted shape is `%s`. Re-issue the call as one JSON object with that shape.',
			RUN_COMMAND_SHAPE
		)
	end

	local unknown = {}
	for key in pairs(args) do
		if key ~= 'cmd' and key ~= 'flag' then
			table.insert(unknown, key)
		end
	end
	table.sort(unknown)

	if #unknown > 0 then
		local listed = table.concat(
			vim.tbl_map(function(key)
				return '`' .. tostring(key) .. '`'
			end, unknown),
			', '
		)

		local hint = ''
		if vim.tbl_contains(unknown, 'command') then
			hint = hint .. ' Put the shell command in `cmd`, not `command`.'
		end
		if vim.tbl_contains(unknown, 'tool_name') or vim.tbl_contains(unknown, 'tool_input') then
			hint = hint .. ' Do not wrap the call in a `tool_name`/`tool_input` envelope.'
		end

		return string.format(
			'You called the `run_command` tool with the unsupported argument%s %s.%s Its only accepted shape is `%s`. Re-issue the call with exactly that shape.',
			#unknown == 1 and '' or 's',
			listed,
			hint,
			RUN_COMMAND_SHAPE
		)
	end

	if args.cmd == nil or args.cmd == vim.NIL then
		return 'You called the `run_command` tool without its required `cmd` parameter. `cmd` must be a non-empty string containing the complete shell command, e.g. `{"cmd": "pnpm lint", "flag": null}`. Re-issue the call with `cmd` filled in.'
	end

	if type(args.cmd) ~= 'string' then
		return 'You called the `run_command` tool with a non-string `cmd`. `cmd` is required and must be a string containing the complete shell command, e.g. `{"cmd": "pnpm lint", "flag": null}`. Re-issue the call with `cmd` filled in.'
	end

	if vim.trim(args.cmd) == '' then
		return 'You called the `run_command` tool with an empty `cmd`, but `cmd` is a required parameter. Put the complete shell command in `cmd`, e.g. `{"cmd": "pnpm lint", "flag": null}`, and re-issue the call.'
	end

	if args.flag ~= nil and args.flag ~= vim.NIL and type(args.flag) ~= 'string' then
		return 'You called the `run_command` tool with a non-string `flag`. `flag` is optional: use a string such as `"testing"` for a test run, or omit it (or pass `null`) otherwise. Re-issue the call as e.g. `{"cmd": "pnpm lint", "flag": null}`.'
	end

	return nil
end

---@param self CodeCompanion.Tools
---@param tool table The tool call from the LLM
---@return table|nil, string|nil, boolean|nil
function Tools._resolve_and_prepare_tool(self, tool)
	local prepared, err, handled = original(self, tool)
	if not prepared or handled then
		return prepared, err, handled
	end

	local args = prepared.args or {}

	-- 1. `run_command` accepts exactly one shape. Report anything else back
	-- to the LLM with the shape to use; never guess what an alias meant.
	if prepared.name == 'run_command' then
		local problem = invalid_run_command(args)
		if problem then
			self.chat:add_tool_output(prepared, { content = problem })
			self.status = self.constants.STATUS_ERROR
			return nil, 'invalid run_command shape', true
		end
	end

	-- 2. Enforce required arguments before any tool setup can run
	local missing = {}
	for _, key in ipairs(enforceable_required(prepared)) do
		local value = args[key]
		if value == nil or value == vim.NIL then
			table.insert(missing, key)
		end
	end

	if #missing > 0 then
		self.chat:add_tool_output(prepared, {
			content = string.format(
				'You called the `%s` tool without its required argument(s): `%s`. Re-issue the call as a single JSON object that includes every required field.',
				prepared.name,
				table.concat(missing, '`, `')
			),
		})
		self.status = self.constants.STATUS_ERROR
		return nil, 'missing required arguments', true
	end

	-- 3. `/tmp` is scratch space: `create_file`/`overwrite_file` default to
	-- a diff review after writing, and the option is not path-aware. Skip it
	-- there so ad-hoc scripts don't need a confirmation; approval rules and
	-- the judge routing in step 4 are unaffected.
	if prepared.name == 'create_file' or prepared.name == 'overwrite_file' then
		local path = prepared.args and prepared.args.filepath
		if type(path) == 'string' then
			local abs = vim.fs.normalize(vim.fs.abspath(path))
			if abs == '/tmp' or vim.startswith(abs, '/tmp/') then
				prepared.opts.require_confirmation_after = false
			end
		end
	end

	-- 4. A command that names `/tmp` is never on the allow list: `ls /tmp`
	-- and `rg x /tmp` are on it and would otherwise bypass the judge. With
	-- the list cleared, the command goes to the judge, whose system prompt
	-- (`setup.lua`) lets explicit reads/writes through and refuses to
	-- enumerate the directory.
	if prepared.name == 'run_command' then
		local cmd = prepared.args and prepared.args.cmd
		if mentions_tmp(cmd) then
			prepared.opts.safe_commands = {}
		end
	end

	return prepared, err, false
end

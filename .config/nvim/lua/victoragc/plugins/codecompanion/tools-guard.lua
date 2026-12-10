-- Guard against malformed tool calls in CodeCompanion v20.5.0.
--
-- `tools/init.lua` decodes the LLM's `function.arguments` into `tool.args` but
-- never checks them against `schema.function.parameters.required`, and
-- `handlers` set in the config table are not merged into path-based tools
-- (`_resolve_and_prepare_tool` only merges `opts`). So this can't be fixed
-- from `tools.lua`.
--
-- Two failure modes reach the same crash:
--
--   * DeepSeek is inconsistent about the spelling of the command argument and
--     often sends `{"command": "..."}` (or the Claude-Code shape
--     `{"tool_name": ..., "tool_input": {"command": ...}}`) instead of
--     `{"cmd": "..."}`. The JSON decodes, so `run_command`'s setup does
--     `vim.split(args.cmd, " ")` with nil and throws `expected string, got
--     nil`.
--   * A truncated stream (thinking tokens count towards `max_tokens`) can
--     stop after the tool name, leaving `arguments` as `""`, which
--     `tools/init.lua` turns into `{}`.
--
-- The Lua error aborts the whole tool run, and `Orchestrator:error()` calls
-- `setup_next_tool()`, which re-runs `setup` on the next queued tool and
-- throws again — hence the burst of identical tracebacks per message.
--
-- Wrapping `Tools._resolve_and_prepare_tool`:
--   1. aliases the spellings the model actually emits onto the schema name;
--   2. reports a call that is still missing a required argument to the LLM as
--      a tool error (the same way a JSON decode failure is handled) instead of
--      letting it reach the tool's setup;
--   3. skips the post-write diff review for files created under `/tmp`, since
--      that option is not path-aware (see the note at the end of the file);
--   4. routes every command that names `/tmp` to the judge, by clearing the
--      allow list, so enumerating the directory is judged instead of run.
--
-- Required fields that allow JSON null (`flag` is `anyOf string|null`) are
-- exempt: `remove_nulls` strips nulls before we see the args, so their
-- absence is legitimate.
local Tools = require('codecompanion.interactions.chat.tools')
local log = require('codecompanion.utils.log')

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

---@param self CodeCompanion.Tools
---@param tool table The tool call from the LLM
---@return table|nil, string|nil, boolean|nil
function Tools._resolve_and_prepare_tool(self, tool)
	local prepared, err, handled = original(self, tool)
	if not prepared or handled then
		return prepared, err, handled
	end

	local args = prepared.args or {}

	-- 1. Alias the spellings the model emits onto the schema's name
	if args.cmd == nil then
		local alias = args.command
		if alias == nil and type(args.tool_input) == 'table' then
			alias = args.tool_input.command
		end
		if type(alias) == 'string' then
			args.cmd = alias
			log:debug('[tools-guard] aliased `command` to `cmd` for the `%s` tool', prepared.name)
		end
	end

	-- 2. Enforce required arguments before any tool setup can run
	local missing = {}
	for _, key in ipairs(enforceable_required(prepared)) do
		if args[key] == nil or args[key] == vim.NIL then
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

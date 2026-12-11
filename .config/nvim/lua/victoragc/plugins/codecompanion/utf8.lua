-- UTF-8 validation and repair for anything that leaves Neovim as JSON.
--
-- Tool output (journalctl, git, binary files) and files attached with `@` can
-- contain arbitrary bytes. `vim.json.encode` copies a Lua string's bytes into
-- the body verbatim, and providers reject the whole request when one sequence
-- is not valid UTF-8. The offending message then stays in the chat history, so
-- every later submit fails the same way. Text is run through here before it is
-- encoded (see `utf8-guard.lua`) or copied into a handoff transcript.
local M = {}

local REPLACEMENT_CHARACTER = '\xEF\xBF\xBD'

-- `vim.empty_dict()` is an empty table with a marker metatable that makes
-- `vim.json.encode` emit `{}` instead of `[]`. Rebuilding the table drops it,
-- turning an empty JSON Schema `properties` object into an array, which
-- providers reject ("Invalid schema ... '/properties': [] is not of type
-- object"). Keep a reference so copies can carry the marker over.
local EMPTY_DICT_MT = getmetatable(vim.empty_dict())

---Byte length of the valid UTF-8 sequence starting at `index`, or 0 when the
---byte there does not start one. Rejects overlong encodings and UTF-16
---surrogate code points (CESU-8), which strict decoders treat as invalid.
---@param text string
---@param index integer
---@return integer
local function sequence_length(text, index)
	local byte = text:byte(index)
	local length

	if byte < 0x80 then
		return 1
	elseif byte >= 0xC2 and byte <= 0xDF then
		length = 2
	elseif byte >= 0xE0 and byte <= 0xEF then
		length = 3
	elseif byte >= 0xF0 and byte <= 0xF4 then
		length = 4
	else
		return 0
	end

	if index + length - 1 > #text then
		return 0
	end

	local second = text:byte(index + 1)

	if length == 3 then
		if (byte == 0xE0 and second < 0xA0) or (byte == 0xED and second > 0x9F) then
			return 0
		end
	elseif length == 4 then
		if (byte == 0xF0 and second < 0x90) or (byte == 0xF4 and second > 0x8F) then
			return 0
		end
	end

	for continuation = index + 1, index + length - 1 do
		local next_byte = text:byte(continuation)
		if next_byte < 0x80 or next_byte > 0xBF then
			return 0
		end
	end

	return length
end

---Replace every byte that is not part of a valid UTF-8 sequence with U+FFFD.
---Returns `text` unchanged when it is already valid, the common case.
---@param text string
---@return string
function M.sanitize(text)
	local length = #text
	local index = 1

	while index <= length do
		local sequence = sequence_length(text, index)
		if sequence == 0 then
			break
		end
		index = index + sequence
	end

	if index > length then
		return text
	end

	local out = { text:sub(1, index - 1) }
	while index <= length do
		local sequence = sequence_length(text, index)
		if sequence == 0 then
			table.insert(out, REPLACEMENT_CHARACTER)
			index = index + 1
		else
			table.insert(out, text:sub(index, index + sequence - 1))
			index = index + sequence
		end
	end

	return table.concat(out)
end

---Deep-copy `value`, sanitizing every string. Tables are rebuilt, so the
---caller's data (a chat's history) is not mutated.
---@param value any
---@return any
function M.sanitize_values(value)
	if type(value) == 'string' then
		return M.sanitize(value)
	elseif type(value) ~= 'table' then
		return value
	end

	local sanitized = {}
	for key, item in pairs(value) do
		sanitized[key] = M.sanitize_values(item)
	end

	if getmetatable(value) == EMPTY_DICT_MT then
		setmetatable(sanitized, EMPTY_DICT_MT)
	end

	return sanitized
end

return M

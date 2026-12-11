-- Send only valid UTF-8 to the provider.
--
-- `vim.json.encode` writes a Lua string's bytes into the request body as-is,
-- so a single invalid sequence from a tool result (journalctl, binary files,
-- `git diff`) or an attached file makes the provider reject the request:
--
--   Failed to parse the request body as JSON: messages[64].content:
--   invalid unicode code point at line 1 column 722452
--
-- Because the bad message stays in the chat history, every retry fails at the
-- same offset and the conversation is stuck for good. Replacing the invalid
-- sequences with U+FFFD in the encoder fixes the request on its way out, so a
-- chat broken this way recovers on the next submit.
--
-- `codecompanion.http` builds a client per request (`Client.new` copies
-- `Client.static.methods`), so patching the static encoder also repairs chats
-- that are already open: re-require this module in the running instance.
local http = require 'codecompanion.http'

local encode = http.static
	and http.static.methods
	and http.static.methods.encode

if not (encode and encode.default) then
	require('codecompanion.utils.log'):warn '[utf8-guard] could not patch the HTTP encoder'
else
	-- Keep the original encoder on the table so re-requiring this module
	-- replaces the wrapper instead of stacking another copy on top of it.
	local base = encode._utf8_guard_base or encode.default
	encode._utf8_guard_base = base

	encode.default = function(body, ...)
		-- Resolved per request so clearing `package.loaded` for the sanitizer
		-- takes effect in a running Neovim without re-patching.
		local utf8 = require 'victoragc.plugins.codecompanion.utf8'
		return base(utf8.sanitize_values(body), ...)
	end
end

-- CodeCompanion's DeepSeek schema pins `max_tokens` to 8192, overriding the
-- API's own default. Thinking tokens count towards the limit, so a long
-- reasoning turn can hit the cap before emitting text or a tool call;
-- CodeCompanion then ends the turn and hands the chat back until the next
-- prompt. DeepSeek's default is 64K in thinking mode, or 128K with
-- `reasoning_effort = max` (the adapter's default), so match that.
local DEEPSEEK_MAX_TOKENS = 131072

return {
	http = {
		deepseek = function()
			return require('codecompanion.adapters').extend('deepseek', {
				-- The winbar (and other UI) shows `formatted_name`, and
				-- `deepseek_work` extends this same base adapter, so
				-- without distinct names both chats would read
				-- "DeepSeek". `name` stays the registry key.
				formatted_name = 'DeepSeek (personal)',
				env = {
					api_key = 'file:~/dotfiles/.deepseek_api_key.local',
				},
				schema = {
					max_tokens = { default = DEEPSEEK_MAX_TOKENS },
				},
				-- Background tasks request a structured response. DeepSeek
				-- supports `json_object`, not OpenAI's `json_schema`, so
				-- translate the request instead of sending a schema.
				opts = { can_form_structured_outputs = true },
				handlers = {
					-- codecompanion-history reads the legacy flat
					-- `chat_output` handler directly (title_generator and
					-- summary_generator), while v20 deepseek only exposes
					-- `handlers.response.parse_chat`. Bridge the two, wrapping
					-- the response in an args table: v20's `call_handler`
					-- invokes new-style handlers as `handler(adapter, args)`,
					-- and deepseek's `parse_chat` reads `args.data`.
					chat_output = function(self, data, tools)
						return require('codecompanion.adapters').call_handler(
							self,
							'parse_chat',
							{ data = data, tools = tools }
						)
					end,
					request = {
						-- v20 passes handler arguments as a table:
						-- { schema = ... }. Only add the format when a schema
						-- was actually requested (judge, core titles).
						build_structured_output = function(_, args)
							if not args or not args.schema then
								return nil
							end
							return { response_format = { type = 'json_object' } }
						end,
					},
				},
			})
		end,
		deepseek_work = function()
			return require('codecompanion.adapters').extend('deepseek', {
				-- See the notes on `deepseek` above.
				formatted_name = 'DeepSeek (work)',
				env = {
					api_key = 'file:~/dotfiles/.deepseek_api_key_work.local',
				},
				schema = {
					max_tokens = { default = DEEPSEEK_MAX_TOKENS },
				},
			})
		end,
		chatgpt = function()
			return require('codecompanion.adapters').extend('openai', {
				name = 'chatgpt',
				formatted_name = 'ChatGPT',
				env = {
					api_key = 'file:~/dotfiles/.chatgpt_api_key.local',
				},
			})
		end,
		gemini = function()
			return require('codecompanion.adapters').extend('gemini', {
				env = {
					api_key = 'file:~/dotfiles/.gemini_api_key.local',
				},
			})
		end,
	},
}

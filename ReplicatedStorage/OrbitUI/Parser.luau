--[[
	Shared/Parser.luau
	Author: @orangecash

	This file tokenizes and parses chat command input, trimming whitespace and
	splitting multiple prefixed commands out of one chat message.

	Parser.Tokenize(string input): table - Splits input into tokens, honoring
	single and double quoted strings and backslash escapes.

	Parser.Parse(string? line): (string?, table) - Parses a command into
	the command name and a table of arguments.

	Parser.Trim(string? text): string - Trims leading and trailing whitespace
	from text.

	Parser.SplitCommands(
		string? input, string? prefix
	): table - Returns each prefixed command in a chat message as a separate
	trimmed command string, ignoring the prefix inside quoted arguments.
]]--

local Parser = {}

local function isSpace(char)
	return char == " " or char == "\t" or char == "\n" or char == "\r"
end

function Parser.Tokenize(input)
	local tokens = {}
	local index = 1
	local length = #input

	while index <= length do
		local char = string.sub(input, index, index)

		if isSpace(char) then
			index += 1
		elseif char == '"' or char == "'" then
			local quote = char
			local buffer = {}
			index += 1

			while index <= length do
				local current = string.sub(input, index, index)

				if current == "\\" and index < length then
					table.insert(buffer, string.sub(input, index + 1, index + 1))
					index += 2
				elseif current == quote then
					index += 1
					break
				else
					table.insert(buffer, current)
					index += 1
				end
			end

			table.insert(tokens, table.concat(buffer))
		else
			local start = index

			while index <= length and not isSpace(string.sub(input, index, index)) do
				index += 1
			end

			table.insert(tokens, string.sub(input, start, index - 1))
		end
	end

	return tokens
end

function Parser.Parse(line)
	local tokens = Parser.Tokenize(tostring(line or ""))
	local name = table.remove(tokens, 1)

	return name, tokens
end

function Parser.Trim(text)
	return (string.gsub(tostring(text or ""), "^%s+", ""):gsub("%s+$", ""))
end

function Parser.SplitCommands(input, prefix)
	local commands = {}

	if type(input) ~= "string" or type(prefix) ~= "string" or prefix == "" then
		return commands
	end

	local length = #input
	local prefixLength = #prefix

	if string.sub(input, 1, prefixLength) ~= prefix then
		return commands
	end

	local starts = { 1 }
	local quote = nil
	local index = 1 + prefixLength

	while index <= length do
		local char = string.sub(input, index, index)
		local previous = string.sub(input, index - 1, index - 1)

		if quote then
			if char == "\\" and index < length then
				index += 2
			elseif char == quote then
				quote = nil
				index += 1
			else
				index += 1
			end
		else
			local startsQuote = (char == '"' or char == "'") and isSpace(previous)

			if startsQuote then
				quote = char
				index += 1
			elseif isSpace(previous)
				and string.sub(input, index, index + prefixLength - 1) == prefix
			then
				table.insert(starts, index)
				index += prefixLength
			else
				index += 1
			end
		end
	end

	for startIndex, start in ipairs(starts) do
		local finish = (starts[startIndex + 1] or (length + 1)) - 1
		local command = Parser.Trim(string.sub(input, start, finish))

		if command ~= "" then
			table.insert(commands, command)
		end
	end

	return commands
end

return Parser

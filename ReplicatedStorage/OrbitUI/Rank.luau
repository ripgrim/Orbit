--[[
	Shared/Rank.luau
	Author: @orangecash

	This file defines the rank level enum, the level-to-name mapping, and rank
	validation helpers.

	Rank.IsValid(int level): bool - Returns whether the numeric level is defined
	in Rank.Names.

	Rank.GetName(int level): string - Returns the rank name for a level, or
	'Level <n>' when unknown.
]]--

local Rank = {
	Player = 0,
	Moderator = 1,
	Admin = 2,
	Owner = 3,
}

Rank.Names = {}
local highest = 0

for name, level in pairs(Rank) do
	if type(level) == "number" then
		Rank.Names[level] = name

		if level > highest then
			highest = level
		end
	end
end

Rank.Highest = highest

function Rank.IsValid(level)
	level = tonumber(level)
	return level ~= nil and Rank.Names[level] ~= nil
end

function Rank.GetName(level)
	return Rank.Names[tonumber(level)] or ("Level " .. tostring(level))
end

return Rank

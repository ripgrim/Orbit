--[[
	Shared/Category.luau
	Author: @orangecash

	This file defines the command category enum and the sorted Category.All list
	used by command validation and the Commands GUI.

	Category.IsValid(string value): bool - Returns whether value is a member of
	the category enum.
]]--

local Category = {
	General = "General",
	Players = "Players",
	Moderation = "Moderation",
	Character = "Character",
	Appearance = "Appearance",
	Fun = "Fun",
	Teleportation = "Teleportation",
	World = "World",
	Information = "Information",
	Messages = "Messages",
	Tools = "Tools",
}

Category.All = {}

for _, value in pairs(Category) do
	if type(value) == "string" then
		table.insert(Category.All, value)
	end
end

table.sort(Category.All)

function Category.IsValid(value)
	for _, name in ipairs(Category.All) do
		if name == value then
			return true
		end
	end

	return false
end

return Category

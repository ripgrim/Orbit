--[[
	Client/UI/Windows/RanksGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with displaying admin ranks
	from VRTX Admin.

	RanksGUI::Show(): void - Shows the UI.

	RanksGUI::Hide(): void - Hides the UI.

	RanksGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local WindowUtils = require(script.Parent:WaitForChild("WindowUtils"))

local RanksGUI = {}

local WINDOW_SIZE = Vector2.new(480, 380)

local visible = false
local needsCenter = true
local needsFocus = true
local query = ""
local players = {}
local refresh
function RanksGUI:Update(rows)
	players = rows
end

local function displayName(entry)
	local name = tostring(entry.Name or "?")

	if entry.Temporary then
		return "[TEMP] " .. name
	end

	return name
end

local function filterPlayers(needle)
	if needle == "" then return players end

	local lower = needle:lower()
	local out = {}

	for _, entry in ipairs(players) do
		local name = displayName(entry)
		local rank = tostring(entry.Rank or "")

		if string.find(name:lower(), lower, 1, true) or string.find(rank:lower(), lower, 1, true) then
			table.insert(out, entry)
		end
	end

	return out
end

local function groupByRank(list)
	local groups, order = {}, {}

	for _, entry in ipairs(list) do
		local level = tonumber(entry.Level) or 0
		local group = groups[level]

		if not group then
			group = {
				level = level,
				rank = tostring(entry.Rank or ("Level " .. tostring(level))),
				entries = {},
			}

			groups[level] = group
			table.insert(order, level)
		end

		table.insert(group.entries, entry)
	end

	table.sort(order, function(a, b)
		return a > b
	end)

	return groups, order
end

function RanksGUI:Show(options)
	visible, needsCenter, needsFocus = true, true, true
	query = ""
	refresh = options.refresh
end

function RanksGUI:Hide()
	visible = false
end

function RanksGUI:Draw(ui, interface)
	if not visible then	return end


	if needsCenter then
		ui:SetNextWindowPosCenter()
		needsCenter = false
	end

	if needsFocus then
		ui:SetNextWindowFocus()
		needsFocus = false
	end

	local open, closed = ui:Begin("Orbit Admin Ranks###ranks", {
		Size = WINDOW_SIZE,
		Closable = true,
	})

	WindowUtils.AttachTitleRefresh(ui, function()
		refresh()
	end)

	if closed then visible = false end

	if open then
		query = WindowUtils.DrawSearchSortRow(ui, "ranksearch", query, nil, nil, "Search players")
		ui:Spacing()

		WindowUtils.BeginListChild(ui, "##ranklist", WINDOW_SIZE.Y)

		local shown = filterPlayers(query)

		if #players == 0 then
			ui:TextDisabled("No ranked players found.")
		elseif #shown == 0 then
			ui:TextDisabled("No matching players.")
		else
			local groups, order = groupByRank(shown)

			for _, level in ipairs(order) do
				local group = groups[level]
				local header = string.format("%s (%d)##rankgroup_%d", group.rank, #group.entries, level)

				if ui:CollapsingHeader(header, true) then
					ui:Indent()

					for _, entry in ipairs(group.entries) do
						local name = displayName(entry)
						local userId = tonumber(entry.UserId)
						local nameWidth = math.ceil(ui:CalcTextSize(name).X + 2 * ui.Theme.FramePadding)
						local lineWidth = ui:GetContentRegionAvail().X

						ui:Selectable(name, false, { Width = nameWidth, HoverWidth = lineWidth })

						if userId then
							ui:SameLine()
							ui:AlignTextToFramePadding()
							ui:TextDisabled(string.format("(%d)", userId))
						end
					end

					ui:Unindent()
				end
			end
		end

		ui:EndChild()
	end

	ui:End()
end

return RanksGUI

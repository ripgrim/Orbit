--[[
	Client/UI/Windows/LogsGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with many different types of logs
	from VRTX Admin.

	LogsGUI::Show(): void - Shows the UI.

	LogsGUI::Hide(): void - Hides the UI.

	LogsGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local WindowUtils = require(script.Parent:WaitForChild("WindowUtils"))

local LogsGUI = {}

local WINDOW_SIZE = Vector2.new(560, 380)
local SORT_MODES = { "None", "Player" }

local sessions = {}
local sessionOrder = {}

local function normalizeType(value, default)
	if type(value) ~= "string" or value == "" then
		return default or "command"
	end

	return value:lower()
end

local function titleCase(kind)
	if kind == "" then
		return "Log"
	end

	return string.upper(string.sub(kind, 1, 1)) .. string.sub(kind, 2)
end

local function windowTitle(session)
	if session.title then
		return session.title
	end

	return "Orbit Admin " .. titleCase(session.logType) .. " Logs"
end

local refresh
function LogsGUI:Update(key, rows)
	if sessions[key] then sessions[key].logs = rows end
end

local function banMatches(entry, lower)
	local fields = {
		tostring(entry.scope or ""),
		tostring(entry.name or ""),
		tostring(entry.userId or ""),
		tostring(entry.actor or ""),
		tostring(entry.reason or ""),
	}

	for _, field in ipairs(fields) do
		if string.find(field:lower(), lower, 1, true) then
			return true
		end
	end

	return false
end

local function formatWarningTime(time)
	return os.date("%m/%d/%Y %H:%M:%S", tonumber(time) or 0)
end

local function warningLabel(entry)
	return string.format(
		"[%s] [Warning #%d] %s",
		formatWarningTime(entry.time),
		tonumber(entry.number) or 0,
		tostring(entry.reason or "")
	)
end

local function warningMatches(entry, lower)
	local fields = {
		warningLabel(entry),
		tostring(entry.actor or ""),
		tostring(entry.reason or ""),
	}

	for _, field in ipairs(fields) do
		if string.find(field:lower(), lower, 1, true) then
			return true
		end
	end

	return false
end

local function filterLogs(session, needle)
	if needle == "" then return session.logs end

	local lower = needle:lower()
	local out = {}

	if session.logType == "bans" then
		for _, entry in ipairs(session.logs) do
			if type(entry) == "table" and banMatches(entry, lower) then
				table.insert(out, entry)
			end
		end

		return out
	end

	if session.logType == "warns" then
		for _, entry in ipairs(session.logs) do
			if type(entry) == "table" and warningMatches(entry, lower) then
				table.insert(out, entry)
			end
		end

		return out
	end

	for _, line in ipairs(session.logs) do
		if string.find(line:lower(), lower, 1, true) then
			table.insert(out, line)
		end
	end

	return out
end

local function drawBanEntry(ui, entry)
	entry = if type(entry) == "table" then entry else {}

	local scope = if entry.scope == "Global" then "Global" else "Server"
	local name = tostring(entry.name or "?")
	local userId = tonumber(entry.userId)
	local label = string.format("[%s] %s", scope, name)
	local labelWidth = math.ceil(ui:CalcTextSize(label).X + 2 * ui.Theme.FramePadding)
	local lineWidth = ui:GetContentRegionAvail().X

	local actor = tostring(entry.actor or "console")

	if string.sub(actor, 1, 1) ~= "@" then
		actor = "@" .. actor
	end

	local reason = tostring(entry.reason or "No reason provided")
	local tooltip = string.format("Issued by %s | Reason: %s", actor, reason)

	ui:PushID(string.format("%s:%s:%s", scope, tostring(entry.userId or "?"), tostring(entry.time or 0)))
	ui:Selectable(label, false, { Width = labelWidth, HoverWidth = lineWidth })
	ui:SetItemTooltip(tooltip)

	if userId then
		ui:SameLine()
		ui:AlignTextToFramePadding()
		ui:TextDisabled(string.format("(%d)", userId))
	end

	ui:PopID()
end

local function drawWarningEntry(ui, entry)
	entry = if type(entry) == "table" then entry else {}

	local label = warningLabel(entry)
	local labelWidth = math.ceil(ui:CalcTextSize(label).X + 2 * ui.Theme.FramePadding)
	local lineWidth = ui:GetContentRegionAvail().X

	local actor = tostring(entry.actor or "console")
	if string.sub(actor, 1, 1) ~= "@" then
		actor = "@" .. actor
	end

	local reason = tostring(entry.reason or "")
	local tooltip = string.format("Issued by %s | %s", actor, reason)

	ui:PushID(string.format("warn:%s:%s", tostring(entry.number or 0), tostring(entry.time or 0)))
	ui:Selectable(label, false, { Width = labelWidth, HoverWidth = lineWidth })
	ui:SetItemTooltip(tooltip)
	ui:PopID()
end

local function playerNameFromLine(line)
	return string.match(line, "^%[[^%]]+%] ([^:]+):") or ""
end

local function groupByPlayer(lines)
	local groups, order = {}, {}

	for _, line in ipairs(lines) do
		local player = playerNameFromLine(line)
		if player == "" then player = "Unknown" end

		local entries = groups[player]

		if not entries then
			entries = {}
			groups[player] = entries
			table.insert(order, player)
		end

		table.insert(entries, line)
	end

	table.sort(order, function(a, b)
		return a:lower() < b:lower()
	end)

	return groups, order
end

local function drawSession(ui, session)
	if session.refreshRequested then
		session.refreshRequested = false
		refresh()
	end

	if session.needsCenter then
		ui:SetNextWindowPosCenter()
		session.needsCenter = false
	end

	if session.needsFocus then
		ui:SetNextWindowFocus()
		session.needsFocus = false
	end

	local open, closed = ui:Begin(windowTitle(session) .. "###logs_" .. session.key, {
		Size = WINDOW_SIZE,
		Closable = true,
	})

	WindowUtils.AttachTitleRefresh(ui, function()
		session.refreshRequested = true
	end)

	if closed then
		session.visible = false
	end

	if open then
		local sortModes = if session.sortable then SORT_MODES else nil

		session.query, session.sortIndex = WindowUtils.DrawSearchSortRow(
			ui,
			"logsearch",
			session.query,
			session.sortIndex,
			sortModes,
			"Search logs",
			"logsort"
		)

		ui:Spacing()

		WindowUtils.BeginListChild(ui, "##loglist", WINDOW_SIZE.Y)

		local shown = filterLogs(session, session.query)

		local isBans = session.logType == "bans"
		local isWarns = session.logType == "warns"

		local noun = if isBans then "bans" elseif isWarns then "warnings" else "logs"
		local emptyText = if isBans then "No active bans." elseif isWarns then "No warnings." else "No logs."
		local noMatchText = if isBans then "No matching bans." elseif isWarns then "No matching warnings." else "No matching logs."

		if session.loading and not session.loaded then
			ui:TextDisabled("Loading " .. noun .. "...")
		elseif session.errorMessage then
			ui:TextDisabled("Could not load " .. noun .. ": " .. session.errorMessage)
		elseif #session.logs == 0 then
			ui:TextDisabled(emptyText)
		elseif #shown == 0 then
			ui:TextDisabled(noMatchText)
		elseif isBans then
			for _, entry in ipairs(shown) do
				drawBanEntry(ui, entry)
			end
		elseif isWarns then
			for _, entry in ipairs(shown) do
				drawWarningEntry(ui, entry)
			end
		elseif session.sortable and session.sortIndex == 2 then
			local groups, order = groupByPlayer(shown)

			for _, player in ipairs(order) do
				local entries = groups[player]
				local header = string.format("%s (%d)##logplayer_%s", player, #entries, player)

				if ui:CollapsingHeader(header, true) then
					ui:Indent(1 + ui.Theme.FramePadding / ui.Theme.Indent)

					for _, line in ipairs(entries) do
						ui:TextWrapped(line)
					end

					ui:Unindent(1 + ui.Theme.FramePadding / ui.Theme.Indent)
				end
			end
		else
			for _, line in ipairs(shown) do
				ui:TextWrapped(line)
			end
		end

		ui:EndChild()
	end

	ui:End()
end

local function getSession(key, kind)
	local session = sessions[key]
	if session then return session end

	session = {
		key = key,
		logType = kind,
		targetId = nil,
		title = nil,
		sortIndex = 1,
		sortable = true,
		visible = false,
		needsCenter = true,
		needsFocus = false,
		query = "",
		logs = {},
		loaded = false,
		loading = false,
		errorMessage = nil,
		refreshRequested = false,
		requestSerial = 0,
	}

	sessions[key] = session
	table.insert(sessionOrder, session)

	return session
end

function LogsGUI:Show(payload)
	refresh = payload.refresh
	payload = if type(payload) == "table" then payload else {}

	local kind = normalizeType(payload.logType, "command")
	local key = if type(payload.logKey) == "string" and payload.logKey ~= "" then payload.logKey else kind
	local session = getSession(key, kind)
	local anotherVisible = false

	for _, other in ipairs(sessionOrder) do
		if other ~= session and other.visible then
			anotherVisible = true
			break
		end
	end

	session.logType = kind
	session.targetId = payload.targetId
	session.title = if type(payload.title) == "string" and payload.title ~= "" then payload.title else nil
	session.sortable = payload.sortable ~= false
	session.visible = true
	session.needsCenter = not anotherVisible
	session.needsFocus = true
	session.query = ""
	session.logs = payload.rows or {}
	session.loaded = true
	session.loading = false
	session.errorMessage = nil
	session.refreshRequested = false
end

function LogsGUI:Hide(payload)
	if type(payload) == "table" and (payload.logKey ~= nil or payload.logType ~= nil) then
		local key = if type(payload.logKey) == "string" and payload.logKey ~= "" then payload.logKey else normalizeType(payload.logType, "command")
		local session = sessions[key]

		if session then
			session.visible = false
		end

		return
	end

	for _, session in ipairs(sessionOrder) do
		session.visible = false
	end
end

function LogsGUI:Draw(ui, interface)
	for _, session in ipairs(sessionOrder) do
		if session.visible then
			drawSession(ui, session)
		end
	end
end

return LogsGUI

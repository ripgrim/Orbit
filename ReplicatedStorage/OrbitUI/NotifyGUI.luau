--[[
	Client/UI/Windows/NotifyGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with displaying notifications
	from VRTX Admin.

	NotifyGUI::Show(): void - Shows the UI.

	NotifyGUI::Hide(): void - Hides the UI.

	NotifyGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local WindowUtils = require(script.Parent:WaitForChild("WindowUtils"))
local NotifyGUI = {}

local NOTIFY_WIDTH = 360
local NOTIFY_TEXT_SIZE = 16
local ENTER_TIME = 0.1

local ERROR_STYLE = {
	Window = Color3.fromRGB(32, 15, 17),
	TitleBarActive = Color3.fromRGB(168, 44, 54),
	Border = Color3.fromRGB(214, 80, 90),
	Hover = Color3.fromRGB(196, 62, 72),
	Progress = Color3.fromRGB(235, 85, 85),
}

local WARNING_STYLE = {
	Window = Color3.fromRGB(32, 27, 14),
	TitleBarActive = Color3.fromRGB(190, 132, 34),
	Border = Color3.fromRGB(232, 170, 66),
	Hover = Color3.fromRGB(214, 152, 46),
	Progress = Color3.fromRGB(235, 175, 70),
}

local WHITE_STYLE = {
	Window = Color3.fromRGB(34, 34, 34),
	TitleBarActive = Color3.fromRGB(245, 245, 245),
	Border = Color3.fromRGB(255, 255, 255),
	Hover = Color3.fromRGB(220, 220, 220),
	Text = Color3.fromRGB(25, 25, 25),
	Progress = Color3.fromRGB(255, 255, 255),
}

local notifications = {}
local allocateSlot, releaseSlot = WindowUtils.CreateSlotPool()

local function columnWidthFor(ui, entry)
	local padding = ui.Theme.Padding
	local width = entry.width or NOTIFY_WIDTH
	local reserved = if entry.anonymous then 0 else WindowUtils.AvatarSize.X + ui.Theme.SpacingX

	return math.max(80, width - 2 * padding - reserved)
end

local function senderText(entry)
	if entry.header then return entry.header end
	if entry.anonymous then return "Server:" end

	return WindowUtils.FormatAuthor(entry.author, entry.authorRank) .. ":"
end

local function windowStyleFor(severity)
	if severity == "error" then
		return ERROR_STYLE
	elseif severity == "warning" then
		return WARNING_STYLE
	elseif severity == "neutral" or severity == "white" then
		return WHITE_STYLE
	end

	return nil
end

local function pushWindowStyle(ui, style)
	if not style then
		ui:PushStyleColor(ui.Col.TitleBg, ui.Theme.TitleBarActive)
		return 1
	end

	ui:PushStyleColor(ui.Col.WindowBg, style.Window)
	ui:PushStyleColor(ui.Col.TitleBg, style.TitleBarActive)
	ui:PushStyleColor(ui.Col.TitleBgActive, style.TitleBarActive)
	ui:PushStyleColor(ui.Col.Border, style.Border)
	ui:PushStyleColor(ui.Col.HeaderHovered, style.Hover)

	return 5
end

local function applyTitleTextColor(ui, style)
	local context = ui._context
	local node = context and context.node

	if not node then return	end
	local color = if style and style.Text then style.Text else ui.Theme.Text

	if node.title then
		node.title.TextColor3 = color
	end

	if node.close then
		node.close.TextColor3 = color
	end
end

local function measureLayout(ui, entry)
	local padding = ui.Theme.Padding
	local reserved = if entry.anonymous then 0 else WindowUtils.AvatarSize.X + ui.Theme.SpacingX
	local sender = senderText(entry)

	ui:PushFont(ui.Theme.Font, NOTIFY_TEXT_SIZE)

	local senderWidth = ui:CalcTextSize(sender).X
	local width = math.max(
		NOTIFY_WIDTH,
		math.ceil(senderWidth) + 2 * padding + reserved + 4
	)

	entry.width = width

	local columnWidth = columnWidthFor(ui, entry)
	local senderHeight = ui:CalcTextSize(sender, columnWidth).Y
	local textHeight = ui:CalcTextSize(entry.message, columnWidth).Y

	ui:PopFont()

	local rawHeight = senderHeight + ui.Theme.Spacing + textHeight
	local bodyHeight = math.max(WindowUtils.AvatarSize.Y, rawHeight)

	entry.bodyWidth = math.max(1, width - 2 * padding)
	entry.bodyHeight = bodyHeight

	local extras = 1 + WindowUtils.ProgressHeight + 2 * ui.Theme.Spacing
	entry.height = math.ceil(bodyHeight + extras + 2 * padding + ui.Theme.RowHeight)
end

local function startTween(entry, axis, targetValue, duration, now)
	WindowUtils.StartTween(entry, axis, axis .. "Tween", targetValue, duration, now)
end

local function advanceTween(entry, axis, now)
	return WindowUtils.AdvanceTween(entry, axis, axis .. "Tween", now)
end

local function startExit(entry, offscreenX, now)
	entry.phase = "exit"
	startTween(entry, "x", offscreenX, ENTER_TIME, now)
end

function NotifyGUI:Show(payload)
	payload = if type(payload) == "table" then payload else {}

	local entry = WindowUtils.EntryFromPayload(payload, 5)
	if not entry then return end

	entry.slot = allocateSlot()
	entry.header = if type(payload.header) == "string" and payload.header ~= "" then payload.header else nil
	entry.severity = if type(payload.severity) == "string" then payload.severity:lower() else nil

	for _, existing in ipairs(notifications) do
		existing.needsFocus = false
	end

	table.insert(notifications, 1, entry)
end

function NotifyGUI:Hide()
	for _, entry in ipairs(notifications) do
		releaseSlot(entry.slot)
	end

	notifications = {}
end

function NotifyGUI:Draw(ui, interface)
	if #notifications == 0 then return end

	local now = os.clock()
	local screen = WindowUtils.ScreenSize(ui)

	for _, entry in ipairs(notifications) do
		if entry.height == nil then
			measureLayout(ui, entry)
		end
	end

	local removedAny = false

	for _, entry in ipairs(notifications) do
		local xCompleted = advanceTween(entry, "x", now)
		advanceTween(entry, "y", now)

		if xCompleted then
			if entry.phase == "enter" then
				entry.phase = "visible"
				entry.expiresAt = now + entry.duration
			elseif entry.phase == "exit" then
				entry.finished = true
				removedAny = true
			end
		end
	end

	if removedAny then
		local remaining = {}

		for _, entry in ipairs(notifications) do
			if entry.finished then
				releaseSlot(entry.slot)
			else
				table.insert(remaining, entry)
			end
		end

		notifications = remaining
		if #notifications == 0 then return end
	end

	local offscreenX = screen.X + 4

	local targets = {}
	local bottom = screen.Y - 100

	for _, entry in ipairs(notifications) do
		local targetY = bottom - entry.height
		targets[entry] = targetY
		bottom = targetY - 8
	end

	for _, entry in ipairs(notifications) do
		local targetY = targets[entry]
		local restX = math.max(0, screen.X - entry.width - 16)

		if entry.x == nil then
			entry.x = offscreenX
			entry.y = targetY
			entry.phase = "enter"

			startTween(entry, "x", restX, ENTER_TIME, now)
		elseif entry.phase ~= "exit" then
			if entry.xTween then
				if entry.xTween.to ~= restX then
					startTween(entry, "x", restX, ENTER_TIME, now)
				end
			elseif math.abs(entry.x - restX) > 0.5 then
				startTween(entry, "x", restX, ENTER_TIME, now)
			else
				entry.x = restX
			end

			if entry.yTween then
				if entry.yTween.to ~= targetY then
					startTween(entry, "y", targetY, ENTER_TIME, now)
				end
			elseif math.abs(entry.y - targetY) > 0.5 then
				startTween(entry, "y", targetY, ENTER_TIME, now)
			else
				entry.y = targetY
			end
		end

		if entry.phase == "visible" and entry.expiresAt and now >= entry.expiresAt then
			startExit(entry, offscreenX, now)
		end
	end

	for _, entry in ipairs(notifications) do
		local columnWidth = columnWidthFor(ui, entry)
		local sender = senderText(entry)

		ui:SetNextWindowPos(Vector2.new(math.floor(entry.x), math.floor(entry.y)))
		ui:SetNextWindowSize(Vector2.new(entry.width, entry.height))

		if entry.needsFocus then
			ui:SetNextWindowFocus()
			entry.needsFocus = false
		end

		local style = windowStyleFor(entry.severity)
		local pushedColors = pushWindowStyle(ui, style)

		local open, closed = ui:Begin(
			"Orbit Admin Notification" .. "###notifywindow_" .. tostring(entry.slot),
			WindowUtils.MessageWindowOptions(entry.width, entry.height)
		)

		ui:PopStyleColor(pushedColors)
		applyTitleTextColor(ui, style)

		if closed and entry.phase ~= "exit" then
			startExit(entry, offscreenX, now)
		end

		if open then
			ui:BeginChild("##notifybody", Vector2.new(entry.bodyWidth, entry.bodyHeight), {
				Border = false,
				BackgroundTransparency = 1,
				Padding = 0,
			})

			WindowUtils.DrawMessageRow(
				ui,
				sender,
				entry.message,
				entry.author,
				entry.authorId,
				entry.anonymous,
				NOTIFY_TEXT_SIZE,
				columnWidth
			)

			ui:EndChild()
			ui:Separator()

			local available = ui:GetContentRegionAvail().X
			local fillColor = if style and style.Progress then style.Progress else WindowUtils.ProgressColor
			local fraction = WindowUtils.ProgressFraction(entry.expiresAt, entry.duration, now)

			WindowUtils.DrawProgressBar(ui, fraction, available, WindowUtils.ProgressHeight, fillColor)
		end

		ui:End()
	end
end

return NotifyGUI

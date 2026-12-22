--[[
	Client/UI/Windows/MessageGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with displaying server messages
	from VRTX Admin.

	MessageGUI::Show(): void - Shows the UI.

	MessageGUI::Hide(): void - Hides the UI.

	MessageGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local WindowUtils = require(script.Parent:WaitForChild("WindowUtils"))
local MessageGUI = {}

local MESSAGE_WIDTH = 640
local MESSAGE_TEXT_SIZE = 18

local OFFSCREEN_PAD = 4
local ENTER_TIME = 0.1
local LETTER_SPEED = 40

local messages = {}
local allocateSlot, releaseSlot = WindowUtils.CreateSlotPool()

local function columnWidthFor(ui, entry)
	local padding = ui.Theme.Padding

	if entry.anonymous then
		return math.max(160, MESSAGE_WIDTH - 2 * padding)
	end

	return math.max(160, MESSAGE_WIDTH - 2 * padding - WindowUtils.AvatarSize.X - ui.Theme.SpacingX)
end

local function textLength(text)
	return utf8.len(text) or #text
end

local function senderText(entry)
	if entry.anonymous then return "Server:" end
	return WindowUtils.FormatAuthor(entry.author, entry.authorRank) .. ":"
end

local function measureHeight(ui, entry)
	local padding = ui.Theme.Padding
	local columnWidth = columnWidthFor(ui, entry)

	ui:PushFont(ui.Theme.Font, MESSAGE_TEXT_SIZE)

	local senderHeight = ui:CalcTextSize(senderText(entry), columnWidth).Y
	local textHeight = ui:CalcTextSize(entry.message, columnWidth).Y

	ui:PopFont()

	local bodyHeight = math.max(
		WindowUtils.AvatarSize.Y,
		senderHeight + ui.Theme.Spacing + textHeight
	)

	entry.bodyHeight = bodyHeight

	local extras = 1 + WindowUtils.ProgressHeight + 2 * ui.Theme.Spacing
	return math.ceil(bodyHeight + extras + 2 * padding + ui.Theme.RowHeight)
end

local function visibleText(entry, now)
	if not entry.typeStart then return "" end

	local count = math.floor((now - entry.typeStart) * LETTER_SPEED)
	if count <= 0 then return "" end

	if count >= entry.length then
		return entry.message
	end

	local byteEnd = utf8.offset(entry.message, count + 1)

	if byteEnd then
		return string.sub(entry.message, 1, byteEnd - 1)
	end

	return string.sub(entry.message, 1, count)
end

local function startTween(entry, targetY, duration, now)
	WindowUtils.StartTween(entry, "y", "tween", targetY, duration, now)
end

local function advanceTween(entry, now)
	return WindowUtils.AdvanceTween(entry, "y", "tween", now)
end

local function startExit(entry, now)
	entry.phase = "exit"
	WindowUtils.StartTween(entry, "y", "tween", -(entry.height + OFFSCREEN_PAD), ENTER_TIME, now)
end

function MessageGUI:Show(payload)
	local entry = WindowUtils.EntryFromPayload(payload, 5)
	if not entry then return end

	entry.slot = allocateSlot()
	entry.length = textLength(entry.message)

	for _, existing in ipairs(messages) do
		existing.needsFocus = false
	end

	table.insert(messages, 1, entry)
end

function MessageGUI:Hide()
	for _, entry in ipairs(messages) do
		releaseSlot(entry.slot)
	end

	messages = {}
end

function MessageGUI:Draw(ui, interface)
	if #messages == 0 then return end

	local now = os.clock()
	local screen = WindowUtils.ScreenSize(ui)

	for _, entry in ipairs(messages) do
		if entry.height == nil then
			entry.height = measureHeight(ui, entry)
		end
	end

	local removedAny = false

	for _, entry in ipairs(messages) do
		if entry.tween then
			local completed = advanceTween(entry, now)

			if completed then
				if entry.phase == "enter" then
					entry.phase = "visible"
					entry.typeStart = now + 0.5
					entry.typeEnd = entry.typeStart + entry.length / LETTER_SPEED
					entry.expiresAt = entry.typeEnd + entry.duration
				elseif entry.phase == "exit" then
					entry.finished = true
					removedAny = true
				end
			end
		end
	end

	if removedAny then
		local remaining = {}

		for _, entry in ipairs(messages) do
			if entry.finished then
				releaseSlot(entry.slot)
			else
				table.insert(remaining, entry)
			end
		end

		messages = remaining
		if #messages == 0 then return end
	end

	local targets = {}
	local cursorY = 8

	for _, entry in ipairs(messages) do
		targets[entry] = cursorY
		cursorY += entry.height + 8
	end

	for _, entry in ipairs(messages) do
		local targetY = targets[entry]

		if entry.y == nil then
			entry.y = -(entry.height + OFFSCREEN_PAD)
			entry.phase = "enter"
			startTween(entry, targetY, ENTER_TIME, now)
		elseif entry.phase ~= "exit" then
			if entry.tween then
				if entry.tween.to ~= targetY then
					startTween(entry, targetY, ENTER_TIME, now)
				end
			elseif math.abs(entry.y - targetY) > 0.5 then
				startTween(entry, targetY, ENTER_TIME, now)
			else
				entry.y = targetY
			end
		end

		if entry.phase == "visible" and entry.expiresAt and now >= entry.expiresAt then
			startExit(entry, now)
		end
	end

	local x = math.max(0, math.floor((screen.X - MESSAGE_WIDTH) / 2))
	local padding = ui.Theme.Padding

	for _, entry in ipairs(messages) do
		local columnWidth = columnWidthFor(ui, entry)
		local shown = visibleText(entry, now)

		ui:SetNextWindowPos(Vector2.new(x, math.floor(entry.y)))
		ui:SetNextWindowSize(Vector2.new(MESSAGE_WIDTH, entry.height))

		if entry.needsFocus then
			ui:SetNextWindowFocus()
			entry.needsFocus = false
		end

		ui:PushStyleColor(ui.Col.TitleBg, ui.Theme.TitleBarActive)

		local open, closed = ui:Begin(
			"Orbit Admin Message" .. "###messagewindow_" .. tostring(entry.slot),
			WindowUtils.MessageWindowOptions(MESSAGE_WIDTH, entry.height)
		)

		ui:PopStyleColor()

		if closed and entry.phase ~= "exit" then
			startExit(entry, now)
		end

		if open then
			local sender = senderText(entry)
			local bodyWidth = math.max(1, MESSAGE_WIDTH - 2 * padding)

			ui:BeginChild("##messagebody", Vector2.new(bodyWidth, entry.bodyHeight), {
				Border = false,
				BackgroundTransparency = 1,
				Padding = 0,
			})

			WindowUtils.DrawMessageRow(
				ui,
				sender,
				shown,
				entry.author,
				entry.authorId,
				entry.anonymous,
				MESSAGE_TEXT_SIZE,
				columnWidth
			)

			ui:EndChild()

			ui:Separator()

			local available = ui:GetContentRegionAvail().X
			local fraction = WindowUtils.ProgressFraction(entry.expiresAt, entry.duration, now)
			WindowUtils.DrawProgressBar(ui, fraction, available, WindowUtils.ProgressHeight)
		end

		ui:End()
	end
end

return MessageGUI

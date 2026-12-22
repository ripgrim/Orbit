--[[
	Client/UI/Windows/AlertGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with showing alerts on the screen
	of clients.

	AlertGUI::Show(): void - Shows the UI.

	AlertGUI::Hide(): void - Hides the UI.

	AlertGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local WindowUtils = require(script.Parent:WaitForChild("WindowUtils"))
local AlertGUI = {}

local MESSAGE_WIDTH = 640
local MESSAGE_TEXT_SIZE = 18

local active = false
local messageText = ""
local authorName = "Admin"
local authorRank = ""
local authorUserId = 0
local anonymous = false
local duration = 10
local expiresAt = 0
local needsFocus = false
local needsCenter = false
local layoutHeight = nil
local layoutBodyHeight = nil
local layoutColumnWidth = nil

local function senderText()
	if anonymous then return "Server:" end
	return WindowUtils.FormatAuthor(authorName, authorRank) .. ":"
end

local function measureLayout(ui)
	local padding = ui.Theme.Padding
	local reserved = if anonymous then 0 else WindowUtils.AvatarSize.X + ui.Theme.SpacingX
	local columnWidth = math.max(160, MESSAGE_WIDTH - 2 * padding - reserved)
	local sender = senderText()

	ui:PushFont(ui.Theme.Font, MESSAGE_TEXT_SIZE)

	local senderHeight = ui:CalcTextSize(sender, columnWidth).Y
	local textHeight = ui:CalcTextSize(messageText, columnWidth).Y

	ui:PopFont()

	local bodyHeight = math.max(WindowUtils.AvatarSize.Y, senderHeight + ui.Theme.Spacing + textHeight)
	local extras = 1 + WindowUtils.ProgressHeight + 2 * ui.Theme.Spacing

	layoutBodyHeight = bodyHeight
	layoutColumnWidth = columnWidth
	layoutHeight = math.ceil(bodyHeight + extras + 2 * padding + ui.Theme.RowHeight)
end

function AlertGUI:Show(payload)
	payload = if type(payload) == "table" then payload else {}

	messageText = tostring(payload.message or "")
	authorName = tostring(payload.author or "Admin")
	authorRank = tostring(payload.authorRank or "")
	authorUserId = tonumber(payload.authorId) or 0
	anonymous = payload.anonymous == true
	duration = WindowUtils.CleanDuration(payload.duration, 10, 1, 120)
	expiresAt = os.clock() + duration
	active = true
	needsFocus = true
	needsCenter = true
	layoutHeight = nil
	layoutBodyHeight = nil
	layoutColumnWidth = nil
end

function AlertGUI:Hide()
	active = false
end

function AlertGUI:Draw(ui, interface)
	if not active then return end

	local now = os.clock()

	if expiresAt - now <= 0 then
		active = false
		return
	end

	if not layoutHeight then
		measureLayout(ui)
	end

	local fraction = WindowUtils.ProgressFraction(expiresAt, duration, now)

	if needsCenter then
		ui:SetNextWindowPosCenter(Vector2.new(MESSAGE_WIDTH, layoutHeight))
		needsCenter = false
	end

	if needsFocus then
		ui:SetNextWindowFocus()
		needsFocus = false
	end

	ui:PushStyleColor(ui.Col.TitleBg, ui.Theme.TitleBarActive)

	local open, closed = ui:Begin("Orbit Admin Alert###alertwindow", {
		Size = Vector2.new(MESSAGE_WIDTH, layoutHeight),
		Closable = true,
		NoResize = true,
		NoScrollbar = true,
		NoScrollWithMouse = true,
		NoCollapse = true,
	})

	ui:PopStyleColor()

	if closed then
		active = false
	end

	if open and active then
		local padding = ui.Theme.Padding
		local bodyWidth = math.max(1, MESSAGE_WIDTH - 2 * padding)

		ui:BeginChild("##alertbody", Vector2.new(bodyWidth, layoutBodyHeight), {
			Border = false,
			BackgroundTransparency = 1,
			Padding = 0,
		})

		WindowUtils.DrawMessageRow(
			ui,
			senderText(),
			messageText,
			authorName,
			authorUserId,
			anonymous,
			MESSAGE_TEXT_SIZE,
			layoutColumnWidth
		)

		ui:EndChild()

		ui:Separator()

		local available = ui:GetContentRegionAvail().X
		WindowUtils.DrawProgressBar(ui, fraction, available, WindowUtils.ProgressHeight)
	end

	ui:End()
end

return AlertGUI

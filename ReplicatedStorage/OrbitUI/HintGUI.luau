--[[
	Client/UI/Windows/HintGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with showing any hints from
	VRTX Admin.

	HintGUI::Show(): void - Shows the UI.

	HintGUI::Hide(): void - Hides the UI.

	HintGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local WindowUtils = require(script.Parent:WaitForChild("WindowUtils"))
local HintGUI = {}

local hint = nil
local needsFocus = false

local function formatHint(current)
	local author = WindowUtils.FormatAuthor(current.author, current.authorRank)

	if author ~= "" then
		return author .. ": " .. current.text
	end

	return current.text
end

function HintGUI:Show(payload)
	payload = if type(payload) == "table" then payload else {}

	local text = tostring(payload.message or "")
	if text == "" then return end

	local anonymous = payload.anonymous == true
	local current = {
		text = text,
		author = if anonymous then "" else tostring(payload.author or ""),
		authorRank = if anonymous then "" else tostring(payload.authorRank or ""),
		permanent = payload.permanent == true,
	}

	if not current.permanent then
		current.duration = WindowUtils.CleanDuration(payload.duration, 10, 0.5, 60)
		current.expiresAt = os.clock() + current.duration
	end

	hint = current
	needsFocus = true
end

function HintGUI:Hide(payload)
	hint = nil
end

function HintGUI:Draw(ui, interface)
	if hint and hint.expiresAt and os.clock() >= hint.expiresAt then
		hint = nil
	end

	if not hint then return end

	local screen = WindowUtils.ScreenSize(ui)
	local padding = ui.Theme.Padding
	local display = formatHint(hint)

	local width = math.max(1, math.floor(screen.X))
	local height = math.ceil(ui:GetTextLineHeight() + 2 * padding)

	local contentWidth = math.max(1, width - 2 * padding)
	local textWidth = ui:CalcTextSize(display).X
	local offset = math.max(0, (contentWidth - textWidth) / 2)

	ui:SetNextWindowPos(Vector2.new(0, math.floor(height / 2)))
	ui:SetNextWindowSize(Vector2.new(width, height))

	if needsFocus then
		ui:SetNextWindowFocus()
		needsFocus = false
	end

	local open = ui:Begin("##hintbanner", {
		Size = Vector2.new(width, height),
		NoTitleBar = true,
		NoResize = true,
		NoMove = true,
		NoScrollbar = true,
		NoScrollWithMouse = true,
		NoCollapse = true,
		NoMouseInputs = true,
	})

	if open then
		ui:Dummy(0, 0)
		ui:SameLine(offset)
		ui:Text(display)
	end

	ui:End()
end

return HintGUI

--[[
	Client/UI/Windows/CreditsGUI.luau
	Author: @orangecash

	This file is an instance of a GUI that is drawn by
	VTGui, and it deals with showing the credits of
	VRTX Admin.

	CreditsGUI::Show(): void - Shows the UI.

	CreditsGUI::Hide(): void - Hides the UI.

	CreditsGUI::Draw(VTGui ui, Interface interface) - Draws
	the UI.
]]--

local CreditsGUI = {}

local visible = false
local needsCenter = false
local needsFocus = false
local lines = {}

function CreditsGUI:Show(payload)
	payload = if type(payload) == "table" then payload else {}

	lines = if type(payload.lines) == "table" then payload.lines else {}
	visible = true
	needsCenter = true
	needsFocus = true
end

function CreditsGUI:Hide()
	visible = false
end

function CreditsGUI:Draw(ui, interface)
	if not visible then return end

	if needsCenter then
		ui:SetNextWindowPosCenter()
		needsCenter = false
	end

	if needsFocus then
		ui:SetNextWindowFocus()
		needsFocus = false
	end

	local open, closed = ui:Begin("Orbit Admin Credits###credits", {
		Size = Vector2.new(360, 320),
		Closable = true,
	})

	if closed then
		visible = false
	end

	if open then
		for _, line in ipairs(lines) do
			line = tostring(line)

			if line == "" then
				ui:Spacing()
			else
				ui:Text(line)
			end
		end
	end

	ui:End()
end

return CreditsGUI

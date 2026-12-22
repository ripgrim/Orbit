--[[
	Client/UI/Windows/WindowUtils.luau
	Author: @orangecash

	This file is basically just a bunch of helpful
	windows functions and global variables used by
	the GUIs.
]]--

local WindowUtils = {}

WindowUtils.AvatarSize = Vector2.new(96, 96)
WindowUtils.AvatarTitleColor = Color3.fromRGB(36, 69, 109)
WindowUtils.ProgressHeight = 3
WindowUtils.ProgressColor = Color3.fromRGB(110, 190, 255)

function WindowUtils.Clamp(value, minimum, maximum)
	return math.max(minimum, math.min(maximum, value))
end

function WindowUtils.ScreenSize(ui)
	local screen = ui.Gui.AbsoluteSize

	if screen.X <= 0 or screen.Y <= 0 then
		return Vector2.new(1920, 1080)
	end

	return screen
end

function WindowUtils.ProgressFraction(expiresAt, duration, now)
	if not expiresAt or duration <= 0 then return 1 end
	return WindowUtils.Clamp((expiresAt - now) / duration, 0, 1)
end

function WindowUtils.CleanDuration(value, default, minimum, maximum)
	if type(value) ~= "number" or value <= 0 then
		return default
	end

	return WindowUtils.Clamp(value, minimum, maximum)
end

function WindowUtils.AvatarInitial(name)
	local clean = string.gsub(tostring(name or ""), "^@+", "")
	local first = string.match(clean, "%S")

	return if first then string.upper(first) else "?"
end

function WindowUtils.FormatAuthor(name, rank)
	name = tostring(name or "")
	if name == "" then return "" end

	local author = name

	if string.sub(author, 1, 1) ~= "@" then
		author = "@" .. author
	end

	if rank and rank ~= "" then
		author ..= " (" .. rank .. ")"
	end

	return author
end

-- thanks Waset for the headshot method
function WindowUtils.HeadshotImageId(userId)
	userId = tonumber(userId)

	if not userId or userId <= 0 then return nil end
	return "/texture/headshot/" .. tostring(userId) .. "?res=256"
end

function WindowUtils.DrawAvatar(ui, name, userId)
	local imageId = WindowUtils.HeadshotImageId(userId)

	if imageId then
		ui:Image(imageId, WindowUtils.AvatarSize)
	else
		ui:Button(WindowUtils.AvatarInitial(name) .. "##headshot", {
			Size = WindowUtils.AvatarSize,
			Color = WindowUtils.AvatarTitleColor,
		})
	end
end

function WindowUtils.DrawMessageBody(ui, sender, message, textSize, columnWidth)
	ui:PushFont(ui.Theme.Font, textSize)
	ui:PushTextWrapPos(columnWidth)

	ui:PushStyleColor(ui.Col.Text, Color3.fromRGB(255, 255, 255))
	ui:TextWrapped(sender)
	ui:PopStyleColor()

	ui:PushStyleColor(ui.Col.Text, ui.Theme.TextDisabled)
	ui:TextWrapped(message)
	ui:PopStyleColor()

	ui:PopTextWrapPos()
	ui:PopFont()
end

function WindowUtils.DrawMessageRow(ui, sender, message, author, authorId, anonymous, textSize, columnWidth)
	if anonymous then
		WindowUtils.DrawMessageBody(ui, sender, message, textSize, columnWidth)
		return
	end

	WindowUtils.DrawAvatar(ui, author, authorId)

	ui:SameLine()
	ui:BeginGroup("##messagebody_text")

	WindowUtils.DrawMessageBody(ui, sender, message, textSize, columnWidth)

	ui:EndGroup()
end

function WindowUtils.DrawProgressBar(ui, fraction, width, height, color)
	local fillColor = color or WindowUtils.ProgressColor
	local trackColor = fillColor:Lerp(Color3.new(0, 0, 0), 0.7)

	ui:PushStyleColor(ui.Col.FrameBg, trackColor)
	ui:PushStyleColor(ui.Col.PlotHistogram, fillColor)
	ui:ProgressBar(
		fraction,
		"",
		Vector2.new(math.max(1, width), height or WindowUtils.ProgressHeight)
	)

	ui:PopStyleColor(2)
end

local function ensureTitleRefreshButton(ui, node, onRefresh)
	if node.vrtxRefreshButton then return node.vrtxRefreshButton end

	local rowHeight = ui.Theme.RowHeight
	local button = Instance.new("TextButton")

	button.Name = "RefreshButton"
	button.Text = "R"
	button.Font = ui.Theme.Font
	button.TextSize = ui.Theme.TextSize
	button.TextColor3 = ui.Theme.Text
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.BackgroundColor3 = ui.Theme.HeaderHovered
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -rowHeight, 0, 0)
	button.Size = UDim2.fromOffset(rowHeight, rowHeight)
	button.ZIndex = 4
	button.Parent = node.titleBar

	button.MouseButton1Click:Connect(onRefresh)

	button.MouseEnter:Connect(function()
		button.BackgroundTransparency = 0
	end)

	button.MouseLeave:Connect(function()
		button.BackgroundTransparency = 1
	end)

	node.vrtxRefreshButton = button
	return button
end

local function reserveTitleButtonSpace(ui, node)
	if not node or not node.title then return end

	local rowHeight = ui.Theme.RowHeight
	local titleLeft = node.title.Position.X.Offset
	node.title.Size = UDim2.new(1, -(titleLeft + rowHeight * 2 + 8), 0, rowHeight)
end

function WindowUtils.AttachTitleRefresh(ui, onRefresh)
	local node = ui._context and ui._context.node

	if node and node.titleBar then
		ensureTitleRefreshButton(ui, node, onRefresh)
		reserveTitleButtonSpace(ui, node)
	end
end

function WindowUtils.DrawSearchSortRow(ui, searchId, query, sortIndex, sortModes, placeholder, sortId)
	local available = math.max(1, ui:GetContentRegionAvail().X)

	if not sortModes then
		ui:SetNextItemWidth(available)
		return ui:InputText("##" .. searchId, query, placeholder)
	end

	local longest = 0

	for _, name in ipairs(sortModes) do
		longest = math.max(longest, ui:CalcTextSize(name).X)
	end

	local sortWidth = math.ceil(longest + ui.Theme.RowHeight + 2 * ui.Theme.FramePadding)
	local structuralGap = ui.Theme.Spacing + ui.Theme.SpacingX
	local inputWidth = math.max(24, available - sortWidth - structuralGap)

	ui:SetNextItemWidth(inputWidth)
	local newQuery = ui:InputText("##" .. searchId, query, placeholder)

	ui:SameLine()
	ui:SetNextItemWidth(sortWidth)
	local newSortIndex = ui:Combo("##" .. sortId, sortIndex, sortModes)

	return newQuery, newSortIndex
end

local function listHeight(ui, fallback)
	local windowSize = ui:GetWindowSize()
	return math.max(120, math.floor((windowSize and windowSize.Y or fallback) - 70))
end

function WindowUtils.BeginListChild(ui, id, fallbackHeight)
	ui:BeginChild(id, Vector2.new(0, listHeight(ui, fallbackHeight)), {
		Border = true,
		Padding = 4,
	})
end

function WindowUtils.MessageWindowOptions(width, height)
	return {
		Size = Vector2.new(width, height),
		Closable = true,
		NoResize = true,
		NoMove = true,
		NoScrollbar = true,
		NoScrollWithMouse = true,
		NoCollapse = true,
	}
end

function WindowUtils.EntryFromPayload(payload, defaultDuration)
	payload = if type(payload) == "table" then payload else {}

	local text = tostring(payload.message or "")
	if text == "" then return nil end

	return {
		message = text,
		author = tostring(payload.author or "Admin"),
		authorRank = tostring(payload.authorRank or ""),
		authorId = tonumber(payload.authorId) or 0,
		anonymous = payload.anonymous == true,
		duration = WindowUtils.CleanDuration(payload.duration, defaultDuration, 1, 120),
		phase = "enter",
		needsFocus = true,
	}
end

function WindowUtils.CreateSlotPool()
	local freeSlots = {}
	local slotCount = 0

	local function allocate()
		local slot = table.remove(freeSlots)
		if slot then return slot end

		slotCount += 1
		return slotCount
	end

	local function release(slot)
		table.insert(freeSlots, slot)
	end

	return allocate, release
end

function WindowUtils.StartTween(holder, field, tweenField, targetValue, duration, now)
	holder[tweenField] = {
		from = holder[field],
		to = targetValue,
		start = now,
		duration = duration,
	}
end

-- its cheaper if we just avoid tweenservice, it's linear
function WindowUtils.AdvanceTween(holder, field, tweenField, now)
	local tween = holder[tweenField]
	if not tween then return false end

	local alpha = 1

	if tween.duration > 0 then
		alpha = WindowUtils.Clamp((now - tween.start) / tween.duration, 0, 1)
	end

	holder[field] = tween.from + (tween.to - tween.from) * alpha

	if alpha >= 1 then
		holder[field] = tween.to
		holder[tweenField] = nil

		return true
	end

	return false
end

return WindowUtils

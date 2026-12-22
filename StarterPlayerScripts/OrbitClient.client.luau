local players = game:GetService("Players")
local me = players.LocalPlayer
local playerGui = me:WaitForChild("PlayerGui")
if playerGui:FindFirstChild("OrbitAdmin") then
    return
end
local shared = game:GetService("ReplicatedStorage")
local event = shared:WaitForChild("OrbitEvent")
local root = shared:WaitForChild("OrbitUI")
local function load(name)
    return require(root:WaitForChild(name))
end
local VTGui, Utility = load("VTGui"), load("RBXUtility")
local Utils, Prefs, Theme = load("WindowUtils"), load("Preferences"), load("ThemeGUI")
local windows = {}
local order = {
    "CommandsGUI",
    "RanksGUI",
    "LogsGUI",
    "CreditsGUI",
    "ThemeGUI",
    "MessageGUI",
    "HintGUI",
    "NotifyGUI",
    "AlertGUI",
}
for _, name in ipairs(order) do
    windows[name] = load(name)
end
local ui = VTGui.new({ Name = "OrbitAdmin" })
Theme.Apply(ui, Prefs.defaults)
local app = { state = { prefix = ";" } }
local data, selected, found, confirmation
local preview = script:GetAttribute("OrbitPreview") == true
local draft, search, staffInput, reason, banTarget = "", "", "", "", ""
local period = 2
local visible, focus = {}, {}
local editorFocus = false
local logRows = {}
local function show(key)
    visible[key], focus[key] = true, true
end
local function closeAll()
    table.clear(visible)
    table.clear(focus)
    ui:_closeAllPopups()
    for _, name in ipairs({ "CommandsGUI", "RanksGUI", "LogsGUI", "CreditsGUI", "ThemeGUI" }) do
        windows[name]:Hide()
    end
    selected, found, confirmation = nil, nil, nil
    draft, search, staffInput, reason, banTarget = "", "", "", "", ""
end
local function notify(text, severity)
    windows.NotifyGUI:Show({
        header = severity == "error" and "Orbit error" or "Orbit Admin",
        message = text,
        severity = severity,
        anonymous = true,
        duration = 4,
    })
end
function app.error(text)
    notify(text, "error")
end
function app.save(values)
    event:FireServer("save", table.clone(values))
end
local function refresh()
    event:FireServer("ready")
end
local function send(line: string)
    if #line > 200 then
        app.error("Use a shorter command.")
        return
    end
    if line:find("%S") then
        event:FireServer("run", line)
    end
end
local function edit(line)
    draft = line
    editorFocus = true
    show("Bar")
end
local function pick(item)
    local target = selected and item.target and (tostring(selected.UserId) .. " ") or ""
    if item.Level == 0 and item.Name ~= "cmds" then
        send(item.Name)
    else
        edit(item.Name .. " " .. target)
    end
    selected = nil
end
local function commands(target)
    selected = target
    windows.CommandsGUI:Show({ pick = pick, refresh = refresh })
end
local categories = {
    goto = "Teleportation",
    bring = "Teleportation",
    time = "World",
    day = "World",
    night = "World",
    chat = "General",
    staff = "Players",
    unequip = "Tools",
    freeze = "Moderation",
    unfreeze = "Moderation",
    warn = "Moderation",
    kick = "Moderation",
    ban = "Moderation",
    unban = "Moderation",
    bans = "Moderation",
    logs = "Information",
}
local function update(state)
    local items = {}
    for _, c in ipairs(state.catalog) do
        local category = categories[c.name]
            or (c.rank == 0 and "Information")
            or (c.usage:find("text") and "Messages")
            or "Character"
        local usage = c.usage:gsub("(%w+)", "<%1>"):gsub("%[<reason>%]", "[reason]")
        table.insert(
            items,
            {
                Name = c.name,
                Level = c.rank,
                Category = category,
                Usage = c.name .. " " .. usage,
                Description = c.help,
                Aliases = c.aliases or {},
                target = c.usage:sub(1, 6) == "player",
            }
        )
    end
    windows.CommandsGUI:Update(items)
    windows.RanksGUI:Update(state.online)
    logRows = {}
    for _, entry in ipairs(state.log or {}) do
        table.insert(logRows, "[" .. os.date("%H:%M:%S", entry.at) .. "] " .. entry.who .. ": " .. entry.what)
    end
    windows.LogsGUI:Update("command", logRows)
end
local function open(key, detail)
    visible.Bar = false
    if key == "cmds" then
        commands()
    elseif key == "theme" then
        Theme:Show()
    elseif key == "keybinds" then
        show("Keybinds")
    elseif key == "ranks" then
        windows.RanksGUI:Show({ refresh = refresh })
    elseif key == "credits" then
        windows.CreditsGUI:Show({
            lines = {
                "Orbit Admin for Vortex",
                "",
                "VTGui and VRTX Admin by @orangecash",
                "RBXUtility / Core-Scripts",
                "JSON library by Shaun Brown",
                "Dear ImGui by Omar Cornut",
                "Adonis by Epix Incorporated",
                "Headshots by @Waset",
            },
        })
    elseif key == "ping" then
        notify("Pong")
    elseif key == "info" then
        notify("Orbit Admin 0.2  /  ;cmds for commands")
    elseif key == "numplayers" then
        notify(tostring(#players:GetPlayers()) .. " players online")
    elseif key == "timedate" then
        notify("Server time  " .. detail)
    elseif key == "logs" and data.rank > 0 then
        windows.LogsGUI:Show({ refresh = refresh, rows = logRows })
    elseif key == "bans" and data.rank > 0 then
        show("Bans")
    end
end

local function menu()
    ui:Text(Utils.FormatAuthor(me.Name, data.role))
    ui:TextDisabled(data.healthy and "Storage connected" or "Storage unavailable")
    ui:Separator()
    for i, key in ipairs({
        "Commands",
        "Players",
        "Staff",
        "Bans",
        "Logs",
        "Ranks",
        "Theme",
        "Keybinds",
        "Settings",
        "Credits",
    }) do
        if i % 2 == 0 then
            ui:SameLine()
        end
        if ui:Button(key, Vector2.new(132, 23)) then
            if key == "Commands" then
                commands()
            elseif key == "Players" or key == "Staff" or key == "Settings" then
                show(key)
            else
                open(key:lower())
            end
        end
    end
    ui:Spacing()
    if ui:Button("Command bar  [" .. Theme.Key() .. "]", Vector2.new(272, 24)) then
        edit("")
    end
end

local function bar()
    ui:SetNextItemWidth(math.max(80, ui:GetContentRegionAvail().X - 64))
    local value, _, enter, box = ui:InputText("##commandline", draft, "Type a command or choose one below")
    draft = value
    if editorFocus then
        editorFocus = false
        box.Text = draft
        box:CaptureFocus()
        box.CursorPosition = #draft + 1
    end
    ui:SameLine()
    if ui:Button("Run", Vector2.new(48, 20)) or enter then
        if draft:match("%S") then
            visible.Bar = false
            send(draft)
        end
    end
    local needle = draft:lower():match("^%s*;?(%w*)")
    ui:Separator()
    local hits = 0
    for _, item in ipairs(data.catalog) do
        if item.name:sub(1, #needle) == needle then
            hits += 1
            if ui:Selectable(";" .. item.name .. "  " .. item.usage, false) then
                edit(item.name .. " ")
            end
            ui:SetItemTooltip(item.help)
        end
    end
    if hits == 0 then
        ui:TextDisabled("No matching commands.")
    end
end
local function playerList()
    search = Utils.DrawSearchSortRow(ui, "players", search, nil, nil, "Search online players")
    Utils.AttachTitleRefresh(ui, refresh)
    Utils.BeginListChild(ui, "online", 380)
    for _, p in ipairs(players:GetPlayers()) do
        if p.Name:lower():find(search:lower(), 1, true) then
            ui:PushID(p.UserId)
            ui:Image(Utils.HeadshotImageId(p.UserId) or "", Vector2.new(24, 24))
            ui:SameLine()
            if ui:Selectable(p.Name, false, { Width = 148 }) then
                commands(p)
            end
            ui:SameLine()
            if ui:Button("Actions") then
                commands(p)
            end
            if p ~= me then
                ui:SameLine()
                if ui:Button("Go to") then
                    send("goto " .. p.UserId)
                end
                ui:SameLine()
                if ui:Button("Bring") then
                    send("bring " .. p.UserId)
                end
                if data.rank == 3 then
                    ui:SameLine()
                    if ui:Button("Staff") then
                        found = { id = p.UserId, name = p.Name }
                        show("Staff")
                    end
                end
            end
            ui:PopID()
        end
    end
    ui:EndChild()
end
local function staff()
    if data.rank == 3 then
        if found then
            ui:TextWrapped("Grant access to " .. found.name .. " (" .. found.id .. ")?")
            for i, role in ipairs({ "Moderator", "Admin", "Cancel" }) do
                if i > 1 then
                    ui:SameLine()
                end
                if ui:Button(role) then
                    if i < 3 then
                        send("staff " .. found.id .. (i == 1 and " mod" or " admin"))
                    end
                    found = nil
                    break
                end
            end
        else
            ui:SetNextItemWidth(math.max(100, ui:GetContentRegionAvail().X - 124))
            local value, _, entered = ui:InputText("##lookup", staffInput, "Username or user ID")
            staffInput = value
            ui:SameLine()
            if ui:Button("Find account") or entered then
                local token = staffInput:match("^%s*(%S+)%s*$")
                if token then
                    event:FireServer("lookup", token)
                else
                    app.error("Enter one account.")
                end
            end
        end
        ui:TextDisabled("Moderators can warn, kick and ban for 7 days.")
        ui:TextDisabled("Admins also control permanent bans and world time.")
    end
    ui:Separator()
    ui:Text("Owner  /  " .. data.owner)
    for _, m in ipairs(data.staff) do
        ui:PushID(m.id)
        ui:Text(Utils.FormatAuthor(m.name, m.rank == 1 and "Moderator" or "Admin"))
        if data.rank == 3 then
            ui:SameLine()
            if ui:Button("Remove") then
                edit("staff " .. m.id .. " remove")
            end
        end
        ui:PopID()
    end
end
local periods = { "1h", "1d", "7d", "perm" }
local function bans()
    Utils.AttachTitleRefresh(ui, refresh)
    if confirmation then
        ui:TextWrapped(confirmation)
        if ui:Button("Confirm ban") then
            send(confirmation)
            confirmation = nil
        end
        ui:SameLine()
        if ui:Button("Cancel") then
            confirmation = nil
        end
        return
    end
    ui:SetNextItemWidth(180)
    banTarget = ui:InputText("##banTarget", banTarget, "Username or ID")
    ui:SameLine()
    ui:SetNextItemWidth(112)
    period = ui:Combo(
        "##duration",
        period,
        data.rank > 1 and { "1 hour", "1 day", "7 days", "Permanent" } or { "1 hour", "1 day", "7 days" }
    )
    ui:SetNextItemWidth(math.max(120, ui:GetContentRegionAvail().X - 114))
    reason = ui:InputText("##reason", reason, "Reason shown to player")
    ui:SameLine()
    if ui:Button("Review ban") then
        local token = banTarget:match("^%s*(%S+)%s*$")
        if token and reason:match("%S") then
            confirmation = "ban " .. token .. " " .. periods[period] .. " " .. reason
        else
            app.error("Enter a player and a reason.")
        end
    end
    ui:TextDisabled("Banning a player also revokes staff access.")
    ui:Separator()
    ui:Text("Active bans (" .. #data.bans .. ")")
    for _, b in ipairs(data.bans) do
        ui:PushID(b.id)
        local left = b.untilTime == 0 and "Permanent"
            or math.max(0, math.ceil((b.untilTime - os.time()) / 60)) .. " min left"
        ui:Text(b.name .. "  /  " .. left)
        if data.rank >= 2 then
            ui:SameLine()
            if ui:Button("Unban") then
                edit("unban " .. b.id)
            end
        end
        ui:TextWrapped(b.reason)
        ui:PopID()
    end
end
local function settings()
    ui:Text("Owner ID  /  " .. data.owner)
    ui:TextWrapped("Chat commands are public and filtered. The private bar works independently.")
    ui:TextDisabled(data.chat and "Chat commands enabled" or "Chat commands disabled")
    if data.rank == 3 and ui:Button(data.chat and "Disable chat commands" or "Enable chat commands") then
        send(data.chat and "chat off" or "chat on")
    end
    ui:Separator()
    if ui:Button("Theme") then
        open("theme")
    end
    ui:SameLine()
    if ui:Button("Keybinds") then
        open("keybinds")
    end
end
local panels = {
    { "Menu", 304, 266, menu },
    { "Players", 504, 380, playerList },
    { "Staff", 480, 312, staff },
    { "Bans", 470, 380, bans },
    { "Settings", 380, 240, settings },
    { "Keybinds", 366, 146, Theme.DrawKeys },
    { "Bar", 440, 225, bar },
}
local launcher = Utility.Create("TextButton")({
    Name = "OpenOrbit",
    Text = "Orbit",
    Font = ui.Theme.Font,
    TextSize = 14,
    Visible = false,
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -16, 0.65, 0),
    Size = UDim2.fromOffset(84, 26),
    BorderSizePixel = 0,
    Parent = ui.Gui,
    [Utility.Create.E("MouseButton1Click")] = function()
        if visible.Menu then
            visible.Menu = false
        else
            show("Menu")
        end
    end,
})
ui:Connect(function()
    if data then
        launcher.BackgroundColor3 = ui.Theme.Button
        launcher.TextColor3 = ui.Theme.Text
        for _, panel in ipairs(panels) do
            local key, w, h, draw = table.unpack(panel)
            if visible[key] and (data.rank > 0 or key == "Keybinds" or key == "Bar") then
                if focus[key] then
                    focus[key] = nil
                    ui:SetNextWindowFocus()
                    ui:SetNextWindowPosCenter()
                end
                local expanded, closed = ui:Begin(
                    "Orbit Admin " .. key .. "###orbit_" .. key,
                    { Size = Vector2.new(w, h), Closable = true }
                )
                if closed then
                    visible[key] = false
                end
                if expanded and not closed then
                    draw(ui, app)
                end
                ui:End()
            end
        end
    end
    for _, key in ipairs(order) do
        windows[key]:Draw(ui, app)
    end
end)
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
    if processed or not data then
        return
    end
    if input.KeyCode == Enum.KeyCode[Theme.Key()] then
        edit("")
    elseif input.KeyCode == Enum.KeyCode.Escape then
        closeAll()
    end
end)
event.OnClientEvent:Connect(function(kind, value, extra)
    if kind == "notice" then
        local severity = if value:sub(1, 5) == "Done:"
            then "neutral"
            elseif value:sub(1, 8) == "Warning:" then "warning"
            else "error"
        notify(value, severity)
    elseif kind == "message" and windows[value] then
        windows[value]:Show(extra)
    elseif kind == "preferences" then
        Theme.Apply(ui, value)
    elseif kind == "closed" then
        closeAll()
        launcher.Visible = false
        data = nil
    elseif kind == "state" then
        local changed = not data or data.rank ~= value.rank
        if changed then
            closeAll()
            period = 2
        end
        data = value
        update(data)
        launcher.Visible = data.rank > 0
        if changed and data.rank > 0 then
            if preview and data.rank == 3 then
                preview = false
                commands()
                Theme:Show()
            else
                show("Menu")
            end
        end
    elseif kind == "window" and data then
        open(value, extra)
    elseif kind == "found" and data and data.rank == 3 and visible.Staff then
        found = { id = value, name = extra }
    end
end)
refresh()
task.delay(2, function()
    if not data then
        refresh()
    end
end)

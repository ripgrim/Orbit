local Prefs = require(script.Parent:WaitForChild("Preferences"))
local Utils = require(script.Parent:WaitForChild("WindowUtils"))
local Theme = {}
local values = table.clone(Prefs.defaults)
local open, focus, editing, draft
local function color(hex)
    return Color3.fromRGB(
        tonumber(hex:sub(1, 2), 16),
        tonumber(hex:sub(3, 4), 16),
        tonumber(hex:sub(5, 6), 16)
    )
end
function Theme.Apply(ui, nextValues)
    values = table.clone(nextValues)
    local t = ui.Theme
    for key, hex in pairs(values) do
        if key ~= "key" then
            t[key] = color(hex)
        end
    end
    t.Child = t.Window
    t.Popup = t.Window
    t.TitleBarActive = t.Header
    t.ResizeGrip = t.Button
    for _, key in ipairs({ "Button", "Frame", "Header" }) do
        t[key .. "Hovered"] = t[key]:Lerp(Color3.new(1, 1, 1), 0.20)
        t[key .. "Active"] = t[key]:Lerp(Color3.new(1, 1, 1), 0.32)
    end
end
function Theme.Key()
    return values.key
end
function Theme:Show()
    open, focus, editing = true, true, nil
end
function Theme:Hide()
    open, editing = false, nil
end
local function commit(ui)
    local hex = draft:gsub("^#", ""):upper()
    if not hex:match("^%x%x%x%x%x%x$") then
        return false
    end
    values[editing] = hex
    Theme.Apply(ui, values)
    editing = nil
    return true
end
function Theme:Draw(ui, app)
    if not open then
        return
    end
    if focus then
        local s = Utils.ScreenSize(ui)
        if s.X >= 1020 then
            ui:SetNextWindowPos(
                Vector2.new(math.floor(s.X / 2 + 145), math.max(0, math.floor(s.Y / 2 - 172)))
            )
        else
            ui:SetNextWindowPosCenter()
        end
        ui:SetNextWindowFocus()
        focus = false
    end
    local visible, closed =
        ui:Begin("Orbit Admin Theme###theme", { Size = Vector2.new(420, 440), Closable = true })
    if closed then
        self:Hide()
    end
    if visible then
        local width = math.max(112, math.floor((ui:GetContentRegionAvail().X - ui.Theme.SpacingX) / 2))
        if ui:Button("Save Theme", Vector2.new(width, 20)) then
            if editing and not commit(ui) then
                app.error("Enter six hexadecimal digits.")
            else
                app.save(values)
            end
        end
        ui:SameLine()
        if ui:Button("Reset Defaults", Vector2.new(width, 20)) then
            editing = nil
            local defaults = table.clone(Prefs.defaults)
            defaults.key = values.key
            Theme.Apply(ui, defaults)
        end
        ui:Spacing()
        for _, group in ipairs(Prefs.groups) do
            if ui:CollapsingHeader(group[1], true) then
                ui:Indent()
                for i = 2, #group do
                    local key, title = group[i][1], group[i][2]
                    local hex = values[key]
                    ui:PushID(key)
                    if ui:Button("##swatch" .. hex, { Size = Vector2.new(20, 20), Color = color(hex) }) then
                        editing, draft = key, hex
                    end
                    ui:SameLine()
                    if editing == key then
                        ui:SetNextItemWidth(90)
                        local text, _, enter = ui:InputText("##hex", draft, "RRGGBB")
                        draft = text
                        ui:SameLine()
                        if ui:Button("Apply") or enter then
                            if not commit(ui) then
                                app.error("Enter six hexadecimal digits.")
                            end
                        end
                        ui:SameLine()
                        if ui:Button("Cancel") then
                            editing = nil
                        end
                    elseif
                        ui:Selectable(
                            "#" .. hex .. " " .. title,
                            false,
                            { Width = math.max(80, ui:GetContentRegionAvail().X - 32) }
                        )
                    then
                        editing, draft = key, hex
                    end
                    ui:PopID()
                end
                ui:Unindent()
            end
        end
    end
    ui:End()
end
function Theme.DrawKeys(ui, app)
    ui:Text("Private command bar")
    local index = table.find(Prefs.keys, values.key)
    ui:SetNextItemWidth(160)
    local nextIndex, changed = ui:Combo("##shortcut", index, Prefs.keys)
    if changed then
        values.key = Prefs.keys[nextIndex]
    end
    ui:SameLine()
    if ui:Button("Save shortcut") then
        app.save(values)
    end
    ui:TextDisabled("Escape closes windows. Chat uses ;")
end
return Theme

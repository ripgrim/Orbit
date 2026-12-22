-- Only these fields can cross the network or be stored for a player.
local Prefs = {}
Prefs.groups = {
    { "Window", { "Window", "Background", "0F0F0F" }, { "Border", "Border", "3E3E47" } },
    { "Controls", { "Frame", "Frame", "22491D" }, { "Button", "Button", "3F6D24" }, {
        "Header",
        "Header",
        "2D581F",
    } },
    {
        "Text & Accents",
        { "Text", "Text", "E6E6E6" },
        { "TextDisabled", "Disabled Text", "808080" },
        { "ScrollbarGrab", "Scrollbar", "4F4F4F" },
    },
}
Prefs.keys = { "Semicolon", "Backquote", "LeftBracket", "RightBracket", "F2", "F3", "F4", "F6" }
Prefs.defaults = { key = "Semicolon" }
for _, group in ipairs(Prefs.groups) do
    for i = 2, #group do
        Prefs.defaults[group[i][1]] = group[i][3]
    end
end
function Prefs.validate(value)
    if type(value) ~= "table" or not table.find(Prefs.keys, value.key) then
        return nil
    end
    local clean = { key = value.key }
    for name in pairs(Prefs.defaults) do
        if name ~= "key" then
            local hex = value[name]
            if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x$") then
                return nil
            end
            clean[name] = hex:upper()
        end
    end
    return clean
end
return Prefs

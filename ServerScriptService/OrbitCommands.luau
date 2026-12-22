-- Every entry feeds both the command picker and server permission checks.
local Commands = {}
local list, index = {}, {}
local function add(name, rank, usage, help, run, group)
    local entry = { name = name, rank = rank, usage = usage, help = help, group = group == true }
    table.insert(list, entry)
    index[name] = { info = entry, run = run }
end
function Commands.catalog(rank)
    local allowed = {}
    for _, item in ipairs(list) do
        if item.rank <= rank then
            table.insert(allowed, item)
        end
    end
    return allowed
end
function Commands.find(name, rank)
    local action = index[name]
    if action and action.info.rank <= rank then
        return action
    end
end

-- Record changes per character so resets respect the host game's defaults.
local saved = {}
function Commands.clear(player)
    saved[player] = nil
end
local function change(player, object, key, value)
    local state = saved[player]
    if not state or state.character ~= player.Character then
        state = { character = player.Character }
        saved[player] = state
    end
    if value == nil then
        if state[key] == nil then
            return "No change to undo."
        end
        object[key] = state[key]
        state[key] = nil
    else
        if state[key] == nil then
            state[key] = object[key]
        end
        object[key] = value
    end
end
local function number(input, low, high)
    local n = tonumber(input)
    if n and n >= low and n <= high then
        return n
    end
end
local function humanoid(name, help, fn, usage, group)
    add(name, 2, usage or "player", help, function(_, p, arg)
        local h = p.Character and p.Character:FindFirstChild("Humanoid")
        if not h then
            return "Character unavailable."
        end
        return fn(h, p, arg)
    end, group)
end
humanoid("heal", "Restore health", function(h)
    h.Health = h.MaxHealth
end, nil, true)
humanoid("kill", "Reset a character", function(h)
    h.Health = 0
end)
humanoid("jump", "Jump once", function(h)
    h.Jump = true
end, nil, true)
humanoid("sit", "Sit down", function(h)
    h.Sit = true
end, nil, true)
humanoid("stand", "Stand up", function(h)
    h.Sit = false
end, nil, true)
humanoid("unequip", "Put away tools", function(h)
    h:UnequipTools()
end)
humanoid("health", "Set current health", function(h, _, arg)
    local n = number(arg, 1, h.MaxHealth)
    if not n then
        return "Enter health from 1 to " .. tostring(h.MaxHealth) .. "."
    end
    h.Health = n
end, "player amount")
for _, setting in ipairs({
    { "speed", "WalkSpeed", 0, 120, "walking speed" },
    { "power", "JumpPower", 0, 180, "jump power" },
    { "maxhealth", "MaxHealth", 1, 10000, "maximum health" },
}) do
    local name, key, low, high, title = table.unpack(setting)
    humanoid(name, "Set " .. title, function(h, p, arg)
        local n = number(arg, low, high)
        if not n then
            return "Enter a number from " .. low .. " to " .. high .. "."
        end
        return change(p, h, key, n)
    end, "player amount", true)
    humanoid("un" .. name, "Restore " .. title, function(h, p)
        return change(p, h, key, nil)
    end, nil, true)
end
local function root(p)
    return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end
local function move(p, to)
    local a, b = root(p), root(to)
    if not a or not b then
        return "Character unavailable."
    end
    if a == b then
        return "Choose another player."
    end
    a.CFrame = b.CFrame * CFrame.new(4, 1, 0)
end
add("goto", 1, "player", "Move beside a player", move)
add("bring", 1, "player", "Move a player to you", function(actor, p)
    return move(p, actor)
end, true)
add("freeze", 1, "player", "Hold a player in place", function(_, p)
    local r = root(p)
    if not r then
        return "Character unavailable."
    end
    return change(p, r, "Anchored", true)
end)
add("unfreeze", 1, "player", "Release a frozen player", function(_, p)
    local r = root(p)
    if not r then
        return "Character unavailable."
    end
    return change(p, r, "Anchored", nil)
end)

local light = game:GetService("Lighting")
add("time", 2, "hour", "Set server time (0 to 24)", function(_, _, arg)
    local n = number(arg, 0, 24)
    if not n then
        return "Enter an hour from 0 to 24."
    end
    light.ClockTime = n
end)
add("day", 2, "", "Set noon", function()
    light.ClockTime = 12
end)
add("night", 2, "", "Set midnight", function()
    light.ClockTime = 0
end)
add("warn", 1, "player reason", "Send a private warning")
add("kick", 1, "player [reason]", "Remove from this server")
add("ban", 1, "player duration reason", "Block access (30m, 2h, 7d or perm)")
add("unban", 2, "player", "Remove a game ban")
add("staff", 3, "player role", "Assign mod, admin or remove")
add("chat", 3, "on/off", "Toggle public chat commands")
-- Public utilities can only affect the caller. Orbit controls all privileged actions.
local function utility(name, level, description, aliases)
    add(name, level, "", description)
    local action = index[name]
    action.window = name
    action.info.aliases = aliases or {}
    for _, alias in ipairs(action.info.aliases) do
        index[alias] = action
    end
end
utility("cmds", 0, "Browse and search commands", { "commands", "cmdlist" })
utility("credits", 0, "Show project credits")
utility("info", 0, "Show version and usage", { "version" })
utility("keybinds", 0, "Change the private command shortcut")
utility("numplayers", 0, "Count online players", { "pnum", "playercount" })
utility("ping", 0, "Check the server connection")
utility("ranks", 0, "Show online ranks")
utility("theme", 0, "Edit personal UI colors")
utility("timedate", 0, "Show server date and time", { "date" })
utility("logs", 1, "Browse recent server commands")
utility("bans", 1, "Review active game bans")
for _, spec in ipairs({
    { "hint", "HintGUI", "h" },
    { "message", "MessageGUI", "m" },
    { "notify", "NotifyGUI", "n" },
    { "alert", "AlertGUI", "a" },
}) do
    local name, window, alias = table.unpack(spec)
    add(name, name == "alert" and 2 or 1, "player text", "Show a filtered " .. name)
    index[name].message = window
    index[name].info.aliases = { alias }
    index[alias] = index[name]
    add("server" .. name, 2, "text", "Show a filtered " .. name .. " to this server")
    index["server" .. name].message = window
end
return Commands

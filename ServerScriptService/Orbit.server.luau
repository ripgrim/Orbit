local OWNER = 0 -- Replace 0 with your numeric Vortex user ID.

assert(type(OWNER) == "number" and OWNER > 0 and OWNER <= 9007199254740991 and OWNER % 1 == 0,
    "[Orbit] Set OWNER on line 1 of ServerScriptService → Orbit to your numeric Vortex user ID.")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local Access = game:GetService("DataStoreService")
local Text = game:GetService("TextService")
for _, pair in ipairs({
    { script.Parent, "Orbit" },
    { script.Parent, "OrbitCommands" },
    {
        Shared,
        "OrbitEvent",
    },
}) do
    local count = 0
    for _, child in ipairs(pair[1]:GetChildren()) do
        if child.Name == pair[2] then
            count += 1
        end
    end
    if count ~= 1 then
        warn("[Orbit] Expected one " .. pair[2] .. ". Check installation.")
        return
    end
end
local event = Shared:WaitForChild("OrbitEvent")
local commands = require(script.Parent:WaitForChild("OrbitCommands"))
local uiRoot = Shared:WaitForChild("OrbitUI")
local prefs = require(uiRoot:WaitForChild("Preferences"))
local parser = require(uiRoot:WaitForChild("Parser"))
local names = { [0] = "Player", "Moderator", "Admin", "Owner" }
local function fresh()
    return { version = 1, revision = 0, staff = {}, bans = {}, chat = false }
end
local config, healthy = fresh(), false
local recent, connected, ready, requests = {}, {}, {}, {}
local function rank(id, c)
    if id == OWNER then
        return 3
    end
    if not c and not healthy then
        return 0
    end
    local row = (c or config).staff[tostring(id)]
    return row and row.rank or 0
end
local function banned(c, id)
    local b = c.bans[tostring(id)]
    if id ~= OWNER and b and (b.untilTime == 0 or b.untilTime > os.time()) then
        return b
    end
    return nil
end
local function tell(p, message)
    if connected[p] then
        event:FireClient(p, "notice", message)
    end
end
local function loadPreferences(p)
    local state = requests[p]
    if state.prefsLoading or state.prefsLoaded or os.clock() < (state.retryAt or 0) then
        return
    end
    state.prefsLoading = true
    task.spawn(function()
        local ok, value = pcall(function()
            return Access:GetDataStore("OrbitAppearance_v1"):GetAsync(tostring(p.UserId))
        end)
        state.prefsLoading = false
        if requests[p] ~= state then
            return
        end
        if not ok then
            state.retryAt = os.clock() + 30
            tell(p, "Appearance storage unavailable. Orbit will retry.")
            return
        end
        state.prefsLoaded = true
        event:FireClient(p, "preferences", prefs.validate(value) or prefs.defaults)
    end)
end
local function savePreferences(p, values)
    local state = requests[p]
    local clean = prefs.validate(values)
    if not clean then
        return "Invalid colors or shortcut."
    end
    if not state.prefsLoaded then
        return "Wait for appearance storage to connect."
    end
    if os.clock() < (state.nextSave or 0) then
        return "Wait a few seconds before saving again."
    end
    state.nextSave = os.clock() + 6
    local ok = pcall(function()
        Access:GetDataStore("OrbitAppearance_v1"):SetAsync(tostring(p.UserId), clean)
    end)
    if not ok then
        return "Could not save preferences. Try again."
    end
    return "Done: Preferences saved."
end
local function snapshot(p)
    if not ready[p] then
        return
    end
    local level = rank(p.UserId)
    if level == 0 and not (requests[p].public and config.chat and healthy) then
        event:FireClient(p, "closed")
        return
    end
    loadPreferences(p)
    local online = {}
    for _, player in ipairs(Players:GetPlayers()) do
        local r = rank(player.UserId)
        table.insert(online, { Name = player.Name, UserId = player.UserId, Level = r, Rank = names[r] })
    end
    if level == 0 then
        event:FireClient(
            p,
            "state",
            { rank = 0, role = "Player", catalog = commands.catalog(0), online = online }
        )
        return
    end
    local staff, bans = {}, {}
    for key, row in pairs(config.staff) do
        if tonumber(key) ~= OWNER then
            table.insert(staff, row)
        end
    end
    for key, row in pairs(config.bans) do
        if banned(config, tonumber(key)) then
            table.insert(bans, row)
        end
    end
    event:FireClient(p, "state", {
        online = online,
        revision = config.revision,
        rank = level,
        role = names[level],
        owner = OWNER,
        healthy = healthy,
        chat = config.chat,
        staff = staff,
        bans = bans,
        log = recent,
        catalog = commands.catalog(level),
    })
end
local function refreshPlayer(p)
    local ban = banned(config, p.UserId)
    if ban then
        p:Kick("Banned from this game. " .. ban.reason)
    else
        snapshot(p)
    end
end
local function refresh()
    -- A disconnect during a kick or a send must not stop future policy reads.
    for p in pairs(connected) do
        local ok, issue = pcall(refreshPlayer, p)
        if not ok then
            warn("[Orbit] Could not refresh player", issue)
        end
    end
end
local function valid(c)
    if
        type(c) ~= "table"
        or c.version ~= 1
        or type(c.revision) ~= "number"
        or type(c.staff) ~= "table"
        or type(c.bans) ~= "table"
        or type(c.chat) ~= "boolean"
    then
        return false
    end
    for id, row in pairs(c.staff) do
        if
            type(row) ~= "table"
            or (row.rank ~= 1 and row.rank ~= 2)
            or type(row.name) ~= "string"
            or tostring(row.id) ~= id
            or type(row.id) ~= "number"
        then
            return false
        end
    end
    for id, row in pairs(c.bans) do
        if
            type(row) ~= "table"
            or type(row.untilTime) ~= "number"
            or type(row.reason) ~= "string"
            or type(row.name) ~= "string"
            or tostring(row.id) ~= id
            or type(row.id) ~= "number"
        then
            return false
        end
    end
    return true
end
local function store()
    return Access:GetDataStore("OrbitAdmin_v1")
end
local function load()
    local ok, c = pcall(function()
        return store():GetAsync("policy")
    end)
    if ok and c == nil then
        c = fresh()
    end
    if not ok or not valid(c) then
        healthy = false
        warn("[Orbit] Storage unavailable. Only owner access is enabled.")
    elseif c.revision >= config.revision then
        config, healthy = c, true
    end
    refresh()
end
local function count(rows)
    local n = 0
    for _ in pairs(rows) do
        n += 1
    end
    return n
end
-- UpdateAsync rechecks the actor and target on every retry. Never grant locally before a commit.
local function commit(actor, cmd, target, value, reason)
    if not healthy then
        return "Storage unavailable. Try again shortly."
    end
    local failure
    local ok, result = pcall(function()
        return store():UpdateAsync("policy", function(old)
            failure = nil
            if old == nil then
                old = fresh()
            end
            if not valid(old) or old.revision < config.revision then
                return nil
            end
            local level = rank(actor.UserId, old)
            if
                not connected[actor]
                or not commands.find(cmd, level)
                or banned(old, actor.UserId)
                or (target and level <= rank(target.id, old))
            then
                failure = "Permission denied."
                return nil
            end
            local c = table.clone(old)
            c.staff = table.clone(old.staff)
            c.bans = table.clone(old.bans)
            for k, b in pairs(old.bans) do
                if b.untilTime ~= 0 and b.untilTime <= os.time() then
                    c.bans[k] = nil
                end
            end
            local key = target and tostring(target.id)
            if cmd == "chat" then
                c.chat = value
            elseif cmd == "staff" then
                if value > 0 and banned(c, target.id) then
                    failure = "Unban this player first."
                    return nil
                end
                if value > 0 and not c.staff[key] and count(c.staff) >= 64 then
                    failure = "Staff list full."
                    return nil
                end
                c.staff[key] = value > 0 and { id = target.id, name = target.name, rank = value } or nil
            elseif cmd == "ban" then
                if level < 2 and (value == 0 or value > 604800 or banned(c, target.id)) then
                    failure = "Moderators can issue new bans of up to 7 days."
                    return nil
                end
                if not c.bans[key] and count(c.bans) >= 200 then
                    failure = "Ban list full."
                    return nil
                end
                c.staff[key] = nil
                c.bans[key] = {
                    id = target.id,
                    name = target.name,
                    untilTime = value == 0 and 0 or os.time() + value,
                    reason = reason,
                }
            elseif cmd == "unban" then
                if not c.bans[key] then
                    failure = "No active ban."
                    return nil
                end
                c.bans[key] = nil
            end
            c.revision += 1
            return c
        end)
    end)
    if failure then
        return failure
    end
    if not ok or not valid(result) then
        return "Could not confirm save. Refresh and retry."
    end
    if result.revision >= config.revision then
        config, healthy = result, true
    end
    refresh()
end

local function resolve(actor, token, offline)
    if not token then
        return
    end
    token = token:lower()
    if token == "me" then
        return { id = actor.UserId, name = actor.Name, player = actor }
    end
    local id = tonumber(token:match("^%d+$") or "")
    if id and (id <= 0 or id > 9007199254740991) then
        return
    end
    local username = token:gsub("^@", "")
    for _, p in ipairs(Players:GetPlayers()) do
        if p.UserId == id or (not id and p.Name:lower() == username) then
            return { id = p.UserId, name = p.Name, player = p }
        end
    end
    if not offline or #username > 40 then
        return
    end
    if id then
        local known = config.staff[tostring(id)] or config.bans[tostring(id)]
        if known then
            return { id = id, name = known.name }
        end
    end
    local ok, name = pcall(function()
        if not id then
            id = Players:GetUserIdFromNameAsync(username)
        end
        return Players:GetNameFromUserIdAsync(id)
    end)
    if ok and type(id) == "number" and id > 0 and type(name) == "string" and name ~= "" then
        return { id = id, name = name }
    end
end
local function filtered(actor, text)
    if text == "" or #text > 120 then
        return
    end
    local ok, result = pcall(function()
        return Text:FilterStringAsync(text, actor.UserId):GetNonChatStringForBroadcastAsync()
    end)
    if ok and type(result) == "string" and result ~= "" then
        return result
    end
end
local function duration(arg)
    if arg == "perm" then
        return 0
    end
    local n, unit = arg:match("^(%d+)([mhd])$")
    if n then
        local seconds = tonumber(n) * ({ m = 60, h = 3600, d = 86400 })[unit]
        if seconds > 0 and seconds <= 31536000 then
            return seconds
        end
    end
end
local function canAct(actor, cmd, id)
    local level = rank(actor.UserId)
    return connected[actor]
        and commands.find(cmd, level)
        and (
            level > rank(id)
            or (
                actor.UserId == id
                and cmd ~= "kick"
                and cmd ~= "warn"
                and cmd ~= "ban"
                and cmd ~= "staff"
                and cmd ~= "unban"
            )
        )
end
local function sendMessage(actor, cmd, action, target, text)
    local request = requests[actor]
    if os.clock() < (request.nextMessage or 0) then
        return "Wait before sending another message."
    end
    request.nextMessage = os.clock() + 2
    local message = filtered(actor, text)
    if not message then
        return "Enter filterable text (120 bytes max)."
    end
    if not connected[actor] or not commands.find(cmd, rank(actor.UserId)) then
        return "Permission denied."
    end
    if target and (not connected[target.player] or not canAct(actor, cmd, target.id)) then
        return "Target unavailable."
    end
    local payload =
        { message = message, author = actor.Name, authorId = actor.UserId, authorRank = names[rank(
            actor.UserId
        )] }
    if target then
        event:FireClient(target.player, "message", action.message, payload)
    else
        event:FireAllClients("message", action.message, payload)
    end
end
local function run(actor, line)
    -- One command per request, even if a quoted message contains a prefix.
    local name, argv = parser.Parse(parser.Trim(line):gsub("^;", ""))
    local cmd = (name or ""):lower()
    local tail = table.concat(argv, " ")
    local action = commands.find(cmd, rank(actor.UserId))
    if not action then
        return "Unknown or restricted command."
    end
    cmd = action.info.name
    if action.window then
        if tail ~= "" then
            return "This command takes no arguments."
        end
        if rank(actor.UserId) == 0 then
            requests[actor].public = true
        end
        snapshot(actor)
        event:FireClient(actor, "window", action.window, os.date("%Y-%m-%d %H:%M:%S"))
        return
    end
    local usage = action.info.usage
    local target, err, label
    if usage:sub(1, 6) == "player" then
        local token, arg = tail:match("^(%S+)%s*(.*)$")
        if not token then
            return "Usage: " .. cmd .. " " .. usage
        end
        if usage == "player" and arg ~= "" then
            return "Choose one player."
        end
        if action.info.group and (token == "others" or token == "all") then
            local hits = 0
            for _, p in ipairs(Players:GetPlayers()) do
                if (p ~= actor or token == "all") and canAct(actor, cmd, p.UserId) then
                    local issue = action.run(actor, p, arg)
                    if not issue then
                        hits += 1
                    end
                end
            end
            if hits == 0 then
                return "No eligible players or invalid value."
            end
            label = tostring(hits) .. " players"
        else
            target = resolve(actor, token, cmd == "staff" or cmd == "ban" or cmd == "unban")
            if not target then
                return "Player not found. Use an exact username or ID."
            end
            if not canAct(actor, cmd, target.id) then
                return "You cannot target this player."
            end
            label = target.name
            if action.message then
                err = sendMessage(actor, cmd, action, target, arg)
            elseif cmd == "staff" then
                local level = ({ admin = 2, mod = 1, remove = 0 })[arg:lower()]
                if not level then
                    return "Choose admin, mod or remove."
                end
                err = commit(actor, cmd, target, level)
                label = label .. " / " .. names[level]
            elseif cmd == "ban" then
                local period, text = arg:match("^(%S+)%s+(.+)$")
                local seconds = period and duration(period)
                if not seconds then
                    return "Use a duration and reason, e.g. 2h Spamming."
                end
                local reason = filtered(actor, text)
                if not reason then
                    return "A filterable reason is required (120 bytes max)."
                end
                err = commit(actor, cmd, target, seconds, reason)
                label = label .. " / " .. period
            elseif cmd == "unban" then
                err = commit(actor, cmd, target)
            elseif cmd == "warn" or cmd == "kick" then
                local reason = cmd == "kick" and arg == "" and "Removed by staff." or filtered(actor, arg)
                if not reason then
                    return "Enter a filterable reason (120 bytes max)."
                end
                if not canAct(actor, cmd, target.id) or not connected[target.player] then
                    return "Action no longer available."
                end
                if cmd == "warn" then
                    tell(target.player, "Warning: " .. reason)
                else
                    target.player:Kick(reason)
                end
            else
                err = action.run(actor, target.player, arg)
            end
        end
    elseif action.message then
        label = "server"
        err = sendMessage(actor, cmd, action, nil, tail)
    elseif cmd == "chat" then
        if tail ~= "on" and tail ~= "off" then
            return "Use chat on or chat off."
        end
        label = tail
        err = commit(actor, cmd, nil, tail == "on")
    else
        if usage == "" and tail ~= "" then
            return "This command takes no arguments."
        end
        err = action.run(actor, nil, tail)
        label = tail
    end
    if err then
        return err
    end
    local summary = cmd .. "  " .. label
    table.insert(recent, 1, { who = actor.Name, what = summary, at = os.time() })
    if #recent > 30 then
        table.remove(recent)
    end
    return "Done: " .. summary
end
local function handle(p, op, line)
    if not connected[p] then
        return
    end
    local state = requests[p]
    if state.busy or os.clock() < state.nextAt then
        if rank(p.UserId) > 0 and os.clock() >= state.feedback then
            state.feedback = os.clock() + 1
            tell(p, "Please wait for the last action, then try again.")
        end
        return
    end
    state.nextAt = os.clock() + 0.15
    if op == "ready" then
        ready[p] = true
        snapshot(p)
        return
    end
    if rank(p.UserId) == 0 and not (config.chat and healthy) then
        return
    end
    if op ~= "save" and (type(line) ~= "string" or #line > 200 or line:find("%c")) then
        return
    end
    state.busy = true
    local ok, message = pcall(function()
        if op == "save" then
            return savePreferences(p, line)
        elseif op == "lookup" and rank(p.UserId) == 3 then
            local target = resolve(p, line, true)
            if not target then
                return "Account not found."
            end
            event:FireClient(p, "found", target.id, target.name)
        elseif op == "run" then
            return run(p, line)
        end
    end)
    state.busy = false
    if not ok then
        warn("[Orbit] Action error", message)
        message = "Action failed. Check server output."
    end
    if message then
        tell(p, message)
        snapshot(p)
    end
end
local function join(p)
    if connected[p] then
        return
    end
    connected[p] = true
    requests[p] = { nextAt = 0, feedback = 0 }
    local b = banned(config, p.UserId)
    if b then
        p:Kick("Banned from this game. " .. b.reason)
        return
    end
    local ok = pcall(function()
        p.Chatted:Connect(function(line)
            if config.chat and healthy and line:sub(1, 1) == ";" then
                handle(p, "run", line)
            end
        end)
    end)
    if not ok then
        warn("[Orbit] Chat unavailable. Use the private command bar.")
    end
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(p)
    connected[p], ready[p], requests[p] = nil, nil, nil
    commands.clear(p)
end)
for _, p in ipairs(Players:GetPlayers()) do
    join(p)
end
event.OnServerEvent:Connect(handle)
load()
print("[Orbit] Ready. Owner ID", OWNER, "Storage", healthy)
while true do
    task.wait(30)
    load()
end

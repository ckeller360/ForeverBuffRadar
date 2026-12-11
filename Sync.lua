
local FB = ForeverBuffs

FB.Sync = {
    elapsed = 0,
    lastRequest = 0,
    lastBroadcast = {},
    lastResponse = {},
    lastReceived = {},
    received = 0,
    sent = 0,
    available = false,
}

function FB:InitializeSync()
    local prefix = self.Config.syncPrefix

    if C_ChatInfo
        and C_ChatInfo.RegisterAddonMessagePrefix then

        local ok, result = pcall(
            C_ChatInfo.RegisterAddonMessagePrefix,
            prefix
        )

        self.Sync.available = ok and result ~= false

    elseif RegisterAddonMessagePrefix then

        local ok, result = pcall(
            RegisterAddonMessagePrefix,
            prefix
        )

        self.Sync.available = ok and result ~= false

    else
        self.Sync.available =
            type(SendAddonMessage) == "function"
    end
end

function FB:SendSyncMessage(message, channel, target)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled
        or not self.Sync.available then

        return false
    end

    if type(message) ~= "string"
        or string.len(message) > 200 then

        return false
    end

    local send

    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        send = C_ChatInfo.SendAddonMessage
    else
        send = SendAddonMessage
    end

    if not send then
        return false
    end

    local success, result = pcall(
        send,
        self.Config.syncPrefix,
        message,
        channel,
        target
    )

    if success and result ~= false then
        self.Sync.sent = self.Sync.sent + 1
        return true
    end

    return false
end

function FB:SendToNetwork(message)
    local sent = false

    if IsInGuild and IsInGuild() then
        if self:SendSyncMessage(message, "GUILD") then
            sent = true
        end
    end

    local inRaid = false
    local inParty = false

    if IsInRaid then
        inRaid = IsInRaid()
    elseif GetNumRaidMembers then
        inRaid = GetNumRaidMembers() > 0
    end

    if IsInGroup then
        inParty = IsInGroup()
    elseif GetNumPartyMembers then
        inParty = GetNumPartyMembers() > 0
    end

    if inRaid then
        if self:SendSyncMessage(message, "RAID") then
            sent = true
        end

    elseif inParty then
        if self:SendSyncMessage(message, "PARTY") then
            sent = true
        end
    end

    return sent
end

function FB:BuildTimerMessage(buffKey)
    local timer = self:GetTimer(buffKey)

    if not timer or not timer.lastDrop then
        return nil
    end

    return table.concat({
        "TIMER",
        tostring(self.Config.protocolVersion),
        buffKey,
        tostring(math.floor(timer.lastDrop)),
        self.faction or "Unknown",
    }, "|")
end

function FB:BroadcastTimer(buffKey)
    local now = self:GetCurrentTime()
    local last = self.Sync.lastBroadcast[buffKey]

    if last and now - last < 10 then
        return
    end

    local message = self:BuildTimerMessage(buffKey)

    if not message then
        return
    end

    if self:SendToNetwork(message) then
        self.Sync.lastBroadcast[buffKey] = now
    end
end

function FB:RequestSync(silent)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled then

        return
    end

    if not self.Sync.available then
        if not silent then
            self:Print("Addon communication unavailable.")
        end
        return
    end

    local now = self:GetCurrentTime()

    if now - self.Sync.lastRequest < 30 then
        if not silent then
            self:Print("Please wait before syncing again.")
        end
        return
    end

    local message = table.concat({
        "REQUEST",
        tostring(self.Config.protocolVersion),
        self.faction or "Unknown",
    }, "|")

    if self:SendToNetwork(message) then
        self.Sync.lastRequest = now

        if not silent then
            self:Print("Synchronization request sent.")
        end
    elseif not silent then
        self:Print("No available guild or group network.")
    end
end

function FB:HandleSyncMessage(
    prefix, message, channel, sender
)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled then

        return
    end

    if prefix ~= self.Config.syncPrefix then
        return
    end

    if channel ~= "GUILD"
        and channel ~= "PARTY"
        and channel ~= "RAID"
        and channel ~= "WHISPER" then

        return
    end

    if not sender
        or sender == self.player
        or type(message) ~= "string"
        or string.len(message) > 200 then

        return
    end

    local now = self:GetCurrentTime()
    local lastReceived = self.Sync.lastReceived[sender]

    if lastReceived and now - lastReceived < 1 then
        return
    end

    self.Sync.lastReceived[sender] = now

    local parts = {}

    for value in string.gmatch(message, "[^|]+") do
        parts[#parts + 1] = value
    end

    local command = parts[1]
    local version = tonumber(parts[2])

    if version ~= self.Config.protocolVersion then
        return
    end

    if command == "REQUEST" then
        if #parts ~= 3
            or parts[3] ~= self.faction then

            return
        end

        local last = self.Sync.lastResponse[sender]

        if last and now - last < 60 then
            return
        end

        self.Sync.lastResponse[sender] = now

        for _, buffKey in ipairs(self.BuffOrder) do
            local timerMessage =
                self:BuildTimerMessage(buffKey)

            if timerMessage then
                self:SendSyncMessage(
                    timerMessage,
                    "WHISPER",
                    sender
                )
            end
        end

    elseif command == "TIMER" then
        if #parts ~= 5 then
            return
        end

        local buffKey = parts[3]
        local timestamp = tonumber(parts[4])
        local faction = parts[5]

        if not self.Buffs[buffKey]
            or not timestamp
            or faction ~= self.faction then

            return
        end

        if timestamp ~= math.floor(timestamp)
            or timestamp > now
            or timestamp < now - 86400 then

            return
        end

        local accepted = self:RecordBuffDrop(
            buffKey,
            timestamp,
            "Sync: " .. sender
        )

        if accepted then
            self.Sync.received =
                self.Sync.received + 1
        end
    end
end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

pcall(function()
    frame:RegisterEvent("CHAT_MSG_ADDON")
end)

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        FB:InitializeSync()

    elseif event == "CHAT_MSG_ADDON" then
        FB:HandleSyncMessage(...)
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized
        or not FB.db.syncEnabled then

        return
    end

    FB.Sync.elapsed =
        FB.Sync.elapsed + (elapsed or 0)

    if FB.Sync.elapsed >= FB.Config.syncInterval then
        FB.Sync.elapsed = 0
        FB:RequestSync(true)
    end
end)

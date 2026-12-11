
local FB = ForeverBuffs

FB.Network = {
    channelName = "ForeverBuffsSync",
    channelID = nil,
    connected = false,
    elapsed = 0,
    sent = 0,
    received = 0,
    lastSent = 0,
    lastReceived = {},
    lastRequest = 0,
    retryInterval = 30,
    marker = "FB1:",
}

function FB:InitializeNetwork()
    if self.db.networkEnabled == nil then
        self.db.networkEnabled = false
    end

    if self.db.networkEnabled then
        self:JoinNetwork()
    end
end

function FB:JoinNetwork()
    if not self.db.enabled
        or not self.db.syncEnabled
        or not self.db.networkEnabled then

        return false
    end

    if not GetChannelName then
        return false
    end

    local id = GetChannelName(
        self.Network.channelName
    )

    if type(id) == "number" and id > 0 then
        self.Network.channelID = id
        self.Network.connected = true
        return true
    end

    if JoinTemporaryChannel then
        pcall(
            JoinTemporaryChannel,
            self.Network.channelName
        )

    elseif JoinChannelByName then
        pcall(
            JoinChannelByName,
            self.Network.channelName
        )
    end

    return false
end

function FB:LeaveNetwork()
    if LeaveChannelByName then
        pcall(
            LeaveChannelByName,
            self.Network.channelName
        )
    end

    self.Network.channelID = nil
    self.Network.connected = false
end

function FB:UpdateNetworkStatus()
    if not self.db.enabled
        or not self.db.syncEnabled
        or not self.db.networkEnabled then

        if self.Network.connected then
            self:LeaveNetwork()
        end

        return
    end

    if not GetChannelName then
        return
    end

    local id = GetChannelName(
        self.Network.channelName
    )

    if type(id) == "number" and id > 0 then
        self.Network.channelID = id
        self.Network.connected = true
    else
        self.Network.channelID = nil
        self.Network.connected = false

        self:JoinNetwork()
    end
end

function FB:SendNetworkMessage(message)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled
        or not self.db.networkEnabled
        or not self.Network.connected then

        return false
    end

    if not SendChatMessage then
        return false
    end

    if type(message) ~= "string"
        or string.len(message) > 180 then

        return false
    end

    local now = self:GetCurrentTime()

    if now - self.Network.lastSent < 10 then
        return false
    end

    local payload =
        self.Network.marker .. message

    local success = pcall(
        SendChatMessage,
        payload,
        "CHANNEL",
        nil,
        self.Network.channelID
    )

    if success then
        self.Network.lastSent = now

        self.Network.sent =
            self.Network.sent + 1

        return true
    end

    return false
end

function FB:BroadcastNetworkTimer(buffKey)
    local timer = self:GetTimer(buffKey)

    if not timer or timer.source ~= "Local" then
        return false
    end

    local message =
        self:BuildTimerMessage(buffKey)

    if not message then
        return false
    end

    return self:SendNetworkMessage(message)
end

function FB:HandleNetworkMessage(
    message, sender, channelID
)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled
        or not self.db.networkEnabled
        or not self.Network.connected then

        return
    end

    if tonumber(channelID)
        ~= self.Network.channelID then

        return
    end

    if type(message) ~= "string"
        or type(sender) ~= "string"
        or sender == self.player
        or string.len(message) > 200 then

        return
    end

    local marker = self.Network.marker

    if string.sub(
        message, 1, string.len(marker)
    ) ~= marker then

        return
    end

    local payload = string.sub(
        message, string.len(marker) + 1
    )

    local command, version, buffKey,
        timestamp, faction = string.match(
            payload,
            "^([^|]+)|(%d+)|([^|]+)|(%d+)|([^|]+)$"
        )

    if command ~= "TIMER"
        or tonumber(version)
            ~= self.Config.protocolVersion
        or not self.Buffs[buffKey]
        or faction ~= self.faction then

        return
    end

    timestamp = tonumber(timestamp)

    local now = self:GetCurrentTime()

    if not timestamp
        or timestamp > now
        or timestamp < now - 86400 then

        return
    end

    local last =
        self.Network.lastReceived[sender]

    if last and now - last < 10 then
        return
    end

    self.Network.lastReceived[sender] = now

    self.db.networkReports =
        self.db.networkReports or {}

    local reports = self.db.networkReports

    reports[#reports + 1] = {
        buff = buffKey,
        timestamp = timestamp,
        sender = sender,
        receivedAt = now,
        faction = faction,
        verified = false,
    }

    while #reports > 250 do
        table.remove(reports, 1)
    end

    self.Network.received =
        self.Network.received + 1

    if self.OnNetworkReport then
        self:OnNetworkReport(
            buffKey,
            timestamp,
            sender
        )
    end
end

function FB:ShowNetworkStatus()
    self:Print(
        "Realm network: "
        .. (self.Network.connected
            and "Channel joined"
            or "Disconnected")
    )

    self:Print(
        "Channel: " .. self.Network.channelName
    )

    self:Print(
        "Messages submitted: "
        .. self.Network.sent
    )

    self:Print(
        "Reports received: "
        .. self.Network.received
    )
end

local originalRecorded = FB.OnBuffRecorded

function FB:OnBuffRecorded(
    buffKey, timestamp, source
)
    if originalRecorded then
        originalRecorded(
            self, buffKey, timestamp, source
        )
    end

    if source == "Local" then
        self:BroadcastNetworkTimer(buffKey)
    end
end

SLASH_FOREVERBUFFSNETWORK1 = "/fbnetwork"

SlashCmdList["FOREVERBUFFSNETWORK"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "on" then
            FB.db.networkEnabled = true
            FB:JoinNetwork()

            FB:Print(
                "Experimental realm network enabled."
            )

        elseif msg == "off" then
            FB.db.networkEnabled = false
            FB:LeaveNetwork()

            FB:Print("Realm network disabled.")

        elseif msg == "status" then
            FB:ShowNetworkStatus()

        elseif msg == "broadcast" then
            if FB:BroadcastNetworkTimer("onyxia") then
                FB:Print("Timer submitted to channel.")
            else
                FB:Print(
                    "Unable to broadcast local timer."
                )
            end

        else
            FB:Print("/fbnetwork on")
            FB:Print("/fbnetwork off")
            FB:Print("/fbnetwork status")
            FB:Print("/fbnetwork broadcast")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

pcall(function()
    frame:RegisterEvent("CHAT_MSG_CHANNEL")
end)

frame:SetScript("OnEvent", function(self, event, ...)
    if not FB.initialized then
        return
    end

    if event == "PLAYER_LOGIN" then
        FB:InitializeNetwork()

    elseif event == "CHAT_MSG_CHANNEL" then
        local message, sender, language,
            channelString, target, flags,
            zoneChannelID, channelID = ...

        FB:HandleNetworkMessage(
            message,
            sender,
            channelID
        )
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized then
        return
    end

    FB.Network.elapsed =
        FB.Network.elapsed + (elapsed or 0)

    if FB.Network.elapsed
        >= FB.Network.retryInterval then

        FB.Network.elapsed = 0
        FB:UpdateNetworkStatus()
    end
end)

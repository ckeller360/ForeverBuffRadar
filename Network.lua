
local FB = ForeverBuffs

FB.Network = {
    channelName = "ForeverBuffsSync",
    channelID = nil,
    connected = false,
    elapsed = 0,
    sent = 0,
    received = 0,
    testsSent = 0,
    testsReceived = 0,
    lastSent = 0,
    lastReceived = {},
    lastRequest = 0,
    lastJoinAttempt = 0,
    joinAttempts = 0,
    retryInterval = 30,
    loginDelay = 5,
    readyAt = 0,
    marker = "FB1:",
    lastError = nil,
    debug = false,
}

function FB:InitializeNetwork()
    if self.db.networkEnabled == nil then
        self.db.networkEnabled = false
    end

    self.db.networkReports =
        self.db.networkReports or {}

    self.Network.readyAt =
        GetTime() + self.Network.loginDelay

    self:UpdateNetworkStatus()
end

function FB:NetworkDebug(message)
    if self.Network.debug then
        self:Print(
            "Network debug: "
            .. tostring(message)
        )
    end
end

function FB:UpdateNetworkStatus()
    local network = self.Network

    if not self.db.networkEnabled then
        network.connected = false
        network.channelID = nil
        return false
    end

    if type(GetChannelName) ~= "function" then
        network.lastError =
            "GetChannelName unavailable"

        network.connected = false
        network.channelID = nil

        return false
    end

    local success, channelID = pcall(
        GetChannelName,
        network.channelName
    )

    if success
        and type(channelID) == "number"
        and channelID > 0 then

        network.channelID = channelID
        network.connected = true

        return true
    end

    network.channelID = nil
    network.connected = false

    return false
end

function FB:JoinNetwork()
    local network = self.Network

    if not self.initialized
        or not self.db.networkEnabled then

        return false
    end

    if self:UpdateNetworkStatus() then
        return true
    end

    if GetTime() < network.readyAt then
        return false
    end

    network.lastJoinAttempt = GetTime()

    network.joinAttempts =
        network.joinAttempts + 1

    local success, result

    if type(JoinChannelByName) == "function" then
        success, result = pcall(
            JoinChannelByName,
            network.channelName
        )

    elseif type(JoinPermanentChannel)
        == "function" then

        success, result = pcall(
            JoinPermanentChannel,
            network.channelName
        )

    elseif type(JoinTemporaryChannel)
        == "function" then

        success, result = pcall(
            JoinTemporaryChannel,
            network.channelName
        )

    else
        network.lastError =
            "No supported channel join API"

        return false
    end

    if not success then
        network.lastError = tostring(result)

        self:NetworkDebug(
            network.lastError
        )

        return false
    end

    if self:UpdateNetworkStatus() then
        network.lastError = nil
        return true
    end

    network.lastError =
        "Waiting for channel confirmation"

    return false
end

function FB:LeaveNetwork()
    local network = self.Network

    if type(LeaveChannelByName)
        == "function" then

        pcall(
            LeaveChannelByName,
            network.channelName
        )
    end

    network.connected = false
    network.channelID = nil
    network.lastError = nil

    return true
end

-- Convert internal messages to a chat-safe format.

function FB:EncodeNetworkMessage(message)
    if type(message) ~= "string" then
        return nil
    end

    message = string.gsub(
        message,
        "|",
        ";"
    )

    if string.sub(
        message,
        1,
        #self.Network.marker
    ) ~= self.Network.marker then

        message =
            self.Network.marker .. message
    end

    return message
end

-- Preserve compatibility with existing modules.

function FB:DecodeNetworkMessage(message)
    if type(message) ~= "string" then
        return nil
    end

    return string.gsub(
        message,
        ";",
        "|"
    )
end

function FB:SendNetworkMessage(message)
    local network = self.Network

    if not self.initialized
        or not self.db.enabled
        or not self.db.networkEnabled
        or not self.db.syncEnabled then

        network.lastError =
            "Network or tracking disabled"

        return false
    end

    if not self:UpdateNetworkStatus() then
        network.lastError =
            "Network disconnected"

        return false
    end

    if type(message) ~= "string"
        or message == "" then

        return false
    end

    message =
        self:EncodeNetworkMessage(message)

    if not message or #message > 240 then
        network.lastError =
            "Invalid message length"

        return false
    end

    local now = GetTime()

    if network.sent > 0
        and now - network.lastSent < 10 then

        network.lastError =
            "Message rate limited"

        return false
    end

    if type(SendChatMessage)
        ~= "function" then

        network.lastError =
            "SendChatMessage unavailable"

        return false
    end

    self:NetworkDebug(
        "Sending: " .. message
    )

    local success, result = pcall(
        SendChatMessage,
        message,
        "CHANNEL",
        nil,
        network.channelID
    )

    if not success then
        network.lastError =
            tostring(result)

        return false
    end

    network.sent = network.sent + 1
    network.lastSent = now
    network.lastError = nil

    return true
end

function FB:BroadcastNetworkTimer(buffKey)
    if not self.db.networkEnabled then
        return false
    end

    local timer = self:GetTimer(buffKey)

    if not timer
        or not timer.lastDrop
        or timer.source ~= "Local" then

        return false
    end

    local message = table.concat({
        "TIMER",
        "1",
        buffKey,
        tostring(timer.lastDrop),
        self.faction or "Unknown",
    }, ";")

    return self:SendNetworkMessage(
        message
    )
end

local function SplitMessage(message)
    local fields = {}

    for field in string.gmatch(
        message,
        "([^|]+)"
    ) do
        fields[#fields + 1] = field
    end

    return fields
end

function FB:SendNetworkTest()
    local network = self.Network

    local message = table.concat({
        "TEST",
        "1",
        tostring(time()),
        self.faction or "Unknown",
    }, ";")

    if self:SendNetworkMessage(message) then
        network.testsSent =
            network.testsSent + 1

        self:Print(
            "Network test submitted."
        )

        self:Print(
            "Waiting for another player "
            .. "to confirm receipt."
        )

        return true
    end

    self:Print(
        "Network test failed: "
        .. tostring(
            network.lastError
            or "Network unavailable"
        )
    )

    return false
end

function FB:HandleNetworkMessage(
    message,
    sender,
    channelID
)
    local network = self.Network

    if not self.initialized
        or not self.db.enabled
        or not self.db.networkEnabled
        or not self.db.syncEnabled then

        return
    end

    if not self:UpdateNetworkStatus() then
        return
    end

    if tonumber(channelID)
        ~= network.channelID then

        return
    end

    if type(message) ~= "string"
        or type(sender) ~= "string"
        or #message > 255 then

        return
    end

    if string.sub(
        message,
        1,
        #network.marker
    ) ~= network.marker then

        return
    end

    message =
        self:DecodeNetworkMessage(message)

    local senderName =
        string.match(sender, "^[^-]+")
        or sender

    local playerName = UnitName("player")

    if playerName
        and string.lower(senderName)
        == string.lower(playerName) then

        self:NetworkDebug(
            "Own message returned by server."
        )

        return
    end

    local payload = string.sub(
        message,
        #network.marker + 1
    )

    local fields = SplitMessage(payload)

    local messageType = fields[1]
    local version = fields[2]

    if version ~= "1" then
        return
    end

    -- Test packets do not modify buff data.

    if messageType == "TEST" then
        if #fields ~= 4 then
            return
        end

        local timestamp =
            tonumber(fields[3])

        local faction = fields[4]

        if faction ~= self.faction then
            return
        end

        if not timestamp
            or math.abs(
                time() - timestamp
            ) > 120 then

            return
        end

        local key =
            string.lower(sender)
            .. ":TEST"

        local previous =
            network.lastReceived[key]

        if previous
            and GetTime() - previous < 10 then

            return
        end

        network.lastReceived[key] =
            GetTime()

        network.testsReceived =
            network.testsReceived + 1

        self:Print(
            "NETWORK TEST RECEIVED from "
            .. sender
        )

        return
    end

    if messageType ~= "TIMER"
        or #fields ~= 5 then

        return
    end

    local buffKey = fields[3]
    local timestamp = tonumber(fields[4])
    local faction = fields[5]

    if faction ~= self.faction then
        return
    end

    if not self:GetBuffConfig(buffKey) then
        return
    end

    local now = time()

    if not timestamp
        or timestamp > now
        or timestamp < now - 86400 then

        return
    end

    local key =
        string.lower(sender)
        .. ":TIMER"

    local previous =
        network.lastReceived[key]

    if previous
        and GetTime() - previous < 10 then

        return
    end

    network.lastReceived[key] =
        GetTime()

    network.received =
        network.received + 1

    self.db.networkReports =
        self.db.networkReports or {}

    local report = {
        buff = buffKey,
        timestamp = timestamp,
        sender = sender,
        receivedAt = now,
        faction = faction,
        verified = false,
    }

    table.insert(
        self.db.networkReports,
        report
    )

    while #self.db.networkReports > 250 do
        table.remove(
            self.db.networkReports,
            1
        )
    end

    if self.OnNetworkReport then
        self:OnNetworkReport(report)
    end

    self:NetworkDebug(
        "Timer report received from "
        .. sender
    )
end

function FB:ShowNetworkStatus()
    local network = self.Network

    self:UpdateNetworkStatus()

    local status

    if not self.db.networkEnabled then
        status = "Disabled"

    elseif network.connected then
        status = "Channel joined"

    else
        status = "Disconnected"
    end

    self:Print(
        "Realm network: " .. status
    )

    self:Print(
        "Channel: " .. network.channelName
    )

    self:Print(
        "Protocol: Chat-safe semicolon"
    )

    self:Print(
        "Channel ID: "
        .. tostring(
            network.channelID or "None"
        )
    )

    self:Print(
        "Join attempts: "
        .. network.joinAttempts
    )

    self:Print(
        "Messages submitted: "
        .. network.sent
    )

    self:Print(
        "Reports received: "
        .. network.received
    )

    self:Print(
        "Tests submitted: "
        .. network.testsSent
    )

    self:Print(
        "Tests received: "
        .. network.testsReceived
    )

    if network.lastError then
        self:Print(
            "Last issue: "
            .. network.lastError
        )
    end
end

-- Preserve integration with other modules.

local previousOnBuffRecorded =
    FB.OnBuffRecorded

function FB:OnBuffRecorded(
    buffKey,
    timestamp,
    source,
    ...
)
    if previousOnBuffRecorded then
        previousOnBuffRecorded(
            self,
            buffKey,
            timestamp,
            source,
            ...
        )
    end

    if source == "Local"
        and self.db.networkEnabled then

        self:BroadcastNetworkTimer(
            buffKey
        )
    end
end

SLASH_FOREVERBUFFSNETWORK1 =
    "/fbnetwork"

SlashCmdList["FOREVERBUFFSNETWORK"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        msg = string.match(
            msg,
            "^%s*(.-)%s*$"
        )

        if msg == "on" then
            FB.db.networkEnabled = true

            FB.Network.readyAt = GetTime()

            FB:JoinNetwork()

            FB:Print(
                "Experimental realm "
                .. "network enabled."
            )

        elseif msg == "off" then
            FB.db.networkEnabled = false

            FB:LeaveNetwork()

            FB:Print(
                "Realm network disabled."
            )

        elseif msg == "status" then
            FB:ShowNetworkStatus()

        elseif msg == "test" then
            FB:SendNetworkTest()

        elseif msg == "reconnect" then
            if not FB.db.networkEnabled then
                FB:Print(
                    "Enable the network first."
                )

                return
            end

            FB.Network.readyAt = GetTime()

            FB:JoinNetwork()

            FB:Print(
                "Connection check requested."
            )

        elseif msg == "debug" then
            FB.Network.debug =
                not FB.Network.debug

            FB:Print(
                "Network debug: "
                .. (
                    FB.Network.debug
                    and "Enabled"
                    or "Disabled"
                )
            )

        elseif msg == "broadcast" then
            if FB:BroadcastNetworkTimer(
                "onyxia"
            ) then

                FB:Print(
                    "Timer report submitted."
                )

            else
                FB:Print(
                    "No eligible local timer "
                    .. "or network unavailable."
                )
            end

        else
            FB:Print("/fbnetwork on")
            FB:Print("/fbnetwork off")
            FB:Print("/fbnetwork status")
            FB:Print("/fbnetwork test")
            FB:Print("/fbnetwork reconnect")
            FB:Print("/fbnetwork debug")
            FB:Print("/fbnetwork broadcast")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("CHAT_MSG_CHANNEL")
frame:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")

frame:SetScript(
    "OnEvent",
    function(self, event, ...)
        if not FB.initialized then
            return
        end

        if event == "PLAYER_LOGIN" then
            FB:InitializeNetwork()

        elseif event == "PLAYER_ENTERING_WORLD" then
            FB.Network.readyAt =
                GetTime() + 5

        elseif event == "CHAT_MSG_CHANNEL" then
            local message = select(1, ...)
            local sender = select(2, ...)
            local channelID = select(8, ...)

            -- Decode before passing messages
            -- to Broadcast.lua and other modules.

            if type(message) == "string"
                and string.sub(
                    message,
                    1,
                    #FB.Network.marker
                ) == FB.Network.marker then

                message =
                    FB:DecodeNetworkMessage(
                        message
                    )

                FB:HandleNetworkMessage(
                    message,
                    sender,
                    channelID
                )
            end

        elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
            FB:UpdateNetworkStatus()
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized
            or not FB.db.networkEnabled then

            return
        end

        local network = FB.Network

        network.elapsed =
            network.elapsed + elapsed

        if network.elapsed < 2 then
            return
        end

        network.elapsed = 0

        if GetTime() < network.readyAt then
            return
        end

        local wasConnected =
            network.connected

        local connected =
            FB:UpdateNetworkStatus()

        if connected then
            if not wasConnected then
                network.lastError = nil

                FB:Print(
                    "Realm network connected."
                )
            end

        elseif network.joinAttempts == 0
            or GetTime()
                - network.lastJoinAttempt
                >= network.retryInterval then

            FB:JoinNetwork()
        end

        for key, timestamp in pairs(
            network.lastReceived
        ) do
            if GetTime() - timestamp > 300 then
                network.lastReceived[key] = nil
            end
        end
    end
)


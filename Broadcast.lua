
local FB = ForeverBuffs

FB.Broadcast = {
    marker = "FB1:",
    version = 1,
    maximumAge = 90,
    duplicateWindow = 120,
    minimumSendInterval = 10,
    lastSent = {},
    lastReceived = {},
    recent = {},
    sent = 0,
    received = 0,
    elapsed = 0,
}

function FB:InitializeBroadcast()
    if self.db.broadcastEnabled == nil then
        self.db.broadcastEnabled = true
    end

    if self.db.incomingAlerts == nil then
        self.db.incomingAlerts = true
    end

    self.db.broadcastHistory =
        self.db.broadcastHistory or {}
end

function FB:CanBroadcast()
    return self.initialized
        and self.db.enabled
        and self.db.syncEnabled
        and self.db.broadcastEnabled
        and self.db.networkEnabled
        and self.Network
        and self.Network.connected
end

function FB:BuildIncomingMessage(
    buffKey, timestamp
)
    if not self.Buffs[buffKey] then
        return nil
    end

    return "INCOMING|"
        .. self.Broadcast.version
        .. "|" .. buffKey
        .. "|" .. tostring(timestamp)
        .. "|" .. self.faction
end

function FB:BroadcastIncomingDrop(buffKey)
    if not self:CanBroadcast() then
        return false
    end

    if not self:IsInBuffCity() then
        return false
    end

    if not self.Buffs[buffKey] then
        return false
    end

    local now = self:GetCurrentTime()

    local previous =
        self.Broadcast.lastSent[buffKey]

    if previous
        and now - previous
            < self.Broadcast.duplicateWindow then

        return false
    end

    local message =
        self:BuildIncomingMessage(
            buffKey, now
        )

    if not message then
        return false
    end

    if self:SendNetworkMessage(message) then
        self.Broadcast.lastSent[buffKey] = now

        self.Broadcast.sent =
            self.Broadcast.sent + 1

        return true
    end

    return false
end

function FB:SaveBroadcastHistory(
    buffKey, timestamp, sender
)
    self.db.broadcastHistory =
        self.db.broadcastHistory or {}

    local history =
        self.db.broadcastHistory

    history[#history + 1] = {
        buff = buffKey,
        timestamp = timestamp,
        sender = sender,
        faction = self.faction,
        receivedAt = self:GetCurrentTime(),
        verified = false,
    }

    while #history > 100 do
        table.remove(history, 1)
    end
end

function FB:ShowIncomingBroadcastAlert(
    buffKey, sender
)
    if not self.db.incomingAlerts then
        return
    end

    local buff = self.Buffs[buffKey]

    if not buff then
        return
    end

    local city =
        self:GetBuffCity(buffKey)
        or "Capital city"

    local message =
        "POSSIBLE INCOMING WORLD BUFF: "
        .. buff.buffName
        .. " - "
        .. city

    self:SendAlert(
        "broadcast_incoming_" .. buffKey,
        message,
        true
    )

    if self.db.chatAlerts then
        self:Print(
            "Reported by: " .. sender
        )

        self:Print(
            "Drop timing is not guaranteed."
        )
    end
end

function FB:HandleIncomingBroadcast(
    payload, sender
)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled
        or not self.db.networkEnabled
        or not self.db.broadcastEnabled then

        return false
    end

    if type(payload) ~= "string"
        or type(sender) ~= "string"
        or string.len(payload) > 180
        or string.len(sender) > 100 then

        return false
    end

    if string.lower(sender)
        == string.lower(self.player or "") then

        return false
    end

    local command, version, buffKey,
        timestamp, faction = string.match(
            payload,
            "^([^|]+)|(%d+)|([^|]+)|(%d+)|([^|]+)$"
        )

    if command ~= "INCOMING"
        or tonumber(version)
            ~= self.Broadcast.version
        or faction ~= self.faction
        or not self.Buffs[buffKey] then

        return false
    end

    timestamp = tonumber(timestamp)

    local now = self:GetCurrentTime()

    if not timestamp
        or timestamp > now + 5
        or timestamp <
            now - self.Broadcast.maximumAge then

        return false
    end

    local reporter = string.lower(sender)

    local lastReporter =
        self.Broadcast.lastReceived[reporter]

    if lastReporter
        and now - lastReporter
            < self.Broadcast.minimumSendInterval then

        return false
    end

    self.Broadcast.lastReceived[reporter] = now

    local recent =
        self.Broadcast.recent[buffKey]

    if recent
        and now - recent.receivedAt
            < self.Broadcast.duplicateWindow then

        if not recent.reporters[reporter] then
            recent.reporters[reporter] = true
            recent.count = recent.count + 1

            self:SaveBroadcastHistory(
                buffKey, timestamp, sender
            )
        end

        return false
    end

    self.Broadcast.recent[buffKey] = {
        timestamp = timestamp,
        receivedAt = now,
        expires = timestamp
            + self.Broadcast.maximumAge,
        sender = sender,
        reporters = {
            [reporter] = true,
        },
        count = 1,
        verified = false,
    }

    self.Broadcast.received =
        self.Broadcast.received + 1

    self:SaveBroadcastHistory(
        buffKey, timestamp, sender
    )

    self.Live.announcements[buffKey] = {
        timestamp = timestamp,
        expires = timestamp
            + self.Broadcast.maximumAge,
        verified = false,
        source = "Network",
    }

    self:ShowIncomingBroadcastAlert(
        buffKey, sender
    )

    if self.UpdateLiveDetection then
        self:UpdateLiveDetection()
    end

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:GetIncomingBroadcast(buffKey)
    local entry =
        self.Broadcast.recent[buffKey]

    if not entry then
        return nil
    end

    if entry.expires
        <= self:GetCurrentTime() then

        return nil
    end

    return entry
end

function FB:CleanupBroadcasts()
    local now = self:GetCurrentTime()

    for buffKey, entry in pairs(
        self.Broadcast.recent
    ) do
        if now - entry.receivedAt
            >= self.Broadcast.duplicateWindow then

            self.Broadcast.recent[buffKey] = nil
        end
    end

    for sender, timestamp in pairs(
        self.Broadcast.lastReceived
    ) do
        if now - timestamp > 300 then
            self.Broadcast.lastReceived[sender] = nil
        end
    end
end

local originalIncoming =
    FB.RecordIncomingDrop

function FB:RecordIncomingDrop(buffKey)
    if originalIncoming then
        originalIncoming(self, buffKey)
    end

    if not self.initialized
        or not self.db.enabled then

        return
    end

    local pending =
        self:GetPendingNPCDrop()

    if pending
        and pending.buff == buffKey
        and pending.verified == true then

        self:BroadcastIncomingDrop(buffKey)
    end
end

local originalNetworkHandler =
    FB.HandleNetworkMessage

function FB:HandleNetworkMessage(
    message, sender, channelID
)
    if type(message) == "string"
        and self.Network
        and self.Network.connected
        and tonumber(channelID)
            == self.Network.channelID then

        local marker =
            self.Broadcast.marker

        if string.sub(
            message, 1, string.len(marker)
        ) == marker then

            local payload = string.sub(
                message,
                string.len(marker) + 1
            )

            if string.sub(payload, 1, 9)
                == "INCOMING|" then

                self:HandleIncomingBroadcast(
                    payload, sender
                )

                return
            end
        end
    end

    if originalNetworkHandler then
        originalNetworkHandler(
            self,
            message,
            sender,
            channelID
        )
    end
end

function FB:ShowBroadcastStatus()
    self:Print(
        "Live broadcasts: "
        .. (
            self.db.broadcastEnabled
            and "Enabled"
            or "Disabled"
        )
    )

    self:Print(
        "Incoming alerts: "
        .. (
            self.db.incomingAlerts
            and "Enabled"
            or "Disabled"
        )
    )

    self:Print(
        "Network: "
        .. (
            self.Network.connected
            and "Channel joined"
            or "Disconnected"
        )
    )

    self:Print(
        "Broadcasts submitted: "
        .. self.Broadcast.sent
    )

    self:Print(
        "Incoming alerts received: "
        .. self.Broadcast.received
    )
end

function FB:TestBroadcastAlert()
    self:SendAlert(
        "broadcast_test",
        "TEST: Incoming world buff - "
        .. self:GetBuffCity("onyxia"),
        true
    )

    self:Print(
        "Local test only. Nothing was broadcast."
    )
end

SLASH_FOREVERBUFFSBROADCAST1 =
    "/fbbroadcast"

SlashCmdList["FOREVERBUFFSBROADCAST"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "on" then
            FB.db.broadcastEnabled = true
            FB:Print("Live broadcasts enabled.")

        elseif msg == "off" then
            FB.db.broadcastEnabled = false
            FB:Print("Live broadcasts disabled.")

        elseif msg == "alerts" then
            FB.db.incomingAlerts =
                not FB.db.incomingAlerts

            FB:Print(
                "Incoming alerts: "
                .. (
                    FB.db.incomingAlerts
                    and "Enabled"
                    or "Disabled"
                )
            )

        elseif msg == "status" then
            FB:ShowBroadcastStatus()

        elseif msg == "test" then
            FB:TestBroadcastAlert()

        else
            FB:Print("/fbbroadcast on")
            FB:Print("/fbbroadcast off")
            FB:Print("/fbbroadcast alerts")
            FB:Print("/fbbroadcast status")
            FB:Print("/fbbroadcast test")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:InitializeBroadcast()
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized then
        return
    end

    FB.Broadcast.elapsed =
        FB.Broadcast.elapsed + (elapsed or 0)

    if FB.Broadcast.elapsed >= 10 then
        FB.Broadcast.elapsed = 0
        FB:CleanupBroadcasts()
    end
end)


local FB = ForeverBuffs

FB.Network = {
    channelName = "ForeverBuffsSync",
    channelID = nil,
    connected = false,

    marker = "FB1:",
    version = 1,

    elapsed = 0,
    sent = 0,
    received = 0,
    rejected = 0,

    testsSent = 0,
    testsReceived = 0,

    lastSent = 0,
    lastReceived = 0,
    lastJoinAttempt = 0,

    joinAttempts = 0,
    retryInterval = 30,
    loginDelay = 5,
    sendInterval = 10,

    readyAt = 0,
    lastError = nil,
    debug = false,

    queue = {},
    reporters = {},
    maxQueue = 20,
    maxHistory = 250,
}

function FB:InitializeNetwork()
    if self.db.networkEnabled == nil then
        self.db.networkEnabled = true
    end

    self.db.networkReports =
        self.db.networkReports or {}

    self.Network.readyAt =
        self:GetCurrentTime()
        + self.Network.loginDelay
end

function FB:NetworkDebug(message)
    if self.Network.debug then
        self:Print(
            "[Network] " .. tostring(message)
        )
    end
end

function FB:UpdateNetworkStatus()
    local channelID

    if GetChannelName then
        channelID = GetChannelName(
            self.Network.channelName
        )
    end

    if type(channelID) == "number"
        and channelID > 0 then

        self.Network.channelID = channelID
        self.Network.connected = true
        self.Network.lastError = nil

    else
        self.Network.channelID = nil
        self.Network.connected = false
    end

    return self.Network.connected
end

function FB:JoinNetwork()
    if not self.initialized
        or not self.db.networkEnabled
        or not self.db.syncEnabled
        or not self.db.enabled then

        return false
    end

    if self:UpdateNetworkStatus() then
        return true
    end

    local now =
        self:GetCurrentTime()

    self.Network.lastJoinAttempt = now

    self.Network.joinAttempts =
        self.Network.joinAttempts + 1

    local join =
        JoinChannelByName
        or JoinPermanentChannel
        or JoinTemporaryChannel

    if not join then
        self.Network.lastError =
            "Channel join API unavailable."

        return false
    end

    local success, result = pcall(
        join,
        self.Network.channelName
    )

    if not success then
        self.Network.lastError =
            tostring(result)

        self:NetworkDebug(result)

        return false
    end

    self:UpdateNetworkStatus()

    return self.Network.connected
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
    self.Network.queue = {}

    self:UpdateUI()
end

function FB:CanQueueBroadcast()
    return self.initialized and self.db.enabled and self.db.syncEnabled
        and self.db.networkEnabled and self.db.broadcastEnabled ~= false
end

function FB:CanUseNetwork()
    return self.initialized
        and self.db.enabled
        and self.db.syncEnabled
        and self.db.networkEnabled
        and self.Network.connected
        and self.Network.channelID
end

function FB:EncodeNetworkMessage(message)
    if type(message) ~= "string" then
        return nil
    end

    if string.sub(message, 1, 4)
        == self.Network.marker then

        message = string.sub(message, 5)
    end

    message = string.gsub(
        message,
        "|",
        ";"
    )

    local encoded =
        self.Network.marker .. message

    if #encoded > 240 then
        return nil
    end

    return encoded
end

function FB:DecodeNetworkMessage(message)
    if type(message) ~= "string"
        or string.sub(message, 1, 4)
            ~= self.Network.marker then

        return nil
    end

    local payload =
        string.sub(message, 5)

    return string.gsub(
        payload,
        ";",
        "|"
    )
end

function FB:GetNetworkPriority(message)
    if string.sub(message, 1, 9)
        == "INCOMING|" then

        return 3

    elseif string.sub(message, 1, 6)
        == "TIMER|" or string.sub(message, 1, 5) == "AURA|" then

        return 2
    end

    return 1
end

function FB:TraceBuffNetwork(stage, detail)
    local n = self.Network
    n.buffTrace = n.buffTrace or {}
    n.buffTrace[stage] = (n.buffTrace[stage] or 0) + 1
    n.lastBuffTrace = stage .. ": " .. tostring(detail or "")
    self:NetworkDebug(n.lastBuffTrace)
end

function FB:TransmitNetworkMessage(message, dryRun)
    local isBuff = message:match("^AURA|") or message:match("^TIMER|") or message:match("^INCOMING|")
    local function fail(reason)
        if isBuff and not dryRun then self:TraceBuffNetwork("deferred", reason) end
        return false, reason
    end
    if not dryRun then self:UpdateNetworkStatus() end
    if not self:CanUseNetwork() then
        return fail("network unavailable")
    end

    local now =
        self:GetCurrentTime()

    if now - self.Network.lastSent
        < self.Network.sendInterval then

        return fail("rate limited")
    end

    local kind, stamp = message:match("^(%u+)|%d+|[^|]+|(%d+)|")
    if kind == "TIMER" or kind == "INCOMING" or kind == "AURA" then
        local age = stamp and now - tonumber(stamp) or math.huge
        if self.db.broadcastEnabled == false or age < -10
            or age > (kind == "INCOMING" and 90 or 120) then
            return fail("disabled or stale timestamp")
        end
    end
    local encoded =
        self:EncodeNetworkMessage(message)

    if not encoded then
        return fail("encoding failed")
    end

    if dryRun then return true, encoded end

    local send =
        SendChatMessage
        or (
            C_ChatInfo
            and C_ChatInfo.SendChatMessage
        )

    if not send then
        if isBuff then self:TraceBuffNetwork("deferred", "chat API unavailable") end
        self.Network.lastError =
            "Chat transmission API unavailable."

        return false
    end

    local success, result = pcall(
        send,
        encoded,
        "CHANNEL",
        nil,
        self.Network.channelID
    )

    if not success or result == false then
        if isBuff then self:TraceBuffNetwork("deferred", "chat API rejected submission") end
        self.Network.lastError =
            tostring(result)

        self:NetworkDebug(
            self.Network.lastError
        )

        return false
    end

    if isBuff then self:TraceBuffNetwork("submitted", message) end
    self.Network.lastSent = now

    self.Network.sent =
        self.Network.sent + 1

    self.Network.lastError = nil

    self:NetworkDebug(
        "Submitted: " .. encoded
    )

    return true
end

function FB:QueueNetworkMessage(message)
    if not self:CanQueueBroadcast()
        or type(message) ~= "string" then

        return false
    end

    local now =
        self:GetCurrentTime()

    local stamp = tonumber(message:match("^%u+|%d+|[^|]+|(%d+)|"))
    local priority =
        self:GetNetworkPriority(message)

    for _, entry in ipairs(
        self.Network.queue
    ) do
        if entry.message == message then
            return true
        end
    end

    if #self.Network.queue
        >= self.Network.maxQueue then

        return false
    end

    table.insert(
        self.Network.queue,
        {
            message = message,
            priority = priority,
            created = now,
            expires = (stamp or now) + 120,
        }
    )

    return true
end

function FB:SendNetworkMessage(message)
    -- Preserve the existing Broadcast.lua
    -- contract: true means submitted,
    -- not merely queued.

    return self:TransmitNetworkMessage(
        message
    )
end

function FB:ProcessNetworkQueue()
    if not self:CanQueueBroadcast() then
        self.Network.queue = {}
        return
    end
    local now =
        self:GetCurrentTime()

    for index = #self.Network.queue, 1, -1 do
        local entry =
            self.Network.queue[index]

        if now >= entry.expires then
            self:TraceBuffNetwork("expired", entry.message)
            table.remove(
                self.Network.queue,
                index
            )
        end
    end

    if not self:CanUseNetwork() then
        return
    end

    if now - self.Network.lastSent
        < self.Network.sendInterval then

        return
    end

    -- Give pending live announcements
    -- the first opportunity to transmit.

    if self.ProcessBroadcastQueue then
        self:ProcessBroadcastQueue()
    end

    if now - self.Network.lastSent
        < self.Network.sendInterval then

        return
    end

    local selectedIndex
    local selected

    for index, entry in ipairs(
        self.Network.queue
    ) do
        if not selected
            or entry.priority
                > selected.priority
            or (
                entry.priority
                    == selected.priority
                and entry.created
                    < selected.created
            ) then

            selected = entry
            selectedIndex = index
        end
    end

    if selected
        and self:TransmitNetworkMessage(
            selected.message
        ) then

        table.remove(
            self.Network.queue,
            selectedIndex
        )
    end
end

function FB:BroadcastNetworkTimer(
    buffKey,
    timestamp
)
    if (self.faction == "Alliance" and self.GetCommunityRule and self:GetCommunityRule(buffKey))
        or not self:CanQueueBroadcast()
        or self.db.broadcastEnabled == false
        or not self:IsBuffAvailable(buffKey) then

        return false
    end

    local timer =
        self:GetTimer(buffKey)

    if not timer
        or timer.source ~= "Local"
        or timer.identityVerified ~= true
        or timer.lastDrop ~= timestamp then

        return false
    end

    local now =
        self:GetCurrentTime()

    if type(timestamp) ~= "number"
        or timestamp > now + 10
        or now - timestamp > 120 then

        return false
    end

    local message =
        table.concat({
            "TIMER",
            tostring(self.Network.version),
            buffKey,
            tostring(timestamp),
            self.faction,
        }, "|")

    if self:TransmitNetworkMessage(
        message
    ) then

        return true
    end

    return self:QueueNetworkMessage(
        message
    )
end

function FB:NormalizeNetworkSender(sender)
    if type(sender) ~= "string" then
        return ""
    end

    sender = string.lower(sender)

    sender = string.gsub(
        sender,
        "%s+",
        ""
    )

    return sender
end

function FB:IsOwnNetworkMessage(sender)
    local own =
        self:NormalizeNetworkSender(
            UnitName("player") or ""
        )

    local other =
        self:NormalizeNetworkSender(
            sender
        )

    local shortName =
        string.match(
            other,
            "^([^%-]+)"
        )

    return own ~= ""
        and (
            other == own
            or shortName == own
        )
end

function FB:SaveNetworkReport(report)
    self.db.networkReports =
        self.db.networkReports or {}

    table.insert(
        self.db.networkReports,
        report
    )

    while #self.db.networkReports
        > self.Network.maxHistory do

        table.remove(
            self.db.networkReports,
            1
        )
    end
end

-- Fresh personal observations are not verified world drops.
function FB:BroadcastPersonalAura(buffKey, timestamp)
    self:TraceBuffNetwork("observed", buffKey)
    if not self:CanQueueBroadcast() or not self:IsBuffAvailable(buffKey) then
        self:TraceBuffNetwork("blocked", "broadcast settings or buff unavailable")
        return false
    end
    local message = table.concat({"AURA", tostring(self.Network.version), buffKey,
        tostring(math.floor(timestamp)), self.faction}, "|")
    local accepted = self:TransmitNetworkMessage(message)
    if not accepted then
        accepted = self:QueueNetworkMessage(message)
        self:TraceBuffNetwork(accepted and "queued" or "blocked", message)
    end
    self:NetworkDebug("Aura " .. buffKey .. (accepted and " accepted for transmission" or " not queued"))
    return accepted
end

function FB:HandlePersonalAuraReport(message, sender, dryRun)
    local version, key, stamp, faction = message:match("^AURA|(%d+)|([%w_]+)|(%d+)|(%a+)$")
    local now = self:GetCurrentTime()
    stamp = tonumber(stamp)
    if tonumber(version) ~= self.Network.version or faction ~= self.faction
        or not stamp or stamp > now + 10 or now - stamp > 120
        or not self:GetBuffConfig(key) or not self:IsBuffAvailable(key) then
        if not dryRun then
            self.Network.rejected = self.Network.rejected + 1
            self:TraceBuffNetwork("rejected", message)
        end
        return false
    end
    if dryRun then return true end
    self:TraceBuffNetwork("received", key .. " from " .. sender)
    self.Network.auraReports = self.Network.auraReports or {}
    local recent = self.Network.auraReports[key]
    if recent and now - recent < 60 then self:TraceBuffNetwork("duplicate", key); return true end
    self.Network.auraReports[key] = now
    self.Network.received = self.Network.received + 1
    self.Network.lastReceived = now
    local timer = self:GetTimer(key)
    if timer and timer.identityVerified and timer.lastDrop and math.abs(timer.lastDrop - stamp) <= 120 then self:TraceBuffNetwork("suppressed", "locally confirmed " .. key); return true end
    if self.db.reportedAlerts ~= false and self:AllowRemoteBuffAlert("confirmed") and self.SendAlert then
        local shown = self:SendAlert(self:GetBuffName(key) .. " received by " .. sender .. " (Player report)", "reported:" .. key)
        self:TraceBuffNetwork(shown and "alerted" or "suppressed", key)
    else self:TraceBuffNetwork("suppressed", "reported alerts disabled") end
    return true
end

function FB:HandleNetworkMessage(
    message,
    sender,
    channelID
)
    if not self:CanUseNetwork()
        or tonumber(channelID)
            ~= tonumber(
                self.Network.channelID
            ) then

        return false
    end

    if type(message) ~= "string"
        or type(sender) ~= "string"
        or sender == "" then

        return false
    end

    if self:IsOwnNetworkMessage(sender) then
        self:NetworkDebug(
            "Ignored own transmission."
        )

        return false
    end

    local now =
        self:GetCurrentTime()

    if message:sub(1, 5) == "MOTD|" then return self:HandleMOTD(message, sender) end
    if message == "MOTDREQ|1" then return self:HandleMOTDRequest(message, sender) end
    if message:sub(1, 5) == "AURA|" then return self:HandlePersonalAuraReport(message, sender) end

    if self.HandleCommunityHistoryMessage and self:HandleCommunityHistoryMessage(message, sender) then return true end
    if self.HandleCommunityMessage and self:HandleCommunityMessage(message, sender) then return true end

    local testVersion,
        testTimestamp,
        testFaction = string.match(
            message,
            "^TEST|(%d+)|(%d+)|(%a+)$"
        )

    if testVersion then
        testTimestamp =
            tonumber(testTimestamp)

        if tonumber(testVersion)
            ~= self.Network.version
            or testFaction ~= self.faction
            or not testTimestamp
            or testTimestamp > now + 10
            or now - testTimestamp > 120 then

            self.Network.rejected = self.Network.rejected + 1
            self:NetworkDebug("Test rejected: version, faction or timestamp invalid.")
            return false
        end

        self.Network.testsReceived =
            self.Network.testsReceived + 1

        self.Network.lastReceived = now

        self:Print(
            "NETWORK TEST RECEIVED from "
            .. sender
        )

        return true
    end

    local version,
        buffKey,
        timestamp,
        faction = string.match(
            message,
            "^TIMER|(%d+)|([%w_]+)|(%d+)|(%a+)$"
        )

    timestamp = tonumber(timestamp)

    if tonumber(version)
        ~= self.Network.version
        or faction ~= self.faction
        or not timestamp
        or timestamp > now + 10
        or now - timestamp > 120
        or not self:GetBuffConfig(buffKey)
        or not self:IsBuffAvailable(buffKey) then

        self.Network.rejected =
            self.Network.rejected + 1

        return false
    end

    timestamp = math.min(timestamp, now)

    local reporterKey =
        self:NormalizeNetworkSender(sender)
        .. ":" .. buffKey

    local previous =
        self.Network.reporters[reporterKey]

    if previous
        and now - previous < 120 then

        return false
    end

    self.Network.reporters[reporterKey] =
        now

    self.Network.received =
        self.Network.received + 1

    self.Network.lastReceived = now

    local report = {
        buff = buffKey,
        timestamp = timestamp,
        sender = sender,
        receivedAt = now,
        faction = faction,

        realm =
            self:GetRealmIdentity(),

        layer = "unknown",
        verified = false,
    }

    self:SaveNetworkReport(report)
    if self.RememberCommunityHistory then self:RememberCommunityHistory(buffKey, timestamp, sender) end

    if self.OnNetworkReport then
        self:OnNetworkReport(
            buffKey,
            timestamp,
            sender,
            faction
        )
    end

    -- Remote reports do not overwrite
    -- the primary locally confirmed timer.

    local timer =
        self:GetTimer(buffKey)

    local alreadyConfirmed =
        timer
        and timer.identityVerified == true
        and timer.lastDrop
        and math.abs(
            timer.lastDrop - timestamp
        ) <= 120

    if not alreadyConfirmed
        and self.db.reportedAlerts ~= false
        and self:AllowRemoteBuffAlert("confirmed")
        and self.SendAlert then

        self:SendAlert(
            self:GetBuffName(buffKey)
            .. " drop reported"
            .. ". (Player report)",

            "reported:" .. buffKey
        )
    end

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:CleanupNetworkReports()
    local now =
        self:GetCurrentTime()

    for key, timestamp in pairs(
        self.Network.reporters
    ) do
        if now - timestamp > 120 then
            self.Network.reporters[key] = nil
        end
    end
end

function FB:TestNetwork()
    if not self:CanUseNetwork() then
        self:Print(
            "Enable and connect to "
            .. "the network first."
        )

        return false
    end

    local message =
        table.concat({
            "TEST",
            tostring(self.Network.version),
            tostring(self:GetCurrentTime()),
            self.faction,
        }, "|")

    if self:TransmitNetworkMessage(
        message
    ) then

        self.Network.testsSent =
            self.Network.testsSent + 1

        self:Print(
            "Network test submitted. "
            .. "Another player must receive "
            .. "it to confirm delivery."
        )

        return true
    end

    self:Print(
        "Test not submitted. "
        .. "Wait 10 seconds and retry."
    )

    return false
end

function FB:TestBuffPipeline()
    self:UpdateNetworkStatus()
    local key
    for _, candidate in ipairs({"onyxia", "warchief", "stormwind"}) do
        if self:GetBuffConfig(candidate) and self:IsBuffAvailable(candidate) then key = candidate; break end
    end
    if not key then self:Print("Buff self-test: no supported buff key"); return false end
    local message = table.concat({"AURA", tostring(self.Network.version), key, tostring(math.floor(self:GetCurrentTime())), self.faction}, "|")
    local ok, encoded = self:TransmitNetworkMessage(message, true)
    if not ok then self:Print("Buff self-test blocked: " .. tostring(encoded)); return false end
    local passed = self:HandlePersonalAuraReport(self:DecodeNetworkMessage(encoded), "SelfTest", true)
    self:Print("Buff self-test: " .. (passed and "PASS" or "FAIL") .. " (local validation only; no message sent)")
    return passed
end

function FB:ShowNetworkStatus()
    self:UpdateNetworkStatus()

    self:Print(
        "----- Network Status -----"
    )

    self:Print(
        "Channel: "
        .. self.Network.channelName
    )

    self:Print(
        "Connected: "
        .. (
            self.Network.connected
            and "Yes"
            or "No"
        )
    )

    self:Print(
        "Channel ID: "
        .. tostring(
            self.Network.channelID
            or "None"
        )
    )

    self:Print(
        "Join attempts: "
        .. self.Network.joinAttempts
    )

    self:Print(
        "Submitted: "
        .. self.Network.sent
    )

    self:Print(
        "Received timer reports: "
        .. self.Network.received
    )

    self:Print(
        "Tests submitted: "
        .. self.Network.testsSent
    )

    self:Print(
        "Tests received: "
        .. self.Network.testsReceived
    )

    self:Print(
        "Queued messages: "
        .. #self.Network.queue
    )

    self:Print("Broadcast enabled: " .. tostring(self.db.broadcastEnabled ~= false))
    self:Print("Reported alerts enabled: " .. tostring(self.db.reportedAlerts ~= false))
    self:Print(
        "Clock tolerance: 10 seconds"
    )
    self:Print(
        "Rejected: "
        .. self.Network.rejected
    )

    for _, stage in ipairs({"observed", "blocked", "deferred", "queued", "submitted", "expired", "received", "rejected", "duplicate", "alerted", "suppressed"}) do
        self:Print("Buff " .. stage .. ": " .. tostring((self.Network.buffTrace or {})[stage] or 0))
    end
    self:Print("Last buff event: " .. tostring(self.Network.lastBuffTrace or "None"))
    if self.Network.lastError then
        self:Print(
            "Last error: "
            .. self.Network.lastError
        )
    end
end

local previousBuffRecorded =
    FB.OnBuffRecorded

function FB:OnBuffRecorded(
    buffKey,
    timestamp,
    source
)
    if previousBuffRecorded then
        previousBuffRecorded(
            self,
            buffKey,
            timestamp,
            source
        )
    end

    if source == "Local" then
        self:BroadcastNetworkTimer(
            buffKey,
            timestamp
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

        if msg == "on" then
            FB.db.networkEnabled = true
            FB:JoinNetwork()

            FB:Print(
                "Network enabled."
            )

        elseif msg == "off" then
            FB.db.networkEnabled = false
            FB:LeaveNetwork()

            FB:Print(
                "Network disabled."
            )

        elseif msg == "status" then
            FB:ShowNetworkStatus()

        elseif msg == "test" then
            FB:TestNetwork()

        elseif msg == "bufftest" then
            FB:TestBuffPipeline()

        elseif msg == "reconnect" then
            FB:LeaveNetwork()

            FB.Network.readyAt =
                FB:GetCurrentTime() + 5

            FB.Network.lastJoinAttempt = 0

            FB:Print(
                "Network reconnect scheduled."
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
            FB:Print(
                "Automatic broadcasting "
                .. "requires a locally "
                .. "validated buff event."
            )

        else
            FB:Print("/fbnetwork on")
            FB:Print("/fbnetwork off")
            FB:Print("/fbnetwork status")
            FB:Print("/fbnetwork test")
            FB:Print("/fbnetwork bufftest")
            FB:Print("/fbnetwork reconnect")
            FB:Print("/fbnetwork debug")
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
                FB:GetCurrentTime() + 5

            FB:UpdateNetworkStatus()

        elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
            FB:UpdateNetworkStatus()

        elseif event == "CHAT_MSG_CHANNEL" then
            local message, sender,
                _, _, _, _, _,
                channelID = ...

            FB:UpdateNetworkStatus()
            if not FB:CanUseNetwork()
                or tonumber(channelID)
                    ~= tonumber(
                        FB.Network.channelID
                    ) then

                return
            end

            local payload =
                FB:DecodeNetworkMessage(
                    message
                )

            if payload then
                FB:HandleNetworkMessage(
                    payload,
                    sender,
                    channelID
                )
            end
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        FB.Network.elapsed =
            FB.Network.elapsed + elapsed

        if FB.Network.elapsed < 1 then
            return
        end

        FB.Network.elapsed = 0

        if not FB.db.enabled
            or not FB.db.networkEnabled
            or not FB.db.syncEnabled then

            FB.Network.queue = {}
            if FB.CommunityTick then FB:CommunityTick() end
            if FB.RefreshCommunityPanel then FB:RefreshCommunityPanel() end
            return
        end

        local now =
            FB:GetCurrentTime()

        FB:UpdateNetworkStatus()

        if not FB.Network.connected
            and now >= FB.Network.readyAt
            and now - FB.Network.lastJoinAttempt
                >= FB.Network.retryInterval then

            FB:JoinNetwork()
        end

        FB:ProcessNetworkQueue()
        if FB.MOTDTick then FB:MOTDTick() end
        FB:CleanupNetworkReports()
        if FB.CommunityTick then FB:CommunityTick() end
        if FB.CommunityHistoryTick then FB:CommunityHistoryTick() end
        if FB.RefreshCommunityPanel then FB:RefreshCommunityPanel() end
    end
)


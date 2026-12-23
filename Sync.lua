
local FB = ForeverBuffs

FB.Sync = {
    elapsed = 0,
    lastRequest = 0,
    lastBroadcast = {},
    lastResponse = {},
    lastReceived = {},

    received = 0,
    sent = 0,
    rejected = 0,

    available = false,

    maxHistory = 250,
    maxAge = 86400,
    liveWindow = 120,
}

function FB:InitializeSync()
    self.db.syncReports =
        self.db.syncReports or {}

    local prefix =
        self.Config.syncPrefix

    local register =
        C_ChatInfo
        and C_ChatInfo.RegisterAddonMessagePrefix
        or RegisterAddonMessagePrefix

    if register then
        local success, result = pcall(
            register,
            prefix
        )

        self.Sync.available =
            success and result ~= false
    else
        self.Sync.available = false
    end
end

function FB:CanSync()
    return self.initialized
        and self.db.enabled
        and self.db.syncEnabled
        and self.Sync.available
end

function FB:GetSyncScope()
    return (
        self:GetRealmIdentity()
    ) .. ":" .. (
        self.faction or "Unknown"
    )
end

function FB:GetSyncStorage()
    self.db.syncReports =
        self.db.syncReports or {}

    local scope =
        self:GetSyncScope()

    self.db.syncReports[scope] =
        self.db.syncReports[scope]
        or {}

    return self.db.syncReports[scope]
end

function FB:NormalizeSyncSender(sender)
    if type(sender) ~= "string" then
        return ""
    end

    sender = string.lower(sender)

    return string.gsub(
        sender,
        "%s+",
        ""
    )
end

function FB:IsOwnSyncMessage(sender)
    local own =
        self:NormalizeSyncSender(
            UnitName("player") or ""
        )

    local other =
        self:NormalizeSyncSender(sender)

    local shortName =
        string.match(
            other,
            "^([^%-]+)"
        )

    return own ~= ""
        and (
            own == other
            or own == shortName
        )
end

function FB:SendSyncMessage(
    message,
    channel,
    target
)
    if not self:CanSync() then
        return false
    end

    if type(message) ~= "string"
        or #message > 200 then

        return false
    end

    local send =
        C_ChatInfo
        and C_ChatInfo.SendAddonMessage
        or SendAddonMessage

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

    if not success or result == false then
        return false
    end

    if type(result) == "number"
        and Enum
        and Enum.SendAddonMessageResult
        and Enum.SendAddonMessageResult.Success
            ~= nil
        and result ~=
            Enum.SendAddonMessageResult.Success then

        return false
    end

    self.Sync.sent =
        self.Sync.sent + 1

    return true
end

function FB:SendToNetwork(message)
    local sent = false

    if IsInGuild and IsInGuild() then
        if self:SendSyncMessage(
            message,
            "GUILD"
        ) then
            sent = true
        end
    end

    local inRaid = false
    local inParty = false

    if IsInRaid then
        inRaid = IsInRaid()

    elseif GetNumRaidMembers then
        inRaid =
            GetNumRaidMembers() > 0
    end

    if IsInGroup then
        inParty = IsInGroup()

    elseif GetNumPartyMembers then
        inParty =
            GetNumPartyMembers() > 0
    end

    if inRaid then
        if self:SendSyncMessage(
            message,
            "RAID"
        ) then
            sent = true
        end

    elseif inParty then
        if self:SendSyncMessage(
            message,
            "PARTY"
        ) then
            sent = true
        end
    end

    return sent
end

function FB:BuildTimerMessage(buffKey)
    if self.faction == "Alliance" and self.GetCommunityRule and self:GetCommunityRule(buffKey) then return nil end

    if not self:IsBuffAvailable(buffKey) then
        return nil
    end

    local timer =
        self:GetTimer(buffKey)

    if not timer
        or timer.source ~= "Local"
        or timer.identityVerified ~= true
        or type(timer.lastDrop) ~= "number" then

        return nil
    end

    local now =
        self:GetCurrentTime()

    if timer.lastDrop > now
        or now - timer.lastDrop
            > self.Sync.maxAge then

        return nil
    end

    return table.concat({
        "TIMER",

        tostring(
            self.Config.protocolVersion
        ),

        buffKey,

        tostring(
            math.floor(timer.lastDrop)
        ),

        self.faction,
    }, "|")
end

function FB:BroadcastTimer(buffKey)
    if not self:CanSync()
        or self.db.broadcastEnabled == false then

        return false
    end

    local now =
        self:GetCurrentTime()

    local previous =
        self.Sync.lastBroadcast[buffKey]

    if previous
        and now - previous < 10 then

        return false
    end

    local message =
        self:BuildTimerMessage(buffKey)

    if not message then
        return false
    end

    if self:SendToNetwork(message) then
        self.Sync.lastBroadcast[buffKey] =
            now

        return true
    end

    return false
end

function FB:RequestSync(silent)
    if not self:CanSync() then
        if not silent then
            self:Print(
                "Addon synchronization unavailable."
            )
        end

        return false
    end

    local now =
        self:GetCurrentTime()

    if now - self.Sync.lastRequest < 30 then
        if not silent then
            self:Print(
                "Please wait before syncing again."
            )
        end

        return false
    end

    self.Sync.lastRequest = now

    local message =
        table.concat({
            "REQUEST",

            tostring(
                self.Config.protocolVersion
            ),

            self.faction,
        }, "|")

    if self:SendToNetwork(message) then
        if not silent then
            self:Print(
                "Synchronization request submitted."
            )
        end

        return true
    end

    if not silent then
        self:Print(
            "No available guild or group network."
        )
    end

    return false
end

function FB:SaveSyncReport(
    buffKey,
    timestamp,
    sender,
    channel
)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled
        or not self:GetBuffConfig(buffKey)
        or not self:IsBuffAvailable(buffKey) then

        return false
    end

    local now =
        self:GetCurrentTime()

    timestamp = tonumber(timestamp)

    if not timestamp
        or timestamp ~= math.floor(timestamp)
        or timestamp > now + 10
        or now - timestamp > self.Sync.maxAge then

        return false
    end

    timestamp = math.min(timestamp, now)

    local normalized =
        self:NormalizeSyncSender(sender)

    if normalized == ""
        or self:IsOwnSyncMessage(sender) then

        return false
    end

    local storage =
        self:GetSyncStorage()

    for index = #storage, 1, -1 do
        local report =
            storage[index]

        if report.buff == buffKey
            and report.normalizedSender
                == normalized
            and math.abs(
                report.timestamp - timestamp
            ) <= 60 then

            return false
        end
    end

    local report = {
        buff = buffKey,
        timestamp = timestamp,
        sender = sender,

        normalizedSender =
            normalized,

        channel = channel,
        receivedAt = now,
        faction = self.faction,

        realm =
            self:GetRealmIdentity(),

        verified = false,
        identityVerified = false,
        layer = "unknown",
    }

    table.insert(storage, report)
    if self.RememberCommunityHistory then self:RememberCommunityHistory(buffKey, timestamp, sender) end

    while #storage > self.Sync.maxHistory do
        table.remove(storage, 1)
    end

    self.Sync.received =
        self.Sync.received + 1

    local timer =
        self:GetTimer(buffKey)

    local alreadyConfirmed =
        timer
        and timer.identityVerified == true
        and timer.lastDrop
        and timer.lastDrop >= timestamp - 120

    -- Historical reports are stored silently.
    -- Only recent reports can trigger alerts.

    if now - timestamp <= self.Sync.liveWindow
        and not alreadyConfirmed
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

function FB:GetLatestSyncReport(buffKey)
    if not self.initialized then
        return nil
    end

    local now =
        self:GetCurrentTime()

    local latest

    for _, report in ipairs(
        self:GetSyncStorage()
    ) do
        if report.buff == buffKey
            and type(report.timestamp) == "number"
            and report.timestamp <= now
            and now - report.timestamp
                <= self.Sync.maxAge then

            if not latest
                or report.timestamp
                    > latest.timestamp then

                latest = report
            end
        end
    end

    return latest
end

function FB:GetLatestRemoteReport(buffKey)
    local latest =
        self:GetLatestSyncReport(buffKey)

    local now =
        self:GetCurrentTime()

    -- Include reports from the faction-wide
    -- communication channel.

    for _, report in ipairs(
        self.db.networkReports or {}
    ) do
        if report.buff == buffKey
            and report.faction == self.faction
            and report.realm == self:GetRealmIdentity()
            and type(report.timestamp) == "number"
            and report.timestamp <= now
            and now - report.timestamp
                <= self.Sync.maxAge then

            if not latest
                or report.timestamp
                    > latest.timestamp then

                latest = report
            end
        end
    end

    return latest
end

function FB:GetReportedCooldownRemaining(
    buffKey
)
    local report =
        self:GetLatestRemoteReport(buffKey)

    local cooldown =
        self:GetCooldown(buffKey)

    if not report
        or type(cooldown) ~= "number"
        or cooldown <= 0 then

        return nil
    end

    return math.max(
        0,

        report.timestamp
            + cooldown
            - self:GetCurrentTime()
    )
end

function FB:HandleSyncMessage(
    prefix,
    message,
    channel,
    sender
)
    if not self:CanSync()
        or prefix ~= self.Config.syncPrefix then

        return false
    end

    if channel ~= "GUILD"
        and channel ~= "PARTY"
        and channel ~= "RAID"
        and channel ~= "WHISPER" then

        return false
    end

    if type(message) ~= "string"
        or #message > 200
        or type(sender) ~= "string"
        or sender == ""
        or self:IsOwnSyncMessage(sender) then

        return false
    end

    local now =
        self:GetCurrentTime()

    local normalized =
        self:NormalizeSyncSender(sender)

    local requestVersion,
        requestFaction = string.match(
            message,
            "^REQUEST|(%d+)|(%a+)$"
        )

    if requestVersion then
        if tonumber(requestVersion)
            ~= self.Config.protocolVersion
            or requestFaction ~= self.faction
            or self.db.broadcastEnabled == false then

            return false
        end

        if channel == "WHISPER" then
            return false
        end

        local previous =
            self.Sync.lastResponse[
                normalized
            ]

        if previous
            and now - previous < 60 then

            return false
        end

        self.Sync.lastResponse[
            normalized
        ] = now

        for _, buffKey in ipairs(
            self:GetAvailableBuffs()
        ) do
            local response =
                self:BuildTimerMessage(
                    buffKey
                )

            if response then
                self:SendSyncMessage(
                    response,
                    "WHISPER",
                    sender
                )
            end
        end

        return true
    end

    local version,
        buffKey,
        timestamp,
        faction = string.match(
            message,
            "^TIMER|(%d+)|([%w_]+)|(%d+)|(%a+)$"
        )

    if tonumber(version)
        ~= self.Config.protocolVersion
        or faction ~= self.faction
        or not buffKey
        or not self:IsBuffAvailable(buffKey) then

        self.Sync.rejected =
            self.Sync.rejected + 1

        return false
    end

    local key =
        normalized .. ":" .. buffKey

    local previous =
        self.Sync.lastReceived[key]

    if previous
        and now - previous < 2 then

        return false
    end

    self.Sync.lastReceived[key] = now

    return self:SaveSyncReport(
        buffKey,
        timestamp,
        sender,
        channel
    )
end

function FB:CleanupSync()
    local now =
        self:GetCurrentTime()

    for key, timestamp in pairs(
        self.Sync.lastReceived
    ) do
        if now - timestamp > 120 then
            self.Sync.lastReceived[key] =
                nil
        end
    end

    for key, timestamp in pairs(
        self.Sync.lastResponse
    ) do
        if now - timestamp > 120 then
            self.Sync.lastResponse[key] =
                nil
        end
    end

    local storage =
        self:GetSyncStorage()

    for index = #storage, 1, -1 do
        local report =
            storage[index]

        if type(report.timestamp) ~= "number"
            or report.timestamp > now + 10
            or now - report.timestamp
                > self.Sync.maxAge then

            table.remove(
                storage,
                index
            )
        end
    end
end

function FB:ShowSyncStatus()
    self:Print(
        "----- Synchronization Status -----"
    )

    self:Print(
        "Addon communication: "
        .. (
            self.Sync.available
            and "Available"
            or "Unavailable"
        )
    )

    self:Print(
        "Synchronization: "
        .. (
            self.db.syncEnabled
            and "Enabled"
            or "Disabled"
        )
    )

    self:Print(
        "Storage scope: "
        .. self:GetSyncScope()
    )

    self:Print(
        "Messages submitted: "
        .. self.Sync.sent
    )

    self:Print(
        "Reports received: "
        .. self.Sync.received
    )

    self:Print(
        "Messages rejected: "
        .. self.Sync.rejected
    )

    self:Print(
        "Saved sync reports: "
        .. #self:GetSyncStorage()
    )

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        local report =
            self:GetLatestRemoteReport(
                buffKey
            )

        if report then
            self:Print(
                self:GetBuffName(buffKey)
                .. ": Last reported "
                .. date(
                    "%m/%d %H:%M:%S",
                    report.timestamp
                )
                .. " by "
                .. tostring(report.sender)
                .. " (Unverified)"
            )

            local remaining =
                self:GetReportedCooldownRemaining(
                    buffKey
                )

            if remaining then
                self:Print(
                    "Reported cooldown estimate: "
                    .. self:FormatTime(
                        remaining
                    )
                )
            end
        else
            self:Print(
                self:GetBuffName(buffKey)
                .. ": No remote reports"
            )
        end
    end
end

function FB:ShowSyncHistory(limit)
    limit =
        tonumber(limit) or 10

    limit = math.max(
        1,
        math.min(
            50,
            math.floor(limit)
        )
    )

    local storage =
        self:GetSyncStorage()

    self:Print(
        "----- Synchronization History -----"
    )

    local count = 0

    for index = #storage, 1, -1 do
        local report =
            storage[index]

        self:Print(
            date(
                "%m/%d %H:%M:%S",
                report.timestamp
            )
            .. " | "
            .. self:GetBuffName(
                report.buff
            )
            .. " | "
            .. tostring(report.sender)
            .. " | "
            .. tostring(report.channel)
            .. " | Unverified"
        )

        count = count + 1

        if count >= limit then
            break
        end
    end

    if count == 0 then
        self:Print(
            "No synchronization reports saved."
        )
    end
end

SLASH_FOREVERBUFFSSYNC1 = "/fbsync"

SlashCmdList["FOREVERBUFFSSYNC"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        local command, argument =
            string.match(
                msg,
                "^(%S*)%s*(.-)$"
            )

        if command == "on" then
            FB.db.syncEnabled = true

            FB:Print(
                "Synchronization enabled."
            )

        elseif command == "off" then
            FB.db.syncEnabled = false

            if FB.Network then
                FB.Network.queue = {}
            end

            if FB.Broadcast then
                FB.Broadcast.queue = {}
            end

            FB:Print(
                "Synchronization disabled."
            )

        elseif command == "status" then
            FB:ShowSyncStatus()

        elseif command == "history" then
            FB:ShowSyncHistory(argument)

        elseif command == "request"
            or command == "" then

            FB:RequestSync()

        elseif command == "clear"
            and argument == "confirm" then

            FB.db.syncReports[
                FB:GetSyncScope()
            ] = {}

            FB:Print(
                "Current scope sync history cleared."
            )

        else
            FB:Print("/fbsync on")
            FB:Print("/fbsync off")
            FB:Print("/fbsync status")
            FB:Print("/fbsync request")
            FB:Print("/fbsync history 10")
            FB:Print("/fbsync clear confirm")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

pcall(function()
    frame:RegisterEvent("CHAT_MSG_ADDON")
end)

frame:SetScript(
    "OnEvent",
    function(self, event, ...)
        if not FB.initialized then
            return
        end

        if event == "PLAYER_LOGIN" then
            FB:InitializeSync()

        elseif event == "CHAT_MSG_ADDON" then
            FB:HandleSyncMessage(...)
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized
            or not FB.db.enabled
            or not FB.db.syncEnabled then

            return
        end

        FB.Sync.elapsed =
            FB.Sync.elapsed + elapsed

        if FB.Sync.elapsed >= (
            FB.Config.syncInterval or 60
        ) then
            FB.Sync.elapsed = 0

            FB:CleanupSync()
            FB:RequestSync(true)
        end
    end
)

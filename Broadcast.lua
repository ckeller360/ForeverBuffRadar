
local FB = ForeverBuffs

FB.Broadcast = {
    marker = "FB1:",
    version = 1,
    maxAge = 90,
    duplicateWindow = 120,
    minSendInterval = 10,
    maxHistory = 250,

    recent = {},
    reporters = {},
    queue = {},

    sent = 0,
    received = 0,
    rejected = 0,
    duplicates = 0,

    lastSent = 0,
    elapsed = 0,
}

function FB:InitializeBroadcast()
    self.db.broadcastHistory =
        self.db.broadcastHistory or {}

    if self.db.broadcastEnabled == nil then
        self.db.broadcastEnabled = true
    end

    if self.db.incomingAlerts == nil then
        self.db.incomingAlerts = true
    end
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

function FB:SaveBroadcastHistory(entry)
    self.db.broadcastHistory =
        self.db.broadcastHistory or {}

    table.insert(
        self.db.broadcastHistory,
        entry
    )

    while #self.db.broadcastHistory
        > self.Broadcast.maxHistory do

        table.remove(
            self.db.broadcastHistory,
            1
        )
    end
end

function FB:BuildIncomingMessage(
    buffKey,
    timestamp
)
    return table.concat({
        "INCOMING",
        tostring(self.Broadcast.version),
        buffKey,
        tostring(timestamp),
        self.faction,
    }, "|")
end

function FB:QueueIncomingBroadcast(
    buffKey,
    timestamp
)
    if not self:CanBroadcast() then
        return false
    end

    local existing =
        self.Broadcast.queue[buffKey]

    if existing
        and math.abs(
            existing.timestamp - timestamp
        ) <= self.Broadcast.duplicateWindow then

        return false
    end

    self.Broadcast.queue[buffKey] = {
        buffKey = buffKey,
        timestamp = timestamp,

        expires =
            timestamp
            + self.Broadcast.maxAge,
    }

    return true
end

function FB:BroadcastIncomingDrop(
    buffKey,
    pending
)
    if not self:CanBroadcast() then
        return false
    end

    if not self:IsBuffAvailable(buffKey)
        or not self:IsInBuffCity(buffKey) then

        return false
    end

    pending = pending
        or self:GetPendingNPCDrop(buffKey)

    if not pending
        or pending.verified ~= true
        or pending.allowBroadcast ~= true then

        return false
    end

    local timestamp =
        tonumber(pending.timestamp)

    local now =
        self:GetCurrentTime()

    if not timestamp
        or timestamp > now + 10
        or now - timestamp
            > self.Broadcast.maxAge then

        return false
    end

    local recent =
        self.Broadcast.recent[buffKey]

    if recent
        and recent.direction == "outgoing"
        and math.abs(
            recent.timestamp - timestamp
        ) <= self.Broadcast.duplicateWindow then

        return false
    end

    local queued =
        self:QueueIncomingBroadcast(
            buffKey,
            timestamp
        )

    if queued then
        self:ProcessBroadcastQueue()
    end

    return queued
end

function FB:ProcessBroadcastQueue()
    local now =
        self:GetCurrentTime()

    for buffKey, entry in pairs(
        self.Broadcast.queue
    ) do
        if now >= entry.expires then
            self.Broadcast.queue[buffKey] =
                nil
        end
    end

    if not self:CanBroadcast() then
        return
    end

    if now - self.Broadcast.lastSent
        < self.Broadcast.minSendInterval then

        return
    end

    local selected

    for _, entry in pairs(
        self.Broadcast.queue
    ) do
        if not selected
            or entry.timestamp
                < selected.timestamp then

            selected = entry
        end
    end

    if not selected then
        return
    end

    local buffKey =
        selected.buffKey

    local pending =
        self:GetPendingNPCDrop(buffKey)

    -- Do not send an incoming alert
    -- after the local drop is confirmed
    -- or the pending announcement expires.

    if not pending
        or pending.timestamp
            ~= selected.timestamp
        or pending.verified ~= true
        or pending.allowBroadcast ~= true
        or not self:IsInBuffCity(buffKey) then

        self.Broadcast.queue[buffKey] =
            nil

        return
    end

    local message =
        self:BuildIncomingMessage(
            buffKey,
            selected.timestamp
        )

    if not self.SendNetworkMessage then
        return
    end

    local submitted =
        self:SendNetworkMessage(message)

    if not submitted then
        return
    end

    self.Broadcast.lastSent = now

    self.Broadcast.sent =
        self.Broadcast.sent + 1

    self.Broadcast.queue[buffKey] =
        nil

    self.Broadcast.recent[buffKey] = {
        timestamp =
            selected.timestamp,

        expires =
            selected.expires,

        direction = "outgoing",
        verified = true,
    }

    self:SaveBroadcastHistory({
        buff = buffKey,

        timestamp =
            selected.timestamp,

        recordedAt = now,
        faction = self.faction,

        realm =
            self:GetRealmIdentity(),

        direction = "outgoing",
        source = "Verified NPC",
        verified = true,
        submitted = true,
    })
end

function FB:NormalizeBroadcastSender(sender)
    if type(sender) ~= "string" then
        return ""
    end

    sender = string.lower(sender)
    sender = string.gsub(sender, "%s+", "")

    return sender
end

function FB:IsOwnBroadcast(sender)
    local player =
        UnitName("player") or ""

    local normalized =
        self:NormalizeBroadcastSender(sender)

    local own =
        self:NormalizeBroadcastSender(player)

    if normalized == own then
        return true
    end

    local shortName =
        string.match(
            normalized,
            "^([^%-]+)"
        )

    return shortName == own
end

function FB:HandleIncomingBroadcast(
    message,
    sender
)
    if not self.initialized
        or not self.db.enabled
        or not self.db.syncEnabled
        or not self.db.networkEnabled then

        return false
    end

    if type(message) ~= "string"
        or type(sender) ~= "string"
        or sender == "" then

        return false
    end

    if self:IsOwnBroadcast(sender) then
        return false
    end

    local version,
        buffKey,
        timestamp,
        faction = string.match(
            message,
            "^INCOMING|(%d+)|([%w_]+)|(%d+)|(%a+)$"
        )

    version = tonumber(version)
    timestamp = tonumber(timestamp)

    local now =
        self:GetCurrentTime()

    if version ~= self.Broadcast.version
        or faction ~= self.faction
        or not timestamp
        or timestamp > now + 10
        or now - timestamp
            > self.Broadcast.maxAge
        or not self:GetBuffConfig(buffKey)
        or not self:IsBuffAvailable(buffKey) then

        self.Broadcast.rejected =
            self.Broadcast.rejected + 1

        return false
    end

    timestamp = math.min(timestamp, now)

    local normalized =
        self:NormalizeBroadcastSender(
            sender
        )

    local reporterKey =
        normalized .. ":" .. buffKey

    local previous =
        self.Broadcast.reporters[
            reporterKey
        ]

    if previous
        and now - previous
            < self.Broadcast.duplicateWindow then

        self.Broadcast.duplicates =
            self.Broadcast.duplicates + 1

        return false
    end

    self.Broadcast.reporters[
        reporterKey
    ] = now

    local timer =
        self:GetTimer(buffKey)

    if timer
        and timer.lastDrop
        and timer.lastDrop >= timestamp then

        return false
    end

    local existing =
        self:GetLiveAnnouncement(
            buffKey
        )

    if existing then
        self.Broadcast.duplicates =
            self.Broadcast.duplicates + 1

        return false
    end

    -- Network reports are never
    -- treated as locally verified drops.

    local recorded =
        self:RecordIncomingDrop(
            buffKey,
            timestamp,
            "Network",
            false,
            {
                sender = sender,
                identity = buffKey,
            }
        )

    if not recorded then
        return false
    end

    self.Broadcast.received =
        self.Broadcast.received + 1

    self.Broadcast.recent[buffKey] = {
        timestamp = timestamp,

        expires =
            timestamp
            + self.Broadcast.maxAge,

        direction = "incoming",
        sender = sender,
        verified = false,
    }

    self:SaveBroadcastHistory({
        buff = buffKey,
        timestamp = timestamp,
        recordedAt = now,
        faction = faction,

        realm =
            self:GetRealmIdentity(),

        direction = "incoming",
        sender = sender,
        source = "Network",
        verified = false,
    })

    if self.db.incomingAlerts ~= false
        and self.SendAlert then

        self:SendAlert(
            self:GetBuffName(buffKey)
            .. " incoming in "
            .. (
                self:GetBuffCity(buffKey)
                or "the capital"
            )
            .. "! (Player report)",
            "incoming:" .. buffKey
        )
    end

    return true
end

function FB:GetIncomingBroadcast(buffKey)
    local announcement =
        self:GetLiveAnnouncement(
            buffKey
        )

    if not announcement then
        return nil
    end

    return announcement
end

function FB:CleanupBroadcasts()
    local now =
        self:GetCurrentTime()

    for buffKey, entry in pairs(
        self.Broadcast.recent
    ) do
        if now >= entry.expires then
            self.Broadcast.recent[buffKey] =
                nil
        end
    end

    for key, timestamp in pairs(
        self.Broadcast.reporters
    ) do
        if now - timestamp
            > self.Broadcast.duplicateWindow then

            self.Broadcast.reporters[key] =
                nil
        end
    end
end

-- Connect verified NPC announcements
-- to the faction communication network.

local previousLiveIncoming =
    FB.OnLiveIncoming

function FB:OnLiveIncoming(
    buffKey,
    pending
)
    if previousLiveIncoming then
        previousLiveIncoming(
            self,
            buffKey,
            pending
        )
    end

    self:BroadcastIncomingDrop(
        buffKey,
        pending
    )
end

-- Preserve the existing network
-- handler for TIMER and TEST messages.

local previousNetworkHandler =
    FB.HandleNetworkMessage

function FB:HandleNetworkMessage(
    message,
    sender,
    channelID,
    ...
)
    if type(message) == "string" then
        local payload = message

        if string.sub(payload, 1, 4)
            == self.Broadcast.marker then

            payload =
                string.sub(payload, 5)
        end

        payload =
            string.gsub(payload, ";", "|")

        if string.sub(payload, 1, 9)
            == "INCOMING|" then

            if not self.Network
                or not self.Network.connected
                or not self.Network.channelID
                or tonumber(channelID)
                    ~= tonumber(
                        self.Network.channelID
                    ) then

                return false
            end

            return self:HandleIncomingBroadcast(
                payload,
                sender
            )
        end
    end

    if previousNetworkHandler then
        return previousNetworkHandler(
            self,
            message,
            sender,
            channelID,
            ...
        )
    end
end

function FB:TestBroadcastAlert()
    if not self.initialized
        or not self.db.enabled then

        return
    end

    local buffs =
        self:GetAvailableBuffs()

    local buffKey =
        buffs[1]

    if not buffKey then
        return
    end

    local message =
        "[TEST] "
        .. self:GetBuffName(buffKey)
        .. " incoming in "
        .. (
            self:GetBuffCity(buffKey)
            or "the capital"
        )
        .. "!"

    if self.SendAlert then
        self:SendAlert(message)
    else
        self:Print(message)
    end

    self:Print(
        "Local notification test only. "
        .. "No network message sent."
    )
end

function FB:ShowBroadcastStatus()
    self:Print(
        "----- Broadcast Status -----"
    )

    self:Print(
        "Faction: "
        .. tostring(self.faction)
    )

    self:Print(
        "Broadcasting: "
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
            self.Network
            and self.Network.connected
            and "Connected"
            or "Disconnected"
        )
    )

    self:Print(
        "Ready to broadcast: "
        .. (
            self:CanBroadcast()
            and "Yes"
            or "No"
        )
    )

    self:Print(
        "Submitted: "
        .. self.Broadcast.sent
    )

    self:Print(
        "Received: "
        .. self.Broadcast.received
    )

    self:Print(
        "Rejected: "
        .. self.Broadcast.rejected
    )

    self:Print(
        "Duplicates: "
        .. self.Broadcast.duplicates
    )

    local queued = 0

    for _ in pairs(
        self.Broadcast.queue
    ) do
        queued = queued + 1
    end

    self:Print(
        "Queued: " .. queued
    )

    self:Print(
        "Saved history: "
        .. #(self.db.broadcastHistory or {})
    )
end

function FB:ShowBroadcastHistory(limit)
    limit = tonumber(limit) or 10

    limit = math.max(
        1,
        math.min(50, math.floor(limit))
    )

    local history =
        self.db.broadcastHistory or {}

    self:Print(
        "----- Broadcast History -----"
    )

    local displayed = 0

    for index = #history, 1, -1 do
        local entry = history[index]

        if entry.faction == self.faction
            and entry.realm ==
                (self:GetRealmIdentity()) then

            self:Print(
                date(
                    "%H:%M:%S",
                    entry.timestamp
                )
                .. " | "
                .. self:GetBuffName(
                    entry.buff
                )
                .. " | "
                .. tostring(entry.direction)
                .. " | "
                .. tostring(
                    entry.sender
                    or entry.source
                )
            )

            displayed = displayed + 1

            if displayed >= limit then
                break
            end
        end
    end

    if displayed == 0 then
        self:Print(
            "No broadcast history available."
        )
    end
end

SLASH_FOREVERBUFFSBROADCAST1 =
    "/fbbroadcast"

SlashCmdList["FOREVERBUFFSBROADCAST"] =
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
            FB.db.broadcastEnabled = true

            FB:Print(
                "Broadcasting enabled."
            )

        elseif command == "off" then
            FB.db.broadcastEnabled = false
            FB.Broadcast.queue = {}

            FB:Print(
                "Broadcasting disabled."
            )

        elseif command == "alerts" then
            if argument == "on" then
                FB.db.incomingAlerts = true

            elseif argument == "off" then
                FB.db.incomingAlerts = false

            else
                FB.db.incomingAlerts =
                    not FB.db.incomingAlerts
            end

            FB:Print(
                "Incoming alerts: "
                .. (
                    FB.db.incomingAlerts
                    and "Enabled"
                    or "Disabled"
                )
            )

        elseif command == "status" then
            FB:ShowBroadcastStatus()

        elseif command == "history" then
            FB:ShowBroadcastHistory(
                argument
            )

        elseif command == "test" then
            FB:TestBroadcastAlert()

        else
            FB:Print("/fbbroadcast on")
            FB:Print("/fbbroadcast off")
            FB:Print("/fbbroadcast alerts on")
            FB:Print("/fbbroadcast alerts off")
            FB:Print("/fbbroadcast status")
            FB:Print("/fbbroadcast history 10")
            FB:Print("/fbbroadcast test")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        if FB.initialized then
            FB:InitializeBroadcast()
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        FB.Broadcast.elapsed =
            FB.Broadcast.elapsed + elapsed

        if FB.Broadcast.elapsed < 1 then
            return
        end

        FB.Broadcast.elapsed = 0

        FB:CleanupBroadcasts()
        FB:ProcessBroadcastQueue()
    end
)

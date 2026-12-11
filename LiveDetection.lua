
local FB = ForeverBuffs

FB.Live = {
    elapsed = 0,
    incomingWindow = 90,
    confirmedWindow = 120,
    announcements = {},
    states = {},
    maxHistory = 250,
}

function FB:InitializeLiveDetection()
    self.db.dropHistory =
        self.db.dropHistory or {}

    self.db.announcementHistory =
        self.db.announcementHistory or {}

    self.Live.incomingWindow =
        self.Config.detection.incomingWindow
        or 90

    self.Live.confirmedWindow =
        self.Config.detection.confirmationWindow
        or 120
end

function FB:AddDropHistory(
    buffKey,
    timestamp,
    source
)
    if not self:GetBuffConfig(buffKey) then
        return false
    end

    timestamp = tonumber(timestamp)

    if not timestamp then
        return false
    end

    self.db.dropHistory =
        self.db.dropHistory or {}

    local history =
        self.db.dropHistory

    local timer =
        self:GetTimer(buffKey)

    local realm =
        GetRealmName() or "Unknown"

    local layer = "Unknown"

    if timer and timer.layer then
        layer = timer.layer
    end

    local identityVerified =
        timer ~= nil
        and timer.lastDrop == timestamp
        and timer.identityVerified == true
        and source == "Local"

    for index = #history, 1, -1 do
        local entry = history[index]

        if entry.buff == buffKey
            and entry.faction == self.faction
            and entry.realm == realm
            and entry.layer == layer
            and math.abs(
                entry.timestamp - timestamp
            ) <= 60 then

            if identityVerified
                and not entry.identityVerified then

                entry.identityVerified = true
                entry.source = source
                entry.timestamp = timestamp
            end

            return false
        end
    end

    table.insert(history, {
        buff = buffKey,
        timestamp = timestamp,
        source = source or "Unknown",
        faction = self.faction,
        realm = realm,
        layer = layer,
        layerVerified = false,

        identityVerified =
            identityVerified,
    })

    while #history
        > self.Live.maxHistory do

        table.remove(history, 1)
    end

    return true
end

function FB:AddAnnouncementHistory(
    buffKey,
    announcement
)
    self.db.announcementHistory =
        self.db.announcementHistory or {}

    local history =
        self.db.announcementHistory

    table.insert(history, {
        buff = buffKey,

        timestamp =
            announcement.timestamp,

        source =
            announcement.source,

        sender =
            announcement.sender,

        identity =
            announcement.identity,

        faction =
            self.faction,

        realm =
            GetRealmName() or "Unknown",

        verified =
            announcement.verified == true,

        ruleID =
            announcement.ruleID,
    })

    while #history
        > self.Live.maxHistory do

        table.remove(history, 1)
    end
end

function FB:GetLiveAnnouncement(buffKey)
    local announcement =
        self.Live.announcements[buffKey]

    if not announcement then
        return nil
    end

    if self:GetCurrentTime()
        > announcement.expires then

        self.Live.announcements[buffKey] =
            nil

        return nil
    end

    return announcement
end

function FB:RecordIncomingDrop(
    buffKey,
    timestamp,
    source,
    verified,
    details
)
    if not self.initialized
        or not self.db.enabled then

        return false
    end

    if not self:GetBuffConfig(buffKey)
        or not self:IsBuffAvailable(buffKey) then

        return false
    end

    local now =
        self:GetCurrentTime()

    timestamp =
        tonumber(timestamp) or now

    if timestamp > now
        or timestamp < now
            - self.Live.incomingWindow then

        return false
    end

    details = details or {}

    local existing =
        self:GetLiveAnnouncement(
            buffKey
        )

    if existing then
        if existing.verified
            or not verified then

            return false
        end
    end

    local announcement = {
        timestamp = timestamp,

        expires =
            timestamp
            + self.Live.incomingWindow,

        source =
            source or "Unknown",

        verified =
            verified == true,

        sender =
            details.sender,

        identity =
            details.identity or buffKey,

        ruleID =
            details.ruleID,

        stage = "incoming",
    }

    self.Live.announcements[buffKey] =
        announcement

    self:AddAnnouncementHistory(
        buffKey,
        announcement
    )

    self:UpdateLiveDetection()

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:OnVerifiedNPCAnnouncement(
    buffKey,
    pending
)
    if not pending
        or pending.verified ~= true then

        return false
    end

    local recorded =
        self:RecordIncomingDrop(
            buffKey,
            pending.timestamp,
            "Verified NPC",
            true,
            pending
        )

    if not recorded then
        return false
    end

    -- Local incoming notification.

    if self.db.incomingAlerts ~= false
        and self.OnBuffAnnouncement then

        self:OnBuffAnnouncement(
            buffKey
        )
    end

    -- Outgoing broadcasts will be
    -- handled by Broadcast.lua.

    if pending.allowBroadcast
        and self.OnLiveIncoming then

        self:OnLiveIncoming(
            buffKey,
            pending
        )
    end

    return true
end

function FB:OnVerifiedNPCRelease(
    buffKey,
    pending
)
    local announcement =
        self:GetLiveAnnouncement(
            buffKey
        )

    if not announcement
        or not announcement.verified then

        return false
    end

    announcement.stage = "release"

    announcement.releaseTime =
        pending.releaseTime
        or self:GetCurrentTime()

    self:UpdateLiveDetection()

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:GetIncomingRemaining(buffKey)
    local announcement =
        self:GetLiveAnnouncement(
            buffKey
        )

    if not announcement then
        return nil
    end

    return math.max(
        0,
        announcement.expires
            - self:GetCurrentTime()
    )
end

function FB:GetTimerConfidence(buffKey)
    local timer =
        self:GetTimer(buffKey)

    if not timer then
        return "Unknown"
    end

    if timer.source == "Local"
        and timer.identityVerified then

        return "Confirmed"
    end

    if timer.source == "Local" then
        return "Observed"
    end

    if type(timer.source) == "string"
        and string.find(
            timer.source,
            "Sync:",
            1,
            true
        ) == 1 then

        return "Reported"
    end

    return "Unverified"
end

function FB:GetLiveState(buffKey)
    if not self:IsBuffAvailable(buffKey) then
        return "unavailable"
    end

    local announcement =
        self:GetLiveAnnouncement(
            buffKey
        )

    if announcement then
        if announcement.stage == "release"
            and announcement.verified then

            return "release"
        end

        return "incoming"
    end

    local timer =
        self:GetTimer(buffKey)

    local now =
        self:GetCurrentTime()

    if timer and timer.lastDrop then
        local age =
            now - timer.lastDrop

        if age >= 0
            and age <= self.Live.confirmedWindow then

            if timer.source == "Local"
                and timer.identityVerified then

                return "confirmed"
            end

            return "reported"
        end
    end

    local remaining =
        self:GetCooldownRemaining(
            buffKey
        )

    if remaining ~= nil then
        if remaining <= 0 then
            return "ready"
        end

        return "cooldown"
    end

    if self:HasPersonalBuff(buffKey) then
        return "observed"
    end

    return "unknown"
end

function FB:GetLiveStateLabel(buffKey)
    local state =
        self:GetLiveState(buffKey)

    local labels = {
        unavailable = "Unavailable",
        incoming = "Incoming",
        release = "Release announced",
        confirmed = "Drop confirmed",
        reported = "Drop reported",
        observed = "Personal buff active",
        ready = "Estimated ready",
        cooldown = "Estimated cooldown",
        unknown = "Waiting for data",
    }

    return labels[state] or "Unknown"
end

function FB:UpdateLiveDetection()
    if not self.initialized then
        return
    end

    for _, buffKey in ipairs(
        self.BuffOrder
    ) do
        self.Live.states[buffKey] =
            self:GetLiveState(buffKey)
    end
end

function FB:ClearLiveAnnouncement(buffKey)
    self.Live.announcements[buffKey] =
        nil

    self:UpdateLiveDetection()
end

-- Preserve existing alert callbacks.

local previousBuffRecorded =
    FB.OnBuffRecorded

function FB:OnBuffRecorded(
    buffKey,
    timestamp,
    source
)
    self:AddDropHistory(
        buffKey,
        timestamp,
        source
    )

    local announcement =
        self:GetLiveAnnouncement(
            buffKey
        )

    -- An older synchronized timer
    -- must not clear a newer incoming
    -- announcement.

    if announcement
        and timestamp
            >= announcement.timestamp then

        self:ClearLiveAnnouncement(
            buffKey
        )
    end

    if previousBuffRecorded then
        previousBuffRecorded(
            self,
            buffKey,
            timestamp,
            source
        )
    end

    self:UpdateLiveDetection()

    if self.UpdateUI then
        self:UpdateUI()
    end
end

function FB:ShowLiveStatus()
    self:Print(
        "----- Live Detection -----"
    )

    self:Print(
        "Faction: "
        .. tostring(self.faction)
    )

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        self:Print(
            "----- "
            .. self:GetBuffName(buffKey)
            .. " -----"
        )

        self:Print(
            "State: "
            .. self:GetLiveStateLabel(
                buffKey
            )
        )

        self:Print(
            "Confidence: "
            .. self:GetTimerConfidence(
                buffKey
            )
        )

        local incoming =
            self:GetLiveAnnouncement(
                buffKey
            )

        if incoming then
            self:Print(
                "Announcement source: "
                .. tostring(incoming.source)
            )

            self:Print(
                "Verified dialogue: "
                .. (
                    incoming.verified
                    and "Yes"
                    or "No"
                )
            )

            self:Print(
                "Detection window: "
                .. self:FormatTime(
                    self:GetIncomingRemaining(
                        buffKey
                    )
                )
            )
        end

        local remaining =
            self:GetCooldownRemaining(
                buffKey
            )

        if remaining ~= nil then
            self:Print(
                "Estimated cooldown: "
                .. self:FormatTime(
                    remaining
                )
            )
        else
            self:Print(
                "Cooldown: Unknown"
            )
        end

        local personal =
            self:GetPersonalRemaining(
                buffKey
            )

        if personal then
            self:Print(
                "Personal: "
                .. self:FormatTime(
                    personal
                )
            )
        end
    end

    self:Print(
        "Saved drops: "
        .. #(self.db.dropHistory or {})
    )

    self:Print(
        "Saved announcements: "
        .. #(self.db.announcementHistory or {})
    )
end

function FB:ShowLiveHistory(limit)
    limit = tonumber(limit) or 10

    limit = math.max(
        1,
        math.min(50, math.floor(limit))
    )

    local history =
        self.db.dropHistory or {}

    self:Print(
        "----- Live Drop History -----"
    )

    local displayed = 0

    for index = #history, 1, -1 do
        local entry = history[index]

        if entry.faction == self.faction
            and entry.realm ==
                (GetRealmName() or "Unknown") then

            self:Print(
                date(
                    "%m/%d %H:%M:%S",
                    entry.timestamp
                )
                .. " | "
                .. self:GetBuffName(
                    entry.buff
                )
                .. " | "
                .. tostring(entry.source)
                .. " | "
                .. (
                    entry.identityVerified
                    and "Confirmed"
                    or "Unverified"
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
            "No matching drops recorded."
        )
    end
end

SLASH_FOREVERBUFFSLIVE1 = "/fblive"

SlashCmdList["FOREVERBUFFSLIVE"] =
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

        if command == "status" then
            FB:ShowLiveStatus()

        elseif command == "history" then
            FB:ShowLiveHistory(argument)

        else
            FB:Print("/fblive status")
            FB:Print("/fblive history 10")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        if not FB.initialized then
            return
        end

        FB:InitializeLiveDetection()
        FB:UpdateLiveDetection()
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        FB.Live.elapsed =
            FB.Live.elapsed + elapsed

        if FB.Live.elapsed < 1 then
            return
        end

        FB.Live.elapsed = 0

        FB:UpdateLiveDetection()
    end
)


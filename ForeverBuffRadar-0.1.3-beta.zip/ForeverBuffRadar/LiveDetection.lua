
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

    local detection =
        self.Config.detection or {}

    self.Live.incomingWindow =
        detection.incomingWindow or 90

    self.Live.confirmedWindow =
        detection.confirmationWindow or 120
end

function FB:AddDropHistory(
    buffKey,
    timestamp,
    source
)
    local timer =
        self:GetTimer(buffKey)

    if not timer
        or timer.lastDrop ~= timestamp
        or timer.identityVerified ~= true
        or source ~= "Local" then

        return false
    end

    local history =
        self.db.dropHistory

    local realm =
        self:GetTrackerRealm()

    local layer =
        timer.layer or "unknown"

    for index = #history, 1, -1 do
        local entry = history[index]

        if entry.buff == buffKey
            and entry.realm == realm
            and entry.faction == self.faction
            and entry.layer == layer
            and type(entry.timestamp) == "number"
            and math.abs(
                entry.timestamp - timestamp
            ) <= 60 then

            entry.identityVerified = true
            entry.source = source

            return false
        end
    end

    table.insert(history, {
        buff = buffKey,
        timestamp = timestamp,
        source = source,
        faction = self.faction,
        realm = realm,
        layer = layer,

        identityVerified = true,
        layerVerified = false,
    })

    while #history > self.Live.maxHistory do
        table.remove(history, 1)
    end

    return true
end

function FB:AddAnnouncementHistory(
    buffKey,
    announcement
)
    local history =
        self.db.announcementHistory

    table.insert(history, {
        buff = buffKey,
        timestamp = announcement.timestamp,
        source = announcement.source,
        sender = announcement.sender,
        identity = announcement.identity,
        ruleID = announcement.ruleID,
        verified = announcement.verified == true,
        faction = self.faction,
        realm = self:GetTrackerRealm(),
    })

    while #history > self.Live.maxHistory do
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
        >= announcement.expires then

        self.Live.announcements[buffKey] =
            nil

        return nil
    end

    return announcement
end

function FB:ClearLiveAnnouncement(buffKey)
    self.Live.announcements[buffKey] = nil
end

function FB:RecordIncomingDrop(
    buffKey,
    timestamp,
    source,
    verified,
    details
)
    if not self.initialized
        or not self.db.enabled
        or not self:IsBuffAvailable(buffKey) then

        return false
    end

    local now =
        self:GetCurrentTime()

    timestamp = tonumber(timestamp)

    if not timestamp
        or timestamp ~= timestamp
        or timestamp > now + 10
        or now - timestamp
            >= self.Live.incomingWindow then

        return false
    end

    timestamp = math.min(timestamp, now)

    local timer =
        self:GetTimer(buffKey)

    if timer
        and timer.identityVerified
        and timer.lastDrop >= timestamp then

        return false
    end

    local existing =
        self:GetLiveAnnouncement(buffKey)

    if existing then
        -- A remote report cannot replace
        -- a locally validated announcement.

        if existing.verified then
            return false
        end

        if not verified then
            return false
        end
    end

    details = details or {}

    local announcement = {
        buff = buffKey,
        timestamp = timestamp,

        expires =
            timestamp
            + self.Live.incomingWindow,

        source = source or "Unknown",
        verified = verified == true,
        sender = details.sender,
        identity = details.identity,
        ruleID = details.ruleID,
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
        or pending.verified ~= true
        or pending.identity ~= buffKey then

        return false
    end

    local source = "Verified NPC"

    if type(pending.ruleID) == "string"
        and string.find(
            pending.ruleID,
            "community_",
            1,
            true
        ) == 1 then

        source = "Locally validated NPC rule"
    end

    local recorded =
        self:RecordIncomingDrop(
            buffKey,
            pending.timestamp,
            source,
            true,
            pending
        )

    if not recorded then
        return false
    end

    if self.db.incomingAlerts ~= false
        and self.OnBuffAnnouncement then

        self:OnBuffAnnouncement(buffKey)
    end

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
        self:GetLiveAnnouncement(buffKey)

    if not announcement
        or not announcement.verified
        or not pending
        or pending.verified ~= true
        or announcement.timestamp
            ~= pending.timestamp then

        return false
    end

    announcement.stage = "release"

    announcement.releaseTime =
        self:GetCurrentTime()

    self:UpdateLiveDetection()

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:GetIncomingRemaining(buffKey)
    local announcement =
        self:GetLiveAnnouncement(buffKey)

    if not announcement then
        return nil
    end

    -- This is the announcement expiration
    -- window, not a predicted drop time.

    return math.max(
        0,
        announcement.expires
            - self:GetCurrentTime()
    )
end

function FB:GetDisplayRemoteReport(buffKey)
    if not self.db.syncEnabled
        or not self.GetLatestRemoteReport then

        return nil
    end

    local report =
        self:GetLatestRemoteReport(buffKey)

    if not report
        or type(report.timestamp) ~= "number" then

        return nil
    end

    local timer =
        self:GetTimer(buffKey)

    -- Prefer a local confirmation when
    -- reports describe the same event.

    if timer
        and timer.identityVerified
        and timer.lastDrop
        and report.timestamp
            <= timer.lastDrop + 120 then

        return nil
    end

    return report
end

function FB:GetDisplayTimer(buffKey)
    local report =
        self:GetDisplayRemoteReport(buffKey)

    if report then
        return {
            lastDrop = report.timestamp,

            source =
                "Player report: "
                .. tostring(
                    report.sender or "Unknown"
                ),

            identityVerified = false,
            reported = true,
            layerVerified = false,
        }
    end

    return self:GetTimer(buffKey)
end

function FB:GetDisplayCooldownRemaining(
    buffKey
)
    local timer =
        self:GetDisplayTimer(buffKey)

    local cooldown =
        self:GetCooldown(buffKey)

    if not timer
        or type(timer.lastDrop) ~= "number"
        or type(cooldown) ~= "number"
        or cooldown <= 0 then

        return nil
    end

    return math.max(
        0,
        timer.lastDrop
            + cooldown
            - self:GetCurrentTime()
    )
end

function FB:GetTimerConfidence(buffKey)
    local announcement =
        self:GetLiveAnnouncement(buffKey)

    local state = self:GetLiveState(buffKey)
    if announcement and (state == "incoming" or state == "release") then
        if announcement.verified then
            return "Locally validated announcement"
        end

        return "Unverified player announcement"
    end

    local timer =
        self:GetDisplayTimer(buffKey)

    if not timer then
        if self:HasPersonalBuff(buffKey) then
            return "Personal aura only"
        end

        return "Unknown"
    end

    if timer.reported then
        return "Unverified player report"
    end

    if timer.identityVerified
        and timer.source == "Local" then

        return "Locally confirmed"
    end

    return "Unverified"
end

function FB:GetLiveState(buffKey)
    if not self:IsBuffAvailable(buffKey) then
        return "unavailable"
    end

    local announcement =
        self:GetLiveAnnouncement(buffKey)

    local timer =
        self:GetDisplayTimer(buffKey)

    -- A newer drop report supersedes an
    -- incoming announcement for display,
    -- without deleting local evidence.

    if announcement then
        local newerDrop =
            timer
            and timer.lastDrop
            and timer.lastDrop
                >= announcement.timestamp

        if not newerDrop
            or (
                announcement.verified
                and timer.reported
            ) then

            if announcement.stage == "release"
                and announcement.verified then

                return "release"
            end

            return "incoming"
        end
    end

    if timer
        and type(timer.lastDrop) == "number" then

        local age =
            self:GetCurrentTime()
            - timer.lastDrop

        if age >= 0
            and age <= self.Live.confirmedWindow then

            if timer.reported then
                return "reported"
            end

            if timer.identityVerified then
                return "confirmed"
            end
        end
    end

    local remaining =
        self:GetDisplayCooldownRemaining(
            buffKey
        )

    if type(remaining) == "number" then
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

    local report =
        self:GetDisplayRemoteReport(buffKey)

    if state == "incoming" then
        local announcement =
            self:GetLiveAnnouncement(buffKey)

        if announcement
            and announcement.verified then

            return "Incoming - local NPC"
        end

        return "Incoming - player report"

    elseif state == "release" then
        return "Release announcement"

    elseif state == "confirmed" then
        return "Locally confirmed drop"

    elseif state == "reported" then
        return "Unverified drop report"

    elseif state == "ready" then
        if report then
            return "Reported estimate - ready"
        end

        return "Estimated ready"

    elseif state == "cooldown" then
        if report then
            return "Reported cooldown estimate"
        end

        return "Estimated cooldown"

    elseif state == "observed" then
        return "Personal aura observed"

    elseif state == "unavailable" then
        return "Unavailable for faction"
    end

    return "Waiting for data"
end

function FB:UpdateLiveDetection()
    if not self.initialized then
        return
    end

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        self.Live.states[buffKey] =
            self:GetLiveState(buffKey)
    end
end

function FB:ShowLiveStatus()
    self:Print(
        "----- Live Detection -----"
    )

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        self:Print(
            self:GetBuffName(buffKey)
            .. ": "
            .. self:GetLiveStateLabel(buffKey)
        )

        self:Print(
            "Confidence: "
            .. self:GetTimerConfidence(buffKey)
        )

        local timer =
            self:GetDisplayTimer(buffKey)

        if timer then
            self:Print(
                "Source: "
                .. tostring(timer.source)
            )
        end

        local remaining =
            self:GetDisplayCooldownRemaining(
                buffKey
            )

        if remaining ~= nil then
            self:Print(
                "Cooldown estimate: "
                .. self:FormatTime(remaining)
            )
        end
    end
end

function FB:ShowLiveHistory(limit)
    limit = tonumber(limit) or 10

    limit = math.max(
        1,
        math.min(50, math.floor(limit))
    )

    local history =
        self.db.announcementHistory or {}

    local count = 0

    self:Print(
        "----- Announcement History -----"
    )

    for index = #history, 1, -1 do
        local entry =
            history[index]

        if entry.faction == self.faction
            and entry.realm
                == self:GetTrackerRealm() then

            self:Print(
                date(
                    "%m/%d %H:%M:%S",
                    entry.timestamp
                )
                .. " | "
                .. self:GetBuffName(entry.buff)
                .. " | "
                .. tostring(entry.source)
                .. " | "
                .. (
                    entry.verified
                    and "Locally validated"
                    or "Unverified"
                )
            )

            count = count + 1

            if count >= limit then
                break
            end
        end
    end

    if count == 0 then
        self:Print(
            "No announcements recorded "
            .. "for this realm and faction."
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
    local timer =
        self:GetTimer(buffKey)

    if source == "Local"
        and timer
        and timer.identityVerified
        and timer.lastDrop == timestamp then

        self:AddDropHistory(
            buffKey,
            timestamp,
            source
        )

        local announcement =
            self:GetLiveAnnouncement(buffKey)

        if announcement
            and timestamp
                >= announcement.timestamp then

            self:ClearLiveAnnouncement(
                buffKey
            )
        end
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

        if command == "status"
            or command == "" then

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
        if FB.initialized then
            FB:InitializeLiveDetection()
        end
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


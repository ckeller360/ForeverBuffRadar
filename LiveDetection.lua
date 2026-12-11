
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
end

function FB:AddDropHistory(
    buffKey, timestamp, source
)
    local history = self.db.dropHistory

    for i = #history, 1, -1 do
        local entry = history[i]

        if entry.buff == buffKey
            and entry.faction == self.faction
            and math.abs(
                entry.timestamp - timestamp
            ) <= 60 then

            return
        end
    end

    history[#history + 1] = {
        buff = buffKey,
        timestamp = timestamp,
        source = source or "Unknown",
        faction = self.faction,
        realm = GetRealmName
            and GetRealmName() or "Unknown",
        layer = "Unknown",
        identityVerified = false,
    }

    while #history > self.Live.maxHistory do
        table.remove(history, 1)
    end
end

function FB:RecordIncomingDrop(buffKey)
    if not self.initialized
        or not self.db.enabled then

        return
    end

    local now = self:GetCurrentTime()

    self.Live.announcements[buffKey] = {
        timestamp = now,
        expires = now + self.Live.incomingWindow,
        verified = false,
    }

    local history =
        self.db.announcementHistory

    history[#history + 1] = {
        buff = buffKey,
        timestamp = now,
        faction = self.faction,
        verified = false,
    }

    while #history > self.Live.maxHistory do
        table.remove(history, 1)
    end
end

function FB:GetTimerConfidence(buffKey)
    local timer = self:GetTimer(buffKey)

    if not timer or not timer.lastDrop then
        return "UNKNOWN"
    end

    if timer.identityVerified then
        return "VERIFIED"
    end

    if timer.source == "Local" then
        return "LOCALLY OBSERVED"
    end

    if string.find(
        tostring(timer.source),
        "Sync:",
        1,
        true
    ) then

        return "PLAYER REPORTED"
    end

    return "UNVERIFIED"
end

function FB:GetLiveState(buffKey)
    local now = self:GetCurrentTime()
    local timer = self:GetTimer(buffKey)

    local announcement =
        self.Live.announcements[buffKey]

    local remaining =
        self:GetCooldownRemaining(buffKey)

    if announcement
        and announcement.expires > now
        and (
            not timer
            or timer.lastDrop
                < announcement.timestamp
        ) then

        return "INCOMING",
            "POSSIBLE INCOMING DROP"
    end

    if timer and timer.lastDrop then
        local age = now - timer.lastDrop

        if age >= 0
            and age <= self.Live.confirmedWindow then

            if timer.identityVerified then
                return "CONFIRMED",
                    "ONYXIA DROP CONFIRMED"

            elseif timer.source == "Local" then
                return "OBSERVED",
                    "DRAGONSLAYER BUFF OBSERVED"

            else
                return "REPORTED",
                    "BUFF DROP REPORTED"
            end
        end
    end

    if remaining == nil then
        return "UNKNOWN",
            "WAITING FOR DATA"
    end

    if remaining <= 0 then
        return "READY",
            "ESTIMATED READY"
    end

    return "COOLDOWN",
        "ESTIMATED COOLDOWN"
end

function FB:GetIncomingRemaining(buffKey)
    local announcement =
        self.Live.announcements[buffKey]

    if not announcement then
        return nil
    end

    local remaining = announcement.expires
        - self:GetCurrentTime()

    if remaining <= 0 then
        return nil
    end

    return remaining
end

function FB:UpdateLiveDetection()
    local now = self:GetCurrentTime()

    for _, buffKey in ipairs(self.BuffOrder) do
        local announcement =
            self.Live.announcements[buffKey]

        if announcement
            and announcement.expires <= now then

            self.Live.announcements[buffKey] = nil
        end

        local state, label =
            self:GetLiveState(buffKey)

        self.Live.states[buffKey] = {
            state = state,
            label = label,
            confidence =
                self:GetTimerConfidence(buffKey),
        }
    end
end

local originalAnnouncement =
    FB.OnBuffAnnouncement

function FB:OnBuffAnnouncement(buffKey)
    self:RecordIncomingDrop(buffKey)

    if originalAnnouncement then
        originalAnnouncement(self, buffKey)
    end
end

local originalRecorded =
    FB.OnBuffRecorded

function FB:OnBuffRecorded(
    buffKey, timestamp, source
)
    self:AddDropHistory(
        buffKey, timestamp, source
    )

    local announcement =
        self.Live.announcements[buffKey]

    if announcement
        and timestamp >= announcement.timestamp then

        self.Live.announcements[buffKey] = nil
    end

    if originalRecorded then
        originalRecorded(
            self, buffKey, timestamp, source
        )
    end

    self:UpdateLiveDetection()
end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:InitializeLiveDetection()
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized
        or not FB.db.enabled
        or not FB.db.dropHistory then

        return
    end

    FB.Live.elapsed =
        FB.Live.elapsed + (elapsed or 0)

    if FB.Live.elapsed >= 1 then
        FB.Live.elapsed = 0
        FB:UpdateLiveDetection()
    end
end)

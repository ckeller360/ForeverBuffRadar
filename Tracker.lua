
local FB = ForeverBuffs

FB.Tracker = {
    personal = {},
    observed = {},
    elapsed = 0,
    firstScan = true,
    lastAnnouncement = 0,
}

function FB:GetCurrentTime()
    return time()
end

function FB:GetTimer(buffKey)
    if not self.db then
        return nil
    end

    self.db.timers = self.db.timers or {}

    return self.db.timers[buffKey]
end

function FB:RecordBuffDrop(buffKey, timestamp, source)
    if not self.initialized
        or not self.db.enabled
        or not self.Buffs[buffKey] then

        return false
    end

    timestamp = tonumber(timestamp)

    if not timestamp then
        return false
    end

    local now = self:GetCurrentTime()

    if timestamp <= 0 or timestamp > now + 5 then
        return false
    end

    self.db.timers = self.db.timers or {}

    local previous = self.db.timers[buffKey]

    if previous and previous.lastDrop then
        if timestamp <= previous.lastDrop + 60 then
            return false
        end
    end

    self.db.timers[buffKey] = {
        lastDrop = timestamp,
        source = source or "Unknown",
        faction = self.faction,
        identityVerified = false,
    }

    if self.OnBuffRecorded then
        self:OnBuffRecorded(
            buffKey,
            timestamp,
            source or "Unknown"
        )
    end

    if source == "Local"
        and self.BroadcastTimer then

        self:BroadcastTimer(buffKey, timestamp)
    end

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:GetCooldownRemaining(buffKey)
    local timer = self:GetTimer(buffKey)

    if not timer or not timer.lastDrop then
        return nil
    end

    local cooldown = self:GetCooldown(buffKey)

    if not cooldown then
        return nil
    end

    local expires = timer.lastDrop + cooldown

    return math.max(
        0,
        expires - self:GetCurrentTime()
    )
end

function FB:GetPersonalRemaining(buffKey)
    local buff = self.Tracker.personal[buffKey]

    if not buff or not buff.expires then
        return nil
    end

    return math.max(
        0,
        buff.expires - GetTime()
    )
end

function FB:ScanPersonalBuffs()
    if not self.initialized
        or not self.db.enabled then

        return
    end

    if not C_UnitAuras
        or type(C_UnitAuras.GetAuraDataByIndex)
            ~= "function" then

        return
    end

    local found = {}

    for index = 1, 255 do
        local aura =
            C_UnitAuras.GetAuraDataByIndex(
                "player",
                index,
                "HELPFUL"
            )

        if not aura then
            break
        end

        for buffKey, config in pairs(self.Buffs) do
            if aura.name == config.buffName
                or aura.spellId == config.spellID then

                found[buffKey] = true

                local expires = nil

                if type(aura.expirationTime) == "number"
                    and aura.expirationTime > GetTime() then

                    expires = aura.expirationTime
                end

                self.Tracker.personal[buffKey] = {
                    active = true,
                    expires = expires,
                    name = aura.name,
                    spellID = aura.spellId,
                    duration = aura.duration,
                    icon = aura.icon,
                }
            end
        end
    end

    for buffKey in pairs(self.Buffs) do
        if not found[buffKey] then
            self.Tracker.personal[buffKey] = nil
        end
    end

    self.Tracker.observed = found
    self.Tracker.firstScan = false
end

function FB:CheckAnnouncement(message)
    if not self.initialized
        or not self.db.enabled
        or type(message) ~= "string" then

        return
    end

    message = string.lower(message)

    for buffKey, config in pairs(self.Buffs) do
        local detection = config.detection

        local phrases = detection
            and detection.candidatePhrases
            or {}

        for _, phrase in ipairs(phrases) do
            if string.find(
                message,
                string.lower(phrase),
                1,
                true
            ) then

                local now = self:GetCurrentTime()
                local last = self.Tracker.lastAnnouncement

                if not last or now - last > 30 then
                    self.Tracker.lastAnnouncement = now

                    if self.db.chatAlerts then
                        self:Print(
                            "Possible "
                            .. config.name
                            .. " buff announcement detected!"
                        )
                    end

                    if self.OnBuffAnnouncement then
                        self:OnBuffAnnouncement(buffKey)
                    end
                end

                break
            end
        end
    end
end

function FB:ShowStatus()
    self:ScanPersonalBuffs()

    self:Print("World buff status:")

    for _, buffKey in ipairs(self.BuffOrder) do
        local config = self:GetBuffConfig(buffKey)

        local remaining =
            self:GetCooldownRemaining(buffKey)

        if remaining == nil then
            self:Print(
                config.name .. ": No recorded drop."
            )

        elseif remaining <= 0 then
            self:Print(
                config.name .. ": Estimated ready."
            )

        else
            self:Print(
                config.name .. ": "
                .. self:FormatTime(remaining)
            )
        end

        local personal =
            self:GetPersonalRemaining(buffKey)

        if personal then
            self:Print(
                "Personal buff: "
                .. self:FormatTime(personal)
            )

        elseif self.Tracker.personal[buffKey] then
            self:Print(
                "Personal buff active; duration unknown."
            )

        else
            self:Print(
                "Personal buff: Not active."
            )
        end
    end
end

local frame = CreateFrame("Frame")

local events = {
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "UNIT_AURA",
    "CHAT_MSG_MONSTER_YELL",
    "CHAT_MSG_MONSTER_SAY",
    "CHAT_MSG_SYSTEM",
}

for _, eventName in ipairs(events) do
    frame:RegisterEvent(eventName)
end

frame:SetScript(
    "OnEvent",
    function(self, event, ...)
        if not FB.initialized then
            return
        end

        if event == "PLAYER_LOGIN"
            or event == "PLAYER_ENTERING_WORLD" then

            FB.Tracker.firstScan = true
            FB:ScanPersonalBuffs()

        elseif event == "UNIT_AURA" then
            local unit = ...

            if unit == "player" then
                FB:ScanPersonalBuffs()
            end

        elseif event == "CHAT_MSG_MONSTER_YELL"
            or event == "CHAT_MSG_MONSTER_SAY"
            or event == "CHAT_MSG_SYSTEM" then

            local message = ...

            FB:CheckAnnouncement(message)
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized
            or not FB.db.enabled then

            return
        end

        FB.Tracker.elapsed =
            FB.Tracker.elapsed + (elapsed or 0)

        local interval =
            FB.Config
            and FB.Config.updateInterval
            or 1

        if FB.Tracker.elapsed >= interval then
            FB.Tracker.elapsed = 0

            FB:ScanPersonalBuffs()
        end
    end
)


local FB = ForeverBuffs

FB.Tracker = {
    personal = {},
    observed = {},
    elapsed = 0,
    firstScan = true,
}

function FB:GetCurrentTime()
    return time()
end

function FB:GetTimer(buffKey)
    if not self.db then
        return nil
    end

    return self.db.timers[buffKey]
end

function FB:RecordBuffDrop(buffKey, timestamp, source)
    if not self.initialized then
        return false
    end

    local config = self:GetBuffConfig(buffKey)

    if not config then
        return false
    end

    timestamp = tonumber(timestamp)

    if not timestamp then
        return false
    end

    local now = self:GetCurrentTime()

    if timestamp > now + 10 or timestamp <= 0 then
        return false
    end

    local existing = self:GetTimer(buffKey)

    if existing and existing.lastDrop then
        if timestamp <= existing.lastDrop + 60 then
            return false
        end
    end

    self.db.timers[buffKey] = {
        lastDrop = timestamp,
        source = source or "Unknown",
        faction = self.faction,
    }

    if self.db.chatAlerts then
        self:Print(
            config.name .. " buff drop recorded!"
        )
    end

    if self.OnBuffRecorded then
        self:OnBuffRecorded(buffKey, timestamp, source)
    end

    if source == "Local" and self.BroadcastTimer then
        self:BroadcastTimer(buffKey)
    end

    return true
end

function FB:GetCooldownRemaining(buffKey)
    local timer = self:GetTimer(buffKey)

    if not timer or not timer.lastDrop then
        return nil
    end

    local expires = timer.lastDrop
        + self:GetCooldown(buffKey)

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
    if not self.initialized then
        return
    end

    if not self.db.enabled then
        return
    end

    local found = {}

    if not UnitBuff then
        return
    end

    for index = 1, 40 do
        local name, icon, count, debuffType,
            duration, expirationTime, caster,
            stealable, personal, spellID =
            UnitBuff("player", index)

        if not name then
            break
        end

        for buffKey, config in pairs(self.Buffs) do
            if name == config.buffName
                or spellID == config.spellID then

                found[buffKey] = true

                local previous =
                    self.Tracker.personal[buffKey]

                local expires

                if type(expirationTime) == "number"
                    and expirationTime > GetTime() then

                    expires = expirationTime

                elseif previous then
                    expires = previous.expires
                end

                self.Tracker.personal[buffKey] = {
                    active = true,
                    expires = expires,
                }

                local city = self:GetBuffCity(buffKey)
                local zone = GetRealZoneText
                    and GetRealZoneText() or ""

                local fresh = false

                if type(duration) == "number"
                    and duration > 0
                    and expires then

                    local remaining =
                        expires - GetTime()

                    fresh = remaining >= duration - 30
                end

                if not self.Tracker.firstScan
                    and not self.Tracker.observed[buffKey]
                    and fresh
                    and zone == city then

                    self:RecordBuffDrop(
                        buffKey,
                        self:GetCurrentTime(),
                        "Local"
                    )
                end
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
        for _, phrase in ipairs(
            config.detection.candidatePhrases
        ) do
            if string.find(message, phrase, 1, true) then

                local now = self:GetCurrentTime()
                local last = self.Tracker.lastAnnouncement

                if not last or now - last > 30 then
                    self.Tracker.lastAnnouncement = now

                    if self.db.chatAlerts then
                        self:Print(
                            "Possible " .. config.name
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
            self:Print("Personal buff: Not active.")
        end
    end
end

local frame = CreateFrame("Frame")

local events = {
    "PLAYER_ENTERING_WORLD",
    "UNIT_AURA",
    "CHAT_MSG_MONSTER_YELL",
    "CHAT_MSG_MONSTER_SAY",
    "CHAT_MSG_SYSTEM",
}

for _, eventName in ipairs(events) do
    pcall(function()
        frame:RegisterEvent(eventName)
    end)
end

frame:SetScript("OnEvent", function(self, event, ...)
    if not FB.initialized then
        return
    end

    local value = ...

    if event == "PLAYER_ENTERING_WORLD" then
        FB.Tracker.firstScan = true
        FB:ScanPersonalBuffs()

    elseif event == "UNIT_AURA" then
        if value == "player" then
            FB:ScanPersonalBuffs()
        end

    elseif event == "CHAT_MSG_MONSTER_YELL"
        or event == "CHAT_MSG_MONSTER_SAY"
        or event == "CHAT_MSG_SYSTEM" then

        FB:CheckAnnouncement(value)
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized then
        return
    end

    FB.Tracker.elapsed =
        FB.Tracker.elapsed + (elapsed or 0)

    if FB.Tracker.elapsed >= FB.Config.updateInterval then
        FB.Tracker.elapsed = 0
        FB:ScanPersonalBuffs()
    end
end)

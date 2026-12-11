
local FB = ForeverBuffs

FB.Tracker = {
    personal = {},
    observed = {},
    elapsed = 0,
    firstScan = true,
    lastAnnouncement = {},
    pending = {},
    confirmed = {},
    scans = 0,
}

function FB:InitializeTracker()
    self.db.timers =
        self.db.timers or {}

    self.db.cooldowns =
        self.db.cooldowns or {}

    self.db.personalHistory =
        self.db.personalHistory or {}
end

function FB:GetCurrentTime()
    return time()
end

function FB:GetTimer(buffKey)
    if not self.db
        or not self.db.timers then

        return nil
    end

    return self.db.timers[buffKey]
end

function FB:GetCooldownRemaining(buffKey)
    local timer =
        self:GetTimer(buffKey)

    local cooldown =
        self:GetCooldown(buffKey)

    if not timer
        or not timer.lastDrop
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

function FB:GetPersonalRemaining(buffKey)
    local personal =
        self.Tracker.personal[buffKey]

    if not personal
        or not personal.active
        or not personal.expires
        or personal.expires <= 0 then

        return nil
    end

    local remaining =
        personal.expires - GetTime()

    if remaining <= 0 then
        return nil
    end

    return remaining
end

function FB:HasPersonalBuff(buffKey)
    local personal =
        self.Tracker.personal[buffKey]

    return personal ~= nil
        and personal.active == true
end

function FB:RecordBuffDrop(
    buffKey,
    timestamp,
    source,
    identityVerified
)
    if not self.initialized
        or not self.db.enabled then

        return false
    end

    if not self:GetBuffConfig(buffKey)
        or not self:IsBuffAvailable(buffKey) then

        return false
    end

    timestamp = tonumber(timestamp)
    source = source or "Unknown"

    local now = self:GetCurrentTime()

    if not timestamp
        or timestamp > now
        or timestamp < now - 86400 then

        return false
    end

    self.db.timers =
        self.db.timers or {}

    local previous =
        self.db.timers[buffKey]

    if previous
        and previous.lastDrop
        and timestamp
            <= previous.lastDrop + 60 then

        return false
    end

    local timer = {
        lastDrop = timestamp,
        source = source,
        faction = self.faction,

        realm = GetRealmName()
            or "Unknown",

        identityVerified =
            identityVerified == true,
    }

    if source == "Local"
        and self.GetCurrentLayer then

        timer.layer =
            self:GetCurrentLayer()
            or "Unknown"
    else
        timer.layer = "Unknown"
    end

    self.db.timers[buffKey] = timer

    self.Tracker.confirmed[buffKey] = {
        timestamp = timestamp,
        source = source,

        identityVerified =
            identityVerified == true,
    }

    self.Tracker.pending[buffKey] = nil

    if self.OnBuffRecorded then
        self:OnBuffRecorded(
            buffKey,
            timestamp,
            source
        )
    end

    if source == "Local"
        and self.BroadcastTimer then

        self:BroadcastTimer(buffKey)
    end

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:SetPendingBuffDrop(
    buffKey,
    timestamp,
    identity,
    source
)
    if not self:GetBuffConfig(buffKey)
        or not self:IsBuffAvailable(buffKey) then

        return false
    end

    timestamp =
        tonumber(timestamp)
        or self:GetCurrentTime()

    local window =
        self.Config.detection.incomingWindow
        or 90

    self.Tracker.pending[buffKey] = {
        timestamp = timestamp,
        identity = identity or buffKey,
        source = source or "Unknown",
        expires = timestamp + window,
    }

    return true
end

function FB:GetPendingBuffDrop(buffKey)
    local pending =
        self.Tracker.pending[buffKey]

    if not pending then
        return nil
    end

    if self:GetCurrentTime()
        > pending.expires then

        self.Tracker.pending[buffKey] =
            nil

        return nil
    end

    return pending
end

function FB:IdentifyPersonalAura(aura)
    if type(aura) ~= "table" then
        return nil
    end

    local spellID =
        aura.spellId
        or aura.spellID

    local buffKey, config =
        self:GetBuffBySpellID(spellID)

    -- Fall back to the actual aura name
    -- if the spell ID is not recognized.

    if not buffKey
        and self.GetBuffByName then

        buffKey, config =
            self:GetBuffByName(aura.name)
    end

    if not buffKey or not config then
        return nil
    end

    -- Avoid accepting a candidate spell
    -- ID if its aura name contradicts
    -- the expected buff name.

    if config.auraVerified == false
        and aura.name
        and string.lower(aura.name)
            ~= string.lower(config.buffName) then

        return nil
    end

    return buffKey, config
end

function FB:SavePersonalObservation(
    buffKey,
    aura,
    reason
)
    self.db.personalHistory =
        self.db.personalHistory or {}

    local entry = {
        buff = buffKey,
        name = aura.name,
        timestamp = self:GetCurrentTime(),
        spellID = aura.spellID,
        duration = aura.duration,
        reason = reason,
        faction = self.faction,

        realm = GetRealmName()
            or "Unknown",

        zone = GetRealZoneText()
            or "Unknown",
    }

    table.insert(
        self.db.personalHistory,
        entry
    )

    while #self.db.personalHistory
        > 250 do

        table.remove(
            self.db.personalHistory,
            1
        )
    end
end

function FB:OnPersonalBuffGained(
    buffKey,
    aura,
    reason
)
    self:SavePersonalObservation(
        buffKey,
        aura,
        reason or "gained"
    )

    self.Tracker.observed[buffKey] = {
        timestamp = self:GetCurrentTime(),
        spellID = aura.spellID,
        duration = aura.duration,
        reason = reason or "gained",
    }

    -- Personal aura detection does not
    -- independently confirm a world drop.
    --
    -- NPCDetection will correlate the
    -- aura with observed announcements.

    if self.OnPersonalBuffObserved then
        self:OnPersonalBuffObserved(
            buffKey,
            aura,
            reason
        )
    end
end

function FB:OnPersonalBuffLost(buffKey)
    self.Tracker.observed[buffKey] =
        nil

    if self.OnPersonalBuffRemoved then
        self:OnPersonalBuffRemoved(
            buffKey
        )
    end
end

function FB:ScanPersonalBuffs()
    if not self.initialized then
        return false
    end

    if not C_UnitAuras
        or type(
            C_UnitAuras.GetAuraDataByIndex
        ) ~= "function" then

        return false
    end

    local previous =
        self.Tracker.personal

    local found = {}

    for index = 1, 255 do
        local success, aura = pcall(
            C_UnitAuras.GetAuraDataByIndex,
            "player",
            index,
            "HELPFUL"
        )

        if not success then
            return false
        end

        if not aura then
            break
        end

        local buffKey, config =
            self:IdentifyPersonalAura(aura)

        if buffKey and config then
            found[buffKey] = {
                active = true,

                name = aura.name
                    or config.buffName,

                spellID = aura.spellId
                    or aura.spellID,

                duration =
                    aura.duration
                    or config.duration,

                expires =
                    aura.expirationTime
                    or 0,

                icon = aura.icon
                    or config.icon,

                auraInstanceID =
                    aura.auraInstanceID,
            }
        end
    end

    self.Tracker.personal = found

    self.Tracker.scans =
        self.Tracker.scans + 1

    for buffKey, aura in pairs(found) do
        local old = previous[buffKey]

        local newlyApplied =
            not old
            or not old.active

        local refreshed = false

        if old
            and aura.expires
            and old.expires
            and aura.expires > 0
            and old.expires > 0 then

            refreshed =
                aura.expires
                    > old.expires + 30
        end

        if self.Tracker.firstScan then

            -- Record existing buffs for
            -- diagnostics, not global drops.

            self:SavePersonalObservation(
                buffKey,
                aura,
                "initial"
            )

        elseif newlyApplied then

            self:OnPersonalBuffGained(
                buffKey,
                aura,
                "gained"
            )

        elseif refreshed then

            self:OnPersonalBuffGained(
                buffKey,
                aura,
                "refreshed"
            )
        end
    end

    if not self.Tracker.firstScan then
        for buffKey in pairs(previous) do
            if not found[buffKey] then
                self:OnPersonalBuffLost(
                    buffKey
                )
            end
        end
    end

    self.Tracker.firstScan = false

    return true
end

function FB:CheckAnnouncement(
    message,
    sender,
    event
)
    if not self.db.enabled
        or type(message) ~= "string" then

        return
    end

    local text =
        string.lower(message)

    local buffKey

    if string.find(
        text,
        "might of stormwind",
        1,
        true
    ) then

        buffKey = "stormwind"

    elseif string.find(
        text,
        "rend blackhand",
        1,
        true
    ) or string.find(
        text,
        "warchief's blessing",
        1,
        true
    ) then

        buffKey = "warchief"

    elseif string.find(
        text,
        "onyxia",
        1,
        true
    ) or string.find(
        text,
        "nefarian",
        1,
        true
    ) or string.find(
        text,
        "rallying cry",
        1,
        true
    ) then

        buffKey = "onyxia"
    end

    if not buffKey
        or not self:IsBuffAvailable(buffKey) then

        return
    end

    local now = self:GetCurrentTime()

    local previous =
        self.Tracker.lastAnnouncement[
            buffKey
        ]

    if previous
        and now - previous < 10 then

        return
    end

    self.Tracker.lastAnnouncement[
        buffKey
    ] = now

    -- Unverified candidate dialogue is
    -- stored locally, never broadcast.

    self.Tracker.observed[buffKey] =
        self.Tracker.observed[buffKey]
        or {}

    self.Tracker.observed[
        buffKey
    ].announcement = {
        timestamp = now,
        sender = sender,
        message = message,
        event = event,
        verified = false,
    }
end

function FB:ShowStatus()
    self:ScanPersonalBuffs()

    self:Print(
        "ForeverBuffs v"
        .. tostring(self.version)
    )

    self:Print(
        "Faction: "
        .. tostring(self.faction)
    )

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        local config =
            self:GetBuffConfig(buffKey)

        local timer =
            self:GetTimer(buffKey)

        local cooldown =
            self:GetCooldown(buffKey)

        local remaining =
            self:GetCooldownRemaining(
                buffKey
            )

        local personal =
            self:GetPersonalRemaining(
                buffKey
            )

        self:Print(
            "----- "
            .. config.buffName
            .. " -----"
        )

        if type(cooldown) ~= "number" then
            self:Print(
                "Cooldown: Unknown"
            )

        elseif remaining == nil then
            self:Print(
                "Cooldown: Waiting for data"
            )

        elseif remaining <= 0 then
            self:Print(
                "Cooldown: Estimated ready"
            )

        else
            self:Print(
                "Cooldown: "
                .. self:FormatTime(
                    remaining
                )
            )
        end

        if personal then
            self:Print(
                "Personal buff: "
                .. self:FormatTime(
                    personal
                )
            )

        elseif self:HasPersonalBuff(
            buffKey
        ) then

            self:Print(
                "Personal buff: Active"
            )

        else
            self:Print(
                "Personal buff: Not active"
            )
        end

        if timer and timer.lastDrop then
            self:Print(
                "Last drop: "
                .. date(
                    "%m/%d %H:%M:%S",
                    timer.lastDrop
                )
            )

            self:Print(
                "Source: "
                .. tostring(timer.source)
            )
        else
            self:Print(
                "Last drop: Unknown"
            )
        end
    end
end

function FB:ShowTrackerStatus()
    self:Print("Tracker: Active")

    self:Print(
        "Aura scans: "
        .. self.Tracker.scans
    )

    self:Print(
        "Supported faction buffs: "
        .. #self:GetAvailableBuffs()
    )

    self:Print(
        "Saved personal observations: "
        .. #(self.db.personalHistory or {})
    )

    self:ShowStatus()
end

function FB:ShowAuraDiagnostics()
    if not C_UnitAuras
        or type(
            C_UnitAuras.GetAuraDataByIndex
        ) ~= "function" then

        self:Print(
            "Aura API unavailable."
        )

        return
    end

    self:Print(
        "----- Active Player Auras -----"
    )

    local count = 0

    for index = 1, 255 do
        local success, aura = pcall(
            C_UnitAuras.GetAuraDataByIndex,
            "player",
            index,
            "HELPFUL"
        )

        if not success then
            self:Print(
                "Aura scan failed."
            )

            return
        end

        if not aura then
            break
        end

        count = count + 1

        local spellID =
            aura.spellId
            or aura.spellID
            or 0

        local buffKey =
            self:IdentifyPersonalAura(aura)

        local recognized = ""

        if buffKey then
            recognized =
                " | Recognized: "
                .. buffKey
        end

        self:Print(
            tostring(aura.name)
            .. " | ID: "
            .. tostring(spellID)
            .. " | Duration: "
            .. tostring(aura.duration or 0)
            .. "s"
            .. recognized
        )
    end

    self:Print(
        "Total active auras: "
        .. count
    )
end

function FB:ShowPersonalHistory(limit)
    limit = tonumber(limit) or 10

    limit = math.max(
        1,
        math.min(50, math.floor(limit))
    )

    local history =
        self.db.personalHistory or {}

    self:Print(
        "----- Personal Buff History -----"
    )

    if #history == 0 then
        self:Print(
            "No observations recorded."
        )

        return
    end

    local first =
        math.max(1, #history - limit + 1)

    for index = #history, first, -1 do
        local entry = history[index]

        self:Print(
            date(
                "%m/%d %H:%M:%S",
                entry.timestamp
            )
            .. " | "
            .. tostring(
                entry.name or entry.buff
            )
            .. " | ID: "
            .. tostring(entry.spellID)
            .. " | "
            .. tostring(entry.reason)
        )
    end
end

SLASH_FOREVERBUFFSTRACKER1 =
    "/fbtracker"

SlashCmdList["FOREVERBUFFSTRACKER"] =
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
            FB:ShowTrackerStatus()

        elseif command == "scan" then
            if FB:ScanPersonalBuffs() then
                FB:Print(
                    "Personal buff scan complete."
                )

                FB:ShowStatus()
            else
                FB:Print(
                    "Personal buff scan failed."
                )
            end

        elseif command == "auras" then
            FB:ShowAuraDiagnostics()

        elseif command == "history" then
            FB:ShowPersonalHistory(
                argument
            )

        else
            FB:Print("/fbtracker status")
            FB:Print("/fbtracker scan")
            FB:Print("/fbtracker auras")
            FB:Print("/fbtracker history 10")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UNIT_AURA")
frame:RegisterEvent("CHAT_MSG_MONSTER_YELL")
frame:RegisterEvent("CHAT_MSG_MONSTER_SAY")
frame:RegisterEvent("CHAT_MSG_SYSTEM")

frame:SetScript(
    "OnEvent",
    function(self, event, ...)
        if not FB.initialized then
            return
        end

        if event == "PLAYER_LOGIN" then
            FB:InitializeTracker()

            FB.Tracker.firstScan = true

            FB:ScanPersonalBuffs()

        elseif event == "PLAYER_ENTERING_WORLD" then
            FB.Tracker.firstScan = true

            FB:ScanPersonalBuffs()

        elseif event == "UNIT_AURA" then
            local unit = select(1, ...)

            if unit == "player" then
                FB:ScanPersonalBuffs()
            end

        else
            local message = select(1, ...)
            local sender = select(2, ...)

            FB:CheckAnnouncement(
                message,
                sender,
                event
            )
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        FB.Tracker.elapsed =
            FB.Tracker.elapsed + elapsed

        if FB.Tracker.elapsed < 1 then
            return
        end

        FB.Tracker.elapsed = 0

        if FB.db.enabled then
            FB:ScanPersonalBuffs()
        end

        local now = FB:GetCurrentTime()

        for buffKey, pending in pairs(
            FB.Tracker.pending
        ) do
            if now > pending.expires then
                FB.Tracker.pending[
                    buffKey
                ] = nil
            end
        end
    end
)

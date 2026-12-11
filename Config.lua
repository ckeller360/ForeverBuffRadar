
local FB = ForeverBuffs

FB.Config = {
    updateInterval = 1,
    syncInterval = 60,
    syncPrefix = "ForeverBuffs",
    protocolVersion = 1,

    alertThresholds = {
        900,
        300,
        60,
    },

    detection = {
        incomingWindow = 90,
        confirmationWindow = 120,

        candidatePhrases = {
            "head of onyxia",
            "onyxia has been slain",
            "onyxia, has been slain",
            "rallying cry of the dragonslayer",
            "rallying cry of your dragon slayers",
            "nefarian",
            "rend blackhand",
            "warchief's blessing",
        },
    },
}

-- Supported world buffs.

FB.Buffs = {
    onyxia = {
        name = "Onyxia",
        shortName = "Dragonslayer",

        buffName =
            "Rallying Cry of the Dragonslayer",

        spellID = 22888,

        duration = 7200,

        cooldown = 21600,
        cooldownVerified = false,

        icon =
            "Interface\\Icons\\INV_Misc_Head_Dragon_01",

        cities = {
            Horde = "Orgrimmar",
            Alliance = "Stormwind City",
        },

        factions = {
            Horde = true,
            Alliance = true,
        },

        color = {
            r = 1,
            g = 0.65,
            b = 0.15,
        },
    },

    warchief = {
        name = "Warchief's Blessing",
        shortName = "Warchief",

        buffName = "Warchief's Blessing",

        spellID = 16609,

        duration = 3600,

        -- Unknown until verified on Forever.
        cooldown = nil,
        cooldownVerified = false,

        icon =
            "Interface\\Icons\\Spell_Arcane_TeleportOrgrimmar",

        cities = {
            Horde = "Orgrimmar",
        },

        factions = {
            Horde = true,
            Alliance = false,
        },

        color = {
            r = 0.85,
            g = 0.25,
            b = 0.25,
        },
    },
}

FB.BuffOrder = {
    "onyxia",
    "warchief",
}

-- NPC dialogue captured on WoW Forever.
-- Announcement text is observed.
-- Exact buff application timing remains
-- subject to in-game verification.

FB.AnnouncementRules = {
    Horde = {
        {
            sender = "Overlord Runthak",

            buffKey = "onyxia",
            identity = "onyxia",
            stage = "incoming",

            message =
                "People of the Horde, "
                .. "citizens of Orgrimmar, "
                .. "come, gather round and "
                .. "celebrate a hero of the Horde. "
                .. "On this day, they, under the "
                .. "auspices of our glorious Warchief, "
                .. "laid a mortal blow against the "
                .. "Black Dragonflight. "
                .. "The brood mother, Onyxia, "
                .. "has been slain!",

            observed = true,
            timingVerified = false,
        },

        {
            sender = "Overlord Runthak",

            buffKey = "onyxia",
            identity = "dragonslayer",
            stage = "release",

            message =
                "Bear witness to the undeniable "
                .. "power of your Warchief! "
                .. "Be lifted by the rallying cry "
                .. "of your dragon slayers!",

            observed = true,
            timingVerified = false,
        },

        {
            sender = "Thrall",

            buffKey = "warchief",
            identity = "warchief",
            stage = "incoming",

            message =
                "Honor your heroes! "
                .. "On this day, they have dealt "
                .. "a great blow against one of "
                .. "our most hated enemies! "
                .. "The false Warchief, "
                .. "Rend Blackhand, has fallen!",

            observed = true,
            timingVerified = false,
        },
    },

    Alliance = {},
}

function FB:GetBuffConfig(buffKey)
    if not buffKey then
        return nil
    end

    return self.Buffs[buffKey]
end

function FB:GetBuffName(buffKey)
    local buff =
        self:GetBuffConfig(buffKey)

    if not buff then
        return "Unknown buff"
    end

    return buff.buffName
        or buff.name
end

function FB:GetBuffDuration(buffKey)
    local buff =
        self:GetBuffConfig(buffKey)

    if not buff then
        return nil
    end

    return buff.duration
end

function FB:GetCooldown(buffKey)
    local buff =
        self:GetBuffConfig(buffKey)

    if not buff then
        return nil
    end

    if self.db
        and self.db.cooldowns then

        local custom = tonumber(
            self.db.cooldowns[buffKey]
        )

        if custom and custom > 0 then
            return custom
        end
    end

    return buff.cooldown
end

function FB:GetBuffCity(buffKey)
    local buff =
        self:GetBuffConfig(buffKey)

    if not buff
        or not buff.cities then

        return nil
    end

    return buff.cities[self.faction]
end

function FB:IsBuffAvailable(buffKey)
    local buff =
        self:GetBuffConfig(buffKey)

    if not buff then
        return false
    end

    if not buff.factions then
        return true
    end

    return buff.factions[
        self.faction
    ] == true
end

function FB:GetAvailableBuffs()
    local available = {}

    for _, buffKey in ipairs(
        self.BuffOrder
    ) do
        if self:IsBuffAvailable(
            buffKey
        ) then

            table.insert(
                available,
                buffKey
            )
        end
    end

    return available
end

function FB:GetBuffBySpellID(spellID)
    spellID = tonumber(spellID)

    if not spellID then
        return nil
    end

    for _, buffKey in ipairs(
        self.BuffOrder
    ) do
        local buff =
            self.Buffs[buffKey]

        if buff.spellID == spellID then
            return buffKey, buff
        end
    end

    return nil
end

function FB:GetAnnouncementRules()
    return self.AnnouncementRules[
        self.faction
    ] or {}
end

function FB:FormatTime(seconds)
    if type(seconds) ~= "number" then
        return "--:--:--"
    end

    seconds = math.max(
        0,
        math.floor(seconds)
    )

    local hours =
        math.floor(seconds / 3600)

    local minutes =
        math.floor(
            (seconds % 3600) / 60
        )

    local remaining =
        seconds % 60

    return string.format(
        "%02d:%02d:%02d",
        hours,
        minutes,
        remaining
    )
end

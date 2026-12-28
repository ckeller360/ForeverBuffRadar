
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
        duplicateWindow = 120,
        requireFreshAura = true,

        candidatePhrases = {
            "head of onyxia",
            "onyxia has been slain",
            "onyxia, has been slain",
            "rallying cry of the dragonslayer",
            "rallying cry of your dragon slayers",
            "nefarian",
            "rend blackhand",
            "warchief's blessing",
            "might of stormwind",
        },
    },

    community = {
        allianceTestingRequired = true,
        allowCustomCooldowns = true,
        allowCustomNPCRules = true,
        requireRuleVerification = true,
    },
}

-- World buff definitions.

FB.Buffs = {
    onyxia = {
        name = "Onyxia",
        shortName = "Dragonslayer",
        buffName = "Rallying Cry of the Dragonslayer",

        spellID = 22888,

        spellIDs = {
            22888,
        },

        auraVerified = true,
        duration = 7200,
        cooldown = 21600,
        cooldownVerified = false,

        sharedAura = true,

        identities = {
            "onyxia",
            "nefarian",
        },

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

        spellIDs = {
            16609,
        },

        auraVerified = true,
        duration = 3600,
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

    stormwind = {
        name = "Might of Stormwind",
        shortName = "Stormwind",
        buffName = "Might of Stormwind",

        spellID = 460940,

        -- Candidate IDs require
        -- Alliance client verification.

        spellIDs = {
            460939,
            460940,
            1304678,
        },

        auraVerified = false,
        duration = 3600,
        durationVerified = false,
        cooldown = nil,
        cooldownVerified = false,

        icon =
            "Interface\\Icons\\Spell_Arcane_TeleportStormWind",

        cities = {
            Alliance = "Stormwind City",
        },

        factions = {
            Horde = false,
            Alliance = true,
        },

        color = {
            r = 0.25,
            g = 0.50,
            b = 1,
        },
    },
}

FB.BuffOrder = {
    "onyxia",
    "warchief",
    "stormwind",
}

-- Potential distribution locations.
-- These do not independently establish
-- a new world buff drop.

FB.BuffDistributionZones = {
    Horde = {
        "Orgrimmar",
        "Undercity",
        "Thunder Bluff",
        "The Barrens",
        "Barrens",
        "Crossroads",
        "Razor Hill",
        "The Crossroads",
    },

    Alliance = {
        "Stormwind City",
        "Stormwind",
        "Ironforge",
        "Darnassus",
        "Goldshire",
        "Lakeshire",
        "Sentinel Hill",
        -- Crier distribution zones (the NPC evidence remains mandatory).
        "Elwynn Forest",
        "Redridge Mountains",
        "Westfall",
    },
}

-- Candidate NPCs.
-- Being listed here does not authorize
-- automatic world buff broadcasts.

FB.CandidateNPCs = {
    Horde = {
        "Thrall",
        "Overlord Runthak",
        "High Overlord Saurfang",
        "Herald of Thrall",
    },

    Alliance = {
        "Highlord Bolvar Fordragon",
        "Major Mattingly",
        "Field Marshal Afrasiabi",
        "Stormwind Crier",
        "Master Mathias Shaw",
    },
}

-- Observed Horde and database-backed Alliance announcement rules.
--
-- Required phrases must all appear.
-- Variable player names are permitted.
-- NPC sender matching remains mandatory.
--
-- Alliance Stormwind Crier phrases come from the Forever NPC database.
-- Live timing and cross-client incoming delivery still require validation.

FB.AnnouncementRules = {
    Horde = {
        {
            id = "horde_onyxia_incoming",

            sender = "Overlord Runthak",

            senders = {
                "Overlord Runthak",
            },

            buffKey = "onyxia",
            identity = "onyxia",
            stage = "incoming",

            matchMode = "all",

            requiredPhrases = {
                "people of the horde",
                "citizens of orgrimmar",
                "black dragonflight",
                "the brood mother",
                "onyxia",
                "has been slain",
            },

            excludedPhrases = {
                "nefarian",
                "rend blackhand",
            },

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
            allowBroadcast = true,
            requireFreshAura = true,
        },

        {
            id = "horde_dragonslayer_release",

            sender = "Overlord Runthak",

            senders = {
                "Overlord Runthak",
            },

            buffKey = "onyxia",
            identity = "dragonslayer",
            stage = "release",

            matchMode = "all",

            requiredPhrases = {
                "bear witness",
                "undeniable power",
                "your warchief",
                "rallying cry",
                "dragon slayers",
            },

            message =
                "Bear witness to the undeniable "
                .. "power of your Warchief! "
                .. "Be lifted by the rallying cry "
                .. "of your dragon slayers!",

            observed = true,
            timingVerified = false,

            requirePending = true,
            allowBroadcast = false,
            requireFreshAura = true,
        },

        {
            id = "horde_warchief_incoming",

            sender = "Thrall",

            senders = {
                "Thrall",
            },

            buffKey = "warchief",
            identity = "warchief",
            stage = "incoming",

            matchMode = "all",

            requiredPhrases = {
                "false warchief",
                "rend blackhand",
                "has fallen",
            },

            message =
                "Honor your heroes! "
                .. "On this day, they have dealt "
                .. "a great blow against one of "
                .. "our most hated enemies! "
                .. "The false Warchief, "
                .. "Rend Blackhand, has fallen!",

            observed = true,
            timingVerified = false,
            allowBroadcast = true,
            requireFreshAura = true,
        },
    },

    Alliance = {
        -- Reference: wowhead.com/forever/npc=269863/stormwind-crier
        -- Match only the specific Rend announcement, never generic news.
        {
            id = "alliance_stormwind_incoming",
            sender = "Stormwind Crier",
            buffKey = "stormwind",
            identity = "stormwind",
            stage = "incoming",
            requiredPhrases = {
                "great heroes of the alliance",
                "slain rend blackhand",
                "dark horde",
            },
            observed = true,
            timingVerified = false,
            allowBroadcast = false,
            requireFreshAura = true,
        },
        {
            id = "alliance_stormwind_release",
            sender = "Stormwind Crier",
            buffKey = "stormwind",
            identity = "stormwind",
            stage = "release",
            requiredPhrases = {
                "carry his blessing forth",
                "glory of your king",
                "city of stormwind",
            },
            observed = true,
            timingVerified = false,
            allowBroadcast = false,
            requirePending = true,
            requireFreshAura = true,
        },
    },
}

-- Community configuration defaults.
-- Custom rules remain local until
-- independently reviewed and verified.

FB.CommunityDefaults = {
    Horde = {
        setupRequired = false,
        captureAnnouncements = true,
    },

    Alliance = {
        setupRequired = true,
        captureAnnouncements = true,
    },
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

function FB:GetCooldownOverrides()
    self.db.scopedCooldowns = self.db.scopedCooldowns or {}
    local scope = self:GetTrackerScope()
    self.db.scopedCooldowns[scope] = self.db.scopedCooldowns[scope] or {}
    return self.db.scopedCooldowns[scope]
end

function FB:GetCooldown(buffKey)
    return nil -- Live-only tracking; retain saved overrides for rollback.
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

        for _, candidateID in ipairs(
            buff.spellIDs or {}
        ) do
            if candidateID == spellID then
                return buffKey, buff
            end
        end
    end

    return nil
end

function FB:GetBuffByName(name)
    if type(name) ~= "string" then
        return nil
    end

    name = string.lower(name)

    for _, buffKey in ipairs(
        self.BuffOrder
    ) do
        local buff =
            self.Buffs[buffKey]

        if string.lower(buff.buffName)
            == name then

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

function FB:GetCandidateNPCs()
    return self.CandidateNPCs[
        self.faction
    ] or {}
end

function FB:GetDistributionZones()
    return self.BuffDistributionZones[
        self.faction
    ] or {}
end

function FB:GetCommunityDefaults()
    return self.CommunityDefaults[
        self.faction
    ] or {}
end

function FB:RequiresCommunitySetup()
    local defaults =
        self:GetCommunityDefaults()

    return defaults.setupRequired == true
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

-- Experimental alert policy. Existing wire protocol and storage are unchanged.
function FB:AllowRemoteBuffAlert(kind)
    if self.db.remoteAlertsEverywhere == true then return true end
    if kind ~= "incoming" then return false end
    local zone = GetRealZoneText and GetRealZoneText() or ""
    local sub = GetSubZoneText and GetSubZoneText() or ""
    for _, name in ipairs(self:GetDistributionZones()) do
        if zone == name or sub == name then return true end
    end
    return false
end

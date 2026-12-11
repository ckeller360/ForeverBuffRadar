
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
}

FB.Buffs = {
    onyxia = {
        enabled = true,
        name = "Onyxia",
        buffName = "Rallying Cry of the Dragonslayer",
        spellID = 22888,
        duration = 7200,
        cooldown = 21600,
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",

        factions = {
            Horde = {
                city = "Orgrimmar",
            },
            Alliance = {
                city = "Stormwind City",
            },
        },

        detection = {
            buffNames = {
                "Rallying Cry of the Dragonslayer",
            },

            candidatePhrases = {
                "head of onyxia",
                "onyxia has been slain",
                "rallying cry of the dragonslayer",
            },
        },
    },
}

FB.BuffOrder = {
    "onyxia",
}

function FB:GetBuffConfig(buffKey)
    return self.Buffs[buffKey]
end

function FB:GetCooldown(buffKey)
    local config = self:GetBuffConfig(buffKey)

    if not config then
        return 0
    end

    if self.db and self.db.cooldowns then
        return self.db.cooldowns[buffKey]
            or config.cooldown
    end

    return config.cooldown
end

function FB:GetBuffDuration(buffKey)
    local config = self:GetBuffConfig(buffKey)
    return config and config.duration or 0
end

function FB:GetBuffCity(buffKey)
    local config = self:GetBuffConfig(buffKey)

    if not config or not config.factions then
        return nil
    end

    local faction = config.factions[self.faction]

    return faction and faction.city or nil
end

function FB:FormatTime(seconds)
    seconds = math.max(0, math.floor(seconds or 0))

    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(
        (seconds % 3600) / 60
    )
    local secs = seconds % 60

    return string.format(
        "%02d:%02d:%02d",
        hours,
        minutes,
        secs
    )
end

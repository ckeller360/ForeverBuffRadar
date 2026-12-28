
ForeverBuffs = ForeverBuffs or {}

local FB = ForeverBuffs

FB.name = "ForeverBuffRadar"
FB.version = "0.1.5.5"
FB.initialized = false

FB.defaults = {
    schemaVersion = 2,

    -- General
    enabled = true,
    locked = false,

    castBarEnabled = true,
    castBarLocked = false,
    castBarScale = 1,
    castBarX = 0,
    castBarY = 160,

    -- Appearance
    scale = 1,
    uiOpacity = 0.85,
    compactMode = true,
    radarExpanded = false,
    showPersonal = true,
    showSource = true,
    showMinimap = true,
    uiHidden = false,

    uiWidth = 280,
    uiHeight = 220,

    minimapAngle = 225,

    position = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    },

    -- Notifications
    soundAlerts = true,
    chatAlerts = true,
    screenAlerts = true,
    incomingAlerts = true,
    confirmedAlerts = true,
    reportedAlerts = true,
    cooldownAlerts = false,

    -- Communication
    syncEnabled = true,
    broadcastEnabled = true,
    networkEnabled = true,
    historySharing = true,
    communityVisible = false,
    communityShareZone = false,
    realmMode = "auto",

    -- Layer tracking
    layerTrackingEnabled = false,

    -- Timer storage
    timers = {},
    scopedTimers = {},
    cooldowns = {},

    -- Observation history
    personalHistory = {},
    dropHistory = {},
    communityHistory = {},
    announcementHistory = {},
    npcHistory = {},
    broadcastHistory = {},
    networkReports = {},
    verificationHistory = {},

    -- Synchronization
    syncReports = {},

    -- Community configuration
    communityRules = {},
    communityAuras = {},

    -- Layer storage
    layerTimers = {},

    -- Calibration
    calibration = {},
}

local function ApplyDefaults(
    target,
    defaults
)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end

            ApplyDefaults(
                target[key],
                value
            )

        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function ClampNumber(
    value,
    default,
    minimum,
    maximum
)
    value = tonumber(value)

    if not value
        or value ~= value then

        value = default
    end

    return math.max(
        minimum,
        math.min(maximum, value)
    )
end

function FB:Print(message)
    local text =
        "|cFFFFD700[ForeverBuffRadar]|r "
        .. tostring(message)

    if DEFAULT_CHAT_FRAME
        and DEFAULT_CHAT_FRAME.AddMessage then

        DEFAULT_CHAT_FRAME:AddMessage(text)

    elseif print then
        print(text)
    end
end

function FB:ValidateSavedSettings()
    self.db.scale = ClampNumber(
        self.db.scale,
        0.80,
        0.50,
        1.50
    )

    self.db.uiOpacity = ClampNumber(
        self.db.uiOpacity,
        0.50,
        0,
        1
    )

    self.db.uiWidth = ClampNumber(
        self.db.uiWidth,
        280,
        250,
        700
    )

    self.db.uiHeight = ClampNumber(
        self.db.uiHeight,
        220,
        165,
        800
    )

    self.db.minimapAngle = ClampNumber(
        self.db.minimapAngle,
        225,
        -360,
        360
    )

    local booleanSettings = {
        "enabled",
        "locked",
        "compactMode",
        "showPersonal",
        "showSource",
        "showMinimap",
        "uiHidden",

        "soundAlerts",
        "chatAlerts",
        "screenAlerts",
        "incomingAlerts",
        "confirmedAlerts",
        "reportedAlerts",
        "cooldownAlerts",

        "syncEnabled",
        "broadcastEnabled",
        "networkEnabled",
        "communityVisible",
        "communityShareZone",
        "layerTrackingEnabled",
    }

    for _, key in ipairs(
        booleanSettings
    ) do
        if type(self.db[key]) ~= "boolean" then
            self.db[key] =
                self.defaults[key]
        end
    end

    local validPoints = {
        TOPLEFT = true,
        TOP = true,
        TOPRIGHT = true,
        LEFT = true,
        CENTER = true,
        RIGHT = true,
        BOTTOMLEFT = true,
        BOTTOM = true,
        BOTTOMRIGHT = true,
    }

    local position =
        self.db.position

    if not validPoints[position.point] then
        position.point = "CENTER"
    end

    if not validPoints[
        position.relativePoint
    ] then
        position.relativePoint =
            position.point
    end

    position.x = ClampNumber(
        position.x,
        0,
        -10000,
        10000
    )

    position.y = ClampNumber(
        position.y,
        0,
        -10000,
        10000
    )

    for buffKey, cooldown in pairs(
        self.db.cooldowns
    ) do
        cooldown = tonumber(cooldown)

        if not cooldown
            or cooldown ~= cooldown
            or cooldown < 360
            or cooldown > 604800 then

            self.db.cooldowns[buffKey] =
                nil

        else
            self.db.cooldowns[buffKey] =
                math.floor(cooldown)
        end
    end
end

function FB:MigrateDatabase()
    local version =
        tonumber(self.db.schemaVersion)
        or 1

    if version < 2 then
        -- Tracker.lua handles migration
        -- of legacy timer records.

        self.db.scopedTimers =
            self.db.scopedTimers or {}

        self.db.syncReports =
            self.db.syncReports or {}

        self.db.communityRules =
            self.db.communityRules or {}

        self.db.communityAuras =
            self.db.communityAuras or {}

        self.db.schemaVersion = 2
    end
end

function FB:GetRealmIdentity()
    local mode = self.db and self.db.realmMode
    if mode == "pvp" then return "PvP" end
    if mode == "pve" then return "PvE" end
    local name = GetRealmName and GetRealmName()
    if type(name) == "string" and name:match("%S") then return name end
    name = GetNormalizedRealmName and GetNormalizedRealmName()
    if type(name) == "string" and name:match("%S") then return name end
    -- Preserve legacy blank-realm storage until a realm is explicitly selected.
    return ""
end

function FB:Initialize()
    if self.initialized then
        return
    end

    self.firstInstall = type(ForeverBuffsDB) ~= "table" or next(ForeverBuffsDB) == nil
    if type(ForeverBuffsDB) ~= "table" then
        ForeverBuffsDB = {}
    end

    -- Preserve the original schema
    -- version before applying defaults.

    if ForeverBuffsDB.schemaVersion == nil then
        ForeverBuffsDB.schemaVersion = 1
    end

    ApplyDefaults(
        ForeverBuffsDB,
        self.defaults
    )

    self.db = ForeverBuffsDB
    if self.db.wizardComplete == nil then self.db.wizardComplete = not self.firstInstall end

    self.player =
        UnitName("player")
        or "Unknown"

    self.faction =
        UnitFactionGroup("player")
        or "Unknown"

    self.realm =
        self:GetRealmIdentity()

    self:MigrateDatabase()
    self:ValidateSavedSettings()

    self.initialized = true

    self:Print(
        "v"
        .. self.version
        .. " loaded."
    )

    self:Print(
        "Faction: "
        .. self.faction
        .. " | Realm: "
        .. (self.realm ~= "" and self.realm or "Unknown (automatic local scope)")
    )

    self:Print(
        "Type /fb help for commands."
    )
end

function FB:SetEnabled(enabled)
    enabled = enabled == true

    self.db.enabled = enabled

    if not enabled then
        if self.Network then
            self.Network.queue = {}
        end

        if self.Broadcast then
            self.Broadcast.queue = {}
        end

        if self.NPC then
            self.NPC.pending = {}
        end

        if self.Tracker then
            self.Tracker.pending = {}
        end

        if self.Live then
            self.Live.announcements = {}
        end

        if self.Community then
            self.Community.pending = {}
            if self.PauseCommunityCapture then self:PauseCommunityCapture() end
        end

        if self.LeaveNetwork then
            self:LeaveNetwork()
        end

    else
        if self.db.networkEnabled
            and self.db.syncEnabled
            and self.JoinNetwork then

            self:JoinNetwork()
        end

        if self.Tracker then
            self.Tracker.firstScan = true
        end

        if self.ScanPersonalBuffs then
            self:ScanPersonalBuffs()
        end
    end

    if self.RefreshSettings then
        self:RefreshSettings()
    end

    if self.RefreshCommunitySetup then
        self:RefreshCommunitySetup()
    end

    if self.UpdateUI then
        self:UpdateUI()
    end

    self:Print(
        enabled
        and "ForeverBuffRadar enabled."
        or "ForeverBuffRadar disabled."
    )
end

function FB:ResetCurrentTimers()
    if not self.ResetScopedTimers then
        self:Print(
            "Scoped timer reset unavailable."
        )

        return false
    end

    self:ResetScopedTimers()

    self:Print(
        "Local timers cleared for "
        .. (self.realm ~= "" and self.realm or "Unknown (automatic local scope)")
        .. " / "
        .. self.faction
        .. "."
    )

    self:Print(
        "Personal buffs, remote reports, "
        .. "configuration and history preserved."
    )

    return true
end

function FB:ShowHelp()
    self:Print(
        "----- ForeverBuffRadar Commands -----"
    )

    self:Print(
        "/fb - Toggle tracker window"
    )

    self:Print(
        "/fb status - Show buff timers"
    )
    self:Print(
        "/fb realm - Show or select realm scope"
    )

    self:Print(
        "/fb settings - Open settings"
    )

    self:Print(
        "/fb sync - Request synchronization"
    )

    self:Print(
        "/fb lock - Lock or unlock window"
    )

    self:Print(
        "/fb on - Enable addon"
    )

    self:Print(
        "/fb off - Disable addon"
    )

    self:Print(
        "/fb test - Test local notification"
    )

    self:Print(
        "/fb reset confirm - Reset local timers"
    )

    self:Print(
        "/fb version - Show addon version"
    )

    self:Print(
        "----- Advanced Commands -----"
    )

    self:Print("/fbtracker")
    self:Print("/fbalerts")
    self:Print("/fbnetwork")
    self:Print("/fbsync")
    self:Print("/fbnpc")
    self:Print("/fblive")
    self:Print("/fbbroadcast")
    self:Print("/fblayer")
    self:Print("/fbverify")
    self:Print("/fbhistory")
    self:Print("/fbcalibrate")
    self:Print("/fbdiag")
    self:Print("/fbui")

    if self.faction == "Alliance" then
        self:Print(
            "/fbsetup - Alliance configuration"
        )
    end
end

SLASH_FOREVERBUFFS1 = "/fb"
SLASH_FOREVERBUFFS2 = "/foreverbuffs"

SlashCmdList["FOREVERBUFFS"] =
    function(msg)
        if not FB.initialized then
            FB:Print(
                "Addon is not initialized."
            )

            return
        end

        msg = string.lower(msg or "")

        msg = string.match(
            msg,
            "^%s*(.-)%s*$"
        )

        if msg == "" then
            if FB.ToggleUI then
                FB:ToggleUI()
            end

        elseif msg == "help" then
            FB:ShowHelp()

        elseif msg == "realm pvp" or msg == "realm pve" or msg == "realm auto" then
            FB.db.realmMode = msg:sub(7)
            FB:Print("Realm selection saved. Reloading to switch storage scope.")
            ReloadUI()

        elseif msg == "realm" then
            FB:Print("Realm: " .. (FB.realm ~= "" and FB.realm or "Unknown"))
            FB:Print("Use /fb realm pvp, /fb realm pve, or /fb realm auto.")

        elseif msg == "status" then
            if FB.ShowStatus then
                FB:ShowStatus()
            end

        elseif msg == "settings" then
            if FB.ToggleSettings then
                FB:ToggleSettings()
            end

        elseif msg == "sync" then
            if FB.RequestSync then
                FB:RequestSync()
            end

        elseif msg == "lock" then
            FB.db.locked =
                not FB.db.locked

            if FB.ApplyUISettings then
                FB:ApplyUISettings()
            end

            if FB.RefreshSettings then
                FB:RefreshSettings()
            end

            FB:Print(
                FB.db.locked
                and "Tracker locked."
                or "Tracker unlocked."
            )

        elseif msg == "on" then
            FB:SetEnabled(true)

        elseif msg == "off" then
            FB:SetEnabled(false)

        elseif msg == "test" then
            if FB.TestAlert then
                FB:TestAlert("incoming")
            end

        elseif msg == "reset" then
            FB:Print(
                "To reset locally confirmed "
                .. "timers for your current "
                .. "realm and faction, use:"
            )

            FB:Print(
                "/fb reset confirm"
            )

        elseif msg == "reset confirm" then
            FB:ResetCurrentTimers()

        elseif msg == "version" then
            FB:Print(
                "Version: "
                .. FB.version
            )

            FB:Print(
                "Database schema: "
                .. tostring(
                    FB.db.schemaVersion
                )
            )

        elseif msg == "setup" then
            if FB.OpenCommunitySetup then
                FB:OpenCommunitySetup()
            else
                FB:Print(
                    "Community setup unavailable."
                )
            end

        else
            FB:ShowHelp()
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        FB:Initialize()
    end
)


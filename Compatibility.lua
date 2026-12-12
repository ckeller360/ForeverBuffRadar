
local FB = ForeverBuffs

FB.Compatibility = {
    checked = false,
    errors = {},
    warnings = {},
    requiredFunctions = {
        "Initialize",
        "GetCurrentTime",
        "GetBuffConfig",
        "GetCooldown",
        "GetCooldownRemaining",
        "RecordBuffDrop",
        "ScanPersonalBuffs",
        "RequestSync",
        "SendAlert",
        "RecordIncomingDrop",
        "CaptureNPCMessage",
        "JoinNetwork",
        "HandleNetworkMessage",
        "GetCurrentLayer",
        "SubmitVerificationReport",
        "GetDropStatistics",
        "AnalyzeCooldown",
        "BroadcastIncomingDrop",
        "HandleIncomingBroadcast",
        "CreateUI",
        "UpdateUI",
        "ToggleUI",
        "ToggleSettings",
        "OpenCommunitySetup",
        "GetDisplayTimer",
        "GetDisplayCooldownRemaining",
        "GetLatestRemoteReport",
    },
}

function FB:AddCompatibilityError(message)
    local errors = self.Compatibility.errors

    errors[#errors + 1] = message
end

function FB:AddCompatibilityWarning(message)
    local warnings = self.Compatibility.warnings

    warnings[#warnings + 1] = message
end

function FB:CheckRequiredFunctions()
    for _, name in ipairs(
        self.Compatibility.requiredFunctions
    ) do
        if type(self[name]) ~= "function" then
            self:AddCompatibilityError(
                "Missing function: " .. name
            )
        end
    end
end

function FB:CheckClientAPIs()

if not C_UnitAuras
    or type(C_UnitAuras.GetAuraDataByIndex)
        ~= "function" then

    self:AddCompatibilityError(
        "Modern aura API unavailable."
    )
end



    if type(GetTime) ~= "function" then
        self:AddCompatibilityError(
            "GetTime API unavailable."
        )
    end

    if type(time) ~= "function" then
        self:AddCompatibilityError(
            "Timestamp API unavailable."
        )
    end

    if type(string.match) ~= "function" then
        self:AddCompatibilityError(
            "string.match unavailable."
        )
    end

    local modernSync =
        C_ChatInfo
        and type(
            C_ChatInfo.SendAddonMessage
        ) == "function"

    local legacySync =
        type(SendAddonMessage) == "function"

    if not modernSync and not legacySync then
        self:AddCompatibilityWarning(
            "Addon messaging API unavailable."
        )
    end

    if type(SendChatMessage) ~= "function" then
        self:AddCompatibilityError(
            "Chat messaging API unavailable."
        )
    end

    if type(JoinTemporaryChannel) ~= "function"
        and type(JoinChannelByName) ~= "function" then

        self:AddCompatibilityError(
            "Custom channel API unavailable."
        )
    end

    if type(GetChannelName) ~= "function" then
        self:AddCompatibilityError(
            "Channel lookup API unavailable."
        )
    end

    if type(PlaySound) ~= "function" then
        self:AddCompatibilityWarning(
            "Sound alerts may be unavailable."
        )
    end

    if not RaidWarningFrame
        and not UIErrorsFrame then

        self:AddCompatibilityWarning(
            "Screen alert frames unavailable."
        )
    end
end

function FB:CheckDatabase()
    if type(self.db) ~= "table" then
        self:AddCompatibilityError(
            "SavedVariables database unavailable."
        )

        return
    end

    local requiredTables = {
        "timers",
        "scopedTimers",
        "syncReports",
        "communityRules",
        "communityAuras",
        "cooldowns",
        "position",
        "dropHistory",
        "announcementHistory",
        "npcHistory",
        "networkReports",
        "layerTimers",
        "verificationHistory",
        "calibration",
        "broadcastHistory",
    }

    for _, name in ipairs(requiredTables) do
        if self.db[name] == nil then
            self.db[name] = {}

        elseif type(self.db[name]) ~= "table" then
            self:AddCompatibilityError(
                "Invalid database field: " .. name
            )
        end
    end
end

function FB:CheckFaction()
    local faction = self.faction

    if faction ~= "Horde"
        and faction ~= "Alliance" then

        self:AddCompatibilityError(
            "Unable to identify player faction."
        )
    end
end

function FB:CheckBuffConfiguration()
    if type(self.Buffs) ~= "table" then
        self:AddCompatibilityError(
            "Buff configuration missing."
        )

        return
    end

    if not self.Buffs.onyxia then
        self:AddCompatibilityError(
            "Onyxia configuration missing."
        )
    end

    if self.NPC
        and self.NPC.verifiedAnnouncements then

        local rules =
            self.NPC.verifiedAnnouncements[
                self.faction
            ]

        if not rules or next(rules) == nil then
            self:AddCompatibilityWarning(
                "Verified NPC announcements "
                .. "have not been configured."
            )
        end
    else
        self:AddCompatibilityWarning(
            "NPC verification rules unavailable."
        )
    end
end

function FB:RunCompatibilityCheck()
    self.Compatibility.errors = {}
    self.Compatibility.warnings = {}

    self:CheckRequiredFunctions()
    self:CheckClientAPIs()
    self:CheckDatabase()
    self:CheckFaction()
    self:CheckBuffConfiguration()

    self.Compatibility.checked = true

    return #self.Compatibility.errors == 0
end

function FB:ShowClientInformation()
    if type(GetBuildInfo) == "function" then
        local version, build, buildDate,
            interface = GetBuildInfo()

        self:Print(
            "Client version: "
            .. tostring(version)
        )

        self:Print(
            "Client build: "
            .. tostring(build)
        )

        self:Print(
            "Interface version: "
            .. tostring(interface)
        )
    else
        self:Print(
            "Client build information unavailable."
        )
    end

    self:Print(
        "Realm: "
        .. tostring(
            (self:GetRealmIdentity() ~= "" and self:GetRealmIdentity() or "Unknown (manual selection available)")
        )
    )

    self:Print(
        "Faction: "
        .. tostring(self.faction)
    )

    self:Print(
        "Addon version: "
        .. tostring(self.version)
    )
end

function FB:ShowCompatibilityReport()
    self:RunCompatibilityCheck()

    self:Print(
        "ForeverBuffRadar compatibility report:"
    )

    self:ShowClientInformation()

    local errors =
        self.Compatibility.errors

    local warnings =
        self.Compatibility.warnings

    self:Print(
        "Errors: " .. #errors
    )

    self:Print(
        "Warnings: " .. #warnings
    )

    for _, message in ipairs(errors) do
        self:Print(
            "|cffff3333ERROR:|r " .. message
        )
    end

    for _, message in ipairs(warnings) do
        self:Print(
            "|cffffff00WARNING:|r " .. message
        )
    end

    if #errors == 0 then
        self:Print(
            "|cff33ff33Basic compatibility "
            .. "checks passed.|r"
        )
    else
        self:Print(
            "Compatibility issues require attention."
        )
    end
end

SLASH_FOREVERBUFFSDIAGNOSTICS1 =
    "/fbdiag"

SlashCmdList["FOREVERBUFFSDIAGNOSTICS"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "client" then
            FB:ShowClientInformation()

        elseif msg == "network" then
            if FB.ShowBroadcastStatus then
                FB:ShowBroadcastStatus()
            end

        else
            FB:ShowCompatibilityReport()
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if not FB.initialized then
        return
    end

    local passed =
        FB:RunCompatibilityCheck()

    if passed then
        FB:Print(
            "Basic compatibility checks passed."
        )
    else
        FB:Print(
            "Compatibility issues detected. "
            .. "Use /fbdiag for details."
        )
    end
end)


local FB = ForeverBuffs

FB.Alerts = {
    elapsed = 0,
    triggered = {},
    previous = {},
    lastAlert = {},
    duplicateWindow = 30,

    sent = 0,
    suppressed = 0,
}

function FB:InitializeAlerts()
    local defaults = {
        chatAlerts = true,
        soundAlerts = true,
        screenAlerts = true,
        incomingAlerts = true,
        confirmedAlerts = true,
        cooldownAlerts = true,
        reportedAlerts = true,
    }

    for key, value in pairs(defaults) do
        if self.db[key] == nil then
            self.db[key] = value
        end
    end
end

function FB:PlayAlertSound()
    if not self.db.soundAlerts then
        return
    end

    if not PlaySound then
        return
    end

    if SOUNDKIT
        and SOUNDKIT.RAID_WARNING then

        pcall(
            PlaySound,
            SOUNDKIT.RAID_WARNING,
            "Master"
        )
    else
        pcall(
            PlaySound,
            "RaidWarning"
        )
    end
end

function FB:ShowScreenAlert(message)
    if not self.db.screenAlerts then
        return
    end

    if RaidWarningFrame
        and RaidNotice_AddMessage then

        local color = {
            r = 1,
            g = 0.82,
            b = 0,
        }

        RaidNotice_AddMessage(
            RaidWarningFrame,
            message,
            color
        )

    elseif UIErrorsFrame
        and UIErrorsFrame.AddMessage then

        UIErrorsFrame:AddMessage(
            message,
            1,
            0.82,
            0,
            1
        )
    end
end

function FB:SendAlert(message, alertKey)
    if not self.initialized
        or not self.db.enabled then

        return false
    end

    if type(message) ~= "string"
        or message == "" then

        return false
    end

    alertKey = alertKey or message

    local now =
        self:GetCurrentTime()

    local previous =
        self.Alerts.lastAlert[alertKey]

    if previous
        and now - previous
            < self.Alerts.duplicateWindow then

        self.Alerts.suppressed =
            self.Alerts.suppressed + 1

        return false
    end

    if not self.db.chatAlerts
        and not self.db.screenAlerts
        and not self.db.soundAlerts then

        return false
    end

    self.Alerts.lastAlert[alertKey] =
        now

    if self.db.chatAlerts then
        self:Print(message)
    end

    if self.db.screenAlerts then
        self:ShowScreenAlert(message)
    end

    if self.db.soundAlerts then
        self:PlayAlertSound()
    end

    self.Alerts.sent =
        self.Alerts.sent + 1

    return true
end

function FB:ResetBuffAlerts(buffKey)
    self.Alerts.triggered[buffKey] = {}
    self.Alerts.previous[buffKey] = nil
end

function FB:OnBuffAnnouncement(buffKey)
    if not self.db.enabled
        or self.db.incomingAlerts == false then

        return false
    end

    if not self:IsBuffAvailable(buffKey) then
        return false
    end

    -- Candidate NPC dialogue must not
    -- independently trigger notifications.

    if not self.GetLiveAnnouncement then
        return false
    end

    local announcement =
        self:GetLiveAnnouncement(buffKey)

    if not announcement
        or announcement.verified ~= true then

        return false
    end

    local city =
        self:GetBuffCity(buffKey)
        or "the capital"

    return self:SendAlert(
        self:GetBuffName(buffKey)
        .. " incoming in "
        .. city
        .. "!",

        "incoming:" .. buffKey
    )
end

function FB:OnBuffRecorded(
    buffKey,
    timestamp,
    source
)
    self:ResetBuffAlerts(buffKey)

    if not self.db.enabled
        or not self:IsBuffAvailable(buffKey) then

        return
    end

    timestamp = tonumber(timestamp)

    if not timestamp then
        return
    end

    local now =
        self:GetCurrentTime()

    local age =
        now - timestamp

    -- Historical synchronization should
    -- not produce new world buff alerts.

    if age < 0 or age > 120 then
        return
    end

    local timer =
        self:GetTimer(buffKey)

    local city =
        self:GetBuffCity(buffKey)
        or "the capital"

    local confirmed =
        timer
        and timer.lastDrop == timestamp
        and timer.identityVerified == true
        and source == "Local"

    if confirmed then
        if self.db.confirmedAlerts == false then
            return
        end

        self:SendAlert(
            self:GetBuffName(buffKey)
            .. " has dropped in "
            .. city
            .. "!",

            "confirmed:" .. buffKey
        )

        return
    end

    -- Remote reports remain distinct
    -- from locally confirmed drops.

    if self.db.reportedAlerts == false then
        return
    end

    if type(source) == "string"
        and string.find(
            source,
            "Sync:",
            1,
            true
        ) == 1 then

        self:SendAlert(
            self:GetBuffName(buffKey)
            .. " drop reported in "
            .. city
            .. ".",

            "reported:" .. buffKey
        )
    end
end

function FB:FormatAlertThreshold(seconds)
    if seconds >= 60
        and seconds % 60 == 0 then

        local minutes =
            seconds / 60

        if minutes == 1 then
            return "1 minute"
        end

        return tostring(minutes)
            .. " minutes"
    end

    return tostring(seconds)
        .. " seconds"
end

function FB:CheckCooldownAlerts()
    if not self.initialized
        or not self.db.enabled then

        return
    end

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        local remaining =
            self:GetCooldownRemaining(
                buffKey
            )

        if type(remaining) == "number" then
            local previous =
                self.Alerts.previous[buffKey]

            self.Alerts.triggered[buffKey] =
                self.Alerts.triggered[buffKey]
                or {}

            local triggered =
                self.Alerts.triggered[buffKey]

            local selectedThreshold

            if previous ~= nil then
                for _, threshold in ipairs(
                    self.Config.alertThresholds
                    or {}
                ) do
                    if previous > threshold
                        and remaining <= threshold
                        and remaining > 0
                        and not triggered[threshold] then

                        triggered[threshold] = true

                        if not selectedThreshold
                            or threshold
                                < selectedThreshold then

                            selectedThreshold =
                                threshold
                        end
                    end
                end

                if self.db.cooldownAlerts ~= false then
                    if previous > 0
                        and remaining <= 0
                        and not triggered.ready then

                        triggered.ready = true

                        self:SendAlert(
                            self:GetBuffName(buffKey)
                            .. " estimated cooldown "
                            .. "has elapsed. "
                            .. "Awaiting announcement.",

                            "ready:" .. buffKey
                        )

                    elseif selectedThreshold then
                        self:SendAlert(
                            self:GetBuffName(buffKey)
                            .. " estimated cooldown: "
                            .. self:FormatAlertThreshold(
                                selectedThreshold
                            )
                            .. ".",

                            "cooldown:"
                            .. buffKey
                            .. ":"
                            .. selectedThreshold
                        )
                    end
                end
            end

            self.Alerts.previous[buffKey] =
                remaining
        else
            self.Alerts.previous[buffKey] =
                nil
        end
    end
end

function FB:CleanupAlerts()
    local now =
        self:GetCurrentTime()

    for key, timestamp in pairs(
        self.Alerts.lastAlert
    ) do
        if now - timestamp > 300 then
            self.Alerts.lastAlert[key] =
                nil
        end
    end
end

function FB:TestAlert(alertType, buffKey)
    if not self.initialized then
        return
    end

    if not self.db.enabled then
        self:Print(
            "Enable ForeverBuffRadar "
            .. "before testing alerts."
        )

        return
    end

    if not buffKey then
        local available =
            self:GetAvailableBuffs()

        buffKey = available[1]
    end

    if not buffKey
        or not self:IsBuffAvailable(buffKey) then

        self:Print(
            "Buff unavailable for your faction."
        )

        return
    end

    alertType =
        alertType or "incoming"

    local name =
        self:GetBuffName(buffKey)

    local city =
        self:GetBuffCity(buffKey)
        or "the capital"

    local message

    if alertType == "confirmed" then
        message =
            "[TEST] "
            .. name
            .. " has dropped in "
            .. city
            .. "!"

    elseif alertType == "cooldown" then
        message =
            "[TEST] "
            .. name
            .. " estimated cooldown: "
            .. "5 minutes."

    elseif alertType == "reported" then
        message =
            "[TEST] "
            .. name
            .. " drop reported in "
            .. city
            .. "."

    else
        message =
            "[TEST] "
            .. name
            .. " incoming in "
            .. city
            .. "!"
    end

    local key =
        "test:"
        .. alertType
        .. ":"
        .. buffKey

    -- Permit repeated manual testing.

    self.Alerts.lastAlert[key] = nil

    local sent =
        self:SendAlert(
            message,
            key
        )

    if sent then
        self:Print(
            "Local alert test complete. "
            .. "No network message sent."
        )
    else
        self:Print(
            "No notification output enabled. "
            .. "Check your alert settings."
        )
    end
end

function FB:ShowAlertStatus()
    self:Print(
        "----- Alert Settings -----"
    )

    local settings = {
        {
            "Chat notifications",
            "chatAlerts",
        },
        {
            "Screen notifications",
            "screenAlerts",
        },
        {
            "Sound notifications",
            "soundAlerts",
        },
        {
            "Incoming alerts",
            "incomingAlerts",
        },
        {
            "Confirmed drop alerts",
            "confirmedAlerts",
        },
        {
            "Reported drop alerts",
            "reportedAlerts",
        },
        {
            "Cooldown alerts",
            "cooldownAlerts",
        },
    }

    for _, setting in ipairs(settings) do
        self:Print(
            setting[1]
            .. ": "
            .. (
                self.db[setting[2]]
                and "Enabled"
                or "Disabled"
            )
        )
    end

    self:Print(
        "Alerts sent: "
        .. self.Alerts.sent
    )

    self:Print(
        "Duplicates suppressed: "
        .. self.Alerts.suppressed
    )
end

SLASH_FOREVERBUFFSALERTS1 =
    "/fbalerts"

SlashCmdList["FOREVERBUFFSALERTS"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        local command, argument, buffKey =
            string.match(
                msg,
                "^(%S*)%s*(%S*)%s*(%S*)"
            )

        local settingKeys = {
            chat = "chatAlerts",
            screen = "screenAlerts",
            sound = "soundAlerts",
            incoming = "incomingAlerts",
            confirmed = "confirmedAlerts",
            reported = "reportedAlerts",
            cooldown = "cooldownAlerts",
        }

        if command == "status" then
            FB:ShowAlertStatus()

        elseif command == "test" then
            if argument == "" then
                argument = "incoming"
            end

            if buffKey == "" then
                buffKey = nil
            end

            FB:TestAlert(
                argument,
                buffKey
            )

        elseif settingKeys[command] then
            local key =
                settingKeys[command]

            if argument == "on" then
                FB.db[key] = true

            elseif argument == "off" then
                FB.db[key] = false

            else
                FB.db[key] =
                    not FB.db[key]
            end

            FB:Print(
                command
                .. " alerts: "
                .. (
                    FB.db[key]
                    and "Enabled"
                    or "Disabled"
                )
            )

            if FB.RefreshSettings then
                FB:RefreshSettings()
            end

        else
            FB:Print("/fbalerts status")
            FB:Print("/fbalerts test incoming")
            FB:Print("/fbalerts test confirmed")
            FB:Print("/fbalerts test reported")
            FB:Print("/fbalerts test cooldown")
            FB:Print("/fbalerts chat on/off")
            FB:Print("/fbalerts screen on/off")
            FB:Print("/fbalerts sound on/off")
            FB:Print("/fbalerts incoming on/off")
            FB:Print("/fbalerts confirmed on/off")
            FB:Print("/fbalerts reported on/off")
            FB:Print("/fbalerts cooldown on/off")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        if FB.initialized then
            FB:InitializeAlerts()
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        FB.Alerts.elapsed =
            FB.Alerts.elapsed + elapsed

        if FB.Alerts.elapsed < 1 then
            return
        end

        FB.Alerts.elapsed = 0

        FB:CheckCooldownAlerts()
        FB:CleanupAlerts()
    end
)


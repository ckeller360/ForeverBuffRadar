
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

function FB:ShowScreenAlert(message, alertKey, force)
    if not force and not self.db.screenAlerts then
        return
    end

    local key = alertKey or ""
    local r,g,b = 1,.82,0
    if key:find("incoming",1,true) then r,g,b=1,.25,.25 elseif key:find("confirmed",1,true) then r,g,b=.35,1,.55 end
    if RaidWarningFrame
        and RaidNotice_AddMessage then

        local color = {
            r = r,
            g = g,
            b = b,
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
            r,
            g,
            b,
            1
        )
    end
end

function FB:BuffNotificationEnabled(key, kind)
    if kind == "cast" and key ~= "onyxia" then return false end
    local settings = self.db.buffNotifications or {}
    local entry = settings[key] or {}
    if entry[kind] ~= nil then return entry[kind] end
    return key ~= 'warchief'
end
function FB:SetBuffNotification(key, kind, value)
    self.db.buffNotifications = self.db.buffNotifications or {}
    self.db.buffNotifications[key] = self.db.buffNotifications[key] or {}
    self.db.buffNotifications[key][kind] = value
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

    local buffKey = alertKey:match(":([^:]+)$")
    local scoped = buffKey and self:GetBuffConfig(buffKey)
    local screen = self.db.screenAlerts and (not scoped or self:BuffNotificationEnabled(buffKey, 'screen'))
    local sound = self.db.soundAlerts and (not scoped or self:BuffNotificationEnabled(buffKey, 'sound'))
    if not self.db.chatAlerts and not screen and not sound then

        return false
    end

    self.Alerts.lastAlert[alertKey] =
        now

    if self.db.chatAlerts then
        self:Print(message)
    end

    if screen then
        self:ShowScreenAlert(message, alertKey)
    end

    if sound then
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
        (GetSubZoneText and GetSubZoneText() ~= "" and GetSubZoneText())
        or GetRealZoneText() or "your area"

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
        (GetSubZoneText and GetSubZoneText() ~= "" and GetSubZoneText())
        or GetRealZoneText() or "your area"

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
            .. " drop reported"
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
    -- Estimated cooldown alerts retired.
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
        self:Print("Estimated cooldown alerts have been retired.")
        return
    elseif alertType == "reported" then
        message =
            "[TEST] "
            .. name
            .. " drop reported"
            .. "."

    else
        message =
            "[TEST] "
            .. name
            .. " incoming in "
            .. city
            .. "!"
    end

    -- Local preview only: bypass notification preferences without changing them.
    self:ShowScreenAlert(message, "test:" .. alertType .. ":" .. buffKey, true)
    self:Print("Local alert test complete. No network message sent.")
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
            FB:Print("/fbalerts chat on/off")
            FB:Print("/fbalerts screen on/off")
            FB:Print("/fbalerts sound on/off")
            FB:Print("/fbalerts incoming on/off")
            FB:Print("/fbalerts confirmed on/off")
            FB:Print("/fbalerts reported on/off")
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


function FB:ApplyNotificationPreset(name)
    local profiles={Full={true,true,true,true},Casual={true,true,true,false},Farming={true,false,true,false},Silent={true,false,true,true},Minimal={false,false,false,false}}
    local p=profiles[name]; if not p then return end
    self.db.screenAlerts=p[1]; self.db.soundAlerts=p[2]; self.db.castBarEnabled=p[3]; self.db.chatAlerts=name=='Full' or name=='Casual'
    for _,key in ipairs(self:GetAvailableBuffs()) do
        local enabled=key=='onyxia' or p[4]
        self:SetBuffNotification(key,'screen',enabled and p[1]); self:SetBuffNotification(key,'sound',enabled and p[2]); self:SetBuffNotification(key,'cast',enabled and p[3])
    end
    self:Print('Notification preset applied: '..name)
end

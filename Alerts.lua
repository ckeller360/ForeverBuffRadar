
local FB = ForeverBuffs

FB.Alerts = {
    elapsed = 0,
    triggered = {},
    previous = {},
    lastAlert = {},
}

function FB:PlayAlertSound()
    if not self.db.soundAlerts then
        return
    end

    if PlaySound then
        local sound = SOUNDKIT
            and SOUNDKIT.RAID_WARNING
            or "RaidWarning"

        pcall(PlaySound, sound)
    end
end

function FB:ShowScreenAlert(message)
    if RaidWarningFrame and RaidNotice_AddMessage then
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

    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(
            message,
            1,
            0.82,
            0,
            1
        )
    end
end

function FB:SendAlert(key, message, playSound)
    if not self.initialized
        or not self.db.enabled then

        return
    end

    local now = self:GetCurrentTime()
    local last = self.Alerts.lastAlert[key]

    if last and now - last < 10 then
        return
    end

    self.Alerts.lastAlert[key] = now

    if self.db.chatAlerts then
        self:Print(message)
    end

    if self.db.screenAlerts ~= false then
        self:ShowScreenAlert(message)
    end

    if playSound then
        self:PlayAlertSound()
    end
end

function FB:OnBuffRecorded(
    buffKey, timestamp, source
)
    local config = self:GetBuffConfig(buffKey)

    if not config then
        return
    end

    self.Alerts.triggered[buffKey] = {}
    self.Alerts.previous[buffKey] = nil

    local message

    if source == "Local" then
        message = config.name
            .. " world buff detected!"

    else
        message = config.name
            .. " buff timer synchronized!"
    end

    local age = self:GetCurrentTime() - timestamp

    if age <= 120 then
        self:SendAlert(
            buffKey .. "_drop",
            message,
            true
        )
    end
end

function FB:OnBuffAnnouncement(buffKey)
    local config = self:GetBuffConfig(buffKey)

    if not config then
        return
    end

    self:SendAlert(
        buffKey .. "_announcement",
        "Possible incoming "
            .. config.name .. " world buff!",
        true
    )
end

function FB:CheckCooldownAlerts()
    if not self.initialized
        or not self.db.enabled then

        return
    end

    for _, buffKey in ipairs(self.BuffOrder) do
        local config = self:GetBuffConfig(buffKey)

        local remaining =
            self:GetCooldownRemaining(buffKey)

        if remaining ~= nil then
            local previous =
                self.Alerts.previous[buffKey]

            self.Alerts.triggered[buffKey] =
                self.Alerts.triggered[buffKey] or {}

            local triggered =
                self.Alerts.triggered[buffKey]

            if previous ~= nil then
                for _, threshold in ipairs(
                    self.Config.alertThresholds
                ) do

                    if remaining > 0
                        and remaining <= threshold
                        and previous > threshold
                        and not triggered[threshold] then

                        triggered[threshold] = true

                        local minutes =
                            math.floor(threshold / 60)

                        local unit = minutes == 1
                            and " minute"
                            or " minutes"

                        self:SendAlert(
                            buffKey .. "_" .. threshold,
                            config.name
                                .. " estimated cooldown: "
                                .. minutes .. unit .. "!",
                            true
                        )

                        break
                    end
                end

                if remaining <= 0
                    and previous > 0
                    and not triggered.ready then

                    triggered.ready = true

                    self:SendAlert(
                        buffKey .. "_ready",
                        config.name
                            .. " estimated cooldown complete!",
                        true
                    )
                end
            end

            self.Alerts.previous[buffKey] = remaining

        else
            self.Alerts.previous[buffKey] = nil
            self.Alerts.triggered[buffKey] = nil
        end
    end
end

function FB:TestAlert()
    self:SendAlert(
        "test_alert",
        "ForeverBuffs notification test!",
        true
    )
end

local frame = CreateFrame("Frame")

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized then
        return
    end

    FB.Alerts.elapsed =
        FB.Alerts.elapsed + (elapsed or 0)

    if FB.Alerts.elapsed >= 1 then
        FB.Alerts.elapsed = 0
        FB:CheckCooldownAlerts()
    end
end)

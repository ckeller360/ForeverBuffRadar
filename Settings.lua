
local FB = ForeverBuffs

FB.Settings = {
    frame = nil,
    controls = {},
    cooldownInputs = {},
    refreshing = false,
}

function FB:InitializeSettings()
    local defaults = {
        enabled = true,

        scale = 0.80,
        uiOpacity = 0.50,
        compactMode = true,
        showPersonal = true,
        showSource = true,
        showMinimap = true,

        chatAlerts = true,
        soundAlerts = true,
        screenAlerts = true,
        incomingAlerts = true,
        confirmedAlerts = true,
        reportedAlerts = true,
        cooldownAlerts = true,

        syncEnabled = true,
        broadcastEnabled = true,
        networkEnabled = true,

        locked = false,
        uiHidden = false,

        uiWidth = 280,
        uiHeight = 220,
    }

    for key, value in pairs(defaults) do
        if self.db[key] == nil then
            if key == "enabled" then
        self:SetEnabled(value)
        return
    end
    self.db[key] = value
        end
    end

    self.db.cooldowns =
        self.db.cooldowns or {}

    self.db.communityRules =
        self.db.communityRules or {}

    self.db.communityAuras =
        self.db.communityAuras or {}
end

function FB:ApplySetting(key, value)
    if self.Settings.refreshing then
        return
    end

    self.db[key] = value

    if key == "compactMode" then
        if self.SetCompactMode then
            self:SetCompactMode(value)
        end

    elseif key == "showMinimap" then
        if self.UpdateMinimapVisibility then
            self:UpdateMinimapVisibility()

        elseif self.Minimap
            and self.Minimap.button then

            self.Minimap.button:SetShown(
                value
            )
        end

    elseif key == "networkEnabled" then
        if value then
            if self.JoinNetwork then
                self:JoinNetwork()
            end
        else
            if self.LeaveNetwork then
                self:LeaveNetwork()
            end
        end

    elseif key == "syncEnabled" then
        if value and self.db.networkEnabled then
            self:JoinNetwork()
        elseif not value then
            self:LeaveNetwork()
            self.Broadcast.queue = {}
        end
    elseif key == "broadcastEnabled" then
        if not value and self.Broadcast then
            self.Broadcast.queue = {}
            self.Network.queue = {}
        end

    elseif key == "enabled" then
        if not value then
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
        end
    end

    if self.ApplyUISettings then
        self:ApplyUISettings()
    end
end

function FB:RefreshSettings() if self.UpdateUI then self:UpdateUI() end end
function FB:ToggleSettings() if self.initialized then self:CreateUI(); self:SelectRadarTab('Settings') end end
SLASH_FOREVERBUFFSSETTINGS1='/fbsettings'
SlashCmdList.FOREVERBUFFSSETTINGS=function() FB:ToggleSettings() end

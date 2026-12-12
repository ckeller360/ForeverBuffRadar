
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

function FB:CreateSettingsHeading(
    parent,
    text,
    y
)
    local heading =
        parent:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormal"
        )

    heading:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        12,
        -y
    )

    heading:SetText(text)

    heading:SetTextColor(
        1,
        0.82,
        0.25
    )

    return heading
end

function FB:CreateSettingsDescription(
    parent,
    text,
    y
)
    local description =
        parent:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlightSmall"
        )

    description:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        12,
        -y
    )

    description:SetWidth(340)
    description:SetJustifyH("LEFT")
    description:SetText(text)

    description:SetTextColor(
        0.75,
        0.75,
        0.75
    )

    return description
end

function FB:CreateSettingsCheckbox(
    parent,
    key,
    label,
    y
)
    local checkbox =
        CreateFrame(
            "CheckButton",
            nil,
            parent,
            "UICheckButtonTemplate"
        )

    checkbox:SetSize(24, 24)

    checkbox:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        12,
        -y
    )

    local text =
        checkbox:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlight"
        )

    text:SetPoint(
        "LEFT",
        checkbox,
        "RIGHT",
        4,
        0
    )

    text:SetText(label)

    checkbox:SetChecked(
        self.db[key] == true
    )

    checkbox:SetScript(
        "OnClick",
        function(control)
            FB:ApplySetting(
                key,
                control:GetChecked()
                    and true
                    or false
            )
        end
    )

    self.Settings.controls[key] =
        checkbox

    return checkbox
end

function FB:CreateSettingsSlider(
    parent,
    key,
    label,
    minimum,
    maximum,
    step,
    y
)
    local slider =
        CreateFrame(
            "Slider",
            "ForeverBuffsSettings_" .. key,
            parent,
            "OptionsSliderTemplate"
        )

    slider:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        18,
        -y
    )

    slider:SetSize(300, 18)

    slider:SetMinMaxValues(
        minimum,
        maximum
    )

    slider:SetValueStep(step)

    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    local name =
        slider:GetName()

    local title =
        _G[name .. "Text"]

    local low =
        _G[name .. "Low"]

    local high =
        _G[name .. "High"]

    if low then
        low:SetText(
            math.floor(minimum * 100)
            .. "%"
        )
    end

    if high then
        high:SetText(
            math.floor(maximum * 100)
            .. "%"
        )
    end

    slider:SetValue(
        tonumber(self.db[key])
        or minimum
    )

    if title then
        title:SetText(
            label
            .. ": "
            .. math.floor(
                slider:GetValue() * 100 + 0.5
            )
            .. "%"
        )
    end

    slider:SetScript(
        "OnValueChanged",
        function(control, value)
            if title then
                title:SetText(
                    label
                    .. ": "
                    .. math.floor(
                        value * 100 + 0.5
                    )
                    .. "%"
                )
            end

            if not FB.Settings.refreshing then
                FB:ApplySetting(
                    key,
                    value
                )
            end
        end
    )

    self.Settings.controls[key] =
        slider

    return slider
end

function FB:CreateCooldownInput(
    parent,
    buffKey,
    y
)
    local label =
        parent:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlight"
        )

    label:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        12,
        -y
    )

    local config =
        self:GetBuffConfig(buffKey)

    label:SetText(
        config.shortName
        or config.name
    )

    local input =
        CreateFrame(
            "EditBox",
            nil,
            parent,
            "InputBoxTemplate"
        )

    input:SetSize(75, 24)

    input:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        175,
        -(y - 5)
    )

    input:SetAutoFocus(false)
    input:SetMaxLetters(8)

    local hours =
        parent:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlightSmall"
        )

    hours:SetPoint(
        "LEFT",
        input,
        "RIGHT",
        8,
        0
    )

    hours:SetText("hours")

    input:SetScript(
        "OnEscapePressed",
        function(control)
            control:ClearFocus()
        end
    )

    input:SetScript(
        "OnEnterPressed",
        function(control)
            control:ClearFocus()
            FB:SaveSettings()
        end
    )

    self.Settings.cooldownInputs[
        buffKey
    ] = input

    return input
end

function FB:RefreshSettings()
    if not self.Settings.frame then
        return
    end

    self.Settings.refreshing = true

    for key, control in pairs(
        self.Settings.controls
    ) do
        if key == "scale"
            or key == "uiOpacity" then

            control:SetValue(
                tonumber(self.db[key])
                or 0.50
            )
        else
            control:SetChecked(
                self.db[key] == true
            )
        end
    end

    for buffKey, input in pairs(
        self.Settings.cooldownInputs
    ) do
        local cooldown =
            self:GetCooldownOverrides()[buffKey]

        if cooldown then
            input:SetText(
                string.format(
                    "%.4g",
                    cooldown / 3600
                )
            )
        else
            input:SetText("")
        end
    end

    self.Settings.refreshing = false
end

function FB:SaveSettings()
    local pending = {}

    -- Validate every cooldown before
    -- changing any saved values.

    for buffKey, input in pairs(
        self.Settings.cooldownInputs
    ) do
        local text =
            input:GetText() or ""

        text = string.gsub(
            text,
            "^%s+",
            ""
        )

        text = string.gsub(
            text,
            "%s+$",
            ""
        )

        if text == "" then
            pending[buffKey] = false

        else
            local hours =
                tonumber(text)

            if not hours
                or hours ~= hours
                or hours < 0.1
                or hours > 168 then

                self:Print(
                    self:GetBuffName(buffKey)
                    .. ": Enter a cooldown "
                    .. "between 0.1 and 168 hours, "
                    .. "or leave blank for default."
                )

                return false
            end

            pending[buffKey] =
                math.floor(
                    hours * 3600 + 0.5
                )
        end
    end

    for buffKey, value in pairs(
        pending
    ) do
        local previous =
            self:GetCooldownOverrides()[buffKey]

        if value == false then
            self:GetCooldownOverrides()[buffKey] =
                nil
        else
            self:GetCooldownOverrides()[buffKey] =
                value
        end

        if previous ~=
            self:GetCooldownOverrides()[buffKey]
            and self.ResetBuffAlerts then

            self:ResetBuffAlerts(buffKey)
        end
    end

    if self.UpdateLiveDetection then
        self:UpdateLiveDetection()
    end

    if self.UpdateUI then
        self:UpdateUI()
    end

    self:RefreshSettings()

    self:Print("Settings saved.")

    return true
end

function FB:RestoreAppearance()
    self.db.scale = 0.80
    self.db.uiOpacity = 0.50
    self.db.compactMode = true
    self.db.radarExpanded = false
    self.db.showPersonal = true
    self.db.showSource = true
    self.db.showMinimap = true
    self.db.locked = false
    self.db.uiHidden = false

    self.db.uiWidth = 280
    self.db.uiHeight = 220

    self.db.position = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    }

    if self.RestoreUIPosition then
        self:RestoreUIPosition()
    end

    if self.ApplyUISettings then
        self:ApplyUISettings()
    end

    if self.UpdateMinimapVisibility then
        self:UpdateMinimapVisibility()

    elseif self.Minimap
        and self.Minimap.button then

        self.Minimap.button:Show()
    end

    self:RefreshSettings()

    self:Print(
        "Appearance restored."
    )
end

function FB:CreateSettingsButton(
    parent,
    label,
    width,
    x,
    y,
    callback
)
    local button =
        CreateFrame(
            "Button",
            nil,
            parent,
            "UIPanelButtonTemplate"
        )

    button:SetSize(width, 26)

    button:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        x,
        -y
    )

    button:SetText(label)

    button:SetScript(
        "OnClick",
        callback
    )

    return button
end

function FB:CreateSettings()
    if self.Settings.frame then
        return
    end

    self:InitializeSettings()

    local frame =
        CreateFrame(
            "Frame",
            "ForeverBuffsSettingsFrame",
            UIParent
        )

    self.Settings.frame = frame

    frame:SetSize(420, 620)

    frame:SetPoint(
        "CENTER",
        UIParent,
        "CENTER"
    )

    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)

    frame.background =
        frame:CreateTexture(
            nil,
            "BACKGROUND"
        )

    frame.background:SetAllPoints()

    frame.background:SetColorTexture(
        0.035,
        0.035,
        0.035,
        0.97
    )

    frame.header =
        CreateFrame(
            "Frame",
            nil,
            frame
        )

    frame.header:SetPoint("TOPLEFT")
    frame.header:SetPoint("TOPRIGHT")
    frame.header:SetHeight(36)
    frame.header:EnableMouse(true)

    frame.header:RegisterForDrag(
        "LeftButton"
    )

    frame.header:SetScript(
        "OnDragStart",
        function()
            frame:StartMoving()
        end
    )

    frame.header:SetScript(
        "OnDragStop",
        function()
            frame:StopMovingOrSizing()
        end
    )

    local title =
        frame.header:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormalLarge"
        )

    title:SetPoint(
        "LEFT",
        frame.header,
        "LEFT",
        14,
        0
    )

    title:SetText(
        "ForeverBuffRadar Settings"
    )

    local close =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelCloseButton"
        )

    close:SetPoint(
        "TOPRIGHT",
        frame,
        "TOPRIGHT",
        -2,
        -2
    )

    close:SetScript(
        "OnClick",
        function()
            frame:Hide()
        end
    )

    local scroll =
        CreateFrame(
            "ScrollFrame",
            "ForeverBuffsSettingsScroll",
            frame,
            "UIPanelScrollFrameTemplate"
        )

    scroll:SetPoint(
        "TOPLEFT",
        frame,
        "TOPLEFT",
        10,
        -42
    )

    scroll:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -30,
        48
    )

    local content =
        CreateFrame(
            "Frame",
            nil,
            scroll
        )

    content:SetSize(365, 1100)

    scroll:SetScrollChild(content)

    frame.content = content

    local y = 10

    local function heading(text)
        FB:CreateSettingsHeading(
            content,
            text,
            y
        )

        y = y + 26
    end

    local function checkbox(key, text)
        FB:CreateSettingsCheckbox(
            content,
            key,
            text,
            y
        )

        y = y + 28
    end

    heading("General")

    checkbox(
        "enabled",
        "Enable ForeverBuffRadar"
    )

    y = y + 10

    heading("Appearance")

    checkbox("castBarEnabled", "Show world buff cast bar")

    checkbox(
        "compactMode",
        "Compact dashboard details"
    )

    checkbox(
        "showPersonal",
        "Show personal buff timers"
    )

    checkbox(
        "showSource",
        "Show timer source in full mode"
    )

    checkbox(
        "showMinimap",
        "Show minimap button"
    )

    checkbox(
        "locked",
        "Lock main window"
    )

    checkbox(
        "uiHidden",
        "Hide main window"
    )

    y = y + 22

    self:CreateSettingsSlider(
        content,
        "scale",
        "Window scale",
        0.50,
        1.50,
        0.05,
        y
    )

    y = y + 56

    self:CreateSettingsSlider(
        content,
        "uiOpacity",
        "Background opacity",
        0,
        1,
        0.05,
        y
    )

    y = y + 56

    heading("Notifications")

    checkbox(
        "chatAlerts",
        "Chat notifications"
    )

    checkbox(
        "screenAlerts",
        "Screen notifications"
    )

    checkbox(
        "soundAlerts",
        "Sound notifications"
    )

    checkbox(
        "incomingAlerts",
        "Incoming world buff alerts"
    )

    checkbox(
        "confirmedAlerts",
        "Confirmed drop alerts"
    )

    checkbox(
        "reportedAlerts",
        "Reported drop alerts"
    )

    checkbox(
        "cooldownAlerts",
        "Estimated cooldown reminders"
    )

    y = y + 10

    heading("Communication Network")

    checkbox(
        "syncEnabled",
        "Enable timer synchronization"
    )

    checkbox(
        "networkEnabled",
        "Join faction communication network"
    )

    checkbox(
        "broadcastEnabled",
        "Broadcast detected announcements"
    )

    self:CreateSettingsDescription(
        content,
        "Network participation is optional. "
        .. "Remote reports are not locally "
        .. "confirmed world buff drops.",
        y
    )

    y = y + 48

    heading("World Buff Cooldowns")

    self:CreateSettingsDescription(
        content,
        "Enter estimated cooldowns in hours. "
        .. "Leave blank to restore the default. "
        .. "Unknown cooldowns remain unknown.",
        y
    )

    y = y + 48

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        self:CreateCooldownInput(
            content,
            buffKey,
            y
        )

        y = y + 34
    end

    y = y + 12

    if self.faction == "Alliance" then
        heading("Alliance Configuration")

        self:CreateSettingsDescription(
            content,
            "Configure your faction's world buffs "
            .. "using captured NPC dialogue "
            .. "and personal buff data.",
            y
        )

        y = y + 48

        self:CreateSettingsButton(
            content,
            "Alliance Setup",
            160,
            12,
            y,
            function()
                if FB.OpenCommunitySetup then
                    FB:OpenCommunitySetup()

                elseif FB.ShowNPCSetup then
                    FB:ShowNPCSetup()
                end
            end
        )

        y = y + 38
    end

    heading("Diagnostics")

    self:CreateSettingsButton(
        content,
        "Test Incoming",
        150,
        12,
        y,
        function()
            FB:TestAlert("incoming")
        end
    )

    self:CreateSettingsButton(
        content,
        "Test Confirmed",
        150,
        170,
        y,
        function()
            FB:TestAlert("confirmed")
        end
    )

    y = y + 34

    self:CreateSettingsButton(
        content,
        "Network Status",
        150,
        12,
        y,
        function()
            if FB.ShowNetworkStatus then
                FB:ShowNetworkStatus()
            end
        end
    )

    self:CreateSettingsButton(
        content,
        "NPC Status",
        150,
        170,
        y,
        function()
            if FB.ShowNPCStatus then
                FB:ShowNPCStatus()
            end
        end
    )

    y = y + 34

    self:CreateSettingsButton(
        content,
        "Restore Appearance",
        190,
        12,
        y,
        function()
            FB:RestoreAppearance()
        end
    )

    y = y + 48

    content:SetHeight(y)

    local save =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelButtonTemplate"
        )

    save:SetSize(160, 28)

    save:SetPoint(
        "BOTTOM",
        frame,
        "BOTTOM",
        0,
        10
    )

    save:SetText("Save Settings")

    save:SetScript(
        "OnClick",
        function()
            FB:SaveSettings()
        end
    )

    frame:SetScript(
        "OnShow",
        function()
            FB:RefreshSettings()
        end
    )

    frame:Hide()
end

function FB:ToggleSettings()
    if not self.initialized then
        return
    end

    if not self.Settings.frame then
        self:CreateSettings()
    end

    local frame =
        self.Settings.frame

    if frame:IsShown() then
        frame:Hide()
    else
        self:RefreshSettings()
        frame:Show()
    end
end

SLASH_FOREVERBUFFSSETTINGS1 =
    "/fbsettings"

SlashCmdList["FOREVERBUFFSSETTINGS"] =
    function()
        FB:ToggleSettings()
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        if FB.initialized then
            FB:InitializeSettings()
            FB:CreateSettings()
        end
    end
)


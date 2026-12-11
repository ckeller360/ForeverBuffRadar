
local FB = ForeverBuffs

FB.Settings = {
    frame = nil,
    controls = {},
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
        syncEnabled = true,
        incomingAlerts = true,
        broadcastEnabled = true,
        networkEnabled = false,
        locked = false,
        uiHidden = false,
        uiWidth = 250,
        uiHeight = 165,
    }

    for key, value in pairs(defaults) do
        if self.db[key] == nil then
            self.db[key] = value
        end
    end
end

local function CreateLabel(parent, text, x, y)
    local label = parent:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontNormal"
    )

    label:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        x,
        y
    )

    label:SetText(text)

    return label
end

local function CreateSection(parent, text, y)
    local label = CreateLabel(
        parent, text, 18, y
    )

    label:SetTextColor(1, 0.82, 0)

    local line = parent:CreateTexture(
        nil,
        "ARTWORK"
    )

    line:SetColorTexture(
        0.7, 0.7, 0.7, 0.25
    )

    line:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        18,
        y - 20
    )

    line:SetPoint(
        "TOPRIGHT",
        parent,
        "TOPRIGHT",
        -18,
        y - 20
    )

    line:SetHeight(1)

    return label
end

function FB:ApplySetting(key, value)
    self.db[key] = value

    if key == "compactMode" then
        if self.SetCompactMode then
            self:SetCompactMode(value)
        end

    elseif key == "showMinimap" then
        if self.UpdateMinimapVisibility then
            self:UpdateMinimapVisibility()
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

    elseif key == "uiHidden" then
        if self.UI and self.UI.frame then
            if value then
                self.UI.frame:Hide()
            else
                self.UI.frame:Show()
            end
        end
    end

    if self.ApplyUISettings then
        self:ApplyUISettings()
    end
end

function FB:CreateSettingsCheckbox(
    parent, key, label, x, y
)
    local checkbox = CreateFrame(
        "CheckButton",
        "ForeverBuffsOption_" .. key,
        parent,
        "UICheckButtonTemplate"
    )

    checkbox:SetSize(24, 24)

    checkbox:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        x,
        y
    )

    local text = checkbox:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontHighlightSmall"
    )

    text:SetPoint(
        "LEFT",
        checkbox,
        "RIGHT",
        3,
        0
    )

    text:SetText(label)

    checkbox:SetScript(
        "OnClick",
        function(self)
            if FB.Settings.refreshing then
                return
            end

            FB:ApplySetting(
                key,
                self:GetChecked() and true or false
            )
        end
    )

    self.Settings.controls[key] = {
        type = "checkbox",
        widget = checkbox,
    }

    return checkbox
end

function FB:CreateSettingsSlider(
    parent, key, label, minimum,
    maximum, step, y
)
    local title = CreateLabel(
        parent,
        label,
        24,
        y
    )

    title:SetTextColor(1, 1, 1)

    local slider = CreateFrame(
        "Slider",
        "ForeverBuffsSlider_" .. key,
        parent,
        "OptionsSliderTemplate"
    )

    slider:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        28,
        y - 22
    )

    slider:SetSize(320, 18)

    slider:SetMinMaxValues(
        minimum,
        maximum
    )

    slider:SetValueStep(step)

    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    local name = slider:GetName()

    local low = _G[name .. "Low"]
    local high = _G[name .. "High"]
    local sliderText = _G[name .. "Text"]

    if low then
        low:SetText(minimum .. "%")
    end

    if high then
        high:SetText(maximum .. "%")
    end

    if sliderText then
        sliderText:SetText("")
    end

    local valueText =
        parent:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlight"
        )

    valueText:SetPoint(
        "TOPRIGHT",
        parent,
        "TOPRIGHT",
        -24,
        y
    )

    slider:SetScript(
        "OnValueChanged",
        function(self, value)
            value = math.floor(
                value / step + 0.5
            ) * step

            valueText:SetText(
                value .. "%"
            )

            if FB.Settings.refreshing then
                return
            end

            FB:ApplySetting(
                key,
                value / 100
            )
        end
    )

    self.Settings.controls[key] = {
        type = "slider",
        widget = slider,
        valueText = valueText,
    }

    return slider
end

function FB:RefreshSettings()
    self.Settings.refreshing = true

    for key, control in pairs(
        self.Settings.controls
    ) do
        if control.type == "checkbox" then
            control.widget:SetChecked(
                self.db[key] == true
            )

        elseif control.type == "slider" then
            local value = math.floor(
                (tonumber(self.db[key]) or 0)
                * 100 + 0.5
            )

            control.widget:SetValue(value)

            control.valueText:SetText(
                value .. "%"
            )
        end
    end

    if self.Settings.cooldownInput then
        local cooldown =
            self:GetCooldown("onyxia")

        self.Settings.cooldownInput:SetText(
            tostring(
                math.floor(
                    (cooldown or 21600)
                    / 3600 * 100 + 0.5
                ) / 100
            )
        )
    end

    self.Settings.refreshing = false
end

function FB:RestoreAppearance()
    self.db.scale = 0.80
    self.db.uiOpacity = 0.50
    self.db.compactMode = true
    self.db.showPersonal = true
    self.db.showSource = true
    self.db.uiWidth = 250
    self.db.uiHeight = 165
    self.db.locked = false
    self.db.uiHidden = false

    self.db.position = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    }

    if self.UI and self.UI.frame then
        local frame = self.UI.frame

        frame:ClearAllPoints()

        frame:SetPoint(
            "CENTER",
            UIParent,
            "CENTER",
            0,
            0
        )

        frame:Show()
    end

    if self.ApplyUISettings then
        self:ApplyUISettings()
    end

    self:RefreshSettings()

    self:Print(
        "Appearance defaults restored."
    )
end

function FB:SaveSettings()
    local input =
        self.Settings.cooldownInput

    if input then
        local hours =
            tonumber(input:GetText())

        if not hours
            or hours < 0.1
            or hours > 48 then

            self:Print(
                "Cooldown must be between "
                .. "0.1 and 48 hours."
            )

            return false
        end

        self.db.cooldowns =
            self.db.cooldowns or {}

        self.db.cooldowns.onyxia =
            math.floor(hours * 3600)
    end

    if self.ApplyUISettings then
        self:ApplyUISettings()
    end

    self:Print("Settings saved.")

    return true
end

function FB:CreateSettings()
    if self.Settings.frame then
        return
    end

    self:InitializeSettings()

    local frame = CreateFrame(
        "Frame",
        "ForeverBuffsSettingsFrame",
        UIParent
    )

    self.Settings.frame = frame

    frame:SetSize(380, 680)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")

    frame:SetScript(
        "OnDragStart",
        function(self)
            self:StartMoving()
        end
    )

    frame:SetScript(
        "OnDragStop",
        function(self)
            self:StopMovingOrSizing()
        end
    )

    local background =
        frame:CreateTexture(
            nil,
            "BACKGROUND"
        )

    background:SetAllPoints(frame)

    background:SetColorTexture(
        0.025,
        0.025,
        0.025,
        0.96
    )

    local title = CreateLabel(
        frame,
        "ForeverBuffs Settings",
        18,
        -16
    )

    title:SetFont(
        "Fonts\\FRIZQT__.TTF",
        18,
        ""
    )

    local close = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelCloseButton"
    )

    close:SetPoint(
        "TOPRIGHT",
        frame,
        "TOPRIGHT",
        0,
        0
    )

    close:SetScript(
        "OnClick",
        function()
            frame:Hide()
        end
    )

    -- Appearance

    CreateSection(
        frame,
        "APPEARANCE",
        -48
    )

    self:CreateSettingsSlider(
        frame,
        "scale",
        "Window scale",
        50,
        150,
        5,
        -82
    )

    self:CreateSettingsSlider(
        frame,
        "uiOpacity",
        "Background opacity",
        0,
        100,
        5,
        -142
    )

    self:CreateSettingsCheckbox(
        frame,
        "compactMode",
        "Compact mode",
        18,
        -202
    )

    self:CreateSettingsCheckbox(
        frame,
        "locked",
        "Lock window",
        195,
        -202
    )

    self:CreateSettingsCheckbox(
        frame,
        "showPersonal",
        "Show personal timer",
        18,
        -230
    )

    self:CreateSettingsCheckbox(
        frame,
        "showSource",
        "Show data source",
        195,
        -230
    )

    self:CreateSettingsCheckbox(
        frame,
        "showMinimap",
        "Show minimap button",
        18,
        -258
    )

    self:CreateSettingsCheckbox(
        frame,
        "uiHidden",
        "Hide main window",
        195,
        -258
    )

    -- Notifications

    CreateSection(
        frame,
        "NOTIFICATIONS",
        -300
    )

    self:CreateSettingsCheckbox(
        frame,
        "chatAlerts",
        "Chat alerts",
        18,
        -332
    )

    self:CreateSettingsCheckbox(
        frame,
        "soundAlerts",
        "Sound alerts",
        195,
        -332
    )

    self:CreateSettingsCheckbox(
        frame,
        "screenAlerts",
        "Screen alerts",
        18,
        -360
    )

    self:CreateSettingsCheckbox(
        frame,
        "incomingAlerts",
        "Incoming buff alerts",
        195,
        -360
    )

    -- Network

    CreateSection(
        frame,
        "TRACKING & NETWORK",
        -400
    )

    self:CreateSettingsCheckbox(
        frame,
        "enabled",
        "Enable tracking",
        18,
        -432
    )

    self:CreateSettingsCheckbox(
        frame,
        "syncEnabled",
        "Player sync",
        195,
        -432
    )

    self:CreateSettingsCheckbox(
        frame,
        "networkEnabled",
        "Realm network",
        18,
        -460
    )

    self:CreateSettingsCheckbox(
        frame,
        "broadcastEnabled",
        "Live broadcasts",
        195,
        -460
    )

    local networkNote = CreateLabel(
        frame,
        "Realm network is experimental.",
        24,
        -494
    )

    networkNote:SetTextColor(
        0.65, 0.65, 0.65
    )

    -- Cooldown

    CreateSection(
        frame,
        "COOLDOWN ESTIMATE",
        -520
    )

    CreateLabel(
        frame,
        "Onyxia cooldown (hours):",
        24,
        -554
    )

    local input = CreateFrame(
        "EditBox",
        "ForeverBuffsCooldownInput",
        frame,
        "InputBoxTemplate"
    )

    input:SetSize(75, 24)

    input:SetPoint(
        "TOPRIGHT",
        frame,
        "TOPRIGHT",
        -24,
        -548
    )

    input:SetAutoFocus(false)

    input:SetScript(
        "OnEscapePressed",
        function(self)
            self:ClearFocus()
        end
    )

    input:SetScript(
        "OnEnterPressed",
        function(self)
            self:ClearFocus()
            FB:SaveSettings()
        end
    )

    self.Settings.cooldownInput = input

    local cooldownNote = CreateLabel(
        frame,
        "Estimated cooldown; not server verified.",
        24,
        -582
    )

    cooldownNote:SetTextColor(
        0.65, 0.65, 0.65
    )

    -- Buttons

    local reset = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelButtonTemplate"
    )

    reset:SetSize(112, 26)
    reset:SetText("Reset UI")

    reset:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        14,
        18
    )

    reset:SetScript(
        "OnClick",
        function()
            FB:RestoreAppearance()
        end
    )

    local test = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelButtonTemplate"
    )

    test:SetSize(112, 26)
    test:SetText("Test Alert")

    test:SetPoint(
        "BOTTOM",
        frame,
        "BOTTOM",
        0,
        18
    )

    test:SetScript(
        "OnClick",
        function()
            if FB.TestBroadcastAlert then
                FB:TestBroadcastAlert()
            elseif FB.TestAlert then
                FB:TestAlert()
            end
        end
    )

    local save = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelButtonTemplate"
    )

    save:SetSize(112, 26)
    save:SetText("Save & Close")

    save:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -14,
        18
    )

    save:SetScript(
        "OnClick",
        function()
            if FB:SaveSettings() then
                frame:Hide()
            end
        end
    )

    frame:Hide()

    self:RefreshSettings()
end

function FB:ToggleSettings()
    if not self.Settings.frame then
        self:CreateSettings()
    end

    local frame = self.Settings.frame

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
        if FB.initialized then
            FB:ToggleSettings()
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        if FB.initialized then
            FB:InitializeSettings()
        end
    end
)

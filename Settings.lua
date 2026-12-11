
local FB = ForeverBuffs

FB.Settings = {
    frame = nil,
    controls = {},
}

local function CreateCheckbox(
    parent, label, key, y
)
    local checkbox = CreateFrame(
        "CheckButton",
        nil,
        parent,
        "UICheckButtonTemplate"
    )

    checkbox:SetPoint("TOPLEFT", 20, y)

    local text = checkbox:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontNormal"
    )

    text:SetPoint("LEFT", checkbox, "RIGHT", 4, 0)
    text:SetText(label)

    checkbox:SetScript("OnClick", function()
        FB.db[key] =
            checkbox:GetChecked() and true or false

        if FB.UpdateMinimapVisibility then
            FB:UpdateMinimapVisibility()
        end

        if FB.UpdateUI then
            FB:UpdateUI()
        end
    end)

    FB.Settings.controls[key] = checkbox

    return checkbox
end

local function CreateButton(
    parent, label, width, point, x, y, callback
)
    local button = CreateFrame(
        "Button",
        nil,
        parent,
        "UIPanelButtonTemplate"
    )

    button:SetWidth(width)
    button:SetHeight(25)
    button:SetPoint(point, parent, point, x, y)
    button:SetText(label)
    button:SetScript("OnClick", callback)

    return button
end

function FB:RefreshSettings()
    for key, checkbox in pairs(
        self.Settings.controls
    ) do
        checkbox:SetChecked(
            self.db[key] ~= false
        )
    end

    if self.Settings.cooldownInput then
        self.Settings.cooldownInput:SetText(
            tostring(
                self:GetCooldown("onyxia") / 3600
            )
        )
    end

    if self.Settings.scaleSlider then
        self.Settings.scaleSlider:SetValue(
            (self.db.scale or 1) * 100
        )
    end
end

function FB:SaveSettings()
    local input = self.Settings.cooldownInput
    local hours = tonumber(input:GetText())

    if not hours or hours < 0.1 or hours > 48 then
        self:Print(
            "Enter a cooldown between 0.1 and 48 hours."
        )
        return false
    end

    self.db.cooldowns.onyxia =
        math.floor(hours * 3600)

    input:ClearFocus()

    if self.UpdateUI then
        self:UpdateUI()
    end

    self:Print("Settings saved.")

    return true
end

function FB:RestoreSettings()
    self.db.enabled = true
    self.db.showMinimap = true
    self.db.syncEnabled = true
    self.db.chatAlerts = true
    self.db.soundAlerts = true
    self.db.screenAlerts = true
    self.db.locked = false
    self.db.scale = 1

    self.db.cooldowns.onyxia =
        self.Buffs.onyxia.cooldown

    if self.UI.frame then
        self.UI.frame:SetScale(1)
    end

    self:UpdateMinimapVisibility()
    self:RefreshSettings()
    self:UpdateUI()

    self:Print(
        "Default settings restored. Buff history preserved."
    )
end

function FB:CreateSettings()
    if self.Settings.frame then
        return
    end

    local frame = CreateFrame(
        "Frame",
        "ForeverBuffsSettingsFrame",
        UIParent
    )

    frame:SetWidth(370)
    frame:SetHeight(465)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)

    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile =
                "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile =
                "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 24,
            insets = {
                left = 6,
                right = 6,
                top = 6,
                bottom = 6,
            },
        })

        frame:SetBackdropColor(0, 0, 0, 0.95)
        frame:SetBackdropBorderColor(
            0.65, 0.48, 0.2, 1
        )
    else
        local bg = frame:CreateTexture(
            nil, "BACKGROUND"
        )

        bg:SetAllPoints(frame)

        if bg.SetColorTexture then
            bg:SetColorTexture(
                0.05, 0.05, 0.05, 0.95
            )
        else
            bg:SetTexture(
                0.05, 0.05, 0.05, 0.95
            )
        end
    end

    frame:RegisterForDrag("LeftButton")

    frame:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)

    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
    end)

    local title = frame:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontNormalLarge"
    )

    title:SetPoint("TOP", 0, -18)
    title:SetText("ForeverBuffs Settings")

    local close = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelCloseButton"
    )

    close:SetPoint("TOPRIGHT", -4, -4)

    CreateCheckbox(
        frame, "Enable ForeverBuffs",
        "enabled", -48
    )

    CreateCheckbox(
        frame, "Show minimap button",
        "showMinimap", -80
    )

    CreateCheckbox(
        frame, "Enable synchronization",
        "syncEnabled", -112
    )

    CreateCheckbox(
        frame, "Enable chat notifications",
        "chatAlerts", -144
    )

    CreateCheckbox(
        frame, "Enable sound notifications",
        "soundAlerts", -176
    )

    CreateCheckbox(
        frame, "Enable screen notifications",
        "screenAlerts", -208
    )

    CreateCheckbox(
        frame, "Lock tracker position",
        "locked", -240
    )

    local cooldownLabel =
        frame:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormal"
        )

    cooldownLabel:SetPoint(
        "TOPLEFT", 24, -287
    )

    cooldownLabel:SetText(
        "Onyxia cooldown (hours)"
    )

    local input = CreateFrame(
        "EditBox",
        nil,
        frame,
        "InputBoxTemplate"
    )

    input:SetWidth(75)
    input:SetHeight(25)
    input:SetPoint("TOPRIGHT", -28, -280)
    input:SetAutoFocus(false)
    input:SetMaxLetters(6)

    input:SetScript("OnEnterPressed", function()
        FB:SaveSettings()
    end)

    input:SetScript("OnEscapePressed", function()
        input:ClearFocus()
        FB:RefreshSettings()
    end)

    self.Settings.cooldownInput = input

    local scaleLabel =
        frame:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormal"
        )

    scaleLabel:SetPoint("TOPLEFT", 24, -330)
    scaleLabel:SetText("Interface scale: 100%")

    local slider = CreateFrame(
        "Slider",
        "ForeverBuffsScaleSlider",
        frame,
        "OptionsSliderTemplate"
    )

    slider:SetWidth(290)
    slider:SetHeight(16)
    slider:SetPoint("TOP", 0, -355)
    slider:SetMinMaxValues(70, 150)
    slider:SetValueStep(10)

    slider:SetScript(
        "OnValueChanged",
        function(self, value)
            value = tonumber(value)
                or self:GetValue()

            value =
                math.floor(value / 10 + 0.5) * 10

            FB.db.scale = value / 100

            scaleLabel:SetText(
                "Interface scale: "
                .. value .. "%"
            )

            if FB.UI.frame then
                FB.UI.frame:SetScale(
                    FB.db.scale
                )
            end
        end
    )

    self.Settings.scaleSlider = slider

    CreateButton(
        frame, "Defaults", 100,
        "BOTTOMLEFT", 20, 20,
        function()
            FB:RestoreSettings()
        end
    )

    CreateButton(
        frame, "Test Alert", 100,
        "BOTTOM", 0, 20,
        function()
            FB:TestAlert()
        end
    )

    CreateButton(
        frame, "Save", 100,
        "BOTTOMRIGHT", -20, 20,
        function()
            if FB:SaveSettings() then
                frame:Hide()
            end
        end
    )

    self.Settings.frame = frame

    frame:Hide()
end

function FB:ToggleSettings()
    if not self.initialized then
        return
    end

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

SLASH_FOREVERBUFFSSETTINGS1 = "/fbsettings"

SlashCmdList["FOREVERBUFFSSETTINGS"] =
    function()
        FB:ToggleSettings()
    end

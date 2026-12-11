
local FB = ForeverBuffs

FB.UI = {
    elapsed = 0,
    frame = nil,
}

local GOLD = {1, 0.82, 0}
local GREEN = {0.3, 1, 0.4}
local RED = {1, 0.3, 0.3}
local GRAY = {0.7, 0.7, 0.7}

local function CreateText(
    parent, size, point, x, y
)
    local text = parent:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontNormal"
    )

    text:SetPoint(point, parent, point, x, y)
    text:SetFont(
        "Fonts\\FRIZQT__.TTF",
        size,
        "OUTLINE"
    )

    return text
end

local function CreateButton(
    parent, label, width, x, y, callback
)
    local button = CreateFrame(
        "Button",
        nil,
        parent,
        "UIPanelButtonTemplate"
    )

    button:SetWidth(width)
    button:SetHeight(24)
    button:SetPoint(
        "BOTTOMLEFT",
        parent,
        "BOTTOMLEFT",
        x,
        y
    )

    button:SetText(label)
    button:SetScript("OnClick", callback)

    return button
end

function FB:CreateUI()
    if self.UI.frame then
        return
    end

    local frame = CreateFrame(
        "Frame",
        "ForeverBuffsFrame",
        UIParent
    )

    frame:SetWidth(320)
    frame:SetHeight(315)
    frame:SetFrameStrata("MEDIUM")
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
        local background = frame:CreateTexture(
            nil, "BACKGROUND"
        )

        background:SetAllPoints(frame)

        if background.SetColorTexture then
            background:SetColorTexture(
                0.05, 0.05, 0.05, 0.95
            )
        else
            background:SetTexture(
                0.05, 0.05, 0.05, 0.95
            )
        end
    end

    local position = self.db.position

    frame:SetPoint(
        position.point or "CENTER",
        UIParent,
        position.point or "CENTER",
        position.x or 0,
        position.y or 0
    )

    frame:SetScale(self.db.scale or 1)

    frame:RegisterForDrag("LeftButton")

    frame:SetScript("OnDragStart", function()
        if not FB.db.locked then
            frame:StartMoving()
        end
    end)

    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()

        local point, relativeTo, relativePoint,
            x, y = frame:GetPoint()

        FB.db.position = {
            point = point,
            x = x,
            y = y,
        }
    end)

    local title = CreateText(
        frame, 18, "TOPLEFT", 16, -16
    )

    title:SetText("ForeverBuffs")
    title:SetTextColor(unpack(GOLD))

    local close = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelCloseButton"
    )

    close:SetPoint("TOPRIGHT", -4, -4)

    close:SetScript("OnClick", function()
        frame:Hide()
        FB.db.uiHidden = true
    end)

    local icon = frame:CreateTexture(
        nil, "ARTWORK"
    )

    icon:SetWidth(42)
    icon:SetHeight(42)
    icon:SetPoint("TOPLEFT", 16, -48)
    icon:SetTexture(FB.Buffs.onyxia.icon)

    self.UI.buffName = CreateText(
        frame, 15, "TOPLEFT", 68, -48
    )

    self.UI.buffName:SetText("Onyxia")

    self.UI.buffDescription = CreateText(
        frame, 10, "TOPLEFT", 68, -67
    )

    self.UI.buffDescription:SetText(
        "Rallying Cry of the Dragonslayer"
    )

    self.UI.city = CreateText(
        frame, 11, "TOPLEFT", 68, -82
    )

    self.UI.city:SetText(
        (self.faction or "Unknown")
        .. " - "
        .. (self:GetBuffCity("onyxia") or "Unknown")
    )

    local cooldownLabel = CreateText(
        frame, 12, "TOPLEFT", 16, -108
    )

    cooldownLabel:SetText("Estimated cooldown")

    self.UI.cooldown = CreateText(
        frame, 26, "TOPLEFT", 16, -128
    )

    self.UI.cooldown:SetText("--:--:--")

    local bar = CreateFrame(
        "StatusBar", nil, frame
    )

    bar:SetWidth(288)
    bar:SetHeight(10)
    bar:SetPoint("TOPLEFT", 16, -164)

    bar:SetStatusBarTexture(
        "Interface\\TargetingFrame\\UI-StatusBar"
    )

    bar:SetStatusBarColor(0.75, 0.55, 0.15)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)

    self.UI.bar = bar

    self.UI.status = CreateText(
        frame, 12, "TOPLEFT", 16, -182
    )

    self.UI.personal = CreateText(
        frame, 12, "TOPLEFT", 16, -207
    )

    self.UI.lastDrop = CreateText(
        frame, 11, "TOPLEFT", 16, -227
    )

    self.UI.source = CreateText(
        frame, 11, "TOPLEFT", 16, -245
    )

    CreateButton(
        frame, "Sync", 90, 16, 28,
        function()
            FB:RequestSync()
        end
    )

    self.UI.lockButton = CreateButton(
        frame, "Lock", 90, 115, 28,
        function()
            FB.db.locked = not FB.db.locked
            FB:UpdateUI()
        end
    )

    CreateButton(
        frame, "Test Alert", 90, 214, 28,
        function()
            FB:TestAlert()
        end
    )

    local version = CreateText(
        frame, 10, "BOTTOMLEFT", 16, 12
    )

    version:SetText("ForeverBuffs v" .. FB.version)
    version:SetTextColor(unpack(GRAY))

    self.UI.frame = frame

    self:UpdateUI()

    if self.db.uiHidden then
        frame:Hide()
    else
        frame:Show()
    end
end

function FB:UpdateUI()
    if not self.initialized
        or not self.UI.frame then
        return
    end

    local buffKey = "onyxia"
    local remaining =
        self:GetCooldownRemaining(buffKey)

    local timer = self:GetTimer(buffKey)
    local cooldown = self:GetCooldown(buffKey)

    if remaining == nil then
        self.UI.cooldown:SetText("--:--:--")
        self.UI.cooldown:SetTextColor(unpack(GRAY))

        self.UI.status:SetText(
            "WAITING FOR DROP DATA"
        )

        self.UI.status:SetTextColor(unpack(GRAY))
        self.UI.bar:SetValue(0)

    elseif remaining <= 0 then
        self.UI.cooldown:SetText("00:00:00")
        self.UI.cooldown:SetTextColor(unpack(GREEN))

        self.UI.status:SetText(
            "ESTIMATED READY - AWAITING TURN-IN"
        )

        self.UI.status:SetTextColor(unpack(GREEN))
        self.UI.bar:SetValue(0)

    else
        self.UI.cooldown:SetText(
            self:FormatTime(remaining)
        )

        self.UI.cooldown:SetTextColor(unpack(GOLD))
        self.UI.status:SetText("ON COOLDOWN")
        self.UI.status:SetTextColor(unpack(GOLD))

        self.UI.bar:SetValue(
            math.min(
                1,
                remaining / math.max(1, cooldown)
            )
        )
    end

    local personal =
        self:GetPersonalRemaining(buffKey)

    if personal and personal > 0 then
        self.UI.personal:SetText(
            "Personal buff: "
            .. self:FormatTime(personal)
        )

        self.UI.personal:SetTextColor(unpack(GREEN))

    elseif self.Tracker.personal[buffKey] then
        self.UI.personal:SetText(
            "Personal buff: Active (time unknown)"
        )

        self.UI.personal:SetTextColor(unpack(GREEN))

    else
        self.UI.personal:SetText(
            "Personal buff: Not active"
        )

        self.UI.personal:SetTextColor(unpack(GRAY))
    end

    if timer and timer.lastDrop then
        self.UI.lastDrop:SetText(
            "Last drop: "
            .. date("%m/%d %I:%M %p", timer.lastDrop)
        )

        self.UI.source:SetText(
            "Source: "
            .. tostring(timer.source or "Unknown")
        )
    else
        self.UI.lastDrop:SetText(
            "Last drop: Unknown"
        )

        self.UI.source:SetText(
            "Source: Waiting for data"
        )
    end

    self.UI.lockButton:SetText(
        self.db.locked and "Unlock" or "Lock"
    )
end

function FB:ToggleUI()
    if not self.UI.frame then
        self:CreateUI()
        return
    end

    if self.UI.frame:IsShown() then
        self.UI.frame:Hide()
        self.db.uiHidden = true
    else
        self.UI.frame:Show()
        self.db.uiHidden = false
        self:UpdateUI()
    end
end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:CreateUI()
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized
        or not FB.UI.frame
        or not FB.UI.frame:IsShown() then
        return
    end

    FB.UI.elapsed =
        FB.UI.elapsed + (elapsed or 0)

    if FB.UI.elapsed >= 1 then
        FB.UI.elapsed = 0
        FB:UpdateUI()
    end
end)

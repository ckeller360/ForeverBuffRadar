
local FB = ForeverBuffs

FB.UI = {
    frame = nil,
    elapsed = 0,
}

function FB:InitializeUISettings()
    local defaults = {
        uiOpacity = 0.50,
        compactMode = true,
        showPersonal = true,
        showSource = true,
        uiWidth = 250,
        uiHeight = 165,
    }

    for key, value in pairs(defaults) do
        if self.db[key] == nil then
            self.db[key] = value
        end
    end

    if not self.db.uiCustomizationInitialized then
        self.db.scale = 0.80
        self.db.uiCustomizationInitialized = true
    end
end

local function CreateText(
    parent, size, x, y, r, g, b
)
    local text = parent:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontNormal"
    )

    text:SetFont(
        "Fonts\\FRIZQT__.TTF",
        size,
        ""
    )

    text:SetPoint(
        "TOPLEFT",
        parent,
        "TOPLEFT",
        x,
        y
    )

    text:SetTextColor(
        r or 1,
        g or 0.82,
        b or 0
    )

    text:SetJustifyH("LEFT")

    return text
end

local function CreateButton(
    parent, text, width, height
)
    local button = CreateFrame(
        "Button",
        nil,
        parent,
        "UIPanelButtonTemplate"
    )

    button:SetSize(width, height)
    button:SetText(text)

    return button
end

function FB:SaveUIPosition()
    local frame = self.UI.frame

    if not frame then
        return
    end

    local point, relativeTo,
        relativePoint, x, y =
        frame:GetPoint()

    self.db.position = {
        point = point or "CENTER",
        relativePoint =
            relativePoint or "CENTER",
        x = x or 0,
        y = y or 0,
    }
end

function FB:ApplyUISettings()
    local frame = self.UI.frame

    if not frame then
        return
    end

    local scale = tonumber(self.db.scale)
        or 0.80

    local opacity =
        tonumber(self.db.uiOpacity)
        or 0.50

    scale = math.max(
        0.50,
        math.min(1.50, scale)
    )

    opacity = math.max(
        0,
        math.min(1, opacity)
    )

    frame:SetScale(scale)

    frame.background:SetColorTexture(
        0.025,
        0.025,
        0.025,
        opacity
    )

    local compact = self.db.compactMode
    local personal = self.db.showPersonal

    local minimumHeight

    if compact then
        minimumHeight = personal
            and 165 or 145
    else
        minimumHeight = personal
            and 290 or 270
    end

    local minimumWidth = compact
        and 250 or 320

    local width = math.max(
        minimumWidth,
        tonumber(self.db.uiWidth)
            or minimumWidth
    )

    local height = math.max(
        minimumHeight,
        tonumber(self.db.uiHeight)
            or minimumHeight
    )

    frame:SetSize(width, height)

    if frame.SetResizeBounds then
        frame:SetResizeBounds(
            minimumWidth,
            minimumHeight,
            600,
            600
        )

    elseif frame.SetMinResize then
        frame:SetMinResize(
            minimumWidth,
            minimumHeight
        )
    end

    frame.title:SetText(
        compact and "ForeverBuffs"
            or "ForeverBuffs"
    )

    frame.buffName:SetText(
        compact and "Dragonslayer"
            or "Onyxia"
    )

    frame.cooldownLabel:SetShown(
        not compact
    )

    frame.city:SetShown(
        not compact
    )

    frame.lastDrop:SetShown(
        not compact
    )

    frame.source:SetShown(
        not compact
        and self.db.showSource
    )

    frame.personal:SetShown(personal)

    frame.syncButton:SetShown(
        not compact
    )

    frame.lockButton:SetShown(
        not compact
    )

    frame.testButton:SetShown(
        not compact
    )

    frame.version:SetShown(
        not compact
    )

    frame.resizeHandle:SetShown(
        not self.db.locked
    )

    frame.lockButton:SetText(
        self.db.locked
            and "Unlock" or "Lock"
    )

    frame:EnableMouse(true)

    frame.timer:ClearAllPoints()
    frame.status:ClearAllPoints()
    frame.personal:ClearAllPoints()

    if compact then
        frame.timer:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            14,
            -65
        )

        frame.status:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            14,
            -100
        )

        frame.personal:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            14,
            -122
        )

    else
        frame.timer:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            14,
            -110
        )

        frame.status:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            14,
            -148
        )

        frame.personal:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            14,
            -172
        )
    end

    self:UpdateUI()
end

function FB:SetCompactMode(enabled)
    self.db.compactMode = enabled

    if enabled then
        self.db.uiWidth = 250
        self.db.uiHeight = 165
    else
        self.db.uiWidth = 320
        self.db.uiHeight = 290
    end

    self:ApplyUISettings()
end

function FB:CreateUI()
    if self.UI.frame then
        return
    end

    self:InitializeUISettings()

    local frame = CreateFrame(
        "Frame",
        "ForeverBuffsFrame",
        UIParent
    )

    self.UI.frame = frame

    frame:SetSize(250, 165)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")

    local position =
        self.db.position or {}

    frame:SetPoint(
        position.point or "CENTER",
        UIParent,
        position.relativePoint
            or position.point
            or "CENTER",
        position.x or 0,
        position.y or 0
    )

    frame:SetScript(
        "OnDragStart",
        function(self)
            if not FB.db.locked then
                self:StartMoving()
            end
        end
    )

    frame:SetScript(
        "OnDragStop",
        function(self)
            self:StopMovingOrSizing()
            FB:SaveUIPosition()
        end
    )

    frame.background =
        frame:CreateTexture(
            nil,
            "BACKGROUND"
        )

    frame.background:SetAllPoints(frame)

    frame.background:SetColorTexture(
        0.025,
        0.025,
        0.025,
        0.50
    )

    frame.title = CreateText(
        frame, 16, 14, -12
    )

    frame.title:SetText("ForeverBuffs")

    frame.closeButton = CreateFrame(
        "Button",
        nil,
        frame,
        "UIPanelCloseButton"
    )

    frame.closeButton:SetPoint(
        "TOPRIGHT",
        frame,
        "TOPRIGHT",
        2,
        2
    )

    frame.closeButton:SetScript(
        "OnClick",
        function()
            FB.db.uiHidden = true
            frame:Hide()
        end
    )

    frame.settingsButton = CreateButton(
        frame, "*", 25, 22
    )

    frame.settingsButton:SetPoint(
        "TOPRIGHT",
        frame,
        "TOPRIGHT",
        -30,
        -6
    )

    frame.settingsButton:SetScript(
        "OnClick",
        function()
            if FB.ToggleSettings then
                FB:ToggleSettings()
            end
        end
    )

    frame.settingsButton:SetScript(
        "OnEnter",
        function(self)
            GameTooltip:SetOwner(
                self,
                "ANCHOR_RIGHT"
            )

            GameTooltip:SetText(
                "ForeverBuffs Settings"
            )

            GameTooltip:Show()
        end
    )

    frame.settingsButton:SetScript(
        "OnLeave",
        function()
            GameTooltip:Hide()
        end
    )

    frame.buffIcon =
        frame:CreateTexture(
            nil,
            "ARTWORK"
        )

    frame.buffIcon:SetSize(28, 28)

    frame.buffIcon:SetPoint(
        "TOPLEFT",
        frame,
        "TOPLEFT",
        14,
        -34
    )

    frame.buffIcon:SetTexture(
        self.Buffs.onyxia.icon
    )

    frame.buffName = CreateText(
        frame, 14, 50, -40
    )

    frame.city = CreateText(
        frame, 11, 50, -59
    )

    frame.cooldownLabel = CreateText(
        frame, 12, 14, -88
    )

    frame.cooldownLabel:SetText(
        "Estimated cooldown"
    )

    frame.timer = CreateText(
        frame,
        27,
        14,
        -65,
        1, 1, 1
    )

    frame.status = CreateText(
        frame,
        11,
        14,
        -100,
        0.75, 0.75, 0.75
    )

    frame.personal = CreateText(
        frame,
        12,
        14,
        -122,
        0.3, 1, 0.3
    )

    frame.lastDrop = CreateText(
        frame, 11, 14, -195
    )

    frame.source = CreateText(
        frame, 11, 14, -214
    )

    frame.syncButton = CreateButton(
        frame, "Sync", 85, 22
    )

    frame.syncButton:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        14,
        28
    )

    frame.syncButton:SetScript(
        "OnClick",
        function()
            FB:RequestSync()
        end
    )

    frame.lockButton = CreateButton(
        frame, "Lock", 85, 22
    )

    frame.lockButton:SetPoint(
        "LEFT",
        frame.syncButton,
        "RIGHT",
        8,
        0
    )

    frame.lockButton:SetScript(
        "OnClick",
        function()
            FB.db.locked =
                not FB.db.locked

            FB:ApplyUISettings()
        end
    )

    frame.testButton = CreateButton(
        frame, "Test Alert", 85, 22
    )

    frame.testButton:SetPoint(
        "LEFT",
        frame.lockButton,
        "RIGHT",
        8,
        0
    )

    frame.testButton:SetScript(
        "OnClick",
        function()
            if FB.TestAlert then
                FB:TestAlert()
            end
        end
    )

    frame.version =
        frame:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormalSmall"
        )

    frame.version:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        14,
        8
    )

    frame.version:SetText(
        "ForeverBuffs v"
        .. tostring(self.version)
    )

    frame.version:SetTextColor(
        0.65, 0.65, 0.65
    )

    frame.resizeHandle = CreateFrame(
        "Button",
        nil,
        frame
    )

    frame.resizeHandle:SetSize(16, 16)

    frame.resizeHandle:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -2,
        2
    )

    frame.resizeHandle:SetNormalTexture(
        "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"
    )

    frame.resizeHandle:SetHighlightTexture(
        "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"
    )

    frame.resizeHandle:SetPushedTexture(
        "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down"
    )

    frame.resizeHandle:SetScript(
        "OnMouseDown",
        function()
            if not FB.db.locked then
                frame:StartSizing(
                    "BOTTOMRIGHT"
                )
            end
        end
    )

    frame.resizeHandle:SetScript(
        "OnMouseUp",
        function()
            frame:StopMovingOrSizing()

            FB.db.uiWidth =
                frame:GetWidth()

            FB.db.uiHeight =
                frame:GetHeight()

            FB:SaveUIPosition()
        end
    )

    self:ApplyUISettings()

    if self.db.uiHidden then
        frame:Hide()
    else
        frame:Show()
    end
end

function FB:UpdateUI()
    local frame = self.UI.frame

    if not frame
        or not self.initialized then
        return
    end

    local buffKey = "onyxia"

    local remaining =
        self:GetCooldownRemaining(buffKey)

    local personal =
        self:GetPersonalRemaining(buffKey)

    local timer =
        self:GetTimer(buffKey)

    local incoming =
        self.GetIncomingBroadcast
        and self:GetIncomingBroadcast(buffKey)

    local localIncoming =
        self.GetIncomingRemaining
        and self:GetIncomingRemaining(buffKey)

    frame.city:SetText(
        (self.faction or "Unknown")
        .. " - "
        .. (
            self:GetBuffCity(buffKey)
            or "Capital city"
        )
    )

    if incoming
        or (
            type(localIncoming) == "number"
            and localIncoming > 0
        ) then

        frame.timer:SetText("INCOMING")

        frame.timer:SetTextColor(
            1, 0.82, 0
        )

        frame.status:SetText(
            "Possible incoming world buff"
        )

    elseif remaining == nil then
        frame.timer:SetText("--:--:--")

        frame.timer:SetTextColor(
            0.75, 0.75, 0.75
        )

        frame.status:SetText(
            "Waiting for drop data"
        )

    elseif remaining <= 0 then
        frame.timer:SetText("READY")

        frame.timer:SetTextColor(
            0.3, 1, 0.3
        )

        frame.status:SetText(
            "Estimated ready - awaiting drop"
        )

    else
        frame.timer:SetText(
            self:FormatTime(remaining)
        )

        frame.timer:SetTextColor(
            1, 1, 1
        )

        frame.status:SetText(
            "Estimated cooldown"
        )
    end

    if personal then
        frame.personal:SetText(
            "Personal: "
            .. self:FormatTime(personal)
        )

        frame.personal:SetTextColor(
            0.3, 1, 0.3
        )

    elseif self.Tracker.personal[buffKey] then
        frame.personal:SetText(
            "Personal: Active"
        )

        frame.personal:SetTextColor(
            0.3, 1, 0.3
        )

    else
        frame.personal:SetText(
            "Personal: Not active"
        )

        frame.personal:SetTextColor(
            0.65, 0.65, 0.65
        )
    end

    if timer and timer.lastDrop then
        frame.lastDrop:SetText(
            "Last drop: "
            .. date(
                "%m/%d %H:%M",
                timer.lastDrop
            )
        )

        frame.source:SetText(
            "Source: "
            .. tostring(
                timer.source or "Unknown"
            )
        )

    else
        frame.lastDrop:SetText(
            "Last drop: Unknown"
        )

        frame.source:SetText(
            "Source: Waiting for data"
        )
    end
end

function FB:ToggleUI()
    if not self.UI.frame then
        self:CreateUI()
        return
    end

    local frame = self.UI.frame

    if frame:IsShown() then
        frame:Hide()
        self.db.uiHidden = true
    else
        frame:Show()
        self.db.uiHidden = false
        self:ApplyUISettings()
    end
end

SLASH_FOREVERBUFFSUI1 = "/fbui"

SlashCmdList["FOREVERBUFFSUI"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "compact" then
            FB:SetCompactMode(true)

        elseif msg == "full" then
            FB:SetCompactMode(false)

        elseif msg == "lock" then
            FB.db.locked = true
            FB:ApplyUISettings()

        elseif msg == "unlock" then
            FB.db.locked = false
            FB:ApplyUISettings()

        elseif msg == "hide" then
            FB.db.uiHidden = true
            FB.UI.frame:Hide()

        elseif msg == "show" then
            FB.db.uiHidden = false
            FB.UI.frame:Show()

        elseif msg == "reset" then
            FB.db.scale = 0.80
            FB.db.uiOpacity = 0.50
            FB.db.compactMode = true
            FB.db.showPersonal = true
            FB.db.showSource = true
            FB.db.uiWidth = 250
            FB.db.uiHeight = 165
            FB.db.locked = false

            FB.UI.frame:ClearAllPoints()

            FB.UI.frame:SetPoint(
                "CENTER",
                UIParent,
                "CENTER",
                0,
                0
            )

            FB:SaveUIPosition()
            FB:ApplyUISettings()

            FB:Print(
                "Interface defaults restored."
            )

        else
            FB:Print("/fbui compact")
            FB:Print("/fbui full")
            FB:Print("/fbui lock")
            FB:Print("/fbui unlock")
            FB:Print("/fbui hide")
            FB:Print("/fbui show")
            FB:Print("/fbui reset")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript(
    "OnEvent",
    function()
        if FB.initialized then
            FB:CreateUI()
        end
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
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
    end
)


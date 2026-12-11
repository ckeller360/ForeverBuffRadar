
local FB = ForeverBuffs

FB.UI = {
    elapsed = 0,
    frame = nil,
    rows = {},
}

local stateColors = {
    incoming = {1, 0.82, 0},
    release = {1, 0.55, 0},
    confirmed = {0.25, 1, 0.35},
    reported = {1, 0.75, 0.35},
    observed = {0.35, 0.85, 1},
    ready = {0.25, 1, 0.35},
    cooldown = {0.65, 0.80, 1},
    unknown = {0.65, 0.65, 0.65},
    unavailable = {0.45, 0.45, 0.45},
}

function FB:InitializeUISettings()
    local defaults = {
        uiOpacity = 0.50,
        compactMode = true,
        showPersonal = true,
        showSource = true,
        uiWidth = 280,
        uiHeight = 220,
        scale = 0.80,
        uiHidden = false,
        locked = false,
    }

    for key, value in pairs(defaults) do
        if self.db[key] == nil then
            self.db[key] = value
        end
    end

    if not self.db.multiBuffUIInitialized then
        self.db.uiWidth = 280
        self.db.uiHeight = 220

        self.db.multiBuffUIInitialized =
            true
    end
end

function FB:SaveUIPosition()
    local frame =
        self.UI.frame

    if not frame then
        return
    end

    local point, _, relativePoint, x, y =
        frame:GetPoint()

    self.db.position = {
        point = point or "CENTER",

        relativePoint =
            relativePoint or "CENTER",

        x = x or 0,
        y = y or 0,
    }
end

function FB:RestoreUIPosition()
    local frame =
        self.UI.frame

    if not frame then
        return
    end

    local position =
        self.db.position or {}

    frame:ClearAllPoints()

    frame:SetPoint(
        position.point or "CENTER",
        UIParent,
        position.relativePoint
            or position.point
            or "CENTER",
        position.x or 0,
        position.y or 0
    )
end

function FB:CreateUIBuffRow(buffKey)
    local parent =
        self.UI.frame

    local config =
        self:GetBuffConfig(buffKey)

    local row =
        CreateFrame("Frame", nil, parent)

    row:SetHeight(80)

    row.background =
        row:CreateTexture(
            nil,
            "BACKGROUND"
        )

    row.background:SetAllPoints()

    row.background:SetColorTexture(
        0.12,
        0.12,
        0.12,
        0.35
    )

    row.icon =
        row:CreateTexture(
            nil,
            "ARTWORK"
        )

    row.icon:SetSize(32, 32)

    row.icon:SetPoint(
        "TOPLEFT",
        row,
        "TOPLEFT",
        8,
        -8
    )

    row.icon:SetTexture(
        config.icon
    )

    row.name =
        row:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormal"
        )

    row.name:SetPoint(
        "TOPLEFT",
        row.icon,
        "TOPRIGHT",
        8,
        0
    )

    row.name:SetPoint(
        "RIGHT",
        row,
        "RIGHT",
        -8,
        0
    )

    row.name:SetJustifyH("LEFT")

    row.name:SetText(
        config.shortName
        or config.name
    )

    row.name:SetTextColor(
        config.color.r,
        config.color.g,
        config.color.b
    )

    row.timer =
        row:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormalLarge"
        )

    row.timer:SetPoint(
        "TOPLEFT",
        row.name,
        "BOTTOMLEFT",
        0,
        -3
    )

    row.timer:SetText("--:--:--")

    row.status =
        row:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlightSmall"
        )

    row.status:SetPoint(
        "TOPLEFT",
        row.timer,
        "BOTTOMLEFT",
        0,
        -3
    )

    row.status:SetText(
        "Waiting for data"
    )

    row.personal =
        row:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlightSmall"
        )

    row.personal:SetPoint(
        "TOPLEFT",
        row.status,
        "BOTTOMLEFT",
        0,
        -4
    )

    row.personal:SetTextColor(
        0.35,
        0.85,
        1
    )

    row.personal:SetText(
        "Personal: Not active"
    )

    row.source =
        row:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontDisableSmall"
        )

    row.source:SetPoint(
        "TOPLEFT",
        row.personal,
        "BOTTOMLEFT",
        0,
        -4
    )

    row.source:SetPoint(
        "RIGHT",
        row,
        "RIGHT",
        -8,
        0
    )

    row.source:SetJustifyH("LEFT")

    row.source:SetText(
        "Source: Unknown"
    )

    row.lastDrop =
        row:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontDisableSmall"
        )

    row.lastDrop:SetPoint(
        "TOPLEFT",
        row.source,
        "BOTTOMLEFT",
        0,
        -3
    )

    row.lastDrop:SetText(
        "Last drop: Unknown"
    )

    row.buffKey = buffKey

    row:EnableMouse(true)

    row:SetScript(
        "OnEnter",
        function(self)
            if not GameTooltip then
                return
            end

            GameTooltip:SetOwner(
                self,
                "ANCHOR_RIGHT"
            )

            GameTooltip:SetText(
                FB:GetBuffName(buffKey)
            )

            GameTooltip:AddLine(
                "City: "
                .. (
                    FB:GetBuffCity(buffKey)
                    or "Unknown"
                ),
                1,
                1,
                1
            )

            local cooldown =
                FB:GetCooldown(buffKey)

            if cooldown then
                GameTooltip:AddLine(
                    "Estimated cooldown: "
                    .. FB:FormatTime(cooldown),
                    0.8,
                    0.8,
                    0.8
                )
            else
                GameTooltip:AddLine(
                    "Cooldown not configured",
                    0.8,
                    0.8,
                    0.8
                )
            end

            GameTooltip:AddLine(
                "Confidence: "
                .. FB:GetTimerConfidence(
                    buffKey
                ),
                0.8,
                0.8,
                0.8
            )

            if buffKey == "onyxia" then
                GameTooltip:AddLine(
                    "Onyxia and Nefarian "
                    .. "share this aura.",
                    0.8,
                    0.8,
                    0.8,
                    true
                )
            end

            GameTooltip:Show()
        end
    )

    row:SetScript(
        "OnLeave",
        function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end
    )

    self.UI.rows[buffKey] = row

    return row
end

function FB:ApplyUISettings()
    local frame =
        self.UI.frame

    if not frame then
        return
    end

    local compact =
        self.db.compactMode == true

    local scale =
        tonumber(self.db.scale)
        or 0.80

    scale = math.max(
        0.50,
        math.min(1.50, scale)
    )

    local opacity =
        tonumber(self.db.uiOpacity)
        or 0.50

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

    local available =
        self:GetAvailableBuffs()

    local rowHeight =
        compact and 78 or 116

    local footerHeight =
        compact and 28 or 62

    local minWidth =
        compact and 280 or 330

    local minHeight =
        32
        + (#available * (rowHeight + 5))
        + footerHeight

    local width = math.max(
        minWidth,
        tonumber(self.db.uiWidth)
            or minWidth
    )

    local height = math.max(
        minHeight,
        tonumber(self.db.uiHeight)
            or minHeight
    )

    if frame.SetResizeBounds then
        frame:SetResizeBounds(
            minWidth,
            minHeight,
            700,
            800
        )
    elseif frame.SetMinResize then
        frame:SetMinResize(
            minWidth,
            minHeight
        )
    end

    frame:SetSize(width, height)

    for _, row in pairs(
        self.UI.rows
    ) do
        row:Hide()
    end

    for index, buffKey in ipairs(
        available
    ) do
        local row =
            self.UI.rows[buffKey]
            or self:CreateUIBuffRow(
                buffKey
            )

        row:ClearAllPoints()

        local offset =
            32
            + ((index - 1)
                * (rowHeight + 5))

        row:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            8,
            -offset
        )

        row:SetPoint(
            "TOPRIGHT",
            frame,
            "TOPRIGHT",
            -8,
            -offset
        )

        row:SetHeight(rowHeight)

        row.personal:SetShown(
            self.db.showPersonal ~= false
        )

        row.source:SetShown(
            not compact
            and self.db.showSource ~= false
        )

        row.lastDrop:SetShown(
            not compact
        )

        row:Show()
    end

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
        and "Unlock"
        or "Lock"
    )

    if self.db.uiHidden then
        frame:Hide()
    else
        frame:Show()
    end

    self:UpdateUI()
end

function FB:SetCompactMode(enabled)
    self.db.compactMode =
        enabled == true

    if enabled then
        self.db.uiWidth = 280
        self.db.uiHeight = 220
    else
        self.db.uiWidth = 330
        self.db.uiHeight = 340
    end

    self:ApplyUISettings()
end

function FB:UpdateUIBuffRow(buffKey)
    local row =
        self.UI.rows[buffKey]

    if not row then
        return
    end

    local state =
        self:GetLiveState(buffKey)

    local color =
        stateColors[state]
        or stateColors.unknown

    local label =
        self:GetLiveStateLabel(buffKey)

    local announcement =
        self:GetLiveAnnouncement(
            buffKey
        )

    local timer =
        self:GetTimer(buffKey)

    local remaining =
        self:GetCooldownRemaining(
            buffKey
        )

    if announcement then
        if announcement.stage == "release"
            and announcement.verified then

            row.timer:SetText(
                "RELEASE"
            )
        else
            row.timer:SetText(
                "INCOMING"
            )
        end

        if not announcement.verified then
            label =
                "Incoming - player report"
        end

    elseif state == "confirmed" then
        row.timer:SetText(
            "DROPPED"
        )

    elseif state == "reported" then
        row.timer:SetText(
            "REPORTED"
        )

    elseif type(remaining) == "number" then
        if remaining <= 0 then
            row.timer:SetText(
                "EST. READY"
            )
        else
            row.timer:SetText(
                self:FormatTime(
                    remaining
                )
            )
        end
    else
        row.timer:SetText(
            "--:--:--"
        )
    end

    row.timer:SetTextColor(
        color[1],
        color[2],
        color[3]
    )

    row.status:SetText(label)

    row.status:SetTextColor(
        color[1],
        color[2],
        color[3]
    )

    local personal =
        self:GetPersonalRemaining(
            buffKey
        )

    if type(personal) == "number"
        and personal > 0 then

        row.personal:SetText(
            "Personal: "
            .. self:FormatTime(
                personal
            )
        )

        row.personal:SetTextColor(
            0.35,
            1,
            0.45
        )
    else
        row.personal:SetText(
            "Personal: Not active"
        )

        row.personal:SetTextColor(
            0.65,
            0.65,
            0.65
        )
    end

    local source = "Unknown"

    if announcement then
        source =
            announcement.source
            or "Unknown"

    elseif timer then
        source =
            timer.source
            or "Unknown"
    end

    row.source:SetText(
        "Source: " .. source
    )

    if timer
        and timer.lastDrop then

        row.lastDrop:SetText(
            "Last drop: "
            .. date(
                "%m/%d %H:%M:%S",
                timer.lastDrop
            )
        )
    else
        row.lastDrop:SetText(
            "Last drop: Unknown"
        )
    end
end

function FB:UpdateUI()
    if not self.initialized
        or not self.UI.frame then

        return
    end

    local frame =
        self.UI.frame

    if not frame:IsShown() then
        return
    end

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        self:UpdateUIBuffRow(
            buffKey
        )
    end

    if not self.db.enabled then
        frame.networkStatus:SetText(
            "ForeverBuffs disabled"
        )

        frame.networkStatus:SetTextColor(
            0.8,
            0.3,
            0.3
        )

    elseif self.db.networkEnabled
        and self.Network
        and self.Network.connected then

        frame.networkStatus:SetText(
            "Network: Connected"
        )

        frame.networkStatus:SetTextColor(
            0.3,
            1,
            0.4
        )

    elseif self.db.networkEnabled then
        frame.networkStatus:SetText(
            "Network: Connecting"
        )

        frame.networkStatus:SetTextColor(
            1,
            0.75,
            0.25
        )
    else
        frame.networkStatus:SetText(
            "Network: Disabled"
        )

        frame.networkStatus:SetTextColor(
            0.65,
            0.65,
            0.65
        )
    end

    if self.faction == "Alliance"
        and self.RequiresCommunitySetup
        and self:RequiresCommunitySetup() then

        frame.setupButton:Show()
    else
        frame.setupButton:Hide()
    end

    frame.lockButton:SetText(
        self.db.locked
        and "Unlock"
        or "Lock"
    )

    frame.resizeHandle:SetShown(
        not self.db.locked
    )
end

function FB:CreateUI()
    if self.UI.frame then
        return
    end

    self:InitializeUISettings()

    local frame =
        CreateFrame(
            "Frame",
            "ForeverBuffsFrame",
            UIParent
        )

    self.UI.frame = frame

    frame:SetSize(280, 220)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:EnableMouse(true)

    frame.background =
        frame:CreateTexture(
            nil,
            "BACKGROUND"
        )

    frame.background:SetAllPoints()

    frame.background:SetColorTexture(
        0.025,
        0.025,
        0.025,
        0.50
    )

    frame.header =
        CreateFrame(
            "Frame",
            nil,
            frame
        )

    frame.header:SetPoint(
        "TOPLEFT"
    )

    frame.header:SetPoint(
        "TOPRIGHT"
    )

    frame.header:SetHeight(30)
    frame.header:EnableMouse(true)

    frame.header:RegisterForDrag(
        "LeftButton"
    )

    frame.header:SetScript(
        "OnDragStart",
        function()
            if not FB.db.locked then
                frame:StartMoving()
            end
        end
    )

    frame.header:SetScript(
        "OnDragStop",
        function()
            frame:StopMovingOrSizing()
            FB:SaveUIPosition()
        end
    )

    frame.title =
        frame.header:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontNormal"
        )

    frame.title:SetPoint(
        "LEFT",
        frame.header,
        "LEFT",
        10,
        0
    )

    frame.title:SetText(
        "ForeverBuffs"
    )

    frame.title:SetTextColor(
        1,
        0.82,
        0.25
    )

    frame.faction =
        frame.header:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlightSmall"
        )

    frame.faction:SetPoint(
        "LEFT",
        frame.title,
        "RIGHT",
        8,
        0
    )

    frame.faction:SetText(
        self.faction or ""
    )

    if self.faction == "Horde" then
        frame.faction:SetTextColor(
            0.95,
            0.30,
            0.30
        )
    else
        frame.faction:SetTextColor(
            0.35,
            0.65,
            1
        )
    end

    frame.closeButton =
        CreateFrame(
            "Button",
            nil,
            frame.header,
            "UIPanelCloseButton"
        )

    frame.closeButton:SetSize(
        24,
        24
    )

    frame.closeButton:SetPoint(
        "RIGHT",
        frame.header,
        "RIGHT",
        -2,
        0
    )

    frame.closeButton:SetScript(
        "OnClick",
        function()
            FB.db.uiHidden = true
            frame:Hide()
        end
    )

    frame.settingsButton =
        CreateFrame(
            "Button",
            nil,
            frame.header,
            "UIPanelButtonTemplate"
        )

    frame.settingsButton:SetSize(
        24,
        22
    )

    frame.settingsButton:SetPoint(
        "RIGHT",
        frame.closeButton,
        "LEFT",
        -2,
        0
    )

    frame.settingsButton:SetText("*")

    frame.settingsButton:SetScript(
        "OnClick",
        function()
            if FB.ToggleSettings then
                FB:ToggleSettings()
            end
        end
    )

    frame.networkStatus =
        frame:CreateFontString(
            nil,
            "OVERLAY",
            "GameFontHighlightSmall"
        )

    frame.networkStatus:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        10,
        10
    )

    frame.networkStatus:SetText(
        "Network: Disabled"
    )

    frame.setupButton =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelButtonTemplate"
        )

    frame.setupButton:SetSize(
        78,
        20
    )

    frame.setupButton:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -20,
        6
    )

    frame.setupButton:SetText(
        "Setup"
    )

    frame.setupButton:SetScript(
        "OnClick",
        function()
            if FB.OpenCommunitySetup then
                FB:OpenCommunitySetup()

            elseif FB.ShowNPCSetup then
                FB:ShowNPCSetup()
            end
        end
    )

    frame.syncButton =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelButtonTemplate"
        )

    frame.syncButton:SetSize(
        72,
        22
    )

    frame.syncButton:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        10,
        32
    )

    frame.syncButton:SetText("Sync")

    frame.syncButton:SetScript(
        "OnClick",
        function()
            if FB.RequestSync then
                FB:RequestSync()
            end
        end
    )

    frame.lockButton =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelButtonTemplate"
        )

    frame.lockButton:SetSize(
        72,
        22
    )

    frame.lockButton:SetPoint(
        "LEFT",
        frame.syncButton,
        "RIGHT",
        5,
        0
    )

    frame.lockButton:SetText("Lock")

    frame.lockButton:SetScript(
        "OnClick",
        function()
            FB.db.locked =
                not FB.db.locked

            FB:ApplyUISettings()
        end
    )

    frame.testButton =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelButtonTemplate"
        )

    frame.testButton:SetSize(
        90,
        22
    )

    frame.testButton:SetPoint(
        "LEFT",
        frame.lockButton,
        "RIGHT",
        5,
        0
    )

    frame.testButton:SetText(
        "Test Alert"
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
            "GameFontDisableSmall"
        )

    frame.version:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -18,
        58
    )

    frame.version:SetText(
        "v"
        .. tostring(
            self.version or "0.1.0"
        )
    )

    frame.resizeHandle =
        CreateFrame(
            "Button",
            nil,
            frame
        )

    frame.resizeHandle:SetSize(
        16,
        16
    )

    frame.resizeHandle:SetPoint(
        "BOTTOMRIGHT"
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

    self:RestoreUIPosition()
    self:ApplyUISettings()
end

function FB:ToggleUI()
    if not self.UI.frame then
        self:CreateUI()
    end

    local frame =
        self.UI.frame

    if frame:IsShown() then
        self.db.uiHidden = true
        frame:Hide()
    else
        self.db.uiHidden = false
        frame:Show()
        self:UpdateUI()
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
            FB:ApplyUISettings()

        elseif msg == "show" then
            FB.db.uiHidden = false
            FB:ApplyUISettings()

        elseif msg == "reset" then
            FB.db.position = {
                point = "CENTER",
                relativePoint = "CENTER",
                x = 0,
                y = 0,
            }

            FB.db.scale = 0.80
            FB.db.uiOpacity = 0.50
            FB.db.uiHidden = false
            FB.db.locked = false

            FB:SetCompactMode(true)
            FB:RestoreUIPosition()

            FB:Print(
                "UI appearance reset."
            )

        elseif msg == "" then
            FB:ToggleUI()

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
        if not FB.initialized then
            return
        end

        FB.UI.elapsed =
            FB.UI.elapsed + elapsed

        if FB.UI.elapsed < 1 then
            return
        end

        FB.UI.elapsed = 0

        FB:UpdateUI()
    end
)


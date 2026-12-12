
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
    cooldown = {0.90, 0.60, 0.25},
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
end

function FB:SaveUIPosition()
    local frame = self.UI.frame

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
    local frame = self.UI.frame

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

local function CreateText(
    parent,
    template
)
    local text =
        parent:CreateFontString(
            nil,
            "OVERLAY",
            template
        )

    text:SetJustifyH("LEFT")

    return text
end

local function CreateButton(
    parent,
    text,
    width,
    callback
)
    local button =
        CreateFrame(
            "Button",
            nil,
            parent,
            "UIPanelButtonTemplate"
        )

    button:SetSize(width, 22)
    button:SetText(text)

    button:SetScript(
        "OnClick",
        callback
    )

    return button
end

function FB:CreateUIBuffRow(buffKey)
    local config =
        self:GetBuffConfig(buffKey)

    local row =
        CreateFrame(
            "Frame",
            nil,
            self.UI.frame
        )

    row.buffKey = buffKey

    row.background =
        row:CreateTexture(
            nil,
            "BACKGROUND"
        )

    row.background:SetAllPoints()

    row.background:SetColorTexture(
        0.12, 0.12, 0.12, 0.35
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

    row.icon:SetTexture(config.icon)

    row.name =
        CreateText(
            row,
            "GameFontNormal"
        )

    row.name:SetText(
        config.shortName
        or config.name
    )

    local color =
        config.color
        or {r = 1, g = 1, b = 1}

    row.name:SetTextColor(
        color.r,
        color.g,
        color.b
    )

    row.timer =
        CreateText(
            row,
            "GameFontNormalLarge"
        )

    row.status =
        CreateText(
            row,
            "GameFontHighlightSmall"
        )

    row.personal =
        CreateText(
            row,
            "GameFontHighlightSmall"
        )

    row.source =
        CreateText(
            row,
            "GameFontHighlightSmall"
        )

    row.lastDrop =
        CreateText(
            row,
            "GameFontDisableSmall"
        )

    row.confidence =
        CreateText(
            row,
            "GameFontDisableSmall"
        )

    row.progress = CreateFrame("StatusBar", nil, row)
    row.progress:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    row.progress:SetMinMaxValues(0, 1)
    row.progress:SetStatusBarColor(0.82, 0.57, 0.23)
    row.progress:SetHeight(3)
    row.progress:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 48, 4)
    row.progress:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 4)
    row.progress:Hide()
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
                1, 1, 1
            )

            GameTooltip:AddLine(
                FB:GetLiveStateLabel(buffKey),
                1, 0.82, 0.25,
                true
            )

            GameTooltip:AddLine(
                "Confidence: "
                .. FB:GetTimerConfidence(
                    buffKey
                ),
                0.8, 0.8, 0.8,
                true
            )

            local announcement =
                FB:GetLiveAnnouncement(
                    buffKey
                )

            local timer =
                FB:GetDisplayTimer(buffKey)

            if announcement then
                GameTooltip:AddLine(
                    "Announcement source: "
                    .. tostring(
                        announcement.source
                        or "Unknown"
                    ),
                    0.8, 0.8, 0.8,
                    true
                )

                if announcement.sender then
                    GameTooltip:AddLine(
                        "Sender: "
                        .. announcement.sender,
                        0.8, 0.8, 0.8
                    )
                end
            end

            if timer then
                GameTooltip:AddLine(
                    "Timer source: "
                    .. tostring(timer.source),
                    0.8, 0.8, 0.8,
                    true
                )
            end

            local cooldown =
                FB:GetCooldown(buffKey)

            if type(cooldown) == "number" then
                GameTooltip:AddLine(
                    "Configured cooldown: "
                    .. FB:FormatTime(cooldown),
                    0.8, 0.8, 0.8
                )
            else
                GameTooltip:AddLine(
                    "Cooldown not configured.",
                    0.8, 0.8, 0.8
                )
            end

            GameTooltip:AddLine(
                "Cooldowns are estimates, "
                .. "not guaranteed drop times.",
                1, 0.75, 0.25,
                true
            )

            GameTooltip:AddLine(
                "Layer identity is unverified.",
                0.8, 0.8, 0.8,
                true
            )

            if buffKey == "onyxia" then
                GameTooltip:AddLine(
                    "Onyxia and Nefarian "
                    .. "share the Dragonslayer aura.",
                    0.8, 0.8, 0.8,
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

function FB:LayoutUIBuffRow(row)
    local compact =
        self.db.compactMode == true

    local fields = {
        row.name,
        row.timer,
        row.status,
    }

    if self.db.showPersonal ~= false then
        table.insert(
            fields,
            row.personal
        )

        row.personal:Show()
    else
        row.personal:Hide()
    end

    if self.db.showSource ~= false then
        table.insert(
            fields,
            row.source
        )

        row.source:Show()
    else
        row.source:Hide()
    end

    if not compact then
        table.insert(
            fields,
            row.lastDrop
        )

        table.insert(
            fields,
            row.confidence
        )

        row.lastDrop:Show()
        row.confidence:Show()
    else
        row.lastDrop:Hide()
        row.confidence:Hide()
    end

    local y = 7

    for _, field in ipairs(fields) do
        field:ClearAllPoints()

        field:SetPoint(
            "TOPLEFT",
            row,
            "TOPLEFT",
            48,
            -y
        )

        field:SetPoint(
            "RIGHT",
            row,
            "RIGHT",
            -8,
            0
        )

        if field.SetWordWrap then
            field:SetWordWrap(false)
        end

        if field.SetMaxLines then
            field:SetMaxLines(1)
        end

        if field == row.timer then
            y = y + 23
        else
            y = y + 15
        end
    end

    local height =
        math.max(58, y + 10)

    row:SetHeight(height)

    return height
end

function FB:UpdateUIBuffRow(buffKey)
    local row =
        self.UI.rows[buffKey]

    if not row then
        return
    end

    local state =
        self:GetLiveState(buffKey)

    local label =
        self:GetLiveStateLabel(buffKey)

    local announcement =
        self:GetLiveAnnouncement(buffKey)

    local timer =
        self:GetDisplayTimer(buffKey)

    local remaining =
        self:GetDisplayCooldownRemaining(
            buffKey
        )

    local color =
        stateColors[state]
        or stateColors.unknown

    if timer
        and timer.reported
        and (
            state == "ready"
            or state == "cooldown"
        ) then

        color = stateColors.reported
    end

    if state == "incoming" then
        row.timer:SetText("INCOMING")

    elseif state == "release" then
        row.timer:SetText("RELEASE")

    elseif state == "confirmed" then
        row.timer:SetText("DROPPED")

    elseif state == "reported" then
        row.timer:SetText("REPORTED")

    elseif state == "ready" then
        row.timer:SetText("EST. READY")

    elseif state == "cooldown"
        and type(remaining) == "number" then

        row.timer:SetText(
            self:FormatTime(remaining)
        )

    else
        row.timer:SetText("--:--:--")
    end

    row.timer:SetTextColor(
        color[1],
        color[2],
        color[3]
    )

    local cooldown = self:GetCooldown(buffKey)
    if state == "cooldown" and type(remaining) == "number" and type(cooldown) == "number" and cooldown > 0 then
        row.progress:SetValue(math.max(0, math.min(1, remaining / cooldown)))
        row.progress:Show()
    else
        row.progress:Hide()
    end
    row.status:SetText(label)

    row.status:SetTextColor(
        color[1],
        color[2],
        color[3]
    )

    local personal =
        self:GetPersonalRemaining(buffKey)

    if type(personal) == "number"
        and personal > 0 then

        row.personal:SetText(
            "Personal: "
            .. self:FormatTime(personal)
        )

        row.personal:SetTextColor(
            0.35, 1, 0.45
        )

    elseif self:HasPersonalBuff(buffKey) then
        row.personal:SetText(
            "Personal: Active"
        )

        row.personal:SetTextColor(
            0.35, 1, 0.45
        )
    else
        row.personal:SetText(
            "Personal: Not active"
        )

        row.personal:SetTextColor(
            0.65, 0.65, 0.65
        )
    end

    local source = "Unknown"

    if announcement
        and (
            state == "incoming"
            or state == "release"
        ) then

        if announcement.verified then
            source = "Local NPC"
        else
            source =
                "Report: "
                .. tostring(
                    announcement.sender
                    or "Player"
                )
        end

    elseif timer then
        source =
            timer.source or "Unknown"
    end

    row.source:SetText(
        "Source: " .. source
    )

    if timer and timer.reported then
        row.source:SetTextColor(
            1, 0.75, 0.35
        )
    else
        row.source:SetTextColor(
            0.75, 0.75, 0.75
        )
    end

    if timer
        and type(timer.lastDrop) == "number" then

        local prefix =
            timer.reported
            and "Reported drop: "
            or "Last drop: "

        row.lastDrop:SetText(
            prefix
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

    row.confidence:SetText(
        "Confidence: "
        .. self:GetTimerConfidence(buffKey)
    )
end

function FB:ApplyUISettings()
    local frame = self.UI.frame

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
        0.025, 0.025, 0.025, opacity
    )

    for _, row in pairs(self.UI.rows) do
        row:Hide()
    end

    local offset = 34

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        local row =
            self.UI.rows[buffKey]
            or self:CreateUIBuffRow(
                buffKey
            )

        row:ClearAllPoints()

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

        local height =
            self:LayoutUIBuffRow(row)

        offset =
            offset + height + 5

        row:Show()
    end

    local minWidth =
        compact and 280 or 350

    local minHeight =
        offset
        + (compact and 30 or 64)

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

    width = math.min(700, width)
    height = math.min(800, height)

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

    if self.db.uiHidden then
        frame:Hide()
    else
        frame:Show()
    end

    self:UpdateUI()
end

local ApplyDashboardSettings = FB.ApplyUISettings

function FB:ApplyUISettings()
    local frame = self.UI.frame
    if not frame or not frame.radarToggle then return end
    ApplyDashboardSettings(self)
    local expanded = self.db.radarExpanded == true
    frame.title:SetText(expanded and "ForeverBuffRadar" or "Buff Radar")
    frame.title:ClearAllPoints()
    frame.title:SetPoint("TOPLEFT", frame.header, "TOPLEFT", 10, expanded and -8 or -4)
    frame.faction:SetShown(expanded)
    frame.settingsButton:SetShown(expanded)
    frame.closeButton:Hide()
    frame.radarToggle:SetText(expanded and "^" or "v")
    frame.radarToggle:Show()
    frame.radarStatus:SetShown(not expanded)
    frame.networkStatus:SetShown(expanded)
    frame.historyButton:SetShown(expanded)
    frame.communityButton:SetShown(expanded)
    frame.syncButton:SetShown(expanded)
    frame.lockButton:SetShown(expanded)
    frame.testButton:Hide()
    frame.version:Hide()
    frame.setupButton:SetShown(expanded and self.faction == "Alliance" and self.OpenCommunitySetup ~= nil)
    frame.resizeHandle:Hide()
    for _, row in pairs(self.UI.rows) do row:SetShown(expanded and self:IsBuffAvailable(row.buffKey)) end
    for _, icon in pairs(frame.radarIcons) do icon:SetShown(not expanded) end
    if expanded then
        frame:SetWidth(math.max(350, frame:GetWidth()))
        frame:SetHeight(frame:GetHeight() + (self.db.compactMode and 36 or 8))
    else
        frame:SetSize(250, 40)
    end
    self:UpdateUI()
end

function FB:SetCompactMode(enabled)
    self.db.compactMode =
        enabled == true

    self.db.uiWidth =
        enabled and 280 or 350

    self.db.uiHeight =
        enabled and 220 or 340

    self:ApplyUISettings()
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
        self:UpdateUIBuffRow(buffKey)
    end

    if not self.db.enabled then
        frame.networkStatus:SetText(
            "Addon disabled"
        )

        frame.networkStatus:SetTextColor(
            0.9, 0.35, 0.35
        )

    elseif not self.db.syncEnabled then
        frame.networkStatus:SetText(
            "Sync disabled"
        )

        frame.networkStatus:SetTextColor(
            0.65, 0.65, 0.65
        )

    elseif not self.db.networkEnabled then
        frame.networkStatus:SetText(
            "Network: Disabled"
        )

        frame.networkStatus:SetTextColor(
            0.65, 0.65, 0.65
        )

    elseif self.Network
        and self.Network.connected then

        frame.networkStatus:SetText(
            "Network: Connected"
        )

        frame.networkStatus:SetTextColor(
            0.3, 1, 0.4
        )

    else
        frame.networkStatus:SetText(
            "Network: Connecting"
        )

        frame.networkStatus:SetTextColor(
            1, 0.75, 0.25
        )
    end

    frame.setupButton:SetShown(
        self.faction == "Alliance"
        and self.OpenCommunitySetup ~= nil
    )

    frame.lockButton:SetText(
        self.db.locked
        and "Unlock"
        or "Lock"
    )

    frame.resizeHandle:SetShown(
        not self.db.locked
    )
    if frame.radarToggle then
        local expanded = self.db.radarExpanded == true
        frame.setupButton:SetShown(expanded and self.faction == "Alliance" and self.OpenCommunitySetup ~= nil)
        frame.resizeHandle:Hide()
        local status = frame.networkStatus:GetText() or "Network: Unknown"
        local r,g,b = frame.networkStatus:GetTextColor()
        for key, icon in pairs(frame.radarIcons) do
            local state = self:GetLiveState(key)
            local c = stateColors[state] or stateColors.unknown
            local alpha = 1
            if state == "incoming" or state == "release" then
                alpha = math.floor(GetTime()) % 2 == 0 and 1 or 0.35
            end
            icon.edge:SetColorTexture(c[1],c[2],c[3],alpha)
            icon.texture:SetDesaturated(state == "unknown" or state == "unavailable")
            if self.db.enabled and (state == "incoming" or state == "release") then
                status = (self:GetBuffConfig(key).shortName or key) .. " incoming"
                r,g,b = 1,0.82,0.25
            end
        end
        if self:CanUseNetwork() and status == "Network: Connected" and self.GetCommunityPeers then
            status = "Online: " .. #self:GetCommunityPeers() .. " others"
        end
        frame.radarStatus:SetText(status)
        frame.radarStatus:SetTextColor(r,g,b)
    end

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
        0.025, 0.025, 0.025, 0.50
    )

    frame.header =
        CreateFrame(
            "Frame",
            nil,
            frame
        )

    frame.header:SetPoint("TOPLEFT")
    frame.header:SetPoint("TOPRIGHT")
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
        CreateText(
            frame.header,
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
        "ForeverBuffRadar"
    )

    frame.title:SetTextColor(
        1, 0.82, 0.25
    )

    frame.faction =
        CreateText(
            frame.header,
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
            0.95, 0.30, 0.30
        )
    else
        frame.faction:SetTextColor(
            0.35, 0.65, 1
        )
    end

    frame.closeButton =
        CreateFrame(
            "Button",
            nil,
            frame.header,
            "UIPanelCloseButton"
        )

    frame.closeButton:SetSize(24, 24)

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
        CreateButton(
            frame.header,
            "*",
            24,
            function()
                if FB.ToggleSettings then
                    FB:ToggleSettings()
                end
            end
        )

    frame.settingsButton:SetPoint(
        "RIGHT",
        frame.closeButton,
        "LEFT",
        -2,
        0
    )

    frame.networkStatus =
        CreateText(
            frame,
            "GameFontHighlightSmall"
        )

    frame.networkStatus:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        10,
        10
    )

    frame.setupButton =
        CreateButton(
            frame,
            "Setup",
            78,
            function()
                if FB.OpenCommunitySetup then
                    FB:OpenCommunitySetup()
                end
            end
        )

    frame.setupButton:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -20,
        6
    )

    frame.syncButton =
        CreateButton(
            frame,
            "Sync",
            72,
            function()
                FB:RequestSync()
            end
        )

    frame.syncButton:SetPoint(
        "BOTTOMLEFT",
        frame,
        "BOTTOMLEFT",
        10,
        32
    )

    frame.lockButton =
        CreateButton(
            frame,
            "Lock",
            72,
            function()
                FB.db.locked =
                    not FB.db.locked

                FB:ApplyUISettings()

                if FB.RefreshSettings then
                    FB:RefreshSettings()
                end
            end
        )

    frame.lockButton:SetPoint(
        "LEFT",
        frame.syncButton,
        "RIGHT",
        5,
        0
    )

    frame.testButton =
        CreateButton(
            frame,
            "Test Alert",
            90,
            function()
                if FB.TestAlert then
                    FB:TestAlert("incoming")
                end
            end
        )

    frame.testButton:SetPoint(
        "LEFT",
        frame.lockButton,
        "RIGHT",
        5,
        0
    )

    frame.version =
        CreateText(
            frame,
            "GameFontDisableSmall"
        )

    frame.version:SetPoint(
        "BOTTOMRIGHT",
        frame,
        "BOTTOMRIGHT",
        -12,
        36
    )

    frame.version:SetText(
        "v" .. tostring(self.version)
    )

    frame.resizeHandle =
        CreateFrame(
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
        function(self, button)
            if button == "LeftButton"
                and not FB.db.locked then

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

    frame:SetScript(
        "OnHide",
        function()
            frame:StopMovingOrSizing()
        end
    )

    frame.radarToggle = CreateButton(frame.header, "+", 22, function()
        FB.db.radarExpanded = not FB.db.radarExpanded
        FB:ApplyUISettings()
    end)
    frame.radarToggle:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -5)
    frame.settingsButton:ClearAllPoints()
    frame.settingsButton:SetPoint("RIGHT", frame.radarToggle, "LEFT", -4, 0)
    frame.radarStatus = CreateText(frame, "GameFontHighlightSmall")
    frame.radarStatus:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 5)
    frame.radarStatus:SetWidth(150)
    frame.radarStatus:SetWordWrap(false)
    frame.radarIcons = {}
    for i, key in ipairs(self:GetAvailableBuffs()) do
        local icon = CreateFrame("Frame", nil, frame)
        icon:SetSize(24,24)
        icon:SetPoint("RIGHT", frame.radarToggle, "LEFT", -5-(i-1)*29, -3)
        icon.edge = icon:CreateTexture(nil,"BACKGROUND")
        icon.edge:SetAllPoints()
        icon.texture = icon:CreateTexture(nil,"ARTWORK")
        icon.texture:SetPoint("TOPLEFT",2,-2)
        icon.texture:SetPoint("BOTTOMRIGHT",-2,2)
        icon.texture:SetTexture(self:GetBuffConfig(key).icon)
        frame.radarIcons[key] = icon
    end
    frame.historyButton = CreateButton(frame, "History", 72, function()
        FB:ShowLiveHistory(10)
    end)
    frame.historyButton:SetPoint("LEFT",frame.lockButton,"RIGHT",5,0)
    frame.communityButton = CreateButton(frame, "Community", 92, function() FB:OpenCommunityRadar() end)
    frame.communityButton:SetPoint("LEFT",frame.historyButton,"RIGHT",5,0)
    self:RestoreUIPosition()
    self:ApplyUISettings()
end

function FB:ToggleUI()
    if not self.UI.frame then
        self:CreateUI()
    end

    self.db.uiHidden =
        self.UI.frame:IsShown()

    self:ApplyUISettings()
end

function FB:ResetUI()
    self.db.position = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
    }

    self.db.scale = 0.80
    self.db.uiOpacity = 0.50
    self.db.compactMode = true
    self.db.uiWidth = 280
    self.db.uiHeight = 220
    self.db.uiHidden = false
    self.db.radarExpanded = false
    self.db.locked = false
    self.db.showPersonal = true
    self.db.showSource = true

    self:RestoreUIPosition()
    self:ApplyUISettings()

    if self.RefreshSettings then
        self:RefreshSettings()
    end

    self:Print(
        "Tracker appearance reset."
    )
end

SLASH_FOREVERBUFFSUI1 = "/fbui"

SlashCmdList["FOREVERBUFFSUI"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "compact" then
            FB.db.radarExpanded = false
            FB:SetCompactMode(true)

        elseif msg == "full" then
            FB.db.radarExpanded = true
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
            FB:ResetUI()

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

        if FB.RefreshSettings then
            FB:RefreshSettings()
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



local FB = ForeverBuffs

FB.Minimap = {
    button = nil,
    dragging = false,
}

function FB:UpdateMinimapPosition()
    local button = self.Minimap.button

    if not button then
        return
    end

    local angle = math.rad(
        self.db.minimapAngle or 225
    )

    local radius = (Minimap:GetWidth() / 2) + 5

    button:ClearAllPoints()

    button:SetPoint(
        "CENTER",
        Minimap,
        "CENTER",
        math.cos(angle) * radius,
        math.sin(angle) * radius
    )
end

function FB:UpdateMinimapVisibility()
    if not self.Minimap.button then
        return
    end

    if self.db.showMinimap then
        self.Minimap.button:Show()
    else
        self.Minimap.button:Hide()
    end
end

function FB:ShowMinimapTooltip()
    if not GameTooltip then
        return
    end

    GameTooltip:SetOwner(
        self.Minimap.button,
        "ANCHOR_LEFT"
    )

    GameTooltip:ClearLines()

    GameTooltip:AddLine(
        "ForeverBuffs",
        1, 0.82, 0
    )

    GameTooltip:AddLine(
        "World Buff Tracker",
        0.7, 0.7, 0.7
    )

    GameTooltip:AddLine(" ")

    local remaining =
        self:GetCooldownRemaining("onyxia")

    if remaining == nil then
        GameTooltip:AddLine(
            "Onyxia: Waiting for data",
            0.7, 0.7, 0.7
        )

    elseif remaining <= 0 then
        GameTooltip:AddLine(
            "Onyxia: Estimated ready",
            0.3, 1, 0.4
        )

    else
        GameTooltip:AddLine(
            "Onyxia: "
                .. self:FormatTime(remaining),
            1, 0.82, 0
        )
    end

    local personal =
        self:GetPersonalRemaining("onyxia")

    if personal and personal > 0 then
        GameTooltip:AddLine(
            "Personal buff: "
                .. self:FormatTime(personal),
            0.3, 1, 0.4
        )

    elseif self.Tracker.personal.onyxia then
        GameTooltip:AddLine(
            "Personal buff: Active",
            0.3, 1, 0.4
        )

    else
        GameTooltip:AddLine(
            "Personal buff: Not active",
            0.7, 0.7, 0.7
        )
    end

    GameTooltip:AddLine(" ")

    GameTooltip:AddLine(
        "Left-click: Toggle tracker",
        1, 1, 1
    )

    GameTooltip:AddLine(
        "Right-click: Settings",
        1, 1, 1
    )

    GameTooltip:AddLine(
        "Middle-click: Synchronize",
        1, 1, 1
    )

    GameTooltip:AddLine(
        "Shift + drag: Move icon",
        1, 1, 1
    )

    GameTooltip:Show()
end

function FB:CreateMinimapButton()
    if self.Minimap.button or not Minimap then
        return
    end

    local button = CreateFrame(
        "Button",
        "ForeverBuffsMinimapButton",
        Minimap
    )

    button:SetWidth(32)
    button:SetHeight(32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(
        Minimap:GetFrameLevel() + 5
    )

    button:EnableMouse(true)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(
        nil,
        "BACKGROUND"
    )

    icon:SetWidth(20)
    icon:SetHeight(20)
    icon:SetPoint("CENTER", 0, 0)

    icon:SetTexture(
        self.Buffs.onyxia.icon
    )

    icon:SetTexCoord(
        0.08, 0.92, 0.08, 0.92
    )

    local border = button:CreateTexture(
        nil,
        "OVERLAY"
    )

    border:SetWidth(53)
    border:SetHeight(53)

    border:SetPoint(
        "TOPLEFT",
        button,
        "TOPLEFT",
        0,
        0
    )

    border:SetTexture(
        "Interface\\Minimap\\MiniMap-TrackingBorder"
    )

    button:SetHighlightTexture(
        "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
    )

    button:SetScript("OnClick", function(self, mouseButton)
        if FB.Minimap.dragging then
            return
        end

        if mouseButton == "LeftButton" then
            if not IsShiftKeyDown() then
                FB:ToggleUI()
            end

        elseif mouseButton == "RightButton" then
            if FB.ToggleSettings then
                FB:ToggleSettings()
            else
                FB:Print(
                    "Settings panel is under development."
                )
            end

        elseif mouseButton == "MiddleButton" then
            FB:RequestSync()
        end
    end)

    button:SetScript("OnEnter", function()
        FB:ShowMinimapTooltip()
    end)

    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    button:SetScript("OnDragStart", function()
        if not IsShiftKeyDown() then
            return
        end

        FB.Minimap.dragging = true
        GameTooltip:Hide()
    end)

    button:SetScript("OnDragStop", function()
        FB.Minimap.dragging = false
    end)

    button:SetScript("OnUpdate", function()
        if not FB.Minimap.dragging then
            return
        end

        local cursorX, cursorY =
            GetCursorPosition()

        local centerX, centerY =
            Minimap:GetCenter()

        if not centerX or not centerY then
            return
        end

        local scale =
            Minimap:GetEffectiveScale()

        cursorX = cursorX / scale
        cursorY = cursorY / scale

        local x = cursorX - centerX
        local y = cursorY - centerY

        local angle

        if math.atan2 then
            angle = math.atan2(y, x)

        elseif x > 0 then
            angle = math.atan(y / x)

        elseif x < 0 and y >= 0 then
            angle = math.atan(y / x) + math.pi

        elseif x < 0 and y < 0 then
            angle = math.atan(y / x) - math.pi

        elseif y > 0 then
            angle = math.pi / 2

        elseif y < 0 then
            angle = -math.pi / 2

        else
            angle = 0
        end

        FB.db.minimapAngle =
            math.deg(angle) % 360

        FB:UpdateMinimapPosition()
    end)

    self.Minimap.button = button

    self:UpdateMinimapPosition()
    self:UpdateMinimapVisibility()
end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:CreateMinimapButton()
    end
end)

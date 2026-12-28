
local FB = ForeverBuffs

FB.Community = {
    frame = nil,
    selectedBuff = "onyxia",
    capture = nil,
    pending = {},
}

function FB:InitializeCommunity()
    self.db.communityRules =
        self.db.communityRules or {}

    self.db.communityAuras =
        self.db.communityAuras or {}

    local realm =
        self:GetRealmIdentity()

    local scope =
        realm .. ":" .. self.faction

    self.db.communityRules[scope] =
        self.db.communityRules[scope] or {}

    self.db.communityAuras[scope] =
        self.db.communityAuras[scope] or {}

    self.Community.rules =
        self.db.communityRules[scope]

    self.Community.auras =
        self.db.communityAuras[scope]

    -- Evidence is scoped per character; realm/faction rules remain shared.
    self.db.communityCaptures = type(self.db.communityCaptures)=="table" and self.db.communityCaptures or {}
    local captureScope=scope..":"..tostring(self.player or "Unknown")
    local saved=self.db.communityCaptures[captureScope]
    if type(saved)~="table" then saved={};self.db.communityCaptures[captureScope]=saved end
    self.Community.savedCaptures=saved
    local capture=type(saved.activeKey)=="string" and saved[saved.activeKey] or nil
    self.Community.capture=type(capture)=="table" and capture.active==true and capture or nil
    self.Community.captureBaseline=nil -- Never reuse a previous login's expiration timestamps.
    if self.Community.capture then self.Community.selectedBuff=self.Community.capture.buffKey end
end

function FB:GetSavedCommunityCapture(buffKey)
    local captures=self.Community.savedCaptures
    if captures then return captures[buffKey or self.Community.selectedBuff] end
    local capture=self.Community.capture
    if capture and capture.buffKey==(buffKey or self.Community.selectedBuff) then return capture end
end

function FB:PauseCommunityCapture()
    local capture=self.Community.capture
    if capture then capture.active=false end
    if self.Community.savedCaptures then self.Community.savedCaptures.activeKey=nil end
    self.Community.capture=nil
    self.Community.captureBaseline=nil
end

function FB:ResetCommunityCaptureBaseline()
    self.Community.captureBaseline=nil
    local capture=self.Community.capture
    if capture and self.db.enabled and self:IsInBuffCity(capture.buffKey) then
        self.Community.captureBaseline=self:ScanCommunityAuras()
    end
end

function FB:IsCommunityAvailable()
    return self.initialized
        and self.faction == "Alliance"
end

function FB:GetCommunityRule(buffKey)
    if not self.Community.rules then
        return nil
    end

    return self.Community.rules[buffKey]
end

function FB:GetCommunityAura(buffKey)
    if not self.Community.auras then
        return nil
    end

    return self.Community.auras[buffKey]
end

function FB:RequiresCommunitySetup()
    if self.faction ~= "Alliance" then
        return false
    end

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        local rule =
            self:GetCommunityRule(buffKey)

        local builtin=false
        for _, known in ipairs(self:GetAnnouncementRules()) do
            if known.buffKey==buffKey and known.stage=="incoming" then builtin=true;break end
        end
        if not builtin and (not rule or rule.validated ~= true) then

            return true
        end
    end

    return false
end

function FB:StartCommunityCapture(buffKey)
    if not self:IsCommunityAvailable() or not self.db.enabled then
        return false
    end

    if not self:IsBuffAvailable(buffKey)
        or not self:IsInBuffCity(buffKey) then

        self:Print(
            "Visit a supported Alliance buff area "
            .. "before starting capture."
        )

        return false
    end

    if not self.Community.savedCaptures then self:InitializeCommunity() end
    self:PauseCommunityCapture()
    local saved=self.Community.savedCaptures
    local capture=saved[buffKey]
    if type(capture)~="table" then
        capture={buffKey=buffKey,started=self:GetCurrentTime(),messages={},auras={},auraHistory={}}
        saved[buffKey]=capture
    end
    capture.active=true
    capture.messages=capture.messages or {}
    capture.auras=capture.auras or {}
    capture.auraHistory=capture.auraHistory or {}
    self.Community.selectedBuff=buffKey
    self.Community.capture=capture
    saved.activeKey=buffKey
    self:ResetCommunityCaptureBaseline()

    self:Print(
        "Capture started/resumed for "
        .. self:GetBuffName(buffKey)
        .. ". Wait for a new world buff."
    )

    self:RefreshCommunitySetup()

    return true
end

function FB:CaptureCommunityNPC(
    message,
    sender,
    event
)
    local capture =
        self.Community.capture

    if not capture or not self.db.enabled then
        return
    end

    if not self:IsNPCDialogueEvent(event) then return end

    if not self:IsInBuffCity(
        capture.buffKey
    ) then
        return
    end

    if not self:IsReadableNPCText(message)
        or not self:IsReadableNPCText(sender)
        or message == ""
        or sender == "" then

        return
    end

    table.insert(capture.messages, {
        message = message,
        sender = sender,
        timestamp = self:GetCurrentTime(),
        event = event,
    })

    while #capture.messages > 100 do
        table.remove(capture.messages, 1)
    end

    self:RefreshCommunitySetup()
end

function FB:ScanCommunityAuras()
    if not C_UnitAuras
        or not C_UnitAuras.GetAuraDataByIndex then

        return {}
    end

    local found = {}

    for index = 1, 255 do
        local success, aura = pcall(
            C_UnitAuras.GetAuraDataByIndex,
            "player",
            index,
            "HELPFUL"
        )

        if not success or not aura then
            break
        end

        if aura.spellId then
            found[aura.spellId] = {
                name = aura.name,
                spellID = aura.spellId,
                duration = aura.duration,
                expires = aura.expirationTime,
            }
        end
    end

    return found
end

function FB:CaptureCommunityAuras()
    local capture =
        self.Community.capture

    if not capture or not self.db.enabled then
        return
    end

    if not self:IsInBuffCity(
        capture.buffKey
    ) then
        self.Community.captureBaseline=nil
        return
    end

    local current =
        self:ScanCommunityAuras()

    local previous = self.Community.captureBaseline
    self.Community.captureBaseline = current

    if not previous then
        return
    end

    local expectedName =
        self:GetBuffName(
            capture.buffKey
        )

    for spellID, aura in pairs(current) do
        local old =
            previous[spellID]

        local fresh =
            not old
            or (
                aura.expires
                and old.expires
                and aura.expires
                    > old.expires + 30
            )

        if fresh
            and aura.name == expectedName
            and aura.duration
            and aura.duration > 0
            and aura.expires
            and math.abs(
                aura.duration
                - (aura.expires - GetTime())
            ) <= 15 then

            capture.auras[spellID] = {
                name = aura.name,
                spellID = spellID,
                duration = aura.duration,

                timestamp =
                    self:GetCurrentTime(),
            }

            -- Preserve earlier captured pairings even if the aura later refreshes.
            capture.auraHistory=capture.auraHistory or {}
            local list=capture.auraHistory[spellID] or {}
            capture.auraHistory[spellID]=list
            list[#list+1]=capture.auras[spellID]
            while #list>20 do table.remove(list,1) end
            self:Print(
                "Fresh aura captured: "
                .. aura.name
                .. " ("
                .. spellID
                .. ")"
            )
        end
    end

    self:RefreshCommunitySetup()
end

function FB:ShowCommunityCapture()
    local capture = self:GetSavedCommunityCapture()

    if not capture then
        self:Print("No saved capture for the selected buff.")
        return
    end

    self:Print(
        "----- Captured NPC Messages -----"
    )

    for index, entry in ipairs(
        capture.messages
    ) do
        self:Print(
            index
            .. ". "
            .. entry.sender
            .. " [" .. tostring(entry.event or "NPC") .. "]: "
            .. entry.message
        )
    end

    self:Print(
        "----- Captured Fresh Auras -----"
    )

    for spellID, aura in pairs(
        capture.auras
    ) do
        self:Print(
            aura.name
            .. " | ID: "
            .. spellID
            .. " | Duration: "
            .. self:FormatTime(
                aura.duration
            )
        )
    end
end

function FB:SaveCommunityRule(
    messageIndex,
    phrase,
    spellID
)
    if not self:IsCommunityAvailable() then
        return false
    end

    local capture = self:GetSavedCommunityCapture()

    if not capture then
        self:Print("No saved capture for the selected buff.")
        return false
    end

    messageIndex =
        tonumber(messageIndex)

    spellID =
        tonumber(spellID)

    local entry =
        capture.messages[messageIndex]

    local aura = capture.auras[spellID]
    -- Match the selected message with the earliest subsequent captured
    -- fresh aura; later renewals must not destroy an earlier valid pair.
    if entry and capture.auraHistory and capture.auraHistory[spellID] then
        for _, observed in ipairs(capture.auraHistory[spellID]) do
            if observed.timestamp>=entry.timestamp and observed.timestamp-entry.timestamp<=90 then
                aura=observed
                break
            end
        end
    end

    phrase =
        self:NormalizeNPCText(phrase)

    if not entry or not aura then
        self:Print(
            "Select a captured NPC message "
            .. "and aura ID."
        )

        return false
    end

    if #phrase < 20
        or not string.find(
            self:NormalizeNPCText(
                entry.message
            ),
            phrase,
            1,
            true
        ) then

        self:Print(
            "Enter a distinctive phrase "
            .. "of at least 20 characters "
            .. "from the captured announcement."
        )

        return false
    end

    local delay =
        aura.timestamp - entry.timestamp

    if delay < 0
        or delay > 90 then

        self:Print(
            "The selected announcement "
            .. "must precede the fresh aura "
            .. "by no more than 90 seconds."
        )

        return false
    end

    local buffKey =
        capture.buffKey

    -- Shared Dragonslayer release text
    -- cannot identify Onyxia by itself.

    if buffKey == "onyxia"
        and not string.find(
            phrase,
            "onyxia",
            1,
            true
        ) then

        self:Print(
            "Choose an announcement phrase "
            .. "that specifically identifies "
            .. "Onyxia."
        )

        return false
    end

    self.Community.rules[buffKey] = {
        sender = entry.sender,
        phrase = phrase,
        spellID = spellID,
        duration = aura.duration,
        firstObserved = aura.timestamp,
        validated = false,
        observations = 1,
    }

    self.Community.auras[buffKey] = {
        spellID = spellID,
        name = aura.name,
        duration = aura.duration,
    }

    if self.Community.capture==capture then self:PauseCommunityCapture() end
    capture.active=false
    -- Retain saved evidence for later review; explicit clear removes it.

    self:Print(
        "Configuration saved locally. "
        .. "Wait for another matching "
        .. "announcement and fresh aura "
        .. "to validate it."
    )

    self:RefreshCommunitySetup()

    return true
end

function FB:ProcessCommunityNPC(
    message,
    sender,
    event
)
    if not self:IsCommunityAvailable()
        or not self.db.enabled then

        return
    end

    if not self:IsNPCDialogueEvent(event) then return end

    if not self:IsReadableNPCText(message) or not self:IsReadableNPCText(sender) then return end
    if self:MatchVerifiedAnnouncement(sender, message) then return end

    local text =
        self:NormalizeNPCText(message)

    local npc =
        self:NormalizeNPCText(sender)

    local now =
        self:GetCurrentTime()

    for buffKey, rule in pairs(
        self.Community.rules or {}
    ) do
        if self:IsBuffAvailable(buffKey)
            and self:IsInBuffCity(buffKey)
            and npc ==
                self:NormalizeNPCText(
                    rule.sender
                )
            and string.find(
                text,
                rule.phrase,
                1,
                true
            ) then

            local pending =
                self.Community.pending[
                    buffKey
                ]

            if not pending
                or now > pending.expires then

                self.Community.pending[
                    buffKey
                ] = {
                    timestamp = now,
                    expires = now + 90,

                    previousAuras =
                        self:ScanCommunityAuras(),
                }

                if rule.validated then
                    self.NPC.pending[buffKey] = {
                        buffKey = buffKey,
                        timestamp = now,
                        expires = now + 90,
                        sender = sender,
                        identity = buffKey,
                        verified = true,
                        stage = "incoming",
                        zone = GetRealZoneText(),
                        allowBroadcast = false,

                        ruleID =
                            "community_" .. buffKey,
                    }

                    self:OnVerifiedNPCAnnouncement(
                        buffKey,
                        self.NPC.pending[buffKey]
                    )
                else
                    self:Print(
                        "Matching custom "
                        .. "announcement detected. "
                        .. "Awaiting fresh aura."
                    )
                end
            end
        end
    end
end

function FB:ValidateCommunityDrops()
    if not self:IsCommunityAvailable()
        or not self.db.enabled then

        return
    end

    local now =
        self:GetCurrentTime()

    local current =
        self:ScanCommunityAuras()

    for buffKey, pending in pairs(
        self.Community.pending
    ) do
        local rule =
            self:GetCommunityRule(buffKey)

        if not rule
            or now > pending.expires
            or not self:IsInBuffCity(buffKey) then

            self.Community.pending[buffKey] =
                nil

        else
            local aura =
                current[rule.spellID]

            local previous =
                pending.previousAuras[
                    rule.spellID
                ]

            local fresh =
                aura
                and (
                    not previous
                    or (
                        aura.expires
                        and previous.expires
                        and aura.expires
                            > previous.expires + 30
                    )
                )

            if fresh
                and aura.name ==
                    self:GetBuffName(buffKey)
                and aura.duration
                and aura.duration > 0
                and aura.expires
                and math.abs(
                    aura.duration
                    - (aura.expires - GetTime())
                ) <= 15 then

                if not rule.validated then
                    if rule.importedFrom and rule.observations == 0 then
                        rule.observations = 1
                        rule.firstObserved = now
                    elseif now - rule.firstObserved > 120 then

                        rule.validated = true

                        rule.observations =
                            rule.observations + 1

                        rule.validatedAt = now

                        self:Print(
                            "Community configuration "
                            .. "validated for "
                            .. self:GetBuffName(
                                buffKey
                            )
                            .. "!"
                        )

                        self:Print(
                            "Future matching announcements are local-only until server rules are reviewed."
                        )
                    end
                end

                if rule.validated then
                    self:RecordBuffDrop(
                        buffKey,
                        now,
                        "Local",
                        true
                    )
                end

                self.Community.pending[buffKey] =
                    nil

                if self.ClearPendingNPCDrop then
                    self:ClearPendingNPCDrop(
                        buffKey
                    )
                end

                self:RefreshCommunitySetup()
            end
        end
    end
end

-- Extend aura identification using
-- locally captured Alliance aura data.

local previousIdentifyAura =
    FB.IdentifyPersonalAura

function FB:IdentifyPersonalAura(aura)
    if self.faction == "Alliance"
        and aura then

        local spellID =
            aura.spellId or aura.spellID

        for buffKey, config in pairs(
            self.Community.auras or {}
        ) do
            if spellID == config.spellID
                and aura.name == config.name then

                return buffKey,
                    self:GetBuffConfig(buffKey)
            end
        end
    end

    if previousIdentifyAura then
        return previousIdentifyAura(
            self,
            aura
        )
    end
end

function FB:ResetCommunityRule(buffKey)
    if not self:IsCommunityAvailable() then
        return
    end

    self.Community.rules[buffKey] = nil
    self.Community.auras[buffKey] = nil
    self.Community.pending[buffKey] = nil

    if self.ClearPendingNPCDrop then
        self:ClearPendingNPCDrop(buffKey)
    end

    self:Print(
        "Community configuration reset."
    )

    self:RefreshCommunitySetup()
end

function FB:RefreshCommunitySetup()
    local frame =
        self.Community.frame

    if not frame then
        return
    end

    local buffKey =
        self.Community.selectedBuff

    local rule =
        self:GetCommunityRule(buffKey)

    frame.buffLabel:SetText(
        self:GetBuffName(buffKey)
    )

    if buffKey == "stormwind" then
        frame.status:SetText("Status: Built-in Crier rule (beta)")
        frame.status:SetTextColor(1, 0.8, 0.2)
    elseif rule and rule.validated then
        frame.status:SetText(
            "Status: Locally validated"
        )

        frame.status:SetTextColor(
            0.3, 1, 0.4
        )

    elseif rule then
        frame.status:SetText(
            "Status: Awaiting validation"
        )

        frame.status:SetTextColor(
            1, 0.8, 0.2
        )

    else
        frame.status:SetText(
            "Status: Not configured"
        )

        frame.status:SetTextColor(
            0.8, 0.8, 0.8
        )
    end

    local capture = self:GetSavedCommunityCapture()

    if capture then
        local count = 0

        for _ in pairs(capture.auras) do
            count = count + 1
        end

        frame.captureStatus:SetText(
            ((capture.active and self:IsInBuffCity(capture.buffKey)) and "Capturing: " or "Saved / paused: ")
            .. self:GetBuffName(
                capture.buffKey
            )
            .. "\nNPC messages: "
            .. #capture.messages
            .. " | Fresh auras: "
            .. count
        )
    else
        frame.captureStatus:SetText(
            "Capture inactive"
        )
    end
end

function FB:CreateCommunitySetup()
    if self.Community.frame then
        return
    end

    local frame =
        CreateFrame(
            "Frame",
            "ForeverBuffsCommunityFrame",
            UIParent
        )

    self.Community.frame = frame

    frame:SetSize(440, 520)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)

    frame:RegisterForDrag("LeftButton")

    frame:SetScript(
        "OnDragStart",
        function()
            frame:StartMoving()
        end
    )

    frame:SetScript(
        "OnDragStop",
        function()
            frame:StopMovingOrSizing()
        end
    )

    local background =
        frame:CreateTexture(
            nil,
            "BACKGROUND"
        )

    background:SetAllPoints()

    background:SetColorTexture(
        0.035, 0.035, 0.035, 0.98
    )

    local function label(text, y)
        local font =
            frame:CreateFontString(
                nil,
                "OVERLAY",
                "GameFontHighlight"
            )

        font:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            18,
            -y
        )

        font:SetWidth(400)
        font:SetJustifyH("LEFT")
        font:SetText(text)

        return font
    end

    local function button(
        text, x, y, width, callback
    )
        local control =
            CreateFrame(
                "Button",
                nil,
                frame,
                "UIPanelButtonTemplate"
            )

        control:SetSize(width, 26)

        control:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            x,
            -y
        )

        control:SetText(text)

        control:SetScript(
            "OnClick",
            callback
        )

        return control
    end

    local function input(y, width)
        local control =
            CreateFrame(
                "EditBox",
                nil,
                frame,
                "InputBoxTemplate"
            )

        control:SetSize(width, 24)

        control:SetPoint(
            "TOPLEFT",
            frame,
            "TOPLEFT",
            24,
            -y
        )

        control:SetAutoFocus(false)

        control:SetScript(
            "OnEscapePressed",
            function(self)
                self:ClearFocus()
            end
        )

        return control
    end

    local title =
        label("ForeverBuffRadar - Alliance Setup", 18)

    title:SetTextColor(
        1, 0.82, 0.25
    )

    local close =
        CreateFrame(
            "Button",
            nil,
            frame,
            "UIPanelCloseButton"
        )

    close:SetPoint("TOPRIGHT")

    close:SetScript(
        "OnClick",
        function()
            frame:Hide()
        end
    )

    label("1. Select your world buff", 48)

    button(
        "Dragonslayer",
        18, 70, 180,
        function()
            FB.Community.selectedBuff =
                "onyxia"

            FB:RefreshCommunitySetup()
        end
    )

    button(
        "Might of Stormwind",
        208, 70, 210,
        function()
            FB.Community.selectedBuff =
                "stormwind"

            FB:RefreshCommunitySetup()
        end
    )

    frame.buffLabel = label("", 108)
    frame.status = label("", 130)

    label(
        "2. Start capture near a Crier or in Stormwind "
        .. "before the next buff announcement.",
        158
    )

    button(
        "Start / Resume",
        18, 190, 190,
        function()
            FB:StartCommunityCapture(FB.Community.selectedBuff)
        end
    )

    button(
        "View Captured Data",
        218, 190, 200,
        function()
            FB:ShowCommunityCapture()
        end
    )

    frame.captureStatus =
        label("", 226)

    label(
        "3. Enter the NPC message number",
        270
    )

    frame.messageInput =
        input(290, 100)

    label(
        "4. Enter a distinctive announcement phrase",
        324
    )

    frame.phraseInput =
        input(344, 380)

    frame.phraseInput:SetMaxLetters(250)

    label(
        "5. Enter the captured aura spell ID",
        378
    )

    frame.spellInput =
        input(398, 120)

    button(
        "Save Configuration",
        18, 438, 190,
        function()
            FB:SaveCommunityRule(
                frame.messageInput:GetText(),
                frame.phraseInput:GetText(),
                frame.spellInput:GetText()
            )
        end
    )

    button(
        "Reset Selected Buff",
        218, 438, 200,
        function()
            FB:Print(
                "To reset, use "
                .. "/fbsetup reset "
                .. FB.Community.selectedBuff
                .. " confirm"
            )
        end
    )

    label(
        "6. Observe another matching drop "
        .. "to validate your configuration.",
        478
    )

    frame:Hide()
end

function FB:OpenCommunitySetup()
    if not self:IsCommunityAvailable() then
        self:Print(
            "Alliance configuration "
            .. "is not required for Horde."
        )

        return
    end

    self:CreateCommunitySetup()
    self:RefreshCommunitySetup()
    self.Community.frame:Show()
end

SLASH_FOREVERBUFFSCOMMUNITY1 =
    "/fbsetup"

SlashCmdList["FOREVERBUFFSCOMMUNITY"] =
    function(msg)
        if not FB:IsCommunityAvailable() then
            return
        end

        msg = string.lower(msg or "")

        local buffKey =
            string.match(
                msg,
                "^reset%s+(%w+)%s+confirm$"
            )

        if buffKey
            and FB:IsBuffAvailable(buffKey) then

            FB:ResetCommunityRule(buffKey)

        elseif msg == "capture" then
            FB:ShowCommunityCapture()

        elseif msg == "cancel" or msg == "pause" then
            FB:PauseCommunityCapture()
            FB:RefreshCommunitySetup()
            FB:Print("Capture paused. Saved messages and auras are retained.")
        elseif msg == "clear capture confirm" then
            local selected=FB.Community.selectedBuff
            if FB.Community.capture and FB.Community.capture.buffKey==selected then FB:PauseCommunityCapture() end
            if FB.Community.savedCaptures then FB.Community.savedCaptures[selected]=nil end
            FB:RefreshCommunitySetup()
            FB:Print("Saved capture cleared for the selected buff.")

        else
            FB:OpenCommunitySetup()
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("CHAT_MSG_MONSTER_YELL")
frame:RegisterEvent("CHAT_MSG_MONSTER_SAY")
pcall(frame.RegisterEvent, frame, "CHAT_MSG_MONSTER_EMOTE")
pcall(frame.RegisterEvent, frame, "CHAT_MSG_RAID_BOSS_EMOTE")
frame:RegisterEvent("UNIT_AURA")

frame:SetScript(
    "OnEvent",
    function(self, event, ...)
        if not FB.initialized then
            return
        end

        if event == "PLAYER_LOGIN" then
            FB:InitializeCommunity()
            return
        end

        if not FB:IsCommunityAvailable() then
            return
        end

        if event == "PLAYER_ENTERING_WORLD"
            or event == "ZONE_CHANGED_NEW_AREA" then

            -- Keep captured evidence across travel and reload. Only reset
            -- transient matching and aura baseline at a map transition.
            FB.Community.pending = {}
            FB:ResetCommunityCaptureBaseline()
            FB:RefreshCommunitySetup()

        elseif event == "UNIT_AURA" then
            local unit = ...

            if unit == "player" then
                FB:CaptureCommunityAuras()
                FB:ValidateCommunityDrops()
            end

        else
            local message, sender = ...

            FB:CaptureCommunityNPC(
                message,
                sender,
                event
            )

            FB:ProcessCommunityNPC(
                message,
                sender,
                event
            )
        end
    end
)

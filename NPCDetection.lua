
local FB = ForeverBuffs

FB.NPC = {
    maxHistory = 300,
    pending = {},
    lastCapture = {},
    verifiedAnnouncements = {},
    debug = false,
    elapsed = 0,

    captured = 0,
    matched = 0,
    confirmed = 0,
    expired = 0,
    candidates = 0,
    dialogueEvents = {},
    unreadable = 0,
}

function FB:InitializeNPCDetection()
    self.db.npcHistory =
        self.db.npcHistory or {}

    if self.db.npcDebug == nil then
        self.db.npcDebug = false
    end

    self.NPC.debug =
        self.db.npcDebug

    self.NPC.verifiedAnnouncements =
        self.AnnouncementRules or {}
end

-- Accept documented NPC-only events; never ordinary player chat.
function FB:IsNPCDialogueEvent(event)
    return event == "CHAT_MSG_MONSTER_YELL"
        or event == "CHAT_MSG_MONSTER_SAY"
        or event == "CHAT_MSG_MONSTER_EMOTE"
        or event == "CHAT_MSG_RAID_BOSS_EMOTE"
end

function FB:IsReadableNPCText(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then
        return false
    end
    return type(value) == "string"
end

function FB:NormalizeNPCText(text)
    if not self:IsReadableNPCText(text) then
        return ""
    end

    text = string.lower(text)
    text = string.gsub(text, "%s+", " ")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")

    return text
end

function FB:IsInBuffCity(buffKey)
    buffKey = buffKey or "onyxia"

    return self:IsBuffAvailable(buffKey)
        and self:IsInDistributionZone()
end

function FB:IsInDistributionZone()
    local zone =
        self:NormalizeNPCText(
            GetRealZoneText()
        )

    local subzone = ""

    if GetSubZoneText then
        subzone =
            self:NormalizeNPCText(
                GetSubZoneText()
            )
    end

    for _, location in ipairs(
        self:GetDistributionZones()
    ) do
        local name =
            self:NormalizeNPCText(
                location
            )

        if zone == name
            or subzone == name then

            return true
        end
    end

    return false
end

function FB:IsCandidateNPC(sender)
    sender =
        self:NormalizeNPCText(sender)

    for _, name in ipairs(
        self:GetCandidateNPCs()
    ) do
        if sender ==
            self:NormalizeNPCText(name) then

            return true
        end
    end

    return false
end

function FB:IdentifyAnnouncement(message)
    local text =
        self:NormalizeNPCText(message)

    if string.find(
        text,
        "might of stormwind",
        1,
        true
    ) then
        return "stormwind"
    end

    if string.find(
        text,
        "rend blackhand",
        1,
        true
    ) then
        return self.faction == "Alliance" and "stormwind" or "warchief"
    end
    if string.find(text, "warchief's blessing", 1, true) then return "warchief" end

    if string.find(
        text,
        "nefarian",
        1,
        true
    ) then
        return "nefarian"
    end

    if string.find(
        text,
        "onyxia",
        1,
        true
    ) then
        return "onyxia"
    end

    if string.find(
        text,
        "rallying cry",
        1,
        true
    ) then
        return "dragonslayer"
    end

    return nil
end

function FB:MatchNPCSender(rule, sender)
    local normalized =
        self:NormalizeNPCText(sender)

    local senders =
        rule.senders or {rule.sender}

    for _, allowed in ipairs(senders) do
        if normalized ==
            self:NormalizeNPCText(
                allowed
            ) then

            return true
        end
    end

    return false
end

function FB:MatchNPCPhrases(rule, message)
    local text =
        self:NormalizeNPCText(message)

    for _, phrase in ipairs(
        rule.excludedPhrases or {}
    ) do
        if string.find(
            text,
            self:NormalizeNPCText(phrase),
            1,
            true
        ) then
            return false
        end
    end

    local phrases =
        rule.requiredPhrases or {}

    if #phrases == 0 then
        return false
    end

    local matched = 0

    for _, phrase in ipairs(phrases) do
        if string.find(
            text,
            self:NormalizeNPCText(phrase),
            1,
            true
        ) then
            matched = matched + 1
        end
    end

    -- Every required phrase must match.

    return matched == #phrases
end

function FB:MatchVerifiedAnnouncement(
    sender,
    message
)
    for _, rule in ipairs(
        self:GetAnnouncementRules()
    ) do
        if rule.observed == true
            and self:MatchNPCSender(
                rule,
                sender
            )
            and self:MatchNPCPhrases(
                rule,
                message
            ) then

            return rule
        end
    end

    return nil
end

function FB:SaveNPCHistory(entry)
    self.db.npcHistory =
        self.db.npcHistory or {}

    table.insert(
        self.db.npcHistory,
        entry
    )

    while #self.db.npcHistory
        > self.NPC.maxHistory do

        table.remove(
            self.db.npcHistory,
            1
        )
    end
end

function FB:ClearPendingNPCDrop(buffKey)
    self.NPC.pending[buffKey] = nil

    if self.Tracker
        and self.Tracker.pending then

        self.Tracker.pending[buffKey] =
            nil
    end
end

function FB:GetPendingNPCDrop(buffKey)
    local pending =
        self.NPC.pending[buffKey]

    if not pending then
        return nil
    end

    if self:GetCurrentTime()
        > pending.expires then

        self:ClearPendingNPCDrop(
            buffKey
        )

        self.NPC.expired =
            self.NPC.expired + 1

        return nil
    end

    return pending
end

function FB:ProcessVerifiedAnnouncement(
    rule,
    sender,
    message
)
    local buffKey = rule.buffKey

    if not self:IsBuffAvailable(buffKey)
        or not self:IsInBuffCity(buffKey) then

        return false
    end

    local now =
        self:GetCurrentTime()

    if rule.stage == "incoming" then
        local existing =
            self:GetPendingNPCDrop(
                buffKey
            )

        if existing then
            return false
        end

        local timer =
            self:GetTimer(buffKey)

        local duplicateWindow = buffKey == "warchief" and 15 or (self.Config.detection.duplicateWindow or 120)

        if timer
            and timer.lastDrop
            and timer.source == "Local"
            and timer.identityVerified
            and now - timer.lastDrop
                < duplicateWindow then

            return false
        end

        local window =
            self.Config.detection.incomingWindow
            or 90

        self.NPC.pending[buffKey] = {
            buffKey = buffKey,
            timestamp = now,
            expires = now + window,
            sender = sender,
            message = message,
            identity = rule.identity,
            ruleID = rule.id,
            verified = true,
            stage = "incoming",
            zone = GetRealZoneText(),

            allowBroadcast =
                rule.allowBroadcast == true,
        }

        self:SetPendingBuffDrop(
            buffKey,
            now,
            rule.identity,
            "Verified NPC"
        )

        -- LiveDetection.lua will handle
        -- verified incoming announcements.

        if self.OnVerifiedNPCAnnouncement then
            self:OnVerifiedNPCAnnouncement(
                buffKey,
                self.NPC.pending[buffKey]
            )
        end

        if self.NPC.debug then
            self:Print(
                "Verified incoming: "
                .. self:GetBuffName(buffKey)
            )
        end

        if self.UpdateUI then
            self:UpdateUI()
        end

        return true
    end

    if rule.stage == "release" then
        local pending =
            self:GetPendingNPCDrop(
                buffKey
            )

        -- Shared Dragonslayer dialogue
        -- cannot independently identify
        -- Onyxia or Nefarian.

        if not pending
            or not pending.verified
            or pending.identity ~= buffKey then

            return false
        end

        pending.stage = "release"
        pending.releaseTime = now

        if self.OnVerifiedNPCRelease then
            self:OnVerifiedNPCRelease(
                buffKey,
                pending
            )
        end

        if self.NPC.debug then
            self:Print(
                "Release cue: "
                .. self:GetBuffName(buffKey)
            )
        end

        return true
    end

    return false
end

function FB:CaptureNPCMessage(
    message,
    sender,
    event
)
    if not self.initialized then
        return
    end

    if not self:IsNPCDialogueEvent(event) then return end
    self.NPC.dialogueEvents[event] = (self.NPC.dialogueEvents[event] or 0) + 1
    if not self:IsReadableNPCText(message) or not self:IsReadableNPCText(sender) then
        self.NPC.unreadable = self.NPC.unreadable + 1
        return
    end
    if message == "" or sender == "" then
        self.NPC.unreadable = self.NPC.unreadable + 1
        return
    end

    local identity =
        self:IdentifyAnnouncement(message)

    local rule =
        self:MatchVerifiedAnnouncement(
            sender,
            message
        )

    local candidate =
        self:IsCandidateNPC(sender)

    local distributionZone =
        self:IsInDistributionZone()

    if not identity
        and not candidate
        and not rule
        and not (
            self.NPC.debug
            and distributionZone
        ) then

        return
    end

    local now =
        self:GetCurrentTime()

    local captureKey =
        self:NormalizeNPCText(sender)
        .. ":"
        .. self:NormalizeNPCText(message)

    local previous =
        self.NPC.lastCapture[captureKey]

    if previous
        and now - previous < 10 then

        return
    end

    self.NPC.lastCapture[captureKey] =
        now

    local entry = {
        timestamp = now,
        sender = sender,
        message = message,
        event = event,
        faction = self.faction,

        realm = self:GetRealmIdentity(),

        zone = GetRealZoneText()
            or "Unknown",

        subzone = GetSubZoneText
            and GetSubZoneText()
            or "",

        identity = rule and rule.identity or identity,
        verified = rule ~= nil,

        stage = rule
            and rule.stage
            or "candidate",

        buffKey = rule
            and rule.buffKey
            or nil,

        ruleID = rule
            and rule.id
            or nil,
    }

    self:SaveNPCHistory(entry)

    self.NPC.captured =
        self.NPC.captured + 1

    if self.NPC.debug then
        self:Print(
            "NPC: "
            .. sender
            .. " | "
            .. message
        )
    end

    if not rule then
        self.NPC.candidates =
            self.NPC.candidates + 1

        -- Unverified dialogue remains
        -- local for community review.

        return
    end

    if not self.db.enabled then
        return
    end

    self.NPC.matched =
        self.NPC.matched + 1

    self:ProcessVerifiedAnnouncement(
        rule,
        sender,
        message
    )
end

function FB:ConfirmNPCBuffDrop(
    buffKey,
    aura,
    reason
)
    if not self.db.enabled then
        return false
    end

    if reason ~= "gained"
        and reason ~= "refreshed" then

        return false
    end

    local pending =
        self:GetPendingNPCDrop(buffKey)

    if not pending
        or not pending.verified then

        return false
    end

    if not self:IsInBuffCity(buffKey) then
        return false
    end

    if pending.zone
        ~= GetRealZoneText() then

        return false
    end

    if pending.identity ~= buffKey then
        return false
    end

    local config =
        self:GetBuffConfig(buffKey)

    if not config then return false end
    -- For Alliance, database-listed IDs are candidates until observed on
    -- the live client. Require the exact aura name AND a known ID, paired
    -- with the specific NPC announcement and a fresh acquisition below.
    if config.auraVerified ~= true then
        if buffKey ~= "stormwind" or self.faction ~= "Alliance"
            or not pending.ruleID or pending.ruleID ~= "alliance_stormwind_incoming"
            or not self:IsReadableNPCText(aura.name)
            or self:NormalizeNPCText(aura.name) ~= self:NormalizeNPCText(config.buffName) then
            return false
        end
    end

    local identifiedKey =
        self:GetBuffBySpellID(
            aura.spellID
        )

    if identifiedKey ~= buffKey then
        return false
    end

    local now =
        self:GetCurrentTime()

    if now < pending.timestamp
        or now > pending.expires then

        return false
    end

    if not aura.expires
        or not aura.duration
        or aura.duration <= 0 then

        return false
    end

    local remaining =
        aura.expires - GetTime()

    -- Confirm that the aura has only
    -- recently been applied.

    if remaining <= 0
        or math.abs(
            aura.duration - remaining
        ) > 15 then

        return false
    end

    local recorded =
        self:RecordBuffDrop(
            buffKey,
            now,
            "Local",
            true
        )

    if not recorded then
        return false
    end

    self.NPC.confirmed =
        self.NPC.confirmed + 1

    self:SaveNPCHistory({
        timestamp = now,
        sender = pending.sender,
        message = "Fresh aura confirmed",
        faction = self.faction,

        realm = self:GetRealmIdentity(),

        zone = GetRealZoneText(),
        identity = pending.identity,
        buffKey = buffKey,
        ruleID = pending.ruleID,
        verified = true,
        stage = "confirmed",

        spellID = aura.spellID,
        duration = aura.duration,
        reason = reason,

        announcementTime =
            pending.timestamp,

        releaseTime =
            pending.releaseTime,

        delay =
            now - pending.timestamp,
    })

    self:ClearPendingNPCDrop(buffKey)

    if self.NPC.debug then
        self:Print(
            "Confirmed world buff: "
            .. self:GetBuffName(buffKey)
        )
    end

    return true
end

-- Connect NPC detection to Tracker.lua.

local previousPersonalObserved =
    FB.OnPersonalBuffObserved

function FB:OnPersonalBuffObserved(
    buffKey,
    aura,
    reason
)
    if previousPersonalObserved then
        previousPersonalObserved(
            self,
            buffKey,
            aura,
            reason
        )
    end

    -- Report fresh tracked acquisitions independently of NPC verification.
    -- Tracker already excludes initial scans and identifies the buff.
    if (reason == "gained" or reason == "refreshed") and self:IsBuffAvailable(buffKey)
        and aura.duration and aura.duration > 0 and aura.expires
        and aura.expires > GetTime() and math.abs(aura.duration - (aura.expires - GetTime())) <= 30 then
        self.NPC.personalBroadcasts = self.NPC.personalBroadcasts or {}
        local last = self.NPC.personalBroadcasts[buffKey]
        if not last or GetTime() - last >= 60 then
            if self.BroadcastPersonalAura and self:BroadcastPersonalAura(buffKey, self:GetCurrentTime()) then
                self.NPC.personalBroadcasts[buffKey] = GetTime()
            end
        end
    elseif self.TraceBuffNetwork then
        self:TraceBuffNetwork("blocked", "not a fresh acquisition: " .. tostring(buffKey) .. " / " .. tostring(reason))
    end
    if self:ConfirmNPCBuffDrop(buffKey, aura, reason) then
        return
    end

    -- Personal acquisition fallback, never a verified city-wide drop.
    if not self:IsBuffAvailable(buffKey) then return end
    if reason ~= "gained" and reason ~= "refreshed" then return end
    local config = self:GetBuffConfig(buffKey)
    if not config then return end
    local identified = self:GetBuffBySpellID(aura.spellID)
    if identified ~= buffKey and (type(aura.name) ~= "string" or
        type(config.buffName) ~= "string" or
        string.lower(aura.name) ~= string.lower(config.buffName)) then return end
    local remaining = (aura.expires or 0) - GetTime()
    if remaining <= 0 or not aura.duration or aura.duration <= 0 or
        math.abs(aura.duration - remaining) > 15 then return end
    local now = self:GetCurrentTime()
    local timer = self:GetTimer(buffKey)
    if timer and timer.identityVerified and timer.source == "Local" and
        math.abs(now - timer.lastDrop) < 30 then return end
    self.NPC.personalAlerts = self.NPC.personalAlerts or {}
    local last = self.NPC.personalAlerts[buffKey]
    if last and GetTime() - last < 30 then return end
    self.NPC.personalAlerts[buffKey] = GetTime()
    self:ClearPendingNPCDrop(buffKey)
    if self.ClearLiveAnnouncement then self:ClearLiveAnnouncement(buffKey) end
    if self.db.confirmedAlerts ~= false then
        self:SendAlert(self:GetBuffName(buffKey) .. " received!", "confirmed:" .. buffKey)
    end
end

function FB:ShowNPCHistory(limit)
    limit = tonumber(limit) or 10

    limit = math.max(
        1,
        math.min(50, math.floor(limit))
    )

    local history =
        self.db.npcHistory or {}

    self:Print(
        "----- NPC Detection History -----"
    )

    if #history == 0 then
        self:Print(
            "No NPC messages recorded."
        )

        return
    end

    local first =
        math.max(
            1,
            #history - limit + 1
        )

    for index = #history, first, -1 do
        local entry = history[index]

        self:Print(
            date(
                "%H:%M:%S",
                entry.timestamp
            )
            .. " | "
            .. tostring(entry.sender)
            .. " | "
            .. tostring(
                entry.stage or "candidate"
            )
        )

        self:Print(
            "Zone: "
            .. tostring(entry.zone)
            .. " | Faction: "
            .. tostring(entry.faction)
            .. " | Event: " .. tostring(entry.event or "aura")
        )

        self:Print(
            tostring(entry.message)
        )

        if entry.stage == "confirmed" then
            self:Print(
                "Aura ID: "
                .. tostring(entry.spellID)
                .. " | Delay: "
                .. tostring(entry.delay)
                .. "s"
            )
        end
    end
end

function FB:ShowNPCStatus()
    self:Print(
        "----- NPC Detection Status -----"
    )

    self:Print(
        "Faction: "
        .. tostring(self.faction)
    )

    self:Print(
        "Debug: "
        .. (
            self.NPC.debug
            and "Enabled"
            or "Disabled"
        )
    )

    self:Print(
        "Observed announcement rules: "
        .. #self:GetAnnouncementRules()
    )

    for _, event in ipairs({"CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_RAID_BOSS_EMOTE"}) do
        self:Print(event .. ": " .. tostring(self.NPC.dialogueEvents[event] or 0))
    end
    self:Print("Unreadable/empty NPC payloads: " .. self.NPC.unreadable)

    self:Print(
        "Captured: "
        .. self.NPC.captured
    )

    self:Print(
        "Matched: "
        .. self.NPC.matched
    )

    self:Print(
        "Unverified candidates: "
        .. self.NPC.candidates
    )

    self:Print(
        "Confirmed: "
        .. self.NPC.confirmed
    )

    self:Print(
        "Expired: "
        .. self.NPC.expired
    )

    self:Print(
        "Saved history: "
        .. #(self.db.npcHistory or {})
    )

    for _, buffKey in ipairs(
        self:GetAvailableBuffs()
    ) do
        local pending =
            self:GetPendingNPCDrop(
                buffKey
            )

        if pending then
            self:Print(
                self:GetBuffName(buffKey)
                .. ": "
                .. pending.stage
                .. " | "
                .. self:FormatTime(
                    pending.expires
                    - self:GetCurrentTime()
                )
            )
        else
            self:Print(
                self:GetBuffName(buffKey)
                .. ": No pending announcement"
            )
        end
    end
end

function FB:ShowNPCSetup()
    self:Print(
        "----- NPC Configuration -----"
    )

    if self.faction == "Alliance" then
        self:Print(
            "Stormwind Crier built-in rules enabled; "
            .. "live timing requires community testing."
        )

        self:Print(
            "Personal buff tracking "
            .. "is available for testing."
        )

        self:Print(
            "1. Enable /fbnpc debug on"
        )

        self:Print(
            "2. Visit a buff distribution area."
        )

        self:Print(
            "3. Wait for a world buff."
        )

        self:Print(
            "4. Run /fbnpc history 10"
        )

        self:Print(
            "5. Run /fbtracker auras"
        )

        self:Print(
            "6. Submit screenshots on GitHub."
        )

        self:Print(
            "github.com/ckeller360/ForeverBuffs"
        )
    else
        self:Print(
            "Horde announcement rules "
            .. "are included."
        )

        self:Print(
            "Use /fbnpc status "
            .. "to inspect detection."
        )

        self:Print(
            "Use /fbnpc debug on "
            .. "to capture additional dialogue."
        )
    end
end

SLASH_FOREVERBUFFSNPC1 = "/fbnpc"

SlashCmdList["FOREVERBUFFSNPC"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        local command, argument =
            string.match(
                msg,
                "^(%S*)%s*(.-)$"
            )

        if command == "debug" then
            if argument == "on" then
                FB.NPC.debug = true

            elseif argument == "off" then
                FB.NPC.debug = false

            else
                FB.NPC.debug =
                    not FB.NPC.debug
            end

            FB.db.npcDebug =
                FB.NPC.debug

            FB:Print(
                "NPC debug: "
                .. (
                    FB.NPC.debug
                    and "Enabled"
                    or "Disabled"
                )
            )

        elseif command == "history" then
            FB:ShowNPCHistory(argument)

        elseif command == "status" then
            FB:ShowNPCStatus()

        elseif command == "setup" then
            FB:ShowNPCSetup()

        elseif command == "clear"
            and argument == "confirm" then

            FB.db.npcHistory = {}

            FB:Print(
                "NPC history cleared."
            )

        else
            FB:Print("/fbnpc status")
            FB:Print("/fbnpc setup")
            FB:Print("/fbnpc debug on")
            FB:Print("/fbnpc debug off")
            FB:Print("/fbnpc history 10")
            FB:Print("/fbnpc clear confirm")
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

frame:SetScript(
    "OnEvent",
    function(self, event, ...)
        if not FB.initialized then
            return
        end

        if event == "PLAYER_LOGIN" then
            FB:InitializeNPCDetection()
            return
        end

        if event == "PLAYER_ENTERING_WORLD"
            or event == "ZONE_CHANGED_NEW_AREA" then

            for buffKey in pairs(
                FB.NPC.pending
            ) do
                FB:ClearPendingNPCDrop(
                    buffKey
                )
            end

            return
        end

        local message = select(1, ...)
        local sender = select(2, ...)

        FB:CaptureNPCMessage(
            message,
            sender,
            event
        )
    end
)

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        FB.NPC.elapsed =
            FB.NPC.elapsed + elapsed

        if FB.NPC.elapsed < 1 then
            return
        end

        FB.NPC.elapsed = 0

        local now =
            FB:GetCurrentTime()

        for buffKey, pending in pairs(
            FB.NPC.pending
        ) do
            if now > pending.expires then
                FB:ClearPendingNPCDrop(
                    buffKey
                )

                FB.NPC.expired =
                    FB.NPC.expired + 1
            end
        end

        for key, timestamp in pairs(
            FB.NPC.lastCapture
        ) do
            if now - timestamp > 120 then
                FB.NPC.lastCapture[key] =
                    nil
            end
        end
    end
)


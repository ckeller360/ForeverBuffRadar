
local FB = ForeverBuffs

FB.NPC = {
    maxHistory = 300,
    lastCapture = {},
    pending = {},
    debug = false,
    captured = 0,
    candidates = 0,
    verified = 0,

    candidateNPCs = {
        Horde = {
            "Thrall",
            "Overlord Runthak",
            "High Overlord Saurfang",
        },

        Alliance = {
            "Major Mattingly",
            "Field Marshal Afrasiabi",
        },
    },

    verifiedAnnouncements = {
        Horde = {},
        Alliance = {},
    },

    candidatePhrases = {
        "onyxia",
        "nefarian",
        "dragonslayer",
        "dragon slayer",
        "black dragonflight",
        "head of the dragon",
        "rallying cry",
        "warchief's blessing",
        "rend blackhand",
    },
}

function FB:InitializeNPCDetection()
    self.db.npcHistory =
        self.db.npcHistory or {}

    if self.db.npcDebug == nil then
        self.db.npcDebug = false
    end

    self.NPC.debug =
        self.db.npcDebug
end

local function NormalizeText(value)
    if type(value) ~= "string" then
        return ""
    end

    value = string.lower(value)

    value = string.gsub(
        value,
        "%s+",
        " "
    )

    value = string.match(
        value,
        "^%s*(.-)%s*$"
    )

    return value
end

function FB:IsInBuffCity(buffKey)
    local city =
        self:GetBuffCity(buffKey or "onyxia")

    local zone =
        GetRealZoneText()
        or GetZoneText()
        or ""

    return NormalizeText(city)
        == NormalizeText(zone)
end

function FB:IsCandidateNPC(sender)
    local names =
        self.NPC.candidateNPCs[self.faction]
        or {}

    sender = NormalizeText(sender)

    for _, name in ipairs(names) do
        if sender == NormalizeText(name) then
            return true
        end
    end

    return false
end

function FB:IdentifyAnnouncement(message)
    local text = NormalizeText(message)

    if string.find(
        text, "onyxia", 1, true
    ) then
        return "onyxia"

    elseif string.find(
        text, "nefarian", 1, true
    ) then
        return "nefarian"

    elseif string.find(
        text, "dragonslayer", 1, true
    ) or string.find(
        text, "dragon slayer", 1, true
    ) then
        return "dragonslayer"

    elseif string.find(
        text, "warchief's blessing", 1, true
    ) or string.find(
        text, "rend blackhand", 1, true
    ) then
        return "warchief"
    end

    return nil
end

function FB:ContainsCandidatePhrase(message)
    local text = NormalizeText(message)

    for _, phrase in ipairs(
        self.NPC.candidatePhrases
    ) do
        if string.find(
            text,
            phrase,
            1,
            true
        ) then
            return true
        end
    end

    return false
end

function FB:MatchVerifiedAnnouncement(
    sender,
    message
)
    local rules =
        self.NPC.verifiedAnnouncements[
            self.faction
        ] or {}

    local normalizedSender =
        NormalizeText(sender)

    local normalizedMessage =
        NormalizeText(message)

    for _, rule in ipairs(rules) do
        if normalizedSender
            == NormalizeText(rule.sender)
            and normalizedMessage
            == NormalizeText(rule.message) then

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

function FB:CaptureNPCMessage(
    message,
    sender,
    event
)
    if not self.initialized
        or not self.db.enabled then

        return
    end

    if type(message) ~= "string"
        or message == "" then

        return
    end

    sender = sender or "Unknown"

    local zone =
        GetRealZoneText()
        or GetZoneText()
        or "Unknown"

    local inCity =
        self:IsInBuffCity("onyxia")

    local candidateNPC =
        self:IsCandidateNPC(sender)

    local candidatePhrase =
        self:ContainsCandidatePhrase(
            message
        )

    local identity =
        self:IdentifyAnnouncement(
            message
        )

    local verifiedRule =
        self:MatchVerifiedAnnouncement(
            sender,
            message
        )

    local shouldCapture =
        verifiedRule ~= nil
        or candidateNPC
        or candidatePhrase
        or (
            self.NPC.debug
            and inCity
        )

    if not shouldCapture then
        return
    end

    local key =
        NormalizeText(sender)
        .. ":"
        .. NormalizeText(message)

    local now = time()

    local previous =
        self.NPC.lastCapture[key]

    if previous
        and now - previous < 10 then

        return
    end

    self.NPC.lastCapture[key] = now

    local entry = {
        timestamp = now,
        sender = sender,
        message = message,
        event = event,
        faction = self.faction,
        zone = zone,
        realm = GetRealmName()
            or "Unknown",
        identity = identity
            or "unknown",
        verified = false,
        candidateNPC = candidateNPC,
        candidatePhrase = candidatePhrase,
        inBuffCity = inCity,
    }

    if self.GetCurrentLayer then
        entry.layer =
            self:GetCurrentLayer()
            or "Unknown"
    else
        entry.layer = "Unknown"
    end

    self.NPC.captured =
        self.NPC.captured + 1

    if candidateNPC
        or candidatePhrase then

        self.NPC.candidates =
            self.NPC.candidates + 1
    end

    -- Only exact, verified announcements
    -- can initiate automatic broadcasts.

    if verifiedRule
        and inCity
        and verifiedRule.buffKey
        and self:GetBuffConfig(
            verifiedRule.buffKey
        ) then

        entry.verified = true

        entry.identity =
            verifiedRule.buffKey

        self.NPC.verified =
            self.NPC.verified + 1

        self.NPC.pending[
            verifiedRule.buffKey
        ] = {
            timestamp = now,
            sender = sender,
            message = message,
            verified = true,
            identity =
                verifiedRule.buffKey,
        }

        if self.RecordIncomingDrop then
            self:RecordIncomingDrop(
                verifiedRule.buffKey,
                now,
                "Verified NPC"
            )
        end

        self:Print(
            "Verified world buff "
            .. "announcement detected."
        )
    end

    self:SaveNPCHistory(entry)

    if self.NPC.debug then
        self:Print(
            "NPC captured: " .. sender
        )

        self:Print(
            "Zone: " .. zone
        )

        self:Print(
            "Message: " .. message
        )

        self:Print(
            "Identity: "
            .. entry.identity
        )

        self:Print(
            "Verified: "
            .. (
                entry.verified
                and "Yes"
                or "No"
            )
        )
    end
end

function FB:GetPendingNPCDrop(buffKey)
    local pending =
        self.NPC.pending[buffKey]

    if not pending then
        return nil
    end

    if time() - pending.timestamp > 90 then
        self.NPC.pending[buffKey] = nil
        return nil
    end

    return pending
end

function FB:ShowNPCHistory(limit)
    local history =
        self.db.npcHistory or {}

    limit = tonumber(limit) or 5

    limit = math.max(
        1,
        math.min(20, limit)
    )

    if #history == 0 then
        self:Print(
            "No NPC announcements "
            .. "captured yet."
        )

        return
    end

    self:Print(
        "Recent NPC announcements:"
    )

    local first = math.max(
        1,
        #history - limit + 1
    )

    for i = #history, first, -1 do
        local entry = history[i]

        self:Print(
            "#"
            .. i
            .. " - "
            .. date(
                "%H:%M:%S",
                entry.timestamp
            )
        )

        self:Print(
            "NPC: "
            .. tostring(entry.sender)
        )

        self:Print(
            "Zone: "
            .. tostring(entry.zone)
        )

        self:Print(
            "Message: "
            .. tostring(entry.message)
        )

        self:Print(
            "Identity: "
            .. tostring(entry.identity)
        )
    end
end

function FB:ShowNPCStatus()
    local history =
        self.db.npcHistory or {}

    local rules =
        self.NPC.verifiedAnnouncements[
            self.faction
        ] or {}

    self:Print(
        "NPC detection: Active"
    )

    self:Print(
        "Debug mode: "
        .. (
            self.NPC.debug
            and "Enabled"
            or "Disabled"
        )
    )

    self:Print(
        "Current zone: "
        .. (
            GetRealZoneText()
            or "Unknown"
        )
    )

    self:Print(
        "Inside buff city: "
        .. (
            self:IsInBuffCity("onyxia")
            and "Yes"
            or "No"
        )
    )

    self:Print(
        "Session captures: "
        .. self.NPC.captured
    )

    self:Print(
        "Candidate announcements: "
        .. self.NPC.candidates
    )

    self:Print(
        "Verified announcements: "
        .. self.NPC.verified
    )

    self:Print(
        "Saved captures: "
        .. #history
    )

    self:Print(
        "Verified rules: "
        .. #rules
    )
end

SLASH_FOREVERBUFFSNPC1 =
    "/fbnpc"

SlashCmdList["FOREVERBUFFSNPC"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = NormalizeText(msg)

        if msg == "debug" then
            FB.NPC.debug =
                not FB.NPC.debug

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

        elseif msg == "status" then
            FB:ShowNPCStatus()

        elseif msg == "history" then
            FB:ShowNPCHistory(5)

        elseif string.match(
            msg,
            "^history %d+$"
        ) then

            local limit = tonumber(
                string.match(
                    msg,
                    "%d+"
                )
            )

            FB:ShowNPCHistory(limit)

        elseif msg == "clear confirm" then
            FB.db.npcHistory = {}

            FB:Print(
                "NPC capture history cleared."
            )

        else
            FB:Print("/fbnpc status")
            FB:Print("/fbnpc debug")
            FB:Print("/fbnpc history")
            FB:Print("/fbnpc history 10")
            FB:Print(
                "/fbnpc clear confirm"
            )
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHAT_MSG_MONSTER_YELL")
frame:RegisterEvent("CHAT_MSG_MONSTER_SAY")
frame:RegisterEvent("CHAT_MSG_MONSTER_EMOTE")
frame:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE")
frame:RegisterEvent("CHAT_MSG_RAID_BOSS_WHISPER")
frame:RegisterEvent("CHAT_MSG_SYSTEM")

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

        local message = select(1, ...)
        local sender = select(2, ...)

        if event == "CHAT_MSG_SYSTEM" then
            sender = "System"
        end

        FB:CaptureNPCMessage(
            message,
            sender,
            event
        )
    end
)

local elapsedTotal = 0

frame:SetScript(
    "OnUpdate",
    function(self, elapsed)
        if not FB.initialized then
            return
        end

        elapsedTotal =
            elapsedTotal + elapsed

        if elapsedTotal < 60 then
            return
        end

        elapsedTotal = 0

        local now = time()

        for key, timestamp in pairs(
            FB.NPC.lastCapture
        ) do
            if now - timestamp > 300 then
                FB.NPC.lastCapture[key] = nil
            end
        end

        for key, pending in pairs(
            FB.NPC.pending
        ) do
            if now - pending.timestamp > 90 then
                FB.NPC.pending[key] = nil
            end
        end
    end
)


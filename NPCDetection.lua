
local FB = ForeverBuffs

FB.NPC = {
    maxHistory = 200,
    lastCapture = {},
    pending = nil,
    debug = false,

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
}

function FB:InitializeNPCDetection()
    self.db.npcHistory =
        self.db.npcHistory or {}

    self.db.npcDebug =
        self.db.npcDebug or false
end

function FB:IsInBuffCity()
    local zone = GetRealZoneText
        and GetRealZoneText() or ""

    local city = self:GetBuffCity("onyxia")

    return city ~= nil and zone == city
end

function FB:IsCandidateNPC(sender)
    if type(sender) ~= "string" then
        return false
    end

    local candidates =
        self.NPC.candidateNPCs[self.faction]
        or {}

    for _, name in ipairs(candidates) do
        if sender == name then
            return true
        end
    end

    return false
end

function FB:IdentifyAnnouncement(message)
    if type(message) ~= "string" then
        return nil
    end

    local text = string.lower(message)

    if string.find(text, "onyxia", 1, true) then
        return "onyxia"
    end

    if string.find(text, "nefarian", 1, true) then
        return "nefarian"
    end

    if string.find(
        text, "dragonslayer", 1, true
    ) then
        return "dragonslayer"
    end

    return nil
end

function FB:MatchVerifiedAnnouncement(
    message, sender
)
    local rules =
        self.NPC.verifiedAnnouncements[self.faction]
        or {}

    for _, rule in ipairs(rules) do
        if sender == rule.sender
            and message == rule.message then

            return rule
        end
    end

    return nil
end

function FB:CaptureNPCMessage(
    message, sender, eventName
)
    if not self.initialized
        or not self.db.enabled
        or not self:IsInBuffCity() then

        return
    end

    if type(message) ~= "string"
        or type(sender) ~= "string" then

        return
    end

    local now = self:GetCurrentTime()

    local identity =
        self:IdentifyAnnouncement(message)

    local candidate =
        self:IsCandidateNPC(sender)

    local verified =
        self:MatchVerifiedAnnouncement(
            message, sender
        )

    if not candidate
        and not identity
        and not verified
        and not self.db.npcDebug then

        return
    end

    local key = sender .. ":" .. message
    local last = self.NPC.lastCapture[key]

    if last and now - last < 10 then
        return
    end

    self.NPC.lastCapture[key] = now

    self.db.npcHistory =
        self.db.npcHistory or {}

    local history = self.db.npcHistory

    history[#history + 1] = {
        timestamp = now,
        sender = sender,
        message = message,
        event = eventName,
        faction = self.faction,
        zone = GetRealZoneText(),
        identity = identity or "unknown",
        verified = verified ~= nil,
    }

    while #history > self.NPC.maxHistory do
        table.remove(history, 1)
    end

    if self.db.npcDebug then
        self:Print(
            "NPC: " .. sender
            .. " - " .. message
        )
    end

    if verified then
        self.NPC.pending = {
            buff = verified.buff,
            timestamp = now,
            expires = now + 90,
            verified = true,
            sender = sender,
        }

        if verified.buff == "onyxia" then
            self:RecordIncomingDrop("onyxia")

            local announcement =
                self.Live.announcements.onyxia

            if announcement then
                announcement.verified = true
            end

            self:SendAlert(
                "onyxia_verified_incoming",
                "Verified Onyxia announcement!",
                true
            )
        end

    elseif identity == "onyxia"
        or identity == "nefarian" then

        self.NPC.pending = {
            buff = identity,
            timestamp = now,
            expires = now + 90,
            verified = false,
            sender = sender,
        }
    end
end

function FB:GetPendingNPCDrop()
    local pending = self.NPC.pending

    if not pending then
        return nil
    end

    if pending.expires <= self:GetCurrentTime() then
        self.NPC.pending = nil
        return nil
    end

    return pending
end

function FB:ShowNPCHistory()
    local history = self.db.npcHistory or {}

    if #history == 0 then
        self:Print("No NPC announcements recorded.")
        return
    end

    self:Print("Recent NPC announcements:")

    local first = math.max(1, #history - 9)

    for i = first, #history do
        local entry = history[i]

        self:Print(
            date("%H:%M:%S", entry.timestamp)
            .. " | "
            .. entry.sender
            .. ": "
            .. entry.message
        )
    end
end

function FB:ToggleNPCDebug()
    self.db.npcDebug = not self.db.npcDebug

    self:Print(
        "NPC debug: "
        .. (self.db.npcDebug
            and "Enabled" or "Disabled")
    )
end

SLASH_FOREVERBUFFSNPC1 = "/fbnpc"

SlashCmdList["FOREVERBUFFSNPC"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "debug" then
            FB:ToggleNPCDebug()

        elseif msg == "history" then
            FB:ShowNPCHistory()

        elseif msg == "status" then
            local pending =
                FB:GetPendingNPCDrop()

            if pending then
                FB:Print(
                    "Pending announcement: "
                    .. pending.buff
                    .. " | Verified: "
                    .. tostring(pending.verified)
                )
            else
                FB:Print(
                    "No pending NPC announcement."
                )
            end

        else
            FB:Print("/fbnpc debug")
            FB:Print("/fbnpc history")
            FB:Print("/fbnpc status")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

local events = {
    "CHAT_MSG_MONSTER_YELL",
    "CHAT_MSG_MONSTER_SAY",
    "CHAT_MSG_MONSTER_EMOTE",
}

for _, eventName in ipairs(events) do
    pcall(function()
        frame:RegisterEvent(eventName)
    end)
end

frame:SetScript("OnEvent", function(self, event, ...)
    if not FB.initialized then
        return
    end

    if event == "PLAYER_LOGIN" then
        FB:InitializeNPCDetection()
        return
    end

    local message, sender = ...

    FB:CaptureNPCMessage(
        message, sender, event
    )
end)

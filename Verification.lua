
local FB = ForeverBuffs

FB.Verification = {
    candidates = {},
    matchWindow = 30,
    reportLifetime = 180,
    maxCandidates = 100,
    maxReporters = 100,
    maxHistory = 250,
    elapsed = 0,
}

function FB:InitializeVerification()
    self.db.verificationHistory =
        self.db.verificationHistory or {}
end

function FB:GetConfidenceLevel(count)
    if count >= 5 then
        return "CORROBORATED",
            "Community corroborated"

    elseif count >= 3 then
        return "HIGH",
            "High confidence"

    elseif count == 2 then
        return "MODERATE",
            "Moderate confidence"

    elseif count == 1 then
        return "LOW",
            "Low confidence"
    end

    return "UNKNOWN", "Unknown"
end

function FB:NormalizeReporter(sender)
    if type(sender) ~= "string"
        or string.len(sender) > 100 then

        return nil
    end

    sender = string.lower(sender)

    if sender == "" then
        return nil
    end

    return sender
end

function FB:FindVerificationCandidate(
    buffKey, timestamp, layer
)
    local candidates =
        self.Verification.candidates

    for _, candidate in ipairs(candidates) do
        if candidate.buff == buffKey
            and candidate.faction == self.faction
            and candidate.layer == layer
            and math.abs(
                candidate.timestamp - timestamp
            ) <= self.Verification.matchWindow then

            return candidate
        end
    end

    return nil
end

function FB:CreateVerificationCandidate(
    buffKey, timestamp, layer
)
    local candidates =
        self.Verification.candidates

    if #candidates
        >= self.Verification.maxCandidates then

        table.remove(candidates, 1)
    end

    local candidate = {
        buff = buffKey,
        timestamp = timestamp,
        faction = self.faction,
        layer = layer,
        createdAt = self:GetCurrentTime(),
        reporters = {},
        count = 0,
        confidence = "UNKNOWN",
        corroborated = false,
    }

    candidates[#candidates + 1] =
        candidate

    return candidate
end

function FB:SaveVerificationHistory(candidate)
    self.db.verificationHistory =
        self.db.verificationHistory or {}

    local history =
        self.db.verificationHistory

    history[#history + 1] = {
        buff = candidate.buff,
        timestamp = candidate.timestamp,
        faction = candidate.faction,
        layer = candidate.layer,
        reports = candidate.count,
        confidence = candidate.confidence,
        corroborated = candidate.corroborated,
        identityVerified = false,
        recordedAt = self:GetCurrentTime(),
    }

    while #history
        > self.Verification.maxHistory do

        table.remove(history, 1)
    end
end

function FB:UpdateCandidateConfidence(candidate)
    local previous = candidate.confidence

    local confidence, label =
        self:GetConfidenceLevel(candidate.count)

    candidate.confidence = confidence
    candidate.label = label

    if confidence == "CORROBORATED" then
        candidate.corroborated = true
    end

    if previous ~= confidence then
        self:SaveVerificationHistory(candidate)
    end
end

function FB:SubmitVerificationReport(
    buffKey, timestamp, sender, layer
)
    if not self.initialized
        or not self.db.enabled then

        return false
    end

    if not self.Buffs[buffKey] then
        return false
    end

    timestamp = tonumber(timestamp)

    local now = self:GetCurrentTime()

    if not timestamp
        or timestamp > now + 10
        or timestamp <
            now - self.Verification.reportLifetime then

        return false
    end

    sender = self:NormalizeReporter(sender)

    if not sender then
        return false
    end

    layer = self:NormalizeLayer(layer)

    if not layer then
        return false
    end

    local candidate =
        self:FindVerificationCandidate(
            buffKey, timestamp, layer
        )

    if not candidate then
        candidate =
            self:CreateVerificationCandidate(
                buffKey, timestamp, layer
            )
    end

    if candidate.reporters[sender] then
        return false
    end

    if candidate.count
        >= self.Verification.maxReporters then

        return false
    end

    candidate.reporters[sender] = {
        timestamp = timestamp,
        receivedAt = now,
    }

    candidate.count =
        candidate.count + 1

    self:UpdateCandidateConfidence(candidate)

    return true
end

function FB:GetBestVerification(buffKey, layer)
    layer = self:NormalizeLayer(layer)

    if not layer then
        return nil
    end

    local best = nil
    local now = self:GetCurrentTime()

    for _, candidate in ipairs(
        self.Verification.candidates
    ) do
        if candidate.buff == buffKey
            and candidate.faction == self.faction
            and candidate.layer == layer
            and now - candidate.createdAt
                <= self.Verification.reportLifetime then

            if not best
                or candidate.count > best.count
                or (
                    candidate.count == best.count
                    and candidate.timestamp
                        > best.timestamp
                ) then

                best = candidate
            end
        end
    end

    return best
end

function FB:CleanupVerificationCandidates()
    local now = self:GetCurrentTime()

    local candidates =
        self.Verification.candidates

    for i = #candidates, 1, -1 do
        if now - candidates[i].createdAt
            > self.Verification.reportLifetime then

            table.remove(candidates, i)
        end
    end
end

function FB:OnNetworkReport(
    buffKey, timestamp, sender
)
    self:SubmitVerificationReport(
        buffKey,
        timestamp,
        sender,
        "unknown"
    )
end

function FB:ShowVerificationStatus()
    self:CleanupVerificationCandidates()

    local candidates =
        self.Verification.candidates

    if #candidates == 0 then
        self:Print(
            "No active community reports."
        )
        return
    end

    self:Print("Community verification:")

    for _, candidate in ipairs(candidates) do
        self:Print(
            self.Buffs[candidate.buff].name
            .. " | Reports: "
            .. candidate.count
            .. " | "
            .. candidate.confidence
            .. " | Layer: "
            .. candidate.layer
        )
    end
end

function FB:ShowVerificationHistory()
    local history =
        self.db.verificationHistory or {}

    if #history == 0 then
        self:Print(
            "No verification history recorded."
        )
        return
    end

    self:Print("Recent verification history:")

    local first =
        math.max(1, #history - 9)

    for i = first, #history do
        local entry = history[i]

        self:Print(
            date("%H:%M:%S", entry.timestamp)
            .. " | "
            .. entry.buff
            .. " | Reports: "
            .. entry.reports
            .. " | "
            .. entry.confidence
        )
    end
end

local originalRecorded = FB.OnBuffRecorded

function FB:OnBuffRecorded(
    buffKey, timestamp, source
)
    if originalRecorded then
        originalRecorded(
            self, buffKey, timestamp, source
        )
    end

    if source == "Local" then
        self:SubmitVerificationReport(
            buffKey,
            timestamp,
            self.player,
            self:GetCurrentLayer()
        )
    end
end

SLASH_FOREVERBUFFSVERIFY1 = "/fbverify"

SlashCmdList["FOREVERBUFFSVERIFY"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "status" then
            FB:ShowVerificationStatus()

        elseif msg == "history" then
            FB:ShowVerificationHistory()

        else
            FB:Print("/fbverify status")
            FB:Print("/fbverify history")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:InitializeVerification()
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized
        or not FB.db.enabled then

        return
    end

    FB.Verification.elapsed =
        FB.Verification.elapsed
        + (elapsed or 0)

    if FB.Verification.elapsed >= 10 then
        FB.Verification.elapsed = 0
        FB:CleanupVerificationCandidates()
    end
end)

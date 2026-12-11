
local FB = ForeverBuffs

FB.Calibration = {
    elapsed = 0,
    updateInterval = 60,
    minimumSamples = 5,
    minimumAgreement = 3,
    minimumCooldown = 60,
    maximumCooldown = 86400,
    tolerance = 120,
}

function FB:InitializeCalibration()
    self.db.calibration =
        self.db.calibration or {}

    if self.db.calibrationEnabled == nil then
        self.db.calibrationEnabled = true
    end
end

function FB:GetCalibrationStorage()
    self.db.calibration =
        self.db.calibration or {}

    local realm = GetRealmName
        and GetRealmName() or "Unknown"

    local scope = realm
        .. ":"
        .. (self.faction or "Unknown")

    self.db.calibration[scope] =
        self.db.calibration[scope] or {}

    return self.db.calibration[scope]
end

function FB:GetCalibration(buffKey)
    local storage =
        self:GetCalibrationStorage()

    return storage[buffKey]
end

function FB:GetCalibrationSamples(buffKey)
    local intervals =
        self:GetHistoricalIntervals(
            buffKey,
            true
        )

    local samples = {}

    for _, interval in ipairs(intervals) do
        if interval >=
            self.Calibration.minimumCooldown
            and interval <=
                self.Calibration.maximumCooldown then

            samples[#samples + 1] = interval
        end
    end

    table.sort(samples)

    return samples
end

function FB:FindCooldownCandidate(samples)
    if #samples <
        self.Calibration.minimumSamples then

        return nil, 0
    end

    local shortest = samples[1]
    local matching = {}

    for _, interval in ipairs(samples) do
        if math.abs(interval - shortest)
            <= self.Calibration.tolerance then

            matching[#matching + 1] =
                interval
        end
    end

    if #matching <
        self.Calibration.minimumAgreement then

        return nil, #matching
    end

    return shortest, #matching
end

function FB:GetCalibrationConfidence(
    sampleCount, agreement
)
    if sampleCount <
        self.Calibration.minimumSamples then

        return "COLLECTING"

    elseif agreement >= 10 then
        return "STRONG AGREEMENT"

    elseif agreement >= 5 then
        return "MODERATE AGREEMENT"

    elseif agreement >= 3 then
        return "PRELIMINARY"
    end

    return "INSUFFICIENT AGREEMENT"
end

function FB:AnalyzeCooldown(buffKey)
    if not self.initialized
        or not self.db.enabled
        or not self.db.calibrationEnabled
        or not self.Buffs[buffKey] then

        return nil
    end

    local samples =
        self:GetCalibrationSamples(buffKey)

    local candidate, agreement =
        self:FindCooldownCandidate(samples)

    local confidence =
        self:GetCalibrationConfidence(
            #samples,
            agreement
        )

    local storage =
        self:GetCalibrationStorage()

    local previous =
        storage[buffKey]

    local result = {
        buff = buffKey,
        sampleCount = #samples,
        agreement = agreement,
        confidence = confidence,
        estimatedCooldown = candidate,
        configuredCooldown =
            self:GetCooldown(buffKey),
        updatedAt = self:GetCurrentTime(),
        faction = self.faction,
        serverVerified = false,
    }

    storage[buffKey] = result

    if candidate
        and (
            not previous
            or previous.estimatedCooldown
                ~= candidate
        ) then

        self:Print(
            "New cooldown candidate: "
            .. self:FormatTime(candidate)
            .. " | "
            .. confidence
        )

        self:Print(
            "Review using /fbcalibrate status"
        )
    end

    return result
end

function FB:AnalyzeAllCooldowns()
    for _, buffKey in ipairs(self.BuffOrder) do
        self:AnalyzeCooldown(buffKey)
    end
end

function FB:ApplyCalibration(buffKey)
    local result =
        self:AnalyzeCooldown(buffKey)

    if not result
        or not result.estimatedCooldown then

        self:Print(
            "Not enough reliable calibration data."
        )

        return false
    end

    if result.agreement <
        self.Calibration.minimumAgreement then

        self:Print(
            "Insufficient interval agreement."
        )

        return false
    end

    self.db.cooldowns =
        self.db.cooldowns or {}

    self.db.cooldowns[buffKey] =
        result.estimatedCooldown

    result.appliedAt =
        self:GetCurrentTime()

    result.configuredCooldown =
        result.estimatedCooldown

    self:Print(
        "Estimated cooldown applied: "
        .. self:FormatTime(
            result.estimatedCooldown
        )
    )

    self:Print(
        "This is not a server-verified cooldown."
    )

    if self.UpdateUI then
        self:UpdateUI()
    end

    return true
end

function FB:ResetCalibration(buffKey)
    local storage =
        self:GetCalibrationStorage()

    storage[buffKey] = nil

    self.db.cooldowns =
        self.db.cooldowns or {}

    self.db.cooldowns[buffKey] =
        self.Buffs[buffKey].cooldown

    self:Print(
        "Calibration reset to configured default."
    )

    self:Print(
        "Historical observations preserved."
    )

    if self.UpdateUI then
        self:UpdateUI()
    end
end

function FB:ShowCalibrationStatus(buffKey)
    local result =
        self:GetCalibration(buffKey)

    self:Print(
        "Automatic cooldown analysis: "
        .. (
            self.db.calibrationEnabled
            and "Enabled"
            or "Disabled"
        )
    )

    self:Print(
        "Configured cooldown: "
        .. self:FormatTime(
            self:GetCooldown(buffKey)
        )
    )

    if not result then
        self:Print(
            "No calibration results available."
        )

        return
    end

    self:Print(
        "Verified interval samples: "
        .. result.sampleCount
    )

    self:Print(
        "Matching intervals: "
        .. result.agreement
    )

    self:Print(
        "Confidence: "
        .. result.confidence
    )

    if result.estimatedCooldown then
        self:Print(
            "Cooldown candidate: "
            .. self:FormatTime(
                result.estimatedCooldown
            )
        )

        self:Print(
            "Use /fbcalibrate apply to adopt estimate."
        )

    else
        self:Print(
            "Collecting reliable observations."
        )
    end

    self:Print(
        "Server cooldown verification: Pending"
    )
end

SLASH_FOREVERBUFFSCALIBRATE1 =
    "/fbcalibrate"

SlashCmdList["FOREVERBUFFSCALIBRATE"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "on" then
            FB.db.calibrationEnabled = true

            FB:Print(
                "Automatic cooldown analysis enabled."
            )

        elseif msg == "off" then
            FB.db.calibrationEnabled = false

            FB:Print(
                "Automatic cooldown analysis disabled."
            )

        elseif msg == "scan" then
            FB:AnalyzeAllCooldowns()

            FB:Print(
                "Cooldown analysis requested."
            )

        elseif msg == "status" then
            FB:ShowCalibrationStatus("onyxia")

        elseif msg == "apply" then
            FB:ApplyCalibration("onyxia")

        elseif msg == "reset" then
            FB:ResetCalibration("onyxia")

        else
            FB:Print("/fbcalibrate on")
            FB:Print("/fbcalibrate off")
            FB:Print("/fbcalibrate scan")
            FB:Print("/fbcalibrate status")
            FB:Print("/fbcalibrate apply")
            FB:Print("/fbcalibrate reset")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:InitializeCalibration()
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    if not FB.initialized
        or not FB.db.enabled
        or not FB.db.calibrationEnabled then

        return
    end

    FB.Calibration.elapsed =
        FB.Calibration.elapsed
        + (elapsed or 0)

    if FB.Calibration.elapsed
        >= FB.Calibration.updateInterval then

        FB.Calibration.elapsed = 0

        FB:AnalyzeAllCooldowns()
    end
end)

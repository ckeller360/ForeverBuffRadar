
local FB = ForeverBuffs

FB.History = {
    minimumInterval = 60,
    maximumInterval = 604800,
    minimumSamples = 5,
}

function FB:InitializeHistory()
    self.db.dropHistory =
        self.db.dropHistory or {}
end

function FB:GetHistoricalDrops(
    buffKey, verifiedOnly
)
    local history =
        self.db.dropHistory or {}

    local results = {}

    local realm = self:GetRealmIdentity()

    local now = self:GetCurrentTime()

    for _, entry in ipairs(history) do
        if entry.buff == buffKey
            and entry.faction == self.faction
            and entry.realm == realm
            and type(entry.timestamp) == "number"
            and entry.timestamp <= now
            and (
                not verifiedOnly
                or entry.identityVerified == true
            ) then

            results[#results + 1] = entry
        end
    end

    table.sort(results, function(a, b)
        return a.timestamp < b.timestamp
    end)

    return results
end

function FB:GetHistoricalIntervals(
    buffKey, verifiedOnly
)
    local drops =
        self:GetHistoricalDrops(
            buffKey, verifiedOnly
        )

    local intervals = {}

    for i = 2, #drops do
        local previous = drops[i - 1]
        local current = drops[i]

        local interval =
            current.timestamp
            - previous.timestamp

        local sameLayer =
            previous.layer == current.layer

        local layerAllowed =
            previous.layerVerified == true
            and current.layerVerified == true

        if sameLayer
            and layerAllowed
            and interval >=
                self.History.minimumInterval
            and interval <=
                self.History.maximumInterval then

            intervals[#intervals + 1] =
                interval
        end
    end

    return intervals
end

function FB:GetAverageDropInterval(
    buffKey, verifiedOnly
)
    local intervals =
        self:GetHistoricalIntervals(
            buffKey, verifiedOnly
        )

    if #intervals == 0 then
        return nil
    end

    local total = 0

    for _, interval in ipairs(intervals) do
        total = total + interval
    end

    return math.floor(
        total / #intervals
    )
end

function FB:GetMedianDropInterval(
    buffKey, verifiedOnly
)
    local intervals =
        self:GetHistoricalIntervals(
            buffKey, verifiedOnly
        )

    local count = #intervals

    if count == 0 then
        return nil
    end

    table.sort(intervals)

    if count % 2 == 1 then
        return intervals[
            math.floor(count / 2) + 1
        ]
    end

    local middle = count / 2

    return math.floor(
        (
            intervals[middle]
            + intervals[middle + 1]
        ) / 2
    )
end

function FB:GetShortestDropInterval(
    buffKey, verifiedOnly
)
    local intervals =
        self:GetHistoricalIntervals(
            buffKey, verifiedOnly
        )

    local shortest = nil

    for _, interval in ipairs(intervals) do
        if not shortest
            or interval < shortest then

            shortest = interval
        end
    end

    return shortest
end

function FB:GetLongestDropInterval(
    buffKey, verifiedOnly
)
    local intervals =
        self:GetHistoricalIntervals(
            buffKey, verifiedOnly
        )

    local longest = nil

    for _, interval in ipairs(intervals) do
        if not longest
            or interval > longest then

            longest = interval
        end
    end

    return longest
end

function FB:GetHourlyDropStatistics(buffKey)
    local drops =
        self:GetHistoricalDrops(
            buffKey, false
        )

    local hours = {}

    for hour = 0, 23 do
        hours[hour] = 0
    end

    for _, entry in ipairs(drops) do
        local hour = tonumber(
            date("!%H", entry.timestamp)
        )

        if hour and hours[hour] ~= nil then
            hours[hour] =
                hours[hour] + 1
        end
    end

    return hours
end

function FB:GetMostActiveDropHour(buffKey)
    local hours =
        self:GetHourlyDropStatistics(
            buffKey
        )

    local bestHour = nil
    local bestCount = 0

    for hour = 0, 23 do
        local count = hours[hour]

        if count > bestCount then
            bestHour = hour
            bestCount = count
        end
    end

    return bestHour, bestCount
end

function FB:GetDropStatistics(buffKey)
    local drops =
        self:GetHistoricalDrops(
            buffKey, false
        )

    local verifiedDrops =
        self:GetHistoricalDrops(
            buffKey, true
        )

    local intervals =
        self:GetHistoricalIntervals(
            buffKey, false
        )

    local verifiedIntervals =
        self:GetHistoricalIntervals(
            buffKey, true
        )

    local localDrops = 0
    local remoteDrops = 0

    for _, entry in ipairs(drops) do
        if entry.source == "Local" then
            localDrops = localDrops + 1
        else
            remoteDrops = remoteDrops + 1
        end
    end

    local hour, count =
        self:GetMostActiveDropHour(buffKey)

    return {
        totalDrops = #drops,
        verifiedDrops = #verifiedDrops,
        localDrops = localDrops,
        remoteDrops = remoteDrops,
        intervalSamples = #intervals,

        verifiedIntervalSamples =
            #verifiedIntervals,

        averageInterval =
            self:GetAverageDropInterval(
                buffKey, false
            ),

        medianInterval =
            self:GetMedianDropInterval(
                buffKey, false
            ),

        shortestInterval =
            self:GetShortestDropInterval(
                buffKey, false
            ),

        longestInterval =
            self:GetLongestDropInterval(
                buffKey, false
            ),

        mostActiveHour = hour,
        mostActiveHourCount = count,

        sufficientVerifiedSamples =
            #verifiedIntervals >=
                self.History.minimumSamples,
    }
end

function FB:ShowDropStatistics(buffKey)
    local stats =
        self:GetDropStatistics(buffKey)

    self:Print(
        self.Buffs[buffKey].name
        .. " historical statistics:"
    )

    self:Print(
        "Faction: " .. self.faction
    )

    self:Print(
        "Recorded drops: "
        .. stats.totalDrops
    )

    self:Print(
        "Identity-verified drops: "
        .. stats.verifiedDrops
    )

    self:Print(
        "Local observations: "
        .. stats.localDrops
    )

    self:Print(
        "Remote reports: "
        .. stats.remoteDrops
    )

    self:Print(
        "Interval samples: "
        .. stats.intervalSamples
    )

    self:Print(
        "Verified interval samples: "
        .. stats.verifiedIntervalSamples
    )

    if stats.averageInterval then
        self:Print(
            "Average interval: "
            .. self:FormatTime(
                stats.averageInterval
            )
        )
    end

    if stats.medianInterval then
        self:Print(
            "Median interval: "
            .. self:FormatTime(
                stats.medianInterval
            )
        )
    end

    if stats.shortestInterval then
        self:Print(
            "Shortest interval: "
            .. self:FormatTime(
                stats.shortestInterval
            )
        )
    end

    if stats.longestInterval then
        self:Print(
            "Longest interval: "
            .. self:FormatTime(
                stats.longestInterval
            )
        )
    end

    if stats.mostActiveHour ~= nil then
        self:Print(
            "Most active recorded hour: "
            .. string.format(
                "%02d:00 UTC",
                stats.mostActiveHour
            )
        )
    end

    if stats.sufficientVerifiedSamples then
        self:Print(
            "Verified sample threshold reached."
        )
    else
        self:Print(
            "Collecting verified observations."
        )
    end

    self:Print(
        "Historical intervals are not confirmed cooldowns."
    )
end

function FB:ShowRecentDrops(buffKey)
    local drops =
        self:GetHistoricalDrops(
            buffKey, false
        )

    if #drops == 0 then
        self:Print(
            "No historical drops recorded."
        )
        return
    end

    self:Print("Recent world buff observations:")

    local first =
        math.max(1, #drops - 9)

    for i = #drops, first, -1 do
        local entry = drops[i]

        local confidence =
            entry.identityVerified
            and "Identity verified"
            or "Unverified"

        self:Print(
            date(
                "%m/%d %H:%M:%S",
                entry.timestamp
            )
            .. " | "
            .. tostring(entry.source)
            .. " | "
            .. confidence
        )
    end
end

function FB:ShowHourlyStatistics(buffKey)
    local hours =
        self:GetHourlyDropStatistics(
            buffKey
        )

    self:Print(
        "Recorded drops by hour (UTC):"
    )

    local found = false

    for hour = 0, 23 do
        if hours[hour] > 0 then
            found = true

            self:Print(
                string.format(
                    "%02d:00 - %02d:59",
                    hour,
                    hour
                )
                .. " | "
                .. hours[hour]
                .. " drops"
            )
        end
    end

    if not found then
        self:Print(
            "Not enough historical data."
        )
    end
end

SLASH_FOREVERBUFFSHISTORY1 = "/fbhistory"

SlashCmdList["FOREVERBUFFSHISTORY"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "stats" then
            FB:ShowDropStatistics("onyxia")

        elseif msg == "sync" then
            FB:RequestCommunityHistory(false)
        elseif msg == "status" then
            FB:ShowCommunityHistoryStatus()
        elseif msg == "test" then
            FB:TestCommunityHistory()
        elseif msg == "on" or msg == "off" then
            FB:SetHistorySharing(msg == "on")
        elseif msg == "recent" then
            FB:ShowRecentDrops("onyxia")

        elseif msg == "hours" then
            FB:ShowHourlyStatistics("onyxia")

        else
            FB:Print("/fbhistory sync | status | test | on | off")
            FB:Print("/fbhistory stats")
            FB:Print("/fbhistory recent")
            FB:Print("/fbhistory hours")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    if FB.initialized then
        FB:InitializeHistory()
    end
end)

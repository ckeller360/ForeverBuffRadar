
local FB = ForeverBuffs

FB.Layers = {
    current = "unknown",
    detectionMethod = "None",
    maxLayers = 100,
}

function FB:InitializeLayers()
    self.db.layerTimers =
        self.db.layerTimers or {}

    if self.db.layerTrackingEnabled == nil then
        self.db.layerTrackingEnabled = false
    end

    self.Layers.current = "unknown"
    self.Layers.detectionMethod = "None"
end

function FB:NormalizeLayer(layer)
    if layer == nil then
        return "unknown"
    end

    layer = string.lower(tostring(layer))

    if layer == "unknown" then
        return "unknown"
    end

    local number = tonumber(layer)

    if not number
        or number < 1
        or number > self.Layers.maxLayers
        or number ~= math.floor(number) then

        return nil
    end

    return tostring(number)
end

function FB:GetCurrentLayer()
    if not self.db.layerTrackingEnabled then
        return "unknown"
    end

    return self.Layers.current
end

function FB:SetCurrentLayer(layer, method)
    layer = self:NormalizeLayer(layer)

    if not layer then
        self:Print("Invalid layer number.")
        return false
    end

    self.Layers.current = layer

    self.Layers.detectionMethod =
        method or "Manual"

    self:Print(
        "Current layer: " .. layer
    )

    return true
end

function FB:GetLayerStorage()
    self.db.layerTimers =
        self.db.layerTimers or {}

    local realm = self:GetRealmIdentity()

    local faction =
        self.faction or "Unknown"

    self.db.layerTimers[realm] =
        self.db.layerTimers[realm] or {}

    local storage =
        self.db.layerTimers[realm]

    storage[faction] =
        storage[faction] or {}

    return storage[faction]
end

function FB:RecordLayerDrop(
    buffKey, layer, timestamp, source
)
    if not self.initialized
        or not self.db.enabled
        or not self.db.layerTrackingEnabled then

        return false
    end

    if not self.Buffs[buffKey] then
        return false
    end

    layer = self:NormalizeLayer(layer)

    if not layer then
        return false
    end

    timestamp = tonumber(timestamp)

    local now = self:GetCurrentTime()

    if not timestamp
        or timestamp > now
        or timestamp < now - 86400 then

        return false
    end

    local storage = self:GetLayerStorage()

    storage[layer] =
        storage[layer] or {}

    local previous =
        storage[layer][buffKey]

    if previous
        and timestamp <= previous.lastDrop + 60 then

        return false
    end

    storage[layer][buffKey] = {
        lastDrop = timestamp,
        source = source or "Unknown",
        faction = self.faction,
        layer = layer,
        detectionMethod =
            self.Layers.detectionMethod,
        layerVerified = false,
        identityVerified = false,
    }

    return true
end

function FB:GetLayerTimer(buffKey, layer)
    layer = self:NormalizeLayer(layer)

    if not layer then
        return nil
    end

    local storage = self:GetLayerStorage()

    if not storage[layer] then
        return nil
    end

    return storage[layer][buffKey]
end

function FB:GetLayerCooldownRemaining(
    buffKey, layer
)
    local timer =
        self:GetLayerTimer(buffKey, layer)

    if not timer then
        return nil
    end

    local cooldown =
        self:GetCooldown(buffKey)

    if type(cooldown) ~= "number" then return nil end
    local remaining =
        timer.lastDrop + cooldown
        - self:GetCurrentTime()

    return math.max(0, remaining)
end

function FB:GetKnownLayers()
    local storage = self:GetLayerStorage()
    local layers = {}

    for layer in pairs(storage) do
        layers[#layers + 1] = layer
    end

    table.sort(layers, function(a, b)
        if a == "unknown" then
            return false
        end

        if b == "unknown" then
            return true
        end

        return tonumber(a) < tonumber(b)
    end)

    return layers
end

function FB:ShowLayerStatus()
    self:Print(
        "Layer tracking: "
        .. (self.db.layerTrackingEnabled
            and "Enabled" or "Disabled")
    )

    self:Print(
        "Current layer: "
        .. self:GetCurrentLayer()
    )

    self:Print(
        "Detection method: "
        .. self.Layers.detectionMethod
    )

    local layers = self:GetKnownLayers()

    if #layers == 0 then
        self:Print("No layer timers recorded.")
        return
    end

    for _, layer in ipairs(layers) do
        local remaining =
            self:GetLayerCooldownRemaining(
                "onyxia", layer
            )

        local status

        if remaining == nil then
            status = "No predicted cooldown"

        elseif remaining <= 0 then
            status = "Estimated ready"

        else
            status =
                self:FormatTime(remaining)
        end

        self:Print(
            "Layer " .. layer
            .. ": " .. status
            .. " (Unverified)"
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

    if source == "Local"
        and self.db.layerTrackingEnabled then

        self:RecordLayerDrop(
            buffKey,
            self:GetCurrentLayer(),
            timestamp,
            source
        )
    end
end

SLASH_FOREVERBUFFSLAYER1 = "/fblayer"

SlashCmdList["FOREVERBUFFSLAYER"] =
    function(msg)
        if not FB.initialized then
            return
        end

        msg = string.lower(msg or "")

        if msg == "on" then
            FB.db.layerTrackingEnabled = true

            FB:Print(
                "Experimental layer tracking enabled."
            )

        elseif msg == "off" then
            FB.db.layerTrackingEnabled = false

            FB.Layers.current = "unknown"
            FB.Layers.detectionMethod = "None"

            FB:Print("Layer tracking disabled.")

        elseif msg == "status" then
            FB:ShowLayerStatus()

        elseif msg == "unknown" then
            FB:SetCurrentLayer(
                "unknown", "None"
            )

        elseif tonumber(msg) then
            if not FB.db.layerTrackingEnabled then
                FB:Print(
                    "Enable layer tracking with /fblayer on"
                )
                return
            end

            FB:SetCurrentLayer(msg, "Manual")

        else
            FB:Print("/fblayer on")
            FB:Print("/fblayer off")
            FB:Print("/fblayer status")
            FB:Print("/fblayer 1")
            FB:Print("/fblayer unknown")
        end
    end

local frame = CreateFrame("Frame")

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")

frame:SetScript("OnEvent", function(self, event)
    if not FB.initialized then
        return
    end

    if event == "PLAYER_LOGIN" then
        FB:InitializeLayers()

    elseif event == "PLAYER_ENTERING_WORLD" then
        FB.Layers.current = "unknown"
        FB.Layers.detectionMethod = "None"
    end
end)

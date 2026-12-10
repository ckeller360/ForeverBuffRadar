
ForeverBuffs = ForeverBuffs or {}
local FB = ForeverBuffs

FB.name = "ForeverBuffs"
FB.version = "0.1.0"
FB.initialized = false

FB.defaults = {
    enabled = true,
    locked = false,
    soundAlerts = true,
    chatAlerts = true,
    syncEnabled = true,
    showMinimap = true,
    scale = 1,
    cooldowns = {
        onyxia = 21600,
    },
    timers = {},
    position = {
        point = "CENTER",
        x = 0,
        y = 0,
    },
}

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            ApplyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function FB:Print(message)
    DEFAULT_CHAT_FRAME:AddMessage(
        "|cFFFFD700[ForeverBuffs]|r " .. tostring(message)
    )
end

function FB:Initialize()
    if self.initialized then
        return
    end

    ForeverBuffsDB = ForeverBuffsDB or {}
    ApplyDefaults(ForeverBuffsDB, self.defaults)

    self.db = ForeverBuffsDB
    self.player = UnitName("player")
    self.faction = UnitFactionGroup("player")
    self.initialized = true

    self:Print("v" .. self.version .. " loaded.")
    self:Print("Type /fb help for available commands.")
end

function FB:ShowHelp()
    self:Print("Available commands:")
    self:Print("/fb - Toggle tracker")
    self:Print("/fb status - Show buff timers")
    self:Print("/fb sync - Request synchronization")
    self:Print("/fb lock - Lock or unlock tracker")
    self:Print("/fb reset - Reset buff timers")
    self:Print("/fb help - Show commands")
end

SLASH_FOREVERBUFFS1 = "/fb"
SLASH_FOREVERBUFFS2 = "/foreverbuffs"

SlashCmdList["FOREVERBUFFS"] = function(msg)
    msg = string.lower(msg or "")
    msg = string.match(msg, "^%s*(.-)%s*$")

    if not FB.initialized then
        FB:Print("Addon is not initialized.")
        return
    end

    if msg == "help" then
        FB:ShowHelp()

    elseif msg == "status" then
        if FB.ShowStatus then
            FB:ShowStatus()
        else
            FB:Print("Tracker is under development.")
        end

    elseif msg == "sync" then
        if FB.RequestSync then
            FB:RequestSync()
        else
            FB:Print("Sync is under development.")
        end

    elseif msg == "lock" then
        FB.db.locked = not FB.db.locked

        if FB.db.locked then
            FB:Print("Tracker locked.")
        else
            FB:Print("Tracker unlocked.")
        end

    elseif msg == "reset" then
        FB.db.timers = {}
        FB:Print("Saved buff timers cleared.")

    elseif msg == "" then
        if FB.ToggleUI then
            FB:ToggleUI()
        else
            FB:Print("Interface is under development.")
        end

    else
        FB:ShowHelp()
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")

frame:SetScript("OnEvent", function()
    FB:Initialize()
end)

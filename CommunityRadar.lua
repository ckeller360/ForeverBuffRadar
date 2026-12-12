local FB = ForeverBuffs
local peers, lastHello, wasConnected = {}, 0, false
local TTL = 180
function FB:GetCommunityPeers()
    local result, now = {}, self:GetCurrentTime()
    if not self:CanUseNetwork() then return result end
    for key, p in pairs(peers) do
        if now - p.seen > TTL then peers[key] = nil
        else result[#result+1] = p end
    end
    table.sort(result, function(a,b) return a.name < b.name end)
    return result
end
function FB:HandleCommunityMessage(message, sender)
    if self:HandleConfigSync(message, sender) then return true end
    local faction, version, zone = message:match('^PRESENCE|1|(%a+)|([%d%.]+)|([^|]*)$')
    if not faction then return false end
    if faction ~= self.faction or #version > 16 or #zone > 80 or #sender > 100 then return true end
    local key = self:NormalizeNetworkSender(sender)
    if key == '' then return true end
    if not peers[key] then
        local count = 0
        for _ in pairs(peers) do count = count + 1 end
        if count >= 500 then return true end
    end
    peers[key] = {name=sender, version=version, zone=zone:gsub('[%c|]',''), seen=self:GetCurrentTime()}
    return true
end
function FB:CommunityTick()
    if not self:CanUseNetwork() then
        if wasConnected then peers = {} end
        wasConnected = false
        return
    end
    local now = self:GetCurrentTime()
    if not wasConnected then lastHello = 0 end
    wasConnected = true
    self:GetCommunityPeers()
    if not self.db.communityVisible or now-lastHello < 60 or #self.Network.queue > 0 or (self.Broadcast and self.Broadcast.queue and #self.Broadcast.queue > 0) then return end
    local zone = self.db.communityShareZone and GetRealZoneText and GetRealZoneText() or ''
    zone = tostring(zone or ''):gsub('[|;%c]',''):sub(1,80)
    if self:SendNetworkMessage(table.concat({'PRESENCE','1',self.faction,self.version,zone},'|')) then lastHello = now end
end
function FB:OpenCommunityRadar() self:CreateUI(); self:SelectRadarTab('Community') end
function FB:RefreshCommunityPanel() if self.UpdateUI then self:UpdateUI() end end
SLASH_FBCOMMUNITY1='/fbcommunity'
SlashCmdList.FBCOMMUNITY=function() if FB.initialized then FB:OpenCommunityRadar() end end

local requestUntil, lastRequest, lastReply = 0, 0, 0
function FB:RequestCommunityConfig()
    if self.faction ~= 'Alliance' then return end
    local now = self:GetCurrentTime()
    if not self:CanUseNetwork() or now-lastRequest < 30 then return end
    if self:QueueNetworkMessage('CFGREQ|1|Alliance') then
        lastRequest=now; requestUntil=now+120
        self:Print('Requesting Alliance detection rules; imported rules require local validation.')
    end
end
function FB:HandleConfigSync(message, sender)
    if not message:match('^CFG') then return false end
    if self.faction ~= 'Alliance' then return true end
    local now=self:GetCurrentTime()
    if message=='CFGREQ|1|Alliance' then
        if now-lastReply<30 then return true end
        lastReply=now
        for _,key in ipairs(self:GetAvailableBuffs()) do
            local r=self:GetCommunityRule(key)
            if r and r.validated and r.sender and r.phrase and not (r.sender..r.phrase):find('[|;%c]') then
                local msg=table.concat({'CFG|1|Alliance',key,r.spellID,r.duration,r.sender,r.phrase},'|')
                if #msg<=236 then self:QueueNetworkMessage(msg) end
            end
        end
        return true
    end
    if now>requestUntil then return true end
    local key,id,duration,npc,phrase=message:match('^CFG|1|Alliance|(%a+)|(%d+)|(%d+)|([^|]+)|([^|]+)$')
    if not key or not self:IsBuffAvailable(key) or self:GetCommunityRule(key) then return true end
    id,duration=tonumber(id),tonumber(duration)
    local cfg=self:GetBuffConfig(key)
    local allowed=false
    for _,v in ipairs(cfg.spellIDs or {}) do if v==id then allowed=true end end
    if not allowed or duration~=cfg.duration or #npc>60 or #phrase<20 or #phrase>150 or (npc..phrase):find('[|;%c]') then return true end
    phrase=self:NormalizeNPCText(phrase)
    if key=='onyxia' and not phrase:find('onyxia',1,true) then return true end
    self.Community.rules[key]={sender=npc,phrase=phrase,spellID=id,duration=duration,firstObserved=now,observations=0,validated=false,importedFrom=sender}
    self:Print('Imported candidate rule for '..self:GetBuffName(key)..'; awaiting local validation.')
    return true
end

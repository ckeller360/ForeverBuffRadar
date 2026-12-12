local FB = ForeverBuffs
local peers, lastHello, wasConnected = {}, 0, false
local TTL = 180
local diag = {sent=0, received=0, rejected=0, requests=0}
local previewUntil = 0
local lastRequestPresence = 0
function FB:RequestCommunityPresence()
    if not self:CanUseNetwork() then return end
    local now=self:GetCurrentTime()
    if now-lastRequestPresence < 10 then return end
    if self:QueueNetworkMessage("PRESREQ|1|"..self.faction) then lastRequestPresence=now end
    lastHello=0
end
function FB:RefreshPresence() lastHello=0; self:CommunityTick() end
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
    if message == 'PRESREQ|1|'..self.faction then
        diag.requests=diag.requests+1
        if self.db.communityVisible then lastHello=0 end
        return true
    end
    local faction, version, zone = message:match('^PRESENCE|1|(%a+)|([%d%.]+)|([^|]*)$')
    if not faction then
        if message:match("^PRESENCE|") then diag.rejected=diag.rejected+1; return true end
        return false
    end
    if faction ~= self.faction or #version > 16 or #zone > 80 or #sender > 100 then diag.rejected=diag.rejected+1; return true end
    local key = self:NormalizeNetworkSender(sender)
    if key == '' then diag.rejected=diag.rejected+1; return true end
    if not peers[key] then
        local count = 0
        for _ in pairs(peers) do count = count + 1 end
        if count >= 500 then diag.rejected=diag.rejected+1; return true end
    end
    diag.received=diag.received+1
    peers[key] = {name=sender, version=version, zone=(zone == '-' and '' or zone):gsub('[%c|]',''), seen=self:GetCurrentTime()}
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
    if not self.db.communityVisible or now-lastHello < 30 then return end
    local zone = self.db.communityShareZone and GetRealZoneText and GetRealZoneText() or ''
    zone = tostring(zone or ''):gsub('[|;%c]',''):sub(1,80)
    if self:SendNetworkMessage(table.concat({'PRESENCE','1',self.faction,self.version,zone ~= '' and zone or '-'},'|')) then lastHello = now; diag.sent=diag.sent+1; diag.lastSent=now end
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

function FB:GetCommunityDisplayPeers()
    local result=self:GetCommunityPeers()
    if self:GetCurrentTime()<previewUntil then
        table.insert(result,1,{name="[TEST] Radar",version=self.version,zone="Local preview only",test=true})
    end
    return result
end
function FB:ShowCommunityDiagnostics()
    local now=self:GetCurrentTime()
    local last=diag.lastSent and tostring(math.max(0,now-diag.lastSent)).."s ago" or "never"
    self:Print("Community diagnostics (this session): network "..(self:CanUseNetwork() and "ready" or "not ready")..", presence "..(self.db.communityVisible and "on" or "off"))
    self:Print("Presence submitted: "..diag.sent.."; last: "..last.."; received: "..diag.received.."; rejected: "..diag.rejected.."; requests received: "..diag.requests)
    self:Print("Submission is not proof of delivery. Real peer required for network verification.")
    previewUntil=now+30
    self.UI.page=1
    self:UpdateUI()
end

function FB:GetCommunitySummary()
    local zones, count, hidden, newer, older, latest = {},0,0,0,0,nil
    local function versionNumber(v)
        local a,b,c,d=tostring(v):match('^(%d+)%.(%d+)%.(%d+)%.?(%d*)$')
        if not a then return nil end
        return tonumber(a)*1000000000+tonumber(b)*1000000+tonumber(c)*1000+(tonumber(d) or 0)
    end
    local own=versionNumber(self.version)
    for _,p in ipairs(self:GetCommunityPeers()) do
        if p.zone=='' then hidden=hidden+1 elseif not zones[p.zone] then zones[p.zone]=true; count=count+1 end
        local v=versionNumber(p.version)
        if v and own then if v>own then newer=newer+1 elseif v<own then older=older+1 end end
        if not latest or p.seen>latest then latest=p.seen end
    end
    return {zones=count,hidden=hidden,newer=newer,older=older,last=latest and tostring(math.max(0,self:GetCurrentTime()-latest))..'s ago' or 'never'}
end

-- History transport is deliberately separate from live timers and alerting.
-- Direct reports are attributed to the sending character, never to a claimed
-- name in a payload. Relays are anonymous and never increase witness counts.
local FB = ForeverBuffs
local AGE, LIMIT, WINDOW = 30*86400, 2000, 60
local H = { sent=0, received=0, rejected=0, requests=0, replies=0,
    pending={}, lastRequest=0, nextRequest=0, nextReply=0, page=0 }
FB.CommunityHistory = H

local function hash(s)
    local n=0
    for i=1,#s do n=(n*131+s:byte(i))%2147483647 end
    return tostring(n)
end
local function playerKey(s)
    if type(s)~="string" or #s>100 then return nil end
    local v=s:lower():gsub("%s+",""):match("^([^%-]+)")
    if not v or v=="" or v:find("[%c|;,]") then return nil end
    return v
end
local function scopeToken(self)
    return hash(self:GetRealmIdentity():lower():gsub("%s+",""))
end
local function allowed(self,key,t)
    local now=self:GetCurrentTime()
    return type(key)=="string" and self:IsBuffAvailable(key) and type(t)=="number" and t==math.floor(t)
        and t>=now-AGE and t<=now
end
local function sortRows(rows)
    table.sort(rows,function(a,b)
        if a.timestamp==b.timestamp then return a.buff<b.buff end
        return a.timestamp<b.timestamp
    end)
end
local function prune(self, rows)
    for i=#rows,1,-1 do
        local r=rows[i]
        if type(r)~="table" or not allowed(self,r.buff,r.timestamp) then
            table.remove(rows,i)
        end
    end
    if #rows>LIMIT then
        sortRows(rows)
        while #rows>LIMIT do table.remove(rows,1) end
    end
end
local function rawStore(self)
    self.db.communityHistory=self.db.communityHistory or {}
    local key=self:GetSyncScope()
    if type(self.db.communityHistory[key])~="table" then
        self.db.communityHistory[key]={}
    end
    return self.db.communityHistory[key]
end
local function shareable(self,key)
    -- Preserve the previous local-only policy for custom Alliance rules.
    return not (self.faction=="Alliance" and self.GetCommunityRule and self:GetCommunityRule(key))
end
local function remember(self, key, t, kind, sender)
    if not allowed(self,key,t) then return false end
    local rows=rawStore(self)
    local reporter=kind=="direct" and playerKey(sender) or nil
    if kind=="direct" and (not reporter or reporter==playerKey(self.player)) then return false end
    -- Choose the nearest matching episode. Keep its grouping timestamp
    -- anchored; retain the exact local observation time independently.
    local row,distance
    for _,r in ipairs(rows) do
        if r.buff==key then
            local d=math.abs(r.timestamp-t)
            if d<=WINDOW and (not distance or d<distance) then row,distance=r,d end
        end
    end
    local changed=false
    if not row then
        row={buff=key,timestamp=t,reporters={}}
        rows[#rows+1]=row
        changed=true
    end
    row.reporters=row.reporters or {}
    if kind=="local" or kind=="legacyLocal" then
        if not row.localObserved then row.localObserved=true; changed=true end
        -- Historical records from before this protocol cannot prove which
        -- character observed them. Share them only as anonymous relays.
        if kind=="local" and shareable(self,key) then
            local observer=playerKey(self.player)
            if row.localObserver~=observer then row.localObserver=observer; changed=true end
        end
        if shareable(self,key) then row.localShare=true end
        if not row.localTimestamp then row.localTimestamp=t end
    elseif kind=="direct" then
        local count=0
        for _ in pairs(row.reporters) do count=count+1 end
        if not row.reporters[reporter] and count<32 then
            row.reporters[reporter]=true
            changed=true
        end
    elseif not row.relay then
        row.relay=true; changed=true
    end
    if #rows>LIMIT then prune(self,rows) end
    if changed then H.revision=(H.revision or 0)+1 end
    return changed
end

function FB:InitializeCommunityHistory()
    local scope=self:GetSyncScope()
    if H.scope==scope then return end
    H.scope=scope; H.pending={}; H.page=0; H.nextRequest=0; H.replyAt=nil
    local rows=rawStore(self)
    prune(self,rows)
    local function inScope(r)
        return type(r)=="table" and r.realm==self:GetRealmIdentity() and r.faction==self.faction
    end
    for _,r in ipairs(self.db.dropHistory or {}) do
        if inScope(r) and r.source=="Local" and r.identityVerified==true then
            remember(self,r.buff,r.timestamp,"legacyLocal")
        end
    end
    -- Import existing TIMER reports once per load, without treating aura
    -- observations, incoming announcements, or test messages as drops.
    if self.db.historySharing~=false then
        for _,list in ipairs({self.db.networkReports or {},self:GetSyncStorage()}) do
            for _,r in ipairs(list) do
                if inScope(r) then remember(self,r.buff,r.timestamp,"direct",r.sender) end
            end
        end
    end
end
function FB:GetCommunityHistoryRows()
    self:InitializeCommunityHistory()
    return rawStore(self)
end
function FB:RememberCommunityHistory(key,t,sender)
    if self.db.historySharing==false or not self.db.syncEnabled or not self.db.enabled then return false end
    self:InitializeCommunityHistory()
    return remember(self,key,t,"direct",sender)
end
function FB:CanShareHistory()
    return self.db.historySharing~=false and self:CanQueueBroadcast()
end
function FB:CanReceiveHistory()
    return self.db.historySharing~=false and self:CanUseNetwork()
end

local function header(self,kind)
    return table.concat({kind,"1",self.faction,scopeToken(self)},"|")
end
function FB:RequestCommunityHistory(silent)
    if self.db.historySharing==false or not self.db.syncEnabled or not self.db.networkEnabled or not self.db.enabled then
        if not silent then self:Print("History sharing is disabled.") end
        return false
    end
    self:InitializeCommunityHistory()
    if self:GetCurrentTime()-H.lastRequest<60 then
        if not silent then self:Print("History sync is rate limited (60 seconds).") end
        return false
    end
    H.nextRequest=0
    if not silent then self:Print("History sync scheduled; waiting for a free network slot.") end
    return true
end

local function makeBatch(self, items)
    local output=header(self,"HIST").."|"
    local count=0
    for _,item in ipairs(items) do
        local s=item.kind..","..item.buff..","..tostring(item.timestamp)
        local suffix=(count>0 and ";" or "")..s
        -- Network encoder reserves semicolon for pipe. Use slash separator.
        suffix=suffix:gsub(";","/")
        if #output+#suffix>195 then break end
        output=output..suffix; count=count+1
    end
    return count>0 and output or nil,count
end

local function send(self,message)
    if not message or not self:CanShareHistory() then return false end
    if self:TransmitNetworkMessage(message) then H.sent=H.sent+1; return true end
    return false
end

local function buildReply(self)
    local rows=self:GetCommunityHistoryRows()
    local items={}
    local own=playerKey(self.player)
    for _,r in ipairs(rows) do
        if allowed(self,r.buff,r.timestamp) and shareable(self,r.buff) then
            local direct=r.localObserver and r.localObserver==own
            local relay=r.localShare or r.relay or next(r.reporters or {})~=nil
            if direct or relay then
                items[#items+1]={buff=r.buff,timestamp=(direct and r.localTimestamp) or r.timestamp,kind=direct and "D" or "R"}
            end
        end
    end
    table.sort(items,function(a,b) return a.timestamp>b.timestamp end)
    if #items==0 then return nil,0,0 end
    if H.page>=#items then H.page=0 end
    local page={}
    for i=H.page+1,math.min(H.page+8,#items) do page[#page+1]=items[i] end
    local message,count=makeBatch(self,page)
    return message,count,#items
end

function FB:HandleCommunityHistoryMessage(message,sender)
    if type(message)~="string" or not (message:match("^HIST|") or message:match("^HREQ|") or message:match("^HTEST|") or message:match("^HACK|")) then return false end
    local function reject() H.rejected=H.rejected+1; return true end
    if not self:CanReceiveHistory() or #message>200 or not playerKey(sender)
        or self:IsOwnNetworkMessage(sender) then return reject() end
    self:InitializeCommunityHistory()
    if message==header(self,"HREQ") then
        H.requests=H.requests+1
        local now=self:GetCurrentTime()
        -- Coalesce requests; stagger responders and allow at most one
        -- backfill packet per 180 seconds per client.
        if self:CanShareHistory() and not H.replyAt and now>=H.nextReply then
            H.replyAt=now+5+(tonumber(hash(playerKey(self.player) or ""))%45)
        end
        return true
    elseif message==header(self,"HTEST") then
        local now=self:GetCurrentTime()
        if not H.lastTestReply or now-H.lastTestReply>=60 then H.testReply=playerKey(sender); H.lastTestReply=now end
        return true
    elseif message==header(self,"HACK").."|"..(playerKey(self.player) or "") then
        if H.testSentAt and self:GetCurrentTime()-H.testSentAt<=180 then
            H.testReceived=(H.testReceived or 0)+1
            self:Print("HISTORY TEST ACK from "..sender.." (no history saved).")
        end
        return true
    elseif message:match("^HACK|") then return true end
    local prefix=header(self,"HIST").."|"
    if message:sub(1,#prefix)~=prefix then return reject() end
    local payload=message:sub(#prefix+1)
    if payload=="" or payload:sub(1,1)=="/" or payload:sub(-1)=="/" or payload:find("//",1,true) then return reject() end
    local items={}
    for item in payload:gmatch("[^/]+") do
        local kind,key,t=item:match("^([DR]),([%w_]+),(%d+)$")
        t=tonumber(t)
        if not kind or #items>=8 or not allowed(self,key,t) then return reject() end
        items[#items+1]={kind=kind,key=key,t=t}
    end
    local changes=0
    for _,r in ipairs(items) do
        if remember(self,r.key,r.t,r.kind=="D" and "direct" or "relay",sender) then changes=changes+1 end
    end
    H.received=H.received+1; H.added=(H.added or 0)+changes
    H.lastReceive=self:GetCurrentTime()
    return true
end

function FB:CommunityHistoryTick()
    self:InitializeCommunityHistory()
    local now=self:GetCurrentTime()
    if not H.lastPrune or now-H.lastPrune>=3600 then prune(self,rawStore(self)); H.lastPrune=now end
    if not self:CanShareHistory() then return end
    if not self:CanUseNetwork() then H.nextRequest=0; return end
    if now-self.Network.lastSent<self.Network.sendInterval then return end
    -- Fresh observations, test replies and scheduled requests take priority
    -- over bulk history. Existing live network/announcement queues run first.
    if #H.pending>0 then
        local p=H.pending[1]
        if not allowed(self,p.buff,p.timestamp) or not shareable(self,p.buff) then table.remove(H.pending,1); return end
        if send(self,makeBatch(self,{p})) then table.remove(H.pending,1) end
        return
    end
    if H.testReply then
        if send(self,header(self,"HACK").."|"..H.testReply) then H.testReply=nil end
        return
    end
    if H.testPending then
        if send(self,header(self,"HTEST")) then H.testPending=nil; H.testSentAt=now; self:Print("History test sent; waiting for peer acknowledgement.") end
        return
    end
    if H.replyAt and now>=H.replyAt then
        local message,count,total=buildReply(self)
        if not message or send(self,message) then
            H.replyAt=nil; H.nextReply=now+180
            if message then H.replies=H.replies+1; H.page=(H.page+count)%total end
        end
        return
    end
    if now>=H.nextRequest and now-H.lastRequest>=60 then
        if send(self,header(self,"HREQ")) then
            H.lastRequest=now; H.nextRequest=now+300
        end
    end
end

local previous=FB.OnBuffRecorded
function FB:OnBuffRecorded(key,timestamp,source)
    if previous then previous(self,key,timestamp,source) end
    local timer=self:GetTimer(key)
    if source~="Local" or not timer or timer.identityVerified~=true or timer.lastDrop~=timestamp then return end
    self:InitializeCommunityHistory()
    remember(self,key,timestamp,"local")
    if self:CanShareHistory() and shareable(self,key) then
        H.pending[#H.pending+1]={kind="D",buff=key,timestamp=timestamp}
        while #H.pending>12 do table.remove(H.pending,1) end
    end
end

function FB:ShowCommunityHistoryStatus()
    local rows=self:GetCommunityHistoryRows()
    self:Print("Community history: "..#rows.." episodes (30 days); sharing "..(self.db.historySharing~=false and "on" or "off"))
    self:Print("History packets sent: "..H.sent.."; received: "..H.received.."; changes: "..(H.added or 0).."; rejected: "..H.rejected)
    self:Print("Requests received: "..H.requests.."; backfill packets sent: "..H.replies.."; test ACKs: "..(H.testReceived or 0))
    self:Print("Same realm scope and faction. Peer reports are not local confirmations.")
end
function FB:TestCommunityHistory()
    if not self:CanShareHistory() or not self:CanUseNetwork() then self:Print("History network unavailable."); return end
    local now=self:GetCurrentTime()
    if H.lastTest and now-H.lastTest<60 then self:Print("Wait 60 seconds between tests."); return end
    H.lastTest=now; H.testPending=true
    self:Print("History handshake queued (no synthetic drop will be created).")
end
function FB:SetHistorySharing(enabled)
    self.db.historySharing=enabled==true
    H.pending={}; H.replyAt=nil; H.testReply=nil; H.testPending=nil
    if enabled then H.nextRequest=0 end
    self:Print("Community history sharing "..(enabled and "enabled." or "disabled. Saved history retained."))
end

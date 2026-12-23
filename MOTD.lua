local FB = ForeverBuffs
-- Only these server-reported characters may originate developer news.
-- Character name comparison tolerates client display spacing, realm suffixes,
-- and ASCII case / the grave accent's upper-case or decomposed representation.
local developers = { ['backstàbbeth']=true, ['axefugger']=true, ['divinediddle']=true }
local statuses={notice=true,investigating=true,fixing=true,update=true,resolved=true,clear=true}
local M={nextSend=0,nextRequest=0,sent=0,received=0,rejected=0,requests=0}
FB.MOTD=M

local function normalize(name)
    if type(name)~='string' then return '' end
    name=name:match('^([^%-]+)') or ''
    return name:lower():gsub('À','à'):gsub('à','à'):gsub('\194\160',''):gsub('%s+','')
end
local function authorized(name)
    return developers[normalize(name)]==true
end
local function localNames(self)
    local names,seen={},{}
    local function add(value)
        if type(value)=='string' and value~='' and not seen[value] then
            seen[value]=true
            names[#names+1]=value
        end
    end
    local function api(fn,...)
        if type(fn)~='function' then return end
        local ok,value=pcall(fn,...)
        if ok then add(value) end
    end
    api(UnitName,'player')
    api(UnitFullName,'player')
    api(GetUnitName,'player',true)
    -- self.player is a cached UnitName, not a user-editable SavedVariable.
    if #names==0 then add(self.player) end
    return names
end
function FB:IsMOTDDeveloper()
    for _,name in ipairs(localNames(self)) do
        if authorized(name) then return true end
    end
    return false
end
function FB:GetMOTDIdentity()
    local names=localNames(self)
    return #names>0 and table.concat(names,' / ') or '(unavailable)'
end
local function state(self)
    local s=self.db.developerMOTD
    if type(s)~='table' or type(s.stamp)~='number' or s.stamp~=s.stamp
        or s.stamp<0 or s.stamp==math.huge or s.stamp~=math.floor(s.stamp)
        or not statuses[s.status] or type(s.message)~='string'
        or #s.message>170 or s.message:find('[%c|;]') then
        s={stamp=0,status='notice',message=''}
        self.db.developerMOTD=s
    end
    return s
end
function FB:GetDeveloperMOTD() return state(self) end
local function accept(self,stamp,status,message)
    local s=state(self)
    if stamp<=s.stamp then return false end
    self.db.developerMOTD={stamp=stamp,status=status,message=message}
    if status~='clear' then self:Print('Developer announcement ('..status..'): '..message..' - Pecirous') end
    if self.RefreshMOTD then self:RefreshMOTD() end
    return true
end

function FB:HandleMOTD(message,sender)
    -- Never trust a character name supplied inside a packet.
    if not authorized(sender) then M.rejected=M.rejected+1; return false end
    local stamp,status,body=message:match('^MOTD|1|(%d+)|(%a+)|(.*)$')
    stamp=tonumber(stamp)
    if not stamp or stamp<=0 or stamp>self:GetCurrentTime()+10 or not statuses[status]
        or type(body)~='string' or #body>170 or body:find('[%c|;]')
        or (status=='clear' and body~='') or (status~='clear' and not body:find('%S')) then
        M.rejected=M.rejected+1
        return false
    end
    if accept(self,stamp,status,body) then M.received=M.received+1; M.lastReceived=self:GetCurrentTime() end
    return true
end

function FB:HandleMOTDRequest(message,sender)
    if message~='MOTDREQ|1' or type(sender)~='string' or sender=='' then return false end
    if self:IsMOTDDeveloper() and state(self).stamp>0 then
        M.requests=M.requests+1
        -- Many readers may click at once. Reply at most once per 30 seconds.
        local at=math.max(self:GetCurrentTime(),(M.lastSent or 0)+30)
        M.nextSend=math.min(M.nextSend,at)
    end
    return true
end

function FB:MOTDTick()
    if not self:CanUseNetwork() then return end
    local now=self:GetCurrentTime()
    if self:IsMOTDDeveloper() then
        local s=state(self)
        if s.stamp>0 and now>=M.nextSend then
            if self:TransmitNetworkMessage('MOTD|1|'..s.stamp..'|'..s.status..'|'..s.message) then
                M.nextSend=now+120; M.lastSent=now; M.sent=M.sent+1
                self:RefreshMOTD()
            end
            return
        end
    end
    if M.requestPending and now>=M.nextRequest then
        if self:TransmitNetworkMessage('MOTDREQ|1') then
            M.requestPending=false; M.nextRequest=now+60; M.lastRequest=now
            self:RefreshMOTD()
        end
    end
end

function FB:RequestMOTD()
    local now=self:GetCurrentTime()
    if not self:CanUseNetwork() then self:Print('News network offline. Enable Network and Auto sync.'); return false end
    if M.requestPending or now<M.nextRequest then self:Print('News request already queued or rate limited (60 sec).'); return false end
    M.requestPending=true; self:MOTDTick()
    self:Print('News request queued. A developer must be online on this faction channel.')
    return true
end
function FB:ResendMOTD()
    if not self:IsMOTDDeveloper() then self:Print('Only authorized developer characters can publish. Run /fbmotd status.'); return false end
    if state(self).stamp==0 then self:Print('No saved announcement to resend.'); return false end
    M.nextSend=0; self:MOTDTick()
    self:Print('Announcement resend scheduled. Check /fbmotd status for submission.')
    return true
end
function FB:PublishMOTD(status,body)
    if not self:IsMOTDDeveloper() then
        self:Print('Only authorized developer characters can publish. Run /fbmotd status.')
        return false
    end
    if not statuses[status] or type(body)~='string' then self:Print('Invalid announcement status.'); return false end
    body=body:match('^%s*(.-)%s*$') or ''
    if status=='clear' then body=''
    elseif body=='' or #body>170 or body:find('[%c|;]') then
        self:Print('Use 1-170 bytes; no line breaks, pipes, semicolons or control characters.')
        return false
    end
    local now=self:GetCurrentTime(); local stamp=math.max(now,state(self).stamp+1)
    if stamp>now+10 then self:Print('Announcement timestamp is ahead of the server clock. Wait briefly and retry.'); return false end
    if not accept(self,stamp,status,body) then return false end
    M.nextSend=0; self:MOTDTick()
    self:Print('Announcement saved locally; retries while connected.')
    return true
end

function FB:RefreshMOTD()
    if not self.UI or not self.UI.motdText then return end
    local u=self.UI; local s=state(self)
    local active=s.stamp>0 and s.status~='clear' and s.message~=''
    u.motdText:SetText(active and s.message or 'No active developer announcement.')
    if u.motdHeading then u.motdHeading:SetText(active and s.status:upper() or 'NEWS') end
    if u.motdMeta then u.motdMeta:SetText(s.stamp>0 and ('Pecirous | '..date('%b %d, %I:%M %p',s.stamp)) or 'Pecirous | No cached news') end
    if u.motdNetwork then
        local net=self:CanUseNetwork() and 'Network ready' or 'Network offline'
        if self:IsMOTDDeveloper() then
            net=net..(M.lastSent and ' | Last sent '..date('%I:%M %p',M.lastSent) or ' | Not submitted yet')
        elseif M.requestPending then net=net..' | Request queued'
        elseif M.lastRequest then net=net..' | Request sent' end
        u.motdNetwork:SetText(net)
    end
    if u.motdEditor then u.motdEditor:SetShown(self:IsMOTDDeveloper()) end
end

function FB:ShowMOTDStatus()
    local s=state(self)
    self:Print('News identity: '..self:GetMOTDIdentity()..' | Authorized: '..(self:IsMOTDDeveloper() and 'YES' or 'NO'))
    self:Print('News network: '..(self:CanUseNetwork() and 'ready' or 'offline')..'; submitted: '..M.sent..'; received: '..M.received..'; rejected: '..M.rejected..'; requests seen: '..M.requests)
    self:Print('Last submission: '..(M.lastSent and date('%b %d %I:%M:%S %p',M.lastSent) or 'none')..'; cached status: '..s.status)
    self:Print('Announcement: '..(s.message~='' and s.message or '(none)'))
end
SLASH_FOREVERBUFFSMOTD1='/fbmotd'
SlashCmdList.FOREVERBUFFSMOTD=function(input)
    if not FB.initialized then return end
    local cmd,rest=(input or ''):match('^%s*(%S*)%s*(.-)%s*$'); cmd=cmd:lower()
    if cmd=='status' or cmd=='' then FB:ShowMOTDStatus(); return end
    if cmd=='request' then FB:RequestMOTD(); return end
    if cmd=='resend' then FB:ResendMOTD(); return end
    if cmd=='clear' then FB:PublishMOTD('clear',''); return end
    if cmd=='set' then
        local status,body='notice',rest
        local first,tail=rest:match('^(%a+)%s+(.+)$')
        if first and statuses[first:lower()] and first:lower()~='clear' then status,body=first:lower(),tail end
        FB:PublishMOTD(status,body); return
    end
    FB:Print('/fbmotd set [notice|investigating|fixing|update|resolved] message | clear | resend | request | status')
end

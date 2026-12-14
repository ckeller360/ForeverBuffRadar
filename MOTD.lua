local FB = ForeverBuffs
local developers = { ['back stàbbeth']=true, ['axe fugger']=true }
local function authorized(name)
    -- Trust only the actual server-supplied channel sender, never a payload name.
    return type(name)=='string' and developers[string.lower(name)]==true
end
local function own() return authorized(UnitName('player')) end
local function state()
    FB.db.developerMOTD = FB.db.developerMOTD or {stamp=0,status='notice',message=''}
    return FB.db.developerMOTD
end
local statuses={notice=true,investigating=true,fixing=true,update=true,resolved=true,clear=true}
local function accept(stamp,status,message)
    local s=state()
    if stamp<=s.stamp then return false end
    FB.db.developerMOTD={stamp=stamp,status=status,message=message}
    if status~='clear' then FB:Print('Developer announcement ('..status..'): '..message..' — Pecirous') end
    if FB.RefreshMOTD then FB:RefreshMOTD() end
    return true
end
function FB:HandleMOTD(message,sender)
    if not authorized(sender) then return false end
    local stamp,status,body=message:match('^MOTD|1|(%d+)|(%a+)|(.*)$')
    stamp=tonumber(stamp)
    if not stamp or stamp>self:GetCurrentTime()+10 or not statuses[status] or #body>170 or body:find('[%c|;]') or (status~='clear' and body=='') then return false end
    return accept(stamp,status,body)
end
local nextSend=0
function FB:MOTDTick()
    if not own() or not self:CanUseNetwork() then return end
    local s=state(); local now=self:GetCurrentTime()
    if s.stamp==0 or now<nextSend then return end
    if self:TransmitNetworkMessage('MOTD|1|'..s.stamp..'|'..s.status..'|'..s.message) then nextSend=now+120 end
end
function FB:RefreshMOTD()
    if not self.UI or not self.UI.motdText then return end
    local s=state()
    self.UI.motdText:SetText((s.status=='clear' or s.message=='') and 'No active developer announcement.' or (s.status:upper()..'\n\n'..s.message..'\n\n— Pecirous'))
end
SLASH_FOREVERBUFFSMOTD1='/fbmotd'
SlashCmdList.FOREVERBUFFSMOTD=function(input)
    if not FB.initialized then return end
    local cmd,rest=(input or ''):match('^%s*(%S*)%s*(.-)%s*$'); cmd=cmd:lower()
    if cmd=='status' or cmd=='' then FB:Print('Developer announcement: '..state().message); return end
    if not own() then FB:Print('Only authorized developer characters can publish.'); return end
    if cmd=='resend' then nextSend=0; FB:MOTDTick(); return end
    local status,body='notice',rest
    if cmd=='clear' then status,body='clear',''
    elseif cmd=='set' then
        local first,tail=rest:match('^(%a+)%s+(.+)$')
        if first and statuses[first] and first~='clear' then status,body=first,tail end
        if body=='' or #body>170 or body:find('[%c|;]') then FB:Print('Use 1–170 bytes; no pipes, semicolons or control characters.'); return end
    else FB:Print('/fbmotd set [investigating|fixing|update|resolved] message | clear | resend | status'); return end
    local stamp=math.max(FB:GetCurrentTime(),state().stamp+1)
    accept(stamp,status,body); nextSend=0; FB:MOTDTick()
    FB:Print('Announcement saved; transmission retries while connected.')
end

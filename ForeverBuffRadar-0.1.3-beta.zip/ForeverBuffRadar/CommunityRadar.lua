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
local function button(parent, text, width, x, y, callback)
    local b = CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
    b:SetSize(width,22); b:SetPoint('TOPLEFT',x,y); b:SetText(text); b:SetScript('OnClick',callback); return b
end
local function label(parent,x,y)
    local f=parent:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); f:SetPoint('TOPLEFT',x,y); f:SetJustifyH('LEFT'); return f
end
local panel, page = nil, 1
function FB:RefreshCommunityPanel()
    if not panel or not panel:IsShown() then return end
    local list=self:GetCommunityPeers()
    local pages=math.max(1,math.ceil(#list/6)); page=math.min(page,pages)
    panel.status:SetText((self:CanUseNetwork() and 'Connected' or 'Network offline') .. ' - '..#list..' other users recently seen')
    panel.visibility:SetText(self.db.communityVisible and 'Hide me' or 'Share presence')
    panel.zone:SetText(self.db.communityShareZone and 'Hide zone' or 'Share zone')
    panel.page:SetText(page..' / '..pages)
    for i,row in ipairs(panel.rows) do
        local p=list[(page-1)*6+i]; row.peer=p
        row.text:SetText(p and (p.name..'  v'..p.version..(p.zone~='' and '\n'..p.zone or '')) or '')
        row.whisper:SetShown(p~=nil); row.invite:SetShown(p~=nil)
    end
end
function FB:OpenCommunityRadar()
    if panel then panel:SetShown(not panel:IsShown()); self:RefreshCommunityPanel(); return end
    panel=CreateFrame('Frame',nil,UIParent); panel:SetSize(420,330); panel:SetPoint('CENTER'); panel:SetFrameStrata('DIALOG'); panel:SetClampedToScreen(true); panel:EnableMouse(true); panel:SetMovable(true); panel:RegisterForDrag('LeftButton'); panel:SetScript('OnDragStart',function(s) s:StartMoving() end); panel:SetScript('OnDragStop',function(s) s:StopMovingOrSizing() end)
    local bg=panel:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.035,.04,.05,.96)
    local title=label(panel,12,-12); title:SetText('|cffffd100ForeverBuffRadar - Community|r')
    button(panel,'X',25,383,-5,function() panel:Hide() end)
    panel.status=label(panel,12,-37)
    panel.visibility=button(panel,'Share presence',120,12,-58,function() FB.db.communityVisible=not FB.db.communityVisible; lastHello=0; FB:RefreshCommunityPanel() end)
    panel.zone=button(panel,'Share zone',110,140,-58,function() FB.db.communityShareZone=not FB.db.communityShareZone; lastHello=0; FB:RefreshCommunityPanel() end)
    local note=label(panel,12,-85); note:SetText('Opt in to share your character name and addon version.'); panel.rows={}
    for i=1,6 do
        local y=-108-(i-1)*30; local row={}; panel.rows[i]=row
        row.text=label(panel,12,y); row.text:SetWidth(220); row.text:SetWordWrap(false)
        row.whisper=button(panel,'Whisper',76,240,y,function() if row.peer and ChatFrame_OpenChat then ChatFrame_OpenChat('/w '..row.peer.name..' ') end end)
        row.invite=button(panel,'Invite',76,322,y,function() if not row.peer then return end; local invite=(C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit; if invite then invite(row.peer.name) else FB:Print('Party invite API unavailable.') end end)
    end
    button(panel,'Previous',85,12,-300,function() page=math.max(1,page-1); FB:RefreshCommunityPanel() end)
    panel.page=label(panel,110,-305)
    button(panel,'Next',85,160,-300,function() page=page+1; FB:RefreshCommunityPanel() end)
    self:RefreshCommunityPanel()
end
SLASH_FBCOMMUNITY1='/fbcommunity'
SlashCmdList.FBCOMMUNITY=function() if FB.initialized then FB:OpenCommunityRadar() end end

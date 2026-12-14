local FB = ForeverBuffs
local rows = {}
local previewUntil = 0
local clocks = {}
local frame
local function clamp(v, lo, hi, fallback)
    v = tonumber(v)
    if not v or v ~= v then return fallback end
    return math.max(lo, math.min(hi, v))
end
local function create()
    if frame then return end
    frame = CreateFrame('Frame', 'ForeverBuffsCastBar', UIParent)
    frame:SetSize(200, 32)
    frame:SetFrameStrata('MEDIUM')
    frame:SetAlpha(0.82)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart', function(self)
        if not FB.db.castBarLocked then self:StartMoving() end
    end)
    frame:SetScript('OnDragStop', function(self)
        self:StopMovingOrSizing()
        local x,y = self:GetCenter()
        local px,py = UIParent:GetCenter()
        if x and y and px and py then
            local ratio = self:GetEffectiveScale()/UIParent:GetEffectiveScale()
            FB.db.castBarX, FB.db.castBarY = x*ratio-px, y*ratio-py
        end
    end)
    frame:Hide()
end
local function rowFor(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame('StatusBar', nil, frame)
    r:SetSize(200, 16)
    r:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, -(i-1)*32)
    r:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar')
    r:SetMinMaxValues(0,1)
    local bg = r:CreateTexture(nil,'BACKGROUND')
    bg:SetAllPoints(); bg:SetColorTexture(0.08,0.06,0.03,0.9)
    r.label = r:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    r.label:SetPoint('CENTER'); r.label:SetWidth(194)
    r.note = r:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    r.note:SetPoint('TOP',r,'BOTTOM',0,-1)
    r.note:SetWidth(200)
    r.note:SetTextColor(0.72,0.72,0.72)
    rows[i] = r
    return r
end
local function paint(i, name, value, text, note, green)
    local r = rowFor(i)
    r:SetValue(clamp(value,0,1,1))
    if green then r:SetStatusBarColor(0.13,0.40,0.22) else r:SetStatusBarColor(0.65,0.12,0.12) end
    r.label:SetText(name .. ' - ' .. text)
    r.note:SetText(note)
    r:SetAlpha(1)
    r:Show()
end
function FB:UpdateCastBar()
    if not self.initialized then return end
    if not self.db.enabled or not self.db.castBarEnabled then
        previewUntil = 0
        if frame then frame:Hide() end
        return
    end
    local now = self:GetCurrentTime()
    local count = 0
    if previewUntil > GetTime() then
        count=1
        local left=previewUntil-GetTime()
        if left>3 then
            paint(1,"Dragonslayer",(left-3)/8,string.format("~%.1fs",left-3),"TEST ONLY | estimated countdown",false)
        else
            paint(1,"Dragonslayer",1,"Buff Received!","TEST ONLY | simulated confirmation",true)
            rows[1]:SetAlpha(math.min(1,left))
        end
    else
    for _, key in ipairs(self:GetAvailableBuffs()) do
        local a = self:GetLiveAnnouncement(key)
        local t = self:GetTimer(key)
        local name = key == 'onyxia' and 'Dragonslayer' or self:GetBuffName(key)
        if self:BuffNotificationEnabled(key, "cast") and a and (a.verified or self:AllowRemoteBuffAlert("incoming")) then
            count = count+1
            local clock=clocks[key]
            if not clock or clock.stamp ~= a.timestamp then
                clock={stamp=a.timestamp, start=GetTime()-math.max(0,now-a.timestamp)}; clocks[key]=clock
            end
            local age=math.max(0,GetTime()-clock.start)
            local estimate = key == 'onyxia' and 8 or nil
            local note = (a.verified and 'Local announcement' or 'Player report') .. ' | timing unverified'
            if a.stage == 'release' then
                paint(count,name,1,'RELEASE',note,false)
            elseif estimate and age < estimate then
                paint(count,name,1-age/estimate,string.format('~%.1fs',estimate-age),note,false)
            else
                paint(count,name,estimate and 0 or 1,'Waiting',note,false)
            end
        elseif self:BuffNotificationEnabled(key, "cast") and self.NPC and self.NPC.personalAlerts and self.NPC.personalAlerts[key] and GetTime()-self.NPC.personalAlerts[key] < 5 then
            count=count+1
            paint(count,name,1,'Buff Received!','Personal aura confirmed',true)
            rows[count]:SetAlpha(math.min(1,math.max(0,5-(GetTime()-self.NPC.personalAlerts[key]))))
        elseif self:BuffNotificationEnabled(key, "cast") and t and t.identityVerified and t.source == 'Local' and now >= t.lastDrop and now-t.lastDrop < 5 then
            count=count+1
            paint(count,name,1,'Buff Dropped!','Locally confirmed',true)
            local c=clocks[key..':drop']; if not c or c.stamp~=t.lastDrop then c={stamp=t.lastDrop,start=GetTime()-math.max(0,now-t.lastDrop)}; clocks[key..':drop']=c end
            rows[count]:SetAlpha(math.min(1,math.max(0,5-(GetTime()-c.start))))
        end
    end
    end
    if not frame then return end
    for i=count+1,#rows do rows[i]:Hide() end
    if count == 0 then frame:Hide(); return end
    frame:SetHeight(count*32)
    frame:Show()
end
local function layout()
    create()
    frame:SetScale(clamp(FB.db.castBarScale,0.5,1.5,1))
    frame:ClearAllPoints()
    local ratio=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    frame:SetPoint('CENTER',UIParent,'CENTER',clamp(FB.db.castBarX,-3000,3000,0)/ratio,clamp(FB.db.castBarY,-3000,3000,160)/ratio)
    frame:EnableMouse(not FB.db.castBarLocked)
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function() if FB.initialized then layout() end end)
driver:SetScript('OnUpdate',function(_,dt)
    if FB.initialized then
        if not frame then layout() end
        FB:UpdateCastBar()
    end
end)
SLASH_FOREVERBUFFSCAST1='/fbcast'
SlashCmdList.FOREVERBUFFSCAST=function(msg)
    if not FB.initialized then return end
    local cmd,arg=string.match(string.lower(msg or ''),'^%s*(%S*)%s*(.-)%s*$')
    if cmd=='test' then
        if not FB.db.enabled or not FB.db.castBarEnabled then FB:Print('Enable the addon and cast bar first.'); return end
        previewUntil=GetTime()+11
    elseif cmd=='on' or cmd=='off' then FB.db.castBarEnabled=cmd=='on'
    elseif cmd=='lock' or cmd=='unlock' then FB.db.castBarLocked=cmd=='lock'; layout()
    elseif cmd=='scale' and tonumber(arg) then FB.db.castBarScale=clamp(arg,0.5,1.5,1); layout()
    elseif cmd=='reset' then FB.db.castBarX=0; FB.db.castBarY=160; FB.db.castBarScale=1; layout()
    else FB:Print('/fbcast test | on | off | lock | unlock | scale 0.5-1.5 | reset') end
    if FB.RefreshSettings then FB:RefreshSettings() end
    FB:UpdateCastBar()
end

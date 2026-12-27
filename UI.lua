local FB=ForeverBuffs
FB.UI={rows={},elapsed=0}
local gold={.91,.78,.42}; local green={.48,.78,.51}; local gray={.65,.67,.70}; local red={.91,.32,.32}
local function text(p,x,y,s,c,size,w)
 local f=p:CreateFontString(nil,'OVERLAY','GameFontHighlight'); f:SetPoint('TOPLEFT',x,-y); f:SetJustifyH('LEFT'); f:SetFont(STANDARD_TEXT_FONT,size or 12,''); f:SetTextColor(unpack(c or gray)); f:SetText(s or ''); if w then f:SetWidth(w); f:SetWordWrap(false) end; return f
end
local function rect(p,r,g,b,a)
 local t=p:CreateTexture(nil,'BACKGROUND'); t:SetAllPoints(); t:SetColorTexture(r,g,b,a); return t
end
local function rounded(p,r,g,b,a,edge)
 local t=p:CreateTexture(nil,'BACKGROUND'); t:SetAllPoints(); t:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\RoundedFill'); t:SetVertexColor(r,g,b,a)
 if edge then local e=p:CreateTexture(nil,'BORDER'); e:SetAllPoints(); e:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\RoundedEdge'); e:SetVertexColor(.30,.29,.25,1) end
 return t
end
local function button(p,x,y,w,s,fn)
 local b=CreateFrame('Button',nil,p); b:SetSize(w,23); b:SetPoint('TOPLEFT',x,-y); b.bg=rect(b,.09,.11,.14,1); b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2'); local f=text(b,0,5,s,gold,12,w); f:SetJustifyH('CENTER'); b.label=f; b:SetScript('OnClick',fn); return b
end
local function line(p,y) local t=p:CreateTexture(nil,'ARTWORK'); t:SetPoint('TOPLEFT',10,-y); t:SetSize(270,1); t:SetColorTexture(.28,.25,.19,1) end
local function icon(p,x,y,key,size)
 local f=CreateFrame('Frame',nil,p); f:SetSize(size,size); f:SetPoint('TOPLEFT',x,-y); f.edge=rect(f,.35,.35,.35,1); local t=f:CreateTexture(nil,'ARTWORK'); t:SetPoint('TOPLEFT',2,-2); t:SetPoint('BOTTOMRIGHT',-2,2); t:SetTexture(FB:GetBuffConfig(key).icon); return f
end
function FB:SaveUIPosition() local p,_,rp,x,y=self.UI.frame:GetPoint(); self.db.position={point=p,relativePoint=rp,x=x,y=y} end
function FB:RestoreUIPosition() local p=self.db.position or {}; local f=self.UI.frame; f:ClearAllPoints(); f:SetPoint(p.point or 'CENTER',UIParent,p.relativePoint or 'CENTER',p.x or 0,p.y or 0) end
function FB:InitializeUISettings() end
function FB:SelectRadarTab(tab) self.UI.visibilityAnimating=false; self.UI.tab=tab; self.db.radarExpanded=true; self.db.uiHidden=false; self:ApplyUISettings() end
function FB:ApplyUISettings()
 local u=self.UI; if not u.frame then return end
 local expanded=self.db.radarExpanded; if not u.scaleAnimating then u.frame:SetScale(self.db.scale or 1) end; if not u.visibilityAnimating then u.frame:SetAlpha(1) end; for _,bg in ipairs(u.backdrops) do bg:SetAlpha(self.db.uiOpacity or .85) end; if not u.visibilityAnimating then u.frame:SetShown(not self.db.uiHidden) end; u.body:SetShown(expanded); u.arrow.label:SetText(expanded and '^' or 'v'); u.frame:SetHeight(expanded and (u.tab=='Settings' and 895 or u.tab=='Community' and (254+math.min(4,#self:GetCommunityDisplayPeers())*38) or u.tab=='News' and (self:IsMOTDDeveloper() and 550 or 334) or 334) or 46)
 for k,p in pairs(u.panels) do p:SetShown(k==u.tab); u.tabs[k].bg:SetColorTexture(.08,.10,.13,1); u.tabs[k].underline:SetShown(k==u.tab) end
 self:UpdateUI()
end
function FB:SetCompactMode(v) self.db.compactMode=v; self.db.radarExpanded=not v; self:ApplyUISettings() end
function FB:ToggleUI() if not self.UI.frame then self:CreateUI() end; self.UI.visibilityAnimating=false; self.db.uiHidden=not self.db.uiHidden; self:ApplyUISettings() end
function FB:ToggleRadarLauncher()
 local u=self.UI; if not u.frame then self:CreateUI() end
 self.db.uiHidden=not self.db.uiHidden
 if not self.db.uiHidden and not u.frame:IsShown() then u.frame:SetAlpha(0); u.frame:Show() end
 u.visibilityAnimating=true; self:ApplyUISettings()
end
function FB:CreateRadarLauncher()
 local u=self.UI; if u.launcher then return end
 local b=CreateFrame('Button','ForeverBuffRadarLauncher',UIParent); u.launcher=b
 b:SetSize(36,36); b:SetFrameStrata('HIGH'); b:SetFrameLevel(50); b:SetClampedToScreen(true); b:SetMovable(true); b:EnableMouse(true); b:RegisterForClicks('LeftButtonUp','RightButtonUp'); b:RegisterForDrag('LeftButton')
 local pos=self.db.launcherPosition
 if type(pos)=='table' and type(pos.x)=='number' and type(pos.y)=='number' then b:SetPoint('CENTER',UIParent,'BOTTOMLEFT',pos.x,pos.y) else b:SetPoint('CENTER',UIParent,'CENTER',-240,80) end
 local glow=b:CreateTexture(nil,'BACKGROUND'); glow:SetPoint('CENTER'); glow:SetSize(48,48); glow:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\LauncherGlow'); u.launcherGlow=glow
 local art=b:CreateTexture(nil,'ARTWORK'); art:SetAllPoints(); art:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\LauncherRadar'); u.launcherArt=art
 local sweep=b:CreateTexture(nil,'OVERLAY'); sweep:SetAllPoints(); sweep:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\LauncherSweep'); u.launcherSweep=sweep
 b:SetScript('OnClick',function(_,key) if u.launcherDragged then u.launcherDragged=false; return end; if key=='RightButton' then u.visibilityAnimating=false; FB:ToggleSettings() else FB:ToggleRadarLauncher() end end)
 b:SetScript('OnMouseDown',function() u.launcherDragged=false end)
 b:SetScript('OnDragStart',function() if not IsShiftKeyDown or not IsShiftKeyDown() then return end; u.launcherDragged=true; b:StartMoving(); if GameTooltip then GameTooltip:Hide() end end)
 b:SetScript('OnDragStop',function() if not u.launcherDragged then return end; b:StopMovingOrSizing(); local x,y=b:GetCenter(); if x and y then FB.db.launcherPosition={x=x,y=y}; b:ClearAllPoints(); b:SetPoint('CENTER',UIParent,'BOTTOMLEFT',x,y) end end)
 b:SetScript('OnEnter',function() u.launcherHover=true; if not GameTooltip then return end; GameTooltip:SetOwner(b,'ANCHOR_RIGHT'); GameTooltip:AddLine('ForeverBuffRadar',1,.82,0); for _,key in ipairs(FB:GetAvailableBuffs()) do local remaining=FB:GetPersonalRemaining(key); GameTooltip:AddLine(FB:GetBuffName(key)..': '..(remaining and remaining>0 and FB:FormatTime(remaining) or 'Inactive'),.8,.8,.8) end; GameTooltip:AddLine('Left-click: Show / hide'); GameTooltip:AddLine('Right-click: Settings'); GameTooltip:AddLine('Shift-drag: Move icon'); GameTooltip:Show() end)
 b:SetScript('OnLeave',function() u.launcherHover=false; if GameTooltip then GameTooltip:Hide() end end)
 b:Show()
end
function FB:ResetRadarLauncher()
 self.db.launcherPosition=nil; self:CreateUI(); self:CreateRadarLauncher(); local b=self.UI.launcher; b:ClearAllPoints(); b:SetPoint('CENTER',UIParent,'CENTER',-240,80); b:Show()
end
function FB:ResetUI() self.UI.visibilityAnimating=false; self.UI.scaleAnimating=false; self.db.position=nil; self.db.scale=1; self.db.uiOpacity=.85; self.db.locked=false; self.db.uiHidden=false; self.db.radarExpanded=false
 self:RestoreUIPosition(); self:ApplyUISettings() end
local function whisperDeveloper()
 local tag='Pecirous#1475'; local ok=false
 if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo and ChatFrame_SendBNetTell then
  ok=pcall(function() for i=1,BNGetNumFriends() do local a=C_BattleNet.GetFriendAccountInfo(i); if a and a.battleTag and a.battleTag:lower()==tag:lower() and a.accountName then ChatFrame_SendBNetTell(a.accountName); return true end end error('not available') end)
 end
 if not ok then FB:Print('Battle.net whisper unavailable. Copy BattleTag: '..tag); local e=FB.UI.tag; e:SetFocus(); e:HighlightText() end
end
function FB:CreateUI()
 local u=self.UI; if u.frame then return end
 local f=CreateFrame('Frame','ForeverBuffRadarUnified',UIParent); u.frame=f; f:SetSize(290,46); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:SetFrameStrata('MEDIUM'); u.backdrops={}; local border=rect(f,.60,.48,.27,1); border:ClearAllPoints(); border:SetPoint('TOPLEFT'); border:SetPoint('TOPRIGHT'); border:SetHeight(1); for _,side in ipairs({'LEFT','RIGHT','BOTTOM'}) do local t=f:CreateTexture(nil,'BACKGROUND'); t:SetColorTexture(.60,.48,.27,1); if side=='BOTTOM' then t:SetPoint('BOTTOMLEFT'); t:SetPoint('BOTTOMRIGHT'); t:SetHeight(1) else t:SetPoint('TOP'..side); t:SetPoint('BOTTOM'..side); t:SetWidth(1) end end
 local h=CreateFrame('Button',nil,f); h:SetPoint('TOPLEFT',1,-1); h:SetSize(288,44); table.insert(u.backdrops,rect(h,.045,.055,.075,1)); h:RegisterForDrag('LeftButton'); h:SetScript('OnDragStart',function() if not FB.db.locked then f:StartMoving() end end); h:SetScript('OnDragStop',function() f:StopMovingOrSizing(); FB:SaveUIPosition() end); h:SetScript('OnClick',function() FB.db.radarExpanded=not FB.db.radarExpanded; FB:ApplyUISettings() end)
 -- Compact header: two personal timers at the existing 290 x 46 size.
 -- Keep the whole header draggable/clickable and retain the dropdown arrow.
 u.header=h
 u.icons={}; u.compactTimers={}
 local buffs=self:GetAvailableBuffs()
 for i,key in ipairs(buffs) do
  local x=8+(i-1)*124
  u.icons[key]=icon(h,x,9,key,26)
  local t={}
  t.name=text(h,x+32,5,self:GetBuffConfig(key).shortName or self:GetBuffName(key),gold,11,91)
  t.value=text(h,x+32,20,'Inactive',gray,16,91)
  u.compactTimers[key]=t
 end
 if #buffs>1 then
  local sep=h:CreateTexture(nil,'ARTWORK'); sep:SetPoint('TOPLEFT',128,-9); sep:SetSize(1,26); sep:SetColorTexture(.47,.39,.23,.64)
 end
 u.arrow=button(h,257,10,26,'v',function() FB.db.radarExpanded=not FB.db.radarExpanded; FB:ApplyUISettings() end)
 local body=CreateFrame('Frame',nil,f); u.body=body; body:SetPoint('TOPLEFT',1,-47); body:SetPoint('BOTTOMRIGHT',-1,1); table.insert(u.backdrops,rect(body,.045,.055,.075,1)); u.panels={}; u.tabs={}; u.tab='Buffs'
 for i,k in ipairs({'Buffs','Community','Settings','News'}) do local tab=k; u.tabs[k]=button(body,8+(i-1)*69,6,66,k,function() FB:SelectRadarTab(tab) end); local t=u.tabs[k]:CreateTexture(nil,'ARTWORK'); t:SetPoint('BOTTOMLEFT',4,0); t:SetPoint('BOTTOMRIGHT',-4,0); t:SetHeight(2); t:SetColorTexture(unpack(gold)); u.tabs[k].underline=t; local p=CreateFrame('Frame',nil,body); p:SetPoint('TOPLEFT',0,-35); p:SetPoint('BOTTOMRIGHT',0,0); u.panels[k]=p end
 local news=u.panels.News
 text(news,10,10,"Developer Announcements",gold,14)
 u.motdHeading=text(news,10,36,"NEWS",green,12,268)
 u.motdMeta=text(news,10,55,"",gray,10,268)
 u.motdText=text(news,10,78,"",gray,12,268); u.motdText:SetWordWrap(true)
 u.motdNetwork=text(news,10,191,"",gray,10,268)
 button(news,10,213,130,'Check for news',function() FB:RequestMOTD() end)
 button(news,148,213,130,'News status',function() FB:ShowMOTDStatus() end)
 local editor=CreateFrame('Frame',nil,news); u.motdEditor=editor
 editor:SetPoint('TOPLEFT',0,-245); editor:SetSize(288,208)
 line(editor,0); text(editor,10,9,'Developer publisher',gold,14)
 local choices={'notice','investigating','fixing','update','resolved'}; local index=1
 local statusButton
 statusButton=button(editor,10,33,268,'Status: NOTICE',function()
  index=index%#choices+1; statusButton.label:SetText('Status: '..choices[index]:upper())
 end)
 local input=CreateFrame('EditBox',nil,editor); input:SetPoint('TOPLEFT',10,-65); input:SetSize(268,64)
 rect(input,.10,.12,.16,1); input:SetFont(STANDARD_TEXT_FONT,12,''); input:SetTextColor(.95,.96,.98); input:SetAutoFocus(false); input:SetMultiLine(true); input:SetMaxLetters(170)
 if input.SetTextInsets then input:SetTextInsets(5,5,4,4) end
 input:SetScript('OnEscapePressed',function(box) box:ClearFocus() end)
 local count=text(editor,10,134,'0 / 170 bytes',gray,10,268)
 input:SetScript('OnTextChanged',function(box) count:SetText(#(box:GetText() or '')..' / 170 bytes (single line)') end)
 button(editor,10,153,130,'Publish news',function() if FB:PublishMOTD(choices[index],input:GetText() or '') then input:ClearFocus() end end)
 button(editor,148,153,130,'Resend',function() FB:ResendMOTD() end)
 button(editor,10,180,268,'Clear announcement',function() FB:PublishMOTD('clear','') end)
 editor:SetShown(FB:IsMOTDDeveloper())
 FB:RefreshMOTD()
 local p=u.panels.Buffs
 for i,key in ipairs(self:GetAvailableBuffs()) do
  local y=8+(i-1)*105; local r={}; u.rows[key]=r
  local card=CreateFrame('Frame',nil,p); card:SetPoint('TOPLEFT',8,-y); card:SetSize(272,98); table.insert(u.backdrops,rounded(card,.10,.13,.17,1,true))
  icon(card,8,8,key,36); text(card,53,7,self:GetBuffConfig(key).shortName or self:GetBuffName(key),gold,14,210)
  r.personal=text(card,53,25,'',{.96,.97,.98},20,210); r.state=text(card,8,77,'',gray,11,255); r.drop=text(card,8,61,'',gray,11,255)
  local bar=CreateFrame('StatusBar',nil,card); bar:SetPoint('TOPLEFT',53,-49); bar:SetSize(210,6); bar:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar'); bar:SetStatusBarColor(.30,.72,.48); bar:SetMinMaxValues(0,1); rect(bar,.16,.20,.24,1); r.bar=bar
 end
 button(p,10,222,88,'Sync Now',function() FB:RequestSync(false); FB:RequestCommunityPresence(); if FB.RequestCommunityHistory then FB:RequestCommunityHistory(false) end; if FB.RequestCommunityConfig then FB:RequestCommunityConfig() end end); button(p,104,222,84,'History',function() FB:ToggleActivityInsights() end); u.lock=button(p,194,222,84,'Lock',function() FB.db.locked=not FB.db.locked; FB:UpdateUI() end)
 p=u.panels.Community; u.peerStatus=text(p,10,8,'',green,12,270); u.coverage=text(p,10,25,'',gold,12,270); u.activity=text(p,10,42,'',gray,11,270); u.versions=text(p,10,59,'',gray,11,270); u.presence=button(p,10,85,130,'Share presence',function() FB.db.communityVisible=not FB.db.communityVisible; FB:RefreshPresence(); FB:UpdateUI() end); u.zone=button(p,148,85,130,'Share zone',function() FB.db.communityShareZone=not FB.db.communityShareZone; FB:UpdateUI() end); u.peerRows={}; u.page=1
 for i=1,4 do local y=132+(i-1)*38; local r={}; u.peerRows[i]=r; r.name=text(p,10,y,'',gold,11,145); r.zone=text(p,10,y+13,'',gray,10,145); r.whisper=button(p,157,y-3,63,'Whisper',function() if r.peer and ChatFrame_OpenChat then ChatFrame_OpenChat('/w '..r.peer.name..' ') end end); r.invite=button(p,225,y-3,53,'Invite',function() if r.peer then local fn=(C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit; if fn then fn(r.peer.name) end end end) end
 u.prev=button(p,10,185,75,'Previous',function() u.page=math.max(1,u.page-1); FB:UpdateUI() end); u.pageText=text(p,115,191,'',gray,11); u.next=button(p,203,185,75,'Next',function() u.page=u.page+1; FB:UpdateUI() end)
 u.empty=text(p,10,132,'No players discovered yet.',gray,12,268); u.diagnostics=button(p,10,90,268,'Community Diagnostics / Test',function() FB:ShowCommunityDiagnostics() end); p=u.panels.Settings; u.checks={}
 local options={{'networkEnabled','Network'},{'communityVisible','Share presence'},{'communityShareZone','Share zone'},{'soundAlerts','Sound alerts'},{'chatAlerts','Chat alerts'},{'screenAlerts','Screen alerts'},{'castBarEnabled','Incoming cast bar'},{'showMinimap','Minimap button'},{'syncEnabled','Auto sync'}}
 local function toggle(x,y,w,label,get,set)
  local b=CreateFrame('Button',nil,p); b:SetSize(w,19); b:SetPoint('TOPLEFT',x,-y)
  text(b,0,3,label,gray,11,w-34)
  local track=CreateFrame('Frame',nil,b); track:SetSize(29,14); track:SetPoint('RIGHT',0,0); local bg=rounded(track,.2,.23,.27,1)
  local knob=track:CreateTexture(nil,'ARTWORK'); knob:SetSize(11,11); knob:SetColorTexture(.94,.94,.94,1)
  local function refresh() local on=get(); bg:SetVertexColor(on and .19 or .25,on and .48 or .27,on and .31 or .30,1); knob:ClearAllPoints(); knob:SetPoint(on and 'RIGHT' or 'LEFT',track,on and 'RIGHT' or 'LEFT',on and -2 or 2,0) end
  b:SetScript('OnClick',function() set(not get()); FB:UpdateUI() end); u.checks[#u.checks+1]=refresh
 end
 for i,opt in ipairs(options) do local key=opt[1]; toggle(10+((i-1)%2)*140,6+math.floor((i-1)/2)*22,130,opt[2],function() return FB.db[key] end,function(v) FB:ApplySetting(key,v); if key=="communityVisible" or key=="communityShareZone" then FB:RefreshPresence() end end) end
 local function adjust(y,key,title,lo,hi)
  text(p,10,y,title,gold,12); local v=text(p,235,y,'',gray,12,43)
  local sl=CreateFrame('Slider',nil,p); sl:SetPoint('TOPLEFT',10,-(y+17)); sl:SetSize(268,12); sl:SetOrientation('HORIZONTAL'); sl:SetMinMaxValues(lo,hi); sl:SetValueStep(.01); if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
  rect(sl,.16,.20,.24,1); sl:SetThumbTexture('Interface\\Buttons\\UI-SliderBar-Button-Horizontal'); sl:GetThumbTexture():SetSize(16,20); sl:SetValue(FB.db[key] or 1)
  sl:SetScript('OnValueChanged',function(_,value)
   if u.refreshingSliders then return end
   value=math.max(lo,math.min(hi,math.floor(value*100+.5)/100))
   FB.db[key]=value; v:SetText(math.floor(value*100+.5)..'%')
   if key=='scale' then u.scaleAnimating=true else for _,bg in ipairs(u.backdrops) do bg:SetAlpha(value) end end
  end)
  return v,sl
 end
 u.scale,u.scaleSlider=adjust(119,'scale','Scale',.6,1.4); u.opacity,u.opacitySlider=adjust(157,'uiOpacity','Backdrop opacity',.3,1)
 line(p,194); text(p,10,201,'Buff notifications',gold,14)
 for i,key in ipairs(self:GetAvailableBuffs()) do local y=222+(i-1)*76; text(p,10,y,self:GetBuffConfig(key).shortName or self:GetBuffName(key),gold,12); toggle(10,y+18,130,'Screen alerts',function() return FB:BuffNotificationEnabled(key,'screen') end,function(v) FB:SetBuffNotification(key,'screen',v) end); toggle(150,y+18,128,'Sound alerts',function() return FB:BuffNotificationEnabled(key,'sound') end,function(v) FB:SetBuffNotification(key,'sound',v) end); if key=='onyxia' then toggle(10,y+38,130,'Cast bar',function() return FB:BuffNotificationEnabled(key,'cast') end,function(v) FB:SetBuffNotification(key,'cast',v) end) end end
 line(p,378); text(p,10,386,'Test Announcements',gold,14)
 for i,key in ipairs(self:GetAvailableBuffs()) do local buffKey=key; local y=408+(i-1)*44; text(p,10,y,self:GetBuffConfig(buffKey).shortName or self:GetBuffName(buffKey),gold,12); local incoming=button(p,10,y+15,130,'Test Incoming',function() FB:TestAlert('incoming',buffKey) end); incoming.bg:SetColorTexture(.28,.10,.10,1); local confirmed=button(p,148,y+15,130,'Test Confirmed',function() FB:TestAlert('confirmed',buffKey) end); confirmed.bg:SetColorTexture(.10,.25,.15,1) end
 button(p,10,512,130,'Test cast bar',function() SlashCmdList.FOREVERBUFFSCAST('test') end); button(p,148,512,130,'Reset appearance',function() FB:ResetUI() end)
 line(p,544); text(p,10,554,'Developer & Feedback',gold,14); text(p,10,576,'Found a bug or have a suggestion?',gray,11); line(p,595); text(p,10,605,'Developer: Pecirous',gold,12)
 local e=CreateFrame('EditBox',nil,p,'InputBoxTemplate'); u.tag=e; e:SetSize(133,24); e:SetPoint('TOPLEFT',14,-626); e:SetAutoFocus(false); e:SetText('Pecirous#1475'); e:SetScript('OnEscapePressed',function(s) s:ClearFocus() end); e:SetScript('OnTextChanged',function(s,user) if user then s:SetText('Pecirous#1475'); s:HighlightText() end end)
 button(p,155,626,123,'Copy BattleTag',function() e:SetFocus(); e:HighlightText(); FB:Print('Press Ctrl+C to copy the BattleTag.') end); local b=button(p,10,658,268,'Whisper Developer',whisperDeveloper); b.bg:SetColorTexture(.35,.11,.08,1); text(p,10,691,'ForeverBuffRadar v'..self.version..' Beta',gray,11,268); text(p,10,714,'Notification presets (click to apply)',gold,12); for i,name in ipairs({'Full','Casual','Farming','Silent','Minimal'}) do local preset=name; button(p,10+((i-1)%3)*90,734+math.floor((i-1)/3)*25,86,name,function() FB:ApplyNotificationPreset(preset); FB:UpdateUI() end) end
 toggle(10,812,268,'Remote alerts everywhere',function() return FB.db.remoteAlertsEverywhere == true end,function(v) FB.db.remoteAlertsEverywhere=v end)
 button(p,10,786,268,'Run Setup Wizard',function() FB:OpenSetupWizard() end)
 self:RestoreUIPosition(); self:CreateRadarLauncher(); self:ApplyUISettings()
end
function FB:UpdateUI()
 local u=self.UI; if not u.frame then return end
 if u.tab=='News' then self:RefreshMOTD() end
 local peers=self:GetCommunityDisplayPeers(); local realCount=#self:GetCommunityPeers(); local connected=self:CanUseNetwork(); local incoming
 for key,r in pairs(u.rows) do
  local state=self:GetLiveState(key); local timer=self:GetDisplayTimer(key); local personal=self:GetPersonalRemaining(key)
  local active=self:HasPersonalBuff(key)
  local coming=state=='incoming' or state=='release'
  local c=gray
  if coming then c=red; incoming=self:GetBuffConfig(key).shortName or self:GetBuffName(key)
  elseif state=='confirmed' or state=='observed' then c=green
  elseif state=='reported' then c=gold end
  local value=personal and personal>0 and self:FormatTime(personal) or active and 'Active' or 'Inactive'
  local compact=u.compactTimers[key]
  -- Never invent a countdown if the client has no known aura duration.
  local tc=personal and personal>0 and (personal<=300 and gold or green) or active and green or gray
  compact.value:SetText(value)
  compact.value:SetTextColor(unpack(tc))
  compact.name:SetTextColor(unpack(coming and red or gold))
  local ec=coming and red or tc; u.icons[key].edge:SetColorTexture(ec[1],ec[2],ec[3],1)
  r.state:SetText(self:GetLiveStateLabel(key)); r.state:SetTextColor(unpack(c))
  r.drop:SetText(timer and timer.lastDrop and ((timer.reported and 'Reported: ' or 'Last drop: ')..self:FormatTime(math.max(0,self:GetCurrentTime()-timer.lastDrop))..' ago') or 'No drop recorded')
  r.bar:SetValue(personal and math.min(1,math.max(0,personal/(self:GetBuffDuration(key) or 1))) or 0)
  r.personal:SetText(value)
 end
 u.launcherIncoming=incoming
 u.lock.label:SetText(self.db.locked and 'Unlock' or 'Lock')
 local stats=self:GetCommunitySummary()
 u.peerStatus:SetText((connected and 'Network active | ' or 'Network offline | ')..realCount..' seen')
 u.peerStatus:SetTextColor(unpack(connected and green or gray))
 u.coverage:SetText(stats.zones..' shared zones | '..stats.hidden..' private'); u.activity:SetText('Last presence received: '..stats.last); u.versions:SetText(stats.newer..' newer | '..stats.older..' older versions seen'); u.presence.label:SetText(self.db.communityVisible and 'Hide presence' or 'Share presence'); u.zone.label:SetText(self.db.communityShareZone and 'Hide zone' or 'Share zone'); local pages=math.max(1,math.ceil(#peers/4)); u.page=math.min(u.page,pages); u.pageText:SetText(u.page..' / '..pages); local y=132+math.min(4,math.max(0,#peers-(u.page-1)*4))*38; u.empty:SetShown(#peers==0); u.prev:SetShown(pages>1); u.next:SetShown(pages>1); u.pageText:SetShown(pages>1); for _,v in ipairs({u.prev,u.next,u.pageText}) do local _,_,_,x=v:GetPoint(); v:ClearAllPoints(); v:SetPoint('TOPLEFT',u.panels.Community,'TOPLEFT',x,-y) end; if self.db.radarExpanded and u.tab=='Community' then u.frame:SetHeight(254+math.min(4,#peers)*38) end
 u.diagnostics:ClearAllPoints(); u.diagnostics:SetPoint('TOPLEFT',u.panels.Community,'TOPLEFT',10,-(y+30))
 for i,r in ipairs(u.peerRows) do local a=peers[(u.page-1)*4+i]; r.peer=a; r.name:SetText(a and (a.name..' v'..a.version) or ''); r.zone:SetText(a and a.zone or ''); r.whisper:SetShown(a~=nil and not a.test); r.invite:SetShown(a~=nil and not a.test) end
 for _,refresh in ipairs(u.checks) do refresh() end; u.refreshingSliders=true; u.scaleSlider:SetValue(self.db.scale or 1); u.opacitySlider:SetValue(self.db.uiOpacity or .85); u.refreshingSliders=false; u.scale:SetText(math.floor((self.db.scale or 1)*100+.5)..'%'); u.opacity:SetText(math.floor((self.db.uiOpacity or .85)*100+.5)..'%')
end
SLASH_FOREVERBUFFSUI1='/fbui'; SlashCmdList.FOREVERBUFFSUI=function(msg) if not FB.initialized then return end; if msg=='icon' then FB:ResetRadarLauncher() elseif msg=='reset' then FB:ResetUI(); FB:ResetRadarLauncher() elseif msg=='full' then FB:SelectRadarTab('Buffs') elseif msg=='compact' then FB:SetCompactMode(true) elseif msg=='lock' or msg=='unlock' then FB.db.locked=msg=='lock'; FB:ApplyUISettings() elseif msg=='show' or msg=='hide' then FB.UI.visibilityAnimating=false; FB.db.uiHidden=msg=='hide'; FB:ApplyUISettings() else FB:ToggleUI() end end
local event=CreateFrame('Frame'); event:RegisterEvent('PLAYER_LOGIN'); event:SetScript('OnEvent',function() if FB.initialized then FB:CreateUI() end end); event:SetScript('OnUpdate',function(_,dt) if not FB.initialized then return end; local u=FB.UI; if u.frame and not u.launcher then FB:CreateRadarLauncher() end; if u.visibilityAnimating and u.frame then
 local target=FB.db.uiHidden and 0 or 1; local alpha=u.frame:GetAlpha(); local nextAlpha=target+(alpha-target)*math.exp(-dt*22)
 if math.abs(nextAlpha-target)<.01 then nextAlpha=target; u.visibilityAnimating=false; if target==0 then u.frame:Hide(); nextAlpha=1 end end
 u.frame:SetAlpha(nextAlpha)
 end
 if u.scaleAnimating and u.frame then
 local f=u.frame; local target=FB.db.scale or 1; local current=f:GetScale(); local nextScale=target+(current-target)*math.exp(-dt*24); if math.abs(nextScale-target)<.0005 then nextScale=target; u.scaleAnimating=false end
 local point,relative,relativePoint,x,y=f:GetPoint(); f:SetScale(nextScale); if point then f:ClearAllPoints(); f:SetPoint(point,relative,relativePoint,(x or 0)*current/nextScale,(y or 0)*current/nextScale) end
 if not u.scaleAnimating then FB:SaveUIPosition() end
 end
 if u.launcherGlow then
 local now=GetTime(); u.launcherScan=(u.launcherScan or 0)+dt
 if u.launcherScan>=.5 then
 u.launcherScan=0; local current={}
 for _,key in ipairs(FB:GetAvailableBuffs()) do local active=FB:HasPersonalBuff(key); current[key]=active and true or false; if u.launcherPersonal and active and not u.launcherPersonal[key] then u.launcherConfirmedUntil=now+5 end end
 u.launcherPersonal=current
 end
 local r,g,b,a=1,.72,.20,.12
 if u.launcherIncoming then a=.45+.25*math.sin(now*6) elseif (u.launcherConfirmedUntil or 0)>now then r,g,b,a=.25,1,.48,.65 end
 if u.launcherHover then a=math.min(1,a+.2) end
 u.launcherGlow:SetVertexColor(r,g,b,1); u.launcherGlow:SetAlpha(a)
 if u.launcherSweep and u.launcherSweep.SetRotation and not u.sweepUnsupported then
 local ok=pcall(u.launcherSweep.SetRotation,u.launcherSweep,now%6*math.pi/3); if not ok then u.sweepUnsupported=true end
 end
 end
FB.UI.elapsed=FB.UI.elapsed+dt; if FB.UI.elapsed>=1 then FB.UI.elapsed=0; FB:UpdateUI() end end)

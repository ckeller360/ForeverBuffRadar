local FB=ForeverBuffs
local gold={.91,.78,.42}; local gray={.75,.77,.80}
local function label(p,x,y,w,size,value,color)
 local t=p:CreateFontString(nil,'OVERLAY','GameFontHighlight'); t:SetPoint('TOPLEFT',x,-y); t:SetWidth(w); t:SetJustifyH('LEFT'); t:SetFont(STANDARD_TEXT_FONT,size,''); t:SetTextColor(unpack(color or gray)); t:SetText(value); return t
end
local function button(p,x,y,w,value,fn)
 local b=CreateFrame('Button',nil,p); b:SetSize(w,27); b:SetPoint('TOPLEFT',x,-y)
 local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.10,.13,.17,1); b.bg=bg
 local edge=b:CreateTexture(nil,'BORDER'); edge:SetPoint('BOTTOMLEFT'); edge:SetPoint('BOTTOMRIGHT'); edge:SetHeight(1); edge:SetColorTexture(.30,.27,.20,1); b.edge=edge
 local t=label(b,10,6,w-20,11,value,gold); t:SetJustifyH('CENTER'); b.caption=t
 b.SetText=function(self,v) self.caption:SetText(v) end
 b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2'); b:SetScript('OnClick',fn); return b
end
function FB:OpenSetupWizard()
 if not self.initialized then return end
 if self.wizard then self.wizard:Hide() end
 local f=self.wizard
 if not f then
  f=CreateFrame('Frame',nil,UIParent); self.wizard=f; f:SetSize(380,390); f:SetPoint('CENTER'); f:SetFrameStrata('DIALOG'); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag('LeftButton'); f:SetScript('OnDragStart',function(s) s:StartMoving() end); f:SetScript('OnDragStop',function(s) s:StopMovingOrSizing() end)
  local bg=f:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.055,.065,.085,.98)
  for _,side in ipairs({'TOP','BOTTOM','LEFT','RIGHT'}) do local t=f:CreateTexture(nil,'BORDER'); t:SetColorTexture(.60,.48,.27,1); if side=='TOP' or side=='BOTTOM' then t:SetPoint(side..'LEFT'); t:SetPoint(side..'RIGHT'); t:SetHeight(1) else t:SetPoint('TOP'..side); t:SetPoint('BOTTOM'..side); t:SetWidth(1) end end
  local emblem=f:CreateTexture(nil,'ARTWORK'); emblem:SetSize(42,42); emblem:SetPoint('TOPLEFT',14,-12); emblem:SetTexture('Interface\\Timer\\'..self.faction..'-Logo')
  local glow=f:CreateTexture(nil,'BORDER'); glow:SetSize(68,68); glow:SetPoint('CENTER',emblem); glow:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\FactionGlow'); if self.faction=='Horde' then glow:SetVertexColor(.8,.12,.18,.45) else glow:SetVertexColor(.15,.35,.9,.45) end
  label(f,66,12,300,18,'ForeverBuffRadar',gold); label(f,66,35,300,11,'First-time setup | Pecirous')
  f.progress=label(f,16,62,348,11,'',gold); f.segments={}
  for i=1,5 do local t=f:CreateTexture(nil,'ARTWORK'); t:SetPoint('TOPLEFT',16+(i-1)*70,-80); t:SetSize(66,4); f.segments[i]=t end
  f.heading=label(f,16,96,348,18,'',gold); f.desc=label(f,16,124,348,12,''); f.options={}
  for i=1,5 do local b=button(f,16,186+(i-1)*30,348,'',function() end); f.options[i]=b end
  f.back=button(f,16,349,78,'Back',function() end); f.skip=button(f,102,349,108,'Skip / Close',function() end); f.next=button(f,246,349,118,'Continue',function() end)
  f.next.bg:SetColorTexture(.30,.23,.10,1)
  f.note=label(f,16,310,348,11,'',gold); f.note:SetJustifyH('CENTER')
  f.radar=f:CreateTexture(nil,'ARTWORK'); f.radar:SetSize(92,92); f.radar:SetPoint('TOP',0,-195); f.radar:SetTexture('Interface\\AddOns\\ForeverBuffRadar\\Media\\Radar'); f.radar:Hide()
 end
 local step=1; local d={realm=self.db.realmMode or 'auto',profile=nil,network=self.db.networkEnabled,presence=self.db.communityVisible,zone=self.db.communityShareZone}
 local function finish(apply)
  local reload=false
  if apply then
   if d.profile then FB:ApplyNotificationPreset(d.profile) end
   FB.db.communityVisible=d.network and d.presence or false; FB.db.communityShareZone=FB.db.communityVisible and d.zone or false
   FB:ApplySetting('networkEnabled',d.network); FB:RefreshPresence(); if d.network then FB:RequestSync(true); FB:RequestCommunityPresence() end
   reload=FB.db.realmMode~=d.realm; FB.db.realmMode=d.realm
  end
  FB.db.wizardComplete=true; f:Hide(); FB:UpdateUI(); if reload then ReloadUI() end
 end
 local render
 local function opt(i,value,fn) local b=f.options[i]; local selected=value:find('^%[Selected%]') or value:find(': On$'); b:SetText(value:gsub('^%[Selected%] ','') ); b.bg:SetColorTexture(selected and .24 or .10,selected and .20 or .13,selected and .10 or .17,1); b.edge:SetColorTexture(selected and .91 or .30,selected and .78 or .27,selected and .42 or .20,1); b:SetScript('OnClick',fn); b:Show() end
 render=function()
  for _,b in ipairs(f.options) do b:Hide() end
  f.note:Hide(); f.radar:Hide(); for i,t in ipairs(f.segments) do if i<=step then t:SetColorTexture(.91,.78,.42,1) else t:SetColorTexture(.20,.23,.27,1) end end; f.progress:SetText('STEP '..step..' OF 5  |  '..({'WELCOME','CHARACTER','NOTIFICATIONS','COMMUNITY','READY'})[step]); f.back:SetEnabled(step>1); f.next:SetText(step==5 and 'Finish' or 'Continue')
  if step==1 then f.heading:SetText('Never miss a world buff.'); f.desc:SetText('Live notifications, community reports and personal buff tracking. Configure your radar in a few quick steps.'); f.note:SetText('LIVE ALERTS  /  PERSONAL TIMERS  /  COMMUNITY'); f.note:Show(); f.radar:Show()
  elseif step==2 then f.heading:SetText('Your character: '..FB.faction); f.desc:SetText('Faction is detected automatically. Choose your realm type. Changing realm scope requires a reload.'); for i,v in ipairs({'auto','pvp','pve'}) do local choice=v; opt(i,(d.realm==choice and '[Selected] ' or '')..choice:upper(),function() d.realm=choice; render() end) end
  elseif step==3 then f.heading:SetText('Notification profile'); f.desc:SetText('Choose a preset, or continue to keep current settings.'); for i,v in ipairs({'Full','Casual','Farming','Silent','Minimal'}) do local choice=v; local details=({Full='All buff alerts',Casual='Dragonslayer alerts and sound',Farming='Dragonslayer visuals, no sound',Silent='All buff visuals, no sound',Minimal='Personal tracking only'})[choice]; opt(i,(d.profile==choice and '[Selected] ' or '')..choice..'  -  '..details,function() d.profile=choice; render() end) end
  elseif step==4 then f.heading:SetText('Community network'); f.desc:SetText('Exchange reports in-game. Presence and zone sharing are optional.'); opt(1,'Network: '..(d.network and 'On' or 'Off'),function() d.network=not d.network; if not d.network then d.presence=false; d.zone=false end; render() end); opt(2,'Share presence: '..(d.presence and 'On' or 'Off'),function() if d.network then d.presence=not d.presence; if not d.presence then d.zone=false end; render() end end); opt(3,'Share zone: '..(d.zone and 'On' or 'Off'),function() if d.network and d.presence then d.zone=not d.zone; render() end end)
  else f.heading:SetText('You are ready!'); f.desc:SetText('Faction: '..FB.faction..' | Realm: '..d.realm:upper()..'\nProfile: '..(d.profile or 'Current settings')..' | Network: '..(d.network and 'On' or 'Off')..'\nPresence: '..(d.presence and 'On' or 'Off')..' | Zone: '..(d.zone and 'On' or 'Off')); opt(1,'Test incoming announcement',function() FB:TestAlert('incoming','onyxia') end); if FB.faction=='Alliance' then opt(2,'Open Alliance configuration',function() FB:OpenCommunitySetup() end) end
  end
 end
 f.back:SetScript('OnClick',function() step=math.max(1,step-1); render() end); f.next:SetScript('OnClick',function() if step==5 then finish(true) else step=step+1; render() end end); f.skip:SetScript('OnClick',function() finish(false) end); render(); f:Show()
end
local event=CreateFrame('Frame'); event:RegisterEvent('PLAYER_LOGIN'); event:SetScript('OnEvent',function() if FB.initialized and not FB.db.wizardComplete then FB:OpenSetupWizard() end end)

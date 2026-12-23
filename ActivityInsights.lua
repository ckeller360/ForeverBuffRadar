local FB = ForeverBuffs
local gold={.91,.78,.42}; local green={.48,.78,.51}; local gray={.65,.67,.70}
-- Community episodes are scoped and deduplicated by CommunityHistory.
-- Aura observations remain separate; remote evidence never confirms a timer.
function FB:GetActivityInsights(key, days, mode, offset, filter)
 local function stamp(fmt,t) return date((mode=="local" and "" or "!")..fmt,t+(mode=="server" and (offset or 0) or 0)) end
 local now=self:GetCurrentTime(); local realm=self:GetRealmIdentity(); local events={}
 local stat={bins={},hourLast={},hourLocal={},hourMulti={},hourReported={},localCount=0,multi=0,remote=0,aura=0,total=0,days=0,observed=0}
 for i=1,24 do stat.bins[i]=0; stat.hourLocal[i]=0; stat.hourMulti[i]=0; stat.hourReported[i]=0 end
 for _,r in ipairs(self:GetCommunityHistoryRows()) do
  local t=r.localObserved and (r.localTimestamp or r.timestamp) or r.timestamp
  if r.buff==key and type(t)=="number" and t<=now and t>=now-days*86400 then
   local count=0
   for _ in pairs(r.reporters or {}) do count=count+1 end
   local kind=r.localObserved and "local" or count>=2 and "multi" or "remote"
   if kind=="local" then stat.localCount=stat.localCount+1 elseif kind=="multi" then stat.multi=stat.multi+1 else stat.remote=stat.remote+1 end
   stat.observed=stat.observed+1
   if filter~="local" and (filter~="strong" or kind~="remote") or kind=="local" then
    events[#events+1]={t=t,kind=kind}
   end
  end
 end
 local auras={}
 for _,r in ipairs(self.db.personalHistory or {}) do
  if r.buff==key and r.faction==self.faction and r.realm==realm and type(r.timestamp)=="number" and r.timestamp<=now and r.timestamp>=now-days*86400 and (r.reason=="gained" or r.reason=="refreshed") then auras[#auras+1]=r.timestamp end
 end
 table.sort(auras); local lastAura
 for _,t in ipairs(auras) do if not lastAura or t-lastAura>60 then stat.aura=stat.aura+1; lastAura=t end end
 table.sort(events,function(a,b) return a.t<b.t end)
 stat.total=#events
 local seen={}
 stat.first=events[1] and events[1].t
 for _,e in ipairs(events) do
  local i=tonumber(stamp("%H",e.t))+1
  stat.bins[i]=stat.bins[i]+1; stat.hourLast[i]=e.t
  local bin=e.kind=="local" and stat.hourLocal or e.kind=="multi" and stat.hourMulti or stat.hourReported
  bin[i]=bin[i]+1
  local day=stamp("%Y-%m-%d",e.t)
  if not seen[day] then seen[day]=true; stat.days=stat.days+1 end
  stat.last=e.t
 end
 local best,n,tie=nil,0,false
 for i,v in ipairs(stat.bins) do if v>n then best,n,tie=i,v,false elseif v==n and v>0 then tie=true end end
 stat.peak,stat.peakCount,stat.tie=best,n,tie
 return stat
end
local function label(p,x,y,w,size,color)
 local f=p:CreateFontString(nil,'OVERLAY','GameFontHighlight'); f:SetPoint('TOPLEFT',x,-y); f:SetWidth(w); f:SetJustifyH('LEFT'); f:SetFont(STANDARD_TEXT_FONT,size,''); f:SetTextColor(unpack(color or gray)); return f
end
local function button(p,x,y,w,name,fn)
 local b=CreateFrame('Button',nil,p); b:SetSize(w,21); b:SetPoint('TOPLEFT',x,-y); local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.12,.14,.18,1); b.bg=bg; b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2'); local t=label(b,0,4,w,11,gold); t:SetJustifyH('CENTER'); t:SetText(name); b.caption=t; b:SetScript('OnClick',fn); return b
end
local function hourText(h)
 return string.format('%d:00 %s', (h%12==0 and 12 or h%12), h<12 and 'AM' or 'PM')
end
local function peakText(s)
 if s.total<5 then return 'Collecting data' end
 if s.tie then
  local periods={}
  for i,v in ipairs(s.bins) do if v==s.peakCount then periods[#periods+1]=hourText(i-1) end end
  return table.concat(periods, ', ',1,math.min(3,#periods))..(#periods>3 and ' +'..(#periods-3)..' more' or '')
 end
 return hourText(s.peak-1)
end
local function timeContext(self, root)
 local mode=root.mode or 'local'
 local offset=0
 if mode=='server' then
  local h,m
  if GetGameTime then h,m=GetGameTime() end
  if type(h)=='number' and type(m)=='number' then
   local now=self:GetCurrentTime()
   local utc=tonumber(date('!%H',now))*60+tonumber(date('!%M',now))
   offset=((h*60+m-utc+720)%1440-720)*60
  else mode='utc' end
 end
 return mode,offset,mode=='local' and 'Local' or mode=='server' and 'Server~' or 'UTC'
end
local function clockText(mode,offset,fmt,t)
 return date((mode=='local' and '' or '!')..fmt,t+(mode=='server' and offset or 0))
end
local function historyFooter(self, label, mode, offset)
 local hist=self.CommunityHistory
 local state=self.db.historySharing==false and "Sharing off"
  or self.db.broadcastEnabled==false and "Receive only"
  or self:CanUseNetwork() and "Network ready" or "Network offline"
 label:SetText(state.." | Packets received: "..hist.received.." | Last: "..(hist.lastReceive and clockText(mode,offset,"%b %d - %I:%M %p",hist.lastReceive) or "none"))
end
local function activeButton(b,active)
 if active then b.bg:SetColorTexture(.35,.28,.13,1) else b.bg:SetColorTexture(.12,.14,.18,1) end
end
local function refreshHourly(self,root,mode,offset,zone)
 local f=root.views.hourly
 for i,b in ipairs({f.dayButton,f.weekButton,f.monthButton}) do activeButton(b,f.days==({1,7,30})[i]) end
 local keys=self:GetAvailableBuffs(); local stats={}; local max=1; local total=0
 for i,key in ipairs(keys) do
  local v=self:GetActivityInsights(key,f.days,mode,offset,root.filter)
  stats[i]=v; total=total+v.total
  for _,n in ipairs(v.bins) do max=math.max(max,n) end
 end
 -- Integer grid marks, even on sparse histories.
 max=math.max(4,math.ceil(max/4)*4)
 f.legend:SetText(keys[2] and (self:GetBuffConfig(keys[2]).shortName or self:GetBuffName(keys[2])) or "")
 f.subtitle:SetText("Hourly episodes | Last "..(f.days==1 and "24 hours" or f.days.." days").." | "..zone)
 local fmt=(mode=="local" and "" or "!").."%b %d - %I:%M %p"
 for i=1,2 do
  local st=stats[i]; local name=keys[i] and (self:GetBuffConfig(keys[i]).shortName or self:GetBuffName(keys[i])) or ""
  for j=1,24 do
   local b=f.bars[i][j]; local v=st and st.bins[j] or 0
   b:SetHeight(math.max(1,100*v/max)); b:SetShown(v>0)
   b.tip=name.." "..hourText(j-1).."-"..hourText(j%24)..": "..v.." episodes"
   if st then
    b.tip=b.tip.."\nLocal: "..st.hourLocal[j].." | Multi: "..st.hourMulti[j].." | Reported: "..st.hourReported[j]
    if st.hourLast[j] then b.tip=b.tip.."\nLast: "..date(fmt,st.hourLast[j]+offset) end
   end
   b.peak:SetShown(st and st.total>=5 and v==st.peakCount and v>0)
  end
  if st then
   f.names[i]:SetText(name); f.counts[i]:SetText(tostring(st.total)); f.dropLabels[i]:SetText(st.total==1 and "Observed episode" or "Observed episodes")
   f.icons[i]:Show(); f.dropLabels[i]:Show(); f.icons[i]:SetTexture(self:GetBuffConfig(keys[i]).icon)
   f.peaks[i]:SetText(name..": "..peakText(st))
   f.details[i]:SetText(string.format("%d observed day(s) | %d personal aura(s)",st.days,st.aura))
   f.sources[i]:SetText(string.format("%d local / %d multi / %d reported",st.localCount,st.multi,st.remote))
   f.cardSources[i]:SetText(string.format("Local %d  |  Multi %d  |  Reported %d",st.localCount,st.multi,st.remote))
   f.last[i]:SetText(st.last and date(fmt,st.last+offset) or "none")
  else
   f.icons[i]:Hide(); f.dropLabels[i]:Hide(); f.names[i]:SetText(""); f.counts[i]:SetText(""); f.peaks[i]:SetText(""); f.details[i]:SetText(""); f.sources[i]:SetText(""); f.cardSources[i]:SetText(""); f.last[i]:SetText("")
  end
 end
 for j=0,4 do f.axes[j+1]:SetText(tostring(max*j/4)) end
 historyFooter(self,f.footer,mode,offset)
 f.note:SetText(total==0 and "Waiting for observations. Remote reports are not confirmed drops." or "Same-faction observations; not server-wide totals or cooldown predictions.")
 for i=1,2 do f.sources[i]:SetShown(f.expanded and stats[i]~=nil); f.details[i]:SetShown(f.expanded and stats[i]~=nil); f.peaks[i]:SetShown(f.expanded and stats[i]~=nil) end
end
local function buildHourly(root)
 local f=CreateFrame('Frame',nil,root); f:SetPoint('TOPLEFT',root,'TOPLEFT',0,-58); f:SetSize(600,528); f.days=1
 f.dayButton=button(f,10,31,78,'24 hours',function() f.days=1; FB:RefreshActivityInsights() end)
 f.weekButton=button(f,92,31,65,'7 days',function() f.days=7; FB:RefreshActivityInsights() end)
 f.monthButton=button(f,161,31,70,'30 days',function() f.days=30; FB:RefreshActivityInsights() end)
 f.subtitle=label(f,16,196,568,12); f.axes={}; f.bars={{},{}}; f.names={}; f.counts={}; f.peaks={}; f.details={}; f.sources={}; f.cardSources={}; f.last={}; f.icons={}; f.dropLabels={}
 for j=0,4 do local line=f:CreateTexture(nil,'ARTWORK'); line:SetPoint('TOPLEFT',30,-(320-j*25)); line:SetSize(552,1); line:SetColorTexture(.19,.21,.25,.65); f.axes[j+1]=label(f,8,314-j*25,22,9) end
 for i=1,2 do local c=i==1 and gold or green; local x=16+(i-1)*288
  local panel=f:CreateTexture(nil,'ARTWORK'); panel:SetPoint('TOPLEFT',x,-60); panel:SetSize(280,122); panel:SetColorTexture(c[1]*.25,c[2]*.25,c[3]*.25,1); local inner=f:CreateTexture(nil,'ARTWORK',nil,1); inner:SetPoint('TOPLEFT',x+1,-61); inner:SetSize(278,120); inner:SetColorTexture(.065,.075,.095,1); local icon=f:CreateTexture(nil,'OVERLAY'); icon:SetPoint('TOPLEFT',x+12,-71); icon:SetSize(28,28); f.icons[i]=icon; label(f,x+12,131,250,10):SetText('Last recorded')
  f.names[i]=label(f,x+48,76,220,14,c); f.counts[i]=label(f,x+12,101,82,24,c); f.last[i]=label(f,x+12,148,250,13)
  f.dropLabels[i]=label(f,x+100,110,165,11); f.dropLabels[i]:SetText('Verified drops'); f.cardSources[i]=label(f,x+12,166,256,10); f.sources[i]=label(f,x,466,280,10); f.details[i]=label(f,x,483,280,10); f.peaks[i]=label(f,x,500,280,10,c)
  for j=1,24 do local b=CreateFrame('Frame',nil,f); b:SetSize(8,1); b:SetPoint('TOPLEFT',30+(j-1)*23+(i-1)*9,-320); b:ClearAllPoints(); b:SetPoint('BOTTOMLEFT',f,'TOPLEFT',30+(j-1)*23+(i-1)*9,-320); local t=b:CreateTexture(nil,'ARTWORK'); t:SetAllPoints(); t:SetColorTexture(c[1],c[2],c[3],1); b.peak=b:CreateTexture(nil,'OVERLAY'); b.peak:SetPoint('TOPLEFT',-1,1); b.peak:SetPoint('TOPRIGHT',1,1); b.peak:SetHeight(2); b.peak:SetColorTexture(1,.82,.35,1); b.peak:Hide(); b:EnableMouse(true); b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText(self.tip or ''); GameTooltip:Show() end); b:SetScript('OnLeave',function() GameTooltip:Hide() end); f.bars[i][j]=b end
 end
 for j=0,23 do local tick=label(f,28+j*23,325,23,9); tick:SetJustifyH('CENTER'); tick:SetText(tostring(j%12==0 and 12 or j%12)); local suffix=label(f,28+j*23,337,23,8); suffix:SetJustifyH('CENTER'); suffix:SetText(j<12 and 'AM' or 'PM') end
 local function swatch(x,c) local t=f:CreateTexture(nil,'ARTWORK'); t:SetPoint('TOPLEFT',x,-358); t:SetSize(10,10); t:SetColorTexture(c[1],c[2],c[3],1) end; swatch(114,gold); swatch(304,green); label(f,130,356,160,12,gold):SetText('Dragonslayer'); f.legend=label(f,320,356,200,12,green); f.legend:SetText('Warchief / Stormwind')
 f.footer=label(f,16,380,568,11); f.note=label(f,16,397,568,10); f.expanded=false
 f.detailButton=button(f,16,425,568,'Detailed statistics',function() f.expanded=not f.expanded; root:SetHeight(f.expanded and 586 or 516); f.detailButton.caption:SetText(f.expanded and 'Hide detailed statistics' or 'Detailed statistics'); FB:RefreshActivityInsights() end)
 return f
end

-- Date views use calendar dates in the same clock mode as the hourly chart,
-- rather than sliding 24-hour windows. The archive itself remains unchanged.
local MAX_DAY_OFFSET=30
local LOG_PAGE=6
local sourceNames={['local']='Local observation',multi='Multi-character',remote='Player report'}
local sourceColors={['local']={.48,.78,.51},multi={.90,.73,.39},remote={.66,.70,.76}}
local function dateKey(mode,offset,t) return clockText(mode,offset,'%Y-%m-%d',t) end
local function bound(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function dayAt(now,mode,offset,daysAgo)
 -- Anchor at noon so ordinary DST shifts do not shift a calendar-day key.
 local noon
 if mode=='local' then
  local d=date('*t',now)
  noon=time({year=d.year,month=d.month,day=d.day,hour=12,min=0,sec=0})
 else
  local shift=mode=='server' and offset or 0
  noon=math.floor((now+shift)/86400)*86400+43200-shift
 end
 return noon-daysAgo*86400
end

function FB:GetHistoryCalendar(mode,offset,filter)
 local grouped={}
 local now=self:GetCurrentTime()
 for _,r in ipairs(self:GetCommunityHistoryRows()) do
  local t=r.localObserved and (r.localTimestamp or r.timestamp) or r.timestamp
  if type(t)=='number' and t<=now and t>=now-30*86400 and self:IsBuffAvailable(r.buff) then
   local direct=0
   for _ in pairs(r.reporters or {}) do direct=direct+1 end
   local kind=r.localObserved and 'local' or direct>=2 and 'multi' or 'remote'
   if kind=='local' or (filter~='local' and (filter~='strong' or kind~='remote')) then
    local key=dateKey(mode,offset,t)
    if not grouped[key] then grouped[key]={} end
    local h=tonumber(clockText(mode,offset,'%H',t))
    local m=tonumber(clockText(mode,offset,'%M',t))
    local sec=tonumber(clockText(mode,offset,'%S',t))
    grouped[key][#grouped[key]+1]={buff=r.buff,t=t,kind=kind,direct=direct,seconds=h*3600+m*60+sec}
   end
  end
 end
 for _,events in pairs(grouped) do
  table.sort(events,function(a,b)
   if a.t==b.t then return a.buff<b.buff end
   return a.t<b.t
  end)
 end
 return grouped
end

function FB:GetHistoryCalendarDay(mode,offset,filter,daysAgo)
 local t=dayAt(self:GetCurrentTime(),mode,offset,bound(math.floor(tonumber(daysAgo) or 0),0,MAX_DAY_OFFSET))
 return self:GetHistoryCalendar(mode,offset,filter)[dateKey(mode,offset,t)] or {},t
end

local function setEnabled(b,enabled)
 if enabled then b:Enable(); b.caption:SetTextColor(unpack(gold))
 else b:Disable(); b.caption:SetTextColor(.37,.39,.43) end
end
local function centered(p,x,y,w,size,c)
 local t=label(p,x,y,w,size,c); t:SetJustifyH('CENTER'); return t
end
local function texture(p,x,y,w,h,color,alpha)
 local t=p:CreateTexture(nil,'ARTWORK'); t:SetPoint('TOPLEFT',x,-y); t:SetSize(w,h); t:SetColorTexture(color[1],color[2],color[3],alpha or 1); return t
end
local function tooltip(frame)
 frame:EnableMouse(true)
 frame:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText(self.tip or ''); GameTooltip:Show() end)
 frame:SetScript('OnLeave',function() GameTooltip:Hide() end)
end
local function buffName(self,key)
 if not key then return '' end
 local cfg=self:GetBuffConfig(key)
 return cfg and (cfg.shortName or self:GetBuffName(key)) or key
end
local function setDay(self,root,day)
 local mode,offset=timeContext(self,root)
 root.dayOffset=bound(math.floor(day),0,MAX_DAY_OFFSET)
 root.selectedDate=root.dayOffset>0 and dateKey(mode,offset,dayAt(self:GetCurrentTime(),mode,offset,root.dayOffset)) or nil
 root.logPage=1
 if root.calendar then root.calendar:Hide() end
end
local function preserveDay(self,root,mode,offset)
 if not root.selectedDate then root.dayOffset=0; return end
 for i=0,MAX_DAY_OFFSET do
  if dateKey(mode,offset,dayAt(self:GetCurrentTime(),mode,offset,i))==root.selectedDate then
   root.dayOffset=i
   return
  end
 end
 root.dayOffset=MAX_DAY_OFFSET
 root.selectedDate=dateKey(mode,offset,dayAt(self:GetCurrentTime(),mode,offset,MAX_DAY_OFFSET))
 root.logPage=1
end

local function dateNavigation(root,p,step)
 p.prev=button(p,10,0,38,'<',function() setDay(FB,root,root.dayOffset+step); FB:RefreshActivityInsights() end)
 p.dateTitle=centered(p,53,3,274,14,gold)
 p.next=button(p,332,0,38,'>',function() setDay(FB,root,root.dayOffset-step); FB:RefreshActivityInsights() end)
 p.today=button(p,378,0,84,'Today',function() setDay(FB,root,0); FB:RefreshActivityInsights() end)
 p.pick=button(p,470,0,120,'Choose date',function()
  local cal=root.calendar
  if cal:IsShown() then cal:Hide(); return end
  local mode,offset=timeContext(FB,root)
  cal.month=clockText(mode,offset,'%Y-%m',dayAt(FB:GetCurrentTime(),mode,offset,root.dayOffset))
  cal:Show(); FB:RefreshActivityInsights()
 end)
end

local function buildDaily(root)
 local p=CreateFrame('Frame',nil,root); p:SetPoint('TOPLEFT',root,'TOPLEFT',0,-88); p:SetSize(600,447)
 dateNavigation(root,p,1)
 p.cards={}; p.lanes={}; p.markers={}
 for i=1,2 do
  local x=10+(i-1)*292; local c=i==1 and gold or green
  texture(p,x,31,288,53,{.08,.10,.13})
  texture(p,x,31,3,53,c)
  local icon=p:CreateTexture(nil,'OVERLAY'); icon:SetPoint('TOPLEFT',x+9,-39); icon:SetSize(20,20)
  p.cards[i]={icon=icon,name=label(p,x+36,39,182,13,c),count=label(p,x+222,36,58,19,c),sources=label(p,x+10,65,273,10)}
  p.cards[i].count:SetJustifyH('RIGHT')
  local y=122+(i-1)*31
  p.lanes[i]=label(p,10,y-5,104,10,c)
  texture(p,114,y,464,1,{.28,.30,.34})
  p.markers[i]={}
  for j=1,48 do
   local marker=CreateFrame('Frame',nil,p)
   marker:SetSize(8,12)
   marker:SetPoint('CENTER',p,'TOPLEFT',114+(j-.5)*464/48,-y)
   marker.dot=marker:CreateTexture(nil,'ARTWORK'); marker.dot:SetAllPoints()
   marker.dot:SetColorTexture(c[1],c[2],c[3],.95)
   tooltip(marker); marker:Hide(); p.markers[i][j]=marker
  end
 end
 label(p,10,95,580,12):SetText('Recorded times (30-minute groups)')
 local ticks={'12 AM','6 AM','12 PM','6 PM','24:00'}
 for i=0,4 do
  local x=114+i*116
  texture(p,x,112,1,50,{.17,.19,.23})
  centered(p,x-20,168,40,9):SetText(ticks[i+1])
 end
 label(p,10,196,240,13,gold):SetText('Drop log')
 p.logCount=label(p,254,199,336,10); p.logCount:SetJustifyH('RIGHT')
 label(p,17,218,132,10):SetText('RECORDED TIME')
 label(p,165,218,236,10):SetText('WORLD BUFF')
 label(p,407,218,168,10):SetText('EVIDENCE')
 p.log={}
 for i=1,LOG_PAGE do
  local y=235+(i-1)*22
  local row=CreateFrame('Frame',nil,p); row:SetPoint('TOPLEFT',10,-y); row:SetSize(580,21)
  texture(row,0,0,580,21,i%2==1 and {.075,.086,.11} or {.055,.064,.085})
  row.t=label(row,7,4,142,11); row.buff=label(row,155,4,238,11); row.kind=label(row,397,4,176,11)
  tooltip(row); row:Hide(); p.log[i]=row
 end
 p.empty=centered(p,10,284,580,12)
 p.pagePrev=button(p,10,372,88,'Previous',function() root.logPage=math.max(1,root.logPage-1); FB:RefreshActivityInsights() end)
 p.pageInfo=centered(p,104,376,392,10)
 p.pageNext=button(p,502,372,88,'Next',function() root.logPage=root.logPage+1; FB:RefreshActivityInsights() end)
 p.footer=label(p,10,408,580,11)
 p.note=label(p,10,426,580,10)
 return p
end

local function tally(events,key)
 local counts={['local']=0,multi=0,remote=0,total=0}
 for _,e in ipairs(events) do
  if not key or e.buff==key then counts[e.kind]=counts[e.kind]+1; counts.total=counts.total+1 end
 end
 return counts
end
local function refreshDaily(self,root,mode,offset,zone,grouped)
 local p=root.views.daily
 local day=dayAt(self:GetCurrentTime(),mode,offset,root.dayOffset)
 local events=grouped[dateKey(mode,offset,day)] or {}
 p.dateTitle:SetText(clockText(mode,offset,'%a, %b %d, %Y',day)..(root.dayOffset==0 and '  - Today' or ''))
 setEnabled(p.prev,root.dayOffset<MAX_DAY_OFFSET); setEnabled(p.next,root.dayOffset>0); setEnabled(p.today,root.dayOffset>0)
 local keys=self:GetAvailableBuffs()
 for i=1,2 do
  local key=keys[i]; local name=buffName(self,key); local c=tally(events,key); local card=p.cards[i]
  card.name:SetText(name); card.count:SetText(key and tostring(c.total) or '')
  card.sources:SetText(key and string.format('Local %d  |  Multi %d  |  Reported %d',c['local'],c.multi,c.remote) or '')
  card.icon:SetShown(key~=nil); if key then card.icon:SetTexture(self:GetBuffConfig(key).icon) end
  p.lanes[i]:SetText(name)
  local bins={}
  for j=1,48 do bins[j]={} end
  for _,e in ipairs(events) do if e.buff==key then
   local j=bound(math.floor(e.seconds/1800)+1,1,48)
   bins[j][#bins[j]+1]=e
  end end
  for j=1,48 do
   local marker=p.markers[i][j]; local bin=bins[j]; local n=#bin
   marker:SetShown(n>0)
   if n>0 then
    marker:SetSize(n==1 and 5 or 8,n==1 and 10 or 15)
    local tip=name..' | '..n..(n==1 and ' episode' or ' episodes')
    for k=1,math.min(5,n) do
     tip=tip..'\n'..clockText(mode,offset,'%I:%M:%S %p',bin[k].t)..'  '..sourceNames[bin[k].kind]
    end
    if n>5 then tip=tip..'\n+'..(n-5)..' more (see drop log)' end
    marker.tip=tip
   end
  end
 end
 p.logCount:SetText(tostring(#events)..(#events==1 and ' episode' or ' episodes')..' | '..zone)
 local pages=math.max(1,math.ceil(#events/LOG_PAGE))
 root.logPage=bound(root.logPage,1,pages)
 for i=1,LOG_PAGE do
  local e=events[(root.logPage-1)*LOG_PAGE+i]; local row=p.log[i]
  row:SetShown(e~=nil)
  if e then
   local t=clockText(mode,offset,'%I:%M:%S %p',e.t)
   row.t:SetText(t); row.buff:SetText(buffName(self,e.buff)); row.kind:SetText(sourceNames[e.kind])
   row.kind:SetTextColor(unpack(sourceColors[e.kind]))
   row.tip=clockText(mode,offset,'%a, %b %d, %Y - %I:%M:%S %p',e.t)..' ('..zone..')\n'..buffName(self,e.buff)..'\n'..sourceNames[e.kind]..'\n'..e.direct..' direct remote character report(s)'
  end
 end
 p.empty:SetText(#events==0 and 'No matching observations recorded for this date.' or '')
 p.pageInfo:SetText('Page '..root.logPage..' / '..pages)
 setEnabled(p.pagePrev,root.logPage>1); setEnabled(p.pageNext,root.logPage<pages)
 historyFooter(self,p.footer,mode,offset)
 p.note:SetText(root.dayOffset==MAX_DAY_OFFSET and 'Oldest date may be partial (rolling 30-day archive).' or 'Recorded observations, not confirmed server-wide totals. Select a date to explore.')
end

local function buildWeekly(root)
 local p=CreateFrame('Frame',nil,root); p:SetPoint('TOPLEFT',root,'TOPLEFT',0,-88); p:SetSize(600,348)
 dateNavigation(root,p,7)
 label(p,10,35,580,12):SetText('Hourly activity by calendar date')
 local ticks={'12 AM','6 AM','12 PM','6 PM'}
 for i=0,3 do label(p,115+i*117,55,65,9):SetText(ticks[i+1]) end
 p.days={}
 for row=1,7 do
  local y=70+(row-1)*27
  local d={label=label(p,10,y+6,101,10),cells={}}
  for h=1,24 do
   local cell=CreateFrame('Button',nil,p); cell:SetPoint('TOPLEFT',115+(h-1)*19.5,-y); cell:SetSize(18,23)
   cell.bg=texture(cell,0,0,18,23,{.10,.12,.15})
   cell.a=texture(cell,1,1,7,21,gold,.12); cell.b=texture(cell,10,1,7,21,green,.12)
   cell:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2')
   tooltip(cell)
   cell:SetScript('OnClick',function(btn)
    if not btn.dayOffset then return end
    setDay(FB,root,btn.dayOffset); root.view='daily'; FB:RefreshActivityInsights()
   end)
   d.cells[h]=cell
  end
  p.days[row]=d
 end
 texture(p,10,267,10,10,gold); p.legendA=label(p,24,265,164,11,gold)
 texture(p,194,267,10,10,green); p.legendB=label(p,208,265,165,11,green)
 p.total=label(p,378,265,212,11); p.total:SetJustifyH('RIGHT')
 label(p,10,286,580,10):SetText('Brighter = more reports. Hover for details; click a cell to open that date.')
 p.footer=label(p,10,309,580,11)
 p.note=label(p,10,327,580,10)
 return p
end

local function refreshWeekly(self,root,mode,offset,zone,grouped)
 local p=root.views.weekly
 local now=self:GetCurrentTime(); local finish=dayAt(now,mode,offset,root.dayOffset)
 local start=dayAt(now,mode,offset,math.min(MAX_DAY_OFFSET,root.dayOffset+6))
 p.dateTitle:SetText(clockText(mode,offset,'%b %d',start)..' - '..clockText(mode,offset,'%b %d, %Y',finish))
 setEnabled(p.prev,root.dayOffset<MAX_DAY_OFFSET); setEnabled(p.next,root.dayOffset>0); setEnabled(p.today,root.dayOffset>0)
 local keys=self:GetAvailableBuffs()
 p.legendA:SetText(buffName(self,keys[1])); p.legendB:SetText(buffName(self,keys[2]))
 local n=0
 for i=1,7 do
  local ago=root.dayOffset+7-i
  local d=p.days[i]; local valid=ago<=MAX_DAY_OFFSET
  local t=dayAt(now,mode,offset,ago)
  local events=valid and (grouped[dateKey(mode,offset,t)] or {}) or {}
  d.label:SetText(valid and (clockText(mode,offset,'%a %b %d',t)..' ('..#events..')') or 'Outside archive')
  n=n+#events
  local bins={}
  for h=1,24 do bins[h]={} end
  for _,e in ipairs(events) do local j=bound(math.floor(e.seconds/3600)+1,1,24); bins[j][#bins[j]+1]=e end
  for h,cell in ipairs(d.cells) do
   local a=tally(bins[h],keys[1]); local b=keys[2] and tally(bins[h],keys[2]) or {total=0,['local']=0,multi=0,remote=0}
   local function intensity(v) return v==0 and .07 or math.min(1,.36+v*.16) end
   cell.a:SetColorTexture(gold[1],gold[2],gold[3],valid and intensity(a.total) or .025)
   cell.b:SetColorTexture(green[1],green[2],green[3],valid and intensity(b.total) or .025)
   cell.dayOffset=valid and ago or nil
   cell.tip=valid and (clockText(mode,offset,'%a, %b %d, %Y',t)..' | '..hourText(h-1)..' ('..zone..')\n'
     ..buffName(self,keys[1])..': '..a.total..' (local '..a['local']..', multi '..a.multi..', reported '..a.remote..')\n'
     ..buffName(self,keys[2])..': '..b.total..' (local '..b['local']..', multi '..b.multi..', reported '..b.remote..')') or 'Outside the 30-day archive'
  end
 end
 p.total:SetText(n..' episodes | '..zone)
 historyFooter(self,p.footer,mode,offset)
 p.note:SetText('Dates use the selected clock. Missing observations do not prove no buff dropped.')
end

local function buildCalendar(root)
 local p=CreateFrame('Frame',nil,root); p:SetSize(354,232); p:SetPoint('TOPLEFT',root,'TOPLEFT',236,-113)
 p:SetFrameStrata('DIALOG'); p:SetFrameLevel((root:GetFrameLevel() or 1)+20); p:EnableMouse(true)
 local edge=p:CreateTexture(nil,'BACKGROUND'); edge:SetAllPoints(); edge:SetColorTexture(.54,.44,.24,1)
 local bg=p:CreateTexture(nil,'BORDER'); bg:SetPoint('TOPLEFT',1,-1); bg:SetPoint('BOTTOMRIGHT',-1,1); bg:SetColorTexture(.052,.065,.085,1)
 p.prev=button(p,8,8,34,'<',function() if p.prevMonth then p.month=p.prevMonth; FB:RefreshActivityInsights() end end)
 p.title=centered(p,46,11,227,14,gold)
 p.next=button(p,276,8,34,'>',function() if p.nextMonth then p.month=p.nextMonth; FB:RefreshActivityInsights() end end)
 button(p,314,8,32,'X',function() p:Hide() end)
 local week={'Sun','Mon','Tue','Wed','Thu','Fri','Sat'}
 for i,w in ipairs(week) do centered(p,8+(i-1)*49,37,44,10):SetText(w) end
 p.cells={}
 for i=1,42 do
  local index=i
  local b=button(p,8+((i-1)%7)*49,53+math.floor((i-1)/7)*25,44,'',function()
   local target=p.cells[index].dayOffset
   if target~=nil then setDay(FB,root,target); FB:RefreshActivityInsights() end
  end)
  p.cells[i]=b
 end
 label(p,8,209,338,10):SetText('Highlighted: selected date. Gray: outside archive.')
 p:Hide()
 return p
end

local function refreshCalendar(self,root,mode,offset)
 local p=root.calendar; if not p or not p:IsShown() then return end
 local now=self:GetCurrentTime(); local months, monthOrder={},{}
 for ago=0,MAX_DAY_OFFSET do
  local t=dayAt(now,mode,offset,ago)
  local month=clockText(mode,offset,'%Y-%m',t)
  if not months[month] then months[month]={title=clockText(mode,offset,'%B %Y',t),days={}}; monthOrder[#monthOrder+1]=month end
  local dd=tonumber(clockText(mode,offset,'%d',t))
  local wd=tonumber(clockText(mode,offset,'%w',t))
  months[month].firstWeekday=(wd-(dd-1))%7
  months[month].days[dd]=ago
 end
 if not months[p.month] then p.month=monthOrder[1] end
 local info=months[p.month]; local idx=1
 for i,k in ipairs(monthOrder) do if k==p.month then idx=i; break end end
 p.prevMonth=monthOrder[idx+1]; p.nextMonth=monthOrder[idx-1]
 p.title:SetText(info.title); setEnabled(p.prev,p.prevMonth~=nil); setEnabled(p.next,p.nextMonth~=nil)
 -- Show day numbers even when unavailable; derive month length without relying
 -- on the client's locale or on local/UTC epoch conversion.
 local year,month=p.month:match('^(%d+)%-(%d+)$'); year,month=tonumber(year),tonumber(month)
 local lengths={31,28,31,30,31,30,31,31,30,31,30,31}
 if year%4==0 and (year%100~=0 or year%400==0) then lengths[2]=29 end
 for i,b in ipairs(p.cells) do
  local dd=i-info.firstWeekday
  local visible=dd>=1 and dd<=lengths[month]
  local ago=visible and info.days[dd] or nil
  b.dayOffset=ago; b:SetShown(visible); b.caption:SetText(visible and tostring(dd) or '')
  setEnabled(b,ago~=nil); activeButton(b,ago~=nil and ago==root.dayOffset)
 end
end

function FB:RefreshActivityInsights()
 local root=self.activityWindow
 if not root or not root:IsShown() then return end
 local mode,offset,zone=timeContext(self,root)
 preserveDay(self,root,mode,offset)
 root.timeButton.caption:SetText(zone)
 root.filterButton.caption:SetText(({all='All reports',strong='Local + multi',['local']='Local only'})[root.filter] or 'All reports')
 root.shareButton.caption:SetText(self.db.historySharing~=false and 'Sharing: on' or 'Sharing: off')
 for view,p in pairs(root.views) do p:SetShown(view==root.view); activeButton(root.tabs[view],view==root.view) end
 if root.view=='hourly' then
  root:SetHeight(root.views.hourly.expanded and 586 or 516)
  refreshHourly(self,root,mode,offset,zone)
 else
  local grouped=self:GetHistoryCalendar(mode,offset,root.filter)
  if root.view=='weekly' then root:SetHeight(446); refreshWeekly(self,root,mode,offset,zone,grouped)
  else root:SetHeight(545); refreshDaily(self,root,mode,offset,zone,grouped) end
 end
 refreshCalendar(self,root,mode,offset)
end

function FB:ToggleActivityInsights()
 if self.activityWindow then
  local f=self.activityWindow
  if f:IsShown() then f.calendar:Hide(); f:Hide() else f:Show(); self:RefreshActivityInsights() end
  return
 end
 local f=CreateFrame('Frame','ForeverBuffRadarActivityInsights',UIParent); self.activityWindow=f
 f:SetSize(600,545); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag('LeftButton')
 local pos=self.db.activityPosition or {}; f:SetPoint(pos.point or 'CENTER',UIParent,pos.relativePoint or 'CENTER',pos.x or 0,pos.y or 0)
 f:SetScript('OnDragStart',function() f:StartMoving() end)
 f:SetScript('OnDragStop',function() f:StopMovingOrSizing(); local p,_,rp,x,y=f:GetPoint(); FB.db.activityPosition={point=p,relativePoint=rp,x=x,y=y} end)
 local edge=f:CreateTexture(nil,'BACKGROUND'); edge:SetAllPoints(); edge:SetColorTexture(.60,.48,.27,1)
 local bg=f:CreateTexture(nil,'BORDER'); bg:SetPoint('TOPLEFT',1,-1); bg:SetPoint('BOTTOMRIGHT',-1,1); bg:SetColorTexture(.045,.055,.075,.98)
 label(f,12,10,510,14,gold):SetText('World Buff History')
 button(f,567,5,23,'X',function() f.calendar:Hide(); f:Hide() end)
 f.view='daily'; f.dayOffset=0; f.logPage=1; f.filter='all'; f.mode=FB.db.activityTimeMode or 'local'
 f.tabs={}
 for i,entry in ipairs({{'daily','Daily timeline'},{'weekly','Weekly heatmap'},{'hourly','Hourly activity'}}) do
  local view=entry[1]
  f.tabs[view]=button(f,10+(i-1)*194,31,192,entry[2],function()
   f.view=view; f.calendar:Hide(); FB:RefreshActivityInsights()
  end)
 end
 f.timeButton=button(f,10,58,100,'Local',function()
  f.mode=({['local']='server',server='utc',utc='local'})[f.mode] or 'local'
  FB.db.activityTimeMode=f.mode; setDay(FB,f,0); FB:RefreshActivityInsights()
 end)
 f.filterButton=button(f,115,58,153,'All reports',function()
  f.filter=({all='strong',strong='local',['local']='all'})[f.filter]
  f.logPage=1; FB:RefreshActivityInsights()
 end)
 f.syncButton=button(f,273,58,153,'Sync history',function() FB:RequestCommunityHistory(false); FB:RefreshActivityInsights() end)
 f.shareButton=button(f,431,58,159,'Sharing: on',function() FB:SetHistorySharing(FB.db.historySharing==false); FB:RefreshActivityInsights() end)
 f.views={hourly=buildHourly(f),daily=buildDaily(f),weekly=buildWeekly(f)}
 f.calendar=buildCalendar(f)
 f.elapsed=0
 f:SetScript('OnUpdate',function(_,dt) f.elapsed=f.elapsed+dt; if f.elapsed>=5 then f.elapsed=0; FB:RefreshActivityInsights() end end)
 self:RefreshActivityInsights()
end

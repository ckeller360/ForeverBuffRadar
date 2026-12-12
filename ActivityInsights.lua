local FB = ForeverBuffs
local gold={.91,.78,.42}; local green={.48,.78,.51}; local gray={.65,.67,.70}
-- UTC is explicit: server timezone is not assumed. Cluster reports within 60 seconds.
function FB:GetActivityInsights(key, days, mode, offset)
 local function stamp(fmt,t) return date((mode=="local" and "" or "!")..fmt,t+(mode=="server" and (offset or 0) or 0)) end
 local now=self:GetCurrentTime(); local realm=self:GetRealmIdentity(); local raw={}
 local function add(list,kind)
  for _,e in ipairs(list or {}) do
   if e.buff==key and e.realm==realm and e.faction==self.faction and type(e.timestamp)=='number' and e.timestamp<=now and e.timestamp>=now-days*86400 and (kind~='aura' or e.reason=='gained' or e.reason=='refreshed') then
    raw[#raw+1]={t=e.timestamp,kind=kind}
   end
  end
 end
 add(self.db.dropHistory,'local'); add(self:GetSyncStorage(),'remote'); add(self.db.personalHistory,'aura')
 table.sort(raw,function(a,b) return a.t<b.t end)
 local events={}; local auraCount=0; local lastAura=nil; local priority={aura=1,remote=2,['local']=3}
 for _,e in ipairs(raw) do
  if e.kind=='aura' then
   if not lastAura or e.t-lastAura>=60 then auraCount=auraCount+1; lastAura=e.t end
  else
  local last=events[#events]
  if last and e.t-last.t<=60 then if priority[e.kind]>priority[last.kind] then last.kind=e.kind end else events[#events+1]=e end
  end
 end
 local s={bins={},week={},total=#events,localCount=0,remote=0,aura=auraCount,days=0}
 for i=1,12 do s.bins[i]=0 end; for i=1,7 do s.week[i]=0 end
 local seen={}; s.first=events[1] and events[1].t; s.coverage=s.first and math.max(1,math.min(days,(now-s.first)/86400)) or nil
 for _,e in ipairs(events) do
  local h=tonumber(stamp('%H',e.t)); local w=tonumber(stamp('%w',e.t))+1
  local i=math.floor(h/2)+1; s.bins[i]=s.bins[i]+1; s.week[w]=s.week[w]+1
  local day=stamp('%Y-%m-%d',e.t); if not seen[day] then seen[day]=true; s.days=s.days+1 end
  if e.kind=='local' then s.localCount=s.localCount+1 else s[e.kind]=s[e.kind]+1 end
  s.last=e.t
 end
 local function peak(bins) local best,n,tie=nil,0,false; for i,v in ipairs(bins) do if v>n then best,n,tie=i,v,false elseif v==n and v>0 then tie=true end end; return best,n,tie end
 s.peak,s.peakCount,s.tie=peak(s.bins); local weekCount; s.weekPeak,weekCount,s.weekTie=peak(s.week)
 return s
end
local function label(p,x,y,w,size,color)
 local f=p:CreateFontString(nil,'OVERLAY','GameFontHighlight'); f:SetPoint('TOPLEFT',x,-y); f:SetWidth(w); f:SetJustifyH('LEFT'); f:SetFont(STANDARD_TEXT_FONT,size,''); f:SetTextColor(unpack(color or gray)); return f
end
local function button(p,x,y,w,name,fn)
 local b=CreateFrame('Button',nil,p); b:SetSize(w,21); b:SetPoint('TOPLEFT',x,-y); local bg=b:CreateTexture(nil,'BACKGROUND'); bg:SetAllPoints(); bg:SetColorTexture(.12,.14,.18,1); b.bg=bg; b:SetHighlightTexture('Interface\\Buttons\\UI-Listbox-Highlight2'); local t=label(b,0,4,w,11,gold); t:SetJustifyH('CENTER'); t:SetText(name); b.caption=t; b:SetScript('OnClick',fn); return b
end
local function peakText(s)
 if s.total<5 then return 'Collecting data' end
 if s.tie then
  local periods={}
  for i,v in ipairs(s.bins) do if v==s.peakCount then periods[#periods+1]=string.format('%02d-%02d',(i-1)*2,i*2) end end
  return table.concat(periods, ', ',1,math.min(3,#periods))..(#periods>3 and ' +'..(#periods-3)..' more' or '')
 end
 return string.format('%02d:00-%02d:00', (s.peak-1)*2,s.peak*2)
end
function FB:RefreshActivityInsights()
 local f=self.activityWindow; if not f or not f:IsShown() then return end
 local mode=f.mode or 'local'; local offset=0
 if mode=='server' then
  local h,m; if GetGameTime then h,m=GetGameTime() end
  if type(h)=='number' and type(m)=='number' then
   local now=self:GetCurrentTime(); local utc=tonumber(date('!%H',now))*60+tonumber(date('!%M',now)); offset=((h*60+m-utc+720)%1440-720)*60
  else mode='utc' end
 end
 local zone=mode=='local' and 'Local' or mode=='server' and 'Server~' or 'UTC'
 f.timeButton.caption:SetText(zone); for _,b in ipairs({f.dayButton,f.weekButton}) do local active=(b==f.dayButton and f.days==1) or (b==f.weekButton and f.days==7); if active then b.bg:SetColorTexture(.35,.28,.13,1) else b.bg:SetColorTexture(.12,.14,.18,1) end end
 local keys=self:GetAvailableBuffs(); local stats={}; local max=1; local total=0
 for i,key in ipairs(keys) do local s=self:GetActivityInsights(key,f.days,mode,offset); stats[i]=s; total=total+s.total; for _,v in ipairs(s.bins) do max=math.max(max,v) end end
 f.subtitle:SetText((f.days==1 and 'Last 24 hours' or 'Last 7 days')..' | '..zone..' | 2-hour bins')
 for i=1,2 do
  local s=stats[i]; local name=keys[i] and (self:GetBuffConfig(keys[i]).shortName or self:GetBuffName(keys[i])) or ''
  for j=1,12 do local b=f.bars[i][j]; local v=s and s.bins[j] or 0; b:SetHeight(math.max(1,76*v/max)); b:SetShown(v>0); b.tip=name..' '..string.format('%02d:00-%02d:00',(j-1)*2,j*2)..': '..v..' drop reports'; b.peak:SetShown(s and s.total>=5 and v==s.peakCount and v>0) end
  if s then
   f.names[i]:SetText(name); f.peaks[i]:SetText(name..': '..peakText(s));
   local weekday={'Sun','Mon','Tue','Wed','Thu','Fri','Sat'}; local day=f.days==7 and s.days>=3 and s.total>=5 and not s.weekTie and weekday[s.weekPeak] or 'n/a'
   f.details[i]:SetText(string.format('%s/day*: %s | Peak day: %s',name,s.coverage and string.format('%.1f',s.total/s.coverage) or 'n/a',day))
   f.sources[i]:SetText(string.format('%d local / %d remote / %d aura*',s.localCount,s.remote,s.aura))
   f.last[i]:SetText('Last '..name..': '..(s.last and date((mode=='local' and '' or '!')..'%m/%d %H:%M',s.last+offset) or 'none'))
  else f.names[i]:SetText(''); f.peaks[i]:SetText(''); f.details[i]:SetText(''); f.sources[i]:SetText(''); f.last[i]:SetText('') end
 end
 f.axis:SetText(tostring(max)); f.footer:SetText(total..' drops | '..(total<5 and 'Low sample' or total<20 and 'Small sample' or 'Larger sample')..' | Aura excluded')
end
function FB:ToggleActivityInsights()
 if self.activityWindow then local f=self.activityWindow; if f:IsShown() then f:Hide() else f:Show(); self:RefreshActivityInsights() end; return end
 local f=CreateFrame('Frame','ForeverBuffRadarActivityInsights',UIParent); self.activityWindow=f; f:SetSize(320,306); f:SetFrameStrata('DIALOG'); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag('LeftButton'); f.days=1
 local pos=self.db.activityPosition or {}; f:SetPoint(pos.point or 'CENTER',UIParent,pos.relativePoint or 'CENTER',pos.x or 0,pos.y or 0)
 f:SetScript('OnDragStart',function() f:StartMoving() end); f:SetScript('OnDragStop',function() f:StopMovingOrSizing(); local p,_,rp,x,y=f:GetPoint(); FB.db.activityPosition={point=p,relativePoint=rp,x=x,y=y} end)
 local edge=f:CreateTexture(nil,'BACKGROUND'); edge:SetAllPoints(); edge:SetColorTexture(.60,.48,.27,1); local bg=f:CreateTexture(nil,'BORDER'); bg:SetPoint('TOPLEFT',1,-1); bg:SetPoint('BOTTOMRIGHT',-1,1); bg:SetColorTexture(.045,.055,.075,.98)
 label(f,10,10,270,14,gold):SetText('Buff Activity Insights'); button(f,289,5,23,'X',function() f:Hide() end)
 f.dayButton=button(f,10,31,105,'24 hours',function() f.days=1; FB:RefreshActivityInsights() end); f.weekButton=button(f,120,31,105,'7 days',function() f.days=7; FB:RefreshActivityInsights() end)
 f.mode=FB.db.activityTimeMode or 'local'; f.timeButton=button(f,230,31,80,'Local',function() f.mode=({localtime='server', ['local']='server',server='utc',utc='local'})[f.mode] or 'local'; FB.db.activityTimeMode=f.mode; FB:RefreshActivityInsights() end)
 for j=0,4 do local line=f:CreateTexture(nil,'ARTWORK'); line:SetPoint('BOTTOMLEFT',28,151+j*19); line:SetSize(280,1); line:SetColorTexture(.19,.21,.25,.65) end
 f.subtitle=label(f,10,58,300,10); f.axis=label(f,8,77,24,9); f.bars={{},{}}; f.names={}; f.peaks={}; f.details={}; f.sources={}; f.last={}
 for i=1,2 do local c=i==1 and gold or green
  for j=1,12 do local b=CreateFrame('Frame',nil,f); b:SetSize(9,1); b:SetPoint('BOTTOMLEFT',30+(j-1)*23+(i-1)*10,151); local t=b:CreateTexture(nil,'ARTWORK'); t:SetAllPoints(); t:SetColorTexture(c[1],c[2],c[3],1); b.peak=b:CreateTexture(nil,'OVERLAY'); b.peak:SetPoint('TOPLEFT',-1,1); b.peak:SetPoint('TOPRIGHT',1,1); b.peak:SetHeight(2); b.peak:SetColorTexture(1,.82,.35,1); b.peak:Hide(); b:EnableMouse(true); b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText(self.tip or ''); GameTooltip:Show() end); b:SetScript('OnLeave',function() GameTooltip:Hide() end); f.bars[i][j]=b end
  f.names[i]=label(f,10+(i-1)*150,172,150,11,c); f.peaks[i]=label(f,10,201+(i-1)*14,300,11,c); f.details[i]=label(f,10,231+(i-1)*12,300,10); f.sources[i]=label(f,10+(i-1)*150,185,150,9); f.last[i]=label(f,10,255+(i-1)*12,300,10)
 end
 for j=0,3 do label(f,30+j*69,158,60,9):SetText(string.format('%02d:00',j*6)) end
 f.footer=label(f,10,286,300,10); local info=CreateFrame('Frame',nil,f); info:SetPoint('TOPLEFT',8,-282); info:SetSize(304,20); info:EnableMouse(true); info:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText('Activity sample'); GameTooltip:AddLine('Low: fewer than 5 drops; small: 5-19; larger: 20+. Sample size is not server-wide coverage.',1,1,1,true); GameTooltip:AddLine('*Daily rate uses elapsed time since earliest recorded drop in the selected window (minimum one day), not measured online time. Aura observations excluded.',1,1,1,true); GameTooltip:Show() end); info:SetScript('OnLeave',function() GameTooltip:Hide() end); f.elapsed=0; f:SetScript('OnUpdate',function(_,dt) f.elapsed=f.elapsed+dt; if f.elapsed>=5 then f.elapsed=0; FB:RefreshActivityInsights() end end)
 self:RefreshActivityInsights()
end

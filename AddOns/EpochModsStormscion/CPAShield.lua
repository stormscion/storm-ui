local E=EpochModsStormscion
local R=E and E.Resources
if not R then return end
local S={};R.Shield=S;E.ResourceShield=S
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local defaults={enabled=true,displayMode=1,shellThickness=15,stackedReadout=true,attach=1,outside=false,width=28,height=11.25,gap=18,opacity=100,
 segmentStyle='rounded',meterColor={1,192/255,0},textColor={1,.91,.43},textFontSize=16,textOutline='thick',textX=0,textY=0,
 hideText=false,abbreviated=false,flashExpiringShield=true,weakenedSoulVisual=true,shieldDurationVisual=true,weakenedSoulColor={190/255,89/255,68/255}}
if E.Profiles then E.Profiles.RegisterDefaults('resources',{shield=defaults})end
local function migrateWarning(s)
 if not s then return end
 if s.flashExpiringShield==nil and s.flashExpiringText~=nil then s.flashExpiringShield=s.flashExpiringText end
 s.flashExpiringText=nil
end
local function settings()
 local db=E.Settings('resources')
 if not db.shield then
  db.shield={}
  db.shield.enabled=true;db.shield.attach=1;db.shield.outside=false
  db.shield.width=28;db.shield.height=11.25;db.shield.gap=18;db.shield.opacity=100-(tonumber(db.shield.transparency)or 0)
  db.shield.locked=true;db.shield.weakenedSoulVisual=true;db.shield.shieldDurationVisual=true
 end
 local s=db.shield
 migrateWarning(s)
 -- Both retired extension (2) and old shell (3) become the sole merged mode.
 if s.displayMode==3 then s.displayMode=2 end
 s.standalone=nil -- retired with the separate addon; keep visual preferences
 local profile=EpochModsStormscionDB and EpochModsStormscionDB.defaultProfile
 if profile and profile.resources then migrateWarning(profile.resources.shield)end
 if profile and profile.resources and profile.resources.shield then profile.resources.shield.standalone=nil end
 for k,v in pairs(defaults)do if s[k]==nil then s[k]=clone(v)end end
 s.textInherit=db.statusTextInherit~=false
 if not s.amberDefaultsV1 then
  local c=s.meterColor
  if c and math.abs(c[1]-1)<.001 and math.abs(c[2]-.91)<.001 and math.abs(c[3]-.43)<.001 then s.meterColor={1,192/255,0}end
  s.amberDefaultsV1=true
 end
 S.config=s;return s,db
end
S.GetSettings=settings
function S.Suspend()
 local ns=S.engine
 if not ns or ns.suspended or not ns.SetSuspended then return end
 if ns.ResetVisual then ns.ResetVisual()end
 ns.SetSuspended(true)
end
function S.IsActive()return S.engine and S.engine.phase=='loaded'and not S.engine.suspended and not S.error or false end
function S.Apply()
 local cfg,db=settings()
 -- Shared lane geometry needs complete defaults on every class, even though
 -- the priest tracking engine itself must remain unloaded elsewhere.
 if select(2,UnitClass('player'))~='PRIEST'then S.Suspend();S.status='Priest only';return end
 if not db.enabled or not cfg.enabled then S.Suspend();S.status='Disabled';return end
 if R.IsDisplaySuspended()then
  S.Suspend();S.status=R.IsLayoutSuspended()and'Hidden by layout'or'Hidden while dead';return
 end
 local anchor=R.meters[cfg.attach==2 and'mana'or'health']
 if not anchor or not anchor.geometry then return end
 if not E.CreateShieldEngine and InCombatLockdown()then S.pendingLoad=true;return end
 S.pendingLoad=nil
 local ok,err=pcall(function()
  if not S.engine then
   if not E.CreateShieldEngine then LoadAddOn('StormUIShieldRuntime')end
   assert(E.CreateShieldEngine,'Storm UI - Shield Runtime is unavailable')
   S.engine=E.CreateShieldEngine(cfg,function(ns)
    S.engine=ns
    ns.ResourceColor=function()return S.Color()end
    ns.ResourceReadoutColor=function()return R.MeterReadoutColor('shield',S.config)end
   end)
  end
  local ns=S.engine;assert(ns.phase=="loaded",ns.startupError or"Shield initialization failed");local resumed=ns.suspended
  ns.SetSuspended(false)
  if resumed then ns.ResetTracking()end
  ns.externalTimers=R.TimerLanes and R.TimerLanes.enabled or false
  ns.fontPath=E.GetUIFontPath and E.GetUIFontPath()
  local g=anchor.geometry
  local direction=g.offset>=0 and -1 or 1;if cfg.outside then direction=-direction end
  local gap=cfg.gap
  if db.lanes and db.lanes.enabled then
   local c=db.lanes;local l=R.TimerLanes
   local w=l and l.WidthFor and l.WidthFor(c.sharedSource,c.sharedItems,c)
   if not w then w=c.sharedSource==2 and(tonumber(c.castWidth)or 6)or((c.sharedSource==9 or c.sharedSource==10)and(tonumber(c.swingWidth)or 10)or(tonumber(c.width)or 4))end
   gap=math.max(gap,w+2*(tonumber(c.gap)or 6))
   if l and l.ResolveShieldGap then gap=math.max(gap,l.ResolveShieldGap(c,db))end
  end
  local offset=g.offset+direction*((db[cfg.attach==2 and'mana'or'health'].width+cfg.width)/2+gap)
  local count=R.SegmentCount(db.segmentCount)
  if db.segmentCount==0 and cfg.displayMode==1 then
   local meter=S.continuous
   if not meter then meter={visual=ns.pillRoot,root=ns.visualRoot,kind=anchor.kind};S.continuous=meter end
   meter.kind=anchor.kind
   meter.geometry={offset=0,spacing=g.spacing,curvature=g.curvature,mirror=g.mirror,horizontal=g.horizontal}
   meter.continuousPadding=cfg.height*.375
   ns.Continuous=function(fraction)
    R.DrawContinuousMeter(meter,'shield',cfg.width*.91,S.Color(),0,math.min(1,fraction),0,1)
   end
  else
   ns.Continuous=nil
   if S.continuous then R.ClearContinuousMeter(S.continuous,'shield')end
  end
  ns.ApplyVisual(cfg.width,cfg.height*math.min(1,19/(count-1)),g.spacing,g.curvature*g.mirror,g.horizontal,anchor.root,
   g.horizontal and 0 or offset,g.horizontal and -offset or 0,anchor.root:GetScale(),count)
 end)
 if not ok then S.Suspend();S.status='Shield unavailable: '..tostring(err);S.error=tostring(err);E.Print('Shield integration: '..S.status)
 else S.error=nil;S.status=S.engine.label or'Integrated PSV'end
end
function S.Color()
 local cfg=S.config or settings()
 return R.AuraColors and R.AuraColors.Color('shield',cfg.meterColor)or cfg.meterColor
end
function S.RefreshColor()
 if S.IsActive()and S.engine.RefreshColors then S.engine.RefreshColors()end
 if S.IsActive()and S.engine.Continuous and S.continuous.ribbons then
  local stroke=S.continuous.ribbons.shield
  if stroke then S.engine.Continuous(stroke.gate:GetValue())end
 end
 if R.MergedShield and R.MergedShield.RefreshColor then R.MergedShield.RefreshColor()end
end
local originalApply=R.ApplySettings
R.ApplySettings=function(...)
 local ok,message=originalApply(...)
 if ok~=false then S.Apply()end
 return ok,message
end
R.Apply=R.ApplySettings
local originalPreview=R.Preview
R.Preview=function(...)
 local result=originalPreview(...)
 if S.engine and not S.engine.suspended then S.engine.Preview(result==true)end
 return result
end
local oldStatus=R.GetStatus
R.GetStatus=function()return(oldStatus and oldStatus()or'')..' | Shield: '..tostring(S.status or'initializing')end
local schema=E.CPA.schemas.resources
local section={id='shield',title='Power Word: Shield',fields={}}
local function add(key,label,kind,min,max,step,options)
 section.fields[#section.fields+1]={key='shield.'..key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options}
end
add('enabled','Enable shield module')
add('displayMode','Shield layout','select',nil,nil,nil,{'Separate shield curve','Merged: shield shell'})
add('shellThickness','Shell thickness (% of pill height)','range',5,50,1)
section.fields[#section.fields].visibleWhen={key='shield.displayMode',equals=2}
section.fields[#section.fields].tooltip='Gold rim around green HP. At 50%, gold fully covers the protected portion of the pill. Empty HP beneath a shield stays solid gold. Default shell thickness: 15%.'
add('attach','Attach shield to','select',nil,nil,nil,{'Health','Mana'})
add('outside','Place on outer side')
add('gap','Distance from attached meter','range',8,80,1)
add('opacity','Shield opacity (%)','range',0,100,5)
add('width','Segment width','range',8,60,1)
add('height','Segment height','range',3,24,.25)
add('segmentStyle','Segment style','select',nil,nil,nil,{rounded='Rounded pills',chevron='Soft chevrons',curved='Curved rectangles'})
add('meterColor','Shield color','color')
add('weakenedSoulVisual','Show Weakened Soul duration')
add('shieldDurationVisual','Show shield duration')
add('weakenedSoulColor','Weakened Soul color','color')
add('hideText','Hide shield readout')
add('flashExpiringShield','Flash shield below 5 seconds')
add('abbreviated','Abbreviated shield value')
add('textFontSize','Readout font size','range',8,32,1)
add('textOutline','Readout outline','select',nil,nil,nil,{none='None',outline='Outline',thick='Thick outline'})
add('textX','Readout X','range',-100,100,1)
add('textY','Readout Y','range',-100,100,1)
for _,f in ipairs(section.fields)do
 if f.key=='shield.attach'or f.key=='shield.outside'or f.key=='shield.gap'or f.key=='shield.width'or f.key=='shield.height'or f.key=='shield.segmentStyle'or f.key=='shield.textX'or f.key=='shield.textY'or f.key=='shield.textFontSize'or f.key=='shield.textOutline'then
  f.visibleWhen={key='shield.displayMode',equals=1}
 end
end
table.insert(schema.sections,3,section)

-- Five configurable boundaries around the linked resource meters. This chunk
-- is composed after the shield host, and shares Resources' sleeping scheduler.
local E=EpochModsStormscion
local R=E and E.Resources
if not R or not R.LaneAPI then return end
local C=E.CPA
local API=R.LaneAPI
local L={slots={},enabled=false};R.TimerLanes=L
local names={'otherOutside','otherInside','anchorFree','shared','shieldFree'}
L.keys=names
local titles={'Other meter: outer lane','Other meter: inner lane','Attached meter: free lane','Shared gap lane','Shield: free lane'}
local sources={'Off','Cast','Five-second rule','Spirit Tap','Shield duration','Weakened Soul','Custom spell IDs','Priority list','Player swing','Target swing','Combo points','Energy ticker','Mana ticker'}
local powerPriority='33206:buff, 10060:buff, 29166:buff, 14743:buff, 20554:buff, 15271:buff'
local hotPriority='33206:buff, 139:hot, 774:hot, 8936:hot, 33763:hot, 48438:hot, 61295:hot, 51945:hot, 27813:hot, 28880:hot, 55503:hot, 746:hot'
local laneDefaults={version=1,enabled=true,width=4,gap=6,opacity=100,backdropColor={.12,.12,.12},backdropOpacity=50,hotColor={.3,1,.4},emptyBackdrop=false}
local initialSources={2,4,7,5,6}
local auraFilters={'HELPFUL','HARMFUL'}
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
function L.Parse(text)
 local entries,seen,canonical={},{},{}
 for token in tostring(text or''):gmatch('[^,%s;]+')do
  local id,tag=token:match('^(%d+):?(%a*)$');id=tonumber(id)
  if not id or id<1 or id>2147483647 or(tag~=''and tag~='hot'and tag~='buff'and tag~='debuff')then
   return nil,'Use spell IDs, optionally :hot, :buff or :debuff; for example 139:hot, 10060:buff.'
  end
  if not seen[id]then
   entries[#entries+1]={id=id,tag=tag~=''and tag or nil,name=GetSpellInfo(id)}
   canonical[#canonical+1]=tostring(id)..(tag~=''and':'..tag or'');seen[id]=true
  end
 end
 if #entries>40 then return nil,'Use at most 40 spell IDs per lane.'end
 return entries,table.concat(canonical,', ')
end
function L.ParseFlash(text)
 local entries,seen,canonical={},{},{}
 for token in tostring(text or''):gmatch('[^,%s;]+')do
  local id,ratio=token:match('^(%d+):(%d+)$')
  if not id then id=token:match('^(%d+)$')end
  id=tonumber(id);ratio=tonumber(ratio)
  if not id or id<1 or id>2147483647 or(ratio and(ratio<1 or ratio>100))then return nil,'Use spell IDs, optionally ID:remaining-percent; for example 10060:30, 29166, 33206.'end
  if not seen[id]then
   entries[#entries+1]={id=id,ratio=ratio and ratio/100,name=GetSpellInfo(id)};seen[id]=true
   canonical[#canonical+1]=tostring(id)..(ratio and':'..ratio or'')
  end
 end
 if #entries>40 then return nil,'Use at most40 flashing spells.'end
 return entries,table.concat(canonical,', ')
end
function L.FlashSpellNames()
 local c=L.GetSettings and L.GetSettings()
 local entries=L.ParseFlash(c and c.flashIds)or{}
 local labels={};for _,entry in ipairs(entries)do labels[#labels+1]=(entry.name or tostring(entry.id))..(entry.ratio and' ('..math.floor(entry.ratio*100+.5)..'%)'or'')end
 return #labels>0 and table.concat(labels,', ')or'No spells selected'
end
local function settings()
 local db=R.GetSettings();R.Shield.GetSettings();db.lanes=db.lanes or{}
 local c=db.lanes
 if L.RefreshKeys then L.RefreshKeys(c)end
 if c.castWidth==nil then c.castWidth=math.max(3,math.min(20,tonumber(c.legacy and c.legacy.castWidth)or 6))end
 if c.swingWidth==nil then c.swingWidth=10 end
 for key,value in pairs(laneDefaults)do if c[key]==nil then c[key]=clone(value)end end
 c.width=math.max(1,math.min(20,tonumber(c.width)or 4))
 c.castWidth=math.max(3,math.min(20,tonumber(c.castWidth)or 6))
 c.swingWidth=math.max(1,math.min(20,tonumber(c.swingWidth)or 10))
 if c.castColor==nil then local col=db.castColor;c.castColor=col and{col[1],col[2],col[3]}or{1,.7,0}end
 if c.separateChannelColor==nil then c.separateChannelColor=false end
 if c.channelColor==nil then c.channelColor={.25,.8,1}end
 if c.powerColor==nil then c.powerColor=clone(db.manaSpiritColor or{.65,.45,1})end
 if c.debuffColor==nil then c.debuffColor=clone(db.shield.weakenedSoulColor or{190/255,89/255,68/255})end
 if c.fiveSecondColor==nil then c.fiveSecondColor=clone(db.manaRuleColor or{1,.35,.75})end
 if c.swingColor==nil then c.swingColor={1,.15,.15}end
 if c.compact==nil then c.compact=false end
 -- Earlier profiles stored true automatically because timing guides were on by default.
 if not c.timingGuidesOptIn then
  c.timingGuides=false;c.timingGuidesOptIn=true
 elseif c.timingGuides==nil then c.timingGuides=false end
 if c.sealTwistGuide==nil then c.sealTwistGuide=false end
 if c.durationIcons==nil then c.durationIcons=false end
 if c.hideNativeCast==nil then c.hideNativeCast=false end
 if c.iconDisplayMode==nil then c.iconDisplayMode=c.durationIcons and'all'or'off'end
 if c.durationIcons and c.iconDisplayMode=='off'then c.iconDisplayMode='all'
 elseif not c.durationIcons and c.iconDisplayMode~='off'then c.iconDisplayMode='off'end
 if c.timerDisplayMode==nil then c.timerDisplayMode='all'end
 if c.comboStyle==nil then c.comboStyle=1 end
 if c.comboSize==nil then c.comboSize=14 end
 if c.comboCompact==nil then c.comboCompact=false end
 c.comboSpacing=math.max(0,math.min(20,tonumber(c.comboSpacing)or 0))
 if c.hideCatSwing==nil then c.hideCatSwing=true end
 if c.comboColor==nil then c.comboColor={1,.75,.1}end
 if c.comboEmptyColor==nil then c.comboEmptyColor={.15,.15,.15}end
 for i,key in ipairs(names)do
  if c[key..'Source']==nil then c[key..'Source']=initialSources[i]or 1 end
  if c[key..'Ids']==nil then c[key..'Ids']=key=='anchorFree'and'139:hot'or''end
  if c[key..'Custom']==nil then c[key..'Custom']=false end
  if c[key..'Color']==nil then c[key..'Color']={1,.75,0}end
 end
 if not c.priorityBuffsV1 then
  local castKey;for _,key in ipairs(names)do if c[key..'Source']==2 then castKey=key end end
  local custom=castKey and c[castKey..'Custom']or false
  local castColor=castKey and clone(c[castKey..'Color'])or{1,.7,0}
  for _,key in ipairs(names)do if c[key..'Source']==2 then c[key..'Source']=1 end end
  c.otherOutsideSource=7;c.otherOutsideIds=powerPriority;c.otherOutsideCustom=false
  c.otherInsideSource=2;c.otherInsideCustom=custom;c.otherInsideColor=castColor
  c.anchorFreeSource=7;c.anchorFreeIds=hotPriority;c.anchorFreeCustom=false
  c.priorityBuffsV1=true
 end
 if c.flashEnabled==nil then c.flashEnabled=true end
 if c.flashRatio==nil then c.flashRatio=30 end
 if c.flashIds==nil then c.flashIds='10060, 29166, 33206'end
 return c,db
end
L.GetSettings=settings
function L.CurrentWidth(source,c)
 c=c or L.config or settings()
 if source==11 then
  local size=math.max(6,math.min(32,tonumber(c.comboSize)or 14))
  -- Compact spacing changes the five dots, never the single readout.
  return c.comboCompact and c.comboStyle~=3 and size*1.1 or size
 end
 return source==2 and(tonumber(c.castWidth)or 6)or((source==9 or source==10)and(tonumber(c.swingWidth)or 10)or(tonumber(c.width)or 4))
end
-- Reserve all potential sources, while rendering each at its own width.
function L.WidthFor(source,items,c)
 c=c or L.config or settings()
 if source~=8 then return L.CurrentWidth(source,c)end
 local width=0
 for _,item in ipairs(items or{})do
  width=math.max(width,L.CurrentWidth(item.type=='timer'and item.source or 7,c))
 end
 return width>0 and width or c.width
end
function L.ContentOffset(slot,width)
 -- Compacted positions already account for the active timer's width.
 if L.config.compact or not slot.reservedWidth or slot.independentAnchor==slot.key then return slot.offset end
 local side=slot.ownerEdge or(slot.offset<0 and-1 or 1)
 return slot.offset+side*(width-slot.reservedWidth)/2
end
function L.Point(m,t,offset)
 local g=m.geometry
 local x=math.sin(math.pi*t)*16*g.curvature*g.mirror+g.offset+offset
 local y=(t-.5)*((R.SegmentCount(L.db.segmentCount)-1)*g.spacing+2*L.padding)
 if g.horizontal then return y,-x end
 return x,y
end
R.LanePoint=L.Point
local function show(frame,wanted)if frame:IsShown()~=wanted then if wanted then frame:Show()else frame:Hide()end end end
local function hide(slot)
 slot.flashActive=false
 if slot.fill then show(slot.fill.gate,false);show(slot.back.gate,false);show(slot.host,false)end
end
local function make(slot,m)
 if slot.fill then return end
 local host=CreateFrame('Frame',nil,R.VisualParent());slot.host=host;host:EnableMouse(false)
 slot.proxy={root=host,visual=host,kind=m.kind,geometry=m.geometry}
 slot.fill=API.Create(slot.proxy,host,{1,1,1})
 slot.back=API.Create(slot.proxy,host,{1,1,1})
 slot.back.clip:SetFrameLevel(slot.fill.clip:GetFrameLevel()-1)
end
local function recolor(stroke,color,alpha)
 if stroke.laneColorR==color[1]and stroke.laneColorG==color[2]and stroke.laneColorB==color[3]and stroke.laneColorA==alpha then return end
 stroke.laneColorR=color[1];stroke.laneColorG=color[2];stroke.laneColorB=color[3];stroke.laneColorA=alpha
 for _,t in ipairs(stroke.textures)do t:SetVertexColor(color[1],color[2],color[3],alpha)end
end
local function record(target,aura,id,tag,priority)
 target.id=id;target.name=aura.name;target.icon=aura.icon;target.own=aura.own;target.tag=tag;target.priority=priority;target.duration=aura.duration;target.expires=aura.expires
 return target
end
L.FillAuraRecord=record
local auraScratch={}
local function choose(slot,aura,id,harmful)
 local entries=slot.entries
 for priority,e in ipairs(entries)do
  if(id==e.id or aura.name==e.name)and(not slot.selected or priority<slot.selected.priority or(priority==slot.selected.priority and aura.own and not slot.selected.own))then
   slot.selection=slot.selection or{}
   slot.selected=record(slot.selection,aura,id,e.tag or(harmful and'debuff'or'buff'),priority)
   break
  end
 end
end
function L.Scan()
 if R.IsDisplaySuspended()then return end
 local now=GetTime()
 if L.ResetReadoutAuras then L.ResetReadoutAuras()end
 for _,slot in pairs(L.slots)do slot.selected=nil;if slot.source==8 then slot.candidates=slot.candidates or{};for i in pairs(slot.candidates)do slot.candidates[i]=nil end end end
 if not L.enabled then return end
 local palettes=R.AuraColors;if not (palettes and palettes.BeginScan())then palettes=nil end
 if not palettes and not L.readoutAuras and not L.scanLaneAuras then return end
 if E.CountSample then E.CountSample('resourceAuraScans')end
 for _,filter in ipairs(auraFilters)do
  for i=1,40 do
   local name,_,icon,_,kind,duration,expires,caster,_,_,id=UnitAura('player',i,filter)
   if not name then break end
   if palettes then palettes.Observe(name,id,filter,expires,now,kind)end
   local aura=auraScratch;aura.name=name;aura.icon=icon;aura.duration=duration or 0;aura.expires=expires or 0;aura.own=caster=='player'or(caster and UnitIsUnit and UnitIsUnit(caster,'player'))
   if aura.duration<=0 or aura.expires>now then
    if L.readoutAuras then L.ScanReadoutAura(aura,id,filter=='HARMFUL')end
    for _,slot in pairs(L.slots)do
    if slot.source==8 then L.ScanListAura(slot,aura,id,filter=='HARMFUL')
    elseif slot.source==7 then choose(slot,aura,id,filter=='HARMFUL')
    elseif(slot.source==4 and(id==15271 or name==GetSpellInfo(15271)))or(slot.source==6 and(id==6788 or name==GetSpellInfo(6788)))then
     slot.selection=slot.selection or{};slot.selected=record(slot.selection,aura,id,slot.source==6 and'debuff'or'buff')
    elseif slot.source==5 and filter=='HELPFUL'and R.Shield and R.Shield.IsActive()then
     local shield=R.Shield.engine.FindShield()
     if shield and shield.spellId==id then slot.selection=slot.selection or{};slot.selected=record(slot.selection,aura,id,'shield')end
    end
   end end
  end
 end
 if palettes then palettes.EndScan();return true end
end
local function color(slot)
 local c=L.config
 local source=slot.playingSource or slot.source
 if slot.currentItem and slot.currentItem.color then return slot.currentItem.color end
 if c[slot.key..'Custom']then return c[slot.key..'Color']end
 if source==12 or source==13 then return L.PowerTickerColor(source)end
 local tag=slot.selected and slot.selected.tag
 if source==5 then return R.Shield.Color()end
 if source==3 then return c.fiveSecondColor end
 if source==9 or source==10 then return c.swingColor end
 if tag=='hot'then return c.hotColor end
 if tag=='debuff'then return c.debuffColor end
 return c.powerColor
end
local function flash(slot,f,now)
 local selected=slot.selected;local threshold
 if L.config.flashEnabled and selected and selected.duration>0 then
  local enabled=slot.currentItem and slot.currentItem.flash
  if enabled==nil then
   for _,entry in ipairs(L.flashEntries or{})do if selected.id==entry.id or(selected.name and selected.name==entry.name)then enabled=true;break end end
  end
  if enabled then
   threshold=math.max(0,math.min(1,(tonumber(L.config.flashRatio)or 30)/100))
   for _,entry in ipairs(L.flashEntries or{})do if selected.id==entry.id or(selected.name and selected.name==entry.name)then threshold=entry.ratio or threshold;break end end
  end
 end
 slot.flashActive=threshold and f>0 and f<=threshold or false
 local alpha=slot.flashActive and(.65+.35*math.cos(now*math.pi*2/.8))or 1
 if slot.flashAlpha~=alpha then slot.flashAlpha=alpha;slot.fill.clip:SetAlpha(alpha)end
end
function L.Tick(now)
 L.swingAnimating=false
 L.hasIconRing=false
 if not L.enabled or not L.db or not L.db.enabled or R.IsDisplaySuspended()then
  if L.HideReadouts then L.HideReadouts()end
  return false
 end
 -- Swing states are borrowed pooled records, invalidated in place on reset.
 -- They are refreshed below and must never trigger a rescan of player auras.
 for _,slot in pairs(L.slots)do local a=slot.selected
  if a and a.tag~='swing'and type(a.duration)=='number'and a.duration>0 and type(a.expires)=='number'and a.expires<=now then L.Scan();break end
 end
 local timers=E.PlayerTimers
 local alive=timers and timers.ManaTickerWaiting and timers.ManaTickerWaiting(now)or false
 local preview=API.Preview();local playlist=false;local castSlot
 local result=R.CastFX and R.CastFX.result
 local heldSlot=result and result.laneSlot
 local steadyPreview=preview and E.Setup and E.Setup.layoutOverview
 for _,slot in pairs(L.slots)do
  local source=slot.source
  if(source==9 or source==10)and R.Swings then slot.selected=R.Swings.Get(source==9 and'player'or'target',now)end
  if source==11 then slot.selected=R.ComboPoints and R.ComboPoints.Get(now,preview)end
  if source==12 or source==13 then slot.selected=L.GetPowerTicker(source,now,preview)end
  if source==8 then
   playlist=true
   if slot==heldSlot then source=2
   else
    slot.currentItem,slot.selected=L.SelectListItem(slot,now,preview)
    source=slot.currentItem and(slot.currentItem.type=='timer'and slot.currentItem.source or 7)or 1
   end
  else slot.currentItem=nil end
  if L.BarAllowed and not L.BarAllowed(source,slot.currentItem,slot.selected,slot.key)then source=1 end
  slot.playingSource=source
  slot.iconRing=nil
  if source==2 and slot.available and not castSlot then castSlot=slot end
  if slot.fill then
  local visible=slot.available and source~=1 and source~=2
  local ticker=source==12 or source==13
  if ticker and not slot.selected then visible=false end
  if source==3 and not preview and not C.ManaCycleAvailable()then visible=false end
  if(source==5 or source==6)and not R.Shield.IsActive()then visible=false end
  if source==5 and not L.db.shield.shieldDurationVisual then visible=false end
  if source==6 and not L.db.shield.weakenedSoulVisual then visible=false end
  local f=0
  if visible then
   if ticker then f=slot.selected.progress
   elseif preview then f=.65
   elseif source==3 then f=math.max(0,math.min(1,(API.FiveSecondExpiry()-now)/5))
   elseif(source==9 or source==10)and slot.selected then f=math.max(0,math.min(1,1-(slot.selected.expires-now)/slot.selected.duration))
   elseif slot.selected then
    local a=slot.selected
    if a.duration>0 then f=math.max(0,math.min(1,(a.expires-now)/a.duration))else f=1 end
   end
  end
  local shown=visible and(f>0 or ticker or L.config.emptyBackdrop or((source==9 or source==10)and slot.selected~=nil))
  if shown then
   local width=L.CurrentWidth(source,L.config)
   local offset=L.ContentOffset(slot,width)
   if slot.fill.width~=width or slot.fill.laneOffset~=offset then
    for _,stroke in ipairs({slot.fill,slot.back})do
     stroke.width=width;stroke.laneOffset=offset;API.Layout(slot.proxy,stroke,1);stroke.gate:SetReverseFill(false)
    end
   end
   if not steadyPreview and(source==9 or source==10)and slot.selected and slot.selected.duration>0 and slot.selected.expires>now then L.swingAnimating=true end
   local iconRing=L.DurationRingArt and L.DurationRingArt(slot,source,f)
   slot.iconRing=iconRing
   if iconRing then L.hasIconRing=true end
   local bar=L.config[slot.key..'ShowBar']
   if bar==nil then bar=not iconRing end
   show(slot.host,true);if slot.fill.gate:GetValue()~=f then slot.fill.gate:SetValue(f)end;show(slot.fill.gate,bar and source~=11 and f>0)
   if slot.back.gate:GetValue()~=1 then slot.back.gate:SetValue(1)end;show(slot.back.gate,bar and source~=11)
   recolor(slot.fill,color(slot),L.FillOpacity(slot.key))
   flash(slot,steadyPreview and 0 or f,now)
   if not steadyPreview and (ticker or f>0 and(source==3 or(slot.selected and slot.selected.duration>0 and not slot.selected.ready)))then alive=true end
  else hide(slot)end
 end end
 if playlist and not heldSlot then L.RouteListCast(castSlot)end
 if L.readoutCount and L.readoutCount>0 then alive=L.TickReadouts(now,preview,steadyPreview)or alive end
 return alive
end
local function restoreCast(c,db)
 if c.legacy then for k,v in pairs(c.legacy)do db[k]=clone(v)end end
 for _,m in pairs(R.meters)do
  m.castIndependent=false
  m.cast.laneOffset=nil;m.cast.track.laneOffset=nil;m.cast.sparkStroke.laneOffset=nil
  API.LayoutCast(m)
 end
 API.RefreshCast()
end
function L.HasCastOrSwing(source,items)
 if source==2 or source==9 or source==10 then return true end
 if source==8 then
  for _,item in ipairs(items or{})do
   if item.type=='timer'and(item.source==2 or item.source==9 or item.source==10)then return true end
  end
 end
 return false
end
local function placementsFor(c,db,meters,useSettings)
 meters=meters or R.meters
 local cfg=db.shield
 local integrated
 if useSettings then integrated=cfg.enabled else integrated=R.Shield.IsActive()end
 local merged=integrated and db.health.enabled and cfg.displayMode==2
 local separateShield=integrated and not merged
 local attach=merged and 1 or cfg.attach
 local anchor=meters[attach==2 and'mana'or'health']
 local other=meters[attach==2 and'health'or'mana']
 if not anchor or not other or not anchor.geometry or not other.geometry then return end
 local side=anchor.geometry.offset>=0 and -1 or 1;if cfg.outside and not merged then side=-side end
 local function width(key)return L.WidthFor(c[key..'Source'],c[key..'Items'],c)end
 local gap=math.max(cfg.gap,width('shared')+2*c.gap)
 if L.ResolveShieldGap then gap=math.max(gap,L.ResolveShieldGap(c,db))end
 local distance=(db[anchor.kind].width+cfg.width)/2+gap
 local between=side*(db[anchor.kind].width/2+gap/2)
 local otherOut=other.geometry.offset>=0 and 1 or-1
 local free=-side*(db[anchor.kind].width/2+c.gap+width('anchorFree')/2)
 local placements={
  otherOutside={other,otherOut*(db[other.kind].width/2+c.gap+width('otherOutside')/2),true},
  otherInside={other,-otherOut*(db[other.kind].width/2+c.gap+width('otherInside')/2),true},
  anchorFree={anchor,free,true},
  shared={anchor,integrated and between or side*(db[anchor.kind].width/2+c.gap+width('shared')/2),true},
  shieldFree={anchor,side*(distance+cfg.width/2+c.gap+width('shieldFree')/2),not not integrated},
 }
 if merged then
  -- Retain both shield timers and Renew: two compact inner lanes and one
  -- outer lane, without reserving the retired separate shield's width/gap.
  local inner=db.health.width/2+c.gap+width('shared')/2
  placements.shared={anchor,side*inner,true}
  placements.shieldFree={anchor,side*(inner+width('shared')/2+c.gap+width('shieldFree')/2),not not integrated}
 elseif not separateShield and L.HasCastOrSwing(c.shieldFreeSource,c.shieldFreeItems)then
  local offset=placements.shared[2]+side*(width('shared')/2+c.gap+width('shieldFree')/2)
  placements.shieldFree={anchor,offset,true,nil,side,anchor.geometry.offset,anchor.kind}
 end
 local anchorEnabled=db[anchor.kind].enabled~=false
 -- Timer lanes can remain visible beside a hidden segment. Their independent
 -- switches own visibility, including the existing standalone FSR behavior.
 if integrated and not anchorEnabled then
  -- The shield owns two adjacent lanes even with both resource meters off.
  placements.shared[2]=side*(distance-cfg.width/2-c.gap-width('shared')/2)
 end
 local info={center=anchor.geometry.offset+side*distance,gap=gap,merged=merged,separateShield=separateShield}
 if L.ExtendPlacements then L.ExtendPlacements(c,db,meters,placements,anchor,other,info)end
 return placements,anchor,other,info
end
function L.Apply()
 local c,db=settings();L.config=c;L.db=db;L.flashEntries=L.ParseFlash(c.flashIds)or{};L.routeDirty=true
 local was=L.enabled;L.enabled=c.enabled and db.enabled
 if L.ConfigureReadouts then L.ConfigureReadouts(c,L.enabled)end
 if not L.enabled then
  if L.SyncPowerTickers then L.SyncPowerTickers(false)end
  for _,slot in pairs(L.slots)do hide(slot)end
  if was then restoreCast(c,db)end
  API.Enable(false)
  if R.Shield.engine then R.Shield.engine.externalTimers=false;if R.Shield.IsActive()then R.Shield.engine.OnChanged()end end
  if E.RefreshResourceEditor then E.RefreshResourceEditor()end
  return
 end
 if not c.legacy then
  c.legacy={};for _,k in ipairs({'castWidth','castLocation','castSide','castEnabled','castBackgroundOpacity','castColor'})do c.legacy[k]=clone(db[k])end
 end
 API.Enable(true)
 if R.Shield.engine then R.Shield.engine.externalTimers=true;if R.Shield.IsActive()then R.Shield.engine.OnChanged()end end
 local placements,anchor,other,info=placementsFor(c,db)
 if not placements then if L.SyncPowerTickers then L.SyncPowerTickers(false)end;return end
 local cfg=db.shield
 L.padding=math.max(anchor.segmentEndPadding or 0,other.segmentEndPadding or 0,info.merged and 0 or cfg.height*.75/2)
 local active={};for _,key in ipairs(names)do active[key]=true end
 for key,slot in pairs(L.slots)do if not active[key]then hide(slot);slot.source=1;slot.available=false;slot.selected=nil end end
 db.castWidth=c.castWidth;db.castBackgroundOpacity=c.backdropOpacity
 L.scanLaneAuras=false
 local castSlot
 for _,key in ipairs(names)do
  local slot=L.slots[key]or{key=key};L.slots[key]=slot
  slot.source=tonumber(c[key..'Source'])or 1;slot.entries=L.Parse(c[key..'Ids'])or{}
  slot.items=slot.source==8 and L.GetItems(key)or nil;slot.playingSource=nil
  slot.reservedWidth=slot.source==8 and L.WidthFor(slot.source,slot.items,c)or nil
  local p=placements[key];slot.available=p[3];slot.meter=p[1];slot.offset=p[2];slot.owner=p[4];slot.ownerEdge=p[5];slot.ownerCenter=p[6];slot.physicalOwner=p[7];slot.independentAnchor=p[8]
  if slot.available then
   if slot.source>=4 and slot.source<=7 then L.scanLaneAuras=true
   elseif slot.items then
    for _,item in ipairs(slot.items)do
     if item.type=='spell'or item.source and item.source>=4 and item.source<=6 then L.scanLaneAuras=true;break end
    end
   end
  end
  if slot.source==2 and slot.available and not castSlot and(not L.BarAllowed or L.BarAllowed(2,nil,nil,key))then castSlot=slot
  elseif slot.source~=1 and slot.source~=2 and slot.available and(slot.source~=8 or L.ListNeedsFill(slot.items))then
   make(slot,p[1]);local host,proxy=slot.host,slot.proxy
   proxy.kind=p[1].kind;proxy.geometry=p[1].geometry
   host:SetScale(p[1].root:GetScale());host:ClearAllPoints();host:SetPoint('CENTER',p[1].root,'CENTER',0,0)
   host:SetSize(p[1].root:GetWidth(),p[1].root:GetHeight())
   for _,stroke in ipairs({slot.fill,slot.back})do
    stroke.timerKey=key
    stroke.laneOffset=p[2];stroke.width=L.CurrentWidth(slot.source,c);API.Layout(proxy,stroke,1);stroke.gate:SetReverseFill(false);stroke.laneColorR=nil
   end
   local back,opacity=L.Backdrop(key);recolor(slot.back,back,opacity)
  else hide(slot)end
 end
 for _,m in pairs(R.meters)do m.castIndependent=false;m.cast.laneOffset=nil;m.cast.track.laneOffset=nil;m.cast.sparkStroke.laneOffset=nil end
 db.castEnabled=castSlot~=nil
 if castSlot then
  local m=castSlot.meter;db.castLocation=m.kind=='health'and 1 or 2
  m.castIndependent=db[m.kind].enabled==false
  if m.castIndependent then m.castLayer:Show()end
  db.castColor=clone(c[castSlot.key..'Custom']and c[castSlot.key..'Color']or c.castColor);db.castColor[4]=L.FillOpacity(castSlot.key)
  local back,opacity=L.Backdrop(castSlot.key);db.castBackgroundOpacity=opacity*100
  for _,stroke in ipairs({m.cast,m.cast.track,m.cast.sparkStroke})do
   stroke.timerKey=castSlot.key
   stroke.laneOffset=castSlot.offset;stroke.width=c.castWidth;API.Layout(m,stroke,1);stroke.gate:SetReverseFill(false);stroke.laneColorR=nil
  end
  recolor(m.cast.track,back,opacity)
 end
 if L.PlaceReadouts then L.PlaceReadouts()end
 if L.SyncPowerTickers then L.SyncPowerTickers(true)end
 L.Scan();L.Tick(GetTime());API.RefreshCast();API.Wake()
 if E.RefreshResourceEditor then E.RefreshResourceEditor()end
end
local applyShield=R.Shield.Apply
R.Shield.Apply=function(...)applyShield(...);L.Apply()end
local set=R.Set
R.Set=function(path,value,defer)
 local slot=path:match('^lanes%.(%a+)Source$')
 local rawIds=path:match('^lanes%.(%a+)Ids$')
 if(slot and value~=8)or rawIds then
  local c=settings();c[(slot or rawIds)..'Items']=nil
  if rawIds and c[rawIds..'Source']==8 then c[rawIds..'Source']=7 end
 end
 if slot and value==2 then
  local c=settings()
  for _,key in ipairs(names)do if key~=slot and c[key..'Source']==2 then c[key..'Source']=1 end end
 end
 return set(path,value,defer)
end
function L.RefreshAuras()
 if not L.enabled or R.IsDisplaySuspended()then return end
 local colorsScanned=L.Scan()
 L.Tick(GetTime());API.Wake()
 return colorsScanned
end
local schema=E.CPA.schemas.resources
local appearance={id='lane_appearance',title='Timer lanes: shared appearance',fields={}}
local function field(list,key,label,kind,min,max,step,options)
 local f={key='lanes.'..key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options};list[#list+1]=f;return f
end
field(appearance.fields,'enabled','Use configurable timer lanes')
field(appearance.fields,'width','Duration bar width','range',1,20,.5)
field(appearance.fields,'castWidth','Cast bar width','range',3,20,.5)
field(appearance.fields,'swingWidth','Swing bar width','range',1,20,.5)
field(appearance.fields,'gap','Gap from segments','range',2,20,.5)
field(appearance.fields,'durationIcons','Show spell icons below duration bars').tooltip='Small fixed icon below each duration bar, showing its active priority spell. No cooldown swipe or numbers; cast, swing and five-second-rule bars stay unchanged.'
field(appearance.fields,'opacity','All timer fill opacity (%)','range',0,100,5)
field(appearance.fields,'backdropColor','Backdrop color','color')
field(appearance.fields,'backdropOpacity','Backdrop opacity (%)','range',0,100,5)
field(appearance.fields,'castColor','Cast fill color','color')
field(appearance.fields,'swingColor','Swing timer color','color')
field(appearance.fields,'compact','Compact active lanes toward segments')
local timingGuides=field(appearance.fields,'timingGuides','Show cast and swing timing shading')
timingGuides.default=false
timingGuides.tooltip='Shades the final 300 milliseconds on Resources and horizontal bars, including native cast bars.'
local twist=field(appearance.fields,'sealTwistGuide','Seal-twist reference (400 ms)')
twist.visible=function()return select(2,UnitClass('player'))=='PALADIN'end
twist.tooltip='Optional visual reference on the player melee timer. The server timing window is not assumed or changed.'
field(appearance.fields,'fiveSecondColor','Five-second-rule color','color')
field(appearance.fields,'hotColor','Heal-over-time color','color')
field(appearance.fields,'powerColor','Power-up buff color','color')
field(appearance.fields,'debuffColor','Debuff color','color')
field(appearance.fields,'emptyBackdrop','Show empty lane backdrops')
field(appearance.fields,'flashEnabled','Flash selected expiring buffs')
field(appearance.fields,'flashRatio','Flash below remaining duration (%)','range',1,100,1).visibleWhen={key='lanes.flashEnabled',equals=true}
local flashIds=field(appearance.fields,'flashIds','Flashing spells (IDs; optional :percent)','text')
flashIds.maxLetters=1024;flashIds.validate=function(text)local entries,canonical=L.ParseFlash(text);if entries then return canonical else return nil,canonical end end
flashIds.visibleWhen={key='lanes.flashEnabled',equals=true}
flashIds.tooltip='Power Infusion10060, Innervate29166, Pain Suppression33206. Optional per-spell remaining threshold:10060:30,29166:40,33206:50. No entry means no flash.'
local flashNames=field(appearance.fields,'flashNames','Selected flashing spells','readout');flashNames.readout=L.FlashSpellNames
flashNames.visibleWhen={key='lanes.flashEnabled',equals=true}
table.insert(schema.sections,2,appearance)
for i,key in ipairs(names)do
 local section={id='lane_'..key,title='Timer lane: '..titles[i],fields={}}
 field(section.fields,key..'Source','Source','select',nil,nil,nil,sources)
 local ids=field(section.fields,key..'Ids','Priority IDs (first active wins)','text')
 ids.visibleWhen={key='lanes.'..key..'Source',equals=7};ids.maxLetters=1024
 ids.validate=function(text)local entries,canonical=L.Parse(text);if entries then return canonical else return nil,canonical end end
 ids.tooltip='Ordered IDs, for example 139:hot, 10060:buff, 6788:debuff. Optional tags choose shared colors. First active match wins. Spell ranks match by name.'
 field(section.fields,key..'Custom','Override this lane color')
 local custom=field(section.fields,key..'Color','Custom fill color','color');custom.visibleWhen={key='lanes.'..key..'Custom',equals=true}
 table.insert(schema.sections,2+i,section)
end
-- Old placement/width controls would compete with the new shared model.
local retired={manaSpiritColor=true,manaRuleColor=true,['shield.weakenedSoulColor']=true,castColor=true,castEnabled=true,castLocation=true,castSide=true,castWidth=true,castBackgroundOpacity=true,
 manaTimerSide=true,manaRuleWidth=true,manaSpiritWidth=true,manaRuleOpacity=true,manaSpiritOpacity=true,
 ['mana.fiveSecondLine']=true,['mana.spiritTapLine']=true,['health.renewLine']=true,timerLines=true}
for _,section in ipairs(schema.sections)do
 for i=#section.fields,1,-1 do if retired[section.fields[i].key]then table.remove(section.fields,i)end end
end


for i=#schema.sections,1,-1 do if #schema.sections[i].fields==0 then table.remove(schema.sections,i)end end
function R.ResetTimerLanes()
 local c=settings()
 if L.ResetAssignments then return L.ResetAssignments()end
 for i,key in ipairs(names)do c[key..'Source']=({7,2,7,5,6})[i]or 1;c[key..'Ids']=key=='anchorFree'and hotPriority or(key=='otherOutside'and powerPriority or'');c[key..'Custom']=false;c[key..'Items']=nil end
 return R.ApplySettings()
end
schema.actions[#schema.actions+1]={label='Reset timer lane assignments',method='ResetTimerLanes'}

schema.note='Five timer lanes. Attached meter follows Shield > Attach; other means the remaining HP/mana meter. First active spell ID wins.'

-- Read-only geometry for config previews. No synthetic buffs, driver, or
-- changes to the live resource values are needed to inspect a layout.
function L.GetLayout(useSettings)
 local c,db=settings();local meters=R.meters
 if useSettings or not meters.health or not meters.mana then
  meters={}
  local root
  if useSettings and R.SegmentAppearance then
   local scale=(db.parallelScale or 1)*(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()or 1)
   root={GetEffectiveScale=function()return scale end}
  end
  for _,kind in ipairs({'health','mana'})do
   local mirror=db.parallelDirection==1 and-1 or 1;if kind=='mana'then mirror=-mirror end
   local side=kind=='health'and-1 or 1;if db.parallelSwapped then side=-side end
   meters[kind]={kind=kind,root=root,geometry={offset=side*db.parallelDistance/2,curvature=db.parallelCurvature,mirror=mirror,
    spacing=db.parallelSpacing*19/(R.SegmentCount(db.segmentCount)-1),horizontal=db.parallelHorizontal}}
  end
 end
 local p,anchor,other,info=placementsFor(c,db,meters,useSettings)
 local model={left={items={}},right={items={}},horizontal=db.parallelHorizontal,enabled=c.enabled,
  background=c.backdropColor,backgroundOpacity=c.backdropOpacity/100,fillOpacity=c.opacity/100}
 if not p then return model end
 model.shieldPlacement={position=info.center,curve=anchor.geometry.curvature*anchor.geometry.mirror,side=anchor.geometry.offset<0 and'left'or'right',merged=info.merged}
 local count=R.SegmentCount(db.segmentCount)
 local cfg,shieldColor=db.shield,R.Shield.Color()
 model.span=(count-1)*anchor.geometry.spacing
 model.segmentSteps=db.segmentCount==0 and 0 or count-1
 model.padding=math.max(anchor.segmentEndPadding or 0,other.segmentEndPadding or 0,info.merged and 0 or db.shield.height*.75/2)
 local function group(m)return m.geometry.offset<0 and model.left or model.right end
 local function add(item,m)group(m).items[#group(m).items+1]=item end
 local function meter(kind,label,m,width,height,col,enabled,position,texture,opacity)
  local g=m.geometry
  add({kind='meter',key=kind,label=label,enabled=enabled,position=position,width=width,height=height,
   curve=g.curvature*g.mirror,segments=count,continuous=db.segmentCount==0,color=col,texture=texture,opacity=opacity or col[4]or 1},m)
 end
 for _,kind in ipairs({'health','mana'})do
  local m=meters[kind];local s=db[kind]
  local file=db.parallelHorizontal and({'Textures\\SegmentHorizontal.tga','Textures\\SegmentChevronHorizontal.tga','Textures\\SegmentCurvedHorizontal.tga'})[s.style]or({'Segment.tga','Textures\\SegmentChevron.tga','Textures\\SegmentCurved.tga'})[s.style]
  local texture=m.segments and m.segments[1].bar.resourceTexture:GetTexture()or([[Interface\AddOns\EpochModsStormscion\Media\Shield\]]..(file or'Segment.tga'))
  local width,height=s.width,s.height
  if m.root and useSettings then
   width,height,texture=R.SegmentAppearance(m,s,m.geometry.spacing,19/(count-1))
   model.padding=math.max(model.padding,m.segmentEndPadding)
  end
  local label=kind=='health'and(info.merged and'Health + Shield'or'Health')or(R.PowerLabel and R.PowerLabel()or'Mana')
  meter(kind,label,m,width,height,R.ResourceColor and R.ResourceColor(kind,s)or s.color,s.enabled,m.geometry.offset,texture)
  local item=group(m).items[#group(m).items]
  if kind=='health'and info.merged then item.mergeMode=cfg.displayMode;item.shieldColor=shieldColor;item.shieldOpacity=cfg.opacity/100;item.shellThickness=cfg.shellThickness end
 end
 if cfg.enabled and not info.merged then
  local ns=R.Shield.engine;local texture=ns and ns.TestState and ns.TestState().segments[1]:GetTexture()
  if useSettings then
   local style=cfg.segmentStyle=='chevron'and'Chevron'or cfg.segmentStyle=='curved'and'Curved'or''
   local suffix=db.parallelHorizontal and'Horizontal'or''
   local file=style..suffix==''and'Segment.tga'or'Textures\\Segment'..style..suffix..'.tga'
   texture=[[Interface\AddOns\EpochModsStormscion\Media\Shield\]]..file
  end
  meter('shield','Shield',anchor,cfg.width,cfg.height,shieldColor,useSettings or R.Shield.IsActive(),info.center,
   texture or [[Interface\AddOns\EpochModsStormscion\Media\Shield\Segment.tga]],cfg.opacity/100)
 end
 for i,key in ipairs(names)do if p[key][3]and not c[key..'Deleted']then
  local source=tonumber(c[key..'Source'])or 1;local col
  if c[key..'Custom']then col=c[key..'Color']
  elseif source==2 then col=c.castColor
  elseif source==3 then col=c.fiveSecondColor
  elseif source==9 or source==10 then col=c.swingColor
  elseif source==11 then col=c.comboColor
  elseif source==12 or source==13 then col=L.PowerTickerColor(source)
  elseif source==5 then col=cfg.meterColor
  elseif source==6 then col=c.debuffColor
  elseif source==7 then local entries=L.Parse(c[key..'Ids']);local tag=entries and entries[1]and entries[1].tag
   col=tag=='hot'and c.hotColor or(tag=='debuff'and c.debuffColor or c.powerColor)
  else col=c.powerColor end
  local label=sources[source]or'Off';local items
  if source==7 then local entries=L.Parse(c[key..'Ids'])or{};label=entries[1]and((entries[1].name or tostring(entries[1].id))..(#entries>1 and' +'..(#entries-1)or''))or'Custom: no spells'
  elseif source==1 then label='Empty lane'end
  if source==8 then
   items=L.GetItems(key)or{};local first=items[1]
   label=first and(L.ItemName(first)..(#items>1 and' +'..(#items-1)or''))or'Empty priority list'
   if first then col=L.ItemColor(first)end
  end
  local combo=source==11 or(source==8 and items and items[1]and items[1].type=='timer'and items[1].source==11)
  add({kind='lane',key=key,label=label,role=titles[i]or'Timer bar',enabled=source~=1 and c.enabled,segment=p[key][4]or p[key][1].kind,
   combo=combo,comboStyle=c.comboStyle,comboSize=L.CurrentWidth(11,c),comboCompact=c.comboCompact,comboSpacing=c.comboSpacing,
   comboSpan=model.span+2*(p[key][1].segmentEndPadding or model.padding),comboColor=c.comboColor,comboEmptyColor=c.comboEmptyColor,
   source=source,position=p[key][1].geometry.offset+p[key][2],width=L.WidthFor(source,items,c),
   curve=p[key][1].geometry.curvature*p[key][1].geometry.mirror,color=col},p[key][1])
 end end
 for _,side in ipairs({'left','right'})do
  table.sort(model[side].items,function(a,b)if a.position==b.position then return a.key<b.key end;return a.position<b.position end)
 end
 return model
end
local function valid(key)for _,v in ipairs(names)do if v==key then return true end end end
function L.SetLaneEnabled(key,wanted)
 if not valid(key)then return false,'Unknown lane.'end
 local c=settings();local current=c[key..'Source']
 if wanted and current==1 then R.Set('lanes.'..key..'Source',c[key..'DisabledSource']or 7,true)
 elseif not wanted and current~=1 then c[key..'DisabledSource']=current;c[key..'Source']=1 end
 if wanted then
  local cfg=R.Shield.GetSettings()
  if c[key..'Source']==5 then cfg.shieldDurationVisual=true elseif c[key..'Source']==6 then cfg.weakenedSoulVisual=true end
 end
 return R.ApplySettings()
end
function L.SwapAssignments(a,b)
 if not valid(a)or not valid(b)then return false,'Unknown lane.'end
 local c=settings()
 for _,suffix in ipairs({'Source','Ids','Custom','Color','DisabledSource','Items','Opacity','BackdropColor','BackdropOpacity','OocFade','OocOpacity','IconRing','TickerStyle'})do
  local old=c[a..suffix];c[a..suffix]=c[b..suffix];c[b..suffix]=old
 end
 return R.ApplySettings()
end

-- Editable, pooled timer bars. Old five-boundary layouts stay byte-for-byte
-- positioned until a bar is added/moved. Extra bars use the same renderer.
do
local E=EpochModsStormscion;local R=E.Resources;local L=R.TimerLanes
local base={'otherOutside','otherInside','anchorFree','shared','shieldFree'}
local suffixes={'Source','Ids','Custom','Color','DisabledSource','Items','Deleted','Opacity','BackdropColor','BackdropOpacity','OocFade','OocOpacity','Reveal','IconRing','TickerStyle','ShowBar','IconMode','IconSpell','Value','Visibility'}
local EMPTY={}
local labels={health='Health',mana='Power',shield='Shield'}
local function clear(t)for k in pairs(t)do t[k]=nil end end
local function copy(v)if type(v)~='table'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end
function L.RefreshKeys(c)
 local extra=c.extraLanes or EMPTY
 local same=#L.keys==#base+#extra
 if same then for i,d in ipairs(extra)do if type(d)~='table'or L.keys[#base+i]~=d.key then same=false;break end end end
 if same then return end
 clear(L.keys);for _,key in ipairs(base)do L.keys[#L.keys+1]=key end
 local seen={};for _,key in ipairs(base)do seen[key]=true end
 for _,d in ipairs(extra)do
  if type(d)=='table'and type(d.key)=='string'and d.key:match('^%a+$')and labels[d.segment]and not seen[d.key]then
   L.keys[#L.keys+1]=d.key;seen[d.key]=true
  end
 end
end
function L.DisplayMode(kind)
 local c=L.config or L.GetSettings();local mode=c[kind..'DisplayMode']
 if mode=='off'or mode=='essential'or mode=='all'then return mode end
 return(kind=='icon'and not c.durationIcons)and'off'or'all'
end
function L.IsEssential(source,item,aura)
 if source~=1 and source~=7 and source~=8 then return true end
 if item and item.flash~=nil then return item.flash==true end
 local id=item and item.id;local name=item and item.name
 for _,e in ipairs(L.flashEntries or{})do if id==e.id or(name and name==e.name)then return true end end
 for _,e in ipairs(L.flashEntries or{})do if aura and(aura.id==e.id or aura.name==e.name)then return true end end
 return false
end
function L.BarAllowed(source,item,aura,key,preview)
 local horizontal=R.HorizontalTimers
 if horizontal and (horizontal.BlocksResources and horizontal.BlocksResources(source)or horizontal.Replaces(source))then return false end
 if source==9 and R.Swings and R.Swings.PlayerBarHidden and not preview and not API.Preview()and R.Swings.PlayerBarHidden()then return false end
 if key and not preview and not API.Preview()then
  local vis=(L.config or L.GetSettings())[key..'Visibility']
  if vis==2 and not UnitAffectingCombat('player')or vis==3 and UnitAffectingCombat('player')then return false end
 end
 if key and (L.config or L.GetSettings())[key..'Reveal'] and source~=1 then return true end
 local mode=L.DisplayMode('timer');return mode=='all'or(mode=='essential'and L.IsEssential(source,item,aura))
end
function L.IconAllowed(source,item,aura)
 local mode=L.DisplayMode('icon');return mode=='all'or(mode=='essential'and L.IsEssential(source,item,aura))
end
function L.ValueWanted(key,fallback)
 local v=L.config and L.config[key..'Value']
 if v~=nil then return v end
 return fallback
end
local function definition(c,key)
 for _,d in ipairs(c.extraLanes or{})do if d.key==key then return d end end
 return c.placements and c.placements[key]
end
local function valid(key)for _,k in ipairs(L.keys)do if k==key then return true end end end
function L.FillOpacity(key)
 local c=L.config;return((key and c[key..'Opacity'])or c.opacity or 100)/100
end
function L.Backdrop(key)
 local c=L.config;return c[key..'BackdropColor']or c.backdropColor,((c[key..'BackdropOpacity'])or c.backdropOpacity or 50)/100
end
function L.OocFactor(key)
 local c=L.config
 return not L.LanePreview and c[key..'OocFade']and not InCombatLockdown()and(c[key..'OocOpacity']or 50)/100 or 1
end
function R.Shield.OocFactor()
 local cfg=R.Shield.config
 return cfg and cfg.oocFade and not R.LaneAPI.Preview()and not InCombatLockdown()and(cfg.oocOpacity or 50)/100 or 1
end
function L.TickStyle()
 if not L.styleActive then return end
 L.LanePreview=R.LaneAPI.Preview()
 local active=false
 for key,slot in pairs(L.slots)do
  local factor=L.OocFactor(key)
  if L.config[key..'OocFade']then active=true end
  if slot.host and(L.config[key..'OocFade']or slot.styleManaged)then
   if slot.host:GetAlpha()~=factor then slot.host:SetAlpha(factor)end
   slot.styleManaged=not not L.config[key..'OocFade']
  end
 end
 for _,m in pairs(R.meters)do
  local slot=L.routedSlot;local key=slot and slot.meter==m and slot.key
  if not key then for k,s in pairs(L.slots)do if s.available and s.meter==m and s.source==2 then key=k;break end end end
  local factor=key and L.OocFactor(key)or 1
  if m.castLayer and((key and L.config[key..'OocFade'])or m.castStyleManaged)then
   if m.castLayer:GetAlpha()~=factor then m.castLayer:SetAlpha(factor)end
   m.castStyleManaged=key and L.config[key..'OocFade']or false
  end
 end
 local S=R.Shield;local cfg=S.config;local root=S.engine and S.engine.visualRoot
 if cfg and(cfg.oocFade or S.styleManaged)then
  local alpha=(cfg.opacity or 100)/100*S.OocFactor()
  if root and root:GetAlpha()~=alpha then root:SetAlpha(alpha)end
  S.styleManaged=not not cfg.oocFade
 end
 if cfg and cfg.oocFade then active=true end
 L.styleActive=active
end
local function segmentGeometry(segment,db,meters,anchor,info)
 if segment=='shield'then return anchor,info.merged and anchor.geometry.offset or info.center,info.merged and db.health.width or db.shield.width end
 local m=meters[segment];return m,m.geometry.offset,db[segment].width
end
local function widthOf(c,key,db)
 if key=='health'or key=='mana'then return db[key].width end
 if key=='shield'then return db.shield.width end
 return L.WidthFor(c[key..'Source']==1 and(c[key..'DisabledSource']or 7)or c[key..'Source'],c[key..'Items'],c)or 4
end
function L.ResolveShieldGap(c,db)
 local root=db.shield.attach==2 and'mana'or'health'
 local sequence=c.layoutSequences and c.layoutSequences[root]
 if not sequence or db.shield.displayMode==2 and db.health.enabled then return 0 end
 local first,last
 for i,key in ipairs(sequence)do if key==root then first=i elseif key=='shield'then last=i end end
 if not first or not last then return 0 end
 local gap=tonumber(c.gap)or 6;local total=gap
 for i=math.min(first,last)+1,math.max(first,last)-1 do local key=sequence[i]
  if key~='health'and key~='mana'and key~='shield'and not c[key..'Deleted']then total=total+widthOf(c,key,db)+gap end
 end
 return total
end
local function sequenceFlipped(c,root,db,m,info)
 local saved=c.layoutSequences and c.layoutSequences[root]or EMPTY
 local first,last
 for i,key in ipairs(saved)do if key==root then first=i elseif key=='shield'then last=i end end
 local attached=db.shield.attach==2 and'mana'or'health'
 if first and last and root==attached and db.shield.enabled and not info.merged then return(last<first)~=(info.center<m.geometry.offset)end
 local original=c.layoutSequenceSides and c.layoutSequenceSides[root]
 return original and original~=(m.geometry.offset<0 and-1 or 1)or false
end
local function arrangeSequences(c,db,meters,p,anchor,info)
 for root,saved in pairs(c.layoutSequences or EMPTY)do
  local m=meters[root]
  if m and(root=='health'or root=='mana')then
   local shield=anchor==m and info.separateShield
   local anchorKey=not db[root].enabled and shield and'shield'or root
   local anchorCenter=anchorKey=='shield'and info.center or m.geometry.offset
   local available={[anchorKey]=true};local ordered={};local seen={}
   if db[root].enabled then available[root]=true end
   if shield then available.shield=true end
   for _,key in ipairs(L.keys)do if p[key]and p[key][1]==m and p[key][3]and not c[key..'Deleted']then available[key]=true end end
   local flipped=sequenceFlipped(c,root,db,m,info)
   for i=1,#saved do local key=saved[flipped and(#saved-i+1)or i]
    if available[key]and not seen[key]then ordered[#ordered+1]=key;seen[key]=true end
   end
   local missing={};for key in pairs(available)do if not seen[key]then
    local position=key==root and m.geometry.offset or(key=='shield'and info.center or(m.geometry.offset+p[key][2]))
    missing[#missing+1]={key=key,position=position}
   end end
   table.sort(missing,function(a,b)return a.position<b.position end)
   for _,item in ipairs(missing)do
    local at=#ordered+1
    for i,key in ipairs(ordered)do
     local position=key==root and m.geometry.offset or(key=='shield'and info.center or(m.geometry.offset+p[key][2]))
     if item.position<position then at=i;break end
    end
    table.insert(ordered,at,item.key)
   end
   local centerIndex;for i,key in ipairs(ordered)do if key==anchorKey then centerIndex=i;break end end
   local function half(key)return widthOf(c,key,db)/2 end
   for _,direction in ipairs({-1,1})do
    local edge=anchorCenter+direction*half(anchorKey)
    local physical,physicalCenter=anchorKey,anchorCenter
    local i=centerIndex+direction
    while ordered[i]do local key=ordered[i];local w=half(key)
     local center=edge+direction*(c.gap+w)
     if key=='shield'then center=info.center;physical='shield';physicalCenter=center
     else
      local a=p[key];a[2]=center-m.geometry.offset
      -- One physical group per edge keeps stable compaction leases coherent
      -- even when bars belong to the separate Shield segment.
      a[5]=direction;a[6]=physicalCenter;a[7]=physical
     end
     edge=center+direction*w;i=i+direction
    end
   end
  end
 end
end
local function sequenceFor(c,root,group)
 c.layoutSequences=c.layoutSequences or{}
 if not c.layoutSequences[root]then
  local db=L.db or R.GetSettings();local offset=R.meters[root]and R.meters[root].geometry and R.meters[root].geometry.offset
  if not offset then local side=root=='health'and-1 or 1;if db.parallelSwapped then side=-side end;offset=side*db.parallelDistance/2 end
  c.layoutSequenceSides=c.layoutSequenceSides or{};c.layoutSequenceSides[root]=offset<0 and-1 or 1
  local t={};for _,item in ipairs(group)do if not item.controlOnly then t[#t+1]=item.key end end
  local exists=false;for _,key in ipairs(t)do if key==root then exists=true end end
  if not exists then
   local center=offset;local at=#t+1
   for i,key in ipairs(t)do for _,item in ipairs(group)do if item.key==key and item.position>center then at=math.min(at,i)end end end
   table.insert(t,at,root)
  end
  c.layoutSequences[root]=t
 end
 return c.layoutSequences[root]
end
local function ownerRoot(kind,db)
 if kind~='shield'then return kind end
 return(db.health.enabled and db.shield.enabled and db.shield.displayMode==2)and'health'or(db.shield.attach==2 and'mana'or'health')
end
local function rootMeter(root,db)
 if R.meters[root]and R.meters[root].geometry then return R.meters[root]end
 local side=root=='health'and-1 or 1;if db.parallelSwapped then side=-side end
 return{geometry={offset=side*db.parallelDistance/2}}
end
-- A side without a visible segment still owns its saved health/power
-- position. Let an enabled bar occupy that position and make its width the
-- boundary for the other bars.
local function arrangeIndependent(m,c,db,p)
 local ordered={}
 local anchor,anchorDistance,anchorUsable
 local horizontal=R.HorizontalTimers
 for _,key in ipairs(L.keys)do
  local placement=p[key]
  if placement and placement[1]==m and placement[3]then
   ordered[#ordered+1]=key
   local source=c[key..'Source']
   if source~=1 then
    local distance=math.abs(placement[2])
    local first=source==8 and c[key..'Items'] and c[key..'Items'][1]
    local timer=first and(first.type=='timer'and first.source or 7)or source
    local mode=horizontal and horizontal.Placement and horizontal.Placement(timer)
    local usable=(not mode or mode==3)and(source~=8 or first~=nil)
    if not anchor or (usable and not anchorUsable)or(usable==anchorUsable and distance<anchorDistance)then
     anchor,anchorDistance,anchorUsable=key,distance,usable
    end
   end
  end
 end
 if not anchor then return end
 table.sort(ordered,function(a,b)
  if p[a][2]==p[b][2]then return a<b end
  return p[a][2]<p[b][2]
 end)
 local index
 for i,key in ipairs(ordered)do if key==anchor then index=i;break end end
 p[anchor][2],p[anchor][8]=0,anchor
 for _,direction in ipairs({-1,1})do
  local edge=widthOf(c,anchor,db)/2
  for i=index+direction,direction<0 and 1 or #ordered,direction do
   local key=ordered[i];local half=widthOf(c,key,db)/2
   edge=edge+c.gap+half
   local placement=p[key]
   placement[2],placement[5],placement[6],placement[7],placement[8]=direction*edge,direction,m.geometry.offset,m.kind,anchor
   edge=edge+half
  end
 end
end
function L.ExtendPlacements(c,db,meters,p,anchor,other,info)
 -- Ownership matters for limits even on the original, unmodified layout.
 for _,key in ipairs(base)do
  local a=p[key];a[4]=(key=='shieldFree'or(key=='shared'and db[anchor.kind].enabled==false))and'shield'or a[1].kind
  if c[key..'Deleted']then a[3]=false end
 end
 local groups={}
 for _,key in ipairs(L.keys)do
  local d=definition(c,key)
  if d then
   local physical=d.segment
   if d.segment=='shield'then
    if info.merged then physical='health'
    elseif not info.separateShield and L.HasCastOrSwing(c[key..'Source'],c[key..'Items'])then physical=anchor.kind end
   end
   local m,center,width=segmentGeometry(physical,db,meters,anchor,info)
   local edge=d.edge==-1 and-1 or 1
   local groupKey=physical..edge
   local g=groups[groupKey]
   if not g then g={segment=physical,m=m,center=center,width=width,edge=edge,items={}};groups[groupKey]=g end
   g.items[#g.items+1]={key=key,rank=d.rank or 0}
   p[key]={m,center-m.geometry.offset,true,d.segment,edge,center}
   if d.segment=='shield'and not info.merged and physical~=d.segment then p[key][7]=physical end
   if c[key..'Deleted']then p[key][3]=false end
  end
 end
 for _,g in pairs(groups)do
  table.sort(g.items,function(a,b)if a.rank==b.rank then return a.key<b.key end;return a.rank<b.rank end)
  local used=g.width/2
  -- Reserve old neighbors before placing newly-created bars. Never move an
  -- existing live bar merely because a feature has been enabled elsewhere.
  for _,key in ipairs(base)do local a=p[key]
   if not definition(c,key)and a[3]and c[key..'Source']~=1 and a[1]==g.m then
    local dist=(a[1].geometry.offset+a[2]-g.center)*g.edge
    if dist>0 then used=math.max(used,dist+L.WidthFor(c[key..'Source'],c[key..'Items'],c)/2)end
   end
  end
  -- A separate shield is a real segment, not a bar to draw through.
  if g.segment~='shield'and info.separateShield and g.m==anchor then
   local dist=(info.center-g.center)*g.edge
   if dist>0 then used=math.max(used,dist+db.shield.width/2)end
  end
  for _,item in ipairs(g.items)do
   local width=L.WidthFor(c[item.key..'Source'],c[item.key..'Items'],c)
   used=used+c.gap+width/2;p[item.key][2]=g.center-g.m.geometry.offset+g.edge*used;used=used+width/2
  end
 end
 arrangeSequences(c,db,meters,p,anchor,info)
 for _,m in ipairs({anchor,other})do
  if db[m.kind].enabled==false and not(m==anchor and info.separateShield)then
   arrangeIndependent(m,c,db,p)
  end
 end
end
local layout=L.GetLayout
local textFlags={'','OUTLINE','THICKOUTLINE',none='',outline='OUTLINE',thick='THICKOUTLINE'}
local previewRoutes={[1]='Native',[2]='Horizontal',[4]='Hidden'}
function L.UpdatePreviewMeterReadout(item,db)
 local kind=item.previewShieldOnly and 'shield'or item.key
 local s=db[kind]
 local shield=kind=='shield'
 local color,alpha=R.MeterReadoutColor(kind,s)
 item.statusText=item.previewValue
 if kind=='mana'then item.statusText=R.FormatFormPowerReadout(kind,item.statusText,2900)end
 item.previewTextColor={color[1],color[2],color[3],alpha}
 item.previewTextSize=shield and s.textFontSize or (s.fontSize or 14)*(s.textScale or 100)/100
 item.previewTextOutline=textFlags[shield and s.textOutline or s.outline]
 if not item.previewShieldOnly and item.mergeMode and item.showStatus and item.statusText and not db.shield.hideText then
  local tint=R.MeterReadoutColor('shield',db.shield)
  local value=('|cff%02x%02x%02x635|r'):format(math.floor(tint[1]*255+.5),math.floor(tint[2]*255+.5),math.floor(tint[3]*255+.5))
  if db.shield.stackedReadout~=false then item.statusText=value..'\n'..item.statusText
  else local first,rest=item.statusText:match('^([^\n]*)(.*)$');item.statusText=first..'/'..value..rest end
 end
end
function L.GetLayout(useSettings)
 local model=layout(useSettings);local c,db=L.GetSettings();model.showStatus=db.health.textEnabled or db.mana.textEnabled or not db.shield.hideText
 if(db.shield.enabled and db.health.enabled and db.shield.displayMode==2)or(db.shield.previewPresent and not db.shield.enabled)then
  local g=not useSettings and R.meters.health and R.meters.health.geometry
  local side=(g and g.offset or(db.parallelSwapped and 1 or-1))<0 and'left'or'right'
  local position=g and g.offset or(db.parallelSwapped and 1 or-1)*db.parallelDistance/2
  local merged=db.shield.enabled and db.health.enabled and db.shield.displayMode==2
  if not merged and model.shieldPlacement then side=model.shieldPlacement.side;position=model.shieldPlacement.position end
  model[side].items[#model[side].items+1]={kind='meter',key='shield',label=merged and'Shield (merged)'or'Shield',enabled=db.shield.enabled,controlOnly=true,previewVisible=false,position=position,width=db.shield.width,height=db.shield.height,curve=0,color=db.shield.meterColor}
  table.sort(model[side].items,function(a,b)if a.position==b.position then return a.key<b.key end;return a.position<b.position end)
 end
 for _,side in ipairs({'left','right'})do
  local group=model[side];local kept={}
  for _,item in ipairs(group.items)do
   local hidden=item.kind=='meter'and db[item.key].previewRemoved
   if not hidden then
    item.previewVisible=item.enabled and not item.controlOnly
    if item.kind=='meter'then
     local power=R.PowerType and R.PowerType()or 0
     if item.key=='shield'then
      item.previewValue='635';item.showStatus=not db.shield.hideText
     else
      local settings=db[item.key];local mode=R.ReadoutMode(settings)
      local samplePower=power==3 and 65 or(power==1 and 25 or(power==2 and 55 or(power==6 and 40 or 2900)))
      local health=item.key=='health'
      item.previewValue=R.FormatMeterValue(settings,health and 2100 or samplePower,health and 72 or (power==0 and 58 or samplePower),item.key)
      item.showStatus=settings.textEnabled and mode~=1
     end
     item.previewBackdrop=db[item.key].background
     L.UpdatePreviewMeterReadout(item,db)
     if useSettings then
      local settings=db[item.key]
      item.previewReverse=settings.reverse
      item.previewFraction=item.key=='health'and .72 or item.key=='mana'and .58 or .36
     end
     if item.key=='health'and item.showStatus and db.statusIcons~=false and L.DisplayMode('icon')~='off'then
      local icon,color=R.StatusIconSample(db.statusIconSquares)
      item.icons={icon};item.iconColors=color and {color}
     end
    else
     item.role=(labels[item.segment]or'Independent')..' bar'
     item.fillOpacity=L.FillOpacity(item.key);item.background,item.backgroundOpacity=L.Backdrop(item.key)
     local items=L.GetItems(item.key)or{};local first=items[1]
     if #items>1 then
      local chosen=L.SelectListItem({key=item.key,items=items},GetTime(),true)
      if chosen then
       first=chosen;item.color=L.ItemColor(first);item.label=L.ItemName(first)..' +'..(#items-1)
       item.combo=first.source==11
      end
     end
     item.previewEntry=first
     local source=first and(first.type=='timer'and first.source or 7)or item.source
     item.previewVisible=item.enabled and L.BarAllowed(source,first,nil,item.key,true)
     local horizontal=R.HorizontalTimers
     if item.enabled and not item.previewVisible and horizontal and horizontal.Placement then
      local placement=horizontal.Placement(source)
      item.previewRoute=previewRoutes[placement]
      if placement==1 and source~=2 then item.previewRoute='Off'end
     end
     if item.enabled and source==9 and not item.previewRoute and R.Swings and R.Swings.PlayerBarHidden and R.Swings.PlayerBarHidden()then
      item.previewRoute='Hidden in Cat Form';item.previewHint='Turn off Hide player attack bar in Cat Form under Resources → Timer bars.'
     elseif item.previewRoute then item.previewHint='Live placement is '..item.previewRoute..'. Change it under Cast & Swing.'
     elseif item.enabled and not item.previewVisible then
      item.previewRoute='Filtered';item.previewHint='The display filter hides this timer. Enable it here or mark an effect as essential.'
     end
     item.statusText=(source==2 or source==9 or source==10)and'1'or nil
     local owner=item.segment=='shield'and(db.shield.attach==2 and'mana'or'health')or item.segment
     item.showStatus=owner and db[owner].textEnabled
     if source==2 then
      if horizontal and horizontal.CastPalette and horizontal.config then
       item.color=horizontal.CastPalette(true,nil,true,item.color,true)
       if R.AuraColors then item.color=R.AuraColors.Color('cast',item.color)end
      elseif c.separateChannelColor then item.color=c.channelColor end
     end
     local mode=c[item.key..'IconMode']
     if mode~=1 and (source==12 or source==13 or c[item.key..'IconRing'])and item.previewVisible then
      for _,entry in ipairs(items)do
       local auraSource=entry.type=='timer'and entry.source or 7
       if (auraSource==12 or auraSource==13 or auraSource>=4 and auraSource<=7)and entry.icon and L.BarAllowed(auraSource,entry,nil,item.key)then
        item.icon,item.showIcon,item.iconRingWidth=entry.icon,true,L.CurrentWidth(auraSource,c)
        item.tickerGain=auraSource==12 and 20 or auraSource==13 and 45 or nil
        item.tickerFill=item.tickerGain and c[item.key..'TickerStyle']~=2
        item.tickerArt=item.tickerGain and (mode==3 or c[item.key..'Value']==false)
        item.iconRingProgress=item.tickerGain and .62 or .65
        item.color=L.ItemColor(entry)
        break
       end
      end
     end
     if mode~=1 and not item.iconRingWidth and (mode or L.IconAllowed(source,first))and(source==3 or source==4 or source==5 or source==6 or source==7)then
      item.icon=L.DurationIconArt(source,first);item.showIcon=item.icon~=nil
     end
     if mode==3 and item.showIcon then item.icon=L.CustomIcon(c,item.key,item.icon)end
     if c[item.key..'Value']==false then item.tickerGain=nil;item.statusText=nil;item.showStatus=false
     elseif c[item.key..'Value']then
      if source>=3 and source<=7 then item.statusText='8'end
      item.showStatus=true
     end
     if horizontal and horizontal.TimerText and (source==2 or source==9 or source==10)then
      local precision
      item.previewTextSize,item.previewTextOutline,precision=horizontal.TimerText(db,12,'OUTLINE')
      if item.showStatus and precision==3 then item.statusText='1.5'end
     end
     item.showBar=c[item.key..'ShowBar']
    end
    kept[#kept+1]=item
   end
  end
  group.items=kept
  if L.ReadoutModel then group.readouts=L.ReadoutModel(c,side,kept)end
 end
 return model
end
function L.ActiveCount(segment,ignore,model)
 model=model or L.GetLayout(true)
 local n=0
 for _,side in ipairs({'left','right'})do for _,item in ipairs(model[side].items)do
  if item.kind=='lane'and item.segment==segment and item.key~=ignore and item.source~=1 then n=n+1 end
 end end
 return n
end
function L.AddTargets(side,model)
 model=model or L.GetLayout(true)
 local group=model[side];local result={}
 if not group then return result end
 for _,item in ipairs(group.items)do if item.kind=='meter'and item.enabled then
  result[#result+1]={key=item.key,label=item.label,count=L.ActiveCount(item.key,nil,model),max=5}
 end end
 if #result==0 then
  local _,db=L.GetSettings()
  local key=((side=='left')~=(db.parallelSwapped==true))and'health'or'mana'
  result[1]={key=key,label='Independent',count=L.ActiveCount(key,nil,model),max=5,independent=true}
 end
 return result
end
function L.SetSegmentEnabled(kind,wanted,side)
 if not labels[kind]then return false,'Choose Health, Power or Shield.'end
 local _,db=L.GetSettings();db[kind].previewPresent=true;db[kind].enabled=not not wanted
 if wanted then
  db[kind].previewRemoved=nil
  if side=='left'or side=='right'then
   local sign=side=='left'and-1 or 1
   local healthSide=db.parallelSwapped and 1 or-1
   if kind=='shield'then db.shield.attach=sign==healthSide and 1 or 2
   elseif(kind=='health'and healthSide~=sign)or(kind=='mana'and-healthSide~=sign)then db.parallelSwapped=not db.parallelSwapped end
  end
 end
 return R.ApplySettings()
end
function L.RemoveSegment(kind)
 if not labels[kind]then return false,'Unknown resource segment.'end
 if L.DetachReadouts then L.DetachReadouts(kind)end
 local _,db=L.GetSettings();db[kind].previewRemoved=true
 return L.SetSegmentEnabled(kind,false)
end
local setEnabled=L.SetLaneEnabled
function L.CanActivate(key)
 local c=L.GetSettings();if c[key..'Source']~=1 then return true end
 local model=L.GetLayout(true)
 for _,side in ipairs({'left','right'})do for _,i in ipairs(model[side].items)do
  if i.key==key and i.segment and L.ActiveCount(i.segment,key,model)>=5 then return false,'Five bars are active for this anchor. Turn one off before adding another.'end
 end end
 return true
end
function L.SetLaneEnabled(key,wanted)
 local c=L.GetSettings();if not valid(key)then return false,'Unknown bar.'end
 if wanted then local ok,message=L.CanActivate(key);if not ok then return ok,message end end
 c[key..'Reveal']=wanted and L.DisplayMode('timer')~='all'or nil
 return setEnabled(key,wanted)
end
local function forget(c,key)
 for _,s in ipairs(suffixes)do c[key..s]=nil end
 if c.placements then c.placements[key]=nil end
end
function L.RemoveLane(key)
 local c=L.GetSettings();if not valid(key)then return false,'Unknown bar.'end
 if L.DetachReadouts then L.DetachReadouts(key)end
 forget(c,key)
 local extra=false
 for i=#(c.extraLanes or{}),1,-1 do if c.extraLanes[i].key==key then table.remove(c.extraLanes,i);extra=true end end
 if not extra then c[key..'Source']=1;c[key..'Deleted']=true end
 for _,seq in pairs(c.layoutSequences or EMPTY)do for i=#seq,1,-1 do if seq[i]==key then table.remove(seq,i)end end end
 local schema=E.CPA.schemas.resources
 for i=#schema.sections,1,-1 do if schema.sections[i].id=='lane_'..key then table.remove(schema.sections,i)end end
 if E.RemoveResourceSearchSection then E.RemoveResourceSearchSection('lane_'..key)end
 local slot=L.slots[key]
 if slot then
  for _,name in ipairs({'host','comboHost'})do if slot[name]then slot[name]:Hide()end end
  slot.available=false;slot.source=1;slot.playingSource=1;slot.selected=nil
 end
 L.RefreshKeys(c);return R.ApplySettings()
end
function L.AddLane(side,segment,source,items)
 local targets=L.AddTargets(side);local chosen
 for _,t in ipairs(targets)do if(not segment or segment==t.key)and t.count<t.max then chosen=t;break end end
 if not chosen then return false,'Choose an anchor with fewer than five active bars. Turn a bar off to make room.'end
 source=source or 8
 if source~=7 and source~=8 and not(L.BuiltinTimers and L.BuiltinTimers[source])then return false,'Choose a generic buff / debuff bar or a built-in bar.'end
 local c,db=L.GetSettings();c.extraLanes=c.extraLanes or{}
 -- A bounded pool of fifteen definitions, with five active per segment. Add
 -- a disabled extra container, but always clears it before making a NEW bar.
 local key
 for i=1,15 do local k='extraBar'..string.char(64+i);local found=false
  for _,d in ipairs(c.extraLanes)do if d.key==k then found=true end end
  if not found then key=k;break end
 end
 if not key then
  for _,d in ipairs(c.extraLanes)do if c[d.key..'Source']==1 then key=d.key;break end end
  if not key then return false,'Turn off a bar before adding another.'end
  L.RemoveLane(key);c=L.GetSettings()
 end
 forget(c,key);c.enabled=true;c[key..'Source']=8;c[key..'Items']={};c[key..'Ids']='';c[key..'Custom']=false;c[key..'Color']={1,.75,0}
 c[key..'Reveal']=L.DisplayMode('timer')~='all'or nil
 if source~=7 and source~=8 then c[key..'Items'][1]={type='timer',source=source}
 elseif items then c[key..'Items']=copy(items)end
 c.extraLanes[#c.extraLanes+1]={key=key,segment=chosen.key,edge=side=='left'and-1 or 1,rank=#c.extraLanes+1}
 L.RefreshKeys(c);if L.EnsureEditorSection then L.EnsureEditorSection(key)end
 local model=L.GetLayout(true);local group=model[side].items
 local root=ownerRoot(chosen.key,db)
 local seq=sequenceFor(c,root,group)
 for i=#seq,1,-1 do if seq[i]==key then table.remove(seq,i)end end
 local at
 for i,k in ipairs(seq)do if k==chosen.key then at=i;break end end
 if not at then for i,k in ipairs(seq)do if k==root then at=i;break end end end
 local flipped=sequenceFlipped(c,root,db,rootMeter(root,db),{center=model.shieldPlacement.position,merged=model.shieldPlacement.merged})
 local after=(side=='right')~=flipped
 table.insert(seq,at and(at+(after and 1 or 0))or(#seq+1),key)
 local ok,message=R.ApplySettings();if ok==false then return ok,message end;return true,key
end
function L.SendLane(key,side,segment)
 local c,db=L.GetSettings();if not valid(key)or c[key..'Deleted']then return false,'Unknown bar.'end
 if side~='left'and side~='right'then return false,'Choose the destination side.'end
 local model=L.GetLayout(true);local from
 for _,s in ipairs({'left','right'})do for _,item in ipairs(model[s].items)do if item.kind=='lane'and item.key==key then from=s;break end end end
 if not from then return false,'This bar is unavailable in the current layout.'end
 if from==side then return false,'This bar is already on that side.'end
 local target
 for _,candidate in ipairs(L.AddTargets(side,model))do
  if(not segment or candidate.key==segment)and(c[key..'Source']==1 or candidate.count<candidate.max)then target=candidate;break end
 end
 if not target then return false,'Choose an anchor with fewer than five active bars.'end
 -- Move the existing key and its settings. Never swap payloads, create a new
 -- bar, or overwrite any source already configured at the destination.
 for _,seq in pairs(c.layoutSequences or EMPTY)do for i=#seq,1,-1 do if seq[i]==key then table.remove(seq,i)end end end
 local binding=definition(c,key)
 if not binding then c.placements=c.placements or{};binding={};c.placements[key]=binding end
 binding.segment=target.key;binding.edge=side=='left'and-1 or 1;binding.rank=-GetTime()
 for _,d in ipairs(c.readouts or EMPTY)do if d.anchor==key then d.side=side end end
 local root=ownerRoot(target.key,db);local seq=sequenceFor(c,root,model[side].items)
 local at
 for i,k in ipairs(seq)do if k==target.key then at=i;break end end
 if not at then for i,k in ipairs(seq)do if k==root then at=i;break end end end
 local flipped=sequenceFlipped(c,root,db,rootMeter(root,db),{center=model.shieldPlacement.position,merged=model.shieldPlacement.merged})
 local after=(side=='right')~=flipped
 table.insert(seq,at and(at+(after and 1 or 0))or(#seq+1),key)
 return R.ApplySettings()
end
function L.MoveLane(key,step)
 if step~=-1 and step~=1 then return false,'Choose left or right.'end
 local c,db=L.GetSettings();local group,index
 local model=L.GetLayout(true)
 for _,side in ipairs({'left','right'})do local g={};for _,v in ipairs(model[side].items)do if not v.controlOnly then g[#g+1]=v end end
  for i,item in ipairs(g)do if item.kind=='lane'and item.key==key then group,index=g,i;break end end
 end
 local neighbor=group and group[index+step]
 if not neighbor then return false,'This bar is already at the edge.'end
 local current=group[index]
 local root=ownerRoot(current.segment,db)
 local seq=sequenceFor(c,root,group)
 local at,otherAt;for i,k in ipairs(seq)do if k==key then at=i elseif k==neighbor.key then otherAt=i end end
 if not at or not otherAt then return false,'The layout changed. Try moving the bar again.'end
 if neighbor.kind=='meter'then
  if current.segment~=neighbor.key and c[key..'Source']~=1 and L.ActiveCount(neighbor.key)>=5 then return false,'The destination segment already has five active bars.'end
  local d=definition(c,key)
  if not d then c.placements=c.placements or{};d={};c.placements[key]=d end
  d.segment=neighbor.key;d.edge=step;d.rank=-GetTime()
 end
 seq[at],seq[otherAt]=seq[otherAt],seq[at]
 return R.ApplySettings()
end
function L.ResetAssignments()
 local c,db=L.GetSettings()
 for _,d in ipairs(c.readouts or EMPTY)do forget(c,d.key);c[d.key..'Size']=nil;c[d.key..'Gap']=nil end
 c.readouts=nil
 for _,key in ipairs(L.keys)do
  forget(c,key)
  if E.RemoveResourceSearchSection then E.RemoveResourceSearchSection('lane_'..key)end
 end
 c.extraLanes=nil;c.placements=nil;c.layoutSequences=nil;c.layoutSequenceSides=nil;L.RefreshKeys(c)
 if db._stormConservative and E.ConservativeProfile then
  local preset=E.ConservativeProfile('resources').lanes
  for _,key in ipairs(base)do for _,s in ipairs({'Source','Ids','Deleted'})do c[key..s]=copy(preset[key..s])end end
 else
  for i,key in ipairs(base)do c[key..'Source']=({7,2,7,5,6})[i];c[key..'Ids']=key=='otherOutside'and'33206:buff, 10060:buff, 29166:buff, 14743:buff, 20554:buff, 15271:buff'or(key=='anchorFree'and'33206:buff, 139:hot, 774:hot, 8936:hot, 33763:hot, 48438:hot, 61295:hot, 51945:hot, 27813:hot, 28880:hot, 55503:hot, 746:hot'or'')end
 end
 for _,key in ipairs(base)do if L.EnsureEditorSection then L.EnsureEditorSection(key)end end
 return R.ApplySettings()
end
-- No updater: mode edits reuse the existing apply/sleeping renderer.
local set=R.Set
R.Set=function(path,value,defer)
 local sourceKey=path:match('^lanes%.(%a+)Source$')
 if sourceKey and value~=1 then local ok,message=L.CanActivate(sourceKey);if not ok then return ok,message end end
 if path=='lanes.durationIcons'then local c=L.GetSettings();c.iconDisplayMode=value and'all'or'off'end
 if path=='lanes.iconDisplayMode'or path=='lanes.timerDisplayMode'then
  if value~='off'and value~='essential'and value~='all'then return false,'Choose Off, Essential or All.'end
  local c=L.GetSettings();c[path:match('%.(.+)$')]=value
  if path=='lanes.iconDisplayMode'then c.durationIcons=value~='off'end
 end
 return set(path,value,defer)
end
end

-- One ordered list per lane: native timers and individual aura spells.
local E=EpochModsStormscion
local R=E and E.Resources
local L=R and R.TimerLanes
if not L then return end
local API=R.LaneAPI
local keys=L.keys
local timers={
 [2]={name='Cast / channel',icon=[[Interface\Icons\Spell_Holy_Magic]]},
 [3]={name='Mana / 5',icon=[[Interface\Icons\Spell_Frost_Stun]]},
 [4]={name='Spirit Tap',id=15271,tag='buff'},
 [5]={name='Shield duration',id=17,tag='shield'},
 [6]={name='Weakened Soul',id=6788,tag='debuff'},
 [9]={name='Player swing',icon=[[Interface\Icons\Ability_MeleeDamage]]},
 [10]={name='Target swing',icon=[[Interface\Icons\Ability_Warrior_Riposte]]},
 [11]={name='Combo points',icon=[[Interface\Icons\Ability_Rogue_Eviscerate]]},
 [12]={name='Energy ticker',icon=[[Interface\Icons\Spell_Lightning_LightningBolt01]]},
 [13]={name='Mana ticker',icon=[[Interface\Icons\Spell_Nature_ManaRegenTotem]]},
}
L.BuiltinTimers=timers
L.BuiltinTimerOrder={2,3,4,5,6,9,10,11,12,13}
local function valid(key)
 if L.IsReadout and L.IsReadout(key)then return true end
 for _,k in ipairs(keys)do if k==key then return true end end
end
function L.ItemName(item)
 if item.type=='timer'then return timers[item.source]and timers[item.source].name or'Timer'end
 return item.name or GetSpellInfo(item.id)or('Spell '..tostring(item.id))
end
local function decorate(item)
 local id=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
 local name,_,icon;if id then name,_,icon=GetSpellInfo(id)end
 return{type=item.type,id=item.id,source=item.source,tag=item.tag,flash=item.flash,color=item.color and{item.color[1],item.color[2],item.color[3]},name=name,icon=icon or(item.type=='timer'and timers[item.source].icon)or[[Interface\Icons\INV_Misc_QuestionMark]]}
end
function L.HasListCast(items)
 for _,item in ipairs(items or{})do if item.type=='timer'and item.source==2 then return true end end
 return false
end
function L.HasListSwing(items)
 for _,item in ipairs(items or{})do if item.type=='timer'and(item.source==9 or item.source==10)then return true end end
 return false
end
function L.HasListCombo(items)
 for _,item in ipairs(items or{})do if item.type=='timer'and item.source==11 then return true end end
 return false
end
function L.ListNeedsFill(items)
 for _,item in ipairs(items or{})do if item.type~='timer'or item.source~=2 then return true end end
 return false
end
function L.GetItems(key)
 if not valid(key)then return nil,'Unknown timer bar.'end
 local c=L.GetSettings();local source=c[key..'Source'];local items={}
 if source==1 then source=c[key..'DisabledSource']or 7 end
 if source==8 then
  for _,item in ipairs(c[key..'Items']or{})do items[#items+1]=decorate(item)end
 elseif timers[source]then items[1]=decorate({type='timer',source=source})
 else
  local entries,message=L.Parse(c[key..'Ids']);if not entries then return nil,message end
  for _,entry in ipairs(entries)do items[#items+1]=decorate({type='spell',id=entry.id,tag=entry.tag})end
 end
 if c[key..'Custom']then
  local col=c[key..'Color'];for _,item in ipairs(items)do if not item.color then item.color={col[1],col[2],col[3]}end end
 end
 return items
end
local get=R.Get
R.Get=function(path)
 local key=path:match('^lanes%.(%a+)Items$')
 if key and valid(key)then return L.GetItems(key)end
 return get(path)
end
function L.ItemFlashEnabled(item)
 if item.flash~=nil then return item.flash end
 if item.type=='timer'and(item.source==2 or item.source==3 or item.source>=9)then return false end
 local id=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
 local name=id and GetSpellInfo(id)
 local c=L.GetSettings()
 for _,entry in ipairs(L.ParseFlash(c.flashIds)or{})do if id==entry.id or(name and entry.name==name)then return true end end
 return false
end
local function store(items)
 local result={}
 for _,item in ipairs(items)do result[#result+1]={type=item.type,id=item.id,source=item.source,tag=item.tag,flash=item.flash,color=item.color and{item.color[1],item.color[2],item.color[3]}}end
 return result
end
local function save(key,items,activate,defer)
 local c=L.GetSettings();local wasOff=c[key..'Source']==1
 if wasOff and activate and L.CanActivate then local ok,message=L.CanActivate(key);if not ok then return ok,message end end
 c[key..'Items']=store(items);c[key..'Source']=(wasOff and not activate)and 1 or 8
 c[key..'Custom']=false -- legacy bar-wide color is preserved in each row above
 if c[key..'Source']==1 then c[key..'DisabledSource']=8 end
 if L.HasListCast(items)and(not wasOff or activate)then
  for _,other in ipairs(keys)do if other~=key then
   local source=c[other..'Source'];local existing=c[other..'Items']
   if existing then for i=#existing,1,-1 do if existing[i].type=='timer'and existing[i].source==2 then table.remove(existing,i)end end
   elseif source==2 or(source==1 and c[other..'DisabledSource']==2)then
    c[other..'Source']=1;c[other..'DisabledSource']=8;c[other..'Items']={}
   end
  end end
 end
 for _,item in ipairs(items)do if item.type=='timer'and item.source==3 then R.GetSettings().mana.fiveSecondLine=true end end
 if defer then return true end
 return R.ApplySettings()
end
function L.AddSpell(key,id,tag)
 id=tonumber(id)
 if not id or id~=math.floor(id)or id<1 or id>2147483647 then return false,'Enter a positive spell ID.'end
 local name=GetSpellInfo(id);if not name then return false,'Spell ID not found in this client.'end
 local items,message=L.GetItems(key);if not items then return false,message end
 if #items>=40 then return false,'Use at most40 entries per bar.'end
 for _,item in ipairs(items)do
  local existing=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
  if existing and(existing==id or GetSpellInfo(existing)==name)then return false,'That spell or another rank is already listed.'end
 end
 if tag~='debuff'then
  tag=nil
  for _,spell in ipairs({139,774,8936,33763,48438,61295,51945,27813,28880,55503,746})do
   if id==spell or GetSpellInfo(spell)==name then tag='hot';break end
  end
 end
 items[#items+1]={type='spell',id=id,tag=tag};return save(key,items,true)
end
function L.AddTimer(key,source)
 if not timers[source]then return false,'Unknown built-in timer.'end
 if L.IsReadout and L.IsReadout(key)and (source==2 or source==9 or source==10 or source==11)then return false,'Use a timer bar for this source.'end
 local items,message=L.GetItems(key);if not items then return false,message end
 if #items>=40 then return false,'Use at most40 entries per bar.'end
 for _,item in ipairs(items)do
  local id=timers[source].id;local existing=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
  if(item.type=='timer'and item.source==source)or(id and existing and(id==existing or GetSpellInfo(id)==GetSpellInfo(existing)))then return false,'That timer or spell is already listed.'end
 end
 items[#items+1]={type='timer',source=source};return save(key,items,true)
end
function L.MoveItem(key,index,step)
 local items,message=L.GetItems(key);if not items then return false,message end
 if(step~=1 and step~=-1)or not items[index]or not items[index+step]then return false,'Cannot move this entry further.'end
 items[index],items[index+step]=items[index+step],items[index];return save(key,items)
end
function L.RemoveItem(key,index)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]then return false,'Entry no longer exists.'end
 table.remove(items,index);return save(key,items)
end
function L.SetItemFlash(key,index,wanted)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]then return false,'Entry no longer exists.'end
 if items[index].type=='timer'and(items[index].source==2 or items[index].source==9 or items[index].source==10 or items[index].source==11)then return false,'Cast and swing timers use their timing guides.'end
 items[index].flash=not not wanted;return save(key,items)
end
function L.SetItemTag(key,index,tag)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]or items[index].type~='spell'or(tag~=nil and tag~='hot'and tag~='buff'and tag~='debuff')then return false,'Choose automatic, HoT, buff or debuff.'end
 items[index].tag=tag;return save(key,items)
end
function L.ItemColor(item)
 if item.color then return item.color end
 local c,db=L.GetSettings();local source=item.type=='timer'and item.source
 if source==9 or source==10 then return c.swingColor end
 if source==12 or source==13 then return L.PowerTickerColor(source)end
 if source==2 then return c.castColor elseif source==3 then return c.fiveSecondColor elseif source==5 then return db.shield.meterColor elseif source==6 or item.tag=='debuff'then return c.debuffColor elseif item.tag=='hot'then return c.hotColor end
 return c.powerColor
end
function L.SetItemColor(key,index,color,defer)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]then return false,'Entry no longer exists.'end
 if color then for i=1,3 do if type(color[i])~='number'or color[i]~=color[i]or color[i]<0 or color[i]>1 then return false,'Invalid color.'end end end
 items[index].color=color and{color[1],color[2],color[3]}or nil;return save(key,items,nil,defer)
end
function L.ScanListAura(slot,aura,id,harmful)
 for i,item in ipairs(slot.items or{})do
  local builtin=item.type=='timer'and timers[item.source]
  local spell=item.type=='spell'and item.id or(builtin and builtin.id)
  local name=item.name
  if spell and(id==spell or(name and name==aura.name))and(not builtin or(builtin.tag=='debuff')==harmful)then
   local current=slot.candidates[i]
   if not current or(aura.own and not current.own)then
    slot.candidatePool=slot.candidatePool or{}
    local target=slot.candidatePool[i]or{};slot.candidatePool[i]=target
    slot.candidates[i]=L.FillAuraRecord(target,aura,id,builtin and builtin.tag or(item.tag or(harmful and'debuff'or'buff')),i)
   end
  end
 end
end
local function allowsItem(slot,source,item,aura,preview)
 if slot.bottom==true then return true end
 if L.BarAllowed then return L.BarAllowed(source,item,aura,slot.key,preview)end
 local horizontal=R.HorizontalTimers
 return not (horizontal and (horizontal.BlocksResources and horizontal.BlocksResources(source)or horizontal.Replaces(source)))
end
function L.SelectListItem(slot,now,preview)
 local fallback,readyItem,readySwing
 for i,item in ipairs(slot.items or{})do
  local source=item.type=='timer'and item.source or 7
  if source==2 then
   if allowsItem(slot,source,item,nil,preview)then
    fallback=fallback or item
    if preview or API.CastRunning()then return item end
   end
  elseif source==9 or source==10 then
   if allowsItem(slot,source,item,nil,preview)then
    if preview then slot.swingPreview=slot.swingPreview or{duration=0,expires=0,tag='swing'};return item,slot.swingPreview end
    local swing=R.Swings and R.Swings.Get(item.source==9 and'player'or'target',now)
    if swing then
     if not swing.ready then return item,swing end
     if not readyItem then readyItem,readySwing=item,swing end
    end
   end
  elseif source==3 then
   if allowsItem(slot,source,item,nil,preview)then
    local expiry=API.FiveSecondExpiry()
    if preview or expiry>now then
     slot.fsrState=slot.fsrState or{duration=5,tag='fiveSecond'};slot.fsrState.expires=expiry;return item,slot.fsrState
    end
   end
  elseif source==11 then
   if allowsItem(slot,source,item,nil,preview)then
    local combo=R.ComboPoints and R.ComboPoints.Get(now,preview)
    if combo then return item,combo end
   end
  elseif source==12 or source==13 then
   if allowsItem(slot,source,item,nil,preview)then
    local ticker=L.GetPowerTicker(source,now,preview)
    if ticker then return item,ticker end
   end
  else
   local a=slot.candidates and slot.candidates[i]
   local allowed=slot.bottom==true or (source~=5 or(R.Shield.IsActive()and L.db.shield.shieldDurationVisual))
    and(source~=6 or(R.Shield.IsActive()and L.db.shield.weakenedSoulVisual))
   allowed=allowed and allowsItem(slot,source,item,a,preview)
   if allowed and preview then slot.previewState=slot.previewState or{duration=0,expires=0};slot.previewState.tag=item.tag or(source==5 and'shield'or(source==6 and'debuff'or'buff'));return item,slot.previewState end
   if allowed and a and(a.duration<=0 or a.expires>now)then return item,a end
  end
 end
 if readyItem then return readyItem,readySwing end
 return fallback
end
function L.RouteListCast(slot)
 if not L.routeDirty and L.routedSlot==slot then return end
 L.routeDirty=false;L.routedSlot=slot
 local c,db=L.config,L.db
 for _,m in pairs(R.meters)do m.castIndependent=false;m.cast.laneOffset=nil;m.cast.track.laneOffset=nil;m.cast.sparkStroke.laneOffset=nil end
 db.castEnabled=slot~=nil
 if slot then
  local m=slot.meter;db.castLocation=m.kind=='health'and 1 or 2
  m.castIndependent=db[m.kind].enabled==false
  if m.castIndependent then m.castLayer:Show()end
  local col=slot.currentItem and slot.currentItem.color or(c[slot.key..'Custom']and c[slot.key..'Color']or c.castColor)
  local back,opacity=L.Backdrop(slot.key)
  db.castColor={col[1],col[2],col[3],L.FillOpacity(slot.key)};db.castWidth=c.castWidth;db.castBackgroundOpacity=opacity*100
  local offset=L.ContentOffset(slot,c.castWidth)
  for _,stroke in ipairs({m.cast,m.cast.track,m.cast.sparkStroke})do
   stroke.timerKey=slot.key
   stroke.laneOffset=offset;stroke.width=c.castWidth;API.Layout(m,stroke,1);stroke.gate:SetReverseFill(false);stroke.laneColorR=nil
  end
  for _,t in ipairs(m.cast.track.textures)do t:SetVertexColor(back[1],back[2],back[3],opacity)end
 end
 API.RefreshCast()
end

-- Original 30300 combat-log arguments; no simulation of unobserved attacks.
do
local E=EpochModsStormscion;local R=E and E.Resources;local L=R and R.TimerLanes
if not L then return end
local function state()return{duration=0,expires=0}end
local function unit()return{main=state(),off=state(),ranged=state()}end
local S={player=unit(),target=unit()};R.Swings=S
local keys=L.keys
local events={'COMBAT_LOG_EVENT_UNFILTERED','UNIT_ATTACK_SPEED','UNIT_RANGEDDAMAGE','PLAYER_TARGET_CHANGED',
 'PLAYER_EQUIPMENT_CHANGED','UPDATE_SHAPESHIFT_FORM','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_LEAVE_COMBAT',
 'UNIT_SPELLCAST_START','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_CHANNEL_STOP',
 'UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_FAILED','UNIT_SPELLCAST_INTERRUPTED','STOP_AUTOREPEAT_SPELL','UNIT_HEALTH'}
local function positive(v)return type(v)=='number'and v>0 and v<60 and v or nil end
local function invalidate(h)h.duration=0;h.expires=0;h.ready=nil end
local function clear(u,reason)
 for _,key in ipairs({'main','off','ranged'})do invalidate(u[key])end
 u.lastSwing=nil;u.mode=nil;u.extraCount=nil;u.rangeCastObserved=nil;u.castName=nil;u.castEnd=nil;u.channeling=nil;u.reason=reason
end
local function speed(unit,kind)
 if kind=='ranged'then return UnitRangedDamage and positive(UnitRangedDamage(unit))end
 if not UnitAttackSpeed then return end
 local main,off=UnitAttackSpeed(unit);if kind=='off'then return positive(off)end;return positive(main)
end
local function start(u,kind,duration,now)
 if not positive(duration)then invalidate(u[kind]);u.mode=kind;u.reason='Attack speed unavailable';return end
 local h=u[kind];h.cycle=(h.cycle or 0)+1;h.duration=duration;h.expires=now+duration;h.kind=kind;h.tag='swing';h.ready=nil;u.mode=kind;u.reason=nil
end
function S.PlayerBarHidden()
 if not L.config or L.config.hideCatSwing==false or not UnitClass
  or select(2,UnitClass('player'))~='DRUID' or UnitHasVehicleUI and UnitHasVehicleUI('player')then return false end
 local form=GetShapeshiftFormID and GetShapeshiftFormID()
 if form then return form==1 end
 return UnitPowerType and UnitPowerType('player')==3
end
function S.Get(unit,now)
 local u=S[unit];if not S.enabled or not u or not u.mode then return end
 if unit=='player'and S.PlayerBarHidden()then return end
 local h=u[u.mode]
 if not h or h.duration<=0 then return end
 if h.expires>now then return h end
 if u.castEnd and u.castEnd>now then return end
 if unit=='player'and u.mode=='main'then h.ready=true;return h end
end
local function respeed(unit,u,now)
 for _,kind in ipairs({'main','off','ranged'})do
  local h=u[kind];local value=speed(unit,kind)
  if h.expires and h.expires>now then
   if value and h.duration and value~=h.duration then
    h.expires=now+math.max(0,h.expires-now)*value/h.duration;h.duration=value
   elseif not value then invalidate(h)end
  end
 end
end
local function syncTarget()
 local guid=UnitGUID and UnitGUID('target')
 if guid~=S.target.guid then
  clear(S.target,'Waiting for an observed target attack');S.target.guid=guid
  clear(S.player,'Target changed')
 end
end
local function observedCast(unit,channeling,spell,now)
 local api=channeling and UnitChannelInfo or not channeling and UnitCastingInfo
 if not api then return false end
 local name,_,_,_,startMS,endMS=api(unit)
 if name and (not spell or name==spell) and type(startMS)=='number'and type(endMS)=='number'
  and endMS>startMS and endMS>now*1000 then return name,endMS/1000 end
end
local function finishCast(unit,u,name,now,restart)
 if not u or not u.castName or name and name~=u.castName then return false end
 u.castName,u.castEnd,u.channeling=nil,nil,nil
 if restart and u.mode and u[u.mode].duration>0 then
  local mode=u.mode
  for _,kind in ipairs({'main','off','ranged'})do
   if u[kind].duration>0 then start(u,kind,speed(unit,kind),now)end
  end
  u.mode=mode
 end
 return true
end
local function parried(u,now,unit)
 local main,off=u.main,u.off
 local h=main.expires>now and main or nil
 if off.expires>now and(not h or off.expires<h.expires)then h=off end
 if not h then return end
 if unit=='target'then clear(u,'Target parry: waiting for resynchronization');return end
 local remaining=h.expires-now
 if remaining>.2*h.duration then h.expires=now+math.max(.2*h.duration,remaining-.4*h.duration)end
end
local function whiteHit(u,unit,stamp,event,now,...)
 if u.extraCount and u.extraCount>0 and type(stamp)=='number'and stamp-(u.extraAt or 0)>=0 and stamp-u.extraAt<.05 then
  u.extraCount=u.extraCount-1;return
 end
 local main,off;if UnitAttackSpeed then main,off=UnitAttackSpeed(unit)end
 main,off=positive(main),positive(off)
 local flag=select(event=='SWING_DAMAGE'and 10 or 2,...)
 local kind='main'
 if flag==true then kind='off'
 elseif off and type(flag)~='boolean'then
  -- Stock 3.3.5 omits a hand flag. Do not let an offhand hit reset mainhand.
  invalidate(u.main);u.mode='main';u.reason='Dual-wield hand unavailable in this combat log';return
 end
 local duration=kind=='off'and off or main
 if not duration and kind=='main'then
  local delta=u.lastSwing and now-u.lastSwing;duration=positive(delta)
 end
 u.lastSwing=now;start(u,kind,duration,now)
 -- The displayed player/target melee source follows mainhand only.
 if kind=='off'then u.mode='main'end
end
local queuedNames={}
for _,id in ipairs({78,845,6807,2973})do local name=GetSpellInfo(id);if name then queuedNames[name]=true end end
local function rangedSpell(name)return name and(name==GetSpellInfo(75)or name==GetSpellInfo(5019))end
function S.CombatLog(stamp,event,srcGUID,srcName,srcFlags,dstGUID,dstName,dstFlags,...)
 if not S.enabled then return end
 local now=GetTime();local u,unit
 if S.wantPlayer and srcGUID==S.player.guid then u,unit=S.player,'player'
 elseif S.wantTarget and srcGUID==S.target.guid and srcGUID then u,unit=S.target,'target'end
 local changed=false
 if event=='UNIT_DIED'then
  if dstGUID==S.player.guid then clear(S.player,'Dead');changed=true end
  if dstGUID==S.target.guid then clear(S.target,'Dead');changed=true end
 elseif(event=='SWING_MISSED'and(...)=='PARRY')or(event=='SPELL_MISSED'and select(4,...)=='PARRY')then
  if dstGUID==S.player.guid then parried(S.player,now,'player');changed=true elseif dstGUID==S.target.guid then parried(S.target,now,'target');changed=true end
 end
 if not u then return changed end
 if event=='SPELL_EXTRA_ATTACKS'then u.extraAt=stamp;u.extraCount=tonumber(select(4,...))or 0
 elseif event=='SWING_DAMAGE'or event=='SWING_MISSED'then whiteHit(u,unit,stamp,event,now,...);changed=true
 elseif event=='RANGE_DAMAGE'or event=='RANGE_MISSED'then
  if not u.rangeCastObserved then start(u,'ranged',speed(unit,'ranged'),now);changed=true end
 elseif unit=='player'and(event=='SPELL_DAMAGE'or event=='SPELL_MISSED')then
  local _,name=...;if queuedNames[name]then start(u,'main',speed('player','main'),now);changed=true end
 end
 return changed
end
function S.HandleEvent(_,event,unit,spell,...)
 if not S.enabled then return end
 local now=GetTime()
 if event:sub(1,5)=='UNIT_'and unit~='player'and unit~='target'then return end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then if not S.CombatLog(unit,spell,...)then return end
 elseif event=='PLAYER_TARGET_CHANGED'then syncTarget()
 elseif event=='PLAYER_ENTERING_WORLD'then
  clear(S.player,'Waiting for an observed attack');S.player.guid=UnitGUID('player');syncTarget()
  S.playerForm=GetShapeshiftForm and GetShapeshiftForm()
 elseif event=='PLAYER_EQUIPMENT_CHANGED'then if unit==16 or unit==17 or unit==18 then clear(S.player,'Weapon changed')end
 elseif event=='UPDATE_SHAPESHIFT_FORM'then
  local form=GetShapeshiftForm and GetShapeshiftForm()
  if form~=nil and form==S.playerForm then return end
  S.playerForm=form;clear(S.player,'Form changed')
 elseif event=='PLAYER_REGEN_ENABLED'then clear(S.player,'Combat ended');clear(S.target,'Combat ended')
 elseif event=='PLAYER_LEAVE_COMBAT'then
  if S.player.mode~='main'then return end
  clear(S.player,'Auto attack stopped')
 elseif event=='UNIT_ATTACK_SPEED'or event=='UNIT_RANGEDDAMAGE'then if S[unit]then respeed(unit,S[unit],now)end
 elseif event=='UNIT_HEALTH'then if S[unit]and UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)then clear(S[unit],'Dead')else return end
 elseif event=='STOP_AUTOREPEAT_SPELL'then invalidate(S.player.ranged);S.player.rangeCastObserved=nil
 elseif event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_DELAYED'or event=='UNIT_SPELLCAST_CHANNEL_START'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'then
  local u=S[unit]
  local channeling=event=='UNIT_SPELLCAST_CHANNEL_START'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'
  if not u or not (unit=='player'and S.wantPlayer or unit=='target'and S.wantTarget)or rangedSpell(spell)then return end
  local name,ends=observedCast(unit,channeling,spell,now)
  if not name then return end
  u.castName,u.castEnd,u.channeling=name,ends,channeling
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'and unit=='player'and rangedSpell(spell)then
  S.player.rangeCastObserved=true;start(S.player,'ranged',speed('player','ranged'),now)
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'then
  local u=S[unit]
  -- Success without an observed cast is typically an instant spell.
  if not u or u.channeling or not u.castEnd or now<u.castEnd-.25 or now>u.castEnd+.75
   or not finishCast(unit,u,spell,now,true)then return end
 elseif event=='UNIT_SPELLCAST_CHANNEL_STOP'then
  local u=S[unit]
  if not u or not u.channeling or not finishCast(unit,u,spell,now,now>=u.castEnd-.15)then return end
 elseif event=='UNIT_SPELLCAST_FAILED'or event=='UNIT_SPELLCAST_INTERRUPTED'then
  if not finishCast(unit,S[unit],spell,now,false)then return end
 end
 if L.enabled then L.Tick(now);R.LaneAPI.Wake()end
 if R.HorizontalTimers then R.HorizontalTimers.Wake()end
end
function S.Configure()
 local c=L.config;local wantPlayer,wantTarget=false,false
 if L.enabled and not R.IsDisplaySuspended()then for _,key in ipairs(keys)do
  local source=c[key..'Source']
  if source==9 then wantPlayer=true elseif source==10 then wantTarget=true
  elseif source==8 then for _,item in ipairs(c[key..'Items']or{})do if item.type=='timer'then
   if item.source==9 then wantPlayer=true elseif item.source==10 then wantTarget=true end
  end end end
 end end
 local horizontal=R.HorizontalTimers
 if horizontal and horizontal.BlocksResources then
  wantPlayer=wantPlayer and not horizontal.BlocksResources(9)
  wantTarget=wantTarget and not horizontal.BlocksResources(10)
 end
 if horizontal and not(UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then
  wantPlayer=wantPlayer or horizontal.Replaces(9)
  wantTarget=wantTarget or horizontal.Replaces(10)
 end
 local enabled=wantPlayer or wantTarget
 if S.enabled~=enabled or S.wantPlayer~=wantPlayer or S.wantTarget~=wantTarget then
  S.enabled=enabled;S.wantPlayer=wantPlayer;S.wantTarget=wantTarget
  if enabled then
   S.player.guid=UnitGUID('player');syncTarget()
   S.playerForm=GetShapeshiftForm and GetShapeshiftForm()
   if not S.driver then S.driver=CreateFrame('Frame');S.driver:SetScript('OnEvent',S.HandleEvent)end
   S.driver:UnregisterAllEvents();for _,event in ipairs(events)do S.driver:RegisterEvent(event)end
  else
   if S.driver then S.driver:UnregisterAllEvents()end
   clear(S.player,'Disabled');clear(S.target,'Disabled')
  end
 end
end
local apply=L.Apply
L.Apply=function(...)local a,b=apply(...);S.Configure();return a,b end
end

-- Stable nearest-free slots and pooled timing references on actual ribbon geometry.
do
local E=EpochModsStormscion;local R=E and E.Resources;local L=R and R.TimerLanes
if not L then return end
local API=R.LaneAPI;local keys=L.keys
local groups, swingGroups
local function buildGroups()
 groups={};swingGroups={};local c,db=L.config,L.db;local cfg=db.shield
 local merged=cfg.enabled and db.health.enabled and cfg.displayMode==2
 for _,key in ipairs(keys)do
  local slot=L.slots[key]
  if slot and slot.meter then
   slot.baseOffset=slot.offset;slot.lease=nil;slot.compactGroup=nil;slot.layoutSource=nil;slot.layoutHeld=nil
   if slot.available and slot.source~=1 and slot.independentAnchor~=key then
    local side=slot.ownerEdge or(slot.offset<0 and-1 or 1)
    local owner=slot.physicalOwner or(slot.ownerCenter and slot.owner or slot.meter.kind)
    if merged and owner=='shield'then owner='health'end
    local groupKey=owner..side
    local independent=slot.independentAnchor and L.slots[slot.independentAnchor]
    local ownerWidth=independent and L.WidthFor(independent.source,independent.items,c)
     or db[slot.physicalOwner or slot.owner or slot.meter.kind].width
    local edge=slot.ownerCenter and(slot.ownerCenter-slot.meter.geometry.offset+side*ownerWidth/2)or side*db[slot.meter.kind].width/2
    local width=L.WidthFor(slot.source,slot.items,c)
    if not slot.ownerCenter and key=='shieldFree'and not merged and R.Shield.IsActive()then
     groupKey='shield'..side;edge=slot.offset-side*(c.gap+width/2)
    elseif not slot.ownerCenter and key=='shared'and not merged and R.Shield.IsActive()and db[slot.meter.kind].enabled==false then
     -- With its attached HP/mana hidden, the shield owns the inner boundary.
     side=-side;groupKey='shield'..side;edge=slot.offset-side*(c.gap+width/2)
    end
    local g=groups[groupKey]
    if not g then g={side=side,edge=edge,width=width,leases={},slots={},ordered={},placed={},owner=owner,meter=slot.meter,independent=independent};groups[groupKey]=g else g.width=math.max(g.width,width)end
    g.slots[#g.slots+1]=slot
    slot.compactGroup=g;slot.compactWidth=width
    if slot.source==9 then g.swing=slot elseif slot.source==2 then g.cast=slot end
    for _,item in ipairs(slot.items or{})do
     if item.type=='timer'then
      if item.source==9 then g.swing=slot elseif item.source==2 then g.cast=slot end
     end
    end
   end
  end
 end
 for _,g in pairs(groups)do
  if g.swing and g.cast and g.side*(g.cast.baseOffset-g.swing.baseOffset)>0 then
   swingGroups[#swingGroups+1]=g
  end
 end
end
local function move(slot,offset)
 if slot.offset==offset then return false end
 slot.offset=offset
 if slot.fill then for _,stroke in ipairs({slot.fill,slot.back})do
  local value=stroke.gate:GetValue();stroke.laneOffset=L.ContentOffset(slot,stroke.width);API.Layout(slot.proxy,stroke,1);stroke.gate:SetReverseFill(false);stroke.gate:SetValue(value)
 end end
 return true
end
local function closeSwingGaps()
 for _,g in ipairs(swingGroups)do
  local swing=g.swing
  local visible=swing.host and swing.host:IsShown()
  local shift=visible and 0 or g.side*(swing.compactWidth+L.config.gap)
  for _,slot in ipairs(g.slots)do
   if g.side*(slot.baseOffset-swing.baseOffset)>0 then
    slot.wantedOffset=slot.baseOffset-shift
   end
  end
 end
end
local function statusSize(slot,now,scale)
 if slot.castFadeOffset then return slot.castFadeReadout end
 local source,state=slot.playingSource or slot.source,slot.selected
 if (source==2 and not (R.CastFX and R.CastFX.result))or ((source==9 or source==10)and state and not state.ready and state.expires>now)then
  if not L.ValueWanted(slot.key,L.db[slot.meter.kind].textEnabled)then return 0 end
  return R.ReadoutCrossSize(slot.meter,true)
 end
 if L.DurationIconWanted and L.DurationIconWanted(slot,now,API.Preview())then
  local width=slot.activeWidth
  return R.ResourceIconSize(width,scale)+(slot.iconRing and 2*width or 0),true
 end
 return 0
end
local function outward(a,b)return a.outward<b.outward or(a.outward==b.outward and a.key<b.key)end
local function holdCycle(slot,source,now,castName,castStart,kind)
 local state=slot.selected
 local identity,finish,progress
 if source==2 then
  -- Keep the last native identity during the wait for a cast result event.
  if castName then identity,progress=castName,castStart
  elseif slot.layoutSource==2 then
   identity,progress,kind=slot.layoutIdentity,slot.layoutProgress,slot.layoutKind
  end
 elseif source==3 then
  finish=API.FiveSecondExpiry();identity=finish
 elseif source==12 or source==13 then
  progress=state and state.progress
 elseif state and state.duration and state.duration>0 and not state.ready then
  identity=state.cycle or state.id
  kind=state.kind
  finish=state.expires
 end
 local continuing=slot.layoutSource==source and slot.layoutItem==slot.currentItem
  and slot.layoutIdentity==identity and slot.layoutKind==kind
 local active
 if source==2 then
  active=identity~=nil
  continuing=continuing and slot.layoutProgress==progress
 elseif source==12 or source==13 then
  active=progress~=nil and(progress<1 or state.fillAlpha>0)
  continuing=continuing and progress and slot.layoutProgress and progress>=slot.layoutProgress
 else
  active=finish and finish>now
  continuing=continuing and slot.layoutFinish and slot.layoutFinish>now
 end
 slot.layoutSource=active and source or nil
 slot.layoutItem,slot.layoutIdentity,slot.layoutKind=slot.currentItem,identity,kind
 slot.layoutFinish,slot.layoutProgress=finish,progress
 return active and continuing
end
local function clearance(slot,other,gap,labelGap)
 local distance=(slot.activeWidth+other.activeWidth)/2+gap
 if slot.readoutCross>0 and other.readoutCross>0 then
  distance=math.max(distance,(slot.readoutCross+other.readoutCross)/2+labelGap)
 end
 return distance
end
local function spaceReadouts(g,now)
 local side,ordered=g.side,g.ordered
 local n,changed=0,false
 for _,slot in ipairs(g.slots)do
  if slot.compactActive then
   local source=slot.playingSource or slot.source
   local width=L.CurrentWidth(source)
   slot.activeWidth=width
   slot.contentShift=L.ContentOffset(slot,width)-slot.offset
   slot.outward=side*((slot.castFadeOffset or slot.wantedOffset)+slot.contentShift)
   n=n+1;ordered[n]=slot
  else
   slot.readoutCross=0
   if move(slot,slot.wantedOffset)then changed=true end
  end
 end
 for i=#ordered,n+1,-1 do ordered[i]=nil end
 if n==0 then return changed end
 if n>1 then table.sort(ordered,outward)end
 local m=g.meter
 local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
 local gap=3/math.max(.01,scale)
 local barEdge=side*g.edge
 local labelEdge
 local independent=g.independent
 if independent then
  if independent.readoutCross>0 then labelEdge=independent.readoutCross/2 end
 elseif g.owner==m.kind then
  local size=R.ReadoutCrossSize(m,false)
  if size>0 then
   labelEdge=side*R.MeterLabelOffset(m,size)+size/2
  end
 end
 local placed=g.placed
 local fixed=0
 for i=1,n do
  local slot=ordered[i]
  local size,icon=statusSize(slot,now,scale)
  slot.readoutCross,slot.layoutIcon=size,icon
  if slot.layoutHeld then
   slot.layoutPosition=side*(slot.offset+slot.contentShift)
   fixed=fixed+1;placed[fixed]=slot
  end
 end
 local reserve=L.config.compact or fixed>0
 for i=1,n do
  local slot=ordered[i]
  local half=slot.activeWidth/2
  local position=slot.castFadeOffset and slot.outward or math.max(slot.outward,barEdge+L.config.gap+half)
  local size,icon=slot.readoutCross,slot.layoutIcon
  if slot.layoutHeld then position=slot.layoutPosition end
  if size>0 then
   local edge=labelEdge
   local row=g.owner==m.kind and m.statusIcons
   if icon and row and row:IsVisible() and R.VisibleResourceMeter(m) and not m.geometry.horizontal then
    edge=math.max(edge or -math.huge,side*R.MeterLabelOffset(m,0)+row:GetWidth()/2)
   end
   if edge and not slot.layoutHeld then position=math.max(position,edge+gap+size/2)end
   if not reserve then labelEdge=math.max(labelEdge or -math.huge,position+size/2)end
  end
  if reserve and not slot.layoutHeld then
   -- Reserve the rendered positions before packing, including space consumed
   -- by readouts. A new timer can fit into a hole without displacing its neighbor.
   local prior
   repeat
    prior=position
    for j=1,fixed do
     local other=placed[j]
     local distance=clearance(slot,other,L.config.gap,gap)
     local lower,upper=other.layoutPosition-distance,other.layoutPosition+distance
     if position>lower and position<upper then position=upper end
    end
   until position==prior
   slot.layoutPosition=position
   fixed=fixed+1;placed[fixed]=slot
  end
  if not reserve then barEdge=math.max(barEdge,position+half)end
  if not slot.layoutHeld and move(slot,side*position-slot.contentShift)then changed=true end
 end
 for i=#placed,fixed+1,-1 do placed[i]=nil end
 return changed
end
local function innerEdge(m,side)
 local geo=m.geometry
 local curve=math.max(0,side*16*geo.curvature*geo.mirror)
 local body,label=-math.huge,-math.huge
 local heldNear,heldFar=math.huge,-math.huge
 if R.VisibleResourceMeter(m)then body=L.db[m.kind].width/2+curve end
 local size=R.ReadoutCrossSize(m,false)
 if size>0 then label=side*R.MeterLabelOffset(m,size)+size/2 end
 for _,slot in pairs(L.slots)do
  local anchored=slot.independentAnchor==slot.key
  if slot.meter==m and slot.available and(slot.compactGroup or anchored)and slot.compactActive then
   local cross=side*(slot.offset+slot.contentShift)
   body=math.max(body,cross+slot.activeWidth/2+curve)
   if slot.readoutCross and slot.readoutCross>0 then label=math.max(label,cross+slot.readoutCross/2)end
   if slot.layoutHeld then
    local half=math.max(slot.activeWidth/2+16*math.abs(geo.curvature*geo.mirror),(slot.readoutCross or 0)/2)
    heldNear=math.min(heldNear,cross-half);heldFar=math.max(heldFar,cross+half)
   end
  end
 end
 local origin=side*geo.offset
 return origin+body,origin+label,origin+heldNear,origin+heldFar
end
local function moveMeter(m,shift)
 if shift==m.readoutBankShift then return end
 m.readoutBankShift=shift
 local scale=m.root:GetScale()
 local x,y=L.db.parallelX/scale,L.db.parallelY/scale
 if m.geometry.horizontal then y=y-shift else x=x+shift end
 m.root:ClearAllPoints();m.root:SetPoint('CENTER',UIParent,'CENTER',x,y)
end
local function spaceBanks(heldHealth,heldMana)
 if R.IsUnlocked()then return end -- The user owns the drag anchor while arranging the group.
 local health,mana=R.meters.health,R.meters.mana
 local side=health.geometry.offset<mana.geometry.offset and 1 or -1
 local healthBody,healthLabel,healthNear,healthFar=innerEdge(health,side)
 local manaBody,manaLabel,manaNear,manaFar=innerEdge(mana,-side)
 local scale=health.root.GetEffectiveScale and health.root:GetEffectiveScale()or health.root:GetScale()
 local gap=3/math.max(.01,scale)
 local overlap=math.max(healthBody+manaBody,healthLabel+manaLabel)+gap
 local healthShift,manaShift=math.max(0,overlap/2),math.max(0,overlap/2)
 if heldHealth then healthShift=-side*(health.readoutBankShift or 0)end
 if heldMana then manaShift=side*(mana.readoutBankShift or 0)end
 if heldHealth and not heldMana then manaShift=math.max(0,overlap-healthShift)end
 if heldMana and not heldHealth then healthShift=math.max(0,overlap-manaShift)end
 -- If both banks are held and a new lane would intersect the other bank, make
 -- room on each bank's own side of the held bars. Counter the anchor movement
 -- on those bars so their rendered curves stay in place.
 local expanded=heldHealth and heldMana and overlap>healthShift+manaShift+.00001
 if expanded then
  local extra=(overlap-healthShift-manaShift)/2
  local healthLimit=math.min(healthNear-healthShift,manaShift-manaFar)
  local manaLimit=math.min(manaNear-manaShift,healthShift-healthFar)
  local healthExtra=math.max(extra,math.max(healthBody,healthLabel)-healthShift-healthLimit+gap)
  local manaExtra=math.max(extra,math.max(manaBody,manaLabel)-manaShift-manaLimit+gap)
  for _,key in ipairs(keys)do
   local lane=L.slots[key]
   if lane and lane.layoutHeld then
    local delta=lane.meter==health and side*healthExtra or -side*manaExtra
    move(lane,lane.offset+delta)
    if lane.castFadeOffset then lane.castFadeOffset=lane.offset end
   end
  end
  healthShift=healthShift+healthExtra;manaShift=manaShift+manaExtra
 end
 moveMeter(health,-side*healthShift);moveMeter(mana,side*manaShift)
 return expanded
end
function L.HoldCastLayout(result)
 if not L.enabled then return end
 for _,m in pairs(R.meters)do
  local cast=m.cast
  local slot=L.slots[cast.timerKey]
  if cast.laneOffset~=nil and cast.gate:IsShown()and slot and slot.meter==m then
   result.laneSlot=slot
   slot.castFadeOffset,slot.castFadeReadout=slot.offset,slot.readoutCross or 0
   return
  end
 end
end
local function compact(now)
 if E.CountSample then E.CountSample('resourceLayouts')end
 if not groups then buildGroups()end
 now=now or GetTime()
 local castSlot
 local fading=R.CastFX and R.CastFX.result
 local heldSlot=fading and fading.laneSlot
 local preview=API.Preview()
 local castRunning=API.CastRunning()
 local castName,castStart,_,castChannel
 if not preview and castRunning and not heldSlot then
  castName,castStart,_,castChannel=R.ReadActiveCast()
 end
 local heldHealth,heldMana
 -- Release first, so simultaneous starts see every available hole.
 for _,key in ipairs(keys)do local slot=L.slots[key]
  if slot and(slot.compactGroup or slot.independentAnchor==key)then
   local source=slot.playingSource or slot.source
   slot.compactActive=slot==heldSlot or source==2 and(preview or castRunning)or(source~=2 and slot.host and slot.host:IsShown())or false
   if slot~=heldSlot then slot.castFadeOffset,slot.castFadeReadout=nil,nil end
   slot.wantedOffset=slot.baseOffset
   if slot.independentAnchor==key then
    if source==11 and slot.comboHost and slot.comboHost:IsShown()then slot.compactActive=true end
    slot.activeWidth=L.CurrentWidth(source)
    slot.contentShift=0
    local root=slot.meter.root
    local scale=root.GetEffectiveScale and root:GetEffectiveScale()or root:GetScale()
    slot.readoutCross=slot.compactActive and statusSize(slot,now,scale)or 0
   end
   slot.layoutHeld=slot==heldSlot
   if slot.compactActive and not preview and not slot.layoutHeld then
    slot.layoutHeld=holdCycle(slot,source,now,castName,castStart,source==2 and castChannel or nil)
   else slot.layoutSource=nil end
   if slot.layoutHeld then
    if slot.meter.kind=='health'then heldHealth=true else heldMana=true end
   elseif slot.lease then slot.compactGroup.leases[slot.lease]=nil;slot.lease=nil end
  end
 end
 for _,key in ipairs(keys)do local slot=L.slots[key]
  if L.config.compact and slot and slot.compactGroup and slot.compactActive then
   local g=slot.compactGroup
   if not slot.lease then local n=1;while g.leases[n]do n=n+1 end;g.leases[n]=slot;slot.lease=n end
   local width=L.CurrentWidth(slot.playingSource or slot.source)
   slot.wantedOffset=g.edge+g.side*(L.config.gap+width/2+(slot.lease-1)*(g.width+L.config.gap))
  end
  if slot and slot.independentAnchor==key and not slot.layoutHeld then move(slot,slot.baseOffset)end
  if slot and slot.available and(slot.playingSource or slot.source)==2 and not castSlot then castSlot=slot end
 end
 if not L.config.compact then closeSwingGaps()end
 local displayedCast=heldSlot or castSlot
 local priorCastOffset=displayedCast and displayedCast.offset
 for _,g in pairs(groups)do spaceReadouts(g,now)end
 -- The lane offset and its meter anchor both contribute to the rendered position.
 local expanded=spaceBanks(heldHealth,heldMana)
 if expanded then
  for _,g in pairs(groups)do spaceReadouts(g,now)end
 end
 if displayedCast and displayedCast.offset~=priorCastOffset then
  if heldSlot then
   local m=heldSlot.meter
   for _,stroke in ipairs({m.cast,m.cast.track,m.cast.sparkStroke})do
    stroke.laneOffset=L.ContentOffset(heldSlot,stroke.width);API.Layout(m,stroke,1)
   end
  else
   L.routeDirty=true;L.RouteListCast(castSlot)
  end
  if expanded then R.CastFX.Tick(now)end
 end
end
L.UpdateCompaction=compact
local function hideMarker(stroke,key)
 local marker=stroke and stroke[key];if marker and marker.shown then marker.host:Hide();marker.shown=false end
end
-- The optional paladin twist reference retains its original presentation.
local function marker(stroke,key,f,parent,wanted)
 if not wanted or not stroke or not stroke.bounds then hideMarker(stroke,key);return end
 local m=stroke[key]
 if not m then
  m={};stroke[key]=m
  m.host=CreateFrame('Frame',nil,parent);m.host:SetAllPoints(parent);m.host:EnableMouse(false)
  m.line=m.host:CreateTexture(nil,'OVERLAY');m.line:SetTexture('Interface\\AddOns\\EpochModsStormscion\\Media\\Shield\\Segment.tga')
  m.line:SetBlendMode('BLEND') -- Feathered mask blends into the underlying fill.
  m.line:SetVertexColor(1,.72,.15,1)
 end
 local level=math.max(parent:GetFrameLevel(),stroke.clip:GetFrameLevel())+1
 if m.level~=level then m.host:SetFrameLevel(level);m.level=level end
 local scale=parent.GetEffectiveScale and parent:GetEffectiveScale()or 1;local px=1/math.max(.01,scale)
 local alpha=L.FillOpacity(stroke.timerKey)*.8
 if m.alpha~=alpha then m.line:SetAlpha(alpha);m.alpha=alpha end
 local width=stroke.width or 4
 if m.bounds~=stroke.bounds or m.f~=f or m.width~=width or m.scale~=scale then
  local half=.7*px
  local ax,ay,bx,by,tx,ty=API.CrossSection(stroke,f,2*half)
  if not ax then hideMarker(stroke,key);return end
  local dx,dy=bx-ax,by-ay;local length2=dx*dx+dy*dy
  local left=math.min(ax-tx*half,ax+tx*half,bx-tx*half,bx+tx*half)
  local right=math.max(ax-tx*half,ax+tx*half,bx-tx*half,bx+tx*half)
  local bottom=math.min(ay-ty*half,ay+ty*half,by-ty*half,by+ty*half)
  local top=math.max(ay-ty*half,ay+ty*half,by-ty*half,by+ty*half)
  -- Inverse affine UVs on a bounding region render the thin angled line
  -- on original335. Reuse the existing rounded mask and transparent margins.
  local function uv(x,y)
   local vx,vy=x-ax,y-ay
   return 6/128+116/128*(vx*dx+vy*dy)/length2,4/32+24/32*(.5+(vx*tx+vy*ty)/(2*half))
  end
  local a,b=uv(left,top);local c,d=uv(left,bottom);local e,g=uv(right,top);local h,i=uv(right,bottom)
  m.line:ClearAllPoints();m.line:SetPoint('BOTTOMLEFT',stroke.root,'CENTER',left,bottom)
  m.line:SetSize(right-left,top-bottom);m.line:SetTexCoord(a,b,c,d,e,g,h,i)
  m.bounds,m.f,m.width,m.scale=stroke.bounds,f,width,scale
  m.ax,m.ay,m.bx,m.by,m.tx,m.ty=ax,ay,bx,by,tx,ty;m.halfThickness=half
  m.x,m.y=(ax+bx)/2,(ay+by)/2
 end
 if not m.shown then m.host:Show();m.shown=true end
end
local function band(stroke,key,from,to,reverse,parent,wanted,opacity)
 if not wanted or not stroke or not stroke.bounds then hideMarker(stroke,key);return end
 local b=stroke[key]
 if not b then
  b={textures={}};stroke[key]=b;b.host=CreateFrame('Frame',nil,parent)
  b.host:SetAllPoints(parent);b.host:EnableMouse(false)
 end
 local level=math.max(parent:GetFrameLevel(),stroke.clip:GetFrameLevel())+1
 if b.level~=level then b.host:SetFrameLevel(level);b.level=level end
 local alpha=L.FillOpacity(stroke.timerKey)
 if b.alpha~=alpha then b.host:SetAlpha(alpha);b.alpha=alpha end
 API.Band(stroke,b,from,to,reverse,opacity)
 if not b.shown then b.host:Show();b.shown=true end
end
local function timing(stroke,length,reverse,parent,wanted)
 if not wanted or not stroke or not stroke.bounds then
  hideMarker(stroke,'timingZone');hideMarker(stroke,'endGlow');return
 end
 local span=math.min(1,.3/math.max(.00001,length))
 band(stroke,'timingZone',reverse and 0 or 1-span,reverse and span or 1,reverse,parent,true,.16)
 local g=stroke.bounds;local total=g.horizontal and g.right-g.left or g.top-g.bottom
 local scale=parent.GetEffectiveScale and parent:GetEffectiveScale()or 1
 local cap=math.min(1,3/math.max(.01,total*scale)) -- Three physical pixels, softly feathered.
 band(stroke,'endGlow',reverse and 0 or 1-cap,reverse and cap or 1,reverse,parent,true,.30)
end
local function readout(slot,now)
 local text=slot.swingText;local state=slot.selected;local s=L.db[slot.meter.kind]
 local wanted=slot.host and slot.host:IsShown()and state and state.duration>0 and not state.ready and state.expires>now and L.ValueWanted(slot.key,s.textEnabled)
 if not wanted then if text and text:IsShown()then text:Hide()end;return end
 if not text then text=slot.host:CreateFontString(nil,'OVERLAY');text:SetJustifyH('CENTER');slot.swingText=text end
 local r,g,b=slot.fill.laneColorR,slot.fill.laneColorG,slot.fill.laneColorB
 local alpha=L.FillOpacity(slot.key)
 if text.swingR~=r or text.swingG~=g or text.swingB~=b or text.swingA~=alpha then text:SetTextColor(r,g,b,alpha);text.swingR,text.swingG,text.swingB,text.swingA=r,g,b,alpha end
 if text.swingBounds~=slot.fill.bounds then
  text.swingX,text.swingY=API.EdgePoint(slot.fill,0)
  text.swingBounds=slot.fill.bounds
 end
 R.PlaceTimerReadout(text,slot.meter,slot.host,text.swingX,text.swingY,state.expires-now,true)
 if not text:IsShown()then text:Show()end
end
local function guides(now)
 local c=L.config;local on=c and c.timingGuides==true
 for _,m in pairs(R.meters)do
  local cast=m.cast;local duration=cast and cast.gate.resourceDuration
  local length=duration and duration.length or(API.Preview()and 2)
  local active=on and L.db.castEnabled and cast and cast.gate:IsShown()and(cast.active or API.Preview())and not(R.CastFX and R.CastFX.result)and length and length>0
  timing(cast,length,cast and cast.gate.resourceDirection==1,m.castLayer,active)
 end
 for _,slot in pairs(L.slots)do if slot.fill then
  local source=slot.playingSource or slot.source;local state=slot.selected
  local swing=L.enabled and(source==9 or source==10)and slot.host:IsShown()and(state or API.Preview())
  local length=state and state.duration>0 and state.duration or 2
  timing(slot.fill,length,false,slot.host,on and swing)
  local twist=swing and source==9 and c.sealTwistGuide and select(2,UnitClass('player'))=='PALADIN'and(not state or state.kind~='ranged')
  marker(slot.fill,'twistGuide',1-math.min(1,.4/length),slot.host,twist)
  if swing and state then readout(slot,now)elseif slot.swingText and slot.swingText:IsShown()then slot.swingText:Hide()end
 end end
end
local tick=L.Tick
L.Tick=function(now)local alive=tick(now);if L.enabled and L.db.enabled and not R.IsDisplaySuspended()then compact(now)end;guides(now);return alive end
local apply=L.Apply
L.Apply=function(...)
 local result=R.CastFX and R.CastFX.result
 if result then result.laneSlot=nil end
 groups=nil;local a,b=apply(...);guides(GetTime());return a,b
end
-- Route cold casts synchronously, before the frame can draw the old slot.
local function afterEvent(event,unit)
 if unit~='player'or event:sub(1,15)~='UNIT_SPELLCAST_'or not L.enabled or R.IsDisplaySuspended()then return end
 if event=='UNIT_SPELLCAST_DELAYED'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'then
  -- Pushback may revise the native start timestamp within the same cast.
  local name,start,_,channel=R.ReadActiveCast()
  for _,slot in pairs(L.slots)do
   if slot.layoutSource==2 and slot.layoutIdentity==name and slot.layoutKind==(channel or nil)then slot.layoutProgress=start end
  end
 end
 L.Tick(GetTime())
end
local native=R.events:GetScript('OnEvent')
R.events:SetScript('OnEvent',function(self,event,unit,...)native(self,event,unit,...);afterEvent(event,unit)end)
local handle=R.HandleEvent
R.HandleEvent=function(event,unit,...)handle(event,unit,...);afterEvent(event,unit)end
end

-- A restrained counterpart to the cast comet: sharp core, faint glow, short tail.
do
local E=EpochModsStormscion;local R=E and E.Resources;local L=R and R.TimerLanes
if not L then return end
local API=R.LaneAPI;local SPARK=[[Interface\CastingBar\UI-CastingBar-Spark]]
local function hide(slot)
 local fx=slot.swingFX;if fx and fx.shown then fx.host:Hide();fx.shown=false end
end
local function texture(parent)
 local t=parent:CreateTexture(nil,'OVERLAY');t:SetTexture(SPARK);t:SetBlendMode('ADD');t:Hide();return t
end
local function pool(slot)
 if slot.swingFX then return slot.swingFX end
 local host=CreateFrame('Frame',nil,slot.host);host:SetAllPoints(slot.host);host:SetFrameLevel(slot.fill.clip:GetFrameLevel()+4);host:EnableMouse(false)
 local fx={host=host,tail={}};slot.swingFX=fx
 -- Create the bright core last so it remains crisp above the softer artwork.
 fx.halo=texture(host);for i=1,3 do fx.tail[i]=texture(host)end;fx.head=texture(host)
 return fx
end
local function place(t,stroke,f,cross,along,r,g,b,alpha,center)
 local x,y
 if center then x,y=API.SparkPoint(stroke,f)else x,y=API.EdgePoint(stroke,f)end
 if not x then if t:IsShown()then t:Hide()end;return end
 if t.swingX~=x or t.swingY~=y or t.swingRoot~=stroke.root then
  t:ClearAllPoints();t:SetPoint('CENTER',stroke.root,'CENTER',x,y);t.swingX,t.swingY,t.swingRoot=x,y,stroke.root
 end
 local horizontal=stroke.bounds.horizontal;local width,height=horizontal and along or cross,horizontal and cross or along
 if t.swingWidth~=width or t.swingHeight~=height then t:SetSize(width,height);t.swingWidth,t.swingHeight=width,height end
 if t.swingR~=r or t.swingG~=g or t.swingB~=b or t.swingA~=alpha then
  t:SetVertexColor(r,g,b,alpha);t.swingR,t.swingG,t.swingB,t.swingA=r,g,b,alpha
 end
 if not t:IsShown()then t:Show()end
end
local function update(slot)
 local source=slot.playingSource or slot.source;local stroke=slot.fill
 local spark,strength=L.db and L.db.castSpark~=false,1
 if L.db and R.HorizontalTimers and R.HorizontalTimers.ResourceSpark then spark,strength=R.HorizontalTimers.ResourceSpark(L.db)end
 local wanted=L.enabled and L.db and L.db.enabled and spark and(source==9 or source==10)
  and stroke and stroke.bounds and slot.host:IsShown()and(slot.selected and not slot.selected.ready or API.Preview())
 if not wanted then hide(slot);return end
 local fx=pool(slot);local f=math.max(0,math.min(1,stroke.gate:GetValue()))
 local scale=fx.host.GetEffectiveScale and fx.host:GetEffectiveScale()or 1;scale=math.max(.01,scale)
 local px=1/scale;local width=stroke.width or L.config.width
 local alpha=L.FillOpacity(slot.key)*strength
 if fx.alpha~=alpha then fx.host:SetAlpha(alpha);fx.alpha=alpha end
 local r,g,b=stroke.laneColorR or 1,stroke.laneColorG or .15,stroke.laneColorB or .15
 place(fx.halo,stroke,f,width*1.8,7*px,r,g,b,.16,true)
 local bounds=stroke.bounds
 local length=bounds.horizontal and bounds.right-bounds.left or bounds.top-bounds.bottom
 local step=2/math.max(1,length*scale)
 for i,t in ipairs(fx.tail)do
  local at=f-i*step
  if at>=0 then place(t,stroke,at,width*(1-i*.12),3.5*px,r+(1-r)*.2,g+(1-g)*.2,b+(1-b)*.2,.23-i*.055)
  elseif t:IsShown()then t:Hide()end
 end
 place(fx.head,stroke,f,width*1.35,3*px,.85+.15*r,.85+.15*g,.85+.15*b,.72,true)
 if not fx.shown then fx.host:Show();fx.shown=true end
end
local function tick()
 for _,slot in pairs(L.slots)do if slot.fill then update(slot)end end
end
local originalTick=L.Tick
L.Tick=function(...)local alive=originalTick(...);tick();return alive end
local apply=L.Apply
L.Apply=function(...)local a,b=apply(...);tick();return a,b end
end

-- Pooled spell icons and optional duration rings use the existing lane scheduler.
do
local R=EpochModsStormscion.Resources;local L=R.TimerLanes;local API=R.LaneAPI
local builtinIcons={}
local spells={[4]=15271,[5]=17,[6]=6788}
function L.DurationIconArt(source,item,selection)
 if source==12 or source==13 then return L.BuiltinTimers[source].icon end
 local icon=selection and selection.icon or item and item.icon
 if icon or not spells[source]then return icon end
 if not builtinIcons[source]then builtinIcons[source]=select(3,GetSpellInfo(spells[source]))end
 return builtinIcons[source]
end
function L.DurationRingArt(slot,source,fraction)
 local a=slot.selected
 if L.config[slot.key..'IconMode']==1 then return end
 if (source==12 or source==13)and a then return L.DurationIconArt(source)end
 if L.config[slot.key..'IconRing'] and source>=4 and source<=7 and fraction>0 and a and a.duration>0 then
  return L.DurationIconArt(source,slot.currentItem,a)
 end
end
local tickers={[12]={tag='energy',duration=0},[13]={tag='mana',duration=0}}
function L.GetPowerTicker(source,now,preview)
 local timers=EpochModsStormscion.PlayerTimers
 local getter=timers and (source==12 and timers.GetEnergyTicker or source==13 and timers.GetManaTicker)
 local progress,fillAlpha,fullAlpha,gain,gainAlpha
 if preview then progress,fillAlpha,fullAlpha,gain,gainAlpha=.62,1,1,source==12 and 20 or 45,1
 elseif getter then progress,fillAlpha,fullAlpha,gain,gainAlpha=getter(now)end
 if not progress then return end
 local ticker=tickers[source]
 ticker.progress,ticker.fillAlpha,ticker.fullAlpha=progress,fillAlpha,fullAlpha
 ticker.gain,ticker.gainAlpha=gain,gainAlpha
 return ticker
end
local tickerColors={[12]={1,.85,.12},[13]={.10,.45,1}}
function L.PowerTickerColor(source)
 local timers=EpochModsStormscion.PlayerTimers
 local getter=timers and (source==12 and timers.GetEnergyTickerColor or source==13 and timers.GetManaTickerColor)
 local color=tickerColors[source]
 if getter then color[1],color[2],color[3]=getter()end
 return color
end
function L.SyncPowerTickers(enabled)
 local timers=EpochModsStormscion.PlayerTimers
 if not(timers and timers.SetResourceTickers)then return end
 local energy,mana=enabled and L.readoutEnergy or false,enabled and L.readoutMana or false
 if enabled then
  for _,slot in pairs(L.slots)do
   if slot.available then
    if slot.source==12 and L.BarAllowed(12,nil,nil,slot.key)then energy=true end
    if slot.source==13 and L.BarAllowed(13,nil,nil,slot.key)then mana=true end
    for _,item in ipairs(slot.items or{})do
     if item.type=='timer'then
      if item.source==12 and L.BarAllowed(12,item,nil,slot.key)then energy=true end
      if item.source==13 and L.BarAllowed(13,item,nil,slot.key)then mana=true end
     end
    end
   end
  end
 end
 timers.SetResourceTickers(energy,mana)
end
function L.WakePowerTicker()API.Wake()end
function L.PaintTickerFace(cell,size,gain,alpha,r,g,b,filled)
 local face=cell.tickerFace
 if not face then
  local disc=cell:CreateTexture(nil,'BACKGROUND')
  disc:SetTexture(R.ResourceIconBadge);disc:SetVertexColor(0,0,0,.96)
  disc:SetPoint('CENTER',cell,'CENTER')
  local text=cell:CreateFontString(nil,'OVERLAY')
  text:SetPoint('CENTER',cell,'CENTER')
  face={disc=disc,text=text};cell.tickerFace=face
 end
 if face.size~=size then face.disc:SetSize(size,size);face.size=size end
 if not filled and face.fill and face.fill:IsShown()then face.fill:Hide()end
 if not face.disc:IsShown()then face.disc:Show()end
 local text=face.text
 if gain and alpha and alpha>0 then
  if face.gain~=gain or face.fontSize~=size then
   local label=('+%d'):format(gain)
   local fontSize=math.min(size*.58,size*1.55/#label)
   EpochModsStormscion.CPA.Font(text,fontSize,'OUTLINE');text:SetText(label)
   face.gain,face.fontSize=gain,size
  end
  if face.r~=r or face.g~=g or face.b~=b then text:SetTextColor(r,g,b,1);face.r,face.g,face.b=r,g,b end
  if text:GetAlpha()~=alpha then text:SetAlpha(alpha)end
  if not text:IsShown()then text:Show()end
 elseif text:IsShown()then text:Hide()end
end
function L.HideTickerFace(cell)
 local face=cell.tickerFace
 if not face then return end
 if face.disc:IsShown()then face.disc:Hide();face.text:Hide()end
 if face.fill and face.fill:IsShown()then face.fill:Hide()end
end
local rows=32
local function paintArc(cell,mesh,layer,size,width,phase,r,g,b,alpha)
 local resized=mesh.size~=size or mesh.width~=width
 local moved=resized or mesh.phase~=phase
 local tinted=mesh.r~=r or mesh.g~=g or mesh.b~=b or mesh.alpha~=alpha
 if not (moved or tinted)then return end
 local outer,inner=size*.5+width,size*.5
 local height=2*outer/rows
 local angle=phase*2*math.pi
 local sine,cosine=math.sin(angle),math.cos(angle)
 for i=1,rows do
  local top=(i-1)*height
  local y=outer-top-height*.5
  local edge=math.sqrt(math.max(0,outer*outer-y*y))
  local opening=math.sqrt(math.max(0,inner*inner-y*y))
  for side=0,1 do
   local left,right
   if side==0 then left,right=opening,edge else left,right=-edge,-opening end
   if side==1 and phase<=.5 or phase==0 then right=left
   elseif (side==0 and phase<.5)or(side==1 and phase<1)then
    -- Clip each half against the sweep ray from twelve o'clock.
    if math.abs(cosine)<1e-6 then
     if sine*y<0 then right=left end
    elseif cosine>0 then right=math.min(right,sine*y/cosine)
    else left=math.max(left,sine*y/cosine)end
   end
   local index=2*i-1+side
   local strip=mesh[index]
   if strip and tinted then strip:SetVertexColor(r,g,b,alpha)end
   if right>left then
    if not strip then
     strip=cell:CreateTexture(nil,layer);strip:SetTexture(1,1,1,1);mesh[index]=strip
     strip:SetVertexColor(r,g,b,alpha)
    end
    if resized or strip.arcLeft~=left or strip.arcRight~=right then
     strip:ClearAllPoints()
     strip:SetPoint('TOPLEFT',cell,'TOPLEFT',outer+left,-top)
     strip:SetPoint('BOTTOMRIGHT',cell,'TOPLEFT',outer+right,-top-height)
     strip.arcLeft,strip.arcRight=left,right
    end
    if not strip:IsShown()then strip:Show()end
   elseif strip and strip:IsShown()then strip:Hide()end
  end
 end
 mesh.size,mesh.width,mesh.phase=size,width,phase
 mesh.r,mesh.g,mesh.b,mesh.alpha=r,g,b,alpha
end
function L.PaintDurationRing(cell,size,width,fraction,r,g,b,background,opacity,fillAlpha)
 local ring=cell.durationRing
 if not ring then ring={fill={},back={}};cell.durationRing=ring end
 local phase=math.max(0,math.min(96,math.floor(fraction*96+.5)))/96
 paintArc(cell,ring.back,'BACKGROUND',size,width,opacity>0 and 1 or 0,background[1],background[2],background[3],opacity)
 paintArc(cell,ring.fill,'BORDER',size,width,phase,r,g,b,fillAlpha or 1)
end
function L.HideDurationRing(cell)
 local ring=cell.durationRing
 if not ring then return end
 for _,mesh in pairs(ring)do
  if mesh.phase then
   for i=1,2*rows do if mesh[i]then mesh[i]:Hide()end end
   mesh.phase=nil
  end
 end
end
-- Same bottom-up crop of Circle.tga as the player's level medallion.
-- A texture on the cell keeps custom artwork and gain text in their own
-- layers without another frame, timer, or a mesh of individually drawn arcs.
function L.PaintTickerFill(cell,diameter,phase,r,g,b,fillAlpha,gain,gainAlpha,art)
 L.HideDurationRing(cell)
 if cell.readoutText and cell.readoutText:IsShown()then cell.readoutText:Hide()end
 local inset=math.min(1,diameter*.05)
 local size=diameter-2*inset
 if art then R.PaintResourceIcon(cell,art,size,inset)else R.HideResourceIcon(cell)end
 L.PaintTickerFace(cell,diameter,gain,gainAlpha,1,1,1,true)
 local face=cell.tickerFace
 local fill=face.fill
 if not fill then
  fill=cell:CreateTexture(nil,'OVERLAY');face.fill=fill
  fill:SetTexture(R.ResourceIconBadge)
 end
 local resized=face.diameter~=diameter
 if resized then
  face.diameter=diameter
  fill:ClearAllPoints();fill:SetPoint('BOTTOM',cell,'CENTER',0,-size*.5);fill:SetWidth(size)
 end
 local fraction=math.min(1,math.max(0,phase or 0))
 if resized or face.phase~=fraction then
  face.phase=fraction
  if fraction>0 then
   fill:SetHeight(size*fraction);fill:SetTexCoord(0,1,1-fraction,1)
  end
 end
 local opacity=(fillAlpha or 1)*(art and .62 or .82)
 if face.fillR~=r or face.fillG~=g or face.fillB~=b or face.fillAlpha~=opacity then
  fill:SetVertexColor(r,g,b,opacity)
  face.fillR,face.fillG,face.fillB,face.fillAlpha=r,g,b,opacity
 end
 if fraction>0 and opacity>0 then
  if not fill:IsShown()then fill:Show()end
 elseif fill:IsShown()then fill:Hide()end
end
local function hide(slot)
 local cell=slot.durationIcon
 if cell and cell:IsShown()then cell:Hide()end
end
function L.DurationIconWanted(slot,now,preview)
 local source=slot.playingSource or slot.source
 local a=slot.selected
 local mode=L.config[slot.key..'IconMode']
 if mode==1 and not L.config[slot.key..'Value']then return false end
 if slot.iconRing and slot.host:IsShown()then return true end
 return (source==3 and mode or source==4 or source==5 or source==6 or source==7 or mode==1 and (source==12 or source==13)) and L.enabled and L.db.enabled and slot.available and slot.meter
  and slot.fill and slot.host:IsShown()
  and (mode or L.IconAllowed(source,slot.currentItem,a)) and L.FillOpacity(slot.key)>.005
  and (preview or source==3 or source==12 or source==13 or (a and a.duration>0 and a.expires>now))
end
function L.UpdateDurationIcons(now)
 local enabled=L.enabled and L.db and L.db.enabled and (L.hasIconRing or L.hasExplicitIcons or L.DisplayMode('icon')~='off')
 if not enabled and not L.durationIconsVisible then return end
 L.durationIconsVisible=false
 local preview=API.Preview()
 for _,slot in pairs(L.slots)do
  local wanted=enabled and L.DurationIconWanted(slot,now,preview)
  local mode=L.config[slot.key..'IconMode']
  local icon=wanted and (slot.iconRing or L.DurationIconArt(slot.playingSource or slot.source,slot.currentItem,slot.selected)or (slot.playingSource==3 and L.BuiltinTimers[3].icon))
  if icon and mode==3 then icon=L.CustomIcon(L.config,slot.key,icon)end
  if not icon then hide(slot)
  else
   local cell=slot.durationIcon
   if not cell then
    cell=CreateFrame('Frame',nil,slot.host);slot.durationIcon=cell;cell:EnableMouse(false)
   end
   local level=slot.fill.clip:GetFrameLevel()+1
   if cell.level~=level then cell:SetFrameLevel(level);cell.level=level end
   local scale=slot.host:GetEffectiveScale()
   local size=R.ResourceIconSize(slot.fill.width,scale)
   local f=slot.fill.gate:GetValue()
   local ring=slot.iconRing
   local ticker=(slot.playingSource==12 or slot.playingSource==13)and slot.selected
   local width=ring and slot.fill.width or 0
   local diameter=size+2*width
   if cell.size~=diameter then
    cell:SetSize(diameter,diameter)
    cell.size=diameter
   end
   local fill=slot.fill
   local value=L.config[slot.key..'Value']
   if ticker and ring and L.config[slot.key..'TickerStyle']~=2 then
    L.PaintTickerFill(cell,diameter,ticker.progress,fill.laneColorR,fill.laneColorG,fill.laneColorB,
     ticker.fillAlpha,value~=false and ticker.gain,ticker.gainAlpha,(mode==3 or value==false)and icon)
   else
    if ticker and mode~=3 and value~=false then
     R.HideResourceIcon(cell)
     L.PaintTickerFace(cell,size,ticker.gain,ticker.gainAlpha,fill.laneColorR,fill.laneColorG,fill.laneColorB)
    else
     L.HideTickerFace(cell);if mode==1 then R.HideResourceIcon(cell)else R.PaintResourceIcon(cell,icon,size,width)end
    end
    local a=slot.selected
    local left=value and (preview and 8 or a and a.expires and math.ceil(a.expires-now)or slot.playingSource==3 and math.ceil(API.FiveSecondExpiry()-now))
    L.PaintReadoutValue(cell,size,not ticker and left and left>0 and left or ticker and mode==3 and value~=false and ticker.gain,ticker)
    if ring then
     local back,opacity=L.Backdrop(slot.key)
     L.PaintDurationRing(cell,size,width,f,fill.laneColorR,fill.laneColorG,fill.laneColorB,back,opacity,ticker and ticker.fillAlpha)
    else L.HideDurationRing(cell)end
   end
   -- A status-style readout at the fixed low end, never the moving fill tip.
   if cell.bounds~=slot.fill.bounds or cell.placedSize~=diameter then
    local x,y=API.SparkPoint(slot.fill,0)
    if x then
     y=y-diameter/2-3
     cell:ClearAllPoints();cell:SetPoint('CENTER',slot.host,'CENTER',x,y)
     cell.x,cell.y,cell.bounds,cell.placedSize=x,y,slot.fill.bounds,diameter
    end
   end
   local alpha=L.FillOpacity(slot.key)*(slot.flashAlpha or 1)
   if ticker then alpha=alpha*math.max(ticker.fullAlpha,ticker.gainAlpha or 0)end
   if cell.alpha~=alpha then cell:SetAlpha(alpha);cell.alpha=alpha end
   if not cell:IsShown()then cell:Show()end
   L.durationIconsVisible=true
  end
 end
end
local tick=L.Tick
L.Tick=function(now)local alive=tick(now);L.UpdateDurationIcons(now);return alive end
local apply=L.Apply
L.Apply=function(...)local a,b=apply(...);L.UpdateDurationIcons(GetTime());return a,b end
end

-- A bottom readout owns its playlist, never an invisible segment or timer ribbon.
do
local E=EpochModsStormscion
local R=E.Resources
local L,API=R.TimerLanes,R.LaneAPI
local empty={}
local mana={DRUID=true,PRIEST=true,MAGE=true,WARLOCK=true,PALADIN=true,HUNTER=true,SHAMAN=true}
local melee={DRUID=true,ROGUE=true,WARRIOR=true,PALADIN=true,SHAMAN=true,DEATHKNIGHT=true,HUNTER=true}
local ringSources={[3]=true,[4]=true,[5]=true,[6]=true,[12]=true,[13]=true}
local hints={
 [2]='Follow casts and channels. Placement is shared with Cast & Swing.',
 [3]='Count down the five-second rule after spending mana.',
 [4]='Follow the Spirit Tap buff.',[5]='Track the remaining time on Power Word: Shield.',
 [6]='Track the Weakened Soul debuff.',[9]='Time your next weapon swing.',
 [10]='Time the current target’s next swing.',[11]='Show points on your current target.',
 [12]='Follow energy regeneration in energy forms.',[13]='Follow the mana regeneration cycle.',
}
function L.TimerSuggested(source,class)
 class=class or (UnitClass and select(2,UnitClass('player')))
 if not class then return true end
 if source==2 or source==3 or source==13 then return mana[class]or false end
 if source==11 or source==12 then return class=='DRUID'or class=='ROGUE'end
 if source==4 or source==5 or source==6 then return class=='PRIEST'end
 if source==9 or source==10 then return melee[class]or false end
 return true
end
function L.TimerChoices(bottom,all,adding)
 local choices={}
 for _,source in ipairs(L.BuiltinTimerOrder)do
  if (not bottom or ringSources[source])and(all or L.TimerSuggested(source))then
   local timer=L.BuiltinTimers[source]
   choices[#choices+1]={value=source,label=timer.name,icon=timer.icon or(timer.id and GetSpellInfo and select(3,GetSpellInfo(timer.id))),hint=hints[source]}
  end
 end
 if not adding then choices[#choices+1]={value=8,label='Custom spell or priority list',icon=[[Interface\Icons\INV_Misc_Book_09]],hint='Choose a buff or debuff. The first active entry wins.'}end
 choices[#choices+1]={value='more',label=all and'Class suggestions'or'Show all',separator=true,hint='Include other classes and server-specific builds.'}
 return choices
end
local function find(c,key)
 for i,d in ipairs(c.readouts or empty)do if d.key==key then return d,i end end
end
function L.IsReadout(key)return type(key)=='string'and key:match('^readout[A-L]$')and find(L.GetSettings(),key)~=nil end
function L.CustomIcon(c,key,fallback)
 local id=tonumber(c[key..'IconSpell'])
 if id and id>0 and GetSpellInfo then return select(3,GetSpellInfo(id))or fallback end
 return fallback
end
function L.PaintReadoutValue(cell,size,value,ticker,fontSize)
 local text=cell.readoutText
 if not value then if text and text:IsShown()then text:Hide()end;return end
 if not text then text=cell:CreateFontString(nil,'OVERLAY');text:SetPoint('CENTER',cell,'CENTER');cell.readoutText=text end
 if cell.valueSize~=size or cell.valueFontSize~=fontSize then
  E.CPA.Font(text,fontSize or math.min(14,math.max(8,math.floor(size*.55))),'OUTLINE')
  cell.valueSize,cell.valueFontSize=size,fontSize
 end
 if value~=cell.lastValue or ticker~=cell.lastTicker then
  text:SetText(ticker and ('+%d'):format(value)or tostring(value));cell.lastValue=value;cell.lastTicker=ticker
 end
 if not text:IsShown()then text:Show()end
end
local pool,live={},{}
local banks={left={slots={},placed={}},right={slots={},placed={}}}
local sides={'left','right'}
local function clamp(v,min,max,default)return math.max(min,math.min(max,tonumber(v)or default))end
local horizontalGap=4
local maxSize,maxGap=48,24
L.ReadoutMaxDepth=maxSize+maxGap
local function readoutDimensions(c,key)
 return clamp(c[key..'Size'],14,maxSize,22),clamp(c[key..'Gap'],0,maxGap,4)
end
function L.ReadoutDrop(slot)return slot.gap+slot.size/2 end
function L.CenterReadoutRow(slots)
 local width=0
 for i,s in ipairs(slots)do
  if i>1 then width=width+horizontalGap end
  s.defaultOffset=width+s.size/2
  width=width+s.size
 end
 for _,s in ipairs(slots)do s.defaultOffset=s.defaultOffset-width/2 end
end
local function anchorMeter(anchor)
 if anchor=='shield'and L.db then
  local cfg=L.db.shield
  local merged=cfg.enabled and cfg.displayMode==2 and L.db.health.enabled
  return R.meters[(not merged and cfg.attach==2)and'mana'or'health']
 end
 local lane=anchor and L.slots[anchor]
 return R.meters[anchor]or(lane and lane.meter)
end
local function sideOf(d)
 local m=anchorMeter(d.anchor)
 if m and m.geometry then return m.geometry.offset<0 and'left'or'right'end
 return d.side
end
local function placedSlot(d)
 local s=pool[d.key]
 if s and s.definition==d and s.xOffset~=nil then return s end
end
function L.AddReadout(side,source)
 if side~='left'and side~='right'then return false,'Choose a side.'end
 if source~=8 and not ringSources[source]then return false,'Choose a duration or power cycle.'end
 local c=L.GetSettings()
 c.readouts=c.readouts or{}
 local key
 for i=1,12 do local name='readout'..string.char(64+i);if not find(c,name)then key=name;break end end
 if not key then return false,'Remove a readout before adding another.'end
 c.enabled=true
 c[key..'Source']=8
 c[key..'Items']=source==8 and{}or{{type='timer',source=source}}
 c[key..'Size']=22;c[key..'Gap']=4;c[key..'Value']=true;c[key..'IconMode']=2
 c[key..'Visibility']=1;c[key..'IconRing']=true
 c.readouts[#c.readouts+1]={key=key,side=side}
 if L.EnsureEditorSection then L.EnsureEditorSection(key)end
 local ok,msg=R.ApplySettings()
 if ok==false then return ok,msg end
 return true,key
end
function L.SetReadoutAnchor(key,anchor,center)
 local c=L.GetSettings();local d=find(c,key)
 if not d then return false,'Readout unavailable.'end
 if anchor and anchor~='health'and anchor~='mana'and anchor~='shield'and not c[anchor..'Source']then return false,'Bar unavailable.'end
 local slot=placedSlot(d)
 d.side=sideOf(d)
 if slot and d.anchor~=anchor then slot.anchorKey=nil end
 d.anchor=anchor
 if anchor or center then d.offset=nil
 elseif slot then d.offset=slot.xOffset end
 return R.ApplySettings()
end
function L.DetachReadouts(anchor)
 local c=L.GetSettings()
 for _,d in ipairs(c.readouts or empty)do
  if d.anchor==anchor then
   local slot=placedSlot(d)
   if slot then d.offset=slot.xOffset end
   d.side=sideOf(d)
   d.anchor=nil
  end
 end
end
function L.ChangeReadout(key,action)
 local c=L.GetSettings();local d,i=find(c,key)
 if not d then return false,'Readout unavailable.'end
 if action=='remove'then
  table.remove(c.readouts,i)
  for _,suffix in ipairs({'Source','Items','Custom','Size','Value','IconMode','IconSpell','IconRing','TickerStyle','Gap','Visibility','DisabledSource'})do c[key..suffix]=nil end
 elseif action=='transfer'then
  d.side=sideOf(d)=='left'and'right'or'left';d.anchor=nil;d.offset=nil
 elseif action=='toggle'then c[key..'Source']=c[key..'Source']==1 and 8 or 1;c[key..'DisabledSource']=8
 elseif action==1 or action==-1 then
  local j=i+action
  local side=sideOf(d)
  while c.readouts[j]and sideOf(c.readouts[j])~=side do j=j+action end
  if not c.readouts[j]then return false,'Already at the edge.'end
  local other=c.readouts[j]
  d.side,other.side=side,side
  d.anchor,other.anchor=other.anchor,d.anchor;d.offset,other.offset=other.offset,d.offset
  c.readouts[i],c.readouts[j]=other,d
 else return false,'Unknown readout action.'end
 return R.ApplySettings()
end
function L.ReadoutModel(c,side,items)
 local rows={}
 for _,d in ipairs(c.readouts or empty)do
  local here=d.side==side
  if d.anchor then
   here=false
   for _,bar in ipairs(items)do if bar.key==d.anchor then here=true;break end end
   if not here and sideOf(d)==side then here=true end
  end
  if here then
   local entry=(L.GetItems(d.key)or empty)[1]
   local source=entry and entry.source
   local size,gap=readoutDimensions(c,d.key)
   rows[#rows+1]={kind='readout',key=d.key,label=entry and L.ItemName(entry)or'Choose a spell',anchor=d.anchor,
    enabled=c[d.key..'Source']~=1,icon=entry and entry.icon or[[Interface\Icons\INV_Misc_QuestionMark]],
    color=entry and L.ItemColor(entry)or c.powerColor,gain=source==12 and 20 or source==13 and 45 or nil,
    size=size,gap=gap,offset=d.offset,showValue=c[d.key..'Value']~=false}
  end
 end
 return rows
end
function L.HideReadouts()
 for _,s in pairs(live)do if s.cell:IsShown()then s.cell:Hide()end end
end
local function activeLane(slot)
 return slot.available and slot.compactActive and slot.source~=1
end
local function anchorCenter(s,bank)
 local key=s.definition.anchor
 if not key then return end
 if key=='shield'then return bank.shieldCenter end
 if R.meters[key]then return 0 end
 local lane=L.slots[key]
 if not lane or lane.meter~=bank.meter then return end
 local base=lane.baseOffset or lane.offset
 if s.anchorKey~=key or s.anchorOwner~=lane.meter or s.anchorBase~=base then
  s.anchorKey,s.anchorOwner,s.anchorBase,s.anchorOffset=key,lane.meter,base,base
 end
 -- A dormant bar keeps its last live center until it renders again.
 if activeLane(lane)then
  s.anchorOffset=L.ContentOffset(lane,lane.activeWidth or L.CurrentWidth(lane.playingSource or lane.source))
 end
 return s.anchorOffset
end
local function snap(value,scale)return math.floor(value*scale+.5)end
local function clearance(a,b,scale)
 return math.ceil(((a.size+b.size)/2+horizontalGap)*scale)
end
local function placeSlot(s,placed,scale)
 local wanted=s.wanted
 local best,distance,index
 local limits=s.rightLimits
 local upper=math.huge
 limits[#placed+1]=upper
 for i=#placed,1,-1 do
  local other=placed[i]
  upper=math.min(upper,other.center-clearance(s,other,scale))
  limits[i]=upper
 end
 local lower=-math.huge
 for i=1,#placed+1 do
  upper=limits[i]
  if lower<=upper then
   local center=math.max(lower,math.min(wanted,upper))
   local delta=math.abs(center-wanted)
   if not distance or delta<distance then best,distance,index=center,delta,i end
  end
  local other=placed[i]
  if other then lower=math.max(lower,other.center+clearance(s,other,scale))end
 end
 s.center=best
 table.insert(placed,index,s)
end
-- Position fixed attachments first in live frames and both preview sizes.
function L.ArrangeReadoutRow(slots,placed,scale)
 for i=#placed,1,-1 do placed[i]=nil end
 for _,s in ipairs(slots)do if s.fixed then placeSlot(s,placed,scale)end end
 for _,s in ipairs(slots)do if not s.fixed then placeSlot(s,placed,scale)end end
end
local function horizontalBounds(bank)
 local m=bank.meter
 local cfg=L.db[m.kind]
 local first,last=math.huge,-math.huge
 if cfg.enabled then first,last=-cfg.width/2,cfg.width/2 end
 if bank.shieldWidth then
  first=math.min(first,bank.shieldCenter-bank.shieldWidth/2)
  last=math.max(last,bank.shieldCenter+bank.shieldWidth/2)
 end
 for _,key in ipairs(L.keys)do
  local lane=L.slots[key]
  if lane and lane.meter==m and activeLane(lane)then
   local width=lane.activeWidth or L.CurrentWidth(lane.playingSource or lane.source)
   local center=L.ContentOffset(lane,width)
   local half=math.max(width,lane.readoutCross or 0)/2
   first,last=math.min(first,center-half),math.max(last,center+half)
  end
 end
 if first==math.huge then return end
 local curve=16*m.geometry.curvature*m.geometry.mirror
 return first+math.min(0,curve),last+math.max(0,curve)
end
local function bankReadoutEdge(m,cfg,edge,scale)
 if not cfg.enabled or not cfg.textEnabled then return edge end
 local first=m.segments[1].bar
 local g=m.geometry
 local center=g.horizontal and -g.offset or -(R.SegmentCount(L.db.segmentCount)-1)*g.spacing/2
 local barBottom=center-first:GetHeight()/2
 local offset=cfg.textY or 0
 local textTop=g.horizontal and (center+snap(offset+cfg.fontSize*cfg.textScale/200,scale)/scale)
  or (barBottom+snap(offset-2,scale)/scale)
 local height=R.ReadoutHeight(m,cfg)
 if height>0 then edge=math.min(edge,textTop-height)end
 local icons=m.statusIcons
 if icons and icons:IsShown()and icons.anchorY then
  local top=icons.anchor==m.text and textTop or barBottom
  edge=math.min(edge,top+icons.anchorY-icons:GetHeight())
 end
 return edge
end
local function measureRow(bank)
 local m,slots=bank.meter,bank.slots
 if not m or #slots==0 then return end
 local g,root=m.geometry,m.root
 local scale=root:GetEffectiveScale()
 local x,y=L.Point(m,0,0)
 local cfg=L.db[m.kind]
 if g.horizontal then x,y=0,-g.offset-(bank.lastEdge or 0)end
 y=bankReadoutEdge(m,cfg,y,scale)
 local dirty=bank.dirty or bank.scale~=scale
 for _,s in ipairs(slots)do
  local d=s.definition
  local anchor=anchorCenter(s,bank)
  local fixed=anchor~=nil or d.offset~=nil
  local offset=(anchor and (g.horizontal and 0 or anchor))or d.offset or s.defaultOffset
  local wanted=snap(x+offset,scale)
  if s.wanted~=wanted or s.fixed~=fixed then
   s.wanted,s.fixed=wanted,fixed
   dirty=true
  end
 end
 if dirty then
  L.ArrangeReadoutRow(slots,bank.placed,scale)
  bank.dirty,bank.scale=false,scale
 end
 for _,s in ipairs(slots)do
  local center=snap(y-L.ReadoutDrop(s),scale)/scale
  if center+s.size/2>y+1e-7 then center=center-1/scale end
  s.x,s.y=s.center/scale,center
  s.xOffset=s.x-x
 end
end
local function separateRows(left,right,horizontal)
 -- Both roots start at the group origin. Lane compaction shifts them apart.
 local shift=(right.meter.readoutBankShift or 0)-(left.meter.readoutBankShift or 0)
 local dx,dy=shift,0
 local moveLeft,moveRight=0,0
 local leftScale,rightScale=left.meter.root:GetEffectiveScale(),right.meter.root:GetEffectiveScale()
 if horizontal then
  dx,dy=0,-shift
  if right.firstEdge then
   local top=dy-right.meter.geometry.offset-right.firstEdge
   local bottom=dy-right.meter.geometry.offset-right.lastEdge
   local start=L.Point(right.meter,0,0)
   local colliding=false
   for _,s in ipairs(left.slots)do
    local half=s.size/2+horizontalGap
    if s.x+half>start and s.x-half< -start then
     local drop=L.ReadoutDrop(s)
     if s.y+drop>bottom and s.y-drop<top then colliding=true end
     moveLeft=math.max(moveLeft,s.y+drop-bottom)
    end
   end
   moveLeft=colliding and math.ceil(moveLeft*leftScale)/leftScale or 0
  end
 end
 local colliding=false
 for _,a in ipairs(left.slots)do
  for _,b in ipairs(right.slots)do
   local half=(a.size+b.size)/2
   if math.abs(a.x-b.x-dx)<half+horizontalGap then
    local space=half+math.max(a.gap,b.gap)
    local difference=b.y+dy-(a.y-moveLeft)
    if math.abs(difference)<space then colliding=true end
    moveRight=math.max(moveRight,difference+space)
   end
  end
 end
 return moveLeft,colliding and math.ceil(moveRight*rightScale)/rightScale or 0
end
local function anchorRow(bank,shift)
 local root=bank.meter.root
 local rootScale=root:GetScale()
 for _,s in ipairs(bank.slots)do
  local cell=s.cell
  local px,py=s.x,s.y-shift
  if cell:GetScale()~=rootScale then cell:SetScale(rootScale)end
  if cell:GetWidth()~=s.size then cell:SetSize(s.size,s.size)end
  if s.pointRoot~=root or s.pointX~=px or s.pointY~=py then
   cell:ClearAllPoints()
   cell:SetPoint('CENTER',root,'CENTER',px,py)
   s.pointRoot,s.pointX,s.pointY=root,px,py
  end
 end
end
local function updatePlacement()
 local left,right=banks.left,banks.right
 if not left.meter or not right.meter then return end
 local horizontal=left.meter.geometry.horizontal
 if horizontal then
  left.firstEdge,left.lastEdge=horizontalBounds(left)
  right.firstEdge,right.lastEdge=horizontalBounds(right)
 end
 measureRow(left);measureRow(right)
 local moveLeft,moveRight=separateRows(left,right,horizontal)
 anchorRow(left,moveLeft);anchorRow(right,moveRight)
end
local function refreshSources()
 local inCombat
 local auras,energy,mana,wakeAuras=false,false,false,false
 for _,s in pairs(live)do
  local watching=s.paintable
  if watching and (s.visibility==2 or s.visibility==3)then
   if inCombat==nil then inCombat=not not UnitAffectingCombat('player')end
   watching=inCombat==(s.visibility==2)
  end
  if watching and s.auras then auras=true;wakeAuras=wakeAuras or not s.watching end
  if watching and s.energy then energy=true end
  if watching and s.mana then mana=true end
  s.watching=watching
 end
 local powerChanged=energy~=L.readoutEnergy or mana~=L.readoutMana
 L.readoutAuras,L.readoutEnergy,L.readoutMana=auras,energy,mana
 return powerChanged,wakeAuras
end
function L.ConfigureReadouts(c,enabled)
 L.HideReadouts()
 L.hasExplicitIcons=false
 for _,key in ipairs(L.keys)do if c[key..'IconMode']then L.hasExplicitIcons=true;break end end
 for k in pairs(live)do live[k]=nil end
 L.readoutCount=0;L.readoutAuras=false;L.readoutEnergy=false;L.readoutMana=false
 if not enabled or R.IsDisplaySuspended()or not c.readouts or #c.readouts==0 then return end
 for _,d in ipairs(c.readouts)do
  local k=d.key
  if type(k)=='string'and k:match('^readout[A-L]$')and c[k..'Source']==8 and not live[k]then
   local s=pool[k]
   if not s then
    s={key=k,bottom=true,candidates={},rightLimits={},cell=CreateFrame('Frame',nil,R.VisualParent())}
    s.cell:EnableMouse(false);pool[k]=s
   end
   if s.definition~=d then
    s.anchorKey,s.xOffset=nil,nil
   end
   s.definition=d;s.items=s.items or{}
   for i=#s.items,1,-1 do s.items[i]=nil end
   for _,item in ipairs(L.GetItems(k)or empty)do
    if item.type=='spell'or ringSources[item.source]then s.items[#s.items+1]=item end
    if #s.items==40 then break end
   end
   s.size,s.gap=readoutDimensions(c,k)
   s.visibility=c[k..'Visibility']
   s.paintable=#s.items>0 and (c[k..'Value']~=false or c[k..'IconMode']~=1 or c[k..'IconRing']~=false)
   s.lastItem,s.watching=nil,nil
   s.auras,s.energy,s.mana=false,false,false
   live[k]=s;L.readoutCount=L.readoutCount+1
   for _,item in ipairs(s.items)do
    if item.type=='spell'then s.auras=true
    elseif item.source==12 then s.energy=true
    elseif item.source==13 then s.mana=true
    elseif item.source~=3 then s.auras=true end
   end
  end
 end
 refreshSources()
end
function L.PlaceReadouts()
 if L.readoutCount==0 then return end
 local shield=L.GetLayout().shieldPlacement
 for _,side in ipairs(sides)do
  local bank=banks[side]
  local m=R.meters[((side=='left')~=(L.db.parallelSwapped==true))and'health'or'mana']
  bank.meter,bank.dirty=m,true
  bank.shieldCenter,bank.shieldWidth=nil,nil
  if shield and (shield.merged and m.kind=='health'or not shield.merged and side==shield.side)then
   bank.shieldCenter=shield.merged and 0 or shield.position-m.geometry.offset
   if R.Shield.IsActive()and not shield.merged then bank.shieldWidth=L.db.shield.width end
  end
  local slots=bank.slots
  for i=#slots,1,-1 do slots[i]=nil end
  for _,d in ipairs(L.config.readouts)do
   local s=live[d.key]
   if s and s.definition==d and sideOf(d)==side then
    s.side=side
    slots[#slots+1]=s
   end
  end
  L.CenterReadoutRow(slots)
 end
end
function L.ResetReadoutAuras()
 for _,s in pairs(live)do for i in pairs(s.candidates)do s.candidates[i]=nil end end
end
function L.ScanReadoutAura(aura,id,harmful)
 for _,s in pairs(live)do if s.watching and s.auras then L.ScanListAura(s,aura,id,harmful)end end
end
-- One renderer for the live row, setup sample and interactive editor.
function L.PaintBottomReadout(cell,c,k,diameter,icon,col,ticker,f,left,gain,gainAlpha,fillAlpha)
 local mode=c[k..'IconMode']
 local show=c[k..'Value']~=false
 local progress=c[k..'IconRing']~=false
 if ticker and progress and c[k..'TickerStyle']~=2 then
  local art=(mode==3 or mode==2 and not show)and icon
  L.PaintTickerFill(cell,diameter,f,col[1],col[2],col[3],fillAlpha,show and gain,gainAlpha,art)
  return
 end
 local width=progress and math.min(diameter*.2,math.max(2,math.floor(diameter*.11)))or 0
 local size=diameter-2*width
 if ticker and show and mode==2 then
  R.HideResourceIcon(cell);L.PaintTickerFace(cell,size,gain,gainAlpha,col[1],col[2],col[3])
 else
  L.HideTickerFace(cell)
  if mode==1 then R.HideResourceIcon(cell)else R.PaintResourceIcon(cell,icon,size,width)end
 end
 local value=show and (not ticker and left>0 and math.ceil(left)or ticker and mode~=2 and gain)
 L.PaintReadoutValue(cell,size,value,ticker)
 if width>0 then L.PaintDurationRing(cell,size,width,f,col[1],col[2],col[3],c.backdropColor,c.backdropOpacity/100,ticker and fillAlpha)
 else L.HideDurationRing(cell)end
end
local function draw(s,now,preview,steady)
 local c,k,cell=L.config,s.key,s.cell
 if not s.paintable or not (preview or s.watching)then if cell:IsShown()then cell:Hide()end;return end
 local item,a=L.SelectListItem(s,now,preview)
 if not item or not a then if cell:IsShown()then cell:Hide()end;return end
 if item~=s.lastItem then
  s.lastItem=item;s.color=L.ItemColor(item)
  s.art=c[k..'IconMode']==3 and L.CustomIcon(c,k)or nil
 end
 local col=s.color
 local ticker=item.source==12 or item.source==13
 local left=preview and 8 or a.duration>0 and math.max(0,a.expires-now)or 0
 local f=ticker and a.progress or preview and .65 or a.duration>0 and math.min(1,left/a.duration)or 1
 L.PaintBottomReadout(cell,c,k,s.size,s.art or a.icon or item.icon,col,ticker,f,left,a.gain,a.gainAlpha,a.fillAlpha)
 local alpha=ticker and math.max(a.fullAlpha or 0,a.gainAlpha or 0)or 1
 if cell:GetAlpha()~=alpha then cell:SetAlpha(alpha)end
 if not cell:IsShown()then cell:Show()end
 return not steady and not preview and (ticker or left>0)
end
function L.TickReadouts(now,preview,steady)
 local alive=false
 for _,s in pairs(live)do if draw(s,now,preview,steady)then alive=true end end
 return alive
end
L.readoutSlots=live
local tick=L.Tick
L.Tick=function(now)
 local enabled=L.readoutCount and L.readoutCount>0 and L.enabled and L.db.enabled and not R.IsDisplaySuspended()
 if enabled then
  local powerChanged,wakeAuras=refreshSources()
  if powerChanged then L.SyncPowerTickers(true)end
  if wakeAuras then L.Scan()end
 end
 local alive=tick(now)
 if enabled then updatePlacement()end
 return alive
end
local syncPowerTickers=L.SyncPowerTickers
L.SyncPowerTickers=function(enabled)
 syncPowerTickers(enabled and not R.IsDisplaySuspended())
end
local suspend=R.Shield.Suspend
R.Shield.Suspend=function(...)
 if R.IsDisplaySuspended()then
  L.HideReadouts()
  L.readoutAuras,L.readoutEnergy,L.readoutMana=false,false,false
  L.SyncPowerTickers(false)
 end
 return suspend(...)
end
end

-- Five target-bound points, sharing lane positions and the sleeping scheduler.
-- Native UVs/artwork: original 3.3.5 FrameXML ComboFrame.xml. No native hooks.
do
local E=EpochModsStormscion;local R=E.Resources;local L=R.TimerLanes;local API=R.LaneAPI
local N={state={duration=0,expires=0,tag='combo',points=0},starts={}}
R.ComboPoints=N
local keys=L.keys
local native=[[Interface\ComboFrame\ComboPoint]]
local circle=[[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]]
local numberStyle=3
N.numberStyle=numberStyle
-- The native atlas has transparent padding around the painted points.
local nativeArtScale=1.25
local function overhang(style,horizontal)
 return style==1 and(horizontal and 2/3 or 5/6)*nativeArtScale or .7
end
function N.NativeArtBounds(size,ready)
 local artSize=size*nativeArtScale
 local width=ready and artSize*2/3 or artSize
 return width,artSize*4/3,-width/2,size/2+(artSize-size)*2/3
end
function N.CustomCircleFillSize(size,scale)
 return size-2*math.min(size*.12,.8*(scale or 1))
end
function N.StyleCustomCircleBorder(texture,alpha)
 texture:SetTexture(circle)
 texture:SetTexCoord(0,1,0,1)
 texture:SetVertexColor(0,0,0,alpha)
end
function N.PointLayout(size,span,style,horizontal,compact,extra)
 local edge=overhang(style,horizontal)
 -- Fit four center intervals and the outer artwork, even on a short meter.
 size=math.min(size,span/(4+2*edge))
 local inset=size*edge
 local pitch=(span/2-inset)/2
 if compact then pitch=math.min(pitch,size*(style==1 and 1.18 or 1.25))end
 return size,pitch+(extra or 0)
end
function N.PointBend(along,span,amplitude)
 local distance=math.abs(along)
 if span<=0 then return amplitude end
 -- The resource pills sit on this sine. Keep its tangent when extra spacing
 -- puts a center beyond the last pill so the outer points keep bending.
 if distance>span/2 then return -(distance-span/2)*math.pi/span*amplitude end
 return math.cos(math.pi*distance/span)*amplitude
end
local function capable()
 local class=select(2,UnitClass('player'))
 return class=='ROGUE'or(class=='DRUID'and UnitPowerType and UnitPowerType('player')==3)
end
function N.Scan(baseline)
 local guid=UnitGUID and UnitGUID('target')
 local valid=N.enabled and capable()and not UnitIsDeadOrGhost('player')and UnitExists and UnitExists('target')
  and(not UnitCanAttack or UnitCanAttack('player','target'))and not UnitIsDeadOrGhost('target')
 local points=valid and GetComboPoints and tonumber(GetComboPoints('player','target'))or 0
 points=math.max(0,math.min(5,math.floor(points or 0)))
 local old=N.state.points;local now=GetTime()
 for i=1,5 do
  if not baseline and guid==N.guid and points>old and i>old and i<=points then N.starts[i]=now
  elseif i>points or baseline or guid~=N.guid then N.starts[i]=nil end
 end
 if points~=old or baseline or guid~=N.guid then N.numberGain=points>old and N.starts[points]or nil end
 N.guid=guid;N.available=not not valid;N.state.points=points
end
local previewState={duration=0,expires=0,tag='combo',points=3}
function N.Get(_,preview)
 if preview then return previewState end
 return N.enabled and N.available and N.state or nil
end
function N.CreateCell(parent)
 local f=CreateFrame('Frame',nil,parent);f:EnableMouse(false)
 f.empty=f:CreateTexture(nil,'BACKGROUND');f.ready=f:CreateTexture(nil,'ARTWORK');f.shine=f:CreateTexture(nil,'OVERLAY');f.shine:SetBlendMode('ADD')
 return f
end
local function look(f,size,style,scale)
 if f.size==size and f.style==style and f.artScale==scale then return end
 f.size,f.style,f.artScale=size,style,scale;f:SetSize(size,size)
 for _,t in ipairs({f.empty,f.ready,f.shine})do t:ClearAllPoints()end
 if style==1 then
  if f.border then f.border:Hide()end
  f.empty:SetTexture(native);f.empty:SetTexCoord(0,.375,0,1)
  f.ready:SetTexture(native);f.ready:SetTexCoord(.375,.5625,0,1)
  f.shine:SetTexture(native);f.shine:SetTexCoord(.5625,1,0,1)
  for _,t in ipairs({f.empty,f.ready})do
   local width,height,x,y=N.NativeArtBounds(size,t==f.ready)
   t:SetPoint('TOPLEFT',f,'CENTER',x,y);t:SetSize(width,height)
  end
  local artSize=size*nativeArtScale
  f.shine:SetPoint('TOPLEFT',f,'CENTER',-artSize/2,size/6+artSize*2/3)
  f.shine:SetSize(artSize*7/6,artSize*4/3)
 else
  if not f.border then
   f.border=f:CreateTexture(nil,'BACKGROUND',nil,-1)
   f.border:SetAllPoints(f);N.StyleCustomCircleBorder(f.border,1)
  end
  f.border:Show()
  local fillSize=N.CustomCircleFillSize(size,scale)
  for _,t in ipairs({f.empty,f.ready})do
   t:SetTexture(circle);t:SetTexCoord(0,1,0,1);t:SetPoint('CENTER',f,'CENTER');t:SetSize(fillSize,fillSize)
  end
  f.shine:SetTexture(circle);f.shine:SetTexCoord(0,1,0,1);f.shine:SetPoint('CENTER',f,'CENTER',0,0);f.shine:SetSize(size*1.4,size*1.4)
 end
end
local function rgba(t,r,g,b,a)
 if t.r~=r or t.g~=g or t.b~=b or t.a~=a then t:SetVertexColor(r,g,b,a);t.r,t.g,t.b,t.a=r,g,b,a end
end
local function paintCustom(f,color,empty,fill,glow,alpha)
 rgba(f.empty,empty[1],empty[2],empty[3],alpha)
 rgba(f.ready,color[1],color[2],color[3],fill*alpha)
 rgba(f.shine,color[1]+(1-color[1])*.5,color[2]+(1-color[2])*.5,color[3]+(1-color[3])*.5,glow*.65*alpha)
end
function N.PaintNumber(f,size,points,color,empty,fill,glow,scale,alpha)
 look(f,size,numberStyle,scale)
 alpha=alpha or 1
 rgba(f.border,0,0,0,alpha)
 paintCustom(f,color,empty,fill,glow,alpha)
 L.PaintReadoutValue(f,size,points>0 and points,nil,math.max(1,math.floor(size*.65)))
 if f.readoutText and f.textAlpha~=alpha then f.readoutText:SetAlpha(alpha);f.textAlpha=alpha end
end
local function animate(f,filled,gained,now,preview)
 local glow,fill,alive=0,filled and 1 or 0,false
 if f.filled~=nil and f.filled~=filled and not preview then f.fadeStart=now;f.fadeFrom=f.fill or(f.filled and 1 or 0)end
 f.filled=filled
 if preview then f.fadeStart=nil end
 if f.fadeStart then
  local t=math.min(1,math.max(0,(now-f.fadeStart)/.24));t=t*t*(3-2*t)
  fill=f.fadeFrom+(fill-f.fadeFrom)*t
  if t>=1 then f.fadeStart=nil else alive=true end
 end
 local age=gained and now-gained
 if age and age>=0 and age<.7 and filled and not preview then
  -- Native rhythm: highlight rises, then a short additive shine fades away.
  fill=math.min(1,age/.16)
  glow=age<.2 and age/.2 or math.max(0,1-(age-.2)/.5)
  alive=true
 end
 f.fill=fill
 return fill,glow,alive
end
function N.Render(now)
 if R.IsDisplaySuspended()then return false end
 local preview=API.Preview()
 if not N.available and not N.visible and not preview then return false end
 N.visible=false
 local alive=false
 for _,slot in pairs(L.slots)do
  local wanted=L.enabled and L.db.enabled and slot.available and slot.host and slot.host:IsShown()
   and(slot.playingSource or slot.source)==11 and slot.selected
  local h=slot.comboHost
  if wanted and not h then
   h=CreateFrame('Frame',nil,R.VisualParent());h:EnableMouse(false);h.cells={};h.fade=0;slot.comboHost=h
  end
  if h then
   local on=not not wanted
   if not L.enabled or not L.db.enabled or preview then h.fade=on and 1 or 0;h.fadeStart=nil;h.target=on
   elseif h.target~=on then h.from=h.fade or 0;h.target=on;h.fadeStart=now end
   if h.fadeStart then
    local t=math.min(1,math.max(0,(now-h.fadeStart)/.24));t=t*t*(3-2*t)
    h.fade=h.from+((on and 1 or 0)-h.from)*t
    if t>=1 then h.fadeStart=nil else alive=true end
   end
   local alpha=L.FillOpacity(slot.key)*(h.fade or 0)*L.OocFactor(slot.key)
   if h.alpha~=alpha then h:SetAlpha(alpha);h.alpha=alpha end
   if not wanted and(h.fade or 0)<=0 then h:Hide()
   elseif not h:IsShown()then h:Show()end
   if not wanted and h.number then L.PaintReadoutValue(h.number,0,nil)end
   if h.fadeStart then N.visible=true end
  end
  if wanted then
   N.visible=true
   local scale=slot.host:GetEffectiveScale()/UIParent:GetEffectiveScale()
   if h.scale~=scale then h:SetScale(scale);h.scale=scale end
   if h.anchored~=slot.host then h:SetAllPoints(slot.host);h.anchored=slot.host end
   if h.GetFrameStrata and slot.host.GetFrameStrata and h:GetFrameStrata()~=slot.host:GetFrameStrata()then h:SetFrameStrata(slot.host:GetFrameStrata())end
   local level=slot.fill.clip:GetFrameLevel()+2
   if h.level~=level then h:SetFrameLevel(level);h.level=level end
   local style=L.config.comboStyle
   local numbered=style==numberStyle
   local bounds=slot.fill.bounds;local horizontal=bounds.horizontal
   local span=horizontal and bounds.right-bounds.left or bounds.top-bounds.bottom
   local g=slot.meter.geometry
   local centerSpan=(R.SegmentCount(L.db.segmentCount)-1)*g.spacing
   local meterSpan=centerSpan+2*(slot.meter.segmentEndPadding or L.padding)
   local laneCenter=g.offset+slot.fill.laneOffset
   local amplitude=16*g.curvature*g.mirror
   local points=slot.selected.points or 0;local color=slot.currentItem and slot.currentItem.color or L.config.comboColor
   local empty=L.config.comboEmptyColor
   if h.numbered~=numbered then
    for _,f in ipairs(h.cells)do
     if numbered then f:Hide()else f:Show()end
     f.filled,f.fadeStart=nil,nil
    end
    if h.number and not numbered then h.number:Hide();h.number.filled,h.number.fadeStart=nil,nil end
    h.numbered=numbered
   end
   local width=L.CurrentWidth(11,L.config)
   span=math.min(span,meterSpan)
   if numbered then
    local f=h.number
    if not f then f=N.CreateCell(h);h.number=f end
    local cross=laneCenter+amplitude
    local x,y=0,-cross
    if not horizontal then x,y=cross,0 end
    if f.x~=x or f.y~=y then f:ClearAllPoints();f:SetPoint('CENTER',slot.host,'CENTER',x,y);f.x,f.y=x,y end
    local fill,glow,active=animate(f,points>0,N.numberGain,now,preview)
    alive=alive or active
    N.PaintNumber(f,math.min(width,span),points,color,empty,fill,glow)
    if not f:IsShown()then f:Show()end
   else
    local size,pitch=N.PointLayout(width,span,style,horizontal,L.config.comboCompact,L.config.comboSpacing)
    for i=1,5 do
     local f=h.cells[i];if not f then f=N.CreateCell(h);h.cells[i]=f end
     look(f,size,style)
     if f.pitch~=pitch or f.centerSpan~=centerSpan or f.laneCenter~=laneCenter or f.amplitude~=amplitude or f.horizontal~=horizontal then
      local along=(i-3)*pitch
      local cross=laneCenter+N.PointBend(along,centerSpan,amplitude)
      local x,y
      if horizontal then x,y=along,-cross else x,y=cross,along end
      if f.x~=x or f.y~=y then f:ClearAllPoints();f:SetPoint('CENTER',slot.host,'CENTER',x,y);f.x,f.y=x,y end
      f.pitch,f.centerSpan,f.laneCenter,f.amplitude,f.horizontal=pitch,centerSpan,laneCenter,amplitude,horizontal
     end
     local fill,glow,active=animate(f,i<=points,N.starts[i],now,preview)
     alive=alive or active
     if style==1 then rgba(f.empty,1,1,1,1);rgba(f.ready,1,1,1,fill);rgba(f.shine,1,1,1,glow*.85)
     else paintCustom(f,color,empty,fill,glow,1)end
    end
   end
  end
 end
 return alive
end
function N.Configure()
 local enabled=false;local c=L.config
 if L.enabled and c and not R.IsDisplaySuspended()then for _,key in ipairs(keys)do
  if c[key..'Source']==11 then enabled=true;break end
  if c[key..'Source']==8 then for _,item in ipairs(c[key..'Items']or{})do if item.type=='timer'and item.source==11 then enabled=true;break end end end
 end end
 if N.enabled~=enabled then
  N.enabled=enabled
  if enabled then
   if not N.driver then
    N.driver=CreateFrame('Frame');N.driver:SetScript('OnEvent',function(_,event,unit)
     if event:sub(1,5)=='UNIT_'and unit~='player'then return end
     N.Scan(event=='PLAYER_TARGET_CHANGED'or event=='PLAYER_ENTERING_WORLD'or event=='UPDATE_SHAPESHIFT_FORM')
     L.Tick(GetTime());API.Wake()
    end)
   end
   for _,event in ipairs({'UNIT_COMBO_POINTS','PLAYER_TARGET_CHANGED','PLAYER_ENTERING_WORLD','UPDATE_SHAPESHIFT_FORM','UNIT_DISPLAYPOWER','PLAYER_DEAD','PLAYER_ALIVE'})do N.driver:RegisterEvent(event)end
  elseif N.driver then N.driver:UnregisterAllEvents()end
 end
 N.Scan(true)
end
local tick=L.Tick
L.Tick=function(now)local a=tick(now);local b=N.Render(now);return a or b end
local apply=L.Apply
L.Apply=function(...)local a,b=apply(...);N.Configure();L.Tick(GetTime());if N.enabled then API.Wake()end;return a,b end
end

-- Optional HP/PW:S composition. Shares existing health geometry and scheduler;
-- the separate PSV settings and five timer assignments are never rewritten.
local E=EpochModsStormscion
local R=E and E.Resources
local S=R and R.Shield
local API=R and R.LaneAPI
if not S or not API then return end
local M={cells={},enabled=false};R.MergedShield=M
local function clamp(v)return math.max(0,math.min(1,v))end
local function color(t,r,g,b,a)
 if t.mergeR==r and t.mergeG==g and t.mergeB==b and t.mergeA==a then return end
 t.mergeR,t.mergeG,t.mergeB,t.mergeA=r,g,b,a;t:SetVertexColor(r,g,b,a)
end
local function source(t,bar)
 local path=bar.resourceTexture:GetTexture()
 if t.mergePath~=path then t.mergePath=path;t:SetTexture(path);t.resourceSliceSignature=nil end
end
local function hidden(t)if t:IsShown()then t:Hide()end;t.resourceSliceSignature=nil end
local function number(v,short)
 v=math.max(0,math.floor((v or 0)+.5))
 return short and v>=1000 and string.format('%.1fk',v/1000)or tostring(v)
end
function M.KeepVisible()return M.enabled and(M.unknown or(M.target or 0)>0 or(M.value or 0)>.01)end
local function sample(now)
 if not M.started then return M.value or 0,1 end
 local t=clamp((now-M.started)/M.duration);local ease=t*t*(3-2*t)
 M.value=M.from+(M.target-M.from)*ease
 local alpha=M.alphaFrom+(M.alphaTo-M.alphaFrom)*ease
 M.alpha=alpha;M.animating=t<1
 if t==1 then M.started=nil end
 return M.value,alpha
end
function M.Observe()
 if not M.enabled then return end
 local value=S.engine.GetPowerWordShieldAbsorb()
 local unknown=value==nil;value=math.max(0,tonumber(value)or 0)
 if value==M.target and unknown==M.unknown then return end
 local now=GetTime();local previous,alpha=sample(now)
 M.unknown=unknown;M.target=value;M.from=previous;M.started=now
 M.alphaFrom=alpha;M.alphaTo=value>0 and 1 or 0
 M.duration=(previous==0 or value==0)and .35 or .20;M.animating=true
 if previous==0 and value>0 then M.alphaFrom=0 end
 if M.db.segmentAnimation==false then M.value=value;M.started=nil;M.animating=false end
 API.UpdateHealth();API.Wake()
end
local function hide()
 for _,cell in pairs(M.cells)do cell.host:Hide()end
 local m=R.meters.health
 R.ClearContinuousMeter(m,'shieldLeft');R.ClearContinuousMeter(m,'shieldRight');R.ClearContinuousMeter(m,'shieldSolid')
 M.started=nil;M.animating=false;M.value=0;M.target=nil;M.unknown=false
end
local function cellFor(index,bar)
 local c=M.cells[index]
 if not c then
  c={};M.cells[index]=c
  c.host=CreateFrame('Frame',nil,bar);c.host:SetAllPoints(bar);c.host:SetFrameLevel(bar:GetFrameLevel()+1);c.host:EnableMouse(false)
  c.inner=CreateFrame('Frame',nil,c.host);c.inner:SetPoint('CENTER',bar,'CENTER',0,0)
  c.gold=c.host:CreateTexture(nil,'BACKGROUND')
  c.core=c.host:CreateTexture(nil,'ARTWORK');c.trail=c.host:CreateTexture(nil,'ARTWORK')
  c.prediction=c.host:CreateTexture(nil,'BORDER')
 end
 if not c.host:IsShown()then c.host:Show()end;return c
end
local function coreSlice(c,t,bar,from,to)
 -- Map the outer pill's cut into the inset pill, so fractional cuts remain
 -- vertically aligned even with a thick rim or reversed horizontal clipping.
 local width=bar:GetWidth();local innerWidth=c.inner:GetWidth()
 from=clamp((from*width-(width-innerWidth)/2)/innerWidth)
 to=clamp((to*width-(width-innerWidth)/2)/innerWidth)
 source(t,bar);API.DrawSlice(c.inner,t,from,to)
end
function M.Tick(now)
 if not M.enabled then return false end
 local db=M.db;local cfg=db.shield;local m=R.meters.health
 local value,alpha=sample(now)
 local preview=API.Preview()
 local maximum=preview and 6000 or math.max(0,UnitHealthMax('player')or 0)
 local current=preview and maximum*.72 or math.max(0,UnitHealth('player')or 0)
 if UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')and not preview then current=0;value=0 end
 local count=R.SegmentCount(db.segmentCount)
 local hpUnits=maximum>0 and clamp(current/maximum)*count or 0
 local shieldUnits=maximum>0 and value/maximum*count or 0
 local shieldAlpha=alpha*(cfg.opacity or 100)/100*(S.WarningOpacity and S.WarningOpacity(now)or 1)*(S.OocFactor and S.OocFactor()or 1)
 local shellFraction=math.max(.05,math.min(.5,(tonumber(cfg.shellThickness)or 15)/100))
 local col=S.Color()
 if m.continuous then
  if not M.continuous then for _,cell in pairs(M.cells)do cell.host:Hide()end end
  local width=db.health.width*.91
  local thickness=width*shellFraction
  local shield=clamp(shieldUnits/count)
  local core=math.min(shield,m.continuousValue or hpUnits/count)
  local offset=(width-thickness)/2
  R.DrawContinuousMeter(m,'shieldLeft',thickness,col,0,core,-offset,4,shieldAlpha,db.health.reverse)
  R.DrawContinuousMeter(m,'shieldRight',thickness,col,0,core,offset,4,shieldAlpha,db.health.reverse)
  local solidFrom=shellFraction==.5 and 0 or core
  if shellFraction==.5 then
   R.ClearContinuousMeter(m,'shieldLeft');R.ClearContinuousMeter(m,'shieldRight')
  end
  R.DrawContinuousMeter(m,'shieldSolid',width,col,solidFrom,shield,0,4,shieldAlpha,db.health.reverse)
 else
 if M.continuous then
  R.ClearContinuousMeter(m,'shieldLeft');R.ClearContinuousMeter(m,'shieldRight');R.ClearContinuousMeter(m,'shieldSolid')
 end
 for i,seg in ipairs(m.segments)do
  local c=M.cells[i];local bar=seg.bar
  local index=db.health.reverse and count-i or i-1
  if i<=count and shieldUnits>index then
   c=cellFor(i,bar)
   local hp=bar.resourceVisualFraction
   if hp==nil then hp=clamp(hpUnits-index)end
   local from,to=0,clamp(shieldUnits-index)
   c.from,c.to,c.hp=from,to,hp
   source(c.gold,bar);color(c.gold,col[1],col[2],col[3],shieldAlpha)
   API.DrawSlice(bar,c.gold,from,to)
   if to>0 and shellFraction<.5 then
    local w,h=bar:GetWidth(),bar:GetHeight()
    local bx,by=m.geometry.horizontal and .75 or .90625,m.geometry.horizontal and .90625 or .75
    local thickness=math.min(w*bx,h*by)*shellFraction
    if c.width~=w or c.height~=h or c.thickness~=thickness then
     c.width,c.height,c.thickness=w,h,thickness
     c.inner:SetSize(math.max(.01,w-2*thickness/bx),math.max(.01,h-2*thickness/by))
    end
    c.inner.resourceTexture=bar.resourceTexture;c.inner.resourceOrientation=bar.resourceOrientation;c.inner.resourceReverse=bar.resourceReverse
    local r,g,b,opacity=bar:GetStatusBarColor();local a=(opacity or 1)*bar.resourceTexture:GetAlpha()
    local change=bar.resourceTransition
    local boundary=change and change.tint and math.min(hp,change.baseBoundary)or hp
    color(c.core,r,g,b,a);coreSlice(c,c.core,bar,0,math.min(to,boundary))
    if change and change.tint and hp>boundary then
     local mix=change.tintMix or 0;local tint=change.tint
     color(c.trail,r+(tint[1]-r)*mix,g+(tint[2]-g)*mix,b+(tint[3]-b)*mix,a)
     coreSlice(c,c.trail,bar,boundary,math.min(to,hp))
    else hidden(c.trail)end
    -- Preserve the existing incoming-heal slice above the inset HP core.
    local pfrom,pto=bar.resourcePredictionFrom,bar.resourcePredictionTo
    if pfrom and pto then
     color(c.prediction,r,g,b,(opacity or 1)*(db.healPredictionOpacity or 35)/100)
     coreSlice(c,c.prediction,bar,pfrom,math.min(to,pto))
    else hidden(c.prediction)end
   else hidden(c.core);hidden(c.trail);hidden(c.prediction)end
  elseif c then if c.host:IsShown()then c.host:Hide()end;c.from=0;c.to=0 end
 end
 end
 M.continuous=m.continuous
 if not M.animating and value<=.01 and not M.unknown and M.wasVisible then
  M.wasVisible=false;API.UpdateHealth()
 elseif value>0 or M.unknown then M.wasVisible=true end
 -- UpdateHealth above can start the hide fade after this tick already ran
 -- TickVisibility. Keep the shared scheduler alive to finish that new fade.
 return M.animating or m.visibilityFade~=nil
end
function M.Apply()
 local cfg,db=S.GetSettings();local previous=M.enabled
 M.db=db
 M.enabled=db.enabled and db.health.enabled and cfg.enabled and cfg.displayMode==2 and S.IsActive()or false
 if not M.enabled then
  hide()
  if S.engine and S.IsActive()then S.engine.visualRoot:Show()end
  if previous then API.UpdateHealth()end
  return
 end
 local ns=S.engine
 ns.visualRoot:Hide()
 if M.hooked~=ns then
  local changed=ns.OnChanged
  ns.OnChanged=function(...)if changed then changed(...)end;if M.enabled then M.Observe()end end
  M.hooked=ns
 end
 M.RefreshColor()
 if not previous then M.value=0;M.target=nil;M.alpha=0 end
 if db.segmentAnimation==false and M.target then M.value=M.target;M.started=nil;M.animating=false end
 M.Observe();API.UpdateHealth();M.Tick(GetTime());API.Wake()
end
function M.RefreshColor()
 if not M.enabled then return end
 local col=R.MeterReadoutColor('shield',M.db.shield)
 if M.textR~=col[1]or M.textG~=col[2]or M.textB~=col[3]then
  M.textR,M.textG,M.textB=col[1],col[2],col[3]
  M.textColor=string.format('|cff%02x%02x%02x',math.floor(clamp(col[1])*255+.5),math.floor(clamp(col[2])*255+.5),math.floor(clamp(col[3])*255+.5))
  API.UpdateHealth()
 end
 M.Tick(GetTime());API.Wake()
end
function R.FormatResourceReadout(kind,value)
 if kind~='health'then return value end
 local cfg=M.db and M.db.shield
 local active=M.enabled and not cfg.hideText and((M.target or 0)>0 or M.unknown)
 local stacked=not not(active and cfg.stackedReadout~=false)
 if not active then return value end
 local short=M.db.health.abbreviatedOnly~=false or M.db.shield.abbreviated
 local shield=M.unknown and'?'or number(M.target,short)
 if stacked then return(M.textColor or'|cffffc000')..shield..'|r\n'..value end
 -- A shared k suffix is carried by the first value: 3.5k/1.3.
 if short and(M.target or 0)>=1000 and value:find('k',1,true)then shield=shield:gsub('k$','')end
 local first,rest=value:match('^([^\n]*)(.*)$')
 return first..'/'..(M.textColor or'|cffffc000')..shield..'|r'..rest
end
local apply=S.Apply
S.Apply=function(...)apply(...);M.Apply()end
local preview=R.Preview
R.Preview=function(...)local result=preview(...);M.Observe();if M.enabled then M.Tick(GetTime());API.Wake()end;return result end

-- One fixed shield-only expiry warning. Text and timer lanes stay steady.
local E=EpochModsStormscion
local R=E and E.Resources
local S=R and R.Shield
if not S then return end
local function remaining(now)
 local ns=S.engine;local cfg=S.warningSettings;local db=S.warningDB
 if not cfg or not db.enabled or not cfg.enabled or not cfg.flashExpiringShield or not S.IsActive()then return 0 end
 local expires=ns.PreviewUntil or ns.shieldExpires
 return expires and expires-now or 0
end
function S.WarningOpacity(now)
 local left=remaining(now)
 if left<=0 or left>=5 then return 1 end
 local phase=((5-left)/.8)%1
 local alpha=.5+.5*math.cos(phase*math.pi*2)
 return alpha<.00000001 and 0 or alpha
end
function S.TickWarning(now)
 local ns=S.engine
 local merged=R.MergedShield and R.MergedShield.enabled
 local alpha=merged and 1 or S.WarningOpacity(now)
 if ns and ns.pillRoot and S.warningAlpha~=alpha then
  ns.pillRoot:SetAlpha(alpha);S.warningAlpha=alpha
 end
 return remaining(now)>0
end
local apply=S.Apply
S.Apply=function(...)
 apply(...)
 S.warningSettings,S.warningDB=S.GetSettings()
 local ns=S.engine
 if ns and S.warningHook~=ns then
  local changed=ns.OnChanged
  ns.OnChanged=function(...)
   if changed then changed(...)end
   local now=GetTime();S.TickWarning(now)
   if R.MergedShield and R.MergedShield.enabled then R.MergedShield.Tick(now)end
   if S.warningSettings.flashExpiringShield then R.LaneAPI.Wake()end
  end
  S.warningHook=ns
 end
 local now=GetTime();S.warningAlpha=nil;S.TickWarning(now)
 if R.MergedShield and R.MergedShield.enabled then R.MergedShield.Tick(now)end
 if S.IsActive()and S.warningSettings.flashExpiringShield then R.LaneAPI.Wake()end
end

-- Compact shared controls. Do not normalize existing per-meter preferences
-- during load: a shared edit explicitly applies to the whole resource group.
local E=EpochModsStormscion
local R=E and E.Resources
local L=R and R.TimerLanes
if not L then return end
local schema=E.CPA.schemas.resources
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function data()local c,db=L.GetSettings();return db,c end
local get,set=R.Get,R.Set
local getters={
 width=function(d)return d.health.width end,height=function(d)return d.health.height end,
 style=function(d)return d.health.style end,opacity=function(d)return(d.health.color[4]or 1)*100 end,
 backdrop=function(d)return d.health.background end,
 textEnabled=function(d)
  return d.health.enabled~=false and d.health.textEnabled or d.mana.enabled~=false and d.mana.textEnabled
      or d.shield.enabled and not d.shield.hideText or false
 end,
 abbreviated=function(d)return d.health.abbreviatedOnly~=false end,
 fontSize=function(d)return d.health.fontSize*d.health.textScale/100 end,
 outline=function(d)return d.health.outline end,
 warnings=function(d)return d.health.lowAlert and d.mana.lowAlert end,
 animation=function(d)return d.segmentAnimation~=false end,
}
R.Get=function(path)
 if path:match('^lanes%.%a+TickerStyle$')then return get(path)==2 and 2 or 1 end
 local track,option=path:match('^lanes%.(%a+)(ShowBar)$')
 if not track then track,option=path:match('^lanes%.(%a+)(IconMode)$')end
 if not track then track,option=path:match('^lanes%.(%a+)(Value)$')end
 if not track then track,option=path:match('^lanes%.(%a+)(Visibility)$')end
 if track then
  local c=L.GetSettings()
  if c[track..option]~=nil then return c[track..option]end
  if option=='Visibility'then return 1 end
  local first=(L.GetItems(track)or{})[1]
  local ticker=first and(first.source==12 or first.source==13)
  if option=='ShowBar'then return not ticker and not c[track..'IconRing']end
  if option=='Value'then
   local slot=L.slots[track]
   if first and(first.source==2 or first.source==9 or first.source==10)and slot and slot.meter then return R.GetSettings()[slot.meter.kind].textEnabled end
   return ticker or false
  end
  return (ticker or c[track..'IconRing']or first and L.IconAllowed(first.source or 7,first))and 2 or 1
 end
 if path=='continuousMeters'then local db=data();return db.segmentCount==0 end
 if path=='lanes.comboNative'then local _,c=data();return c.comboStyle==1 end
 local kind,style=path:match('^(%a+)%.(%a+)$')
 if(kind=='health'or kind=='mana'or kind=='shield')then
  local db=data();local s=db[kind]
  if style=='opacity'and kind~='shield'then return(s.color[4]or 1)*100 end
  if style=='oocFade'and s[style]==nil then return kind~='shield'and db.oocFade or false end
  if style=='oocOpacity'and s[style]==nil then return kind~='shield'and db.oocOpacity or 50 end
 end
 local bar,suffix=path:match('^lanes%.(%a+)(BackdropOpacity)$')
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(BackdropColor)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(OocFade)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(OocOpacity)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(IconRing)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(Opacity)$')end
 if bar then
  local _,c=data();local v=c[bar..suffix]
  if v~=nil then return v end
  return suffix=='Opacity'and c.opacity or(suffix=='BackdropColor'and c.backdropColor or(suffix=='BackdropOpacity'and c.backdropOpacity or(suffix=='OocOpacity'and 50 or false)))
 end
 local key=path:match('^common%.(.+)$')
 if key and getters[key]then local db=data();return getters[key](db)end
 return get(path)
end
R.Set=function(path,value,defer)
 local custom=path:match('^lanes%.(%a+)IconSpell$')
 if custom and value~=''and(not tonumber(value)or not GetSpellInfo(tonumber(value)))then return false,'Enter a valid spell ID for the icon.'end
 local iconKey=path:match('^lanes%.(%a+)IconMode$')
 if iconKey and value==1 and not L.IsReadout(iconKey)then
  local c=L.GetSettings()
  if c[iconKey..'ShowBar']==nil then c[iconKey..'ShowBar']=true end
 end
 if path=='continuousMeters'then
  local db=data()
  if value and db.segmentCount~=0 then db.lastSegmentCount=R.SegmentCount(db.segmentCount)end
  return set('segmentCount',value and 0 or R.SegmentCount(db.lastSegmentCount),defer)
 end
 if path=='lanes.comboNative'then return set('lanes.comboStyle',value and 1 or 2,defer)end
 local kind=path:match('^(%a+)%.opacity$')
 if kind=='health'or kind=='mana'then local db=data();db[kind].color[4]=value/100;if defer then return true end;return R.ApplySettings()end
 local key=path:match('^common%.(.+)$')
 if not key then
  local palette=path:match('^lanes%.(.+Color)$')
  if palette then
   local _,c=data()
   for _,name in ipairs(L.keys)do
    local source=c[name..'Source']
    if(palette=='castColor'and source==2)or(palette=='fiveSecondColor'and source==3)or(palette=='debuffColor'and source==6)or(palette=='powerColor'and source==4)or(source==7 and(palette=='hotColor'or palette=='powerColor'or palette=='debuffColor'))then c[name..'Custom']=false end
   end
  end
  return set(path,value,defer)
 end
 if not getters[key]then return false,'Unknown shared resource setting.'end
 local d,c=data()
 if key=='width'or key=='height'then for _,kind in ipairs({'health','mana','shield'})do d[kind][key]=value end
 elseif key=='style'then d.health.style=value;d.mana.style=value;d.shield.segmentStyle=({'rounded','chevron','curved'})[value]or'rounded'
 elseif key=='opacity'then
  d.health.color[4]=value/100;d.mana.color[4]=value/100;d.shield.opacity=value;c.opacity=value
 elseif key=='backdrop'then
  d.health.background=clone(value);d.mana.background=clone(value)
  c.backdropColor={value[1],value[2],value[3]};c.backdropOpacity=(value[4]or 1)*100
 elseif key=='textEnabled'then d.health.textEnabled=value;d.mana.textEnabled=value;d.shield.hideText=not value
 elseif key=='abbreviated'then
  d.readoutFormat=R.Get('readoutFormat')
  d.health.abbreviatedOnly=value;d.mana.abbreviatedOnly=value;d.shield.abbreviated=value
  if not value then d.health.textMode=2;d.mana.textMode=2 end
 elseif key=='fontSize'then
  d.health.fontSize=value;d.mana.fontSize=value;d.health.textScale=100;d.mana.textScale=100;d.shield.textFontSize=value
 elseif key=='outline'then d.health.outline=value;d.mana.outline=value;d.shield.textOutline=({'none','outline','thick'})[value]
 elseif key=='warnings'then d.health.lowAlert=value;d.mana.lowAlert=value;d.health.lowFlash=value;d.mana.lowFlash=value
 elseif key=='animation'then d.segmentAnimation=value;d.shield.segmentAnimation=value
 end
 if defer then return true end
 return R.ApplySettings()
end
local old={};for _,s in ipairs(schema.sections)do old[s.id]=s end
local sections={}
local function section(id,title,fields,editorOnly)
 local s={id=id,title=title,fields=fields or{},editorOnly=editorOnly};sections[#sections+1]=s;return s.fields
end
local function field(list,key,label,kind,min,max,step,options)
 local f={key=key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options}
 if kind=='range'and key and key:lower():match('opacity$')then f.applyMode='live'end
 list[#list+1]=f;return f
end
local function separator(list,label)field(list,nil,label,'separator')end
local function retain(list,id,keys)
 for _,key in ipairs(keys)do for _,f in ipairs(old[id]and old[id].fields or{})do if f.key==key then list[#list+1]=f;break end end end
end
local function relabel(list,labels)
 for _,control in ipairs(list)do control.label=labels[control.key]or control.label end
end
local function segmented()return not R.Get('continuousMeters')end
local function mergedShield()
 local cfg=R.GetSettings()
 return cfg.shield.displayMode==2 and cfg.health.enabled~=false
end
local spacing={}
R.MoverSpacing=spacing
local function moveSpacing(id,key,option,visible)
 local fields={}
 retain(fields,id,{key})
 local control=fields[1]
 if control then
  control.visible=visible
  spacing[option]=control
 end
end
moveSpacing('layout','parallelDistance','meterSpacing')
if spacing.meterSpacing then spacing.meterSpacing.tooltip='Sets your preferred meter separation. The HUD can spread the two sides farther apart to clear their bars and readouts.' end
moveSpacing('layout','parallelSpacing','segmentSpacing')
moveSpacing('layout','segmentGapPixels','pillGap',segmented)
moveSpacing('lane_appearance','lanes.gap','barSpacing')
if spacing.barSpacing then spacing.barSpacing.tooltip='Sets your preferred gap between bars. Visible readouts and icons can increase it automatically.' end
moveSpacing('shield','shield.gap','shieldSpacing',function()
 local cfg=R.GetSettings()
 return cfg.shield.enabled and not mergedShield()
end)
local list=section('layout','Layout')
sections[#sections].inlineLayout=true;sections[#sections].collapsible=false
retain(list,'layout',{'parallelHorizontal','parallelDirection','parallelScale','parallelCurvature'})
relabel(list,{parallelHorizontal='Horizontal layout',parallelDirection='Curve direction',parallelScale='HUD scale',parallelCurvature='Curvature'})
list=section('segments','Meters')
field(list,'continuousMeters','Use continuous bars').default=false
field(list,'segmentCount','Segment count','range',10,32,1).visible=segmented
field(list,'common.style','Segment shape','select',nil,nil,nil,{'Rounded pills','Soft chevrons','Curved rectangles'}).visible=segmented
field(list,'common.width','Meter width','range',8,60,1)
field(list,'common.height','Segment height','range',3,24,.25).visible=segmented
field(list,'common.animation','Animate gains and losses')
retain(list,'layout',{'segmentTint'})
list[#list].label='Color gains and losses'
list[#list].visible=function()return segmented()and R.Get('common.animation')end
local glimmer=field(list,'segmentEndGlimmer','End glimmer')
glimmer.visible=segmented
glimmer.default=false;glimmer.tooltip='Adds a thin white glimmer to the outer edge of the last Health and Power segments.'
list[#list+1]={type='action',key='openSpellTracking',label='Open Spell Tracking',
 tooltip='Manage spells that tint health and power bars.',visible=function()return E.SpellEffects~=nil end,
 action=function()return E.SpellEffects.Open(1)end}
list=section('text','Readouts')
local function textVisible()return R.Get('common.textEnabled')end
field(list,'common.textEnabled','Show meter values')
local format=field(list,'readoutFormat','Value format','select',nil,nil,nil,{[2]='Value only',[3]='Percentage only',[5]='Value above percentage'})
format.default=2
format.tooltip='Choose how to show health and mana. Other powers and shields show amounts. A percentage appears below the amount when both are enabled.'
field(list,'common.abbreviated','Abbreviate values')
field(list,'common.fontSize','Text size','range',8,32,1)
field(list,'common.outline','Text outline','select',nil,nil,nil,{'None','Outline','Thick outline'})
retain(list,'status_text',{'statusTextInherit','statusTextAuraTint','health.textColor','mana.textColor','shield.textColor'})
relabel(list,{statusTextInherit='Match meter color',['health.textColor']='Health text color',
 ['mana.textColor']='Power text color',['shield.textColor']='Shield text color'})
for _,kind in ipairs({'health','mana','shield'})do
 for _,control in ipairs(list)do
  if control.key==kind..'.textColor'then
   control.visible=function()
    local meter=R.GetSettings()[kind]
    return meter and meter.enabled~=false and (kind=='shield'and not meter.hideText or kind~='shield'and meter.textEnabled)
   end
  end
 end
end
local function healthTextVisible()
 local health=R.GetSettings().health
 return health.enabled~=false and health.textEnabled
end
field(list,'statusIcons','Debuff icons below health').visible=healthTextVisible
local squares=field(list,'statusIconSquares','Use colored squares');squares.visible=healthTextVisible
squares.visibleWhen={key='statusIcons',notEquals=false}
squares.tooltip='Show colored squares for the active debuff types below health.'
for i=2,#list do list[i].visible=list[i].visible or textVisible end
field(list,'common.warnings','Low health and mana warnings').tooltip=
 'Pulse the readout and flash the meter when crossing below 25% health or 10% mana.'
if R.HorizontalTimers and R.HorizontalTimers.appearance then sections[#sections+1]=R.HorizontalTimers.appearance end
list=section('lane_appearance','Timer bars')
retain(list,'lane_appearance',{'lanes.width','lanes.castWidth','lanes.swingWidth','lanes.hotColor','lanes.powerColor','lanes.debuffColor','lanes.fiveSecondColor','lanes.compact','lanes.timingGuides','lanes.sealTwistGuide','lanes.flashEnabled','lanes.flashRatio'})
relabel(list,{['lanes.width']='Duration bar width',['lanes.castWidth']='Cast width',['lanes.swingWidth']='Swing width',
 ['lanes.compact']='Move active bars inward',['lanes.flashRatio']='Flash threshold (%)'})
local catSwing=field(list,'lanes.hideCatSwing','Hide player attack bar in Cat Form')
catSwing.default=true;catSwing.visible=function()return UnitClass and select(2,UnitClass('player'))=='DRUID'end
if not (R.HorizontalTimers and R.HorizontalTimers.appearance)then
 retain(list,'lane_appearance',{'lanes.castColor','lanes.swingColor'})
 local separate=field(list,'lanes.separateChannelColor','Use a separate channel color');separate.default=false
 local channel=field(list,'lanes.channelColor','Channel color','color');channel.default={.25,.8,1};channel.rgbOnly=true
 channel.visibleWhen={key='lanes.separateChannelColor',equals=true}
end
local resetBars=field(list,nil,'Reset bar assignments','action');resetBars.method='ResetTimerLanes'
resetBars.tooltip='Restore the preset bar assignments. This removes custom bars and their priority lists.'
list=section('combo','Combo points')
sections[#sections].visible=function()
 local c=L.GetSettings()
 for _,key in ipairs(L.keys)do
  local source=c[key..'Source']
  if not c[key..'Deleted']and (source==11 or source==8 and L.HasListCombo(L.GetItems(key)))then return true end
 end
 return false
end
local numberStyle=R.ComboPoints.numberStyle
local function comboDots()return R.Get('lanes.comboStyle')~=numberStyle end
field(list,'lanes.comboStyle','Combo point style','select',nil,nil,nil,{'Native dots','Custom dots','Number in a circle'}).default=1
local compactCombo=field(list,'lanes.comboCompact','Compact combo points')
compactCombo.default=false;compactCombo.visible=comboDots
field(list,'lanes.comboSize','Point size','range',6,32,1)
local comboSpacing=field(list,'lanes.comboSpacing','Extra point spacing','range',0,20,1)
comboSpacing.default=0;comboSpacing.applyMode='live';comboSpacing.visible=comboDots
comboSpacing.tooltip='Adds space between adjacent points. In full mode, the row can extend past the meter ends.'
local function comboColors()local style=R.Get('lanes.comboStyle');return style==2 or style==numberStyle end
field(list,'lanes.comboColor','Filled circles','color').visible=comboColors
field(list,'lanes.comboEmptyColor','Empty circles','color').visible=comboColors
list=section('shield','Shields')
sections[#sections].visible=function()return R.GetSettings().shield.enabled end
retain(list,'shield',{'shield.displayMode','shield.shellThickness','shield.flashExpiringShield','shield.attach','shield.outside'})
for _,control in ipairs(list)do
 if control.key=='shield.attach'or control.key=='shield.outside'then
  control.visibleWhen=nil;control.visible=function()return not mergedShield()end
 elseif control.key=='shield.shellThickness'then
  control.visibleWhen=nil;control.visible=mergedShield
 end
end
local stacked=field(list,'shield.stackedReadout','Stack shield above health');stacked.default=true
stacked.visibleWhen={key='shield.displayMode',equals=2}
stacked.tooltip='Merged mode: shield on the first line, health below it, each in its own color. Disable to use the compact health/shield line.'
-- Item gears contain genuine per-item behavior, never another copy of shared
-- width/opacity/font controls. Colors and priorities remain contextual.
list=section('health','Health',nil,true)
retain(list,'health',{'health.visibility','health.shieldFade','health.lowHealthOpacity'})
retain(list,'prediction',{'healPrediction','healPredictionOpacity'})
local function druid()return UnitClass and select(2,UnitClass('player'))=='DRUID'end
list=section('mana',druid()and'Power'or'Mana',nil,true)
retain(list,'mana',{'mana.visibility'})
if UnitClass and select(2,UnitClass('player'))=='PRIEST'then retain(list,'spirit_tap',{'mana.spiritTapText'})end
local onTarget=field(list,'mana.showOnEnemyTarget','Show energy / rage with an enemy target');onTarget.default=true
onTarget.visible=function()local class=select(2,UnitClass('player'));local power=R.PowerType and R.PowerType();return class=='ROGUE'or class=='WARRIOR'or class=='DRUID'or power==1 or power==3 end
onTarget.tooltip='Keeps the power segment visible while targeting a living enemy in energy or rage form, even at full energy or zero rage. Mana, health and disabled segments keep their normal visibility rules.'
local active=field(list,'druidActivePower','Show energy / rage in forms');active.default=true;active.visible=druid
local manaReadout=field(list,'druidManaReadout','Show mana below form power');manaReadout.default=true;manaReadout.visible=druid
local energy=field(list,'druidEnergyColor','Energy color','color');energy.rgbOnly=true;energy.default={1,.85,.12};energy.visible=function()return druid()or select(2,UnitClass('player'))=='ROGUE'end
local rage=field(list,'druidRageColor','Rage color','color');rage.rgbOnly=true;rage.default={1,.16,.12};rage.visible=function()return druid()or select(2,UnitClass('player'))=='WARRIOR'end
function L.EnsureEditorSection(key)
 local id='lane_'..key
 for _,s in ipairs(sections)do if s.id==id then if E.AddResourceSearchSection then E.AddResourceSearchSection(s)end;return end end
 list=section(id,'Bar settings',nil,true)
 local bottom=L.IsReadout and L.IsReadout(key)
 local prefix='lanes.'..key
 local function supportsIcon()
  if bottom then return true end
  for _,item in ipairs(L.GetItems(key)or{})do
   local s=item.source
   if item.type=='spell'or s and(s>=3 and s<=6 or s==12 or s==13)then return true end
  end
  return false
 end
 if not bottom then field(list,prefix..'ShowBar','Show bar').visible=supportsIcon end
 local icon=field(list,prefix..'IconMode','Show icon','select',nil,nil,nil,{'None','Spell icon','Custom icon'})
 icon.visible=supportsIcon
 local art=field(list,prefix..'IconSpell','Icon spell ID','text')
 art.visible=function()return supportsIcon()and R.Get(prefix..'IconMode')==3 end
 art.tooltip='Use the artwork from any spell ID. The tracked spell stays the same.'
 field(list,prefix..'Value','Show value').visible=function()
  return bottom or supportsIcon()or L.HasListCast(L.GetItems(key))or L.HasListSwing(L.GetItems(key))
 end
 field(list,prefix..'Visibility','Visibility','select',nil,nil,nil,{'When active','In combat','Outside combat'}).visible=supportsIcon
 if bottom then
  separator(list,'Appearance')
  field(list,prefix..'Size','Icon size','range',14,48,1).applyMode='live'
  field(list,prefix..'Gap','Vertical gap','range',0,24,1).applyMode='live'
  field(list,prefix..'IconRing','Show timer progress')
 end
 local style=field(list,prefix..'TickerStyle','Ticker style','select',nil,nil,nil,{'Fill from bottom','Outer ring'})
 style.default=1
 style.tooltip='Show the next energy or mana tick as a rising circle or a ring around the icon.'
 style.visible=function()
  if bottom and not R.Get(prefix..'IconRing')or not bottom and R.Get(prefix..'IconMode')==1 then return false end
  for _,entry in ipairs(L.GetItems(key)or{})do
   if entry.type=='timer'and(entry.source==12 or entry.source==13)then return true end
  end
  return false
 end
 if bottom then
  field(list,nil,'Attach to bar','action').action=function()return E.ChooseReadoutAnchor(key)end
  field(list,nil,'Detach and keep position','action').action=function()return L.SetReadoutAnchor(key,nil,false)end
  field(list,nil,'Center in row','action').action=function()return L.SetReadoutAnchor(key,nil,true)end
 end
 separator(list,'Effects and priority')
 local picker=field(list,'lanes.'..key..'Items','Priority list (first active wins)','spelllist');picker.laneKey=key
 if bottom then
  picker.noFlash=true;picker.help='The first active effect appears in this position.'
  if E.AddResourceSearchSection then E.AddResourceSearchSection(sections[#sections])end
  return
 end
 list[#list+1]={type='action',label='Apply & edit spells',action=function()return E.OpenResourceSpellEffects(key)end,
  visible=function()return E.SpellEffects and E.OpenResourceSpellEffects end}
 separator(list,'Appearance')
 local ring=field(list,'lanes.'..key..'IconRing','Show timer around icon')
 ring.default=false
 ring.visible=function()
  for _,item in ipairs(L.GetItems(key)or{})do
   if item.type=='spell'or(item.type=='timer'and item.source>=4 and item.source<=6)then return true end
  end
  return false
 end
 ring.tooltip='Wrap this bar’s timed buffs, debuffs and HoTs around their spell icons. The ring keeps the duration bar width and color.'
 field(list,'lanes.'..key..'Opacity','Fill opacity (%)','range',0,100,5)
 field(list,'lanes.'..key..'BackdropColor','Empty backdrop','color').rgbOnly=true
 field(list,'lanes.'..key..'BackdropOpacity','Backdrop opacity (%)','range',0,100,5)
 separator(list,'Advanced')
 field(list,'lanes.'..key..'OocFade','Fade outside combat')
 local ooc=field(list,'lanes.'..key..'OocOpacity','Outside combat opacity (%)','range',0,100,5);ooc.visibleWhen={key='lanes.'..key..'OocFade',equals=true}
 if E.AddResourceSearchSection then E.AddResourceSearchSection(sections[#sections])end
end
for _,key in ipairs(L.keys)do L.EnsureEditorSection(key)end
for _,s in ipairs(sections)do
 if s.id=='health'or s.id=='mana'or s.id=='shield'then
  local key=s.id;local fields=s.fields
  separator(fields,'Appearance and opacity')
  field(fields,key..'.'..(key=='shield'and'meterColor'or'color'),'Fill color','color').rgbOnly=true
  field(fields,key..'.opacity','Fill opacity (%)','range',0,100,5)
  if key~='shield'then field(fields,key..'.background','Empty segment color','color').alpha=true end
  field(fields,key..'.oocFade','Fade outside combat')
  local ooc=field(fields,key..'.oocOpacity','Outside combat opacity (%)','range',0,100,5);ooc.visibleWhen={key=key..'.oocFade',equals=true}
 end
end
for _,s in ipairs(sections)do for _,f in ipairs(s.fields)do
 if f.key and f.key:find('common.',1,true)==1 then f.tooltip=f.tooltip or 'Applies to health, power and shield.'end
end end
schema.sections=sections;schema.compactControls=true
schema.focusSections=true;schema.hideFocusPreview=true;schema.hidePreview=true
schema.actions={{label='Arrange HUD',method='SetUnlocked',toolbarLabel='Arrange HUD',
 tooltip='Move the HUD. Click its handle to adjust spacing and scale.'},{label='Reset resource layout',method='ResetPositions'}}
schema.note='Show the Resources HUD.'

-- Reversible presentation ownership for the native player and target cast bars.
do
local E=EpochModsStormscion;local R=E.Resources;local L=R.TimerLanes
local owner={};R.NativeCastVisibility=owner
local owned, hooked = {}, {}
local timingZones,nativeGuides={},{}
local timingEnabled,finishHooked
local function paintTimingZone(bar)
 local zone=timingZones[bar]
 local duration=bar.maxValue
 local visible=timingEnabled and not owned[bar] and (bar.casting or bar.channeling)
  and type(duration)=='number'and duration>0 and bar:IsShown()
 if not visible then
  if zone and zone:IsShown()then zone:Hide()end
  return
 end
 if not zone then
  zone=bar:CreateTexture(nil,'ARTWORK',nil,1)
  zone:SetTexture([[Interface\Buttons\WHITE8X8]])
  zone:SetVertexColor(1,.94,.76,.16)
  timingZones[bar]=zone
 end
 local edge=bar.channeling and 'LEFT'or'RIGHT'
 local width=bar:GetWidth()*math.min(1,.3/duration)
 if zone.edge~=edge then
  zone:ClearAllPoints()
  zone:SetPoint('TOP'..edge,bar,'TOP'..edge)
  zone:SetPoint('BOTTOM'..edge,bar,'BOTTOM'..edge)
  zone.edge=edge
 end
 if zone:GetWidth()~=width then zone:SetWidth(width)end
 if not zone:IsShown()then zone:Show()end
end
local function watchTiming(bar)
 if not bar or not bar.HookScript or nativeGuides[bar]then return end
 nativeGuides[bar]=true
 for _,script in ipairs({'OnEvent','OnShow','OnHide','OnSizeChanged'})do
  bar:HookScript(script,paintTimingZone)
 end
end
local function applyTimingGuides(enabled,player,alternate,target)
 timingEnabled=enabled
 if enabled then
  watchTiming(player);watchTiming(alternate);watchTiming(target)
  if not finishHooked and hooksecurefunc and CastingBarFrame_FinishSpell then
   hooksecurefunc('CastingBarFrame_FinishSpell',function(bar)
    if nativeGuides[bar]then paintTimingZone(bar)end
   end)
   finishHooked=true
  end
 end
 for bar in pairs(nativeGuides)do paintTimingZone(bar)end
end
local function suppress(bar,alpha)
 local state=owned[bar]
 if not state or state.suppressing then return end
 if alpha==nil then
  alpha=bar:GetAlpha()
  if alpha==0 then return end
 end
 state.restoreAlpha=alpha
 if alpha~=0 then
  state.suppressing=true;bar:SetAlpha(0);state.suppressing=nil
 end
end
function owner.IsHiding(bar)return owned[bar]~=nil end
local function take(bar)
 if not bar or owned[bar]then return end
 owned[bar]={restoreAlpha=bar:GetAlpha()}
 if not hooked[bar]then
  hooked[bar]=true
  if bar.HookScript then bar:HookScript('OnShow',suppress)end
  if hooksecurefunc then hooksecurefunc(bar,'SetAlpha',suppress)end
 end
 suppress(bar)
end
function owner.Apply()
 local horizontal=R.HorizontalTimers
 local settings=horizontal and horizontal.config
 local mode=settings and settings.castPlacement
 local c=L.config
 local hasCast=horizontal and horizontal.Replaces(2)or false
 local suppressNative=mode==4
 if not hasCast and L.enabled and L.db.enabled and c and (mode==3 or c.hideNativeCast)then
  for _,key in ipairs(L.keys)do local source=c[key..'Source']
   if L.BarAllowed(2,nil,nil,key)and(source==2 or(source==8 and L.HasListCast(c[key..'Items'])))then hasCast=true;break end
  end
 end
 if mode==3 and L.db.enabled and c and c.enabled==false and L.db.castEnabled then hasCast=true end
 if hasCast then
  if settings and settings.showNativeCast~=nil then suppressNative=settings.showNativeCast~=true
  else suppressNative=true end
 end
 local primary,alternate,target=CastingBarFrame,PlayerCastingBarFrame,TargetFrameSpellBar
 local hideTarget=settings and settings.hideTargetCast==true
 for bar,state in pairs(owned)do
  if not(suppressNative and(bar==primary or bar==alternate)or hideTarget and bar==target)then
   owned[bar]=nil
   if bar:GetAlpha()==0 then bar:SetAlpha(state.restoreAlpha)end
  end
 end
 if suppressNative then take(primary);take(alternate)end
 if hideTarget then take(target)end
 owner.bar=suppressNative and(primary or alternate)or nil
 applyTimingGuides(c and c.timingGuides==true,primary,alternate,target)
end
local apply=L.Apply
L.Apply=function(...)
 if R.HorizontalTimers then R.HorizontalTimers.LoadSettings()end
 local a,b=apply(...)
 local c=L.config;local active={};for _,key in ipairs(L.keys)do active[key]=not c[key..'Deleted']end
 if c.readouts then for _,row in ipairs(c.readouts)do if row.key then active[row.key]=true end end end
 local schema=E.CPA.schemas.resources
 if E.RemoveResourceSearchSection then for _,s in ipairs(schema.sections)do local key=s.id and s.id:match('^lane_(.+)$')
  if key and not active[key]then E.RemoveResourceSearchSection(s.id)end
 end end
 for _,key in ipairs(L.keys)do if active[key]and L.EnsureEditorSection then L.EnsureEditorSection(key)end end
 if c.readouts and L.EnsureEditorSection then for _,row in ipairs(c.readouts)do if row.key then L.EnsureEditorSection(row.key)end end end
 L.styleActive=true;L.TickStyle();owner.Apply()
 if R.HorizontalTimers then R.HorizontalTimers.Apply()end
 return a,b
end
local tick=L.Tick
L.Tick=function(now)L.TickStyle();return tick(now)end
end

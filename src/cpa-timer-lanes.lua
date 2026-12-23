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

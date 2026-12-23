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

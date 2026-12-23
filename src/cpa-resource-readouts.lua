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

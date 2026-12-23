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

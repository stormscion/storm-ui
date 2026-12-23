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

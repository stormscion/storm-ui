-- Five target-bound points, sharing lane positions and the sleeping scheduler.
-- Native UVs/artwork: original 3.3.5 FrameXML ComboFrame.xml. No native hooks.
do
local E=EpochModsStormscion;local R=E.Resources;local L=R.TimerLanes;local API=R.LaneAPI
local N={state={duration=0,expires=0,tag='combo',points=0},starts={}}
R.ComboPoints=N
local keys=L.keys
local native=[[Interface\ComboFrame\ComboPoint]]
local circle=[[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]]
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
function N.FitSize(size,span,style,horizontal)
 return math.min(size,span/(2*overhang(style,horizontal)))
end
function N.PointFraction(index,span,meterSpan,size,style,horizontal,compact)
 if span<=0 then return .5 end
 -- The native highlight can extend farther than the empty dot.
 local inset=size*overhang(style,horizontal)
 local half=math.max(0,math.min(span,meterSpan)*.5-inset)
 if compact then
  -- Plain circles fill more of their texture than the native point art.
  local pitch=size*(style==1 and 1.18 or 1.25)
  half=math.min(half,2*pitch)
 end
 return .5+(index-3)*half/(2*span)
end
function N.SegmentBend(along,span,steps,amplitude)
 local t=span>0 and math.min(1,.5+math.abs(along)/span)or .5
 -- Match the closest pill along the meter. A continuous meter has no discrete rows.
 -- Sample one half of the symmetric curve so ties pick the same edge on either end.
 if steps>0 then t=math.floor(t*steps+.5)/steps end
 return math.sin(math.pi*t)*amplitude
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
 N.guid=guid;N.available=not not valid;N.state.points=points
end
local previewState={duration=0,expires=0,tag='combo',points=3}
function N.Get(_,preview)
 if preview then return previewState end
 return N.enabled and N.available and N.state or nil
end
local function cell(parent)
 local f=CreateFrame('Frame',nil,parent);f:EnableMouse(false)
 f.empty=f:CreateTexture(nil,'BACKGROUND');f.ready=f:CreateTexture(nil,'ARTWORK');f.shine=f:CreateTexture(nil,'OVERLAY');f.shine:SetBlendMode('ADD')
 return f
end
local function look(f,size,style)
 if f.size==size and f.style==style then return end
 f.size,f.style=size,style;f:SetSize(size,size)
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
  local fillSize=N.CustomCircleFillSize(size)
  for _,t in ipairs({f.empty,f.ready})do
   t:SetTexture(circle);t:SetTexCoord(0,1,0,1);t:SetPoint('CENTER',f,'CENTER');t:SetSize(fillSize,fillSize)
  end
  f.shine:SetTexture(circle);f.shine:SetTexCoord(0,1,0,1);f.shine:SetPoint('CENTER',f,'CENTER',0,0);f.shine:SetSize(size*1.4,size*1.4)
 end
end
local function rgba(t,r,g,b,a)
 if t.r~=r or t.g~=g or t.b~=b or t.a~=a then t:SetVertexColor(r,g,b,a);t.r,t.g,t.b,t.a=r,g,b,a end
end
function N.Render(now)
 if R.IsDisplaySuspended()then return false end
 if not N.available and not N.visible and not API.Preview()then return false end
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
   if not L.enabled or not L.db.enabled or API.Preview()then h.fade=on and 1 or 0;h.fadeStart=nil;h.target=on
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
   local bounds=slot.fill.bounds;local horizontal=bounds.horizontal
   local span=horizontal and bounds.right-bounds.left or bounds.top-bounds.bottom
   local g=slot.meter.geometry
   local steps=R.SegmentCount(L.db.segmentCount)-1
   local centerSpan=steps*g.spacing
   local meterSpan=centerSpan+2*(slot.meter.segmentEndPadding or L.padding)
   local rows=L.db.segmentCount==0 and 0 or steps
   local size=N.FitSize(L.CurrentWidth(11,L.config),math.min(span,meterSpan),style,horizontal)
   local compact=L.config.comboCompact
   local points=slot.selected.points or 0;local color=slot.currentItem and slot.currentItem.color or L.config.comboColor
   local empty=L.config.comboEmptyColor
   for i=1,5 do
    local f=h.cells[i];if not f then f=cell(h);h.cells[i]=f end
    look(f,size,style)
    if f.bounds~=bounds or f.pointSize~=size or f.pointStyle~=style or f.meterSpan~=meterSpan or f.compact~=compact or f.rows~=rows then
     local at=N.PointFraction(i,span,meterSpan,size,style,horizontal,compact)
     local x,y
     if compact then
      local along=(at-.5)*span
      local cross=g.offset+slot.fill.laneOffset+N.SegmentBend(along,centerSpan,rows,16*g.curvature*g.mirror)
      if horizontal then x,y=along,-cross else x,y=cross,along end
     else
      x,y=API.SparkPoint(slot.fill,at)
     end
     if f.x~=x or f.y~=y then f:ClearAllPoints();f:SetPoint('CENTER',slot.host,'CENTER',x,y);f.x,f.y=x,y end
     f.bounds,f.pointSize,f.pointStyle,f.meterSpan,f.compact,f.rows=bounds,size,style,meterSpan,compact,rows
    end
    local gained=N.starts[i];local age=gained and now-gained;local glow,fill=0,i<=points and 1 or 0
    if f.filled~=nil and f.filled~=(i<=points)and not API.Preview()then f.fadeStart=now;f.fadeFrom=f.fill or(f.filled and 1 or 0)end
    f.filled=i<=points
    if API.Preview()then f.fadeStart=nil end
    if f.fadeStart then
     local t=math.min(1,math.max(0,(now-f.fadeStart)/.24));t=t*t*(3-2*t)
     fill=f.fadeFrom+(fill-f.fadeFrom)*t
     if t>=1 then f.fadeStart=nil else alive=true end
    end
    if age and age>=0 and age<.7 and i<=points and not API.Preview()then
     -- Native rhythm: highlight rises, then a short additive shine fades away.
     fill=math.min(1,age/.16)
     glow=age<.2 and age/.2 or math.max(0,1-(age-.2)/.5)
     alive=true
    end
    f.fill=fill
    if style==1 then rgba(f.empty,1,1,1,1);rgba(f.ready,1,1,1,fill);rgba(f.shine,1,1,1,glow*.85)
    else rgba(f.empty,empty[1],empty[2],empty[3],1);rgba(f.ready,color[1],color[2],color[3],fill);rgba(f.shine,color[1]+(1-color[1])*.5,color[2]+(1-color[2])*.5,color[3]+(1-color[3])*.5,glow*.65)end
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

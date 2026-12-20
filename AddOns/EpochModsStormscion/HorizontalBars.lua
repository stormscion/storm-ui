-- The horizontal views share native cast timing and the Resources swing tracker.
do
local E=EpochModsStormscion;local C,R=E.CPA,E.Resources
local H={bars={}};E.HorizontalBars=H;R.HorizontalTimers=H
local spec={{id='cast',source=2,title='Horizontal cast bar'},
 {id='playerSwing',source=9,unit='player',title='Horizontal player swing'},
 {id='targetSwing',source=10,unit='target',title='Horizontal target swing'}}
H.entries=spec
local optionsBySource={[2]='cast',[9]='playerSwing',[10]='targetSwing'}
local activeSources,explicitModes={},{}
local function hasResourcesTimer(resource,source)
 local lanes=resource.lanes
 local L=R.TimerLanes
 if not lanes or not L then return false end
 for _,key in ipairs(L.keys)do
  local mode=lanes[key..'Source']
  if not lanes[key..'Deleted']then
   if mode==source then return key end
   if mode==8 then
    for _,item in ipairs(lanes[key..'Items']or{})do
     if item.type=='timer'and item.source==source then return key end
    end
   end
  end
 end
 return false
end
local function explicit(cfg,key)
 local mode=cfg and cfg[key..'Placement']
 if mode==1 or mode==2 or mode==3 or mode==4 and key=='cast'then return mode end
end
function H.Placement(source)
 local resource=E.Settings('resources')
 local cfg=resource.horizontalTimers
 local key=optionsBySource[source]
 if not key then return end
 return explicit(cfg,key)or cfg and cfg[key]==true and 2
  or resource.enabled and hasResourcesTimer(resource,source)and 3 or 1
end
local castEvents={'UNIT_SPELLCAST_START','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_INTERRUPTED',
 'UNIT_SPELLCAST_FAILED','UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_CHANNEL_STOP'}
local white=[[Interface\Buttons\WHITE8X8]]
local defaults={castColor={1,.7,0},channelColor={.25,.8,1},swingColor={1,.15,.15}}
local driver,lanes,running,dirty,probeUntil
local editing=false
local activeCast={}
local function nativeCast()return CastingBarFrame or PlayerCastingBarFrame end
function H.LoadSettings()
 local resource=E.Settings('resources')
 local cfg=resource.horizontalTimers
 if type(cfg)~='table'then
  cfg={};resource.horizontalTimers=cfg
  local old=E.PlayerFrame and E.Settings('playerframe')
  if old and old.castBarAdjust==true then
   cfg.cast=true;cfg.castWidth=old.castBarWidth;cfg.castHeight=old.castBarHeight
  end
 end
 H.config=cfg;lanes=resource.lanes or defaults
 for source,key in pairs(optionsBySource)do
  local mode=explicit(cfg,key)
  explicitModes[source]=mode
  activeSources[source]=mode==2 or mode==nil and cfg[key]==true
 end
 H.sparkEnabled=resource.castSpark~=false
 return cfg
end
function H.Replaces(source)
 return activeSources[source]==true
end
function H.HasEnabledBars()
 return H.Replaces(2)or H.Replaces(9)or H.Replaces(10)
end
function H.BlocksResources(source)
 local mode=explicitModes[source]
 return activeSources[source]==true or mode~=nil and mode~=3
end
function H.HasConfiguredBars()
 return H.Placement(2)==2 or H.Placement(9)==2 or H.Placement(10)==2
end
local placementPaths={}
for source,key in pairs(optionsBySource)do placementPaths['horizontalTimers.'..key..'Placement']=source end
local setResource=R.Set
R.Set=function(path,value,defer)
 local source=placementPaths[path]
 if source and value==3 then
  local resource=E.Settings('resources')
  local L=R.TimerLanes
  if not resource.enabled or not L then return false,'Enable Resources before placing a timer there.'end
  if InCombatLockdown()then return false,'Change the timer placement outside combat.'end
  local key=hasResourcesTimer(resource,source)
  if not key then
   local ok,message=L.AddLane('left',nil,source)
   if ok==false then ok,message=L.AddLane('right',nil,source)end
   if ok==false then return false,message end
  end
  local lanes=L.GetSettings()
  lanes.enabled=true
  if key and lanes.timerDisplayMode=='off'then lanes[key..'Reveal']=true end
 end
 return setResource(path,value,defer)
end
local function currentLayout(cfg,id)
 local layouts=cfg.layouts
 return type(layouts)=='table'and type(layouts[id])=='table'and layouts[id]or nil
end
function H.Scale(id)
 local saved=H.config and currentLayout(H.config,id)
 return math.max(.5,math.min(2,tonumber(saved and saved.scale)or 1))
end
function H.Borderless(id)
 local saved=H.config and currentLayout(H.config,id)
 return saved and saved.borderless==true or false
end
function H.IsHidden(id)
 local saved=H.config and currentLayout(H.config,id)
 return saved and saved.hidden==true or false
end
function H.SetLayoutOption(id,key,value)
 local path='horizontalTimers.layouts.'..id
 if key then C.Set('resources',path..'.'..key,value)
 else C.Set('resources',path,{hidden=H.IsHidden(id)or nil})end
end
function H.SetPosition(id,x,y,scale)
 local path='horizontalTimers.layouts.'..id
 C.Set('resources',path..'.x',x);C.Set('resources',path..'.y',y)
 C.Set('resources',path..'.scale',math.max(.5,math.min(2,scale)))
end
function H.Size(id)
 local cfg=H.config or H.LoadSettings()
 local cast=id=='cast';local native=cast and nativeCast()or(not cast and TargetFrameSpellBar)
 local key=cast and'cast'or'swing'
 local saved=currentLayout(cfg,id)
 local width=tonumber(saved and saved.width or cfg[key..'Width'])or 0
 local height=tonumber(saved and saved.height or cfg[key..'Height'])or 0
 local nativeWidth,nativeHeight=0,0
 if native then nativeWidth,nativeHeight=native:GetWidth(),native:GetHeight()end
 return width>=70 and math.min(width,460)or(nativeWidth>0 and nativeWidth or cast and 195 or 150),
  height>=8 and math.min(height,38)or(nativeHeight>0 and nativeHeight or cast and 13 or 10)
end
local function label(parent,point,justify,x)
 local text=parent:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 text:SetPoint(point,parent,point,x,0);text:SetJustifyH(justify)
 if text.SetWordWrap then text:SetWordWrap(false)end
 return text
end
local function setShown(frame,value)
 if value and not frame:IsShown()then frame:Show()
 elseif not value and frame:IsShown()then frame:Hide()end
end

-- Fixed-size quarter circles keep the same smooth contour at every bar size.
local cornerTexture=[[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]]
local function roundedLayer(bar,layer,r,g,b,a,count)
 local pieces={}
 for i=1,count or 7 do
  local piece=bar:CreateTexture(nil,layer)
  piece:SetVertexColor(r,g,b,a)
  pieces[i]=piece
 end
 return pieces
end
local function roundedShape(width,height,inset,radius)
 local left,right,top,bottom=inset,width-inset,inset,height-inset
 local inside=bottom-top
 local pieces={}
 local function add(x1,x2,y1,y2,u1,u2,v1,v2)
  pieces[#pieces+1]={left=x1,right=x2,y=y1,height=y2-y1,
   top=(y1-top)/inside,bottom=(y2-top)/inside,u1=u1,u2=u2,v1=v1,v2=v2}
 end
 add(left,left+radius,top,top+radius,0,.5,0,.5)
 add(left+radius,right-radius,top,top+radius)
 add(right-radius,right,top,top+radius,.5,1,0,.5)
 add(left,right,top+radius,bottom-radius)
 add(left,left+radius,bottom-radius,bottom,0,.5,.5,1)
 add(left+radius,right-radius,bottom-radius,bottom)
 add(right-radius,right,bottom-radius,bottom,.5,1,.5,1)
 return pieces
end
local function rimShape(width,height,inset,radius)
 local shape=roundedShape(width,height,0,radius)
 shape[2].height=inset
 shape[4].right=inset
 shape[6].y,shape[6].height=height-inset,inset
 shape[8]={left=width-inset,right=width,y=radius,height=height-2*radius}
 return shape
end
local function layoutLayer(pieces,shape,width,inset)
 pieces.inset,pieces.width=inset,width-inset*2
 pieces.left,pieces.right=nil,nil
 for i,piece in ipairs(pieces)do
  local part=shape[i]
  piece.shape=part
  piece:SetHeight(part.height)
  piece.from,piece.to=nil,nil
  local texture=part.u1 and cornerTexture or white
  if piece:GetTexture()~=texture then
   piece:SetTexture(texture)
   if not part.u1 then piece:SetTexCoord(0,1,0,1)end
  end
 end
end
local function paintLayer(bar,pieces,left,right)
 if pieces.left==left and pieces.right==right then return end
 pieces.left,pieces.right=left,right
 for _,piece in ipairs(pieces)do
  local shape=piece.shape
  local from,to=math.max(left,shape.left),math.min(right,shape.right)
  if to>from and shape.height>0 then
   if piece.from~=from then
    piece:ClearAllPoints();piece:SetPoint('TOPLEFT',bar,'TOPLEFT',from,-shape.y)
   end
   if piece.from~=from or piece.to~=to then
    piece:SetWidth(to-from)
    if shape.u1 then
     local uvScale=(shape.u2-shape.u1)/(shape.right-shape.left)
     piece:SetTexCoord(shape.u1+(from-shape.left)*uvScale,shape.u1+(to-shape.left)*uvScale,shape.v1,shape.v2)
    end
    piece.from,piece.to=from,to
   end
   setShown(piece,true)
  else setShown(piece,false)end
 end
end
local function shadeFill(pieces,r,g,b,a)
 for _,piece in ipairs(pieces)do
  local shape=piece.shape
  local bottom,top=.94-.43*shape.bottom,.94-.43*shape.top
  piece:SetGradientAlpha('VERTICAL',r*bottom,g*bottom,b*bottom,a,r*top,g*top,b*top,a)
 end
end

local function make(id)
 local bar=CreateFrame('StatusBar',nil,UIParent);H.bars[id]=bar
 bar:SetFrameStrata('LOW');bar:EnableMouse(false)
 bar:SetMinMaxValues(0,1)
 -- Keep rim pieces out of the body entirely. A higher frame also lets
 -- the rounded track cover the inside of the four corner patches.
 bar.rim=roundedLayer(bar,'BACKGROUND',.53,.47,.36,1,8)
 local surface=CreateFrame('Frame',nil,bar)
 surface:SetAllPoints(bar);surface:SetFrameLevel(bar:GetFrameLevel()+1);surface:EnableMouse(false)
 bar.track=roundedLayer(surface,'BACKGROUND',.07,.08,.10,1)
 bar.fill=roundedLayer(surface,'ARTWORK',1,1,1,1)
 bar.zone=roundedLayer(surface,'OVERLAY',1,1,1,.16)
 local foreground=CreateFrame('Frame',nil,surface)
 foreground:SetAllPoints(bar);foreground:SetFrameLevel(bar:GetFrameLevel()+2);foreground:EnableMouse(false)
 local time=label(foreground,'RIGHT','RIGHT',-5);bar.time=time
 bar.name=label(foreground,'LEFT','LEFT',5);bar.name:SetPoint('RIGHT',time,'LEFT',-3,0)
 bar.spark=foreground:CreateTexture(nil,'OVERLAY')
 bar.spark:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]]);bar.spark:SetBlendMode('ADD')
 bar:Hide();return bar
end
local function layout(bar,id)
 if bar.stormLayoutDragging then return end
 local width,height=H.Size(id)
 local cast=id=='cast';local anchor=cast and nativeCast()or(id=='targetSwing'and TargetFrame or PlayerFrame)
 local scale=(anchor and anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()or 1)*H.Scale(id)
 bar:ClearAllPoints();bar:SetScale(scale);bar:SetSize(width,height)
 local saved=currentLayout(H.config,id)
 local inset=H.Borderless(id)and 0 or math.min(1,height*.16,width*.16)
 local radius=math.min(4,math.max(1.75,height*.23),height*.45,width*.45)
 bar.inset=inset;bar.visibleBar=not H.IsHidden(id)
 local shapeVersion=bar.shapeVersion
 if not shapeVersion or shapeVersion.width~=width or shapeVersion.height~=height
    or shapeVersion.inset~=inset or shapeVersion.visible~=bar.visibleBar then
  bar.shapeVersion={width=width,height=height,inset=inset,visible=bar.visibleBar}
  local shape=roundedShape(width,height,inset,radius-inset)
  layoutLayer(bar.track,shape,width,inset)
  layoutLayer(bar.fill,shape,width,inset)
  layoutLayer(bar.zone,shape,width,inset)
  bar.r=nil
  if bar.visibleBar and inset>0 then
   layoutLayer(bar.rim,rimShape(width,height,inset,radius),width,0)
   paintLayer(bar,bar.rim,0,width)
  else
   for _,piece in ipairs(bar.rim)do setShown(piece,false)end
  end
  paintLayer(bar,bar.track,0,bar.visibleBar and width or 0)
 end
 local x,y=tonumber(saved and saved.x),tonumber(saved and saved.y)
 if x and y then bar:SetPoint('CENTER',UIParent,'CENTER',x/scale,y/scale)
 elseif cast and nativeCast()then bar:SetPoint('CENTER',nativeCast(),'CENTER',0,0)
 elseif not cast and anchor then bar:SetPoint('TOP',anchor,'BOTTOM',0,-6)
 else bar:SetPoint('CENTER',UIParent,'BOTTOM',0,id=='targetSwing'and 159 or id=='playerSwing'and 143 or 90)end
 local size=math.max(7,math.min(15,height-2))
 bar.labelSize,bar.lastSpell,bar.timerSpace=size,nil,nil
 C.Font(bar.name,size,'OUTLINE');C.Font(bar.time,size,'OUTLINE');bar.spark:SetSize(9,height+5)
end
local function write(text,value)if text:GetText()~=value then text:SetText(value)end end
local function readout(remaining)
 if remaining<1 then return string.format('%.1f',math.floor(math.max(0,remaining)*10)/10)end
 return tostring(math.ceil(remaining))
end
function H.WriteLabels(bar,spell,ready,remaining)
 local clock=ready and ''or readout(remaining)
 write(bar.time,clock)
 -- Reserve the decimal countdown throughout the cast so the name stays still.
 local space=math.ceil(math.max(3,#clock)*bar.labelSize*.56)+3
 spell=spell or ''
 if bar.lastSpell~=spell or bar.timerSpace~=space then
  bar.lastSpell,bar.timerSpace=spell,space
  bar.time:SetWidth(space)
  local available=bar.shapeVersion.width-space-15
  local size=bar.labelSize
  local value=spell
  if E.FitUnitName and spell~=''then
   repeat
    C.Font(bar.name,size,'OUTLINE')
    value=E.FitUnitName(bar.name,spell,available)
    size=size-1
   until value==spell or size<math.max(9,bar.labelSize-2)
  end
  write(bar.name,value)
 end
end
local function paint(bar,value,remaining,duration,spell,channel,ready,color)
 value=math.max(0,math.min(1,value))
 if bar:GetValue()~=value then bar:SetValue(value)end
 local fillWidth=bar.inset+bar.fill.width*value
 paintLayer(bar,bar.fill,bar.inset,bar.visibleBar and fillWidth or 0)
 local r,g,b,a=C.Color(color)
 if bar.r~=r or bar.g~=g or bar.b~=b or bar.a~=a then
  shadeFill(bar.fill,r,g,b,a)
  bar.r,bar.g,bar.b,bar.a=r,g,b,a
 end
 H.WriteLabels(bar,spell,ready,remaining)
 if bar.visibleBar and lanes.timingGuides==true and not ready then
  local inner,edge=bar.zone.width,bar.inset
  local guide=inner*math.min(1,.3/duration)
  if channel then paintLayer(bar,bar.zone,edge,edge+guide)
  else paintLayer(bar,bar.zone,edge+inner-guide,edge+inner)end
 else paintLayer(bar,bar.zone,0,0)end
 if bar.visibleBar and H.sparkEnabled and not ready then
  if bar.sparkAt~=fillWidth then
   bar.spark:ClearAllPoints();bar.spark:SetPoint('CENTER',bar,'LEFT',fillWidth,0);bar.sparkAt=fillWidth
  end
  setShown(bar.spark,true)
 else setShown(bar.spark,false)end
 setShown(bar,true)
end
local function castColor(channel)
 local base=channel and lanes.separateChannelColor and(lanes.channelColor or defaults.channelColor)or(lanes.castColor or defaults.castColor)
 return R.AuraColors and R.AuraColors.Color('cast',base)or base
end
local function paintLayout()
 for _,entry in ipairs(spec)do
  local bar=H.bars[entry.id]
  if bar and H.Replaces(entry.source)then
   paint(bar,.62,1.1,2.5,entry.title,false,false,entry.unit and(lanes.swingColor or defaults.swingColor)or castColor(false))
   setShown(bar.time,bar.visibleBar);setShown(bar.name,bar.visibleBar)
  end
 end
end
local function update()
 if editing then
  paintLayout();running=nil;driver:SetScript('OnUpdate',nil)
  return
 end
 local now=GetTime()
 local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')
 local alive=not dead and probeUntil and now<probeUntil and H.Replaces(2)
 if not dead and H.Replaces(2)and (dirty or alive or(activeCast.ends and now>=activeCast.ends))then
  activeCast.name,activeCast.starts,activeCast.ends,activeCast.channel=R.ReadActiveCast()
  dirty=nil
  if activeCast.ends and activeCast.ends<=now then activeCast.name=nil;activeCast.ends=nil end
 end
 for _,entry in ipairs(spec)do
  local bar=H.bars[entry.id]
  if bar and H.IsHidden(entry.id)then setShown(bar,false)
  elseif bar then
   local state=not dead and H.Replaces(entry.source)and entry.unit and R.Swings.Get(entry.unit,now)
   if state then
    local remaining=state.expires-now
    paint(bar,1-remaining/state.duration,remaining,state.duration,nil,false,state.ready,lanes.swingColor or defaults.swingColor)
    if not state.ready then alive=true end
   elseif not dead and entry.source==2 and H.Replaces(2)and activeCast.name then
    local duration=activeCast.ends-activeCast.starts;local remaining=activeCast.ends-now
    local part=remaining/duration
    paint(bar,activeCast.channel and part or 1-part,remaining,duration,activeCast.name,activeCast.channel,false,castColor(activeCast.channel))
    alive=true
   else setShown(bar,false)end
  end
 end
 if not alive then running=nil;driver:SetScript('OnUpdate',nil)end
end
function H.Wake()
 if not editing and not running and driver and H.HasEnabledBars()then
  running=true;driver:SetScript('OnUpdate',update)
 end
end
local function event(_,event,unit)
 if event:sub(1,15)=='UNIT_SPELLCAST_'then
  if unit~='player'then return end
  dirty=true
  probeUntil=GetTime()+.15
 else
  dirty=true
  if event=='PLAYER_ALIVE'or event=='PLAYER_UNGHOST'or event=='PLAYER_DEAD'then R.Swings.Configure()end
  if event=='PLAYER_ENTERING_WORLD'or event=='UI_SCALE_CHANGED'then
   for id,bar in pairs(H.bars)do layout(bar,id)end
  end
 end
 H.Wake()
end
function H.Apply()
 if not H.HasEnabledBars()then
  if driver then driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil)end
  activeCast.name,activeCast.ends,dirty,running,probeUntil=nil,nil,nil,nil,nil
  for _,bar in pairs(H.bars)do bar:Hide()end
  return
 end
 if not driver then driver=CreateFrame('Frame');H.driver=driver;driver:SetScript('OnEvent',event)end
 driver:UnregisterAllEvents()
 for _,name in ipairs({'PLAYER_ENTERING_WORLD','UI_SCALE_CHANGED','PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_TARGET_CHANGED'})do driver:RegisterEvent(name)end
 if H.Replaces(2)then for _,name in ipairs(castEvents)do driver:RegisterEvent(name)end
 else activeCast.name,activeCast.ends=nil,nil end
 for _,entry in ipairs(spec)do
  if H.Replaces(entry.source)then
   local bar=H.bars[entry.id]or make(entry.id);layout(bar,entry.id)
   setShown(bar.time,bar.visibleBar);setShown(bar.name,bar.visibleBar)
   if not bar.visibleBar and not editing then bar:Hide()end
  elseif H.bars[entry.id]then H.bars[entry.id]:Hide()end
 end
 dirty=true;probeUntil=nil
 if editing then paintLayout()else H.Wake()end
end
function H.SetLayoutPreview(wanted)
 if wanted then
  if not H.HasConfiguredBars()then return false end
  if not H.HasEnabledBars()then R.ApplySettings()end
  if not H.HasEnabledBars()then return false end
  editing=true
  if driver then running=nil;driver:SetScript('OnUpdate',nil)end
  H.Apply();return true
 end
 if editing then
  editing=false;dirty=true
  for id,bar in pairs(H.bars)do
   layout(bar,id);bar:Hide()
  end
  H.Wake()
 end
end

local function settingsSections()
 local prefix='horizontalTimers.'
 local function placement(source,label,choices)
  return {key=prefix..optionsBySource[source]..'Placement',label=label,type='select',options=choices,
   getDefault=function()return H.Placement(source)end}
 end
 local cast={
  placement(2,'Player cast bar',{'Native','Horizontal','Resources','Hidden'}),
  {key=prefix..'showNativeCast',label='Also show native player cast bar',type='toggle',
   getDefault=function()
    local resource=E.Settings('resources')
    return not explicit(resource.horizontalTimers,'cast')and H.Placement(2)==3 and not(resource.lanes and resource.lanes.hideNativeCast)
   end,
   visible=function()local mode=H.Placement(2);return mode==2 or mode==3 end},
  {key=prefix..'hideTargetCast',label='Hide target cast bar',type='toggle',default=false,
   tooltip='Hides the Blizzard cast bar under the target frame.'},
  {key='lanes.timingGuides',label='Show cast and swing timing shading',type='toggle',default=false,
   tooltip='Shades the final 300 milliseconds on Resources and horizontal bars, including native cast bars.'},
 }
 local swings={
  placement(9,'Player swing timer',{'Off','Horizontal','Resources'}),
  placement(10,'Target swing timer',{'Off','Horizontal','Resources'}),
 }
 for _,fields in ipairs({cast,swings})do
  for _,field in ipairs(fields)do field.module='resources'end
 end
 cast[#cast+1]={type='action',label='Arrange horizontal bars',toolbar='module',arrange='horizontalTimers',
  visible=H.HasConfiguredBars,tooltip='Move enabled cast and swing bars. Click a bar to set its size, scale and border.'}
 return {{id='horizontal_timers',title='Cast bars',fields=cast},{id='horizontal_swings',title='Swing bars',fields=swings}}
end
C.schemas.horizontalBars={title='Horizontal Bars',noMaster=true,hideActions=true,focusSections=true,sections=settingsSections()}
end

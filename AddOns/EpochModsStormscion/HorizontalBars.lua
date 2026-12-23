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
local completed={}
-- Use learned ranks, including server-specific ranks, independently of the
-- optional future-spells panel. Rebuild only on the next ranked cast.
local learnedRanks
function H.IsDownrank(name,rank)
 local n=tonumber(rank)
 if not name or not n or not GetSpellName or not GetSpellTabInfo or not GetNumSpellTabs then return false end
 if not learnedRanks then
  local ranks={}
  local tabs=GetNumSpellTabs()or 0
  for tab=1,tabs do
   local _,_,offset,count=GetSpellTabInfo(tab)
   for slot=(offset or 0)+1,(offset or 0)+(count or 0)do
    local spell,subtext=GetSpellName(slot,BOOKTYPE_SPELL or 'spell')
    local number=type(subtext)=='string'and tonumber(subtext:match('%d+'))
    if spell and number then ranks[spell]=math.max(ranks[spell]or 0,number)end
   end
  end
  if not next(ranks)then return false end
  learnedRanks=ranks
 end
 return n<(learnedRanks[name]or 0)
end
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
 -- Keep the old Resources palette and swing spark when two configured
 -- displays disagreed. New profiles always read the same settings.
 if cfg.resourceStyleOverride==nil then
  local manual=resource.lanes and resource.lanes.priorityBuffsV1 and resource.lanes.separateChannelColor
  if resource.lanes and R.TimerLanes then
   for _,key in ipairs(R.TimerLanes.keys)do
    if resource.lanes[key..'Source']==2 and resource.lanes[key..'Custom']then manual=true end
    for _,item in ipairs(resource.lanes[key..'Items']or{})do if item.source==2 and item.color then manual=true end end
   end
  end
  cfg.resourceStyleOverride=not not (manual or cfg.showCastSpark~=nil and cfg.showCastSpark~=(resource.castSpark~=false)
    or resource.castSpark==false and cfg.showCastSpark==nil)
 end
 H.config=cfg;lanes=resource.lanes or defaults
 for source,key in pairs(optionsBySource)do
  local mode=explicit(cfg,key)
  explicitModes[source]=mode
  activeSources[source]=mode==2 or mode==nil and cfg[key]==true
 end
 H.sparkEnabled=cfg.resourceStyleOverride and resource.castSpark~=false or not cfg.resourceStyleOverride and cfg.showCastSpark~=false
 H.sparkPower=math.max(.1,math.min(1,(tonumber(cfg.sparkIntensity)or 100)/100))
 return cfg
end
function H.UseSharedStyle()
 local cfg=H.config or H.LoadSettings()
 cfg.resourceStyleOverride=false
 return R.ApplySettings()
end
function H.ResourceSpark(db)
 local cfg=db.horizontalTimers
 if not cfg or cfg.resourceStyleOverride then return db.castSpark~=false,(db.castSparkOpacity or 90)/100 end
 return cfg.showCastSpark~=false,H.sparkPower or 1
end
function H.TimerText(db,size,flags)
 local cfg=db.horizontalTimers
 if cfg and not cfg.resourceStyleOverride then
  size=cfg.timerFontSize or size
  if cfg.timerOutline then flags=cfg.timerOutline==1 and ''or cfg.timerOutline==3 and'THICKOUTLINE'or'OUTLINE'end
  return size,flags,cfg.timerPrecision
 end
 return size,flags
end
function H.Snap(frame,x)
 local scale=frame and frame.GetEffectiveScale and frame:GetEffectiveScale()or 1
 if scale<=0 then return x end
 return math.floor(x*scale+.5)/scale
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
function H.ResourceOwner(source)
 if not optionsBySource[source]then return end
 return hasResourcesTimer(E.Settings('resources'),source)
end
-- Invoked only by an explicit Add in Resources. Reuse an existing priority
-- list when changing its route instead of creating a second cast or swing.
function H.PlaceInResources(source,side,segment)
 if InCombatLockdown()then return false,'Change the timer placement outside combat.'end
 local L=R.TimerLanes
 local key=H.ResourceOwner(source)
 if not key then
  local ok
  ok,key=L.AddLane(side,segment,source)
  if not ok then return ok,key end
 end
 local ok,msg=R.Set('horizontalTimers.'..optionsBySource[source]..'Placement',3)
 if ok==false then return ok,msg end
 return true,key
end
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
 -- Circle.tga has a radius of .48. Crop its transparent gutter so each
 -- quarter meets the straight edge at the tangent, including the outer rim.
 local lo,hi=.02,.98
 add(left,left+radius,top,top+radius,lo,.5,lo,.5)
 add(left+radius,right-radius,top,top+radius)
 add(right-radius,right,top,top+radius,.5,hi,lo,.5)
 add(left,right,top+radius,bottom-radius)
 add(left,left+radius,bottom-radius,bottom,lo,.5,.5,hi)
 add(left+radius,right-radius,bottom-radius,bottom)
 add(right-radius,right,bottom-radius,bottom,.5,hi,.5,hi)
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

local function make(id,parent)
 local bar=CreateFrame('StatusBar',nil,parent or UIParent)
 if not parent then H.bars[id]=bar;bar:SetFrameStrata('LOW')end
 bar:EnableMouse(false)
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
 bar.face=foreground
 local time=label(foreground,'RIGHT','RIGHT',-5);bar.time=time
 bar.name=label(foreground,'LEFT','LEFT',5);bar.name:SetPoint('RIGHT',time,'LEFT',-3,0)
 bar.spark=surface:CreateTexture(nil,'OVERLAY')
 bar.spark:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]]);bar.spark:SetBlendMode('ADD')
 bar:Hide();return bar
end
-- The horizontal cast and its settings sample share the same drawing layers.
function H.NewCastPreview(parent)return make('cast',parent)end
local castOptions={showCastIcon=true,showCastSpark=true,showLagSpark=false,contextCastColors=true}
function H.CastOption(key)
 if castOptions[key]==nil then return end
 if not H.config or H.config[key]==nil then return castOptions[key]end
 return H.config[key]==true
end
function H.SetCastOption(key,value)
 if castOptions[key]~=nil then C.Set('resources','horizontalTimers.'..key,value)end
end
local function latency()
 if not GetNetStats then return 0 end
 local _,_,home,world=GetNetStats()
 return math.max(0,tonumber(world)or tonumber(home)or 0)/1000
end
local function styleBar(bar,width,height,storm,cast)
 local cfg=H.config
 bar.stormStyle=storm
 bar.showRank=cast and cfg.showSpellRank==true
 bar.castSpark=nil
 if cast then bar.castSpark=cfg.showCastSpark~=false end
 bar.lagEnabled=cast and cfg.showLagSpark==true
 if bar.lagEnabled and not bar.lag then
  bar.lag=bar.face:CreateTexture(nil,'ARTWORK')
  bar.lag:SetTexture(white)
  bar.lag:SetGradientAlpha('VERTICAL',1,.21,.07,1,1,.87,.46,1)
 end
 if bar.lag then bar.lag:Hide();bar.lag:SetSize(2,height-4);bar.lagAt=nil end
 if storm and not bar.trim then
  local function strip()
   local t=bar.face:CreateTexture(nil,'BACKGROUND');t:SetTexture(white);return t
  end
  local t={edge=strip(),divider=strip(),dividerLower=strip(),
   bezel=bar.face:CreateTexture(nil,'ARTWORK'),icon=bar.face:CreateTexture(nil,'BORDER')}
  t.bezel:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\CastBezel.tga]])
  t.edge:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\CastSpark.tga]])
  t.edge:SetVertexColor(1,1,.96,1)
  t.edge:SetBlendMode('ADD')
  t.edge:SetPoint('CENTER',bar.spark,'CENTER',0,0)
  t.divider:SetGradientAlpha('VERTICAL',1,.93,.77,.28,1,.93,.77,0)
  t.dividerLower:SetGradientAlpha('VERTICAL',1,.93,.77,0,1,.93,.77,.28)
  bar.trim=t
 end
 local t=bar.trim
 if t then for _,part in pairs(t)do setShown(part,storm)end end
 bar.time:SetTextColor(1,storm and .89 or 1,storm and .63 or 1)
 bar.time:SetJustifyH(storm and 'CENTER'or 'RIGHT')
 bar.sparkAt,bar.r=nil,nil
 bar.iconSpace=0
 if storm then
  local size=height
  local icon=(not cast or cfg.showCastIcon~=false)and size>=12 and width>=100
  setShown(t.bezel,icon);setShown(t.icon,icon)
  if icon then
   -- The rim covers the portrait's outer pixels at every UI scale.
   t.bezel:SetSize(size,size);t.bezel:SetPoint('LEFT',bar,'LEFT',0,0)
   local art=size*(SetPortraitToTexture and .9 or .62)
   t.icon:SetSize(art,art);t.icon:SetPoint('CENTER',t.bezel,'CENTER',0,0)
   bar.iconSpace=size
  end
  local pixel=E.ClientCompat and E.ClientCompat.PixelToUIUnitFactor and E.ClientCompat.PixelToUIUnitFactor()/(bar:GetEffectiveScale()or 1)or 1
  bar.coreHeight=height-2*bar.inset
  t.edge:SetSize(2.5*pixel,bar.coreHeight)
  local half=(height-4)*.5
  t.divider:SetSize(pixel,half);t.divider:SetPoint('BOTTOMRIGHT',bar.time,'LEFT',-2,0)
  t.dividerLower:SetSize(pixel,half);t.dividerLower:SetPoint('TOP',t.divider,'BOTTOM',0,0)
 end
 -- Center both labels even when a long name uses a smaller font.
 -- Half a unit compensates for the lower edge of the outlined glyphs.
 local labelY=(cast or storm)and .5 or 0
 bar.name:ClearAllPoints();bar.name:SetPoint('LEFT',bar,'LEFT',5+bar.iconSpace,labelY)
 bar.endPad=storm and math.max(5,bar.shapeVersion.radius)or 5
 bar.time:ClearAllPoints();bar.time:SetPoint('RIGHT',bar,'RIGHT',-bar.endPad,labelY)
 bar.name:SetHeight(height);bar.name:SetJustifyV('MIDDLE')
 bar.time:SetHeight(height);bar.time:SetJustifyV('MIDDLE')
end
local function styleGlass(bar,shape,width,inset,storm)
 if not storm then
  if bar.glass then paintLayer(bar,bar.glass,0,0)end
  return
 end
 -- Use the track's exact quarter circles on both ends of the highlight.
 local glass=bar.glass or roundedLayer(bar.face,'BACKGROUND',1,1,1,1)
 bar.glass=glass
 layoutLayer(glass,shape,width,inset)
 for i,piece in ipairs(glass)do
  if i<4 then piece:SetGradientAlpha('VERTICAL',.77,.88,1,0,1,.98,.88,.33)
  elseif i>4 then piece:SetGradientAlpha('VERTICAL',.01,.015,.04,.52,.01,.015,.04,0)
  else piece:SetVertexColor(1,1,1,0)end
 end
 paintLayer(bar,glass,0,bar.visibleBar and width or 0)
end
local function layout(bar,id,preview)
 if bar.stormLayoutDragging then return end
 local width,height=H.Size(id)
 local cast=id=='cast';local anchor=cast and nativeCast()or(id=='targetSwing'and TargetFrame or PlayerFrame)
 local scale=not preview and (anchor and anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()or 1)*H.Scale(id)
 if not preview then bar:ClearAllPoints();bar:SetScale(scale)end
 bar:SetSize(width,height)
 local saved=currentLayout(H.config,id)
 local inset=H.Borderless(id)and 0 or math.min(1,height*.16,width*.16)
 local radius=math.min(4,math.max(1.75,height*.23),height*.45,width*.45)
 local style=cast and 'castStyle'or 'swingStyle'
 local storm=H.config[style]~=1
 if storm then radius=math.min(height*.47,10)end
 bar.inset=inset;bar.visibleBar=preview or not H.IsHidden(id)
 local shapeVersion=bar.shapeVersion
 if not shapeVersion or shapeVersion.width~=width or shapeVersion.height~=height
    or shapeVersion.storm~=storm or shapeVersion.inset~=inset or shapeVersion.visible~=bar.visibleBar then
  bar.shapeVersion={width=width,height=height,inset=inset,visible=bar.visibleBar,radius=radius,storm=storm}
  local shape=roundedShape(width,height,inset,radius-inset)
  layoutLayer(bar.track,shape,width,inset)
  layoutLayer(bar.fill,shape,width,inset)
  layoutLayer(bar.zone,shape,width,inset)
  styleGlass(bar,shape,width,inset,storm)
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
 if preview then -- Preview anchors belong to the settings pane.
 elseif x and y then bar:SetPoint('CENTER',UIParent,'CENTER',x/scale,y/scale)
 elseif cast and nativeCast()then bar:SetPoint('CENTER',nativeCast(),'CENTER',0,0)
 elseif not cast and anchor then bar:SetPoint('TOP',anchor,'BOTTOM',0,-6)
 else bar:SetPoint('CENTER',UIParent,'BOTTOM',0,id=='targetSwing'and 159 or id=='playerSwing'and 143 or 90)end
 local size=math.max(7,math.min(15,height-2))
 if storm then size=math.max(7,size-3)end
 size=math.max(7,math.min(height-2,H.config.timerFontSize or size))
 bar.outline=H.config.timerOutline==1 and ''or H.config.timerOutline==3 and'THICKOUTLINE'or'OUTLINE'
 bar.labelSize,bar.lastSpell,bar.timerSpace=size,nil,nil
 styleBar(bar,width,height,storm,cast)
 C.Font(bar.name,size,bar.outline);C.Font(bar.time,size,bar.outline)
 bar.spark:SetTexture(storm and [[Interface\AddOns\EpochModsStormscion\Media\CPA\CastSpark.tga]]or [[Interface\CastingBar\UI-CastingBar-Spark]])
 bar.spark:SetAlpha(H.sparkPower or 1)
 if bar.trim then bar.trim.edge:SetAlpha(H.sparkPower or 1)end
 bar.spark:SetSize(storm and math.min(7,height*.37)or 9,storm and bar.coreHeight*1.12 or height+5)
end
local function write(text,value)if text:GetText()~=value then text:SetText(value)end end
local function readout(remaining,storm)
 local precision=H.config and H.config.timerPrecision
 if precision==2 then return tostring(math.ceil(remaining))end
 if precision==3 then return string.format('%.1f',math.ceil(math.max(0,remaining)*10)/10)end
 if storm and remaining<=9.9 then return string.format('%.1f',math.ceil(math.max(0,remaining)*10)/10)end
 if remaining<1 then return string.format('%.1f',math.floor(math.max(0,remaining)*10)/10)end
 return tostring(math.ceil(remaining))
end
function H.WriteLabels(bar,spell,ready,remaining,rank)
 local clock=ready and ''or readout(remaining,bar.stormStyle)
 write(bar.time,clock)
 -- Reserve the decimal countdown throughout the cast so the name stays still.
 local space=math.ceil(math.max(H.config and H.config.timerPrecision==3 and 4 or 3,#clock)*bar.labelSize*.56)+3
 spell=spell or ''
 rank=(bar.showRank or bar.downrank)and rank or nil
 if bar.lastSpell~=spell or bar.timerSpace~=space or bar.lastRank~=rank then
  bar.lastRank=rank
  bar.lastSpell,bar.timerSpace=spell,space
  bar.time:SetWidth(space)
  local available=bar.shapeVersion.width-space-10-(bar.endPad or 5)-(bar.iconSpace or 0)
  if bar.iconSpace then bar.name:SetWidth(math.max(1,available+2))end
  local size=bar.labelSize
  local value=spell
  if E.FitUnitName and spell~=''then
   repeat
    C.Font(bar.name,size,bar.outline)
    value=E.FitUnitName(bar.name,spell,available-(rank and math.ceil((#rank+1)*size*.6)or 0))
    size=size-1
   until value==spell or size<math.max(9,bar.labelSize-2)
  end
  write(bar.name,rank and (value==''and rank or value..' '..rank)or value)
 end
end
local function paint(bar,value,remaining,duration,spell,channel,ready,color,rank,icon,lag)
 value=math.max(0,math.min(1,value))
 if bar:GetValue()~=value then bar:SetValue(value)end
 local start=math.max(bar.inset,bar.iconSpace or 0)
 local finish=bar.shapeVersion.width-bar.inset
 local fillWidth=start+(finish-start)*value
 paintLayer(bar,bar.fill,bar.inset,bar.visibleBar and value>0 and fillWidth or 0)
 local r,g,b,a=C.Color(color)
 if bar.r~=r or bar.g~=g or bar.b~=b or bar.a~=a then
  shadeFill(bar.fill,r,g,b,a)
  if bar.stormStyle then bar.spark:SetVertexColor(.62+.38*r,.62+.38*g,.62+.38*b,a)
  elseif bar.trim then bar.spark:SetVertexColor(1,1,1,1)end
  bar.r,bar.g,bar.b,bar.a=r,g,b,a
 end
 if bar.trim and bar.trim.icon:IsShown()then
  icon=icon or [[Interface\Icons\INV_Misc_QuestionMark]]
  if bar.lastIcon~=icon then
   if SetPortraitToTexture then SetPortraitToTexture(bar.trim.icon,icon)else bar.trim.icon:SetTexture(icon)end
   bar.lastIcon=icon
  end
 end
 H.WriteLabels(bar,spell,ready,remaining,rank)
 if bar.visibleBar and lanes.timingGuides==true and not ready then
  local inner,edge=finish-start,start
  local guide=inner*math.min(1,.3/duration)
  if channel then paintLayer(bar,bar.zone,edge,edge+guide)
  else paintLayer(bar,bar.zone,edge+inner-guide,edge+inner)end
 else paintLayer(bar,bar.zone,0,0)end
 if bar.lagEnabled and bar.visibleBar and lag and lag>0 then
  local span=math.min(1,lag/duration)*(finish-start)
  local x=math.max(start+1,math.min(finish-1,channel and start+span or finish-span))
  if bar.lagAt~=x then
   bar.lag:ClearAllPoints();bar.lag:SetPoint('CENTER',bar,'LEFT',x,0);bar.lagAt=x
  end
  setShown(bar.lag,true)
 elseif bar.lag then setShown(bar.lag,false)end
 local spark=bar.visibleBar and (bar.castSpark==true or bar.castSpark==nil and H.sparkEnabled)and not ready
 if bar.stormStyle then
  -- The core follows the vertical fill front, tapering inside the rounded ends.
  spark=spark and fillWidth>start and fillWidth<finish
  setShown(bar.trim.edge,spark)
  if spark and bar.sparkAt~=fillWidth then
   -- Only the outer ellipse pulses. The narrow center stays steady.
   local pulse=0
   if duration>=.8 and not (E.ReducedMotion and E.ReducedMotion())then
    pulse=(.5-.5*math.cos(value*math.pi*2*math.min(3,math.floor(duration+.5))))^2
   end
   bar.spark:SetAlpha((.62+.24*pulse)*(H.sparkPower or 1))
   local radius=bar.shapeVersion.radius-bar.inset
   local depth=math.min(fillWidth-bar.inset,finish-fillWidth)
   local cut=depth<radius and radius-math.sqrt(math.max(0,depth*(2*radius-depth)))or 0
   local coreHeight=bar.shapeVersion.height-2*(bar.inset+cut)
   if bar.coreHeight~=coreHeight then
    bar.trim.edge:SetHeight(coreHeight);bar.spark:SetHeight(coreHeight*1.12);bar.coreHeight=coreHeight
   end
  end
 end
 if spark then
  if bar.sparkAt~=fillWidth then
   bar.spark:ClearAllPoints();bar.spark:SetPoint('CENTER',bar,'LEFT',fillWidth,0);bar.sparkAt=fillWidth
  end
  setShown(bar.spark,true)
 else setShown(bar.spark,false)end
 setShown(bar,true)
end
local healingNames
local healTint,goldTint,channelTint={.23,.85,.46,1},{1,.77,.19,1},{.29,.73,1,1}
local function healingSpell(name)
 if not healingNames then
  healingNames={}
  local function add(ids)
   for _,id in ipairs(ids)do
    local spell=GetSpellInfo and GetSpellInfo(id)
    if spell then healingNames[spell]=true end
   end
  end
  if E.HealPredictionBackend then add(E.HealPredictionBackend.DirectHealFamilies or {})end
  -- Group heals, healing channels, pet heals and first aid.
  add({5185,8936,2061,2060,635,19750,331,8004,596,32546,1064,740,64843,47540,755,136,746})
 end
 return healingNames[name]
end
function H.CastPalette(channel,name,preview,manual,resource)
 local cfg=H.config or defaults
 local palette=lanes or defaults
 local base=channel and palette.separateChannelColor and(palette.channelColor or defaults.channelColor)or manual or palette.castColor or defaults.castColor
 if cfg.contextCastColors~=false and not(resource and cfg.resourceStyleOverride)then
  base=(preview or healingSpell(name))and healTint or channel and channelTint or goldTint
 end
 return base
end
local function castColor(channel,name,preview)
 local base=H.CastPalette(channel,name,preview)
 return R.AuraColors and R.AuraColors.Color('cast',base)or base
end
function H.PaintCastPreview(bar,progress,refresh)
 bar.downrank=nil
 if refresh then layout(bar,'cast',true)end
 paint(bar,progress,2.5*(1-progress),2.5,'Healing Touch',false,false,castColor(false,nil,true),'7',[[Interface\Icons\Spell_Nature_HealingTouch]],.15)
end
local function paintSwing(bar,remaining,duration,kind,ready,sampleLabel)
 local name,icon=sampleLabel
 if bar.stormStyle then
  if kind=='ranged'then name,icon='Ranged Attack',[[Interface\Icons\Ability_Marksmanship]]
  else name,icon='Auto Attack',[[Interface\Icons\Ability_MeleeDamage]]end
 end
 paint(bar,1-remaining/duration,remaining,duration,name,false,ready,lanes.swingColor or defaults.swingColor,nil,icon)
end
local function paintLayout()
 for _,entry in ipairs(spec)do
  local bar=H.bars[entry.id]
  if bar and H.Replaces(entry.source)then
   if entry.id=='cast'then H.PaintCastPreview(bar,.62)
   else paintSwing(bar,.95,2.5,'main',false,entry.title)end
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
 if completed.untilTime and (dead or now>=completed.untilTime)then completed.untilTime=nil end
 local alive=not dead and probeUntil and now<probeUntil and H.Replaces(2)
 if not dead and H.Replaces(2)and (dirty or alive or(activeCast.ends and now>=activeCast.ends))then
  activeCast.name,activeCast.starts,activeCast.ends,activeCast.channel,activeCast.rank,activeCast.icon=R.ReadActiveCast()
  if activeCast.name and (activeCast.starts~=completed.starts or activeCast.name~=completed.name)then completed.untilTime=nil end
  activeCast.downrank=not H.config.showSpellRank and H.IsDownrank(activeCast.name,activeCast.rank)
  if H.config.showLagSpark and activeCast.name and activeCast.sampledStart~=activeCast.starts then
   activeCast.sampledStart,activeCast.lag=activeCast.starts,latency()
  end
  dirty=nil
  if activeCast.ends and activeCast.ends<=now then activeCast.name=nil;activeCast.ends=nil end
 end
 for _,entry in ipairs(spec)do
  local bar=H.bars[entry.id]
  if bar and H.IsHidden(entry.id)then setShown(bar,false)
  elseif bar then
   local state=not dead and H.Replaces(entry.source)and entry.unit and R.Swings.Get(entry.unit,now)
   if state then
    paintSwing(bar,state.expires-now,state.duration,state.kind,state.ready)
    if not state.ready then alive=true end
   elseif entry.source==2 and H.Replaces(2)and completed.untilTime then
    bar.downrank=completed.downrank
    paint(bar,1,0,1,completed.name,false,true,castColor(false,completed.name),completed.rank,completed.icon)
    alive=true
   elseif not dead and entry.source==2 and H.Replaces(2)and activeCast.name then
    bar.downrank=activeCast.downrank
    local duration=activeCast.ends-activeCast.starts;local remaining=activeCast.ends-now
    local part=remaining/duration
    paint(bar,activeCast.channel and part or 1-part,remaining,duration,activeCast.name,activeCast.channel,false,castColor(activeCast.channel,activeCast.name),activeCast.rank,activeCast.icon,activeCast.lag)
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
local function event(_,event,unit,spell,rank,lineID)
 if event=='SPELLS_CHANGED'or event=='LEARNED_SPELL_IN_TAB'then learnedRanks=nil;return end
 if event:sub(1,15)=='UNIT_SPELLCAST_'then
  if unit~='player'then return end
  if event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_CHANNEL_START'then
   completed.untilTime=nil
   activeCast.id=lineID
  elseif event=='UNIT_SPELLCAST_SUCCEEDED'and activeCast.name and not activeCast.channel
     and (not spell or spell==activeCast.name)
     and (not lineID or lineID==0 or not activeCast.id or activeCast.id==0 or activeCast.id==lineID)then
   -- The client can clear casting info before the next draw. Preserve only
   -- confirmed successes for a short final frame, never delaying a new cast.
   completed.name,completed.starts=activeCast.name,activeCast.starts
   completed.rank,completed.icon,completed.downrank=activeCast.rank,activeCast.icon,activeCast.downrank
   completed.untilTime=GetTime()+.10
  end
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
 learnedRanks=nil
 completed.untilTime=nil
 if not H.HasEnabledBars()then
  if driver then driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil)end
  activeCast.name,activeCast.ends,dirty,running,probeUntil=nil,nil,nil,nil,nil
  for _,bar in pairs(H.bars)do bar:Hide()end
  return
 end
 if not driver then driver=CreateFrame('Frame');H.driver=driver;driver:SetScript('OnEvent',event)end
 driver:UnregisterAllEvents()
 for _,name in ipairs({'PLAYER_ENTERING_WORLD','UI_SCALE_CHANGED','PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_TARGET_CHANGED'})do driver:RegisterEvent(name)end
 if H.Replaces(2)then
  driver:RegisterEvent('SPELLS_CHANGED');driver:RegisterEvent('LEARNED_SPELL_IN_TAB')
  for _,name in ipairs(castEvents)do driver:RegisterEvent(name)end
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
  {key=prefix..'castStyle',label='Cast bar style',type='select',options={'Native-like','Storm (default)'},default=2,
   visible=function()return H.Placement(2)==2 end,tooltip='Storm uses a rounded frame and a gold countdown in tenths for the last ten seconds.'},
  {key=prefix..'showLagSpark',label='Lag spark',type='toggle',default=false,
   visible=function()return H.Placement(2)==2 end,tooltip='Mark the estimated latency before a cast or channel ends. The preview uses 150 ms.'},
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
  {key=prefix..'swingStyle',label='Horizontal swing bar style',type='select',options={'Native-like','Storm (default)'},default=2,
   visible=function()return H.Placement(9)==2 or H.Placement(10)==2 end,
   tooltip='Storm uses the rounded cast bar frame, moving spark and gold countdown for horizontal swing timers.'},
 }
 for _,fields in ipairs({cast,swings})do
  for _,field in ipairs(fields)do field.module='resources'end
 end
 cast[#cast+1]={type='action',label='Arrange horizontal bars',toolbar='module',arrange='horizontalTimers',
  visible=H.HasConfiguredBars,tooltip='Move enabled cast and swing bars. Click a bar to set its size, scale and border.'}
 local appearance={
  {type='action',label='Use shared style',action=H.UseSharedStyle,visible=function()return H.config and H.config.resourceStyleOverride end,
   tooltip='This profile has a separate Resources look. Use the shared palette, text and spark settings for both displays.'},
  {key=prefix..'contextCastColors',label='Color by spell type',type='toggle',default=true,tooltip='Healing spells use green, channels blue and other casts gold. Conditional colors take priority.'},
  {key='lanes.castColor',label='Cast color',type='color',rgbOnly=true,visible=function()return not H.CastOption('contextCastColors')end},
  {key='lanes.separateChannelColor',label='Separate channel color',type='toggle',visible=function()return not H.CastOption('contextCastColors')end},
  {key='lanes.channelColor',label='Channel color',type='color',rgbOnly=true,visible=function()return not H.CastOption('contextCastColors')and lanes and lanes.separateChannelColor end},
  {key='lanes.swingColor',label='Swing color',type='color',rgbOnly=true},
  {key=prefix..'showCastSpark',label='Moving spark',type='toggle',default=true},
  {key=prefix..'sparkIntensity',label='Spark intensity (%)',type='range',min=10,max=100,step=5,default=100,applyMode='live',visible=function()return H.CastOption('showCastSpark')end},
  {key=prefix..'timerPrecision',label='Timer precision',type='select',options={'Automatic','Seconds','Tenths'},default=1},
  {key=prefix..'timerFontSize',label='Timer text size',type='range',min=7,max=24,step=1,default=12,applyMode='live',tooltip='Horizontal bars cap text at the available height.'},
  {key=prefix..'timerOutline',label='Timer outline',type='select',options={'None','Outline','Thick outline'},default=2},
  {key=prefix..'showCastIcon',label='Show spell icon',type='toggle',default=true,
   visible=function()return H.Placement(2)==2 and (not H.config or H.config.castStyle~=1)end,tooltip='Show spell artwork on Storm bars at least 100 by 12.'},
  {key=prefix..'showSpellRank',label='Always show spell rank',type='toggle',default=false,
   visible=function()return H.Placement(2)==2 end,tooltip='Lower ranks always show their number. Enable to show the highest rank too.'},
 }
 for _,f in ipairs(appearance)do f.module='resources'end
 H.appearance={id='cast_swing_appearance',title='Cast & swing appearance',fields=appearance}
 return {{id='horizontal_timers',title='Cast bars',fields=cast},{id='horizontal_swings',title='Swing bars',fields=swings},H.appearance}
end
C.schemas.horizontalBars={title='Horizontal Bars',noMaster=true,hideActions=true,focusSections=true,sections=settingsSections()}
end

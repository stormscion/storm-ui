-- Client adapters used by Storm UI. No additions to the game's globals or widget methods.
do
local E=EpochModsStormscion
if not E then return end
local C={}
E.ClientCompat=C

function C.SetShown(region,shown)
 if shown then
  if not region:IsShown()then region:Show()end
 elseif region:IsShown()then region:Hide()end
end

function C.DisableTextureSnapping(texture)
 if type(texture.SetSnapToPixelGrid)=='function'then texture:SetSnapToPixelGrid(false)end
 if type(texture.SetTexelSnappingBias)=='function'then texture:SetTexelSnappingBias(0)end
end

function C.PixelToUIUnitFactor()
 if type(GetCurrentResolution)=='function'and type(GetScreenResolutions)=='function'then
  local index=GetCurrentResolution()
  if type(index)=='number'and index>=1 then
   local resolution=select(index,GetScreenResolutions())
   local height=type(resolution)=='string'and tonumber(resolution:match('%d+%D+(%d+)'))
   if height and height>0 then return 768/height end
  end
 end
 if type(GetPhysicalScreenSize)=='function'then
  local _,height=GetPhysicalScreenSize()
  if type(height)=='number'and height>0 then return 768/height end
 end
 return 1
end

-- The client advances the animation. Lua runs only on completion.
function C.NewTimer(owner)
 local group,animation,callback
 local timer={}
 function timer.Clear()
  if not callback then return end
  callback=nil
  group:Stop()
 end
 function timer.Schedule(delay,fn)
  if not animation then
   group=owner:CreateAnimationGroup()
   animation=group:CreateAnimation()
   animation:SetScript('OnFinished',function()
    local run=callback
    callback=nil
    if run then run()end
   end)
  else
   timer.Clear()
  end
  callback=fn
  animation:SetDuration(delay)
  animation:Play()
 end
 return timer
end
end

-- One aura scan and rule evaluation for the player displays that use conditional colors.
do
local E=EpochModsStormscion
local S={};E.ConditionalColors=S
S.id='conditionalColors'
S.bars={'Health','Power','Cast','Shield'}
S.maxRules=12
S.debuffs={
 {'Magic',{.2,.6,1}}, {'Curse',{.6,0,1}}, {'Disease',{.6,.4,0}}, {'Poison',{0,.6,0}},
}
local powerTypes={[2]=0,[3]=1,[4]=2,[5]=3,[6]=6}
local legacySlots={{'health',1},{'mana',2},{'druidRage',2,3},{'druidEnergy',2,5},{'shield',4}}
local surfaces,states,compiled,seenTypes={},{},{},{}
local requested={}
local helpful,harmful,driver,palette
local watching,feedsAuras,animated,formRules
S.targetHealthDefault={.88,.29,.63}
local targetHealth=E.CPA and E.CPA.TargetHealth
local targetRGB={}
local targetColor
local function paintTarget()
 local client=surfaces.playerframe
 if client and client.paintTarget then client.paintTarget()end
end
function S.TargetHealthColor(guid)
 if targetColor and targetHealth.lowGUID and (not guid or guid==targetHealth.lowGUID)then return targetColor end
end
function S.ApplyTargetHealthColor(cfg)
 if not targetHealth then return end
 cfg=cfg or S.Settings()
 local tint=cfg.targetHealth
 local active=cfg.enabled~=false and (not tint or tint.enabled~=false)
  and (E.ModuleEnabled('playerframe')or E.ModuleEnabled('nameplates'))
 if active then
  local r,g,b=E.CPA.Color(tint and tint.color,S.targetHealthDefault)
  targetRGB.r,targetRGB.g,targetRGB.b=r,g,b
  targetColor=targetRGB
 else targetColor=nil end
 targetHealth.Listen('conditionalColors',active and paintTarget or nil)
 paintTarget()
end
local function copyColor(color,default)
 color=type(color)=='table'and color or default
 return {color.r or color[1],color.g or color[2],color.b or color[3]}
end
local function strength(rule,default)
 return math.max(0,math.min(1,(tonumber(rule.strength)or default)/100))
end
S.Strength=strength
function S.PowerType(option)return powerTypes[option]end
function S.WatchesPower()return formRules end

function S.Settings()
 local cfg=E.Settings(S.id)
 cfg.rules=cfg.rules or {}
 cfg.debuff=cfg.debuff or {}
 cfg.order=cfg.order or {}
 if cfg.importedV1 then return cfg end
 local old=E.Settings('resources')
 local druid=UnitClass and select(2,UnitClass('player'))=='DRUID'
 local function import(key,source,bar,power)
  if not source or not(source.auraColorEnabled or tonumber(source.auraColorId))then return end
  cfg.rules[key]=cfg.rules[key]or {enabled=source.auraColorEnabled==true,spell=tostring(source.auraColorId or ''),
   filter=source.auraColorType or 1,bar=bar,power=power or 1,
   color=copyColor(source.auraColorValue,{1,.3,.85}),strength=source.auraColorStrength or 100}
 end
 for _,slot in ipairs(legacySlots)do
  local key,bar,power=unpack(slot)
  local source=old[key]
  if druid and power then source=source or old.mana end
  if not power or druid then import(key,source,bar,power or (key=='mana'and druid and 2 or 1))end
 end
 local lanes=old.lanes
 if type(lanes)=='table'then
  local id=lanes.castAuraColorId or lanes.castSpellColorId
  local enabled=lanes.castAuraColorEnabled
  if enabled==nil then enabled=lanes.castSpellColorEnabled end
  if enabled or tonumber(id)then
   import('cast',{auraColorEnabled=enabled,auraColorId=id,
    auraColorValue=lanes.castAuraColorValue or lanes.castSpellColorValue or {.35,.72,1}},3)
  end
 end
 local health=old.health
 if health then
  local d=cfg.debuff
  if d.enabled==nil then d.enabled=health.debuffTint==true end
  if d.strength==nil then d.strength=health.debuffTintStrength or 25 end
  for _,entry in ipairs(S.debuffs)do
   local key=entry[1]
   d[key]=d[key]or copyColor(health['debuffTintColor'..key],entry[2])
  end
 end
 -- Keep IDs stable so editing a rule never redirects a pooled config control.
 if #cfg.order==0 then
  for _,key in ipairs({'health','mana','druidRage','druidEnergy','shield','cast'})do
   if cfg.rules[key]then cfg.order[#cfg.order+1]=key end
  end
 end
 cfg.importedV1=true
 return cfg
end

local function state(name,bar)
 local group=states[name]
 if not group then group={};states[name]=group end
 if not group[bar]then group[bar]={keep=1,r=0,g=0,b=0,out={}}end
 return group[bar]
end
local function sample(s,now)
 if not s.started then return end
 local t=math.min(1,math.max(0,(now-s.started)/.22))
 t=t*t*(3-2*t)
 s.keep=s.fromKeep+(s.toKeep-s.fromKeep)*t
 s.r,s.g,s.b=s.fromR+(s.toR-s.fromR)*t,s.fromG+(s.toG-s.fromG)*t,s.fromB+(s.toB-s.fromB)*t
 if t==1 then s.started=nil end
end
local function retarget(s,rule,color,weight,now,instant)
 local r,g,b=0,0,0
 if color then r,g,b=(color.r or color[1]or 1)*weight,(color.g or color[2]or 1)*weight,(color.b or color[3]or 1)*weight end
 if s.rule==rule and s.toKeep==1-weight and s.toR==r and s.toG==g and s.toB==b and not(instant and s.started)then return end
 if not s.rule and not rule and s.keep==1 and not s.started then return end
 sample(s,now)
 s.rule,s.toKeep,s.toR,s.toG,s.toB=rule,1-weight,r,g,b
 if instant then
  s.keep,s.r,s.g,s.b,s.started=s.toKeep,r,g,b,nil
 else
  s.fromKeep,s.fromR,s.fromG,s.fromB=s.keep,s.r,s.g,s.b
  s.started=now;animated=true
 end
 return true
end
local function active(rule,client,bar)
 if bar==5 then return rule.bar==2 and (not rule.powerType or rule.powerType==0)end
 return rule.bar==bar and
  (not rule.powerType or client.power and client.power()==rule.powerType)
end

function S.Tick(now)
 if not animated then return false end
 animated=false
 for name,group in pairs(states)do
  local changed
  for _,s in pairs(group)do
   if s.started then sample(s,now);changed=true;if s.started then animated=true end end
  end
  if changed and surfaces[name]then surfaces[name].paint(true)end
 end
 if not animated and driver then driver:SetScript('OnUpdate',nil)end
 return animated
end
local function onUpdate()S.Tick(GetTime())end
function S.Animating()return animated end
function S.Evaluate(snapPower)
 local now=GetTime()
 for name,client in pairs(surfaces)do
  local changed
  for bar=1,client.hasManaReadout and 5 or #S.bars do
   local winner
   local wanted=bar==5 and client.hasManaReadout()or bar<5 and client.has(bar)
   if wanted then
    for _,rule in ipairs(compiled)do
     if rule.seen and active(rule,client,bar)then winner=rule;break end
    end
   end
   local s=winner and state(name,bar)or states[name]and states[name][bar]
   if s and retarget(s,winner and winner.key,winner and winner.color,winner and winner.weight or 0,now,
     not wanted or not watching or snapPower and (bar==2 or bar==5))then
    changed=true
   end
  end
  local key,color
  if palette and client.has(1)then
   for _,entry in ipairs(S.debuffs)do
    if seenTypes[entry[1]]then key=entry[1];color=palette[key]or entry[2];break end
   end
  end
  local s=key and state(name,0)or states[name]and states[name][0]
  if s and retarget(s,key,color,key and strength(palette,25)or 0,now,true)then changed=true end
  if changed then client.paint()end
 end
 if driver then driver:SetScript('OnUpdate',animated and not feedsAuras and onUpdate or nil)end
 if animated and feedsAuras then surfaces.resources.wake()end
end

function S.Color(name,bar,base,auraOnly)
 local group=states[name]
 local aura=group and group[bar]
 local debuff=group and bar==1 and not auraOnly and group[0]
 if (not aura or aura.keep==1)and(not debuff or debuff.keep==1)then return base end
 local out=(aura or debuff).out
 local r,g,b=base[1],base[2],base[3]
 if aura then r,g,b=r*aura.keep+aura.r,g*aura.keep+aura.g,b*aura.keep+aura.b end
 if debuff then r,g,b=r*debuff.keep+debuff.r,g*debuff.keep+debuff.g,b*debuff.keep+debuff.b end
 out[1],out[2],out[3],out[4]=r,g,b,base[4]or 1
 return out
end
function S.HasTint(name,bar)
 local group=states[name]
 local aura=group and group[bar]
 local debuff=group and bar==1 and group[0]
 return aura and aura.keep~=1 or debuff and debuff.keep~=1
end
function S.WantsSurface(name,bar)
 local caps=requested[name]
 return caps and (not bar or caps[bar])
end
function S.BeginScan()
 if not watching then return false end
 for _,rule in ipairs(compiled)do rule.seen=nil end
 for k in pairs(seenTypes)do seenTypes[k]=nil end
 return true
end
function S.Observe(name,id,filter,expires,now,debuffType)
 if expires and expires>0 and expires<=now then return end
 if debuffType and filter=='HARMFUL'then seenTypes[debuffType]=true end
 for _,rule in ipairs(compiled)do
  if rule.filter==filter and (id==rule.spell or name==rule.name)then rule.seen=true end
 end
end
function S.Scan()
 if not S.BeginScan()then return end
 local now=GetTime()
 for _,filter in ipairs({'HELPFUL','HARMFUL'})do
  if filter=='HELPFUL'and helpful or filter=='HARMFUL'and harmful then
   for i=1,40 do
    local name,_,_,_,kind,_,expires,_,_,_,id=UnitAura('player',i,filter)
    if not name then break end
    S.Observe(name,id,filter,expires,now,kind)
   end
  end
 end
 S.Evaluate()
end
local function anySurface(bar)
 local wanted
 for name,client in pairs(surfaces)do
  local caps=requested[name]
  if not caps then caps={};requested[name]=caps end
  caps[bar]=true
  if client.has(bar)then wanted=true end
 end
 return wanted
end
function S.ApplySettings()
 for k in pairs(requested)do requested[k]=nil end
 for i=#compiled,1,-1 do compiled[i]=nil end
 for k in pairs(seenTypes)do seenTypes[k]=nil end
 helpful,harmful,palette=nil,nil,nil
 local cfg=S.Settings()
 S.ApplyTargetHealthColor(cfg)
 formRules=nil
 if cfg.enabled~=false then
  for _,key in ipairs(cfg.order)do
   local rule=cfg.rules[key]
   local spell=rule and tonumber(rule.spell)
   local bar=rule and tonumber(rule.bar)
   local mix=rule and strength(rule,100)
   if rule and rule.enabled~=false and spell and spell>0 and S.bars[bar]and mix>0 and anySurface(bar)then
    local harmfulRule=rule.filter==2
    local power=bar==2 and powerTypes[rule.power]or nil
    compiled[#compiled+1]={key=key,spell=spell,name=GetSpellInfo(spell),filter=harmfulRule and'HARMFUL'or'HELPFUL',
     color=rule.color or {1,.3,.85},weight=mix,bar=bar,powerType=power}
    formRules=formRules or power~=nil
    if harmfulRule then harmful=true else helpful=true end
   end
  end
  if cfg.debuff.enabled and strength(cfg.debuff,25)>0 and anySurface(1)then palette=cfg.debuff;harmful=true end
 end
 watching=helpful or harmful
 feedsAuras=surfaces.resources and surfaces.resources.feedsAuras()
 if watching and not driver then
  driver=CreateFrame('Frame');S.driver=driver
  driver:SetScript('OnEvent',function(_,event,unit)
   if event=='UNIT_AURA'then if unit=='player'then S.Scan()end
   elseif not unit or unit=='player'then S.Evaluate(true)end
  end)
 end
 if driver then
  driver:UnregisterAllEvents()
  if watching and not feedsAuras then driver:RegisterEvent('UNIT_AURA')end
  if watching and formRules then
   driver:RegisterEvent('UNIT_DISPLAYPOWER');driver:RegisterEvent('UPDATE_SHAPESHIFT_FORM')
  end
 end
 if watching then S.Scan()else S.Evaluate();S.Tick(GetTime())end
end
function S.Attach(name,client)
 surfaces[name]=client
 S.ApplySettings()
end
function S.HasRules()return not not watching end
end

-- Scoped compatibility for the recovered CPA ResourceHUD, original 3.3.5 only.
-- The source module follows below; no global frame/API shims are installed.
local E=EpochModsStormscion
local resourceKinds={'health','mana'}
if not E then return end
E.CPA=E.CPA or {};E.CPA.schemas=E.CPA.schemas or {}
local nativeCreateFrame=CreateFrame
local nativeUnitCastingInfo, nativeUnitChannelInfo=UnitCastingInfo,UnitChannelInfo
local nativeGetSpellInfo=GetSpellInfo
local nativeUnitPower,nativeUnitPowerMax,nativeUnitPowerType=UnitPower,UnitPowerMax,UnitPowerType
local resourceIsDruid=UnitClass and select(2,UnitClass('player'))=='DRUID'
local selectedPowerType=0
local queue,activeGates,containers,pulses={},{},{},{}
local runtime=nativeCreateFrame('Frame')
local wakeRuntime
local laneMode=false
local DrawRibbonStroke
local function after(delay,fn)queue[#queue+1]={GetTime()+delay,fn};if wakeRuntime then wakeRuntime()end end
local C_Timer={After=after}
local shown=E.ClientCompat.SetShown
local curveMethods={}
function curveMethods:SetType(t)self.kind=t end
function curveMethods:AddPoint(x,y)self.points[#self.points+1]={x,y}end
function curveMethods:Evaluate(x)
 local p=self.points[1]
 for i=2,#self.points do local n=self.points[i];if x<n[1]then
  if self.kind==2 then return p[2]end
  return p[2]+(n[2]-p[2])*(x-p[1])/(n[1]-p[1])
 end;p=n end
 return p and p[2]or x
end
local curveMeta={__index=curveMethods}
local function curve()return setmetatable({points={}},curveMeta)end
local C_CurveUtil={CreateCurve=curve}
local Enum={LuaCurveType={Linear=1,Step=2}}
local CurveConstants={ScaleTo100={scale=true}}
local function ratio(value,maximum,c)
 local v=maximum and maximum>0 and math.max(0,math.min(1,(value or 0)/maximum))or 0
 if c==CurveConstants.ScaleTo100 then return v*100+1e-9 end
 return c and c:Evaluate(v)or v
end
local function UnitHealthPercent(_,_,c)return ratio(UnitHealth('player'),UnitHealthMax('player'),c)end
local function casterMana()return resourceIsDruid and nativeUnitPower and nativeUnitPower('player',0)or UnitMana('player')end
local function resourcePower()return nativeUnitPower and nativeUnitPower('player',selectedPowerType)or UnitMana('player')end
local function resourcePowerMax()return nativeUnitPowerMax and nativeUnitPowerMax('player',selectedPowerType)or UnitManaMax('player')end
local function UnitPowerPercent(_,_,_,c)return ratio(resourcePower(),resourcePowerMax(),c)end
local function UnitPower()return resourcePower()end
local function AbbreviateNumbers(v)
 if v>=1000 then return string.format('%.1fk',v/1000)end
 return tostring(math.floor(v))
end
local C_DurationUtil={}
local durationMethods={}
function durationMethods:SetTimeFromStart(start,length)self.start=start;self.length=length end
function durationMethods:HasSecretValues()return false end
function durationMethods:GetEndTime()return self.start+self.length end
local durationMeta={__index=durationMethods}
function C_DurationUtil.CreateDuration()return setmetatable({},durationMeta)end
local function castDuration(api)
 if not api then return end
 local name,_,_,_,startMS,endMS=api('player')
 if name and type(startMS)=='number'and type(endMS)=='number'and endMS>startMS then
  local d=C_DurationUtil.CreateDuration();d:SetTimeFromStart(startMS/1000,(endMS-startMS)/1000);return d
 end
end
local function UnitCastingDuration()return castDuration(nativeUnitCastingInfo)end
local function UnitChannelDuration()return castDuration(nativeUnitChannelInfo)end
local function CostsMana(name,rank,id)
 local auras=E.PlayerAuras
 if auras and auras.CostsMana then return auras.CostsMana(name,rank,id)end
 if type(name)~='string' and type(name)~='number'then return false end
 local _,_,_,cost,_,power=nativeGetSpellInfo(name,rank)
 return power==0 and type(cost)=='number' and cost>0
end
local issecretvalue=function()return false end
-- Preserve a rotated non-square segment's aspect ratio, using inverse UVs.
-- The source TGA edges are transparent, so clipping needs no modern masks.
local function segmentUV(c,s,width,height,x,y)
 return .5+(c*x+s*y)/width,.5-(-s*x+c*y)/height
end
local function drawSegmentSlice(bar,t,from,to)
 if to<=from then
  t.resourceSliceSignature=nil
  if t:IsShown()then
   if E.CountSample then E.CountSample('resourceBands')end
   t:Hide()
  end
  return
 end
 local width,height=bar:GetWidth(),bar:GetHeight()
 local reverse=bar.resourceReverse
 local horizontal=bar.resourceOrientation=='HORIZONTAL'
 local left,right,bottom,top=-width/2,width/2,-height/2,height/2
 if horizontal then
  if reverse then left,right=right-width*to,right-width*from else left,right=left+width*from,left+width*to end
 else
  if reverse then bottom,top=top-height*to,top-height*from else bottom,top=bottom+height*from,bottom+height*to end
 end
 local original=bar.resourceTexture
 local angle=original.resourceAngle or 0
 local generation=original.resourceGeneration or 0
 local cache=t.resourceSliceCache
 if t.resourceSliceSignature and cache and cache[1]==from and cache[2]==to and cache[3]==width and cache[4]==height and cache[5]==angle and cache[6]==horizontal and cache[7]==reverse and cache[8]==generation then return end
 cache=cache or {};t.resourceSliceCache=cache;t.resourceSliceSignature=true
 cache[1],cache[2],cache[3],cache[4]=from,to,width,height
 cache[5],cache[6],cache[7],cache[8]=angle,horizontal,reverse,generation
 if E.CountSample then E.CountSample('resourceBands')end
 local c,s=math.cos(angle),math.sin(angle)
 local cx,cy=(left+right)/2,(bottom+top)/2
 local dx,dy=c*cx-s*cy,s*cx+c*cy
 local w=math.abs(c)*(right-left)+math.abs(s)*(top-bottom)
 local h=math.abs(s)*(right-left)+math.abs(c)*(top-bottom)
 local a,b=segmentUV(c,s,width,height,dx-w/2,dy+h/2);local d,e=segmentUV(c,s,width,height,dx-w/2,dy-h/2)
 local g,k=segmentUV(c,s,width,height,dx+w/2,dy+h/2);local i,j=segmentUV(c,s,width,height,dx+w/2,dy-h/2)
 t:ClearAllPoints();t:SetPoint('CENTER',bar,'CENTER',dx,dy);t:SetWidth(w);t:SetHeight(h)
 t:SetTexCoord(a,b,d,e,g,k,i,j);t:Show()
end
local function drawSegment(bar)
 local t=bar.resourceTexture;if not t then return end
 local lo,hi=bar:GetMinMaxValues()
 local f=math.max(0,math.min(1,((bar.resourceValue or 0)-lo)/math.max(.00001,hi-lo)))
 if bar.resourceVisualFraction~=nil then f=bar.resourceVisualFraction end
 local change=bar.resourceTransition
 if not change or not change.tint or f<=0 then
  local trail=bar.resourceTransitionTexture
  if trail then
   if trail:IsShown()then trail:Hide()end
   trail.resourceSliceSignature=nil
  end
  drawSegmentSlice(bar,t,0,f);return
 end
 local boundary=math.min(f,change.baseBoundary)
 -- Two adjacent slices replace the original fill. They never add a glow layer
 -- over it, and both inherit the same segment and meter opacity.
 drawSegmentSlice(bar,t,0,boundary)
 local trail=bar.resourceTransitionTexture
 if not trail then trail=bar:CreateTexture(nil,'ARTWORK');trail:SetBlendMode('BLEND');bar.resourceTransitionTexture=trail end
 local path=t:GetTexture()
 if trail.resourcePath~=path then trail:SetTexture(path);trail.resourcePath=path;trail.resourceSliceSignature=nil end
 local r,g,b,alpha=bar:GetStatusBarColor();alpha=alpha or 1
 local mix=change.tintMix or 0;local color=change.tint
 trail:SetVertexColor(r+(color[1]-r)*mix,g+(color[2]-g)*mix,b+(color[3]-b)*mix,alpha)
 trail:SetAlpha(t:GetAlpha())
 drawSegmentSlice(bar,trail,boundary,f)
end
local function textureRotation(t,angle)
 t.resourceAngle=angle
 if t.resourceBar then drawSegment(t.resourceBar);return end
 local c,s=math.cos(angle),math.sin(angle)
 local width,height=t:GetWidth(),t:GetHeight()
 if width<=0 or height<=0 then return end
 local w=math.abs(c)*width+math.abs(s)*height
 local h=math.abs(s)*width+math.abs(c)*height
 local a,b=segmentUV(c,s,width,height,-w/2,h/2);local d,e=segmentUV(c,s,width,height,-w/2,-h/2)
 local g,k=segmentUV(c,s,width,height,w/2,h/2);local i,j=segmentUV(c,s,width,height,w/2,-h/2)
 t:SetWidth(w);t:SetHeight(h)
 t:SetTexCoord(a,b,d,e,g,k,i,j)
end
local function legacyTexture(self,path,...)
 if type(path)=='string'then
  local a,b=...
  return self.resourceNativeSetTexture(self,path,a==true or a=='REPEAT',b==true or b=='REPEAT')
 end
 return self.resourceNativeSetTexture(self,path,...)
end
local function colorTexture(self,...)self:SetTexture(...)end
local function decorateTexture(t)
 t.resourceNativeSetTexture=t.SetTexture;t.SetTexture=legacyTexture
 if not t.SetColorTexture then t.SetColorTexture=colorTexture end
 t.SetRotation=textureRotation
 if not t.SetShown then t.SetShown=shown end
 return t
end
local function createLegacyTexture(self,...)
 return decorateTexture(self.resourceNativeCreateTexture(self,...))
end
local function setResourceEnabled(self,v)self.resourceEnabled=v end
local function registerLegacyUnitEvent(self,event)self:RegisterEvent(event)end
local function scanContainer(f)
 if laneMode then return end
 if not f.resourceEnabled or not f.resourceSlots then return end
 for _,slot in ipairs(f.resourceSlots)do
  if E.CountSample then E.CountSample('resourceAuraScans')end
  local found,foundDuration,foundExpiration
  for index=1,40 do
   local name,_,_,_,_,duration,expiration,_,_,_,id=UnitBuff(f.resourceUnit or'player',index)
   if not name then break end
   if slot.ids[id]or slot.names[name]then found=true;foundDuration=duration;foundExpiration=expiration;break end
  end
  local b=slot.button
  b:SetShown(not not found)
  if b.resourceIndicator then b.resourceIndicator:SetShown(not not found)end
  if b.resourceDurationGate then
   local gate=b.resourceDurationGate
   if found and foundDuration and foundDuration>0 then
    local duration=slot.duration or {};slot.duration=duration
    duration.start=foundExpiration-foundDuration;duration.length=foundDuration;gate.resourceDuration=duration
    if not activeGates[gate]then gate:SetMinMaxValues(0,1)end
    gate.resourceDirection=1;activeGates[gate]=true;gate:Show()
   else activeGates[gate]=nil;gate.resourceDuration=nil;gate:SetValue(0);gate:Hide()end
  end
 end
end
local function CreateFrame(kind,name,parent,template)
 if template=='BackdropTemplate'or template=='CustomAuraContainerTemplate'then template=nil end
 local f=nativeCreateFrame(kind=='AuraContainer'and'Frame'or kind,name,parent,template)
 local nativeTexture=f.CreateTexture
 if nativeTexture then f.resourceNativeCreateTexture=nativeTexture;f.CreateTexture=createLegacyTexture end
 if not f.SetShown then f.SetShown=shown end
 if not f.SetEnabled then f.SetEnabled=setResourceEnabled end
 if not f.RegisterUnitEvent then f.RegisterUnitEvent=registerLegacyUnitEvent end
 if kind=='StatusBar'then
  local originalValue,originalTexture,originalColor,originalGetter=f.SetValue,f.SetStatusBarTexture,f.SetStatusBarColor,f.GetStatusBarTexture
  local originalMinMax=f.SetMinMaxValues
  f.SetMinMaxValues=function(self,low,high)
   if self.resourceNativeLow==low and self.resourceNativeHigh==high then return end
   self.resourceNativeLow,self.resourceNativeHigh=low,high
   self.resourceNativeValueDirty=true
   originalMinMax(self,low,high)
  end
  f.SetOrientation=function(self,v)self.resourceOrientation=v end
  f.SetReverseFill=function(self,v)self.resourceReverse=v end
  f.SetStatusBarTexture=function(self,path)
   if not self.resourceNativeTexture then
    originalTexture(self,[[Interface\Buttons\WHITE8X8]])
    self.resourceNativeTexture=originalGetter(self)
   end
   -- Native status bars manage their fill's alpha/visibility internally. An
   -- alpha-only hide can reappear after updates as a solid colored rectangle.
   -- Remove the native artwork entirely; our cropped pill is the sole fill.
   self.resourceNativeTexture:SetTexture(nil);self.resourceNativeTexture:SetAlpha(0);self.resourceNativeTexture:Hide()
   local t=self.resourceTexture or self:CreateTexture(nil,'ARTWORK')
   self.resourceTexture=t;t.resourceBar=self;t.resourceGeneration=(t.resourceGeneration or 0)+1;t:SetTexture(path)
   self.GetStatusBarTexture=function(o)return o.resourceTexture end
   drawSegment(self)
  end
  f.SetValue=function(self,v)
   if self.resourceValue~=v or self.resourceNativeValueDirty then
    self.resourceValue=v;self.resourceNativeValueDirty=nil;originalValue(self,v)
   end
   drawSegment(self)
   -- Crop ribbons synchronously, before their gate can become visible. Waiting
   -- for the shared OnUpdate exposes stale/full art on the first idle cast.
   if DrawRibbonStroke and self.resourceStrokes then for _,stroke in ipairs(self.resourceStrokes)do DrawRibbonStroke(stroke)end end
  end
  f.SetStatusBarColor=function(self,...)originalColor(self,...);if self.resourceTexture then self.resourceTexture:SetVertexColor(...)end end
  f.SetTimerDuration=function(self,duration,_,direction)
   self.resourceDuration=duration;self.resourceDirection=direction;activeGates[self]=true
   local progress=math.max(0,math.min(1,(GetTime()-duration.start)/math.max(.00001,duration.length)))
   self:SetMinMaxValues(0,1);self:SetValue(direction==1 and 1-progress or progress)
   if wakeRuntime then wakeRuntime()end
  end
 elseif kind=='AuraContainer'then
  f.resourceSlots={};containers[f]=true
  f.SetUnit=function(self,unit)self.resourceUnit=unit end
  f.SetEnabled=function(self,v)
   self.resourceEnabled=v
   if v then scanContainer(self)else
    for _,slot in ipairs(self.resourceSlots)do slot.button:Hide();if slot.button.resourceIndicator then slot.button.resourceIndicator:Hide()end end
   end
  end
  f.AddAuraSlot=function(self,key,filter,config)
   local b=CreateFrame('Frame',nil,self)
   b.SetDurationBar=function(button,gate)button.resourceDurationGate=gate;scanContainer(self)end
   b.AddDispelTypeTexture=function(button,t)button.resourceIndicator=t;scanContainer(self)end
   local slot={ids=config.candidateFilters.includeSpellIDs,names={},button=b}
   for id in pairs(slot.ids)do local spell=nativeGetSpellInfo(id);if spell then slot.names[spell]=true end end
   self.resourceSlots[#self.resourceSlots+1]=slot
   config.initializeFrame(b)
   scanContainer(self)
  end
 end
 return f
end
local function alphaAnimation(frame)
 local group={playing=false,minimum=.65}
 function group:Play()
  if E.ReducedMotion and E.ReducedMotion()then return end
  self.playing=true;self.started=GetTime();pulses[frame]=self
  if wakeRuntime then wakeRuntime()end
 end
 function group:Stop()self.playing=false;pulses[frame]=nil end
 function group:IsPlaying()return self.playing end
 function group:SetMinimum(v)self.minimum=v end
 return group
end
local function ribbonUV(q,x,y)
 local vx,vy=x-q.x1+q.nx,y-q.y1+q.ny
 local det=2*q.nx*q.dy-2*q.ny*q.dx
 return (vx*q.dy-vy*q.dx)/det,1-(2*q.nx*vy-2*q.ny*vx)/det
end
-- Joined meter quads are ordered along the fill axis. Between two values
-- only the quads touched by the moving edge can change.
local function meterBandRange(textures,horizontal,low,high)
 local first,last=1,#textures
 while first<last do
  local mid=math.floor((first+last)/2);local q=textures[mid].resourceQuad
  if (horizontal and q.right or q.top)<=low then first=mid+1 else last=mid end
 end
 local left,right=first,#textures
 while left<right do
  local mid=math.ceil((left+right)/2);local q=textures[mid].resourceQuad
  if (horizontal and q.left or q.bottom)>=high then right=mid-1 else left=mid end
 end
 return first,left
end
-- Meter caps reach past the end pill centers. Continue the endpoint tangents
-- across that padding on the existing pixel-snapped mesh. Its axial bounds and
-- cross-section widths stay fixed, so fill clipping and band lookup still agree.
local function extendMeterEnds(stroke,g)
 g.meterEndsExtended=true
 local tangent=stroke.meterTangent
 if stroke.meterPadding==0 or tangent==0 then return end
 local horizontal,halfSpan=g.horizontal,stroke.meterHalfSpan
 local originalLow,originalHigh=horizontal and g.bottom or g.left,horizontal and g.top or g.right
 local crossLow,crossHigh=originalLow,originalHigh
 for _,texture in ipairs(stroke.textures)do
  local q=texture.resourceQuad
  if not q.empty then
   local first,last=q.y1,q.y1+q.dy
   if horizontal then first,last=q.x1,q.x1+q.dx end
   local a=math.min(0,halfSpan-math.abs(first))*tangent
   local b=math.min(0,halfSpan-math.abs(last))*tangent
   if a~=0 or b~=0 then
    if horizontal then
     q.y1,q.dy=q.y1-a,q.dy+a-b
     local y2=q.y1+q.dy
     q.bottom,q.top=math.min(q.y1,y2)-q.ny,math.max(q.y1,y2)+q.ny
     crossLow,crossHigh=math.min(crossLow,q.bottom),math.max(crossHigh,q.top)
    else
     q.x1,q.dx=q.x1+a,q.dx+b-a
     local x2=q.x1+q.dx
     q.left,q.right=math.min(q.x1,x2)-q.nx,math.max(q.x1,x2)+q.nx
     crossLow,crossHigh=math.min(crossLow,q.left),math.max(crossHigh,q.right)
    end
   end
  end
 end
 if crossLow==originalLow and crossHigh==originalHigh then return end
 if horizontal then g.bottom,g.top=crossLow,crossHigh else g.left,g.right=crossLow,crossHigh end
 local gate=stroke.gate
 gate:ClearAllPoints()
 gate:SetPoint('CENTER',stroke.root,'CENTER',(g.left+g.right)/2,(g.bottom+g.top)/2)
 gate:SetSize(g.right-g.left,g.top-g.bottom)
end
DrawRibbonStroke=function(stroke)
 local gate=stroke.gate
 local g=stroke.bounds
 if not g then return end
 if stroke.meterTangent and not g.meterEndsExtended then extendMeterEnds(stroke,g)end
 local lo,hi=gate:GetMinMaxValues()
 local f=math.max(0,math.min(1,((gate.resourceValue or 0)-lo)/math.max(.00001,hi-lo)))
 local from=stroke.lowerFraction or 0
 if stroke.lastFraction==f and stroke.lastFrom==from and stroke.lastBounds==g and stroke.lastReverse==gate.resourceReverse and stroke.lastSparkSize==stroke.sparkSize then return end
 local previous=stroke.lastBounds==g and stroke.lastReverse==gate.resourceReverse and stroke.lastFraction
 local previousFrom=stroke.lastFrom
 stroke.lastFrom=from
 stroke.lastFraction=f;stroke.lastBounds=g;stroke.lastReverse=gate.resourceReverse;stroke.lastSparkSize=stroke.sparkSize
 local low,high=g.horizontal and g.left or g.bottom,g.horizontal and g.right or g.top
 local a,b=low+(high-low)*from,low+(high-low)*f
 if gate.resourceReverse then a,b=high-(high-low)*f,high-(high-low)*from end
 if stroke.spark then
  local pos=low+(high-low)*f
  local size=stroke.sparkSize or 8;a,b=pos-size/2,pos+size/2
 end
 local bleed=0
 if stroke.seamGuard and not stroke.continuousJoins then
  local scale=stroke.root.GetEffectiveScale and stroke.root:GetEffectiveScale()or stroke.root:GetScale()
  bleed=.25/math.max(.01,scale)
 end
 local textures=stroke.textures
 local first,last=1,#textures
 if previous and previousFrom and stroke.continuousJoins and stroke.meterOffset~=nil and not stroke.spark
  and (previousFrom==from or previous==f)then
  -- During heal handoff the lower edge moves while the upper edge stays
  -- fixed. Limit that redraw to the swept bands just like the normal fill.
  local lower=previousFrom~=from
  local old=lower and previousFrom or previous
  local edge=gate.resourceReverse and high-(high-low)*old or low+(high-low)*old
  local target=lower and a or b
  if gate.resourceReverse then target=lower and b or a end
  first,last=meterBandRange(textures,g.horizontal,math.min(edge,target),math.max(edge,target))
 end
 for i=first,last do
  local t=textures[i]
  local q=t.resourceQuad
  if q and not q.empty then
   local l,r,bt,tp=q.left,q.right,q.bottom,q.top
   if stroke.seamGuard and not stroke.continuousJoins then
    -- Adjacent subpixel strips can rasterize to different pixel rows on 335.
    -- Overlap their internal joins slightly, never the global fill/cap edge.
    if g.horizontal then l=math.max(low,l-bleed);r=math.min(high,r+bleed)
    else bt=math.max(low,bt-bleed);tp=math.min(high,tp+bleed)end
   end
   if g.horizontal then l=math.max(l,a);r=math.min(r,b)else bt=math.max(bt,a);tp=math.min(tp,b)end
   if l<r and bt<tp and (f>0 or stroke.spark)then
    -- Fully filled quads stay fixed: only redraw the moving clipped edge.
    local changed=t.resourceDrawQuad~=q or t.resourceDrawLeft~=l or t.resourceDrawRight~=r or t.resourceDrawBottom~=bt or t.resourceDrawTop~=tp
    if E.CountSample and (changed or not t:IsShown())then E.CountSample('resourceBands')end
    if changed then
     local aa,bb=ribbonUV(q,l,tp);local c,d=ribbonUV(q,l,bt);local e,ff=ribbonUV(q,r,tp);local h,i=ribbonUV(q,r,bt)
     if stroke.seamGuard then
      -- TimerLine has identical axial rows; sample inside its 8px canvas so
      -- fractional joins never sample the texture's wrap/clamp boundary.
      bb=math.max(.0625,math.min(.9375,bb));d=math.max(.0625,math.min(.9375,d))
      ff=math.max(.0625,math.min(.9375,ff));i=math.max(.0625,math.min(.9375,i))
     end
     t:ClearAllPoints();t:SetPoint('BOTTOMLEFT',stroke.root,'CENTER',l,bt)
     t:SetWidth(r-l);t:SetHeight(tp-bt);t:SetTexCoord(aa,bb,c,d,e,ff,h,i)
     t.resourceDrawQuad=q;t.resourceDrawLeft=l;t.resourceDrawRight=r;t.resourceDrawBottom=bt;t.resourceDrawTop=tp
    end
    if not t:IsShown()then t:Show()end
   elseif t:IsShown()then
    if E.CountSample then E.CountSample('resourceBands')end
    t:Hide()
   end
  elseif t:IsShown()then
   if E.CountSample then E.CountSample('resourceBands')end
   t:Hide()
  end
 end
end
-- Static timing overlays share the fill's mesh and feathered cross-width mask.
-- Uniform opacity meets at every join; no thin rotated crossbar/end crop.
local function drawRibbonBand(stroke,band,from,to,reverse,opacity)
 local g=stroke.bounds;if not g then return end
 if band.bounds==g and band.from==from and band.to==to and band.reverse==reverse and band.opacity==opacity then return end
 band.bounds,band.from,band.to,band.reverse,band.opacity=g,from,to,reverse,opacity
 local low,high=g.horizontal and g.left or g.bottom,g.horizontal and g.right or g.top
 local a,b=low+(high-low)*from,low+(high-low)*to
 local count=0
 for _,source in ipairs(stroke.textures)do local q=source.resourceQuad
  if q and not q.empty then
   local l,r,bt,tp=q.left,q.right,q.bottom,q.top
   if g.horizontal then l=math.max(l,a);r=math.min(r,b)else bt=math.max(bt,a);tp=math.min(tp,b)end
   if l<r and bt<tp then
    count=count+1;local t=band.textures[count]
    if not t then
     t=band.host:CreateTexture(nil,'OVERLAY');band.textures[count]=t
     t:SetTexture('Interface\\AddOns\\EpochModsStormscion\\Media\\ResourceHUD\\TimerLine.tga');t:SetBlendMode('BLEND')
    end
    local aa,bb=ribbonUV(q,l,tp);local c,d=ribbonUV(q,l,bt);local e,f=ribbonUV(q,r,tp);local h,i=ribbonUV(q,r,bt)
    bb=math.max(.0625,math.min(.9375,bb));d=math.max(.0625,math.min(.9375,d))
    f=math.max(.0625,math.min(.9375,f));i=math.max(.0625,math.min(.9375,i))
    t:ClearAllPoints();t:SetPoint('BOTTOMLEFT',stroke.root,'CENTER',l,bt);t:SetSize(r-l,tp-bt);t:SetTexCoord(aa,bb,c,d,e,f,h,i)
    t:SetVertexColor(1,.94,.76,opacity)
    if E.CountSample then E.CountSample('resourceBands')end
    t.resourceDrawLeft,t.resourceDrawRight,t.resourceDrawBottom,t.resourceDrawTop=l,r,bt,tp
    t.bandAlphaStart,t.bandAlphaEnd=opacity,opacity
    if not t:IsShown()then t:Show()end
   end
  end
 end
 for n=count+1,band.count or 0 do local t=band.textures[n];if t:IsShown()then
  if E.CountSample then E.CountSample('resourceBands')end
  t:Hide()
 end end
 band.count=count
end
-- Locate the visible cap in the same polyline that the fill actually draws.
-- Analytic curve evaluation and a separate width-dependent bounds mapping can
-- disagree with the rendered strip; this also avoids eleven trig calls/point.
local function ribbonEdgeIntersection(at,x1,y1,x2,y2,min,max)
 if y1~=y2 and at>=math.min(y1,y2)-.0000001 and at<=math.max(y1,y2)+.0000001 then
  local x=x1+(x2-x1)*(at-y1)/(y2-y1);return math.min(min,x),math.max(max,x)
 end
 return min,max
end
local function ribbonEdgePoint(stroke,f)
 local g=stroke.bounds;local ts=stroke.textures
 if not g or #ts==0 then return end
 local horizontal=g.horizontal
 local low,high=horizontal and g.left or g.bottom,horizontal and g.right or g.top
 local at=low+(high-low)*math.max(0,math.min(1,f))
 local first,last=1,#ts
 while first<last do
  local mid=math.floor((first+last)/2);local q=ts[mid].resourceQuad
  if(horizontal and q.right or q.top)<at then first=mid+1 else last=mid end
 end
 local q=ts[first].resourceQuad
 while q and q.empty and first<#ts do first=first+1;q=ts[first].resourceQuad end
 if not q or q.empty then return end
 if stroke.laneOffset~=nil or stroke.manaLane then
  local a,d=horizontal and q.x1 or q.y1,horizontal and q.dx or q.dy
  local t=math.max(0,math.min(1,(at-a)/d))
  return q.x1+q.dx*t,q.y1+q.dy*t
 end
 -- Legacy normal-width ribbons have slanted end caps. Intersect the visible
 -- cap with their four real edges, without constructing temporary vertices.
 local a1,b1=q.x1-q.nx,q.y1-q.ny
 local a2,b2=a1+q.dx,b1+q.dy
 local a3,b3=q.x1+q.dx+q.nx,q.y1+q.dy+q.ny
 local a4,b4=q.x1+q.nx,q.y1+q.ny
 if horizontal then a1,b1,a2,b2,a3,b3,a4,b4=b1,a1,b2,a2,b3,a3,b4,a4 end
 local min,max=math.huge,-math.huge
 min,max=ribbonEdgeIntersection(at,a1,b1,a2,b2,min,max)
 min,max=ribbonEdgeIntersection(at,a2,b2,a3,b3,min,max)
 min,max=ribbonEdgeIntersection(at,a3,b3,a4,b4,min,max)
 min,max=ribbonEdgeIntersection(at,a4,b4,a1,b1,min,max)
 if min<=max then if horizontal then return at,(min+max)/2 else return(min+max)/2,at end end
 return q.x1,q.y1
end
-- Intersect a local cross-section with the rendered ribbon's two edge paths.
-- Equal axis-aligned offsets would ignore the curve's slope; use its tangent
-- and the actual mesh boundaries, including neighboring pieces at wide bars.
local function sectionIntersection(x,y,nx,ny,ax,ay,dx,dy,negative,positive)
 local det=nx*dy-ny*dx;if math.abs(det)<1e-9 then return negative,positive end
 local vx,vy=ax-x,ay-y;local t=(vx*ny-vy*nx)/det
 if t< -1e-7 or t>1+1e-7 then return negative,positive end
 local s=(vx*dy-vy*dx)/det
 if s<=1e-7 and s>negative then negative=s end
 if s>=-1e-7 and s<positive then positive=s end
 return negative,positive
end
local function ribbonCrossSection(stroke,f,thickness)
 local bounds=stroke.bounds;if not bounds then return end
 local x,y=ribbonEdgePoint(stroke,f);if not x then return end
 local horizontal=bounds.horizontal;local at=horizontal and x or y
 local chosen,first,last
 for _,texture in ipairs(stroke.textures)do local q=texture.resourceQuad
  if q and not q.empty then
   first=first or q;last=q
   local a=horizontal and q.x1 or q.y1;local d=horizontal and q.dx or q.dy
   if not chosen and at>=a-1e-7 and at<=a+d+1e-7 then chosen=q end
  end
 end
 local q=chosen or first;if not q then return end
 local length=math.sqrt(q.dx*q.dx+q.dy*q.dy);if length<1e-9 then return end
 local tx,ty=q.dx/length,q.dy/length;local nx,ny=ty,-tx
 -- At the endpoints keep the thin band inside the longitudinal limits.
 local along=horizontal and tx or ty
 if math.abs(along)>1e-9 then
  local low,high=horizontal and bounds.left or bounds.bottom,horizontal and bounds.right or bounds.top
  local inset=math.min((thickness or 0)*.5*math.abs(along),(high-low)*.5)
  local wanted=math.max(low+inset,math.min(high-inset,at));local move=(wanted-at)/along
  x,y=x+tx*move,y+ty*move
 end
 local negative,positive=-math.huge,math.huge
 for _,texture in ipairs(stroke.textures)do local edge=texture.resourceQuad
  if edge and not edge.empty then
   negative,positive=sectionIntersection(x,y,nx,ny,edge.x1-edge.nx,edge.y1-edge.ny,edge.dx,edge.dy,negative,positive)
   negative,positive=sectionIntersection(x,y,nx,ny,edge.x1+edge.nx,edge.y1+edge.ny,edge.dx,edge.dy,negative,positive)
  end
 end
 negative,positive=sectionIntersection(x,y,nx,ny,first.x1-first.nx,first.y1-first.ny,2*first.nx,2*first.ny,negative,positive)
 negative,positive=sectionIntersection(x,y,nx,ny,last.x1+last.dx-last.nx,last.y1+last.dy-last.ny,2*last.nx,2*last.ny,negative,positive)
 if negative==-math.huge or positive==math.huge or positive-negative<1e-7 then return end
 return x+negative*nx,y+negative*ny,x+positive*nx,y+positive*ny,tx,ty
end
-- Wide curves can intersect different mesh pieces on either edge; use their
-- actual midpoint rather than assuming equal offsets from one centerline.
local function ribbonSparkPoint(stroke,f)
 if stroke.sparkBounds==stroke.bounds and stroke.sparkFraction==f then return stroke.sparkX,stroke.sparkY end
 local x,y=ribbonEdgePoint(stroke,f)
 local bounds=stroke.bounds;local textures=stroke.textures
 if x and stroke.laneOffset~=nil and f>0 and f<1 then
  local horizontal=bounds.horizontal;local at=horizontal and x or y
  local low,high=1,#textures
  while low<high do
   local mid=math.floor((low+high)/2);local q=textures[mid].resourceQuad
   if(horizontal and q.x1+q.dx or q.y1+q.dy)<at-1e-7 then low=mid+1 else high=mid end
  end
  local index=low;local q=textures[index].resourceQuad
  while q.empty and index<#textures do index=index+1;q=textures[index].resourceQuad end
  local length=math.sqrt(q.dx*q.dx+q.dy*q.dy)
  if length>1e-9 then
   local tx,ty=q.dx/length,q.dy/length;local nx,ny=ty,-tx
   local axisNormal=horizontal and nx or ny
   local negative,positive=-math.huge,math.huge
   local first,last=1,#textures
   while first<last and textures[first].resourceQuad.empty do first=first+1 end
   while last>first and textures[last].resourceQuad.empty do last=last-1 end
   local a,b=textures[first].resourceQuad,textures[last].resourceQuad
   negative,positive=sectionIntersection(x,y,nx,ny,a.x1-a.nx,a.y1-a.ny,2*a.nx,2*a.ny,negative,positive)
   negative,positive=sectionIntersection(x,y,nx,ny,b.x1+b.dx-b.nx,b.y1+b.dy-b.ny,2*b.nx,2*b.ny,negative,positive)
   local left,right=index,index+1;local takeLeft=true
   -- Search nearest mesh pieces first. Once both edges are found, a piece
   -- outside their projected interval cannot contain a closer intersection.
   while left>=1 or right<=#textures do
    local i
    if left>=1 and(takeLeft or right>#textures)then i=left;left=left-1 else i=right;right=right+1 end
    takeLeft=not takeLeft
    local edge=textures[i].resourceQuad
    local a=horizontal and edge.x1 or edge.y1;local b=a+(horizontal and edge.dx or edge.dy)
    local lo,hi=-math.huge,math.huge
    if negative~=-math.huge and positive~=math.huge then
     lo,hi=at+negative*axisNormal,at+positive*axisNormal
     if lo>hi then lo,hi=hi,lo end
    end
    if b<lo-1e-7 then left=0
    elseif a>hi+1e-7 then right=#textures+1
    elseif not edge.empty then
     negative,positive=sectionIntersection(x,y,nx,ny,edge.x1-edge.nx,edge.y1-edge.ny,edge.dx,edge.dy,negative,positive)
     negative,positive=sectionIntersection(x,y,nx,ny,edge.x1+edge.nx,edge.y1+edge.ny,edge.dx,edge.dy,negative,positive)
    end
   end
   if negative~=-math.huge and positive~=math.huge then
    local mid=(negative+positive)/2;x,y=x+mid*nx,y+mid*ny
   else
    local ax,ay,bx,by=ribbonCrossSection(stroke,f,0)
    if ax then x,y=(ax+bx)/2,(ay+by)/2 end
   end
  end
 else
  local ax,ay,bx,by=ribbonCrossSection(stroke,f,0)
  if ax then x,y=(ax+bx)/2,(ay+by)/2 end
 end
 stroke.sparkBounds,stroke.sparkFraction,stroke.sparkX,stroke.sparkY=stroke.bounds,f,x,y
 return x,y
end

-- CPA resource HUD. Independent frames and settings; never alters unit frames.
-- Segment artwork generated for Storm UI.

local HUD = {}
E.Resources=HUD;E.modulesResources=HUD
local MEDIA = [[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\]]
local FONT = [[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local BASE_COUNT,COUNT = 20,20
local meters, db = {}, nil
local events
local resourceEvents={'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD',
    'PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_TARGET_CHANGED','UNIT_FACTION','UNIT_FLAGS',
    'UNIT_HEALTH','UNIT_MAXHEALTH','UNIT_MANA','UNIT_MAXMANA','UNIT_DISPLAYPOWER','UNIT_ENERGY','UNIT_MAXENERGY','UNIT_RAGE','UNIT_MAXRAGE','UNIT_FOCUS','UNIT_MAXFOCUS','UNIT_RUNIC_POWER','UNIT_MAXRUNIC_POWER','UPDATE_SHAPESHIFT_FORM','UNIT_AURA','UNIT_SPELLCAST_SUCCEEDED',
    'UNIT_SPELLCAST_START','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_FAILED',
    'UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_CHANNEL_STOP'}
local eventsEnabled
local InitTimers, LayoutTimers, RefreshTimers, StopTimers, StartFiveSecond
local RefreshCast, LayoutCast
local castFlash
local castPending=false
local castScheduleSerial=0
local ScheduleCastCompletion
local ApplyHealthOpacity
local fiveSecondExpires=0
local preview, unlocked = false, false
local defaults = {
    enabled=true, width=28, height=11.25,
    reverse=false,
    style=1, color={0.15,0.85,0.25,1}, background={0.12,0.12,0.12,0.45},
    textColor={1,1,1,1}, textMode=3, fontSize=16, outline=2,
    textX=0, textY=0, visibility=1, textFont=1,textScale=100,textInherit=true,textEnabled=true,
    renewLine=true,spiritTapLine=true,fiveSecondLine=true,shieldFade=true,lowHealthOpacity=true,
    lowAlert=true,lowFlash=true,flashMinimum=65,lowColor={1,0.15,0.15,0.95},
}
local function clone(value)
    if type(value)~='table' then return value end
    local result={}; for k,v in pairs(value) do result[k]=clone(v) end
    return result
end
local function Init()
    if db then return end
    local saved=E.Settings('resources')
    if E.CPA.resourceSeed and not saved.cpaResourceSeeded then
        for k,v in pairs(E.CPA.resourceSeed)do if saved[k]==nil then saved[k]=clone(v)end end
        saved.cpaResourceSeeded=true
    end
    db=saved
    if db.enabled==nil then db.enabled=true end
    for _,kind in ipairs(resourceKinds) do
        local d=clone(defaults)
        if kind=='mana' then d.color={0.1,0.45,1,1};d.lowColor={1,1,1,0.95} end
        if type(db[kind])~='table' then db[kind]={} end
        for k,v in pairs(d) do if db[kind][k]==nil then db[kind][k]=v end end
        if db[kind].textColorMode==nil then db[kind].textColorMode=db[kind].textInherit and 1 or 2 end
    end
    local pairDefaults={parallelSwapped=true,parallelDirection=2,
        oocFade=true,oocOpacity=50,timerLines=true,
        castEnabled=true,castLocation=2,castColor={0.15,0.85,0.25,1},castSpark=true,
        castSparkSize=8,castSparkOpacity=90,castBackgroundOpacity=70,
        castEndMarker=true,castEndOpacity=95,castWidth=6,castResultFlash=true,
        manaTimerSide=1,castSide=2,manaSpiritOpacity=65,manaRuleOpacity=60,
        parallelDistance=320,parallelCurvature=1.4,parallelScale=.55,parallelSpacing=9,
        parallelHorizontal=false,parallelX=0,
        parallelY=0,segmentCount=20}
    for key,value in pairs(pairDefaults) do if db[key]==nil then db[key]=value end end
    -- Restore below-full OOC dimming without ever hiding the full mana meter.
    if not db.manaOocFadeV2 then db.mana.visibility=4;db.manaOocFadeV2=true end
    if not db.opacityRulesV3 then
        db.health.visibility=3;db.mana.visibility=4
        db.oocFade=true;db.oocOpacity=50
        db.health.shieldFade=true;db.health.lowHealthOpacity=true
        db.opacityRulesV3=true
    end
    if not db.manaLanesV2 then db.castLocation=2;db.manaLanesV2=true end
    if not db.manaLanesV3 then
        db.manaTimerSide=1;db.castSide=2;db.castLocation=2;db.manaLanesV3=true
    end
    if not db.castAppearanceV2 then db.castEndOpacity=95;db.castAppearanceV2=true end
    if not db.castSparkV2 then db.castSparkSize=8;db.castSparkOpacity=90;db.castSparkV2=true end
    if not db.readoutStyleV2 then
        local shield=db.shield or {}
        local outlines={none=1,outline=2,thick=3}
        for _,kind in ipairs(resourceKinds) do
            local s=db[kind]
            if s.textY==-112 then s.textY=0
            elseif s.textY~=0 then s.textY=s.textY+(COUNT-1)*db.parallelSpacing/2+s.height/2+10 end
            s.outline=outlines[shield.textOutline] or 3
            s.fontSize=tonumber(shield.textFontSize) or 14
        end
        db.readoutStyleV2=true
    end
    if not db.readoutStackV3 then
        for _,kind in ipairs(resourceKinds) do
            if db[kind].textMode>=3 then db[kind].textMode=5 end
        end
        db.readoutStackV3=true
    end
end
local function SharedValue(key)return db[key]end
local function SetShared(key,value)db[key]=value end
local function ReadoutFont()return E.GetUIFontPath and E.GetUIFontPath()or FONT end
function HUD.SwapSides()
    Init();db.parallelSwapped=not db.parallelSwapped;HUD.Apply()

end
local function Percent(kind, curve)
    if kind=='health' then return UnitHealthPercent('player',true,curve) end
    return UnitPowerPercent('player',0,false,curve)
end
local function Current(kind)
    if kind=='health' then return UnitHealth('player') end
    return UnitPower('player',0)
end
local RENEW_IDS={[139]=true,[6074]=true,[6075]=true,[6076]=true,[6077]=true,
    [6078]=true,[10927]=true,[10928]=true,[10929]=true,[25315]=true,[27606]=true}
local SHIELD_IDS={[17]=true,[592]=true,[600]=true,[3747]=true,[6065]=true,[6066]=true,
    [10898]=true,[10899]=true,[10900]=true,[10901]=true,[25217]=true,[25218]=true,
    [48065]=true,[48066]=true}
local LINE_STEPS=96
local function CurvePoint(m,t,extra)
    local g=m.geometry
    local slope=math.cos(math.pi*t)*16*g.curvature*g.mirror*math.pi/((COUNT-1)*g.spacing)
    local normal=1/math.sqrt(1+slope*slope)
    local baseOffset=g.offset
    local offset=extra or 0
    local x=math.sin(math.pi*t)*16*g.curvature*g.mirror+baseOffset+offset*normal
    local y=(t-0.5)*(COUNT-1)*g.spacing-offset*slope*normal
    if g.horizontal then return y,-x end
    return x,y
end
local function GeometryFor(kind)
    local density=(BASE_COUNT-1)/(COUNT-1)
    local mirror=db.parallelDirection==1 and -1 or 1
    if kind=='mana' then mirror=-mirror end
    local side=kind=='health' and -1 or 1
    if db.parallelSwapped then side=-side end
    return {spacing=db.parallelSpacing*density,curvature=db.parallelCurvature,mirror=mirror,
        horizontal=db.parallelHorizontal,offset=side*db.parallelDistance/2,fixedOffset=true,outside=mirror}
end
local strokes={}
local function RibbonGate(m,parent,color,count,texture)
 local gate=CreateFrame('StatusBar',nil,parent)
 gate:SetMinMaxValues(0,1);gate:SetValue(0)
 local clip=CreateFrame('Frame',nil,gate);clip:SetAllPoints(m.root)
 clip:SetFrameLevel(m.visual:GetFrameLevel()+3)
 local stroke={gate=gate,clip=clip,textures={},root=m.root}
 gate.resourceStrokes=gate.resourceStrokes or {};gate.resourceStrokes[#gate.resourceStrokes+1]=stroke
 for i=1,count or LINE_STEPS do
  local t=clip:CreateTexture(nil,'OVERLAY')
  local loaded=t:SetTexture(MEDIA..(texture or'TimerLine.tga'))
  if texture and (loaded==false or not t:GetTexture())then t:SetTexture(MEDIA..'TimerLine.tga')end
  t:SetVertexColor(color[1],color[2],color[3],1);stroke.textures[i]=t
 end
 strokes[stroke]=true
 return stroke
end
local function LayoutRibbon(m,stroke,side)
 if not m.geometry then return end
 local extra=side*(db[m.kind].width/2+6+(stroke.extraOffset or 0))
 local function point(t)
  if stroke.meterOffset~=nil then
   local g=m.geometry;local span=(COUNT-1)*g.spacing
   local pad=m.continuousPadding or 0;local along=(t-.5)*(span+2*pad)
   local normalized=math.max(0,math.min(1,along/span+.5))
   local bend=math.sin(math.pi*normalized)*16*g.curvature*g.mirror+g.offset+stroke.meterOffset
   if g.horizontal then return along,-bend end
   return bend,along
  end
  if stroke.laneOffset~=nil and HUD.LanePoint then return HUD.LanePoint(m,t,stroke.laneOffset)end
  if not stroke.manaLane then return HUD.RibbonPoint(m,t,extra,stroke.width or 4)end
  -- One curve and longitudinal map; grow across it with fixed facing edges.
  local x,y=HUD.RibbonPoint(m,t,side*(db[m.kind].width/2+6),0)
  local shift=side*stroke.extraOffset
  if m.geometry.horizontal then return x,y-shift end
  return x+shift,y
 end
 local continuous=stroke.continuous and (stroke.laneOffset~=nil or stroke.meterOffset~=nil)
 local pixelScale,pixelOrigin,first,last
 local steps=#stroke.textures
 if continuous then
  pixelScale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
  pixelScale=math.max(.01,pixelScale)
  local cx,cy=m.root:GetCenter();pixelOrigin=(m.geometry.horizontal and cx or cy)or 0
  local ax,ay=point(0);local bx,by=point(1)
  first=m.geometry.horizontal and ax or ay;last=m.geometry.horizontal and bx or by
 end
 local function joinedPoint(index)
  local t=index/steps
  if continuous and index>0 and index<steps then
   local at=first+(last-first)*t
   local snapped=math.floor((at+pixelOrigin)*pixelScale+.5)/pixelScale-pixelOrigin
   if last>first then t=math.max(0,math.min(1,(snapped-first)/(last-first)))end
  end
  return point(t)
 end
 local minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
 for i,t in ipairs(stroke.textures)do
  local x1,y1=joinedPoint(i-1)
  local x2,y2=joinedPoint(i)
  local dx,dy=x2-x1,y2-y1
  local length=math.max(.001,math.sqrt(dx*dx+dy*dy));local half=(stroke.width or 4)/2
  local nx,ny=dy/length*half,-dx/length*half
  if stroke.manaLane or stroke.laneOffset~=nil or stroke.meterOffset~=nil then
   if m.geometry.horizontal then nx,ny=0,half else nx,ny=half,0 end
  end
  local q=t.resourceQuad or {}
  q.x1,q.y1,q.dx,q.dy,q.nx,q.ny,q.empty=x1,y1,dx,dy,nx,ny,(dx==0 and dy==0)or nil
  q.left,q.right,q.bottom,q.top=
   math.min(x1-nx,x1+nx,x2-nx,x2+nx),math.max(x1-nx,x1+nx,x2-nx,x2+nx),
   math.min(y1-ny,y1+ny,y2-ny,y2+ny),math.max(y1-ny,y1+ny,y2-ny,y2+ny)
  t.resourceQuad=q;t.resourceDrawQuad=nil
  minX=math.min(minX,q.left);maxX=math.max(maxX,q.right)
  minY=math.min(minY,q.bottom);maxY=math.max(maxY,q.top)
 end
 -- Source clipping uses its conservative half-width bounds, not quad extrema.
 if (not stroke.manaLane and stroke.laneOffset==nil and stroke.meterOffset==nil)or steps==0 then
 local half=(stroke.width or 4)/2
 minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
 for i=0,LINE_STEPS do
  local x,y
  if stroke.laneOffset~=nil then x,y=point(i/LINE_STEPS)else x,y=HUD.RibbonPoint(m,i/LINE_STEPS,extra,stroke.width or 4)end
  minX=math.min(minX,x-half);maxX=math.max(maxX,x+half)
  minY=math.min(minY,y-half);maxY=math.max(maxY,y+half)
 end
 end
 stroke.bounds={left=minX,right=maxX,bottom=minY,top=maxY,horizontal=m.geometry.horizontal}
 stroke.continuousJoins=continuous
 stroke.root=m.root
 if stroke==m.cast and m.cast.sparkStroke then
  m.cast.sparkStroke.root=m.root;m.cast.sparkStroke.spark=true;m.cast.sparkStroke.sparkSize=db.castSparkSize
 end
 local gate=stroke.gate
 gate:ClearAllPoints();gate:SetPoint('CENTER',m.root,'CENTER',(minX+maxX)/2,(minY+maxY)/2)
 gate:SetSize(maxX-minX,maxY-minY);gate:SetOrientation(m.geometry.horizontal and'HORIZONTAL'or'VERTICAL')
 gate:SetReverseFill(stroke.meterOffset~=nil and stroke.meterReverse or stroke.meterOffset==nil and db[m.kind].reverse)
 DrawRibbonStroke(stroke)
end
local function LayoutTimerStroke(m,timer,stroke)
    local side=timer.side*m.geometry.outside
    if m.kind=='mana' then
        side=(db.manaTimerSide==1 and -1 or 1)*m.geometry.outside
        if timer.key=='spiritTapLine' then
            stroke.width=math.max(1,math.min(20,tonumber(db.manaSpiritWidth)or 4));stroke.clip:SetAlpha(db.manaSpiritOpacity/100)
        elseif timer.key=='fiveSecondLine' then
            stroke.width=math.max(1,math.min(20,tonumber(db.manaRuleWidth)or 2));stroke.extraOffset=-2
            stroke.clip:SetAlpha(db.manaRuleOpacity/100)
        end
    end
    if m.kind=='mana' then
        stroke.manaLane=true
        -- Fixed facing edges at +/-1 leave a two-unit gap. Thickness grows
        -- away from that divider, never into the neighboring mana timer.
        stroke.extraOffset=(timer.key=='spiritTapLine'and 1 or -1)*(1+stroke.width/2)
        local color=timer.key=='spiritTapLine'and db.manaSpiritColor or db.manaRuleColor
        for _,texture in ipairs(stroke.textures)do texture:SetVertexColor(color[1],color[2],color[3],1)end
    end
    LayoutRibbon(m,stroke,side)
end
local function AuraTimer(m,key,ids,color,side)
    local timer={key=key,side=side}
    timer.preview=RibbonGate(m,m.visual,color);timer.preview.gate:Hide()
    local container=CreateFrame('AuraContainer',nil,m.visual,'CustomAuraContainerTemplate')
    container:SetAllPoints(m.root)
    container:AddAuraSlot(key,'HELPFUL',{
        candidateFilters={includeSpellIDs=ids},
        initializeFrame=function(button)
            button:EnableMouse(false)
            timer.button=button
            timer.live=RibbonGate(m,button,color)
            LayoutTimerStroke(m,timer,timer.live)
            -- Binding protects the bar and descendant textures; their curve
            -- layout is complete before this call.
            button:SetDurationBar(timer.live.gate,{direction=1})
            timer.bound=true
        end,
    })
    container:SetUnit('player');container:SetEnabled(false)
    timer.container=container
    return timer
end
InitTimers=function(m,kind)
    m.kind=kind;m.timers={}
    if kind=='health' then
        m.timers.renew=AuraTimer(m,'renewLine',RENEW_IDS,{0.3,1,0.4},1)
    else
        m.timers.spirit=AuraTimer(m,'spiritTapLine',{[15271]=true},{0.65,0.45,1},1)
        local fsr={key='fiveSecondLine',side=1}
        fsr.live=RibbonGate(m,m.visual,{1,0.35,0.75});fsr.live.gate:Hide()
        -- A narrow overlay straddles Spirit Tap's inner edge. It remains
        -- independently visible even when Spirit Tap is active underneath.
        fsr.live.width=2;fsr.live.extraOffset=-2
        fsr.live.clip:SetFrameLevel(m.visual:GetFrameLevel()+8)
        m.timers.fsr=fsr
    end
    m.cast=RibbonGate(m,m.castLayer,db.castColor)
    m.cast.gate:Hide()
    m.cast.track=RibbonGate(m,m.castLayer,db.castColor)
    m.cast.track.clip:SetFrameLevel(m.visual:GetFrameLevel()+2)
    m.cast.track.gate:Hide()
    local endMarker=CreateFrame('Frame',nil,m.castLayer)
    endMarker:SetAllPoints(m.root);endMarker:SetFrameLevel(m.visual:GetFrameLevel()+4)
    m.cast.endMarker=endMarker
    m.cast.endCap=endMarker:CreateTexture(nil,'OVERLAY')
    m.cast.endCap:SetColorTexture(0.8,1,0.85,1)
    
    endMarker:Hide()
    -- Clip a second, brighter ribbon to a small slice at the native fill edge.
    -- The engine moves that slice, even when cast timing values are secret.
    local sparkClip=CreateFrame('Frame',nil,m.castLayer)
    sparkClip:SetFrameLevel(m.visual:GetFrameLevel()+4)
    m.cast.sparkClip=sparkClip
    m.cast.sparkStroke={gate=m.cast.gate,textures={},root=m.root,spark=true,clip=sparkClip}
    strokes[m.cast.sparkStroke]=true
    m.cast.gate.resourceStrokes[#m.cast.gate.resourceStrokes+1]=m.cast.sparkStroke
    sparkClip:Hide()
end
LayoutTimers=function(m)
    for _,timer in pairs(m.timers) do
        if timer.preview then LayoutTimerStroke(m,timer,timer.preview) end
        if timer.live then
            if true then -- Legacy aura frames may be laid out while active.
                LayoutTimerStroke(m,timer,timer.live)
            end
        end
    end
    LayoutCast(m)
end
LayoutCast=function(m)
    local cast=m.cast
    cast.extraOffset=0;cast.sparkStroke.extraOffset=0
    cast.width=db.castWidth;cast.sparkStroke.width=db.castWidth;cast.track.width=db.castWidth
    local side=(db.castSide==1 and -1 or 1)*m.geometry.outside
    LayoutRibbon(m,cast,side);LayoutRibbon(m,cast.sparkStroke,side)
    LayoutRibbon(m,cast.track,side)
    cast.track.gate:SetReverseFill(false)
    cast.track.gate:SetMinMaxValues(0,1);cast.track.gate:SetValue(1)
    for _,texture in ipairs(cast.track.textures) do
        texture:SetVertexColor(db.castColor[1]*0.55,db.castColor[2]*0.55,db.castColor[3]*0.55,db.castBackgroundOpacity/100)
    end
    local x,y=CurvePoint(m,1,side*(db[m.kind].width/2+6))
    local g=m.geometry
    local slope=-16*g.curvature*g.mirror*math.pi/((COUNT-1)*g.spacing)
    cast.endCap:ClearAllPoints();cast.endCap:SetPoint('CENTER',m.root,'CENTER',x,y)
    cast.endCap:SetSize(10,3)
    cast.endCap:SetRotation(-math.atan(slope)-(g.horizontal and math.pi/2 or 0))
    cast.endMarker:SetAlpha(db.castEndOpacity/100)
    -- Cast progress always grows bottom-to-top (left-to-right when horizontal).
    cast.gate:SetReverseFill(false)
    for _,texture in ipairs(cast.textures) do texture:SetVertexColor(unpack(db.castColor)) end
    local clip=cast.sparkClip
    clip:ClearAllPoints();clip:SetAllPoints(m.root)
    cast.sparkStroke.sparkSize=db.castSparkSize
    clip:SetAlpha(db.castSparkOpacity/100)
end
local function RefreshFiveSecond(m)
    local timer=m.timers.fsr
    if not timer then return end
    local enabled=db.enabled and db.timerLines and db.mana.enabled and db.mana.fiveSecondLine
    local editing=preview or unlocked
    local remaining=math.max(0,fiveSecondExpires-GetTime())
    timer.live.gate:SetMinMaxValues(0,5)
    timer.live.gate:SetValue(editing and 3.25 or remaining)
    timer.live.gate:SetShown(enabled and (editing or remaining>0))
end
RefreshTimers=function(m)
    local active=db.enabled and db.timerLines and db[m.kind].enabled and not HUD.IsLayoutSuspended()
    local editing=preview or unlocked
    for _,timer in pairs(m.timers) do
        local enabled=active and db[m.kind][timer.key]
        if timer.container then
            local boundEnabled=enabled and not editing
            if timer.boundEnabled~=boundEnabled then
                timer.container:SetEnabled(boundEnabled)
                timer.container:SetShown(boundEnabled)
                timer.boundEnabled=boundEnabled
            end
            timer.preview.gate:SetShown(enabled and editing)
            if enabled and editing then timer.preview.gate:SetValue(0.65) end
        elseif timer.live then
            RefreshFiveSecond(m)
        end
    end
end
StopTimers=function()
    fiveSecondExpires=0
    if events then events:SetScript('OnUpdate',nil) end
    for _,m in pairs(meters) do
        RefreshTimers(m)
        if m.kind=='health' then ApplyHealthOpacity(m) end
    end
    if RefreshCast then RefreshCast(true) end
end
local function Public(value) return not issecretvalue or not issecretvalue(value) end
RefreshCast=function(forceStop)
    if not db then return end
    local enabled=db.enabled and db.castEnabled and not forceStop and not (HUD.HorizontalTimers and (HUD.HorizontalTimers.BlocksResources and HUD.HorizontalTimers.BlocksResources(2) or HUD.HorizontalTimers.Replaces(2)))
    local editing=preview or unlocked
    local duration,hasDuration
    local flashing=enabled and castFlash~=nil and not editing
    if enabled and not editing then
        if type(UnitCastingDuration)=='function' then
            local ok,result=pcall(UnitCastingDuration,'player')
            if ok and (not Public(result) or result~=nil) then duration=result;hasDuration=true end
        end
        if not hasDuration and type(UnitChannelDuration)=='function' then
            local ok,result=pcall(UnitChannelDuration,'player')
            if ok and (not Public(result) or result~=nil) then duration=result;hasDuration=true end
        end
    end
    for kind,m in pairs(meters) do
        local target=db.castLocation==1 and 'health' or 'mana'
        local shown=enabled and kind==target and (db[kind].enabled or m.castIndependent) and (editing or hasDuration or flashing)
        local color=flashing and castFlash or (not editing and hasDuration and HUD.EffectiveCastColor()) or HUD.CastBaseColor(editing)
        for _,texture in ipairs(m.cast.textures) do texture:SetVertexColor(unpack(color)) end
        for _,texture in ipairs(m.cast.sparkStroke.textures) do texture:SetVertexColor(0.95,1,0.95,1) end
        m.cast.endCap:SetColorTexture(unpack(flashing and castFlash or {0.8,1,0.85,1}))
        if shown then
            if editing or flashing then
                m.cast.gate:SetMinMaxValues(0,1);m.cast.gate:SetValue(flashing and 1 or 0.6)
            else
                -- Immediate interpolation, elapsed-time direction: no arithmetic
                -- or method inspection of protected casting duration objects.
                local ok=pcall(m.cast.gate.SetTimerDuration,m.cast.gate,duration,0,0)
                shown=ok
            end
        end
        m.cast.active=shown and hasDuration and not flashing and not editing and true or false
        if not shown then m.cast.gate:SetValue(0) end
        m.cast.gate:SetShown(shown and true or false)
        m.cast.sparkClip:SetShown(shown and db.castSpark and not flashing and true or false)
        m.cast.track.gate:SetShown(shown and db.castBackgroundOpacity>0 and true or false)
        m.cast.endMarker:SetShown(shown and db.castEndMarker and m.cast.active and true or false)
    end
end
local ClearCastFlash, FlashCastResult
StartFiveSecond=function(spellName,rank,spellID)
    if not db or not db.enabled or (not laneMode and (not db.timerLines or not db.mana.enabled))
        or (not db.mana.fiveSecondLine and not laneMode) or (spellName~=false and not CostsMana(spellName,rank,spellID)) then return end
    fiveSecondExpires=GetTime()+5
    if laneMode then wakeRuntime();return end
    if meters.mana then RefreshFiveSecond(meters.mana) end
    local elapsed=0
    events:SetScript('OnUpdate',function(_,delta)
        elapsed=elapsed+delta;if elapsed<0.03 then return end;elapsed=0
        if meters.mana then RefreshFiveSecond(meters.mana) end
        if GetTime()>=fiveSecondExpires then events:SetScript('OnUpdate',nil) end
    end)
end
local lowHealthCurves={}
local function LowHealthAlpha(baseline)
    if not db.health.lowHealthOpacity then return baseline end
    local curve=lowHealthCurves[baseline]
    if not curve then
        curve=C_CurveUtil.CreateCurve();curve:SetType(Enum.LuaCurveType.Step)
        -- Include exactly 25%, with a small margin for native float precision.
        curve:AddPoint(0,1);curve:AddPoint(0.2500001,baseline);curve:AddPoint(1,baseline)
        lowHealthCurves[baseline]=curve
    end
    -- Native evaluation keeps protected health percentages out of Lua logic.
    return UnitHealthPercent('player',false,curve)
end
ApplyHealthOpacity=function(m)
    local baseline=HUD.OocAlpha('health')
    local normal=LowHealthAlpha(baseline)
    local enabled=db.enabled and db.health.enabled and db.health.shieldFade
    if m.shieldEnabled~=enabled then
        m.shieldEnabled=enabled
        m.shieldContainer:SetEnabled(enabled)
        m.shieldContainer:SetShown(enabled)
    end
    if enabled and m.shieldIndicator then
        -- Read only our registered display region, never the forbidden aura
        -- button. Restricted regions must not prevent either meter loading.
        local ok,shown=pcall(m.shieldIndicator.IsShown,m.shieldIndicator)
        if not ok then HUD.SetRootOpacity(m,normal);return end
        local faded=LowHealthAlpha(math.min(0.5,baseline))
        if m.root.SetAlphaFromBoolean then m.root:SetAlphaFromBoolean(shown,faded,normal)
        elseif C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean then
            HUD.SetRootOpacity(m,C_CurveUtil.EvaluateColorValueFromBoolean(shown,faded,normal))
        elseif Public(shown) then HUD.SetRootOpacity(m,shown and faded or normal)
        else HUD.SetRootOpacity(m,normal) end
    else HUD.SetRootOpacity(m,normal) end
end
local function CreateMeter(kind)
    local m={};meters[kind]=m
    m.kind=kind;m.geometry=GeometryFor(kind)
    local root=CreateFrame('Frame',nil,HUD.VisualParent())
    m.root=root;root:SetSize(160,240);root:SetMovable(true);root:SetClampedToScreen(true)
    local castLayer=CreateFrame('Frame',nil,HUD.VisualParent())
    castLayer:SetPoint('CENTER',root,'CENTER');castLayer:SetSize(160,240)
    castLayer:SetFrameStrata(root:GetFrameStrata());castLayer:SetFrameLevel(root:GetFrameLevel()+10)
    m.castLayer=castLayer
    -- Separate alpha host lets visibility use a native secret value while
    -- each segment retains its independently configured opacity.
    m.visual=CreateFrame('Frame',nil,root);m.visual:SetAllPoints(root)
    m.segments={}
    for i=1,COUNT do
        local back=m.visual:CreateTexture(nil,'BACKGROUND')
        local bar=CreateFrame('StatusBar',nil,m.visual)
        bar:SetMinMaxValues((i-1)*5,i*5)
        bar:SetValue(0)
        m.segments[i]={bar=bar,back=back}
    end
    local textLayer=CreateFrame('Frame',nil,m.visual)
    textLayer:SetAllPoints(root);textLayer:SetFrameLevel(m.visual:GetFrameLevel()+5)
    m.text=textLayer:CreateFontString(nil,'OVERLAY','GameFontNormal')
    m.alertGate=CreateFrame('Frame',nil,textLayer);m.alertGate:SetAllPoints(root)
    m.alertPulse=CreateFrame('Frame',nil,m.alertGate);m.alertPulse:SetAllPoints(root)
    m.alertText=m.alertPulse:CreateFontString(nil,'OVERLAY','GameFontNormal')
    m.alertAnimation=alphaAnimation(m.alertPulse)
    local handle=CreateFrame('Button',nil,root,'BackdropTemplate');m.handle=handle
    handle:SetAllPoints(root);handle:SetFrameLevel(root:GetFrameLevel()+10)
    handle:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1})
    handle:SetBackdropColor(0.05,0.08,0.12,0.2);handle:SetBackdropBorderColor(0.6,0.8,1,0.7)
    handle:RegisterForDrag('LeftButton')
    local label=handle:CreateFontString(nil,'OVERLAY','GameFontNormal')
    label:SetFont(E.GetUIFontPath and E.GetUIFontPath()or FONT,12,'');label:SetPoint('TOP',0,16);label:SetText(kind=='health' and 'CPA Health - drag' or 'CPA Mana - drag')
    handle:SetScript('OnDragStart',function()
        if not unlocked or InCombatLockdown() then return end
        m.dragX,m.dragY=root:GetCenter()
        root:StartMoving()
    end)
    handle:SetScript('OnDragStop',function()
        root:StopMovingOrSizing()
        if not m.dragX then return end
        local x,y=root:GetCenter();local cx,cy=UIParent:GetCenter()
        -- Both meters share the same screen-space group anchor.
        local scale=root:GetScale()
        db.parallelX=x*scale-cx;db.parallelY=y*scale-cy
        m.dragX=nil;HUD.Apply()

    end)
    handle:Hide()
    InitTimers(m,kind)
    if kind=='health' then
        m.shieldContainer=CreateFrame('AuraContainer',nil,root,'CustomAuraContainerTemplate')
        m.shieldContainer:SetAllPoints(root)
        m.shieldContainer:AddAuraSlot('shield-fade','HELPFUL',{
            candidateFilters={includeSpellIDs=SHIELD_IDS},
            initializeFrame=function(button)
                m.shieldButton=button
                button:EnableMouse(false);button:SetAlpha(0)
                local indicator=button:CreateTexture(nil,'ARTWORK')
                indicator:SetSize(1,1);indicator:SetPoint('CENTER')
                indicator:SetColorTexture(1,1,1,0)
                m.shieldIndicator=indicator
                button:AddDispelTypeTexture(indicator,{showAlways=true})
                C_Timer.After(0,function() if db.enabled then ApplyHealthOpacity(m) end end)
            end,
        })
        m.shieldContainer:SetUnit('player');m.shieldContainer:SetEnabled(false)
    end
end
local function EnsureSegments(m)
    local step=100/COUNT
    for i=#m.segments+1,COUNT do
        local back=m.visual:CreateTexture(nil,'BACKGROUND')
        local bar=CreateFrame('StatusBar',nil,m.visual)
        bar:SetMinMaxValues((i-1)*step,i*step);bar:SetValue(0)
        m.segments[i]={bar=bar,back=back}
    end
    for i,seg in ipairs(m.segments) do
        seg.bar:SetShown(i<=COUNT);seg.back:SetShown(i<=COUNT)
    end
end
local warningCurves={}
local function WarningAlpha(kind,lowValue,normalValue)
    local threshold=kind=='health' and 0.25 or 0.10
    local key=kind..':'..lowValue..':'..normalValue
    local curve=warningCurves[key]
    if not curve then
        curve=C_CurveUtil.CreateCurve();curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0,lowValue);curve:AddPoint(threshold,normalValue);curve:AddPoint(1,normalValue)
        warningCurves[key]=curve
    end
    if kind=='health' then return UnitHealthPercent('player',false,curve) end
    return Percent(kind,curve)
end
local function UpdateWarning(m,kind)
    local s=db[kind]
    local enabled=db.enabled and s.enabled and s.textEnabled and HUD.ReadoutMode(s)~=1 and s.lowAlert
    local low=db.enabled and s.enabled and s.lowAlert and WarningAlpha(kind,1,0) or 0
    HUD.SetLowSegmentWarning(m,s.lowFlash and low==1 and not (preview or unlocked) and (kind=='health' or selectedPowerType==0))
    if enabled then
        m.text:SetAlpha(1-low)
        m.alertGate:SetAlpha(low)
    else m.text:SetAlpha(1);m.alertGate:SetAlpha(0) end
    if enabled and s.lowFlash and low==1 then
        if not m.alertAnimation:IsPlaying() then m.alertAnimation:Play() end
    else m.alertAnimation:Stop();m.alertPulse:SetAlpha(1) end
end
local belowFullCurve
local manaFadeCurves={}
local function ManaOocAlpha()
    local alpha=HUD.OocAlpha('mana')
    if alpha==1 then return 1 end
    local curve=manaFadeCurves[alpha]
    if not curve then
        curve=C_CurveUtil.CreateCurve();curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0,alpha);curve:AddPoint(1,1)
        manaFadeCurves[alpha]=curve
    end
    return Percent('mana',curve)
end
local function BelowFullCurve()
    if not belowFullCurve then
        belowFullCurve=C_CurveUtil.CreateCurve()
        belowFullCurve:SetType(Enum.LuaCurveType.Step)
        belowFullCurve:AddPoint(0,1)
        belowFullCurve:AddPoint(1,0)
    end
    return belowFullCurve
end
local function Update(kind)
    local m=meters[kind];if not m then return end
    if kind=='mana'then HUD.ApplyPowerColor()end
    if not db.enabled then m.root:Hide();return end
    local s=db[kind]
    -- Power type is public. Hide mana for characters with no mana resource.
    local hasMana=kind=='health'or resourcePowerMax()>0
    m.root:SetShown(s.enabled and (kind=='health' or hasMana or preview or unlocked))
    m.castLayer:SetShown(m.castIndependent or (s.enabled and (kind=='health' or hasMana or preview or unlocked)))
    RefreshTimers(m)
    if HUD.TargetPowerVisible(kind,s)then HUD.SetRootOpacity(m,1)
    elseif kind=='health' then ApplyHealthOpacity(m)
    elseif s.visibility==4 then HUD.SetRootOpacity(m,ManaOocAlpha())
    else HUD.SetRootOpacity(m,HUD.OocAlpha(kind)) end
    if not s.enabled then m.alertAnimation:Stop();HUD.SetLowSegmentWarning(m,false);return end
    local editing=preview or unlocked
    local emptyRage=kind=='mana' and selectedPowerType==1 and not editing
        and not InCombatLockdown() and resourcePower()<=0
    if emptyRage then
        HUD.SetMeterVisibility(m,0)
    elseif editing or s.visibility==1 or InCombatLockdown() or HUD.TargetPowerVisible(kind,s)then
        HUD.SetMeterVisibility(m,1)
    elseif s.visibility==2 then
        if kind=='health' then HUD.SetMeterVisibility(m,LowHealthAlpha(0)) else HUD.SetMeterVisibility(m,0) end
    else
        if kind=='health' then HUD.SetMeterVisibility(m,UnitHealthPercent('player',false,BelowFullCurve()))
        else HUD.SetMeterVisibility(m,Percent(kind,BelowFullCurve())) end
    end
    local pct=editing and (kind=='health' and 72 or 58) or Percent(kind,CurveConstants.ScaleTo100)
    HUD.UpdateSegments(m,pct,editing)
    UpdateWarning(m,kind)
    if not s.textEnabled or HUD.ReadoutMode(s)==1 then m.text:SetText('');m.alertText:SetText('');m.readoutValue=nil;return end
    local current=editing and (kind=='health' and 4320 or 3480) or Current(kind)
    local value=HUD.FormatMeterValue(s,current,pct,kind)
    if HUD.FormatResourceReadout then value=HUD.FormatResourceReadout(kind,value)end
    if HUD.FormatFormPowerReadout then value=HUD.FormatFormPowerReadout(kind,value)end
    if m.readoutValue~=value then m.text:SetText(value);m.alertText:SetText(value);m.readoutValue=value
        if kind=='health' then HUD.PlaceStatusIcons(m,s)end
    end
end
function HUD.Apply()
    Init()
    db.segmentCount=HUD.NormalizeSegmentCount(db.segmentCount)
    COUNT=HUD.SegmentCount(db.segmentCount)
    if HUD.IsLayoutSuspended() then return end
    if not db.enabled then
        preview=false;unlocked=false
        StopTimers()
        for _,m in pairs(meters) do m.root:Hide();m.castLayer:Hide();m.handle:Hide();m.alertAnimation:Stop() end
        return
    end
    if (not laneMode and (not db.timerLines or not db.mana.enabled)) or not db.mana.fiveSecondLine then
        fiveSecondExpires=0;events:SetScript('OnUpdate',nil)
    end
    for _,kind in ipairs(resourceKinds) do
        if not meters[kind] then CreateMeter(kind) end
        local m,s=meters[kind],db[kind]
        EnsureSegments(m)
        local root=m.root
        local scale=db.parallelScale
        local density=(BASE_COUNT-1)/(COUNT-1)
        local spacing=db.parallelSpacing*density
        local curvature=db.parallelCurvature
        local horizontal=db.parallelHorizontal
        local mirror=db.parallelDirection==1 and -1 or 1
        if kind=='mana' then mirror=-mirror end
        local posX,posY=db.parallelX,db.parallelY
        root:SetScale(scale)
        root:ClearAllPoints()
        root:SetPoint('CENTER',UIParent,'CENTER',posX/scale,posY/scale)
        m.readoutBankShift=0
        local length=(COUNT-1)*spacing+s.height
        local breadth=150+db.parallelDistance
        root:SetSize(horizontal and length+25 or breadth,horizontal and breadth or length+25)
        m.castLayer:ClearAllPoints();m.castLayer:SetPoint('CENTER',root,'CENTER')
        m.castLayer:SetSize(horizontal and length+25 or breadth,horizontal and breadth or length+25)
        m.castLayer:SetScale(scale)
        m.castLayer:SetFrameStrata(root:GetFrameStrata());m.castLayer:SetFrameLevel(root:GetFrameLevel()+10)
        m.geometry=GeometryFor(kind)
        local segmentWidth,segmentHeight,file,fallback=HUD.SegmentAppearance(m,s,spacing,density)
        local side=kind=='health' and -1 or 1
        if db.parallelSwapped then side=-side end
        local offset=side*db.parallelDistance/2
        m.geometry={spacing=spacing,curvature=curvature,mirror=mirror,horizontal=horizontal,
            offset=offset,fixedOffset=true,outside=mirror}
        for i=1,COUNT do
            local seg=m.segments[i]
            local t=(i-1)/(COUNT-1)
            local bend=math.sin(math.pi*t)*16*curvature*mirror
            local along=(t-0.5)*(COUNT-1)*spacing
            local slope=math.cos(math.pi*t)*16*curvature*mirror*math.pi/((COUNT-1)*spacing)
            local x,y=bend,along
            x=x+offset
            if horizontal then x,y=y,-x end
            local width,height=segmentWidth,segmentHeight
            if horizontal then width,height=height,width end
            local angle=0
            if s.style~=1 then
                angle=-math.atan(slope)*0.75
                angle=math.max(-math.pi/9,math.min(math.pi/9,angle))
            end
            seg.bar:ClearAllPoints();seg.bar:SetPoint('CENTER',root,'CENTER',x,y)
            seg.bar:SetSize(width,height)
            seg.bar:SetOrientation('HORIZONTAL') -- pill crop is independent of stack direction
            seg.bar:SetReverseFill(s.reverse)
            -- Reverse segment order as well as the partial-segment fill.
            local index=s.reverse and COUNT-i or i-1
            seg.bar:SetMinMaxValues(index*100/COUNT,(index+1)*100/COUNT)
            HUD.SetPillArtwork(seg,file,fallback)
            seg.bar:SetStatusBarColor(unpack(HUD.ResourceColor(kind,s)))
            local tex=seg.bar:GetStatusBarTexture()
            tex:SetRotation(angle)
            seg.back:ClearAllPoints();seg.back:SetPoint('CENTER',root,'CENTER',x,y)
            seg.back:SetSize(width,height)
            seg.back:SetVertexColor(unpack(s.background));seg.back:SetRotation(angle)
            if i==COUNT then HUD.LayoutEndGlimmer(m,seg.bar,s.style,angle)end
            
        end
        HUD.LayoutContinuousMeter(m,s)
        m.text:SetFont(ReadoutFont(s),s.fontSize*s.textScale/100,({'','OUTLINE','THICKOUTLINE'})[s.outline])
        m.text:SetJustifyH('CENTER')
        m.alertText:SetFont(ReadoutFont(s),s.fontSize*s.textScale/100,({'','OUTLINE','THICKOUTLINE'})[s.outline])
        m.alertText:SetJustifyH('CENTER')
        m.alertAnimation:SetMinimum(s.flashMinimum/100)
        HUD.PaintMeterReadout(m,s)
        HUD.PlaceMeterReadout(m,s)
        m.alertText:ClearAllPoints();m.alertText:SetAllPoints(m.text)
        local pairHandle=kind=='health' or not db.health.enabled
        m.handle:SetShown(unlocked and s.enabled and pairHandle)
        LayoutTimers(m)
        Update(kind)
    end
    RefreshCast()
end


-- Whole-meter visibility shares the existing render driver; casts stay separate.
function HUD.OocAlpha(kind)
 local s=db[kind];local fade=s.oocFade;if fade==nil then fade=db.oocFade end
 local opacity=s.oocOpacity;if opacity==nil then opacity=db.oocOpacity end
 return(InCombatLockdown()or not fade)and 1 or(opacity or 50)/100
end
local function advanceVisibility(m,now)
 local a=m.visibilityFade
 if not a then return false end
 local t=math.max(0,math.min(1,(now-a.started)/a.duration))
 local ease=t*t*(3-2*t)
 m.visual:SetAlpha(a.from+(a.target-a.from)*ease)
 if t>=1 then
  m.visibilityFade=nil
  if m.visibilityPolicyRoot==0 then m.root:SetAlpha(0)end
  return false
 end
 return true
end
function HUD.SetMeterVisibility(m,value)
 m.visibilityPolicyVisual=value
 if m.kind=='health'and HUD.MergedShield and HUD.MergedShield.KeepVisible()then value=1 end
 local target=m.visibilityPolicyRoot==0 and 0 or value
 local now=GetTime()
 if m.visibilityFade then advanceVisibility(m,now)end
 if not m.visibilityInitialized or not db.enabled or preview or unlocked then
  m.visibilityInitialized=true;m.visibilityFade=nil;m.visual:SetAlpha(target)
  if m.visibilityPolicyRoot==0 then m.root:SetAlpha(0)end
  return
 end
 if m.visibilityFade and m.visibilityFade.target==target then return end
 local current=m.visual:GetAlpha()
 if math.abs(current-target)<.00001 then m.visibilityFade=nil;return end
 local a=m.visibilityRecord or {};m.visibilityRecord=a
 a.from=current;a.target=target;a.started=now;a.duration=target>current and .20 or .28
 m.visibilityFade=a
 if wakeRuntime then wakeRuntime()end
end
function HUD.SetRootOpacity(m,value)
 m.visibilityPolicyRoot=value
 if value>0 or not m.visibilityInitialized then m.root:SetAlpha(value)end
 if m.visibilityPolicyVisual~=nil then HUD.SetMeterVisibility(m,m.visibilityPolicyVisual)end
end
function HUD.TickVisibility(now)
 local alive=false
 for _,m in pairs(meters)do
  if not db.enabled or not m.root:IsShown()then m.visibilityFade=nil
  elseif advanceVisibility(m,now)then alive=true end
 end
 return alive
end

-- Pooled original-client cast glow. This chunk shares the resource module scope.
local FX={pools={}}
HUD.CastFX=FX
function HUD.SegmentAppearance(m,s,spacing,density)
 local pixelToUI=E.ClientCompat.PixelToUIUnitFactor()
 local effective=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
 local pixels=math.max(.001,effective/pixelToUI)
 local width,height=s.width,s.height*density
 local body=({24/32,26/32,25/32})[s.style]or 24/32
 local pitch=spacing*pixels
 -- Preserve body pixels when a dense layout cannot fit the full requested gap.
 local minBody=density<.8 and 2 or 1
 local clearance=math.min(1,math.max(0,pitch-minBody))
 -- Budget an actual screen-pixel gap, rather than relying on texture padding.
 local gap=math.min((db.segmentGapPixels or 2)*math.min(1,density),math.max(0,pitch-minBody))
 local canvasLimit=math.max(1,pitch-gap,math.min(pitch,minBody))/(body*pixels)
 height=math.min(math.max(height,math.min(pitch,minBody)/(body*pixels)),canvasLimit)
 if pixels<1 then
  width=math.max(1,math.floor(width*pixels+.5))/pixels
 end
 -- One extra visible body pixel, independent of UI scale and asset padding.
 -- Keep the accepted centers/width and leave at least one pixel of clear gap.
 height=math.min(height+(db.segmentThicknessPixels or 1)/(body*pixels),math.max(1,pitch-clearance)/(body*pixels))
 local prefix=[[Interface\AddOns\EpochModsStormscion\Media\Shield\]]
 local horizontal=m.geometry.horizontal
 local file=({'Segment.tga','Textures\\SegmentChevron.tga','Textures\\SegmentCurved.tga'})[s.style]
 if horizontal then file='Textures\\'..({'SegmentHorizontal.tga','SegmentChevronHorizontal.tga','SegmentCurvedHorizontal.tga'})[s.style]end
 local fallback=prefix..file
 if pixels<1 then
  local footprint=math.min(128/math.max(1,width*pixels),64/math.max(1,height*pixels))
  -- Keep at least eight texels on the short axis of the actual asset.
  local level=math.max(2,math.min(3,math.floor(math.log(footprint)/math.log(2))))
  local shape=({'Rounded','Chevron','Curved'})[s.style]
  file='Textures\\Scaled\\Segment'..shape..(horizontal and'Horizontal'or'')..string.format('%d',128/2^level)..'.tga'
 end
 m.segmentEndPadding=height*body/2
 return width,height,prefix..file,fallback
end
function HUD.SetPillArtwork(seg,preferred,fallback)
 local back=seg.back
 if back:SetTexture(preferred)==false or not back:GetTexture()then
  preferred=fallback
  if back:SetTexture(preferred)==false or not back:GetTexture()then
   preferred=[[Interface\Buttons\WHITE8X8]]
   back:SetTexture(preferred)
  end
 end
 seg.bar:SetStatusBarTexture(preferred)
end
-- Sample the visible rim of each segment texture. The horizontal assets
-- rotate that same rim to the right edge.
local glimmerStops={0,.14,.29,.42}
local glimmerAlpha={.8,.27,.055,0}
local glimmerRim={
 {.359,.359,.359,.266},
 {.391,.328,.234,.172},
 {.391,.391,.359,.234},
}
function HUD.LayoutEndGlimmer(m,bar,style,angle)
 local host=m.endGlimmer
 if not db.segmentEndGlimmer then if host then host:Hide()end;return end
 if not host then
  host=CreateFrame('Frame',nil,m.visual);m.endGlimmer=host
  host:SetAllPoints(m.visual);host:SetFrameLevel(m.visual:GetFrameLevel()+4);host:EnableMouse(false)
  host.parts={}
  for i=1,6 do
   local texture=host:CreateTexture(nil,'OVERLAY');host.parts[i]=texture
   texture:SetTexture([[Interface\Buttons\WHITE8X8]])
  end
 end
 if not bar then return end
 local horizontal=m.geometry.horizontal
 local width,height=bar:GetWidth(),bar:GetHeight()
 local c,s=math.cos(angle),math.sin(angle)
 local thickness=math.min(2,1/math.max(.01,host:GetEffectiveScale()))
 local rim=glimmerRim[style]or glimmerRim[1]
 local function point(i,side)
  local across=glimmerStops[i]*side
  local x,y=across*width,rim[i]*height
  if horizontal then x,y=rim[i]*width,across*height end
  return c*x-s*y,s*x+c*y
 end
 for i=1,6 do
  local side=i<=3 and-1 or 1
  local j=(i-1)%3+1
  local x1,y1=point(j,side);local x2,y2=point(j+1,side)
  local span=math.abs(horizontal and(y2-y1)or(x2-x1))
  local forward=horizontal and y1<y2 or not horizontal and x1<x2
  local a,b=glimmerAlpha[j],glimmerAlpha[j+1]
  if not forward then a,b=b,a end
  local texture=host.parts[i]
  texture:ClearAllPoints();texture:SetPoint('CENTER',bar,'CENTER',(x1+x2)/2,(y1+y2)/2)
  texture:SetSize(horizontal and thickness or math.max(.01,span),horizontal and math.max(.01,span)or thickness)
  texture:SetGradientAlpha(horizontal and'VERTICAL'or'HORIZONTAL',1,1,1,a,1,1,1,b)
 end
 host:Show()
end
function HUD.RibbonPoint(m,t,extra,width)
 extra=extra or 0;width=width or 4
 local g=m.geometry;local padding=m.segmentEndPadding or db[m.kind].height*.75/2
 if m.ribbonGeometry~=g or m.ribbonPadding~=padding then
  m.ribbonGeometry=g;m.ribbonPadding=padding;m.ribbonPoints={}
 end
 local group=m.ribbonPoints[extra];if not group then group={};m.ribbonPoints[extra]=group end
 local map=group[width]
 if not map then
  local function axes(at)
   local x,y=CurvePoint(m,at,extra)
   if g.horizontal then return x,y else return y,x end
  end
  local a,ax=axes(0);local b,bx=axes(1)
  local first,fx=axes(1/LINE_STEPS);local last,lx=axes(1-1/LINE_STEPS)
  local rawSpan=b-a
  if math.abs(rawSpan)<.00001 then return CurvePoint(m,t,extra)end
  local length=(COUNT-1)*g.spacing+2*padding
  local lo,hi=0,0
  -- A ribbon is a strip with finite thickness. Solve its end-center inset so
  -- the actual quad caps, not merely center points, meet the pill outer edges.
  for _=1,5 do
   local scale=(length-lo-hi)/rawSpan
   local dy,dx=(first-a)*scale,fx-ax
   lo=width/2*math.abs(dx)/math.max(.00001,math.sqrt(dx*dx+dy*dy))
   dy,dx=(b-last)*scale,bx-lx
   hi=width/2*math.abs(dx)/math.max(.00001,math.sqrt(dx*dx+dy*dy))
  end
  map={from=a,span=rawSpan,start=-length/2+lo,length=length-lo-hi};group[width]=map
 end
 local x,y=CurvePoint(m,t,extra)
 local along=g.horizontal and x or y
 along=map.start+(along-map.from)/map.span*map.length
 if g.horizontal then return along,y else return x,along end
end
local SPARK=[[Interface\CastingBar\UI-CastingBar-Spark]]
local function clamp(v)return math.max(0,math.min(1,v))end
local function fraction(gate)
 local low,high=gate:GetMinMaxValues()
 return clamp(((gate.resourceValue or 0)-low)/math.max(.00001,high-low))
end
local function glow(parent,tip)
 local t=parent:CreateTexture(nil,'OVERLAY')
 t:SetTexture(tip and [[Interface\AddOns\EpochModsStormscion\Media\CPA\CastGlow.tga]]or SPARK)
 t:SetBlendMode('ADD');t:Hide();return t
end
local function pool(m)
 local p=FX.pools[m];if p then return p end
 local host=CreateFrame('Frame',nil,m.castLayer);host:SetAllPoints(m.root);host:SetFrameLevel(m.castLayer:GetFrameLevel()+8);host:EnableMouse(false)
 p={host=host,head=glow(host,true),halo=glow(host,true),tail={},burst={}}
 for i=1,4 do p.tail[i]=glow(host,true)end
 for i=1,18 do p.burst[i]=glow(host)end
 FX.pools[m]=p;return p
end
local function curvePosition(m,f)
 return ribbonEdgePoint(m.cast,f)
end
local function place(t,m,f,size,r,g,b,alpha,dx,dy,along)
 f=clamp(f)
 local offset=(db.castSide==1 and -1 or 1)*m.geometry.outside*(db[m.kind].width/2+6)
 local x,y
 if t.fxFraction==f and t.fxGeometry==m.geometry and t.fxBounds==m.cast.bounds and t.fxWidth==db.castWidth and t.fxOffset==offset then
  x,y=t.fxCurveX,t.fxCurveY
 else
  local p=FX.pools[m]
  if p and(t==p.head or t==p.halo or along)then
   if p.centerFraction~=f or p.centerBounds~=m.cast.bounds then
    p.centerX,p.centerY=ribbonSparkPoint(m.cast,f);p.centerFraction=f;p.centerBounds=m.cast.bounds
   end
   x,y=p.centerX,p.centerY
  else x,y=curvePosition(m,f)end
  t.fxFraction=f;t.fxGeometry=m.geometry;t.fxBounds=m.cast.bounds;t.fxWidth=db.castWidth;t.fxOffset=offset;t.fxCurveX=x;t.fxCurveY=y
 end
 x=x+(dx or 0);y=y+(dy or 0)
 if t.fxX~=x or t.fxY~=y then t:ClearAllPoints();t:SetPoint('CENTER',m.root,'CENTER',x,y);t.fxX=x;t.fxY=y end
 local width,height=size,size
 if along then
  if m.geometry.horizontal then width,height=along,size else height=along end
  if t.fxHorizontal~=m.geometry.horizontal then
   if m.geometry.horizontal then t:SetTexCoord(0,1,1,1,0,0,1,0)else t:SetTexCoord(0,1,0,1)end
   t.fxHorizontal=m.geometry.horizontal
  end
 end
 if t.fxWidthSize~=width or t.fxHeightSize~=height then
  t:SetWidth(width);t:SetHeight(height);t.fxSize=size;t.fxWidthSize=width;t.fxHeightSize=height
 end
 alpha=clamp(alpha)
 if t.fxR~=r or t.fxG~=g or t.fxB~=b or t.fxAlpha~=alpha then
  t:SetVertexColor(r,g,b,alpha);t.fxR=r;t.fxG=g;t.fxB=b;t.fxAlpha=alpha
 end
 if not t:IsShown()then t:Show()end
end
local function hideComet(p)
 if p.head:IsShown()then p.head:Hide()end;if p.halo:IsShown()then p.halo:Hide()end;for _,t in ipairs(p.tail)do if t:IsShown()then t:Hide()end end
end
local function comet(m,p,f,alpha)
 local size=db.castWidth
 local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or 1
 local px=1/math.max(.01,scale)
 local strength=(db.castSparkOpacity or 90)/100*alpha
 if HUD.HorizontalTimers and HUD.HorizontalTimers.ResourceSpark then strength=select(2,HUD.HorizontalTimers.ResourceSpark(db))*alpha end
 local length=(db.castTrailLength or 18)/100
 for i,t in ipairs(p.tail)do
  local lag=i/#p.tail;local at=f-lag*length
  if at>=0 then place(t,m,at,size,1,.68+.18*(1-lag),.12,strength*.18*(1-lag)^1.7,nil,nil,3*px)else if t:IsShown()then t:Hide()end end
 end
 place(p.halo,m,f,size*1.25,1,.74,.23,strength*.22,nil,nil,5*px)
 place(p.head,m,f,size*1.1,1,1,.85,strength*.65,nil,nil,2.5*px)
end
do
local function readoutWidth(text,geometry,height)
 if not (text and text.GetText and text.GetStringWidth)then return 0 end
 local value=text:GetText()
 if text.resourceWidthValue~=value or text.resourceWidthGeometry~=geometry or text.resourceWidthHeight~=height then
  text.resourceWidthValue,text.resourceWidthGeometry,text.resourceWidthHeight=value,geometry,height
  text.resourceWidth=text:GetStringWidth()or 0
 end
 return text.resourceWidth or 0
end
local function readoutSize(s)return s.fontSize*s.textScale/100 end
local readoutFlags={'','OUTLINE','THICKOUTLINE'}
local function timerStyle(s)
 local h=HUD.HorizontalTimers
 if h and h.TimerText then return h.TimerText(db,readoutSize(s),readoutFlags[s.outline])end
 return readoutSize(s),readoutFlags[s.outline]
end
local function snap(m,x)
 local h=HUD.HorizontalTimers
 return h and h.Snap and h.Snap(m.root,x)or x
end
function HUD.VisibleMeterReadout(m)
 local s=db[m.kind]
 return s.textEnabled and m.readoutValue and m.readoutValue~='' and HUD.VisibleResourceMeter(m)
end
function HUD.VisibleResourceMeter(m)
 if not db[m.kind].enabled or not m.visual:IsVisible()then return false end
 local alpha=m.visual.GetEffectiveAlpha and m.visual:GetEffectiveAlpha()or m.visual:GetAlpha()*m.root:GetAlpha()
 return alpha>.005
end
function HUD.ReadoutCrossSize(m,timer)
 local s=db[m.kind];local size=readoutSize(s)
 if not timer then
  if not HUD.VisibleMeterReadout(m)then return 0 end
  if m.geometry.horizontal then return HUD.ReadoutHeight(m,s)end
  return readoutWidth(m.text,m.geometry,m.spiritTextHeight)
 end
 local timerFlags
 size,timerFlags=timerStyle(s)
 if m.geometry.horizontal then return size end
 local sample=m.timerWidthSample
 if not sample then
  sample=m.root:CreateFontString();sample:Hide();m.timerWidthSample=sample
 end
 local path,flags=ReadoutFont(s),timerFlags
 if sample.size~=size or sample.path~=path or sample.flags~=flags then
  sample:SetFont(path,size,flags);sample:SetText('8.8')
  sample.width=sample.GetStringWidth and sample:GetStringWidth()or size*1.7
  sample.size,sample.path,sample.flags=size,path,flags
 end
 return sample.width
end
function HUD.MeterLabelOffset(m,size)
 local s=db[m.kind]
 if m.geometry.horizontal then return -s.textY+(size-readoutSize(s))/2 end
 return s.textX-2
end
function HUD.ReadoutHeight(m,s)
 local value=m.readoutValue
 if not value or value==''then return 0 end
 local size=m.spiritTextHeight or readoutSize(s)
 if m.measuredReadout~=value or m.measuredReadoutSize~=size then
  local _,breaks=value:gsub('\n','')
  local measured=m.text.GetStringHeight and m.text:GetStringHeight()or 0
  m.measuredReadoutHeight=math.max((breaks+1)*size,measured)
  m.measuredReadout,m.measuredReadoutSize=value,size
 end
 return m.measuredReadoutHeight
end
function HUD.PlaceMeterReadout(m,s)
 local anchor=m.segments[1].bar
 m.measuredReadout=nil
 m.text:ClearAllPoints()
 if m.geometry.horizontal then
  m.text:SetPoint('TOPRIGHT',anchor,'LEFT',snap(m,-8+s.textX),snap(m,s.textY+readoutSize(s)/2))
 else
  m.text:SetPoint('TOP',anchor,'BOTTOM',snap(m,-2+s.textX),snap(m,-2+s.textY))
 end
 if m.text.SetJustifyV then m.text:SetJustifyV('TOP');m.alertText:SetJustifyV('TOP')end
end
local function timerValue(text,decimal,value)
 if text.resourceTimerValue~=value or text.resourceTimerDecimal~=decimal then
  text:SetText(decimal and string.format('%.1f',value/10)or tostring(value))
  text.resourceTimerValue,text.resourceTimerDecimal=value,decimal
 end
end
function HUD.PlaceTimerReadout(text,m,parent,x,y,remaining,spaced)
 local geometry=m.geometry
 local s=db[m.kind]
 local size,flags,precision=timerStyle(s)
 local path=ReadoutFont(s)
 if text.resourceTimerFont~=path or text.resourceTimerSize~=size or text.resourceTimerFlags~=flags then
  text:SetFont(path,size,flags)
  text.resourceTimerFont,text.resourceTimerSize,text.resourceTimerFlags=path,size,flags
  text.resourceWidthValue,text.decimalMeasureGeometry=nil,nil
 end
 local whole=math.max(1,math.ceil(remaining-1e-6))
 local tenths=precision~=2 and (precision==3 or remaining<.95)and math.max(1,math.floor(remaining*10+.5))
 local span=(COUNT-1)*geometry.spacing/2+(m.segmentEndPadding or 0)
 local meterText=not spaced and HUD.VisibleMeterReadout(m)
 local point='TOP'
 if geometry.horizontal then
  point='TOPRIGHT';x=(spaced and x-3 or -span-8)+s.textX;y=y+s.textY+size/2
  if meterText then
   local height=HUD.ReadoutHeight(m,s)
   local top=-geometry.offset+s.textY+size/2
   if y<=top and y>top-height-3 then y=top-height-3
   elseif y>top and y<top+size+3 then y=top+size+3 end
  end
  timerValue(text,not not tenths,tenths or whole)
 else
  y=(spaced and y or -span)-2+s.textY
  if meterText then
   local width=readoutWidth(m.text,geometry,m.spiritTextHeight)
   if width>0 then
    local mainX=geometry.offset-2+(s.textX or 0)
    local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
    local gap=3/math.max(.1,scale)
    local room=2*(math.abs(x-mainX)-width/2-gap)
    if tenths then
     if text.decimalMeasureValue~=tenths or text.decimalMeasureGeometry~=geometry or text.decimalMeasureSize~=size then
      timerValue(text,true,tenths)
      text.decimalMeasure=readoutWidth(text,geometry,size)
      text.decimalMeasureValue,text.decimalMeasureGeometry,text.decimalMeasureSize=tenths,geometry,size
     end
    if precision~=3 and text.decimalMeasure>math.max(0,room)then tenths=nil end
    end
    timerValue(text,not not tenths,tenths or whole)
    local timerWidth=readoutWidth(text,geometry,size)
    if timerWidth>0 and room<timerWidth then
     if x<mainX then point='TOPRIGHT';x=mainX-width/2-gap
     else point='TOPLEFT';x=mainX+width/2+gap end
    end
   else timerValue(text,not not tenths,tenths or whole)end
  else timerValue(text,not not tenths,tenths or whole)
  end
 end
 x,y=snap(m,x),snap(m,y)
 if text.resourceAnchor==point and text.resourceAnchorX==x and text.resourceAnchorY==y then return end
 text.resourceAnchor,text.resourceAnchorX,text.resourceAnchorY=point,x,y
 text:ClearAllPoints();text:SetPoint(point,parent,'CENTER',x,y)
end
end
local function castReadout(m,now)
 local s=db[m.kind];local cast=m.cast;local text=cast.timeText
 local values=s.textEnabled
 if cast.timerKey and HUD.TimerLanes and HUD.TimerLanes.ValueWanted then values=HUD.TimerLanes.ValueWanted(cast.timerKey,values)end
 local shown=db.enabled and db.castEnabled and values and cast.gate:IsShown()and not FX.result
 local remaining
 if shown then
  if preview or unlocked then remaining=1.5
  elseif cast.active and cast.gate.resourceDuration then
   local duration=cast.gate.resourceDuration;remaining=math.max(0,duration.start+duration.length-now)
  end
 end
 if not remaining or remaining<=0 then if text and text:IsShown()then text:Hide()end;return end
 if not text then text=m.castLayer:CreateFontString(nil,'OVERLAY');cast.timeText=text;text:SetJustifyH('CENTER')end
 local color=not(preview or unlocked)and HUD.EffectiveCastColor()or HUD.CastBaseColor(true)
 if text.castR~=color[1]or text.castG~=color[2]or text.castB~=color[3]or text.castA~=(color[4]or 1)then
  text:SetTextColor(color[1],color[2],color[3],color[4]or 1);text.castR=color[1];text.castG=color[2];text.castB=color[3];text.castA=color[4]or 1
 end
 if text.castGeometry~=m.geometry or text.castBounds~=cast.bounds or text.castOffset~=cast.laneOffset then
  text.castX,text.castY=curvePosition(m,0)
  text.castGeometry=m.geometry;text.castBounds=cast.bounds;text.castOffset=cast.laneOffset
 end
 HUD.PlaceTimerReadout(text,m,m.root,text.castX,text.castY,remaining,HUD.TimerLanes and HUD.TimerLanes.enabled and cast.laneOffset~=nil)
 if not text:IsShown()then text:Show()end
end
function HUD.PaintCastAuraColor()
 if preview or unlocked or FX.result or castFlash then return end
 local color=HUD.EffectiveCastColor()
 for _,m in pairs(meters)do
  local cast=m.cast
  if cast.active and(cast.auraR~=color[1]or cast.auraG~=color[2]or cast.auraB~=color[3]or cast.auraA~=color[4])then
   cast.auraR,cast.auraG,cast.auraB,cast.auraA=color[1],color[2],color[3],color[4]
   for _,texture in ipairs(cast.textures)do texture:SetVertexColor(unpack(color))end
   castReadout(m,GetTime())
  end
 end
end
local originalRefreshCast=RefreshCast
local originalLayoutCast=LayoutCast
LayoutCast=function(m)
 m.cast.seamGuard=true
 m.cast.continuous=true;m.cast.track.continuous=true
 originalLayoutCast(m)
 for _,t in ipairs(m.cast.track.textures)do t:SetVertexColor(.12,.12,.12,(db.castBackgroundOpacity or 50)/100)end
 m.cast.endMarker:Hide()
end
RefreshCast=function(forceStop)
 -- Refresh the spell identity on cast events, never on every fill tick.
 if HUD.HorizontalTimers and HUD.ReadActiveCast then
  local name,_,_,channel=HUD.ReadActiveCast()
  HUD.castSpellName,HUD.castIsChannel=name,channel
 end
 originalRefreshCast(forceStop)
 for _,m in pairs(meters)do
  m.cast.auraR=nil
  -- Replace the flat white source spark, preserving its user's master toggle.
  m.cast.sparkClip:Hide()
  m.cast.endMarker:Hide()
  if forceStop or not m.cast.gate:IsShown()then local p=FX.pools[m];if p then p.host:Hide()end end
  castReadout(m,GetTime())
 end
end
ClearCastFlash=function()
 castFlash=nil;FX.result=nil
 for _,p in pairs(FX.pools)do p.host:Hide()end
end
FlashCastResult=function(interrupted,started)
 if not db or not db.enabled or not db.castEnabled or not db.castResultFlash or FX.result then return end
 local active=castPending;local f=1
 for _,m in pairs(meters)do if m.cast.active then active=true;f=fraction(m.cast.gate)end end
 if not active then return end -- no red flare for unrelated instant spell failures
 FX.result={started=started or GetTime(),duration=interrupted and .48 or .6,interrupted=not not interrupted,fraction=f}
 if HUD.TimerLanes and HUD.TimerLanes.HoldCastLayout then HUD.TimerLanes.HoldCastLayout(FX.result)end
 castFlash=interrupted and {1,.12,.06,1}or {1,.84,.35,1}
 -- Freeze the interrupted edge; discard its old numeric duration updater.
 for _,m in pairs(meters)do activeGates[m.cast.gate]=nil end
 RefreshCast()
 if wakeRuntime then wakeRuntime()end
end
-- Do not announce success 100ms before the real cast/channel endpoint.
ScheduleCastCompletion=function()
 castScheduleSerial=castScheduleSerial+1;local serial=castScheduleSerial
 local duration=UnitCastingDuration('player')or UnitChannelDuration('player')
 if not duration or not castPending then return end
 local ending=duration:GetEndTime();FX.expectedEnd=ending
 after(math.max(0,ending-GetTime()),function()
  if serial~=castScheduleSerial or not castPending then return end
  FlashCastResult(false,ending);castPending=false
 end)
end
function FX.HandleEvent(event)
 if event=='UNIT_SPELLCAST_STOP'or event=='UNIT_SPELLCAST_CHANNEL_STOP'then
  if castPending and not FX.result and FX.expectedEnd then
   if GetTime()<FX.expectedEnd-.03 then FlashCastResult(true)
   elseif event=='UNIT_SPELLCAST_CHANNEL_STOP'then FlashCastResult(false)end
   if FX.result then castPending=false;castScheduleSerial=castScheduleSerial+1 end
  end
 end
end
function FX.Tick(now)
 local result=FX.result;local age=result and now-result.started or 0
 if result and (age>=result.duration or not db.enabled or not db.castEnabled or not db.castResultFlash)then
  ClearCastFlash();RefreshCast();result=nil
 end
 local alive=false
 for _,m in pairs(meters)do
  castReadout(m,now)
  local visible=db.enabled and db.castEnabled and m.cast.gate:IsShown()
  local spark=db.castSpark
  if HUD.HorizontalTimers and HUD.HorizontalTimers.ResourceSpark then spark=HUD.HorizontalTimers.ResourceSpark(db)end
  local moving=visible and (m.cast.active or preview or unlocked)and spark
  if result and visible or moving then
   local p=pool(m);p.host:Show()
   for _,t in ipairs(p.burst)do if t:IsShown()then t:Hide()end end
   if result then
    alive=true;local phase=clamp(age/result.duration)
    local fade=(1-phase)^1.8;local burst=math.sin(math.pi*math.min(1,phase*2.5))
    local f=result.interrupted and result.fraction*(1-.12*phase)or 1
    m.cast.gate:SetMinMaxValues(0,1);m.cast.gate:SetValue(f)
    local r,g,b=1,result.interrupted and .12 or .76+.24*math.exp(-age*14),result.interrupted and .04 or .22+.78*math.exp(-age*14)
    for _,t in ipairs(m.cast.textures)do t:SetVertexColor(r,g,b,fade)end
    m.cast.track.gate:SetAlpha(fade);m.cast.endMarker:SetAlpha(fade)
    -- A row of separated glow sprites reads as dashes during the completion
    -- fade. Success uses the continuous gold-white ribbon and endpoint bloom;
    -- only interruption scatters individual red fragments.
    if result.interrupted then for i,t in ipairs(p.burst)do
     local at=(i-1)/17*f;local spread=phase*10
     place(t,m,at,db.castWidth*(2.6+burst*1.8),r,g,b,fade*(.2+burst*.3),spread*math.sin(i*2.4),spread*math.cos(i*2.4))
    end end
    if result.interrupted then hideComet(p)
    else comet(m,p,1,fade*(1+burst*.3))end
   else
    m.cast.track.gate:SetAlpha(1);m.cast.endMarker:SetAlpha((db.castEndOpacity or 95)/100)
    comet(m,p,fraction(m.cast.gate),1);alive=alive or m.cast.active
   end
  else
   local p=FX.pools[m];if p then p.host:Hide()end
   m.cast.track.gate:SetAlpha(1)
  end
 end
 return alive
end

-- Continuous meter artwork uses the same joined mesh as the curved cast bar.
do
local motion={}
local DURATION=.20
function HUD.NormalizeSegmentCount(value)
 value=tonumber(value)or 20
 return value==0 and 0 or math.max(10,math.min(32,math.floor(value)))
end
function HUD.SegmentCount(value)
 local count=HUD.NormalizeSegmentCount(value)
 return count==0 and 20 or count
end
function HUD.HideMeterRibbon(m,key)
 local stroke=m and m.ribbons and m.ribbons[key]
 if stroke and stroke.gate:IsShown()then stroke.gate:Hide()end
end
function HUD.DrawMeterRibbon(m,key,width,color,from,to,offset,layer,opacity,reverse)
 if to<=from then HUD.HideMeterRibbon(m,key);return end
 if not m.ribbons then m.ribbons={}end
 if not m.continuousLayer then
  local parent=CreateFrame('Frame',nil,m.visual);parent:SetAllPoints(m.visual)
  parent:SetFrameLevel(m.visual:GetFrameLevel()+1);m.continuousLayer=parent
 end
 local stroke=m.ribbons[key]
 if not stroke then
  stroke=RibbonGate(m,m.continuousLayer,color,40,'MeterLine.tga')
  stroke.clip:SetFrameLevel(m.continuousLayer:GetFrameLevel()+(layer or 0))
  stroke.continuous=true;stroke.seamGuard=true;m.ribbons[key]=stroke
 end
 offset=offset or 0;reverse=not not reverse
 local padding=m.continuousPadding or 0
 if stroke.geometry~=m.geometry or stroke.width~=width or stroke.meterOffset~=offset or stroke.meterReverse~=reverse
  or stroke.meterPadding~=padding then
  stroke.geometry,stroke.width,stroke.meterOffset,stroke.meterReverse=m.geometry,width,offset,reverse
  stroke.meterPadding=padding
  local span=(COUNT-1)*m.geometry.spacing
  stroke.meterHalfSpan=span/2
  stroke.meterTangent=span>0 and 16*m.geometry.curvature*m.geometry.mirror*math.pi/span or 0
  LayoutRibbon(m,stroke,0)
 end
 local r,g,b,a=color[1],color[2],color[3],opacity or color[4]or 1
 if stroke.r~=r or stroke.g~=g or stroke.b~=b or stroke.a~=a then
  stroke.r,stroke.g,stroke.b,stroke.a=r,g,b,a
  for _,texture in ipairs(stroke.textures)do texture:SetVertexColor(r,g,b,a)end
 end
 if stroke.lowerFraction~=from or stroke.meterTo~=to then
  stroke.lowerFraction,stroke.meterTo=from,to
  stroke.gate:SetValue(to)
 end
 if not stroke.gate:IsShown()then stroke.gate:Show()end
end
local function width(s)return s.width*.91 end
local function paint(m)
 local s=db[m.kind]
 HUD.DrawMeterRibbon(m,'fill',width(s),HUD.ResourceColor(m.kind,s),0,m.continuousValue or 0,0,2,nil,s.reverse)
end
function HUD.LayoutContinuousMeter(m,s)
 local wasContinuous=m.continuous
 m.continuous=db.segmentCount==0
 if not m.continuous then
  motion[m]=nil;m.continuousValue=nil;m.continuousTarget=nil
  if m.continuousLayer then m.continuousLayer:Hide()end
  if wasContinuous then HUD.SyncSegmentWarning(m)end
  return
 end
 m.continuousPadding=m.segmentEndPadding or s.height*.375
 for _,seg in ipairs(m.segments)do seg.bar:Hide();seg.back:Hide()end
 HUD.DrawMeterRibbon(m,'back',width(s),s.background,0,1,0,1,nil,s.reverse)
 m.continuousLayer:Show()
 if not wasContinuous then HUD.SyncSegmentWarning(m)end
 if m.endGlimmer then m.endGlimmer:Hide()end
end
function HUD.UpdateContinuousSegments(m,pct,editing)
 local target=math.max(0,math.min(1,(editing and pct or pct-1e-9)/100))
 if editing or not HUD.AnimateResources() or m.continuousValue==nil or not HUD.VisibleResourceMeter(m) then
  m.continuousTarget=target;m.continuousValue=target;motion[m]=nil
 elseif m.continuousTarget~=target then
  m.continuousTarget=target;m.continuousFrom=m.continuousValue
  motion[m]=target~=m.continuousValue and GetTime()or nil
  if motion[m] and wakeRuntime then wakeRuntime(true)end
 end
 paint(m)
end
function HUD.TickContinuousSegments(now)
 local active=false
 for m,start in pairs(motion)do
  local t=math.max(0,(now-start)/DURATION)
  local target=m.continuousTarget
  if t>=1-1e-9 or not HUD.AnimateResources() or not HUD.VisibleResourceMeter(m)then
   motion[m]=nil;m.continuousValue=target
  else
   m.continuousValue=m.continuousFrom+(target-m.continuousFrom)*t*t*(3-2*t)
   active=true
  end
  local stroke=m.ribbons and m.ribbons.fill
  local value=m.continuousValue
  if stroke and stroke.gate:IsShown()then
   if stroke.meterTo~=value then stroke.meterTo=value;stroke.gate:SetValue(value)end
   if value==0 then stroke.gate:Hide()end
  elseif value>0 then paint(m)end
 end
 return active
end
function HUD.ContinuousSegmentsMoving()return next(motion)~=nil end
function HUD.ClearContinuousSegments(m)
 motion[m]=nil;m.continuousTarget=nil;m.continuousValue=nil
end
function HUD.ContinuousPrediction(m,actual,predicted)
 local s=db.health
 local color,alpha
 if HUD.SharedHealColor then color,alpha=HUD.SharedHealColor()end
 HUD.DrawMeterRibbon(m,'prediction',width(s),color or HUD.ResourceColor('health',s),actual,predicted,0,3,
  alpha or (s.color[4]or 1)*(db.healPredictionOpacity or 35)/100,s.reverse)
end
HUD.DrawContinuousMeter=HUD.DrawMeterRibbon
HUD.ClearContinuousMeter=HUD.HideMeterRibbon
end

local pillAnimations={}
HUD.segmentAnimations=pillAnimations
local PILL_FADE=.20
local WARNING_PERIOD=.585
local WARNING_PULSES=3
local lowWarnings={}
function HUD.AnimateResources()
 return db.segmentAnimation~=false and not (E.ReducedMotion and E.ReducedMotion())
end
local function syncPillOpacity(bar)
 local fill=bar.resourceTexture
 if not fill then return end
 local flash=bar.resourceWarningAlpha or 1
 -- The inherited flash caps the fade. Compensate the child alpha so a
 -- spent pill and its tinted slice share one envelope at the same time.
 local alpha=flash>0 and math.min(1,(bar.resourceFadeAlpha or 1)/flash)or 1
 if fill:GetAlpha()~=alpha then fill:SetAlpha(alpha)end
 local trail=bar.resourceTransitionTexture
 if trail and trail:GetAlpha()~=alpha then trail:SetAlpha(alpha)end
end
local function warningOpacity(m,alpha,restore)
 if m.lowWarningOpacity==alpha and not restore then return end
 m.lowWarningOpacity=alpha
 if m.continuous and m.continuousLayer then m.continuousLayer:SetAlpha(alpha);return end
 for _,segment in ipairs(m.segments)do
  local bar=segment.bar
  bar.resourceWarningAlpha=alpha<1 and alpha or nil
  bar:SetAlpha(alpha);syncPillOpacity(bar)
  segment.back:SetAlpha(alpha)
 end
end
function HUD.SyncSegmentWarning(m)warningOpacity(m,m.lowWarningOpacity or 1,true)end
function HUD.SetLowSegmentWarning(m,low)
 low=not not low
 if low==not not m.lowWarning then return end
 m.lowWarning=low
 if low and not (E.ReducedMotion and E.ReducedMotion())then
  lowWarnings[m]=GetTime()
  if wakeRuntime then wakeRuntime()end
 else
  lowWarnings[m]=nil;warningOpacity(m,1)
 end
end
function HUD.TickLowSegmentWarnings(now)
 local active=false
 for m,start in pairs(lowWarnings)do
  local progress=(now-start)/WARNING_PERIOD
  if progress>=WARNING_PULSES or E.ReducedMotion and E.ReducedMotion()then lowWarnings[m]=nil;warningOpacity(m,1)
  else warningOpacity(m,1-.92*math.sin(math.pi*math.max(0,progress))^2);active=true end
 end
 return active
end
local pillTints={health={loss={.86,.28,.25},gain={.65,.95,.76}},mana={loss={.78,.88,1},gain={.58,.66,1}}}
function HUD.TransitionTint(kind,direction)return pillTints[kind]and pillTints[kind][direction]end
local function fraction(v)
 if v<.0000001 then return 0 elseif v>1-.0000001 then return 1 end
 return v
end
local function renderPill(bar,value,alpha)
 bar.resourceVisualFraction=fraction(value);bar.resourceFadeAlpha=alpha;syncPillOpacity(bar);drawSegment(bar)
end
local function advancePill(bar,a,now)
 local t=fraction((now-a.started)/PILL_FADE);local ease=t*t*(3-2*t)
 local value=a.from+(a.to-a.from)*ease
 local alpha=a.alphaFrom+(a.alphaTo-a.alphaFrom)*ease
 if t==1 and a.target==0 then value=0 end
 a.tintMix=math.max(0,math.min(.5,(db.segmentTintStrength or 28)/100))*(1-ease)
 bar.resourceTransition=t<1 and a.tint and a or nil
 renderPill(bar,value,alpha)
 if t==1 then pillAnimations[bar]=nil end
 return t<1
end
function HUD.ClearSegmentAnimations()
 if HUD.ClearHealPrediction then HUD.ClearHealPrediction()end
 for _,m in pairs(meters)do
  HUD.ClearContinuousSegments(m)
  for _,seg in ipairs(m.segments)do
   local bar=seg.bar;pillAnimations[bar]=nil
   bar.resourceVisualFraction=nil;bar.resourceTargetFraction=nil
   bar.resourceTransition=nil
   if bar.resourceTransitionTexture then bar.resourceTransitionTexture:Hide();bar.resourceTransitionTexture.resourceSliceSignature=nil end
   bar.resourceFadeAlpha=nil;syncPillOpacity(bar)
  end
 end
end
function HUD.UpdateSegments(m,pct,editing)
 if m.continuous then return HUD.UpdateContinuousSegments(m,pct,editing)end
 local now=GetTime()
 local animate=not editing and HUD.AnimateResources() and HUD.VisibleResourceMeter(m)
 for i=1,COUNT do
  local bar=m.segments[i].bar;local low,high=bar:GetMinMaxValues()
  local target=fraction((pct-low)/math.max(.00001,high-low))
  local oldTarget=bar.resourceTargetFraction
  if animate and pillAnimations[bar] and target~=oldTarget then advancePill(bar,pillAnimations[bar],now)end
  local current=bar.resourceVisualFraction
  local alpha=bar.resourceFadeAlpha or 1
  if bar.resourceValue~=pct or bar.resourceNativeValueDirty then bar:SetValue(pct)end -- authoritative value remains immediate
  if not animate or oldTarget==nil then
   pillAnimations[bar]=nil;bar.resourceTargetFraction=target
   if current~=target or alpha~=1 or bar.resourceTransition then
    bar.resourceTransition=nil;renderPill(bar,target,1)
   end
  elseif target~=oldTarget then
   bar.resourceTargetFraction=target
   local a=bar.resourceAnimation or {};bar.resourceAnimation=a
   a.meter=m;a.started=now;a.target=target;a.from=current or oldTarget;a.to=target;a.alphaFrom=alpha;a.alphaTo=1
   a.tint=nil;a.tintMix=nil;a.baseBoundary=nil;a.tintDirection=nil
   if db.segmentTint~=false and pillTints[m.kind] then
    a.baseBoundary=math.min(current or oldTarget,target)
    a.tintDirection=target<oldTarget and'loss'or'gain'
    a.tint=HUD.TransitionTint(m.kind,a.tintDirection)
    a.tintMix=math.max(0,math.min(.5,(db.segmentTintStrength or 28)/100))
   end
   if target==0 then a.to=a.from;a.alphaTo=0 -- preserve current crop until fade completes
   elseif (current or 0)==0 then a.from=target;a.alphaFrom=0 end
   bar.resourceTransition=a.tint and a or nil
   pillAnimations[bar]=a;renderPill(bar,a.from,a.alphaFrom)
  end
 end
 if next(pillAnimations)then if wakeRuntime then wakeRuntime()end end
end
function HUD.TickSegments(now)
 local alive=false
 local animate=HUD.AnimateResources()
 for bar,a in pairs(pillAnimations)do
  if not animate or not HUD.VisibleResourceMeter(a.meter)then
   bar.resourceTransition=nil;pillAnimations[bar]=nil;renderPill(bar,a.target,1)
  else alive=advancePill(bar,a,now)or alive end
 end

 return alive
end


-- Use the same forecast horizon and modifier as the unit frames.
do
local predictionLibrary
local function clearPrediction(m)
 if m and m.continuousPrediction then
  HUD.HideMeterRibbon(m,'prediction')
  local state=m.continuousPrediction.resourceHealPrediction
  if state then state.actual=nil;state.forecastAt=nil;state.forecastActive=nil;state.handoffFrom=nil;state.handoffTo=nil end
 end
 if not m then return end
 m.predictionHealth,m.predictionMaximum=nil,nil
 m.predictionActual,m.predictionTarget,m.predictionHandoff=nil,nil,nil
 if not(m.predictionVisible or m.predictionHistory)then return end
 for _,seg in ipairs(m.segments)do
  local bar=seg.bar;local t=bar.resourcePredictionTexture
  bar.resourcePredictionFrom=nil;bar.resourcePredictionTo=nil
  local state=bar.resourceHealPrediction
  if state then state.actual=nil;state.forecastAt=nil;state.forecastActive=nil;state.handoffFrom=nil;state.handoffTo=nil end
  if t then t:Hide();t.resourceSliceSignature=nil end
 end
 m.predictionVisible=nil;m.predictionHistory=nil
end
function HUD.ClearHealPrediction(keepVisual)
 if predictionLibrary and predictionLibrary.UnregisterAllCallbacks then
  predictionLibrary.UnregisterAllCallbacks(HUD)
 end
 predictionLibrary=nil
 if keepVisual~=true then clearPrediction(meters.health)end
end
-- Prediction jumps to authoritative HP while pills take 200ms to catch up.
-- Keep only the previously predicted, now-healed portion until its solid
-- artwork arrives. This also handles HealStopped arriving just before HP.
-- Records/textures are pooled; there is no additional timer or aura scan.
local function handoff(bar,from,to,now,refresh)
 local state=bar.resourceHealPrediction;local future=to>from
 if not state and future then state={};bar.resourceHealPrediction=state end
 if not state then return from,to end
 if refresh and state.actual then
  if from<state.actual then
   state.handoffFrom=nil;state.handoffTo=nil
  elseif from>state.actual and (state.forecastActive or state.forecastAt and now-state.forecastAt<=.25)then
   local low=math.max(state.actual,state.forecastFrom)
   local high=math.min(from,state.forecastTo)
   if high>low then
    state.handoffFrom=math.min(state.handoffFrom or low,low)
    state.handoffTo=math.max(state.handoffTo or high,high)
    state.handoffUntil=now+.25
   end
  end
 end
 if refresh then
  state.actual=from
  if future then state.forecastFrom=from;state.forecastTo=to;state.forecastAt=now
  elseif state.forecastActive then state.forecastAt=now end
  state.forecastActive=future
 end
 if state.handoffFrom then
  local visual=bar.resourceVisualFraction or from
  local alpha=bar.resourceFadeAlpha or 1
  if now>state.handoffUntil or(visual>=state.handoffTo-.0000001 and alpha>=.9999999)then
   state.handoffFrom=nil;state.handoffTo=nil
  else
   -- Whole-pill gains use alpha instead of expanding their crop. Prediction
   -- stays BELOW that fading solid fill; partial pills have adjacent slices.
   local boundary=alpha>=.9999999 and visual or 0
   from=math.min(from,math.max(state.handoffFrom,boundary))
   to=math.max(future and to or 0,state.handoffTo)
  end
 end
 return from,to,state.handoffFrom~=nil or(state.forecastAt~=nil and now-state.forecastAt<=.25),state.handoffFrom~=nil
end
local function predictionChanged(_,event,...)
 local count=select('#',...)
 if event and count>0 and UnitGUID then
  local first=(event=='HealComm_ModifierChanged'or event=='HealComm_GUIDDisappeared')and 1 or 5
  local guid=UnitGUID('player')
  if guid and count>=first then
   for i=first,count do if select(i,...)==guid then HUD.UpdateHealPrediction();return end end
   return
  end
 end
 HUD.UpdateHealPrediction()
end
local function healLibrary()
 if predictionLibrary then return predictionLibrary end
 local lib=E.HealPredictionBackend and E.HealPredictionBackend.GetLibrary()
 if not lib and LibStub then lib=LibStub:GetLibrary('LibHealComm-4.0',true)end
 if lib and lib~=predictionLibrary then
  predictionLibrary=lib
  if lib.RegisterCallback then for _,event in ipairs({'HealComm_HealStarted','HealComm_HealStopped','HealComm_HealDelayed','HealComm_HealUpdated','HealComm_ModifierChanged','HealComm_GUIDDisappeared'})do
   lib.RegisterCallback(HUD,event,predictionChanged)
  end end
 end
 return lib
end
function HUD.SharedHealColor()
 local style=E.HealingStyle
 if not(db.healPredictionSharedStyle and style)then return end
 local color,alpha=style.SharedColor('direct')
 return color,alpha
end
local function paintPrediction(m,now,refresh)
 local actual,predicted=m.predictionActual,m.predictionTarget
 if m.continuous then
  local view=m.continuousPrediction or {};m.continuousPrediction=view
  view.resourceVisualFraction=m.continuousValue
  local from,to,history,pending=handoff(view,actual/100,predicted/100,now,refresh)
  HUD.ContinuousPrediction(m,from,to)
  m.predictionVisible=to>from or nil;m.predictionHistory=history or nil;m.predictionHandoff=pending or nil
  return
 end
 local sharedColor,sharedAlpha=HUD.SharedHealColor()
 local visible,history,pending=false,false,false
 for i=1,COUNT do
  local seg=m.segments[i]
  local bar=seg.bar;local t=bar.resourcePredictionTexture
  local low,high=bar:GetMinMaxValues();local span=math.max(.00001,high-low)
  local from=math.max(0,math.min(1,(actual-low)/span))
  local to=math.max(0,math.min(1,(predicted-low)/span))
  local retained,moving
  from,to,retained,moving=handoff(bar,from,to,now,refresh);history=retained or history;pending=moving or pending
  if to>from then
   bar.resourcePredictionFrom=from;bar.resourcePredictionTo=to
   if not t then t=bar:CreateTexture(nil,'BACKGROUND');bar.resourcePredictionTexture=t end
   local path=bar.resourceTexture:GetTexture()
   if t.resourcePath~=path then t:SetTexture(path);t.resourcePath=path;t.resourceSliceSignature=nil end
   local r,g,b,a=bar:GetStatusBarColor()
   if sharedColor then r,g,b,a=sharedColor[1],sharedColor[2],sharedColor[3],sharedAlpha
   else a=(a or 1)*math.max(0,math.min(1,(db.healPredictionOpacity or 35)/100))end
   if t.predictionR~=r or t.predictionG~=g or t.predictionB~=b or t.predictionA~=a then
    t.predictionR,t.predictionG,t.predictionB,t.predictionA=r,g,b,a;t:SetVertexColor(r,g,b,a)
   end
   drawSegmentSlice(bar,t,from,to);visible=true
  else
   bar.resourcePredictionFrom=nil;bar.resourcePredictionTo=nil
   if t and t:IsShown()then t:Hide();t.resourceSliceSignature=nil end
  end
 end
 m.predictionVisible=visible or nil;m.predictionHistory=history or nil
 m.predictionHandoff=pending or nil
end
function HUD.UpdateHealPrediction(healthOnly)
 local m=meters.health
 if not m then return false end
 if HUD.IsLayoutSuspended()then HUD.ClearHealPrediction(true);return false end
 if not db.enabled or not db.health.enabled or db.healPrediction==false or preview or unlocked
  or(UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then HUD.ClearHealPrediction();return false end
 local maximum,current=UnitHealthMax('player'),UnitHealth('player')
 if healthOnly and m.predictionHealth==current and m.predictionMaximum==maximum then return not not m.predictionVisible end
 if maximum<=0 then clearPrediction(m);return false end
 m.predictionHealth,m.predictionMaximum=current,maximum
 local lib=healLibrary();local guid=UnitGUID and UnitGUID('player')
 local now,amount=GetTime(),0
 if lib and guid and current<maximum then
  if E.CountSample then E.CountSample('resourcePrediction')end
  amount=math.max(0,(lib:GetHealAmount(guid,lib.ALL_HEALS,now+5)or 0)*(lib:GetHealModifier(guid)or 1))
 end
 if amount<=0 and not(m.predictionVisible or m.predictionHistory)then return false end
 m.predictionActual=math.max(0,current)/maximum*100
 m.predictionTarget=math.max(m.predictionActual,math.min(maximum,current+amount)/maximum*100)
 paintPrediction(m,now,true)
 if m.predictionHandoff and wakeRuntime then wakeRuntime()end
 return not not m.predictionVisible
end
function HUD.TickHealPrediction(now)
 local m=meters.health
 if not m or not m.predictionHandoff then return false end
 paintPrediction(m,now,false)
 return not not m.predictionHandoff
end
end

-- One mana-gain pulse of opacity and text height during Spirit Tap.
do
local expires=0
local spiritName
local nativeWarning=UpdateWarning
function HUD.ScanSpiritText()
 spiritName=spiritName or nativeGetSpellInfo(15271)
 expires=0
 for index=1,80 do
  local name,_,_,_,_,_,expiration,_,_,_,id=UnitBuff('player',index)
  if not name then break end
  if id==15271 or(spiritName and name==spiritName)then
   expires=expiration and expiration>0 and expiration or math.huge;break
  end
 end
end
local function textHeight(m,factor,force)
 local height=db.mana.fontSize*db.mana.textScale/100*factor
 if force or m.spiritTextHeight~=height then m.text:SetTextHeight(height);m.spiritTextHeight=height end
end
local function phaseAt(m,now)
 local start=m.spiritTextPulseStarted
 if not start then return 0,false end
 local age=math.max(0,now-start)
 if age>=.5 then return 0,false end
 if age<.25 then return(m.spiritTextFrom or 0)+(1-(m.spiritTextFrom or 0))*age/.25,true end
 return 1-(age-.25)/.25,true
end
local function restore(m)
 textHeight(m,1,true);m.spiritTextHeight=nil
 HUD.PaintMeterReadout(m,db.mana)
 nativeWarning(m,'mana')
end
local function refresh(m,now,force)
 local s=db.mana
 local enabled=db.enabled and s.enabled and s.textEnabled and s.spiritTapText~=false
  and HUD.ReadoutMode(s)~=1 and now<expires
 if not enabled then
  if m.spiritTextActive then m.spiritTextActive=nil;m.spiritTextPulseStarted=nil;m.spiritTextFrom=nil;restore(m)end
  return false
 end
 if not m.spiritTextActive then
  m.spiritTextActive=true
  HUD.PaintMeterReadout(m,s)
 end
 -- The magenta readout replaces the low-mana flash while Spirit Tap lasts.
 m.alertAnimation:Stop();m.alertPulse:SetAlpha(1);m.alertGate:SetAlpha(0)
 local phase,running=phaseAt(m,now)
 if not running then m.spiritTextPulseStarted=nil;m.spiritTextFrom=nil end
 m.text:SetAlpha(.5+.5*phase);textHeight(m,1+.33*phase,force)
 return running and m.root:IsVisible()and m.root:GetAlpha()>0 and m.visual:GetAlpha()>0
end
UpdateWarning=function(m,kind)
 nativeWarning(m,kind)
 if kind=='mana'then refresh(m,GetTime(),true)end
end
function HUD.SpiritManaTick(current,previous)
 local m=meters.mana;local s=db and db.mana;local now=GetTime()
 if not m or not s or current<=previous or now>=expires or not db.enabled or not s.enabled or not s.textEnabled or s.spiritTapText==false then return end
 if HUD.ReadoutMode(s)==1 then return end
 local phase=phaseAt(m,now)
 m.spiritTextFrom=phase;m.spiritTextPulseStarted=now
 refresh(m,now,false)
 if wakeRuntime then wakeRuntime()end
end
function HUD.TickSpiritText(now)
 local m=meters.mana
 if not m or not db then return false end
 if not m.spiritTextActive and now>=expires then return false end
 return refresh(m,now,false)
end
end

-- One compact, event-driven player debuff-type row. No timer or cooldown frames.
do
local types={
 {key='Poison',spell=2818,icon=[[Interface\Icons\Ability_Poisons]],color={0,.6,0}},
 {key='Magic',spell=527,icon=[[Interface\Icons\Spell_Holy_DispelMagic]],color={.2,.6,1}},
 {key='Curse',spell=1490,icon=[[Interface\Icons\Spell_Shadow_ChillTouch]],color={.6,0,1}},
 {key='Disease',spell=2944,icon=[[Interface\Icons\Spell_Shadow_DevouringPlague]],color={.6,.4,0}},
 {key='Physical',spell=772,icon=[[Interface\Icons\Ability_Gouge]],color={.9,.15,.1}},
}
local indices={Poison=1,Magic=2,Curse=3,Disease=4}
local active={}
local icons={}
local count=0
HUD.ResourceIconBadge=[[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]]
function HUD.ResourceIconSize(width,scale)
 scale=math.max(.01,scale)
 return math.max(18/scale,math.min(26/scale,width))
end
-- Legacy portrait masking includes the icon's baked rim. Sample the inset
-- artwork directly and form the circle with adjacent horizontal strips.
local stripCount=24
local iconInset=.08
local iconSpan=1-2*iconInset
local strips={}
for i=1,stripCount do
 local top,bottom=(i-1)/stripCount,i/stripCount
 local y=top+bottom-1
 local left=(1-math.sqrt(1-y*y))*.5
 strips[i]={left,top,bottom}
end
function HUD.PaintResourceIcon(cell,path,size,inset)
 inset=inset or 0
 local resized=cell.portraitSize~=size or cell.portraitInset~=inset
 local changed=cell.portraitPath~=path
 local show=not cell.portraitShown
 if not (resized or changed or show)then return end
 if not cell.portrait then cell.portrait={}end
 for i,region in ipairs(strips)do
  local strip=cell.portrait[i]
  if not strip then
   strip=cell:CreateTexture(nil,'ARTWORK');cell.portrait[i]=strip
   local left,top,bottom=unpack(region)
   strip:SetTexCoord(iconInset+left*iconSpan,1-iconInset-left*iconSpan,iconInset+top*iconSpan,iconInset+bottom*iconSpan)
  end
  if resized then
   local left,top,bottom=unpack(region)
   strip:ClearAllPoints()
   strip:SetPoint('TOPLEFT',cell,'TOPLEFT',inset+left*size,-inset-top*size)
   strip:SetPoint('BOTTOMRIGHT',cell,'TOPLEFT',inset+(1-left)*size,-inset-bottom*size)
  end
  if changed then strip:SetTexture(path)end
  if show then strip:Show()end
 end
 cell.portraitSize,cell.portraitInset,cell.portraitPath,cell.portraitShown=size,inset,path,true
end
function HUD.HideResourceIcon(cell)
 if not cell.portraitShown then return end
 for _,strip in ipairs(cell.portrait)do strip:Hide()end
 cell.portraitShown=false
end
local function statusIconArt(index)
 if not icons[index]then
  local info=types[index]
  local _,_,path=nativeGetSpellInfo(info.spell)
  icons[index]=path or info.icon
 end
 return icons[index]
end
function HUD.StatusIconSample(squares)
 local index=3 -- The Curse sample uses the same artwork as live status icons.
 return statusIconArt(index),squares and types[index].color or nil
end
local function scan()
 for i=1,5 do active[i]=nil end
 count=0
 if not UnitDebuff then return end
 local now=GetTime()
 for i=1,40 do
  local name,_,_,_,kind,_,expires=UnitDebuff('player',i)
  if not name then break end
  if not expires or expires==0 or expires>now then
   local index=indices[kind]or 5
   if not active[index]then active[index]=true;count=count+1;if count==5 then break end end
  end
 end
end
local function slot(row,index)
 local cell=row.cells[index]
 if cell then return cell end
 cell=CreateFrame('Frame',nil,row)
 cell.back=cell:CreateTexture(nil,'BACKGROUND')
 cell.back:SetAllPoints(cell)
 cell.art=cell:CreateTexture(nil,'ARTWORK')
 row.cells[index]=cell
 return cell
end
function HUD.PlaceStatusIcons(m,s)
 local row=m.statusIcons
 if not row or not row:IsShown()then return end
 local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
 local height=HUD.ReadoutHeight(m,s)
 local anchor,point,x,y=m.text,'TOP',0,-height-3/scale
 if height==0 then
  anchor,point,x,y=m.segments[1].bar,'BOTTOM',s.textX or 0,-4/scale
 end
 if row.anchor==anchor and row.anchorX==x and row.anchorY==y then return end
 row.anchor,row.anchorX,row.anchorY=anchor,x,y
 row:ClearAllPoints();row:SetPoint('TOP',anchor,point,x,y)
end
function HUD.UpdateStatusIcons(rescan)
 local m=meters.health
 if not m then return end
 local row=m.statusIcons
 local s=db.health
 local sample=preview or unlocked
 local show=db.enabled and s.enabled and s.textEnabled and db.statusIcons~=false and(not HUD.TimerLanes or HUD.TimerLanes.DisplayMode('icon')~='off')
 if rescan and not sample and show then scan()end
 if not show then
  if row then row:Hide()end
  return
 end
 local total=sample and 5 or count
 if total==0 then if row then row:Hide()end;return end
 if not row then
  row=CreateFrame('Frame',nil,m.visual);row.cells={};m.statusIcons=row
  row:SetFrameLevel(m.text:GetParent():GetFrameLevel())
 end
 local scale=m.root:GetScale()
 local effective=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or scale
 local size=HUD.ResourceIconSize(s.width,effective)
 local gap=math.max(1,1/scale)
 local edge=.65/scale
 local layout=row.total~=total or row.size~=size or row.scale~=scale
 if layout then
  row.total,row.size,row.scale=total,size,scale
  row:SetSize(total*size+(total-1)*gap,size)
 end
 local index=0
 for i,info in ipairs(types)do if sample or active[i]then
  index=index+1
  local cell=slot(row,index)
  local artwork=cell.statusType~=info.key or cell.squares~=db.statusIconSquares
  cell.statusType=info.key;cell.squares=db.statusIconSquares
  if layout then
   cell:ClearAllPoints();cell:SetPoint('CENTER',row,'CENTER',(index-(total+1)/2)*(size+gap),0)
   cell:SetSize(size,size)
  end
  if db.statusIconSquares then
   local art=cell.art
   if layout or artwork then
    art:ClearAllPoints();art:SetPoint('TOPLEFT',cell,'TOPLEFT',edge,-edge);art:SetPoint('BOTTOMRIGHT',cell,'BOTTOMRIGHT',-edge,edge)
   end
   if artwork then
    HUD.HideResourceIcon(cell)
    cell.back:SetTexture(0,0,0,.85);cell.back:Show()
    art:SetTexture(1,1,1,1);art:SetVertexColor(unpack(info.color));art:Show()
   end
  else
   if artwork then cell.back:Hide();cell.art:Hide()end
   HUD.PaintResourceIcon(cell,statusIconArt(i),size)
  end
  if not cell:IsShown()then cell:Show()end
 end end
 for i=index+1,#row.cells do if row.cells[i]:IsShown()then row.cells[i]:Hide()end end
 if not row:IsShown()then row:Show()end
 HUD.PlaceStatusIcons(m,s)
end
end

-- Druid forms change only power data/color; positions, curves and casts stay.
local energyColor={1,.85,.12,1};local rageColor={1,.16,.12,1}
local focusColor={1,.5,.25,1};local runicColor={0,.82,1,1}
local formColor={1,1,1,1}
function HUD.PowerType()return selectedPowerType end
function HUD.PowerLabel()return selectedPowerType==3 and'Energy'or selectedPowerType==1 and'Rage'or selectedPowerType==2 and'Focus'or selectedPowerType==6 and'Runic power'or'Mana'end
function HUD.RefreshEnemyTarget()
 local wanted=UnitExists and UnitExists('target')and UnitCanAttack and UnitCanAttack('player','target')
  and(not UnitIsDeadOrGhost or not UnitIsDeadOrGhost('target'))or false
 wanted=not not wanted;local changed=HUD.enemyTarget~=wanted;HUD.enemyTarget=wanted;return changed
end
function HUD.TargetPowerVisible(kind,s)
 return kind=='mana'and s.showOnEnemyTarget~=false and(selectedPowerType==1 or selectedPowerType==3)and HUD.enemyTarget
end
function HUD.ResourceColor(kind,s)
 if kind=='mana'then
  local col=selectedPowerType==3 and(db.druidEnergyColor or energyColor)or selectedPowerType==1 and(db.druidRageColor or rageColor)or selectedPowerType==2 and focusColor or selectedPowerType==6 and runicColor
  if col then formColor[1],formColor[2],formColor[3],formColor[4]=col[1],col[2],col[3],s.color[4]or 1;return formColor end
 end
 return s.color
end
function HUD.SyncPowerType()
 resourceIsDruid=select(2,UnitClass('player'))=='DRUID'
 local power=nativeUnitPowerType and nativeUnitPowerType('player')or 0
 if resourceIsDruid and db.druidActivePower==false then power=0 end
 if power~=1 and power~=2 and power~=3 and power~=6 then power=0 end
 if power==selectedPowerType then return false end
 selectedPowerType=power
 local m=meters.mana
 if m then
  -- A form switch is not a gain/loss of the previous resource.
  for _,segment in ipairs(m.segments)do
   local bar=segment.bar;pillAnimations[bar]=nil;bar.resourceVisualFraction=nil;bar.resourceTargetFraction=nil;bar.resourceTransition=nil
   if bar.resourceTransitionTexture then bar.resourceTransitionTexture:Hide();bar.resourceTransitionTexture.resourceSliceSignature=nil end
   bar.resourceFadeAlpha=nil;syncPillOpacity(bar)
  end
 end
 return true
end
function HUD.ApplyPowerColor()
 if not resourceIsDruid and selectedPowerType==0 then return end
 local m=meters.mana;if not m then return end
 local s=db.mana;local col=HUD.ResourceColor('mana',s)
 local r,g,b,a=col[1],col[2],col[3],s.color[4]or 1
 if m.auraR~=r or m.auraG~=g or m.auraB~=b or m.auraA~=a then
  m.auraR,m.auraG,m.auraB,m.auraA=r,g,b,a
  for _,segment in ipairs(m.segments)do segment.bar:SetStatusBarColor(r,g,b,a)end
 end
 HUD.PaintMeterReadout(m,s)
end
function HUD.FormatFormPowerReadout(kind,value,mana)
 if kind~='mana'or not resourceIsDruid or selectedPowerType==0 or db.druidManaReadout==false then return value end
 local col=HUD.MeterReadoutColor('storedMana',db.mana)
 local tint=string.format('|cff%02x%02x%02x',math.floor(col[1]*255+.5),math.floor(col[2]*255+.5),math.floor(col[3]*255+.5))
 mana=mana or casterMana();local short=db.mana.abbreviatedOnly~=false
 local formatted=short and AbbreviateNumbers(mana)or tostring(math.floor(mana))
 return value..'\n'..tint..formatted..'|r'
end
local powerWarning=UpdateWarning
UpdateWarning=function(m,kind)
 if kind=='mana'and selectedPowerType~=0 then
  m.spiritTextActive=nil;m.spiritTextPulseStarted=nil;m.spiritTextFrom=nil
  m.alertAnimation:Stop();m.alertPulse:SetAlpha(1);m.alertGate:SetAlpha(0);m.text:SetAlpha(1)
  m.text:SetTextHeight(db.mana.fontSize*db.mana.textScale/100)
  return
 end
 powerWarning(m,kind)
end

-- Resources paints its own bars using the shared conditional color service.
do
local S=EpochModsStormscion.ConditionalColors
local A={};HUD.AuraColors=A
local metersOnly={'health','mana'}
local bars={health=1,mana=2,cast=3,shield=4,storedMana=5}
local transitions={health={gain={},loss={}},mana={gain={},loss={}}}
local baseColor=HUD.ResourceColor
function A.Color(kind,normal)
 return S.Color('resources',bars[kind],normal)
end
function HUD.MeterReadoutColor(kind,s)
 local base=kind=='shield'and s.meterColor or kind=='storedMana'and s.color or baseColor(kind,s)
 local inherit=db.statusTextInherit~=false
 local alpha=kind=='shield'and inherit and (base[4]or 1)or s.textColor[4]or 1
 if db.statusTextAuraTint then
  local tint=A.Color(kind,base)
  if tint~=base then return tint,alpha,tint end
 end
 return inherit and base or s.textColor,alpha
end
local spiritColor={1,.3,.85}
local function paintTextColor(text,color,alpha)
 if text.readoutR~=color[1]or text.readoutG~=color[2]or text.readoutB~=color[3]or text.readoutA~=alpha then
  text.readoutR,text.readoutG,text.readoutB,text.readoutA=color[1],color[2],color[3],alpha
  text:SetTextColor(color[1],color[2],color[3],alpha)
 end
end
function HUD.PaintMeterReadout(m,s)
 local color,alpha,tint=HUD.MeterReadoutColor(m.kind,s)
 local spirit=m.kind=='mana'and selectedPowerType==0 and m.spiritTextActive
 paintTextColor(m.text,spirit and (tint or spiritColor)or color,spirit and 1 or alpha)
 paintTextColor(m.alertText,tint or spirit and spiritColor or s.lowColor,spirit and 1 or s.lowColor[4]or 1)
end
local channelColor={}
function HUD.CastBaseColor(sample)
 local lanes=db.lanes
 local h=HUD.HorizontalTimers
 if h and h.CastPalette and h.config then
  local chosen=h.CastPalette(sample or HUD.castIsChannel,HUD.castSpellName,sample,db.castColor,true)
  if chosen==db.castColor then return chosen end
  for i=1,3 do channelColor[i]=chosen[i]end
  channelColor[4]=db.castColor[4]or 1;return channelColor
 end
 if not lanes or not lanes.separateChannelColor or(not sample and not(nativeUnitChannelInfo and nativeUnitChannelInfo('player')))then return db.castColor end
 local chosen=lanes.channelColor or {.25,.8,1}
 for i=1,3 do channelColor[i]=chosen[i]end
 channelColor[4]=db.castColor[4];return channelColor
end
function HUD.EffectiveCastColor()return A.Color('cast',HUD.CastBaseColor(false))end
HUD.ResourceColor=function(kind,s)
 local base=baseColor(kind,s)
 local row=transitions[kind]
 if row then
  local tint=S.Color('resources',bars[kind],base,true)
  row.active=tint~=base
  if row.active then
   for i=1,3 do row.gain[i]=tint[i]+(1-tint[i])*.28;row.loss[i]=tint[i]*.72 end
  end
 end
 return A.Color(kind,base)
end
local nativeTint=HUD.TransitionTint
function HUD.TransitionTint(kind,direction)
 local row=transitions[kind]
 return row and row.active and row[direction]or nativeTint(kind,direction)
end
local previewDirty,previewTintEnabled
local function refreshTintPreviews()
 if not previewDirty then return end
 previewDirty=nil
 if E.RefreshResourceTintPreviews then E.RefreshResourceTintPreviews()end
end
function A.Paint(quiet)
 if not db or not db.enabled or HUD.IsDisplaySuspended()then return end
 for _,kind in ipairs(metersOnly)do
  local m,s=meters[kind],db[kind]
  if m and s then
   local c=HUD.ResourceColor(kind,s)
   if m.auraR~=c[1]or m.auraG~=c[2]or m.auraB~=c[3]or m.auraA~=c[4]then
    m.auraR,m.auraG,m.auraB,m.auraA=c[1],c[2],c[3],c[4]
    for _,seg in ipairs(m.segments)do
     local bar=seg.bar;bar:SetStatusBarColor(unpack(c))
     local a=pillAnimations[bar]
     if a and a.tint and a.tintDirection then a.tint=HUD.TransitionTint(kind,a.tintDirection)end
    end
   end
   HUD.PaintMeterReadout(m,s)
   Update(kind)
  end
 end
 if HUD.Shield and HUD.Shield.RefreshColor then HUD.Shield.RefreshColor()end
 HUD.PaintCastAuraColor()
 local tintEnabled=db.statusTextAuraTint==true
 if tintEnabled or previewTintEnabled then
  local animating=S.Animating()
  previewDirty=true
  if not tintEnabled or not animating then refreshTintPreviews();previewDirty=animating end
 end
 previewTintEnabled=tintEnabled
 if not quiet then HUD.UpdateHealPrediction();if wakeRuntime then wakeRuntime()end end
end
local function feedsAuras()return db and db.enabled and not HUD.IsDisplaySuspended()end
local client={feedsAuras=feedsAuras,paint=A.Paint,power=function()return selectedPowerType end,
 wake=function()if wakeRuntime then wakeRuntime()end end}
function client.hasManaReadout()
 return feedsAuras()and resourceIsDruid and selectedPowerType~=0
   and db.mana.enabled~=false and db.druidManaReadout~=false and db.statusTextAuraTint==true
end
function client.has(bar)
 if bar==3 then
  local horizontal=HUD.HorizontalTimers
  local placement=horizontal and horizontal.Placement and horizontal.Placement(2)
  if placement==2 then return true end
  if not feedsAuras()then return false end
  if placement==3 then return true end
  local settings=db.horizontalTimers
  return not (settings and settings.castPlacement)and db.castEnabled~=false
 end
 if not feedsAuras()then return end
 local meter=db[bar==1 and'health'or bar==2 and'mana'or'shield']
 return meter and meter.enabled~=false
end
function A.Configure()
 S.Attach('resources',client)
end
A.BeginScan,A.Observe,A.EndScan,A.Scan=S.BeginScan,S.Observe,S.Evaluate,S.Scan
A.Animating=S.Animating
function A.Tick(now)
 local animating=S.Tick(now)
 if previewDirty and not animating then refreshTintPreviews()end
 return animating
end
A.WatchesPower=S.WatchesPower
end

-- Host controls and original-3.3.5 lifecycle.
function HUD.ReadoutMode(settings,kind)
 local mode=db.readoutFormat
 if mode~=2 and mode~=3 and mode~=5 then
  if settings.textMode==1 then return 1 end
  mode=settings.abbreviatedOnly~=false and 2 or settings.textMode
 end
 if kind=='mana' and selectedPowerType~=0 then return 2 end
 return mode
end
function HUD.FormatMeterValue(settings,current,percent,kind)
 local mode=HUD.ReadoutMode(settings,kind)
 local short=settings.abbreviatedOnly~=false or (not db.readoutFormat and mode==5)
 local m=meters[kind]
 local count=mode~=3 and current or nil
 local pct=(mode==3 or mode==4 or mode==5)and math.floor(percent)or nil
 if m and m.formatMode==mode and m.formatShort==short and m.formatCurrent==count and m.formatPercent==pct then return m.formattedValue end
 local value
 if mode==3 then value=string.format('%d%%',pct)
 else
  value=short and AbbreviateNumbers(current)or string.format('%d',current)
  if pct then value=string.format('%s\n%d%%',value,pct)end
 end
 if m then
  m.formatMode,m.formatShort,m.formatCurrent,m.formatPercent=mode,short,count,pct
  m.formattedValue=value
 end
 return value
end
do
 local function cacheReadout(text)
  local setText=text.SetText
  text.SetText=function(self,value)
   if self.resourceTextValue==value then return end
   self.resourceTextValue=value
   if E.CountSample then E.CountSample('resourceTextWrites')end
   setText(self,value)
  end
 end
 local createMeter=CreateMeter
 CreateMeter=function(kind)
  createMeter(kind)
  local m=meters[kind]
  cacheReadout(m.text);cacheReadout(m.alertText)
 end
 local layoutRibbon=LayoutRibbon
 LayoutRibbon=function(m,...)
  if m.geometry and E.CountSample then E.CountSample('resourceGeometry')end
  return layoutRibbon(m,...)
 end
end
local function scanSpiritText()
 local s=db.mana
 if not db.enabled or not s.enabled or not s.textEnabled or s.spiritTapText==false or HUD.ReadoutMode(s,'mana')==1 then return end
 if E.CountSample then E.CountSample('resourceAuraScans')end
 HUD.ScanSpiritText()
end
local sourceInit=Init
local function compactLayout()
 db.parallelX=0;db.parallelY=0;db.parallelDistance=320;db.parallelDirection=2
 db.parallelScale=.55;db.parallelSpacing=9;db.parallelCurvature=1.4
 db.parallelHorizontal=false;db.parallelSwapped=true
 for _,kind in ipairs(resourceKinds)do db[kind].height=11.25;db[kind].width=28 end
end
Init=function()
 sourceInit()
 if db.statusIcons==nil then db.statusIcons=true end
 if db.statusIconSquares==nil then db.statusIconSquares=false end
 if db.mana.spiritTapText==nil then db.mana.spiritTapText=true end
 if db.mana.showOnEnemyTarget==nil then db.mana.showOnEnemyTarget=true end
 if db.manaSpiritWidth==nil then db.manaSpiritWidth=4 end
 if db.manaRuleWidth==nil then db.manaRuleWidth=2 end
 if db.manaSpiritColor==nil then db.manaSpiritColor={.65,.45,1} end
 if db.manaRuleColor==nil then db.manaRuleColor={1,.35,.75} end
 if db.healPrediction==nil then db.healPrediction=true end
 if db.healPredictionOpacity==nil then db.healPredictionOpacity=35 end
 if db.castTrailLength==nil then db.castTrailLength=18 end
 if db.segmentAnimation==nil then db.segmentAnimation=true end
 if db.segmentTint==nil then db.segmentTint=true end
 if db.segmentTintStrength==nil then db.segmentTintStrength=28 end
 if not db.cpaGrayTrackV1 then
  db.castBackgroundOpacity=35;db.castEndMarker=false;db.cpaGrayTrackV1=true
 end
 if db.segmentGapPixels==nil then db.segmentGapPixels=2 end
 if db.segmentEndGlimmer==nil then db.segmentEndGlimmer=false end
 if db.segmentThicknessPixels==nil then db.segmentThicknessPixels=1 end
 for _,kind in ipairs(resourceKinds)do if db[kind].abbreviatedOnly==nil then db[kind].abbreviatedOnly=true end end
 if not db.cpaPsvCountV1 then
  db.segmentCount=20;db.parallelSpacing=9;db.health.spacing=9;db.mana.spacing=9
  db.cpaPsvCountV1=true
 end
 if not db.cpaPillGapBalanceV1 then
  if db.segmentGapPixels==3 then db.segmentGapPixels=2 end
  db.cpaPillGapBalanceV1=true
 end
 if not db.cpaBlizzardCastColorsV1 then
  db.castColor={1,.7,0,1};db.castBackgroundOpacity=50;db.cpaBlizzardCastColorsV1=true
 end
 if not db.cpaShieldPolishV1 then
  if db.parallelCurvature==1 then db.parallelCurvature=1.4 end
  for _,kind in ipairs(resourceKinds)do
   local s=db[kind]
   if s.width==24 and s.height==6 then s.width=28;s.height=11.25 end
   if s.textScale==80 and s.fontSize==14 then s.textScale=100 end
   s.outline=3
   if s.textColorMode==1 then
    s.textColorMode=2;s.textInherit=false
    s.textColor=kind=='health'and{.55,1,.65,1}or{.55,.8,1,1}
   end
  end
  db.cpaShieldPolishV1=true
 end
 -- One shared mode; retain every custom picker value for later use.
 if db.statusTextInherit==nil then db.statusTextInherit=true end
 if db.statusTextAuraTint==nil then db.statusTextAuraTint=false end
 for _,kind in ipairs(resourceKinds)do
  db[kind].textColorMode=db.statusTextInherit and 1 or 2
  db[kind].textInherit=not not db.statusTextInherit
 end
end
local retiredLayoutKeys={layoutStyle=true,parallel=true,parallelOpposite=true,moveTogether=true,sharedScale=true,cpaCompactDefaultsV1=true,cpaManaLeftV1=true}
local retiredMeterKeys={x=true,y=true,scale=true,spacing=true,curvature=true,horizontal=true,mirror=true}
local function cleanLayout(s)
 if type(s)~='table'then return end
 for key in pairs(retiredLayoutKeys)do s[key]=nil end
 for _,kind in ipairs(resourceKinds)do if type(s[kind])=='table'then for key in pairs(retiredMeterKeys)do s[kind][key]=nil end end end
end
local selectedInit=Init
Init=function()
 selectedInit();cleanLayout(db)
 local profile=EpochModsStormscionDB and EpochModsStormscionDB.defaultProfile
 if profile then cleanLayout(profile.resources)end
end
HUD.meters=meters
HUD.source='Recovered ResourceHUD.lua (2026-11-17 stage); latest HUD SavedVariables unavailable'
-- Profiles replace settings in place. Rehydrate omitted defaults before the
-- next layout without rebuilding the existing meters or event driver.
function HUD.RebindProfile()db=nil end
HUD.GetSettings=function()Init();return db end
HUD.Get=function(path)
 Init();local p,k=path:match('^([^.]+)%.(.+)$')
 if path=='readoutFormat'then
  local mode=HUD.ReadoutMode(db.health)
  if mode==4 then return 5 end
  if mode==3 or mode==5 then return mode end
  return 2
 end
 if p then return db[p]and db[p][k]end;return SharedValue(path)
end
local pendingApply=false
local applySource=HUD.Apply
local displayRoot,displaySuspended,layoutSuspended
local syncDeathVisibility
local deathRefresh={}
local castEvents={generation=0}
local lastMana,lastSuccess=casterMana()or 0,-100
local function blocksResourceCast()
 local h=HUD.HorizontalTimers
 return h and (h.BlocksResources and h.BlocksResources(2)or h.Replaces(2))
end
local function cancelCastCompletion()
 local task=castEvents.completion
 if not task then return end
 castEvents.completion=nil
 for i=#queue,1,-1 do
  if queue[i]==task then table.remove(queue,i);return end
 end
end
do
 local refreshCast=RefreshCast
 local scheduleCastCompletion=ScheduleCastCompletion
 ScheduleCastCompletion=function()
  cancelCastCompletion()
  -- The source scheduler appends one completion to the shared queue.
  local index=#queue+1
  scheduleCastCompletion()
  castEvents.completion=queue[index]
 end
 RefreshCast=function(forceStop)
  if blocksResourceCast() and (castPending or HUD.CastFX.result)then
   castPending=false;castScheduleSerial=castScheduleSerial+1;HUD.CastFX.expectedEnd=nil
   castEvents.active=nil;castEvents.generation=castEvents.generation+1
   cancelCastCompletion()
   ClearCastFlash()
  end
  refreshCast(forceStop)
 end
end
local function stopRuntime()
 if not runtime.resourceTickInstalled then return end
 runtime.resourceTickInstalled=nil
 runtime.resourceServicePending,runtime.resourceServiceActive=nil,nil
 runtime:SetScript('OnUpdate',nil)
end
local function resetDisplayWork()
 castEvents.active=nil;castEvents.deferred=nil;castEvents.generation=castEvents.generation+1
 castEvents.completion=nil
 castPending=false;castScheduleSerial=castScheduleSerial+1;HUD.CastFX.expectedEnd=nil
 ClearCastFlash();StopTimers();HUD.ClearSegmentAnimations()
 for i=#queue,1,-1 do queue[i]=nil end
 for gate in pairs(activeGates)do activeGates[gate]=nil end
 for _,m in pairs(meters)do
  m.visibilityFade=nil;m.visibilityInitialized=nil;m.spiritTextPulseStarted=nil
  HUD.SetLowSegmentWarning(m,false);HUD.SyncSegmentWarning(m);m.alertAnimation:Stop();m.handle:Hide()
 end
 stopRuntime()
end
function HUD.VisualParent()
 if not displayRoot then displayRoot=CreateFrame('Frame',nil,UIParent);shown(displayRoot,not displaySuspended)end
 return displayRoot
end
function HUD.IsLayoutSuspended()return not not layoutSuspended end
function HUD.IsDisplaySuspended()return not not(displaySuspended or layoutSuspended)end
do
local lifecycle={PLAYER_ENTERING_WORLD=true,PLAYER_DEAD=true,PLAYER_ALIVE=true,PLAYER_UNGHOST=true,
 UNIT_FLAGS=true,UNIT_HEALTH=true}
local targetEvents={UNIT_FACTION=true,UNIT_FLAGS=true,UNIT_HEALTH=true}
local targetRegistered
local function syncResourceEvents()
 local mode=db.enabled and(layoutSuspended and'lifecycle'or'active')or'off'
 local watchTarget=mode=='active' and db.mana.showOnEnemyTarget~=false
 if eventsEnabled==mode and targetRegistered==watchTarget then return end
 local old,oldWatchTarget=eventsEnabled,targetRegistered
 eventsEnabled,targetRegistered=mode,watchTarget
 for _,event in ipairs(resourceEvents)do
  local wanted=mode=='active'or(mode=='lifecycle'and lifecycle[event])
  local registered=old=='active'or(old=='lifecycle'and lifecycle[event])
  local targetChanged=targetEvents[event] and oldWatchTarget~=watchTarget
  if registered and (not wanted or targetChanged)then events:UnregisterEvent(event)end
  if wanted and (not registered or targetChanged)then
   if watchTarget and targetEvents[event]then events:RegisterUnitEvent(event,'player','target')
   elseif event:sub(1,5)=='UNIT_'then events:RegisterUnitEvent(event,'player')
   else events:RegisterEvent(event)end
  end
 end
end
function HUD.ApplySettings(reason)
 syncDeathVisibility()
 if InCombatLockdown()and reason~=deathRefresh then pendingApply=true;runtime:RegisterEvent('PLAYER_REGEN_ENABLED');HUD.status='pending after combat';return false,'Settings will apply after combat.'end
 Init()
 local wasLayoutSuspended=layoutSuspended
 layoutSuspended=db.enabled and db.layoutHidden and not preview and not unlocked
 syncResourceEvents()
 if displayRoot or db.layoutHidden then HUD.VisualParent():SetAlpha(db.layoutHidden and 0 or 1)end
 if layoutSuspended then
  HUD.AuraColors.Configure()
  if not wasLayoutSuspended then
   resetDisplayWork();HUD.ClearHealPrediction()
   if HUD.Shield then HUD.Shield.Suspend()end
   if HUD.Swings then HUD.Swings.Configure()end
   if HUD.ComboPoints then HUD.ComboPoints.Configure()end
  end
  if reason~=deathRefresh then pendingApply=false;runtime:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  HUD.status=displaySuspended and'hidden while dead'or'hidden by layout'
  return true
 end
 HUD.SyncPowerType();HUD.RefreshEnemyTarget();for _,kind in ipairs(resourceKinds)do db[kind].textInherit=db[kind].textColorMode==1 end
 if displaySuspended or not db.enabled then
  HUD.AuraColors.Configure()
  applySource()
  if not db.enabled then
   HUD.TickSpiritText(GetTime())
   resetDisplayWork();HUD.UpdateStatusIcons(true);HUD.UpdateHealPrediction()
  end
  stopRuntime()
  if reason~=deathRefresh then pendingApply=false;runtime:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  HUD.status=db.enabled and'hidden while dead'or'disabled'
  return true
 end
 HUD.ClearSegmentAnimations()
 scanSpiritText()
 HUD.AuraColors.Configure()
 if E.CountSample then E.CountSample('resourceLayouts')end
 applySource()
 if wasLayoutSuspended then
  lastMana,lastSuccess=casterMana()or 0,-100
  local name,_,_,channel=HUD.ReadActiveCast()
  if name then
   castEvents.Begin(channel and'UNIT_SPELLCAST_CHANNEL_START'or'UNIT_SPELLCAST_START',name)
   castPending=true;RefreshCast();ScheduleCastCompletion()
  end
 end
 HUD.AuraColors.Paint(true)
 HUD.UpdateStatusIcons(true)
 HUD.UpdateHealPrediction()
 HUD.TickSpiritText(GetTime())
 for container in pairs(containers)do scanContainer(container)end
 for stroke in pairs(strokes)do DrawRibbonStroke(stroke)end
 if db.enabled then HUD.CastFX.Tick(GetTime())end
 if wakeRuntime then wakeRuntime()end
 if reason~=deathRefresh then pendingApply=false;runtime:UnregisterEvent('PLAYER_REGEN_ENABLED')end
 HUD.status=db.enabled and'active'or'disabled'
 return true
end
end
HUD.Apply=HUD.ApplySettings
HUD.Set=function(path,value,defer)
 Init();local p,k=path:match('^([^.]+)%.(.+)$')
 if retiredLayoutKeys[path]or((p=='health'or p=='mana')and retiredMeterKeys[k])then return false,'Only linked opposite-facing meters are supported.'end
 if p and type(db[p])=='table'then db[p][k]=value else SetShared(path,value)end
 if defer then return true end
 return HUD.ApplySettings()
end
function HUD.Preview(value)
 Init();if InCombatLockdown()and value~=false then return false end
 preview=value==nil and not preview or not not value
 HUD.ApplySettings();return preview
end
function HUD.SetUnlocked(value)
 Init();if InCombatLockdown()and value then return false end
 unlocked=not not value;HUD.ApplySettings()
 if unlocked and E.PaintMover then
  for _,meter in pairs(meters)do if meter.handle then E.PaintMover(meter.handle,nil,'resources')end end
 end
 return unlocked
end
function HUD.IsUnlocked()return not not unlocked end
function HUD.ResetPositions()
 Init();compactLayout()
 for _,kind in ipairs(resourceKinds)do for _,key in ipairs({'reverse','textX','textY'})do db[kind][key]=defaults[key]end end
 return HUD.ApplySettings()
end
local schema={version=3,collapsibleSections=true,sections={}}
local function section(title,id)local v={title=title,id=id,fields={}};schema.sections[#schema.sections+1]=v;return v.fields end
local function field(list,key,label,kind,min,max,step,options)
 local f={key=key,label=label,type=kind,min=min,max=max,step=step,options=options};list[#list+1]=f;return f
end
local list=section('Healing prediction','prediction')
field(list,'healPrediction','Incoming healing on health pills','toggle')
field(list,'healPredictionOpacity','Incoming-heal opacity (%)','range',5,80,5)
list=section('Status text colors','status_text')
field(list,'statusTextInherit','Inherit each segment color','toggle')
local auraTint=field(list,'statusTextAuraTint','Apply spell tints to meter values','toggle')
auraTint.default=false
auraTint.tooltip='Health, power and shield values use their meter color while a configured buff or debuff tint is active. Your normal text colors return when the tint ends.'
for _,kind in ipairs({'health','mana','shield'})do
 local f=field(list,kind..'.textColor',kind:gsub('^%l',string.upper)..' custom text color','color')
 f.visibleWhen={key='statusTextInherit',equals=false}
end
list=section('Layout','layout')
for _,v in ipairs({{'parallelHorizontal','Horizontal pair'},{'segmentAnimation','Smooth resource gains / losses'},{'segmentTint','Tint resource gains / losses'}})do field(list,v[1],v[2],'toggle')end
field(list,'segmentTintStrength','Transition tint strength (%)','range',0,50,2)
field(list,'parallelDirection','Primary curve direction','select',nil,nil,nil,{'Left / above','Right / below'})
for _,v in ipairs({{'parallelCurvature','Both meters curvature',0,4,.05},{'parallelDistance','Distance between meters',4,600,1},
 {'parallelSpacing','Both meters segment spacing',4,24,.5},{'parallelScale','Group scale',.4,2.5,.05},
 {'parallelX','Group X',-2000,2000,1},{'parallelY','Group Y',-1200,1200,1},
 {'segmentCount','Segments per meter',0,32,1},{'segmentGapPixels','Pill gap (screen px)',0,6,1},{'segmentThicknessPixels','Extra pill thickness (px)',0,3,.5}})do field(list,v[1],v[2],'range',v[3],v[4],v[5])end
list=section('Opacity and timer lines','visibility')
for _,v in ipairs({{'oocFade','Fade outside combat'},{'timerLines','Enable timer lines'},
 {'health.renewLine','Renew line'},
 {'health.shieldFade','Dim health while shielded'},{'health.lowHealthOpacity','Full opacity at or below 25% health'}})do field(list,v[1],v[2],'toggle')end
field(list,'oocOpacity','Out-of-combat opacity','range',0,100,5)
list=section('Curved cast line','cast')
for _,v in ipairs({{'castEnabled','Show cast line'},{'castResultFlash','Flash cast result'},{'castSpark','Show moving spark'}})do field(list,v[1],v[2],'toggle')end
field(list,'castLocation','Attach to','select',nil,nil,nil,{'Health','Mana'})
field(list,'castSide','Cast line side','select',nil,nil,nil,{'Inside','Outside'})
field(list,'castColor','Cast color / opacity','color')
for _,v in ipairs({{'castWidth','Cast width',3,20,.5},
 {'castBackgroundOpacity','Gray backdrop opacity',0,100,5}})do field(list,v[1],v[2],'range',v[3],v[4],v[5])end
for _,kind in ipairs(resourceKinds)do
 local prefix=kind..'.';list=section(kind=='health'and'Health meter'or'Mana meter',kind)
 if kind=='mana'then field(list,'manaTimerSide','Timer lines side','select',nil,nil,nil,{'Inside','Outside'})end
 for _,v in ipairs({{'enabled','Enable meter'},{'reverse','Reverse fill direction'},
  {'textEnabled','Show readout'},{'abbreviatedOnly','Abbreviated value only'},{'lowAlert','Low-resource warning'},{'lowFlash','Flash warning text and segments'}})do field(list,prefix..v[1],v[2],'toggle')end
 local visibility=field(list,prefix..'visibility','Visibility','select',nil,nil,nil,kind=='health'and{'Always','In combat','In combat or below full'}or{'Always','In combat','In combat or below full','Hide full / fade idle'})
 if kind=='mana'then visibility.tooltip='Hide full / fade idle hides the bar at full power and fades it outside combat while below full.'end
 field(list,prefix..'style','Segment style','select',nil,nil,nil,styles)
 for _,v in ipairs({{'color','Fill color / opacity'},{'background','Empty color / opacity'},{'lowColor','Warning color / opacity'}})do field(list,prefix..v[1],v[2],'color')end
 for _,v in ipairs({{'width','Segment width',8,60,1},
  {'height','Segment height',3,24,.25},
  {'fontSize','Font size',8,40,1},{'textScale','Text scale percent',40,200,5},{'textX','Text X',-300,300,1},
  {'textY','Text Y',-300,300,1},{'flashMinimum','Flash minimum opacity',40,95,5}})do field(list,prefix..v[1],v[2],'range',v[3],v[4],v[5])end
 field(list,prefix..'textMode','Readout','select',nil,nil,nil,{'Hidden','Current value','Percentage','Value + percentage','Abbreviated value above percent'})
 field(list,prefix..'outline','Outline','select',nil,nil,nil,{'None','Outline','Thick outline'})
end
list=section('Mana: Five-second rule','five_second_rule')
field(list,'mana.fiveSecondLine','Show five-second-rule line','toggle')
field(list,'manaRuleWidth','Line width','range',1,20,.5)
field(list,'manaRuleColor','Line color','color')
field(list,'manaRuleOpacity','Line opacity (%)','range',0,100,5)
list=section('Mana: Spirit Tap','spirit_tap')
field(list,'mana.spiritTapLine','Show Spirit Tap line','toggle')
field(list,'manaSpiritWidth','Line width','range',1,20,.5)
field(list,'manaSpiritColor','Line color','color')
field(list,'manaSpiritOpacity','Line opacity (%)','range',0,100,5)
field(list,'mana.spiritTapText','Pink-magenta readout / mana-tick pulse','toggle')
-- Keep only active controls for the linked opposite-facing pair.
for _,s in ipairs(schema.sections)do for _,f in ipairs(s.fields)do
 local kind,key=f.key:match('^(health)%.(.+)$')
 if not kind then kind,key=f.key:match('^(mana)%.(.+)$')end
 if key=='textMode'then f.visibleWhen={key=kind..'.abbreviatedOnly',equals=false}end
end end
schema.actions={{label='Preview',method='Preview'},{label='Unlock meters',method='SetUnlocked'},
 {label='Swap health / mana',method='SwapSides'},{label='Reset layout',method='ResetPositions'}}
-- Layout is the first expandable section, after the always-visible actions.
for i,v in ipairs(schema.sections)do if v.id=='layout'then table.remove(schema.sections,i);table.insert(schema.sections,1,v);break end end
schema.note='Linked opposite-facing meters. Shared controls move, scale and curve both meters; appearance and timers remain individually configurable.'
E.CPA.schemas.resources=schema;HUD.schema=schema
local elapsed=0
local function tick(_,dt,manual)
 if HUD.IsDisplaySuspended()or not db or not db.enabled then stopRuntime();return end
 local now
 local continuous,predictionTicked=false,false
 if HUD.ContinuousSegmentsMoving()then
  now=GetTime()
  continuous=HUD.TickContinuousSegments(now)
  if meters.health.continuous then
   predictionTicked=true
   continuous=HUD.TickHealPrediction(now)or continuous
  end
 end
 if not (manual or runtime.resourceServicePending or runtime.resourceServiceActive)then
  if not continuous then stopRuntime()end
  return
 end
 -- Cast motion/result effects follow every rendered frame; idle work sleeps.
 local casting=castPending or HUD.CastFX.result or(HUD.TimerLanes and HUD.TimerLanes.swingAnimating)
 for _,m in pairs(meters)do if m.cast.active then casting=true;break end end
 local cadence=casting and 0 or((next(HUD.segmentAnimations)or HUD.AuraColors.Animating()or(HUD.MergedShield and HUD.MergedShield.animating)or(meters.health and meters.health.visibilityFade)or(meters.mana and meters.mana.visibilityFade)or(meters.mana and meters.mana.spiritTextPulseStarted))and .016 or .03)
 elapsed=elapsed+dt;if elapsed<cadence then return end;elapsed=0
 now=now or GetTime()
 runtime.resourceServicePending=nil
 for n=#queue,1,-1 do local task=queue[n];if task and task[1]<=now then table.remove(queue,n);task[2]()end end
 if not castPending then cancelCastCompletion()end
 local alive=#queue>0
 if db and db.enabled then
  for gate in pairs(activeGates)do
   local d=gate.resourceDuration
   if d and gate:IsShown()then
    local progress=math.max(0,math.min(1,(now-d.start)/math.max(.00001,d.length)))
    gate:SetValue(gate.resourceDirection==1 and 1-progress or progress)
    if progress>=1 then activeGates[gate]=nil else alive=true end
   else activeGates[gate]=nil end
  end
  for frame,pulse in pairs(pulses)do
   if E.ReducedMotion and E.ReducedMotion()then pulse:Stop();frame:SetAlpha(1)
   elseif frame:IsVisible()and frame:GetParent():GetAlpha()>0 then
    local t=((now-pulse.started)/1.05)%2;if t>1 then t=2-t end
    t=t*t*(3-2*t);frame:SetAlpha(1-(1-pulse.minimum)*t);alive=true
   end
  end
  -- SetValue crops its ribbons synchronously; layout changes redraw in Layout.
 end
 if db and HUD.CastFX.Tick(now)then alive=true end
 if db and HUD.TickVisibility(now)then alive=true end
 if db and HUD.AuraColors.Tick(now)then alive=true end
 if db and HUD.TickSegments(now)then alive=true end
 if db and HUD.TickLowSegmentWarnings(now)then alive=true end
 if db and not predictionTicked and HUD.TickHealPrediction(now)then alive=true end
 if HUD.MergedShield and HUD.MergedShield.Tick(now)then alive=true end
 if db and HUD.TickSpiritText(now)then alive=true end
 if HUD.TimerLanes and HUD.TimerLanes.Tick(now)then alive=true end
 if HUD.Shield and HUD.Shield.TickWarning and HUD.Shield.TickWarning(now)then alive=true end
 runtime.resourceServiceActive=alive
 if not (alive or continuous or runtime.resourceServicePending)then stopRuntime()end
end
wakeRuntime=function(continuousOnly)
 if HUD.IsDisplaySuspended()or not db or not db.enabled then return end
 if not continuousOnly then runtime.resourceServicePending=true end
 if runtime.resourceTickInstalled then return end
 elapsed=0
 runtime.resourceTickInstalled=true
 runtime:SetScript('OnUpdate',tick)
end
HUD.Tick=function(dt)tick(runtime,dt or .03,true)end
runtime:SetScript('OnEvent',function()if pendingApply then HUD.ApplySettings()end end)
events=CreateFrame('Frame');HUD.events=events
events:RegisterEvent('PLAYER_LOGIN')
function castEvents.Running()
 for index=1,2 do
  local api=index==1 and nativeUnitCastingInfo or nativeUnitChannelInfo
  if api then
   local name,_,_,_,_,ending=api('player')
   if name and (not ending or ending/1000>GetTime())then return true end
  end
 end
 return false
end
function castEvents.Begin(event,spellName,lineID)
 castEvents.generation=castEvents.generation+1
 local nativeName,_,_,_,_,_,_,nativeID
 if event=='UNIT_SPELLCAST_START'and nativeUnitCastingInfo then
  nativeName,_,_,_,_,_,_,nativeID=nativeUnitCastingInfo('player')
 end
 castEvents.active={name=spellName or nativeName,id=lineID and lineID~=0 and lineID or nativeID,
  channel=event=='UNIT_SPELLCAST_CHANNEL_START'}
end
function castEvents.Accept(event,unit,spellName,rank,lineID)
 local terminal=event=='UNIT_SPELLCAST_FAILED'or event=='UNIT_SPELLCAST_INTERRUPTED'
  or event=='UNIT_SPELLCAST_STOP'or event=='UNIT_SPELLCAST_CHANNEL_STOP'
 if not terminal then return true end
 local active=castEvents.active
 if active then
  if event=='UNIT_SPELLCAST_STOP'and active.channel then return false end
  if event=='UNIT_SPELLCAST_CHANNEL_STOP'and not active.channel then return false end
  if lineID and lineID~=0 and active.id and active.id~=0 then
   if lineID~=active.id then return false end
  elseif spellName and active.name and spellName~=active.name then return false end
 end
 if not castEvents.Running()then return true end
 -- A rejected cast attempt must not end the cast already on screen. Some
 -- clients clear casting info just after a genuine terminal event, so confirm
 -- that transition once on the next tick. A new cast invalidates this callback.
 local generation=castEvents.generation
 if castEvents.deferred~=generation then
  castEvents.deferred=generation
  after(.04,function()
   if castEvents.deferred==generation then castEvents.deferred=nil end
   if generation~=castEvents.generation or not castPending or castEvents.Running()then return end
   HUD.HandleEvent(event,unit,spellName,rank,lineID)
  end)
 end
 return false
end
syncDeathVisibility=function()
 local dead=UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')
 local suppress=not preview and not not dead
 if suppress==not not displaySuspended then return false end
 displaySuspended=suppress
 if displayRoot then shown(displayRoot,not suppress)end
 lastMana,lastSuccess=casterMana()or 0,-100
 if suppress then
  unlocked=false
  resetDisplayWork()
  if HUD.Shield then HUD.Shield.Suspend()end
  if HUD.Swings then HUD.Swings.Configure()end
  if HUD.ComboPoints then HUD.ComboPoints.Configure()end
 end
 return true
end
local function eventHandler(_,event,unit,spellName,rank,lineID,spellID)
 if event=='PLAYER_LOGIN'then events:UnregisterEvent(event);lastMana=casterMana()or 0;HUD.ApplySettings();return end
 if not db or not db.enabled then return end
 if event=='PLAYER_DEAD'or event=='PLAYER_ALIVE'or event=='PLAYER_UNGHOST'or event=='PLAYER_ENTERING_WORLD'
  or(unit=='player'and(event=='UNIT_FLAGS'or event=='UNIT_HEALTH'))then
  if syncDeathVisibility()then
   if displaySuspended then HUD.status='hidden while dead'
   else HUD.ApplySettings(deathRefresh)end
   return
  end
 end
 if HUD.IsDisplaySuspended()then return end
 if event=='PLAYER_REGEN_ENABLED'and HUD.Shield and HUD.Shield.pendingLoad then HUD.Shield.Apply()end
 if (event=='PLAYER_REGEN_ENABLED'or event=='PLAYER_REGEN_DISABLED')and HUD.TimerLanes and HUD.TimerLanes.enabled and HUD.TimerLanes.SyncPowerTickers then
  HUD.TimerLanes.SyncPowerTickers(true)
 end
 if unit=='target'and(event=='UNIT_FACTION'or event=='UNIT_FLAGS'or event=='UNIT_HEALTH')then
  if event~='UNIT_HEALTH'or(HUD.enemyTarget and UnitIsDeadOrGhost and UnitIsDeadOrGhost('target'))then
   if HUD.RefreshEnemyTarget()then Update('mana');wakeRuntime()end
  end
  return
 end
 if event:sub(1,5)=='UNIT_'and unit~='player'then return end
 if event=='PLAYER_TARGET_CHANGED'or event=='PLAYER_ENTERING_WORLD'then HUD.RefreshEnemyTarget()end
 local powerEvent=event=='UNIT_DISPLAYPOWER'or event=='UPDATE_SHAPESHIFT_FORM'or event=='PLAYER_ENTERING_WORLD'
 local powerChanged
 if powerEvent or event=='UNIT_AURA'and HUD.AuraColors.WatchesPower()then powerChanged=HUD.SyncPowerType()end
 if powerEvent or powerChanged then
  if powerChanged and powerEvent then HUD.AuraColors.EndScan(true)end
  HUD.ApplyPowerColor()
  if E.RefreshResourceEditor and E.configWindow and E.configWindow:IsShown()then E.RefreshResourceEditor()end
 end
 if event:sub(1,15)=='UNIT_SPELLCAST_' and blocksResourceCast()then
  if event=='UNIT_SPELLCAST_SUCCEEDED'then lastSuccess=GetTime();StartFiveSecond(spellName,rank,spellID)end
  return
 end
 if event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_CHANNEL_START'then castEvents.Begin(event,spellName,lineID)end
 if not castEvents.Accept(event,unit,spellName,rank,lineID)then return end
 HUD.CastFX.HandleEvent(event)
 if event=='UNIT_SPELLCAST_SUCCEEDED'then
  lastSuccess=GetTime();StartFiveSecond(spellName,rank,spellID)
  if not(nativeUnitChannelInfo and nativeUnitChannelInfo('player'))then
   FlashCastResult(false)
   castPending=false;castScheduleSerial=castScheduleSerial+1
  end
  RefreshCast()
 elseif event=='UNIT_SPELLCAST_INTERRUPTED'then
  FlashCastResult(true);castPending=false;castScheduleSerial=castScheduleSerial+1;RefreshCast()
 elseif event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_CHANNEL_START'then
  castPending=true;ClearCastFlash();RefreshCast();ScheduleCastCompletion()
 elseif event=='UNIT_SPELLCAST_FAILED'then
  FlashCastResult(true)
  castPending=false;castScheduleSerial=castScheduleSerial+1;RefreshCast()
 elseif event=='UNIT_SPELLCAST_DELAYED'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'then RefreshCast();ScheduleCastCompletion()
 elseif event:sub(1,15)=='UNIT_SPELLCAST_'then RefreshCast()
 elseif event=='UNIT_AURA'then
  if not (HUD.TimerLanes and HUD.TimerLanes.RefreshAuras())then
   if E.CountSample and E.ConditionalColors.HasRules()then E.CountSample('resourceAuraScans')end
   HUD.AuraColors.Scan()
  end
  HUD.UpdateStatusIcons(true)
  scanSpiritText()
  for c in pairs(containers)do scanContainer(c)end
  Update('health');Update('mana')
 elseif event=='UNIT_HEALTH'or event=='UNIT_MAXHEALTH'then
  if not db.health.enabled then return end
  Update('health');HUD.UpdateHealPrediction(true)
 else
  if event=='UNIT_MANA'then
   local value=casterMana()or 0
   if value<lastMana and GetTime()-lastSuccess<.3 then StartFiveSecond(false)end
   if selectedPowerType==0 then HUD.SpiritManaTick(value,lastMana)end
   lastMana=value
  end
  if event=='PLAYER_REGEN_DISABLED'and unlocked then
   unlocked=false
   if db.layoutHidden then HUD.ApplySettings(deathRefresh)else applySource()end
  else Update('health');Update('mana');if event=='PLAYER_ENTERING_WORLD'then
   HUD.UpdateHealPrediction();RefreshCast();if HUD.TimerLanes then HUD.TimerLanes.RefreshAuras()end
  end end
 end
 wakeRuntime()
end
events:SetScript('OnEvent',eventHandler)
HUD.HandleEvent=function(...)eventHandler(events,...)end
if E.CPA.RegisterModule then E.CPA.RegisterModule('resources',HUD,schema)end

-- Narrow rendering/timing bridge for configurable lanes; no global API hooks.
function HUD.ReadActiveCast()
 for i=1,2 do
  local api=nativeUnitCastingInfo
  if i==2 then api=nativeUnitChannelInfo end
  if api then
   local name,rank,_,icon,starts,ends=api('player')
   if name and type(starts)=='number'and type(ends)=='number'and ends>starts then
    return name,starts/1000,ends/1000,i==2,type(rank)=='string'and rank:match('%d+')or nil,icon
   end
  end
 end
end
HUD.LaneAPI={Create=RibbonGate,Layout=LayoutRibbon,Draw=DrawRibbonStroke,
 CastRunning=function()
  local fx=HUD.CastFX
  -- The native countdown can end a frame before the result event arrives.
  return fx.result~=nil or castEvents.Running()or(castPending and fx.expectedEnd and GetTime()<=fx.expectedEnd+.08)
 end,
 EdgePoint=ribbonEdgePoint,
 CrossSection=ribbonCrossSection,
 Band=drawRibbonBand,
 SparkPoint=ribbonSparkPoint,
 DrawSlice=drawSegmentSlice,UpdateHealth=function()Update('health')end,
 LayoutCast=function(m)LayoutCast(m)end,
 Wake=function()wakeRuntime()end,FiveSecondExpiry=function()return fiveSecondExpires end,
 RefreshCast=function()RefreshCast()end,Preview=function()return preview or unlocked end}
local legacyRefreshTimers=RefreshTimers
RefreshTimers=function(m)
 if not laneMode then return legacyRefreshTimers(m)end
 for _,timer in pairs(m.timers)do
  if timer.preview then timer.preview.gate:Hide()end
  if timer.live then timer.live.gate:Hide();activeGates[timer.live.gate]=nil end
  if timer.button then timer.button:Hide()end
 end
end
HUD.LaneAPI.Enable=function(wanted)
 laneMode=not not wanted
 if laneMode then events:SetScript('OnUpdate',nil)end
 for _,m in pairs(meters)do
  if not laneMode then for _,timer in pairs(m.timers)do timer.boundEnabled=nil end end
  RefreshTimers(m)
 end
end

;(function()
do
local E=EpochModsStormscion
local S,C=E.ConditionalColors,E.CPA
local id=S.id
local defaultTint={1,.3,.85}
local choices={
 {'Health',1,1}, {'Any power',2,1}, {'Mana',2,2}, {'Rage',2,3}, {'Focus',2,4},
 {'Energy',2,5}, {'Runic power',2,6}, {'Cast bar',3,1}, {'Shield',4,1},
}
local choiceNames={}
for i,choice in ipairs(choices)do choiceNames[i]=choice[1]end
local function ruleIndex(cfg,key)
 for i,value in ipairs(cfg.order)do if value==key then return i end end
end
local function tintChoice(rule)
 for i,choice in ipairs(choices)do
  if rule.bar==choice[2]and(rule.bar~=2 or (rule.power or 1)==choice[3])then return i end
 end
 return 1
end
S.TintChoices=choiceNames
S.TintChoice=tintChoice
function S.SetTintChoice(rule,value)
 local choice=choices[value]
 if not choice then return false end
 rule.bar,rule.power=choice[2],choice[3]
 return true
end
function S.OpenConfig()
 E.OpenConfig()
 return E.SelectConfigSection('auraTrackers','tracker_colors')
end
function S.AddRuleForSpell(spell,filter,tint)
 local cfg=S.Settings()
 if #cfg.order>=S.maxRules then return false,'Remove a rule to add another.'end
 local i=1
 while cfg.rules['user'..i]do i=i+1 end
 local key='user'..i
 local rule={enabled=true,spell=tostring(spell),bar=1,filter=filter or 1,
  power=1,strength=100,color=C.Copy(defaultTint)}
 if tint then S.SetTintChoice(rule,tint)end
 cfg.rules[key]=rule
 cfg.order[#cfg.order+1]=key
 return true,key,rule
end
function S.MoveRule(key,delta)
 local cfg=S.Settings()
 local index=ruleIndex(cfg,key)
 local nextIndex=index and index+delta
 if not nextIndex or not cfg.order[nextIndex]then return end
 cfg.order[index],cfg.order[nextIndex]=cfg.order[nextIndex],cfg.order[index]
 S.ApplySettings()
end
function S.RemoveRule(key)
 local cfg=S.Settings()
 local index=ruleIndex(cfg,key)
 if not index then return end
 cfg.rules[table.remove(cfg.order,index)]=nil
 S.ApplySettings()
end
local debuffs={
 {key='debuff.enabled',label='Tint health by debuff type',type='toggle',default=false,
  tooltip='Blends onto health after an aura rule. Magic, Curse, Disease and Poison apply in that order.'},
 {key='debuff.strength',label='Tint strength (%)',type='range',min=0,max=100,step=1,default=25},
}
for _,entry in ipairs(S.debuffs)do
 debuffs[#debuffs+1]={key='debuff.'..entry[1],label=entry[1]..' tint',type='color',default=entry[2],rgbOnly=true}
end
for i=2,#debuffs do debuffs[i].visibleWhen={key='debuff.enabled',equals=true}end
local colors={id='tracker_colors',title='Global: Bar colors',fields={
   {key='enabled',label='Enable bar colors',type='toggle',default=true,
    tooltip='Enables spell tints, debuff type colors, and target health colors.'},
   {type='separator',label='Target health'},
   {key='targetHealth.enabled',label='Color targets below 20% health',type='toggle',default=true,
    tooltip='Tints the health bar on the target frame and the selected enemy’s nameplate.'},
   {key='targetHealth.color',label='Below 20% health color',type='color',rgbOnly=true,default=S.targetHealthDefault,
    visibleWhen={key='targetHealth.enabled',notEquals=false}},
   {type='separator',label='Debuff type colors'},
}}
for _,field in ipairs(debuffs)do colors.fields[#colors.fields+1]=field end
for _,field in ipairs(colors.fields)do field.module=id end
local trackers=C.schemas.auraTrackers
if trackers then trackers.sections[#trackers.sections+1]=colors end
S.OpenTargetHealth=S.OpenConfig
if C.RegisterModule then C.RegisterModule(id,S)end
if E.Profiles then E.Profiles.RegisterDefaults(id,{enabled=true})end
end

end)()

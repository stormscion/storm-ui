-- A visual-only cast overlay. The swipe yields to the spark on matching buttons.
do
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local driver
local enabled,dirty,rematch,horizontal
local active,overlays={},{}
local castName,castStart,castEnd,channel,fadeAt,opacity,stopped
local school,playerGUID
local WHITE=[[Interface\Buttons\WHITE8X8]]
local GLOW=[[Interface\CastingBar\UI-CastingBar-Spark]]
local castColor={1,.73,.22,.39}
local channelColor={.25,.73,1,.38}
local schools={[1]={.8,.65,.4},[2]={1,.85,.25},[4]={1,.35,.1},[8]={.3,1,.3},
 [16]={.3,.8,1},[32]={.65,.35,1},[64]={1,.5,.9}}
local logStarts,logSuccess={},{}
local fadeIn,fadeOut=.09,.15
local bars={'ActionButton','BonusActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton','MultiBarRightButton','MultiBarLeftButton','VehicleMenuBarActionButton'}
local events={'UNIT_SPELLCAST_START','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_FAILED',
 'UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_CHANNEL_STOP',
 'ACTIONBAR_PAGE_CHANGED','UPDATE_BONUS_ACTIONBAR','UPDATE_STEALTH','ACTIONBAR_SLOT_CHANGED','PLAYER_ENTERING_WORLD',
 'COMBAT_LOG_EVENT_UNFILTERED'}
local buttonEvents={ACTIONBAR_PAGE_CHANGED=true,UPDATE_BONUS_ACTIONBAR=true,UPDATE_STEALTH=true,ACTIONBAR_SLOT_CHANGED=true,PLAYER_ENTERING_WORLD=true}
local function setSwipe(o,suppressed)
 local cd=o.cooldown
 if not cd then return end
 local cooldowns=E.Cooldowns
 if suppressed then
  if o.swipeMode then return end
  if cooldowns and cooldowns.SetActionSwipeSuppressed and cooldowns.SetActionSwipeSuppressed(cd,true)then
   o.swipeMode='managed'
  elseif cd.SetDrawSwipe and cd.GetDrawSwipe then
   o.swipeMode='draw';o.swipeBefore=cd:GetDrawSwipe();cd:SetDrawSwipe(false)
  else
   local proxy=cd._Swipe
   o.swipeTarget=proxy and proxy.Parent==cd and proxy or cd
   o.swipeMode='alpha';o.swipeBefore=o.swipeTarget:GetAlpha();o.swipeTarget:SetAlpha(0)
  end
 elseif o.swipeMode then
  if o.swipeMode=='managed'then cooldowns.SetActionSwipeSuppressed(cd,false)
  elseif o.swipeMode=='draw'then cd:SetDrawSwipe(o.swipeBefore)
  elseif o.swipeTarget:GetAlpha()==0 then o.swipeTarget:SetAlpha(o.swipeBefore)end
  o.swipeMode,o.swipeTarget,o.swipeBefore=nil,nil,nil
 end
end
local function release()
 for i=1,#active do
  local o=active[i];setSwipe(o,false);o.frame:Hide();active[i]=nil
 end
end
local function makeOverlay(f,cooldown)
 local back=f:CreateTexture(nil,'BACKGROUND');back:SetAllPoints(f);back:SetTexture(WHITE)
 local fill=f:CreateTexture(nil,'ARTWORK');fill:SetTexture(WHITE)
 local glow=f:CreateTexture(nil,'OVERLAY');glow:SetTexture(GLOW);glow:SetBlendMode('ADD')
 local spark=f:CreateTexture(nil,'OVERLAY');spark:SetTexture(GLOW);spark:SetBlendMode('ADD')
 return {frame=f,back=back,fill=fill,glow={texture=glow},spark={texture=spark},cooldown=cooldown}
end
local function overlay(button)
 local o=overlays[button]
 if o then return o end
 local name=button:GetName()
 local f=CreateFrame('Frame',nil,button);f:SetAllPoints(_G[name..'Icon']or button)
 f:SetFrameLevel(button:GetFrameLevel()+2)
 o=makeOverlay(f,button.cooldown or button.Cooldown or _G[name..'Cooldown'])
 overlays[button]=o;f:Hide()
 return o
end
local function matches(button,name)
 local slot=button.action or (ActionButton_CalculateAction and ActionButton_CalculateAction(button))
 if not slot or slot<1 then return false end
 local kind,id,_,spell=GetActionInfo(slot)
 if not id then return false end
 local action
 if kind=='spell'then action=GetSpellInfo(spell or id)
 elseif kind=='macro'and GetMacroSpell then action=GetMacroSpell(id)end
 if type(action)=='number'then action=GetSpellInfo(action)end
 return action==name
end
local function schoolColor()
 local entry=channel and logSuccess or logStarts
 if entry.name==castName and math.abs(entry.time-castStart)<.8 then school=entry.mask end
 if schools[school]then return unpack(schools[school])end
 if school and school>1 then
  local bit,r,g,b,n=1,0,0,0,0
  while bit<=64 do
   if math.floor(school/bit)%2==1 then
    local rgb=schools[bit];r,g,b,n=r+rgb[1],g+rgb[2],b+rgb[3],n+1
   end
   bit=bit*2
  end
  if n>0 then return r/n,g/n,b/n end
 end
 return unpack(channel and channelColor or castColor)
end
local function tint(o,r,g,b)
 o.back:SetVertexColor(r,g,b,.14)
 o.fill:SetVertexColor(r,g,b,.42)
 o.glow.texture:SetVertexColor(r,g,b,.44)
 o.spark.texture:SetVertexColor(r*.57+.43,g*.57+.43,b*.57+.43,.98)
end
local function refresh()
 dirty=false
 local name,_,_,_,start,finish=UnitCastingInfo('player')
 local isChannel=not name
 if isChannel then name,_,_,_,start,finish=UnitChannelInfo('player')end
 if not(name and start and finish and finish>start)then return false end
 start,finish=start/1000,finish/1000
 local newCast=name~=castName or start~=castStart or isChannel~=channel
 if not newCast and (stopped or fadeAt)then return false end
 if newCast then school,fadeAt,opacity,stopped=nil,nil,0,nil end
 castName,castStart,castEnd,channel=name,start,finish,isChannel
 if not newCast and not rematch then return true end
 rematch=false
 release()
 local r,g,b=schoolColor()
 local function add(button)
  if button and button:IsVisible() and button:GetAlpha()>0 and matches(button,name)then
   local o=overlay(button);tint(o,r,g,b);active[#active+1]=o
  end
 end
 for _,prefix in ipairs(bars)do
  for i=1,12 do add(_G[prefix..i])end
 end
 if I.ActionPages then for _,button in ipairs(I.ActionPages.buttons)do add(button)end end
 return true
end
local function sparkBounds(position,length,thickness)
 local start=position-thickness/2
 local finish=start+thickness
 if start>=0 and finish<=length then return position,thickness,0,1 end
 local first,last=math.max(0,start),math.min(length,finish)
 return (first+last)/2,last-first,start<0 and -start/thickness or 0,finish>length and (length-start)/thickness or 1
end
local function paintSpark(region,f,edge,width,height,size,horizontal)
 local texture=region.texture
 local length=horizontal and width or height
 local center,span,first,last=sparkBounds(edge*length,length,size)
 local w,h=horizontal and span or width,horizontal and height or span
 if region.width~=w or region.height~=h then
  texture:SetSize(w,h);region.width,region.height=w,h
 end
 local turned=region.horizontal~=horizontal
 if turned or region.first~=first or region.last~=last then
  if horizontal then texture:SetTexCoord(first,last,0,1)
  else texture:SetTexCoord(last,0,first,0,last,1,first,1)end
  region.first,region.last=first,last
 end
 if turned or region.center~=center then
  texture:ClearAllPoints()
  if horizontal then texture:SetPoint('CENTER',f,'LEFT',center,0)
  else texture:SetPoint('CENTER',f,'BOTTOM',0,center)end
  region.center,region.horizontal=center,horizontal
 end
end
local function setAlpha(o,value)
 if o.alpha~=value then o.frame:SetAlpha(value);o.alpha=value end
end
local function paint(o,p,alpha,horizontal,channel)
 local f,fill=o.frame,o.fill
 local width,height=f:GetWidth(),f:GetHeight()
 if width<=0 or height<=0 then return end
 local origin=horizontal and (channel and 'TOPRIGHT'or'TOPLEFT') or (channel and'TOPLEFT'or'BOTTOMLEFT')
 if o.origin~=origin then
  fill:ClearAllPoints();fill:SetPoint(origin,f,origin);o.origin=origin
 end
 local w,h=horizontal and math.max(.01,width*p)or width,horizontal and height or math.max(.01,height*p)
 if o.width~=w or o.height~=h then
  fill:SetSize(w,h);o.width,o.height=w,h
 end
 local edge=channel and 1-p or p
 paintSpark(o.glow,f,edge,width,height,13,horizontal)
 paintSpark(o.spark,f,edge,width,height,horizontal and 9 or 8,horizontal)
 setAlpha(o,alpha)
 if alpha>0 and not o.swipeMode then setSwipe(o,true)end
 if not f:IsShown()then f:Show()end
end
local function ease(p)
 p=math.max(0,math.min(1,p))
 return p*p*(3-2*p)
end
local function tick(self)
 local now=GetTime()
 if dirty and not refresh()and #active>0 then fadeAt=fadeAt or now end
 if #active==0 then self:SetScript('OnUpdate',nil);return end
 if not fadeAt then
  opacity=ease((now-castStart)/fadeIn)
  local fraction=math.max(0,math.min(1,(now-castStart)/(castEnd-castStart)))
  for i=1,#active do paint(active[i],fraction,opacity,horizontal,channel)end
  if now>=castEnd then fadeAt=now end
  return
 end
 local alpha=opacity*(1-ease((now-fadeAt)/fadeOut))
 if alpha<=0 then release();self:SetScript('OnUpdate',nil);return end
 for i=1,#active do setAlpha(active[i],alpha)end
end
function I.ShowActionCastSample(view,x,y,size,gap,horizontal,phase)
 local f=view.actionCastSample
 if not f then
  f=CreateFrame('Frame',nil,view);view.actionCastSample=f
  f:SetFrameLevel(view:GetFrameLevel()+1);f:EnableMouse(false)
  f.examples={}
  for i=1,2 do
   local cell=CreateFrame('Frame',nil,f);cell:EnableMouse(false)
   local example=makeOverlay(cell);f.examples[i]=example
   tint(example,unpack(schools[i==1 and 4 or 16]))
  end
 end
 f:ClearAllPoints();f:SetPoint('TOPLEFT',view,'TOPLEFT',x,-y);f:SetSize(2*size+gap,size)
 f.horizontal=horizontal
 local progress=math.min(1,phase/1.9)
 local alpha=ease(phase/.16)*(1-ease((phase-1.85)/.33))
 for i,example in ipairs(f.examples)do
  local cell=example.frame
  cell:SetSize(size,size);cell:SetPoint('TOPLEFT',f,'TOPLEFT',(i-1)*(size+gap),0)
  paint(example,progress,alpha,horizontal,i==2)
 end
 f:Show()
end
local function log(_,event,third,...)
 local entry=event=='SPELL_CAST_START'and logStarts or event=='SPELL_CAST_SUCCESS'and logSuccess
 if not entry then return end
 local source,name,mask
 if type(third)=='boolean'then
  source=select(1,...)
  if source~=playerGUID then return end
  name,mask=select(10,...)
 else
  if third~=playerGUID then return end
  name,mask=select(7,...)
 end
 if not playerGUID or not name or type(mask)~='number'then return end
 entry.name,entry.mask,entry.time=name,mask,GetTime()
 if castName==name and #active>0 and not fadeAt
  and (channel and entry==logSuccess or not channel and entry==logStarts)then
  local r,g,b=schoolColor()
  for i=1,#active do tint(active[i],r,g,b)end
 end
end
local terminal={UNIT_SPELLCAST_STOP=true,UNIT_SPELLCAST_FAILED=true,UNIT_SPELLCAST_INTERRUPTED=true,UNIT_SPELLCAST_CHANNEL_STOP=true}
local function change(self,event,unit,name,...)
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then
  if unit==nil and CombatLogGetCurrentEventInfo then log(CombatLogGetCurrentEventInfo())
  else log(unit,name,...)end
  return
 end
 if event=='PLAYER_ENTERING_WORLD'then playerGUID=UnitGUID('player')end
 if event:find('^UNIT_')and unit~='player'then return end
 if terminal[event]and (name==nil or name==castName)then stopped=true end
 if buttonEvents[event]then rematch=true end
 dirty=true;self:SetScript('OnUpdate',tick)
end
local function apply()
 local wanted=E.ModuleEnabled('actionBars')and C.Get('interface','actionCast.enabled',false)==true
 horizontal=C.Get('interface','actionCast.direction',1)==2
 if enabled==wanted then return end
 enabled=wanted
 if enabled then
  playerGUID=UnitGUID('player')
  if not driver then driver=CreateFrame('Frame');driver:SetScript('OnEvent',change)end
  for _,event in ipairs(events)do driver:RegisterEvent(event)end
  change(driver,'ACTIONBAR_PAGE_CHANGED')
 elseif driver then
  for _,event in ipairs(events)do driver:UnregisterEvent(event)end
  driver:SetScript('OnUpdate',nil);release()
  castName,castStart,fadeAt,stopped=nil,nil,nil,nil
  logStarts.name,logSuccess.name=nil,nil
 end
end
if I.RegisterSurfaceApply then I.RegisterSurfaceApply('actionBars',apply)
else
 local earlier=I.ApplySettings
 I.ApplySettings=function(...)earlier(...);apply()end
end
local login=CreateFrame('Frame');login:RegisterEvent('PLAYER_LOGIN')
login:SetScript('OnEvent',function(self)self:UnregisterEvent('PLAYER_LOGIN');apply()end)
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='action_cast',title='Action button cast effects',fields={
 {key='actionCast.enabled',type='toggle',label='Animate the casting spell icon',default=false},
 {key='actionCast.direction',type='select',label='Fill direction',default=1,options={'Bottom to top','Left to right'},
  visibleWhen={key='actionCast.enabled',equals=true},tooltip='Channels fill in the opposite direction.'},
}}
end

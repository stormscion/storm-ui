-- Compact, opt-in experience and reputation displays.
do
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local frame,handle,bar,restBand,readout,readoutHandle,driver
local native,stockParts
local reputationBar,nativeReputation,nativeReputationState
local nativeLevel,placedInCircle,placedName,placedNameOffset
local levelEffect
local paintedProgress,progressTween
local useCircle,xpAvailable
local editingXP,movingXP,anchorX,anchorY,editor
local combat,manaCircleVisible,manaCirclePriority
local previousXP,previousMax,previousLevel,started,gained,kills
local killTrackingSince,killTrackingSeconds=nil,0
local updateRestedBar,update
local mode=1
local events={'PLAYER_ENTERING_WORLD','PLAYER_XP_UPDATE','PLAYER_LEVEL_UP','UPDATE_EXHAUSTION','UPDATE_FACTION',
 'PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','UI_SCALE_CHANGED','DISPLAY_SIZE_CHANGED'}
local function trackKills(wanted)
 if not driver then return end
 if wanted and not killTrackingSince then
  killTrackingSince=GetTime()
  driver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
 elseif not wanted and killTrackingSince then
  killTrackingSeconds=killTrackingSeconds+math.max(0,GetTime()-killTrackingSince)
  killTrackingSince=nil
  driver:UnregisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
 end
end
local white=[[Interface\Buttons\WHITE8X8]]
local defaultXPColor={.56,.27,.87}
local defaultReputationColor={.25,.69,.56}
local function get(key,default)return C.Get('interface','experience.'..key,default)end
local function regularColor()return get('color',defaultXPColor)end
local function restedTint()
 local r,g,b=C.Color(regularColor())
 return {r+(1-r)*.32,g+(1-g)*.32,b+(1-b)*.32}
end
local function viewportWidth()
 return math.max(70,UIParent.GetWidth and UIParent:GetWidth() or 850)
end
local primaryBars={'ActionButton','BonusActionButton'}
local nearbyBars={'MultiBarBottomLeftButton','MultiBarBottomRightButton','ShapeshiftButton','PetActionButton'}
local endCaps={'MainMenuBarLeftEndCap','MainMenuBarRightEndCap'}
local function barScale()return math.max(.01,get('scale',100)/100)end
local function barBounds(prefixes,minX,maxX,baseTop)
 local left,right,top
 for _,prefix in ipairs(prefixes)do
  for i=1,12 do
   local button=_G[prefix..i]
   if button and button:IsVisible()then
    local l,r,_,t=E.FrameRectInUI(button)
    if l and (not minX or l<maxX and r>minX and math.abs(t-baseTop)<104)then
     left=math.min(left or l,l);right=math.max(right or r,r);top=math.max(top or t,t)
    end
   end
  end
 end
 return left,right,top
end
function I.RefreshXPAnchor()
 if mode~=2 or not frame or movingXP then return end
 local p=get('position',{})
 local x,y=tonumber(p.x),tonumber(p.y)
 local dock=get('anchor')=='actionBars'
 local width=get('width')
 if (dock or width==nil) and E.FrameRectInUI then
  local l,r,top=barBounds(primaryBars)
  if not l then local _; l,r,_,top=E.FrameRectInUI(MainMenuBar)end
  local centerX,centerY=UIParent:GetCenter()
  if dock and l then
   for i,name in ipairs(endCaps)do
    local cap=_G[name]
    if cap and cap:IsVisible()and cap:GetAlpha()>0 then
     local cl,cr=E.FrameRectInUI(cap)
     if i==1 and cr and cr<r then l=math.max(l,cr+2)
     elseif i==2 and cl and cl>l then r=math.min(r,cl-2)end
    end
   end
  end
  local w=math.min(viewportWidth(),width and width*barScale()or dock and l and math.max(70,r-l)or 250*barScale())
  if frame:GetWidth()~=w then
   frame:SetWidth(w)
   if reputationBar then reputationBar:SetWidth(w)end
   if previousMax and previousMax>0 then updateRestedBar(previousXP,previousMax,(GetXPExhaustion and GetXPExhaustion())or 0)end
  end
  if dock and not(x and y)and centerX and centerY then
   local halfScreen=UIParent:GetHeight()/2
   l,r,top=l or centerX,r or centerX,top or centerY-halfScreen+88
   local halfWidth,halfHeight=frame:GetWidth()/2,frame:GetHeight()/2
   local center=math.max(centerX-viewportWidth()/2+halfWidth,math.min(centerX+viewportWidth()/2-halfWidth,(l+r)/2))
   local _,_,nearbyTop=barBounds(nearbyBars,center-halfWidth,center+halfWidth,top)
   local ceiling=centerY+halfScreen-halfHeight
   x=center-centerX;y=math.min(ceiling,math.max(top,nearbyTop or top)+halfHeight+9)-centerY
  end
 end
 x=x or 0;y=y or -195
 if anchorX==x and anchorY==y then return end
 anchorX,anchorY=x,y
 frame:ClearAllPoints();frame:SetPoint('CENTER',UIParent,'CENTER',x,y)
end
local function maxWidth()return math.max(70,math.floor(viewportWidth()/barScale()))end
local function formatTime(seconds)
 if seconds>=3600 then return ('%dh %02dm'):format(math.floor(seconds/3600),math.floor(seconds/60)%60)end
 return ('%dm %02ds'):format(math.floor(seconds/60),math.floor(seconds)%60)
end
local function completedQuestXP()
 if not (GetQuestLogRewardXP and SelectQuestLogEntry and GetQuestLogSelection and GetQuestLogTitle and GetNumQuestLogEntries)then return 0 end
 local selection=GetQuestLogSelection()
 local count,index=GetNumQuestLogEntries(),1
 local collapsed={}
 local total=0
 while index<=count do
  local _,_,_,_,header,closed,complete=GetQuestLogTitle(index)
  if header and closed and ExpandQuestHeader and CollapseQuestHeader then
   collapsed[#collapsed+1]=index
   ExpandQuestHeader(index);count=GetNumQuestLogEntries()
  elseif not header and (complete==true or type(complete)=='number'and complete>0)then
   SelectQuestLogEntry(index)
   total=total+math.max(0,tonumber(GetQuestLogRewardXP())or 0)
  end
  index=index+1
 end
 for i=#collapsed,1,-1 do CollapseQuestHeader(collapsed[i])end
 if GetQuestLogSelection()~=selection then SelectQuestLogEntry(selection or 0)end
 return total
end
local function tooltip(self)
 if not(started and previousMax and previousMax>0)then return end
 local seconds=math.max(1,GetTime()-started)
 -- Keep the tooltip clear of the frame when the readout sits in the level medallion.
 local anchor=self==readout and placedInCircle and PlayerFrame or self
 local _,y=anchor:GetCenter()
 local _,screenY=UIParent:GetCenter()
 local below=y and screenY and y*anchor:GetEffectiveScale()>screenY*UIParent:GetEffectiveScale()
 GameTooltip:SetOwner(self,'ANCHOR_NONE')
 GameTooltip:ClearAllPoints()
 if below then GameTooltip:SetPoint('TOP',anchor,'BOTTOM',0,-8)
 else GameTooltip:SetPoint('BOTTOM',anchor,'TOP',0,8)end
 GameTooltip:SetText('Experience')
 GameTooltip:AddDoubleLine('Level '..previousLevel,('%d / %d XP (%0.1f%%)'):format(previousXP,previousMax,100*previousXP/previousMax),1,1,1,1,1,1)
 GameTooltip:AddDoubleLine('XP to level',tostring(previousMax-previousXP))
 local reward=completedQuestXP()
 if reward>0 then
  local projected=previousXP+reward
  local levelUp=projected>=previousMax
  local percent=100*projected/previousMax
  if not levelUp then percent=math.min(99.9,percent)end
  local value=('%d XP (%.1f%%)'):format(projected,percent)
  GameTooltip:AddDoubleLine('After completed quests',levelUp and value..' · Level up'or value,1,.82,0,levelUp and .45 or 1,1,levelUp and .50 or 1)
 end
 local rested=GetXPExhaustion and GetXPExhaustion()
 if rested and rested>0 then
  GameTooltip:AddDoubleLine('Rested XP',('%d (%0.1f%%)'):format(rested,rested*100/previousMax))
  GameTooltip:AddDoubleLine('Rested marker',('%0.1f%%'):format(math.min(previousMax,previousXP+rested)*100/previousMax))
 end
 if seconds>=30 then
  GameTooltip:AddDoubleLine('Session XP per hour',tostring(math.floor(gained*3600/seconds)))
  local tracked=killTrackingSeconds+(killTrackingSince and math.max(0,GetTime()-killTrackingSince)or 0)
  if tracked>=30 then GameTooltip:AddDoubleLine('Your kills per hour',tostring(math.floor(kills*3600/tracked)))end
  if gained>0 then GameTooltip:AddDoubleLine('At this pace',formatTime((previousMax-previousXP)*seconds/gained))end
 end
 GameTooltip:Show()
end
local function help(widget,showTooltip)
 widget:EnableMouse(true)
 if not showTooltip then widget.stormFixedTooltipAnchor=true end
 widget:SetScript('OnEnter',showTooltip or tooltip)
 local function dismiss(self)if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end end
 widget:SetScript('OnLeave',dismiss)
 widget:SetScript('OnHide',dismiss)
end
local function dragHandle(widget,anchor,key)
 widget:SetClampedToScreen(true);widget:SetMovable(true)
 local mover=CreateFrame('Button',nil,UIParent)
 local function savePosition(dx,dy)
  local x,y=widget:GetCenter();local cx,cy=anchor:GetCenter()
  if not (x and cx)then return end
  local scale,anchorScale=widget:GetEffectiveScale(),anchor:GetEffectiveScale()
  local pos={x=(x*scale-cx*anchorScale+dx)/scale,y=(y*scale-cy*anchorScale+dy)/scale}
  C.Set('interface','experience.'..key,pos)
  if key=='position'then I.RefreshXPAnchor()
  else widget:ClearAllPoints();widget:SetPoint('CENTER',anchor,'CENTER',pos.x,pos.y)end
 end
 function mover:nudge(dx,dy)
  if InCombatLockdown()or self.drag or not self:IsShown()or (dx==0 and dy==0)then return end
  savePosition(dx,dy)
 end
 mover:SetPoint('TOPLEFT',widget,'TOPLEFT');mover:SetPoint('BOTTOMRIGHT',widget,'BOTTOMRIGHT')
 mover:SetFrameStrata('DIALOG');mover:SetFrameLevel(widget:GetFrameLevel()+8);mover:EnableMouse(true)
 if key=='position'then
  mover:SetBackdrop({bgFile=white})
  if mover.SetHitRectInsets then mover:SetHitRectInsets(-3,-3,-7,-7)end
 else
  mover:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1})
  if E.PaintMover then E.PaintMover(mover,nil,'experience')else mover:SetBackdropBorderColor(.76,.56,1,.86)end
 end
 mover:SetBackdropColor(.20,.10,.28,.12)
 help(mover)
 mover:RegisterForDrag('LeftButton')
 mover:RegisterForClicks('LeftButtonUp','RightButtonUp')
 mover:SetScript('OnClick',function(_,button)
  if InCombatLockdown()then return end
  if E.SelectLayoutMover then E.SelectLayoutMover(mover)end
  if button=='RightButton'then
   C.Set('interface','experience.hidden',not get('hidden',false));update()
   if editor and editor:IsShown()then editor.refresh()end
  elseif key=='position'then I.OpenXPEditor(mover)end
 end)
 mover:SetScript('OnDragStart',function(self)
  if InCombatLockdown()or self.drag then return end
  self.drag=true
  if key=='position'then movingXP=true end
  widget:StartMoving()
 end)
 local function stopDrag(self)
  if not self.drag then return end
  self.drag=nil
  widget:StopMovingOrSizing()
  if key=='position'then movingXP=nil;anchorX,anchorY=nil,nil end
  return true
 end
 mover:SetScript('OnDragStop',function(self)
  if stopDrag(self)and not InCombatLockdown()then savePosition(0,0)end
 end)
 mover:HookScript('OnShow',function(self)self.previewFrame=widget end)
 mover:HookScript('OnHide',function(self)
  self.previewFrame=nil
  if stopDrag(self)and key=='position'then I.RefreshXPAnchor()end
 end)
 if E.TrackLayoutMover then
  local label=mover:CreateFontString(nil,'OVERLAY');C.Font(label,10,'OUTLINE')
  label:SetPoint('BOTTOM',mover,'TOP',0,3)
  mover.title=key=='position'and'Experience bar'or'Experience readout';mover.titleText=label
  label:SetText(mover.title)
  E.TrackLayoutMover(mover,label,'experience')
 end
 mover:Hide()
 return mover
end
local function addBarShadow(parent)
 local function edge(topLeft,bottomRight,left,top,right,bottom,axis,alphaStart,alphaEnd)
  local shade=parent:CreateTexture(nil,'BACKGROUND')
  shade:SetTexture(white)
  shade:SetPoint('TOPLEFT',parent,topLeft,left,top)
  shade:SetPoint('BOTTOMRIGHT',parent,bottomRight,right,bottom)
  shade:SetGradientAlpha(axis,0,0,0,alphaStart,0,0,0,alphaEnd)
 end
 edge('TOPLEFT','TOPRIGHT',0,1,0,0,'VERTICAL',.38,0)
 edge('BOTTOMLEFT','BOTTOMRIGHT',0,0,0,-2,'VERTICAL',0,.46)
 edge('TOPLEFT','BOTTOMLEFT',-1,0,0,0,'HORIZONTAL',0,.38)
 edge('TOPRIGHT','BOTTOMRIGHT',0,0,1,0,'HORIZONTAL',.38,0)
end
local function create()
 frame=CreateFrame('Frame',nil,UIParent)
 bar=CreateFrame('StatusBar',nil,frame);bar:SetAllPoints(frame);bar:SetStatusBarTexture(white)
 addBarShadow(bar)
 local bg=bar:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(bar);bg:SetTexture(white);bg:SetVertexColor(.06,.045,.10,.95)
 restBand=bar:CreateTexture(nil,'ARTWORK');restBand:SetTexture(white);restBand:Hide()
 help(bar)
 handle=dragHandle(frame,UIParent,'position')
 if PlayerFrame then
  readout=CreateFrame('Frame',nil,PlayerFrame);readout:SetSize(47,13)
  readout:SetPoint('TOPLEFT',PlayerFrame,'BOTTOMLEFT',62,13)
  readout:SetFrameLevel(PlayerFrame:GetFrameLevel()+6)
  readout.text=readout:CreateFontString(nil,'OVERLAY');readout.text:SetAllPoints(readout)
  C.Font(readout.text,9,'OUTLINE');readout.text:SetTextColor(.83,.61,1,1)
  help(readout)
  readoutHandle=dragHandle(readout,PlayerFrame,'readoutPosition')
 end
end
local function levelAnchor()
 return PlayerLevelText or PlayerFrameLevelText
end
local LEVEL_EFFECT_TIME=2
local LEVEL_ART=[[Interface\AddOns\EpochModsStormscion\Media\CPA\]]
local function stopLevelEffect()
 if levelEffect then levelEffect:Hide();levelEffect:SetScript('OnUpdate',nil)end
end
local function tickLevelEffect(f)
 local progress=(GetTime()-f.started)/LEVEL_EFFECT_TIME
 if progress>=1 then stopLevelEffect();return end
 local ease=1-(1-progress)^2
 local opacity=math.min(1,progress*14)*(1-progress)^2
 local ringSize=12+23*ease
 f.ring:SetSize(ringSize,ringSize);f.ring:SetAlpha(opacity*.72)
 if f.ring.SetRotation then f.ring:SetRotation(progress*math.pi*1.4)end
 local glowSize=12+8*ease
 f.light:SetSize(glowSize,glowSize);f.light:SetAlpha(opacity*.32)
 for i,spark in ipairs(f.sparks)do
  local angle=(i-1)*math.pi*.4+progress*1.8
  local radius=5+15*ease+(i%2)*3
  spark:SetPoint('CENTER',f,'CENTER',math.cos(angle)*radius,math.sin(angle)*radius)
  spark:SetAlpha(opacity*(.52+.07*i))
 end
end
local function playLevelEffect()
 local anchor=levelAnchor()
 if mode~=3 or not useCircle or not anchor then return end
 if not levelEffect then
  local f=CreateFrame('Frame',nil,PlayerFrame);levelEffect=f
  f:SetSize(1,1);f:EnableMouse(false)
  local function light(path,r,g,b)
   local t=f:CreateTexture(nil,'ARTWORK')
   t:SetTexture(LEVEL_ART..path);t:SetBlendMode('ADD');t:SetVertexColor(r,g,b)
   t:SetPoint('CENTER',f,'CENTER',0,0)
   return t
  end
  f.light=light('Circle.tga',1,.63,.20)
  f.ring=light('Ring.tga',1,.72,.24)
  f.sparks={}
  for i=1,5 do local spark=light('Circle.tga',1,.79,.41);spark:SetSize(2,2);f.sparks[i]=spark end
 end
 local f=levelEffect
 local timers=E.PlayerTimers
 local circleLevel=timers and timers.LevelCircleFrameLevel and timers.LevelCircleFrameLevel(PlayerFrame)
 f:SetFrameLevel(math.max(0,(circleLevel or PlayerFrame:GetFrameLevel()+600)-1))
 f:ClearAllPoints();f:SetPoint('CENTER',anchor,'CENTER',0,0)
 f.started=GetTime();f:SetScript('OnUpdate',tickLevelEffect);tickLevelEffect(f);f:Show()
end
local function circleColor(progress)
 if progress<=.5 then
  local t=progress*2
  return .96+.04*t,.28+.54*t,.22-.06*t
 end
 local t=(progress-.5)*2
 return 1-.48*t,.82+.13*t,.16+.22*t
end
function I.XPSampleProgress()
 local maximum=UnitXPMax and UnitXPMax('player')
 if not maximum or maximum<=0 or not UnitXP then return .58,.24 end
 local progress=math.max(0,math.min(1,(UnitXP('player')or 0)/maximum))
 local rested=(GetXPExhaustion and GetXPExhaustion()or 0)/maximum
 return progress,math.min(1-progress,rested)
end
I.XPCircleColor=circleColor
local function updateDingSpark()
 if not readout then return end
 local show=placedInCircle and not manaCircleVisible and readout:IsShown()
   and paintedProgress and paintedProgress>=.99 and not (progressTween and progressTween.afterDing)
 local spark=readout.dingSpark
 if show and not spark then
  spark=readout:CreateTexture(nil,'OVERLAY');readout.dingSpark=spark
  spark:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]])
  spark:SetPoint('CENTER',readout,'CENTER',4,2);spark:SetSize(6,6)
  spark:SetBlendMode('ADD');spark:SetVertexColor(.9,1,.65,.7);spark:SetAlpha(.18)
  if spark.CreateAnimationGroup then
   local pulse=spark:CreateAnimationGroup();readout.dingPulse=pulse
   local alpha=pulse:CreateAnimation('Alpha');alpha:SetChange(.45);alpha:SetDuration(.65)
   if alpha.SetSmoothing then alpha:SetSmoothing('IN_OUT')end
   pulse:SetLooping('BOUNCE')
  end
 end
 if not spark then return end
 local pulse=readout.dingPulse
 if show then
  spark:Show()
  if pulse and not pulse:IsPlaying()then pulse:Play()end
 else
  if pulse and pulse:IsPlaying()then pulse:Stop()end
  spark:Hide()
 end
end
local function paintCircleProgress(progress)
 if paintedProgress==progress then return end
 local percent=math.floor(progress*100+.000001)
 if not paintedProgress or math.floor(paintedProgress*100+.000001)~=percent then
  readout.text:SetText(tostring(percent))
 end
 paintedProgress=progress
 local r,g,b=circleColor(progress)
 readout.text:SetTextColor(r,g,b)
 if C.PaintLevelFill then C.PaintLevelFill(readout,progress,r*.76,g*.76,b*.76,.24)end
 updateDingSpark()
end
local function stopProgressTween()
 if not progressTween then return end
 progressTween=nil
 readout:SetScript('OnUpdate',nil)
end
local function tickProgressTween()
 local tween=progressTween
 local now=GetTime()
 if now<tween.nextDraw then return end
 tween.nextDraw=now+.033
 local elapsed=now-tween.started
 local progress=math.min(1,elapsed/.24)
 if progress<1 then
  paintCircleProgress(tween.from+(tween.target-tween.from)*(1-(1-progress)^2))
 elseif tween.afterDing and elapsed<.34 then
  paintCircleProgress(1)
  if not tween.dingPlayed then playLevelEffect();tween.dingPlayed=true end
 else
  stopProgressTween()
  paintCircleProgress(tween.afterDing or tween.target)
  if tween.afterDing and not tween.dingPlayed then playLevelEffect()end
 end
end
local function updateCircleProgress(progress,animate,ding)
 if manaCircleVisible then stopProgressTween();paintCircleProgress(progress);return end
 if ding and paintedProgress then
  stopLevelEffect()
  progressTween={from=paintedProgress,target=1,afterDing=progress,started=GetTime(),nextDraw=0}
 elseif progressTween and progressTween.afterDing then
  progressTween.afterDing=progress
  return
 elseif progressTween and progressTween.target==progress then return
 elseif animate and paintedProgress and progress>paintedProgress then
  progressTween={from=paintedProgress,target=progress,started=GetTime(),nextDraw=0}
 else
  stopProgressTween()
  paintCircleProgress(progress)
  return
 end
 readout:SetScript('OnUpdate',tickProgressTween)
end
function I.IsXPInLevelCircle(manaPriority)
 if mode~=3 or not useCircle or not xpAvailable or not levelAnchor()then return false end
 if manaPriority==nil then manaPriority=manaCirclePriority end
 if manaPriority then return false end
 local timers=E.PlayerTimers
 local inCombat=combat
 if inCombat==nil then inCombat=InCombatLockdown()end
 return not (inCombat and timers and timers.UsesLevelCircleInCombat and timers.UsesLevelCircleInCombat())
end
function I.SetManaLevelCircleVisible(visible,manaPriority)
 manaPriority=visible and manaPriority==true or false
 local priorityChanged=manaCirclePriority~=manaPriority
 if manaCircleVisible==visible and not priorityChanged then return end
 manaCirclePriority=manaPriority
 manaCircleVisible=visible
 if visible then
  stopProgressTween()
  stopLevelEffect()
  if paintedProgress and previousMax and previousMax>0 then
   paintCircleProgress(math.max(0,math.min(1,previousXP/previousMax)))
  end
 end
 if readout and placedInCircle then readout.text:SetAlpha(visible and 0 or 1)end
 updateDingSpark()
 if priorityChanged then I.RefreshXPLevelCircle()end
end
local function levelVisibility(anchor)
 if readout then C.SetLevelCircleNative(readout,anchor)end
 nativeLevel=anchor
end
function I.XPNameReadoutOffset(name)
 local width=name:GetStringWidth()
 if width<=0 then return end
 local boxWidth=name:GetWidth()
 return (boxWidth>0 and math.min(width,boxWidth)or width)/2+5
end
local function expandedPlayerName()
 local expanded=E.PlayerFrame and E.PlayerFrame.ExpandedHealth
 local name=PlayerName
 if expanded and expanded.active and name and name:IsShown()and name:GetAlpha()>0 then
  return name
 end
end
local function placeReadout(inCircle,name,nameOffset)
 local pos=get('readoutPosition',{})
 local timers=E.PlayerTimers
 local level=inCircle and timers and timers.LevelCircleFrameLevel and timers.LevelCircleFrameLevel(PlayerFrame)
 readout:SetFrameLevel(level or PlayerFrame:GetFrameLevel()+(inCircle and 600 or 6))
 if inCircle then C.FontLevelCircle(readout.text)else C.Font(readout.text,9,'OUTLINE')end
 readout:ClearAllPoints()
 readout.text:SetWordWrap(false)
 if inCircle then
  C.CenterLevelDigits(readout.text,readout)
 else
  readout.text:ClearAllPoints();readout.text:SetAllPoints(readout)
  readout.text:SetJustifyV('MIDDLE');readout.text:SetJustifyH(name and'LEFT'or'CENTER')
 end
 if inCircle then
  readout:SetSize(22,22);readout:SetPoint('CENTER',levelAnchor(),'CENTER',0,0)
  readout.text:SetTextColor(1,.82,0,1)
 elseif name then
  readout:SetSize(47,13);readout:SetPoint('LEFT',name,'CENTER',nameOffset,0)
  readoutHandle:Hide()
 elseif pos.x and pos.y then
  readout:SetSize(47,13);readout:SetPoint('CENTER',PlayerFrame,'CENTER',pos.x,pos.y)
 else
  readout:SetSize(47,13);readout:SetPoint('TOPLEFT',PlayerFrame,'BOTTOMLEFT',62,13)
 end
 if not inCircle then readout.text:SetTextColor(.83,.61,1,1)end
 readout.text:SetAlpha(inCircle and manaCircleVisible and 0 or 1)
 placedInCircle,placedName,placedNameOffset=inCircle,name,nameOffset
end
local function refreshReadoutAnchor(inCircle)
 local name=mode==3 and not useCircle and expandedPlayerName()
 local offset=name and I.XPNameReadoutOffset(name)
 if not offset then name=nil end
 if placedInCircle~=inCircle then stopProgressTween();paintedProgress=nil end
 if placedInCircle~=inCircle or placedName~=name or placedNameOffset~=offset then placeReadout(inCircle,name,offset)end
end
function I.RefreshXPReadoutAnchor()
 if mode==3 and not useCircle and readout then refreshReadoutAnchor(false)end
end
local function updateBarSize()
 local scale=barScale()
 frame:SetSize(math.min(viewportWidth(),get('width',250)*scale),get('height',9)*scale)
 if reputationBar then reputationBar:SetSize(frame:GetWidth(),frame:GetHeight())end
end
local function updateBarColors()
 bar:SetStatusBarColor(C.Color(regularColor()))
 local r,g,b=C.Color(get('restedColor')or restedTint())
 restBand:SetGradientAlpha('HORIZONTAL',r,g,b,.82,r,g,b,.42)
 if reputationBar then reputationBar:SetStatusBarColor(C.Color(get('reputationColor',defaultReputationColor)))end
end
updateRestedBar=function(xp,maximum,rested)
 if rested<=0 then restBand:Hide();return end
 local width=frame:GetWidth()
 local restWidth=width*math.min(rested,math.max(0,maximum-xp))/maximum
 if restWidth<=0 then restBand:Hide();return end
 restBand:ClearAllPoints();restBand:SetPoint('LEFT',bar,'LEFT',width*xp/maximum,0)
 restBand:SetSize(restWidth,frame:GetHeight());restBand:Show()
end
local function suppressStock(part)
 local state={alpha=part:GetAlpha(),mouse=part.IsMouseEnabled and not not part:IsMouseEnabled()}
 part:SetAlpha(0)
 if part.EnableMouse then part:EnableMouse(false)end
 return state
end
local function restoreStock(part,state)
 if part:GetAlpha()==0 then part:SetAlpha(state.alpha)end
 if state.mouse and not part:IsMouseEnabled()then part:EnableMouse(true)end
end
local function nativeVisibility(active)
 if active and not native then
  if I.ReleaseNativeXPLayout and not I.ReleaseNativeXPLayout()then return false end
  native=MainMenuExpBar
  if native then
   stockParts={}
   for _,name in ipairs({'MainMenuExpBar','ExhaustionTick'})do
    local part=_G[name]
    if part then stockParts[part]=suppressStock(part)end
   end
  end
 elseif not active and native then
  for part,state in pairs(stockParts)do restoreStock(part,state)end
  native,stockParts=nil,nil
 end
 return true
end
local function useCompactReputation(wanted)
 local stock=ReputationWatchBar
 if nativeReputation and (not wanted or stock~=nativeReputation)then
  if InCombatLockdown()and nativeReputation.IsProtected and nativeReputation:IsProtected()then return false end
  restoreStock(nativeReputation,nativeReputationState)
  nativeReputation,nativeReputationState=nil,nil
 end
 if wanted and stock and not nativeReputation then
  if InCombatLockdown()and stock.IsProtected and stock:IsProtected()then return false end
  if I.ReleaseNativeReputationLayout and not I.ReleaseNativeReputationLayout()then return false end
  nativeReputation,nativeReputationState=stock,suppressStock(stock)
 end
 return true
end
local function reputationTooltip(widget)
 if not GameTooltip or not widget.faction then return end
 GameTooltip:SetOwner(widget,'ANCHOR_CURSOR_RIGHT',5,2)
 GameTooltip:SetText(widget.faction)
 local reaction=widget.reaction and _G['FACTION_STANDING_LABEL'..widget.reaction]or 'Reputation'
 if widget.threshold>0 then
  GameTooltip:AddDoubleLine(reaction,('%d / %d'):format(widget.progress,widget.threshold),1,1,1,1,1,1)
 else GameTooltip:AddLine(reaction,1,1,1)end
 GameTooltip:Show()
end
local function hideReputation()
 return E.ModuleEnabled('interface')and get('hideReputation',false)==true
end
local function updateReputation(showXP,hidden)
 local name,standing,lowest,highest,earned
 if mode==2 and GetWatchedFactionInfo then name,standing,lowest,highest,earned=GetWatchedFactionInfo()end
 local watched=name and name~='' and lowest and highest and earned
 local suppressed=hideReputation()
 if useCompactReputation(suppressed or watched)and watched and not hidden and not suppressed then
  local rep=reputationBar
  if not rep then
   rep=CreateFrame('StatusBar',nil,frame);reputationBar=rep
   rep:SetSize(frame:GetWidth(),frame:GetHeight());rep:SetStatusBarTexture(white)
   rep:SetStatusBarColor(C.Color(get('reputationColor',defaultReputationColor)))
   local bg=rep:CreateTexture(nil,'BACKGROUND')
   bg:SetAllPoints(rep);bg:SetTexture(white);bg:SetVertexColor(.06,.045,.10,.95)
   help(rep,reputationTooltip)
  end
  if rep.stacked~=showXP then
   rep.stacked=showXP
   rep:ClearAllPoints();rep:SetPoint('BOTTOM',frame,showXP and 'TOP'or 'BOTTOM',0,0)
  end
  local threshold=math.max(0,highest-lowest)
  local value=math.max(0,math.min(threshold,earned-lowest))
  local needsTooltip=rep.faction~=name or rep.reaction~=standing or rep.threshold~=threshold or rep.progress~=value
  if rep.threshold~=threshold then rep:SetMinMaxValues(0,math.max(1,threshold))end
  if rep.progress~=value or rep.threshold~=threshold then rep:SetValue(threshold>0 and value or 1)end
  rep.faction,rep.reaction,rep.progress,rep.threshold=name,standing,value,threshold
  if not rep:IsShown()then rep:Show()end
  if needsTooltip and GameTooltip and GameTooltip:IsOwned(rep)then reputationTooltip(rep)end
  return true
 end
 if reputationBar and reputationBar:IsShown()then reputationBar:Hide()end
end
update=function(event,announcedLevel)
 local xp,maximum,level=UnitXP('player'),UnitXPMax('player'),UnitLevel('player')
 if event=='PLAYER_LEVEL_UP'and tonumber(announcedLevel)then level=math.max(level,tonumber(announcedLevel))end
 local cap=(GetMaxPlayerLevel and GetMaxPlayerLevel())or MAX_PLAYER_LEVEL
 local visible=maximum>0 and not (IsXPUserDisabled and IsXPUserDisabled())
  and not (type(cap)=='number'and cap>0 and level>=cap)
 local hadCircle=nativeLevel~=nil
 local ding=previousLevel and level>previousLevel
 if not started then started=GetTime();gained=0;kills=0 end
 if previousXP and maximum>0 then
  if level>previousLevel then gained=gained+math.max(0,previousMax-previousXP)+xp
  elseif level==previousLevel and xp>previousXP then gained=gained+xp-previousXP end
 end
 previousXP,previousMax,previousLevel=xp,maximum,level
 if not nativeVisibility(visible)then visible=false end
 local hidden=get('hidden',false)
 xpAvailable=visible and not hidden
 trackKills(xpAvailable)
 local rested=(GetXPExhaustion and GetXPExhaustion())or 0
 -- Keep the Arrange focus alpha through routine XP updates.
 local opacity=hidden and 0 or get('opacity',100)/100
 if frame.xpOpacity~=opacity then frame.xpOpacity=opacity;frame:SetAlpha(opacity)end
 bar:EnableMouse(not hidden)
 local showXP=mode==2 and not not ((visible and not hidden)or editingXP)
 local showReputation=updateReputation(showXP,hidden)
 if showXP then bar:Show()else bar:Hide()end
 if showXP or showReputation then frame:Show()else frame:Hide()end
 if handle.layoutHidden~=hidden then
  handle.layoutHidden=hidden
  local function repaint(mover)
   if not mover or not mover.titleText then return end
   mover.titleText:SetText(mover.title..(hidden and' (hidden)'or''))
   if E.PaintMover then E.PaintMover(mover,mover.titleText,'experience',hidden)end
  end
  repaint(handle);repaint(readoutHandle)
 end
 if readout then
  local inCircle=I.IsXPInLevelCircle()
  refreshReadoutAnchor(inCircle)
  if visible and not hidden and mode==3 and (not useCircle or inCircle or not levelAnchor())then
   local progress=math.max(0,math.min(1,xp/maximum))
   if inCircle then
    updateCircleProgress(progress,event=='PLAYER_XP_UPDATE',ding)
   else
    readout.text:SetText(('%0.1f%%'):format(progress*100))
    if rested>0 then readout.text:SetTextColor(.52,.78,1,1)
    else readout.text:SetTextColor(.83,.61,1,1)end
   end
   readout:Show()
  else readout:Hide()end
  if not inCircle then
   if hadCircle then stopLevelEffect()end
   if ding and hadCircle and not visible and not manaCircleVisible then playLevelEffect()end
   if C.HideLevelFill then C.HideLevelFill(readout)end
  end
  updateDingSpark()
  levelVisibility(inCircle and levelAnchor()or nil)
  if hadCircle~=inCircle and E.PlayerTimers and E.PlayerTimers.RefreshLevelCircle then E.PlayerTimers.RefreshLevelCircle()end
 end
 if visible and mode==2 then
  bar:SetMinMaxValues(0,maximum);bar:SetValue(xp)
  updateRestedBar(xp,maximum,rested)
 elseif mode==2 and editingXP then
  bar:SetMinMaxValues(0,100);bar:SetValue(58);updateRestedBar(58,100,24)
 end
end
function I.RefreshXPLevelCircle()
 if mode==3 and useCircle and readout and placedInCircle~=I.IsXPInLevelCircle()then update()end
end
local function onEvent(_,event,argument,kind,source)
 if mode==1 then
  if event=='PLAYER_REGEN_ENABLED'and useCompactReputation(hideReputation())then driver:UnregisterEvent(event)end
  return
 end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then
  if kind=='PARTY_KILL'and source and (source==UnitGUID('player')or source==UnitGUID('pet'))then kills=kills+1 end
 else
  if event=='PLAYER_REGEN_DISABLED'then combat=true
  elseif event=='PLAYER_REGEN_ENABLED'then combat=false
  elseif event=='PLAYER_ENTERING_WORLD'then combat=nil end
  if event=='UI_SCALE_CHANGED'or event=='DISPLAY_SIZE_CHANGED'then updateBarSize()end
  if event=='PLAYER_ENTERING_WORLD'or event=='UI_SCALE_CHANGED'or event=='DISPLAY_SIZE_CHANGED'then I.RefreshXPAnchor()end
  if event~='PLAYER_XP_UPDATE'or argument==nil or argument=='player'then update(event,argument)end
 end
end
local function apply()
 local hadLevel=nativeLevel~=nil
 mode=UnitXP and E.ModuleEnabled('interface')and get('mode',1)or 1
 useCircle=get('levelCircle',false)==true
 if mode~=3 or not useCircle then stopProgressTween();stopLevelEffect();paintedProgress=nil end
 if mode==1 then
  combat=nil
  if editor then editor:Hide()end
  if not driver then
   if not useCompactReputation(hideReputation())then
    local retry=CreateFrame('Frame')
    retry:RegisterEvent('PLAYER_REGEN_ENABLED')
    retry:SetScript('OnEvent',function(self)self:UnregisterEvent('PLAYER_REGEN_ENABLED');apply()end)
   end
   return
  end
  for _,event in ipairs(events)do driver:UnregisterEvent(event)end
  trackKills(false);killTrackingSeconds=0;xpAvailable=false
  handle:Hide();frame:Hide()
  if readout then readoutHandle:Hide();readout:Hide();if C.HideLevelFill then C.HideLevelFill(readout)end end
  updateDingSpark()
  levelVisibility(nil)
  if hadLevel and E.PlayerTimers and E.PlayerTimers.RefreshLevelCircle then E.PlayerTimers.RefreshLevelCircle()end
  nativeVisibility(false)
  if not useCompactReputation(hideReputation())then driver:RegisterEvent('PLAYER_REGEN_ENABLED')end
  if reputationBar then reputationBar:Hide()end
  started,previousXP=nil,nil
  return
 end
 if not driver then
  create();driver=CreateFrame('Frame');driver:SetScript('OnEvent',onEvent)
 end
 for _,event in ipairs(events)do driver:RegisterEvent(event)end
 updateBarSize()
 I.RefreshXPAnchor()
 if mode==2 then updateBarColors()end
 if mode~=2 then handle:Hide();if editor then editor:Hide()end end
 if readout then
  placedInCircle=nil
  if mode~=3 or useCircle then readoutHandle:Hide()end
 end
 update()
end
function I.ReputationGuideTarget()
 if not E.ModuleEnabled('interface')or not GetWatchedFactionInfo or not GetWatchedFactionInfo()then return end
 if mode==2 then return reputationBar or frame end
 return ReputationWatchBar
end
function I.SetReputationHidden(hidden)
 C.Set('interface','experience.hideReputation',hidden)
 apply()
end
local earlier=I.ApplySettings
I.ApplySettings=function(...)earlier(...);apply()end
local login=CreateFrame('Frame');login:RegisterEvent('PLAYER_LOGIN')
login:SetScript('OnEvent',function(self)self:UnregisterEvent('PLAYER_LOGIN');apply()end)
function I.ToggleXPPosition()
 if InCombatLockdown()then return end
 local mover=mode==2 and handle or mode==3 and not useCircle and not expandedPlayerName()and readoutHandle
 if not mover then return end
 if E.Setup and E.Setup.StartArrangement then
  local ok,message=E.Setup.StartArrangement('experience');if not ok and message then E.Print(message)end
 else I.SetSetupXPMover(not mover:IsShown())end
end
function I.SetSetupXPMover(value)
 if not value and readoutHandle then readoutHandle:Hide()end
 if mode==3 and not useCircle and not expandedPlayerName()and readoutHandle then
  if value then readoutHandle:Show()end
  return not not value
 end
 if not frame or mode~=2 then return false end
 editingXP=not not value
 if editingXP then handle:Show()else handle:Hide();if editor then editor:Hide()end end
 update()
 return editingXP
end
function I.ResetXPPosition()C.Set('interface',mode==3 and'experience.readoutPosition'or'experience.position',{});apply()end
function I.ResetXPDock()
 C.Set('interface','experience.position',{})
 C.Set('interface','experience.anchor','actionBars')
 C.Set('interface','experience.width',nil)
 apply()
 if editor then editor.refresh()end
end
local barOnly={key='experience.mode',equals=2}
local function movable()
 local selected=get('mode',1)
 return selected==2 or selected==3 and not get('levelCircle',false)and not expandedPlayerName()
end
local reputationToggle={key='experience.hideReputation',label='Hide reputation tracking bar',type='toggle',default=false,
 tooltip='Keep tracking your watched faction without displaying its bar. XP and StormBar stay visible.'}
local barFields={
 reputationToggle,
 {key='experience.hidden',label='Hide XP and reputation bars',type='toggle',default=false,visibleWhen=barOnly},
 {key='experience.width',label='Bar width',type='range',min=70,max=maxWidth,step=1,default=250,visibleWhen=barOnly},
 {key='experience.height',label='Bar height',type='range',min=3,max=24,step=1,default=9,visibleWhen=barOnly},
 {key='experience.scale',label='Bar scale (%)',type='range',min=50,max=160,step=5,default=100,visibleWhen=barOnly},
 {key='experience.opacity',label='Bar opacity (%)',type='range',min=25,max=100,step=5,default=100,visibleWhen=barOnly},
 {key='experience.color',label='Regular XP color',type='color',rgbOnly=true,default=defaultXPColor,visibleWhen=barOnly},
 {key='experience.restedColor',label='Rested XP color',type='color',rgbOnly=true,getDefault=restedTint,visibleWhen=barOnly,
  tooltip='Set the rested portion of the compact bar. It starts as a lighter tint of the regular XP color.'},
 {key='experience.reputationColor',label='Reputation bar color',type='color',rgbOnly=true,default=defaultReputationColor,visibleWhen=barOnly},
}
local fields={
 {key='experience.mode',label='XP display',type='select',default=1,options={'Blizzard','Compact bar','Player frame %'}},
 reputationToggle,
 {key='experience.levelCircle',label='Use player level circle',type='toggle',default=false,visibleWhen={key='experience.mode',equals=3},
  tooltip='Show XP as a whole number in the level circle. In combat, an enabled five-second mana timer takes priority.'},
 {type='action',label='Arrange XP display',method='ToggleXPPosition',toolbar=true,width=140,visible=movable,
  caption=function()return readoutHandle and readoutHandle:IsShown() and'Lock XP display'or'Arrange XP display'end,
  tooltip='Move the XP bar or player-frame readout. Click the compact bar to edit its size, opacity and colors.'},
 {type='action',label='Reset XP display position',method='ResetXPPosition',visible=movable},
}
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='experience',title='Experience display',fields=fields}
function I.OpenXPEditor(anchor)
 local U=E.ResourceConfigUI
 if not editingXP or InCombatLockdown()or not U then return end
 if not editor then
  local w=CreateFrame('Frame',nil,UIParent);editor=w
  w.controls={};w.uiPopupBounds=true;w:SetFrameStrata('FULLSCREEN_DIALOG');w:SetFrameLevel(80)
  w:SetWidth(356)
  C.SetArrangementPanelAppearance(w)
  C.ConfigureArrangementPanel(w)
  U.Text(w,'Compact experience bar',12,-8,14,212)
  w.openSettings=E.ConfigReturnButton(w,function()return 'interface','experience'end)
  w.openSettings:SetPoint('TOPRIGHT',w,'TOPRIGHT',-28,-7)
  local rows,y={},-36
  for _,field in ipairs(barFields)do
   local row=U.Field(w,'interface',field);rows[#rows+1]=row
   row:SetPoint('TOPLEFT',w,'TOPLEFT',8,y);y=y-row.layoutHeight
  end
  local reset=E.ConfigWidgets.resetButton(w,'Reset the compact bar to its automatic position.',I.ResetXPDock)
  reset:SetPoint('TOPRIGHT',w,'TOPRIGHT',-12,y-3);w:SetHeight(-y+36)
  w.refresh=function()for _,row in ipairs(rows)do row.refresh()end end
 end
 editor:SetScale(E.GetConfigScale());editor.refresh()
 C.ShowArrangementPanel(editor,anchor)
 if not editor.userPlaced then E.PlaceConfigPopup(editor,anchor,editor:GetWidth(),editor:GetHeight())end
 return editor
end
end

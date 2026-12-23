do
local E=EpochModsStormscion
local D,M=E.QuestData,E.QuestModel
local L=E.QuestingLoader
local Chains=E.QuestChains
local art=L.art
local V={}
E.QuestViews=V
local maxWorld,maxMini=160,24
local maxPreciseWorld,maxPreciseMini=400,64
local world,mini,worldTip,miniTip
local tipOwner,tipEntry,activeTip,tipDot
local hoveredQuest,hoveredPin
local objectiveAlpha=.9
local dismiss,pinTooltip,expandHover
local miniCanvas
local ranked={}
local miniQuestCoverage={}
local indoor={300,240,180,120,80,50}
local outdoor={466.67,400,333.33,266.33,200,133.33}
local layers={tracking=0,pending=1,start=2,objective=3,handoff=4,trackedStart=5,trackedTurnIn=6,turnin=7}
local trackedStartTexture=[[Interface\RAIDFRAME\ReadyCheck-NotReady]]
local trackedTurnInTexture=[[Interface\AddOns\StormUIQuesting\Media\turn_in_x.tga]]
local function trackedEndpoint(style)return style=='trackedStart'or style=='trackedTurnIn'end
local function priorityEndpoint(style)return style=='turnin'or trackedEndpoint(style)end
local offerPriority={trivial=1,upcoming=2,native=2,available=3,active=3}
local iconMargins={start={8/32,9/32},turnin={7/32,7/32},pending={7/32,7/32},collect={10/64,12/64},
 kill={2/64,2/64},interact={2/64,2/64},explore={2/32,1/32}}
-- Wrath Azeroth atlas dimensions and continent origins, as measured by Astrolabe.
-- The Epoch client uses separate two-continent artwork with different origins.
local wrathAtlas={
 Kalimdor={-8590.407/47714.279,5628.693/31809.649,36800.211/47714.279,24533.025/31809.649},
 Azeroth={18542.312/47714.279,3585.575/31809.649,40741.175/47714.279,27149.795/31809.649},
 Northrend={16020.940/47714.279,454.245/31809.649,17751.396/47714.279,11834.312/31809.649},
}
local epochAtlas={
 Kalimdor={-.187,.061,.826,.826},
 Azeroth={.321,-.046,.915,.915},
}
local worldAtlas
local function atlas()
 if not worldAtlas then worldAtlas=GetMapContinents and select('#',GetMapContinents())==2 and epochAtlas or wrathAtlas end
 return worldAtlas
end

local function shown(frame)return frame and frame:IsVisible()end
local function protected(frame)return frame.IsProtected and frame:IsProtected()end
local function hide(view)
 if view and view:IsShown()and (not InCombatLockdown()or not protected(view))then view:Hide()end
end
local function pixelUnit(view)
 local scale=view.GetEffectiveScale and view:GetEffectiveScale()or 1
 return scale>0 and 1/scale or 1
end
local spawnDot=[[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]]
local function spawnBorder(parent,icon)
 local border=parent:CreateTexture(nil,'BORDER')
 border:SetTexture(spawnDot);border:SetVertexColor(.14,.10,.065,.95)
 border:SetPoint('CENTER',icon,'CENTER')
 return border
end
local function paintSpawnIcon(overlay,index,entry,anchor,point,x,y,pixel)
 local icon=overlay.icons[index]
 if not icon then
  icon=overlay:CreateTexture(nil,'ARTWORK');overlay.icons[index]=icon
  icon:SetTexture(spawnDot)
  icon:SetAlpha(objectiveAlpha)
  icon.spawnBorder=spawnBorder(overlay,icon)
 end
 local color=overlay.spawnGroups[entry.key].color
 icon.spawnEntry=entry
 if icon.spawnColor~=color then icon:SetVertexColor(color[1],color[2],color[3],1);icon.spawnColor=color end
 if icon.spawnPixel~=pixel then
  icon:SetSize(2*pixel,2*pixel)
  icon.spawnBorder:SetSize(5*pixel,5*pixel)
  icon.spawnPixel=pixel
 end
 if icon.spawnX~=x or icon.spawnY~=y then
  icon:ClearAllPoints();icon:SetPoint('CENTER',anchor,point,x,y)
  icon.spawnX,icon.spawnY=x,y
 end
 overlay.painted[entry.key]=icon
 if not icon:IsShown()then icon:Show()end
 if not icon.spawnBorder:IsShown()then icon.spawnBorder:Show()end
end
local function paintSpawnFocus(overlay,key)
 local icon=overlay.painted[key]
 local previous=overlay.focusedIcon
 if icon==previous then return end
 if previous then previous:SetAlpha(objectiveAlpha)end
 if icon then icon:SetAlpha(1)end
 overlay.focusedIcon=icon
end
local function paintPinAlpha(pin)
 local objective=pin.entry and pin.entry.style=='objective'
 local alpha=pin.questDimmed and .6
  or objective and pin~=hoveredPin and objectiveAlpha or 1
 alpha=alpha*(1-(pin.spawnCover or 0))
 if pin.paintAlpha==alpha then return end
 pin.paintAlpha=alpha
 pin.icon:SetAlpha(alpha)
 if pin.dotBorder then pin.dotBorder:SetAlpha(alpha)end
 if pin.count then pin.count:SetAlpha(alpha)end
end
local function coverSpawnPins(overlay,pins)
 local covered=overlay.covered
 for _,pin in pairs(pins)do
  local entry=pin.entry
  if entry and entry.exactSpawn and overlay.painted[entry.key]then
   if not covered[pin]then
    covered[pin],pin.spawnCover=true,overlay.blend
    paintPinAlpha(pin)
   end
  elseif covered[pin]then
   covered[pin],pin.spawnCover=nil,nil
   paintPinAlpha(pin)
  end
 end
end
local function resetSpawnOverlay(overlay)
 for pin in pairs(overlay.covered)do
  overlay.covered[pin],pin.spawnCover=nil,nil
  paintPinAlpha(pin)
 end
 for _,point in ipairs(overlay.projected)do point.entry=nil end
 for i=1,overlay.used do overlay.icons[i].spawnEntry=nil end
 paintSpawnFocus(overlay)
 overlay.entry,overlay.zoneLocations=nil,nil
 overlay.colorLocations,overlay.colorEntry,overlay.spawnGroups=nil,nil,nil
 overlay.hitX,overlay.hitEntry=nil,nil
 overlay.fadeTarget=nil;overlay.blend=0
 overlay:SetScript('OnUpdate',nil);overlay:SetAlpha(0)
 hide(overlay)
end
local function tickSpawnFade(overlay,elapsed)
 local time=math.min(1,overlay.fadeProgress+elapsed/.14)
 local progress=time*time*(3-2*time)
 local target=overlay.fadeTarget
 overlay.fadeProgress=time
 overlay.blend=overlay.fadeFrom+(target-overlay.fadeFrom)*progress
 overlay:SetAlpha(overlay.blend)
 for pin in pairs(overlay.covered)do
  pin.spawnCover=overlay.blend;paintPinAlpha(pin)
 end
 if time==1 then
  if target==0 then resetSpawnOverlay(overlay)
  else overlay.fadeTarget=nil;overlay:SetScript('OnUpdate',nil)end
 end
end
local function fadeSpawnOverlay(overlay,target)
 if overlay.fadeTarget==target then return end
 if overlay.blend==target then
  if target==0 then resetSpawnOverlay(overlay)
  else overlay.fadeTarget=nil;overlay:SetScript('OnUpdate',nil)end
  return
 end
 if not overlay:IsShown()then overlay:Show()end
 overlay.fadeTarget,overlay.fadeFrom,overlay.fadeProgress=target,overlay.blend,0
 overlay:SetScript('OnUpdate',tickSpawnFade)
end
local function clearSpawnOverlay(overlay,animate)
 if not overlay then return end
 if animate and shown(overlay)then fadeSpawnOverlay(overlay,0)
 else resetSpawnOverlay(overlay)end
end
local function finishSpawnOverlay(overlay,count)
 for i=count+1,overlay.used do
  local icon=overlay.icons[i]
  icon.spawnEntry=nil
  hide(icon.spawnBorder);icon:Hide()
 end
 overlay.used=count
 overlay.hitX,overlay.hitEntry=nil,nil
 if count>0 then fadeSpawnOverlay(overlay,1)
 else
  overlay.fadeTarget=nil;overlay.blend=0
  overlay:SetScript('OnUpdate',nil);overlay:SetAlpha(0)
  hide(overlay)
 end
end
local function createSpawnOverlay(parent,anchor)
 local overlay=CreateFrame('Frame',nil,parent)
 overlay:SetAllPoints(anchor);overlay:EnableMouse(false)
 overlay.icons,overlay.used,overlay.painted,overlay.covered,overlay.projected={},0,{},{},{}
 overlay.blend=0;overlay:SetAlpha(0);overlay:Hide()
 return overlay
end
local function hoveredSpawn(overlay,anchor,zone)
 if not (shown(overlay)and GetCursorPosition) then return end
 local cx,cy=anchor:GetCenter()
 if not cx or not cy then return end
 local x,y=GetCursorPosition()
 local pixel=pixelUnit(anchor)
 x,y=x*pixel-cx,y*pixel-cy
 if zone then x,y=x+anchor:GetWidth()/2,y-anchor:GetHeight()/2 end
 if overlay.hitX==x and overlay.hitY==y then return overlay.hitEntry end
 local nearest,best=nil,(5*pixel)^2
 for i=1,overlay.used do
  local icon=overlay.icons[i]
  if icon.spawnEntry then
   local dx,dy=icon.spawnX-x,icon.spawnY-y
   local distance=dx*dx+dy*dy
   if distance<best then nearest,best=icon.spawnEntry,distance end
  end
 end
 overlay.hitX,overlay.hitY,overlay.hitEntry=x,y,nearest
 return nearest
end
local function nearSpawnPin(pin)
 if not GetCursorPosition or not shown(pin)then return end
 local x,y=pin:GetCenter()
 if not x or not y then return end
 local cursorX,cursorY=GetCursorPosition()
 local scale=pin:GetEffectiveScale()
 return math.abs(cursorX-x*scale)<=pin:GetWidth()*scale/2+5
    and math.abs(cursorY-y*scale)<=pin:GetHeight()*scale/2+5
end
local function singleQuestID(entry)
 local detail=entry.firstQuest or (entry.details and entry.details[1])
 return detail and detail.quest.id
end
local function sameSpawnQuests(a,b)
 if not a or not b then return false end
 if a==b then return true end
 if not a.members and not b.members then return singleQuestID(a)==singleQuestID(b)end
 if not a.members or not b.members or a.questCount~=b.questCount then return false end
 for id in pairs(a.members)do if not b.members[id]then return false end end
 return true
end
local spawnColors={
 {.97,.79,.50},{.45,.82,1},{.86,.66,1},{.58,.92,.66},
 {1,.57,.57},{1,.69,.94},{.76,.86,.43},{.52,.92,.85},
}
local sharedSpawn={color={1,1,.94}}
local otherSpawnColor={.72,.75,.77}
local function spawnColorKey(detail)
 local ref,source=detail.ref,detail.source
 return detail.quest.id..':'..ref.kind..ref.id..(source and ':'..source.kind..source.id or '')
end
local function miniDotColor(palette,entry)
 local color=palette.points[entry]
 if color then return color end
 local first
 for _,detail in ipairs(entry.details)do
  if detail.style=='objective'then
   local key=spawnColorKey(detail)
   if first and key~=first then color=sharedSpawn.color;break end
   first=key
  end
 end
 if not color then
  color=palette.groups[first]
  if not color then
   palette.count=palette.count+1
   color=spawnColors[palette.count]or otherSpawnColor
   if first then palette.groups[first]=color end
  end
 end
 palette.points[entry]=color
 return color
end
local function setSpawnColors(overlay,locations,entry)
 if overlay.colorLocations==locations and sameSpawnQuests(overlay.colorEntry,entry)then return end
 local groups,byKey,byPoint={},{},{}
 local function add(point,detail)
  local key=spawnColorKey(detail)
  local group=byKey[key]
  if not group then
   group={key=key};byKey[key]=group;groups[#groups+1]=group
  end
  local first=byPoint[point.key]
  if not first then byPoint[point.key]=group
  elseif first~=group then byPoint[point.key]=sharedSpawn end
 end
 local function include(id)
  for _,point in ipairs(locations[id]or{})do
   local found
   for _,detail in ipairs(point.details)do
    if detail.quest.id==id then add(point,detail);found=true end
   end
   if not found then add(point,point.members and point.members[id]or point.firstQuest)end
  end
 end
 if entry.members then for id in pairs(entry.members)do include(id)end
 else include(singleQuestID(entry))end
 table.sort(groups,function(a,b)return a.key<b.key end)
 for i,group in ipairs(groups)do
  group.color=spawnColors[i]or otherSpawnColor
 end
 overlay.colorLocations,overlay.colorEntry,overlay.spawnGroups=locations,entry,byPoint
end
local function sharesQuest(a,b)
 if not a or not b or a.tracking or b.tracking then return false end
 if a.members and b.members then
  for id in pairs(a.members)do if b.members[id]then return true end end
  return false
 end
 if a.members then return a.members[singleQuestID(b)]~=nil end
 if b.members then return b.members[singleQuestID(a)]~=nil end
 local id=singleQuestID(a)
 return id~=nil and id==singleQuestID(b)
end
local function dimUnrelatedPin(pin)
 local entry=pin.entry
 pin.questDimmed=hoveredQuest and entry and entry.style=='objective'and not sharesQuest(entry,hoveredQuest)
 paintPinAlpha(pin)
end
local function refreshQuestHover(pin,entry)
 local quest=entry and not (entry.tracking or entry.overviewOffer)and singleQuestID(entry)and entry or nil
 local changed=hoveredQuest~=quest and not sameSpawnQuests(hoveredQuest,quest)
 local previous=hoveredPin
 hoveredQuest=quest
 hoveredPin=quest and pin.questPinSize and pin or nil
 if changed then
  if world then for _,widget in ipairs(world.pins)do dimUnrelatedPin(widget)end end
  if mini then for _,widget in pairs(mini.byKey)do dimUnrelatedPin(widget)end end
 elseif previous~=hoveredPin then
  if previous then paintPinAlpha(previous)end
  if hoveredPin then paintPinAlpha(hoveredPin)end
 end
end
local pulsePeriod,pulseDuration=.85,2.55
local spawnHoverGrace=.4
local function clearPinPulse(view)
 if not view.pulsePins then return end
 for i,pin in ipairs(view.pulsePins)do pin:SetAlpha(1);view.pulsePins[i]=nil end
 view.pulseSince,view.pulseSample=nil,nil
end
local function stopWorldEffects(view)
 if not view then return end
 clearPinPulse(view)
 if view.questFade then view.questFade=nil;view:SetAlpha(1)end
 view.hoverLeave,view.hoverLeftAt=nil,nil
 view:SetScript('OnUpdate',nil)
end
local function worldEffectsTick(view,elapsed)
 if view.questFade then
  local time=math.min(.16,view.questFade+elapsed)
  view.questFade=time<.16 and time or nil
  view:SetAlpha(1-(1-time/.16)^2)
 end
 if view.pulseSince then
  local age=GetTime()-view.pulseSince
  local sample=math.floor(age*24)
  if age>=pulseDuration then clearPinPulse(view)
  elseif sample~=view.pulseSample then
   view.pulseSample=sample
   local alpha=.72+.28*math.cos(age*2*math.pi/pulsePeriod)
   for _,pin in ipairs(view.pulsePins)do pin:SetAlpha(alpha)end
  end
 end
 local leave=view.hoverLeave
 if leave then
  local expired=tipOwner~=leave or tipEntry~=leave.entry or not shown(leave)
  if not expired then
   local dot=hoveredSpawn(leave.questView.spawnOverlay,leave.questView,true)
   if dot or nearSpawnPin(leave)then
    view.hoverLeftAt=nil
    if dot and dot.key==leave.entry.key then dot=nil end
    if dot~=tipDot then pinTooltip(leave,nil,dot)end
   else
    local now=GetTime()
    view.hoverLeftAt=view.hoverLeftAt or now
    expired=now-view.hoverLeftAt>=spawnHoverGrace
   end
  end
  if expired then
   view.hoverLeave,view.hoverLeftAt=nil,nil
   if tipOwner==leave then dismiss(leave.questView)end
  end
 end
 if not (view.questFade or view.pulseSince or view.hoverLeave)then view:SetScript('OnUpdate',nil)end
end
local function hideZoneSpawns(view,animate)
 clearSpawnOverlay(view.spawnOverlay,animate)
end
dismiss=function(parent)
 if (parent==world and activeTip==worldTip or parent==mini and activeTip==miniTip)and tipOwner then
  if parent==world then
   world.pinHost.hoverLeave,world.pinHost.hoverLeftAt=nil,nil
   hideZoneSpawns(world,true)
  else
   mini.expandedPin=nil
   if mini.focusRing then mini.focusRing:Hide();mini.focusRing.source=nil end
   clearSpawnOverlay(mini.spawnOverlay,true)
  end
  hide(activeTip);tipOwner,tipEntry,activeTip,tipDot=nil,nil,nil,nil
  refreshQuestHover()
 end
end
local function hideMiniGuide(view)
 local guide=view.guide
 if tipOwner==guide and guide then dismiss(view)end
 hide(guide)
 view.motion.guideAt=nil
end
local function closeStack()
 local stack=world and world.stack
 if not stack or not stack.owner then return end
 if tipOwner and tipOwner:GetParent()==stack then dismiss(world)end
 stack.owner,stack.source,stack.members=nil,nil,nil
 for _,row in ipairs(stack.rows)do row.entry,row.detail=nil,nil end
 stack:Hide()
end
local function releaseMiniPin(view,pin)
 if pin.entry then view.byKey[pin.entry.key]=nil end
 view.fading[pin]=nil
 pin.entry,pin.fadeTarget,pin.waitForZoom=nil,nil,nil
 if view.spawnOverlay then view.spawnOverlay.covered[pin]=nil end
 pin.spawnCover,pin.questDimmed=nil,nil
 if hoveredPin==pin then hoveredPin=nil end
 hide(pin)
end
local function miniFadeTick(view,elapsed)
 for pin in pairs(view.fading)do
  local time=math.min(.16,pin.fadeElapsed+elapsed)
  local progress=1-(1-time/.16)^2
  pin.fadeElapsed=time
  pin:SetAlpha(pin.fadeFrom+(pin.fadeTarget-pin.fadeFrom)*progress)
  if time==.16 then
   if pin.fadeTarget==0 then releaseMiniPin(view,pin)
   else view.fading[pin]=nil end
  end
 end
 if not next(view.fading)then
  view:SetScript('OnUpdate',nil)
  if not next(view.byKey)then hide(view)end
 end
end
local function fadeMiniPin(pin,target)
 if pin.fadeTarget==target then return end
 pin.fadeFrom,pin.fadeTarget,pin.fadeElapsed=pin:GetAlpha(),target,0
 mini.fading[pin]=true
 mini:SetScript('OnUpdate',miniFadeTick)
end
local function updateFocusPulse(button)
 local elapsed=GetTime()-button.focusSince
 button:SetAlpha(.75+.25*math.cos(elapsed*math.pi/1.4))
end
local function setFocusPulse(button,enabled)
 if enabled then
  if button.focusSince then return end
  button.focusSince=GetTime()
  updateFocusPulse(button)
  button:SetScript('OnUpdate',updateFocusPulse)
 elseif button.focusSince then
  button.focusSince=nil
  button:SetScript('OnUpdate',nil)
  button:SetAlpha(1)
 end
end
function V.HideWorldPins()
 closeStack()
 dismiss(world)
 if world then
  hideZoneSpawns(world)
  world.spawnLocations=nil
  stopWorldEffects(world.pinHost);hide(world.pinHost)
 end
end
local function syncLootLayout(view)
 if E.DungeonLootLoader then
  E.DungeonLootLoader.QuestControls(view,view and (shown(view.dungeonToggle)and view.dungeonToggle
   or shown(view.visibility)and view.visibility or view.filter))
 end
end
function V.HideWorld()
 V.HideWorldPins()
 if world then
  setFocusPulse(world.filter,false)
  hide(world.dungeonTip)
  hide(world.dungeonDropdown)
 end
 hide(world)
 syncLootLayout(nil)
end
function V.ClearNativeMini()
 if mini then
  if mini.nativePins then mini.nativeRevision=mini.nativeRevision+1 end
  mini.nativePins,mini.nativeUnit,mini.nativeUnitLabel,mini.nativeEntry=nil,nil,nil,nil
  for i=#mini.nativeLabels,1,-1 do mini.nativeLabels[i]=nil end
  for key in pairs(mini.nativeRefs)do mini.nativeRefs[key]=nil end
 end
end
function V.HideMini()
 dismiss(mini)
 if mini then
  mini.markerPress=nil
  hideMiniGuide(mini)
  if mini.guide then mini.guide.entry,mini.guide.detail,mini.guide.tipDetail=nil,nil,nil end
  mini.motion.guideTargets,mini.motion.guideTarget=nil,nil
  mini.motion.range,mini.motion.zoom,mini.motion.zoomAt=nil,nil,nil
  mini.motion.entries,mini.motion.token=nil,nil
  if mini.selection.entries then for i=#ranked,1,-1 do ranked[i]=nil end end
  mini.selection.entries,mini.selection.dotPalette,mini.selection.dots=nil,nil,nil
  mini.expandedPin=nil
  clearSpawnOverlay(mini.spawnOverlay)
  if mini.spawnOverlay then mini.spawnOverlay.locations,mini.spawnOverlay.points=nil,nil end
 end
 V.ClearNativeMini()
 if mini and (mini:IsShown()or next(mini.byKey))then
  for _,pin in ipairs(mini.pins)do releaseMiniPin(mini,pin)end
  mini:SetScript('OnUpdate',nil);hide(mini)
 end
end
function V.Hide()
 V.HideWorld();V.HideMini()
end
function V.Release()
 if V.ShowDungeonLevels then V.ShowDungeonLevels(false)end
 if V.CloseDungeonDetails then V.CloseDungeonDetails()end
 V.Hide()
 V.ClearWorldCache()
 if world then for _,widget in ipairs(world.pins)do widget.entry=nil end end
 if mini then for _,widget in ipairs(mini.pins)do widget.entry=nil end end
 ranked={}
end
function V.Token()
 local token=GetMapInfo()
 if not D.Map(token)and GetCurrentMapAreaID then
  token=D.MapToken(GetCurrentMapAreaID())or token
 end
 return token and token~='' and token or nil
end
function V.WorldScope()
 local token=V.Token()
 if GetCurrentMapContinent then
  local continent=GetCurrentMapContinent()
  if continent==0 then return 'world',nil,'world' end
  if continent==-1 then return end
  if token and not D.HasMap(token)and GetCurrentMapZone and GetCurrentMapZone()==0 then
   return 'continent:'..token,token,'continent'
  end
 end
 if not token then return end
 local floor=GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel()or 0
 return 'zone:'..token..(floor>0 and ':'..floor or ''),token
end
local function shiftHeld()
 local down=IsShiftKeyDown and IsShiftKeyDown()
 return down==true or down==1
end
local function watchQuestShift(tip)
 if tip==activeTip and tipOwner and shown(tipOwner)and tip.stormQuestShift~=shiftHeld()then
  pinTooltip(tipOwner,tipOwner==Minimap and tipEntry or nil,tipDot)
 end
end
local function createTip(name,parent)
 local tip=CreateFrame('GameTooltip',name,parent,'GameTooltipTemplate')
 tip:SetFrameStrata('TOOLTIP')
 tip:SetClampedToScreen(true)
 tip:EnableMouse(false)
 tip.stormQuestColumns=true
 tip:HookScript('OnHide',function(self)
  self:SetScript('OnUpdate',nil)
 end)
 tip:Hide()
 return tip
end
local ranks={[1]='Elite',[2]='Rare elite',[3]='Boss',[4]='Rare'}
local function coloredLevel(level)
 local color=GetQuestDifficultyColor and GetQuestDifficultyColor(level)
 if not color then return tostring(level)end
 return M.TooltipColor(level,color.r,color.g,color.b)
end
local function describeMob(low,high,rank)
 if not low or low<=0 then return end
 local level='Level '..coloredLevel(low)
 if high>low then level=level..'–'..coloredLevel(high)end
 return ranks[rank] and (level..' ('..ranks[rank]..')')or level
end
local function mobDescription(id)return describeMob(D.NPCStats(id))end
local function questTitle(detail)
 return M.TitleWithLevel(detail.quest,detail.style=='turnin')
end
local function questState(detail)
 if detail.style=='trackedStart'then return 'Tracked starter'end
 if detail.style=='trackedTurnIn'then return 'Tracked turn-in'end
 if detail.style=='turnin'then return 'Ready to turn in' end
 if detail.style=='handoff'then return detail.ref.kind=='O'and 'Interact with object'or 'Speak with NPC'end
 if detail.style=='start'then
  if detail.offer=='active'then return detail.quest.done and 'Ready to turn in'or 'In progress'end
  if detail.offer=='native'then return 'Quest offer'end
  return detail.offer=='upcoming'and 'Available soon'or 'Available'
 end
 local completion=detail.quest.completion
 local status=detail.style=='pending'and 'Incomplete'or 'In progress'
 return completion and (status..' · '..M.CompletionText(completion))or status
end
local function members(entry)
 local result={}
 for _,detail in pairs(entry.members)do result[#result+1]=detail end
 table.sort(result,function(a,b)
  local pa,pb=layers[a.style],layers[b.style]
  if pa~=pb then return pa>pb end
  local ta,tb=a.quest.title or '',b.quest.title or ''
  if ta~=tb then return ta<tb end
  return a.quest.id<b.quest.id
 end)
 return result
end
local function showsOnlyObjectiveCount(entry,quest)
 local line=quest.lines and #quest.lines==1 and quest.lines[1]
 if not line or not line.current or not line.count or line.count<=0 then return false end
 for _,detail in ipairs(entry.details)do
  if detail.ref.role=='P'or detail.line==line or detail.style=='turnin'or (entry.style=='pending'and detail.style=='pending')then return true end
 end
 return false
end
local function anchorMiniTooltip(tip,pin)
 local x=Minimap.GetCenter and Minimap:GetCenter()
 local center=UIParent.GetCenter and UIParent:GetCenter()
 local right=x and center and x*Minimap:GetEffectiveScale()<center*UIParent:GetEffectiveScale()
 tip:SetOwner(pin,'ANCHOR_NONE')
 tip:ClearAllPoints()
 tip:SetPoint(right and 'TOPLEFT'or 'TOPRIGHT',Minimap,right and 'TOPRIGHT'or 'TOPLEFT',right and 8 or -8,0)
end
local function expandZoneHover(pin)
 if InCombatLockdown()then return end
 local view=pin.questView
 local locations,entry=view.spawnLocations,pin.entry
 local overlay=view.spawnOverlay
 if not locations or not entry.exactSpawn then hideZoneSpawns(view);return end
 local width,height=view:GetWidth(),view:GetHeight()
 local pixel=pixelUnit(view)
 if overlay and overlay.zoneLocations==locations and overlay.zoneWidth==width and overlay.zoneHeight==height
    and overlay.zonePixel==pixel and sameSpawnQuests(overlay.entry,entry)then
  overlay.entry=entry
  coverSpawnPins(overlay,view.pins)
  paintSpawnFocus(overlay,tipOwner==pin and tipDot and tipDot.key or entry.key)
  fadeSpawnOverlay(overlay,1)
  return
 end
 local points,seen={},{}
 local function add(id)
  local row=locations[id]
  if not row then return end
  for _,spawn in ipairs(row)do
   local key=spawn.key
   if not seen[key]then
    seen[key]=true
    points[#points+1]=spawn
   end
  end
 end
 if entry.members then for id in pairs(entry.members)do add(id)end
 else add(entry.firstQuest.quest.id)end
 if #points<=1 then hideZoneSpawns(view);return end
 local visible={}
 for _,widget in ipairs(view.pins)do
  if widget.entry and widget:IsShown()then visible[widget.entry.key]=true end
 end
 local reveals
 for _,spawn in ipairs(points)do
  if not visible[spawn.key]then reveals=true;break end
 end
 if not reveals then hideZoneSpawns(view);return end
 if not overlay then overlay=createSpawnOverlay(view.pinHost,view);view.spawnOverlay=overlay end
 overlay.entry=entry
 overlay.zoneLocations,overlay.zoneWidth,overlay.zoneHeight,overlay.zonePixel=locations,width,height,pixel
 for key in pairs(overlay.painted)do overlay.painted[key]=nil end
 setSpawnColors(overlay,locations,entry)
 for i,spawn in ipairs(points)do
  paintSpawnIcon(overlay,i,spawn,view,'TOPLEFT',spawn.x*width/10000,-spawn.y*height/10000,pixel)
 end
 local level=view.pinHost:GetFrameLevel()
 if overlay:GetFrameLevel()~=level and not InCombatLockdown()then overlay:SetFrameLevel(level)end
 coverSpawnPins(overlay,view.pins)
 paintSpawnFocus(overlay,tipOwner==pin and tipDot and tipDot.key or entry.key)
 finishSpawnOverlay(overlay,#points)
end
local function appendStarter(tip,detail,description)
 if detail.offer=='active'then
  M.AppendObjectiveProgress(tip,detail.quest)
  if description then M.AppendSummary(tip,detail.quest)end
 elseif detail.ref.kind=='I'then
  M.AppendOffer(tip,detail.quest,nil,false,detail.offer)
  if detail.ref.name~=''then tip:AddLine('Starts from '..detail.ref.name,.85,.93,1,true)end
  if description then M.AppendSummary(tip,detail.quest)end
 else M.AppendOffer(tip,detail.quest,detail.ref,description,detail.offer)end
end
pinTooltip=function(pin,nativeEntry,dot)
 local ownerEntry=nativeEntry or pin.entry
 local entry=dot or ownerEntry
 local tip=pin.worldPin and worldTip or miniTip
 if not entry or not tip or not shown(pin)then return end
 if activeTip and activeTip~=tip then dismiss(activeTip==miniTip and mini or world)end
 M.RestoreTooltipFonts(tip)
 if pin.worldPin then tip:SetOwner(pin,dot and 'ANCHOR_CURSOR_RIGHT'or 'ANCHOR_RIGHT')else anchorMiniTooltip(tip,pin)end
 tip:ClearLines()
 local showObjectives=entry.pinQuest and not entry.members
 local canClick=pin.worldPin and not dot and not InCombatLockdown()
 local canIgnore=canClick and not entry.tracking and not entry.members
 local shifted=shiftHeld()
 local expanded=showObjectives and shifted
 local firstQuest=entry.details and entry.details[1] and entry.details[1].quest
 local chain,chainData,alternateChains
 if Chains and firstQuest and not entry.members then
  chain,chainData,alternateChains=Chains.ForQuest(firstQuest.id)
 end
 tip.stormQuestShift=shifted
 tip:SetScript('OnUpdate',(showObjectives or canIgnore or chain)and watchQuestShift or nil)
 tipOwner,tipEntry,activeTip,tipDot=pin,ownerEntry,tip,dot
 refreshQuestHover(pin,ownerEntry)
 if dot then paintSpawnFocus(pin.questView.spawnOverlay,dot.key)
 elseif pin.worldPin then expandZoneHover(pin)
 elseif pin.questView and pin.questView==mini then expandHover(pin)end
 if entry.overviewOffer and entry.members then
  tip:SetText(entry.zone)
  local color=entry.offer
  M.AddTooltipRow(tip,'Quest offers',tostring(entry.questCount),.9,.91,.94,color.r,color.g,color.b)
  if entry.offerHub and entry.offerHub~=''then tip:AddLine('Near '..entry.offerHub,.83,.87,.92,true)end
  if canClick then tip:AddLine('Click to see quests',.65,.79,1,true)end
  tip:Show();return
 end
 if entry.tracking then
  tip:SetText(L.trackByKey[entry.symbol][2],.76,.88,1)
  for _,record in ipairs(entry.tracked)do
   local info=describeMob(record.low,record.high,record.rank)
   local requirement=tonumber(record.condition)
   if requirement and requirement>0 then
    info=(entry.symbol=='chests'and 'Lockpicking 'or 'Requires skill ')..requirement
   end
   M.AddTooltipRow(tip,record.name,info,.86,.91,1,unpack(M.targetColor))
  end
  if entry.symbol=='coins'then tip:AddLine('Turn in to Altadena in Booty Bay',.85,.9,.95,true)end
  tip:Show();return
 end
 if entry.members then
  tip:SetText(entry.zone or ('%d quests'):format(entry.questCount))
  for i,detail in ipairs(members(entry))do
   local r,g,b=M.TitleColor(detail.quest)
   local state=questState(detail)
   if not nativeEntry and not entry.overview and D.AlternateTurnIn(detail.ref)then state='Possible turn-in location'end
   local title=questTitle(detail)
   local route=Chains and Chains.ForQuest(detail.quest.id)
   if route then title=Chains.MarkTitle(title,route)end
   M.AddTooltipRow(tip,title,state,.81,.83,.86,r,g,b)
   if nativeEntry and i<=3 then
   if detail.style=='start'or detail.style=='trackedStart'then appendStarter(tip,detail,true)
   elseif detail.style=='trackedTurnIn'then M.AppendObjective(tip,detail)
   elseif detail.style=='turnin'or detail.style=='pending'then M.AppendObjectiveProgress(tip,detail.quest)
    else M.AppendObjective(tip,detail)end
   end
  end
  if canClick then tip:AddLine('Click to expand',.65,.79,1,true)end
  if canClick and entry.trackedStyle then tip:AddLine('Right-click to clear tracking',.65,.79,1,true)end
  tip:Show();return
 end
 if entry.zone then tip:SetText(entry.zone)end
 local lastQuest,lastRef
 for i,detail in ipairs(entry.details)do
  local quest=detail.quest
  if lastQuest~=quest.id then
   local r,g,b=M.TitleColor(quest)
   local title=questTitle(detail)
   if i==1 and not entry.zone then tip:SetText(title,r,g,b)
   else tip:AddLine(title,r,g,b,true)end
  end
  if detail.style=='start'or detail.style=='trackedStart'then
   if lastQuest~=quest.id then appendStarter(tip,detail,i<=3)end
  elseif lastRef~=detail.ref or lastQuest~=quest.id then
   M.AppendObjective(tip,detail)
   if not nativeEntry and not entry.overview and D.AlternateTurnIn(detail.ref)then
    tip:AddLine('Possible turn-in location',.80,.82,.85,true)
   end
   if detail.style=='objective'and detail.ref.kind=='U'and not detail.source then
    local info=mobDescription(detail.ref.id)
    if info then tip:AddLine(info,.77,.8,.85,true)end
   end
   if lastQuest~=quest.id and (detail.style=='turnin'or entry.style=='pending'and detail.style=='pending')then
    M.AppendObjectiveProgress(tip,quest)
   end
  end
  local source=detail.source
  if source then
   local name=source.name~=''and source.name or ('Source #%d'):format(source.id)
   local rate,known=D.SourceRate(detail.ref,source.kind,source.id)
   if detail.ref.kind=='I'and (source.kind=='U'or source.kind=='O')then
    if not known then rate=source.rate
    elseif source.exact and rate~=source.rate then rate=nil end
   end
   local chance=M.DropChance(rate)
   local info=source.kind=='U'and mobDescription(source.id)
   if source.kind=='V'then info='Vendor'end
   if info and source.kind=='U'then
    M.AddTooltipRow(tip,name,nil,nil,nil,nil,unpack(M.targetColor))
    M.AddTooltipRow(tip,info,chance,.48,.83,1,.82,.86,.92)
   else
    M.AddTooltipRow(tip,name,info or chance,.85,.93,1,unpack(M.targetColor))
   end
  end
  lastQuest,lastRef=quest.id,detail.ref
 end
 local extra=entry.count-#entry.details
 local quest=entry.details[1]and entry.details[1].quest
 if quest and quest.completion and not showsOnlyObjectiveCount(entry,quest)then
  local r,g,b=M.CompletionColor(quest.completion)
  M.AddTooltipRow(tip,'Quest progress',M.CompletionText(quest.completion),r,g,b)
 end
 if extra>0 then tip:AddLine((entry.overview and '%d more quests'or '%d more at this location'):format(extra),.73,.75,.78,true)end
 if trackedEndpoint(entry.style)or showObjectives then
  if showObjectives then
   if expanded then M.AppendSummary(tip,quest)
   else tip:AddLine(chain and 'Shift for objectives and chain' or 'Shift for objectives',.65,.79,1,true)end
  end
  if canClick and (entry.overview or showObjectives)and not (shifted and canIgnore)then
   tip:AddLine(entry.overview and 'Click to open zone map'or 'Click to focus',.65,.79,1,true)
  end
  if canClick and (entry.trackedStyle or trackedEndpoint(entry.style))then tip:AddLine('Right-click to clear tracking',.65,.79,1,true)end
 end
 if chain then
  Chains.Append(tip,firstQuest.id,chain,chainData,alternateChains,shifted)
  if not shifted and not showObjectives then tip:AddLine('Shift for the quest chain',.65,.79,1,true)end
 end
 if canIgnore and shifted then tip:AddLine('Shift-click to ignore quest',.65,.79,1,true)end
 tip:Show()
end
local function showStackRows(stack)
 for i,row in ipairs(stack.rows)do
  local detail=stack.members[i+stack.offset]
  row.detail=detail
  if detail then
   row.entry={details={detail},count=1,pinQuest=detail.style~='start'and detail.quest.id or nil,
    overview=stack.source.overview,mapToken=stack.source.mapToken}
   row.icon:SetTexture(art[M.Symbol(detail)])
   row.icon:SetVertexColor(detail.r or 1,detail.g or 1,detail.b or 1)
   local ready=detail.style=='turnin'
   local title=M.TitleWithLevel(detail.quest,false)
   local width=ready and 210 or 264
   row.name:SetWidth(width)
   row.name:SetText(E.FitUnitName and E.FitUnitName(row.name,title,width)or title)
   if ready then row.ready:Show()else row.ready:Hide()end
   local r,g,b=M.TitleColor(detail.quest);row.name:SetTextColor(r,g,b)
   row:Show()
  else row.entry=nil;row:Hide()end
 end
 stack:SetHeight(34+math.min(#stack.members,#stack.rows)*23)
end
local function toggleStack(pin)
 if InCombatLockdown()then return end
 local stack=world.stack
 if stack and stack.owner==pin then closeStack();return end
 closeStack();dismiss(world)
 if not stack then
  stack=CreateFrame('Frame',nil,world)
  stack:SetFrameStrata('DIALOG');stack:SetClampedToScreen(true);stack:EnableMouse(true)
  stack:SetWidth(310)
  stack:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12,
   insets={left=3,right=3,top=3,bottom=3}})
  stack:SetBackdropColor(.07,.06,.06,1)
  stack.heading=stack:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  stack.heading:SetPoint('TOPLEFT',stack,'TOPLEFT',10,-10)
  local close=CreateFrame('Button',nil,stack,'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT',stack,'TOPRIGHT',2,1);close:SetScript('OnClick',closeStack)
  stack.rows={}
  for i=1,8 do
   local row=CreateFrame('Button',nil,stack)
   row:SetSize(290,23);row:SetPoint('TOPLEFT',stack,'TOPLEFT',10,-29-(i-1)*23)
   row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestLogTitleHighlight]],'ADD')
   row.worldPin,row.questView=true,world
   row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetWidth(17);row.icon:SetHeight(17)
   row.icon:SetPoint('LEFT',row,'LEFT',1,0)
   row.name=row:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
   row.name:SetPoint('LEFT',row.icon,'RIGHT',5,0);row.name:SetJustifyH('LEFT');row.name:SetWordWrap(false)
   row.ready=row:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
   row.ready:SetPoint('RIGHT',row,'RIGHT',-4,0);row.ready:SetText('Ready');row.ready:SetTextColor(1,.83,.15)
   row:SetScript('OnEnter',function(self)pinTooltip(self)end)
   row:SetScript('OnLeave',function(self)if tipOwner==self then dismiss(world)end end)
   row:SetScript('OnClick',function(self)
    local detail=self.detail
    if not detail then return end
    if shiftHeld()then L.IgnoreQuest(detail.quest)
    elseif detail.style=='start'then pinTooltip(self)
    elseif not InCombatLockdown()then
     local entry=self.entry
     closeStack();E.Questing.Focus(detail.quest.id,entry.overview~=nil,entry.mapToken)
    end
   end)
   stack.rows[i]=row
  end
  stack:EnableMouseWheel(true)
  stack:SetScript('OnMouseWheel',function(self,delta)
   dismiss(world)
   self.offset=math.max(0,math.min(self.offset-delta,#self.members-#self.rows))
   showStackRows(self)
  end)
  world.stack=stack
 end
 stack.owner,stack.source,stack.members,stack.offset=pin,pin.entry,members(pin.entry),0
 stack.heading:SetText(pin.entry.overviewOffer and pin.entry.zone or 'Quests at this location')
 stack:ClearAllPoints();stack:SetPoint('TOPLEFT',pin,'TOPRIGHT',6,4)
 showStackRows(stack);stack:Show()
end
local function pin(parent,isWorld,view)
 local button=CreateFrame(isWorld and 'Button'or 'Frame',nil,parent)
 button.worldPin=isWorld
 button.questView=view or parent
 button:EnableMouse(isWorld)
 button.icon=button:CreateTexture(nil,'ARTWORK');button.icon:SetAllPoints(button)
 if isWorld then
  button:SetSize(17,17)
  button.count=button:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall')
  button.count:SetShadowColor(0,0,0,1);button.count:SetShadowOffset(1,-1)
  button:RegisterForClicks('LeftButtonUp')
  button:SetScript('OnEnter',function(self)
   if parent.hoverLeave==self and tipOwner==self and tipEntry==self.entry and not tipDot and shown(worldTip)then
    parent.hoverLeftAt=nil
    return
   end
   parent.hoverLeave,parent.hoverLeftAt=nil,nil
   pinTooltip(self)
  end)
  button:SetScript('OnLeave',function(self)
   if tipOwner~=self then return end
   local overlay=self.questView.spawnOverlay
   if overlay and overlay.entry==tipEntry and overlay:IsShown()then
    parent.hoverLeave=self
    parent:SetScript('OnUpdate',worldEffectsTick)
   else dismiss(self.questView)end
  end)
  button:SetScript('OnClick',function(self,mouseButton)
   if InCombatLockdown()then return end
   local entry=self.entry
   if mouseButton=='RightButton'then
    if E.Questing.ClearDungeonMarker(entry)then dismiss(world)end
  elseif entry and shiftHeld()and not entry.tracking then
   if entry.members then toggleStack(self)
   else
    local detail=entry.firstQuest or (entry.details and entry.details[1])
    if detail then L.IgnoreQuest(detail.quest)end
   end
   elseif entry and trackedEndpoint(entry.style)and entry.overview then E.Questing.OpenStarterZone(entry.mapToken)
   elseif entry and entry.members then toggleStack(self)
   elseif entry and entry.pinQuest and not InCombatLockdown()then
    E.Questing.Focus(entry.pinQuest,entry.overview~=nil,entry.mapToken)
   end
  end)
 else button:SetSize(13,13)end
 return button
end
local function viewport(canvas,isWorld)
 local view=CreateFrame('Frame',nil,canvas)
 view:SetAllPoints(canvas)
 view:EnableMouse(false)
 view:SetFrameLevel(canvas:GetFrameLevel()+2)
 view.pins={}
 if not isWorld then view.stormMinimapOverlay=true end
 return view
end
local function updateWorldPinLevel(view)
 if InCombatLockdown()then return end
 local level=view.canvas:GetFrameLevel()+2
 if shown(WorldMapPOIFrame)then level=math.max(level,WorldMapPOIFrame:GetFrameLevel()+2)end
 if view.pinHost:GetFrameLevel()~=level then view.pinHost:SetFrameLevel(level)end
end
local function worldView()
 local canvas=WorldMapButton or WorldMapDetailFrame
 if not canvas or not shown(WorldMapFrame)then return end
 if world and world.canvas==canvas then
  updateWorldPinLevel(world)
  return world
 end
 if InCombatLockdown()then return end
 V.HideWorld()
 world=viewport(canvas,true);world.canvas=canvas
 canvas:HookScript('OnMouseUp',closeStack)
 world.pinHost=CreateFrame('Frame',nil,world)
 world.pinHost:SetAllPoints(world);world.pinHost:EnableMouse(false);world.pinHost:Hide()
 worldTip=worldTip or createTip('StormUIQuestWorldMapTooltip',WorldMapFrame)
 if WorldMapTooltip then worldTip:SetFrameLevel(WorldMapTooltip:GetFrameLevel()+1)end
 world.filter=CreateFrame('Button',nil,world,'UIPanelButtonTemplate')
 world.filter:SetPoint('TOPLEFT',world,'TOPLEFT',9,-9)
 world.filter:SetSize(128,22)
 world.filter:SetScript('OnClick',function()
  if not InCombatLockdown()then E.Questing.ToggleFocusMode()end
 end)
 world.visibility=CreateFrame('Button',nil,world,'UIPanelButtonTemplate')
 world.visibility:SetPoint('LEFT',world.filter,'RIGHT',5,0)
 world.visibility:SetSize(112,22)
 world.visibility:SetScript('OnClick',function()E.Questing.ToggleMapPins()end)
 world.limit=world:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 world.limit:SetPoint('LEFT',world.visibility,'RIGHT',8,0)
 updateWorldPinLevel(world)
 return world
end
function V.ShowWorldControls(focus,watched,hidden,preservePins,controlsEnabled,pinScope)
 local view=worldView()
 if not view then return end
 view.filter:SetText(focus and 'Clear quest focus'or watched and 'Watched quests'or 'All active quests')
 view.visibility:SetText(hidden and 'Show quest pins'or 'Hide quest pins')
 local dungeonOnly=view.dungeonName and (pinScope==false or view.dungeonChart)
 if controlsEnabled==false or dungeonOnly then view.filter:Hide()else view.filter:Show()end
 if controlsEnabled==false or pinScope==false or dungeonOnly then view.visibility:Hide()else view.visibility:Show()end
 if view.dungeonName and view.dungeonToggle then
  local toggle=view.dungeonToggle
  local anchor=view.visibility:IsShown()and view.visibility or view.filter:IsShown()and view.filter
  if toggle.anchor~=anchor then
   toggle:ClearAllPoints()
   if anchor then toggle:SetPoint('LEFT',anchor,'RIGHT',6,0)
   else toggle:SetPoint('TOPLEFT',view,'TOPLEFT',9,-9)end
   toggle.anchor=anchor
  end
 end
 setFocusPulse(view.filter,focus and controlsEnabled~=false)
 if hidden and not preservePins then V.HideWorldPins();view.limit:SetText('')end
 if not view:IsShown()and (not InCombatLockdown()or not protected(view))then view:Show()end
 syncLootLayout(view)
 return view
end
do
local rowLimit,rowHeight,minDetailWidth=6,21,148
local function compactMap()
 return shown(WorldMapFrameMiniBorderRight) or (WORLDMAP_SETTINGS and WORLDMAP_WINDOWED_SIZE
  and WORLDMAP_SETTINGS.size==WORLDMAP_WINDOWED_SIZE)
end
local questStatuses={
 notStarted={'Available',.77,.79,.84},
 unknown={'Availability unknown',.77,.79,.84},
 unavailable={'Unavailable',.66,.68,.73},
 active={'In progress',.48,.81,1},
 ready={'Ready to turn in',1,.84,.38},
 completed={'Completed',.50,.88,.61},
}
local questStatusIcons={
 active=[[Interface\GossipFrame\IncompleteQuestIcon]],
 ready=[[Interface\RaidFrame\ReadyCheck-Ready]],
 completed=[[Interface\RaidFrame\ReadyCheck-Ready]],
}
local function hideZoneMapHint()
 local tip,drop=WorldMapTooltip,WorldMapZoneMinimapDropDown
 if not tip or not drop or not tip.GetOwner then return end
 local owner=tip:GetOwner()
 if owner and (owner==drop or owner:GetParent()==drop)then tip:Hide()end
end
local function dungeonRewards(tip,details)
 if not details then return end
 local fixed,choices,money,experience=details[2],details[3],details[4],details[6]or 0
 local spell=details[5] and details[5]>0 and GetSpellInfo and GetSpellInfo(details[5])
 local hasRewards=#fixed>0 or #choices>0 or money>0 or spell or experience>0
 if not hasRewards then return end
 tip:AddLine(' ')
 tip:AddLine('Rewards',1,.82,.25)
 for _,reward in ipairs(fixed)do
  local name=GetItemInfo and GetItemInfo(reward[1])or reward[3]
  tip:AddLine((reward[2]>1 and reward[2]..' × 'or '')..name,.92,.94,.97,true)
 end
 if money>0 then
  local value=GetCoinTextureString and GetCoinTextureString(money)or ('%d copper'):format(money)
  tip:AddLine(value,.92,.94,.97,true)
 end
 if spell then tip:AddLine(spell,.92,.94,.97,true)end
 if experience>0 then tip:AddLine(('%d base XP'):format(experience),.92,.94,.97,true)end
 if #choices>0 then
  tip:AddLine('Choose one',.80,.83,.9)
  for _,reward in ipairs(choices)do
   local name=GetItemInfo and GetItemInfo(reward[1])or reward[3]
   tip:AddLine((reward[2]>1 and reward[2]..' × 'or '')..name,.92,.94,.97,true)
  end
 end
end
local function appendDungeonPrerequisites(tip,prior,state)
 tip:AddLine(state=='missing'and 'Missing prerequisites'or 'Prerequisites',1,.82,.38)
 local prefix=''
 for rule in prior:gmatch('[^;]+')do
  local mode=rule:sub(1,1)
  local names={}
  for id in rule:gmatch('%d+')do
   local quest=D.Quest(tonumber(id),true)
   names[#names+1]=quest and quest.title or ('Quest #%s'):format(id)
  end
  local action=(mode=='@'or mode=='^')and 'Have active'or 'Complete'
  local separator=(mode=='&'or mode=='^')and ' and 'or ' or '
  tip:AddLine(prefix..action..' '..table.concat(names,separator),.88,.88,.9,true)
  prefix='Or '
 end
end
local function partyCounts(status,id)
 local active,ready=0,0
 local function count(row)
  if row.state=='a'then active=active+1 else ready=ready+1 end
 end
 for _,peer in ipairs(status and status.peers or {})do
  if peer.rows then
   if id then
    if peer.rows[id]then count(peer.rows[id])end
   else for _,row in pairs(peer.rows)do count(row)end end
  end
 end
 return active,ready
end
local function appendDungeonParty(tip,party,id)
 if not party or #party.peers==0 then return end
 tip:AddLine('Party quest progress',.66,.79,1)
 for _,peer in ipairs(party.peers)do
  local row=peer.rows and peer.rows[id]
  local label=not peer.rows and 'Report pending'
   or not row and 'No active or ready quest'
   or row.state=='r'and 'Ready to turn in'
   or row.percent and ('Active · %d%%'):format(row.percent)or 'Active · progress unknown'
  M.AddTooltipRow(tip,peer.name,label,.80,.85,.94)
 end
end
local function appendDungeonDetails(tip,offer,full,party)
 local quest,ref,point=offer.quest,offer.ref,offer.point
 M.AppendOffer(tip,quest,ref and ref.kind~='I'and ref or nil,false,offer.state)
 if ref and ref.kind=='I'and ref.name~=''then tip:AddLine('Starts from '..ref.name,.85,.93,1,true)end
 if point then
  M.AddTooltipRow(tip,'Start in',('%s · %.0f, %.0f'):format(point.map[3],point.x/100,point.y/100),.95,.85,.55)
 elseif offer.event then
  M.AddTooltipRow(tip,'Starts inside',offer.event.instance,.95,.85,.55)
  if offer.event.instructions then tip:AddLine(offer.event.instructions,.82,.85,.9,true)end
 end
 if offer.finish then
  local finish=offer.finish.point
  M.AddTooltipRow(tip,'Turn in at',('%s · %.0f, %.0f'):format(finish.map[3],finish.x/100,finish.y/100),.57,.94,.67)
 end
 local status=questStatuses[offer.status]
 tip:AddLine(status[1],status[2],status[3],status[4])
 if offer.reason then tip:AddLine(offer.reason,.88,.88,.9,true)end
 if offer.prerequisites then appendDungeonPrerequisites(tip,offer.prerequisites,offer.needsPrior)end
 local starter=offer.prerequisiteStarter
 if starter then
  local point=starter.point
  local where=point and ('%s · %.0f, %.0f'):format(point.map[3],point.x/100,point.y/100)or starter.event.instance
  tip:AddLine('Start '..starter.quest.title..' in '..where,.66,.79,1,true)
 elseif offer.missingStep then tip:AddLine('Prerequisite data unavailable',.88,.88,.9,true)end
 if offer.mapHidden and not offer.partyOnly then tip:AddLine('Hidden from map pins',.68,.70,.75,true)end
 if offer.progress then M.AppendObjectiveProgress(tip,offer.progress)end
 appendDungeonParty(tip,party,quest.id)
 M.AppendSummary(tip,quest)
 local details=D.DungeonDetails(quest.id)
 if full and details and details[1]~=''then
  tip:AddLine(' ')
  tip:AddLine(M.QuestText(details[1]),.92,.91,.88,true)
 elseif full and not D.OfferText(quest.id)then
  local heading
  for _,objective in ipairs(quest.refs)do
   if objective.role=='A'then
    if not heading then tip:AddLine(' ');tip:AddLine('Objectives',1,.82,.25);heading=true end
    local detail={quest=quest,ref=objective,style='objective'}
    local label,value=M.Description(detail)
    if not value and objective.count>1 then value='× '..objective.count end
    M.AddTooltipRow(tip,label,value,.80,.85,.94)
   end
  end
 end
 dungeonRewards(tip,details)
end
local function showDungeonTooltip(row)
 local view,offer=row.questMap,row.offer
 if not offer or shown(view.dungeonDetails)then return end
 hideZoneMapHint()
 local tip=view.dungeonTip
 if not tip then
  if InCombatLockdown()then return end
  tip=createTip('StormUIDungeonQuestTooltip',WorldMapFrame)
  view.dungeonTip=tip
 end
 local quest=offer.quest
 tip:SetOwner(row,'ANCHOR_RIGHT');tip:ClearLines()
 tip:SetText(M.TitleWithLevel(quest),M.TitleColor(quest))
 appendDungeonDetails(tip,offer,false,view.dungeonPanel.party)
 local chain,data,alternates
 if Chains then chain,data,alternates=Chains.ForQuest(quest.id)end
 local shifted=shiftHeld()
 if chain then
  Chains.Append(tip,quest.id,chain,data,alternates,shifted)
  if not shifted then tip:AddLine('Shift for the quest chain',.65,.79,1,true)end
  tip:SetScript('OnUpdate',function(self)
   if shifted~=shiftHeld()then showDungeonTooltip(self:GetOwner())end
  end)
 else tip:SetScript('OnUpdate',nil)end
 tip:AddLine('Left-click for full details',.66,.79,1)
 if not offer.mapHidden then tip:AddLine('Shift-click to hide its map pins',.66,.79,1)end
 if not offer.mapHidden and offer.prerequisiteStarter then
  tip:AddLine('Right-click to locate '..offer.prerequisiteStarter.quest.title,.66,.79,1,true)
 elseif not offer.mapHidden and offer.status=='notStarted'and offer.point then
  tip:AddLine(E.Questing.IsDungeonStartTracked(quest.id)and 'Right-click to stop tracking the starter'
   or 'Right-click to track the starter',.66,.79,1)
 elseif not offer.mapHidden and offer.status=='notStarted'and offer.event then tip:AddLine('Right-click for starter location',.66,.79,1)
 elseif not offer.mapHidden and offer.status=='ready'and offer.finish then
  tip:AddLine(E.Questing.IsDungeonTurnInTracked(quest.id)and 'Right-click to stop tracking the turn-in'
   or 'Right-click to track the turn-in',.66,.79,1)
 end
 tip:Show()
end
local function hideDungeonTooltip(row)
 local tip=row.questMap.dungeonTip
 if tip and tip:GetOwner()==row then hide(tip)end
end
function V.CloseDungeonDetails()
 if world then hide(world.dungeonDetails)end
end
local function createDungeonDetails(view)
 local pane=CreateFrame('Frame',nil,view)
 pane:SetFrameStrata('DIALOG');pane:EnableMouse(true)
 pane:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 pane:SetBackdropColor(.065,.06,.055,.96)
 local close=CreateFrame('Button',nil,pane,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',pane,'TOPRIGHT',1,1);close:SetScript('OnClick',function()pane:Hide()end)
 pane:HookScript('OnHide',function()syncLootLayout(view)end)
 pane.title=pane:CreateFontString(nil,'OVERLAY','GameFontNormal')
 pane.title:SetPoint('TOPLEFT',pane,'TOPLEFT',12,-10);pane.title:SetPoint('RIGHT',close,'LEFT',-1,0)
 pane.title:SetJustifyH('LEFT')
 if pane.title.SetWordWrap then pane.title:SetWordWrap(false)end
 local scroll=CreateFrame('ScrollFrame','StormUIDungeonDetailsScroll',pane,'UIPanelScrollFrameTemplate')
 scroll:SetPoint('TOPLEFT',pane,'TOPLEFT',12,-30);scroll:SetPoint('BOTTOMRIGHT',pane,'BOTTOMRIGHT',-27,11)
 scroll:EnableMouseWheel(true)
 local content=CreateFrame('Frame',nil,scroll)
 content:SetHeight(1);scroll:SetScrollChild(content)
 local text=content:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 text:SetPoint('TOPLEFT',content,'TOPLEFT');text:SetJustifyH('LEFT')
 if text.SetWordWrap then text:SetWordWrap(true)end
 pane.scroll,pane.content,pane.body=scroll,content,text
 return pane
end
local function sizeDungeonDetails(panel,pane)
 local view=panel.questMap
 local space=view.canvas:GetWidth()-panel:GetWidth()-25
 local below=space<minDetailWidth
 local width=math.min(290,below and view.canvas:GetWidth()-18 or space)
 local top=36+(below and panel:GetHeight()+7 or 0)
 local room=view.canvas:GetHeight()-top-10
 if width<130 or room<76 then pane:Hide();return end
 if pane.below~=below then
  pane.below=below
  pane:ClearAllPoints()
  pane:SetPoint('TOPLEFT',panel,below and 'BOTTOMLEFT' or 'TOPRIGHT',below and 0 or 7,below and -7 or 0)
 end
 if pane:GetWidth()~=width then
  pane:SetWidth(width);pane.content:SetWidth(width-41);pane.body:SetWidth(width-41)
 end
 local height=pane.body.GetStringHeight and pane.body:GetStringHeight()or pane.body:GetHeight()
 pane.content:SetHeight(math.max(1,height+4))
 pane:SetHeight(math.min(room,math.max(92,math.min(270,height+45))))
 return true
end
local function dungeonPageSize(panel)
 local canvas=panel.questMap.canvas
 local room=canvas:GetHeight()-36-10-33-22
 if canvas:GetWidth()-panel:GetWidth()-25<minDetailWidth then room=room-83 end
 return math.max(1,math.min(rowLimit,math.floor(room/rowHeight)))
end
local function paintDungeonDetails(pane,offer,resetScroll)
 local lines={}
 local sink={GetName=function()end}
 function sink:AddLine(text,r,g,b)
  lines[#lines+1]=r and M.TooltipColor(text,r,g,b)or text
 end
 local panel=pane:GetParent().dungeonPanel
 appendDungeonDetails(sink,offer,true,panel.party)
 pane.questID,pane.status,pane.progress=offer.quest.id,offer.status,offer.progress
 pane.party=panel.party
 pane.reason,pane.needsPrior,pane.mapHidden=offer.reason,offer.needsPrior,offer.mapHidden
 pane.prerequisites=offer.prerequisites
 pane.title:SetText(M.TitleWithLevel(offer.quest))
 pane.body:SetText(#lines>0 and table.concat(lines,'\n')or 'Quest details unavailable.')
 if not sizeDungeonDetails(panel,pane)then return end
 pane:Show()
 if resetScroll then pane.scroll:SetVerticalScroll(0)end
end
local function showDungeonDetails(row)
 local view,offer=row.questMap,row.offer
 hideZoneMapHint();hide(view.dungeonTip)
 local pane=view.dungeonDetails
 if pane and pane.questID==offer.quest.id and pane:IsShown()then pane:Hide();return end
 if not pane then pane=createDungeonDetails(view);view.dungeonDetails=pane end
 paintDungeonDetails(pane,offer,true)
 syncLootLayout(view)
end
local function paintPartyCard(panel)
 local card,status=panel.card,panel.party
 local on=E.Settings('questing').dungeonPartySharing==true
 card.share:SetText(on and 'Party sharing: On'or 'Party sharing: Off')
 if not status or not on then
  card.partyStatus:SetText(E.Questing.SetDungeonPartySharing and 'Share progress for this dungeon' or '')
  card.partyQuests:Disable()
  return
 end
 local state=status.state
 local active,ready=partyCounts(status)
 if active+ready>0 then card.partyQuests:Enable()else card.partyQuests:Disable()end
 local label
 if state=='unavailable'then label='Party sharing unavailable'
 elseif state=='raid'then label='Party sharing paused in raids'
 elseif state=='solo'then label='Join a party to share quests'
 elseif state=='scope'then label='Open the same dungeon with your party'
 elseif state=='closed'then label=panel.info.partyIDs and 'Party sharing paused' or 'Dungeon quest data unavailable'
 elseif #status.peers==0 then label='Party progress unavailable'
 elseif status.reported==0 then
  label=state=='sharing'and 'Waiting for party reports' or 'Waiting for party opt-in'
 else
  local partial=status.reported<#status.peers and '+'or ''
  label=('%d/%d reported · %d%s active · %d%s ready'):format(status.reported,#status.peers,active,partial,ready,partial)
 end
 card.partyStatus:SetText(label)
end
local function showPreparation(panel)
 local info=panel.info
 local counts={active=0,ready=0,available=0,missing=0}
 for _,offer in ipairs(panel.offers)do
  local key=offer.preparation
  if counts[key]then counts[key]=counts[key]+1 end
 end
 local card=panel.card
 for key,button in pairs(card.filters)do
  local unknown=info.unavailable or info.history and (key=='missing'or key=='available')
  button:SetText(button.caption..'  '..(unknown and '?'or counts[key]..(info.partial and '+'or '')))
  if counts[key]>0 then button:Enable()else button:Disable()end
 end
 card.all:SetText(info.unavailable and 'Quest list'or 'All quests  '..#panel.offers..(info.partial and '+'or ''))
 local loot=E.DungeonLootMap
 local enabled=E.DungeonLootLoader and E.ModuleEnabled('dungeonLoot')
 local provider=enabled and loot and loot.Preparation(panel.name)
 card.loot:SetText(provider and 'Loot · '..provider or enabled and 'No loot data'or 'Loot off')
 if provider then card.loot:Enable()else card.loot:Disable()end
 card.lockout:SetText(D.DungeonLockout(panel.name,info.difficulty))
 paintPartyCard(panel)
 local notice=info.unavailable or info.history or info.partial and 'Some quest records unavailable'
 if not notice and D.SameInstance(panel.name,'Scarlet Monastery')then notice='Quests cover all wings'end
 card.note:SetText(notice or '')
 panel:SetHeight(notice and 185 or 169)
 card:Show()
end
local function paintDungeonRows(panel)
 if panel.preparing then
  V.CloseDungeonDetails()
  panel.list:Hide()
  showPreparation(panel)
  return
 end
 panel.card:Hide();panel.list:Show()
 local offers=panel.offers
 if panel.filter then
  local matches={}
  if panel.filter=='party'then
   local function include(catalogue)
    for _,offer in ipairs(catalogue)do
     local active,ready=partyCounts(panel.party,offer.quest.id)
     if active+ready>0 then matches[#matches+1]=offer end
    end
   end
   include(offers)
   if panel.info.partyOffers then include(panel.info.partyOffers)end
  else
   for _,offer in ipairs(offers)do
    if offer.preparation==panel.filter then matches[#matches+1]=offer end
   end
  end
  offers=matches
 end
 local total=panel.info.unavailable and '?'or #offers..(panel.info.partial and '+'or '')
 panel.all:SetText(panel.filter and 'All quests'or 'All · '..total)
 if panel.filter then panel.all:Enable()else panel.all:Disable()end
 panel.prepare:SetText(panel.filter=='party'and '< Party quests'or panel.filter=='missing'and '< Missing steps'
  or panel.filter and '< '..panel.card.filters[panel.filter].caption or '< Summary')
 local pageSize=dungeonPageSize(panel)
 local count=#offers
 local maxPage=math.max(1,math.ceil(count/pageSize))
 panel.pageCount,panel.pageSize=maxPage,pageSize
 panel.page=math.min(panel.page,maxPage)
 local first=(panel.page-1)*pageSize+1
 local pane=panel.questMap.dungeonDetails
 if shown(pane)then
  local selected
  for i=first,math.min(count,first+pageSize-1)do
   local offer=offers[i]
   if offer.quest.id==pane.questID then selected=offer;break end
  end
  if not selected then V.CloseDungeonDetails()
  elseif pane.status~=selected.status or pane.progress~=selected.progress or pane.reason~=selected.reason
   or pane.needsPrior~=selected.needsPrior or pane.prerequisites~=selected.prerequisites
   or pane.mapHidden~=selected.mapHidden or pane.party~=panel.party then paintDungeonDetails(pane,selected)end
 end
 for i,row in ipairs(panel.rows)do
  local offer=i<=pageSize and offers[first+i-1]or nil
  if not offer or not row.offer or row.offer.quest.id~=offer.quest.id or row.offer.status~=offer.status then hideDungeonTooltip(row)end
  row.offer=offer
  if offer then
   local quest=offer.quest
   row.name:SetText(quest.title)
   if offer.status=='unavailable'then row.name:SetTextColor(.66,.68,.73)
   else row.name:SetTextColor(M.TitleColor(quest))end
   row.level:SetText((M.QuestLevel(quest)or '')..(quest.category=='Heroic'and ' H'or ''))
   local party=panel.party
   local showParty=party and #party.peers>0 or false
   if showParty then
    local active,ready=partyCounts(party,quest.id)
    local complete=party.reported==#party.peers
    row.party:SetText(active+ready>0 and ('%dA %dR%s'):format(active,ready,complete and ''or '+')
     or complete and '0'or '?')
    row.party:Show()
   else row.party:Hide()end
   if row.questStatus~=offer.status or row.showParty~=showParty then
    row.questStatus,row.showParty=offer.status,showParty
    local icon=questStatusIcons[offer.status]
    if icon then
     row.statusIcon:SetTexture(icon)
     row.statusIcon:SetDesaturated(offer.status=='completed')
     row.statusIcon:SetAlpha(offer.status=='completed'and .65 or 1)
     row.statusIcon:Show()
    else row.statusIcon:Hide()end
    row.name:ClearAllPoints();row.name:SetPoint('LEFT',row,'LEFT',icon and 15 or 0,0)
    row.name:SetWidth((icon and 151 or 166)-(showParty and 48 or 0))
   end
   local turnIn=E.Questing.IsDungeonTurnInTracked(quest.id)
   local prerequisite=offer.prerequisiteStarter
   if turnIn or E.Questing.IsDungeonStartTracked(quest.id)
    or prerequisite and E.Questing.IsDungeonStartTracked(prerequisite.quest.id)then
    local texture=turnIn and trackedTurnInTexture or trackedStartTexture
    if row.markerTexture~=texture then row.marker:SetTexture(texture);row.markerTexture=texture end
    row.marker:Show()
   else row.marker:Hide()end
   row:Show()
  else row:Hide()end
 end
 local pages=maxPage>1
 local body=count>0 and math.min(pageSize,count)*rowHeight or 24
 panel:SetHeight(33+body+(pages and 22 or 0))
 if shown(pane)then sizeDungeonDetails(panel,pane)end
 local empty=panel.info.unavailable
 if not empty and panel.filter=='party'then
  local party=panel.party
  empty=party and #party.peers>0 and party.reported==#party.peers and 'No active or ready party quests'
   or 'Party quest reports unavailable'
 end
 panel.status:SetText(count==0 and (empty or (panel.filter and 'No matching quests'or 'No eligible quests'))or '')
 if pages then
  panel.pageText:SetText(panel.page..' / '..maxPage)
  panel.pageText:Show();panel.previous:Show();panel.next:Show()
  if panel.page>1 then panel.previous:Enable()else panel.previous:Disable()end
  if panel.page<maxPage then panel.next:Enable()else panel.next:Disable()end
 else
  panel.pageText:Hide();panel.previous:Hide();panel.next:Hide()
 end
end
local function preparationControls(panel)
 local list=CreateFrame('Frame',nil,panel);panel.list=list;list:SetAllPoints()
 local card=CreateFrame('Frame',nil,panel);panel.card=card;card:SetAllPoints();card:Hide()
 local function change(preparing,filter)
  if InCombatLockdown()or not panel.offers then return end
  if not panel.preparing and not panel.filter then panel.allPage=panel.page end
  panel.preparing,panel.filter=preparing,filter
  panel.page=filter and 1 or panel.allPage or 1
  paintDungeonRows(panel);syncLootLayout(panel.questMap)
 end
 local function button(parent,x,y,width,label,action)
  local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
  b:SetSize(width,20);b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,-y);b:SetText(label)
  b:SetScript('OnClick',action)
  return b
 end
 local function all()change(false)end
 panel.prepare=button(list,8,5,140,'< Summary',function()change(true)end)
 panel.all=button(list,150,5,66,'All',all)
 card.filters={}
 local function filter(key,label,x,y,width)
  local b=button(card,x,y,width,label,function()change(false,key)end)
  b.caption=label;card.filters[key]=b
 end
 filter('active','Active',8,6,103)
 filter('ready','Ready',113,6,103)
 filter('missing','Missing prerequisites',8,29,208)
 filter('available','Available',8,52,208)
 card.all=button(card,8,75,103,'All quests',all)
 card.loot=button(card,113,75,103,'Loot',function()
  if E.DungeonLootMap and not InCombatLockdown()then E.DungeonLootMap.Preparation(panel.name,true)end
 end)
 card.share=button(card,8,99,123,'Party sharing: Off',function()
  if not E.Questing.SetDungeonPartySharing or InCombatLockdown()then return end
  E.Questing.SetDungeonPartySharing(E.Settings('questing').dungeonPartySharing~=true)
 end)
 if not E.Questing.SetDungeonPartySharing then card.share:Disable()end
 card.share:SetScript('OnEnter',function(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  GameTooltip:SetText('Party quest sharing')
  GameTooltip:AddLine('Every party member must enable sharing and open Preparation for the same dungeon.',.92,.92,.94,true)
  GameTooltip:AddLine('Shares active and ready quest IDs and objective percentages while this panel is open.',.92,.92,.94,true)
  GameTooltip:Show()
 end)
 local function hideShareTooltip(self)
  if GameTooltip and GameTooltip:GetOwner()==self then GameTooltip:Hide()end
 end
 card.share:SetScript('OnLeave',hideShareTooltip)
 card.share:SetScript('OnHide',hideShareTooltip)
 card.partyQuests=button(card,133,99,83,'Party quests',function()change(false,'party')end)
 card.partyStatus=card:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 card.partyStatus:SetPoint('TOPLEFT',card,'TOPLEFT',8,-123);card.partyStatus:SetWidth(208)
 if card.partyStatus.SetWordWrap then card.partyStatus:SetWordWrap(false)end
 card.lockout=card:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 card.lockout:SetPoint('TOP',card,'TOP',0,-141)
 card.note=card:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 card.note:SetPoint('TOP',card,'TOP',0,-159);card.note:SetWidth(208)
 if card.note.SetWordWrap then card.note:SetWordWrap(false)end
 card:SetScript('OnShow',function(self)self:RegisterEvent('UPDATE_INSTANCE_INFO')end)
 card:SetScript('OnHide',function(self)self:UnregisterEvent('UPDATE_INSTANCE_INFO')end)
 card:SetScript('OnEvent',function(self)
  if panel.info and panel.preparing then self.lockout:SetText(D.DungeonLockout(panel.name,panel.info.difficulty))end
 end)
end
local function pageDungeon(panel,delta)
 local page=math.max(1,math.min(panel.pageCount,panel.page+delta))
 if page~=panel.page then panel.page=page;paintDungeonRows(panel);syncLootLayout(panel.questMap)end
end
local function updatePreparation(view)
 local panel,toggle=view.dungeonPanel,view.dungeonToggle
 local collapsed=E.Settings('questing').dungeonPrepCollapsed==true
 toggle.indicator:SetTexture(collapsed and [[Interface\Buttons\UI-PlusButton-UP]]or [[Interface\Buttons\UI-MinusButton-UP]])
 if collapsed then
  V.CloseDungeonDetails()
  hide(view.dungeonTip)
  panel.card:Hide();panel:Hide()
 else
  paintDungeonRows(panel);panel:Show()
 end
end
local function preparationToggle(view)
 -- Keep the handle outside the collapsible panel, on the same row as Loot.
 local toggle=CreateFrame('Button',nil,view,'UIPanelButtonTemplate')
 toggle:SetSize(116,22);toggle:SetPoint('TOPLEFT',view,'TOPLEFT',9,-9)
 toggle:SetText('  Preparation')
 toggle.indicator=toggle:CreateTexture(nil,'OVERLAY')
 toggle.indicator:SetSize(14,14);toggle.indicator:SetPoint('LEFT',toggle,'LEFT',7,0)
 toggle:SetScript('OnClick',function()
  if InCombatLockdown()or not view.dungeonName then return end
  local settings=E.Settings('questing')
  settings.dungeonPrepCollapsed=not settings.dungeonPrepCollapsed
  if E.Questing.RefreshDungeonParty then E.Questing.RefreshDungeonParty()end
  updatePreparation(view);syncLootLayout(view)
 end)
 return toggle
end
local function dungeonPanel(view)
 local panel=CreateFrame('Frame',nil,view)
 panel:SetPoint('TOPLEFT',view.filter,'BOTTOMLEFT',0,-5)
 panel:SetWidth(224);panel:EnableMouse(true);panel:EnableMouseWheel(true)
 panel:SetFrameStrata('DIALOG')
 panel:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 preparationControls(panel)
 panel.status=panel.list:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 panel.status:SetPoint('TOPLEFT',panel,'TOPLEFT',9,-31);panel.status:SetTextColor(.82,.82,.84)
 panel.rows={}
 panel.page,panel.questMap=1,view
 for i=1,rowLimit do
  local row=CreateFrame('Button',nil,panel.list)
  row:SetSize(206,rowHeight-1)
  row:SetPoint('TOPLEFT',panel,'TOPLEFT',9,-28-(i-1)*rowHeight)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestLogTitleHighlight]],'ADD')
  row:EnableMouse(true);row:RegisterForClicks('LeftButtonUp','RightButtonUp')
  row.marker=row:CreateTexture(nil,'OVERLAY')
  row.marker:SetPoint('RIGHT',row,'RIGHT',-24,0);row.marker:SetSize(12,12)
  row.statusIcon=row:CreateTexture(nil,'OVERLAY');row.statusIcon:SetSize(12,12);row.statusIcon:SetPoint('LEFT');row.statusIcon:Hide()
  row.name=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  row.name:SetHeight(15);row.name:SetJustifyH('LEFT')
  row.level=row:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  row.level:SetPoint('RIGHT')
  row.party=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  row.party:SetPoint('RIGHT',row,'RIGHT',-39,0);row.party:SetWidth(46);row.party:SetJustifyH('RIGHT')
  row.party:SetTextColor(.66,.79,1)
  row.questMap=view
  row:SetScript('OnEnter',showDungeonTooltip)
  row:SetScript('OnLeave',hideDungeonTooltip);row:SetScript('OnHide',hideDungeonTooltip)
  row:SetScript('OnClick',function(self,button)
   if InCombatLockdown()or not self.offer then return end
   hideZoneMapHint()
   if button=='RightButton'and not self.offer.partyOnly then
    if E.Questing.ToggleDungeonMarker(self.offer)then
     paintDungeonRows(panel)
     showDungeonTooltip(self)
    end
   elseif button~='RightButton'then
    if shiftHeld()and not self.offer.mapHidden then L.IgnoreQuest(self.offer.quest)
    else showDungeonDetails(self)end
   end
  end)
  panel.rows[i]=row
 end
 local function pager(text,point,x,delta)
  local button=CreateFrame('Button',nil,panel.list,'UIPanelButtonTemplate')
  button:SetSize(22,17);button:SetPoint(point,panel,point,x,5);button:SetText(text)
  button:SetScript('OnClick',function()pageDungeon(panel,delta)end)
  return button
 end
 panel.previous=pager('<','BOTTOMLEFT',9,-1)
 panel.next=pager('>','BOTTOMRIGHT',-9,1)
 panel.pageText=panel.list:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 panel.pageText:SetPoint('BOTTOM',panel,'BOTTOM',0,8)
 panel:SetScript('OnMouseWheel',function(self,delta)if not self.preparing then pageDungeon(self,-delta)end end)
 return panel
end
local function openDungeon(_,map)
 CloseDropDownMenus()
 E.Questing.OpenDungeon(map)
end
local function dungeonDropdown()
 local drop=CreateFrame('Frame','StormUIWorldMapDungeonDropDown',WorldMapFrame,'UIDropDownMenuTemplate')
 drop.caption=drop:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 drop.caption:SetPoint('TOPLEFT',drop,'TOPLEFT',20,10);drop.caption:SetText('Dungeons')
 UIDropDownMenu_SetWidth(drop,125)
 UIDropDownMenu_Initialize(drop,function(_,level)
  level=level or 1
  if level==1 then
   for _,group in ipairs(D.DungeonMapGroups())do
    local info=UIDropDownMenu_CreateInfo()
    info.text,info.value,info.hasArrow,info.notCheckable=group[1],group[2],true,true
    UIDropDownMenu_AddButton(info,level)
   end
  elseif level==2 and type(UIDROPDOWNMENU_MENU_VALUE)=='table'then
   for _,map in ipairs(UIDROPDOWNMENU_MENU_VALUE)do
    local info=UIDropDownMenu_CreateInfo()
    info.text,info.arg1,info.func=map[2],map,openDungeon
    info.checked=GetCurrentMapAreaID and GetCurrentMapAreaID()==map[1]
    UIDropDownMenu_AddButton(info,level)
   end
  end
 end)
 return drop
end
local function paintDungeonDropdown(view,name)
 if not SetMapByID or not UIDropDownMenu_SetWidth or not UIDropDownMenu_SetText then return end
 local drop=view.dungeonDropdown
 if not drop then drop=dungeonDropdown();view.dungeonDropdown=drop end
 local compact=compactMap()
 local zoom=not compact and shown(WorldMapZoomOutButton)and WorldMapZoomOutButton
 local anchor=zoom or view.canvas
 local parent=compact and view.canvas or WorldMapFrame
 if drop:GetParent()~=parent then drop:SetParent(parent)end
 local level=anchor:GetFrameLevel()+1
 if drop:GetFrameLevel()~=level then drop:SetFrameLevel(level)end
 local row=compact and view.canvas:GetWidth()<460 and 2 or 1
 if drop.placement~=anchor or drop.compact~=compact or drop.row~=row then
  drop.placement,drop.compact,drop.row=anchor,compact,row
  drop:ClearAllPoints()
  if zoom then drop:SetPoint('TOPLEFT',zoom,'TOPRIGHT',-4,3)
  elseif compact then drop:SetPoint('TOPRIGHT',anchor,'TOPRIGHT',-6,row==2 and -34 or -3)
  else drop:SetPoint('TOPLEFT',anchor,'TOPLEFT',-10,25)end
  if zoom then drop.caption:Show()else drop.caption:Hide()end
 end
 local text=name or 'Select dungeon'
 if drop.valueText~=text then drop.valueText=text;UIDropDownMenu_SetText(drop,text)end
 drop:Show()
end
local dungeonLevels,ownsNativeLevels,restoringNativeLevels
local function selectDungeonLevel(_,level,token)
 if InCombatLockdown()or not shown(dungeonLevels)or GetMapInfo()~=token or level>(GetNumDungeonMapLevels()or 0)then return end
 CloseDropDownMenus()
 SetDungeonMapLevel(level)
 V.ShowDungeonLevels(true)
end
local function createDungeonLevels()
 local drop=CreateFrame('Frame','StormUIWorldMapDungeonLevels',WorldMapFrame,'UIDropDownMenuTemplate')
 UIDropDownMenu_SetWidth(drop,146)
 UIDropDownMenu_Initialize(drop,function(_,menuLevel)
  if menuLevel and menuLevel~=1 then return end
  local token=GetMapInfo()
  local terrain=DungeonUsesTerrainMap and DungeonUsesTerrainMap()
  local selected,count=GetCurrentMapDungeonLevel(),GetNumDungeonMapLevels()or 0
  for level=1,count do
   local info=UIDropDownMenu_CreateInfo()
   info.text,info.func=D.DungeonLevelName(token,level,terrain,count),selectDungeonLevel
   info.arg1,info.arg2,info.checked=level,token,level==selected
   UIDropDownMenu_AddButton(info,1)
  end
 end)
 return drop
end
function V.ShowDungeonLevels(enabled)
 if restoringNativeLevels then return end
 if InCombatLockdown()then hide(dungeonLevels);return end
 local visible=shown(WorldMapFrame)
 local canvas=WorldMapButton or WorldMapDetailFrame
 local count=visible and GetNumDungeonMapLevels and GetNumDungeonMapLevels()or 0
 local supported=canvas and GetCurrentMapDungeonLevel and SetDungeonMapLevel
  and UIDropDownMenu_SetWidth and UIDropDownMenu_SetText
 if not enabled or not supported or count<1 then
  hide(dungeonLevels)
  if ownsNativeLevels then
   ownsNativeLevels=nil
   if visible and count>0 and WorldMapLevelDropDown_Update then
    restoringNativeLevels=true;WorldMapLevelDropDown_Update();restoringNativeLevels=nil
   end
  end
  return
 end
 ownsNativeLevels=true
 hide(WorldMapLevelDropDown);hide(WorldMapLevelUpButton);hide(WorldMapLevelDownButton)
 if count==1 then hide(dungeonLevels);return end
 if not dungeonLevels then dungeonLevels=createDungeonLevels()end
 local drop=dungeonLevels
 local compact=compactMap()
 local chooser=compact and world and shown(world.dungeonDropdown)and world.dungeonDropdown
 local beside=chooser and canvas:GetWidth()>=650
 local offset=chooser and (chooser.row==2 and -65 or -34)or -3
 local parent=compact and canvas or WorldMapFrame
 if drop:GetParent()~=parent then drop:SetParent(parent)end
 local anchor=beside and chooser or canvas
 if drop.anchor~=anchor or drop.offset~=offset or drop.compact~=compact then
  drop.anchor,drop.offset,drop.compact=anchor,offset,compact
  drop:ClearAllPoints()
  drop:SetPoint('TOPRIGHT',anchor,beside and 'TOPLEFT' or 'TOPRIGHT',beside and -5 or -6,beside and 0 or compact and offset or -12)
 end
 local frameLevel=canvas:GetFrameLevel()+4
 if shown(WorldMapPOIFrame)then frameLevel=math.max(frameLevel,WorldMapPOIFrame:GetFrameLevel()+4)end
 if drop:GetFrameLevel()~=frameLevel then drop:SetFrameLevel(frameLevel)end
 local level=GetCurrentMapDungeonLevel()or 0
 local token=GetMapInfo()
 local terrain=DungeonUsesTerrainMap and DungeonUsesTerrainMap()
 local text=level>0 and D.DungeonLevelName(token,level,terrain,count)or 'Select floor'
 if drop.valueText~=text then drop.valueText=text;UIDropDownMenu_SetText(drop,text)end
 drop:Show()
end
local function tickDungeonNotice(notice)
 local remaining=notice.untilTime-GetTime()
 if remaining<=0 or not shown(WorldMapFrame)then
  notice:SetScript('OnUpdate',nil);notice:Hide()
 else notice:SetAlpha(math.min(1,remaining/.35))end
end
function V.DungeonStarterNotice(title,added,instance,turnIn)
 local view=worldView()
 if not view then return end
 local notice=view.dungeonNotice
 if not notice then
  notice=CreateFrame('Frame',nil,view)
  notice:SetPoint('TOP',view.canvas,'TOP',0,-39);notice:SetFrameStrata('DIALOG');notice:SetHeight(27)
  notice:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],
   edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
  notice:SetBackdropColor(.065,.06,.055,.92)
  notice.label=notice:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  notice.label:SetPoint('CENTER')
  if notice.label.SetWordWrap then notice.label:SetWordWrap(false)end
  notice:SetScript('OnHide',function(self)self:SetScript('OnUpdate',nil)end)
  view.dungeonNotice=notice
 end
 local label=instance and ('Starts inside '..instance)or added==nil and 'Starter location unavailable'
  or added and 'Tracking quest starter'or 'Stopped tracking'
 if turnIn then
  label=added==nil and 'Turn-in location unavailable'or added and 'Tracking quest turn-in'or 'Stopped tracking turn-in'
 end
 notice.label:SetText(label..' · '..title)
 local width=math.min(view.canvas:GetWidth()-18,notice.label:GetStringWidth()+24)
 notice:SetWidth(width);notice.label:SetWidth(math.max(1,width-20))
 notice.untilTime=GetTime()+1.65
 notice:SetAlpha(1);notice:Show();notice:SetScript('OnUpdate',tickDungeonNotice)
end
function V.RefreshDungeonLayout()
 local view=world
 if not view or not shown(WorldMapFrame)or InCombatLockdown()then return end
 if view.dungeonEnabled then paintDungeonDropdown(view,view.dungeonName)
 else hide(view.dungeonDropdown)end
 V.ShowDungeonLevels(view.dungeonEnabled)
 local chooser=view.dungeonDropdown
 view.lootTop=compactMap()and math.max(chooser and shown(chooser)and chooser.row==2 and 69 or 41,
  shown(dungeonLevels)and dungeonLevels.anchor==view.canvas and -dungeonLevels.offset+35 or 41)or nil
 local panel=view.dungeonPanel
 if shown(panel)and not panel.preparing and panel.pageSize~=dungeonPageSize(panel)then paintDungeonRows(panel)end
 if shown(view.dungeonDetails)then sizeDungeonDetails(panel,view.dungeonDetails)end
 syncLootLayout(view)
end
function V.RefreshDungeonOpacity()
 local panel=world and world.dungeonPanel
 if not panel then return end
 local opacity=math.max(0,math.min(100,tonumber(E.Settings('questing').dungeonPanelOpacity)or 80))/100
 if panel.opacity~=opacity then panel.opacity=opacity;panel:SetBackdropColor(.065,.06,.055,opacity)end
end
function V.DungeonPartyVisible(name)
 local panel=world and world.dungeonPanel
 return shown(panel)and D.SameInstance(name,panel.name)
end
function V.RefreshDungeonParty()
 local view=world
 local panel=view and view.dungeonPanel
 if not (panel and shown(panel)and panel.offers and E.Questing.DungeonPartyStatus)then return end
 panel.party=E.Questing.DungeonPartyStatus()
 if panel.preparing then paintPartyCard(panel)
 else
  local tip=view.dungeonTip
  local owner=shown(tip)and tip:GetOwner()
  paintDungeonRows(panel)
  if owner and shown(owner)then showDungeonTooltip(owner)end
  syncLootLayout(view)
 end
end
function V.ShowDungeonMap(name,offers,info,enabled)
 local view=worldView()
 if not view or InCombatLockdown()then return end
 view.dungeonName,view.dungeonEnabled=name,enabled
 local panel=view.dungeonPanel
 if enabled and name then
  if not panel then
   panel=dungeonPanel(view);view.dungeonPanel=panel
   view.dungeonToggle=preparationToggle(view)
  end
  view.dungeonChart=D.BrowsedDungeon(GetCurrentMapAreaID and GetCurrentMapAreaID(),GetMapInfo and GetMapInfo())~=nil
  view.dungeonToggle:Show()
  V.RefreshDungeonOpacity()
  if panel.name~=name then
   V.CloseDungeonDetails()
   panel.name,panel.page=name,1
   panel.preparing,panel.filter,panel.allPage=true,nil,nil
  end
  panel.offers,panel.info=offers,info
  panel.party=E.Questing.DungeonPartyStatus and E.Questing.DungeonPartyStatus()
  updatePreparation(view)
 elseif panel then
  view.dungeonChart=nil
  view.dungeonToggle:Hide()
  V.CloseDungeonDetails()
  panel.card:Hide();panel:Hide();panel.offers,panel.info,panel.name,panel.party=nil,nil,nil,nil
  for _,row in ipairs(panel.rows)do hideDungeonTooltip(row);row.offer=nil end
 end
 V.RefreshDungeonLayout()
end
end
local function setEntry(widget,entry,dotColor,dotPixel)
 widget.entry=entry
 if widget.worldPin then
  local tracked=entry.trackedStyle~=nil or trackedEndpoint(entry.style)
  if widget.trackedClicks~=tracked then
   if tracked then widget:RegisterForClicks('LeftButtonUp','RightButtonUp')
   else widget:RegisterForClicks('LeftButtonUp')end
   widget.trackedClicks=tracked
  end
 end
 dimUnrelatedPin(widget)
 -- Keep completed hand-ins legible over neighbouring starters and map art.
 if entry.style=='turnin'then
  if not widget.readyDisk then
   local disk=widget:CreateTexture(nil,'BACKGROUND')
   disk:SetTexture(spawnDot);disk:SetAllPoints(widget);disk:SetVertexColor(.09,.055,.015,.87)
   local rim=widget:CreateTexture(nil,'BORDER')
   rim:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\Ring.tga]])
   rim:SetAllPoints(widget);rim:SetVertexColor(1,.78,.17,.95)
   widget.readyDisk,widget.readyRim=disk,rim
  end
  widget.readyDisk:Show();widget.readyRim:Show()
 elseif widget.readyDisk then widget.readyDisk:Hide();widget.readyRim:Hide()end
 local texture=dotColor and spawnDot or entry.style=='trackedTurnIn'and trackedTurnInTexture
  or entry.style=='trackedStart'and trackedStartTexture or art[entry.symbol]
 if widget.texture~=texture then widget.icon:SetTexture(texture);widget.texture=texture end
 local offer=entry.style=='start'and entry.offer
 local inset=offer and offer.offer=='upcoming'and widget.questPinSize*.10 or 0
 if widget.offerInset~=inset or widget.dotPixel~=dotPixel then
  widget.offerInset,widget.dotPixel=inset,dotPixel
  widget.icon:ClearAllPoints()
  if dotPixel then
   widget.icon:SetPoint('CENTER',widget,'CENTER');widget.icon:SetSize(2*dotPixel,2*dotPixel)
   local border=widget.dotBorder or spawnBorder(widget,widget.icon)
   widget.dotBorder=border
   border:SetSize(5*dotPixel,5*dotPixel);border:SetAlpha(widget.paintAlpha);border:Show()
  elseif inset>0 then
   widget.icon:SetPoint('TOPLEFT',widget,'TOPLEFT',inset,-inset)
   widget.icon:SetPoint('BOTTOMRIGHT',widget,'BOTTOMRIGHT',-inset,inset)
  else widget.icon:SetAllPoints(widget)end
  if not dotPixel and widget.dotBorder then widget.dotBorder:Hide()end
 end
 -- The offer texture is already grayscale. Keep its vertex tint visible.
 local r,g,b=offer and offer.r or 1,offer and offer.g or 1,offer and offer.b or 1
 if dotColor then r,g,b=dotColor[1],dotColor[2],dotColor[3]end
 widget.dotColor=dotColor
 local alpha=widget.worldPin and offer and offer.offer=='trivial'and .67 or 1
 if widget.r~=r or widget.g~=g or widget.b~=b or widget.iconAlpha~=alpha then
  widget.icon:SetVertexColor(r,g,b,alpha);widget.r,widget.g,widget.b,widget.iconAlpha=r,g,b,alpha
 end
 if widget.count then widget.count:SetText(entry.questCount>1 and entry.questCount or '')end
end
local function setSize(widget,size)
 if widget.questPinSize~=size then
  widget:SetSize(size,size);widget.questPinSize=size
 end
end
local function pixelSize(view,size)
 local pixel=pixelUnit(view)
 return math.max(1,math.floor(size/pixel+.5))*pixel,pixel
end
local function snapCenter(offset,extent,origin,pixel)
 return math.floor((origin+offset-extent/2)/pixel+.5)*pixel+extent/2-origin
end
local function mergeWorldOffer(anchor,candidate)
 local entry=anchor.merged
 if not entry then
  entry={}
  for key,value in pairs(anchor.entry)do entry[key]=value end
  entry.details={unpack(anchor.entry.details)}
  anchor.merged=entry
  anchor.members={}
  if entry.members then
   for id,detail in pairs(entry.members)do anchor.members[id]=detail end
  else anchor.members[entry.firstQuest.quest.id]=entry.firstQuest end
 end
 local function add(id,detail)
  local member=anchor.members[id]
  if not member then entry.questCount=entry.questCount+1 end
  if not member or layers[detail.style]>layers[member.style]then anchor.members[id]=detail end
 end
 if candidate.members then
  for id,detail in pairs(candidate.members)do add(id,detail)end
 else add(candidate.firstQuest.quest.id,candidate.firstQuest)end
 if entry.questCount>1 then entry.members=anchor.members end
 entry.count=entry.count+candidate.count
 for _,detail in ipairs(candidate.details)do
  if #entry.details==6 then break end
  entry.details[#entry.details+1]=detail
 end
 local offer=candidate.offer
 if entry.style=='start'and offerPriority[offer.offer]>offerPriority[entry.offer.offer]then
  entry.offer=offer
 end
end
function V.ClusterWorldOffers(entries,clustering,width,height,size,readySize,pixel,left,top,yield)
 if not clustering or clustering==1 or #entries<2 or entries[1].overview then return entries end
 local grid,anchors,absorbed={},{},{}
 local cell=math.max(size,readySize)
 local margins=iconMargins.start
 local function bounds(entry)
  local ready=entry.style=='turnin'
  local extent=ready and readySize or size
  local x=snapCenter(entry.x*width/10000,extent,left,pixel)
  local y=snapCenter(-entry.y*height/10000,extent,top,pixel)
  local l=ready and 0 or math.max(0,margins[1]*extent-pixel)
  local r=ready and 0 or math.max(0,margins[2]*extent-pixel)
  return {entry=entry,ready=ready,x=x,y=y,left=x-extent/2+l,right=x+extent/2-r,halfHeight=extent/2}
 end
 local function keep(pin,index)
  local col,row=math.floor(pin.x/cell),math.floor(pin.y/cell)
  local key=col..':'..row
  local bucket=grid[key]or {};grid[key]=bucket
  bucket[#bucket+1]=pin
  pin.index=index
  anchors[index]=pin
 end
 -- Ready hand-ins keep their exact locations and take precedence over offer anchors.
 for index,entry in ipairs(entries)do
  if entry.style=='turnin'then keep(bounds(entry),index)end
  if index%64==0 then yield()end
 end
 for index,entry in ipairs(entries)do
  local offer=entry.style=='start'and entry.offer and entry.offer.offer
  if offer=='available'or offer=='trivial'then
   local pin=bounds(entry)
   local col,row=math.floor(pin.x/cell),math.floor(pin.y/cell)
   local best,distance
   for x=col-1,col+1 do
    for y=row-1,row+1 do
     local bucket=grid[x..':'..y]
     if bucket then
      for _,anchor in ipairs(bucket)do
       local dx,dy=pin.x-anchor.x,pin.y-anchor.y
       if pin.left<anchor.right and anchor.left<pin.right and math.abs(dy)<pin.halfHeight+anchor.halfHeight then
        local score=dx*dx+dy*dy
        if not best or anchor.ready and not best.ready or anchor.ready==best.ready
           and (score<distance or score==distance and anchor.index<best.index)then best,distance=anchor,score end
       end
      end
     end
    end
   end
   if best then mergeWorldOffer(best,entry);absorbed[index]=true
   else keep(pin,index)end
  end
  if index%64==0 then yield()end
 end
 if not next(absorbed)then return entries end
 local result={}
 for index,entry in ipairs(entries)do
  if not absorbed[index]then result[#result+1]=anchors[index]and anchors[index].merged or entry end
 end
 return result
end
local function limitZonePins(entries,limit,yield)
 local groups,ordered={},{}
 local function add(key,priority,index)
  local group=groups[key]
  if not group then
   group={key=key,priority=priority,indices={},representatives=0}
   groups[key]=group;ordered[#ordered+1]=group
  end
  group.priority=math.min(group.priority,priority)
  local row=group.indices
  row[#row+1]=index
  if entries[row[1]].style==entries[index].style then group.representatives=group.representatives+1 end
 end
 for index,entry in ipairs(entries)do
  if entry.tracking then add(entry.symbol,3,index)
  elseif entry.members then
   for id,detail in pairs(entry.members)do add(id,detail.style=='start'and 2 or 1,index)end
  elseif entry.firstQuest then
   local detail=entry.firstQuest
   add(detail.quest.id,detail.style=='start'and 2 or 1,index)
  end
  if index%64==0 then yield()end
 end
 table.sort(ordered,function(a,b)
  if a.priority~=b.priority then return a.priority<b.priority end
  return a.key<b.key
 end)
 local selected,represented,used={},{},0
 local function keep(index)
  if selected[index]then return end
  selected[index]=true;used=used+1
  local entry=entries[index]
  if entry.tracking then represented[entry.symbol]=true
  elseif entry.members then
   for id in pairs(entry.members)do represented[id]=true end
  else represented[entry.firstQuest.quest.id]=true end
 end
 -- The coordinate-sorted map can hit its pin budget before reaching a town.
 for index,entry in ipairs(entries)do
  if used==limit then break end
  if entry.style=='turnin'then keep(index)end
 end
 for _,group in ipairs(ordered)do
  if used==limit then break end
  if not represented[group.key]then keep(group.indices[math.floor((group.representatives+1)/2)])end
 end
 -- Assign shared pins once, then divide the remaining budget by each group's
 -- remaining locations. Sample across each group's sorted coordinates.
 local claimed,available={},limit-used
 local remaining=#entries-used
 local cumulative,assigned=0,0
 for _,group in ipairs(ordered)do
  if used==limit then break end
  local pool={}
  for _,index in ipairs(group.indices)do
   if not selected[index]and not claimed[index]then
    claimed[index]=true;pool[#pool+1]=index
   end
  end
  cumulative=cumulative+#pool
  local target=math.floor(cumulative*available/remaining+.5)
  local quota=target-assigned
  for i=1,quota do keep(pool[math.floor((i-.5)*#pool/quota)+1])end
  assigned=target
  yield()
 end
 local result={}
 for index,entry in ipairs(entries)do
  if selected[index]then result[#result+1]=entry end
 end
 return result
end
local function paintWorld(entries,focus,watched,yield,percent,clustering,hidden,controlsEnabled,pulse,cached)
 local view=worldView()
 if not view or not cached and InCombatLockdown()then return end
 if cached and (protected(view)or protected(view.pinHost)or #cached.pins>#view.pins)then return end
 local width,height=view:GetWidth(),view:GetHeight()
 if width<=0 or height<=0 then return end
 local host=view.pinHost
 clearPinPulse(host)
 local flash=pulse and pulse.flash and (not pulse.started or GetTime()-pulse.started<pulseDuration)
 local pulsePins
 local locations=not cached and entries.spawnLocations or nil
 local scope=V.WorldScope()
 if scope~=view.pinScope then
  dismiss(view)
  hideZoneSpawns(view)
 end
 view.pinScope=scope
 local hoverEntry=tipOwner and tipOwner.worldPin and tipOwner.questView==view and tipEntry
 local hoverWidget
 local firstShow=not host:IsShown()
 local size,pixel=pixelSize(view,E.QuestingLoader.PinSize(17,percent))
 local readySize=pixelSize(view,E.QuestingLoader.PinSize(20,percent))
 local leftEdge=view.GetLeft and view:GetLeft()or 0
 local topEdge=view.GetTop and view:GetTop()or 0
 local prepared=cached
 if not prepared then
  local limit=clustering and clustering<3 and maxPreciseWorld or maxWorld
  local summaries=entries.offerSummaries
  entries=V.ClusterWorldOffers(entries,clustering,width,height,size,readySize,pixel,leftEdge,topEdge,yield)
  local total=#entries
  if total>limit and not entries[1].overview then entries=limitZonePins(entries,limit,yield)end
  local count=math.min(limit,#entries)
  prepared={pins={},message=count<total and ('%d of %d pins'):format(count,total)or ''}
  for i=1,count do prepared.pins[i]=entries[i]end
  if summaries then for _,entry in ipairs(summaries)do prepared.pins[#prepared.pins+1]=entry end end
 end
 local visibleCount=#prepared.pins
 view.limit:SetText(prepared.message)
 local objectiveSize=pixelSize(view,E.QuestingLoader.PinSize(12.75,percent))
 local trackingSize=pixelSize(view,E.QuestingLoader.PinSize(8.5,percent))
 local hostLevel=host:GetFrameLevel()
 local sameLayout=cached and view.paintedWorld==cached and view.pinWidth==width and view.pinHeight==height
  and view.pinLeft==leftEdge and view.pinTop==topEdge and view.pinPixel==pixel
 view.paintedWorld=nil
 for i=1,sameLayout and 0 or visibleCount do
  local entry=prepared.pins[i]
  local widget=view.pins[i]
  if not widget then widget=pin(host,true,view);view.pins[i]=widget end
  local pinSize=entry.style=='turnin'and readySize or entry.tracking and trackingSize or entry.style=='objective'and objectiveSize or size
  setSize(widget,pinSize)
  setEntry(widget,entry)
  local level=hostLevel+layers[entry.style]+1
  if widget:GetFrameLevel()~=level then widget:SetFrameLevel(level)end
  local x,y=entry.x*width/10000,-entry.y*height/10000
  x,y=snapCenter(x,pinSize,leftEdge,pixel),snapCenter(y,pinSize,topEdge,pixel)
  if widget.zoneX~=x or widget.zoneY~=y then
   widget:ClearAllPoints();widget:SetPoint('CENTER',view,'TOPLEFT',x,y)
   widget.zoneX,widget.zoneY=x,y
  end
  if hoverEntry and entry.key==hoverEntry.key and sameSpawnQuests(entry,hoverEntry)then hoverWidget=widget end
  local margins=iconMargins[entry.symbol]
  local glyphInset=widget.offerInset or 0
  local glyphSize=pinSize-2*glyphInset
  local left,right=0,0
  if margins and not entry.overview and entry.style~='turnin'then
   left=math.max(0,glyphInset+margins[1]*glyphSize-pixel)
   right=math.max(0,glyphInset+margins[2]*glyphSize-pixel)
  end
  if widget.hitLeft~=left or widget.hitRight~=right then
   widget:SetHitRectInsets(left,right,0,0)
   widget.hitLeft,widget.hitRight=left,right
  end
  if entry.questCount>1 then
   if not widget.countFont then widget.countFont,widget.countHeight=widget.count:GetFont()end
   if widget.countFont then
    local height=math.max(entry.overviewOffer and 7 or 5,math.floor(widget.countHeight*.48*pinSize/17+.5))
    if height~=widget.countSize then
     widget.count:SetFont(widget.countFont,height,'OUTLINE')
     widget.countSize=height
    end
   end
   local inset=entry.style=='turnin'and 0 or math.max(0,glyphInset+(margins and margins[2]or 0)*glyphSize-2)
   if widget.countInset~=inset then
    widget.count:ClearAllPoints()
    widget.count:SetPoint('TOPRIGHT',widget,'TOPRIGHT',-inset,0)
    widget.countInset=inset
   end
  end
  widget:Show()
  if flash and (singleQuestID(entry)==pulse.id or entry.members and entry.members[pulse.id])then
   if not pulsePins then pulsePins=host.pulsePins or {};host.pulsePins=pulsePins end
   pulsePins[#pulsePins+1]=widget
  end
  yield()
 end
 for i=visibleCount+1,#view.pins do
  local widget=view.pins[i];widget:Hide();widget.entry=nil
 end
 view.paintedWorld=prepared
 view.pinWidth,view.pinHeight,view.pinLeft,view.pinTop,view.pinPixel=width,height,leftEdge,topEdge,pixel
 if not cached and scope and not hidden and controlsEnabled~=false then
  if view.worldCacheScope~=scope then
   view.previousWorldScope,view.previousWorld=view.worldCacheScope,view.worldCache
  end
  view.worldCacheScope,view.worldCache=scope,prepared
 end
 view.spawnLocations=locations
 V.ShowWorldControls(focus,watched,hidden,true,controlsEnabled)
 if view.stack and view.stack.owner and view.stack.owner.entry~=view.stack.source then closeStack()end
 if pulsePins and #pulsePins>0 then
  pulse.started=pulse.started or GetTime()
  host.pulseSince=pulse.started
 end
 if visibleCount==0 then V.HideWorldPins()
 elseif cached then host:SetAlpha(1);host:Show()
 elseif firstShow then
  host.questFade=0;host:SetAlpha(0);host:Show()
 elseif hoverEntry and tipEntry==hoverEntry then
  if hoverWidget and (hoverWidget==tipOwner or nearSpawnPin(hoverWidget))then
   if tipEntry~=hoverWidget.entry or tipOwner~=hoverWidget then
    if host.hoverLeave then host.hoverLeave=hoverWidget end
    pinTooltip(hoverWidget)
   else expandZoneHover(hoverWidget)end
  else dismiss(view)end
 end
 if host.questFade or host.pulseSince then host:SetScript('OnUpdate',worldEffectsTick)end
end
V.PaintWorld=paintWorld
function V.ClearWorldCache()
 if world then
  world.worldCacheScope,world.worldCache,world.previousWorldScope,world.previousWorld,world.paintedWorld=nil,nil,nil,nil,nil
 end
end
local function noWork()end
function V.ReplayWorld(scope,focus,watched,hidden,enabled,percent)
 if not InCombatLockdown()then return end
 local view=worldView()
 if not view then return end
 local cached
 if scope and enabled and not hidden then
  if scope==view.worldCacheScope then cached=view.worldCache
  elseif scope==view.previousWorldScope then cached=view.previousWorld end
 end
 if cached then
  closeStack()
  hideZoneSpawns(view)
  stopWorldEffects(view.pinHost)
  paintWorld(nil,focus,watched,noWork,percent,nil,false,true,nil,cached)
 else
  V.HideWorldPins()
  V.ShowWorldControls(focus,watched,hidden,false,enabled,scope~=nil)
  view.limit:SetText('')
 end
end
function V.DecodePoints(encoded,receive,yield)
 for index=0,#encoded/7-1 do
  local at=index*7+1
  local point=tonumber(encoded:sub(at,at+6),16)
  receive(math.floor(point/16384),point%16384)
  if index%128==127 then yield()end
 end
end
function V.ExactPoints(detail,rows,receive,yield)
 local ref=detail.ref
 local points=rows[ref.kind..ref.id]
 if not points then return false end
 local count=0
 local function emit(packed,kind,id,rate)
  if not packed then return end
  local split=packed:find('|',1,true)
  local source=kind and {kind=kind,id=tonumber(id),name=packed:sub(1,split-1),rate=rate,exact=true}
  V.DecodePoints(packed:sub(split+1),function(x,y)
   receive(x,y,detail,source)
   count=count+1
  end,yield)
 end
 if ref.kind=='I'or ref.kind=='R'then
  local links,order={},{}
  for kind,id,rate in points:gmatch('([UOV])(%d+),([^;]*)')do
   local key=kind..id
   local link=links[key]
   if not link then
    link={kind,id,tonumber(rate)};links[key]=link;order[#order+1]=key
   elseif link[3]~=tonumber(rate)then link[3]=nil end
  end
  for _,key in ipairs(order)do emit(rows[key],unpack(links[key]))end
 else emit(points)end
 return count>0
end
function V.CollectTracking(buckets,x,y,record,category,clustering)
 local cell=clustering==2 and 60 or 125
 local coordinate=clustering==1 and x*10001+y or math.floor(x/cell)*200+math.floor(y/cell)
 local key=category..':'..coordinate
 local entry=buckets[key]
 if not entry then
  entry={x=x,y=y,key=key,tracking=true,style='tracking',symbol=category,questCount=0,tracked={},seen={}}
  buckets[key]=entry
 end
 if not entry.seen[record.id]then
  entry.seen[record.id]=true
  entry.tracked[#entry.tracked+1]=record
 end
end
function V.ProjectStarter(point,token,overview,city)
 local map=point.map
 if overview then
  local continent=map and map[5]
  local root=overview=='world'and continent and atlas()[continent]
  local x,y=point.cx,point.cy
  if not x or not y then return end
  if root then x,y=root[1]*10000+x*root[3],root[2]*10000+y*root[4]
  elseif overview~='continent'or continent~=token then return end
  if x>=0 and x<=10000 and y>=0 and y<=10000 then return x,y end
 elseif point.token==token then return point.x,point.y
 elseif point.zonePoint and point.zonePoint.token==token then return point.zonePoint.x,point.zonePoint.y
 elseif city and point.token==city.token then
  local x,y=city.offsetX+point.x*city.scaleX,city.offsetY+point.y*city.scaleY
  if x>=0 and x<=10000 and y>=0 and y<=10000 then return x,y end
 end
end
function V.IncludesOverviewZone(map,token,overview)
 local continent=map[5]
 if not continent then return false end
 if overview=='world'then return atlas()[continent]~=nil end
 return continent==token
end
function V.Points(detail,token,receive,overview)
 if overview then
  local worldProjection=overview=='world'and atlas()
  local shownZones=worldProjection and {}
  for _,point in ipairs(D.CanonicalLocations(detail.ref))do
   local continent=point.map and point.map[5]
   local root=worldProjection and continent and worldProjection[continent]
   if root and not shownZones[point.token]or overview=='continent'and continent and continent==token then
    local x,y=point.cx,point.cy
    if root then x,y=root[1]*10000+x*root[3],root[2]*10000+y*root[4]end
    if x>=0 and x<=10000 and y>=0 and y<=10000 then
     receive(x,y,detail,D.Source(detail.ref,point.source),point.token)
     if shownZones then shownZones[point.token]=true end
    end
   end
  end
  return
 end
 local encoded=detail.ref.points
 local at=1
 -- Each packed group contains one map token followed by coordinate pairs.
 -- Decode coordinates for the requested map only.
 while at<=#encoded do
  local last=encoded:find(';',at,true)or (#encoded+1)
  local comma=encoded:find(',',at,true)
  if not comma or comma>=last then break end
  local key=encoded:sub(at,comma-1)
  local base,index=key:match('^(.+)@(%d+)$')
  local mapToken=base or key
  if mapToken==token then
   local source=index and D.Source(detail.ref,tonumber(index))
   for x,y in encoded:sub(comma+1,last-1):gmatch('(%d+),(%d+)')do
    x,y=tonumber(x),tonumber(y)
    if x>=0 and x<=10000 and y>=0 and y<=10000 then
     receive(x,y,detail,source,mapToken)
    end
   end
  end
  at=last+1
 end
end
local function isEndpoint(detail)
 local style=detail.style
 return style=='start'or style=='turnin'or style=='handoff'or style=='pending'or trackedEndpoint(style)
end
local function nativeRef(detail)
 local ref=detail.ref
 if isEndpoint(detail)and (ref.kind=='U'or ref.kind=='O')then return ref end
end
function V.Collect(buckets,x,y,detail,source,overview,zone,clustering,zoneMap,filtered,staticSpawns)
 local cell=overview=='continent'and 350 or clustering==2 and 60 or 125
 local key=not overview and clustering==1 and x*10001+y or math.floor(x/cell)*200+math.floor(y/cell)
 if overview=='world' then key=zone or key
 elseif overview=='continent'and zone then key=zone..':'..key end
 local symbol=M.Symbol(detail)
 local ref=detail.ref
 local endpoint=isEndpoint(detail)
 local onMini=not overview and not zoneMap
 local exactSpawn=staticSpawns and not overview and detail.style=='objective'
 local starterKey
 if not filtered and (trackedEndpoint(detail.style)or detail.style=='start'or detail.style=='turnin')then
  starterKey='starter:'..x..':'..y
 end
 if starterKey and (trackedEndpoint(detail.style)or buckets[starterKey])then key=starterKey
 elseif exactSpawn then key=-(x*10001+y+1)
 elseif zoneMap and not overview then
  -- Stack endpoints only when they actually share a recorded location.
  if endpoint then key=(x*10001+y)..':endpoint'
  else key=key..':'..symbol end
 end
 local entry=buckets[key]
 if not entry then
  local map=overview and zone and D.Map(zone)
  entry={x=x,y=y,key=key,style=detail.style,symbol=symbol,details={},seen={},count=0,questCount=0,
   overview=overview,mapToken=overview and zone or nil,zone=map and map[3]~=''and map[3] or nil,exactSpawn=exactSpawn}
  if onMini then entry.nativeEndpoint=nativeRef(detail);entry.miniClustering=clustering end
  buckets[key]=entry
 elseif entry.nativeEndpoint and (not endpoint or ref.kind~=entry.nativeEndpoint.kind or ref.id~=entry.nativeEndpoint.id)then
  entry.nativeEndpoint=nil
 end
 local priorX,priorY=entry.x,entry.y
 local priority=layers[detail.style]
 if trackedEndpoint(detail.style)then
  if not entry.trackedStyle or priority>layers[entry.trackedStyle]then entry.trackedStyle=detail.style end
  entry.trackedDetails=entry.trackedDetails or {}
  entry.trackedDetails[detail.quest.id]=detail
 end
 if priority>layers[entry.style]then
  entry.style=detail.style;entry.symbol=symbol;entry.pinQuest=nil
  entry.x,entry.y=x,y
 end
 if detail.offer and (not entry.offer or offerPriority[detail.offer]>offerPriority[entry.offer.offer])then
  entry.offer=detail
  if entry.style=='start'and not overview then entry.x,entry.y=x,y end
 end
 local id=detail.quest.id
 local distinct=id
 if not overview then
  distinct=id..':'..detail.ref.kind..':'..detail.ref.id..':'..detail.style
  if source then distinct=distinct..':'..source.kind..source.id end
 end
 if entry.seen[distinct]then return end
 entry.seen[distinct]=true
 if onMini and not filtered and not exactSpawn and entry.count>0 then
  local locations=entry.miniLocations
  if not locations then
   local first=entry.details[1]
   locations={{priorX,priorY,first,first.source}}
   entry.miniLocations=locations
  end
  locations[#locations+1]={x,y,detail,source}
 end
 entry.count=entry.count+1
 local first=entry.firstQuest
 local choices=entry.members
 if first and first.quest.id~=id and not choices then
  choices={[first.quest.id]=first};entry.members=choices
 end
 local member=choices and choices[id]or (not choices and first)
 local choose=not member or priority>layers[member.style]
 if not member then entry.questCount=entry.questCount+1 end
 if detail.style==entry.style and detail.style~='start'and not trackedEndpoint(detail.style)then entry.pinQuest=entry.pinQuest or id end
 local details=entry.details
 local at=#details+1
 while at>1 and priority>layers[details[at-1].style]do at=at-1 end
 if at<=6 or choose then
  local record=source and {quest=detail.quest,style=detail.style,ref=detail.ref,line=detail.line,source=source}or detail
  if choose then
   if choices then choices[id]=record else entry.firstQuest=record end
  end
  if at<=6 then
   if #details==6 then details[6]=nil end
   table.insert(details,at,record)
  end
 end
end
function V.Sorted(buckets,byPosition)
 local result={}
 for _,entry in pairs(buckets)do result[#result+1]=entry end
 table.sort(result,function(a,b)
  local pa,pb=layers[a.style],layers[b.style]
  if not byPosition and pa~=pb then return pa>pb end
  if a.x~=b.x then return a.x<b.x end
  if a.y~=b.y then return a.y<b.y end
  return tostring(a.key)<tostring(b.key)
 end)
 return result
end
function V.PlayerZoneMatches(token,map)
 map=map or token and D.Map(token)
 if not map then return end
 local zone=GetRealZoneText and GetRealZoneText()
 if not zone or zone==''then return end
 if zone==map[3]then return true end
 if IsInInstance and IsInInstance()then return end
 local parents=D.OutdoorZones(zone)
 return parents and (','..parents..','):find(','..token..',',1,true)~=nil
end
function V.PlayerPosition(token)
 if not token or token~=V.Token()or not D.HasMap(token)then return end
 local map=D.Map(token)
 if not V.PlayerZoneMatches(token,map)then return end
 local area=GetCurrentMapAreaID and GetCurrentMapAreaID()
 if area and D.OutdoorZones(area)then return end
 if GetCurrentMapDungeonLevel and (GetCurrentMapDungeonLevel()or 0)>0 then return end
 local x,y=GetPlayerMapPosition('player')
 if not x or not y or x<=0 or y<=0 or x>1 or y>1 then return end
 return x,y,map
end
local function trackMiniMarkerClick(canvas)
 -- Listen on the map itself so regular pins never take its mouse input.
 canvas:HookScript('OnMouseDown',function(self,button)
  if self~=miniCanvas or not shown(mini)or button~='RightButton' or not GetCursorPosition or not MouseIsOver then return end
  mini.markerPress=nil
  local best
  for _,pin in pairs(mini.byKey)do
   if pin.entry and pin.entry.trackedStyle and mini.wanted[pin.entry.key]
      and shown(pin)and MouseIsOver(pin)
      and (not best or layers[pin.entry.style]>layers[best.entry.style])then best=pin end
  end
  if best then
   local x,y=GetCursorPosition()
   mini.markerPress={pin=best,entry=best.entry,x=x,y=y}
  end
 end)
 canvas:HookScript('OnMouseUp',function(self,button)
  if self~=miniCanvas or not mini or button~='RightButton'then return end
  local press=mini.markerPress
  mini.markerPress=nil
  if not press or press.pin.entry~=press.entry or not shown(press.pin)
     or not MouseIsOver(press.pin)or IsMouselooking and IsMouselooking()then return end
  local x,y=GetCursorPosition()
  if (x-press.x)^2+(y-press.y)^2>25 then return end
  if E.Questing.ClearDungeonMarker(press.entry)then
   dismiss(mini)
   if MiniMapTrackingDropDown and UIDROPDOWNMENU_OPEN_MENU==MiniMapTrackingDropDown and CloseDropDownMenus then
    CloseDropDownMenus()
   end
  end
 end)
end
function V.InitMini()
 if not Minimap then return end
 if mini and miniCanvas==Minimap then return not (InCombatLockdown()and protected(mini))end
 if InCombatLockdown()then return end
 V.HideMini()
 miniTip=miniTip or createTip('StormUIQuestPinTooltip',UIParent)
 mini=viewport(Minimap,false);miniCanvas=Minimap
 mini.focusRing=V.CreateMiniFocus(mini,Minimap)
 trackMiniMarkerClick(Minimap)
 mini.byKey,mini.fading,mini.wanted,mini.free={},{},{},{}
 mini.motion={};mini.selection={}
 mini.nativeLabels,mini.nativeRefs={},{}
 for i=1,maxMini do
  local widget=pin(mini,false);widget:Hide();mini.pins[i]=widget
 end
 mini:Hide()
 return true
end
local function mapRange(zoom)
 local indoorZoom=GetCVar and tonumber((GetCVar('minimapInsideZoom')))
 local outdoorZoom=GetCVar and tonumber((GetCVar('minimapZoom')))
 local inside
 if indoorZoom==zoom and outdoorZoom~=zoom then inside=true
 elseif outdoorZoom~=zoom or indoorZoom==zoom then inside=IsIndoors and IsIndoors()end
 return (inside and indoor or outdoor)[math.max(1,math.min(6,zoom+1))]
end
local function canHoverMini()
 if not MouseIsOver or (IsMouselooking and IsMouselooking())
    or (IsMouseButtonDown and IsMouseButtonDown('RightButton'))then return end
 local focus=GetMouseFocus and GetMouseFocus()
 return not focus or focus==Minimap or focus==MinimapCluster or focus==WorldFrame
end
local function miniHover(count)
 local hovered,priority,dot
 if canHoverMini()then
   -- Minimap pins stay mouse-transparent so pings and dragging still reach the map.
   for i=1,count do
    local widget=ranked[i].widget
    local rank=widget and widget:IsShown()and layers[widget.entry.style]
    if rank and (not priority or rank>priority)and MouseIsOver(widget)then hovered,priority=widget,rank end
   end
   local expanded=mini.expandedPin
   if not hovered and expanded and tipEntry and tipOwner==expanded and expanded.entry==tipEntry and mini.wanted[tipEntry.key]then
    dot=hoveredSpawn(mini.spawnOverlay,mini)
    if dot or nearSpawnPin(expanded)then hovered=expanded end
    if dot and dot.key==tipEntry.key then dot=nil end
   end
 end
 if not hovered then dismiss(mini)
 elseif tipOwner~=hovered or tipEntry~=hovered.entry or tipDot~=dot or not miniTip:IsShown()then pinTooltip(hovered,nil,dot)end
 return hovered
end
local function firstNearby(entries,left)
 local lo,hi=1,#entries+1
 while lo<hi do
  local mid=math.floor((lo+hi)/2)
  if entries[mid].x<left then lo=mid+1 else hi=mid end
 end
 return lo
end
local function insideMini(x,y,marginX,marginY,square)
 return math.abs(x)<=marginX and math.abs(y)<=marginY and (square or (x/marginX)^2+(y/marginY)^2<=1)
end
local function miniGuideDetail(entry,questID)
 if not entry.details then return end
 for _,detail in ipairs(entry.details)do
  local style=detail.style
  if (style=='objective'or style=='handoff'or style=='turnin'or style=='trackedTurnIn')
     and (not questID or detail.quest.id==questID)then return detail end
 end
end
function V.MiniGuideTargets(entries,yield,focus)
 local result={}
 local focused=focus and {questID=focus}
 for i,entry in ipairs(entries)do
  if miniGuideDetail(entry)then
   result[#result+1]=entry
   if focused and miniGuideDetail(entry,focus)then focused[#focused+1]=entry end
  end
  if i%128==0 then yield()end
 end
 return result,focused and #focused>0 and focused or nil
end
local function nearestMiniDestination(targets,x,y,map)
 local right=firstNearby(targets,x*10000)
 local left=right-1
 local best,distance=nil,math.huge
 while left>0 or right<=#targets do
  local west,east=targets[left],targets[right]
  local dxWest=west and x-west.x/10000 or math.huge
  local dxEast=east and east.x/10000-x or math.huge
  local entry,dx
  if dxWest<=dxEast then entry,dx=west,dxWest;left=left-1
  else entry,dx=east,dxEast;right=right+1 end
  dx=dx*map[1]
  local horizontal=dx*dx
  if horizontal>=distance then break end
  local dy=(entry.y/10000-y)*map[2]
  local candidate=horizontal+dy*dy
  if candidate<distance then best,distance=entry,candidate end
 end
 return best
end
-- Facing is counterclockwise from north. Compare in world space before the
-- rotating minimap transforms the arrow. The dot product wraps across north.
local courseThreshold=math.cos(2*math.pi*.01)
function V.GuideOnCourse(east,north,facing)
 return facing~=nil and north*math.cos(facing)-east*math.sin(facing)>=courseThreshold-1e-10
end
local function updateMiniGuide(selection,targets,x,y,map,cosine,sine)
 local motion=mini.motion
 local guide=mini.guide
 if selection.destinationVisible or not targets or #targets==0 then
  hideMiniGuide(mini)
  if motion.guideTargets~=targets then motion.guideTargets,motion.guideTarget=nil,nil end
  return
 end
 if not guide and InCombatLockdown()then return end
 local now=GetTime()
 local newTargets=motion.guideTargets~=targets
 if newTargets or not motion.guideAt or now>=motion.guideAt then
  motion.guideAt=now+.4
  local dx=(x-(motion.guideSearchX or x))*map[1]
  local dy=(y-(motion.guideSearchY or y))*map[2]
  if newTargets or not motion.guideTarget or dx*dx+dy*dy>=36 then
   motion.guideTarget=nearestMiniDestination(targets,x,y,map)
   motion.guideTargets,motion.guideSearchX,motion.guideSearchY=targets,x,y
  end
 end
 local target=motion.guideTarget
 local dx,dy=(target.x/10000-x)*map[1],(y-target.y/10000)*map[2]
 local length=math.sqrt(dx*dx+dy*dy)
 if length==0 then hideMiniGuide(mini);return end
 local u,v=(dx*cosine+dy*sine)/length,(dy*cosine-dx*sine)/length
 if not guide then
  guide=CreateFrame('Frame',nil,miniCanvas);guide:SetSize(18,18);guide:EnableMouse(false)
  guide:SetFrameLevel(mini:GetFrameLevel()+layers.turnin+2)
  local function glow(texture,size,alpha)
   local tex=guide:CreateTexture(nil,'ARTWORK')
   tex:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\]]..texture..'.tga')
   tex:SetSize(size,size);tex:SetPoint('CENTER',guide,'CENTER')
   tex:SetBlendMode('ADD');tex:SetVertexColor(.08,1,.54,alpha)
   return tex
  end
  guide.halo=glow('PortraitHalo',21,.75)
  guide.core=glow('PortraitSpark',34,.95)
  guide.icon=guide:CreateTexture(nil,'OVERLAY')
  guide.icon:SetTexture([[Interface\Minimap\ROTATING-MINIMAPGUIDEARROW]])
  guide.icon:SetSize(32,32);guide.icon:SetPoint('CENTER',guide,'CENTER')
  mini.guide=guide
 end
 local aligned=V.GuideOnCourse(dx/length,dy/length,GetPlayerFacing and GetPlayerFacing())
 if guide.aligned~=aligned then
  guide.aligned=aligned
  if aligned then guide.halo:Show();guide.core:Show()
  else guide.halo:Hide();guide.core:Hide()end
 end
 local rim=motion.square and math.max(math.abs(u),math.abs(v))or 1
 local px,py=u*math.max(1,motion.width/2-10)/rim,v*math.max(1,motion.height/2-10)/rim
 if guide.x~=px or guide.y~=py then
  guide:ClearAllPoints();guide:SetPoint('CENTER',mini,'CENTER',px,py)
  guide.x,guide.y=px,py
 end
 if guide.u~=u or guide.v~=v then
  local c,s=v*.5,u*.5
  guide.icon:SetTexCoord(.5-c-s,.5+s-c,.5-c+s,.5+s+c,.5+c-s,.5-s-c,.5+c+s,.5-s+c)
  guide.u,guide.v=u,v
 end
 if guide.entry~=target or guide.questID~=targets.questID then
  guide.entry,guide.questID=target,targets.questID
  guide.detail=miniGuideDetail(target,targets.questID)
 end
 if not guide:IsShown()then guide:Show()end
end
local function showGuideTooltip(guide)
 if tipOwner==guide and guide.tipDetail==guide.detail and guide.tipQuestID==guide.questID and miniTip:IsShown()then return end
 if activeTip then dismiss(activeTip==miniTip and mini or world)end
 anchorMiniTooltip(miniTip,guide)
 miniTip:ClearLines()
 local detail=guide.detail
 local turnIn=detail.style=='turnin'or detail.style=='trackedTurnIn'
 local title=guide.questID and 'Focused quest 'or 'Nearest quest '
 miniTip:SetText(title..(turnIn and 'turn-in'or 'objective'),1,.82,0)
 miniTip:AddLine(questTitle(detail),M.TitleColor(detail.quest))
 M.AppendObjective(miniTip,detail)
 guide.tipDetail,guide.tipQuestID=detail,guide.questID
 tipOwner,tipEntry,activeTip=guide,nil,miniTip
 miniTip:Show()
end
local spawnCell,spawnBin=120,40
local function collectSpawn(tiles,entry,x,y)
 local column,row=math.floor(x/spawnCell),math.floor(y/spawnCell)
 local key=row*1024+column
 local group=tiles[key]
 if not group then group={points={},bins={}};tiles[key]=group end
 local col,line=math.floor(x/spawnBin)%3,math.floor(y/spawnBin)%3
 local binKey=line*3+col+1
 local bin=group.bins[binKey]
 if not bin then bin={column=col,row=line,count=0,x=0,y=0};group.bins[binKey]=bin end
 bin.count,bin.x,bin.y=bin.count+1,bin.x+x,bin.y+y
 group.points[#group.points+1]={entry=entry,x=x,y=y,bin=bin}
end
local function representative(group)
 if #group.points==1 then return group.points[1].entry end
 -- Near neighbors increase a bin's influence on the center. Choose the actual
 -- spawn closest to that center, using local density to resolve equal distances.
 local centerX,centerY,weight=0,0,0
 for _,bin in pairs(group.bins)do
  local density=bin.count
  local x,y=bin.x/bin.count,bin.y/bin.count
  for _,neighbor in pairs(group.bins)do
   if neighbor~=bin and math.abs(neighbor.column-bin.column)<=1 and math.abs(neighbor.row-bin.row)<=1 then
    local dx,dy=neighbor.x/neighbor.count-x,neighbor.y/neighbor.count-y
    if dx*dx+dy*dy<=spawnBin*spawnBin then density=density+neighbor.count*.5 end
   end
  end
  bin.density=density
  centerX,centerY,weight=centerX+bin.x*density,centerY+bin.y*density,weight+bin.count*density
 end
 centerX,centerY=centerX/weight,centerY/weight
 local best,distance
 for _,point in ipairs(group.points)do
  local dx,dy=point.x-centerX,point.y-centerY
  local score=dx*dx+dy*dy
  if not best or score<distance or score==distance and point.bin.density>best.bin.density then
   best,distance=point,score
  end
 end
 return best.entry
end
function V.FixedSpawnPins(entries,token,yield,zoneMap)
 local map=D.Map(token)
 if not map then return entries end
 local locations,tiles,selected={},{},{}
 local function add(id,entry,x,y)
  local questTiles=tiles[id]
  if not questTiles then questTiles={};tiles[id]=questTiles end
  collectSpawn(questTiles,entry,x,y)
  local row=locations[id]
  if not row then row={};locations[id]=row end
  row[#row+1]=entry
 end
 for index,entry in ipairs(entries)do
  if entry.exactSpawn then
   local x,y=entry.x/10000*map[1],entry.y/10000*map[2]
   if entry.members then for id in pairs(entry.members)do add(id,entry,x,y)end
   else add(entry.firstQuest.quest.id,entry,x,y)end
  else selected[entry.key]=entry end
  if index%64==0 then yield()end
 end
 local count=0
 for _,questTiles in pairs(tiles)do
  for _,group in pairs(questTiles)do
   local entry=representative(group)
   selected[entry.key]=entry
   count=count+1
   if count%64==0 then yield()end
  end
 end
 local result=V.Sorted(selected,not zoneMap)
 result.spawnLocations=locations
 return result
end
local function drawExpandedSpawns(motion,x,y,cosine,sine,range)
 local overlay=mini.spawnOverlay
 if not overlay or not mini.expandedPin or overlay.locations~=mini.selection.entries.spawnLocations then return end
 local factor=motion.range/range
 local painted,projected=overlay.painted,overlay.projected
 for key in pairs(painted)do painted[key]=nil end
 local count,reveals=0,false
 for _,entry in ipairs(overlay.points)do
  local dx,dy=(entry.x/10000-x)*motion.mapX,(y-entry.y/10000)*motion.mapY
  local rx,ry=(dx*cosine+dy*sine)*factor,(dy*cosine-dx*sine)*factor
  if insideMini(rx,ry,motion.marginX,motion.marginY,motion.square)then
   count=count+1
   local point=projected[count]
   if not point then point={};projected[count]=point end
   point.entry,point.rx,point.ry=entry,rx*motion.width,ry*motion.height
   if not mini.wanted[entry.key]then reveals=true end
  end
 end
 for i=count+1,#projected do projected[i].entry=nil end
 if reveals and count>1 then
  local pixel=pixelUnit(overlay)
  for i=1,count do
   local point=projected[i]
   paintSpawnIcon(overlay,i,point.entry,mini,'CENTER',point.rx,point.ry,pixel)
  end
 else count=0 end
 if count>0 or overlay.used>0 then coverSpawnPins(overlay,mini.pins)end
 local hoveredEntry=tipOwner==mini.expandedPin and tipDot or mini.expandedPin.entry
 paintSpawnFocus(overlay,hoveredEntry and hoveredEntry.key)
 finishSpawnOverlay(overlay,count)
end
local function addHoveredSpawns(row,left,right,points,seen)
 if not row then return end
 for i=firstNearby(row,left),#row do
  local entry=row[i]
  if entry.x>right then break end
  if not seen[entry.key]then
   points[#points+1]=entry;seen[entry.key]=true
  end
 end
end
expandHover=function(pin)
 local entry=pin and pin.entry
 local locations=mini.selection.entries and mini.selection.entries.spawnLocations
 local spawns=entry and entry.exactSpawn and not entry.members and locations and locations[entry.firstQuest.quest.id]
 if not entry or not entry.exactSpawn or not locations or spawns and #spawns<=1 then
  if mini.expandedPin then
   mini.expandedPin=nil
   clearSpawnOverlay(mini.spawnOverlay)
  end
  return
 end
 local overlay=mini.spawnOverlay
 if not overlay and InCombatLockdown()then return end
 local motion=mini.motion
 local span=.71/motion.mapX
 local left,right=(motion.x-span)*10000,(motion.x+span)*10000
 mini.expandedPin=pin
 if overlay and overlay.locations==locations and sameSpawnQuests(overlay.entry,entry)
    and left>=overlay.left and right<=overlay.right then
  paintSpawnFocus(overlay,tipOwner==pin and tipDot and tipDot.key or entry.key)
  if overlay.used>0 then fadeSpawnOverlay(overlay,1)end
  return
 end
 local buffer=span*5000
 left,right=left-buffer,right+buffer
 local points,seen={},{}
 if entry.members then
  for id in pairs(entry.members)do addHoveredSpawns(locations[id],left,right,points,seen)end
 else addHoveredSpawns(spawns,left,right,points,seen)end
 if #points==0 then clearSpawnOverlay(overlay);return end
 if not overlay then overlay=createSpawnOverlay(mini,mini);mini.spawnOverlay=overlay end
 overlay.entry,overlay.locations,overlay.points=entry,locations,points
 overlay.left,overlay.right=left,right
 setSpawnColors(overlay,locations,entry)
 local level=mini:GetFrameLevel()+layers.objective
 if overlay:GetFrameLevel()~=level then overlay:SetFrameLevel(level)end
 drawExpandedSpawns(motion,motion.x,motion.y,math.cos(motion.rotation),math.sin(motion.rotation),motion.drawRange)
end
local function visualRange(motion)
 if motion.zoomAt then
  local progress=math.min(1,(GetTime()-motion.zoomAt)/.14)
  if progress<1 then
   return motion.zoomFrom+(motion.range-motion.zoomFrom)*(1-(1-progress)^2)
  end
  motion.zoomAt=nil
 end
 return motion.range
end
function V.MiniZoomChanged()
 return mini and mini.motion.zoom~=nil and mini.motion.zoom~=(Minimap:GetZoom()or 0)
end
local function moveMiniPins(x,y,rotation,force)
 local motion=mini.motion
 local range=visualRange(motion)
 if not force and motion.x==x and motion.y==y and motion.rotation==rotation and motion.drawRange==range then return end
 motion.x,motion.y,motion.rotation,motion.drawRange=x,y,rotation,range
 local factor=motion.range/range
 local cosine,sine=math.cos(rotation),math.sin(rotation)
 for _,widget in pairs(mini.byKey)do
  local entry=widget.entry
  local dx,dy=(entry.x/10000-x)*motion.mapX,(y-entry.y/10000)*motion.mapY
  local rx,ry=(dx*cosine+dy*sine)*factor,(dy*cosine-dx*sine)*factor
  local px,py=rx*motion.width,ry*motion.height
  if widget.x~=px or widget.y~=py then
   widget:ClearAllPoints()
   widget:SetPoint('CENTER',mini,'CENTER',px,py)
   widget.x,widget.y=px,py
  end
  if widget.waitForZoom and insideMini(rx,ry,motion.marginX,motion.marginY,motion.square)then
   widget.waitForZoom=nil
   widget:Show()
   fadeMiniPin(widget,1)
  end
 end
 drawExpandedSpawns(motion,x,y,cosine,sine,range)
end
function V.MoveMini(token)
 if not mini or not mini:IsVisible()or not next(mini.byKey)or (InCombatLockdown()and protected(mini))then return end
 local x,y=V.PlayerPosition(token)
 if not x then V.HideMini();return end
 local rotation=mini.motion.rotating and GetPlayerFacing()or 0
 moveMiniPins(x,y,rotation)
end
function V.NativeMiniLabel(text)
 if type(text)~='string'then return end
 if text:find('|',1,true)then text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')end
 return text:match('^%s*(.-)%s*$'):lower()
end
local function nativeMiniIdentity()
 local tip=GameTooltip
 if not shown(tip)or not tip.GetOwner then return end
 local owner=tip:GetOwner()
 local focus=GetMouseFocus and GetMouseFocus()
 local ownedByMap=owner==Minimap or MinimapCluster and owner==MinimapCluster
 if focus and focus~=WorldFrame and focus~=UIParent then
  local child=focus
  while ownedByMap and child and child~=Minimap and child~=MinimapCluster do
   child=child.GetParent and child:GetParent()
  end
  if child~=Minimap and (not MinimapCluster or child~=MinimapCluster)then return end
 end
 local cursorOnMap=focus==Minimap or MouseIsOver and MouseIsOver(Minimap)
 if not ownedByMap and (not cursorOnMap or owner and owner~=UIParent and owner~=WorldFrame)then return end
 if tip.GetItem and tip:GetItem()then return end
 local unitName,unit
 if tip.GetUnit then unitName,unit=tip:GetUnit()end
 if unit and not ownedByMap then return end
 local id=unit and M.NPCId(UnitGUID(unit))
 if unit and not id then return end
 return math.max(1,tip:NumLines()),id,unitName and V.NativeMiniLabel(unitName)
end
function V.HasNativeMiniTooltip()return nativeMiniIdentity()~=nil end
local function nativeEndpointKey(ref)
 return ref.kind=='O'and -ref.id or ref.id
end
local function rebuildMiniEntry(entry,include)
 local visible={}
 for _,point in ipairs(entry.miniLocations)do
  if include(nativeRef(point[3]),point[3])then
   V.Collect(visible,point[1],point[2],point[3],point[4],nil,nil,entry.miniClustering,false,true)
  end
 end
 return visible[entry.key]
end
local function resolveNativeEntry(entries,name,id)
 local key,best
 local function matches(ref,detail)
  if not ref or id and (ref.kind~='U'or ref.id~=id)then return end
  return V.NativeMiniLabel(ref.name)==name or not id and V.NativeMiniLabel(detail.quest.title)==name
 end
 for _,entry in ipairs(entries)do
  local ref
  if entry.miniLocations then
   for _,point in ipairs(entry.miniLocations)do
    local candidate=nativeRef(point[3])
    if matches(candidate,point[3])then
     local found=nativeEndpointKey(candidate)
     if key and key~=found then return nil,true end
     key,ref=found,candidate
    end
   end
  elseif entry.nativeEndpoint and matches(entry.nativeEndpoint,entry.firstQuest)then
   ref=entry.nativeEndpoint
  end
  if ref then
   local found=nativeEndpointKey(ref)
   if key and key~=found then return nil,true end
   key=found
   local candidate=entry.miniLocations and rebuildMiniEntry(entry,matches)or entry
   if candidate and (not best or candidate.questCount>best.questCount or (candidate.questCount==best.questCount
      and layers[candidate.style]>layers[best.style]))then best=candidate end
  end
 end
 return best,key
end
local function cursorMapPoint(x,y,map,motion,cosine,sine)
 if not GetCursorPosition then return end
 local mx,my=Minimap:GetCenter()
 if not mx or not my then return end
 local px,py=GetCursorPosition()
 local scale=Minimap:GetEffectiveScale()
 local rx,ry=(px/scale-mx)/motion.width,(py/scale-my)/motion.height
 if math.abs(rx)>.55 or math.abs(ry)>.55 then return end
 return x+(rx*cosine-ry*sine)*motion.range/map[1],y-(rx*sine+ry*cosine)*motion.range/map[2]
end
local function updateNativeMini(entries,token,x,y,map,cosine,sine)
 local count,id,unitLabel=nativeMiniIdentity()
 local labels,refs=mini.nativeLabels,mini.nativeRefs
 local changed=mini.nativeUnit~=id or mini.nativeUnitLabel~=unitLabel or mini.motion.entries~=entries
 for i=1,count or 0 do
  local line=_G['GameTooltipTextLeft'..i]
  local label=line and line:GetText()or ''
  if labels[i]~=label then labels[i]=label;changed=true end
 end
 for i=#labels,(count or 0)+1,-1 do labels[i]=nil;changed=true end
 if changed then
  mini.nativeUnit,mini.nativeUnitLabel=id,unitLabel
  for key in pairs(refs)do refs[key]=nil end
  mini.nativeEntry=nil
 end
 if changed and #labels>0 then
  local buckets={}
  local function add(detail)
   local ref=detail.ref
   refs[nativeEndpointKey(ref)]=ref
   V.Collect(buckets,0,0,detail,nil,nil,nil,1,false,true)
  end
  local first=true
  for _,text in ipairs(labels)do
   for line in text:gmatch('[^\r\n]+')do
    local name=V.NativeMiniLabel(line)
    if name~=''then
     local unitID=(name==unitLabel or first and not unitLabel)and id or nil
     first=false
     local entry,key=resolveNativeEntry(entries,name,unitID)
     if entry then
      if entry.members then for _,detail in pairs(entry.members)do add(detail)end
      else add(entry.firstQuest)end
     elseif not key and E.Questing.NativeMiniOffer then
      E.Questing.NativeMiniOffer(token,name,unitID,add)
     end
    end
   end
  end
  mini.nativeEntry=buckets[0]
 end
 local pins=mini.nativePins
 if not next(refs)and not pins then return end
 local now=GetTime()
 if next(refs)then
  if not pins then pins={};mini.nativePins=pins end
  local observedX,observedY=cursorMapPoint(x,y,map,mini.motion,cosine,sine)
  for key,ref in pairs(refs)do
   local seen=pins[key]
   if not seen or seen.name~=ref.name then
    seen={};pins[key]=seen
    mini.nativeRevision=(mini.nativeRevision or 0)+1
   end
   seen.name,seen.x,seen.y=ref.name,observedX or x,observedY or y
   seen.located=observedX~=nil
   seen.untilTime=now+(seen.located and 90 or 20)
  end
 end
 for key,seen in pairs(pins)do
  local dx,dy=(x-seen.x)*map[1],(y-seen.y)*map[2]
  local inside
  if seen.located then
   local range=mini.motion.range
   inside=insideMini((-dx*cosine+dy*sine)/range,(dy*cosine+dx*sine)/range,.53,.53,mini.motion.square)
  else inside=dx*dx+dy*dy<=20*20 end
  if now>=seen.untilTime or not inside then
   pins[key]=nil
   mini.nativeRevision=mini.nativeRevision+1
  end
 end
 mini.nativePins=next(pins)and pins or nil
 return mini.nativePins
end
local function nativeRefCovered(pins,ref)
 local seen=ref and pins and pins[nativeEndpointKey(ref)]
 return seen and seen.name==ref.name
end
function V.CoveredEndpoint(ref,detail,pins,preferNative)
 if not ref then return false end
 if nativeRefCovered(pins,ref)then return true end
 -- A talk objective can require a disguise before the native blip appears.
 -- Only suppress a ready hand-in when we actually observed its native pin.
 return preferNative and detail.style~='handoff'and detail.style~='turnin'
end
local coveredEndpoint=V.CoveredEndpoint
local function visibleMiniEntry(entry,pins,preferNative)
 if entry.trackedStyle or trackedEndpoint(entry.style)then return entry end
 if not pins and not preferNative then return entry end
 if entry.nativeEndpoint and not entry.miniLocations then
  if not coveredEndpoint(entry.nativeEndpoint,entry.firstQuest,pins,preferNative)then return entry end
  return
 end
 if not entry.miniLocations then return entry end
 if entry.nativeRevision~=mini.nativeRevision or entry.preferNative~=preferNative then
  entry.nativeRevision,entry.preferNative=mini.nativeRevision,preferNative
  entry.remainingMiniEntry=entry
  for _,point in ipairs(entry.miniLocations)do
   local ref=nativeRef(point[3])
   if coveredEndpoint(ref,point[3],pins,preferNative)then
    entry.remainingMiniEntry=rebuildMiniEntry(entry,function(candidate,detail)
     return not coveredEndpoint(candidate,detail,pins,preferNative)
    end)
    break
   end
  end
 end
 return entry.remainingMiniEntry
end
-- One mouse-transparent magnifier keeps the original hit boxes, clustering
-- and ping coordinates intact. The guide can rotate while hovered.
function V.CreateMiniFocus(view,canvas)
 local f=CreateFrame('Frame',nil,canvas)
 f:EnableMouse(false);f:SetFrameLevel(view:GetFrameLevel()+layers.turnin+3)
 local function layer(name,order,r,g,b,a)
  local t=f:CreateTexture(nil,order)
  t:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\]]..name..'.tga')
  t:SetPoint('CENTER');t:SetVertexColor(r,g,b,a)
  return t
 end
 f.shadow=layer('PortraitHalo','BACKGROUND',.04,.02,0,1)
 f.glow=layer('PortraitSpark','BORDER',1,.65,.12,.92)
 f.glow:SetBlendMode('ADD')
 f.rim=layer('PortraitHalo','ARTWORK',1,.84,.26,1)
 f.icon=f:CreateTexture(nil,'OVERLAY');f.icon:SetPoint('CENTER')
 f:Hide()
 return f
end
function V.FocusMini(view,pin,dot)
 local f=view.focusRing
 if not pin then
  if f.source then f:Hide();f.source=nil end
  return
 end
 local guide=pin==view.guide
 local source=dot or pin.icon
 local small=dot or pin.dotPixel
 local size=guide and 30 or small and 15 or math.max(23,pin.questPinSize*1.8)
 local entry=dot and dot.spawnEntry or pin.entry
 if f.source~=source or f.size~=size or f.entry~=entry or f.tint~=pin.dotColor then
  f.source,f.size,f.entry,f.tint=source,size,entry,pin.dotColor
  f:ClearAllPoints();f:SetPoint('CENTER',source,'CENTER')
  f:SetSize(size,size);f.rim:SetSize(size,size);f.shadow:SetSize(size+3,size+3)
  f.glow:SetSize(size*2.3,size*2.3)
  local width=guide and 44 or small and 7 or size*.87
  f.icon:SetSize(width,width);f.icon:SetTexture(source:GetTexture())
  if dot then f.icon:SetVertexColor(unpack(dot.spawnColor))
  else f.icon:SetVertexColor(pin.r or 1,pin.g or 1,pin.b or 1,1)end
  f.icon:SetTexCoord(source:GetTexCoord())
  f.u,f.v=pin.u,pin.v
  f:Show()
 elseif guide and (pin.u~=f.u or pin.v~=f.v)then
  f.icon:SetTexCoord(source:GetTexCoord());f.u,f.v=pin.u,pin.v
 end
end
local function updateMiniTooltip(shownCount)
 local nativeEntry=mini.nativeEntry
 local hovered
 if nativeEntry then
  if tipOwner~=Minimap or tipEntry~=nativeEntry or not miniTip:IsShown()then pinTooltip(Minimap,nativeEntry)end
 elseif shown(mini.guide)and canHoverMini()and MouseIsOver(mini.guide)then
  showGuideTooltip(mini.guide)
  V.FocusMini(mini,mini.guide)
  return
 elseif shownCount>0 then hovered=miniHover(shownCount)
 else dismiss(mini)
 end
 expandHover(hovered)
 local overlay=mini.spawnOverlay
 V.FocusMini(mini,hovered,hovered and tipDot and overlay and overlay.painted[tipDot.key])
end
function V.PaintMini(entries,token,percent,clustering)
 if not mini or not shown(Minimap)then return end
 local combat=InCombatLockdown()
 if combat and protected(mini)then return end
 local x,y,map=V.PlayerPosition(token)
 if not x then V.HideMini();return end
 local rotating=GetPlayerFacing and GetCVar and GetCVar('rotateMinimap')=='1'
 local rotation=rotating and GetPlayerFacing()or 0
 local width,height=mini:GetWidth(),mini:GetHeight()
 if width<=0 or height<=0 then V.HideMini();return end
 local settings=E.Interface and E.Interface.Minimap and E.Interface.Minimap.LayoutSettings
 local layout=settings and settings()
 local square=layout and layout.enabled and layout.square
 local zoom=Minimap:GetZoom()or 0
 local range=mapRange(zoom)
 local cosine,sine=math.cos(rotation),math.sin(rotation)
 local count=0
 local size,pixel=pixelSize(mini,E.QuestingLoader.PinSize(15,percent))
 local objectiveSize=pixelSize(mini,E.QuestingLoader.PinSize(13.5,percent))
 local trackingSize=pixelSize(mini,E.QuestingLoader.PinSize(11.25,percent))
 local motion=mini.motion
 local zoomChanged=motion.range and motion.range~=range
 if motion.token~=token then V.ClearNativeMini()end
 if zoomChanged then motion.zoomFrom,motion.zoomAt=visualRange(motion),GetTime()end
 motion.range,motion.zoom=range,zoom
 motion.mapX,motion.mapY=map[1]/range,map[2]/range
 motion.width,motion.height,motion.rotating=width,height,rotating
 local margin=size/2+1
 local marginX,marginY=math.max(.1,.5-margin/width),math.max(.1,.5-margin/height)
 motion.marginX,motion.marginY,motion.square=marginX,marginY,square
 local nativePins=updateNativeMini(entries,token,x,y,map,cosine,sine)
 local preferNative=D.provider=='Epoch'and E.Settings('questing').nativeMinimapEndpoints~=false
 motion.entries,motion.token=entries,token
 local selection=mini.selection
 local limit=clustering and clustering<3 and maxPreciseMini or maxMini
 if combat then limit=math.min(limit,#mini.pins)end
 local level=mini:GetFrameLevel()
 local nativeRevision=mini.nativeRevision
 -- Cursor hover and fades still update when the visible pin selection is unchanged.
 if selection.entries==entries and selection.token==token and selection.x==x and selection.y==y
    and selection.rotation==rotation and selection.range==range and selection.map==map
    and selection.width==width and selection.height==height and selection.square==square
    and selection.size==size and selection.objectiveSize==objectiveSize and selection.trackingSize==trackingSize
    and selection.level==level
    and selection.nativeRevision==nativeRevision and selection.preferNative==preferNative
    and selection.limit==limit and selection.combat==combat and selection.clustering==clustering then
  moveMiniPins(x,y,rotation)
  updateMiniGuide(selection,entries.focusedGuideTargets or entries.guideTargets,x,y,map,cosine,sine)
  updateMiniTooltip(selection.count)
  return
 end
 if selection.entries~=entries then selection.dotPalette=nil end
 if selection.token~=token then selection.dots=nil end
 selection.entries,selection.token,selection.x,selection.y=entries,token,x,y
 selection.rotation,selection.range,selection.map=rotation,range,map
 selection.width,selection.height,selection.square=width,height,square
 selection.size,selection.trackingSize,selection.level=size,trackingSize,level
 selection.objectiveSize=objectiveSize
 selection.nativeRevision,selection.preferNative=nativeRevision,preferNative
 selection.limit,selection.combat,selection.clustering=limit,combat,clustering
 -- A rotated square fits inside this radius. Skip the rest of the zone.
 local radius=(square and .71 or .5)*range
 local span=.71*range/map[1]
 local top,bottom=(y-radius/map[2])*10000,(y+radius/map[2])*10000
 local right=(x+span)*10000
 local guideTargets=entries.focusedGuideTargets or entries.guideTargets
 local guideQuestID=guideTargets and guideTargets.questID
 local nativeDestinationVisible=false
 for i=firstNearby(entries,(x-span)*10000),#entries do
  local entry=entries[i]
  if entry.x>right then break end
  -- Clusters may project to a different member after native deduplication.
  if entry.miniLocations or (entry.y>=top and entry.y<=bottom)then
   local location=visibleMiniEntry(entry,nativePins,preferNative)
   local checkNative=guideTargets and #guideTargets>0 and not nativeDestinationVisible and location~=entry
   if location or checkNative then
    local projected=location or entry
    local dx,dy=(projected.x/10000-x)*motion.mapX,(y-projected.y/10000)*motion.mapY
    local rx,ry=dx*cosine+dy*sine,dy*cosine-dx*sine
    if insideMini(rx,ry,marginX,marginY,square)then
     if checkNative then
      local detail=miniGuideDetail(entry,guideQuestID)
      nativeDestinationVisible=detail and coveredEndpoint(nativeRef(detail),detail,nativePins,preferNative)or false
     end
     if location then
      count=count+1
      local candidate=ranked[count]
      if not candidate then candidate={};ranked[count]=candidate end
      candidate.entry,candidate.distance=location,rx*rx+ry*ry
     end
    end
   end
  end
 end
 for i=count+1,#ranked do ranked[i]=nil end
 table.sort(ranked,function(a,b)
  local astarter,bstarter=priorityEndpoint(a.entry.style),priorityEndpoint(b.entry.style)
  if astarter~=bstarter then return astarter end
  if astarter and a.entry.style~=b.entry.style then return layers[a.entry.style]>layers[b.entry.style]end
  if (a.entry.exactSpawn==true)~=(b.entry.exactSpawn==true)then return a.entry.exactSpawn==true end
  if a.entry.tracking~=b.entry.tracking then return not a.entry.tracking end
  return a.distance<b.distance
 end)
 local wanted,free=mini.wanted,mini.free
 for key in pairs(wanted)do wanted[key]=nil end
 for id in pairs(miniQuestCoverage)do miniQuestCoverage[id]=nil end
 local used,objectiveCount=0,0
 local index=1
 -- Keep explicit pickup and turn-in tracking ahead of background quest pins.
 while used<limit and index<=count and priorityEndpoint(ranked[index].entry.style)do
  wanted[ranked[index].entry.key]=true
  used=used+1;index=index+1
 end
 -- First give every in-range quest a representative from its saved locations.
 for i=index,count do
  if used>=limit then break end
  local entry=ranked[i].entry
  if not entry.exactSpawn then break end
  local uncovered=false
  if entry.members then
   for id in pairs(entry.members)do
    if not miniQuestCoverage[id]then uncovered=true;miniQuestCoverage[id]=true end
   end
  else
   local id=singleQuestID(entry)
   if id and not miniQuestCoverage[id]then uncovered=true;miniQuestCoverage[id]=true end
  end
  if uncovered then
   wanted[entry.key]=true
   used=used+1;objectiveCount=objectiveCount+1
  end
 end
 -- Keep the previous density limit for optional duplicate objective pins.
 for i=index,count do
  if used>=limit then break end
  local entry=ranked[i].entry
  if not wanted[entry.key]and (not entry.exactSpawn or objectiveCount<9)then
   wanted[entry.key]=true
   used=used+1
   if entry.exactSpawn then objectiveCount=objectiveCount+1 end
  end
 end
 local shownCount,shownObjectives=0,0
 selection.destinationVisible=nativeDestinationVisible
 for i=1,count do
  local entry=ranked[i].entry
  if wanted[entry.key]then
   shownCount=shownCount+1
   if entry.style=='objective'then shownObjectives=shownObjectives+1 end
   ranked[shownCount],ranked[i]=ranked[i],ranked[shownCount]
   if not selection.destinationVisible and miniGuideDetail(entry,guideQuestID)then selection.destinationVisible=true end
  end
 end
 selection.count=shownCount
 -- Two thresholds keep pins from changing shape repeatedly at the rim while moving.
 selection.dots=clustering==1 and shownObjectives>=(selection.dots and 11 or 15)
 local dotPixel
 if selection.dots then
  if not selection.dotPalette then selection.dotPalette={points={},groups={},count=0}end
  dotPixel=pixel*math.max(.8,E.QuestingLoader.PinSize(1,percent))
 end
 for _,widget in ipairs(mini.pins)do
  if not widget.entry then free[#free+1]=widget
  elseif not wanted[widget.entry.key]then
   if zoomChanged or widget.waitForZoom or not visibleMiniEntry(widget.entry,nativePins,preferNative)then
    releaseMiniPin(mini,widget)
    free[#free+1]=widget
   else fadeMiniPin(widget,0)end
  end
 end
 for i=1,shownCount do
  local selected=ranked[i]
  local key=selected.entry.key
  local widget=mini.byKey[key]
  if not widget then
   widget=table.remove(free)
   if not widget and not combat and #mini.pins<limit+8 then
    widget=pin(mini,false);mini.pins[#mini.pins+1]=widget
   end
   if not widget then
    for outgoing in pairs(mini.fading)do
     if outgoing.fadeTarget==0 and not wanted[outgoing.entry.key]then
      releaseMiniPin(mini,outgoing);widget=outgoing;break
     end
    end
   end
   mini.byKey[key]=widget
   widget:SetAlpha(0)
   widget.waitForZoom=motion.zoomAt~=nil
  end
  selected.widget=widget
  local entry=selected.entry
  local useDot=dotPixel and entry.style=='objective'
  local color=useDot and miniDotColor(selection.dotPalette,entry)or nil
  local dotScale=useDot and dotPixel or nil
  setSize(widget,useDot and 7*dotPixel or entry.tracking and trackingSize or entry.style=='objective'and objectiveSize or size)
  if widget.entry~=entry or widget.dotColor~=color or widget.dotPixel~=dotScale then
   setEntry(widget,entry,color,dotScale)
  end
  local layer=level+1+layers[selected.entry.style]
  if widget:GetFrameLevel()~=layer then widget:SetFrameLevel(layer)end
  if not widget.waitForZoom then
   if not widget:IsShown()then widget:Show()end
   if zoomChanged then
    mini.fading[widget]=nil
    widget.fadeTarget=1
    if widget:GetAlpha()~=1 then widget:SetAlpha(1)end
   else fadeMiniPin(widget,1)end
  end
 end
 for i=#free,1,-1 do free[i]=nil end
 moveMiniPins(x,y,rotation,true)
 updateMiniGuide(selection,guideTargets,x,y,map,cosine,sine)
 if shownCount>0 then
  if not mini:IsShown()then mini:Show()end
 elseif not next(mini.byKey)then hide(mini)end
 updateMiniTooltip(shownCount)
end
end

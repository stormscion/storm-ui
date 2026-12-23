-- Version 1 shares only the leaves declared below. Keep wire IDs and ranges
-- stable. New fields, types or semantics require a new format version.
do
local E=EpochModsStormscion
local P=E.Profiles
local S={}
E.LayoutSharing=S

local prefix='SUIL1:'
local maxCode=65536
local groups,groupByID,fields,fieldByID={},{},{},{}
local group
local function section(id,label)
 group={id=id,label=label,fields={}}
 groups[#groups+1]=group
 groupByID[id]=group
end
local function path(id)
 local keys={}
 for key in id:gmatch('[^.]+')do keys[#keys+1]=key end
 return keys
end
local function field(id,kind,minimum,maximum,optional)
 assert(not fieldByID[id],id)
 local entry={id=id,group=group,path=path(id),kind=kind,min=minimum,max=maximum,optional=optional}
 group.fields[#group.fields+1]=entry
 fields[#fields+1]=entry
 fieldByID[id]=entry
 return entry
end
local function add(base,kind,names,minimum,maximum,optional)
 for name in names:gmatch('%S+')do field(base..'.'..name,kind,minimum,maximum,optional)end
end
local function flags(base,names,optional)add(base,'bool',names,nil,nil,optional)end
local function numbers(base,names,minimum,maximum,optional)add(base,'number',names,minimum,maximum,optional)end
local function integers(base,names,minimum,maximum,optional)add(base,'integer',names,minimum,maximum,optional)end
local function colors(base,names,kind)add(base,kind or 'rgb',names)end
local function choices(base,names,values,optional)
 local allowed={}
 for value in values:gmatch('%S+')do allowed[value]=true end
 add(base,'choice',names,allowed,nil,optional)
end
local anchorPoints='TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT'
local function position(base,x,y,units,optional)
 local value=field(base..'.'..(x or 'x'),'position',units,nil,optional)
 value.second=path(base..'.'..(y or 'y'))
end

section('playerframe','Unit Frames')
flags('playerframe','enabled playerSmoothBars playerCombatGlow expandedHealth targetRange')
flags('playerframe','playerLowHealthPulse playerFadeOutOfCombat targetFadeOutOfCombat targetRangeHideUnknown')
flags('playerframe','portraitEffects playerClassPortrait targetClassPortrait playerEliteDragon priestPortrait priestPortraitTimer')
flags('playerframe','priestPlayerValues priestTargetValues priestAbsorbPlayer priestAbsorbTarget priestAbsorbTargetTarget priestAbsorbFocus priestAbsorbSchoolColor priestRangeTint priestManaTint')
integers('playerframe','animatedPortraits',1,4)
integers('playerframe','playerEliteDragonStyle',1,2)
integers('playerframe','unitBarTexture',1,5)
numbers('playerframe','unitFadeOpacity',0,100)
numbers('playerframe','priestAbsorbOpacity priestRangeStrength',0,100)
numbers('playerframe','priestRangeSize',1,100)
numbers('playerframe','priestValueFontSize',6,24)
numbers('playerframe','priestPlayerValueX priestTargetValueX',-100,100)
numbers('playerframe','priestPlayerValueY priestTargetValueY',-50,50)
numbers('playerframe','priestPortraitSize',8,32)
numbers('playerframe','priestPortraitX priestPortraitY',-30,30)
numbers('playerframe','targetRangeSize',20,44)
numbers('playerframe','targetRangeX',-100,100)
numbers('playerframe','targetRangeY',-50,50)
colors('playerframe','targetRangeColor priestAbsorbColor','named')
flags('playerframe.nativeAppearance','enabled player target hideHits')
flags('playerframe.nativeHealPrediction','enabled player target targettarget focus direct hots sharedStyle matchResources')
numbers('playerframe.nativeHealPrediction','opacity',0,100)
colors('playerframe.nativeHealPrediction','directColor hotColor')
local function native(name,attached)
 -- Arrange checks live anchor dependencies and protected visibility. These
 -- codes carry static geometry and leave attachment/visibilityRule local.
 local base='interface.nativeLayout.'..name
 position(base,nil,nil,'center',true)
 if attached then
  position(base,'parentOffsetX','parentOffsetY','local',true)
  position(base,'targetOffsetX','targetOffsetY','local',true)
 end
 numbers(base,'scale',.25,2,true)
 numbers(base,'alpha',0,1,true)
 numbers(base,'width height',1,2048,true)
 flags(base,'hidden',true)
end
for name in ('PlayerFrame TargetFrame FocusFrame CastingBarFrame WatchFrame ChatFrame1 WorldMapFrame DurabilityFrame UIErrorsFrame BankFrame QuestTimerFrame VehicleSeatIndicator VehicleMenuBar VehicleMenuBarLeaveButton'):gmatch('%S+')do native(name)end
for name in ('TargetFrameToT FocusFrameToT PetFrame TotemFrame RuneFrame PlayerFrameAlternateManaBar'):gmatch('%S+')do native(name,true)end
local legacyComboPath=path('interface.nativeLayout.ComboFrame')
local firstLegacyCombo=#fields+1
native('ComboFrame',true)
for i=firstLegacyCombo,#fields do fields[i].legacyCombo=true end
local comboField=field('interface.nativeLayout.TargetFrame.comboPoints','targetCombo',nil,nil,true)
for i=1,4 do
 native('PartyMemberFrame'..i)
 native('PartyMemberFrame'..i..'PetFrame',true)
 native('GroupLootFrame'..i)
 if i<=3 then native('MirrorTimer'..i)end
end

section('groupFrames','Party & Raid')
flags('groupFrames','enabled showHeals showShields fadeOutOfRange showHots showDefensives showDispels colorDebuffIcons showMissing showPreparation showRoles showLeader showLootMaster showThreat threatBar fitNames')
integers('groupFrames','role',1,5)
integers('groupFrames','textOutline power',1,3)
integers('groupFrames','nameLimit',0,24)
numbers('groupFrames','rangeOpacity',5,100)
for _,groupName in ipairs({'party','raid'})do
 local base='groupFrames.'..groupName
 position(base,nil,nil,'edge')
 flags(base,'native showSelf hidePortrait horizontal')
 numbers(base,'width',36,320)
 numbers(base,'height',12,100)
 numbers(base,'gap',0,40)
 numbers(base,'scale',40,200)
 integers(base,'barTexture',1,6)
 integers(base,'nameVisibility healthText',1,3)
 numbers(base,'nameSize healthSize',6,14)
 colors(base,'nameColor healthColor')
end
flags('groupFrames.party','pets tooltipsAtFrame')
numbers('groupFrames.party','powerHeight',0,20)
flags('groupFrames.raid','groupsVertical tanks keepTanks')
numbers('groupFrames.raid','groupGap',0,40)
integers('groupFrames.raid','layoutMode',1,3)
flags('groupFrames.raid.tile','horizontal groupsVertical showSelf')
numbers('groupFrames.raid.tile','width height',36,76)
numbers('groupFrames.raid.tile','gap groupGap',0,40)
integers('groupFrames.raid.tile','nameAnchor healthAnchor',1,3)
integers('groupFrames.raid.tile','hotAnchor defensiveAnchor debuffAnchor prepAnchor badgeAnchor markAnchor',1,4)
integers('groupFrames.raid.tile','powerEdge hotEdge threatEdge',1,5)
position('groupFrames.tanks',nil,nil,'edge')
flags('groupFrames.tanks','horizontal')

section('nameplates','Nameplates')
flags('nameplates','enabled npAlwaysHealth npHoverHealth npFitCollision npOpaque npAggroGlow npCompactClassification npNameHoverFull npNameHoverColorEnabled npDots npDebuffs npBuffs npComboPoints npLowerAuraIcons npHoverIconGrow')
numbers('nameplates','npScalePercent',20,150)
numbers('nameplates','npNameSizePercent',25,100)
numbers('nameplates','npXOffset npYOffset npBuffXOffset npBuffYOffset',-200,200)
numbers('nameplates','npIconSize',8,60)
numbers('nameplates','npHoverIconGrowth',0,100)
integers('nameplates','npDebuffAnchor npBuffAnchor',1,4)
integers('nameplates','npMaxIcons',1,20)
integers('nameplates','npTankThreat',1,3)
field('nameplates.npNameHoverColor','hex')

section('auras','Player Auras & Spell Tracking')
flags('auras','enabled thickTextOutline showCPABuffs showCPADebuffs showWeaponEnchants hideBlizzardBuffs hideBlizzardDebuffs hideBlizzardWeaponEnchants hideBuffStacks hideDebuffStacks priestDebuffBackground flashBuffs flashDebuffs hideBuffSwipe hideDebuffSwipe')
integers('auras','countdownDisplay',1,5)
numbers('auras','debuffBackgroundOpacity',0,100)
numbers('auras','debuffPulseSeconds',.5,3)
for _,kind in ipairs({'buff','debuff'})do
 integers('auras',kind..'Limit',1,64)
 integers('auras',kind..'IconsPerRow',1,16)
 numbers('auras',kind..'IconSize',12,48)
 numbers('auras',kind..'Scale',.25,2)
 numbers('auras',kind..'StackSize '..kind..'TimerSize',6,24)
 integers('auras',kind..'Growth',1,4)
 integers('auras',kind..'Wrap',1,2)
 integers('auras',kind..'Align',1,3)
 numbers('auras',kind..'Gap '..kind..'RowGap',0,24)
end
colors('auras.debuffColors','magic disease curse poison other','named')
for _,row in ipairs({'Buffs','Debuffs'})do
 local base='auras.'..row
 position(base,nil,nil,'edge',true)
 choices(base,'point',anchorPoints,true)
 flags(base,'flowOrigin',true)
end
for _,kind in ipairs({'dots','buffs','cooldowns'})do
 local base='auras.combatTimers.'..kind
 position(base,nil,nil,'center')
 integers(base,'mode',1,4)
 integers(base,'limit',1,16)
 numbers(base,'width',110,420)
 numbers(base,'height',14,32)
 numbers(base,'size',22,64)
 numbers(base,'timelineWidth',200,640)
 numbers(base,'miniWidth',200,640)
 numbers(base,'miniSize',22,64)
 numbers(base,'scale',.5,2)
end
flags('auras.combatTimers','icons time timelineBackground minimalTimeline myBuffs')
flags('auras.combatTimers','timelineUpwards',true)
numbers('auras.combatTimers','pinStyle',1,5,true)
integers('auras.combatTimers','timelineAuras',1,3)
integers('auras.combatTimers','horizon',1,6)
integers('auras.combatTimers','names',1,3)
integers('auras.combatTimers','texture',1,5)
for _,kind in ipairs({'missing','procs','cooldowns','priorityDebuffs','triggers'})do
 local base='auras.trackers.'..kind
 position(base,nil,nil,'center')
 flags(base,'enabled hidden showDuration')
 numbers(base,'opacity',0,100)
 numbers(base,'size',12,72)
 numbers(base,'gap',0,30)
 numbers(base,'scale',.25,2)
 integers(base,'limit perLine',1,32)
 integers(base,'align growth',1,4)
end

section('resources','Resources & Cast Bars')
flags('resources','enabled continuousMeters parallelHorizontal parallelSwapped segmentAnimation segmentTint statusIcons statusIconSquares healPrediction healPredictionSharedStyle castSpark')
flags('resources','layoutHidden',true)
position('resources','parallelX','parallelY','center')
integers('resources','parallelDirection',1,2)
integers('resources','segmentCount',10,32)
numbers('resources','parallelCurvature',0,4)
numbers('resources','parallelScale',.4,2.5)
numbers('resources','parallelDistance',4,600)
numbers('resources','parallelSpacing',4,24)
numbers('resources','segmentGapPixels',0,20)
numbers('resources','healPredictionOpacity',0,100)
for _,kind in ipairs({'health','mana','shield'})do
 local base='resources.'..kind
 flags(base,'enabled reverse oocFade')
 numbers(base,'width',8,60)
 numbers(base,'height',3,24)
 numbers(base,'textX textY',-300,300)
 numbers(base,'opacity oocOpacity',0,100)
 colors(base,'background textColor','rgba')
 if kind~='shield'then
  flags(base,'textEnabled textInherit lowHealthOpacity')
  integers(base,'style outline',1,3)
  integers(base,'textMode visibility',1,4)
  numbers(base,'fontSize',6,48)
  numbers(base,'textScale',25,250)
  colors(base,'color lowColor','rgba')
 end
end
flags('resources.shield','stackedReadout outside hideText flashExpiringShield')
integers('resources.shield','displayMode attach',1,2)
numbers('resources.shield','gap shellThickness',0,100)
numbers('resources.shield','textFontSize',6,48)
choices('resources.shield','segmentStyle','rounded chevron curved')
choices('resources.shield','textOutline','none outline thick')
colors('resources.shield','meterColor','rgba')
flags('resources.lanes','enabled emptyBackdrop compact timingGuides separateChannelColor comboNative comboCompact durationIcons')
numbers('resources.lanes','width swingWidth',1,20)
numbers('resources.lanes','castWidth',3,20)
numbers('resources.lanes','gap',2,20)
numbers('resources.lanes','comboSize',6,32)
numbers('resources.lanes','comboSpacing',0,20)
integers('resources.lanes','comboStyle',1,3)
numbers('resources.lanes','opacity backdropOpacity',0,100)
colors('resources.lanes','backdropColor hotColor castColor channelColor swingColor powerColor debuffColor fiveSecondColor comboColor comboEmptyColor')
for _,kind in ipairs({'otherOutside','otherInside','anchorFree','shared','shieldFree'})do
 flags('resources.lanes',kind..'Custom '..kind..'OocFade')
 numbers('resources.lanes',kind..'OocOpacity',0,100)
 colors('resources.lanes',kind..'Color')
end
numbers('resources.horizontalTimers','castWidth swingWidth',0,460,true)
numbers('resources.horizontalTimers','castHeight swingHeight',0,38,true)
numbers('resources.horizontalTimers','castStyle',1,2,true)
integers('resources.horizontalTimers','swingStyle',1,2,true)
flags('resources.horizontalTimers','showSpellRank showCastIcon showCastSpark showLagSpark contextCastColors',true)
flags('resources.horizontalTimers','resourceStyleOverride',true)
integers('resources.horizontalTimers','timerPrecision timerOutline',1,3,true)
integers('resources.horizontalTimers','timerFontSize',7,24,true)
numbers('resources.horizontalTimers','sparkIntensity',10,100,true)
for _,kind in ipairs({'cast','playerSwing','targetSwing'})do
 local base='resources.horizontalTimers.layouts.'..kind
 position(base,nil,nil,'center',true)
 numbers(base,'scale',.5,2,true)
 numbers(base,'width',70,460,true)
 numbers(base,'height',8,38,true)
 flags(base,'hidden borderless',true)
end

section('actionBars','Action Bars')
flags('actionBars','enabled')
flags('interface.actionLayout','enabled snap hideArt hideStacks showEmpty showPager')
numbers('interface.actionLayout','gap',0,18)
flags('interface.actionLabels','hotkeys macros')
for _,spec in ipairs({{'main',12},{'bottomLeft',12},{'bottomRight',12},{'right',12},{'right2',12},{'pet',10},{'stance',10},
 {'possess',2,true},{'vehicle',nil,true},{'menu',10},{'bags',6},{'paging',3},{'xp'},{'reputation'},
 {'page2',12},{'page3',12},{'page4',12},{'page5',12},{'page6',12}})do
 local base='interface.actionLayout.'..spec[1]
 field('interface.actionBarOutsideCombatOpacity.'..spec[1],'number',0,100).version=3
 field('interface.actionBarFadeHover.'..spec[1],'bool').version=3
 position(base..'.position',nil,nil,'center',true)
 flags(base,'custom backdrop',true)
 if not spec[3]then flags(base,'hidden',true)end
 numbers(base,'scale',45,160,true)
 numbers(base,'opacity',20,100,true)
 if spec[2]then
  integers(base,'direction',1,4,true)
  integers(base,'columns',1,spec[2],true)
  if not spec[3]then integers(base,'count',1,spec[2],true)end
 end
 if spec[2]==12 then integers(base,'emptySlots',1,3,true)end
end
flags('interface.actionLayout.menu','compact',true)
numbers('interface.actionLayout.menu','gap',0,18,true)
numbers('interface.actionLayout.bags','gap',0,18,true)
section('experience','Experience & Reputation')
integers('interface.experience','mode',1,3)
choices('interface.experience','anchor','actionBars screen',true)
flags('interface.experience','hidden levelCircle hideReputation',true)
position('interface.experience.position',nil,nil,'center',true)
position('interface.experience.readoutPosition',nil,nil,'local',true)
colors('interface.experience','color restedColor reputationColor')
numbers('interface.experience','width',70,2048,true)
numbers('interface.experience','height',3,24,true)
numbers('interface.experience','scale',50,160,true)
numbers('interface.experience','opacity',25,100,true)

section('minimapControls','Minimap & World Map')
flags('minimapControls','enabled')
flags('interface.minimapLayout','enabled hidden')
flags('interface.minimapButtons','zoom calendar map')
flags('interface','worldMapCoords worldMapDrag')
numbers('interface.minimapLayout','scale',1,4)
numbers('interface.minimapLayout','cluster',1,2)
position('interface.minimapLayout',nil,nil,'edge')
choices('interface.minimapLayout','point relative',anchorPoints)
native('MinimapCluster');native('MinimapZoneTextButton')
integers('interface.groupMapPins','mode',1,3)
numbers('interface.groupMapPins','scale',50,200)
section('questing','Questing')
flags('questing','enabled worldMap minimap nameplateIcons mapScaleOverride completionNotice')
integers('questing','mapClustering',1,5)
integers('questing','zoneClustering miniClustering',1,3)
numbers('questing','iconScale worldPinScale miniPinScale',60,160)
numbers('questing','dungeonPanelOpacity',0,100)
position('questing.completionBannerLayout',nil,nil,'edge',true)
numbers('questing.completionBannerLayout','width',120,640,true)
numbers('questing.completionBannerLayout','height',44,120,true)
numbers('questing.completionBannerLayout','scale',50,175,true)

section('bags','Bags')
flags('bags','equipmentQualityBorders excludeBagBarQualityBorders')
numbers('bags','backgroundOpacity',0,100)
flags('bags.unified','enabled categories splitMaterials alignedRows showKeys')
integers('bags.unified','columns',3,18)
numbers('bags.unified','scale',50,150)
position('bags.unified.position',nil,nil,'edge',true)
native('StormUIBackpackAnchor')
section('itemrack','Gear Rack Displays')
flags('itemrack','trinkets vertical showText fadeNearReady fadeOutOfCombat readyGlow')
field('itemrack.trinketOocOpacity','number',0,100).version=3
position('itemrack',nil,nil,'center')
numbers('itemrack','size',16,96)
numbers('itemrack','spacing swapSpacing',0,32)
numbers('itemrack','scale',.5,2)
numbers('itemrack','readySeconds',0,60)

section('displays','HUD Displays')
flags('displays.loot','enabled items rolls money professions skills quests')
position('displays.loot',nil,nil,'center')
position('displays.loot','rollX','rollY','center',true)
numbers('displays.loot','rollScale',50,150,true)
flags('displays.loot','rollPlaced',true)
numbers('displays.loot','scale',50,175)
numbers('displays.loot','backdrop',0,85)
flags('displays.banners','reputation flightPaths')
flags('displays.combat','enabled incoming outgoing outcomes icons extras ready')
numbers('displays.combat','scale',50,175)
for _,side in ipairs({'incoming','outgoing','ready'})do position('displays.combat',side..'X',side..'Y','center')end
section('alerts','Alerts')
flags('alerts','ccEnabled')
flags('alerts.loc','showBackground showRedLines enableAnimations enablePulse showStatusText dynamicTextOn timerDecimal')
flags('alerts.loc','layoutHidden',true)
numbers('alerts.loc','frameScale',.25,2)
position('alerts.loc','frameX','frameY','edge')
choices('alerts.loc','framePoint frameRelative',anchorPoints)
section('nearby','Nearby List')
flags('nearby','showList')
position('nearby',nil,nil,'center',true)
numbers('nearby','scale',50,150,true)

section('combatText','Combat Text')
flags('combatText','enabled icons names spellNames schoolColors classColors partialEffects overheal overkill shortAmounts')
numbers('combatText','normalSize',8,40)
numbers('combatText','criticalSize',8,60)
numbers('combatText','opacity',10,100)
numbers('combatText','iconScale',25,250)
integers('combatText','outline',1,3)
for _,kind in ipairs({'incoming','outgoing','notices','ready'})do
 local base='combatText.areas.'..kind
 position(base,nil,nil,'center')
 numbers(base,'width',65,650)
 numbers(base,'height',12,500)
 numbers(base,'scale',35,200)
 numbers(base,'opacity normalOpacity criticalOpacity',0,100)
 numbers(base,'backdrop',0,85)
 numbers(base,'iconScale',0,250)
 numbers(base,'duration stickyDuration',.25,8)
 numbers(base,'fade stickyFade',0,.98)
 numbers(base,'spacing',0,40)
 numbers(base,'normalSize',0,60)
 numbers(base,'criticalSize',0,75)
 integers(base,'capacity',1,32)
 integers(base,'outline normalOutline criticalOutline',0,3)
 flags(base,'overrideAppearance hidden icons iconOnly damageIcons healingIcons otherIcons')
 choices(base,'style','Straight Parabola Angled Horizontal Static Three_Lanes Three_Lane_Crit QuickFade')
 choices(base,'stickyStyle','Pow Static Three_Lane_Crit QuickFade')
 choices(base,'behavior','Normal CurvedLeft CurvedRight AngleUp AngleDown GrowUp GrowDown Jiggle')
 choices(base,'direction stickyDirection','Up Down Left Right Alternate')
 choices(base,'stickyBehavior','Normal CurvedLeft CurvedRight AngleUp AngleDown GrowUp GrowDown Jiggle')
 choices(base,'alignment stickyAlignment','Left Center Right')
 choices(base,'iconSide','Left Right')
end

section('combatMeter','Combat Meter')
flags('combatMeter','enabled hidden collapsed classColors barBorders showShare headerOnHover showBackground')
position('combatMeter',nil,nil,'center')
colors('combatMeter','barColor barBorderColor')
integers('combatMeter','barTexture',1,6)
integers('combatMeter','font iconMode',1,4)
integers('combatMeter','numberFormat',1,2)
integers('combatMeter','readout outline',1,3)
numbers('combatMeter','textSize',8,20)
numbers('combatMeter','barBorderSize',0,4)
numbers('combatMeter','scale',40,160)
numbers('combatMeter','width',210,560)
numbers('combatMeter','rowHeight',15,34)
numbers('combatMeter','rowGap',0,12)
integers('combatMeter','rows',3,16)
numbers('combatMeter','background idleOpacity combatOpacity',0,100)

section('cooldowns','Cooldowns')
flags('cooldowns','enabled text fit decimals swipe actionReadyFlash flash colorByExpiry')
integers('cooldowns','format',1,4)
numbers('cooldowns','textSize',6,48)
numbers('cooldowns','swipeOpacity',0,100)
numbers('cooldowns','warning',1,100)
colors('cooldowns','soonColor shortColor longColor')
for _,kind in ipairs({'actions','equipment','trinkets','rings','nativeAuras','playerBuffs','playerDebuffs','nameplates','groupBuffs','groupFrames'})do
 local base='cooldowns.surfaces.'..kind
 integers(base,'swipe flash',1,3,true)
 integers(base,'text',1,kind=='nameplates'and 4 or 3,true)
 flags(base,'customOpacity',true)
 numbers(base,'opacity',0,100,true)
end
section('chat','Chat')
flags('chat.colors','classNames raid')
flags('chat.layout','buttons unclamp resize')
section('tooltips','Tooltips')
flags('tooltips','enabled')
flags('interface.tooltipStyle','enabled hideHealth')
numbers('interface.tooltipStyle','scale',.5,2)
flags('interface.tooltipAnchor','follow')
integers('interface.tooltipAnchor','mode corner',1,4)
numbers('interface.tooltipAnchor','followX followY cursorX cursorY',-128,128)
position('interface.tooltipAnchor',nil,nil,'edge')
section('interface','Interface Styling')
flags('interface.errorLayout','enabled compact quickFade')
flags('interface','hideGryphons stockAuraSwipes')
numbers('interface','actionBarsFadeOpacity',0,100)
section('healing','Healing Appearance')
colors('healing','directColor hotColor')
numbers('healing','opacity',0,100)
section('rings','Radial Rings Appearance')
numbers('rings','scale',45,135)
flags('rings','animate')
section('stormbar','StormBar')
field('stormbar.bars','stormbars',nil,nil,true)

local function finite(value)
 return type(value)=='number'and value==value and math.abs(value)<math.huge
end
local function numberText(value)
 if value==0 then return '0'end
 return (('%.10f'):format(value):gsub('0+$',''):gsub('%.$',''))
end
local function bounded(value,low,high,integer)
 return finite(value)and value>=low and value<=high and (not integer or value%1==0)
end
local function parseNumber(token)
 if #token<=24 and token:match('^%-?%d+%.?%d*$')then return tonumber(token)end
end
local function read(data,keys)
 for _,key in ipairs(keys)do
  if type(data)~='table'then return end
  data=data[key]
 end
 return data
end
local function screen()
 local width,height=UIParent:GetWidth(),UIParent:GetHeight()
 if bounded(width,1,16384)and bounded(height,1,16384)then return width,height end
end
local function positionBounds(units,width,height)
 if units=='local'then return 1,1,2048 end
 return width,height,units=='center'and .5 or 1
end
local function encode(entry,value,second,width,height)
 local kind=entry.kind
 if kind=='stormbars'then
  if value and E.StormBar then return E.StormBar.ExportBars(value)end
  return
 end
 if value==nil and second==nil and entry.optional then return '~'end
 if kind=='targetCombo'then
  local combo=E.NativeLayout.NormalizeComboPoints(value)
  if not combo then return '~'end
  return table.concat({combo.anchor,numberText(combo.x),numberText(combo.y),combo.hidden and '1'or '0'},',')
 end
 if kind=='position'then
  local sx,sy,limit=positionBounds(entry.min,width,height)
  if not (finite(value)and finite(second))then return end
  -- Clamp legacy off-screen anchors to the edge of the destination view.
  local x=math.max(-limit,math.min(limit,value/sx))
  local y=math.max(-limit,math.min(limit,second/sy))
  return numberText(x)..','..numberText(y)
 end
 if kind=='bool'then
  if type(value)=='boolean'then return value and '1'or '0'end
 elseif kind=='number'or kind=='integer'then
  if bounded(value,entry.min,entry.max,kind=='integer')then return numberText(value)end
 elseif kind=='choice'and type(value)=='string'then
  local token=value:gsub(' ','_')
  if entry.min[token]then return token end
 elseif kind=='hex'and type(value)=='string'and #value==6 and value:match('^%x+$')then
  return value:upper()
 elseif (kind=='rgb'or kind=='rgba'or kind=='named')and type(value)=='table'then
  local values={value.r or value[1],value.g or value[2],value.b or value[3]}
  local count=kind=='rgba'and 4 or 3
  if count==4 then values[4]=value.a or value[4]or 1 end
  for i=1,count do
   if not bounded(values[i],0,1)then return end
   values[i]=numberText(values[i])
  end
  return table.concat(values,',')
 end
end
local function decode(entry,token,width,height)
 if entry.kind=='stormbars'then
  local bars=E.StormBar and E.StormBar.ImportBars(token)
  return not not bars,bars
 end
 if token=='~'and entry.optional then return true end
 local kind=entry.kind
 if kind=='targetCombo'then
  local anchor,a,b,hidden=token:match('^(%l+),([^,]+),([^,]+),([01])$')
  if not anchor then return false end
  local N=E.NativeLayout
  local x,y=parseNumber(a),parseNumber(b)
  local limit=anchor=='legacy'and N.LegacyComboOffsetLimit or N.ComboOffsetLimit
  if not (bounded(x,-limit,limit)and bounded(y,-limit,limit))then return false end
  for _,choice in ipairs(N.ComboAnchorChoices(anchor))do
   if choice.value==anchor then return true,N.NormalizeComboPoints({anchor=anchor,x=x,y=y,hidden=hidden=='1'})end
  end
  return false
 end
 if kind=='position'then
  local a,b=token:match('^([^,]+),([^,]+)$')
  if not a then return false end
  local x,y=parseNumber(a),parseNumber(b)
  local sx,sy,limit=positionBounds(entry.min,width,height)
  if bounded(x,-limit,limit)and bounded(y,-limit,limit)then return true,x*sx,y*sy end
 elseif kind=='bool'then
  if token=='0'or token=='1'then return true,token=='1'end
 elseif kind=='number'or kind=='integer'then
  local value=parseNumber(token)
  if bounded(value,entry.min,entry.max,kind=='integer')then return true,value end
 elseif kind=='choice'then
  if entry.min[token]then return true,(token:gsub('_',' '))end
 elseif kind=='hex'then
  if #token==6 and token:match('^%x+$')then return true,token:upper()end
 else
  local a,b,c,d=token:match('^([^,]+),([^,]+),([^,]+),([^,]+)$')
  if kind~='rgba'then a,b,c=token:match('^([^,]+),([^,]+),([^,]+)$')end
  if not a then return false end
  local r,g,bv=parseNumber(a),parseNumber(b),parseNumber(c)
  if not (bounded(r,0,1)and bounded(g,0,1)and bounded(bv,0,1))then return false end
  if kind=='named'then return true,{r=r,g=g,b=bv}end
  if kind=='rgb'then return true,{r,g,bv}end
  local alpha=parseNumber(d)
  if bounded(alpha,0,1)then return true,{r,g,bv,alpha}end
 end
 return false
end

local function selected(scope)
 return scope=='all'and fields or groupByID[scope]and groupByID[scope].fields
end
local function environment()
 local context,profile=P.LayoutContext()
 if not context then return nil,'Waiting for character settings.'end
 local width,height=screen()
 if not width then return nil,'The screen size is unavailable.'end
 return {context=context,profile=profile,width=width,height=height}
end
local function copy(value)
 if type(value)~='table'then return value end
 local result={}
 for key,child in pairs(value)do result[key]=copy(child)end
 return result
end
local function equal(a,b)
 if a==b then return true end
 if type(a)~='table'or type(b)~='table'then return false end
 for key,value in pairs(a)do if not equal(value,b[key])then return false end end
 for key in pairs(b)do if a[key]==nil then return false end end
 return true
end
local function valueForExport(env,entry,keys)
 local value=read(env.profile,keys)
 if value~=nil or entry.optional then return value end
 local owner=keys[1]
 local C=E.CPA
 local baseline=env.defaults[owner]
 if baseline==nil then
  baseline=(E.ProfileDefaults and E.ProfileDefaults(env.profile,owner)or E.DefaultProfile(owner))or {}
  env.defaults[owner]=baseline
 end
 local default=read({[owner]=baseline},keys)
 if default~=nil then return default end
 local fallback=read({[owner]=C and C.defaults and C.defaults[owner]},keys)
 if fallback~=nil then return fallback end
 return read(P.defaults,keys)
end
local function isBuiltinArea(entry)
 return entry.path[1]=='combatText'and entry.path[2]=='areas'
end
local areaPath={'combatText','areas'}
local areaOrderPath={'combatText','order'}
-- Match the initial shape supplied by Combat Text when its load-on-demand
-- runtime first runs. The initial order is also the runtime's default.
local initialAreas={
 incoming={name='Incoming',x=-180,y=15,style='Parabola',behavior='CurvedLeft',iconSide='Left',alignment='Right'},
 outgoing={name='Outgoing',x=180,y=15,style='Parabola',behavior='CurvedRight',iconSide='Right',alignment='Left'},
 notices={name='Notifications',x=0,y=140,style='Straight'},
 ready={name='Static / Ready',x=0,y=-140,style='Static',iconScale=150},
}
local function builtinPresent(profile,entry)
 return not isBuiltinArea(entry)or type(read(profile,{'combatText','areas',entry.path[3]}))=='table'
end
-- Older clients reject unfamiliar keys. Keep older codes whenever their
-- original ranges can express all settings in this export.
local function requiredVersion(entry,value)
 if entry.kind=='stormbars'or entry==comboField then return 2 end
 if entry.id=='playerframe.unitFadeOpacity'and value and value<10 then return 3 end
 return entry.version or 1
end
function S.Export(scope)
 scope=scope or 'all'
 local entries=selected(scope)
 if not entries then return nil,'Unknown layout module.'end
 local env,message=environment()
 if not env then return nil,message end
 env.defaults={}
 local parts={prefix..scope}
 local version=1
 for _,entry in ipairs(entries)do
  if not entry.legacyCombo and (entry~=comboField or E.NativeLayout)and builtinPresent(env.profile,entry)then
   local value=valueForExport(env,entry,entry.path)
   if entry==comboField then value=E.NativeLayout.TargetComboPoints(read(env.profile,{'interface','nativeLayout'}))end
   local second=entry.second and valueForExport(env,entry,entry.second)
   local token=encode(entry,value,second,env.width,env.height)
   if token then
    version=math.max(version,requiredVersion(entry,value))
    parts[#parts+1]=entry.id..'='..token
   end
  end
 end
 if #parts==1 then return nil,'This module has no shareable settings yet.'end
 parts[1]='SUIL'..version..':'..scope
 local code=table.concat(parts,';')
 if #code>maxCode then return nil,'This layout code is too long.'end
 return code
end

local function parse(code,width,height)
 if type(code)~='string'or #code>maxCode then return nil,'Invalid layout code or code is too long.'end
 local first=code:find('%S')
 if not first then return nil,'Paste a Storm UI layout code.'end
 local last=#code-code:reverse():find('%S')+1
 code=code:sub(first,last)
 if code:sub(1,5)=='SUI1:'then
  local T=E.PlayerAuras and E.PlayerAuras.CombatTimers
  local timerData=T and T.ParseLayout(code)
  if not timerData then return nil,'Invalid timer layout code.'end
  local entries={}
  for _,entry in ipairs(groupByID.auras.fields)do
   local values=entry.path[2]=='combatTimers'and timerData[entry.path[3]]
   if values then
    entries[#entries+1]={field=entry,value=values[entry.path[4]],second=entry.second and values[entry.second[4]]}
   end
  end
  return entries,'timers'
 end
 local version,scope,body=code:match('^SUIL([123]):([%a]+);(.+)$')
 version=tonumber(version)
 if not scope or not selected(scope)or body:sub(1,1)==';'or body:sub(-1)==';'or body:find(';;',1,true)then
  return nil,'Malformed layout code.'
 end
 local entries,seen={},{}
 local required=1
 local legacyCombo,hasLegacyCombo={},false
 for part in body:gmatch('[^;]+')do
  local id,token=part:match('^([%w.]+)=([^=]+)$')
  local entry=fieldByID[id]
  if entry==comboField and not E.NativeLayout then return nil,'Target combo points are unavailable.'end
  if not entry or seen[entry]or (scope~='all'and entry.group.id~=scope)then
   return nil,'The code contains an unknown, duplicate or out-of-scope setting.'
  end
  local valid,value,second=decode(entry,token,width,height)
  if not valid then return nil,'Invalid value for '..entry.id..'.'end
  required=math.max(required,requiredVersion(entry,value))
  seen[entry]=true
  if entry.legacyCombo then
   local key=entry.path[4]
   if key=='parentOffsetX'or key=='targetOffsetX'or key=='hidden'then
    legacyCombo[key]=value;hasLegacyCombo=true
    if entry.second then legacyCombo[entry.second[4]]=second end
   end
  else entries[#entries+1]={field=entry,value=value,second=second}end
 end
 if seen[comboField]and hasLegacyCombo then return nil,'The code contains two target combo point layouts.'end
 if version~=required then return nil,'The layout version does not match its settings.'end
 if hasLegacyCombo and E.NativeLayout then
  entries[#entries+1]={field=comboField,value=E.NativeLayout.NormalizeComboPoints(nil,legacyCombo)}
 end
 return entries,scope
end

local plans=setmetatable({},{__mode='k'})
local undo
local function describe(entry,value,second,width,height)
 if value==nil and second==nil then return 'Default'end
 if entry.kind=='stormbars'then return #value..' configured bars'end
 if entry==comboField then
  local combo=E.NativeLayout.NormalizeComboPoints(value)
  if not combo then return 'Default'end
  for _,choice in ipairs(E.NativeLayout.ComboAnchorChoices(combo.anchor))do
   if choice.value==combo.anchor then
    return ('%s (%g, %g)%s'):format(choice.label,combo.x,combo.y,combo.hidden and ' · Hidden'or '')
   end
  end
 end
 if entry.kind=='bool'and type(value)=='boolean'then return value and 'On'or 'Off'end
 local token=encode(entry,value,second,width,height)
 if not token then return 'Local value'end
 if entry.kind=='position'then return ('(%.1f, %.1f)'):format(value,second)end
 if entry.kind=='choice'then return value end
 return token
end
local function hiddenWidgets(bars)
 local notes={}
 for _,bar in ipairs(bars)do
  local edge=bar.edge:sub(1,1)..bar.edge:sub(2):lower()
  for _,widget in ipairs(bar.rows[1])do
   if widget.hidden then
    local entry=E.StormBar.widgets[widget.id]
    local name=widget.label or ''
    if name==''then name=entry and entry.name or widget.id end
    notes[#notes+1]=('%s bar · Will be hidden · %s'):format(edge,name)
   end
  end
 end
 return notes
end
local function leaf(data,keys,value)
 return {path=keys,before=copy(read(data,keys)),value=value}
end
local function matches(before,value)
 if finite(before)and finite(value)then return math.abs(before-value)<.000001 end
 return equal(before,value)
end
function S.Preview(code)
 local env,message=environment()
 if not env then return nil,message end
 local entries,scope=parse(code,env.width,env.height)
 if not entries then return nil,scope end
 local result={scope=scope,groups={},count=0,skipped=0}
 local plan={context=env.context,width=env.width,height=env.height,watches={},changes={}}
 local byGroup={}
 local freshAreas=read(env.profile,areaPath)==nil and read(env.profile,areaOrderPath)==nil
 for _,incoming in ipairs(entries)do
  local entry=incoming.field
  local bootstrap=freshAreas and isBuiltinArea(entry)
  if bootstrap or builtinPresent(env.profile,entry)then
   local current=bootstrap and {combatText={areas=initialAreas}}or env.profile
   local a=leaf(current,entry.path,incoming.value)
   local b=entry.second and leaf(current,entry.second,incoming.second)
   local row=b and {a,b}or {a}
   local legacy=entry==comboField and leaf(current,legacyComboPath)
   if legacy then row[#row+1]=legacy end
   if not bootstrap then plan.watches[#plan.watches+1]=row end
   if not matches(a.before,a.value)or b and not matches(b.before,b.value)or legacy and legacy.before~=nil then
    local module=byGroup[entry.group]
    if not module then
     module={id=entry.group.id,label=entry.group.label,changes={}}
     byGroup[entry.group]=module
    end
    local previous=a.before
    if legacy then previous=E.NativeLayout.NormalizeComboPoints(a.before,legacy.before)end
    local before=describe(entry,previous,b and b.before,env.width,env.height)
    local after=describe(entry,a.value,b and b.value,env.width,env.height)
    local notes=entry.kind=='stormbars'and hiddenWidgets(a.value)
    module.changes[#module.changes+1]={id=entry.id,before=before,after=after,notes=notes or nil}
    row.bootstrap=bootstrap
    if bootstrap then plan.initializesAreas=true end
    plan.changes[#plan.changes+1]=row
    result.count=result.count+1
   end
  else result.skipped=result.skipped+1 end
 end
 for _,module in ipairs(groups)do
  if byGroup[module]then result.groups[#result.groups+1]=byGroup[module]end
 end
 plans[result]=plan
 return result
end

local function flatten(rows)
 local edits={}
 for _,row in ipairs(rows)do for _,edit in ipairs(row)do edits[#edits+1]=edit end end
 return edits
end
local function stillMatches(profile,row,side)
 for _,edit in ipairs(row)do if not equal(read(profile,edit.path),edit[side])then return false end end
 return true
end
function S.Apply(preview)
 local plan=plans[preview]
 if not plan then return false,'Preview the layout code first.'end
 local env,message=environment()
 if not env then return false,message end
 local ok,reason=P.LayoutEditStatus(plan.context)
 if not ok then return false,reason end
 if env.width~=plan.width or env.height~=plan.height then return false,'Screen size changed. Preview the code again.'end
 for _,row in ipairs(plan.watches)do
  if not stillMatches(env.profile,row,'before')then return false,'Layout settings changed. Preview the code again.'end
 end
 local edits={}
 local newAreas
 if plan.initializesAreas then
  if read(env.profile,areaPath)~=nil or read(env.profile,areaOrderPath)~=nil then
   return false,'Scroll areas changed. Preview the code again.'
  end
  newAreas=copy(initialAreas)
  edits[1]={path=areaPath,value=newAreas}
 end
 for _,row in ipairs(plan.changes)do
  for _,edit in ipairs(row)do
   if row.bootstrap then newAreas[edit.path[3]][edit.path[4]]=edit.value
   else edits[#edits+1]=edit end
  end
 end
 ok,reason=P.ApplyLayoutEdits(plan.context,edits)
 if not ok then return false,reason end
 local rows={}
 for _,row in ipairs(plan.changes)do
  local restored={}
  for _,edit in ipairs(row)do restored[#restored+1]=leaf(env.profile,edit.path,edit.before)end
  if not stillMatches(env.profile,row,'before')then rows[#rows+1]=restored end
 end
 undo={context=plan.context,rows=rows}
 plans[preview]=nil
 return true,('%d layout settings applied.'):format(#plan.changes)
end
function S.CanUndo()
 return undo~=nil and #undo.rows>0 and undo.context==P.LayoutContext()
end
function S.Undo()
 if not S.CanUndo()then return false,'No layout import to undo for this profile.'end
 local ok,message=P.LayoutEditStatus(undo.context)
 if not ok then return false,message end
 local _,profile=P.LayoutContext()
 local rows,skipped={},0
 for _,row in ipairs(undo.rows)do
  if stillMatches(profile,row,'before')then rows[#rows+1]=row else skipped=skipped+1 end
 end
 if #rows>0 then
  ok,message=P.ApplyLayoutEdits(undo.context,flatten(rows))
  if not ok then return false,message end
 end
 undo=nil
 return true,('%d layout settings restored. %d later edits kept.'):format(#rows,skipped)
end

local window
local function buildWindow()
 local W,C=E.ConfigWidgets,E.CPA
 local f=CreateFrame('Frame','StormUILayoutSharing',UIParent)
 f:Hide()
 f:SetSize(704,472)
 f:SetPoint('CENTER',UIParent,'CENTER')
 f:SetFrameStrata('FULLSCREEN_DIALOG')
 f:SetClampedToScreen(true)
 f:EnableMouse(true)
 C.SetPanelAppearance(f,'window')
 W.text(f,'Share layouts',16,-14,15,644)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',-4,-4)
 close:SetScript('OnClick',function()f:Hide()end)
 local privacy=W.text(f,'Shares visual settings only. Bindings, automation, equipment sets, history, custom lists, frame attachments and visibility rules stay local.',16,-42,11,666)
 privacy:SetHeight(32)

 local scope='all'
 local options={{value='all',label='Full visual layout'}}
 for _,module in ipairs(groups)do options[#options+1]={value=module.id,label=module.label}end
 local choice=W.dropdown(f,options[1].label,270,function(self)
  E.ResourceChoiceMenu(self,options,scope,function(value,option)
   scope=value
   self:SetText(option and option.label or (groupByID[value]and groupByID[value].label or options[1].label))
  end)
 end)
 choice:SetPoint('TOPLEFT',f,'TOPLEFT',16,-80)
 W.text(f,'Copy with Ctrl+C, or paste a SUIL1, SUIL2 or SUI1 timer code.',16,-116,11,666)

 local codeScroll=CreateFrame('ScrollFrame','StormUILayoutCodeScroll',f,'UIPanelScrollFrameTemplate')
 codeScroll:SetSize(640,72)
 codeScroll:SetPoint('TOPLEFT',f,'TOPLEFT',16,-136)
 local edit=W.editBox(codeScroll,640,72)
 edit:SetAutoFocus(false)
 edit:SetMultiLine(true)
 -- Allow one extra character so a too-long paste cannot become valid by truncation.
 edit:SetMaxLetters(maxCode+1)
 codeScroll:SetScrollChild(edit)
 edit:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 edit:SetScript('OnCursorChanged',function(_,_,y,_,height)
  local top=codeScroll:GetVerticalScroll()
  if -y<top then codeScroll:SetVerticalScroll(-y)
  elseif -y+height>top+72 then codeScroll:SetVerticalScroll(-y+height-72)end
 end)

 local status=W.text(f,'',16,-218,11,666)
 status:SetHeight(30)
 local diff=CreateFrame('ScrollFrame','StormUILayoutDiffScroll',f,'UIPanelScrollFrameTemplate')
 local diffHeight,lineHeight=171,16
 diff:SetSize(640,diffHeight)
 diff:SetPoint('TOPLEFT',f,'TOPLEFT',16,-253)
 local content=CreateFrame('Frame',nil,diff)
 content:SetSize(640,diffHeight)
 diff:SetScrollChild(content)
 local lines,labels={},{}
 for i=1,math.ceil(diffHeight/lineHeight)+1 do
  local label=W.text(content,'',2,0,11,636)
  label:SetHeight(lineHeight)
  if label.SetWordWrap then label:SetWordWrap(false)end
  labels[i]=label
 end
 local function drawDetails()
  local first=math.floor(diff:GetVerticalScroll()/lineHeight)
  for index,label in ipairs(labels)do
   label:ClearAllPoints()
   label:SetPoint('TOPLEFT',content,'TOPLEFT',2,-(first+index-1)*lineHeight)
   label:SetText(lines[first+index]or '')
  end
 end
 diff:HookScript('OnVerticalScroll',drawDetails)
 local preview,apply,back
 local function showDetails(details)
  lines=details
  content:SetHeight(math.max(diffHeight,#lines*lineHeight))
  diff:SetVerticalScroll(0)
  diff:UpdateScrollChildRect()
  drawDetails()
 end
 local function clearPreview()
  preview=nil
  if apply then apply:Disable()end
  showDetails({})
 end
 local function refreshUndo()
  if S.CanUndo()then back:Enable()else back:Disable()end
 end
 local function export()
  local code,message=S.Export(scope)
  if not code then status:SetText(message);return end
  edit:SetText(code)
  edit:SetFocus()
  edit:HighlightText()
  status:SetText('Layout code selected. Press Ctrl+C to copy.')
 end
 local copyButton=W.button(f,'Generate code',124,export)
 copyButton:SetPoint('LEFT',choice,'RIGHT',8,0)
 local paste=W.button(f,'Paste code',106,function()
  edit:SetText('');edit:SetFocus();status:SetText('Press Ctrl+V to paste, then choose Preview changes.')
 end)
 paste:SetPoint('LEFT',copyButton,'RIGHT',8,0)
 edit:SetScript('OnTextChanged',function(self)
  clearPreview()
  status:SetText('')
  local code=self:GetText()
  local _,lineBreaks=code:gsub('\n','')
  self:SetHeight(math.max(72,(math.ceil(#code/76)+lineBreaks)*16+12))
  codeScroll:SetVerticalScroll(0)
  codeScroll:UpdateScrollChildRect()
 end)
 local check=W.button(f,'Preview changes',138,function()
  edit:ClearFocus()
  clearPreview()
  local result,message=S.Preview(edit:GetText())
  if not result then status:SetText(message);return end
  preview=result
  local name,shared=P.Info()
  local target=(name or 'Active profile'):gsub('|','||')
  local count=('%d changes in %s%s.'):format(result.count,target,shared and ' (shared profile)'or '')
  if result.skipped>0 then count=count..' Missing built-in scroll areas were skipped.'end
  status:SetText(count)
  local lines={}
  for _,module in ipairs(result.groups)do
   if #lines>0 then lines[#lines+1]=''end
   lines[#lines+1]='|cffffd174'..module.label..'|r'
   for _,change in ipairs(module.changes)do
    lines[#lines+1]=('%s   %s  →  %s'):format(change.id,change.before,change.after)
    for _,note in ipairs(change.notes or {})do lines[#lines+1]='  '..note end
   end
  end
  showDetails(lines)
  if result.count>0 then apply:Enable()end
 end)
 check:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',16,14)
 back=W.button(f,'Undo import',114,function()
  local ok,message=S.Undo()
  clearPreview();refreshUndo();status:SetText(message)
 end)
 back:SetPoint('LEFT',check,'RIGHT',8,0)
 apply=W.button(f,'Apply changes',128,function()
  local ok,message=S.Apply(preview)
  if ok then clearPreview()end
  refreshUndo();status:SetText(message)
 end)
 apply:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-16,14)
 f:SetScript('OnHide',function()
  edit:ClearFocus()
  if E.HideChoiceMenu then E.HideChoiceMenu()end
 end)
 f:SetScript('OnShow',function()
  f:SetScale(math.min(E.GetConfigScale(),UIParent:GetWidth()/724,UIParent:GetHeight()/492))
  clearPreview();refreshUndo()
  if edit:GetText()==''then status:SetText('Choose a module to generate a code, or paste a code to import.')
  else status:SetText('Preview the code to compare it with your current profile.')end
 end)
 C.RegisterEscapeWindow(f)
 return f
end
function E.OpenLayoutSharing()
 if not E.ConfigWidgets then E.Print('Layout sharing is still loading.');return end
 window=window or buildWindow()
 window:Show()
 return window
end
SLASH_STORMUILAYOUTSHARING1='/suilayout'
SlashCmdList.STORMUILAYOUTSHARING=E.OpenLayoutSharing
end

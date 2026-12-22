-- Record emptiness before module defaults, but defer decisions until WoW has
-- loaded this addon's SavedVariables. Never mistake a temporary load-time DB
-- for a new user's real profile.
local setupOrigins=setmetatable({},{__mode='k'})
-- Product defaults for new users, independent of bundled migration snapshots
-- and the account's optional "save my defaults" snapshot.
local conservativeDefaults
local function presetCopy(value)
 if type(value)~='table'then return value end
 local result={};for k,v in pairs(value)do result[k]=presetCopy(v)end;return result
end
function E.ConservativeProfile(module)
 if conservativeDefaults then return presetCopy(module and conservativeDefaults[module]or(not module and conservativeDefaults)or{}) end
 local p={_stormSetup={version=2,complete=true,conservative=true}}
 for _,key in ipairs({'nameplates','playerframe','auras','resources','alerts','cooldowns','bags','gameplay','chat','interface'})do
  p[key]={enabled=key=='bags'or key=='gameplay'or key=='chat'or key=='interface',_stormConservative=true}
 end
 p.bags.search={enabled=true};p.bags.vendorSell={enabled=false};p.bags.vendorRepair={enabled=false};p.bags.fastLoot={enabled=false}
 p.bags.unified={enabled=false}
 p.bags.affinities={};p.bags.overflow={};p.bags.overrides={};p.bags.hearthstoneCorner='topleft';p.bags.equipmentQualityBorders=false;p.bags.autoSort=false
 p.gameplay.quests={enabled=false};p.gameplay.gossip={enabled=false};p.gameplay.camera={enabled=false};p.gameplay.weather={enabled=false}
 p.chat.colors={classNames=false,raid=false};p.chat.history={extended=true,restore=false}
 p.chat.layout={buttons=false,unclamp=false,resize=false};p.chat.input={arrows=true,invite=false}
 p.interface.worldMapCoords=true;p.interface.worldMapDrag=false
 p.interface.stockAuraSwipes=false
 p.interface.questLogSearch=true;p.interface.spellBookFutureRanks=false;p.interface.mouseover={enabled=false}
 p.interface.actionLayout={enabled=false};p.interface.actionCast={enabled=false};p.interface.experience={mode=1}
 p.interface.minimapLayout={enabled=false,square=false};p.interface.minimapButtons={zoom=false,calendar=false,map=false};p.interface.minimapPing={enabled=false}
 p.interface.groupMapPins={mode=3,scale=100}
 p.interface.tooltipStyle={enabled=false};p.interface.tooltipCombat={hide=false};p.interface.tooltipDetails={target=false,ownRank=false,otherRank=false}
 p.interface.actionLabels={hotkeys=false,macros=false};p.interface.errorFilter={enabled=false};p.interface.errorLayout={enabled=false}
 p.interface.characterSheet={durability=false,vanity=false,alternate=false,extendedStats=false};p.interface.dressup={enabled=false};p.interface.professions={enabled=false};p.interface.trainers={enabled=false}
 p.displays={loot={enabled=false},combat={enabled=false},banners={reputation=false,flightPaths=false}}
 p.combatText={enabled=false,legacyMigrated=true};p.combatMeter={enabled=false};p.nearby={enabled=false};p.automation={restock={enabled=false}}
 p.itemrack={enabled=false,trinkets=false}
 p.playerframe.nativeHealPrediction={enabled=false};p.playerframe.expandedHealth=false;p.playerframe.unitBarTexture=1
 p.playerframe.priestFiveSecond=false
 p.playerframe.nativeAppearance={enabled=false,player=false,target=false,hideHits=false}
 for _,key in ipairs({'priestAbsorbPlayer','priestAbsorbTarget','priestAbsorbTargetTarget','priestAbsorbFocus'})do p.playerframe[key]=false end
 p.resources.healPrediction=false;p.resources.cpaResourceSeeded=true;p.resources.priorityDefaultsV2=true
 p.resources.shield={enabled=false};p.resources.lanes={enabled=true,priorityBuffsV1=true,flashEnabled=false,flashIds='',otherInsideSource=2}
 p.resources.horizontalTimers={cast=false,playerSwing=false,targetSwing=false}
 p.conditionalColors={enabled=true,rules={},order={}}
 for _,key in ipairs({'otherOutside','anchorFree','shared','shieldFree'})do p.resources.lanes[key..'Source']=1;p.resources.lanes[key..'Deleted']=true end
 p.auras.positionsImported=true;p.auras.debuffGrowth=2
 p.auras.countdownDisplay=2
 p.auras.hideBuffStacks=false;p.auras.hideDebuffStacks=false
 p.auras.hideBuffSwipe=false;p.auras.hideDebuffSwipe=false
 p.auras.trackers={sounds=false,emotes=false,separateCooldowns=false,
  missing={enabled=false,flashEnabled=false,items={},x=0,y=160},
  procs={enabled=false,items={},x=0,y=-160,autoExtraAttacks=false,autoEquipmentProcs=false},
  cooldowns={enabled=false,items={},x=0,y=-208},priorityDebuffs={enabled=false,items={}},triggers={enabled=false,items={}}}
 p.nameplates.npSpellIds='';p.nameplates.npSwipe=true
 p.cooldowns.npSwipe=true
 p.cooldowns.surfaces={nativeAuras={swipe=3}}
 p.questing={enabled=false,track_coins=false,overviewOfferClusters=false,completionNotice=true}
 p.groupFrames={enabled=false};p.dungeonLoot={enabled=false,provider=1};p.rings={enabled=false}
 p.minimapControls={enabled=false};p.actionBars={enabled=true};p.tooltips={enabled=true}
 p.alerts.ccEnabled=false;p.alerts.low={enabled=false};p.alerts.announcements={types={}}
 p.alerts.loc={soundEnabled=false};p.alerts.locImported=true
 conservativeDefaults=p
 local result=presetCopy(module and(p[module]or{})or p)
 return result
end
-- WoW reports frame edges in the frame's own effective scale. Convert the
-- edges to UIParent units before using them to place independent HUD frames.
function E.FrameRectInUI(frame)
 local ui=UIParent
 if not(frame and frame.GetLeft and frame.GetRight and frame.GetBottom and frame.GetTop
        and frame.GetEffectiveScale and ui and ui.GetEffectiveScale)then return end
 local l,r,b,t=frame:GetLeft(),frame:GetRight(),frame:GetBottom(),frame:GetTop()
 if not(l and r and b and t and r>l and t>b)then return end
 local scale=frame:GetEffectiveScale()/ui:GetEffectiveScale()
 return l*scale,r*scale,b*scale,t*scale
end
local function setupLayout(p,enhanced)
 local ui=UIParent
 local w=ui and ui.GetWidth and ui:GetWidth()or 1024
 local h=ui and ui.GetHeight and ui:GetHeight()or 768
 local left=ui and ui.GetLeft and ui:GetLeft()or 0
 local bottom=ui and ui.GetBottom and ui:GetBottom()or 0
 local cx,cy=w/2,h/2
 local epsilon=16
 if enhanced then
  p.groupFrames.raid={y=-math.min(160,math.floor(h*.21))}
  local meter=p.combatMeter
  local scale=meter.scale/100
  local height=38+meter.rows*meter.rowHeight+(meter.rows-1)*meter.rowGap
  meter.x=math.floor(cx-epsilon-meter.width*scale/2)
  meter.y=math.floor(92-cy+height*scale/2)
 end
 local r,a=p.resources,p.auras
 r.parallelScale=math.max(.4,math.min(enhanced and .57 or .52,w/1600,h/1100))
 r.parallelDistance=enhanced and 330 or 320
 for _,kind in ipairs({'health','mana','shield'})do
  local meter=r[kind]or{};r[kind]=meter
  if kind=='shield'then meter.textFontSize=16 else meter.fontSize=16;meter.textScale=100 end
 end
 r.parallelY=math.floor(-h*.025)
 local hudRadius=(r.parallelDistance/2+65)*r.parallelScale
 local hudBottom=r.parallelY-112*r.parallelScale
 local timers=a.combatTimers
 local edge=math.ceil(hudRadius)+20
 local space=math.max(200,math.floor(cx-edge-20))
 timers.dots.timelineWidth=math.min(320,space)
 timers.dots.x=-edge-(enhanced and timers.dots.timelineWidth or timers.dots.width)
 timers.dots.y=80
 timers.buffs.x=edge;timers.buffs.y=84
 timers.cooldowns.x=edge;timers.cooldowns.y=-4
 local _,playerRight,playerBottom=E.FrameRectInUI(PlayerFrame)
 local targetLeft,targetRight,targetBottom=E.FrameRectInUI(TargetFrame)
 local _,_,totBottom=E.FrameRectInUI(TargetFrameToT)
 local playerEdge=(playerRight or left+230)-left
 local unitBottom=math.min(playerBottom or bottom+h-100,targetBottom or bottom+h-112,totBottom or bottom+h-130)-bottom

 local missing=a.trackers.missing
 missing.align=2;missing.size=22;missing.limit=4;missing.perLine=4
 missing.x=math.floor((targetLeft and (targetLeft+(targetRight-targetLeft)/2)-left or playerEdge+82)-cx)
 missing.y=math.floor(math.max(h*.65,unitBottom-40)-cy)
 local procs=a.trackers.procs
 procs.align=2;procs.size=enhanced and 30 or 26;procs.y=math.floor(hudBottom-62)
 local cooldowns=a.trackers.cooldowns
 cooldowns.align=2;cooldowns.size=procs.size-4;cooldowns.y=procs.y-procs.size-12
 local priority=a.trackers.priorityDebuffs
 priority.align=2;priority.size=cooldowns.size;priority.y=cooldowns.y-cooldowns.size-12
 local triggers=a.trackers.triggers
 triggers.align=2;triggers.size=procs.size;triggers.y=priority.y-priority.size-12
 p.alerts.loc.frameScale=.6
 p.alerts.loc.framePoint='CENTER';p.alerts.loc.frameRelative='CENTER'
 p.alerts.loc.frameX=0;p.alerts.loc.frameY=(hudBottom-22)/p.alerts.loc.frameScale

 local mapLeft=E.FrameRectInUI(MinimapCluster or Minimap)
 local auraRight=math.min(w-epsilon,math.max(cx+112,(mapLeft or left+w-170)-left-12))
 local buffSize,debuffSize=22,23
 local buffRightGap=24
 if enhanced then
  local unitRight=math.max(playerEdge,(targetRight or left+446)-left)
  local room=auraRight-unitRight-12
  a.buffIconSize=buffSize;a.buffIconsPerRow=math.max(3,math.min(8,math.floor(room/(buffSize+2))))
  a.buffWrap=1;a.buffGrowth=1
  a.debuffIconSize=debuffSize;a.debuffIconsPerRow=math.max(3,math.min(7,math.floor(room/(debuffSize+2))))
  a.Buffs={point='TOPLEFT',x=auraRight-a.buffIconsPerRow*(buffSize+2),y=h-14}
  buffRightGap=14+2*(buffSize+5)+debuffSize+30
 end
 local questLeft,_,questBottom=E.FrameRectInUI(QuestWatchFrame)
 local lootTop=math.min(h*.76,h-buffRightGap)
 local lootRight=w-epsilon
 if questLeft and questBottom and questBottom-bottom<lootTop+12 then lootRight=questLeft-left-12 end
 local lootLeft=cx+hudRadius+12
 if lootRight-lootLeft<122 and questBottom then
  lootRight=w-epsilon;lootTop=math.min(lootTop,questBottom-bottom-12)
 end
 local lootScale=math.max(50,math.min(90,math.floor((lootRight-lootLeft)/244*100)))
 local loot=p.displays.loot
 loot.x=math.floor(lootRight-244*lootScale/100-cx)
 loot.y=math.floor(math.max(180*lootScale/100+36,lootTop)-cy);loot.scale=lootScale
 if enhanced then
  p.bags.unified.scale=math.max(75,math.min(100,math.floor(w/12)))
  local combat=p.displays.combat
  combat.scale=math.max(55,math.min(85,math.floor((cx-hudRadius-35)/2.02)))
  combat.incomingX=math.floor(-hudRadius-25-184*combat.scale/100)
  combat.outgoingX=math.floor(hudRadius+26)
  combat.incomingY=r.parallelY-58;combat.outgoingY=combat.incomingY
  p.interface.experience.anchor='actionBars'
 end
end
local function setupAvailable(loader)
 return not not (loader and loader.Available()and (not loader.Conflict or not loader.Conflict()))
end
function E.SetupPreset(mode,specialization)
 if mode~='basic' and mode~='balanced' and mode~='enhanced'then return end
 local p=E.ConservativeProfile()
 p._stormSetup.preset=mode
 local enhanced=mode=='enhanced'
 p.auras.combatTimers={
  dots={schoolColors=true,mode=enhanced and 4 or mode=='balanced'and 2 or 1,width=190,limit=enhanced and 5 or 3},
  buffs={schoolColors=true,mode=enhanced and 2 or 1,width=184,limit=3},
  cooldowns={mode=enhanced and 3 or 1,size=28,limit=5},
  keep=enhanced,targets=enhanced,
 }
 p.itemrack.bagDowngrades=true
 p.cooldowns.actionReadyFlash=true
 p.nameplates.npTankThreat=mode=='basic'and 1 or 2
 p.playerframe.targetRange=mode~='basic'
 p.nearby={enabled=mode~='basic',showList=mode=='enhanced',sound=mode=='enhanced'and 2 or 1,players=true,stealth=true,rares=true,quests=true,toast=true}
 p.stormbar={enabled=enhanced}
 p.playerframe.animatedPortraits=mode=='enhanced'and 4 or 1
 if E.SeedDruidCastBudget then E.SeedDruidCastBudget(p)end
 p.conditionalColors.importedV1=true
 p.cooldowns.iconTimerPolicyVersion=2;p.cooldowns.swipeOpacity=70;p.cooldowns.colorByExpiry=true
 if mode=='basic'then
  if E.SeedSetupComboPoints then E.SeedSetupComboPoints(p.resources)end
  return p
 end

 p.questing.enabled=enhanced and setupAvailable(E.QuestingLoader)
 p.groupFrames.enabled=enhanced and setupAvailable(E.GroupFramesLoader)
 p.dungeonLoot.enabled=enhanced and setupAvailable(E.DungeonLootLoader)
 p.playerframe.enabled=true
 p.playerframe.expandedHealth=enhanced
 p.playerframe.nativeHealPrediction.enabled=true;p.playerframe.nativeHealPrediction.sharedStyle=true
 for _,key in ipairs({'priestAbsorbPlayer','priestAbsorbTarget','priestAbsorbTargetTarget','priestAbsorbFocus'})do p.playerframe[key]=true end
 p.resources.enabled=enhanced;p.resources.healPrediction=true;p.resources.healPredictionSharedStyle=true
 p.groupFrames.healSharedStyle=true
 p.auras.enabled=true
 p.auras.showCPABuffs=enhanced;p.auras.showCPADebuffs=enhanced;p.auras.showWeaponEnchants=enhanced
 p.auras.hideBlizzardBuffs=enhanced;p.auras.hideBlizzardDebuffs=enhanced;p.auras.hideBlizzardWeaponEnchants=enhanced
 p.nameplates.enabled=true;p.nameplates.npScalePercent=enhanced and 85 or 100
 p.nameplates.npAlwaysHealth=enhanced;p.nameplates.npBuffs=enhanced;p.nameplates.npAggroGlow=true
 p.cooldowns.enabled=true
 p.alerts.enabled=true;p.alerts.ccEnabled=true
 p.displays.loot.enabled=true
 p.displays.banners.reputation=true;p.displays.banners.flightPaths=true
 if enhanced then
  p.cooldowns.surfaces.playerBuffs={swipe=3}
  p.combatMeter={enabled=setupAvailable(E.CombatMeterLoader),
   trackSolo=false,rows=5,scale=60,width=278,rowHeight=20,rowGap=2,idleOpacity=30,combatOpacity=100,autoSession=true}
  p.minimapControls.enabled=true;p.interface.groupMapPins.mode=1
  p.interface.worldMapDrag=true
  p.combatText.enabled=true
  p.bags.unified={enabled=true,categories=true};p.bags.equipmentQualityBorders=true
  local rack=E.GearRack or E.ItemRackIntegration
  p.itemrack.enabled=not not (rack and rack.Available and rack.Available())
  p.chat.layout.buttons=true
  p.interface.minimapLayout={enabled=true,square=false,scale=1,cluster=1,point='TOPRIGHT',relative='TOPRIGHT',x=-17,y=-45}
  p.interface.minimapButtons={zoom=true,calendar=true,map=true}
  p.interface.actionLayout.enabled=true;p.interface.actionCast.enabled=true
  p.interface.actionLayout.hideArt=true;p.interface.actionLayout.bags={custom=true}
  p.interface.experience.mode=2;p.interface.characterSheet.extendedStats=true
 end
 E.ApplyClassDefaults(p,enhanced,specialization)
 p.nameplates.npOnlyMine=true;p.nameplates.npAllPlateDebuffs=false
 p.nameplates.npDebuffsListedOnly=true;p.nameplates.npDebuffs=not not p.nameplates.npSpellIds:find('%d')
 p.nameplates.npMaxIcons=enhanced and 5 or 4
 if enhanced then
  for _,kind in ipairs({'health','mana'})do
   local meter=p.resources[kind]or{};p.resources[kind]=meter
   meter.lowAlert=true;meter.lowFlash=true
  end
 end
 setupLayout(p,enhanced)
 return p
end
function E.ProfileDefaults(profile,module)
 local setup=profile and profile._stormSetup
 if setup and setup.conservative then
  local defaults=E.ConservativeProfile(module)
  if module=='combatText'then defaults.legacyMigrated=nil end
  if module=='interface'and setup.preset=='enhanced'then
   defaults.actionLayout.hideArt=true;defaults.actionLayout.bags={custom=true}
  end
  return defaults
 end
 return E.DefaultProfile(module)
end
function E.InitializeSetupProfile(profile)
 if profile._stormSetup then
  local m=profile._stormSetup
  -- v1 could interpret an inherited cinematic/UI hide as an explicit Cancel.
  -- Retry that ambiguous, unfinished welcome once. Never change module data.
  if(tonumber(m.version)or 1)<2 then
   if m.pending and m.deferred and not m.deferReason then m.deferred=nil;m.welcomeRecovered=true end
   m.version=2
  end
  return
 end
 local fresh=setupOrigins[profile]
 if fresh==nil then fresh=next(profile)==nil;setupOrigins[profile]=fresh end
 if not E.setupSavedVariablesReady then return end
 if not fresh then profile._stormSetup={version=2,complete=true};return end
 local base=E.ConservativeProfile()
 for k in pairs(profile)do profile[k]=nil end -- discard only pre-loader seeding of this genuinely empty profile
 for k,v in pairs(base)do profile[k]=v end
 for _,key in ipairs({'nameplates','playerframe','auras','resources','alerts','cooldowns','bags','gameplay','chat','interface'})do
  profile[key]=profile[key]or{};profile[key].enabled=key=='bags'or key=='gameplay'or key=='chat'or key=='interface'
 end
 for _,module in ipairs({'gameplay','chat','interface'})do
  for _,group in pairs(profile[module])do if type(group)=='table'and group.enabled~=nil then group.enabled=false end end
 end
 for _,definition in pairs(E.LTPMigration and E.LTPMigration.definitions or{})do
  if definition.module=='gameplay'or definition.module=='chat'or definition.module=='interface'then
   profile[definition.module][definition.key]=profile[definition.module][definition.key]or{}
   profile[definition.module][definition.key].enabled=false
  end
 end
 local bags=profile.bags
 bags.search={enabled=true};bags.vendorSell={enabled=false};bags.vendorRepair={enabled=false};bags.fastLoot={enabled=false}
 bags.affinities={};bags.overflow={};bags.overrides={};bags.hearthstoneCorner='topleft';bags.equipmentQualityBorders=false;bags.autoSort=false
 local p=profile.playerframe;p.nativeHealPrediction=p.nativeHealPrediction or{};p.nativeHealPrediction.enabled=false
 for _,key in ipairs({'priestAbsorbPlayer','priestAbsorbTarget','priestAbsorbTargetTarget','priestAbsorbFocus'})do p[key]=false end
 profile.resources.healPrediction=false
 profile.auras.trackers=profile.auras.trackers or{};profile.auras.trackers.sounds=false;profile.auras.trackers.emotes=false
 profile.alerts.ccEnabled=false;profile.alerts.low=profile.alerts.low or{};profile.alerts.low.enabled=false
 profile.alerts.announcements=profile.alerts.announcements or{};profile.alerts.announcements.types={}
 profile.alerts.loc=profile.alerts.loc or{};profile.alerts.loc.soundEnabled=false;profile.alerts.locImported=true
 profile.interface.worldMapCoords=true
 profile._stormSetup={version=2,pending=true,conservative=true}
end
local setupLoaded=CreateFrame('Frame')
setupLoaded:RegisterEvent('ADDON_LOADED')
setupLoaded:SetScript('OnEvent',function(self,_,name)
 if name~='EpochModsStormscion'then return end
 E.setupSavedVariablesReady=true;E.Settings('interface');self:UnregisterEvent('ADDON_LOADED')
end)

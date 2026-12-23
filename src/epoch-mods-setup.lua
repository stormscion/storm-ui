-- First-run transaction/model. UI and preview manipulators are loaded lazily
-- from Config.lua; module settings remain in their existing profile stores.
do
local E=EpochModsStormscion;local P=E.Profiles
if not P then return end
local S={active=false,moves={}};E.Setup=S
S.presets={
 {id='basic',name='Basic',summary='Quality of life',icon='INV_Misc_Book_11',
  tooltip='Keeps Blizzard’s layout with bag and quest search, map coordinates and chat copy. No extra combat timers.'},
 {id='balanced',name='Balanced',summary='Class-aware tracking',icon='Spell_Nature_FarSight',
  tooltip='Adds school-colored target debuffs, range, nearby alerts and tank threat colors. StormBar stays optional.'},
 {id='enhanced',name='Enhanced',summary='Visual suite + StormBar',icon='Spell_Holy_SurgeOfLight',
  tooltip='Adds StormBar, a multi-target timeline, enemy buffs and cooldowns, animated portraits, categorized bags and group tools. New bars start on the top edge and hide in combat.'},
}
S.items={
 {id='general',name='General conveniences',page='gameplay',tab=8,note='Gameplay, chat and interface utilities.'},
 {id='bags',tab=7,preview='bags',note='Search, unified bags and bank organization.'},
 {id='questing',tab=22,preview='questing',note='Find quest starters, objectives and turn-ins on the native maps.'},
 {id='minimapControls',tab=26,preview='minimapControls',note='Arrange minimap buttons and show class colors for group members on maps.'},
 {id='dungeonLoot',tab=24,note='Browse boss drops from the dungeon map. The item panel and data load when you open Loot.'},
 {id='groupFrames',tab=23,note='Secure Party and Raid layouts with class tracking, incoming healing and threat.'},
 {id='itemrack',tab=19,preview='itemrack',note='Equipment controls and a view of the two equipped trinkets.'},
 {id='playerframe',tab=4,preview='playerframe',note='Player, target and target-of-target styling.'},
 {id='nameplates',tab=3,preview='nameplates',note='Native-style enemy plates and aura icons.'},
 {id='auras',page='auraTrackers',tab=18,preview='auras',note='Class buffs, equipment procs, cooldowns, and priority debuffs for your specialization.'},
 {id='auraRows',name='Custom buff and debuff rows',page='auras',tab=5,preview='auraRows',
  note='Enhanced replaces the Blizzard buff, debuff and weapon enchant rows with Storm UI rows.'},
 {id='resources',tab=6,preview='resources',note='Curved health, power, shield and timer bars.'},
 {id='healing',tab=11,preview='healing',note='Incoming heals and school-colored shields.'},
 {id='alerts',tab=12,preview='alerts',note='Loss of Control and optional announcements.'},
 {id='cooldowns',tab=13,preview='cooldowns',note='Cooldown text for actions, gear and plates.'},
 {id='displays',tab=14,preview='displays',note='Loot, currencies and skill gains.'},
 {id='combatText',tab=16,preview='combatText',note='Scrolling damage, healing, notifications and Ready alerts.'},
 {id='nearby',tab=29,preview='nearby',note='Warn about hostile players, rares and individual quest targets.'},
 {id='stormbar',name='StormBar',tab=30,preview='stormbar',note='Dock readouts and shortcuts at the screen edges. Right-click to customize.'},
 {id='combatMeter',tab=28,note='Party and raid damage and healing with pull and session totals.'},
 {id='rings',tab=21,note='Use ring shortcuts for spells, items, and equipment sets.'},
 {id='actionbars',page='actionBars',tab=25,preview='actionbars',note='Move and resize the native action and utility bars.'},
 {id='experience',name='Experience display',page='interface',tab=10,preview='experience',note='Show experience and rested XP on a compact bar or show progress on the player frame.'},
 {id='automation',name='Automatic sorting',tab=15,note='Organize open bags and the bank. Vendor and reagent options are separate.'},
 {id='characterStats',name='Extended character stats',page='interface',tab=10,preview='characterStats',note='Attributes, ratings and movement speed. The panel docks to the character sheet.'},
 {id='mouseover',name='Mouseover casting',page='actionBars',tab=25,note='Cast eligible action-bar spells on the unit under your cursor.'},
}
S.presetGroups={
 {id='frames',label='Frames and layout',modules={'playerframe','groupFrames','nameplates','resources','conditionalColors','stormbar'}},
 {id='tracking',label='Combat tracking',modules={'auras','alerts','cooldowns','combatText','combatMeter','rings'}},
 {id='world',label='Maps and exploration',modules={'nearby','questing','minimapControls','dungeonLoot'}},
 {id='inventory',label='Inventory and progress',modules={'bags','itemrack','displays'}},
 {id='interface',label='Interface and chat',modules={'interface','actionBars','tooltips','chat','gameplay'}},
}
-- Gameplay actions require an independent opt-in, even when replacing a
-- layout's custom settings.
local function preserveAutomation(preset,current)
 local bags,gameplay=preset.bags,preset.gameplay
 for _,key in ipairs({'autoSort','fastLoot','vendorSell','vendorRepair','affinities','overflow','overrides'})do bags[key]=nil end
 gameplay.quests=nil;gameplay.gossip=nil
 preset.interface.mouseover=nil
 preset.alerts.announcements=nil
 local low=current.alerts and current.alerts.low
 if type(low)=='table'and low.enabled~=nil then preset.alerts.low=nil end
 preset.dungeonLoot.provider=nil
end
local group={'gameplay','chat','interface'}
local absorbKeys={'priestAbsorbPlayer','priestAbsorbTarget','priestAbsorbTargetTarget','priestAbsorbFocus'}
local function values()return P.SetupValues()end
function S.Available(id)
 if id=='questing'then
  local loader=E.QuestingLoader
  if loader and loader.Conflict and loader.Conflict()then return false,'Disable the other quest addon and reload to use Storm UI quest overlays.'end
  local questing=values()and values().questing
  local choice=questing and questing.provider
  return loader and loader.Available(choice),loader and loader.Status and loader.Status(choice)or 'Install the quest data and restart WoW.'
 elseif id=='dungeonLoot'then
  local loot=values()and values().dungeonLoot
  return E.DungeonLootLoader and E.DungeonLootLoader.Available(loot and loot.provider),'Install the selected Dungeon Loot data pack and restart WoW.'
 elseif id=='combatMeter'then return E.CombatMeterLoader and E.CombatMeterLoader.Available(),'Install the Combat Meter package and restart WoW.'
 elseif id=='groupFrames'then
  local loader=E.GroupFramesLoader
  if loader and loader.Conflict and loader.Conflict()then return false,'Disable Grid2 and reload to use Storm UI group frames.'end
  return loader and loader.Available(),'Install the Group Frames package and restart WoW.'
 elseif id=='itemrack'then
  local rack=E.GearRack or E.ItemRackIntegration
  return rack and rack.Available(),'Install the Gear Rack package and restart WoW.'
 elseif id=='healing'then
  if not E.NativeHealPrediction or not E.HealPredictionBackend or not E.HealPredictionBackend.GetLibrary()then return false,'Healing prediction is unavailable. Check the Storm UI installation.'end
 elseif id=='auraRows'then return S.Available('auras')
 elseif id~='general'and id~='characterStats'and id~='mouseover'and id~='actionbars'and id~='experience'
    and(not E.CPA or not E.CPA.schemas[id])then return false,'Module unavailable. Check the first addon error.'end
 return true
end
function S.Enabled(id)
 local d=values();if not d then return false end
 if id=='itemrack'then return d.itemrack and d.itemrack.enabled==true or false end
 if id=='questing'then return d.questing and d.questing.enabled==true or false end
 if id=='groupFrames'then return d.groupFrames and d.groupFrames.enabled==true or false end
 if id=='displays'then return d.displays and d.displays.loot and d.displays.loot.enabled==true or false end
 if id=='stormbar'or id=='nearby'or id=='combatText'or id=='combatMeter'or id=='dungeonLoot'or id=='rings'then return d[id] and d[id].enabled==true or false end
 if id=='automation'then return d.bags and d.bags.autoSort==true or false end
 if id=='characterStats'then return d.interface and d.interface.characterSheet and d.interface.characterSheet.extendedStats==true or false end
 local actionBars=d.actionBars
 local actionsOn=actionBars and actionBars.enabled
 if actionsOn==nil then actionsOn=not d.interface or d.interface.enabled~=false end
 if id=='mouseover'then return actionsOn and d.interface and d.interface.mouseover and d.interface.mouseover.enabled==true or false end
 if id=='actionbars'then return actionsOn and d.interface and d.interface.actionLayout and d.interface.actionLayout.enabled==true or false end
 if id=='horizontalTimers'then
  local timers=E.Resources and E.Resources.HorizontalTimers
  return timers and timers.HasConfiguredBars()or false
 end
 if id=='experience'then
  local mode=d.interface and d.interface.enabled~=false and d.interface.experience and d.interface.experience.mode
  return mode==2 or mode==3
 end
 if id=='auraRows'then return d.auras and d.auras.enabled~=false and(d.auras.showCPABuffs~=false or d.auras.showCPADebuffs~=false)or false end
 if id=='general'then for _,module in ipairs(group)do if d[module]and d[module].enabled~=false then return true end end;return false end
 if id=='healing'then
  local p=d.playerframe or{};local n=p.nativeHealPrediction or{}
  return(p.enabled~=false and n.enabled~=false)or(d.resources and d.resources.enabled~=false and d.resources.healPrediction~=false)or false
 end
 return d[id]and d[id].enabled~=false or false
end
function S.Changed()
 if S.Refresh then S.Refresh()end
end
function S.ClosePreviews(keepArrangement)
 if S.bindingLayout then
  S.bindingLayout=nil
  if E.Interface and E.Interface.CancelQuickBind then E.Interface.CancelQuickBind()end
 end
 if S.ClearHandles then S.ClearHandles()end
 if S.EndLayout then S.EndLayout(keepArrangement)end
 if E.Diagnostics then E.Diagnostics.StopAll()
 elseif E.TextDisplays then E.TextDisplays.StopPreview()end
 if S.previewBack then S.previewBack:Hide()end
end
function S.Begin()
 if S.active then return true end
 local ok,message=P.BeginSetup();if not ok then return false,message end
 S.active=true;S.shared=select(2,P.Info())or false;S.moves={};S.previewMoved=nil
 local setup=values()._stormSetup
 S.lastPreset=setup and(setup.preset or setup.pending and'basic')or nil
 S.specialization=E.SpellRules and E.SpellRules.Specialization()or 0
 S.presetReference=nil;S.referenceUndo=nil;S.preservePreset=true
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
 return true
end
function S.StartArrangement(feature,showGroupFrames)
 if S.globalLayout then return true end
 if InCombatLockdown()then return false,'Arrange frames outside combat.'end
 local fromConfig=not S.active
 local ok,message=S.Begin();if not ok then return false,message end
 if not fromConfig then S.ClosePreviews()end
 S.globalLayout=fromConfig or nil
 if showGroupFrames then S.arrangementScope='groupFrames'end
 ok,message=S.Arrange(feature)
 if not ok and fromConfig then S.Cancel(false);E.OpenConfig()end
 return ok,message
end
function S.SetEnabled(id,value)
 if not S.active then return false,'Open setup first.'end
 if InCombatLockdown()then return false,'Change setup outside combat.'end
 local ok,message=S.Available(id);if value and not ok then return false,message end
 local d=values();value=not not value
 if id=='itemrack'then d.itemrack=d.itemrack or{};d.itemrack.enabled=value;d.itemrack.trinkets=value
 elseif id=='displays'then d.displays=d.displays or{};d.displays.loot=d.displays.loot or{};d.displays.loot.enabled=value
 elseif id=='automation'then d.bags=d.bags or{};d.bags.autoSort=value;if value then d.bags.enabled=true end
 elseif id=='resources'then
  d.resources=d.resources or{};d.resources.enabled=value
  if value and (S.lastPreset=='basic'or d._stormSetup and d._stormSetup.pending) and E.SeedSetupResourceBars then
   E.SeedSetupResourceBars(d.resources)
  end
 elseif id=='auraRows'then
  local a=d.auras or{};d.auras=a
  if value then a.enabled=true end
  a.showCPABuffs=value;a.showCPADebuffs=value;a.showWeaponEnchants=value
  a.hideBlizzardBuffs=value;a.hideBlizzardDebuffs=value;a.hideBlizzardWeaponEnchants=value
 elseif id=='actionbars'or id=='experience'then
  d.interface=d.interface or{}
  local key=id=='actionbars'and'actionLayout'or'experience'
  d.interface[key]=d.interface[key]or{}
  if id=='actionbars'then d.interface[key].enabled=value else
   if not value then d.interface[key].mode=1
   elseif d.interface[key].mode~=3 then
    d.interface[key].mode=2;d.interface[key].anchor='actionBars'
   end
  end
  if value then
   if id=='actionbars'then d.actionBars=d.actionBars or{};d.actionBars.enabled=true
   else d.interface.enabled=true end
  end
 elseif id=='characterStats'or id=='mouseover'then
  d.interface=d.interface or{};local module=id=='mouseover'and'mouseover'or'characterSheet';local key=id=='mouseover'and'enabled'or'extendedStats'
  d.interface[module]=d.interface[module]or{};d.interface[module][key]=value
  if value then
   if id=='mouseover'then d.actionBars=d.actionBars or{};d.actionBars.enabled=true
   else d.interface.enabled=true end
  end
 elseif id=='general'then for _,module in ipairs(group)do d[module]=d[module]or{};d[module].enabled=value end
 elseif id=='healing'then
  d.playerframe=d.playerframe or{};d.resources=d.resources or{}
  local p=d.playerframe;p.nativeHealPrediction=p.nativeHealPrediction or{};p.nativeHealPrediction.enabled=value
  d.resources.healPrediction=value
  if value then
   if not p.enabled and not d.resources.enabled then p.enabled=true end
   if d._stormSetup and d._stormSetup.pending then for _,key in ipairs(absorbKeys)do p[key]=true end end
  end
 else d[id]=d[id]or{};d[id].enabled=value end
 if not value and E.IsModulePreviewActive and E.IsModulePreviewActive(id)then E.SetModulePreview(id,false)end
 P.ApplySetup();S.Changed();return true
end
function S.Configure(id)
 if not S.active then return false,'Open setup first.'end
 if InCombatLockdown()then return false,'Configure setup outside combat.'end
 local ok,message=S.Available(id);if not ok then return false,message end
 for _,item in ipairs(S.items)do if item.id==id then
  local module=item.page or id
  E.OpenConfig();if E.SelectConfigPage then E.SelectConfigPage(module)else E.SelectConfigTab(item.tab)end
  local section=id=='actionbars'and'action_layout'or id=='mouseover'and'action_cast'or id=='experience'and'experience'or id=='auraRows'and'Buffs'or id=='characterStats'and'characterSheet'
  if section and E.SelectConfigSection then E.SelectConfigSection(module,section)end
  return true
 end end
 return false,'Unknown module.'
end
function S.Preview(id)
 if not S.active then return false,'Open setup first.'end
 if not S.Enabled(id)then return false,'Select this module before previewing it.'end
 if id=='stormbar'then return S.StartArrangement(id)end
 local ok,message=S.Available(id);if not ok then return false,message end
 if id=='nearby'or id=='displays'or id=='bags'or id=='actionbars'or id=='experience'then
  if S.PreviewPositioned then return S.PreviewPositioned(id)end
  return false,'Preview is unavailable.'
 end
 if id=='healing'and S.ShowFeatureSample then return S.ShowFeatureSample(id,'healing')end
 if id=='questing'and S.ShowFeatureSample then return S.ShowFeatureSample(id,'questing')end
 if id=='minimapControls'and S.ShowFeatureSample then return S.ShowFeatureSample(id,'minimapControls',{id='minimapLayout',title='Minimap'})end
 if id=='characterStats'and S.ShowFeatureSample then return S.ShowFeatureSample(id,'interface',{id='characterSheet'})end
 local kind=id
 if id=='auraRows'then kind='auras'end
 if id=='healing'then kind=S.Enabled('playerframe')and'playerframe'or'resources'end
 local wanted=not E.IsModulePreviewActive(kind)
 S.holdPreview=wanted or nil
 ok,message=E.SetModulePreview(kind,wanted)
 if not ok then S.holdPreview=nil end
 if ok and wanted and S.AttachPreview then S.AttachPreview(kind)end
 if ok and wanted and S.ShowPreviewBack then S.ShowPreviewBack(id)end
 S.Changed();return ok,message
end
function S.PresetPlan(mode,preserve)
 if not S.active then return end
 local d=values()
 local prior=d._stormSetup or {}
 if not S.presetReference then
  S.presetReference=prior.pending and not prior.preset and P.draft.data
   or E.SetupPreset(prior.preset or 'basic',prior.classSpec or 0)or {}
 end
 local preset=E.SetupPreset(mode,S.specialization)
 if not preset then return end
 preserveAutomation(preset,d)
 for _,item in ipairs(S.items)do
  if not S.Available(item.id)then
   if item.id=='healing'then
    preset.playerframe.nativeHealPrediction.enabled=false;preset.resources.healPrediction=false
   elseif item.id=='displays'then preset.displays.loot.enabled=false;preset.displays.combat.enabled=false
   elseif preset[item.id] then preset[item.id].enabled=false end
  end
 end
 return P.PlanSetupPreset(preset,S.presetReference,S.presetGroups,preserve~=false),preset
end
function S.ApplyPreset(mode,sections,preserve)
 if not S.active or InCombatLockdown()then return false,'Apply presets in setup outside combat.'end
 local plan,preset=S.PresetPlan(mode,preserve)
 if not plan then return false,'Choose a preset.'end
 S.ClosePreviews()
 local ok,message=P.ApplySetupPreset(plan,sections,mode,S.specialization)
 if not ok then return ok,message end
 local reference={}
 for module,data in pairs(S.presetReference)do reference[module]=data end
 S.referenceUndo=S.presetReference
 for _,group in ipairs(S.presetGroups)do
  if not sections or sections[group.id]then
   for _,module in ipairs(group.modules)do reference[module]=preset[module] or reference[module]end
  end
 end
 S.presetReference=reference;S.lastPreset=mode
 S.Changed();return true
end
function S.UndoPreset()
 if not S.active or InCombatLockdown()then return false,'Undo presets in setup outside combat.'end
 S.ClosePreviews()
 local ok,message=P.UndoSetupPreset()
 if not ok then return ok,message end
 S.presetReference=S.referenceUndo;S.referenceUndo=nil
 local setup=values()._stormSetup
 S.lastPreset=setup and(setup.preset or setup.pending and'basic')or nil
 S.Changed();return true
end
function S.ResourceDisplayMode(kind,value)
 local d=values();local cfg=d and d.resources
 if not cfg or(kind~='timer'and kind~='icon')then return end
 cfg.lanes=cfg.lanes or{};local c=cfg.lanes
 if value then
  c[kind..'DisplayMode']=value
  if kind=='icon'then c.durationIcons=value~='off'
  else for key in pairs(c)do if type(key)=='string'and key:match('Reveal$')then c[key]=nil end end end
  P.ApplySetup();S.Changed()
 end
 return c[kind..'DisplayMode']or(kind=='icon'and not c.durationIcons and'off'or'all')
end
local function stop()
 S.ClosePreviews()
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
end
function S.Cancel(postpone)
 if not S.active then return true end
 local layout=S.globalLayout
 stop();S.active=false;S.globalLayout=nil;S.moves={};S.autoWelcome=nil;S.suspendedAuto=nil;P.CancelSetup(not layout and postpone~=false)
 if S.window then S.closing=true;S.window:Hide();S.closing=false end
 return true
end
function S.Finish(skipConfig)
 if not S.active then return false,'Open setup first.'end
 if InCombatLockdown()then return false,'Finish setup outside combat.'end
 -- Provider availability may change during a session; never commit a broken
 -- integration just because its checkbox was selected earlier.
 local layout=S.globalLayout
 if not layout then
  for _,item in ipairs(S.items)do if S.Enabled(item.id)then local ok,message=S.Available(item.id);if not ok then return false,message end end end
 end
 if S.CommitMoves then local ok,message=S.CommitMoves();if not ok then return false,message end end
 stop();local ok,message=P.CommitSetup(S.shared,layout)
 if not ok then return false,message end
 S.active=false;S.globalLayout=nil;S.moves={};S.autoWelcome=nil;S.suspendedAuto=nil
 if S.window then S.closing=true;S.window:Hide();S.closing=false end
 if layout then
  if not skipConfig then E.OpenConfig()end
  return true
 end
 E.Print('Setup saved.')
 return true
end
local driver=CreateFrame('Frame');S.driver=driver
local function visible(frame)return frame and frame.IsShown and frame:IsShown()end
function S.WelcomeUIReady()
 return S.inWorld and not S.cinematic and not InCombatLockdown()and not P.pending
  and visible(UIParent)and(not UIParent.IsVisible or UIParent:IsVisible())
  and not visible(CinematicFrame)and not visible(MovieFrame)and not visible(LoadingScreenFrame)
end
local function stopWelcome()
 S.pending=false;S.welcomeStable=0;S.welcomeElapsed=0;driver:SetScript('OnUpdate',nil)
end
local function welcomeTick(_,dt)
 if not P.SetupRequired()or(S.active and not S.suspendedAuto)then stopWelcome();return end
 S.welcomeElapsed=(S.welcomeElapsed or 0)+dt
 if S.welcomeElapsed<.1 then return end
 local elapsed=S.welcomeElapsed;S.welcomeElapsed=0
 if not S.WelcomeUIReady()or not E.OpenSetup then S.welcomeStable=0;return end
 S.welcomeStable=(S.welcomeStable or 0)+elapsed
 if S.welcomeStable<.4 then return end
 if S.suspendedAuto and S.window then
  S.suspendedAuto=nil;S.window:Show();if S.Refresh then S.Refresh()end
 else
  S.autoWelcome=true
  local ok,result=pcall(E.OpenSetup,true)
  if not ok or result==false then
   S.autoWelcome=nil;stopWelcome()
   E.Print('Welcome setup could not open. Use /sui setup.'..(not ok and(' '..tostring(result))or''));return
  end
 end
 local d=P.SetupValues();if d and d._stormSetup then d._stormSetup.welcomeShown=true end
 stopWelcome()
end
function S.QueueWelcome()
 if not P.SetupRequired()or(S.active and not S.suspendedAuto)then stopWelcome();return end
 S.pending=true;S.welcomeStable=0;S.welcomeElapsed=0
 if S.inWorld then driver:SetScript('OnUpdate',welcomeTick)end
end
function S.SuspendWelcome()
 if not S.autoWelcome or not S.active then return end
 S.suspendedAuto=true
 if S.window and S.window:IsShown()then S.closing=true;S.window:Hide();S.closing=false end
 S.QueueWelcome()
end
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_LEAVING_WORLD','CINEMATIC_START','CINEMATIC_STOP','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_LOGOUT'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED'and S.deferredHandleRestore then
  S.ClearHandles()
  if S.RestoreNativePreviews then S.RestoreNativePreviews()end
  for _,module in ipairs({'resources','auras','alerts'})do E.CPA.ApplyNow(module)end
 end
 if event=='PLAYER_LOGOUT'then if S.active then S.Cancel(false)end;stopWelcome();return end
 if event=='PLAYER_REGEN_DISABLED'then if S.active then S.Cancel(false)end;S.QueueWelcome();return end
 if event=='PLAYER_LOGIN'then S.inWorld=false;S.QueueWelcome();return end
 if event=='PLAYER_LEAVING_WORLD'then
  if S.active and S.layoutEditing then S.Cancel(false)end
  S.inWorld=false;S.welcomeStable=0;driver:SetScript('OnUpdate',nil);return
 end
 if event=='PLAYER_ENTERING_WORLD'then S.inWorld=true
 elseif event=='CINEMATIC_START'then S.cinematic=true;if S.autoWelcome and S.window and S.window:IsShown()then S.SuspendWelcome()end
 elseif event=='CINEMATIC_STOP'then S.cinematic=false end
 S.QueueWelcome()
end)
end

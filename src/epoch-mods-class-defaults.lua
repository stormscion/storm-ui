-- Spell families are keyed by a representative rank. Timer lists and aura
-- trackers match localized spell names, and cooldowns use the learned rank.
local classPresets={
 WARRIOR={
  extraAttacks=true,
  announcements={{3411,true},{64382,false}}, -- Intervene, Shattering Throw
  major={871,1719,12975,12292}, -- Shield Wall, Recklessness, Last Stand, Death Wish
  cooldowns={871,1719,12975,12292,20230,3411},
  portrait={871,1719,12975},
  debuffs={772,12721,12294,1715},missing={6673},
  health={871,{.35,.65,1}},power={1719,{1,.42,.12}},
 },
 PALADIN={
  extraAttacks=true,
  announcements={{6940,true},{1022,true},{633,true}}, -- Hand of Sacrifice, Hand of Protection, Lay on Hands
  major={642,498,31884,64364}, -- Divine Shield, Divine Protection, Avenging Wrath, Aura Mastery
  cooldowns={642,498,31884,633,1022,54428,20216},trackerBuffs={54428,20216},mana=true,
  portrait={642,498,1044,31884},
  debuffs={20185,20186,20184,853},missing={19740,21084},
  health={642,{1,.85,.35}},power={31884,{1,.75,.25}},
 },
 HUNTER={
  announcements={{34477,true}}, -- Misdirection
  major={19263,3045,19574,34471}, -- Deterrence, Rapid Fire, Bestial Wrath/The Beast Within
  cooldowns={19263,3045,19574,5384,23989,34477},trackerMajor={19263,3045,34471},mana=true,
  portrait={19263,3045,5384},
  debuffs={1978,3674,53301,1130},missing={13165},
  health={19263,{.55,.76,.34}},power={3045,{1,.7,.2}},
 },
 ROGUE={
  extraAttacks=true,
  announcements={{57934,true}}, -- Tricks of the Trade
  major={5277,13750,31224,13877}, -- Evasion, Adrenaline Rush, Cloak of Shadows, Blade Flurry
  cooldowns={5277,13750,31224,13877,1856,14185,51690},
  portrait={5277,13750,13877},
  debuffs={703,1943,408,2818},effects='5171:buff',
  power={13750,{1,1,.45}},health={5277,{.45,.75,1}},combo=true,
 },
 PRIEST={
  announcements={{10060,true},{33206,true},{47788,true},{64843,false},{64901,false}},
  major={33206,10060,47788,47585}, -- Pain Suppression, Power Infusion, Guardian Spirit, Dispersion
  cooldowns={33206,10060,47788,47585,14751,34433,64843},trackerBuffs={14751},mana=true,
  portrait={14751,10060,33206},
  missing={588,1243,14752,976},debuffs={589,2944,34914,6788},effects='139:hot, 48113:buff',
  power={10060,{1,.8,.3}},health={47585,{1,.78,.4}}, -- Dispersion is personal
 },
 DEATHKNIGHT={
  announcements={{61999,true},{51052,false}}, -- Raise Ally, Anti-Magic Zone
  major={48792,55233,49039,48707}, -- Icebound Fortitude, Vampiric Blood, Lichborne, Anti-Magic Shell
  cooldowns={48792,55233,49039,48707,47568},
  portrait={48792,55233,51271,49039},
  debuffs={55095,55078,51735},effects='51271:buff, 49222:buff',
  health={48792,{.45,.7,1}},power={51271,{.45,.8,1}},
 },
 SHAMAN={
  extraAttacks=true,
  announcements={{2825,false},{32182,false},{16190,false}}, -- Bloodlust, Heroism, Mana Tide Totem
  major={16188,16166,30823,2825}, -- Nature's Swiftness, Elemental Mastery, Shamanistic Rage, Bloodlust
  cooldowns={16188,16166,30823,16190,51533},mana=true,
  portrait={16188,16166,30823},
  debuffs={8050,8056,17364},missing={324},effects='61295:hot, 974:buff',
  health={30823,{.5,.75,1}},power={16166,{.5,.75,1}},
 },
 MAGE={
  announcements={{43987,false}}, -- Ritual of Refreshment
  major={12042,12043,45438,12472}, -- Arcane Power, Presence of Mind, Ice Block, Icy Veins
  cooldowns={12042,12043,45438,12472,12051,11958,11129},mana=true,
  portrait={12042,12043,11426,45438},
  debuffs={116,122,44457,22959},missing={1459,168},
  effects='11426:buff, 12051:buff',power={12042,{.8,.45,1}},health={45438,{.5,.8,1}},
 },
 WARLOCK={
  announcements={{20707,true},{29893,false},{698,false}}, -- Soulstone, Ritual of Souls, Ritual of Summoning
  major={18708,47241,17941,34936}, -- Fel Domination, Metamorphosis, Shadow Trance, Backlash
  cooldowns={18708,47241,6789,30283,29858,47193},mana=true,
  debuffs={172,980,30108,348},missing={687},effects='63167:buff',
  power={17941,{.7,.4,1}},health={47241,{.57,.40,.82}},
 },
 DRUID={
  announcements={{29166,true},{740,false}}, -- Innervate, Tranquility
  major={22812,5217,50334,22842}, -- Barkskin, Tiger's Fury, Berserk, Frenzied Regeneration
  resourceBuffs={22812,5217,50334,29166}, -- Use Innervate on the default Resources lane.
  cooldowns={22812,5217,50334,22842,29166,17116,20484,740},trackerBuffs={29166,17116},mana=true,
  portrait={22812,5217,5229,22842},
  missing={1126,467},debuffs={8921,1822,1079,33745},effects='774:hot, 8936:hot, 33763:hot, 48438:hot',
  power={5217,{1,.65,.12}},health={22812,{.45,.72,.45}},combo=true,
 },
}
function E.ClassBaseline()
 local class=UnitClass and select(2,UnitClass('player'))
 return classPresets[class]or{},class
end
local function available(id)
 if E.SpellRules then return E.SpellRules.Available(id)end
 return GetSpellInfo and GetSpellInfo(id)
end
function E.ClassRecommendations(specialization)
 local base,class=E.ClassBaseline()
 local rules=E.SpellRules
 local choices=rules and rules.Specializations(class)or{}
 if specialization==nil then specialization=rules and rules.Specialization(class)end
 local spec=choices[specialization]
 local priority=spec and spec[2] or class=='DRUID'and{16857}or{}
 return {
  base=base,class=class,label=spec and spec[1]or 'General',
  priority=priority,cooldowns=spec and spec[3],utility=spec and spec[4],
 }
end
local function raidHaste()
 return UnitFactionGroup and UnitFactionGroup('player')=='Alliance'and 32182 or 2825
end
local function trackerItems(reminder,...)
 local items,seen={},{}
 for i=1,select('#',...)do
  for _,id in ipairs((select(i,...))or{})do
   local name=available(id)
   if name and not seen[name]then
    items[#items+1]={id=id,flash=false,reminderFamily=reminder or nil}
    seen[name]=true
   end
  end
 end
 return items
end
local targetHealthTriggers={
 WARRIOR={5308,20}, PRIEST={32379,20,3}, HUNTER={53351,20},
 PALADIN={24275,20}, WARLOCK={1120,25},
}
function E.ClassTriggerItems()
 local _,class=E.ClassBaseline()
 local entry=targetHealthTriggers[class]
 if not entry or not available(entry[1])then return {}end
 return {{id=entry[1],threshold=entry[2],triggerSpec=entry[3],class=class,flash=false}}
end
function E.TrackerPreset(specialization)
 local recommend=E.ClassRecommendations(specialization)
 local spec,class=recommend.base,recommend.class
 if not spec.major then return {missing={},procs={},cooldowns={},priorityDebuffs={},triggers=E.ClassTriggerItems()}end
 local haste=raidHaste()
 local own=class=='SHAMAN'and{16188,16166,30823,haste}or spec.trackerMajor or spec.major
 local external=spec.mana and{29166,10060}or{57933}
 local support={haste,33206,47788,6940,1022}
 local priorities=trackerItems(false,recommend.priority)
 for _,item in ipairs(priorities)do item.learnedOnly=true end
 local cooldowns=trackerItems(false,recommend.cooldowns,spec.cooldowns,class=='SHAMAN'and{haste})
 for i=#cooldowns,9,-1 do cooldowns[i]=nil end
 return {
  missing=trackerItems(true,spec.missing),
  procs=trackerItems(false,own,spec.trackerBuffs,external,support),
  cooldowns=cooldowns,priorityDebuffs=priorities,triggers=E.ClassTriggerItems(),
 }
end
function E.ClassResourceItems(specialization)
 local data=E.ClassRecommendations(specialization)
 local items,seen={},{}
 local function add(id,tag)
  local name=available(id)
  if name and not seen[name]then
   items[#items+1]={type='spell',id=id,tag=tag,flash=false}
   seen[name]=true
  end
 end
 local function addEffects()
  for id,tag in (data.base.effects or''):gmatch('(%d+):(%a+)')do add(tonumber(id),tag)end
 end
 local healer=data.label=='Restoration'or data.label=='Holy'or data.label=='Discipline'
 if healer then addEffects()end
 local major=data.base.resourceBuffs or data.base.major
 if data.class=='SHAMAN'then major={16188,16166,30823,raidHaste()}end
 for _,id in ipairs(major or{})do add(id,'buff')end
 if not healer then addEffects()end
 return items
end
local function spellList(ids,tag)
 local list={}
 for _,id in ipairs(ids or{})do
  if available(id)then list[#list+1]=tostring(id)..(tag or'')end
 end
 return table.concat(list,', ')
end
function E.SeedSetupComboPoints(resources)
 local spec=E.ClassBaseline()
 local lanes=resources.lanes
 if not spec.combo or not lanes or lanes.setupComboSeeded then return end
 lanes.setupComboSeeded=true
 if lanes.otherOutsideSource~=1 or not lanes.otherOutsideDeleted then return end
 lanes.comboStyle=1;lanes.otherOutsideSource=11;lanes.otherOutsideIds='';lanes.otherOutsideDeleted=nil
end
function E.CastBudgetEntries(settings)
 local entries=settings.castBudgets or {}
 settings.castBudgets=entries
 local previous=settings.castBudget
 if previous then
  if tonumber(previous.spell) and not next(entries)then entries.cast1=previous end
  settings.castBudget=nil
 end
 return entries
end
function E.SeedDruidCastBudget(profile)
 local _,class=E.ClassBaseline()
 local text=profile.combatText
 if class~='DRUID'or not text then return end
 local entries=E.CastBudgetEntries(text)
 local index=1
 for _,entry in pairs(entries)do if tonumber(entry.spell)==768 then return end end
 while entries['cast'..index]do index=index+1 end
 entries['cast'..index]={spell='768',threshold=1,combatOnly=true,catOnly=true}
 text.events=text.events or{}
 local event=text.events.NOTIFICATION_CASTS_REMAINING or {}
 event.enabled=true
 text.events.NOTIFICATION_CASTS_REMAINING=event
 return true
end
function E.SeedSetupResourceBars(resources)
 E.SeedSetupComboPoints(resources)
 local lanes=resources.lanes
 if not lanes or lanes.setupSwingSeeded then return end
 lanes.setupSwingSeeded=true
 if lanes.extraLanes or lanes.layoutSequences then return end
 lanes.extraLanes={{key='extraBarA',segment='mana',edge=-1,rank=1}}
 lanes.extraBarASource=9
 lanes.layoutSequences={mana={'otherOutside','extraBarA','mana','otherInside'}}
 lanes.layoutSequenceSides={mana=-1}
end
function E.ApplyClassDefaults(profile,enhanced,specialization)
 local recommend=E.ClassRecommendations(specialization)
 local spec,class=recommend.base,recommend.class
 local majorSpells=spec.resourceBuffs or spec.major
 if class=='SHAMAN'then
  majorSpells={16188,16166,30823,raidHaste()}
 end
 local resources=profile.resources
 local lanes=resources.lanes
 local function lane(key,source,ids)
  lanes[key..'Source']=source;lanes[key..'Ids']=ids or'';lanes[key..'Deleted']=nil
 end
 local major=spellList(majorSpells,':buff')
 E.SeedSetupResourceBars(resources)
 if enhanced and (class=='ROGUE'or class=='DRUID')and lanes.extraLanes and lanes.layoutSequences then
  local source=class=='ROGUE'and 12 or 13
  lanes.extraLanes[#lanes.extraLanes+1]={key='extraBarB',segment='mana',edge=-1,rank=2}
  lanes.extraBarBSource=source
  table.insert(lanes.layoutSequences.mana,1,'extraBarB')
  if class=='DRUID' then
   lanes.extraLanes[#lanes.extraLanes+1]={key='extraBarC',segment='mana',edge=-1,rank=3}
   lanes.extraBarCSource=12
   table.insert(lanes.layoutSequences.mana,1,'extraBarC')
  end
 end
 lane('otherInside',2) -- Cast / channel
 if spec.combo then
  lane('anchorFree',7,major)
 else
  if major~=''then lane('otherOutside',7,major)end
 end

 local effects={}
 for id,tag in (spec.effects or''):gmatch('(%d+):(%a+)')do
  if available(tonumber(id))then effects[#effects+1]=id..':'..tag end
 end
 if class=='PRIEST'then
  resources.shield={enabled=true,displayMode=2,shieldDurationVisual=true,weakenedSoulVisual=true}
  if #effects>0 then lane('anchorFree',7,table.concat(effects,', '))end
  lane('shared',5);lane('shieldFree',6)
 elseif #effects>0 then
  lane(spec.combo and'shared'or'anchorFree',7,table.concat(effects,', '))
 end
 lanes.durationIcons=enhanced
 lanes.separateChannelColor=enhanced
 resources.druidActivePower=class=='DRUID'
 resources.druidManaReadout=class=='DRUID'
 profile.playerframe.priestFiveSecond=class~=nil and class~='ROGUE' and class~='WARRIOR' and class~='DEATHKNIGHT'
 local colors=profile.conditionalColors
 local tintRules={health=spec.health,mana=spec.power}
 for _,kind in ipairs({'health','mana'})do
  local rule=tintRules[kind]
  if rule and available(rule[1])then
   local target=kind=='mana'and class=='DRUID'and'druidEnergy'or kind
   colors.order[#colors.order+1]=target
   colors.rules[target]={enabled=true,spell=tostring(rule[1]),filter=1,bar=kind=='health'and 1 or 2,
    power=target=='druidEnergy'and 5 or 1,color={unpack(rule[2])},strength=kind=='health'and 35 or 75}
  end
 end

 local trackers=profile.auras.trackers
 local preset=E.TrackerPreset(specialization)
 trackers.priorityDebuffs=trackers.priorityDebuffs or{}
 trackers.triggers=trackers.triggers or{}
 for _,key in ipairs({'missing','procs','cooldowns','priorityDebuffs','triggers'})do
  trackers[key].items=preset[key]
  trackers[key].enabled=#preset[key]>0
 end
 trackers.cooldownPlacement=trackers.cooldowns.enabled and 3 or 1
 trackers.procs.showDuration=true
 trackers.procs.autoEquipmentProcs=enhanced and trackers.procs.enabled or false
 trackers.procs.autoExtraAttacks=enhanced and spec.extraAttacks==true or false
 trackers.cooldowns.showDuration=true;trackers.cooldowns.initialized=true
 local plates=profile.nameplates
 local shown,seen={},{}
 local function add(id)
  if not seen[id]then shown[#shown+1]=id;seen[id]=true end
 end
 for _,id in ipairs(recommend.priority)do
  add(id)
  local allies=E.SpellRules and E.SpellRules.EquivalentDebuffIDs(id)
  for _,alias in ipairs(allies or {})do add(alias)end
 end
 for _,id in ipairs(spec.debuffs or {})do add(id)end
 plates.npSpellIds=spellList(shown)
 plates.npDebuffsListedOnly=plates.npSpellIds~=''
 return profile
end

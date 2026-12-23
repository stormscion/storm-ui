-- General enhancement host. Modules must not depend on one another's providers.
EpochModsStormscion = {version='9.9.1'}
;(function(...)
local _, addon = ...
local version, build, interface
if type(GetBuildInfo) == "function" then
    local _
    version, build, _, interface = GetBuildInfo()
end

local legacyBuild = interface == 30300 and version == "3.3.5" and tonumber(build) == 12340
    and WOW_PROJECT_ID == nil
local eraBuild = interface == 11509 and version == "1.15.9" and WOW_PROJECT_CLASSIC
    and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC
local capabilities = {}
-- Build identity is descriptive. Each query selects its own API family.
local client = { kind = legacyBuild and "legacy" or eraBuild and "era" or "unknown",
    interface = interface, capabilities = capabilities }
addon.Client = client

-- Wrath spell events share an acting spell followed by the affected spell.
-- Keep the meter independent of the optional scrolling text module.
function client.AffectedSpell(_, _, _, id, name, school, auraType)
    if type(id) ~= "number" or id <= 0 then id = nil end
    return id, name, school, auraType
end

local function selectQuery(legacy, modern)
    if type(modern) == "function" and (not legacyBuild or type(legacy) ~= "function") then
        return modern, "modern"
    end
    if type(legacy) == "function" then return legacy, "legacy" end
    return nil, false
end

local function namespaceQuery(namespace, name)
    if type(namespace) == "table" then return namespace[name] end
end

function client.GetItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("^item:(%d+):") or link:match("^item:(%d+)$")
        or link:match("|Hitem:(%d+):") or link:match("|Hitem:(%d+)|h"))
end

client.GetAddOnMetadata, capabilities.GetAddOnMetadata = selectQuery(GetAddOnMetadata,
    namespaceQuery(C_AddOns, "GetAddOnMetadata"))
client.GetContainerNumSlots, capabilities.GetContainerNumSlots = selectQuery(GetContainerNumSlots,
    namespaceQuery(C_Container, "GetContainerNumSlots"))

local itemAt, linkAt = GetContainerItemInfo, GetContainerItemLink
local legacyContainerItem
if type(itemAt) == "function" and type(linkAt) == "function" then
    function legacyContainerItem(bag, slot)
        local texture, count, locked = itemAt(bag, slot)
        local link = linkAt(bag, slot)
        -- A partial or locked slot must not be mistaken for an empty slot.
        if texture or link or locked or type(count) == "number" and count > 0 then
            return client.GetItemIDFromLink(link), link, count, locked, true
        end
    end
end

local modernItemAt = namespaceQuery(C_Container, "GetContainerItemInfo")
local modernContainerItem
if type(modernItemAt) == "function" then
    function modernContainerItem(bag, slot)
        local item = modernItemAt(bag, slot)
        if type(item) == "table" then
            return item.itemID or client.GetItemIDFromLink(item.hyperlink), item.hyperlink, item.stackCount, item.isLocked, true
        end
    end
end
client.GetContainerItem, capabilities.GetContainerItem = selectQuery(legacyContainerItem, modernContainerItem)

local itemInfo
itemInfo, capabilities.GetItemInfo = selectQuery(GetItemInfo, namespaceQuery(C_Item, "GetItemInfo"))
if itemInfo then
    function client.GetItemInfo(item)
        local name, link, quality = itemInfo(item)
        if name then return name, link, quality end
    end
end

local modernSpellInfo = namespaceQuery(C_Spell, "GetSpellInfo")
local modernSpellQuery
if type(modernSpellInfo) == "function" then
    function modernSpellQuery(spell)
        local info = modernSpellInfo(spell)
        if type(info) == "table" and info.name then return info.name, nil, info.iconID end
    end
end
client.GetSpellInfo, capabilities.GetSpellInfo = selectQuery(GetSpellInfo, modernSpellQuery)

end)(nil, EpochModsStormscion)
local E=EpochModsStormscion
-- BUNDLED_DEFAULT_PROFILE
EpochModsStormscionDB=EpochModsStormscionDB or {}
local function copy(value)
    if type(value)~='table' then return value end
    local result={};for k,v in pairs(value)do result[k]=copy(v)end;return result
end
local function missing(target,defaults)
    for key,value in pairs(defaults or {})do
        if target[key]==nil then target[key]=copy(value)
        elseif type(target[key])=='table'and type(value)=='table'then missing(target[key],value)end
    end
    return target
end
local baselineApplied=setmetatable({},{__mode='k'})
local retiredPlayerSettings={'priestRenew','priestSpiritTap','playerTimerBetaOffV1'}
local cleanedReportDB
local function database()
    -- WoW loads SavedVariables AFTER executing addon files. Never retain an
    -- early local reference: it becomes a detached, unsaved settings table.
    EpochModsStormscionDB=EpochModsStormscionDB or {}
    local db=EpochModsStormscionDB
    -- Step 1's report is archived in the migration workspace. Retire only its
    -- diagnostic payload from the actual loaded SavedVariables table.
    if cleanedReportDB~=db then db.perfStep1=nil;cleanedReportDB=db end
    db.characters=db.characters or {}
    return db
end
function E.UpgradeCombatTextSettings(settings)
    if not settings then return end
    settings.suspendMSBT=nil
    if settings.allPowerGains==true then
        for _,key in ipairs({'powerManaNatural','powerEnergyNatural','powerRageNatural'})do
            if settings[key]==nil then settings[key]=true end
        end
    end
    settings.allPowerGains=nil
    local legacy=settings.replaceNativeOutgoing
    if legacy==nil then return end
    if settings.suppressNativeDamage==nil then settings.suppressNativeDamage=legacy end
    if settings.suppressNativeHealing==nil then settings.suppressNativeHealing=legacy end
    settings.replaceNativeOutgoing=nil
end
local function selectDefaults(profile,module)
    if not profile then return {} end
    if module then return {[module]=profile[module]} end
    return profile
end
function E.DefaultProfile(module)
    -- A module reset should never copy unrelated presets, spell lists or layouts.
    local profile=copy(selectDefaults(database().defaultProfile,module))
    E.UpgradeCombatTextSettings(profile.combatText)
    missing(profile,selectDefaults(E.bundledDefaults,module))
    if profile.interface then profile.interface.minimapTray=nil end
    if module then return profile[module]end
    return profile
end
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

function E.Settings(module)
    local db=database()
    local name=UnitName('player')
    local realm=GetRealmName()
    -- Keep early settings lookups separate from the real character.
    local key=(name or '?')..' - '..(realm or '?')
    db.characters[key]=db.characters[key] or {}
    local c=db.characters[key]
    if E.InitializeSetupProfile and name and realm then E.InitializeSetupProfile(c)end
    if E.ResolveProfileSettings then c=E.ResolveProfileSettings(db,key,c)end
    -- Fill missing keys once per live settings table. Existing preferences,
    -- including false/zero and manually changed nested values, always win.
    c[module]=c[module] or {}
    if not baselineApplied[c[module]]then
        if module=='combatText'then E.UpgradeCombatTextSettings(c[module])end
        missing(c[module],E.ProfileDefaults and E.ProfileDefaults(c,module)or E.DefaultProfile(module))
        if module=='interface' then
            c[module].minimapTray=nil
        elseif module=='playerframe' then
            local defaults=db.defaultProfile and db.defaultProfile.playerframe
            for _,key in ipairs(retiredPlayerSettings)do
                c[module][key]=nil
                if defaults then defaults[key]=nil end
            end
        end
        baselineApplied[c[module]]=true
    end
    return c[module]
end
local interfaceModules={actionBars=true,minimapControls=true,tooltips=true,dungeonLoot=true}
function E.MigrateInterfaceModule(module,settings,legacy)
    if not interfaceModules[module] or settings.enabled~=nil then return end
    if module=='dungeonLoot' then
        settings.enabled=legacy.enabled~=false and legacy.dungeonLoot==true
    else
        settings.enabled=legacy.enabled~=false
    end
end
function E.SaveDefaults()
    if E.Profiles and E.Profiles.draft then E.Print('Finish or cancel setup before saving account defaults.');return false end
    local db=database();local profile={}
    for _,module in ipairs({'nameplates','playerframe','auras','resources','bags','gameplay','chat','interface','alerts','cooldowns','displays','automation','combatText','combatMeter','nearby','itemrack','auctions','rings','questing','groupFrames','spellRules','healing','actionBars','minimapControls','tooltips','dungeonLoot','conditionalColors','stormbar'})do
        local enabled=E.ModuleEnabled(module)
        local settings=E.Settings(module);local snapshot=copy(settings)
        local schema=E.CPA and E.CPA.schemas and E.CPA.schemas[module]
        for _,section in ipairs(schema and schema.sections or {})do
            for _,field in ipairs(section.fields or {})do if field.key and field.default~=nil and (not field.module or field.module==module)then
                local target=snapshot;local keys={}
                for key in field.key:gmatch('[^.]+')do keys[#keys+1]=key end
                for i=1,#keys-1 do target[keys[i]]=target[keys[i]]or {};target=target[keys[i]]end
                if target[keys[#keys]]==nil then target[keys[#keys]]=copy(field.default)end
            end end
        end
        if snapshot.enabled==nil then snapshot.enabled=enabled end
        profile[module]=snapshot
    end
    db.previousDefaultProfile=copy(db.defaultProfile)
    db.defaultProfile=profile
    db.defaultProfileSource=(UnitName('player')or '?')..' - '..(GetRealmName()or '?')
    E.Print('Current settings saved as defaults. Existing character settings are preserved; /reload saves the snapshot to disk.')
    return profile
end
function E.ModuleEnabled(module)
    local settings=E.Settings(module)
    if interfaceModules[module] and settings.enabled==nil then E.MigrateInterfaceModule(module,settings,E.Settings('interface'))end
    local enabled=settings.enabled
    if module=='stormbar'or module=='nearby'or module=='combatText'or module=='combatMeter'or module=='itemrack'or module=='auctions'or module=='rings'or module=='questing'or module=='groupFrames'or module=='dungeonLoot'then return enabled==true end
    return enabled~=false
end
function E.FeatureEnabled(module,feature)
    local s=E.Settings(module)
    return s.enabled~=false and (not s.features or s.features[feature]~=false)
end
function E.Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('Storm UI: '..message) else print('Storm UI: '..message) end
end
function E.Status()
    local state={}
    local exports={nameplates='Nameplates',playerframe='PlayerFrame',auras='PlayerAuras',resources='Resources',bags='Bags',gameplay='Gameplay',chat='Chat'}
    for _,id in ipairs({'nameplates','playerframe','auras','resources','bags','gameplay','chat'})do
        local module=E[exports[id]]
        local status=not E.ModuleEnabled(id)and 'off'or not module and 'NOT LOADED (restart)'or module.error and ('error: '..module.error)or 'loaded'
        state[#state+1]=id..'='..status
    end
    E.Print(E.version..' | '..table.concat(state,', '))
end
-- One delayed sample lets the user move off the chat input. Never read
-- edit box contents or change the frame under investigation.
local mouseProbe
local function inspectMouse()
    mouseProbe=mouseProbe or CreateFrame('Frame')
    local timer=mouseProbe
    timer:Show()
    local remaining=3
    E.Print('Hover the affected control. Checking mouse focus in 3 seconds.')
    timer:SetScript('OnUpdate',function(self,elapsed)
        remaining=remaining-elapsed
        if remaining>0 then return end
        self:SetScript('OnUpdate',nil);self:Hide()
        local frame=GetMouseFocus()
        if not frame then E.Print('No mouse focus.');return end
        for i=1,6 do
            local name=frame:GetName()or frame:GetObjectType()
            local disabled=frame.IsEnabled and not frame:IsEnabled()
            E.Print(('%s%s [%s %d, %.0f%%]%s'):format(i==1 and 'Mouse over 'or 'Parent ',name,
                frame:GetFrameStrata(),frame:GetFrameLevel(),frame:GetEffectiveAlpha()*100,disabled and ' disabled'or ''))
            frame=frame:GetParent()
            if not frame or frame==UIParent then break end
        end
    end)
end
SLASH_EPOCHMODSSTORMSCION1='/sui'
SLASH_EPOCHMODSSTORMSCION2='/epochmods'
SLASH_EPOCHMODSSTORMSCION3='/cpa'
SlashCmdList.EPOCHMODSSTORMSCION=function(message)
    message=(message or ''):lower():match('^%s*(.-)%s*$')
    if message=='status' then E.Status()
    elseif message=='hit' then inspectMouse()
    elseif (message=='bar'or message=='stormbar')and E.StormBar then E.StormBar.OpenSettings()
    elseif message=='savedefaults' then E.SaveDefaults()
    elseif E.ConfigSearch and E.ConfigSearch.Open and
        (message=='favorites'or message=='recent'or message=='find'or message:match('^find%s'))then
        E.ConfigSearch.Open((message=='favorites'or message=='recent')and message or message:sub(5):match('^%s*(.*)'))
    elseif message=='sample'and E.Diagnostics then
        if E.Diagnostics.sampling then
            E.Diagnostics.StopSampling()
            E.Print('Sampling stopped. Use /sui diagnostics to read the report.')
        else
            E.Diagnostics.StartSampling()
            E.Print('Sampling for 3 minutes. Use /sui sample to stop or /sui diagnostics to view results.')
        end
    elseif message=='diagnostics'and E.OpenDiagnostics then E.OpenConfig();E.OpenDiagnostics()
    elseif message=='setup'and E.OpenSetup then E.OpenSetup()
    elseif E.OpenConfig then E.OpenConfig()
    else E.Status() end
end

-- Only use this for duplicate UI notifications, never for combat totals or loot.
do
local E=EpochModsStormscion
local slots,expires,cursor,last={},{},0,0
function E.ResetNotices()
 slots,expires,cursor,last={},{},0,0
end
function E.ClaimNotice(channel,key,window)
 local now=GetTime()
 if now<last then E.ResetNotices()end
 last=now
 local id=channel..'\031'..key
 local untilTime=expires[id]
 if untilTime and now<untilTime then return false end
 cursor=cursor%128+1
 local slot=slots[cursor]
 if not slot then slot={};slots[cursor]=slot
 elseif expires[slot.id]==slot.untilTime then expires[slot.id]=nil end
 slot.id,slot.untilTime=id,now+window
 expires[id]=slot.untilTime
 return true
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_ENTERING_WORLD')
driver:SetScript('OnEvent',E.ResetNotices)
end

-- Materialized character settings retain their table identities for modules
-- which cache settings. The active named profile aliases that live table;
-- before switching it is detached as a snapshot. No polling or external WTF.
do
local E=EpochModsStormscion
local P={defaults={}};E.Profiles=P
local root,key,live,state,assignment
local customBaseline
local layoutContext={}
local modules={'nameplates','playerframe','auras','resources','bags','gameplay','chat','interface','alerts','cooldowns','displays','automation','combatText','combatMeter','nearby','itemrack','auctions','rings','questing','groupFrames','spellRules','actionBars','minimapControls','tooltips','dungeonLoot','conditionalColors','stormbar'}
local accountKeys={'configScalePercent','uiFont','pendingUIFont','window','minimap'}
local MAX_SETUP_BACKUPS=10
local function clone(v)
 if type(v)~='table'then return v end
 local r={};for k,x in pairs(v)do r[k]=clone(x)end;return r
end
local function replace(t,s)
 for k in pairs(t)do if s[k]==nil then t[k]=nil end end
 for k,v in pairs(s)do
  if type(v)=='table'then if type(t[k])~='table'then t[k]={}end;replace(t[k],v)
  else t[k]=v end
 end
end
local function equal(a,b)
 if a==b then return true end
 if type(a)~='table'or type(b)~='table'then return false end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function backupOwner(backup)
 if backup.character then return backup.character end
 if state.characters[backup.name]then return backup.name end
 -- Older shared or renamed profiles cannot always be attributed to one character.
 local owner
 for who,a in pairs(state.characters)do
  if a.personal==backup.name then if owner then return end;owner=who end
 end
 return owner
end
local function saveResetBackup(before)
 local backups=state.resetBackups or{};state.resetBackups=backups
 local latest
 for i=#backups,1,-1 do
  if backupOwner(backups[i])==key then latest=backups[i];break end
 end
 local stamp
 if not latest or not equal(latest.data,before.data)then
  stamp=(date or os.date)('%Y-%m-%d %H:%M:%S')
  backups[#backups+1]={name=before.name,character=key,stamp=stamp,data=before.data}
 end
 local count=0
 for i=#backups,1,-1 do
  local backup=backups[i]
  if backupOwner(backup)==key then
   backup.character=key;count=count+1
   if count>MAX_SETUP_BACKUPS then table.remove(backups,i)end
  end
 end
 return stamp
end
local function nameValid(name)
 if type(name)~='string'then return end
 name=name:match('^%s*(.-)%s*$')
 if name==''or#name>80 or name:find('[%c|]')then return end
 return name
end
local function unique(profiles,name)
 local value=name;local i=2
 while profiles[value]do value=name..' '..i;i=i+1 end
 return value
end
function P.RegisterDefaults(module,values)
 local function merge(t,s)
  for k,v in pairs(s)do if t[k]==nil then t[k]=clone(v)elseif type(t[k])=='table'and type(v)=='table'then merge(t[k],v)end end
 end
 P.defaults[module]=P.defaults[module]or{};merge(P.defaults[module],values)
end
function E.ResolveProfileSettings(db,who,current)
 if db==root and who==key and current==live then return current end
 if who:sub(1,1)=='?'or who:find(' - ?',1,true)then return current end
 local s=db.profileState
 if type(s)~='table'then
  s={version=1,profiles={},characters={}}
  -- Keep a one-time recovery copy before introducing any profile selection.
  db.profileMigrationBackup=clone(db.characters)
  db.profileState=s
 end
 s.profiles=s.profiles or{};s.characters=s.characters or{}
 local recovery=s.setupRecovery
 if recovery then
  s.profiles[recovery.name]=clone(recovery.data)
  s.characters[recovery.character]=clone(recovery.assignment);s.sharedProfile=recovery.sharedProfile
  db.characters[recovery.character]=db.characters[recovery.character]or{}
  replace(db.characters[recovery.character],recovery.data)
  for _,field in ipairs(accountKeys)do db[field]=clone(recovery.account[field])end
  s.setupRecovery=nil
 end
 for character,c in pairs(db.characters)do if not s.characters[character]then
  local personal=unique(s.profiles,character)
  s.profiles[personal]=clone(c);s.characters[character]={personal=personal,shared=false}
 end end
 local a=s.characters[who]
 local selected=a.shared and s.sharedProfile or a.personal
 if not selected or type(s.profiles[selected])~='table'then
  selected=unique(s.profiles,who);s.profiles[selected]=clone(current);a.personal=selected;a.shared=false
 end
 replace(current,s.profiles[selected]);s.profiles[selected]=current
 root,key,live,state,assignment=db,who,current,s,a
 layoutContext={}
 P.activeName=selected
 return current
end
local function ready()
 E.Settings('interface') -- resolves the actual post-SavedVariables account table
 return state and live
end
local function changed()
 if E.RefreshProfileControls then E.RefreshProfileControls()end
end
local function saveCustom(previous)
 if equal(previous,live)then return false end
 state.custom=state.custom or{}
 local old=state.custom[key]
 if old and equal(old.data,live)then return false end
 state.custom[key]={revision=(old and old.revision or 0)+1,stamp=(date or os.date)('%Y-%m-%d %H:%M'),data=clone(live)}
 return true
end
function P.BeginCustomEdit()
 if not customBaseline and ready()and not P.draft then customBaseline=clone(live)end
end
function P.EndCustomEdit()
 local previous=customBaseline;customBaseline=nil
 if previous and not P.draft then return saveCustom(previous)end
end
function P.SaveCustom()
 if P.draft then return false,'Finish or cancel setup before saving.'end
 if P.pending then return false,'Wait for the pending profile change before saving.'end
 if not ready()then return false,'Waiting for character settings.'end
 local saved=saveCustom()
 if customBaseline then customBaseline=clone(live)end
 return true,saved and'Setup saved to Custom.'or'Your current setup is already saved.'
end
function P.LastCustom()
 local entry=ready()and state.custom and state.custom[key]
 if entry then return entry.stamp,entry.revision end
end
function P.Info()
 if not ready()then return end
 return P.activeName,assignment.shared,key
end
function P.List()
 if not ready()then return{}end
 local list={};for name in pairs(state.profiles)do list[#list+1]=name end;table.sort(list);return list
end
function P.CharacterProfiles()
 if not ready()then return{}end
 local list={};for who,a in pairs(state.characters)do list[#list+1]={character=who,profile=a.personal}end
 table.sort(list,function(a,b)return a.character<b.character end);return list
end
local function prepare(data)
 local C=E.CPA
 E.UpgradeCombatTextSettings(data.combatText)
 for _,module in ipairs(modules)do
  data[module]=data[module]or{}
  if C and C.MergeMissing then
   C.MergeMissing(data[module],E.ProfileDefaults and E.ProfileDefaults(data,module)or E.DefaultProfile(module));C.MergeMissing(data[module],C.defaults and C.defaults[module])
   C.MergeMissing(data[module],P.defaults[module])
  else
   local base=(E.ProfileDefaults and E.ProfileDefaults(data,module)or E.DefaultProfile(module))or{}
   for k,v in pairs(base)do if data[module][k]==nil then data[module][k]=clone(v)end end
  end
 end
 if E.MigrateInterfaceModule then
  for _,module in ipairs(modules)do E.MigrateInterfaceModule(module,data[module],data.interface)end
 end
 return data
end
local function apply(profileReplaced)
 if profileReplaced and E.Resources and E.Resources.RebindProfile then E.Resources.RebindProfile()end
 if profileReplaced and E.CombatText then E.CombatText.RebindProfile()end
 local C=E.CPA
 if not C then return end
 for _,module in ipairs(modules)do C.ApplyNow(module)end
 if E.OnProfileApplied then E.OnProfileApplied()end
 if E.RefreshResourceDetails then E.RefreshResourceDetails()end
 if E.RefreshResourceEditor then E.RefreshResourceEditor()end
end
local function install(name,data)
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 if E.Diagnostics then E.Diagnostics.StopAll()end
 state.profiles[P.activeName]=clone(live)
 replace(live,prepare(clone(data)));state.profiles[name]=live;P.activeName=name
 layoutContext={}
 if customBaseline then customBaseline=clone(live)end
 apply(true);changed()
 return true
end
local function transact(kind,argument)
 if P.draft then return false,'Finish or cancel setup before changing profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 if(kind=='reset'or kind=='restoreReset'or kind=='restoreCustom')and
   (argument.name~=P.activeName or argument.shared~=assignment.shared or argument.character~=key)then
  return false,'The active profile changed. Choose the operation again.'
 end
 if InCombatLockdown and InCombatLockdown()then
  P.pending={kind,argument};changed();return true,'Profile change queued until combat ends.'
 end
 P.pending=nil
 if customBaseline and kind~='restoreCustom'then saveCustom(customBaseline);customBaseline=clone(live)end
 local before={name=P.activeName,data=clone(live),assignment=clone(assignment),sharedProfile=state.sharedProfile}
 if kind=='select'then
  if not state.profiles[argument]then return false,'Profile not found.'end
  if argument==P.activeName then return true end
  if assignment.shared then state.sharedProfile=argument else assignment.personal=argument end
  state.undo=before;return install(argument,state.profiles[argument])
 elseif kind=='shared'then
  if not not assignment.shared==not not argument then return true end
  local target
  if argument then target=state.sharedProfile else target=assignment.personal end
  if argument and not target then target=unique(state.profiles,'Shared');state.sharedProfile=target;state.profiles[target]=clone(live)end
  assignment.shared=not not argument;state.undo=before;return install(target,state.profiles[target])
 elseif kind=='copy'then
  local source=state.profiles[argument];if not source then return false,'Profile not found.'end
  state.undo=before;return install(P.activeName,source)
 elseif kind=='reset'then
  local defaults=E.ConservativeProfile and E.ConservativeProfile()or{}
  if not E.ConservativeProfile then for _,module in ipairs(modules)do defaults[module]=E.DefaultProfile(module)or{}end end
  defaults._stormSetup={version=2,pending=true,conservative=true}
  local stamp=saveResetBackup(before)
  state.undo=before;local ok,message=install(P.activeName,defaults)
  if ok and E.Setup and E.Setup.QueueWelcome then E.Setup.QueueWelcome()end
  return ok,message or(stamp and('Reset backup saved at '..stamp..'.')or'Existing setup backup matches these settings.')
 elseif kind=='restoreReset'then
  local backup=state.resetBackups and state.resetBackups[argument.index]
  local owner=backup and backupOwner(backup)
  if not backup or owner and owner~=key then return false,'Reset backup unavailable for this character.'end
  state.undo=before;return install(P.activeName,backup.data)
 elseif kind=='restoreCustom'then
  local entry=state.custom and state.custom[key]
  if not entry or entry.revision~=argument.index then return false,'The last saved setup changed. Select Custom again.'end
  state.undo=before;return install(P.activeName,entry.data)
 elseif kind=='import'then
  if type(argument)~='table'then return false,'Invalid profile settings.'end
  state.undo=before;return install(P.activeName,argument)
 elseif kind=='undo'then
  local old=state.undo;if not old then return false,'No profile change to undo.'end
  replace(assignment,old.assignment);state.sharedProfile=old.sharedProfile
  state.undo=before;return install(old.name,old.data)
 end
 return false,'Unknown profile operation.'
end
P.Select=function(name)return transact('select',name)end
P.UseShared=function(value)return transact('shared',not not value)end
P.CopyFrom=function(name)return transact('copy',name)end
local function resetOperation(kind,index)
 local name,shared,character=P.Info()
 return transact(kind,{name=name,shared=shared,character=character,index=index})
end
P.Reset=function()return resetOperation('reset')end
P.RestoreCustom=function(revision)return resetOperation('restoreCustom',revision)end
P.RestoreResetBackup=function(index)return resetOperation('restoreReset',index)end
function P.ResetBackups()
 local list={}
 if ready() and state.resetBackups then
  for i=#state.resetBackups,1,-1 do
   local backup=state.resetBackups[i]
   local owner=backupOwner(backup)
   if not owner or owner==key then list[#list+1]={value=i,label=backup.stamp..'  '..backup.name}end
  end
 end
 return list
end
P.ImportValues=function(values)return transact('import',values)end
P.Undo=function()return transact('undo')end
function P.CanUndo()return ready()and state.undo~=nil end
function P.New(name)
 if P.draft then return false,'Finish or cancel setup before creating profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 name=nameValid(name);if not name then return false,'Use 1 to 80 characters without control codes.'end
 if state.profiles[name]then return false,'A profile with that name already exists.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Create profiles after combat.'end
 state.profiles[name]=clone(live);return P.Select(name)
end
function P.Rename(name)
 if P.draft then return false,'Finish or cancel setup before renaming profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 name=nameValid(name);if not name then return false,'Use 1 to 80 characters without control codes.'end
 if name==P.activeName then return true end
 if state.profiles[name]then return false,'A profile with that name already exists.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Rename profiles after combat.'end
 local old=P.activeName;state.profiles[name]=state.profiles[old];state.profiles[old]=nil
 for _,a in pairs(state.characters)do if a.personal==old then a.personal=name end end
 if state.sharedProfile==old then state.sharedProfile=name end
 if state.undo then if state.undo.name==old then state.undo.name=name end;if state.undo.assignment.personal==old then state.undo.assignment.personal=name end;if state.undo.sharedProfile==old then state.undo.sharedProfile=name end end
 P.activeName=name;changed();return true
end
function P.CanDelete(name)
 if P.draft then return false,'Finish or cancel setup before deleting profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 if not state.profiles[name]then return false,'Profile not found.'end
 if name==P.activeName or state.sharedProfile==name then return false,'Choose another profile before deleting this one.'end
 for _,a in pairs(state.characters)do if a.personal==name then return false,'This profile is assigned to a character.'end end
 if state.undo and state.undo.name==name then return false,'This profile is retained for Undo.'end
 return true
end
function P.Delete(name)
 local ok,message=P.CanDelete(name);if not ok then return false,message end
 state.profiles[name]=nil;changed();return true
end
-- A setup draft materializes into the existing live tables so cached module
-- references remain valid. Persist the rollback record before exposing edits.
function P.BeginSetup()
 if not ready()then return false,'Waiting for character settings.'end
 if P.draft then return true end
 if P.pending or(InCombatLockdown and InCombatLockdown())then return false,'Open setup outside combat after pending profile changes.'end
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 if E.Diagnostics then E.Diagnostics.StopAll()end
 P.EndCustomEdit()
 local account={};for _,field in ipairs(accountKeys)do account[field]=clone(root[field])end
 local d={name=P.activeName,data=clone(live),character=key,assignment=clone(assignment),sharedProfile=state.sharedProfile,account=account}
 P.draft=d;state.setupRecovery=clone(d)
 return true
end
function P.SetupValues()if ready()then return live end end
function P.SetupRequired()
 if not ready()then return false end
 local m=live._stormSetup;return m and m.pending and not m.deferred or false
end
function P.ApplySetup(profileReplaced)
 if not P.draft then return false,'No setup draft.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Edit setup outside combat.'end
 apply(profileReplaced);changed();return true
end
-- Presets declare only the settings they own. Lists are replaced atomically
-- so neither order nor a deliberately empty saved list is lost on merge.
local function list(t)
 if type(t)~='table' then return false end
 for k in pairs(t)do if type(k)=='number'then return true end end
 return false
end
local function pushPath(path,key)
 local copy={}
 for i,value in ipairs(path)do copy[i]=value end
 copy[#copy+1]=key
 return copy
end
local function comparePreset(section,path,current,desired,reference,preserve)
 if equal(current,desired)then return end
 if type(desired)=='table' and next(desired) and (current==nil or type(current)=='table')
  and not (list(desired)or list(current)or list(reference))then
  for key,value in pairs(desired)do
   local baseline
   if type(reference)=='table'then baseline=reference[key]end
   comparePreset(section,pushPath(path,key),current and current[key],value,baseline,preserve)
  end
 elseif preserve and current~=nil and not equal(current,reference)then
  section.preserved=section.preserved+1
 else section.changes[#section.changes+1]={path=path,before=clone(current),value=clone(desired)}end
end
local function compareConditionalColors(section,current,desired,reference,preserve)
 current,reference=current or {},reference or {}
 for _,key in ipairs({'enabled','importedV1'})do
  comparePreset(section,{'conditionalColors',key},current[key],desired[key],reference[key],preserve)
 end
 local rules,order=current.rules or {},current.order or {}
 if equal(rules,desired.rules)and equal(order,desired.order)then return end
 if preserve and not(equal(rules,reference.rules or {})and equal(order,reference.order or {}))then
  section.preserved=section.preserved+1
  return
 end
 -- The rule keys and their priority order must be replaced together.
 for _,key in ipairs({'rules','order'})do
  section.changes[#section.changes+1]={path={'conditionalColors',key},before=clone(current[key]),value=clone(desired[key])}
 end
end
function P.PlanSetupPreset(preset,reference,groups,preserve)
 if not P.draft then return end
 local plan={}
 for _,group in ipairs(groups)do
  local section={id=group.id,label=group.label,changes={},preserved=0}
  for _,module in ipairs(group.modules)do
   if module=='conditionalColors'and preset[module]then
    compareConditionalColors(section,live[module],preset[module],reference[module],preserve)
   elseif preset[module]then
    comparePreset(section,{module},live[module],preset[module],reference[module],preserve)
   end
  end
  plan[#plan+1]=section
 end
 return plan
end
local function editPath(path,value)
 local parent=live
 for i=1,#path-1 do
  local key=path[i]
  if type(parent[key])~='table'then
   if value==nil then return end
   parent[key]={}
  end
  parent=parent[key]
 end
 local key=path[#path]
 if type(value)=='table'and type(parent[key])=='table'then replace(parent[key],value)
 else parent[key]=clone(value) end
end
local function readPath(path)
 local value=live
 for _,key in ipairs(path)do
  if type(value)~='table'then return end
  value=value[key]
 end
 return value
end
function P.LayoutContext()
 if ready()then return layoutContext,live end
end
function P.LayoutEditStatus(context)
 if not ready()then return false,'Waiting for character settings.'end
 if context~=layoutContext then return false,'The active profile changed. Preview the code again.'end
 if P.draft or E.Setup and E.Setup.active then return false,'Finish or cancel setup first.'end
 if P.pending then return false,'Wait for the pending profile change.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Apply or undo layouts after combat.'end
 return true
end
-- Sharing supplies validated leaf edits. Keep cached module tables and the
-- profile undo record intact, and refresh only affected owners.
function P.ApplyLayoutEdits(context,edits)
 local ok,message=P.LayoutEditStatus(context)
 if not ok then return false,message end
 if #edits==0 then return false,'No layout changes to apply.'end
 local owners={}
 for _,edit in ipairs(edits)do
  local parent=live
  for i=1,#edit.path-1 do
   parent=parent[edit.path[i]]
   if parent==nil then break end
   if type(parent)~='table'then return false,'A saved layout section has an invalid structure.'end
  end
  if not equal(readPath(edit.path),edit.before)then return false,'Layout settings changed. Preview the code again.'end
  owners[edit.path[1]]=true
  if edit.path[1]=='interface'then
   local field=edit.path[2]
   if field:match('^action')then owners.actionBars=true
   elseif field:match('^minimap')then owners.minimapControls=true
   elseif field:match('^tooltip')then owners.tooltips=true end
  end
  if edit.path[1]=='displays'and edit.path[2]=='banners'then owners.questing=true end
 end
 local function write(path,value)
  editPath(path,value)
  if value~=nil then return end
  local parents={live}
  for i=1,#path-1 do
   local child=parents[i][path[i]]
   if type(child)~='table'then return end
   parents[i+1]=child
  end
  for i=#path-1,2,-1 do
   if next(parents[i+1])then break end
   parents[i][path[i]]=nil
  end
 end
 local function refresh()
  local success=true
  local C=E.CPA
  if owners.resources and E.Resources and E.Resources.RebindProfile then E.Resources.RebindProfile()end
  if owners.combatText and E.CombatText then E.CombatText.RebindProfile()end
  if C then
   for _,module in ipairs(modules)do
    if owners[module] or owners.healing and (module=='playerframe'or module=='groupFrames'or module=='resources')then
     if C.ApplyNow(module)==false then success=false end
    end
   end
   if owners.resources then
    if E.RefreshResourceDetails then E.RefreshResourceDetails()end
    if E.RefreshResourceEditor then E.RefreshResourceEditor()end
   end
  end
  if E.OnProfileApplied then E.OnProfileApplied()end
  changed()
  return success
 end
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 for _,edit in ipairs(edits)do write(edit.path,edit.value)end
 local ran,applied=pcall(refresh)
 if not ran or not applied then
  for i=#edits,1,-1 do local edit=edits[i];write(edit.path,edit.before)end
  local restored,refreshed=pcall(refresh)
  if not restored or not refreshed then return false,'Layout settings were restored. Reload to refresh the display.'end
  return false,'A module could not apply the layout. Your previous settings were restored.'
 end
 return true
end
function P.ApplySetupPreset(plan,selection,mode,specialization)
 local d=P.draft
 if not d then return false,'No setup draft.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Edit setup outside combat.'end
 local edits={}
 for _,section in ipairs(plan)do
  if not selection or selection[section.id]then
   for _,change in ipairs(section.changes)do edits[#edits+1]=change end
  end
 end
 if #edits==0 then return false,'No changes selected.'end
 local function metadata(key,value)
  local path={'_stormSetup',key}
  edits[#edits+1]={path=path,before=readPath(path),value=value}
 end
 metadata('preset',mode);metadata('classSpec',specialization)
 for _,edit in ipairs(edits)do editPath(edit.path,edit.value)end
 d.presetUndo=edits
 return P.ApplySetup(true)
end
function P.UndoSetupPreset()
 local d=P.draft
 if not d or not d.presetUndo then return false,'No preset change to undo.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Edit setup outside combat.'end
 for i=#d.presetUndo,1,-1 do
  local edit=d.presetUndo[i]
  if equal(readPath(edit.path),edit.value)then editPath(edit.path,edit.before)end
 end
 d.presetUndo=nil
 return P.ApplySetup(true)
end
function P.CancelSetup(postpone)
 local d=P.draft;if not d then return true end
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 if E.Diagnostics then E.Diagnostics.StopAll()end
 replace(live,d.data);replace(assignment,d.assignment);state.sharedProfile=d.sharedProfile
 P.activeName=d.name;state.profiles[d.name]=live
 for _,field in ipairs(accountKeys)do
  if type(root[field])=='table'and type(d.account[field])=='table'then replace(root[field],d.account[field])else root[field]=clone(d.account[field])end
 end
 if postpone and live._stormSetup and live._stormSetup.pending then live._stormSetup.deferred=true;live._stormSetup.deferReason='explicit';live._stormSetup.version=2 end
 P.draft=nil;state.setupRecovery=nil
 apply(true);changed()
 if E.ApplyConfigScale then E.ApplyConfigScale()end
 if E.SetMinimapShown then E.SetMinimapShown(not(root.minimap and root.minimap.hide))end
 return true
end
function P.CommitSetup(shared,layoutOnly)
 local d=P.draft;if not d then return false,'No setup draft.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Finish setup outside combat.'end
 local data=clone(live)
 local setup=live._stormSetup or{}
 if not layoutOnly then data._stormSetup={version=2,complete=true,conservative=setup.conservative,preset=setup.preset,classSpec=setup.classSpec}end
 -- Preserve the source profile until Finish. Switching scope creates a new
 -- destination rather than replacing an unrelated personal/shared profile.
 local destination=d.name
 if not not shared~=not not d.assignment.shared then
  destination=unique(state.profiles,shared and'Shared'or(key..' setup'))
 end
 state.profiles[d.name]=clone(d.data)
 if shared then state.sharedProfile=destination else assignment.personal=destination end
 assignment.shared=not not shared;P.draft=nil;state.setupRecovery=nil
 state.undo=d
 replace(live,prepare(data));state.profiles[destination]=live;P.activeName=destination
 layoutContext={}
 saveCustom(d.data)
 apply(true);changed();return true
end
local driver=CreateFrame('Frame');P.driver=driver
driver:RegisterEvent('PLAYER_LOGIN');driver:RegisterEvent('PLAYER_REGEN_ENABLED');driver:RegisterEvent('PLAYER_LOGOUT')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN'then ready()
 elseif event=='PLAYER_LOGOUT'then P.EndCustomEdit()
 elseif P.pending then local request=P.pending;P.pending=nil;local ok,message=transact(request[1],request[2]);if not ok then E.Print(message)end end
end)
end

-- Retained Grid2 status compatibility; no character imports or account tasks.
do
local M={}
local function gridDispels()
 local G=Grid2;if not G or not G.setupFunc or G.setupFunc['storm-druid-dispels']then return end
 G.setupFunc['storm-druid-dispels']=function(key,dbx)
  local native=G.setupFunc['priest-dispellable'];if not native then return end
  local s=native(key,dbx)
  local colors={Poison={r=.18,g=.8,b=.25,a=1},Curse={r=.65,g=.3,b=.85,a=1}}
  local function read(unit)
   local r=s.records[unit];if r then return r end
   r={n=0,textures={},counts={},expirations={},durations={},colors={},indices={},missing={}};s.records[unit]=r
   if UnitIsDeadOrGhost(unit)then return r end
   for index=1,80 do local name,_,icon,count,kind,duration,expiration=UnitDebuff(unit,index,'RAID');if not name then break end
    if colors[kind]then local i=r.n+1;r.n=i;r.textures[i]=icon;r.counts[i]=count or 1;r.expirations[i]=expiration or 0;r.durations[i]=duration or 0;r.colors[i]=colors[kind];r.indices[i]=index;r.missing[i]=false end
   end
   return r
  end
  s.IsActive=function(_,unit)return read(unit).n>0 end
  s.GetIcons=function(_,unit,max)local r=read(unit);return math.min(r.n,max),r.textures,r.counts,r.expirations,r.durations,r.colors end
  s.GetIcon=function(_,unit)return read(unit).textures[1]end
  s.GetColor=function(_,unit)local r=read(unit);local c=r.colors[1]or dbx.color1;return c.r,c.g,c.b,c.a end
  return s
 end
end
local function gridOptions()
 local O=Grid2Options;if not O or M.optionsRegistered then return end
 O:RegisterStatusOptions('storm-druid-dispels','debuff',function(options,status,args)options:MakeStatusStandardOptions(status,args)end,{title='Removable Curse / Poison'})
 M.optionsRegistered=true
end
gridDispels()
local function ensureGrid()
 local G=Grid2
 if not G or not G.db or not G.db.profile.__stormscionDruidCompact or not G.setupFunc['priest-dispellable']then return end
 if not(G.statuses and G.statuses['priest-dispellable'])and not InCombatLockdown()then G:LoadConfig()end
end

local driver=CreateFrame('Frame')
for _,event in ipairs({'ADDON_LOADED','PLAYER_LOGIN','PLAYER_REGEN_ENABLED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function()gridDispels();gridOptions();ensureGrid()end)
gridOptions()
end

-- Account-wide interface font. Read SavedVariables at use time, after load.
do
local E=EpochModsStormscion
-- IsLoggedIn is already true when addons load during /reload. Keep the
-- previous font in that case; activate a pending choice on a fresh login.
local acceptPending=not (IsLoggedIn and IsLoggedIn())
local prefix=[[Interface\AddOns\EpochModsStormscion\Fonts\]]
E.fontChoices={
 {id='semibold',label='Iosevka Term SemiBold',path=prefix..'IosevkaTerm-SemiBold.ttf'},
 {id='friz',label='Friz Quadrata',path=[[Fonts\FRIZQT__.TTF]]},
 {id='arial',label='Arial Narrow',path=[[Fonts\ARIALN.TTF]]},
}
local function fontChoice(id)
 for _,choice in ipairs(E.fontChoices)do if choice.id==id then return choice end end
end
local function initialFont(db)
 -- Unconfigured accounts start with the standard Blizzard face. Older
 -- profiles without an explicit font keep their previous Iosevka default.
 for _,profile in pairs(db and db.characters or{})do
  if type(profile)=='table'and next(profile)and(not profile._stormSetup or profile._stormSetup.complete)then return'semibold'end
 end
 if db and db.defaultProfileSource then return'semibold'end
 return'friz'
end
function E.GetUIFont()
 local db=EpochModsStormscionDB
 if db and db.pendingUIFont then
  local pending=fontChoice(db.pendingUIFont)
  if not pending or acceptPending then
   if pending then db.uiFont=pending.id end
   db.pendingUIFont=nil
  end
 end
 local id=EpochModsStormscionDB and EpochModsStormscionDB.uiFont
 if id==nil then
  id=initialFont(db)
  -- Pin only after the actual SavedVariables have replaced load-time tables.
  -- Finishing setup must not turn a new account into a legacy-font profile.
  if db and E.setupSavedVariablesReady then db.uiFont=id end
 end
 return fontChoice(id)or E.fontChoices[1]
end
function E.GetUIFontPath()return E.GetUIFont().path end
function E.GetConfigFont()
 local active=E.GetUIFont()
 local db=EpochModsStormscionDB
 return db and db.pendingUIFont and fontChoice(db.pendingUIFont)or active
end
local nameMeasure,measurePath,measureSize,measureFlags
local fittedNames=setmetatable({},{__mode='k'})
local function closingEscape(text,offset,suffix)
 while offset<=#text do
  local pipe=text:find('|',offset,true)
  if not pipe then return end
  local opcode=text:sub(pipe+1,pipe+1)
  if opcode==suffix then return pipe+1 end
  offset=pipe+2
 end
end
local function textBoundaries(text)
 local ends,colors={},{}
 local offset,depth=1,0
 while offset<=#text do
  local byte=text:byte(offset)
  local opcode=byte==124 and text:sub(offset+1,offset+1)
  local last,visible=offset,true
  if opcode=='c'and text:sub(offset+2,offset+9):match('^%x%x%x%x%x%x%x%x$')then
   last,visible,depth=offset+9,false,depth+1
  elseif opcode=='r'then
   last,visible,depth=offset+1,false,math.max(0,depth-1)
  elseif opcode=='|'then last=offset+1
  elseif opcode=='T'or opcode=='A'or opcode=='H'then
   local close=opcode=='T'and't'or opcode=='A'and'a'or'h'
   local ending=closingEscape(text,offset+2,close)
   if ending and opcode=='H'then ending=closingEscape(text,ending+1,close)end
   last=ending or offset
  elseif byte>=192 then
   while last<#text do
    local nextByte=text:byte(last+1)
    if nextByte<128 or nextByte>=192 then break end
    last=last+1
   end
  end
  if visible then
   ends[#ends+1]=last
   colors[#ends]=depth
  end
  offset=last+1
 end
 return ends,colors
end
function E.FitUnitName(label,name,width)
 if not name or name=='' then return name end
 if width<=0 then return '' end
 name=name:gsub('%s*%.%.%.$',''):gsub('%s*…$','')
 if not label.GetFont then return name end
 local path,size,flags=label:GetFont()
 if not path or not size then return name end
 flags=flags or''
 local cached=fittedNames[label]
 if cached and cached.name==name and cached.width==width and cached.path==path and cached.size==size and cached.flags==flags then
  return cached.value
 end
 if not nameMeasure then
  nameMeasure=UIParent:CreateFontString(nil,'OVERLAY')
  nameMeasure:Hide()
 end
 if not nameMeasure.GetStringWidth then return name end
 if measurePath~=path or measureSize~=size or measureFlags~=flags then
  local applied=nameMeasure:SetFont(path,size,flags)
  if applied==false or applied==0 then return name end
  measurePath,measureSize,measureFlags=path,size,flags
 end
 nameMeasure:SetText(name)
 local best=name
 if nameMeasure:GetStringWidth()>width then
  -- Break between visible glyphs or complete inline widgets and close any
  -- color spans that the cut leaves open.
  local ends,colors=textBoundaries(name)
  local low,high=1,#ends
  best=''
  while low<=high do
   local middle=math.floor((low+high)/2)
   local value=name:sub(1,ends[middle]):gsub('%s+$','')..string.rep('|r',colors[middle])
   nameMeasure:SetText(value)
   if nameMeasure:GetStringWidth()<=width then best=value;low=middle+1
   else high=middle-1 end
  end
 end
 cached=cached or {};fittedNames[label]=cached
 cached.name,cached.width,cached.path,cached.size,cached.flags,cached.value=name,width,path,size,flags,best
 return best
end
function E.SetUIFont(id)
 if not fontChoice(id)then return false end
 acceptPending=false
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 EpochModsStormscionDB.pendingUIFont=id~=E.GetUIFont().id and id or nil
 if E.RefreshConfigFonts then E.RefreshConfigFonts()end
 return true
end

-- These account preferences are read at use time, including before settings opens.
E.configTextScaleChoices={{value=100,label='100%'},{value=110,label='110%'},{value=120,label='120%'}}
local textScales={}
for _,choice in ipairs(E.configTextScaleChoices)do textScales[choice.value]=true end
function E.GetConfigTextScalePercent()
 local value=tonumber(EpochModsStormscionDB and EpochModsStormscionDB.configTextScalePercent)
 return value and textScales[value] and value or 100
end
function E.SetConfigTextScalePercent(value)
 value=tonumber(value)
 if not value or not textScales[value]then return false end
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 EpochModsStormscionDB.configTextScalePercent=value~=100 and value or nil
 if E.RefreshConfigFonts then E.RefreshConfigFonts()end
 return true
end
function E.ConfigFontSize(size)
 return math.floor(size*E.GetConfigTextScalePercent()/100+.5)
end
function E.HigherContrast()
 return EpochModsStormscionDB~=nil and EpochModsStormscionDB.higherContrast==true
end
function E.ReducedMotion()
 return EpochModsStormscionDB~=nil and EpochModsStormscionDB.reducedMotion==true
end
function E.ConfigCompact()
 return EpochModsStormscionDB~=nil and EpochModsStormscionDB.configCompact==true
end
local function setPreference(key,value,refresh)
 if type(value)~='boolean'then return false end
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 EpochModsStormscionDB[key]=value or nil
 if refresh then refresh()end
 return true
end
function E.SetHigherContrast(value)
 return setPreference('higherContrast',value,E.RefreshConfigContrast)
end
function E.SetReducedMotion(value)
 if not setPreference('reducedMotion',value)then return false end
 local player=E.PlayerFrame
 if player and player.RefreshPresentationMotion then player.RefreshPresentationMotion()end
 if player and player.PreviewUI and player.PreviewUI.RefreshMotion then player.PreviewUI.RefreshMotion()end
 if E.Bags and E.Bags.RefreshLootMotion then E.Bags.RefreshLootMotion()end
 if E.RefreshConfigMotion then E.RefreshConfigMotion()end
 return true
end
function E.SetConfigCompact(value)
 return setPreference('configCompact',value,E.RefreshConfigDensity)
end
end

local E = EpochModsStormscion

-- Small monochrome symbols in a 12 x 12 grid. The native button supplies
-- its own normal, hover, pressed, and disabled backdrop art.
local glyphs = {
    categories = {{1,1,4,4},{7,1,4,4},{1,7,4,4},{7,7,4,4}},
    materials = {
        {4,1,4,1},{3,2,6,3},
        {1,6,3,1},{0,7,5,3},{8,6,3,1},{7,7,5,3},
    },
    profit = {{1,8,2,3},{5,5,2,6},{9,1,2,10}},
    sort = {
        {2,2,1,7}, {0,7,1,1}, {1,8,1,1}, {2,9,1,1}, {3,8,1,1}, {4,7,1,1},
        {6,2,2,2}, {6,5,4,2}, {6,8,6,2},
    },
    junk = {
        {4,1,4,1}, {2,2,8,2}, {3,5,1,6}, {8,5,1,6},
        {4,10,4,1}, {5,5,2,4},
    },
}

function E.CreateToolbarButton(parent, glyph, label, width, height)
    local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    button:SetSize(width or 23, height or 19)

    local ink = {}
    for index, rect in ipairs(glyphs[glyph]) do
        local stroke = button:CreateTexture(nil, 'OVERLAY')
        stroke:SetTexture([[Interface\Buttons\WHITE8X8]])
        stroke:SetSize(rect[3], rect[4])
        if label then
            stroke:SetPoint('TOPLEFT', button, 'LEFT', 8 + rect[1], 6 - rect[2])
        else
            stroke:SetPoint('TOPLEFT', button, 'CENTER', rect[1] - 6, 6 - rect[2])
        end
        stroke:SetVertexColor(1, .84, .43)
        ink[index] = stroke
    end

    if label then
        button:SetText(label)
        local text = button:GetFontString()
        text:ClearAllPoints()
        text:SetPoint('LEFT', button, 'LEFT', 24, 0)
        text:SetPoint('RIGHT', button, 'RIGHT', -7, 0)
    end

    local enable, disable = button.Enable, button.Disable
    local muted
    function button:Enable()
        enable(self)
        if muted then
            muted = nil
            for _, stroke in ipairs(ink) do stroke:SetVertexColor(1, .84, .43) end
        end
    end
    function button:Disable()
        disable(self)
        if not muted then
            muted = true
            for _, stroke in ipairs(ink) do stroke:SetVertexColor(.54, .49, .37) end
        end
    end
    return button
end

-- Attach search behavior to a field owned and styled by its host.
local addonName,addon=...
local E=addonName=='StormUIClassic' and addon or EpochModsStormscion
local Search={}
E.UISearch=Search

-- The native input border extends five units to the left of its edit region.
-- Keep the supplied width and anchors in the host's existing coordinate system.
local inputID=0
function Search.NativeInput(parent,width,limit)
 -- The 3.3.5 template anchors $parentMiddle to $parentLeft and $parentRight
 -- by global name. Anonymous fields can pull the middle onto a different row.
 inputID=inputID+1
 local box=CreateFrame('EditBox','StormUINativeInput'..inputID,parent,'InputBoxTemplate')
 box:SetSize(width,20);box:SetAutoFocus(false);box:SetMaxLetters(limit)
 box:SetTextInsets(5,5,0,0);box:SetJustifyV('MIDDLE')
 return box
end

-- Keep the full label clickable and preserve the host's scrollable chooser.
function Search.NativeDropdown(parent,name,label,width,handler)
 local button=CreateFrame('Button',nil,parent)
 button:SetSize(width,24)
 local face=CreateFrame('Frame',name,button,'UIDropDownMenuTemplate')
 UIDropDownMenu_SetWidth(face,width-20)
 face:SetPoint('CENTER',button,'CENTER',0,-1)
 local arrow=_G[name..'Button']
 arrow:SetScript('OnClick',function()handler(button)end)
 button:SetScript('OnClick',handler)
 button.SetText=function(_,value)UIDropDownMenu_SetText(face,value)end
 button.GetText=function()return UIDropDownMenu_GetText(face)end
 button:SetText(label)
 return button
end

-- onChange and onSubmit receive the raw text. Only Enter or the returned
-- submit callback invokes onSubmit. The host keeps its own matching rules.
-- onClear also lets a host reset a filter set independently of the edit box.
function Search.Attach(box,options)
 if options.native then
  local icon=box.searchIcon or box:CreateTexture(nil,'ARTWORK')
  icon:SetTexture([[Interface\Common\UI-Searchbox-Icon]])
  icon:SetSize(14,14);icon:SetPoint('LEFT',box,'LEFT',-2,0)
  icon:SetVertexColor(.65,.65,.65)
  box.searchIcon=icon
  box:SetTextInsets(14,19,0,0)
 end
 local hint=options.hint
 if not hint then
  hint=box:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
  hint:SetPoint('LEFT',box,'LEFT',options.native and 14 or options.placeholderX or 6,0)
 end
 hint:SetText(options.placeholder)
 local clear=options.clear
 if not clear then
  clear=CreateFrame('Button',nil,box,'UIPanelCloseButton')
  local size=options.native and 20 or 18
  clear:SetSize(size,size);clear:SetPoint('RIGHT',box,'RIGHT',options.native and 2 or 0,0)
 end
 box.placeholder,box.clearButton=hint,clear

 local function updateHint(value)
  if value==''then hint:Show();clear:Hide()else hint:Hide();clear:Show()end
 end
 local onChange,onClear,onSubmit=options.onChange,options.onClear,options.onSubmit
 local function clearSearch()
  if (box:GetText()or'')~=''then box:SetText('')end
  if onClear then onClear()end
  box:ClearFocus()
 end
 local function submit()
  local value=box:GetText()or''
  box:ClearFocus()
  if onSubmit then onSubmit(value)end
 end
 box:SetScript('OnTextChanged',function(self)
  local value=self:GetText()or''
  updateHint(value)
  if onChange then onChange(value)end
 end)
 box:SetScript('OnEscapePressed',clearSearch)
 box:SetScript('OnEnterPressed',submit)
 clear:SetScript('OnClick',clearSearch)
 updateHint(box:GetText()or'')
 return submit
end

;(function()
-- Bundled shared-font bridge. Keep historical media names, not the old addon.
local BUNDLED=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local FONT=BUNDLED
local NAME='Iosevka'
local retiredWeights={regular=true,medium=true,bold=true,italic=true,semibolditalic=true}
local function trimFonts(fonts)
    local removed={}
    for name,path in pairs(fonts or{})do
        local weight=type(path)=='string'and path:lower():gsub('/','\\'):match('interface\\addons\\iosevka\\iosevkaterm%-(%a+)%.ttf$')
        if retiredWeights[weight]then fonts[name]=nil;removed[name]=true
        elseif weight=='semibold'then fonts[name]=BUNDLED end
    end
    return removed
end
local function sharedFont(lib,name,path)
    local fonts=lib.MediaTable and lib.MediaTable.font
    -- LSM ignores duplicate names. Our early load-time alias can precede the
    -- real saved choice; replace only our known aliases and notify consumers.
    if fonts and fonts[name]and fonts[name]~=path then
        fonts[name]=path
        if lib.callbacks and lib.callbacks.Fire then lib.callbacks:Fire('LibSharedMedia_Registered','font',name)end
    else lib:Register('font',name,path,255)end
end
local function Register()
    local host=EpochModsStormscion
    local choice=host and host.GetUIFont and host.GetUIFont()
    if choice then FONT=choice.path;NAME=choice.id=='semibold'and'Iosevka'or choice.label end
    local lib=LibStub and LibStub:GetLibrary('LibSharedMedia-3.0',true)
    if lib and lib.MediaTable then
        local removed=trimFonts(lib.MediaTable.font)
        local list=lib.List and lib:List('font')
        if list then for i=#list,1,-1 do if removed[list[i]]then table.remove(list,i)end end end
    end
    if lib then
        for _,entry in ipairs(host and host.fontChoices or{})do sharedFont(lib,entry.label,entry.path)end
        sharedFont(lib,NAME,FONT)
        sharedFont(lib,'Iosevka',FONT)
        sharedFont(lib,'Iosevka Term SemiBold',BUNDLED)
        -- Old LSM's SetDefault refuses an already-populated default. This
        -- documented registry field is shared by the installed LSM versions.
        if lib.DefaultMedia then lib.DefaultMedia.font=NAME end
    end
end
local function SetFace(object)
    if type(object.GetFont)~='function' or type(object.SetFont)~='function' then return end
    local path,size,flags=object:GetFont()
    if path~=FONT and type(size)=='number' and size>0 then
        object:SetFont(FONT,size,flags or '')
    end
end
local function ApplyFont(object)
    local kind=type(object)
    if kind=='table' or kind=='userdata' then pcall(SetFace,object) end
end
local function StandardFonts()
    STANDARD_TEXT_FONT=FONT
    UNIT_NAME_FONT=FONT
    DAMAGE_TEXT_FONT=FONT
    NAMEPLATE_FONT=FONT
    local seen={}
    for _,object in pairs(_G) do
        local kind=type(object)
        if (kind=='table' or kind=='userdata') and not seen[object] then
            seen[object]=true
            pcall(SetFace,object)
        end
    end
end
local function ApplyChatFont(chatFrame)
    if chatFrame then
        ApplyFont(chatFrame)
        local editBox=chatFrame.editBox
        if editBox then
            ApplyFont(editBox)
            ApplyFont(editBox.header)
        end
    end
end
local function ApplyChatFonts()
    ApplyFont(ChatFontNormal)
    ApplyFont(ChatFontSmall)
    ApplyChatFont(DEFAULT_CHAT_FRAME)
    ApplyChatFont(GMChatFrame)
    for _,name in pairs(CHAT_FRAMES or {}) do ApplyChatFont(_G[name]) end
end
local function HookChatFonts()
    if not hooksecurefunc then return end
    -- Run after FrameXML restores the window size or copies it to another tab.
    if type(ChatFrame_ConfigEventHandler)=='function' then
        hooksecurefunc('ChatFrame_ConfigEventHandler',function(chatFrame,event)
            if event=='UPDATE_CHAT_WINDOWS' then ApplyChatFont(chatFrame) end
        end)
    end
    if type(FCF_SetChatWindowFontSize)=='function' then
        hooksecurefunc('FCF_SetChatWindowFontSize',function(_,chatFrame)
            chatFrame=chatFrame or (FCF_GetCurrentChatFrame and FCF_GetCurrentChatFrame())
            ApplyChatFont(chatFrame)
            if chatFrame==DEFAULT_CHAT_FRAME then ApplyChatFont(GMChatFrame) end
        end)
    end
    for _,name in ipairs({'FCF_OpenNewWindow','FCF_OpenTemporaryWindow'}) do
        if type(_G[name])=='function' then
            hooksecurefunc(name,ApplyChatFonts)
        end
    end
end
local function AuraFonts()
    if not WeakAurasSaved or not WeakAuras then return true end
    if WeakAuras.IsLoginFinished and not WeakAuras.IsLoginFinished()then return false end
    local function update(t)
        local changed=false
        for key,value in pairs(t) do
            if type(value)=='table' then changed=update(value) or changed
            elseif (key=='font' or key=='textFont') and type(value)=='string' and value~=NAME then
                t[key]=NAME; changed=true
            end
        end
        return changed
    end
    for _,data in pairs(WeakAurasSaved.displays or {}) do
        if update(data) and WeakAuras.Add then
            local ok,err=pcall(WeakAuras.Add,data,true)
            if not ok then print('Iosevka: aura refresh deferred: '..tostring(err)) end
        end
    end
    return true
end
local loggedIn=false
local frame=CreateFrame('Frame')
frame:RegisterEvent('PLAYER_LOGIN')
frame:RegisterEvent('PLAYER_ENTERING_WORLD')
frame:RegisterEvent('ADDON_LOADED')
frame:SetScript('OnEvent',function(_,event,addon)
    if event=='PLAYER_ENTERING_WORLD' then
        ApplyChatFonts()
        return
    end
    Register()
    if event=='PLAYER_LOGIN' then
        loggedIn=true
        HookChatFonts()
        StandardFonts()
        ApplyChatFonts()
        if AuraFonts()==false then
            local elapsed=0
            frame:SetScript('OnUpdate',function(self,dt)
                elapsed=elapsed+dt;if elapsed<.25 then return end;elapsed=0
                if AuraFonts()then self:SetScript('OnUpdate',nil)end
            end)
        end
    elseif loggedIn then
        StandardFonts()
        ApplyChatFonts()
    elseif addon=='EpochModsStormscion' then
        ApplyChatFonts()
    end
end)
Register()

end)()

-- Use installed providers when available. On stock Wrath, estimate observed
-- healing and share targeted cast estimates with Storm UI group members.
do
local E=EpochModsStormscion
local B={ALL_HEALS=23,HOT_HEALS=4}
E.HealPredictionBackend=B
local events={
 'HealComm_HealStarted','HealComm_HealStopped','HealComm_HealDelayed',
 'HealComm_HealUpdated','HealComm_ModifierChanged','HealComm_GUIDDisappeared',
}
local rosterEvents={
 'PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','UNIT_TARGET',
 'RAID_ROSTER_UPDATE','PARTY_MEMBERS_CHANGED','UNIT_PET','UPDATE_MOUSEOVER_UNIT',
}
local localEvents={
 'UNIT_SPELLCAST_SENT','UNIT_SPELLCAST_START','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_STOP',
 'UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_FAILED','UNIT_SPELLCAST_INTERRUPTED',
 'COMBAT_LOG_EVENT_UNFILTERED','UNIT_AURA',
}
local listeners,units,names={},{},{}
local groupTargets,groupCasters,groupNames={},{},{}
local directSamples,hotSamples,hotTargets,peerCasts,peerTargets,peerHistory={},{},{},{},{},{}
local sampleCounts,watchers={},0
local frame,mode,external,cast,sent,channel,transport,spellTooltip
local prefix='StormUIHeal1'
local castSequence=0
local localUnits={'target','targettarget','focus','focustarget','mouseover'}
local function wipeTable(values)for key in pairs(values)do values[key]=nil end end
local function nonnegative(value)
 return type(value)=='number'and value==value and value>0 and value<math.huge and value or 0
end
local function canAssist(unit)
 if not UnitCanAssist then return true end
 local friendly=UnitCanAssist('player',unit)
 return friendly==true or friendly==1
end
local function nameset(index,name,guid)
 local known=index[name]
 if known==nil then index[name]=guid elseif known~=guid then index[name]=false end
end
local function remember(unit,group,caster)
 local guid=UnitGUID(unit)
 if not guid then return end
 units[guid]=units[guid]or unit
 if group then groupTargets[guid]=true end
 if caster then groupCasters[guid]=true end
 if not UnitName then return end
 local name,realm=UnitName(unit)
 if name and name~=''then
  local short=name:lower()
  local full=realm and realm~=''and (name..'-'..realm:gsub('%s','')):lower()
  nameset(names,short,guid)
  if full then nameset(names,full,guid)end
  if caster then
   nameset(groupNames,short,guid)
   if not full and GetRealmName then
    local current=GetRealmName()
    if current and current~=''then full=(name..'-'..current:gsub('%s','')):lower()end
   end
   if full then nameset(groupNames,full,guid)end
  end
 end
end
local function roster()
 wipeTable(units);wipeTable(names)
 wipeTable(groupTargets);wipeTable(groupCasters);wipeTable(groupNames)
 remember('player',true,true);remember('pet',true)
 for _,unit in ipairs(localUnits)do remember(unit)end
 local raid=math.min(40,GetNumRaidMembers and GetNumRaidMembers()or 0)
 local party=math.min(4,GetNumPartyMembers and GetNumPartyMembers()or 0)
 local unitPrefix=raid>0 and 'raid'or 'party'
 channel=raid>0 and 'RAID'or party>0 and 'PARTY'or nil
 for index=1,raid>0 and raid or party do
  remember(unitPrefix..index,true,true)
  remember(unitPrefix..'pet'..index,true)
 end
end
local function unitFor(guid)
 if not guid then return end
 local unit=units[guid]
 if not unit or UnitGUID(unit)~=guid then roster();unit=units[guid]end
 return unit
end
local function notify(event,...)
 local set=listeners[event]
 if not set then return end
 for owner,fn in pairs(set)do fn(owner,event,...)end
end
local function updateGuid(guid)
 if guid then notify('HealComm_ModifierChanged',guid)end
end
local function notifyCast(event,record,caster)
 if record then notify(event,caster or UnitGUID('player'),record.id or 0,1,record.ends,record.guid)end
end
local function removePeer(caster)
 local previous=peerCasts[caster]
 if not previous then return end
 peerCasts[caster]=nil
 local targets=peerTargets[previous.guid]
 targets[caster]=nil
 if not next(targets)then peerTargets[previous.guid]=nil end
 return previous
end
local function sendCast(record,stop)
 if not transport or not record or not record.sequence or not channel then return end
 local message
 if stop then message='0:'..record.sequence
 elseif groupTargets[record.guid]and record.amount<=1000000 then
  local milliseconds=math.floor((record.ends-GetTime())*1000+.5)
  if milliseconds<1 or milliseconds>15000 then return end
  message=('1:%d:%s:%d:%d:%d'):format(record.sequence,record.guid,record.id or 0,record.amount,milliseconds)
 else return end
 pcall(transport,prefix,message,channel)
end
local function clearCast()
 local previous=cast
 cast=nil;sent=nil
 sendCast(previous,true)
 notifyCast('HealComm_HealStopped',previous)
end
local function key(name,rank)return name and name..'\1'..(rank or '')end
-- Use the client spellbook for the cast's exact rank and its server's numbers.
-- Only read direct-heal descriptions, so a periodic amount cannot seed a cast.
local directHealFamilies={5185,8936,50464,2050,2054,2060,2061,635,19750,331,8004}
B.DirectHealFamilies=directHealFamilies
local function tooltipHealAmount(text)
 local roll=text and (text:match('Heals a friendly target for (.+)')or text:match('Heal your target for (.+)')
  or text:match('heals a single target for (.+)'))
 if not roll then return end
 local minimum,rest=roll:match('^([%d,]+)%s*(.*)')
 if not minimum then return end
 local maximum=rest:match('^to%s+([%d,]+)')or rest:match('^%-%s*([%d,]+)')or rest:match('^–%s*([%d,]+)')
 minimum=tonumber((minimum:gsub(',','')))
 if not minimum or minimum<=0 then return end
 maximum=maximum and tonumber((maximum:gsub(',','')))or minimum
 return math.floor((minimum+math.max(minimum,maximum))/2+.5)
end
local function estimateDirect(name,rank,id)
 local supported
 for _,familyID in ipairs(directHealFamilies)do
  if GetSpellInfo(familyID)==name then supported=true;break end
 end
 if not supported then return end
 local rules=E.SpellRules
 local known=rules and rules.Spellbook()[name]
 local slot=known and known.ranks[rank or '']
 if not slot and not id then return end
 spellTooltip=spellTooltip or CreateFrame('GameTooltip','StormUIHealingSpellTooltip',UIParent,'GameTooltipTemplate')
 local tip=spellTooltip
 local book=BOOKTYPE_SPELL or 'spell'
 tip:SetOwner(UIParent,'ANCHOR_NONE');tip:ClearLines()
 local ok
 if slot and tip.SetSpell then
  ok=pcall(tip.SetSpell,tip,slot,book)
  if not id and GetSpellLink then
   local link=GetSpellLink(slot,book)
   id=link and tonumber(link:match('spell:(%d+)'))
  end
 end
 if not ok and id and tip.SetHyperlink then
  tip:ClearLines()
  ok=pcall(tip.SetHyperlink,tip,'spell:'..id)
 end
 local amount
 if ok then
  for line=2,tip:NumLines()do
   local region=_G['StormUIHealingSpellTooltipTextLeft'..line]
   amount=tooltipHealAmount(region and region:GetText())
   if amount then break end
  end
 end
 tip:Hide()
 return amount,id
end
local function sample(values,index,value)
 if values[index]==nil then
  local count=sampleCounts[values]or 0
  if count>=256 then local old=next(values);values[old]=nil
  else sampleCounts[values]=count+1 end
 end
 values[index]=value
end
local function auraEnd(unit,record,now)
 if not UnitBuff then return end
 for index=1,40 do
  local name,_,_,_,_,_,expires,caster,_,_,id=UnitBuff(unit,index)
  if not name then return end
  if (id==record.id or name==record.name)and caster and UnitGUID(caster)==record.caster then
   if type(expires)=='number'and expires>now then return expires end
   return
  end
 end
end
local function nextHot(record,now)
 local first,interval=record.nextTick,record.interval
 if not first or not interval or not record.expires then return end
 if first<=now then first=first+(math.floor((now-first)/interval)+1)*interval end
 if first<=record.expires+.05 then return first end
end
local function hotRecord(guid,caster,id,name,now)
 local target=hotTargets[guid]
 local index=caster..':'..id
 local record=target and target[index]
 if record and record.expires and record.expires>now then return record,index end
 local unit=units[guid]
 if not unit or UnitGUID(unit)~=guid then return nil,index end
 record={caster=caster,id=id,name=name}
 record.expires=auraEnd(unit,record,now)
 if not record.expires then return nil,index end
 if not target then target={};hotTargets[guid]=target end
 for otherIndex,other in pairs(target)do
  if otherIndex~=index and other.caster==caster and name and other.name==name then target[otherIndex]=nil end
 end
 target[index]=record
 return record,index
end
local function rememberPeriodic(guid,caster,id,name,amount,critical,now)
 if not guid or not caster or not groupCasters[caster]or type(id)~='number'then return end
 local record,index=hotRecord(guid,caster,id,name,now)
 if not record then return end
 local previous=hotSamples[index]
 local interval=record.lastTick and now-record.lastTick
 if not interval or interval<.4 or interval>12 then interval=previous and previous.interval end
 local tick=not critical and amount>0 and amount or record.amount or previous and previous.amount
 record.lastTick,record.amount,record.interval=now,tick,interval
 record.nextTick=interval and now+interval
 if interval and tick then sample(hotSamples,index,{interval=interval,amount=tick})end
 updateGuid(guid)
end
local function onAuraLog(event,guid,caster,id,name,now)
 if not guid or not caster or not groupCasters[caster]or type(id)~='number'then return end
 local target=hotTargets[guid]
 local index=caster..':'..id
 if event=='SPELL_AURA_REMOVED'then
  if not target or not target[index]then return end
  target[index]=nil
  if not next(target)then hotTargets[guid]=nil end
 else
  local learned=hotSamples[index]
  if not learned then return end
  if target then
   target[index]=nil
   if not next(target)then hotTargets[guid]=nil end
  end
  local record=hotRecord(guid,caster,id,name,now)
  if not record and units[guid]then
   -- The combat log can report the application before UnitBuff reflects it.
   target=hotTargets[guid]or {};hotTargets[guid]=target
   record={caster=caster,id=id,name=name,awaitAura=now+.5}
   target[index]=record
  end
  if record then
   record.amount,record.interval=learned.amount,learned.interval
   record.nextTick=now+learned.interval
  end
 end
 updateGuid(guid)
end
local function rememberHeal(...)
 local event=select(2,...)
 if event~='SPELL_HEAL'and event~='SPELL_PERIODIC_HEAL'
  and event~='SPELL_AURA_APPLIED'and event~='SPELL_AURA_REFRESH'and event~='SPELL_AURA_REMOVED'then return end
 local sourceIndex,destIndex,spellIndex=3,6,9
 if type(select(3,...))=='boolean'then
  sourceIndex=4
  if type(select(7,...))=='string'then destIndex,spellIndex=7,10
  else destIndex,spellIndex=8,12 end
 end
 local caster,guid=select(sourceIndex,...),select(destIndex,...)
 local id,name=select(spellIndex,...)
 if event~='SPELL_HEAL'and event~='SPELL_PERIODIC_HEAL'then
  return onAuraLog(event,guid,caster,id,name,GetTime())
 end
 local amount,_,_,critical=select(spellIndex+3,...)
 local landed=nonnegative(amount)
 if event=='SPELL_PERIODIC_HEAL'then
  return rememberPeriodic(guid,caster,id,name,landed,critical==true or critical==1,GetTime())
 end
 if not caster or caster~=UnitGUID('player')then return end
 if type(id)~='number'then return end
 local localized,rank=GetSpellInfo(id)
 local sampleKey=key(localized or name,rank)
 if not sampleKey then return end
 if landed>0 and critical~=true and critical~=1 then sample(directSamples,sampleKey,landed)end
 -- A landed heal should not remain a forecast if the success event is late.
 if cast and cast.key==sampleKey and cast.guid==guid then
  local pending=sent and sent.name~=cast.name and sent
  clearCast()
  sent=pending or nil
 end
end
local handlers={}
local function casting(unit,spellID)
 local name,rank,_,_,start,finish,_,_,modernID=UnitCastingInfo(unit)
 if type(finish)~='number'and type(start)=='number'then
  finish=start
  spellID=modernID or spellID
  if type(spellID)=='number'then
   local _,spellRank=GetSpellInfo(spellID)
   rank=spellRank
  else rank=nil end
 end
 return name,rank,finish,spellID
end
function handlers.UNIT_SPELLCAST_SENT(unit,name,rank,target)
 if unit~='player'then return end
 if type(target)=='number'then
  local spellName,spellRank=GetSpellInfo(target)
  name,rank,target=spellName,spellRank,name
 end
 if type(name)~='string'then return end
 roster()
 local guid=type(target)=='string'and names[target:lower()]
 if not target or target==''then
  local player,current=UnitGUID('player'),UnitGUID('target')
  local autoSelf=GetCVar and GetCVar('autoSelfCast')=='1'
  if current==player or autoSelf and (not current or not canAssist('target'))then
   guid=player
  end
 end
 local token=guid and unitFor(guid)
 if token and not canAssist(token)then guid=nil end
 if guid then sent={name=name,rank=rank,guid=guid,at=GetTime()}else sent=nil end
end
function handlers.UNIT_SPELLCAST_START(unit,_,rank,_,id)
 if unit~='player'or not UnitCastingInfo or not sent or GetTime()-sent.at>2 then return end
 if not id and type(rank)=='number'then id=rank end
 local name,castRank,finish,spellID=casting(unit,id)
 if name~=sent.name or type(finish)~='number'or finish/1000<=GetTime()then return end
 castRank=castRank and castRank~=''and castRank or sent.rank
 if type(spellID)=='number'then
  local spellName,spellRank=GetSpellInfo(spellID)
  if spellName~=name or (spellRank or '')~=(castRank or '')then spellID=nil end
 else spellID=nil end
 local sampleKey=key(name,castRank)
 local amount=sampleKey and directSamples[sampleKey]
 if not amount then amount,spellID=estimateDirect(name,castRank,spellID)end
 if not amount then return end
 local target=sent.guid
 if cast then clearCast()else sent=nil end
 castSequence=castSequence%2147483647+1
 cast={guid=target,key=sampleKey,name=name,id=spellID,ends=finish/1000,amount=amount,sequence=castSequence}
 sendCast(cast)
 notifyCast('HealComm_HealStarted',cast)
end
function handlers.UNIT_SPELLCAST_DELAYED(unit)
 if unit~='player'or not cast then return end
 local name,_,finish=casting(unit,cast.id)
 if name==cast.name and type(finish)=='number'then
  cast.ends=finish/1000
  sendCast(cast)
  notifyCast('HealComm_HealDelayed',cast)
 end
end
local function stop(unit,name,rank,_,id)
 if unit~='player'then return end
 if type(rank)=='number'then name=GetSpellInfo(rank);id=rank end
 if cast and (not name or name==cast.name or cast.id and cast.id==id)then
  local pending=sent and sent.name~=cast.name and sent
  clearCast()
  sent=pending or nil
 elseif not cast and sent and (not name or name==sent.name)then sent=nil end
end
for _,event in ipairs({'UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_FAILED'})do handlers[event]=stop end
handlers.COMBAT_LOG_EVENT_UNFILTERED=function(...)
 if select('#',...)==0 and CombatLogGetCurrentEventInfo then return rememberHeal(CombatLogGetCurrentEventInfo())end
 return rememberHeal(...)
end
function handlers.UNIT_AURA(unit)
 if not unit or not next(hotTargets)then return end
 local guid=UnitGUID(unit)
 local target=guid and hotTargets[guid]
 if not target then return end
 local now,changed=GetTime(),false
 for index,record in pairs(target)do
  local expires=auraEnd(unit,record,now)
  if expires then
   if record.expires~=expires then record.expires=expires;record.awaitAura=nil;changed=true end
  elseif not record.awaitAura or record.awaitAura<=now then target[index]=nil;changed=true end
 end
 if not next(target)then hotTargets[guid]=nil end
 if changed then updateGuid(guid)end
end
function handlers.CHAT_MSG_ADDON(tag,message,distribution,sender)
 if tag~=prefix or not channel or distribution~=channel
  or type(message)~='string'or #message>120 or type(sender)~='string'then return end
 local caster=groupNames[sender:lower()]
 if not caster or caster==UnitGUID('player')then return end
 local now=GetTime()
 local last=peerHistory[caster]
 if last and (last.channel~=channel or now-last.at>15)then last=nil end
 local stopped=tonumber(message:match('^0:(%d+)$'))
 if stopped then
  if stopped<1 or stopped>2147483647 or last and stopped<last.sequence then return end
  peerHistory[caster]={sequence=stopped,channel=channel,at=now,stopped=true}
  local previous=peerCasts[caster]
  if previous and previous.sequence<=stopped then
   removePeer(caster)
   notifyCast('HealComm_HealStopped',previous,caster)
  end
  return
 end
 local sequence,guid,id,amount,milliseconds=message:match('^1:(%d+):([%w%-]+):(%d+):(%d+):(%d+)$')
 if not sequence or not groupTargets[guid]then return end
 sequence,id,amount,milliseconds=tonumber(sequence),tonumber(id),tonumber(amount),tonumber(milliseconds)
 if sequence<1 or sequence>2147483647 or id>4294967295 or amount<1 or amount>1000000
  or milliseconds<1 or milliseconds>15000 then return end
 if last and (sequence<last.sequence or sequence==last.sequence and last.stopped)then return end
 local record={guid=guid,id=id,amount=amount,ends=now+milliseconds/1000,sequence=sequence,channel=distribution}
 local previous=removePeer(caster)
 local targets=peerTargets[guid]
 if not targets then targets={};peerTargets[guid]=targets end
 targets[caster]=record
 peerCasts[caster]=record
 peerHistory[caster]={sequence=sequence,channel=channel,at=now}
 if previous and previous.guid~=guid then notifyCast('HealComm_HealStopped',previous,caster)end
 notifyCast(previous and previous.sequence==sequence and 'HealComm_HealDelayed'or 'HealComm_HealStarted',record,caster)
end
handlers.UNIT_HEAL_PREDICTION=function(unit)
 if unit then remember(unit);updateGuid(UnitGUID(unit))end
end
local function relay(_,event,...)notify(event,...)end
local function availableLibrary()
 local source=LibStub and LibStub:GetLibrary('LibHealComm-4.0',true)
 if source and type(source.GetHealAmount)=='function'and type(source.ALL_HEALS)=='number'and type(source.HOT_HEALS)=='number'then return source end
end
local function changeBackend()
 local source=availableLibrary()
 local nextMode=source and 'external' or UnitGetIncomingHeals and 'native' or 'observed'
 if mode==nextMode and external==source then return false end
 if external and external.UnregisterAllCallbacks then external.UnregisterAllCallbacks(B)end
 external,mode=source,nextMode
 clearCast()
 transport=nil
 wipeTable(peerCasts);wipeTable(peerTargets);wipeTable(peerHistory);wipeTable(hotTargets)
 for _,event in ipairs(localEvents)do frame:UnregisterEvent(event)end
 frame:UnregisterEvent('CHAT_MSG_ADDON')
 frame:UnregisterEvent('UNIT_HEAL_PREDICTION')
 if external and external.RegisterCallback then
  for _,event in ipairs(events)do external.RegisterCallback(B,event,relay)end
 elseif nextMode=='native'then
  -- Some extended clients implement the query before the event.
  pcall(frame.RegisterEvent,frame,'UNIT_HEAL_PREDICTION')
 else
  for _,event in ipairs(localEvents)do frame:RegisterEvent(event)end
  local send=SendAddonMessage or C_ChatInfo and C_ChatInfo.SendAddonMessage
  local register=RegisterAddonMessagePrefix or C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
  local registered=true
  if register then
   local ok,result=pcall(register,prefix)
   registered=ok and result~=false and result~=0
  end
  if send and registered then
   transport=send
   frame:RegisterEvent('CHAT_MSG_ADDON')
  end
 end
 return true
end
local function invalidate()
 roster()
 local now=GetTime()
 for caster,record in pairs(peerCasts)do
  if not groupCasters[caster]or not groupTargets[record.guid]or record.channel~=channel or record.ends<=now then
   removePeer(caster);updateGuid(record.guid)
  end
 end
 for caster,last in pairs(peerHistory)do
  if not groupCasters[caster]or last.channel~=channel or now-last.at>15 then peerHistory[caster]=nil end
 end
 for guid,target in pairs(hotTargets)do
  if not units[guid]then hotTargets[guid]=nil;updateGuid(guid)
  else
   for index,record in pairs(target)do
    if not groupCasters[record.caster]or (record.expires or record.awaitAura or 0)<=now then target[index]=nil end
   end
   if not next(target)then hotTargets[guid]=nil end
  end
 end
 for guid in pairs(units)do updateGuid(guid)end
end
local function onEvent(_,event,...)
 local handler=handlers[event]
 if handler then return handler(...)end
 if event=='ADDON_LOADED'then if changeBackend()then invalidate()end
 elseif event~='UNIT_TARGET'or (... )=='target'or (... )=='focus'then invalidate()end
end
function B.RegisterCallback(owner,event,fn)
 local set=listeners[event]
 if not set then set={};listeners[event]=set end
 if not set[owner]then watchers=watchers+1 end
 set[owner]=fn
 if not frame then
  frame=CreateFrame('Frame')
  frame:SetScript('OnEvent',onEvent)
 end
 if not mode then
  for _,name in ipairs(rosterEvents)do frame:RegisterEvent(name)end
  frame:RegisterEvent('ADDON_LOADED')
  roster();changeBackend()
 end
end
function B.UnregisterCallback(owner,event)
 local set=listeners[event]
 if not set or not set[owner]then return end
 set[owner]=nil;watchers=watchers-1
 if watchers~=0 then return end
 frame:UnregisterAllEvents()
 if external and external.UnregisterAllCallbacks then external.UnregisterAllCallbacks(B)end
 sendCast(cast,true)
 cast,sent,external,mode,transport=nil,nil,nil,nil,nil
 wipeTable(peerCasts);wipeTable(peerTargets);wipeTable(peerHistory);wipeTable(hotTargets)
end
function B.UnregisterAllCallbacks(owner)
 for event in pairs(listeners)do B.UnregisterCallback(owner,event)end
end
function B.GetLibrary()return B end
local function observed(guid,filter,horizon)
 if not guid then return 0 end
 local now=GetTime()
 local amount,earliest=0,nil
 if filter~=B.HOT_HEALS then
  if cast and cast.guid==guid and cast.ends>now then
   if not horizon or cast.ends<=horizon then amount=cast.amount end
   earliest=cast.ends
  end
  local peers=peerTargets[guid]
  if peers then
   for _,record in pairs(peers)do
    if record.ends>now then
     if not horizon or record.ends<=horizon then amount=amount+record.amount end
     earliest=not earliest and record.ends or math.min(earliest,record.ends)
    end
   end
  end
 end
 if filter~=B.ALL_HEALS-B.HOT_HEALS then
  local target=hotTargets[guid]
  if target then
   for _,record in pairs(target)do
    local first=record.amount and nextHot(record,now)
    if first then
     local last=horizon and math.min(horizon,record.expires)or record.expires
     if first<=last+.05 then
      amount=amount+(math.floor((last-first+.05)/record.interval)+1)*record.amount
     end
     earliest=not earliest and first or math.min(earliest,first)
    end
   end
  end
 end
 return amount,earliest
end
function B:GetHealAmount(guid,filter,horizon)
 local source=external or not mode and availableLibrary()
 if source then
  local theirFilter=filter==self.HOT_HEALS and source.HOT_HEALS
   or filter==self.ALL_HEALS-self.HOT_HEALS and source.ALL_HEALS-source.HOT_HEALS or source.ALL_HEALS
  return nonnegative(source:GetHealAmount(guid,theirFilter,horizon))
 end
 if UnitGetIncomingHeals then
  if filter==self.HOT_HEALS then return 0 end
  local unit=unitFor(guid)
  return unit and nonnegative(UnitGetIncomingHeals(unit))or 0
 end
 local amount=observed(guid,filter,horizon)
 return amount
end
function B:GetHealModifier(guid)
 local source=external or not mode and availableLibrary()
 if source and source.GetHealModifier then return source:GetHealModifier(guid)or 1 end
 return 1
end
function B:GetNextHealAmount(guid,filter)
 local source=external or not mode and availableLibrary()
 if source and source.GetNextHealAmount then return source:GetNextHealAmount(guid,filter)end
 if not source and not UnitGetIncomingHeals then
  local _,first=observed(guid,filter)
  return first
 end
end
end

-- Runtime geometry for the current Grid2 profile. Never rewrite user sizes.
do
local E=EpochModsStormscion
local M={};E.GridFrameStyle=M
local function active()
 return Grid2 and Grid2.db and Grid2.db.profile.__stormscionPriestCompact
end
local function pet(frame)return E.GridPets and E.GridPets.IsPet and E.GridPets.IsPet(frame)end
local function dimensions(frame)
 local container=frame.container
 return math.max(1,container:GetWidth()),math.max(1,container:GetHeight())
end
local function backgroundBehindHealth(indicator,frame)
 local bar=frame['health-bar'];if not bar then return end
 -- This Grid2 version gives each multibar texture a higher-level child
 -- frame. Its opaque "background" therefore covers the HP foreground;
 -- a low sublayer cannot cross frame levels. Put it on the bar itself.
 for index,setup in ipairs(indicator.bars or{})do
  if setup.background or setup.sublayer==-1 then
   local texture=bar.myTextures and bar.myTextures[index+1]
   if texture then
    if texture:GetParent()~=bar then texture:SetParent(bar)end
    texture:SetDrawLayer('BACKGROUND',-1)
    if setup.background then texture:ClearAllPoints();texture:SetAllPoints(bar)end
   end
  end
 end
end
local function fitBars(frame)
 local health=frame['health-bar'];if not health then return end
 local w,h=dimensions(frame)
 local indicators=Grid2.indicators
 local hp=indicators['health-bar'];local power=indicators['power-bar']
 local powerHeight=not pet(frame)and power and math.min(h-1,math.max(0,power.dbx.height or h))or 0
 local hw,hh=math.min(w,hp.dbx.width or w),math.max(1,math.min(h-powerHeight,hp.dbx.height or h))
 if health:GetWidth()~=hw or health:GetHeight()~=hh then health:SetSize(hw,hh)end
 local bar=frame['power-bar']
 if bar and power and not pet(frame)then
  local pw,ph=math.min(w,power.dbx.width or w),math.max(1,powerHeight)
  if bar:GetWidth()~=pw or bar:GetHeight()~=ph then bar:SetSize(pw,ph)end
 end
end
local function outline(indicator,frame)
 local f=frame[indicator.name];if not f or not f.pieces then return end
 local n=math.max(.5,math.min(3,frame:GetWidth()/4,frame:GetHeight()/4))
 if indicator.name=='priest-aggro-border'then n=math.min(n*2,math.max(.5,(frame:GetHeight()-1)/2),math.max(.5,(frame:GetWidth()-1)/2))end
 f.epochEdgeThickness=n
 f:ClearAllPoints();f:SetPoint('TOPLEFT',frame,'TOPLEFT',0,0);f:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',0,0)
 for edge,t in pairs(f.pieces)do
  t:ClearAllPoints()
  if #edge>6 then t:SetSize(n,n);t:SetPoint(edge,f,edge)
  elseif edge=='TOP'or edge=='BOTTOM'then
   t:SetHeight(n);t:SetPoint(edge..'LEFT',f,edge..'LEFT',n,0);t:SetPoint(edge..'RIGHT',f,edge..'RIGHT',-n,0)
  else
   t:SetWidth(n);t:SetPoint('TOP'..edge,f,'TOP'..edge,0,-n);t:SetPoint('BOTTOM'..edge,f,'BOTTOM'..edge,0,n)
  end
 end
end
local auraKeys={['priest-long-buffs']=true,['priest-fear-ward']=true,['priest-weakened-soul-top']=true,['debuffs-icons']=true}
function M.AfterLayout(indicator,frame)
 if not active()or not frame.container then return end
 local name=indicator.name
 if name=='health-bar'or name=='power-bar'then
  if name=='health-bar'then backgroundBehindHealth(indicator,frame)end
  fitBars(frame)
  if name=='health-bar'and frame.unit then
   -- Native multibar Layout resets its value; the options height setter only
   -- calls Layout, so repaint immediately rather than waiting for damage.
   indicator:Update(frame,frame.unit)
   local color=Grid2.indicators['health-bar-color'];if color then color:Update(frame,frame.unit)end
  end
  return
 end
 if name=='priest-target-outline'or name=='priest-aggro-border'then outline(indicator,frame);return end
 if pet(frame)then return end
 if not auraKeys[name]and name~='priest-ready-check'and name~='priest-resurrection'and name~='text-center'and name~='priest-name'then return end
 local health=frame['health-bar'];if not health then return end
 fitBars(frame)
 local w,h=health:GetWidth(),health:GetHeight()
 if auraKeys[name]then
  local f=frame[name];if not f then return end
  local heightBudget=math.max(1,(h-2)/2)
  local widthBudget=math.max(1,w-2)
  local x=indicator.dbx.location and indicator.dbx.location.x or 0
  widthBudget=math.max(1,widthBudget-math.abs(x))
  f:SetScale(math.min(1,widthBudget/math.max(1,f:GetWidth()),heightBudget/math.max(1,f:GetHeight())))
 elseif name=='priest-ready-check'or name=='priest-resurrection'then
  local f=frame[name];if not f then return end
  local half=f:GetWidth()/2;local loc=indicator.dbx.location or{}
  local x=math.max(-math.max(0,w/2-half-1),math.min(math.max(0,w/2-half-1),loc.x or 0))
  f:SetScale(math.min(1,math.max(1,h-2)/math.max(1,f:GetHeight())))
  f:ClearAllPoints();f:SetPoint('CENTER',health,'CENTER',x,0)
 elseif name=='text-center'or name=='priest-name'then
  local f=frame[name];local text=f and f.Text;if not text then return end
  text:SetWidth(math.max(1,w-4))
  if name=='text-center'then
   local loc=indicator.dbx.location or{};local room=math.max(0,(h-(indicator.dbx.fontSize or 9)-2)/2)
   text:ClearAllPoints();text:SetPoint('CENTER',health,'CENTER',0,math.max(-room,math.min(room,loc.y or 0)))
  end
 end
 if frame.unit then indicator:Update(frame,frame.unit)end
end
function M.Refresh()
 if not active()or not Grid2Frame then return end
 for _,frame in pairs(Grid2Frame.registeredFrames)do
  for _,indicator in pairs(Grid2.indicators)do M.AfterLayout(indicator,frame)end
 end
end
end

-- One center readout: Ghost/Dead icons replace the native health text.
do
local E=EpochModsStormscion
local M={};E.GridReadout=M
local G
local states=setmetatable({},{__mode='k'})
local function active()
 return G and G.db and G.db.profile.__stormscionPriestCompact
end
local function pet(frame,unit)
 if E.GridPets and E.GridPets.IsPet(frame,unit)then return true end
 return type(unit)=='string'and (unit=='pet'or unit:match('^partypet%d+$')or unit:match('^raidpet%d+$'))
end
local function wrap(indicator)
 if not indicator or indicator.name~='text-center'then return end
 local state=states[indicator]or{};states[indicator]=state
 if indicator.OnUpdate and indicator.OnUpdate~=state.update then
  local native=indicator.OnUpdate
  state.update=function(self,frame,unit,...)
   native(self,frame,unit,...)
   local holder=frame[self.name];local text=holder and holder.Text
   if not text then return end
   local offline=unit and UnitIsConnected and not UnitIsConnected(unit)
   if not active()or not unit or pet(frame,unit)or(not offline and not UnitIsDeadOrGhost(unit))then
    if holder.epochStateCentered then
     if holder.epochStatePoint then text:ClearAllPoints();text:SetPoint(holder.epochStatePoint,holder.epochStateRelative,holder.epochStateRP,holder.epochStateX,holder.epochStateY)end
     holder.epochStateCentered=nil
    end
    return
   end
   local health=frame['health-bar']or frame
   local size=math.max(1,math.min(16,health:GetHeight()-2,health:GetWidth()-2))
   local path=offline and [[Interface\CharacterFrame\Disconnect-Icon]]or(UnitIsGhost(unit)and [[Interface\CharacterFrame\TemporaryPortrait-Ghost]]or [[Interface\TargetingFrame\UI-TargetingFrame-Skull]])
   -- Set after the native updater, bypassing its character-count truncation
   -- of texture markup. This replaces the same string, never adds a label.
   if not holder.epochStateCentered then
    if text.GetPoint then holder.epochStatePoint,holder.epochStateRelative,holder.epochStateRP,holder.epochStateX,holder.epochStateY=text:GetPoint()end
    text:ClearAllPoints();text:SetPoint('CENTER',health,'CENTER',0,0);holder.epochStateCentered=true
   end
   text:SetText('|T'..path..':'..size..':'..size..':0:0|t');text:Show()
  end
  indicator.OnUpdate=state.update
 end
 if indicator.UpdateDB and indicator.UpdateDB~=state.db then
  local native=indicator.UpdateDB
  state.db=function(self,...)native(self,...);wrap(self)end
  indicator.UpdateDB=state.db
 end
end
function M.Refresh(unit)
 if not active()then return end
 local indicator=G.indicators and G.indicators['text-center']
 if not indicator then return end
 for _,frame in pairs(Grid2Frame and Grid2Frame.registeredFrames or{})do
  if frame.unit and frame['text-center']and frame['text-center'].Text and (not unit or frame.unit==unit)and not pet(frame,frame.unit)then indicator:Update(frame,frame.unit)end
 end
end
function M.Apply()
 G=Grid2
 if not G or not G.RegisterIndicator then return end
 if not M.initialized then
  M.initialized=true
  local register=G.RegisterIndicator
  G.RegisterIndicator=function(self,indicator,...)
   local result=register(self,indicator,...);wrap(indicator);return result
  end
  local load=G.LoadConfig
  if load then G.LoadConfig=function(self,...)
   local result=load(self,...);M.Apply();return result
  end end
 end
 wrap(G.indicators and G.indicators['text-center']);M.Refresh()
end
local driver=CreateFrame('Frame');M.driver=driver
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','UNIT_FLAGS','UNIT_CONNECTION','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='UNIT_FLAGS'or event=='UNIT_CONNECTION'then M.Refresh(unit)else M.Apply()end
end)
M.Apply()
end

-- Extend actual Grid2 headers/indicators; never replace its secure unit frames.
do
local E=EpochModsStormscion
local M={scale=.5};E.GridPets=M
local G,L
local layoutName='Priest Party - Epoch'
local petKinds={'partypet','raidpet'}
local headerScales=setmetatable({},{__mode='k'})
local function active()
 return G and G.db and G.db.profile.__stormscionPriestCompact
end
local function petHeader(header)
 for _,kind in ipairs(petKinds)do
  for _,h in ipairs(L.groups and L.groups[kind]or{})do if header==h then return true end end
 end
 return false
end
local function isPet(frame,unit)
 if not active()then return false end
 unit=unit or frame.unit
 if type(unit)=='string'then
  if unit=='pet'or unit:match('^partypet%d+$')or unit:match('^raidpet%d+$')then return true end
  if not unit:find('pet',1,true)then return false end
 end
 return frame.GetParent and petHeader(frame:GetParent())or false
end
M.IsPet=isPet
local allowed={['health-bar']=true,['health-bar-color']=true,alpha=true}
local function hideIndicator(indicator,frame)
 local visual=frame[indicator.name]
 if (type(visual)=='table'or type(visual)=='userdata')and visual.Hide then visual:Hide();if visual.bg then visual.bg:Hide()end end
 if indicator.name=='priest-renew-strip'and visual and visual.SetScript then visual:SetScript('OnUpdate',nil)end
 if indicator.name=='border'then
  local c=Grid2Frame.db.profile.frameBorderColor
  frame:SetBackdropBorderColor(c.r,c.g,c.b,c.a)
 end
end
local function healthOnly(indicator,frame,unit)
 local bar=frame['health-bar'];if not bar then return end
 unit=unit or frame.unit
 local maximum=unit and UnitHealthMax(unit)or 0
 local value=maximum>0 and math.max(0,math.min(1,UnitHealth(unit)/maximum))or 0
 local values=bar.myValues
 if values then
  for index in pairs(values)do if type(index)=='number'then values[index]=0 end end
  values[1]=value;bar.myMaxIndex=1
 end
 bar:SetValue(value)
 for index=2,#(bar.myTextures or{})do
  local setup=indicator.bars and indicator.bars[index-1]
  if not(setup and setup.background)then bar.myTextures[index]:Hide()end
 end
 if frame.SetHighlightTexture then frame:SetHighlightTexture(nil)end
end
local indicatorStates=setmetatable({},{__mode='k'})
local function wrapIndicator(indicator)
 if not indicator or indicator.name=='health-bar-color'then return end
 local state=indicatorStates[indicator]or{};indicatorStates[indicator]=state
 for _,method in ipairs({'Create','Layout','OnUpdate','Update','UpdateDB'})do
  if indicator[method]and indicator[method]~=state[method]then
   local native=indicator[method]
   local wrapper
   if method=='UpdateDB'then
    wrapper=function(self,...)
     native(self,...);wrapIndicator(self)
    end
   else
    local updating=method=='Update'or method=='OnUpdate'
    local layingOut=method=='Layout'
    wrapper=function(self,parent,unit,...)
     local pet=isPet(parent,unit)
     if pet and updating and not allowed[self.name]then hideIndicator(self,parent);return end
     if pet and updating and self.name=='health-bar'then healthOnly(self,parent,unit);return end
     native(self,parent,unit,...)
     if layingOut and E.GridFrameStyle then E.GridFrameStyle.AfterLayout(self,parent)end
     if pet then
      if not allowed[self.name]then hideIndicator(self,parent)
      elseif self.name=='health-bar'then healthOnly(self,parent,parent.unit)end
     end
    end
   end
   state[method]=wrapper;indicator[method]=wrapper
  end
 end
end
local function decorateFrames()
 for _,indicator in pairs(G.indicators or{})do wrapIndicator(indicator)end
 local F=Grid2Frame or(G.GetModule and G:GetModule('Grid2Frame',true))
 for _,frame in pairs(F and F.registeredFrames or{})do if isPet(frame)then
  for _,indicator in pairs(G.indicators or{})do
   if indicator.name=='health-bar'then healthOnly(indicator,frame,frame.unit)
   elseif indicator.name=='alpha'then indicator:Update(frame,frame.unit)
   elseif not allowed[indicator.name]then hideIndicator(indicator,frame)end
  end
 end end
end
local function partyHeader()
 return L.groups and L.groups.party and L.groups.party[1]
end
local function styleHeader(header)
 if not petHeader(header)then return end
 if InCombatLockdown()then M.pending=true;return end
 if not active()then
  if headerScales[header]then header:SetScale(headerScales[header]);headerScales[header]=nil end
  return
 end
 if not headerScales[header]then headerScales[header]=header.GetScale and header:GetScale()or 1 end
 header:SetScale(M.scale)
 if L.layoutName==layoutName then
  local party=partyHeader()
  if party then
   header:SetOrientation(true)
   header:ClearAllPoints()
   header:SetPoint('TOPLEFT',party,'BOTTOMLEFT',0,-(L.db.profile.Spacing or 6)/M.scale)
  end
 end
end
function M.Apply()
 if not active()then return end
 if InCombatLockdown()then M.pending=true;return end
 local layout=L.layoutSettings[layoutName]
 if layout then
  local found=false
  for _,entry in ipairs(layout)do if entry.type=='partypet'then found=true end end
  if not found then
   layout[#layout+1]={type='partypet',showPlayer=true,showParty=true,showSolo=true,
    maxColumns=1,unitsPerColumn=5,sortMethod='NAME'}
   L:ReloadLayout()
  end
 end
 decorateFrames()
 for _,kind in ipairs(petKinds)do
  for _,header in ipairs(L.groups and L.groups[kind]or{})do styleHeader(header)end
 end
 if E.GridFrameStyle then E.GridFrameStyle.Refresh()end
 L:UpdateSize();M.pending=nil
end
local function initialize()
 if M.initialized then return end
 G,L=Grid2,Grid2Layout
 if not G or not L or not G.setupFunc or not L.PlaceGroup then return end
 M.initialized=true
 local register=G.RegisterIndicator
 G.RegisterIndicator=function(self,indicator,...)
  local result=register(self,indicator,...);wrapIndicator(indicator);return result
 end
 local load=G.LoadConfig
 if load then G.LoadConfig=function(self,...)
  local result=load(self,...);decorateFrames();return result
 end end
 local place=L.PlaceGroup
 L.PlaceGroup=function(self,header,...)
  place(self,header,...);styleHeader(header)
 end
 local size=L.UpdateSize
 L.UpdateSize=function(self,...)
  size(self,...)
  if not active()or self.layoutName~=layoutName then return end
  if InCombatLockdown()then M.pending=true;return end
  local party=partyHeader();local pets=self.groups and self.groups.partypet and self.groups.partypet[1]
  if not party or not pets then return end
  local spacing=self.db.profile.Spacing or 6
  self.frame:SetWidth(math.max(party:GetWidth(),pets:GetWidth()*M.scale)+spacing*2)
  self.frame:SetHeight(party:GetHeight()+pets:GetHeight()*M.scale+spacing*3)
 end
end
local driver=CreateFrame('Frame');M.driver=driver
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function()initialize();if M.initialized then M.Apply()end end)
initialize()
end

-- Configure Grid2's existing preparation-buff status; retain its native UI.
do
local E=EpochModsStormscion
local M={};E.GridBuffs=M
function M.Apply()
 local G=Grid2;local profile=G and G.db and G.db.profile
 if not profile or not profile.__stormscionPriestCompact then return end
 if InCombatLockdown()then return end
 if profile.__stormscionActualPrepBuffsV1 then return true end
 local config=profile.statuses and profile.statuses['priest-preparation-buffs']
 if not config then return end
 config.missingWarnings=false
 profile.__stormscionActualPrepBuffsV1=true
 local status=G.statuses and G.statuses['priest-preparation-buffs']
 if status and status.dbx==config and status.Refresh then status:Refresh()end
 return true
end
local driver=CreateFrame('Frame')
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function()
 if M.Apply()then
  driver:UnregisterEvent('PLAYER_LOGIN');driver:UnregisterEvent('PLAYER_ENTERING_WORLD');driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
 end
end)
end

-- Shared native, softly rounded quality rim.
do
local E=EpochModsStormscion
function E.HideItemBorder(texture)
 texture.epochLootBorderActive=false
 if texture.epochLootBorder then for _,edge in ipairs(texture.epochLootBorder)do edge:SetAlpha(0)end end
end
function E.SetItemBorderAlpha(texture,alpha)
 if texture.epochLootBorder then
  for _,edge in ipairs(texture.epochLootBorder)do edge:SetAlpha(texture.epochLootBorderActive and alpha*(edge.epochLootOpacity or 1)or 0)end
 end
end
function E.PaintItemBorder(texture,parent,quality,quest,geometry)
 -- Equipment owns a stable item button. Its normal slot art can cover an
 -- ARTWORK rim; keep the decoration above that art without raising strata.
 -- Transient loot icons retain their independent parent/layer behaviour.
 parent=geometry and geometry.anchor or(texture.GetParent and texture:GetParent()or parent)
 local layer=geometry and'OVERLAY'or(texture.GetDrawLayer and texture:GetDrawLayer()or'ARTWORK')
 texture.epochLootBorderActive=true
 local color=ITEM_QUALITY_COLORS[quality or 1]or ITEM_QUALITY_COLORS[1]
 local r,g,b=color.r,color.g,color.b
 if quest then r,g,b=1,.82,.1 end
 -- Blizzard's native action-button rim has shaded, softly rounded edges.
 -- Keep the original rim/halo geometry. Split the 1.125 additive rim
 -- into .9 + .225 so native alpha clamping cannot lose the 25% boost.
 local strong=quest or(quality or 1)>=3
 local width=geometry and geometry.drawWidth or texture:GetWidth()
 local height=geometry and geometry.drawHeight or texture:GetHeight()
 local padding=math.max(width,height)*(strong and .45 or .40)
 local edges=texture.epochLootBorder
 if not edges then
  edges={};texture.epochLootBorder=edges
  for i=1,3 do
   edges[i]=parent:CreateTexture(nil,layer)
   edges[i]:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
   edges[i]:SetBlendMode('ADD');edges[i].epochQualityDecoration=true
  end
 end
 for i,edge in ipairs(edges)do
  if edge.GetParent and edge:GetParent()~=parent then edge:SetParent(parent)end
  local inset=padding*(i==2 and 1.18 or 1)
  edge.epochLootOpacity=i==1 and(geometry and 1 or .9)or(i==3 and .225 or(strong and .22 or .12)*1.25)
  -- This native glow has opaque BLACK center/padding, not alpha cutouts.
  -- All layers must be additive, including the foreground equipment core;
  -- BLEND would cover icons and adjacent slots with solid black rectangles.
  edge:SetBlendMode('ADD')
  edge:ClearAllPoints();edge:SetDrawLayer(layer);edge:SetVertexColor(r,g,b);edge:SetAlpha(0)
  if geometry then
   -- Equipment icons may be resized/rebound during container updates. Anchor
   -- the decoration to the stable button, never to another icon/border region.
   edge:SetPoint('CENTER',geometry.anchor,'CENTER',geometry.offsetX,geometry.offsetY)
   edge:SetWidth(width+2*inset);edge:SetHeight(height+2*inset)
  else
   edge:SetPoint('TOPLEFT',texture,'TOPLEFT',-inset,inset)
   edge:SetPoint('BOTTOMRIGHT',texture,'BOTTOMRIGHT',inset,-inset)
  end
 end
end
end

-- Gear-only quality borders on original-3.3.5 item slots. No provider edits,
-- secure attributes, polling loop, or changes to native quest/warning artwork.
do
local E=EpochModsStormscion
local Q={};E.EquipmentBorders=Q
if E.Profiles then E.Profiles.RegisterDefaults('bags',{excludeBagBarQualityBorders=true})end
local records={};local hooks={};local shownHooks={};local bankOpen=false
local driver=CreateFrame('Frame')
local ready,active,excludeBagBar=false,false,true
local questClass=GetAuctionItemClasses and select(12,GetAuctionItemClasses())
local inventoryEvents={'ADDON_LOADED','BAG_UPDATE','PLAYERBANKSLOTS_CHANGED','PLAYERBANKBAGSLOTS_CHANGED',
 'PLAYER_EQUIPMENT_CHANGED','UNIT_INVENTORY_CHANGED','GET_ITEM_INFO_RECEIVED'}
local function iconFor(button)
 local name=button.GetName and button:GetName()
 -- Stock named item art is authoritative; addon convenience fields can be
 -- rebound to decoration/highlight regions while bags are being organized.
 local icon=(name and(_G[name..'IconTexture']or _G[name..'Icon']))or button.icon or button.Icon
 if icon and not icon.epochQualityDecoration then return icon end
end
local function marker(button)
 local name=button.GetName and button:GetName()
 local t=button.IconQuestTexture or button.iconQuestTexture or(name and _G[name..'IconQuestTexture'])
 return t and t:IsShown()
end
local function hide(button)
 local r=records[button]
 if r and r.active then E.HideItemBorder(r.icon);r.active=false end
end
local function visible(button)
 if not button then return end
 if button.IsVisible and not button:IsVisible()then hide(button);return end
 return true
end
local function questInBag(bag,slot)
 if not GetContainerItemQuestInfo then return false end
 local quest,id=GetContainerItemQuestInfo(bag,slot)
 return quest==true or quest==1 or(type(id)=='number'and id>0)
end
local function paint(button,link,blocked,quest,inventory)
 if blocked or marker(button)or not link then hide(button);return end
 local buttonName=button.GetName and button:GetName()
 local bagButton=buttonName and(buttonName:match('^CharacterBag%d+Slot$')or buttonName:match('^BankFrameBag%d+Slot$')or buttonName=='MainMenuBarBackpackButton')
 if bagButton and excludeBagBar then hide(button);return end
 local name,_,quality,_,_,class,_,_,equip=GetItemInfo(link)
 if not name or quality==nil then Q.pending=true;hide(button);return end
 if not equip or equip==''or(not quest and questClass and class==questClass)then hide(button);return end
 local icon=iconFor(button)
 if not icon or not icon.GetWidth or not icon.GetHeight then hide(button);return end
 local width,height=button:GetWidth(),button:GetHeight()
 if width<=0 or height<=0 then Q.pending=true;hide(button);return end
 local r=records[button]
 if r and r.icon~=icon then E.HideItemBorder(r.icon);r.icon=icon;r.active=false end
 if not r then
  local iw,ih=icon:GetWidth(),icon:GetHeight()
  if iw<=0 or ih<=0 then Q.pending=true;hide(button);return end
  -- Capture the original content inset once. Resizing the slot scales it;
  -- item moves, texture swaps and transient icon inflation cannot enlarge it.
  local sx,sy=math.min(1,iw/width),math.min(1,ih/height)
  local x,y=0,0
  if icon.GetCenter and button.GetCenter then
   local ix,iy=icon:GetCenter();local bx,by=button:GetCenter()
   if ix and iy and bx and by then
    local bs=button.GetEffectiveScale and button:GetEffectiveScale()or 1
    local scale=icon.GetEffectiveScale and icon:GetEffectiveScale()or bs
    x=(ix*scale-bx*bs)/bs;y=(iy*scale-by*bs)/bs
   end
  end
  local mx,my=width*(1-sx)/2,height*(1-sy)/2
  r={icon=icon,anchor=button,sizeX=sx,sizeY=sy,
   positionX=math.max(-mx,math.min(mx,x))/width,positionY=math.max(-my,math.min(my,y))/height}
  records[button]=r
 end
 if not r.active or r.link~=link or r.quality~=quality or r.quest~=quest or r.width~=width or r.height~=height then
  r.drawWidth=width*r.sizeX;r.drawHeight=height*r.sizeY
  r.offsetX=width*r.positionX;r.offsetY=height*r.positionY
  E.PaintItemBorder(icon,button,quality,quest,r);E.SetItemBorderAlpha(icon,inventory and not quest and .85 or 1)
  r.active=true;r.link=link;r.quality=quality;r.quest=quest;r.width=width;r.height=height
 end
end
function Q.Container(frame)
 if not active or not frame or not frame.GetName or not frame:IsShown()then return end
 local name=frame:GetName();if not name then return end
 local bag=frame:GetID()
 if bag>4 and not bankOpen then return end
 for i=1,frame.size or 0 do
  local button=_G[name..'Item'..i]
  if visible(button)then
   local slot=button:GetID()
   paint(button,GetContainerItemLink(bag,slot),false,questInBag(bag,slot),true)
  end
 end
end
function Q.Bank(button)
 if not active or not visible(button)then return end
 if not bankOpen then hide(button);return end
 if button.isBag and button.GetInventorySlot then
  paint(button,GetInventoryItemLink('player',button:GetInventorySlot()))
 else
  local slot=button:GetID()
  paint(button,GetContainerItemLink(-1,slot),false,questInBag(-1,slot),true)
 end
end
function Q.Character(button)
 if active and visible(button)then paint(button,GetInventoryItemLink('player',button:GetID()))end
end
function Q.BagBar()
 if not active then return end
 for i=0,3 do Q.Character(_G['CharacterBag'..i..'Slot'])end
end
function Q.Flyout(button)
 if not active or not visible(button)then return end
 local location=button.location
 if type(location)~='number'or location<0 or location>=(PDFITEMFLYOUT_FIRST_SPECIAL_LOCATION or 4294967293)then hide(button);return end
 if not EquipmentManager_GetItemInfoByLocation then hide(button);return end
 local blocked=false
 if EquipmentManager_UnpackLocation then
  local _,bank,bags,slot,bag=EquipmentManager_UnpackLocation(location)
  if bank and not bankOpen then hide(button);return end
  if bags then blocked=questInBag(bag,slot)
  elseif bank then
   local first=BankButtonIDToInvSlotID and BankButtonIDToInvSlotID(1)or 40
   local nativeSlot=slot-first+1
   if nativeSlot>=1 and nativeSlot<=(NUM_BANKGENERIC_SLOTS or 28)then blocked=questInBag(-1,nativeSlot)end
  end
 end
 local id=EquipmentManager_GetItemInfoByLocation(location)
 paint(button,id,blocked)
end
function Q.ItemRackMenu(index,item)
 if not active then return end
 local button=_G['ItemRackMenu'..index];if not visible(button)then return end
 if not ItemRack or ItemRack.menuOpen==20 or item==0 or item=='MENU'or(ItemRackUser and ItemRackUser.Sets and ItemRackUser.Sets[item])then hide(button);return end
 local border=_G['ItemRackMenu'..index..'Border']
 local id=type(item)=='number'and item or type(item)=='string'and tonumber(item:match('^(%d+)'))
 paint(button,id,border and border:IsShown())
end
function Q.ItemRack()
 if not active or not ItemRack then return end
 for slot=0,19 do
  local button=_G['ItemRackButton'..slot]
  if visible(button)then local warning=_G['ItemRackButton'..slot..'Border'];paint(button,GetInventoryItemLink('player',slot),warning and warning:IsShown())end
 end
 if ItemRack.Menu then for i,item in ipairs(ItemRack.Menu)do Q.ItemRackMenu(i,item)end end
end
function Q.GearRackSets()
 if not active then return end
 local editor=ItemRackOpt
 if not editor or not editor.Inv or not ItemRackOptSubFrame2 then return end
 local shown=ItemRackOptSubFrame2:IsVisible()and E.ModuleEnabled('itemrack')
 for slot=0,19 do
  local widget='ItemRackOptInv'..slot
  local button=_G[widget]
  if visible(button)then
   local item=editor.Inv[slot]
   local id=shown and item and tonumber(tostring(item.id):match('^(%d+)'))
   local warning=_G[widget..'Border']
   paint(button,id and id>0 and id,warning and warning:IsShown())
  end
 end
end
local function installHooks()
 local function global(name,callback)
  local fn=_G[name]
  if type(fn)=='function'and hooks[name]~=fn then
   hooksecurefunc(name,callback);hooks[name]=_G[name]
  end
 end
 global('ContainerFrame_Update',Q.Container);global('ContainerFrame_OnShow',Q.Container)
 global('BankFrameItemButton_Update',Q.Bank);global('PaperDollItemSlotButton_Update',Q.Character)
 global('BagSlotButton_UpdateChecked',Q.Character)
 global('PaperDollFrameItemFlyout_DisplayButton',Q.Flyout)
 global('PaperDollFrameItemFlyout_OnShow',function()if active then Q.Refresh()end end)
 global('PaperDollFrameItemFlyout_DisplaySpecialButton',function(button)hide(button)end)
 if ItemRack then
  for _,name in ipairs({'BuildMenu','UpdateButtons','InitButtons','AddButton','ConstructLayout'})do
   local fn=ItemRack[name];local key='ItemRack.'..name
   if type(fn)=='function'and hooks[key]~=fn then hooksecurefunc(ItemRack,name,Q.ItemRack);hooks[key]=ItemRack[name]end
  end
  local name='CreateMenuButton';local key='ItemRack.'..name
  if type(ItemRack[name])=='function'and hooks[key]~=ItemRack[name]then hooksecurefunc(ItemRack,name,Q.ItemRackMenu);hooks[key]=ItemRack[name]end
 end
 if ItemRackOpt and type(ItemRackOpt.UpdateInv)=='function'and hooks.gearRackSets~=ItemRackOpt.UpdateInv then
  hooksecurefunc(ItemRackOpt,'UpdateInv',Q.GearRackSets);hooks.gearRackSets=ItemRackOpt.UpdateInv
 end
 for _,frame in ipairs({CharacterFrame or false,PaperDollFrame or false,BankFrame or false})do
  if frame and not shownHooks[frame]then shownHooks[frame]=true;frame:HookScript('OnShow',function()if active then Q.Refresh()end end)end
 end
end
local elapsed=0
local function updateSettings()
 if not ready then return end
 local s=E.Settings('bags')
 local wanted=s.enabled~=false and s.equipmentQualityBorders~=false
 excludeBagBar=s.excludeBagBarQualityBorders~=false
 if wanted==active then return end
 active=wanted
 for _,event in ipairs(inventoryEvents)do
  if active then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
 end
 if active then installHooks()
 else
  driver:SetScript('OnUpdate',nil);elapsed=0;Q.pending=false
  for button in pairs(records)do hide(button)end
 end
end
function Q.Refresh()
 updateSettings()
 if not active then return end
 Q.pending=false
 for i=1,NUM_CONTAINER_FRAMES or 13 do Q.Container(_G['ContainerFrame'..i])end
 if bankOpen then
  for i=1,NUM_BANKGENERIC_SLOTS or 28 do Q.Bank(_G['BankFrameItem'..i])end
  for i=1,NUM_BANKBAGSLOTS or 7 do Q.Bank(_G['BankFrameBag'..i..'Slot'])end
 end
 for _,slot in ipairs({'Head','Neck','Shoulder','Back','Chest','Shirt','Tabard','Wrist','Hands','Waist','Legs','Feet','Finger0','Finger1','Trinket0','Trinket1','MainHand','SecondaryHand','Ranged'})do Q.Character(_G['Character'..slot..'Slot'])end
 Q.BagBar()
 if PaperDollFrameItemFlyout and PaperDollFrameItemFlyout.buttons then
  for _,button in ipairs(PaperDollFrameItemFlyout.buttons)do Q.Flyout(button)end
 end
 Q.ItemRack();Q.GearRackSets()
end
local function flush(_,dt)
 elapsed=elapsed+dt
 if elapsed>=.03 then driver:SetScript('OnUpdate',nil);elapsed=0;Q.Refresh()end
end
local function schedule()driver:SetScript('OnUpdate',flush)end
-- Remember whether the bank is open even when quality borders are disabled.
for _,event in ipairs({'PLAYER_LOGIN','BANKFRAME_OPENED','BANKFRAME_CLOSED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='UNIT_INVENTORY_CHANGED'and unit~='player'then return end
 if event=='BANKFRAME_OPENED'then bankOpen=true elseif event=='BANKFRAME_CLOSED'then bankOpen=false end
 if event=='PLAYER_LOGIN'then ready=true;driver:UnregisterEvent(event);updateSettings()end
 if not active then return end
 if event=='ADDON_LOADED'then installHooks()end
 if event~='GET_ITEM_INFO_RECEIVED'or Q.pending then schedule()end
end)
end

-- Per-feature settings and reset baselines. All SavedVariables writes happen
-- inside WoW, after its loader has supplied the actual account/character data.
do
local E=EpochModsStormscion
local M={definitions={},claimed=false}
E.FeatureSettings=M
E.LTPMigration=M -- Keep the legacy import entry point for older installations.
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function missing(t,b)for k,v in pairs(b)do if t[k]==nil then t[k]=clone(v)elseif type(v)=='table'and type(t[k])=='table'then missing(t[k],v)end end end
local function store()
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 local d=EpochModsStormscionDB
 d.ltpMigration=d.ltpMigration or{version=1,baselines={},frames={}}
 d.ltpMigration.baselines=d.ltpMigration.baselines or{}
 d.ltpMigration.frames=d.ltpMigration.frames or{}
 return d.ltpMigration
end
local function character()return(UnitName('player')or'?')..' - '..(GetRealmName()or'?')end
function M.Source()return store().source or{}end
function M.On(source,key,fallback)if source[key]==nil then return fallback or false end;return source[key]=='On'or source[key]==true end
function M.Register(module,key,make)M.definitions[module..'.'..key]={module=module,key=key,make=make}end
local conservativeBaselines={}
local function baseline(module,key,settings)
 local definition=M.definitions[module..'.'..key];assert(definition,'Unknown settings group')
 if settings._stormConservative then
  local id=module..'.'..key
  if not conservativeBaselines[id]then
   local value=clone(definition.make({}))
   local preset=E.ConservativeProfile(module)
   for k,v in pairs(preset[key]or{})do value[k]=clone(v)end
   conservativeBaselines[id]=value
  end
  return conservativeBaselines[id]
 end
 local saved=store();local who=character();saved.baselines[who]=saved.baselines[who]or{}
 local baselines=saved.baselines[who]
 if not baselines[module..'.'..key]then baselines[module..'.'..key]=clone(definition.make(M.Source()))end
 return baselines[module..'.'..key]
end
function M.Group(module,key)
 local settings=E.Settings(module);local defaults=baseline(module,key,settings)
 if type(settings[key])~='table'then settings[key]=clone(defaults)else missing(settings[key],defaults)end
 return settings[key]
end
function M.Reset(module,key)
 M.Group(module,key)
 local settings=E.Settings(module);settings[key]=clone(baseline(module,key,settings))
 if E.CPA and E.CPA.ApplyNow then
  local owner=module=='interface'and E.Interface and E.Interface.SettingsOwner and E.Interface.SettingsOwner(key)or module
  if InCombatLockdown and InCombatLockdown()and E.CPA.RequestApply then E.CPA.RequestApply(owner)else E.CPA.ApplyNow(owner)end
 end
 return true
end
function M.Initialize(module)for _,d in pairs(M.definitions)do if d.module==module then M.Group(module,d.key)end end end
function M.CanOwn()
 return M.claimed or not(IsAddOnLoaded and IsAddOnLoaded('Leatrix_Plus'))
end
function M.CanOwnFeature(claim)
 return not(IsAddOnLoaded and IsAddOnLoaded('Leatrix_Plus'))or M.claimed and M[claim]
end
local keys={'AutoSellJunk','AutoRepairGear','FasterLooting','ShowBagSearchBox','AutomateQuests','AutomateGossip','MaxCameraZoom','SetWeatherDensity'}
local chatKeys={'ClassColorsInChat','UnivGroupColor','MaxChatHstory','RestoreChatMessages','NoChatButtons','UnclampChat','UseEasyChatResizing','UseArrowKeysInChat','AltClickInv'}
-- Read-only handoff: the accepted effective geometry already belongs to MA.
-- Do not import LTP's stale anchors or replace any native movement function.
function M.FrameMoverReady()
 if not(IsAddOnLoaded and IsAddOnLoaded('MoveAnything')and MovAny and type(MovAny.GetProfileName)=='function')then return false end
 local profile=MovAny:GetProfileName()
 local options=MoveAnything_CharacterSettings and MoveAnything_CharacterSettings[profile]
 local saved=store();local who=character();local capture=saved.frames[who]
 local accepted=saved.moverHandoff and saved.moverHandoff[who]
 for _,name in ipairs({'PlayerFrame','TargetFrame'})do
  local opt=options and options[name];local pos=opt and opt.pos
  if not opt or opt.disabled or opt.hidden or type(opt.scale)~='number'or opt.scale<=0 or type(pos)~='table'or not _G[pos[2]]or type(pos[4])~='number'or type(pos[5])~='number'then return false end
  if not accepted then
   local c=capture and capture[name]
   if not c or pos[1]~=c.point or pos[2]~=c.relativeFrame or pos[3]~=c.relativePoint or math.abs(opt.scale-c.scale)>.001 or math.abs(pos[4]-c.x)>.02 or math.abs(pos[5]-c.y)>.02 then return false end
  end
 end
 saved.moverHandoff=saved.moverHandoff or{}
 if not accepted then saved.moverHandoff[who]={owner='MoveAnything',profile=profile,verifiedCapture=true}end
 return true
end
function M.Claim(source,controls)
 local db=LeaPlusDB
 if type(db)~='table'then return false end
 local marker=db.EpochModsStage2
 local owned={};for _,key in ipairs(keys)do owned[#owned+1]=key end
 local chatReady=E.Chat and E.Chat.PreserveLegacyHistory and type(E.Chat.ImportLegacy)=='function'
 local minimapReady=E.Interface and E.Interface.MinimapReady and source.SquareMinimap~='On'and db.SquareMinimap~='On'
 M.minimapClaimed=minimapReady and true or false
 local tooltipsReady=E.Interface and E.Interface.TooltipsReady
 M.tooltipsClaimed=tooltipsReady and true or false
 local actionsReady=E.Interface and E.Interface.ActionsErrorsReady
 M.actionsErrorsClaimed=actionsReady and true or false
 local professionsReady=E.Interface and E.Interface.ProfessionsReady and not(IsAddOnLoaded and IsAddOnLoaded('ElvUI'))
 M.professionsClaimed=professionsReady and true or false
 local characterReady=E.Interface and E.Interface.CharacterReady and not(IsAddOnLoaded and(IsAddOnLoaded('ElvUI')or IsAddOnLoaded('CharacterStatsTBC')))
 M.characterClaimed=characterReady and true or false
 local framesReady=E.PlayerFrame and E.PlayerFrame.NativeAppearance and E.PlayerFrame.NativeAppearance.Ready and not(IsAddOnLoaded and IsAddOnLoaded('ElvUI'))
 M.framesClaimed=framesReady and true or false
 local moverReady=M.FrameMoverReady();M.moverDelegated=moverReady and true or false
 for _,key in ipairs({'ClassColFrames','NoHitIndicators','FrmEnabled'})do
  if (key=='FrmEnabled'and moverReady)or(key~='FrmEnabled'and framesReady)then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 -- User delegates auctions entirely to Auctionator; no duplicate host feature
 -- or changes to Auctionator preferences. Preserve the old source for rollback.
 local auctionDelegated=IsAddOnLoaded and IsAddOnLoaded('Auctionator')
 M.auctionDelegated=auctionDelegated and true or false
 if auctionDelegated then owned[#owned+1]='AhExtras'
 elseif marker and marker.original and marker.original.AhExtras~=nil then
  source.AhExtras=marker.original.AhExtras;db.AhExtras=marker.original.AhExtras;marker.original.AhExtras=nil
 end
 for _,key in ipairs({'DurabilityStatus','ShowVanityControls','EnhanceDressup'})do
  if characterReady then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 for _,key in ipairs({'EnhanceProfessions','EnhanceTrainers'})do
  if professionsReady then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 for _,key in ipairs({'HideKeybindText','HideMacroText','HideErrorMessages'})do
  if actionsReady then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 if tooltipsReady then owned[#owned+1]='TipModEnable'
 elseif marker and marker.original and marker.original.TipModEnable~=nil then
  source.TipModEnable=marker.original.TipModEnable;db.TipModEnable=marker.original.TipModEnable;marker.original.TipModEnable=nil
 end
 if minimapReady then owned[#owned+1]='MinimapModder'
 elseif marker and marker.original and marker.original.MinimapModder~=nil then
  source.MinimapModder=marker.original.MinimapModder;db.MinimapModder=marker.original.MinimapModder;marker.original.MinimapModder=nil
 end
 if chatReady then for _,key in ipairs(chatKeys)do owned[#owned+1]=key end
 elseif marker and marker.original then
  for _,key in ipairs(chatKeys)do if marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end end
 end
 if not marker then
  marker={version=1,original={}}
  for _,key in ipairs(owned)do marker.original[key]=source[key]or db[key]or'Off'end
  db.EpochModsStage2=marker
 end
 marker.original=marker.original or{}
 marker.version=(framesReady or moverReady)and 10 or auctionDelegated and 9 or characterReady and 8 or professionsReady and 7 or actionsReady and 6 or tooltipsReady and 5 or minimapReady and 4 or chatReady and 3 or 2
 for _,key in ipairs(owned)do if marker.original[key]==nil then marker.original[key]=source[key]or db[key]or'Off'end end
 local snapshot={}
 for key,value in pairs(db)do
  if type(key)=='string'and not key:find('^ChatHistory')and(type(value)=='string'or type(value)=='number'or type(value)=='boolean')then snapshot[key]=value end
 end
 for key,value in pairs(marker.original)do snapshot[key]=value end
 snapshot.Frames=clone(db.Frames)
 store().source=snapshot
 M.claimed=true
 for _,module in ipairs({'bags','interface','gameplay'})do M.Initialize(module)end
 if framesReady then M.Initialize('playerframe')end
 if chatReady then M.Initialize('chat');E.Chat.ImportLegacy(db)end
 for _,key in ipairs(owned)do
  source[key]='Off';db[key]='Off'
  local button=controls and controls[key]
  if button then
   button:SetChecked(false);button:Disable()
   button.tiptext=key=='FrmEnabled'and'Frame movement is handled by MoveAnything. Your accepted positions and scales are preserved there.'or key=='AhExtras'and'Auction features are handled by Auctionator. Epoch Mods leaves Auctionator settings unchanged.'or'This feature is managed in Epoch Mods. Its imported on/off setting and related preferences can be reset there.'
  end
 end
 return true
end
-- Capture the effective mover result once, after other login handlers settle.
local driver=CreateFrame('Frame');M.driver=driver
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self)
 local saved=store();local who=character()
 if saved.frames[who]then return end
 local elapsed=0
 self:SetScript('OnUpdate',function(frame,dt)
  elapsed=elapsed+dt;if elapsed<1 then return end;frame:SetScript('OnUpdate',nil)
  local frames={}
  for _,name in ipairs({'PlayerFrame','TargetFrame'})do
   local unitFrame=_G[name]
   if unitFrame and unitFrame.GetPoint then
    local point,parent,relative,x,y=unitFrame:GetPoint(1)
    frames[name]={point=point,relativeFrame=parent and parent.GetName and parent:GetName()or'UIParent',relativePoint=relative,x=x,y=y,scale=unitFrame:GetScale()}
   end
  end
  saved.frames[who]=frames
 end)
end)
end

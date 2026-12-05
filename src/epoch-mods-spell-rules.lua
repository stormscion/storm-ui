-- Client-independent spell families. Providers can override cast and aura IDs
-- independently. Features save the family key, never a guessed rank.
do
local E=EpochModsStormscion
local S={providers={}};E.SpellRules=S
local standard,dispels
local learnedByName,learnedSlots,bookDriver
local preparation={
 'druid.mark','druid.thorns','priest.fortitude','priest.spirit','priest.shadowProtection',
 'mage.intellect','paladin.might','paladin.wisdom','paladin.kings','paladin.sanctuary',
}
-- IDs that can satisfy a reminder or a missing-debuff check. Some hits use an
-- effect ID separate from their cast, and a few equivalent raid effects can
-- satisfy a priority check even when they come from another class.
local equivalent={
 [16857]={770},[770]={16857},
 [33876]={33878,46857},[33878]={33876,46857},
 [7386]={8647,55749},[8647]={7386,55749},
 [45477]={55095},[45462]={55078},[20271]={20185},[53408]={20186},
}
local specs={
 WARRIOR={
  {'Arms',{7386,12294},{12292,12328},{12294,772}},
  {'Fury',{7386,1160},{1719,12292},{23881}},
  {'Protection',{7386,6343,1160},{871,12975,2565},{469,50720}},
 },
 PALADIN={
  {'Holy',{20271},{31884,20216,54428},{53563,4987}},
  {'Protection',{53408},{498,642,54428},{20925,20911}},
  {'Retribution',{53408},{31884,642,54428},{20066,20375}},
 },
 HUNTER={
  {'Beast Mastery',{1130,1978},{19574,3045,19263},{883,982,136}},
  {'Marksmanship',{1130,1978},{3045,19263,23989},{34477,34490}},
  {'Survival',{1130,1978,3674},{3045,19263,53301},{3674,19386}},
 },
 ROGUE={
  {'Assassination',{1943,703},{5277,31224,14177},{5171,57934}},
  {'Combat',{8647,1943},{13750,13877,51690},{5171,57934}},
  {'Subtlety',{16511,1943},{1856,14185,31224},{5171,57934}},
 },
 PRIEST={
  {'Discipline',{589},{33206,10060,14751},{17,139,527}},
  {'Holy',{589},{47788,14751,64843},{139,33076,527}},
  {'Shadow',{589,34914,2944},{47585,34433,15286},{589,34914,2944}},
 },
 DEATHKNIGHT={
  {'Blood',{45477,45462},{48792,48707,55233},{48263,57330}},
  {'Frost',{45477,45462},{48792,48707,51271},{48266,47528}},
  {'Unholy',{45477,45462},{48792,48707,49222},{48265,46584}},
 },
 SHAMAN={
  {'Elemental',{8050},{16166,30823},{57994,52127}},
  {'Enhancement',{17364,8050},{30823,51533},{8232,324}},
  {'Restoration',{8050},{16188,16190},{61295,974,51886}},
 },
 MAGE={
  {'Arcane',{31589},{12042,12043,45438},{1459,12051}},
  {'Fire',{44457},{11129,45438},{44457,130}},
  {'Frost',{116},{12472,45438,11958},{11426,475}},
 },
 WARLOCK={
  {'Affliction',{1490,172,30108},{18708,17941},{30108,47897}},
  {'Demonology',{1490,348,172},{18708,47241,63167},{691,698}},
  {'Destruction',{1490,348},{18708,34936,17962},{17877,30283}},
 },
 DRUID={
  {'Balance',{770,5570,8921},{22812,29166,33831},{24858,2782}},
  {'Feral',{16857,33876},{22812,5217,50334},{768,5487,5215,1079}},
  {'Restoration',{770},{22812,29166,17116},{774,8936,33763,48438}},
 },
}
local function defaults()
 if standard then return end
 standard={
 ['priest.renew']={kind='hot',class='PRIEST',ids={139,6074,6075,6076,6077,6078,10927,10928,10929,25315,25221,25222,48067,48068}},
 ['priest.fortitude']={kind='prep',class='PRIEST',ids={1243,1244,1245,2791,10937,10938,21562,21564,25389,25392,48161,48162}},
 ['priest.spirit']={kind='prep',class='PRIEST',ids={14752,14818,14819,27841,27681,25312,32999,48073,48074}},
 ['priest.shadowProtection']={kind='prep',class='PRIEST',ids={976,10957,10958,27683,25433,39374,48169,48170}},
 ['priest.fearWard']={kind='utility',class='PRIEST',ids={6346}},
 ['priest.shield']={kind='defensive',ids={17,592,600,3747,6065,6066,10898,10899,10900,10901,25217,25218,48065,48066}},
 ['priest.weakenedSoul']={kind='debuff',ids={6788}},
 ['priest.painSuppression']={kind='defensive',ids={33206},priority=95},
 ['priest.guardianSpirit']={kind='defensive',ids={47788},priority=95},
 ['druid.rejuvenation']={kind='hot',class='DRUID',ids={774,1058,1430,2090,2091,3627,8910,9839,9840,9841,25299,26981,26982,48440,48441}},
 ['druid.regrowth']={kind='hot',class='DRUID',ids={8936,8938,8939,8940,8941,9750,9856,9857,9858,26980,48442,48443}},
 ['druid.lifebloom']={kind='hot',class='DRUID',ids={33763,48450,48451}},
 ['druid.wildGrowth']={kind='hot',class='DRUID',ids={48438,53248,53249,53251}},
 ['druid.mark']={kind='prep',class='DRUID',ids={1126,5232,6756,5234,8907,9884,9885,21849,21850,26990,26991,48469,48470}},
 ['druid.thorns']={kind='prep',class='DRUID',ids={467,782,1075,8914,9756,9910,26992,53307}},
 ['druid.barkskin']={kind='defensive',ids={22812},priority=75},
 ['druid.survivalInstincts']={kind='defensive',ids={61336},priority=90},
 ['warrior.wall']={kind='defensive',ids={871},priority=100},
 ['warrior.lastStand']={kind='defensive',ids={12975},priority=90},
 ['warrior.block']={kind='defensive',ids={2565},priority=65},
 ['warrior.battleShout']={kind='prep',class='WARRIOR',ids={6673,5242,6192,11549,11550,11551,25289,2048,47436}},
 ['warrior.commandingShout']={kind='prep',class='WARRIOR',ids={469,47440}},
 ['warrior.vigilance']={kind='utility',class='WARRIOR',ids={50720}},
 ['mage.intellect']={kind='prep',class='MAGE',ids={1459,1460,1461,10156,10157,23028,27126,27127,42995,43002}},
 ['mage.iceBlock']={kind='defensive',ids={45438},priority=100},
 ['paladin.might']={kind='prep',class='PALADIN',ids={19740,19834,19835,19836,19837,19838,25291,25782,25916,27140,27141,48931,48932,48933,48934}},
 ['paladin.wisdom']={kind='prep',class='PALADIN',ids={19742,19850,19852,19853,19854,25290,25894,25918,27142,27143,48935,48936,48937,48938}},
 ['paladin.kings']={kind='prep',class='PALADIN',ids={20217,25898}},
 ['paladin.sanctuary']={kind='prep',class='PALADIN',ids={20911,25899}},
 ['paladin.beacon']={kind='utility',class='PALADIN',ids={53563}},
 ['paladin.protection']={kind='defensive',ids={1022,5599,10278},priority=100},
 ['paladin.sacrifice']={kind='defensive',ids={6940,20729,27147},priority=85},
 ['paladin.divineProtection']={kind='defensive',ids={498,5573},priority=95},
 ['paladin.divineShield']={kind='defensive',ids={642,1020},priority=100},
 ['paladin.forbearance']={kind='debuff',ids={25771}},
 ['shaman.riptide']={kind='hot',class='SHAMAN',ids={61295,61299,61300,61301}},
 ['shaman.earthShield']={kind='utility',class='SHAMAN',ids={974,32593,32594,49283,49284}},
 ['shaman.rage']={kind='defensive',ids={30823},priority=80},
 ['hunter.mendPet']={kind='hot',class='HUNTER',ids={136,3111,3661,3662,13542,13543,13544,27046,48989,48990}},
 ['hunter.deterrence']={kind='defensive',ids={19263},priority=90},
 ['rogue.tricks']={kind='utility',class='ROGUE',ids={57933},casts={57934}},
 ['rogue.evasion']={kind='defensive',ids={5277,26669},priority=80},
 ['rogue.cloak']={kind='defensive',ids={31224},priority=90},
 ['warlock.soulstone']={kind='utility',class='WARLOCK',ids={20707,20762,20763,20764,20765,27239,47883}},
 ['warlock.sacrifice']={kind='defensive',ids={7812,19438,19440,19441,19442,19443,27273,47985,47986},priority=70},
 ['deathknight.icebound']={kind='defensive',ids={48792},priority=95},
 ['deathknight.shell']={kind='defensive',ids={48707},priority=85},
 ['deathknight.vampiricBlood']={kind='defensive',ids={55233},priority=90},
 ['pvp.polymorph']={kind='debuff',ids={118,12824,12825,12826,28271,28272,41334,61721,61780},priority=90,pvp=true},
 ['pvp.fear']={kind='debuff',ids={5782,6213,6215,8122,8124,10888,10890},priority=85,pvp=true},
 ['pvp.blind']={kind='debuff',ids={2094},priority=90,pvp=true},
 ['pvp.cyclone']={kind='debuff',ids={33786},priority=95,pvp=true},
 ['pvp.sap']={kind='debuff',ids={6770,2070,11297,51724},priority=85,pvp=true},
}
 dispels={
 PRIEST={{'Magic',{527,988,32375}},{'Disease',{528,552}}},
 DRUID={{'Curse',{2782}},{'Poison',{8946,2893}}},
 MAGE={{'Curse',{475}}},
 PALADIN={{'Magic',{4987}},{'Disease',{1152,4987}},{'Poison',{1152,4987}}},
 SHAMAN={{'Curse',{51886}},{'Disease',{2870,51886}},{'Poison',{526,51886}}},
}
 S.providers.Standard={families=standard,dispels=dispels}
 S.providers.Epoch={families={
  ['druid.mark']={kind='prep',class='DRUID',ids=standard['druid.mark'].ids,auraIds={85829}},
  ['deathknight.icebound']=false,['deathknight.shell']=false,['deathknight.vampiricBlood']=false,
 },dispels={}}
end
function S.Register(key,data) defaults();S.providers[key]=data end
function S.Specializations(class)
 class=class or (UnitClass and select(2,UnitClass('player')))
 return specs[class] or {}
end
function S.Specialization(class)
 local choices=S.Specializations(class)
 local selected,highest=nil,0
 local group=GetActiveTalentGroup and GetActiveTalentGroup()
 if GetTalentTabInfo then
  for i in ipairs(choices)do
   local _,_,spent=GetTalentTabInfo(i,nil,nil,group)
   local points=tonumber(spent)or 0
   if points>highest then highest=points;selected=i
   elseif points==highest then selected=nil end
  end
 end
 return selected
end
local debuffsByName
function S.EquivalentDebuffIDs(id)
 if equivalent[id] then return equivalent[id]end
 if not GetSpellInfo then return end
 if not debuffsByName then
  debuffsByName={}
  for spell,aliases in pairs(equivalent)do
   local name=GetSpellInfo(spell);if name then debuffsByName[name]=aliases end
  end
 end
 return debuffsByName[GetSpellInfo(id)]
end
function S.PreparationFamily(id)
 for _,key in ipairs(preparation)do
  local family=S.Family(key)
  if family then
   for _,spell in ipairs(family.ids)do if spell==id then return family,key end end
   for _,spell in ipairs(family.auraIds or {})do if spell==id then return family,key end end
  end
 end
end
function S.Available(id,provider)
 defaults()
 local data=S.providers[provider or S.Active()]
 for key,family in pairs(data and data.families or {})do
  if family==false then
   local original=standard[key]
   for _,spell in ipairs(original and (original.casts or original.ids)or{})do
    if spell==id then return end
   end
  end
 end
 if GetSpellInfo then return GetSpellInfo(id)end
end
function S.Active()
 local profile=E.Settings('spellRules')
 if profile.provider=='Standard' or profile.provider=='Epoch' or S.providers[profile.provider] then return profile.provider end
 local realm=GetRealmName and (GetRealmName() or ''):lower() or ''
 return (realm=='glittermurk' or realm:find('epoch',1,true)) and 'Epoch' or 'Standard'
end
function S.ResourceCost(spell)
 if not GetSpellInfo then return end
 -- The 3.3.5 API returns cost and power type in slots four and six.
 local name,_,icon,cost,_,power=GetSpellInfo(spell)
 if not name then return end
 if C_Spell and C_Spell.GetSpellPowerCost then
  local costs=C_Spell.GetSpellPowerCost(spell)
  -- A single-resource budget is only meaningful for a single cost.
  if type(costs)=='table'and #costs==1 then cost,power=costs[1].cost,costs[1].type
  elseif type(costs)=='table'and #costs>1 then cost,power=nil,nil end
 end
 if type(cost)~='number'or type(power)~='number'then cost,power=nil,nil end
 return cost,power,name,icon
end
function S.Family(key,provider)
 defaults()
 local data=S.providers[provider or S.Active()]
 local family=data and data.families and data.families[key]
 if family~=nil then return family or nil end
 return standard[key]
end
function S.EachFamily(provider)
 defaults()
 local data=S.providers[provider]
 local all={}
 for key in pairs(standard)do all[key]=S.Family(key,provider)end
 for key in pairs(data and data.families or{})do all[key]=S.Family(key,provider)end
 return all
end
function S.InvalidateSpellbook()
 learnedByName,learnedSlots=nil,nil
end
local function watchSpellbook()
 if bookDriver or not CreateFrame then return end
 bookDriver=CreateFrame('Frame')
 for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','SPELLS_CHANGED','LEARNED_SPELL_IN_TAB','PLAYER_TALENT_UPDATE'})do
  bookDriver:RegisterEvent(event)
 end
 bookDriver:SetScript('OnEvent',S.InvalidateSpellbook)
end
function S.Spellbook(refresh)
 if refresh then S.InvalidateSpellbook()end
 if learnedByName then return learnedByName,learnedSlots end
 watchSpellbook()
 local known,slots={},{}
 local book=BOOKTYPE_SPELL or 'spell'
 local function add(slot)
  if not GetSpellName then return end
  local name,rank=GetSpellName(slot,book)
  if not name then return end
  local link=GetSpellLink and GetSpellLink(slot,book)
  local id=type(link)=='string'and tonumber(link:match('spell:(%d+)'))
  rank=rank or ''
  local number=tonumber(rank:match('%d+'))or 0
  local entry=known[name]or{ranks={},name=name}
  entry.ranks[rank]=slot
  slots[#slots+1]={id=id,name=name,number=number}
  if not entry.number or number>=entry.number then
   entry.highest,entry.number,entry.rank,entry.id,entry.index=rank,number,number,id,slot
  end
  known[name]=entry
  return true
 end
 if GetNumSpellTabs and GetSpellTabInfo and (GetNumSpellTabs()or 0)>0 then
  for tab=1,GetNumSpellTabs()do
   local _,_,offset,count=GetSpellTabInfo(tab)
   for slot=(offset or 0)+1,(offset or 0)+(count or 0)do add(slot)end
  end
 else
  for slot=1,1024 do if not add(slot)then break end end
 end
 learnedByName,learnedSlots=known,slots
 return known,slots
end
function S.Known(ids,known)
 known=known or S.Spellbook()
 for _,id in ipairs(ids or {})do
  local ready=IsSpellKnown and IsSpellKnown(id)
  if ready==true or ready==1 then return true end
  local name=GetSpellInfo(id)
  if name and known[name] then return true end
 end
 return false
end
function S.Dispels(class,known,provider)
 defaults()
 local data=S.providers[provider or S.Active()]
 local types=data and data.dispels and data.dispels[class]
 if types==nil then types=dispels[class] end
 local result={}
 for _,rule in ipairs(types or {})do
  if S.Known(rule[2],known)then result[rule[1]]=true end
 end
 return result
end
function S.IsMine(caster)
 return caster=='player' or caster and UnitIsUnit(caster,'player')
end
end

-- Missing buffs, active effects, conditions and spell cooldowns tracked from client events.
do
local E=EpochModsStormscion;local M=E.PlayerAuras
local T={groups={},models={},order={},known={},learnedSpells={},auraPool={},byName={},byID={},ready=false};M.Trackers=T
local WHITE=[[Interface\Buttons\WHITE8X8]]
local missingRim={edgeFile=WHITE,edgeSize=1}
local WHITE_COLOR={1,1,1}
local groupKeys={'missing','procs','priorityDebuffs','triggers','cooldowns'}
local auraGroups={'missing','procs'}
local running={}
local function hasActions(item)
 local cfg=T.cfg
 return (cfg.sounds and ((tonumber(item.startSound)or 0)>0 or (tonumber(item.endSound)or 0)>0))
  or (cfg.emotes and ((item.startEmote and item.startEmote~='') or (item.endEmote and item.endEmote~='')))
end
local sampleSpells={168,6673,774,5277}
local weaponReminders={
 {slot=16,setting='mainHandEnchant',name='Missing main-hand enchant'},
 {slot=17,setting='offHandEnchant',name='Missing off-hand enchant'},
}
local weaponTypes={INVTYPE_WEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_WEAPONOFFHAND=true,INVTYPE_2HWEAPON=true}
local function copy(v)if type(v)~='table'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end
T.Copy=copy
local defaults={effect=2,sounds=true,emotes=true,separateCooldowns=false,hideOtherForms=false,cooldownThresholdEnabled=true,cooldownThreshold=10,
 missing={enabled=true,visibility=2,size=24,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=1,opacity=53,showDuration=false,x=-225,y=155,
  mainHandEnchant=false,offHandEnchant=false,partyCoverage=true,items={}},
 procs={enabled=true,visibility=1,size=33,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,showDuration=false,showCooldowns=false,
  autoExtraAttacks=false,autoEquipmentProcs=false,x=0,y=-170,
  items={}},
 priorityDebuffs={enabled=false,visibility=1,size=28,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,x=0,y=-92,items={}},
 triggers={enabled=false,visibility=1,size=30,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,x=0,y=-128,items={}},
 cooldowns={enabled=true,visibility=1,size=33,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,showDuration=true,x=0,y=-218,items={}}}
T.defaults=defaults
function T.CooldownPlacement(cfg)
 local mode=tonumber(cfg.cooldownPlacement)
 if mode==1 or mode==2 or mode==3 then return mode end
 if cfg.separateCooldowns then return cfg.cooldowns.enabled and 3 or 1 end
 return cfg.procs.showCooldowns and 2 or 1
end
function T.GroupEnabled(cfg,key)
 if key=='cooldowns'then return T.CooldownPlacement(cfg)==3 end
 return cfg[key].enabled
end
local function trackerHidden(group)
 return group.hidden==true or (tonumber(group.opacity)or 100)<=0
end
function T.GroupLabel(key)
 if key=='missing'then return 'Missing buff tracker' end
 if key=='cooldowns'then return 'Cooldown tracker' end
 if key=='priorityDebuffs'then return 'Priority Debuffs' end
 if key=='triggers'then return 'Triggers' end
 return 'Buff and proc tracker'
end
local families={[1243]={21562},[14752]={27681},[976]={27683},[1126]={21849},[1459]={23028},[20554]={26297,26296},
 [2825]={32182},[32182]={2825}}
local feralFaerieFire=16857
local rules=E.SpellRules
local coverageFamilies={{1126,21849},{467},{1243,21562},{14752,27681},{976,27683},{1459,23028},
 {19740,25782},{19742,25894},{20217,25898},{20911,25899}}
local coverageNames,coverageByID,coverageSets,empty={},{},{},{}
local groupMembers={}
local groupPrefix,groupSize
local function partyNames(spell,id)
 local family,key
 if rules then family,key=rules.PreparationFamily(id)end
 if not family then return coverageNames[spell]end
 local data=coverageSets[key]
 if not data then
  data={names={},ids={}};coverageSets[key]=data
  local function add(spellID)
   local name=GetSpellInfo(spellID)
   if name then data.names[name]=true;coverageNames[name]=data.names end
   data.ids[spellID]=true;coverageByID[spellID]=true
  end
  for _,rank in ipairs(family.ids)do add(rank)end
  for _,rank in ipairs(family.auraIds or {})do add(rank)end
 end
 return data.names,data.ids
end
-- Mutually exclusive choices in preset missing-buff groups satisfy the same reminder.
-- Keep this separate from spell-rank aliases and apply it only to preset entries.
local substitutes={
 [6673]={469},[19740]={19742,20217,20911,25782,25894,25898,25899},
 [21084]={20164,20165,20166,20375,31801,53736},[13165]={13163,5118,13159,13161,20043,34074,61846},
 [324]={52127,974},[168]={7302,6117,30482},[687]={706,28176},
}
local effects=E.AlertEffects
T.SoundOptions,T.SoundPaths,T.PlaySound=effects.SoundOptions,effects.SoundPaths,effects.PlaySound
local function class()return select(2,UnitClass('player'))end
function T.TriggerThreshold(item)
 return math.floor(math.max(1,math.min(100,tonumber(item.threshold)or 20)))
end
function T.PriorityPresets()
 local result={}
 for index,choice in ipairs(rules and rules.Specializations(class())or{})do
  local name=GetTalentTabInfo and GetTalentTabInfo(index)
  result[index]={name or choice[1],unpack(choice[2])}
 end
 return result
end
local function merge(t,s)for k,v in pairs(s)do if t[k]==nil then t[k]=copy(v)elseif type(v)=='table'and type(t[k])=='table'and k~='items'then merge(t[k],v)end end end
function T.GroupDefaults(key,preset)
 if not defaults[key]then return end
 local g=copy(defaults[key])
 preset=preset or(E.TrackerPreset and E.TrackerPreset())
 g.items=preset and preset[key]or{}
 if key=='priorityDebuffs'and (not preset or not preset[key])and class()=='DRUID'and GetSpellInfo(feralFaerieFire)then
  g.items={{id=feralFaerieFire,flash=false}}
 end
 g.enabled=#g.items>0
 if key=='missing'then g.flashEnabled=false end
 if key=='cooldowns'then g.initialized=true end
 return g
end
local function removeBuiltInSurge(cfg)
 if cfg.surgeDefaultRemoved then return end
 cfg.surgeDefaultRemoved=true
 for i=#cfg.procs.items,1,-1 do
  local item=cfg.procs.items[i]
  if item.id==33151 and item.flash==true and item.startSound==4 then
   local n=0;for _ in pairs(item)do n=n+1 end
   if n==3 then table.remove(cfg.procs.items,i)end
  end
 end
 for i=#cfg.cooldowns.items,1,-1 do
  local item=cfg.cooldowns.items[i]
  if item.id==33151 and next(item)=='id'and next(item,'id')==nil then table.remove(cfg.cooldowns.items,i)end
 end
end
function T.Settings()
 local s=E.Settings('auras')
 if not s.trackers then
  local preset=E.TrackerPreset and E.TrackerPreset()
  local cfg={sounds=false,emotes=false}
  for _,key in ipairs(groupKeys)do cfg[key]=T.GroupDefaults(key,preset)end
  cfg.separateCooldowns=cfg.cooldowns.enabled
  s.trackers=cfg
 end
 local missing=s.trackers.missing
 if missing and missing.flashEnabled==nil then
  missing.flashEnabled=false
  for _,item in ipairs(missing.items or{})do if item.flash~=false then missing.flashEnabled=true;break end end
 end
 local cfg=s.trackers
 if not cfg.priorityDebuffs then cfg.priorityDebuffs=T.GroupDefaults('priorityDebuffs')end
 if not cfg.triggers then cfg.triggers=T.GroupDefaults('triggers')end
 merge(cfg,defaults)
 removeBuiltInSurge(cfg)
 if T.CooldownPlacement(cfg)==3 and not cfg.cooldowns.initialized then
  local cooldowns,procs=cfg.cooldowns,cfg.procs
  for _,key in ipairs({'visibility','size','scale','perLine','limit','gap','growth','wrap','align','opacity','x'})do
   cooldowns[key]=procs[key]
  end
  cooldowns.y=procs.y-(procs.size+procs.gap+12)*procs.scale
  for _,item in ipairs(procs.items)do
   if not item.castOnly then
    cooldowns.items[#cooldowns.items+1]={id=item.id,class=item.class,enabled=item.enabled,showIcon=item.showIcon,color=copy(item.color)}
   end
  end
  cooldowns.initialized=true
 end
 return cfg
end
function T.ClassItems(key)
 local result={};for _,item in ipairs(T.Settings()[key].items)do if not item.class or item.class==class()then result[#result+1]=item end end;return result
end
function T.RebuildKnown(force)
 if rules then
  T.known=rules.Spellbook(force)
  T.learnedSpells=T.known
  return
 end
 if T.knownReady and not force then return end;T.knownReady=true
 for k in pairs(T.known)do T.known[k]=nil end
 for k in pairs(T.learnedSpells)do T.learnedSpells[k]=nil end
 if GetSpellName then for i=1,1024 do
  local name,rank=GetSpellName(i,BOOKTYPE_SPELL or'spell');if not name then break end
  T.known[name]=true
  local number=tonumber((rank or''):match('%d+'))or 0
  local old=T.learnedSpells[name]
  if not old or number>=old.rank then T.learnedSpells[name]={index=i,rank=number,name=name}end
 end end
end
local function names(item)
 local r={};local name,_,texture=GetSpellInfo(item.id);if name then r[name]=true end
 for _,id in ipairs(families[item.id]or{})do local n=GetSpellInfo(id);if n then r[n]=true end end
 if item.reminderFamily then
  for _,id in ipairs(substitutes[item.id]or{})do local n=GetSpellInfo(id);if n then r[n]=true end end
 end
 return r,name,texture
end
function T.Compile()
 local cfg=T.Settings();T.cfg=cfg
 coverageNames,coverageByID,coverageSets={},{},{}
 if not rules then
  for _,family in ipairs(coverageFamilies)do
   local names={}
   for _,id in ipairs(family)do local name=GetSpellInfo(id);if name then names[name]=true;coverageNames[name]=names end end
  end
 end
 local feralName=GetSpellInfo(feralFaerieFire)
 T.priorityByName={}
 T.hasFeralPriority=false
 T.weaponReminders={};T.weaponCheckAt=0
 if cfg.hideOtherForms and not E.AuraCooldownForms and LoadAddOn and not InCombatLockdown()then LoadAddOn('StormUISpellRanks')end
 for _,key in ipairs(groupKeys)do
  local old=T.models[key]or{};local result={};T.models[key]=result;T.order[key]={}
  if key=='missing'and T.listeningWeapons then
   for _,spec in ipairs(weaponReminders)do
    if cfg.missing[spec.setting]then
     local model={group=key,weaponSlot=spec.slot,name=spec.name,item={},alpha=0,duration=0,expires=0}
     T.weaponReminders[#T.weaponReminders+1]=model
     T.order[key][#T.order[key]+1]=model
    end
   end
  end
  if key~='cooldowns'or T.CooldownPlacement(cfg)==3 then
  for _,item in ipairs(T.ClassItems(key))do
   local model=old[item.id]or{alpha=0,active=false,duration=0,expires=0};result[item.id]=model
   model.item=item;model.names,model.name,model.icon=names(item);model.id=item.id;model.group=key
   if key=='priorityDebuffs'then
    model.feralOnly=feralName and model.name==feralName
    T.hasFeralPriority=T.hasFeralPriority or model.feralOnly
    model.priorityLearned,model.priorityCooldownUntil,model.prioritySpellSlot=nil,nil,nil
    for _,id in ipairs(rules and rules.EquivalentDebuffIDs(item.id)or {})do
     local name=GetSpellInfo(id);if name then model.names[name]=true end
    end
    for name in pairs(model.names)do
     local matches=T.priorityByName[name]
     if not matches then matches={};T.priorityByName[name]=matches end
     matches[#matches+1]=model
    end
   end
   model.partyNames,model.partyAuraIDs=nil,nil
   if key=='missing'then
    local names,ids=partyNames(model.name,item.id)
    model.auraIDs=ids
    if cfg.missing.partyCoverage~=false then model.partyNames,model.partyAuraIDs=names,ids end
   end
   model.coverage,model.selfMissing=nil,nil
   model.active=false;model.cooldownUntil=nil;model.pendingEnd=nil;model.startFired=true;model.initial=true
   model.formRules=cfg.hideOtherForms and E.AuraCooldownForms and E.AuraCooldownForms[item.id]
   T.order[key][#T.order[key]+1]=model
  end end
 end
end
-- Map localized form names to the installed client's DBC form IDs. Form
-- indexes alone shift when a character learns another stance.
local formSpells={[1]=768,[2]=33891,[3]=783,[4]=1066,[5]=5487,[8]=9634,
 [13]=51713,[16]=2645,[17]=2457,[18]=71,[19]=2458,[22]=47241,[27]=40120,
 [28]=15473,[29]=33943,[30]=1784,[31]=24858,[32]=20711}
local formNames
local function updateForm()
 T.formLow,T.formHigh,T.formID=0,0,nil
 local filter=T.cfg.hideOtherForms and E.AuraCooldownForms
 if not filter and not (T.listeningPriority and T.hasFeralPriority and InCombatLockdown())then return end
 if not formNames then
  formNames={}
  for id,spell in pairs(formSpells)do local name=GetSpellInfo(spell);if name then formNames[name]=id end end
 end
 local id=GetShapeshiftFormID and GetShapeshiftFormID()
 if (not id or id==0)and GetShapeshiftForm and GetShapeshiftFormInfo then
  local index=GetShapeshiftForm()
  if index and index>0 then id=formNames[select(2,GetShapeshiftFormInfo(index))]end
 end
 if filter and class()=='ROGUE' then
  local dance=GetSpellInfo(51713)
  if IsStealthed and IsStealthed()then id=30
  elseif dance and UnitBuff('player',dance)then id=13 end
 end
 T.formID=id
 if not filter then return end
 if type(id)=='number'and id>=1 and id<=64 then
  if id<=32 then T.formLow=2^(id-1)else T.formHigh=2^(id-33)end
 end
end
local function cooldownAllowed(model)
 local r=model.formRules
 if not r or not bit then return true end
 local low,high=T.formLow or 0,T.formHigh or 0
 if bit.band(r[3],low)~=0 or bit.band(r[4],high)~=0 then return false end
 if r[1]==0 and r[2]==0 or bit.band(r[1],low)~=0 or bit.band(r[2],high)~=0 then return true end
 -- Some talents lift a stance restriction. An affirmative usability
 -- result is enough to keep a legal spell visible.
 return model.name and IsUsableSpell and IsUsableSpell(model.name)==true
end
local function refreshCooldowns()
 if not T.listeningCooldowns or not GetSpellCooldown then return end
 local now=GetTime()
 local gcdStart,gcdLength=GetSpellCooldown(61304)
 local key=T.CooldownPlacement(T.cfg)==3 and'cooldowns'or'procs'
 for _,model in ipairs(T.order[key])do
  model.cooldownUntil=nil
  local learned=model.name and T.learnedSpells[model.name]
  if learned and model.item.enabled~=false and model.item.showIcon~=false and not model.item.castOnly then
   local start,duration,enabled=GetSpellCooldown(learned.index,BOOKTYPE_SPELL or'spell')
   if start and start>0 and duration and duration>1.5 and enabled~=0 and start+duration>now
      and not(start==gcdStart and gcdLength and math.abs(duration-gcdLength)<.01)then
    model.cooldownUntil=start+duration
   end
  end
 end
end
local function emit(model,phase)
 if T.previewUntil or T.silent or not E.ModuleEnabled('auras')or not T.cfg[model.group].enabled then return end
 local item=model.item;local prefix=phase=='finish'and'end'or'start'
 if T.cfg.sounds then T.PlaySound(item[prefix..'Sound'])end
 if T.cfg.emotes then effects.PlayEmote(item[prefix..'Emote'])end
end
local function learned(model)
 if not model.name then return false end
 if T.known[model.name]then return true end
 local known=IsSpellKnown and IsSpellKnown(model.id)
 return known==true or known==1
end
local function cacheBuffs()
 for key in pairs(T.byID)do T.byID[key]=nil end;for key in pairs(T.byName)do T.byName[key]=nil end
 for i=1,80 do
  local name,_,icon,count,_,duration,expires,caster,_,_,id=UnitBuff('player',i);if not name then break end
  local a=T.auraPool[i]or{};T.auraPool[i]=a
  a.name=name;a.icon=icon;a.count=count or 0;a.duration=tonumber(duration)or 0;a.expires=tonumber(expires)or 0;a.own=caster=='player'
  if not T.byName[name]or a.own then T.byName[name]=a end;if id then T.byID[id]=a end
 end
end
local function match(model,now)
 local a=T.byID[model.id]
 if not a and model.auraIDs then for id in pairs(model.auraIDs)do if T.byID[id]then a=T.byID[id];break end end end
 if not a then for name in pairs(model.names)do if T.byName[name]then a=T.byName[name];break end end end
 return a and(a.duration<=0 or a.expires>now)and a or nil
end
local function updateGroupMembers(changed)
 local raid=GetNumRaidMembers and GetNumRaidMembers()or 0
 local prefix=raid>0 and 'raid'or 'party'
 local count=raid>0 and math.min(raid,40)or math.min(GetNumPartyMembers and GetNumPartyMembers()or 0,4)
 if prefix~=groupPrefix or count~=groupSize then
  groupPrefix,groupSize=prefix,count
  groupMembers={};changed=nil
 end
 local index=changed and tonumber(changed:match('^'..prefix..'(%d+)$'))
 if changed and (not index or index>count)then return next(groupMembers)~=nil end
 for i=index or 1,index or count do
  local unit=prefix..i
  local name=not UnitIsUnit(unit,'player')and UnitName(unit)
  local present=name and (not UnitIsConnected or UnitIsConnected(unit))and
   (not UnitIsVisible or UnitIsVisible(unit))and not UnitIsDeadOrGhost(unit)
  local member=groupMembers[i]
  if present then
   if not member then member={unit=unit,buffs={}};groupMembers[i]=member end
   local guid=UnitGUID and UnitGUID(unit)
   member.name,member.guid=name,guid
   local buffs=member.buffs
   for key in pairs(buffs)do buffs[key]=nil end
   for j=1,80 do
    local aura,_,_,_,_,_,expires,_,_,_,id=UnitBuff(unit,j)
    if not aura then break end
    if coverageNames[aura]then buffs[aura]=expires or 0 end
    if id and coverageByID[id]then buffs[id]=expires or 0 end
   end
  elseif member then groupMembers[i]=nil end
 end
 return next(groupMembers)~=nil
end
local ignoredRecipients={}
function T.BuffRecipientIgnored(model,guid)
 local ignored=ignoredRecipients[model.name]
 return ignored and guid and ignored[guid]==true
end
function T.IgnoreBuffRecipient(model,unit)
 local guid=UnitGUID and UnitGUID(unit)
 if not guid then return false end
 local ignored=ignoredRecipients[model.name]
 if not ignored then ignored={};ignoredRecipients[model.name]=ignored end
 ignored[guid]=true
 T.Scan(true)
 return true
end
local function groupCoverage(model,now,playerGUID)
 local coverage=model.partyState
 if not coverage then coverage={missing={},covered={},targets={}};model.partyState=coverage end
 local missing,covered,targets=coverage.missing,coverage.covered,coverage.targets
 for i=#missing,1,-1 do missing[i]=nil end
 for i=#covered,1,-1 do covered[i]=nil end
 for i=#targets,1,-1 do targets[i]=nil end
 local selfHas
 for id in pairs(model.partyAuraIDs or empty)do
  local a=T.byID[id]
  if a and (a.duration<=0 or a.expires>now)then selfHas=true;break end
 end
 for name in pairs(model.partyNames)do
  local a=T.byName[name]
  if a and (a.duration<=0 or a.expires>now)then selfHas=true;break end
 end
 local ignoreSelf=T.BuffRecipientIgnored(model,playerGUID)
 model.selfMissing=not ignoreSelf and not selfHas
 if not ignoreSelf then
  if selfHas then covered[1]='You'else missing[1]='You'end
 end
 for i=1,groupSize do
  local member=groupMembers[i]
  if member and not T.BuffRecipientIgnored(model,member.guid)then
   local has
   for id in pairs(model.partyAuraIDs or empty)do
    local expires=member.buffs[id]
    if expires and (expires==0 or expires>now)then has=true;break end
   end
   for name in pairs(model.partyNames)do
    local expires=member.buffs[name]
    if expires and (expires==0 or expires>now)then has=true;break end
   end
   local list=has and covered or missing
   list[#list+1]=member.name
   if not has then targets[#targets+1]=member end
  end
 end
 return coverage
end
local function update(model,a,wanted,now,baseline)
 local was=model.active;local resume=model.pendingEnd~=nil
 if wanted then
  model.active=true;model.pendingEnd=nil
  model.duration=a and a.duration or 0;model.expires=a and a.expires or 0;model.count=a and a.count or 0;model.texture=a and a.icon or model.icon
  if not was and not resume then
   model.startFired=true
   if not baseline and not model.initial and (model.group~='procs'or not model.item.castOnly)then emit(model,'start')end
  end
 elseif was then model.active=false;model.duration=0;model.expires=0;model.pendingEnd=now+.15 end
 model.initial=false
end
local targetHealth=E.CPA.TargetHealth
local triggerModels={}
local function updateTriggers(_,announce)
 if #triggerModels==0 then return end
 local hp,max=targetHealth.health,targetHealth.maximum
 local active=hp and max and E.ModuleEnabled('auras')and not UnitIsDeadOrGhost('player')
 local changed,now
 for _,model in ipairs(triggerModels)do
  local wanted=not not(active and hp*100<max*model.threshold)
  if wanted~=model.active or model.initial then
   now=now or GetTime()
   update(model,nil,wanted,now,not announce)
   changed=true
  end
 end
 if changed and announce~=nil then T.Render(now)end
end
local function syncTriggers()
 if not targetHealth then return end
 for i=#triggerModels,1,-1 do triggerModels[i]=nil end
 local spec=rules and running.triggers and rules.Specialization(class())
 for _,model in ipairs(T.order.triggers or empty)do
  local item=model.item
  if running.triggers and item.enabled~=false and item.showIcon~=false and learned(model)
     and (not item.triggerSpec or item.triggerSpec==spec)
     and (not trackerHidden(T.cfg.triggers)or hasActions(item))then
   model.threshold=T.TriggerThreshold(item)
   triggerModels[#triggerModels+1]=model
  elseif model.active then
   model.active=false;model.pendingEnd=nil
  end
 end
 targetHealth.Listen('spellTriggers',#triggerModels>0 and updateTriggers or nil,true)
end
local priorityPresent={}
local priorityExpires,priorityCooldownWake
local feralForms={[1]=true,[5]=true,[8]=true}
local function priorityTarget()
 return not not(InCombatLockdown()and E.ModuleEnabled('auras')and not UnitIsDeadOrGhost('player')and UnitExists('target')
  and UnitCanAttack('player','target')and not UnitIsDeadOrGhost('target'))
end
local function refreshPrioritySpells(now)
 local models=T.order.priorityDebuffs
 local fight=InCombatLockdown()
 local gcdStart,gcdDuration,gcd
 local book=BOOKTYPE_SPELL or 'spell'
 local changed
 for _,model in ipairs(models)do
  local previous=model.priorityCooldownUntil
  model.priorityLearned,model.priorityCooldownUntil,model.prioritySpellSlot=nil,nil,nil
  if fight and model.item.enabled~=false and model.item.showIcon~=false and learned(model)then
   local known=T.learnedSpells[model.name]
   local slot=known and known.index
   model.priorityLearned,model.prioritySpellSlot=true,slot
   if GetSpellCooldown then
    if gcd==nil then
     gcdStart,gcdDuration=GetSpellCooldown(61304)
     gcd=not not(gcdStart and gcdStart>0 and gcdDuration and gcdDuration>0 and gcdStart+gcdDuration>now)
    end
    local start,duration,enabled=GetSpellCooldown(slot or model.name,slot and book or nil)
    local onGlobalCooldown=gcd and start and duration and math.abs(gcdStart-start)<.01 and math.abs(gcdDuration-duration)<.01
    if start and start>0 and duration and duration>0 and enabled~=0 and enabled~=false and start+duration>now
       and not onGlobalCooldown and (gcdDuration~=nil or duration>1.5)then
     model.priorityCooldownUntil=start+duration
    end
   end
  end
  if previous~=model.priorityCooldownUntil then changed=true end
 end
 return changed
end
local function priorityHasPower(model)
 if not IsUsableSpell then return false end
 local slot=model.prioritySpellSlot
 local usable,shortPower
 if slot then usable,shortPower=IsUsableSpell(slot,BOOKTYPE_SPELL or 'spell')end
 if usable==nil and shortPower==nil then shortPower=select(2,IsUsableSpell(model.name))end
 return shortPower~=true and shortPower~=1
end
local function scanPriorityDebuffs(now,baseline,onlyIfChanged)
 local target=priorityTarget()
 local models=T.order.priorityDebuffs
 local watching,changed,expires
 for _,model in ipairs(models)do
  local deadline=model.priorityCooldownUntil
  local eligible=target and model.priorityLearned and (not model.feralOnly or feralForms[T.formID])
   and (not trackerHidden(T.cfg.priorityDebuffs) or hasActions(model.item))
   and priorityHasPower(model)
  local cooling=deadline and deadline>now
  local check=not not(eligible and not cooling)
  if check~=model.checkTarget then changed=true;model.checkTarget=check end
  if check then watching=true end
  if eligible and cooling then expires=math.min(expires or deadline,deadline)end
 end
 T.priorityTarget=target
 if onlyIfChanged and not changed and priorityCooldownWake==expires then return end
 priorityCooldownWake=expires
 priorityExpires=expires
 for model in pairs(priorityPresent)do priorityPresent[model]=nil end
 if watching then
  for i=1,80 do
   local name,_,_,_,_,_,expires,_,_,_,id=UnitDebuff('target',i)
   if not name then break end
   if not expires or expires<=0 or expires>now then
    local matches=T.priorityByName[name]
    if matches then
     for _,model in ipairs(matches)do
      if model.checkTarget then
       priorityPresent[model]=true
       if expires and expires>now then priorityExpires=math.min(priorityExpires or expires,expires)end
      end
     end
    elseif id then
     local model=T.models.priorityDebuffs[id]
     if model and model.checkTarget then
      priorityPresent[model]=true
      if expires and expires>now then priorityExpires=math.min(priorityExpires or expires,expires)end
     end
    end
   end
  end
 end
 for _,model in ipairs(models)do
  update(model,nil,model.checkTarget and not priorityPresent[model],now,baseline or not model.checkTarget)
  if not model.checkTarget then model.alpha,model.fadeTarget,model.pendingEnd=0,0,nil end
 end
 return true
end
local function updateWeaponReminders(now,visible)
 local equipped,pending=false,false
 if visible then
  for _,model in ipairs(T.weaponReminders)do
   local link=GetInventoryItemLink('player',model.weaponSlot)
   if link~=model.weaponLink or model.weaponPending then
    local equipType=link and select(9,GetItemInfo(link))
    model.weaponLink=link
    model.weaponPending=link and equipType==nil
    model.weaponEquipped=weaponTypes[equipType]==true
    model.icon=model.weaponEquipped and GetInventoryItemTexture('player',model.weaponSlot)
   end
   equipped=equipped or model.weaponEquipped
   pending=pending or model.weaponPending
  end
 end
 local main,off
 if equipped then
  local hasMain,_,_,hasOff=GetWeaponEnchantInfo()
  main,off=hasMain and hasMain~=0,hasOff and hasOff~=0
 end
 for _,model in ipairs(T.weaponReminders)do
  local present=off
  if model.weaponSlot==16 then present=main end
  update(model,nil,visible and model.weaponEquipped and not present,now,true)
 end
 -- Inventory events handle swaps and applications. Check periodically for
 -- expiry or charges running out, which can be silent on the original client.
 T.weaponCheckAt=(equipped or pending)and now+1 or math.huge
end
local equippedProcs,autoModels,autoOrder={},{},{}
local autoItem={flash=false}
local extraIcon=[[Interface\Icons\Ability_MeleeDamage]]
local procEvents={SPELL_DAMAGE=true,SPELL_MISSED=true,SPELL_HEAL=true,SPELL_ENERGIZE=true,
 SPELL_DRAIN=true,SPELL_LEECH=true,SPELL_AURA_APPLIED=true,SPELL_AURA_REFRESH=true,SPELL_AURA_APPLIED_DOSE=true}
local function syncProcEvents()
 local wanted=T.listeningExtraAttacks or not not(T.listeningEquipment and next(equippedProcs))
 if wanted==T.listeningProcs then return end
 local update=wanted and T.driver.RegisterEvent or T.driver.UnregisterEvent
 if update then update(T.driver,'COMBAT_LOG_EVENT_UNFILTERED')end
 T.listeningProcs=wanted
end
local function indexProcSpells(entries,id)
 local spells=entries[id]
 if spells then for _,spell in ipairs(spells)do equippedProcs[spell]=true end end
end
local function refreshEquipment()
 for spell in pairs(equippedProcs)do equippedProcs[spell]=nil end
 local catalogue=T.listeningEquipment and E.EquipmentProcSpells
 if catalogue then
  for slot=1,19 do
   local link=GetInventoryItemLink and GetInventoryItemLink('player',slot)
   local item,enchant
   if link then item,enchant=link:match('item:(%d+):(%d*)')end
   item=tonumber(item)or GetInventoryItemID and GetInventoryItemID('player',slot)
   indexProcSpells(catalogue.items,item)
   indexProcSpells(catalogue.enchants,tonumber(enchant))
  end
 end
 syncProcEvents()
end
local function autoProc(id,name,now,extra,aura)
 local manual=T.models.procs[id]
 if manual and (manual.active or manual.item.enabled==false or manual.item.showIcon==false)then return end
 local m=autoModels[id]
 if not m then
  if #autoOrder>=20 then return end
  local spell,_,icon=GetSpellInfo(id)
  m={id=id,name=spell or name or 'Extra attacks',icon=icon or extraIcon,spellLink=spell~=nil,
   item=autoItem,group='procs',alpha=0,automatic=true}
  autoModels[id]=m;autoOrder[#autoOrder+1]=m
 elseif not aura and (m.aura or m.active and now-m.triggered<.12 and (not extra or (m.count or 0)>=extra))then return end
 m.duration=aura and aura.duration or 2
 m.expires=aura and aura.expires or now+m.duration
 m.texture=aura and aura.icon or m.icon
 m.count=aura and aura.count or extra or (m.active and m.count)or 0
 m.active=true;m.aura=aura and true or nil;m.triggered=now
 if extra then m.extraAttack=true end
 return true
end
local function scanAutoProcs(now,enabled)
 if enabled and T.listeningEquipment then
  for id,a in pairs(T.byID)do
   if equippedProcs[id]and a.own and a.duration>0 and a.expires>now then autoProc(id,a.name,now,nil,a)end
  end
 end
 for _,m in ipairs(autoOrder)do
  if not enabled or not (m.extraAttack and T.cfg.procs.autoExtraAttacks or equippedProcs[m.id])
     or m.aura and not (T.byID[m.id]and T.byID[m.id].own)then m.active=false end
 end
end
local function onAutoProc(event,source,_,_,_,id,name,_,amount)
 if not T.ready or not T.listeningProcs or not id then return end
 local extra=event=='SPELL_EXTRA_ATTACKS'and tonumber(amount)
 if not ((extra and extra>0 and T.cfg.procs.autoExtraAttacks)or equippedProcs[id]and (procEvents[event]or extra and extra>0))then return end
 if not source or source~=UnitGUID('player')or UnitIsDeadOrGhost('player')then return end
 local now=GetTime()
 if autoProc(id,name,now,extra and extra>0 and extra or nil)then T.Render(now)end
end
function T.Scan(baseline,changed)
 if not T.ready then return end
 updateForm()
 local now=GetTime()
 local enabled=E.ModuleEnabled('auras')and not UnitIsDeadOrGhost('player')
 if enabled and (not changed or changed=='player')and(running.missing or running.procs)then cacheBuffs()end
 local playerGUID=running.missing and UnitGUID and UnitGUID('player')
 local party
 if enabled and T.listeningParty then
  for _,model in pairs(T.models.missing)do
   if model.partyNames and model.item.enabled~=false and learned(model)
      and (not trackerHidden(T.cfg.missing) or hasActions(model.item))then party=updateGroupMembers(changed);break end
  end
 end
 for _,key in ipairs(auraGroups)do
  local active=enabled and running[key]
  local hidden=trackerHidden(T.cfg[key])
  for _,model in pairs(T.models[key])do
   local allowed=active and (not hidden or hasActions(model.item))
   local a=allowed and match(model,now)
   local wanted=allowed and model.item.enabled~=false
   if key=='missing'then
    wanted=wanted and learned(model)
    model.coverage=wanted and party and model.partyNames and groupCoverage(model,now,playerGUID)or nil
    if model.coverage then wanted=wanted and #model.coverage.missing>0
    else
     model.selfMissing=not not(wanted and not a and not T.BuffRecipientIgnored(model,playerGUID))
     wanted=model.selfMissing
    end
    a=nil
   else wanted=wanted and a~=nil end
   update(model,a,wanted,now,baseline)
  end
 end
 if T.listeningEquipment or #autoOrder>0 then scanAutoProcs(now,enabled)end
 if T.listeningPriority then
  if not changed then refreshPrioritySpells(now);scanPriorityDebuffs(now,baseline)
  elseif changed=='player'then scanPriorityDebuffs(now,baseline,true)end
 end
 updateTriggers()
 T.Render(now)
end
local function show(f,value)if value then if not f:IsShown()then f:Show()end elseif f:IsShown()then f:Hide()end end
local function icon(h,key)
 local b=CreateFrame('Button',nil,h);b.icon=b:CreateTexture(nil,'ARTWORK')
 if key=='missing'then
  b.icon:SetPoint('TOPLEFT',b,'TOPLEFT',1,-1);b.icon:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-1,1)
  b.icon:SetTexCoord(.07,.93,.07,.93)
  b:SetBackdrop(missingRim)
  b:SetBackdropBorderColor(1,.78,.32,1)
  b.goldEffect=false
 else
  b.icon:SetAllPoints(b)
  b.glow=b:CreateTexture(nil,'OVERLAY')
  b.glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
  b.glow:SetBlendMode('ADD')
  b.glow:SetPoint('TOPLEFT',b,'TOPLEFT',-5,5);b.glow:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',5,-5)
  b.glow:SetVertexColor(1,.8,.25,.65)
  b.glow:Hide()
 end
 b.count=b:CreateFontString(nil,'OVERLAY');b.count:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',0,0)
 b.time=b:CreateFontString(nil,'OVERLAY');b.time:SetPoint('CENTER',b,'CENTER',0,0)
 b:SetScript('OnEnter',function(self)if T.ShowTooltip then T.ShowTooltip(self,self.model)elseif self.model and GameTooltip then GameTooltip:SetOwner(self,'ANCHOR_RIGHT');if GameTooltip.SetHyperlink then GameTooltip:SetHyperlink('spell:'..self.model.id)else GameTooltip:SetText(self.model.name)end;GameTooltip:Show()end end)
 b:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end);b:Hide();return b
end
local function holder(key)
 local h=CreateFrame('Frame','StormUITracker'..key,UIParent);h.buttons={};h:SetMovable(true);h:SetClampedToScreen(true)
 h.handle=CreateFrame('Button',nil,h);h.handle:SetSize(140,18);h.handle:SetPoint('BOTTOMLEFT',h,'TOPLEFT',0,2);h.handle:SetBackdrop({bgFile=WHITE});h.handle:SetBackdropColor(.1,.25,.35,.85)
 local fs=h.handle:CreateFontString(nil,'OVERLAY');E.CPA.Font(fs,10,'OUTLINE');fs:SetPoint('CENTER');h.handle.label=fs
 h.handle:RegisterForDrag('LeftButton');h.handle:SetScript('OnDragStart',function()if M.unlocked then h:StartMoving()end end)
 h.handle:SetScript('OnDragStop',function()
  h:StopMovingOrSizing();local x,y=h:GetCenter();local px,py=UIParent:GetCenter()
  local scale=h.setupScale or 1
  T.cfg[key].x=x*scale-px-(h.centerDX or 0)*scale;T.cfg[key].y=y*scale-py-(h.centerDY or 0)*scale;T.Render(GetTime())
 end);h.handle:Hide();h:Hide();return h
end
local function anchor(h,g,width,height)
 if h.stormLayoutDragging then return end
 local scale=math.max(.25,math.min(2,tonumber(g.scale)or 1))
 if h.anchorX==g.x and h.anchorY==g.y and h.anchorGrowth==g.growth and h.anchorWrap==g.wrap and h.anchorAlign==g.align and h.anchorSize==g.size and h.anchorWidth==width and h.anchorHeight==height and h.anchorScale==scale then return end
 if scale~=1 or h.setupScale then h:SetScale(scale);h.setupScale=scale~=1 and scale or nil end
 h.anchorScale=scale
 h.anchorX,h.anchorY,h.anchorGrowth,h.anchorWrap,h.anchorAlign,h.anchorSize,h.anchorWidth,h.anchorHeight=g.x,g.y,g.growth,g.wrap,g.align,g.size,width,height
 local horizontal=g.growth<=2;local main=g.align==2 and'CENTER'or(g.align==3 and'END'or'START')
 local point,dx,dy
 if horizontal then
  local side=main=='CENTER'and''or((main=='START')==(g.growth==1)and'LEFT'or'RIGHT')
  point=(g.wrap==2 and'BOTTOM'or'TOP')..side;dx=0;dy=g.wrap==2 and-g.size/2 or g.size/2
 else
  local side=main=='CENTER'and''or((main=='START')==(g.growth==3)and'BOTTOM'or'TOP')
  point=side..(g.wrap==1 and'LEFT'or'RIGHT');dx=g.wrap==1 and-g.size/2 or g.size/2;dy=0
 end
 h:ClearAllPoints();h:SetPoint(point,UIParent,'CENTER',g.x/scale+dx,g.y/scale+dy)
 h.centerDX=dx+(point:find('LEFT')and width/2 or point:find('RIGHT')and-width/2 or 0)
 h.centerDY=dy+(point:find('BOTTOM')and height/2 or point:find('TOP')and-height/2 or 0)
end
local function layoutSamples(h,key,count)
 if not h.layoutSamples then
  h.layoutSamples={}
  for i,id in ipairs(sampleSpells)do
   local name,_,icon=GetSpellInfo(id)
   h.layoutSamples[i]={id=id,name=name,icon=icon,alpha=1,group=key,item={flash=false},cooling=key=='cooldowns'}
  end
 end
 return h.layoutSamples,math.min(count,#sampleSpells)
end
local function phase(m,now,wanted)
 local target=wanted and 1 or 0
 if m.fadeTarget==target and m.alpha==target then return false end
 if m.fadeTarget~=target then m.fadeFrom=m.alpha or 0;m.fadeTarget=target;m.fadeStarted=now end
 local t=math.min(1,math.max(0,(now-(m.fadeStarted or now))/.18));t=t*t*(3-2*t)
 m.alpha=(m.fadeFrom or target)+(target-(m.fadeFrom or target))*t
 return t<1
end
local function animate(wanted)
 wanted=not not wanted
 if (not not T.animating)==wanted then return end
 T.animating=wanted
 T.driver:SetScript('OnUpdate',wanted and T.OnUpdate or nil)
end
function T.Render(now)
 if not T.ready then return end
 local colorCountdown=E.Cooldowns and E.Cooldowns.SetCountdownColor
 local alive,cooldownDelay=false,nil;local preview=T.previewUntil and T.previewUntil>now
 if T.listeningPriority and priorityExpires then
  if now>=priorityExpires then scanPriorityDebuffs(now,false)end
  if priorityExpires then cooldownDelay=priorityExpires-now end
 end
 local threshold=T.cfg.cooldownThresholdEnabled and (tonumber(T.cfg.cooldownThreshold)or 10)
 if T.previewUntil and not preview then T.previewUntil,T.previewGroup=nil,nil end
 local dead=UnitIsDeadOrGhost('player')
 local enabled=E.ModuleEnabled('auras')and not dead
 if T.listeningWeapons then
  local g=T.cfg.missing
  local visible=enabled and not trackerHidden(g) and(g.visibility~=2 or not InCombatLockdown())
  if visible~=T.weaponVisible or now>=T.weaponCheckAt then
   T.weaponVisible=visible;updateWeaponReminders(now,visible)
  end
  if T.weaponCheckAt<math.huge then cooldownDelay=math.min(cooldownDelay or math.huge,T.weaponCheckAt-now)end
 end
 for _,key in ipairs(groupKeys)do
  local h=T.groups[key]
  local sample=preview and (not T.previewGroup or T.previewGroup==key)
  if h and T.GroupEnabled(T.cfg,key)then
  local g=T.cfg[key];local combat=InCombatLockdown()
  local allowed=enabled and (key~='priorityDebuffs'and (g.visibility~=2 or not combat)
   or key=='priorityDebuffs'and (combat or sample))
  local cooldownOnly=key=='cooldowns'
  local combined=key=='procs'and T.CooldownPlacement(T.cfg)==2
  local arranging=sample and E.Setup and E.Setup.layoutEditing
  local static=sample and E.Setup and (arranging or E.Setup.layoutOverview or T.previewGroup)
  local hidden=trackerHidden(g)
  local draw=not hidden or arranging
  local display=h.display or{};h.display=display;local n=0
  local ordered=T.order[key]
  for i=1,#ordered+(key=='procs'and #autoOrder or 0)do
   local model=ordered[i]or autoOrder[i-#ordered];local item=model.item
   if model then
    if model.active and key=='procs'and model.duration>0 then
     local delay=model.expires-now
     if delay<=0 then
      if model.automatic then model.active=false else update(model,nil,false,now,false)end
     else cooldownDelay=math.min(cooldownDelay or delay,delay)end
    end
    if model.pendingEnd then
     if now>=model.pendingEnd then model.pendingEnd=nil;if not dead then emit(model,'finish')end else alive=true end
    end
    local remaining=(model.cooldownUntil or 0)-now
    local cooling=(cooldownOnly or combined)and not sample and not model.active and remaining>0 and cooldownAllowed(model)
    local eligible=draw and allowed and item.enabled~=false and item.showIcon~=false
    if model.automatic then
     local manual=T.models.procs[model.id]
     eligible=eligible and not sample and not (manual and manual.active)
    end
    model.cooling=(cooldownOnly and sample)or(cooling and (not threshold or remaining<threshold))
    local wanted=eligible and(sample or model.cooling or model.active)and n<g.limit
    if eligible and cooling then
     -- Hidden cooldowns only need a render when the threshold is crossed.
     local delay
     if not model.cooling then delay=remaining-threshold+.001
     elseif wanted then delay=.20 end
     if delay and (not cooldownDelay or delay<cooldownDelay)then cooldownDelay=delay end
    end
    if static or not draw then model.alpha=wanted and 1 or 0;model.fadeTarget=nil
    elseif phase(model,now,wanted)then alive=true end
    if wanted or(model.alpha or 0)>.001 then n=n+1;display[n]=model end
   end
  end
  if static and allowed and n==0 then
   local examples
   examples,n=layoutSamples(h,key,g.limit)
   for i=1,n do display[i]=examples[i]end
  end
  for i=#display,n+1,-1 do display[i]=nil end
  for i,model in ipairs(display)do
   local b=h.buttons[i]or icon(h,key);h.buttons[i]=b;b.model=model
   local path=model.texture or model.icon or'Interface\\Icons\\INV_Misc_QuestionMark';if b.texturePath~=path then b.icon:SetTexture(path);b.texturePath=path end
   local tint=model.item.color or WHITE_COLOR
   local dim=model.cooling and .58 or 1
   local r,gc,bl=tint[1]*dim,tint[2]*dim,tint[3]*dim
   if b.tintR~=r or b.tintG~=gc or b.tintB~=bl then b.icon:SetVertexColor(r,gc,bl,1);b.tintR,b.tintG,b.tintB=r,gc,bl end
   if b.desaturated~=model.cooling then
    if b.icon.SetDesaturated then b.icon:SetDesaturated(not not model.cooling)end
    b.desaturated=model.cooling
   end
   if b.fontEpoch~=T.fontEpoch then E.CPA.Font(b.count,12,'OUTLINE');E.CPA.Font(b.time,12,'OUTLINE');b.fontEpoch=T.fontEpoch end
   local coverage=not sample and model.coverage
   local missingCount=coverage and #coverage.missing or 0
   local needsBuff=missingCount>0
   local count=needsBuff and missingCount or (model.count or 0)>1 and model.count or ''
   if b.countText~=count then b.count:SetText(count);b.countText=count end
   if b.needsBuff~=needsBuff then
    if needsBuff then b.count:SetTextColor(1,.7,.27)else b.count:SetTextColor(1,1,1)end
    b.needsBuff=needsBuff
   end
   local remaining=sample and (T.previewUntil==math.huge and 15 or T.previewUntil+10-now)
    or math.max(0,(model.cooling and model.cooldownUntil or model.expires)-now)
   local bucket=not model.weaponSlot and(g.showDuration or combined and model.cooling)and math.ceil(remaining)or 0
   if b.timeBucket~=bucket then local text=bucket>0 and M.FormatDuration(remaining)or'';b.time:SetText(text);b.timeBucket=bucket end
   if bucket>0 and colorCountdown then colorCountdown(b.time,remaining)end
   local effect=not model.cooling and model.item.flash~=false and(key~='missing'or T.cfg.missing.flashEnabled~=false)and T.cfg.effect or 1;local pulse=1
   if effect==2 and not static then pulse=.55+.45*(.5+.5*math.cos(now*math.pi*2));alive=true end
   if b.glow then show(b.glow,effect==3 or needsBuff)
   elseif b.goldEffect~=(effect==3)then
    b.goldEffect=effect==3
    b:SetBackdropBorderColor(1,b.goldEffect and .91 or .78,b.goldEffect and .56 or .32,1)
   end
   local alpha=hidden and 0 or model.alpha*g.opacity/100*pulse
   if b.appliedAlpha~=alpha then b:SetAlpha(alpha);b.appliedAlpha=alpha end
   show(b,not hidden and alpha>0)
   if model.active and model.duration>0 and not static and bucket>0 then
    local delay=remaining-bucket+1
    cooldownDelay=math.min(cooldownDelay or delay,delay)
   end
  end
  for i=n+1,#h.buttons do show(h.buttons[i],false)end
  local width,height=M.LayoutGrid(h,n,g)
  anchor(h,g,width,height)
  show(h,arranging or not hidden and allowed and(n>0 or M.unlocked or sample));show(h.handle,M.unlocked)
 end end
 for i=#autoOrder,1,-1 do
  local m=autoOrder[i]
  if not m.active and m.alpha==0 then autoModels[m.id]=nil;table.remove(autoOrder,i)end
 end
 if preview and T.previewUntil<math.huge then alive=true end
 T.elapsed=0
 T.updateInterval=alive and math.min(.02,cooldownDelay or .02)or cooldownDelay
 animate(T.updateInterval~=nil)
end
function T.OnUpdate(_,delta)
 T.elapsed=(T.elapsed or 0)+delta;if T.elapsed<(T.updateInterval or .02)then return end;T.elapsed=0;T.Render(GetTime())
end
function T.ApplySettings()
 if M.CombatTimers then M.CombatTimers.Apply()end
 T.failed=nil;T.applying=true
 T.fontEpoch=(T.fontEpoch or 0)+1
 T.cfg=T.Settings()
 local moduleEnabled=E.ModuleEnabled('auras')
 local enabled=moduleEnabled and(T.cfg.missing.enabled or T.cfg.procs.enabled or T.cfg.priorityDebuffs.enabled
  or T.cfg.triggers.enabled or T.GroupEnabled(T.cfg,'cooldowns'))
 if T.SyncEvents then T.SyncEvents(not not enabled)end
 if not enabled and not T.ready then T.applying=nil;return true end
 T.RebuildKnown();T.Compile()
 autoModels,autoOrder={},{};refreshEquipment()
 refreshCooldowns()
 if not moduleEnabled or T.previewGroup and not T.GroupEnabled(T.cfg,T.previewGroup)then T.previewUntil,T.previewGroup=nil,nil end
 for _,key in ipairs(groupKeys)do
  if moduleEnabled and T.GroupEnabled(T.cfg,key)then
   T.groups[key]=T.groups[key]or holder(key)
   T.groups[key].handle.label:SetText('Move '..T.GroupLabel(key):lower())
  elseif T.groups[key]then
   T.groups[key]:Hide()
   for _,m in pairs(T.models[key])do m.alpha=0;m.fadeTarget=0;m.active=false;m.pendingEnd=nil end
  end
 end
 T.ready=true
 T.applying=nil
 syncTriggers()
 T.Scan(true)
 return T.ready,T.failed
end
function T.Preview(key)
 if not T.ready then T.ApplySettings()end
 if not T.ready or key and not(T.cfg[key]and T.GroupEnabled(T.cfg,key))then return false end
 T.previewGroup=key
 T.previewUntil=E.Setup and E.Setup.holdPreview and math.huge or GetTime()+5;T.Render(GetTime())
 return true
end
function T.StopPreview()T.previewUntil,T.previewGroup=nil,nil;if T.ready then T.Render(GetTime())end end
function T.OnCast(name,id)
 if not T.ready or T.previewUntil or not E.ModuleEnabled('auras')or not running.procs then return end
 local now=GetTime()
 for _,m in pairs(T.models.procs)do if m.item.enabled~=false and m.item.castOnly and(m.id==id or m.names[name])then
  if not m.lastCast or now-m.lastCast>=.5 then m.lastCast=now;emit(m,'start')end
 end end
end
T.driver=CreateFrame('Frame')
local trackerEvents={'PLAYER_ENTERING_WORLD','UNIT_AURA','UNIT_FLAGS','PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','SPELLS_CHANGED','UPDATE_SHAPESHIFT_FORM','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','UNIT_SPELLCAST_SUCCEEDED'}
local priorityPowerEvents={UNIT_MANA=true,UNIT_RAGE=true,UNIT_ENERGY=true,UNIT_FOCUS=true,UNIT_RUNIC_POWER=true,UNIT_DISPLAYPOWER=true}
T.driver:RegisterEvent('PLAYER_LOGIN')
function T.SyncEvents(active)
 local cfg=T.cfg
 for _,key in ipairs(groupKeys)do
  local group=cfg[key]
  local needed=active and T.GroupEnabled(cfg,key)
  if needed and trackerHidden(group) then
   needed=false
   if key~='cooldowns'then
    for _,item in ipairs(group.items)do
     if item.enabled~=false and (not item.class or item.class==class())and hasActions(item)then needed=true;break end
    end
   end
  end
  running[key]=needed
 end
 local priority=false
 if running.priorityDebuffs then
  for _,item in ipairs(cfg.priorityDebuffs.items)do
   if item.enabled~=false and item.showIcon~=false and (not item.class or item.class==class())
      and (not trackerHidden(cfg.priorityDebuffs) or hasActions(item))then priority=true;break end
  end
 end
 if priority~=T.listeningPriority then
  local register=priority and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if register then
   register(T.driver,'PLAYER_TARGET_CHANGED');register(T.driver,'UNIT_HEALTH')
   for event in pairs(priorityPowerEvents)do register(T.driver,event)end
  end
  T.listeningPriority=priority
  if not priority then priorityExpires,priorityCooldownWake=nil,nil;T.priorityTarget=false end
 end
 local cooldowns=(running.cooldowns
  or T.CooldownPlacement(cfg)==2 and running.procs and not trackerHidden(cfg.procs))or false
 local watchCooldowns=cooldowns or priority
 if watchCooldowns~=T.watchCooldowns then
  local update=watchCooldowns and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if update then update(T.driver,'SPELL_UPDATE_COOLDOWN')end
  T.watchCooldowns=watchCooldowns
 end
 T.listeningCooldowns=cooldowns
 local showProcs=running.procs and not trackerHidden(cfg.procs)
 local gear=showProcs and cfg.procs.autoEquipmentProcs or false
 T.listeningExtraAttacks=showProcs and cfg.procs.autoExtraAttacks or false
 local missing=T.cfg.missing
 local coverage=not not(running.missing and missing.partyCoverage~=false)
 if coverage~=T.listeningParty then
  local register=coverage and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if register then register(T.driver,'PARTY_MEMBERS_CHANGED');register(T.driver,'RAID_ROSTER_UPDATE');register(T.driver,'UNIT_CONNECTION')end
  T.listeningParty=coverage
  if not coverage then groupMembers={};groupPrefix,groupSize=nil,nil end
 end
 local weapons=not not(running.missing and not trackerHidden(missing) and(missing.mainHandEnchant or missing.offHandEnchant)
  and GetWeaponEnchantInfo and GetInventoryItemLink and GetInventoryItemTexture and GetItemInfo)
 local watchInventory=gear or weapons
 if watchInventory~=T.listeningInventory then
  local update=watchInventory and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if update then update(T.driver,'PLAYER_EQUIPMENT_CHANGED');update(T.driver,'UNIT_INVENTORY_CHANGED')end
  T.listeningInventory=watchInventory
 end
 T.listeningEquipment=gear;T.listeningWeapons=weapons
 syncProcEvents()
 running.priorityDebuffs=priority
 local triggers=not not(running.triggers and #cfg.triggers.items>0)
 if triggers~=T.listeningTriggers then
  local register=triggers and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if register then register(T.driver,'PLAYER_TALENT_UPDATE');register(T.driver,'ACTIVE_TALENT_GROUP_CHANGED')end
  T.listeningTriggers=triggers
 end
 active=not not(running.missing or running.procs or priority or cooldowns or triggers)
 if T.listening==active then return end
 local register=active and T.driver.RegisterEvent or T.driver.UnregisterEvent
 if register then for _,event in ipairs(trackerEvents)do register(T.driver,event)end end
 T.listening=active
end
T.driver:SetScript('OnEvent',function(_,event,unit,name,rank,lineID,id,...)
 if event=='PLAYER_LOGIN'then if T.driver.UnregisterEvent then T.driver:UnregisterEvent(event)end;T.loggedIn=true;if not T.ready then T.ApplySettings()end;return end
 if not T.loggedIn then return end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then onAutoProc(name,rank,...)
 elseif event=='PLAYER_TARGET_CHANGED'or event=='UNIT_HEALTH'then
  if T.listeningPriority and (event=='PLAYER_TARGET_CHANGED'or unit=='target'and T.priorityTarget~=priorityTarget())then
   local now=GetTime();scanPriorityDebuffs(now,false);T.Render(now)
  end
 elseif event=='PLAYER_EQUIPMENT_CHANGED'or event=='UNIT_INVENTORY_CHANGED'and unit=='player'then
  if T.listeningWeapons then T.weaponCheckAt=0 end
  if T.listeningEquipment then refreshEquipment();T.Scan(false)end
  if T.listeningWeapons and not T.listeningEquipment then T.Render(GetTime())end
 elseif event=='UNIT_AURA'or event=='UNIT_FLAGS'or event=='UNIT_CONNECTION'then
  if unit=='target'and T.listeningPriority then
   local now=GetTime();scanPriorityDebuffs(now,false);T.Render(now)
  elseif unit=='player'or T.listeningParty and unit and (unit:match('^party[1-4]$')or unit:match('^raid%d+$'))then
   T.Scan(false,UnitIsUnit(unit,'player')and 'player'or unit)
  end
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'then if unit=='player'then T.OnCast(name,id)end
 elseif event=='SPELL_UPDATE_COOLDOWN'then
  local priorityInCombat=T.listeningPriority and InCombatLockdown()
  if T.listeningCooldowns or priorityInCombat then
   local now=GetTime()
   refreshCooldowns()
   if priorityInCombat then
    local cooldownChanged=refreshPrioritySpells(now)
    scanPriorityDebuffs(now,false,not cooldownChanged)
   end
   T.Render(now)
  end
 elseif priorityPowerEvents[event]then
  if unit=='player'and T.listeningPriority and InCombatLockdown()then
   local now=GetTime()
   if scanPriorityDebuffs(now,false,true)then T.Render(now)end
  end
 elseif event=='SPELLS_CHANGED'or event=='PLAYER_TALENT_UPDATE'or event=='ACTIVE_TALENT_GROUP_CHANGED'then
  T.RebuildKnown(true);refreshCooldowns();syncTriggers();T.Scan(true)
 else
  if event=='PLAYER_ENTERING_WORLD'and T.listeningEquipment then refreshEquipment()end
  if event=='PLAYER_ENTERING_WORLD'and T.listeningWeapons then T.weaponCheckAt=0 end
  T.Scan(event=='PLAYER_ENTERING_WORLD')
 end
end)
local apply=M.ApplySettings
M.ApplySettings=function(...)local a,b=apply(...);if M.loggedIn then T.ApplySettings()end;return a,b end
local unlock=M.Unlock
M.Unlock=function(value)unlock(value);if T.ready then T.Render(GetTime())end end
local reset=M.ResetPositions
M.ResetPositions=function(...)local a,b=reset(...);if a~=false then for _,key in ipairs(groupKeys)do local g=T.Settings()[key];g.x,g.y,g.scale=defaults[key].x,defaults[key].y,1 end;if T.ready then T.Render(GetTime())end end;return a,b end
local preview,stop=M.Preview,M.StopPreview
M.Preview=function(value,...)
 if value==false then M.StopPreview();return false end
 local result=preview(value,...);if result~=false then T.Preview()end;return result
end
M.StopPreview=function(...)local result=stop(...);T.StopPreview();return result end
function T.Fail(message)
 T.failed='Aura trackers: '..tostring(message);T.ready=false;T.applying=nil;T.previewUntil,T.previewGroup=nil,nil
 animate(false)
 for _,h in pairs(T.groups)do h:Hide()end
 if T.SyncEvents then T.SyncEvents(false)end
 syncTriggers()
 if E.Print then E.Print(T.failed)end
 return false,T.failed
end
for _,name in ipairs({'ApplySettings','Scan','Render','OnCast'})do
 local native=T[name];T[name]=function(...)local ok,a,b=pcall(native,...);if not ok then return T.Fail(a)end;return a,b end
end
end

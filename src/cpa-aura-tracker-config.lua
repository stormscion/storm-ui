-- One shared spell-list editor; entry-specific actions live in a compact popup.
do
local E=EpochModsStormscion;local M=E.PlayerAuras;local T=M.Trackers
local A={BuiltinTimers={},flashEnabled=true};T.List=A
local function values(key)if T.defaults[key]and T.defaults[key].items then return T.ClassItems(key)end end
local function selected(key,index)local items=values(key);return items and items[index]end
local function save()return T.ApplySettings()end
function A.GetSettings()return A end
local function displayItem(key,item)
 local entry=T.Copy(item)
 local name,_,icon=GetSpellInfo(entry.id)
 entry.type,entry.name,entry.icon='spell',name,icon
 if key=='triggers'then entry.threshold=T.TriggerThreshold(entry)end
 return entry
end
function A.GetItems(key)
 local result={}
 for i,item in ipairs(values(key)or{})do result[i]=displayItem(key,item)end
 return result
end
function A.FindItem(key,id)
 for i,item in ipairs(values(key)or{})do
  if item.id==id then return i,displayItem(key,item)end
 end
end
function A.ItemName(item)
 return (item.enabled==false and'[off] 'or'')..(item.name or GetSpellInfo(item.id)or tostring(item.id))
  ..(item.threshold and (' · < %d%%'):format(item.threshold)or '')
end
function A.ItemColor(item)return item.color or{1,1,1}end
function A.ItemFlashEnabled(item)return item.flash~=false end
function A.AddSpell(key,id)
 id=tonumber(id);if not id or id<1 or id~=math.floor(id)or not GetSpellInfo(id)then return false,'Enter a spell ID available in this client.'end
 local items=T.Settings()[key].items;if #items>=40 then return false,'Use at most 40 entries per group.'end
 for _,item in ipairs(items)do if item.id==id or GetSpellInfo(item.id)==GetSpellInfo(id)then return false,'That spell or rank is already listed (possibly for another class).'end end
 items[#items+1]={id=id,flash=key~='cooldowns'and key~='priorityDebuffs'and key~='triggers',
  threshold=key=='triggers'and 20 or nil};return save()
end
local function priorityPresetOptions()
 local options={}
 for index,preset in ipairs(T.PriorityPresets())do
  options[#options+1]={value=index,label=preset[1]}
 end
 return options
end
function A.AddPriorityPreset(index)
 local preset=T.PriorityPresets()[index]
 if not preset then return false,'This specialization preset is unavailable.'end
 local group=T.Settings().priorityDebuffs
 local seen,pending={},{}
 for _,item in ipairs(group.items)do
  local name=GetSpellInfo(item.id);if name then seen[name]=true end
 end
 for i=2,#preset do
  local id=preset[i];local name
  if E.SpellRules then name=E.SpellRules.Available(id)else name=GetSpellInfo(id)end
  if name and not seen[name]then
   pending[#pending+1]={id=id,flash=false};seen[name]=true
  end
 end
 if #group.items+#pending>40 then return false,'Use at most 40 entries per group.'end
 for _,item in ipairs(pending)do group.items[#group.items+1]=item end
 if #group.items>0 then group.enabled=true end
 return save()
end
function A.RemoveItem(key,index)
 local item=selected(key,index);if not item then return false,'Entry no longer exists.'end
 local items=T.Settings()[key].items;for i,v in ipairs(items)do if v==item then table.remove(items,i);return save()end end
end
function A.MoveItem(key,index,step)
 if step~=1 and step~=-1 then return false,'Invalid priority move.'end
 local visible=values(key);local a,b=visible[index],visible[index+step];if not a or not b then return false,'Cannot move this entry further.'end
 local items=T.Settings()[key].items;local x,y
 for i,item in ipairs(items)do if item==a then x=i elseif item==b then y=i end end
 items[x],items[y]=items[y],items[x];return save()
end
function A.SetItemFlash(key,index,value)local item=selected(key,index);if not item then return false end;item.flash=not not value;return save()end
function A.SetItemColor(key,index,value)
 local item=selected(key,index);if not item then return false end
 if value then for i=1,3 do if type(value[i])~='number'or value[i]<0 or value[i]>1 then return false,'Invalid color.'end end end
 item.color=value and{value[1],value[2],value[3]}or nil;return save()
end
function A.SetAction(key,index,property,value)
 local item=selected(key,index);if not item then return false,'Entry no longer exists.'end
 local allowed={enabled=true,showIcon=true,castOnly=true,startSound=true,endSound=true,startEmote=true,endEmote=true,threshold=key=='triggers'}
 if not allowed[property]then return false,'Unknown entry option.'end
 if property=='startSound'or property=='endSound'then
  if type(value)~='number'or value~=math.floor(value)or value<0 or value>=#T.SoundOptions then return false,'Invalid sound.'end
 elseif property=='startEmote'or property=='endEmote'then
  if not E.AlertEffects.EmoteLabels[value]then return false,'Invalid emote.'end
 elseif property=='threshold'then
  if type(value)~='number'or value~=math.floor(value)or value<1 or value>100 then return false,'Enter a whole percentage from 1 to 100.'end
 elseif type(value)~='boolean'then return false,'Expected an on/off value.'end
 item[property]=value;return save()
end
function T.ResetGroup(key)
 local defaults=T.GroupDefaults(key)
 if not defaults then return false end
 T.Settings()[key]=defaults;return save()
end
local schema={title='Spell Tracking',noMaster=true,hideActions=true,hidePreview=true,focusSections=true,sections={}}
T.ListFields={}
local modes={'Auto (active spec)','General'}
for _,spec in ipairs(E.SpellRules and E.SpellRules.Specializations()or{})do modes[#modes+1]=spec[1]end
function T.RecommendationSpec()
 local mode=tonumber(T.Settings().recommendationSpec)or 1
 if mode>1 then return mode-2 end
end
local function recommendations()
 return E.ClassRecommendations and E.ClassRecommendations(T.RecommendationSpec())
end
local function addRecommended(group)
 if InCombatLockdown and InCombatLockdown()then return false,'Edit trackers outside combat.'end
 local preset=E.TrackerPreset and E.TrackerPreset(T.RecommendationSpec())
 if not preset then return false,'Class recommendations are unavailable.'end
 local cfg=T.Settings();local items=cfg[group].items
 local sources=preset[group]or{}
 local seen,pending={},{}
 for _,item in ipairs(items)do local name=GetSpellInfo(item.id);if name then seen[name]=true end end
 for _,item in ipairs(sources)do
  local name=GetSpellInfo(item.id)
  if name and not seen[name]then pending[#pending+1]=item;seen[name]=true end
 end
 if #pending==0 then return false,'No new recommendations to add.'end
 if #items+#pending>40 then return false,'Use at most 40 entries per group.'end
 for _,item in ipairs(pending)do items[#items+1]=item end
 if group=='cooldowns'then cfg.cooldownPlacement=3;cfg.cooldowns.initialized=true
 else cfg[group].enabled=true end
 return save()
end
local function addResourceBar()
 if InCombatLockdown and InCombatLockdown()then return false,'Edit Resources outside combat.'end
 local lanes=E.Resources and E.Resources.TimerLanes
 local items=E.ClassResourceItems and E.ClassResourceItems(T.RecommendationSpec())
 if not lanes or not lanes.AddLane or not items or #items==0 then return false,'No supported resource effects for this class.'end
 for _,key in ipairs(lanes.keys)do
  local current=lanes.GetItems(key)
  if current and #current==#items then
   local same=true
   for index,item in ipairs(items)do
    if current[index].id~=item.id or current[index].tag~=item.tag then same=false;break end
   end
   if same then return false,'A bar already tracks those effects.'end
  end
 end
 local side
 for _,direction in ipairs({'left','right'})do
  for _,target in ipairs(lanes.AddTargets(direction))do
   if target.count<target.max then side=direction;break end
  end
  if side then break end
 end
 if not side then return false,'Turn off a bar to make room.'end
 local ok,key=lanes.AddLane(side,nil,8,items)
 if not ok then return ok,key end
 if E.SelectConfigPage then E.SelectConfigPage('resources')end
 if E.OpenResourceDetails then E.OpenResourceDetails('lane',key)end
 return true
end
schema.sections[#schema.sections+1]={id='tracker_class_tools',title='Class & Spec',fields={
 {key='trackers.recommendationSpec',label='Specialization recommendations',type='select',options=modes,default=1},
 {label='Suggested utility',type='readout',readoutHeight=31,readout=function()
  local data=recommendations();local names={}
  for _,id in ipairs(data and (data.utility or data.base.portrait)or{})do
   local name=E.SpellRules and E.SpellRules.Available(id)
   if name then names[#names+1]=name end
  end
  return #names>0 and table.concat(names,', ')or 'Choose a specialization to see its utilities.'
 end},
 {type='action',label='Add missing buff suggestions',method=function()return addRecommended('missing')end},
 {type='action',label='Add buff and proc suggestions',method=function()return addRecommended('procs')end},
 {type='action',label='Add priority debuff suggestions',method=function()return addRecommended('priorityDebuffs')end},
 {type='action',label='Add cooldown suggestions',method=function()return addRecommended('cooldowns')end},
 {type='action',label='Add recommended Resources bar',visible=function()
  return E.ModuleEnabled('resources') and E.Resources and E.Resources.TimerLanes
 end,method=addResourceBar},
 {type='action',label='Add spec utility ring',visible=function()
  local data=recommendations();return data and data.utility and E.RadialRings and E.RadialRings.AddStarterPack
 end,method=function()
  local data=recommendations()
  local ok,message=E.RadialRings.AddStarterPack(data.label..' utility',T.RecommendationSpec())
  if not ok then return ok,message end
  if E.SelectConfigPage then E.SelectConfigPage('rings')end
  return true
 end},
}}
table.insert(schema.sections,1,{id='tracker_effects',title='Tracker effects and alerts',collapsible=false,fields={
 {key='trackers.effect',label='Selected icon effect',type='select',options={'None','Soft pulse','Gold edge'},default=2},
 {key='trackers.sounds',label='Enable configured tracker sounds',type='toggle',default=true},
 {key='trackers.emotes',label='Enable configured tracker emotes',type='toggle',default=true},
 {key='trackers.hideOtherForms',label='Hide cooldowns for other forms or stances',type='toggle',default=false,
  tooltip='Hide cooldown icons for spells that require a different form or stance. Their timers continue while hidden.'},
 {key='trackers.cooldownPlacement',label='Spell cooldown placement',type='select',options={'Off','With procs','Own row'},default=1,
  getDefault=function()return T.CooldownPlacement(T.Settings())end,
  tooltip='Choose where spell cooldowns appear. Switching preserves both spell lists and their positions.'},
 {key='trackers.cooldownThresholdEnabled',label='Only show cooldowns near completion',type='toggle',
  default=T.defaults.cooldownThresholdEnabled,visible=function()return T.CooldownPlacement(T.Settings())>1 end},
 {key='trackers.cooldownThreshold',label='Show below (seconds)',type='range',default=T.defaults.cooldownThreshold,min=1,max=120,step=1,
  visible=function()local cfg=T.Settings();return T.CooldownPlacement(cfg)>1 and cfg.cooldownThresholdEnabled end}}})
for _,key in ipairs({'missing','procs','priorityDebuffs','triggers','cooldowns'})do
 local key=key;local d=T.defaults[key];local prefix='trackers.'..key..'.'
 local cooldown=key=='cooldowns'
 local title=T.GroupLabel(key)
 local section={id='tracker_'..key,title=title,collapsible=false,fields={}}
 if cooldown then section.visible=function()return T.CooldownPlacement(T.Settings())==3 end end
 local function field(name,label,kind,a,b,step,options)
  local f={key=prefix..name,label=label,type=kind or'toggle',default=d[name],min=a,max=b,step=step or 1,options=options};section.fields[#section.fields+1]=f;return f
 end
 if not cooldown then field('enabled',key=='triggers'and'Enable triggers'or'Enable this tracker group')end
 if key=='procs'then
  local extra=field('autoExtraAttacks','Track extra attack procs automatically')
  extra.tooltip='Shows an icon and the number of bonus attacks when the player gains them.'
  local gear=field('autoEquipmentProcs','Track equipment procs automatically')
  gear.tooltip='Shows recognized chance effects from equipped weapons, enchants, armor, and trinkets. Active buffs use their remaining duration.'
 end
 if key~='priorityDebuffs'then field('visibility','Visibility','select',nil,nil,nil,{'Always','Outside combat'})end
 if key=='missing'then
  field('partyCoverage','Show group buff reminders').tooltip='Counts party or raid members who need a tracked buff. Click to buff an eligible player in range outside combat.'
  section.fields[#section.fields+1]={type='action',label='Bind auto-buffs',
   tooltip='Hover a spell in the Auto-buff row and press a key. Delete clears it. Outside combat each press tries that spell, then unbound buffs in tracker order.',
   action=function()
    if InCombatLockdown()then return false,'Bind buffs outside combat.'end
    if not T.BuffBindings()then return false,'Enable the missing buff tracker and add a learned buff first.'end
    return E.Interface.StartQuickBind()
   end}
  field('flashEnabled','Flash missing buffs','toggle')
  field('mainHandEnchant','Remind me to enchant my main hand').tooltip='Show a reminder when your main-hand weapon has no temporary enchant.'
  field('offHandEnchant','Remind me to enchant my off hand').tooltip='Show a reminder when your off-hand weapon has no temporary enchant.'
 end
 section.fields[#section.fields+1]={type='action',label='Arrange '..title:lower(),arrange='tracker_'..key,toolbar=true,
  tooltip='Move the tracker and edit icon size, spacing, growth and other display options on its frame.',
  visible=function()return T.GroupEnabled(T.Settings(),key)end}
 local help=key=='missing'and'Reminders stay visible for learned buffs while shapeshifted. '
  or key=='priorityDebuffs'and'In combat, learned spells appear when their own cooldown is ready, you have enough power, and their debuff is missing from your target. Faerie Fire (Feral) requires Cat, Bear, or Dire Bear Form. '
  or key=='triggers'and'Learned spells show below their target-health threshold. '
  or cooldown and'Learned spells appear dimmed while on cooldown, including while their effects are active. '
  or'Active player buffs from any caster. '
 T.ListFields[key]={type='spelllist',label='Tracked spells',laneKey=key,listAPI=function()return A end,module='auras',
  listHeader='Priority and actions',help=help..(cooldown and'Dots open entry settings.'or'Dots open entry actions. Flash uses the shared icon effect.'),
  noFlash=cooldown,
  presetOptions=key=='priorityDebuffs'and priorityPresetOptions or nil,
  applyPreset=key=='priorityDebuffs'and A.AddPriorityPreset or nil,
  editItem=function(group,index)if E.OpenTrackerActions then E.OpenTrackerActions(group,index)end end}
 if key=='triggers'then
  section.searchText='conditions target health execute kill shot hammer of wrath drain soul shadow word death threshold'
  section.fields[#section.fields+1]=T.ListFields[key]
 else
  section.fields[#section.fields+1]={type='action',label='Edit spells',action=function()
   if E.SpellEffects then return E.SpellEffects.Open(key=='priorityDebuffs'and 2 or 1,nil,nil,key)end
  end}
 end
 section.fields[#section.fields+1]={type='action',label=key=='triggers'and'Reset to class defaults'or'Reset this tracker group',
  tooltip=key=='triggers'and'Replaces your trigger list and layout with the class defaults.'or nil,
  method=function()T.ResetGroup(key)end}
 schema.sections[#schema.sections+1]=section
end
for i,title in ipairs({'Buff: Spells','Debuff: Spells'})do
 local kind=i
 schema.sections[#schema.sections+1]={id='tracker_spells_'..i,title=title,fields={},
  searchText=i==1 and'Spell tracking procs buff reminders resource timer bar aura colors tint strength priority cooldown' or
   'Spell tracking priority debuffs Faerie Fire resource timer bar aura colors tint strength priority cooldown',
  buildContent=function(page)return E.SpellEffects.Build(page,kind)end}
end
for _,section in ipairs(schema.sections)do
 for _,field in ipairs(section.fields)do field.module='auras'end
end
schema.note='Track buffs, procs, missing target debuffs, and spell cooldowns.'
E.CPA.schemas.auraTrackers=schema
end

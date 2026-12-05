do
local E=EpochModsStormscion
local S,C=E.ConditionalColors,E.CPA
local id=S.id
local defaultTint={1,.3,.85}
local choices={
 {'Health',1,1}, {'Any power',2,1}, {'Mana',2,2}, {'Rage',2,3}, {'Focus',2,4},
 {'Energy',2,5}, {'Runic power',2,6}, {'Cast bar',3,1}, {'Shield',4,1},
}
local choiceNames={}
for i,choice in ipairs(choices)do choiceNames[i]=choice[1]end
local function ruleIndex(cfg,key)
 for i,value in ipairs(cfg.order)do if value==key then return i end end
end
local function tintChoice(rule)
 for i,choice in ipairs(choices)do
  if rule.bar==choice[2]and(rule.bar~=2 or (rule.power or 1)==choice[3])then return i end
 end
 return 1
end
S.TintChoices=choiceNames
S.TintChoice=tintChoice
function S.SetTintChoice(rule,value)
 local choice=choices[value]
 if not choice then return false end
 rule.bar,rule.power=choice[2],choice[3]
 return true
end
function S.OpenConfig()
 E.OpenConfig()
 return E.SelectConfigSection('auraTrackers','tracker_colors')
end
function S.AddRuleForSpell(spell,filter,tint)
 local cfg=S.Settings()
 if #cfg.order>=S.maxRules then return false,'Remove a rule to add another.'end
 local i=1
 while cfg.rules['user'..i]do i=i+1 end
 local key='user'..i
 local rule={enabled=true,spell=tostring(spell),bar=1,filter=filter or 1,
  power=1,strength=100,color=C.Copy(defaultTint)}
 if tint then S.SetTintChoice(rule,tint)end
 cfg.rules[key]=rule
 cfg.order[#cfg.order+1]=key
 return true,key,rule
end
function S.MoveRule(key,delta)
 local cfg=S.Settings()
 local index=ruleIndex(cfg,key)
 local nextIndex=index and index+delta
 if not nextIndex or not cfg.order[nextIndex]then return end
 cfg.order[index],cfg.order[nextIndex]=cfg.order[nextIndex],cfg.order[index]
 S.ApplySettings()
end
function S.RemoveRule(key)
 local cfg=S.Settings()
 local index=ruleIndex(cfg,key)
 if not index then return end
 cfg.rules[table.remove(cfg.order,index)]=nil
 S.ApplySettings()
end
local debuffs={
 {key='debuff.enabled',label='Tint health by debuff type',type='toggle',default=false,
  tooltip='Blends onto health after an aura rule. Magic, Curse, Disease and Poison apply in that order.'},
 {key='debuff.strength',label='Tint strength (%)',type='range',min=0,max=100,step=1,default=25},
}
for _,entry in ipairs(S.debuffs)do
 debuffs[#debuffs+1]={key='debuff.'..entry[1],label=entry[1]..' tint',type='color',default=entry[2],rgbOnly=true}
end
for i=2,#debuffs do debuffs[i].visibleWhen={key='debuff.enabled',equals=true}end
local colors={id='tracker_colors',title='Global: Bar colors',fields={
   {key='enabled',label='Enable bar colors',type='toggle',default=true,
    tooltip='Enables spell tints, debuff type colors, and target health colors.'},
   {type='separator',label='Target health'},
   {key='targetHealth.enabled',label='Color targets below 20% health',type='toggle',default=true,
    tooltip='Tints the health bar on the target frame and the selected enemy’s nameplate.'},
   {key='targetHealth.color',label='Below 20% health color',type='color',rgbOnly=true,default=S.targetHealthDefault,
    visibleWhen={key='targetHealth.enabled',notEquals=false}},
   {type='separator',label='Debuff type colors'},
}}
for _,field in ipairs(debuffs)do colors.fields[#colors.fields+1]=field end
for _,field in ipairs(colors.fields)do field.module=id end
local trackers=C.schemas.auraTrackers
if trackers then trackers.sections[#trackers.sections+1]=colors end
S.OpenTargetHealth=S.OpenConfig
if C.RegisterModule then C.RegisterModule(id,S)end
if E.Profiles then E.Profiles.RegisterDefaults(id,{enabled=true})end
end

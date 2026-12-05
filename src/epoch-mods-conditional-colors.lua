-- One aura scan and rule evaluation for the player displays that use conditional colors.
do
local E=EpochModsStormscion
local S={};E.ConditionalColors=S
S.id='conditionalColors'
S.bars={'Health','Power','Cast','Shield'}
S.maxRules=12
S.debuffs={
 {'Magic',{.2,.6,1}}, {'Curse',{.6,0,1}}, {'Disease',{.6,.4,0}}, {'Poison',{0,.6,0}},
}
local powerTypes={[2]=0,[3]=1,[4]=2,[5]=3,[6]=6}
local legacySlots={{'health',1},{'mana',2},{'druidRage',2,3},{'druidEnergy',2,5},{'shield',4}}
local surfaces,states,compiled,seenTypes={},{},{},{}
local requested={}
local helpful,harmful,driver,palette
local watching,feedsAuras,animated,formRules
S.targetHealthDefault={.88,.29,.63}
local targetHealth=E.CPA and E.CPA.TargetHealth
local targetRGB={}
local targetColor
local function paintTarget()
 local client=surfaces.playerframe
 if client and client.paintTarget then client.paintTarget()end
end
function S.TargetHealthColor(guid)
 if targetColor and targetHealth.lowGUID and (not guid or guid==targetHealth.lowGUID)then return targetColor end
end
function S.ApplyTargetHealthColor(cfg)
 if not targetHealth then return end
 cfg=cfg or S.Settings()
 local tint=cfg.targetHealth
 local active=cfg.enabled~=false and (not tint or tint.enabled~=false)
  and (E.ModuleEnabled('playerframe')or E.ModuleEnabled('nameplates'))
 if active then
  local r,g,b=E.CPA.Color(tint and tint.color,S.targetHealthDefault)
  targetRGB.r,targetRGB.g,targetRGB.b=r,g,b
  targetColor=targetRGB
 else targetColor=nil end
 targetHealth.Listen('conditionalColors',active and paintTarget or nil)
 paintTarget()
end
local function copyColor(color,default)
 color=type(color)=='table'and color or default
 return {color.r or color[1],color.g or color[2],color.b or color[3]}
end
local function strength(rule,default)
 return math.max(0,math.min(1,(tonumber(rule.strength)or default)/100))
end
S.Strength=strength
function S.PowerType(option)return powerTypes[option]end
function S.WatchesPower()return formRules end

function S.Settings()
 local cfg=E.Settings(S.id)
 cfg.rules=cfg.rules or {}
 cfg.debuff=cfg.debuff or {}
 cfg.order=cfg.order or {}
 if cfg.importedV1 then return cfg end
 local old=E.Settings('resources')
 local druid=UnitClass and select(2,UnitClass('player'))=='DRUID'
 local function import(key,source,bar,power)
  if not source or not(source.auraColorEnabled or tonumber(source.auraColorId))then return end
  cfg.rules[key]=cfg.rules[key]or {enabled=source.auraColorEnabled==true,spell=tostring(source.auraColorId or ''),
   filter=source.auraColorType or 1,bar=bar,power=power or 1,
   color=copyColor(source.auraColorValue,{1,.3,.85}),strength=source.auraColorStrength or 100}
 end
 for _,slot in ipairs(legacySlots)do
  local key,bar,power=unpack(slot)
  local source=old[key]
  if druid and power then source=source or old.mana end
  if not power or druid then import(key,source,bar,power or (key=='mana'and druid and 2 or 1))end
 end
 local lanes=old.lanes
 if type(lanes)=='table'then
  local id=lanes.castAuraColorId or lanes.castSpellColorId
  local enabled=lanes.castAuraColorEnabled
  if enabled==nil then enabled=lanes.castSpellColorEnabled end
  if enabled or tonumber(id)then
   import('cast',{auraColorEnabled=enabled,auraColorId=id,
    auraColorValue=lanes.castAuraColorValue or lanes.castSpellColorValue or {.35,.72,1}},3)
  end
 end
 local health=old.health
 if health then
  local d=cfg.debuff
  if d.enabled==nil then d.enabled=health.debuffTint==true end
  if d.strength==nil then d.strength=health.debuffTintStrength or 25 end
  for _,entry in ipairs(S.debuffs)do
   local key=entry[1]
   d[key]=d[key]or copyColor(health['debuffTintColor'..key],entry[2])
  end
 end
 -- Keep IDs stable so editing a rule never redirects a pooled config control.
 if #cfg.order==0 then
  for _,key in ipairs({'health','mana','druidRage','druidEnergy','shield','cast'})do
   if cfg.rules[key]then cfg.order[#cfg.order+1]=key end
  end
 end
 cfg.importedV1=true
 return cfg
end

local function state(name,bar)
 local group=states[name]
 if not group then group={};states[name]=group end
 if not group[bar]then group[bar]={keep=1,r=0,g=0,b=0,out={}}end
 return group[bar]
end
local function sample(s,now)
 if not s.started then return end
 local t=math.min(1,math.max(0,(now-s.started)/.22))
 t=t*t*(3-2*t)
 s.keep=s.fromKeep+(s.toKeep-s.fromKeep)*t
 s.r,s.g,s.b=s.fromR+(s.toR-s.fromR)*t,s.fromG+(s.toG-s.fromG)*t,s.fromB+(s.toB-s.fromB)*t
 if t==1 then s.started=nil end
end
local function retarget(s,rule,color,weight,now,instant)
 local r,g,b=0,0,0
 if color then r,g,b=(color.r or color[1]or 1)*weight,(color.g or color[2]or 1)*weight,(color.b or color[3]or 1)*weight end
 if s.rule==rule and s.toKeep==1-weight and s.toR==r and s.toG==g and s.toB==b and not(instant and s.started)then return end
 if not s.rule and not rule and s.keep==1 and not s.started then return end
 sample(s,now)
 s.rule,s.toKeep,s.toR,s.toG,s.toB=rule,1-weight,r,g,b
 if instant then
  s.keep,s.r,s.g,s.b,s.started=s.toKeep,r,g,b,nil
 else
  s.fromKeep,s.fromR,s.fromG,s.fromB=s.keep,s.r,s.g,s.b
  s.started=now;animated=true
 end
 return true
end
local function active(rule,client,bar)
 if bar==5 then return rule.bar==2 and (not rule.powerType or rule.powerType==0)end
 return rule.bar==bar and
  (not rule.powerType or client.power and client.power()==rule.powerType)
end

function S.Tick(now)
 if not animated then return false end
 animated=false
 for name,group in pairs(states)do
  local changed
  for _,s in pairs(group)do
   if s.started then sample(s,now);changed=true;if s.started then animated=true end end
  end
  if changed and surfaces[name]then surfaces[name].paint(true)end
 end
 if not animated and driver then driver:SetScript('OnUpdate',nil)end
 return animated
end
local function onUpdate()S.Tick(GetTime())end
function S.Animating()return animated end
function S.Evaluate(snapPower)
 local now=GetTime()
 for name,client in pairs(surfaces)do
  local changed
  for bar=1,client.hasManaReadout and 5 or #S.bars do
   local winner
   local wanted=bar==5 and client.hasManaReadout()or bar<5 and client.has(bar)
   if wanted then
    for _,rule in ipairs(compiled)do
     if rule.seen and active(rule,client,bar)then winner=rule;break end
    end
   end
   local s=winner and state(name,bar)or states[name]and states[name][bar]
   if s and retarget(s,winner and winner.key,winner and winner.color,winner and winner.weight or 0,now,
     not wanted or not watching or snapPower and (bar==2 or bar==5))then
    changed=true
   end
  end
  local key,color
  if palette and client.has(1)then
   for _,entry in ipairs(S.debuffs)do
    if seenTypes[entry[1]]then key=entry[1];color=palette[key]or entry[2];break end
   end
  end
  local s=key and state(name,0)or states[name]and states[name][0]
  if s and retarget(s,key,color,key and strength(palette,25)or 0,now,true)then changed=true end
  if changed then client.paint()end
 end
 if driver then driver:SetScript('OnUpdate',animated and not feedsAuras and onUpdate or nil)end
 if animated and feedsAuras then surfaces.resources.wake()end
end

function S.Color(name,bar,base,auraOnly)
 local group=states[name]
 local aura=group and group[bar]
 local debuff=group and bar==1 and not auraOnly and group[0]
 if (not aura or aura.keep==1)and(not debuff or debuff.keep==1)then return base end
 local out=(aura or debuff).out
 local r,g,b=base[1],base[2],base[3]
 if aura then r,g,b=r*aura.keep+aura.r,g*aura.keep+aura.g,b*aura.keep+aura.b end
 if debuff then r,g,b=r*debuff.keep+debuff.r,g*debuff.keep+debuff.g,b*debuff.keep+debuff.b end
 out[1],out[2],out[3],out[4]=r,g,b,base[4]or 1
 return out
end
function S.HasTint(name,bar)
 local group=states[name]
 local aura=group and group[bar]
 local debuff=group and bar==1 and group[0]
 return aura and aura.keep~=1 or debuff and debuff.keep~=1
end
function S.WantsSurface(name,bar)
 local caps=requested[name]
 return caps and (not bar or caps[bar])
end
function S.BeginScan()
 if not watching then return false end
 for _,rule in ipairs(compiled)do rule.seen=nil end
 for k in pairs(seenTypes)do seenTypes[k]=nil end
 return true
end
function S.Observe(name,id,filter,expires,now,debuffType)
 if expires and expires>0 and expires<=now then return end
 if debuffType and filter=='HARMFUL'then seenTypes[debuffType]=true end
 for _,rule in ipairs(compiled)do
  if rule.filter==filter and (id==rule.spell or name==rule.name)then rule.seen=true end
 end
end
function S.Scan()
 if not S.BeginScan()then return end
 local now=GetTime()
 for _,filter in ipairs({'HELPFUL','HARMFUL'})do
  if filter=='HELPFUL'and helpful or filter=='HARMFUL'and harmful then
   for i=1,40 do
    local name,_,_,_,kind,_,expires,_,_,_,id=UnitAura('player',i,filter)
    if not name then break end
    S.Observe(name,id,filter,expires,now,kind)
   end
  end
 end
 S.Evaluate()
end
local function anySurface(bar)
 local wanted
 for name,client in pairs(surfaces)do
  local caps=requested[name]
  if not caps then caps={};requested[name]=caps end
  caps[bar]=true
  if client.has(bar)then wanted=true end
 end
 return wanted
end
function S.ApplySettings()
 for k in pairs(requested)do requested[k]=nil end
 for i=#compiled,1,-1 do compiled[i]=nil end
 for k in pairs(seenTypes)do seenTypes[k]=nil end
 helpful,harmful,palette=nil,nil,nil
 local cfg=S.Settings()
 S.ApplyTargetHealthColor(cfg)
 formRules=nil
 if cfg.enabled~=false then
  for _,key in ipairs(cfg.order)do
   local rule=cfg.rules[key]
   local spell=rule and tonumber(rule.spell)
   local bar=rule and tonumber(rule.bar)
   local mix=rule and strength(rule,100)
   if rule and rule.enabled~=false and spell and spell>0 and S.bars[bar]and mix>0 and anySurface(bar)then
    local harmfulRule=rule.filter==2
    local power=bar==2 and powerTypes[rule.power]or nil
    compiled[#compiled+1]={key=key,spell=spell,name=GetSpellInfo(spell),filter=harmfulRule and'HARMFUL'or'HELPFUL',
     color=rule.color or {1,.3,.85},weight=mix,bar=bar,powerType=power}
    formRules=formRules or power~=nil
    if harmfulRule then harmful=true else helpful=true end
   end
  end
  if cfg.debuff.enabled and strength(cfg.debuff,25)>0 and anySurface(1)then palette=cfg.debuff;harmful=true end
 end
 watching=helpful or harmful
 feedsAuras=surfaces.resources and surfaces.resources.feedsAuras()
 if watching and not driver then
  driver=CreateFrame('Frame');S.driver=driver
  driver:SetScript('OnEvent',function(_,event,unit)
   if event=='UNIT_AURA'then if unit=='player'then S.Scan()end
   elseif not unit or unit=='player'then S.Evaluate(true)end
  end)
 end
 if driver then
  driver:UnregisterAllEvents()
  if watching and not feedsAuras then driver:RegisterEvent('UNIT_AURA')end
  if watching and formRules then
   driver:RegisterEvent('UNIT_DISPLAYPOWER');driver:RegisterEvent('UPDATE_SHAPESHIFT_FORM')
  end
 end
 if watching then S.Scan()else S.Evaluate();S.Tick(GetTime())end
end
function S.Attach(name,client)
 surfaces[name]=client
 S.ApplySettings()
end
function S.HasRules()return not not watching end
end

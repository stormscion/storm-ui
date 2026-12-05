-- Compile custom conditions once per profile edit and index them by event.
do
local E=EpochModsStormscion
local M=E.CombatText
local index,lastFired,lastPercent,watched={},{},{},{}
local function matches(text,pattern)
 if type(text)~='string'or type(pattern)~='string'then return false end
 local ok,result=pcall(string.find,text,pattern)
 return ok and result~=nil
end
local operators={eq=function(a,b)return a==b end,ne=function(a,b)return a~=b end,
 lt=function(a,b)return type(a)=='number'and type(b)=='number'and a<b end,
 gt=function(a,b)return type(a)=='number'and type(b)=='number'and a>b end,
 like=matches,unlike=function(a,b)return type(a)=='string'and not matches(a,b)end}
local flagFields={}
for _,side in ipairs({'source','recipient'})do
 for _,suffix in ipairs({'Affiliation','UnitType','Reaction','Control'})do flagFields[side..suffix]=side end
end
local function unquote(token)
 if token=='true'then return true elseif token=='false'then return false elseif token=='nil'then return nil end
 return tonumber(token)or token
end
local function parseConditions(spec)
 local fields={}
 if spec==''or not spec then return fields end
 if spec:find(';;',1,true)then
  for token in (spec..';;'):gmatch('(.-);;')do fields[#fields+1]=token end
 else
  for condition in spec:gmatch('[^\n;]+')do
   local key,op,value=condition:match('^%s*(%w+)%s+(%a+)%s+(.-)%s*$')
   if not key then return nil,'Use “field operator value” for each condition.'end
   fields[#fields+1]=key;fields[#fields+1]=op;fields[#fields+1]=value
  end
 end
 if #fields%3~=0 then return nil,'A condition is missing a field, operator, or value.'end
 local result={}
 for i=1,#fields,3 do
  local op=operators[fields[i+1]]
  if not op then return nil,'Unknown operator '..fields[i+1]end
  result[#result+1]={key=fields[i],op=op,value=unquote(fields[i+2])}
 end
 return result
end
function M.ParseTrigger(t)
 local rules={}
 for event,body in (t.rules or ''):gmatch('([A-Z_]+)%s*%{(.-)%}')do
  local terms,msg=parseConditions(body)
  if not terms then return nil,msg end
  rules[#rules+1]={event=event,terms=terms}
 end
 if #rules==0 then return nil,'Add a rule such as SPELL_AURA_APPLIED {skillID eq 10060}.'end
 local exclusions,msg=parseConditions(t.exceptions)
 if not exclusions then return nil,msg end
 return rules,exclusions
end
local aliases={
 GENERIC_MISSED={'SWING_MISSED','RANGE_MISSED','SPELL_MISSED'},
 GENERIC_DAMAGE={'SWING_DAMAGE','RANGE_DAMAGE','SPELL_DAMAGE'},
 SPELL_AURA_APPLIED={'SPELL_AURA_APPLIED','SPELL_AURA_APPLIED_DOSE'},
 SPELL_AURA_REMOVED={'SPELL_AURA_REMOVED','SPELL_AURA_REMOVED_DOSE'},
}
local function value(term,r,entry)
 local key,expected=term.key,term.value
 local side=flagFields[key]
 if side then
  if expected==0xF0000000 or expected=='player'then return r[side..'Unit'],'player'end
  return type(expected)=='number'and bit.band(r[side..'Flags']or 0,expected)~=0,true
 end
 if key=='threshold'then
  local v=tonumber(expected)
  return v and term.op(r.currentPercentage,v/100)and not term.op(r.lastPercentage,v/100),true,true
 elseif key=='unitID'then
  local unit=r.unitID
  if unit and(expected=='party'and unit:match('^party%d+$') or expected=='raid'and(unit:match('^raid%d+$')or unit:match('^party%d+$')))then
   return unit,unit
  end
 elseif key=='unitReaction'then
  local friendly=UnitIsFriend and UnitIsFriend('player',r.unitID)and 1 or nil
  if expected==0x40 then return friendly,nil end
  return friendly,1
 elseif key=='recentlyFired'then return GetTime()-(lastFired[entry.id]or -math.huge),expected
 elseif key=='inCombat'then return not not UnitAffectingCombat('player'),expected
 elseif key=='currentPower'then return UnitPower('player'),expected
 elseif key=='currentCP'then return GetComboPoints and GetComboPoints('player','target'),expected
 elseif key=='activeTalents'then return GetActiveTalentGroup and GetActiveTalentGroup(),expected
 elseif key=='trivialTarget'then return UnitIsTrivial and not not UnitIsTrivial('target'),expected
 elseif key=='warriorStance'then return GetShapeshiftForm and GetShapeshiftForm(true),expected
 elseif key=='zoneName'then return GetZoneText and GetZoneText(),expected
 elseif key=='zoneType'then return IsInInstance and select(2,IsInInstance()),expected
 elseif key=='buffActive'or key=='buffInactive'then
  local active=UnitBuff and not not UnitBuff('player',expected)
  return key=='buffActive'and active or key=='buffInactive'and not active,true
 elseif key=='unavailableSkill'then
  local start,duration,ready=GetSpellCooldown(expected)
  if type(expected)=='number'and IsSpellKnown and not IsSpellKnown(expected)then return true,true end
  return not start or ready==0 or duration>1.5,true
 elseif key=='overhealAmount'then return r.overheal,expected
 elseif key=='isCrit'or key=='isGlancing'or key=='isCrushing'then return not not r[key],expected end
 return r[key],expected
end
local function evaluate(term,data,record)
 local a,b,ready=value(term,data,record)
 if ready then return a end
 return term.op(a,b)
end
function M.CompileTriggers(cfg)
 wipe(index);wipe(lastFired);wipe(lastPercent);wipe(watched)
 local class=UnitClass and select(2,UnitClass('player'))
 for id,t in pairs(cfg.triggers)do
  if not t.disabled and t.enabled~=false and (not t.classes or t.classes==''or not class or (','..t.classes..','):find(','..class..',',1,true))then
   local rules,exclusions=M.ParseTrigger(t)
   if rules then
    local entry={id=id,origin=t,exclusions=exclusions,
     appearance={area=M.Destination(cfg,t.area,'ready'),kind='ready',color=t.color or {1,.79,.38},
      message=t.message or t.name or '%s',font=t.font,size=t.size,opacity=t.opacity,
      outline=t.outline,sticky=t.sticky~=false,sound=t.sound,hideIcon=t.hideIcon}}
    for _,rule in ipairs(rules)do
     local function register(event)
      local list=index[event]or{};index[event]=list
      list[#list+1]={entry=entry,terms=rule.terms}
      if event:find('^UNIT_')then watched[event]=true end
     end
     if aliases[rule.event]then
      for _,event in ipairs(aliases[rule.event])do register(event)end
     else register(rule.event)end
    end
   end
  end
 end
 return watched
end
function M.HasTrigger(event)return index[event]~=nil end
function M.CheckTriggers(event,r)
 local list=index[event];if not list then return end
 local suppress=false
 for _,rule in ipairs(list)do
  local entry=rule.entry
  local pass=true
  for _,term in ipairs(rule.terms)do if not evaluate(term,r,entry)then pass=false;break end end
  if pass then for _,term in ipairs(entry.exclusions)do if evaluate(term,r,entry)then pass=false;break end end end
  if pass then
   local now=GetTime();local t=entry.origin
   suppress=suppress or t.suppressMatched
   if not lastFired[entry.id]or now-lastFired[entry.id]>=math.max(.05,t.interval or .15)then
    lastFired[entry.id]=now
    local icon=t.icon and M.SpellIcon(tonumber(t.icon),t.icon)or r.icon or M.SpellIcon(r.skillID,r.skillName)
    M.Display(M.Format(entry.appearance,r),entry.appearance.area,entry.appearance,entry.appearance.sticky,icon)
   end
  end
 end
 return suppress
end
local unitData={}
function M.UnitTrigger(event,unit)
 if not unit or not index[event]then return end
 local current,maximum
 if event=='UNIT_HEALTH'or event=='UNIT_MAXHEALTH'then current,maximum=UnitHealth(unit),UnitHealthMax(unit)
 else
  local power=({UNIT_MANA=0,UNIT_RAGE=1,UNIT_FOCUS=2,UNIT_ENERGY=3,UNIT_HAPPINESS=4,UNIT_RUNIC_POWER=6})[event]
  current,maximum=UnitPower(unit,power),UnitPowerMax(unit,power)
 end
 if not maximum or maximum<=0 then return end
 local key=event..':'..unit;local fraction=current/maximum
 local previous=lastPercent[key]or fraction
 lastPercent[key]=fraction
 unitData.unitID,unitData.currentPercentage,unitData.lastPercentage,unitData.amount=unit,fraction,previous,current
 unitData.recipientUnit,unitData.name=unit,UnitName(unit)
 M.CheckTriggers(event,unitData)
end
end

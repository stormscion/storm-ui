-- 3.3.5 combat log, formatting and bounded event batches.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local M=E.CombatText
local band=bit.band
local cfg,player,pet
local appearance,batches,lookup,free,spellIcons,knownClasses={},{},{},{},{},{}
local raw={}
local melee=[[Interface\Icons\Ability_MeleeDamage]]
local powers={[0]=MANA or'Mana',[1]=RAGE or'Rage',[2]=FOCUS or'Focus',[3]=ENERGY or'Energy',
 [4]='Happiness',[5]='Runes',[6]=RUNIC_POWER or'Runic power'}
local powerGainID='NOTIFICATION_POWER_GAIN'
local powerColors={[0]={.28,.62,1},[1]={1,.27,.26},[3]={1,.82,.27}}
local powerAppearance={}
local furorPower={[17057]=1,[17099]=3}
local definitions={
 SWING_DAMAGE={'damage','DAMAGE',0}, RANGE_DAMAGE={'damage','SPELL_DAMAGE',3},
 SPELL_DAMAGE={'damage','SPELL_DAMAGE',3}, SPELL_PERIODIC_DAMAGE={'damage','SPELL_DOT',3,'dotThrottle'},
 DAMAGE_SHIELD={'damage','SPELL_DAMAGE_SHIELD',3}, DAMAGE_SPLIT={'damage','SPELL_DAMAGE',3},
 ENVIRONMENTAL_DAMAGE={'damage','ENVIRONMENTAL',1}, SPELL_HEAL={'heal','HEAL',3},
 SPELL_PERIODIC_HEAL={'heal','HOT',3,'hotThrottle'}, SWING_MISSED={'miss',nil,0},
 RANGE_MISSED={'miss','SPELL_',3}, SPELL_MISSED={'miss','SPELL_',3},
 SPELL_PERIODIC_MISSED={'miss','SPELL_',3}, DAMAGE_SHIELD_MISSED={'miss','SPELL_',3},
 SPELL_INTERRUPT={'interrupt','SPELL_INTERRUPT',3},
 SPELL_DISPEL={'dispel','DISPEL',3}, SPELL_STOLEN={'dispel','DISPEL',3},
 SPELL_ENERGIZE={'power',nil,3,'powerThrottle'}, SPELL_PERIODIC_ENERGIZE={'power',nil,3,'powerThrottle'},
 SPELL_DRAIN={'power',nil,3,'powerThrottle'}, SPELL_PERIODIC_DRAIN={'power',nil,3,'powerThrottle'},
 SPELL_LEECH={'power',nil,3,'powerThrottle'}, SPELL_PERIODIC_LEECH={'power',nil,3,'powerThrottle'},
 SPELL_AURA_APPLIED={'aura','',3}, SPELL_AURA_APPLIED_DOSE={'aura','_STACK',3},
 SPELL_AURA_REMOVED_DOSE={'aura','_STACK',3}, SPELL_AURA_REMOVED={'aura','_FADE',3},
 SPELL_EXTRA_ATTACKS={'extra',nil,3}, PARTY_KILL={'kill',nil,0},
 ENCHANT_APPLIED={'enchant','NOTIFICATION_ITEM_BUFF',0},ENCHANT_REMOVED={'enchant','NOTIFICATION_ITEM_BUFF_FADE',0},
 SPELL_CAST_START={'trigger',nil,3},SPELL_CAST_SUCCESS={'trigger',nil,3},
}
local function amount(n)return type(n)=='number'and n or 0 end
local function positive(n)return math.max(0,amount(n))end
local function enabledValue(v)return v==true or v==1 end
local function rgb(message,color)
 local r,g,b=C.Color(color)
 return ('|cff%02x%02x%02x%s|r'):format(math.floor(r*255),math.floor(g*255),math.floor(b*255),message)
end
local function class(guid)
 if not guid then return end
 local token=knownClasses[guid]
 if token==nil and GetPlayerInfoByGUID then
  token=select(2,GetPlayerInfoByGUID(guid))or false
  if token then knownClasses[guid]=token end
 end
 return token
end
function M.SpellIcon(id,name)
 local key=id or name
 if not key then return end
 local icon=spellIcons[key]
 if icon~=nil then return icon or nil end
 icon=GetSpellInfo and select(3,GetSpellInfo(key))
 if icon or name then spellIcons[key]=icon or false end
 return icon
end
function M.SpellRuleKey(key)return tostring(key):gsub('%%','%%25'):gsub('%.','%%2e')end
local function choice(map,id,name)
 return map and (id and map[tostring(id)]or name and map[M.SpellRuleKey(name)])
end
M.RuleFor=choice
local function applyEvent(row,override)
 local out={}
 local source=override or {}
 local custom=M.EventOverridesEnabled(override)
 if custom then for k,v in pairs(source)do out[k]=v end end
 out.enabled=source.enabled
 if out.enabled==nil then out.enabled=row.enabled end
 out.area=M.Destination(cfg,source.area,row.area)
 out.color=source.color or row.color
 out.message=custom and source.message and source.message~=''and source.message or row.message
 out.kind=row.kind
 if row.id=='NOTIFICATION_FOCUS_CAST'or row.id=='NOTIFICATION_ZF_CAST'then out.cue=row.id end
 out.icon=row.icon
 out.hideIcon=row.hideIcon or out.hideIcon
 out.iconOnly=source.iconOnly==true and not row.hideIcon
 out.crit=M.EventSticky(row,override)
 out.pow=row.pow
 out.sizeScale=row.sizeScale
 return out
end
function M.RebuildEvents(current)
 cfg=current
 wipe(appearance);wipe(knownClasses)
 for _,row in ipairs(M.catalog)do appearance[row.id]=applyEvent(row,cfg.events[row.id])end
 wipe(powerAppearance)
 if cfg.powerColorByType then
  for power,color in pairs(powerColors)do
   local style={}
   for key,value in pairs(appearance[powerGainID])do style[key]=value end
   style.color=color;powerAppearance[power]=style
  end
  appearance.NOTIFICATION_COMBO_POINTS.color=powerColors[3]
  appearance.NOTIFICATION_COMBO_POINTS_FULL.color=powerColors[3]
 end
 player=UnitGUID('player');pet=UnitGUID('pet')
 M.ClearBatches()
end
function M.RefreshUnits()player=UnitGUID('player');pet=UnitGUID('pet')end
function M.IsPet(guid,flags)
 return guid and (guid==pet or guid~=player and type(flags)=='number' and band(flags,1)~=0 and band(flags,0x3000)~=0)
end
local function formatAmount(n)
 if cfg.shortAmounts then return C.Number(n)end
 return tostring(math.floor(n))
end
local function appendTrailer(text,key,n,crits)
 local custom=cfg.trailers[key]
 if custom and custom.enabled==false then return text end
 local pattern=custom and custom.text or M.trailerDefaults[key]
 if not pattern or pattern==''then return text end
 if key=='merge'then
  if pattern:lower()=='%a hits, %c crits'then pattern=M.trailerDefaults.merge end
  if pattern==M.trailerDefaults.merge and (crits or 0)>0 then pattern=pattern..'!'
  elseif (crits or 0)==0 then
   pattern=pattern:gsub('[,%s]*%%c%s+[Cc]rits?','')
   if pattern==''or pattern:match('^%s*%%c%s*$')then return text end
  end
 end
 local trailer=pattern:gsub('%%([ac])',function(t)return t=='a'and tostring(n)or tostring(crits or 0)end)
 if custom and custom.color and cfg.partialColoring~=false then trailer=rgb(trailer,custom.color)end
 return text..'  '..trailer
end
local function format(a,r,sample)
 local n=r.amount
 local short,long=r.skillName or'',r.skillName or''
 local spellRule=choice(cfg.spells,r.skillID,r.skillName)
 local substitute=spellRule and spellRule.name
 if substitute and substitute~=''then short,long=substitute,substitute
 elseif cfg.abbreviateNames then short=short:gsub('(%a)%a+ ', '%1. ')end
 local text=a.message
 local name=not cfg.hideNames and r.name and r.name:gsub('%-[^%-]+$','')or''
 if name~='' and cfg.classColors then
  local token=class(r.unitGUID)
  local color=token and (cfg.classes[token]or CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[token]or RAID_CLASS_COLORS and RAID_CLASS_COLORS[token])
  if color and not color.disabled then name=rgb(name,color)end
 end
 local number=n and formatAmount(n)or''
 local school=r.damageType and M.schools[r.damageType]
 if n and school and cfg.schoolColors and a.kind~='heal'then
  local tint=cfg.school[tostring(r.damageType)]or school[3]
  if not tint.disabled then number=rgb(number,tint)end
 end
 if not text then
  text=(a.kind=='heal'and'+'or a.area=='incoming'and'-'or'')..'%a'
  if cfg.spellNames and long~=''then text=text..' %s'end
  if cfg.names and name~=''then text=text..' %n'end
 end
 if cfg.hideSkills and not a.cue and r.icon and M.CanShowIcon(cfg,cfg.areas[a.area],a,sample)then short,long='',''end
 text=text:gsub('%%sl',function()return long end)
 text=text:gsub('%%([a-z%%])',function(key)
  if key=='a'then return number
  elseif key=='s'then return short
  elseif key=='e'then return r.extraSkillName or r.hazardType or long
  elseif key=='n'then return name
  elseif key=='p'then return powers[r.powerType]or''
  elseif key=='t'then return school and school[2]or''
  elseif key=='c'then return r.crits and tostring(r.crits)or'0'
  elseif key=='%'then return '%'end
  return '%'..key
 end)
 text=text:gsub('<%s*>',''):gsub('%(%s*%)',''):match('^%s*(.-)%s*$')
 if cfg.overheal and positive(r.overheal)>0 then text=appendTrailer(text,'overheal',r.overheal)end
 if cfg.overkill and positive(r.overkillAmount)>0 then text=appendTrailer(text,'overkill',r.overkillAmount)end
 if cfg.partialEffects then
  if positive(r.blockAmount)>0 then text=appendTrailer(text,'block',r.blockAmount)end
  if positive(r.absorbAmount)>0 then text=appendTrailer(text,'absorb',r.absorbAmount)end
  if positive(r.resistAmount)>0 then text=appendTrailer(text,'resist',r.resistAmount)end
  if amount(r.resistAmount)<0 then text=appendTrailer(text,'vulnerable',-r.resistAmount)end
  if r.isGlancing then text=appendTrailer(text,'glancing')end
  if r.isCrushing then text=appendTrailer(text,'crushing')end
 end
 if cfg.showMergeCount and (r.hits or 0)>1 then text=appendTrailer(text,'merge',r.hits,r.crits)end
 return text
end
M.Format=format
local function display(a,r,sample)
 return M.Display(format(a,r),a.area,a,a.crit or r.isCrit,r.icon,sample)
end
local function forget(i)
 local row=batches[i];lookup[row.key]=nil
 wipe(row);free[#free+1]=row
 batches[i]=batches[#batches];batches[#batches]=nil
end
function M.ClearBatches()for i=#batches,1,-1 do forget(i)end end
function M.FlushBatches(now)
 local count,kept=#batches,0
 for i=1,count do
  local row=batches[i]
  if now>=row.due then
   display(row.settings,row);lookup[row.key]=nil
   wipe(row);free[#free+1]=row
  else
   kept=kept+1;batches[kept]=row
  end
 end
 for i=kept+1,count do batches[i]=nil end
 return kept>0
end
local summed={'amount','overheal','overkillAmount','blockAmount','absorbAmount','resistAmount'}
local function queue(a,r,delay,variant)
 local base=variant:gsub('_CRIT$','')
 local key=base..':'..(r.skillID or r.skillName or r.unitGUID or 0)..':'..a.area..':'..(r.damageType or 0)
 if r.powerType then key=key..':'..r.powerType..(r.naturalPower and ':natural' or '')end
 local entry=lookup[key]
 if entry then
  for _,field in ipairs(summed)do entry[field]=amount(entry[field])+amount(r[field])end
  entry.hits=entry.hits+1;entry.crits=entry.crits+(r.isCrit and 1 or 0)
  if not r.isCrit then entry.isCrit=false;entry.settings=a end
  if entry.unitGUID~=r.unitGUID then entry.name='Multiple targets';entry.unitGUID=nil end
  return true
 end
 if #batches>=96 then return display(a,r)end
 entry=table.remove(free)or{}
 for k,v in pairs(r)do entry[k]=v end
 entry.key,entry.settings,entry.due,entry.hits,entry.crits=key,a,GetTime()+delay,1,r.isCrit and 1 or 0
 batches[#batches+1]=entry;lookup[key]=entry
 M.Wake();return true
end
local function allowed(a,r,rule)
 if not a or not a.enabled or rule and rule.suppress then return false end
 if a.kind=='heal'then return positive(r.amount)>0 and r.amount>=cfg.minHealing and not(cfg.ignoreFullOverheal and r.isPeriodic and positive(r.overheal)>=r.amount)
 elseif a.kind=='incoming'or a.kind=='outgoing'then return positive(r.amount)>0 and r.amount>=cfg.minDamage
 elseif a.kind=='power'then return positive(r.amount)>0 and r.amount>=cfg.minPower end
 return true
end
local function emit(id,r,delayField)
 local a=appearance[id]
 if id==powerGainID then
  local current=cfg.powerOnlyActive and UnitPowerType and UnitPowerType('player')
  -- Furor can be logged before the client reports the resource for the new form.
  if current and r.powerType~=nil and current~=r.powerType and furorPower[r.skillID]~=r.powerType then return false end
  a=powerAppearance[r.powerType]or a
 end
 local rule=choice(cfg.spells,r.skillID,r.skillName)
 if not allowed(a,r,rule)then return false end
 if a.hideIcon then r.icon=nil
 elseif not r.icon then r.icon=M.SpellIcon(r.skillID,r.skillName)end
 local delay=rule and rule.throttle or delayField and cfg[delayField]or cfg.merge and cfg.mergeWindow or 0
 if r.amount and delay>0 and not(rule and rule.noMerge)then return queue(a,r,delay/1000,id)end
 return display(a,r)
end
local function castBudgetStyle(a,entry)
 local style={}
 for k,v in pairs(a)do style[k]=v end
 if entry then
  if style.message==M.byID[M.castBudgetID].message and M.IsLastPowershift(entry)then style.message='Last powershift!'end
  if type(entry.sound)=='string'then style.sound=entry.sound end
 end
 return style
end
function M.Notify(id,value,name,icon,other,guid,castEntry)
 local a=appearance[id];if not a or not a.enabled then return false end
 if E.ClaimNotice and name and (id=='NOTIFICATION_COOLDOWN'or id=='NOTIFICATION_MONSTER_EMOTE')then
  if not E.ClaimNotice(id,(guid or other or '')..'\031'..name,.35)then return false end
 end
 if castEntry then a=castBudgetStyle(a,castEntry)end
 return display(a,{amount=value,skillName=name,icon=icon or a.icon,name=other,unitGUID=guid})
end
local function sampleEvent(id,area,crit,value,delay,castEntry)
 local a=id==powerGainID and powerAppearance[0]or appearance[id]
 if not a then return false end
 local event=M.byID[id]
 local style=castBudgetStyle(a,castEntry)
 style.area=area
 local row={amount=event.sampleAmount or value,skillName='Renew',name='Training Dummy',extraSkillName='Heal',
  damageType=4,icon=a.icon or [[Interface\Icons\Spell_Holy_Renew]],powerType=0}
 if castEntry then
  local spell=tonumber(castEntry.spell)
  if spell and GetSpellInfo then
   local name,_,icon=GetSpellInfo(spell)
   row.skillName,row.icon=name or row.skillName,icon or row.icon
  end
  row.amount=tonumber(castEntry.threshold)or row.amount
 end
 local message=format(style,row,true)
 if message==''then message=event.label end
 return M.Display(message,area,style,crit,row.icon,true,delay)
end
function M.PreviewEvent(id,area,pair,castEntry)
 local a=appearance[id];if not a then return false end
 area=area or a.area
 if not pair then return sampleEvent(id,area,a.crit,428,nil,castEntry)end
 local settings=cfg.areas[area]
 if not settings then return false end
 local base=id:gsub('_CRIT$','')
 local normal=appearance[base]and base or id
 local critical=appearance[base..'_CRIT']and base..'_CRIT'or id
 local shown=sampleEvent(normal,area,false,428)
 local delay=0
 if shown then
  local size=settings.overrideAppearance and math.max(settings.normalSize or 0,settings.criticalSize or 0)or 0
  if settings.height<2*math.max(size,cfg.normalSize,cfg.criticalSize)+8 then
   delay=math.max(.2,settings.duration)
  else delay=math.min(.28,settings.duration*.35)end
 end
 local critShown=sampleEvent(critical,area,true,856,delay)
 return shown or critShown
end
function M.EventIsEnabled(id)local a=appearance[id];return a and a.enabled end
function M.CanSampleEvent(id,area)
 local a=appearance[id]
 return a and (not(area.iconOnly or a.iconOnly)or M.CanShowIcon(cfg,area,a,true))
end
local powerAbilityOptions={[0]='powerManaAbilities',[1]='powerRageAbilities',[3]='powerEnergyAbilities'}
function M.ShowNaturalPowerGain(power,gain)
 emit(powerGainID,{amount=gain,powerType=power,naturalPower=true},'powerThrottle')
end
function M.ShowCatEnergyGain(gain)
 local id=17099
 return emit(powerGainID,{amount=gain,powerType=3,skillID=id,skillName=GetSpellInfo and GetSpellInfo(id)},'powerThrottle')
end
local function subevent(event,source,sourceName,sourceFlags,dest,destName,destFlags,...)
 if event=='SPELL_CAST_START'and M.WatchDungeonCast and band(sourceFlags or 0,0x40)~=0 then
  M.WatchDungeonCast(source,sourceName,...)
 end
 local def=definitions[event]
 local triggers=M.HasTrigger and M.HasTrigger(event)
 if not def and not triggers then return end
 local ours,target=player and source==player,player and dest==player
 local ourPet,thePet=M.IsPet(source,sourceFlags),M.IsPet(dest,destFlags)
 local kind,code,offset=def and def[1],def and def[2],def and def[3]or 3
 local enemyAura=kind=='aura'and appearance.NOTIFICATION_ENEMY_BUFF.enabled and band(destFlags or 0,0x40)~=0
 if not(triggers or ours or target or ourPet or thePet or enemyAura)then return end
 local r=raw;wipe(r)
 r.event,r.sourceGUID,r.sourceName,r.sourceFlags,r.recipientGUID,r.recipientName,r.recipientFlags=
  event,source,sourceName,sourceFlags,dest,destName,destFlags
 r.sourceUnit=ours and'player'or ourPet and'pet';r.recipientUnit=target and'player'or thePet and'pet'
 if offset==3 then r.skillID,r.skillName,r.skillSchool=... end
 local a,b,c,d,e,f,g,h,i=select(offset+1,...)
 local group=target and'INCOMING'or ours and'OUTGOING'or thePet and'PET_INCOMING'or ourPet and'PET_OUTGOING'
 if target or thePet then r.name,r.unitGUID=sourceName,source else r.name,r.unitGUID=destName,dest end
 if kind=='damage'then
  r.amount,r.overkillAmount,r.damageType,r.resistAmount,r.blockAmount,r.absorbAmount=a,b,c,d,e,f
  r.isCrit,r.isGlancing,r.isCrushing=enabledValue(g),enabledValue(h),enabledValue(i)
  r.isPeriodic=def[4]~=nil
  if offset==0 then r.icon=melee elseif offset==1 then r.hazardType=(...)end
  if group and type(a)=='number'then
   if offset==1 then code='INCOMING_ENVIRONMENTAL'
   else code=group..'_'..code..(r.isCrit and'_CRIT'or'')end
  else code=nil end
 elseif kind=='heal'then
  r.amount,r.overheal,r.absorbAmount,r.isCrit=a,b,c,enabledValue(d)
  r.isPeriodic=def[4]~=nil
  if ours and target then group='SELF'end
  code=group and group..'_'..code..(r.isCrit and'_CRIT'or'')
 elseif kind=='miss'then
  r.missType,r.absorbAmount=a,b
  if offset==0 then r.icon=melee end
  code=group and type(a)=='string'and group..'_'..(code or'')..a
 elseif kind=='interrupt'or kind=='dispel'then
  r.extraSkillID,r.extraSkillName,r.extraSkillSchool,r.auraType=E.Client.AffectedSpell(...)
  code=group and group..'_'..code
 elseif kind=='aura'then
  r.auraType,r.amount=a,b
  if target then code='NOTIFICATION_'..(a=='DEBUFF'and'DEBUFF'or'BUFF')..code
  elseif enemyAura and a=='BUFF'and code==''then code='NOTIFICATION_ENEMY_BUFF'
  else code=nil end
 elseif kind=='power'then
  r.amount,r.powerType,r.extraAmount=a,b,c
  local drain=event:find('DRAIN',1,true)or event:find('LEECH',1,true)
  code=target and ('NOTIFICATION_POWER_'..(drain and 'LOSS'or'GAIN'))or nil
  if drain and ours and positive(c)>0 then
   r.amount=c;code=powerGainID
  end
  if code==powerGainID then
   local option=powerAbilityOptions[r.powerType]
   local duplicate=positive(r.amount)>0 and M.RecordPowerAbility(r.powerType,r.amount,r.skillID)
   if duplicate or option and not cfg[option]then code=nil end
  end
 elseif kind=='extra'then
  r.amount=a;code=target and'NOTIFICATION_EXTRA_ATTACK'or nil
 elseif kind=='kill'then
  code=ours and not thePet and (band(destFlags or 0,0x400)~=0 and'NOTIFICATION_PLAYER_KILLING_BLOW'or'NOTIFICATION_NPC_KILLING_BLOW')or nil
 elseif kind=='enchant'then
  r.skillName,r.itemID,r.itemName=a,b,c
  if not target then code=nil end
 end
 local suppress=triggers and M.CheckTriggers(event,r)
 if code and not suppress then emit(code,r,def[4])end
end
function M.OnCombatLog(_,event,source,...)
 if type(source)=='boolean'then
  local src,name,flags,_,dst,dname,dflags=...
  subevent(event,src,name,flags,dst,dname,dflags,select(9,...))
 else subevent(event,source,...)end
end
function M.PendingBatches()return #batches,#free end
end

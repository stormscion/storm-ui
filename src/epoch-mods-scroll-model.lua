-- Event definitions and editable area settings used by the renderer and editor.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local M={catalog={},byID={},areas={}}
E.CombatText=M
M.id='combatText'
M.styles={'Straight','Parabola','Angled','Horizontal','Static','Three Lanes','Three Lane Crit','QuickFade'}
M.stickyStyles={'Pow','Static','Three Lane Crit','QuickFade'}
M.directions={'Up','Down','Left','Right','Alternate'}
M.behaviors={'Normal','CurvedLeft','CurvedRight','AngleUp','AngleDown','GrowUp','GrowDown','Jiggle'}
M.alignments={'Left','Center','Right'}
function M.CenteredStyle(style)return style=='Straight'or style=='QuickFade'end
M.outlines={'','OUTLINE','THICKOUTLINE'}
M.areaBounds={minWidth=65,maxWidth=650,minHeight=12,maxHeight=500}
local areaOverrides={'font','normalFont','criticalFont','normalSize','criticalSize',
 'opacity','normalOpacity','criticalOpacity','outline','normalOutline','criticalOutline'}
local eventOverrides={'message','font','size','opacity','outline','iconScale','hideIcon','sticky','sound'}
local function hasOverrides(settings,keys)
 if not settings then return false end
 if settings.overrideAppearance~=nil then return settings.overrideAppearance end
 for _,key in ipairs(keys)do
  local value=settings[key]
  if value and value~=''and value~=0 then return true end
 end
 return false
end
function M.EventOverridesEnabled(settings)return hasOverrides(settings,eventOverrides)end
function M.EventSticky(event,settings)
 local custom=M.EventOverridesEnabled(settings)
 if event.sticky and (not custom or settings.sticky==nil)then return true end
 return event.crit or custom and settings.sticky
end
local areaDefaults={
 incoming={name='Incoming',x=-180,y=15,style='Parabola',behavior='CurvedLeft',iconSide='Left',alignment='Right'},
 outgoing={name='Outgoing',x=180,y=15,style='Parabola',behavior='CurvedRight',iconSide='Right',alignment='Left'},
 notices={name='Notifications',x=0,y=140,style='Straight'},
 ready={name='Static / Ready',x=0,y=-140,style='Static',iconScale=150},
}
local builtins={'incoming','outgoing','notices','ready'}
local shape={width=160,height=138,x=0,y=0,scale=100,style='Straight',stickyStyle='Pow',stickyAlignment='Center',
 direction='Up',alignment='Center',iconSide='Left',behavior='Normal',
 duration=1.5,stickyDuration=2,spacing=4,capacity=12,backdrop=0}
local defaults={enabled=false,normalSize=17,criticalSize=23,outline=2,opacity=100,icons=true,iconScale=100,sounds=true,
 names=false,spellNames=false,classColors=true,schoolColors=false,partialEffects=false,overheal=false,overkill=false,
 shortAmounts=false,minDamage=0,minHealing=0,minPower=0,ignoreFullOverheal=true,merge=true,mergeWindow=200,
 dotThrottle=200,hotThrottle=300,powerThrottle=300,minimumCooldown=5,showMergeCount=false,
 powerManaAbilities=true,powerEnergyAbilities=false,powerRageAbilities=false,
 powerManaNatural=false,powerEnergyNatural=false,powerRageNatural=false,
 powerColorByType=false,powerOnlyActive=true,
 replaceNativeIncoming=true,suppressNativeDamage=true,suppressNativeHealing=true}
function M.Config()
 local cfg=E.Settings(M.id)
 E.CastBudgetEntries(cfg)
 if not cfg.areas then
  cfg.areas=C.Copy(areaDefaults);cfg.order=C.Copy(builtins);cfg.sequence=0
 end
 if not cfg.order then cfg.order=C.Copy(builtins)end
 cfg.events=cfg.events or{};cfg.spells=cfg.spells or{};cfg.triggers=cfg.triggers or{}
 cfg.trailers=cfg.trailers or{};cfg.school=cfg.school or{};cfg.classes=cfg.classes or{}
 C.MergeMissing(cfg,defaults)
 return cfg
end
function M.Area(cfg,id)
 local a=cfg.areas[id]
 if not a then return end
 if a.overrideAppearance==nil then a.overrideAppearance=hasOverrides(a,areaOverrides)end
 local icons=a.icons
 if a.hideIcons~=nil then
  if a.hideIcons or icons==nil then icons=not a.hideIcons end
  a.hideIcons=nil
 end
 if a.damageIcons==nil then a.damageIcons=icons==true or id~='incoming'end
 if a.healingIcons==nil then a.healingIcons=icons==true or id~='incoming'end
 if a.otherIcons==nil then a.otherIcons=true end
 if icons==nil then icons=id~='notices'and id~='ready'end
 a.icons=icons
 return C.MergeMissing(a,shape)
end
function M.CanShowIcon(cfg,area,appearance,sample)
 if not(cfg.icons and area and area.icons)or not sample and (area.disabled or area.hidden)then return false end
 local kind=appearance and appearance.kind
 if appearance and appearance.hideIcon then return false end
 if kind=='heal'then return area.healingIcons end
 if kind=='incoming'or kind=='outgoing'then return area.damageIcons end
 return area.otherIcons
end
function M.AddArea(name,from)
 local cfg=M.Config()
 local id;repeat
  cfg.sequence=(cfg.sequence or 0)+1;id='area'..cfg.sequence
 until not cfg.areas[id]
 local a=from and C.Copy(cfg.areas[from])or {}
 a.name=name;a.x=(a.x or 0)+22;a.y=(a.y or 0)-22;a.disabled=nil
 cfg.areas[id]=a;cfg.order[#cfg.order+1]=id
 M.Area(cfg,id)
 return id
end
function M.DeleteArea(id)
 local cfg=M.Config()
 if #cfg.order<=1 or not cfg.areas[id]then return false end
 cfg.areas[id]=nil
 for i,v in ipairs(cfg.order)do if v==id then table.remove(cfg.order,i);break end end
 for _,ev in pairs(cfg.events)do if ev.area==id then ev.area=nil end end
 for _,tr in pairs(cfg.triggers)do if tr.area==id then tr.area=nil end end
 return true
end
local colors={incoming={1,.16,.12},outgoing={1,.73,.09},heal={.20,1,.33},
 outcome={.29,.78,1},notices={.16,.92,1},ready={1,.65,.13},power={.29,.62,1}}
local function add(id,area,label,kind,enabled)
 local row={id=id,area=area,label=label,kind=kind,enabled=enabled,color=colors[kind]or colors[area]}
 M.catalog[#M.catalog+1]=row;M.byID[id]=row
 return row
end
local outcomes={'MISS','DODGE','PARRY','BLOCK','DEFLECT','ABSORB','IMMUNE','REFLECT','RESIST','EVADE'}
local damage={{'DAMAGE','Melee damage'},{'SPELL_DAMAGE','Spell damage'},{'SPELL_DOT','Periodic damage'},{'SPELL_DAMAGE_SHIELD','Damage shield'}}
for _,group in ipairs({'INCOMING','OUTGOING','PET_INCOMING','PET_OUTGOING'})do
 local pet=group:sub(1,3)=='PET'
 local area=group:find('INCOMING',1,true)and'incoming'or'outgoing'
 local prefix=(pet and'Pet 'or'')..(area=='incoming'and'Incoming 'or'Outgoing ')
 for _,entry in ipairs(damage)do
  add(group..'_'..entry[1],area,prefix..entry[2],area,not pet)
  add(group..'_'..entry[1]..'_CRIT',area,prefix..entry[2]..' (critical)',area,not pet).crit=true
 end
 for _,suffix in ipairs(outcomes)do
  local label=suffix:sub(1,1)..suffix:sub(2):lower()
  local swing=add(group..'_'..suffix,area,prefix..label,'outcome',not pet)
  local spell=add(group..'_SPELL_'..suffix,area,prefix..'spell '..label:lower(),'outcome',not pet)
  swing.message,swing.hideIcon=label,true
  spell.message,spell.hideIcon=label,true
 end
 for _,key in ipairs({'HEAL','HOT'})do
  local label=prefix..(key=='HEAL'and'healing'or'periodic healing')
  add(group..'_'..key,area,label,'heal',not pet)
  add(group..'_'..key..'_CRIT',area,label..' (critical)','heal',not pet).crit=true
 end
 add(group..'_SPELL_INTERRUPT',area,prefix..'interrupt','outcome',not pet).message='Interrupt %e'
 add(group..'_DISPEL',area,prefix..'dispel','outcome',not pet).message='Dispel %e'
end
for _,suffix in ipairs({'HEAL','HEAL_CRIT','HOT','HOT_CRIT'})do
 local row=add('SELF_'..suffix,'incoming','Self '..suffix:lower():gsub('_',' '),'heal',true)
 row.crit=suffix:find('_CRIT',1,true)~=nil
end
add('INCOMING_ENVIRONMENTAL','incoming','Environmental damage','incoming',true)
local notices={
 {'BUFF','Buff gained','%s'}, {'BUFF_STACK','Buff stack','%s ×%a'}, {'BUFF_FADE','Buff faded','%s faded'},
 {'DEBUFF','Debuff received','%s'}, {'DEBUFF_STACK','Debuff stack','%s ×%a'}, {'DEBUFF_FADE','Debuff faded','%s faded'},
 {'ITEM_BUFF','Weapon enchant','%s'}, {'ITEM_BUFF_FADE','Weapon enchant faded','%s faded'},
 {'COMBAT_ENTER','Enter combat','Entering combat'}, {'COMBAT_LEAVE','Leave combat','Leaving combat'},
 {'POWER_GAIN','Power gain','+%a %p','power'}, {'POWER_LOSS','Power loss','-%a %p','power'},
 {'COMBO_POINTS','Combo points','%a combo points'}, {'COMBO_POINTS_FULL','Full combo points','%a combo points'},
 {'HONOR_GAIN','Honor gain','+%a honor'}, {'REP_GAIN','Reputation gain','%s +%a'},
 {'REP_LOSS','Reputation loss','%s -%a'}, {'SKILL_GAIN','Skill gain','%s %a'},
 {'EXPERIENCE_GAIN','Experience gain','+%a XP'}, {'KILLING_BLOW','Killing blow','Killed %n'},
 {'PLAYER_KILLING_BLOW','Player killing blow','Killed %n'}, {'NPC_KILLING_BLOW','NPC killing blow','Killed %n'},
 {'EXTRA_ATTACK','Extra attack','%s ×%a'}, {'ENEMY_BUFF','Enemy buff','%s'}, {'MONSTER_EMOTE','Monster emote','%s'},
 {'REACTIVES','Reactive abilities','%s'}, {'SOUL_SHARD','Soul shard','Soul shard'},
}
for _,v in ipairs(notices)do add('NOTIFICATION_'..v[1],'notices',v[2],v[4],false).message=v[3]end
M.comboPointIcon=[[Interface\ComboFrame\ComboPoint]]
local comboPoints,fullComboPoints=M.byID.NOTIFICATION_COMBO_POINTS,M.byID.NOTIFICATION_COMBO_POINTS_FULL
comboPoints.icon,comboPoints.sampleAmount=M.comboPointIcon,3
fullComboPoints.icon,fullComboPoints.sampleAmount=M.comboPointIcon,5
M.castBudgetID='NOTIFICATION_CASTS_REMAINING'
local budget=add(M.castBudgetID,'notices','Casts remaining','notices',false)
budget.message,budget.sticky,budget.sampleAmount='%a casts left · %s',true,1
function M.IsLastPowershift(entry)
 return entry.catOnly and tonumber(entry.spell)==768 and (tonumber(entry.threshold)or 1)==1
end
function M.CastBudgetName(entry)
 if M.IsLastPowershift(entry)then return 'Last powershift' end
 local spell=tonumber(entry.spell)
 return spell and GetSpellInfo and GetSpellInfo(spell)or ('Spell '..tostring(entry.spell))
end
local execute=add('NOTIFICATION_EXECUTE','notices','Execute range','notices',true)
local focus=add('NOTIFICATION_FOCUS_CAST','notices','Interrupt cue for focus','notices',false)
focus.message,focus.sticky,focus.color='Focus · %s',true,{1,.79,.39}
local zf=add('NOTIFICATION_ZF_CAST','notices','Zul’Farrak cast warnings','notices',false)
zf.message,zf.sticky,zf.color='Gahz’rilla · %s',true,{1,.69,.35}
execute.message,execute.sticky,execute.color='Execute!',true,{1,.72,.42}
execute.pow={duration=.34,amplitude=1/3}
execute.sizeScale=2/3
M.byID.NOTIFICATION_COMBAT_ENTER.sizeScale=2/3
M.byID.NOTIFICATION_COMBAT_LEAVE.sizeScale=2/3
add('NOTIFICATION_COOLDOWN','ready','Cooldown ready','ready',false).message='%s ready'
M.schoolEntries={{1,'Physical',{1,1,1}},{2,'Holy',{1,.84,.15}},{4,'Fire',{1,.34,.11}},
 {8,'Nature',{.22,1,.32}},{16,'Frost',{.19,.74,1}},{32,'Shadow',{.66,.31,1}},
 {64,'Arcane',{1,.32,.88}},{20,'Frostfire',{.51,.49,1}}}
M.schools={};for _,entry in ipairs(M.schoolEntries)do M.schools[entry[1]]=entry end
M.trailerEntries={
 {'overheal','Overheal','%a overheal'},{'overkill','Overkill','%a overkill'},
 {'absorb','Absorb','%a absorb'},{'block','Block','%a block'},{'resist','Resist','%a resist'},
 {'glancing','Glancing','Glancing'},{'crushing','Crushing','Crushing'},{'vulnerable','Vulnerability','%a vulnerable'},
 {'merge','Merged hits','x%a'},
}
M.trailerDefaults={};for _,entry in ipairs(M.trailerEntries)do M.trailerDefaults[entry[1]]=entry[3]end
function M.Destination(cfg,route,fallback)
 if route and cfg.areas[route]then return route end
 if fallback and cfg.areas[fallback]then return fallback end
 return cfg.order[1]
end
end

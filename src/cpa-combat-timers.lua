-- Three opt-in displays share one listener and one pool of timed effects.
local E=EpochModsStormscion
local M,C=E.PlayerAuras,E.CPA
local T={keys={'dots','buffs','cooldowns'},frames={}}
M.CombatTimers=T
local labels={dots='My debuffs',buffs='Enemy buffs',cooldowns='Enemy cooldowns'}
T.labels=labels
local defaults={horizon=1,multiTarget=2,timelineBackground=true,timelineUpwards=false,myBuffs=true,outOfCombat=false,icons=true,time=true,names=1,targets=true,keep=true,texture=1,
 dots={mode=1,schoolColors=true,x=-294,y=86},buffs={mode=1,schoolColors=true,x=294,y=86},cooldowns={mode=1,x=294,y=-78}}
for _,key in ipairs(T.keys)do
 local d=defaults[key]
 d.timelineWidth,d.miniWidth,d.miniSize=320,220,22
 d.width,d.height,d.size,d.scale,d.limit=206,18,31,1,6
end
defaults.minimalTimeline,defaults.timelineAuras=false,1
defaults.pinStyle=1
local function included(key,settings)
 return settings[key].mode~=4 or key=='cooldowns' or
  (key=='dots' and settings.timelineAuras~=2)or(key=='buffs' and settings.timelineAuras~=3)
end
function T.Settings()
 local a=E.Settings('auras')
 a.combatTimers=a.combatTimers or {}
 C.MergeMissing(a.combatTimers,defaults)
 return a.combatTimers
end
local fields={}
local function option(path,label,kind,default,options,tip)
 fields[#fields+1]={module='auras',key='combatTimers.'..path,label=label,type=kind,
  default=default,options=options,menu=kind=='select',tooltip=tip}
end
local descriptions={
 dots='Track your timed debuffs on enemies you target, focus or mouse over. The shortest remaining effects appear first.',
 buffs='Show major defensive and offensive buffs such as Evasion and Ice Block. A visible aura supplies its actual expiration when available.',
 cooldowns='Estimate major abilities and interrupts after an enemy player casts them. Talents and server changes can alter these times. A tilde marks estimates.'}
for _,key in ipairs(T.keys)do
 option(key..'.mode',labels[key],'select',1,{'Off','Timer bars','Icons','Timeline'},descriptions[key])
end
option('outOfCombat','Show outside combat','toggle',false,nil,'Show active timers between fights. Each timeline hides when its last timer ends.')
option('dots.schoolColors','Color my debuffs by spell school','toggle',true,nil,'Tint bars, icon borders and timeline markers by spell school. Unrecognized spells stay purple.')
option('buffs.schoolColors','Color enemy buffs by spell school','toggle',true,nil,'Use spell school colors for enemy buffs. Unrecognized spells stay gold.')
option('minimalTimeline','Minimal timeline','toggle',false,nil,'Use three pins at the start, center and end of the scale. Hover an icon for unit names. Minimal width and icon size are saved separately.')
local upwardsLabel='Grow timeline upwards'
option('timelineUpwards',upwardsLabel,'toggle',false,nil,'Put the scale at the bottom and stack timer rows above it.')
option('pinStyle','Timeline pins','select',1,{'Classic','Broad spear','Lancet','Heavy','Needle'},'Choose the gold and iron markers for both timeline layouts.')
option('timelineAuras','Timeline auras','select',1,{'Both','Buffs','Debuffs'},'Filter active timelines by aura type. Enemy cooldowns, timer bars and standalone icons are unchanged.')
option('myBuffs','Show my major buffs on the timeline','toggle',true,nil,'Show major buffs, bursts of speed such as Dash and Sprint, and enabled spell procs lasting up to 60 seconds. Enable Show outside combat to see them between fights.')
option('timelineBackground','Timeline background','toggle',true,nil,'Shade the time scale with a soft gradient. Turn off for a transparent timeline.')
option('horizon','Timeline span','select',1,{'Automatic','30 seconds','1 minute','3 minutes','5 minutes','10 minutes'},
 'Icons travel left toward Now. Automatic uses one minute for effects and five minutes for cooldowns. Longer timers wait at the far edge.')
option('multiTarget','Multi-target tracking','select',2,{'Current target','Smart grouping','Individual targets'},
 'On your debuff timeline, Smart grouping keeps target and focus separate. Others shows one icon per spell with the target count and earliest expiry. Hover for details.')
option('keep','Keep other timers on target change','toggle',true,nil,'Keep off-target bars, standalone icons, enemy buffs and cooldowns. The debuff timeline uses Multi-target tracking instead.')
option('names','Spell names on bars','select',1,{'Full','Short','Hidden'})
option('targets','Show unit names','toggle',true,nil,'Label each timeline row once on the left. Also show names on bars and below standalone icons.')
option('time','Show remaining time','toggle',true)
option('icons','Show icons beside bars','toggle',true)
option('texture','Bar texture','select',1,C.BarTextureNames)
fields[#fields+1]={type='action',module='auras',label='Arrange timers',toolbar=true,arrange='tracker_combatTimers',
 tooltip='Move each enabled display independently. Click it to adjust scale, dimensions and the number of timers.',
 visible=function()local s=T.Settings();return s.dots.mode>1 or s.buffs.mode>1 or s.cooldowns.mode>1 end}
fields[#fields+1]={type='action',module='auras',label='Share timer layout',action=function()return T.OpenSharing()end,
 tooltip='Copy or import timer positions, sizes and display modes. Preview changes before applying them.'}
local sections=C.schemas.auraTrackers.sections
sections[#sections+1]={id='tracker_combatTimers',title='Combat timers',collapsible=false,fields=fields}

-- Representative rank, base cooldown and optional active duration in seconds.
-- The combat log has no authoritative enemy cooldown or talent information.
local catalog={
 {5277,180,15},{31224,90,5},{13750,180,15},{13877,120,15},{1856,180},{1766,10},{14185,480},
 {871,300,12},{12975,180,20},{1719,300,12},{12292,180,30},{6552,10},{72,12},{23920,10,5},{46924,90,6},
 {642,300,12},{498,180,12},{1022,300,10},{1044,25,6},{31884,180,20},{633,1200},
 {19263,90,5},{3045,300,15},{19574,120,10},{34471,0,10},{23989,180},{34490,20},
 {45438,300,10},{12042,120,15},{12472,180,20},{2139,24},{11958,480},{1953,15},
 {33206,180,8},{10060,120,15},{47788,180,10},{47585,120,6},{15487,45},
 {48792,120,12},{55233,60,10},{48707,45,5},{49039,120,10},{47528,10},{47476,120},
 {30823,60,15},{2825,300,40},{32182,300,40},{57994,6},{16166,180,15},
 {18708,180,15},{47241,180,30},{6789,120},{30283,20},
 {22812,60,12},{5217,30,6},{50334,180,15},{22842,180,10},{29166,180,10},{17116,180,10},
}
local resets={[14185]={[5277]=true,[1856]=true},[11958]={[45438]=true,[12472]=true},
 [23989]={[19263]=true,[3045]=true,[34490]=true}}
local spells,byName,observed,schools={},{},{},{}
local readSpellInfo=E.Client and E.Client.GetSpellInfo or function()end
for _,data in ipairs(catalog)do spells[data[1]]=data end
local function indexSpells()
 if next(byName)then return end
 for _,data in ipairs(catalog)do
  local name,_,art=readSpellInfo(data[1])
  if name then data.art=art;byName[name]=data end
 end
end
local cfg,driver,player,target,focus,editing,inCombat
local function readCombat()
 if UnitAffectingCombat then return C.IsClientFlag(UnitAffectingCombat('player'))end
 return C.IsClientFlag(InCombatLockdown())
end
local watched={dots={},buffs={},cooldowns={},personal={}}
local personalTimeline
local active,counts={},{}
local dirty,nextExpiry,nextMotion,nextText=true,math.huge,math.huge,0
local function remove(key,id)
 if watched[key][id]then watched[key][id]=nil;counts[key]=counts[key]-1;dirty=true end
end
local function put(key,guid,unitName,spell,name,art,duration,expires,estimate,stacks)
 local list=watched[key]
 local id=guid..':'..(key=='personal'and spell or name)
 local entry=list[id]
 if not entry then
  if counts[key]>=64 then
   local oldest
   for k,v in pairs(list)do if not oldest or v.expires<list[oldest].expires then oldest=k end end
   remove(key,oldest)
  end
  entry={guid=guid,name=name,unit=unitName or '?',spell=spell,art=art}
  list[id]=entry;counts[key]=counts[key]+1
 end
 if spell and spell~=entry.spell then entry.spell=spell;dirty=true end
 if art and art~=entry.art then entry.art=art;dirty=true end
 if entry.expires==expires and entry.duration==duration and entry.estimate==estimate and entry.stacks==stacks then return entry end
 entry.duration,entry.expires,entry.estimate,entry.stacks=duration,expires,estimate,stacks
 dirty=true
 driver:Show()
 return entry
end
local units={'target','focus','mouseover'}
local revision=0
-- Resolve ranks by localized name once per settings change, never per frame.
local personalSpells={}
local function includePersonal(id)
 if not id then return end
 personalSpells[id]=true
 local name=readSpellInfo(id)
 if name then personalSpells[name]=true end
end
-- Real player auras only. Do not invent enemy cooldowns for these ranks
-- or require the spellbook's load-on-demand rank database.
local personalRanks={
 1850,9821,33357, -- Dash
 22842,22895,22896, -- Frenzied Regeneration
 5229,61336, -- Enrage, Survival Instincts
 2983,8696,11305, -- Sprint
}
local function indexPersonal()
 wipe(personalSpells)
 for _,id in ipairs(personalRanks)do includePersonal(id)end
 for _,data in ipairs(catalog)do if data[3]then includePersonal(data[1])end end
 local base=E.ClassBaseline and E.ClassBaseline()
 if base and base.major then for _,id in ipairs(base.major)do includePersonal(id)end end
 local trackers=M.Trackers
 if trackers and trackers.ClassItems and trackers.Settings().procs.enabled then
  for _,item in ipairs(trackers.ClassItems('procs'))do
   if item.enabled~=false and not item.castOnly then includePersonal(item.id)end
  end
 end
end
local function scanPlayer()
 if not personalTimeline or not player or not UnitBuff then return end
 revision=revision+1
 local now=GetTime()
 for i=1,40 do
  local name,_,art,count,_,duration,expires,_,_,_,id=UnitBuff('player',i)
  if not name then break end
  -- Use original duration so long buffs never appear in their final minute.
  if duration and duration>0 and duration<=60 and expires and expires>now
   and (personalSpells[id]or personalSpells[name])then
   local entry=put('personal',player,YOU or 'You',id,name,art,duration,expires,false,count)
   entry.personal,entry.seen=true,revision
  end
 end
 for id,v in pairs(watched.personal)do
  if v.seen~=revision then remove('personal',id)end
 end
end
local function scan(unit)
 local guid=UnitGUID(unit)
 if not guid or not C.IsClientFlag(UnitCanAttack('player',unit))then return end
 local now=GetTime()
 revision=revision+1
 for _,key in ipairs(T.keys)do
  if key~='cooldowns'and active[key]then
   local dots=key=='dots'
   local read=UnitBuff
   if dots then read=UnitDebuff end
   if type(read)=='function'then
    for i=1,40 do
     local name,_,art,count,_,duration,expires,caster,_,_,id=read(unit,i)
     if not name then break end
     local data=not dots and (spells[id]or byName[name])
     if dots and (caster=='player'or caster and C.IsClientFlag(UnitIsUnit(caster,'player')))or data and data[3]then
      if expires and expires>now and duration and duration>0 then
       if dots and id then observed[id]=duration end
       put(key,guid,UnitName(unit),id,name,art,duration,expires,false,count).seen=revision
      else
       local previous=watched[key][guid..':'..name]
       if previous then previous.seen=revision end
      end
     end
    end
    for k,v in pairs(watched[key])do
     if v.guid==guid and v.seen~=revision then remove(key,k)end
    end
   end
  end
 end
end
local function clearUnit(guid)
 for key,list in pairs(watched)do
  for id,v in pairs(list)do if v.guid==guid then remove(key,id)end end
 end
end
local function enemyPlayer(flags)
 return flags and bit.band(flags,0x440)==0x440
end
local function noteSchool(id,school)
 if id and id>0 and school and school>0 and schools[id]~=school then
  schools[id]=school;dirty=true;driver:Show()
 end
end
local function combat(_,event,source,sourceName,sourceFlags,dest,destName,destFlags,id,name,school,kind)
 if event=='UNIT_DIED'or event=='UNIT_DESTROYED'then clearUnit(dest);return end
 if not name then return end
 if event=='SPELL_AURA_REMOVED'then
  if not dest then return end
  if active.dots and (source==player or not source)then remove('dots',dest..':'..name)end
  if active.buffs then remove('buffs',dest..':'..name)end
  return
 end
 local cast=event=='SPELL_CAST_SUCCESS'
 if not cast and event~='SPELL_AURA_APPLIED'and event~='SPELL_AURA_REFRESH'then return end
 if not cast and active.dots and source==player and kind=='DEBUFF'and dest then
  noteSchool(id,school)
  if not observed[id]then return end
  -- Off-target refreshes have no duration in the log. Use only a duration
  -- previously seen for this exact rank, until a unit scan can correct it.
  local known=watched.dots[dest..':'..name]
  local now=GetTime()
  if not known or known.estimate or known.expires-now<known.duration-.3 then
   local _,_,art=readSpellInfo(id)
   put('dots',dest,destName,id,name,art,observed[id],now+observed[id],true)
  end
  return
 end
 local data=spells[id]or byName[name]
 if not data then return end
 local now=GetTime()
 if cast and active.cooldowns and source and enemyPlayer(sourceFlags)then
  local reset=resets[data[1]]
  if reset then
   for timerID,entry in pairs(watched.cooldowns)do
    local tracked=spells[entry.spell]or byName[entry.name]
    if entry.guid==source and tracked and reset[tracked[1]]then remove('cooldowns',timerID)end
   end
  end
  if data[2]>0 then put('cooldowns',source,sourceName,id,name,data.art,data[2],now+data[2],true)end
 elseif not cast and active.buffs and dest and data[3]and kind=='BUFF'and enemyPlayer(destFlags)then
  local known=watched.buffs[dest..':'..name]
  if not known or known.estimate then put('buffs',dest,destName,id,name,data.art,data[3],now+data[3],true)end
  noteSchool(id,school)
 end
end

local colors={dots={.52,.32,.74},buffs={.79,.48,.14},cooldowns={.23,.53,.73},personal={.31,.80,.57}}
local samples={dots={{172,18,13},{980,24,8},{348,15,4}},buffs={{5277,15,9},{45438,10,3}},cooldowns={{1766,10,6},{5277,180,87},{1856,180,123}}}
local function short(name)
 local initials=name:gsub('(%S+)%s*',function(word)return word:match('^.[\128-\191]*')end)
 return #initials>1 and name:find(' ')and initials or name
end
local function title(v,settings)
 local spell=settings.names==1 and v.name or settings.names==2 and short(v.name)or ''
 if v.stacks and v.stacks>1 then spell=spell..' ×'..v.stacks end
 if settings.targets then return spell==''and v.unit or spell..' · '..v.unit end
 return spell
end
local rim={edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1}
local function tooltip(row)
 local v=row.entry
 if not v then return end
 if not GameTooltip:IsOwned(row)then GameTooltip:SetOwner(row,'ANCHOR_RIGHT')end
 GameTooltip:SetText(v.name,1,.82,.25)
 if v.members then
  local now=GetTime()
  for _,member in ipairs(v.members)do
   local left=member.remaining or member.expires-now
   if left>0 then
    GameTooltip:AddDoubleLine(member.unit,(member.estimate and '~'or '')..M.FormatDuration(left),1,1,1,1,.82,.25)
   end
  end
 else GameTooltip:AddLine(v.unit,1,1,1)end
 if v.estimate then GameTooltip:AddLine('Estimated from the observed spell.',.7,.8,.9)end
 GameTooltip:Show()
end
local function newRow(f)
 local r=CreateFrame('Frame',nil,f)
 r:SetBackdrop(rim)
 local bar=CreateFrame('StatusBar',nil,r);r.bar=bar
 bar:SetMinMaxValues(0,1)
 local back=bar:CreateTexture(nil,'BACKGROUND')
 back:SetAllPoints(bar);back:SetTexture(.035,.04,.055,.87)
 local icon=r:CreateTexture(nil,'ARTWORK');r.icon=icon
 icon:SetTexCoord(.07,.93,.07,.93)
 local swipe=CreateFrame('Cooldown',nil,r,'CooldownFrameTemplate');r.swipe=swipe
 swipe:SetAllPoints(icon);swipe:EnableMouse(false);swipe.noCooldownCount=true
 if swipe.SetDrawEdge then swipe:SetDrawEdge(false)end
 local overlay=CreateFrame('Frame',nil,r);overlay:SetAllPoints(r)
 overlay:SetFrameLevel(swipe:GetFrameLevel()+2)
 for _,key in ipairs({'title','time'})do
  local text=overlay:CreateFontString(nil,'OVERLAY')
  text:SetWordWrap(false);r[key]=text
 end
 r.overlay=overlay
 r:SetScript('OnEnter',tooltip)
 local function clear(self)if GameTooltip:IsOwned(self)then GameTooltip:Hide()end end
 r:SetScript('OnLeave',clear);r:SetScript('OnHide',clear)
 return r
end
local spans={0,30,60,180,300,600}
local marks={0,3,10,20,30,60,120,180,300,600}
local amber={.96,.75,.46}
local function axisX(axis,seconds)
 return axis.pad+axis.factor*math.log(1+math.min(seconds,axis.span)/3)
end
local function stripe(parent,layer)
 local t=parent:CreateTexture(nil,layer)
 t:SetTexture(1,1,1,1)
 return t
end
-- Reuse the same dark metal T and gold inlay on both timeline scales.
local function stylePin(texture,style,up)
 if texture.stormPinStyle==style and texture.stormPinUp==up then return end
 if texture.stormPinStyle~=style then
  texture:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\TimelinePin]]..style..'.tga')
 end
 texture:SetTexCoord(0,1,up and 1 or 0,up and 0 or 1)
 texture.stormPinStyle,texture.stormPinUp=style,up
end
local function scalePin(axis,index)
 local pin=CreateFrame('Frame',nil,axis)
 local height=index==2 and 6 or 7
 pin:SetSize(height*.72,height)
 pin.art=pin:CreateTexture(nil,'ARTWORK')
 pin.art:SetAllPoints(pin)
 return pin
end
local function prepareAxis(f,key,g,settings,tint)
 local a=f.axis
 if not a then
  a=CreateFrame('Frame',nil,f);f.axis=a
  a.ticks={};a.labels={};a.lanes={};a.ordered={}
  -- Fade the tinted backing to transparent at both ends of the scale.
  a.shade={}
  for i=1,2 do
   local bg=stripe(a,'BACKGROUND');a.shade[i]=bg
   bg:SetTexture([[Interface\Buttons\WHITE8X8]])
   if i==1 then
    bg:SetPoint('TOPLEFT',a,'TOPLEFT');bg:SetPoint('BOTTOMRIGHT',a,'BOTTOM')
   else
    bg:SetPoint('TOPLEFT',a,'TOP');bg:SetPoint('BOTTOMRIGHT',a,'BOTTOMRIGHT')
   end
  end
  a.line=stripe(a,'ARTWORK');a.line:SetHeight(2)
  a.line:SetVertexColor(.51,.60,.69,.68)
  a.hot=stripe(a,'OVERLAY');a.hot:SetHeight(2)
  a.hot:SetTexture([[Interface\Buttons\WHITE8X8]])
  a.hot:SetGradientAlpha('HORIZONTAL',amber[1],amber[2],amber[3],.94,amber[1],amber[2],amber[3],0)
 end
 a.span=spans[settings.horizon]or 0
 if a.span==0 then a.span=key=='cooldowns'and 300 or 60 end
 local mini=settings.minimalTimeline
 local up=settings.timelineUpwards==true
 local edge=up and 'BOTTOM'or 'TOP'
 local opposite=up and 'TOP'or 'BOTTOM'
 local direction=up and 1 or -1
 if a.up~=up then
  a:ClearAllPoints();a:SetPoint(edge..'LEFT',f,edge..'LEFT',0,0)
  a.up=up
 end
 local width=mini and g.miniWidth or g.timelineWidth
 local size=mini and g.miniSize or g.size
 local margin=math.max(mini and 11 or 16,math.ceil(size/2))
 a.gutter=not mini and settings.targets and math.min(94,math.floor(width*.25))or 0
 a.pad=margin+a.gutter
 local length=width-a.pad-margin
 a.factor=length/math.log(1+a.span/3)
 a:SetSize(width,mini and 14 or 23)
 a:Show()
 a.size=size;a.pitch=size+(mini and 2 or 5)
 a.start=mini and 16 or 27
 a.depth=nil
 local style=math.max(1,math.min(5,math.floor(tonumber(settings.pinStyle)or 1)))
 if mini then
  a.line:Hide();a.hot:Hide()
  for _,bg in ipairs(a.shade)do bg:Hide()end
  for i,tick in pairs(a.ticks)do tick:Hide();a.labels[i]:Hide()end
  a.pins=a.pins or {}
  for i=1,3 do
   local pin=a.pins[i]or scalePin(a,i)
   a.pins[i]=pin
   stylePin(pin.art,style,up)
   pin:SetScale(math.min(1.5,math.max(1,1/(g.scale or 1))))
   pin:SetPoint('CENTER',a,'LEFT',(a.pad+(i-1)*length/2)/pin:GetScale(),0)
   pin:Show()
  end
  return
 end
 if a.pins then for _,pin in ipairs(a.pins)do pin:Hide()end end
 a.line:Show();a.hot:Show()
 if a.tint~=tint then
  a.tint=tint
  local r,g,b=.024+tint[1]*.10,.035+tint[2]*.10,.055+tint[3]*.12
  a.shade[1]:SetGradientAlpha('HORIZONTAL',r,g,b,0,r,g,b,.76)
  a.shade[2]:SetGradientAlpha('HORIZONTAL',r,g,b,.76,r,g,b,0)
 end
 for _,bg in ipairs(a.shade)do if settings.timelineBackground then bg:Show()else bg:Hide()end end
 a.line:ClearAllPoints();a.line:SetPoint(edge..'LEFT',a,edge..'LEFT',a.pad,direction*17)
 a.line:SetWidth(length)
 a.hot:SetPoint('LEFT',a.line,'LEFT',0,0);a.hot:SetWidth(axisX(a,3)-a.pad)
 -- Reserve space for both endpoints even on narrow timelines.
 local spacing=math.max(46,math.ceil(34/(g.scale or 1)))
 local last=-spacing
 for i,seconds in ipairs(marks)do
  local tick=a.ticks[i]
  local x=axisX(a,seconds)
  if seconds==0 or seconds==a.span or seconds<a.span and x-last>=spacing and x<=a.pad+length-spacing then
   if not tick then
    tick=stripe(a,'OVERLAY');a.ticks[i]=tick
    local text=a:CreateFontString(nil,'OVERLAY');a.labels[i]=text
    C.Font(text,10,'OUTLINE')
    text:SetText(seconds==0 and 'Now'or seconds<60 and seconds..'s'or (seconds/60)..'m')
    if seconds<=3 then text:SetTextColor(unpack(amber))
    else text:SetTextColor(.80,.84,.88)end
   end
   local endpoint=seconds==0 or seconds==a.span
   stylePin(tick,style,up)
   tick:SetSize(endpoint and 4 or 3.5,endpoint and 5 or 4)
   tick:ClearAllPoints();tick:SetPoint(edge,a,edge..'LEFT',x,direction*17);tick:Show()
   local text=a.labels[i]
   text:ClearAllPoints();text:SetPoint(opposite,tick,edge,0,-direction);text:Show()
   last=x
  elseif tick then tick:Hide();a.labels[i]:Hide()end
 end
end
local function byTime(a,b)
 local x,y=a.remaining or a.expires,b.remaining or b.expires
 if x~=y then return x<y end
 if a.guid~=b.guid then return a.guid<b.guid end
 return a.name<b.name
end
local function byUnit(a,b)
 if a.guid==b.guid then return byTime(a,b)end
 if a.personal or b.personal then return a.personal==true end
 if a.guid==target then return true end
 if b.guid==target then return false end
 if a.guid==focus then return true end
 if b.guid==focus then return false end
 return a.guid<b.guid
end
-- The list arrives in expiry order. Collapse before applying the icon limit
-- so a single AoE cannot displace the current target's timers.
local function groupDebuffs(f,list,mode,preview)
 local current=preview and 'A'or target
 local focused=not preview and focus
 local pools=f.debuffGroups
 if not pools then pools={{},{},{},{},bySpell={}};f.debuffGroups=pools end
 for i=1,4 do wipe(pools[i])end
 for _,group in pairs(pools.bySpell)do wipe(group.members)end
 for _,v in ipairs(list)do
  local rank=v.personal and 2 or v.guid==current and 1 or v.guid==focused and 3 or 4
  if rank<=2 or mode~=1 then
   if rank==4 and mode==2 then
    local group=pools.bySpell[v.name]
    if not group then
     group={guid='others',unit='Others',name=v.name,members={}}
     pools.bySpell[v.name]=group
    end
    local members=group.members
    if #members==0 then
     group.spell,group.art,group.duration=v.spell,v.art,v.duration
     group.remaining,group.expires,group.estimate=v.remaining,v.expires,v.estimate
     pools[4][#pools[4]+1]=group
    end
    members[#members+1]=v
   else
    local bucket=pools[rank];bucket[#bucket+1]=v
   end
  end
 end
 for spell,group in pairs(pools.bySpell)do if #group.members==0 then pools.bySpell[spell]=nil end end
 wipe(list)
 for i=1,4 do for _,v in ipairs(pools[i])do list[#list+1]=v end end
end
local function layout(f,key,settings,list,preview,now)
 local g=settings[key]
 local bars=g.mode==2
 f.timeline=g.mode==4
 if f.timeline and key=='dots'then groupDebuffs(f,list,settings.multiTarget,preview)end
 if #list==0 and not(preview and f.timeline)then f.count=0;f:Hide();return end
 local mini=f.timeline and settings.minimalTimeline
 local size=bars and g.height or mini and g.miniSize or g.size
 local width=bars and g.width or size
 local n=math.min(#list,g.limit)
 local tint=colors[key]
 local step=bars and size+3 or width+4
 local height=bars and n*step-3 or size+(settings.targets and 13 or 0)
 if f.timeline then
  prepareAxis(f,key,g,settings,tint)
  -- Unit order on screen is independent of priority at the display limit.
  local ordered=f.axis.ordered
  wipe(ordered)
  for i=1,n do ordered[i]=list[i]end
  table.sort(ordered,mini and byTime or byUnit)
  list=ordered
  f:SetWidth(f.axis:GetWidth())
 else
  if f.axis then f.axis:Hide()end
  f:SetSize(bars and width or n*step-4,height)
 end
 f:SetAlpha(preview and g.hidden and .45 or 1)
 for i=1,n do
  local v=list[i]
  -- A refreshed or re-sorted spell keeps its transition, even if its row changes.
  if not preview and not v.appeared then v.appeared=now end
  local tint=v.personal and colors.personal or g.schoolColors and E.SpellSchoolTint(schools[v.spell]or E.SpellStyle(v.spell))or colors[key]
  local r=f.rows[i]or newRow(f);f.rows[i]=r
  if v.members and #v.members>1 then
   if not r.quantity then
    r.quantity=r.overlay:CreateFontString(nil,'OVERLAY')
    r.quantity:SetPoint('BOTTOMRIGHT',r,'BOTTOMRIGHT',1,-1)
   end
   C.Font(r.quantity,math.max(9,math.min(12,math.floor(size*.34))),'OUTLINE')
   r.quantity:SetText('×'..#v.members);r.quantity:Show()
  elseif r.quantity then r.quantity:Hide()end
  r.tint=tint;r.entry=v;r:EnableMouse(not preview)
  r:SetSize(width,size)
  r:ClearAllPoints();r.x=nil;r.lane=nil;r.urgent=nil
  if f.timeline then
   if not r.stem then
    r.stem=stripe(r,'BACKGROUND');r.stem:SetWidth(1)
   end
   r.firstUnit=not mini and (i==1 or list[i-1].guid~=v.guid)
   if mini then r.stem:Hide()
   else
    r.stem:ClearAllPoints()
    if f.axis.up then r.stem:SetPoint('TOP',r,'BOTTOM',0,0)
    else r.stem:SetPoint('BOTTOM',r,'TOP',0,0)end
    r.stem:SetVertexColor(tint[1],tint[2],tint[3],.78);r.stem:Show()
   end
  else
   if r.stem then r.stem:Hide()end
   r:SetPoint('TOPLEFT',f,'TOPLEFT',bars and 0 or (i-1)*step,bars and -(i-1)*step or 0)
  end
  r:SetBackdropBorderColor(tint[1],tint[2],tint[3],.96)
  local icon=r.icon
  icon:SetSize(size-2,size-2);icon:SetPoint('TOPLEFT',r,'TOPLEFT',1,-1)
  icon:SetTexture(v.art or [[Interface\Icons\INV_Misc_QuestionMark]])
  if not bars or settings.icons then icon:Show()else icon:Hide()end
  local time,label=r.time,r.title
  time:ClearAllPoints();label:ClearAllPoints()
  local font=math.max(9,math.min(13,math.floor(size*.62)))
  C.Font(label,bars and font or 9,'OUTLINE')
  C.Font(time,bars and font or math.max(9,math.min(12,math.floor(size*.37))),'OUTLINE')
  if bars then
   local inset=settings.icons and size or 1
   r.bar:ClearAllPoints();r.bar:SetPoint('TOPLEFT',r,'TOPLEFT',inset,-1)
   r.bar:SetPoint('BOTTOMRIGHT',r,'BOTTOMRIGHT',-1,1)
   r.bar:SetStatusBarTexture(C.ResolveBarTexture(settings.texture))
   r.bar:SetStatusBarColor(unpack(tint));r.bar:Show();r.swipe:Hide()
   time:SetPoint('RIGHT',r,'RIGHT',-5,0)
   label:SetPoint('LEFT',r,'LEFT',inset+5,0);label:SetJustifyH('LEFT')
   local available=width-inset-(settings.time and 50 or 10)
   local text=title(v,settings)
   label:SetWidth(available)
   label:SetText(E.FitUnitName and E.FitUnitName(label,text,available)or text)
  else
   r.bar:Hide()
   if not preview and not f.timeline then
    r.swipe:SetCooldown(v.expires-v.duration,v.duration);r.swipe:Show()
   else r.swipe:Hide()end
   time:SetPoint('CENTER',r,'CENTER',0,0)
   if f.timeline then
    label:SetText('')
    if settings.targets and r.firstUnit then
     C.Font(label,11,'OUTLINE');label:SetJustifyH('RIGHT')
     label:SetWidth(f.axis.gutter-5);label:SetWordWrap(false)
     label:SetText(E.FitUnitName and E.FitUnitName(label,v.unit,f.axis.gutter-5)or v.unit)
    end
   else
    label:SetPoint('TOP',r,'BOTTOM',0,-1);label:SetJustifyH('CENTER')
    label:SetWidth(width+2)
    label:SetText(settings.targets and (E.FitUnitName and E.FitUnitName(label,v.unit,width+2)or v.unit)or '')
   end
  end
  if settings.time then time:Show()else time:Hide()end
  if GameTooltip:IsOwned(r)then
   if preview then GameTooltip:Hide()else tooltip(r)end
  end
  r.last=nil;r:Show()
 end
 for i=n+1,#f.rows do
  local r=f.rows[i]
  if GameTooltip:IsOwned(r)then GameTooltip:Hide()end
  if r.stem then r.stem:Hide()end
  r.entry=nil;r:Hide()
 end
 f.count=n;f:Show()
end
local fadeIn,fadeOut=.14,.22
local function updateRows(f,settings,now)
 local a=f.timeline and f.axis
 local edge=a and a.up and 'BOTTOM'or 'TOP'
 local direction=a and a.up and 1 or -1
 local depth,opacity,firstLane=0,0,1
 local animate=not (E.ReducedMotion and E.ReducedMotion())
 f.nextFade=math.huge
 if a then wipe(a.lanes)end
 for i=1,f.count do
  local row=f.rows[i];local v=row.entry
  local left=v.remaining or math.max(0,v.expires-now)
  local alpha=1
  if animate and v.appeared and not v.remaining then
   local progress=math.min(1,(now-v.appeared)/fadeIn,left/fadeOut)
   if progress<1 then
    progress=math.max(0,progress)
    alpha=progress*progress*(3-2*progress)
    f.nextFade=now
   else f.nextFade=math.min(f.nextFade,v.expires-fadeOut)end
  end
  if row.opacity~=alpha then row:SetAlpha(alpha);row.opacity=alpha end
  if alpha>opacity then opacity=alpha end
  if a then
   if row.firstUnit then firstLane=depth+1 end
   local x,lane=axisX(a,left),firstLane
   while a.lanes[lane] and x-a.lanes[lane]<a.size+4 do lane=lane+1 end
   a.lanes[lane]=x;depth=math.max(depth,lane)
   if row.lane~=lane or math.abs(row.x-x)>=.1 then
    local y=a.start+(lane-1)*a.pitch
    row:SetPoint(edge,f,edge..'LEFT',x,direction*y)
    if row.lane~=lane then
     if not settings.minimalTimeline then row.stem:SetHeight(lane==1 and 7 or 4)end
     if row.firstUnit and settings.targets then
      row.title:SetPoint('RIGHT',f,edge..'LEFT',a.gutter-5,direction*(y+a.size/2))
     end
    end
    row.x,row.lane=x,lane
   end
   if row.urgent~=(left<=3)then
    row.urgent=left<=3
    if row.urgent then row:SetBackdropBorderColor(unpack(amber))
    else row:SetBackdropBorderColor(unpack(row.tint))end
   end
  end
  if row.bar:IsShown()then row.bar:SetValue(left/v.duration)end
  if v.members and row.tooltipSecond~=math.floor(now)then
   row.tooltipSecond=math.floor(now)
   if GameTooltip:IsOwned(row)then tooltip(row)end
  end
  if settings.time and row.last~=math.ceil(left)then
   row.last=math.ceil(left)
   row.time:SetText((v.estimate and '~'or '')..M.FormatDuration(left))
   if left<=3 then row.time:SetTextColor(unpack(amber))else row.time:SetTextColor(1,1,1)end
  end
 end
 if a and f.count==0 then opacity=.5 end
 if a and a.opacity~=opacity then a:SetAlpha(opacity);a.opacity=opacity end
 if a and depth~=a.depth then a.depth=depth;f:SetHeight(depth==0 and a:GetHeight()or a.start+depth*a.pitch)end
end
local function frame(key,parent)
 local f=CreateFrame('Frame',nil,parent or UIParent)
 f.rows={};f.list={}
 if not parent then
  f:SetClampedToScreen(true);T.frames[key]=f
 end
 return f
end
local function sample(f,key,settings)
 wipe(f.list)
 for i,item in ipairs(samples[key])do
  local name,_,art=readSpellInfo(item[1])
  f.list[i]={guid=i==1 and 'A'or 'B',spell=item[1],name=name or 'Spell',unit=i==1 and 'Vale'or 'Nyx',art=art,duration=item[2],remaining=item[3],estimate=key=='cooldowns'}
 end
 if settings[key].mode==4 then
  if not included(key,settings)then wipe(f.list)
  elseif key=='dots'and settings.multiTarget==2 then
   local other=f.list[2]
   f.list[#f.list+1]={guid='C',unit='Ash',spell=other.spell,name=other.name,art=other.art,duration=other.duration,remaining=11}
  end
  if settings.myBuffs and key==personalTimeline then
   local name,_,art=readSpellInfo(22812)
   f.list[#f.list+1]={guid='self',spell=22812,name=name or 'Barkskin',unit=YOU or 'You',art=art,duration=12,remaining=6,personal=true}
  end
  table.sort(f.list,byTime)
 end
 layout(f,key,settings,f.list,true);updateRows(f,settings,0)
end
function T.Embedded(view)
 local s=T.Settings()
 local key
 for _,k in ipairs(T.keys)do
  if s[k].mode==4 then key=k;break end
  if not key and s[k].mode>1 then key=k end
 end
 key=key or 'dots'
 local f=view.timerSample or frame(key,view);view.timerSample=f
 if s[key].mode==1 then s=C.Copy(s);s[key].mode=2 end
 sample(f,key,s)
 f:SetScale(math.min(1.3,(view:GetWidth()-20)/f:GetWidth(),(view:GetHeight()-26)/f:GetHeight()))
 f:SetPoint('CENTER',view,'CENTER',0,-5)
 return labels[key]
end
local function earlier(a,b)
 if a.guid~=b.guid then
  if a.guid==target then return true end
  if b.guid==target then return false end
 end
 if a.expires~=b.expires then return a.expires<b.expires end
 if a.guid~=b.guid then return a.guid<b.guid end
 return a.name<b.name
end
local function render(now)
 local more=false
 local visible=inCombat or cfg.outOfCombat
 nextMotion=math.huge
 for _,key in ipairs(T.keys)do
  local g=cfg[key]
  local f=T.frames[key]
  local preview=editing and g.mode>1
  local personal=key==personalTimeline and counts.personal>0
  if dirty and (preview or visible and (active[key]and counts[key]>0 or personal))then
   f=f or frame(key)
   if not f.stormLayoutDragging then
    local origin=g.mode==4 and cfg.timelineUpwards==true and 'BOTTOMLEFT'or 'TOPLEFT'
    f:SetScale(g.scale);f:ClearAllPoints();f:SetPoint(origin,UIParent,'CENTER',g.x/g.scale,g.y/g.scale)
   end
   if preview then sample(f,key,cfg)
   else
    wipe(f.list)
    for _,v in pairs(watched[key])do
     if key=='dots'and g.mode==4 or cfg.keep or v.guid==target then f.list[#f.list+1]=v end
    end
    if personal then
     for _,v in pairs(watched.personal)do f.list[#f.list+1]=v end
    end
    if #f.list>0 then table.sort(f.list,g.mode==4 and byTime or earlier);layout(f,key,cfg,f.list,false,now)
    else f:Hide()end
   end
  elseif dirty and f then f:Hide()end
  if not preview and f and f:IsShown()then
   updateRows(f,cfg,now)
   if f.count>0 then nextMotion=math.min(nextMotion,g.mode==3 and f.nextFade or now)end
  end
  if counts[key]>0 or personal then more=true end
 end
 dirty=false
 if visible and more and not editing then driver:Show()else driver:Hide()end
end
local function tick()
 local now=GetTime()
 -- Run motion at frame rate. Only revisit the full cache when an effect
 -- changes or expires, including timers hidden by the display limit.
 if dirty or now>=nextExpiry then
  nextExpiry=math.huge
  for key,list in pairs(watched)do
   for id,v in pairs(list)do
    if v.expires<=now then remove(key,id)
    elseif v.expires<nextExpiry then nextExpiry=v.expires end
   end
  end
  render(now)
  nextText=now+.08
  return
 end
 if editing or now<nextMotion and now<nextText then return end
 local textDue=now>=nextText
 nextMotion=math.huge
 for _,key in ipairs(T.keys)do
  local f=T.frames[key]
  if f and f:IsShown()and f.count>0 then
   local icons=cfg[key].mode==3
   if not icons or now>=f.nextFade or textDue and cfg.time then updateRows(f,cfg,now)end
   nextMotion=math.min(nextMotion,icons and f.nextFade or now)
  end
 end
 if textDue then nextText=now+.08 end
end
local function clear()
 wipe(observed)
 wipe(schools)
 for key,list in pairs(watched)do wipe(list);counts[key]=0 end
 dirty=true
end
local function event(_,kind,unit,...)
 if kind=='COMBAT_LOG_EVENT_UNFILTERED'then combat(unit,...)return end
 if kind=='UNIT_AURA'and unit=='player'then
  if personalTimeline then scanPlayer();if dirty then driver:Show()end end
  return
 end
 if kind=='UNIT_AURA'and unit~='target'and unit~='focus'and unit~='mouseover'then return end
 if kind=='PLAYER_ENTERING_WORLD'then clear();inCombat=readCombat()
 elseif kind=='PLAYER_REGEN_DISABLED'or kind=='PLAYER_REGEN_ENABLED'then
  inCombat=kind=='PLAYER_REGEN_DISABLED'
  dirty=true
 end
 local previous,oldFocus=target,focus
 target=UnitGUID('target');focus=UnitGUID('focus')
 if kind=='PLAYER_ENTERING_WORLD'or kind=='PLAYER_REGEN_DISABLED'or kind=='PLAYER_REGEN_ENABLED'then
  player=UnitGUID('player');scanPlayer()
 end
 if active.dots or active.buffs then
  if kind=='UNIT_AURA'then scan(unit)
  elseif kind=='PLAYER_TARGET_CHANGED'then scan('target')
  elseif kind=='PLAYER_FOCUS_CHANGED'then scan('focus')
  elseif kind=='UPDATE_MOUSEOVER_UNIT'then scan('mouseover')
  else for _,token in ipairs(units)do scan(token)end end
 end
 if dirty or previous~=target or oldFocus~=focus then dirty=true;driver:Show()end
end
function T.Apply()
 cfg=T.Settings()
 inCombat=readCombat()
 local enabled=E.ModuleEnabled('auras')
 local any=false
 personalTimeline=nil
 for _,key in ipairs(T.keys)do
  local g=cfg[key]
  local shown=enabled and g.mode>1 and not g.hidden
  active[key]=shown and included(key,cfg)
  if shown and cfg.myBuffs and cfg.timelineAuras~=3 and g.mode==4 then personalTimeline=personalTimeline or key end
  if active[key]then any=true else wipe(watched[key]);counts[key]=0 end
  counts[key]=counts[key]or 0
 end
 if not personalTimeline then wipe(watched.personal)end
 counts.personal=personalTimeline and counts.personal or 0
 if driver then driver:UnregisterAllEvents()end
 if not any and not personalTimeline and not editing then
  if driver then clear();render(GetTime())end
  return
 end
 if not driver then
  driver=CreateFrame('Frame');driver:SetScript('OnEvent',event);driver:SetScript('OnUpdate',tick)
 end
 if active.buffs or active.cooldowns then indexSpells()end
 if personalTimeline then indexPersonal()end
 if not active.dots then wipe(observed)end
 player=UnitGUID('player');target=UnitGUID('target');focus=UnitGUID('focus')
 if any or personalTimeline then
  driver:RegisterEvent('PLAYER_REGEN_DISABLED');driver:RegisterEvent('PLAYER_REGEN_ENABLED')
  if any then driver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')end
  driver:RegisterEvent('PLAYER_ENTERING_WORLD')
  driver:RegisterEvent('PLAYER_TARGET_CHANGED')
  if active.dots or active.buffs or personalTimeline then driver:RegisterEvent('UNIT_AURA')end
  scanPlayer()
  if active.dots or active.buffs then
   driver:RegisterEvent('PLAYER_FOCUS_CHANGED');driver:RegisterEvent('UPDATE_MOUSEOVER_UNIT')
   for _,unit in ipairs(units)do scan(unit)end
  end
 end
 dirty=true;tick(driver,0)
end
function T.Preview(value)
 if not value and not editing then return end
 editing=value;T.Apply()
end

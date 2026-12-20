-- Three opt-in displays share one listener and one pool of timed effects.
local E=EpochModsStormscion
local M,C=E.PlayerAuras,E.CPA
local T={keys={'dots','buffs','cooldowns'},frames={}}
M.CombatTimers=T
local labels={dots='My debuffs',buffs='Enemy buffs',cooldowns='Enemy cooldowns'}
T.labels=labels
local defaults={horizon=1,icons=true,time=true,names=1,targets=true,keep=true,texture=1,
 dots={mode=1,schoolColors=true,x=-294,y=86},buffs={mode=1,schoolColors=true,x=294,y=86},cooldowns={mode=1,x=294,y=-78}}
for _,key in ipairs(T.keys)do
 local d=defaults[key]
 d.timelineWidth=320
 d.width,d.height,d.size,d.scale,d.limit=206,18,31,1,6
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
option('dots.schoolColors','Color my debuffs by spell school','toggle',true,nil,'Tint bars, icon borders and timeline markers by spell school. Unrecognized spells stay purple.')
option('buffs.schoolColors','Color enemy buffs by spell school','toggle',true,nil,'Use spell school colors for enemy buffs. Unrecognized spells stay gold.')
option('horizon','Timeline span','select',1,{'Automatic','30 seconds','1 minute','3 minutes','5 minutes','10 minutes'},
 'Icons travel left toward Now. Automatic uses one minute for effects and five minutes for cooldowns. Longer timers wait at the far edge.')
option('keep','Keep timers when switching targets','toggle',true,nil,'Keep observed timers until expiration, removal or death. Turn off to display only the current target.')
option('names','Spell names on bars','select',1,{'Full','Short','Hidden'})
option('targets','Show enemy names','toggle',true,nil,'Identify the affected enemy on bars and below cooldown icons.')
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
local resets={[14185]={5277,1856},[11958]={45438,12472},[23989]={19263,3045,34490}}
local spells,byName,observed,schools={},{},{},{}
-- Project Epoch uses the tuple API. Keep the table-shaped fallback local to spell metadata.
function E.ReadSpellInfo(id)
 if GetSpellInfo then return GetSpellInfo(id)end
 local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
 if info then return info.name,nil,info.iconID end
end
local function indexSpells()
 if next(spells)then return end
 for _,data in ipairs(catalog)do
  local name,_,art=E.ReadSpellInfo(data[1])
  if name then
   data.art=art;spells[data[1]]=data;byName[name]=data
  end
 end
end
local cfg,driver,player,target,editing
local watched={dots={},buffs={},cooldowns={}}
local active,counts={},{}
local dirty,nextExpiry,moving,nextText=true,math.huge,false,0
local function remove(key,id)
 if watched[key][id]then watched[key][id]=nil;counts[key]=counts[key]-1;dirty=true end
end
local function put(key,guid,unitName,spell,name,art,duration,expires,estimate,stacks)
 local list=watched[key]
 local id=guid..':'..name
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
 if spell and spell~=entry.spell then entry.spell=spell;entry.art=art or entry.art;dirty=true end
 if entry.expires==expires and entry.duration==duration and entry.estimate==estimate and entry.stacks==stacks then return entry end
 entry.duration,entry.expires,entry.estimate,entry.stacks=duration,expires,estimate,stacks
 dirty=true
 driver:Show()
 return entry
end
local units={'target','focus','mouseover'}
local revision=0
local function scan(unit)
 local guid=UnitGUID(unit)
 if not guid or not C.IsClientFlag(UnitCanAttack('player',unit))then return end
 local now=GetTime()
 revision=revision+1
 for _,key in ipairs(T.keys)do
  if key~='cooldowns'and active[key]then
   local dots=key=='dots'
   local read=dots and UnitDebuff or UnitBuff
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
  if active.buffs and byName[name]then remove('buffs',dest..':'..name)end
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
   local _,_,art=E.ReadSpellInfo(id)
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
   for _,other in ipairs(reset)do
    local spell=E.ReadSpellInfo(other)
    if spell then remove('cooldowns',source..':'..spell)end
   end
  end
  if data[2]>0 then put('cooldowns',source,sourceName,id,name,data.art,data[2],now+data[2],true)end
 elseif not cast and active.buffs and dest and data[3]and kind=='BUFF'and enemyPlayer(destFlags)then
  local known=watched.buffs[dest..':'..name]
  if not known or known.estimate then put('buffs',dest,destName,id,name,data.art,data[3],now+data[3],true)end
  noteSchool(id,school)
 end
end

local colors={dots={.52,.32,.74},buffs={.79,.48,.14},cooldowns={.23,.53,.73}}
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
 GameTooltip:SetOwner(row,'ANCHOR_RIGHT')
 GameTooltip:SetText(v.name,1,.82,.25)
 GameTooltip:AddLine(v.unit,1,1,1)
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
 r:SetScript('OnEnter',tooltip)
 r:SetScript('OnLeave',function(self)if GameTooltip:IsOwned(self)then GameTooltip:Hide()end end)
 return r
end
local spans={0,30,60,180,300,600}
local marks={0,2,5,10,20,30,60,120,180,300,600}
local function axisX(axis,seconds)
 return axis.pad+axis.factor*math.log(1+math.min(seconds,axis.span)/3)
end
local function stripe(parent,layer)
 local t=parent:CreateTexture(nil,layer)
 t:SetTexture(1,1,1,1)
 return t
end
local function prepareAxis(f,key,g,settings,tint)
 local a=f.axis
 if not a then
  a=CreateFrame('Frame',nil,f);f.axis=a
  a:SetPoint('TOPLEFT',f,'TOPLEFT',0,0)
  a.ticks={};a.labels={};a.lanes={}
  local bg=stripe(a,'BACKGROUND');bg:SetAllPoints(a);bg:SetVertexColor(.025,.032,.05,.91)
  a.line=stripe(a,'ARTWORK');a.line:SetHeight(3)
  a.hot=stripe(a,'OVERLAY');a.hot:SetHeight(3);a.hot:SetVertexColor(1,.44,.16,.95)
 end
 a.span=spans[settings.horizon]or 0
 if a.span==0 then a.span=key=='cooldowns'and 300 or 60 end
 a.pad=math.max(16,math.ceil(g.size/2))
 local length=g.timelineWidth-2*a.pad
 a.factor=length/math.log(1+a.span/3)
 a:SetSize(g.timelineWidth,23)
 a.line:SetPoint('TOPLEFT',a,'TOPLEFT',a.pad,-17)
 a.line:SetWidth(length);a.line:SetVertexColor(tint[1],tint[2],tint[3],1)
 a.hot:SetPoint('LEFT',a.line,'LEFT',0,0);a.hot:SetWidth(axisX(a,3)-a.pad)
 local last=-100
 for i,seconds in ipairs(marks)do
  local tick=a.ticks[i]
  local x=axisX(a,seconds)
  if seconds<=a.span and x-last>=31 and (seconds==a.span or x<=a.pad+length-31)then
   if not tick then
    tick=stripe(a,'OVERLAY');a.ticks[i]=tick
    tick:SetVertexColor(1,.94,.76,.9);tick:SetSize(1,7)
    local text=a:CreateFontString(nil,'OVERLAY');a.labels[i]=text
    C.Font(text,10,'OUTLINE');text:SetPoint('BOTTOM',tick,'TOP',0,1)
    text:SetText(seconds==0 and 'Now'or seconds<60 and seconds..'s'or (seconds/60)..'m')
    text:SetTextColor(1,seconds==0 and .7 or .93,seconds==0 and .32 or .82)
   end
   tick:SetPoint('TOP',a,'TOPLEFT',x,-15);tick:Show();a.labels[i]:Show()
   last=x
  elseif tick then tick:Hide();a.labels[i]:Hide()end
 end
 a:Show()
 a.size=g.size;a.pitch=g.size+(settings.targets and 16 or 4)
 a.depth=0
end
local function layout(f,key,settings,list,preview)
 local g=settings[key]
 local bars=g.mode==2
 f.timeline=g.mode==4
 local size=bars and g.height or g.size
 local width=bars and g.width or size
 local n=math.min(#list,g.limit)
 local tint=colors[key]
 local step=bars and size+3 or width+4
 local height=bars and n*step-3 or size+(settings.targets and 13 or 0)
 if f.timeline then
  prepareAxis(f,key,g,settings,tint)
  f:SetWidth(g.timelineWidth)
 else
  if f.axis then f.axis:Hide()end
  f:SetSize(bars and width or n*step-4,height)
 end
 f:SetAlpha(preview and g.hidden and .45 or 1)
 for i=1,n do
  local v=list[i]
  local tint=g.schoolColors and E.SpellSchoolTint(schools[v.spell]or E.SpellStyle(v.spell))or colors[key]
  local r=f.rows[i]or newRow(f);f.rows[i]=r
  r.tint=tint;r.entry=v;r:EnableMouse(not preview)
  r:SetSize(width,size)
  r:ClearAllPoints();r.x=nil;r.lane=nil;r.urgent=nil
  if f.timeline then
   if not r.stem then
    r.stem=stripe(f,'BACKGROUND');r.stem:SetWidth(1)
    r.stem:SetPoint('BOTTOM',r,'TOP',0,0)
   end
   r.stem:SetVertexColor(tint[1],tint[2],tint[3],.78);r.stem:Show()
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
  C.Font(time,bars and font or math.min(12,math.floor(size*.37)),'OUTLINE')
  if bars then
   local inset=settings.icons and size or 1
   r.bar:ClearAllPoints();r.bar:SetPoint('TOPLEFT',r,'TOPLEFT',inset,-1)
   r.bar:SetPoint('BOTTOMRIGHT',r,'BOTTOMRIGHT',-1,1)
   r.bar:SetStatusBarTexture(C.ResolveBarTexture(settings.texture))
   r.bar:SetStatusBarColor(unpack(tint));r.bar:Show();r.swipe:Hide()
   time:SetPoint('RIGHT',r,'RIGHT',-5,0)
   label:SetPoint('LEFT',r,'LEFT',inset+5,0);label:SetJustifyH('LEFT')
   label:SetWidth(width-inset-(settings.time and 50 or 10))
   label:SetText(title(v,settings))
  else
   r.bar:Hide()
   if not preview and not f.timeline then
    r.swipe:SetCooldown(v.expires-v.duration,v.duration);r.swipe:Show()
   else r.swipe:Hide()end
   time:SetPoint('CENTER',r,'CENTER',0,0)
   label:SetPoint('TOP',r,'BOTTOM',0,-1);label:SetJustifyH('CENTER')
   label:SetWidth(width+2);label:SetText(settings.targets and v.unit or '')
  end
  if settings.time then time:Show()else time:Hide()end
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
local function updateRows(f,settings,now)
 local a=f.timeline and f.axis
 local depth=0
 if a then wipe(a.lanes)end
 for i=1,f.count do
  local row=f.rows[i];local v=row.entry
  local left=v.remaining or math.max(0,v.expires-now)
  if a then
   local x,lane=axisX(a,left),1
   while a.lanes[lane] and x-a.lanes[lane]<a.size+4 do lane=lane+1 end
   a.lanes[lane]=x;depth=math.max(depth,lane)
   if row.lane~=lane or math.abs(row.x-x)>=.1 then
    local y=27+(lane-1)*a.pitch
    row:SetPoint('TOP',f,'TOPLEFT',x,-y)
    if row.lane~=lane then row.stem:SetHeight(y-20)end
    row.x,row.lane=x,lane
   end
   if row.urgent~=(left<=3)then
    row.urgent=left<=3
    if row.urgent then row:SetBackdropBorderColor(1,.44,.16,1)
    else row:SetBackdropBorderColor(unpack(row.tint))end
   end
  end
  if row.bar:IsShown()then row.bar:SetValue(left/v.duration)end
  if settings.time and row.last~=math.ceil(left)then
   row.last=math.ceil(left)
   row.time:SetText((v.estimate and '~'or '')..M.FormatDuration(left))
   row.time:SetTextColor(1,left<=3 and .5 or 1,left<=3 and .3 or 1)
  end
 end
 if a and depth~=a.depth then a.depth=depth;f:SetHeight(27+depth*a.pitch)end
end
local function frame(key,parent)
 local f=CreateFrame('Frame',nil,parent or UIParent)
 f.rows={};f.list={}
 if not parent then f:SetClampedToScreen(true);T.frames[key]=f end
 return f
end
local function byTime(a,b)
 local x,y=a.remaining or a.expires,b.remaining or b.expires
 if x~=y then return x<y end
 if a.guid~=b.guid then return a.guid<b.guid end
 return a.name<b.name
end
local function sample(f,key,settings)
 wipe(f.list)
 for i,item in ipairs(samples[key])do
  local name,_,art=E.ReadSpellInfo(item[1])
  f.list[i]={spell=item[1],name=name or 'Spell',unit=i==1 and 'Vale'or 'Nyx',art=art,duration=item[2],remaining=item[3],estimate=key=='cooldowns'}
 end
 if settings[key].mode==4 then table.sort(f.list,byTime)end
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
 moving=false
 for _,key in ipairs(T.keys)do
  local g=cfg[key]
  local f=T.frames[key]
  local preview=editing and g.mode>1
  if dirty and (preview or active[key]and counts[key]>0)then
   f=f or frame(key)
   if not f.stormLayoutDragging then
    f:SetScale(g.scale);f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'CENTER',g.x/g.scale,g.y/g.scale)
   end
   if preview then sample(f,key,cfg)
   else
    wipe(f.list)
    for _,v in pairs(watched[key])do
     if cfg.keep or v.guid==target then f.list[#f.list+1]=v end
    end
    if #f.list>0 then table.sort(f.list,g.mode==4 and byTime or earlier);layout(f,key,cfg,f.list,false)
    else f:Hide()end
   end
  elseif dirty and f then f:Hide()end
  if not preview and f and f:IsShown()then
   if g.mode==2 or g.mode==4 then moving=true end
   updateRows(f,cfg,now)
  end
  if counts[key]>0 then more=true end
 end
 dirty=false
 if not more then driver:Hide()end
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
 if editing or not moving and now<nextText then return end
 local textDue=now>=nextText
 for _,key in ipairs(T.keys)do
  local f=T.frames[key]
  if f and f:IsShown()and (cfg[key].mode~=3 or textDue and cfg.time)then
   updateRows(f,cfg,now)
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
 if kind=='UNIT_AURA'and unit~='target'and unit~='focus'and unit~='mouseover'then return end
 if kind=='PLAYER_ENTERING_WORLD'then clear()end
 local previous=target
 target=UnitGUID('target')
 if active.dots or active.buffs then
  if kind=='UNIT_AURA'then scan(unit)
  elseif kind=='PLAYER_TARGET_CHANGED'then scan('target')
  elseif kind=='PLAYER_FOCUS_CHANGED'then scan('focus')
  elseif kind=='UPDATE_MOUSEOVER_UNIT'then scan('mouseover')
  else for _,token in ipairs(units)do scan(token)end end
 end
 if dirty or previous~=target then dirty=true;driver:Show()end
end
function T.Apply()
 cfg=T.Settings()
 local enabled=E.ModuleEnabled('auras')
 local any=false
 for _,key in ipairs(T.keys)do
  local g=cfg[key]
  active[key]=enabled and g.mode>1 and not g.hidden
  if active[key]then any=true else wipe(watched[key]);counts[key]=0 end
  counts[key]=counts[key]or 0
 end
 if driver then driver:UnregisterAllEvents()end
 if not any and not editing then
  if driver then clear();render(GetTime())end
  return
 end
 if not driver then
  driver=CreateFrame('Frame');driver:SetScript('OnEvent',event);driver:SetScript('OnUpdate',tick)
 end
 if active.buffs or active.cooldowns then indexSpells()end
 if not active.dots then wipe(observed)end
 player=UnitGUID('player');target=UnitGUID('target')
 if any then
  driver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED');driver:RegisterEvent('PLAYER_ENTERING_WORLD')
  driver:RegisterEvent('PLAYER_TARGET_CHANGED')
  if active.dots or active.buffs then
   driver:RegisterEvent('UNIT_AURA');driver:RegisterEvent('PLAYER_FOCUS_CHANGED');driver:RegisterEvent('UPDATE_MOUSEOVER_UNIT')
   for _,unit in ipairs(units)do scan(unit)end
  end
 end
 dirty=true;tick(driver,0)
end
function T.Preview(value)
 if not value and not editing then return end
 editing=value;T.Apply()
end

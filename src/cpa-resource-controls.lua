-- Compact shared controls. Do not normalize existing per-meter preferences
-- during load: a shared edit explicitly applies to the whole resource group.
local E=EpochModsStormscion
local R=E and E.Resources
local L=R and R.TimerLanes
if not L then return end
local schema=E.CPA.schemas.resources
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function data()local c,db=L.GetSettings();return db,c end
local get,set=R.Get,R.Set
local getters={
 width=function(d)return d.health.width end,height=function(d)return d.health.height end,
 style=function(d)return d.health.style end,opacity=function(d)return(d.health.color[4]or 1)*100 end,
 backdrop=function(d)return d.health.background end,
 textEnabled=function(d)
  return d.health.enabled~=false and d.health.textEnabled or d.mana.enabled~=false and d.mana.textEnabled
      or d.shield.enabled and not d.shield.hideText or false
 end,
 abbreviated=function(d)return d.health.abbreviatedOnly~=false end,
 fontSize=function(d)return d.health.fontSize*d.health.textScale/100 end,
 outline=function(d)return d.health.outline end,
 warnings=function(d)return d.health.lowAlert and d.mana.lowAlert end,
 animation=function(d)return d.segmentAnimation~=false end,
}
R.Get=function(path)
 if path:match('^lanes%.%a+TickerStyle$')then return get(path)==2 and 2 or 1 end
 local track,option=path:match('^lanes%.(%a+)(ShowBar)$')
 if not track then track,option=path:match('^lanes%.(%a+)(IconMode)$')end
 if not track then track,option=path:match('^lanes%.(%a+)(Value)$')end
 if not track then track,option=path:match('^lanes%.(%a+)(Visibility)$')end
 if track then
  local c=L.GetSettings()
  if c[track..option]~=nil then return c[track..option]end
  if option=='Visibility'then return 1 end
  local first=(L.GetItems(track)or{})[1]
  local ticker=first and(first.source==12 or first.source==13)
  if option=='ShowBar'then return not ticker and not c[track..'IconRing']end
  if option=='Value'then
   local slot=L.slots[track]
   if first and(first.source==2 or first.source==9 or first.source==10)and slot and slot.meter then return R.GetSettings()[slot.meter.kind].textEnabled end
   return ticker or false
  end
  return (ticker or c[track..'IconRing']or first and L.IconAllowed(first.source or 7,first))and 2 or 1
 end
 if path=='continuousMeters'then local db=data();return db.segmentCount==0 end
 if path=='lanes.comboNative'then local _,c=data();return c.comboStyle==1 end
 local kind,style=path:match('^(%a+)%.(%a+)$')
 if(kind=='health'or kind=='mana'or kind=='shield')then
  local db=data();local s=db[kind]
  if style=='opacity'and kind~='shield'then return(s.color[4]or 1)*100 end
  if style=='oocFade'and s[style]==nil then return kind~='shield'and db.oocFade or false end
  if style=='oocOpacity'and s[style]==nil then return kind~='shield'and db.oocOpacity or 50 end
 end
 local bar,suffix=path:match('^lanes%.(%a+)(BackdropOpacity)$')
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(BackdropColor)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(OocFade)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(OocOpacity)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(IconRing)$')end
 if not bar then bar,suffix=path:match('^lanes%.(%a+)(Opacity)$')end
 if bar then
  local _,c=data();local v=c[bar..suffix]
  if v~=nil then return v end
  return suffix=='Opacity'and c.opacity or(suffix=='BackdropColor'and c.backdropColor or(suffix=='BackdropOpacity'and c.backdropOpacity or(suffix=='OocOpacity'and 50 or false)))
 end
 local key=path:match('^common%.(.+)$')
 if key and getters[key]then local db=data();return getters[key](db)end
 return get(path)
end
R.Set=function(path,value,defer)
 local custom=path:match('^lanes%.(%a+)IconSpell$')
 if custom and value~=''and(not tonumber(value)or not GetSpellInfo(tonumber(value)))then return false,'Enter a valid spell ID for the icon.'end
 local iconKey=path:match('^lanes%.(%a+)IconMode$')
 if iconKey and value==1 and not L.IsReadout(iconKey)then
  local c=L.GetSettings()
  if c[iconKey..'ShowBar']==nil then c[iconKey..'ShowBar']=true end
 end
 if path=='continuousMeters'then
  local db=data()
  if value and db.segmentCount~=0 then db.lastSegmentCount=R.SegmentCount(db.segmentCount)end
  return set('segmentCount',value and 0 or R.SegmentCount(db.lastSegmentCount),defer)
 end
 if path=='lanes.comboNative'then return set('lanes.comboStyle',value and 1 or 2,defer)end
 local kind=path:match('^(%a+)%.opacity$')
 if kind=='health'or kind=='mana'then local db=data();db[kind].color[4]=value/100;if defer then return true end;return R.ApplySettings()end
 local key=path:match('^common%.(.+)$')
 if not key then
  local palette=path:match('^lanes%.(.+Color)$')
  if palette then
   local _,c=data()
   for _,name in ipairs(L.keys)do
    local source=c[name..'Source']
    if(palette=='castColor'and source==2)or(palette=='fiveSecondColor'and source==3)or(palette=='debuffColor'and source==6)or(palette=='powerColor'and source==4)or(source==7 and(palette=='hotColor'or palette=='powerColor'or palette=='debuffColor'))then c[name..'Custom']=false end
   end
  end
  return set(path,value,defer)
 end
 if not getters[key]then return false,'Unknown shared resource setting.'end
 local d,c=data()
 if key=='width'or key=='height'then for _,kind in ipairs({'health','mana','shield'})do d[kind][key]=value end
 elseif key=='style'then d.health.style=value;d.mana.style=value;d.shield.segmentStyle=({'rounded','chevron','curved'})[value]or'rounded'
 elseif key=='opacity'then
  d.health.color[4]=value/100;d.mana.color[4]=value/100;d.shield.opacity=value;c.opacity=value
 elseif key=='backdrop'then
  d.health.background=clone(value);d.mana.background=clone(value)
  c.backdropColor={value[1],value[2],value[3]};c.backdropOpacity=(value[4]or 1)*100
 elseif key=='textEnabled'then d.health.textEnabled=value;d.mana.textEnabled=value;d.shield.hideText=not value
 elseif key=='abbreviated'then
  d.readoutFormat=R.Get('readoutFormat')
  d.health.abbreviatedOnly=value;d.mana.abbreviatedOnly=value;d.shield.abbreviated=value
  if not value then d.health.textMode=2;d.mana.textMode=2 end
 elseif key=='fontSize'then
  d.health.fontSize=value;d.mana.fontSize=value;d.health.textScale=100;d.mana.textScale=100;d.shield.textFontSize=value
 elseif key=='outline'then d.health.outline=value;d.mana.outline=value;d.shield.textOutline=({'none','outline','thick'})[value]
 elseif key=='warnings'then d.health.lowAlert=value;d.mana.lowAlert=value;d.health.lowFlash=value;d.mana.lowFlash=value
 elseif key=='animation'then d.segmentAnimation=value;d.shield.segmentAnimation=value
 end
 if defer then return true end
 return R.ApplySettings()
end
local old={};for _,s in ipairs(schema.sections)do old[s.id]=s end
local sections={}
local function section(id,title,fields,editorOnly)
 local s={id=id,title=title,fields=fields or{},editorOnly=editorOnly};sections[#sections+1]=s;return s.fields
end
local function field(list,key,label,kind,min,max,step,options)
 local f={key=key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options}
 if kind=='range'and key and key:lower():match('opacity$')then f.applyMode='live'end
 list[#list+1]=f;return f
end
local function separator(list,label)field(list,nil,label,'separator')end
local function retain(list,id,keys)
 for _,key in ipairs(keys)do for _,f in ipairs(old[id]and old[id].fields or{})do if f.key==key then list[#list+1]=f;break end end end
end
local function relabel(list,labels)
 for _,control in ipairs(list)do control.label=labels[control.key]or control.label end
end
local function segmented()return not R.Get('continuousMeters')end
local function mergedShield()
 local cfg=R.GetSettings()
 return cfg.shield.displayMode==2 and cfg.health.enabled~=false
end
local spacing={}
R.MoverSpacing=spacing
local function moveSpacing(id,key,option,visible)
 local fields={}
 retain(fields,id,{key})
 local control=fields[1]
 if control then
  control.visible=visible
  spacing[option]=control
 end
end
moveSpacing('layout','parallelDistance','meterSpacing')
if spacing.meterSpacing then spacing.meterSpacing.tooltip='Sets your preferred meter separation. The HUD can spread the two sides farther apart to clear their bars and readouts.' end
moveSpacing('layout','parallelSpacing','segmentSpacing')
moveSpacing('layout','segmentGapPixels','pillGap',segmented)
moveSpacing('lane_appearance','lanes.gap','barSpacing')
if spacing.barSpacing then spacing.barSpacing.tooltip='Sets your preferred gap between bars. Visible readouts and icons can increase it automatically.' end
moveSpacing('shield','shield.gap','shieldSpacing',function()
 local cfg=R.GetSettings()
 return cfg.shield.enabled and not mergedShield()
end)
local list=section('layout','Layout')
sections[#sections].inlineLayout=true;sections[#sections].collapsible=false
retain(list,'layout',{'parallelHorizontal','parallelDirection','parallelScale','parallelCurvature'})
relabel(list,{parallelHorizontal='Horizontal layout',parallelDirection='Curve direction',parallelScale='HUD scale',parallelCurvature='Curvature'})
list=section('segments','Meters')
field(list,'continuousMeters','Use continuous bars').default=false
field(list,'segmentCount','Segment count','range',10,32,1).visible=segmented
field(list,'common.style','Segment shape','select',nil,nil,nil,{'Rounded pills','Soft chevrons','Curved rectangles'}).visible=segmented
field(list,'common.width','Meter width','range',8,60,1)
field(list,'common.height','Segment height','range',3,24,.25).visible=segmented
field(list,'common.animation','Animate gains and losses')
retain(list,'layout',{'segmentTint'})
list[#list].label='Color gains and losses'
list[#list].visible=function()return segmented()and R.Get('common.animation')end
local glimmer=field(list,'segmentEndGlimmer','End glimmer')
glimmer.visible=segmented
glimmer.default=false;glimmer.tooltip='Adds a thin white glimmer to the outer edge of the last Health and Power segments.'
list[#list+1]={type='action',key='openSpellTracking',label='Open Spell Tracking',
 tooltip='Manage spells that tint health and power bars.',visible=function()return E.SpellEffects~=nil end,
 action=function()return E.SpellEffects.Open(1)end}
list=section('text','Readouts')
local function textVisible()return R.Get('common.textEnabled')end
field(list,'common.textEnabled','Show meter values')
local format=field(list,'readoutFormat','Value format','select',nil,nil,nil,{[2]='Value only',[3]='Percentage only',[5]='Value above percentage'})
format.default=2
format.tooltip='Choose how to show health and mana. Other powers and shields show amounts. A percentage appears below the amount when both are enabled.'
field(list,'common.abbreviated','Abbreviate values')
field(list,'common.fontSize','Text size','range',8,32,1)
field(list,'common.outline','Text outline','select',nil,nil,nil,{'None','Outline','Thick outline'})
retain(list,'status_text',{'statusTextInherit','statusTextAuraTint','health.textColor','mana.textColor','shield.textColor'})
relabel(list,{statusTextInherit='Match meter color',['health.textColor']='Health text color',
 ['mana.textColor']='Power text color',['shield.textColor']='Shield text color'})
for _,kind in ipairs({'health','mana','shield'})do
 for _,control in ipairs(list)do
  if control.key==kind..'.textColor'then
   control.visible=function()
    local meter=R.GetSettings()[kind]
    return meter and meter.enabled~=false and (kind=='shield'and not meter.hideText or kind~='shield'and meter.textEnabled)
   end
  end
 end
end
local function healthTextVisible()
 local health=R.GetSettings().health
 return health.enabled~=false and health.textEnabled
end
field(list,'statusIcons','Debuff icons below health').visible=healthTextVisible
local squares=field(list,'statusIconSquares','Use colored squares');squares.visible=healthTextVisible
squares.visibleWhen={key='statusIcons',notEquals=false}
squares.tooltip='Show colored squares for the active debuff types below health.'
for i=2,#list do list[i].visible=list[i].visible or textVisible end
field(list,'common.warnings','Low health and mana warnings').tooltip=
 'Pulse the readout and flash the meter when crossing below 25% health or 10% mana.'
if R.HorizontalTimers and R.HorizontalTimers.appearance then sections[#sections+1]=R.HorizontalTimers.appearance end
list=section('lane_appearance','Timer bars')
retain(list,'lane_appearance',{'lanes.width','lanes.castWidth','lanes.swingWidth','lanes.hotColor','lanes.powerColor','lanes.debuffColor','lanes.fiveSecondColor','lanes.compact','lanes.timingGuides','lanes.sealTwistGuide','lanes.flashEnabled','lanes.flashRatio'})
relabel(list,{['lanes.width']='Duration bar width',['lanes.castWidth']='Cast width',['lanes.swingWidth']='Swing width',
 ['lanes.compact']='Move active bars inward',['lanes.flashRatio']='Flash threshold (%)'})
local catSwing=field(list,'lanes.hideCatSwing','Hide player attack bar in Cat Form')
catSwing.default=true;catSwing.visible=function()return UnitClass and select(2,UnitClass('player'))=='DRUID'end
if not (R.HorizontalTimers and R.HorizontalTimers.appearance)then
 retain(list,'lane_appearance',{'lanes.castColor','lanes.swingColor'})
 local separate=field(list,'lanes.separateChannelColor','Use a separate channel color');separate.default=false
 local channel=field(list,'lanes.channelColor','Channel color','color');channel.default={.25,.8,1};channel.rgbOnly=true
 channel.visibleWhen={key='lanes.separateChannelColor',equals=true}
end
local resetBars=field(list,nil,'Reset bar assignments','action');resetBars.method='ResetTimerLanes'
resetBars.tooltip='Restore the preset bar assignments. This removes custom bars and their priority lists.'
list=section('combo','Combo points')
sections[#sections].visible=function()
 local c=L.GetSettings()
 for _,key in ipairs(L.keys)do
  local source=c[key..'Source']
  if not c[key..'Deleted']and (source==11 or source==8 and L.HasListCombo(L.GetItems(key)))then return true end
 end
 return false
end
local numberStyle=R.ComboPoints.numberStyle
local function comboDots()return R.Get('lanes.comboStyle')~=numberStyle end
field(list,'lanes.comboStyle','Combo point style','select',nil,nil,nil,{'Native dots','Custom dots','Number in a circle'}).default=1
local compactCombo=field(list,'lanes.comboCompact','Compact combo points')
compactCombo.default=false;compactCombo.visible=comboDots
field(list,'lanes.comboSize','Point size','range',6,32,1)
local comboSpacing=field(list,'lanes.comboSpacing','Extra point spacing','range',0,20,1)
comboSpacing.default=0;comboSpacing.applyMode='live';comboSpacing.visible=comboDots
comboSpacing.tooltip='Adds space between adjacent points. In full mode, the row can extend past the meter ends.'
local function comboColors()local style=R.Get('lanes.comboStyle');return style==2 or style==numberStyle end
field(list,'lanes.comboColor','Filled circles','color').visible=comboColors
field(list,'lanes.comboEmptyColor','Empty circles','color').visible=comboColors
list=section('shield','Shields')
sections[#sections].visible=function()return R.GetSettings().shield.enabled end
retain(list,'shield',{'shield.displayMode','shield.shellThickness','shield.flashExpiringShield','shield.attach','shield.outside'})
for _,control in ipairs(list)do
 if control.key=='shield.attach'or control.key=='shield.outside'then
  control.visibleWhen=nil;control.visible=function()return not mergedShield()end
 elseif control.key=='shield.shellThickness'then
  control.visibleWhen=nil;control.visible=mergedShield
 end
end
local stacked=field(list,'shield.stackedReadout','Stack shield above health');stacked.default=true
stacked.visibleWhen={key='shield.displayMode',equals=2}
stacked.tooltip='Merged mode: shield on the first line, health below it, each in its own color. Disable to use the compact health/shield line.'
-- Item gears contain genuine per-item behavior, never another copy of shared
-- width/opacity/font controls. Colors and priorities remain contextual.
list=section('health','Health',nil,true)
retain(list,'health',{'health.visibility','health.shieldFade','health.lowHealthOpacity'})
retain(list,'prediction',{'healPrediction','healPredictionOpacity'})
local function druid()return UnitClass and select(2,UnitClass('player'))=='DRUID'end
list=section('mana',druid()and'Power'or'Mana',nil,true)
retain(list,'mana',{'mana.visibility'})
if UnitClass and select(2,UnitClass('player'))=='PRIEST'then retain(list,'spirit_tap',{'mana.spiritTapText'})end
local onTarget=field(list,'mana.showOnEnemyTarget','Show energy / rage with an enemy target');onTarget.default=true
onTarget.visible=function()local class=select(2,UnitClass('player'));local power=R.PowerType and R.PowerType();return class=='ROGUE'or class=='WARRIOR'or class=='DRUID'or power==1 or power==3 end
onTarget.tooltip='Keeps the power segment visible while targeting a living enemy in energy or rage form, even at full energy or zero rage. Mana, health and disabled segments keep their normal visibility rules.'
local active=field(list,'druidActivePower','Show energy / rage in forms');active.default=true;active.visible=druid
local manaReadout=field(list,'druidManaReadout','Show mana below form power');manaReadout.default=true;manaReadout.visible=druid
local energy=field(list,'druidEnergyColor','Energy color','color');energy.rgbOnly=true;energy.default={1,.85,.12};energy.visible=function()return druid()or select(2,UnitClass('player'))=='ROGUE'end
local rage=field(list,'druidRageColor','Rage color','color');rage.rgbOnly=true;rage.default={1,.16,.12};rage.visible=function()return druid()or select(2,UnitClass('player'))=='WARRIOR'end
function L.EnsureEditorSection(key)
 local id='lane_'..key
 for _,s in ipairs(sections)do if s.id==id then if E.AddResourceSearchSection then E.AddResourceSearchSection(s)end;return end end
 list=section(id,'Bar settings',nil,true)
 local bottom=L.IsReadout and L.IsReadout(key)
 local prefix='lanes.'..key
 local function supportsIcon()
  if bottom then return true end
  for _,item in ipairs(L.GetItems(key)or{})do
   local s=item.source
   if item.type=='spell'or s and(s>=3 and s<=6 or s==12 or s==13)then return true end
  end
  return false
 end
 if not bottom then field(list,prefix..'ShowBar','Show bar').visible=supportsIcon end
 local icon=field(list,prefix..'IconMode','Show icon','select',nil,nil,nil,{'None','Spell icon','Custom icon'})
 icon.visible=supportsIcon
 local art=field(list,prefix..'IconSpell','Icon spell ID','text')
 art.visible=function()return supportsIcon()and R.Get(prefix..'IconMode')==3 end
 art.tooltip='Use the artwork from any spell ID. The tracked spell stays the same.'
 field(list,prefix..'Value','Show value').visible=function()
  return bottom or supportsIcon()or L.HasListCast(L.GetItems(key))or L.HasListSwing(L.GetItems(key))
 end
 field(list,prefix..'Visibility','Visibility','select',nil,nil,nil,{'When active','In combat','Outside combat'}).visible=supportsIcon
 if bottom then
  separator(list,'Appearance')
  field(list,prefix..'Size','Icon size','range',14,48,1).applyMode='live'
  field(list,prefix..'Gap','Vertical gap','range',0,24,1).applyMode='live'
  field(list,prefix..'IconRing','Show timer progress')
 end
 local style=field(list,prefix..'TickerStyle','Ticker style','select',nil,nil,nil,{'Fill from bottom','Outer ring'})
 style.default=1
 style.tooltip='Show the next energy or mana tick as a rising circle or a ring around the icon.'
 style.visible=function()
  if bottom and not R.Get(prefix..'IconRing')or not bottom and R.Get(prefix..'IconMode')==1 then return false end
  for _,entry in ipairs(L.GetItems(key)or{})do
   if entry.type=='timer'and(entry.source==12 or entry.source==13)then return true end
  end
  return false
 end
 if bottom then
  field(list,nil,'Attach to bar','action').action=function()return E.ChooseReadoutAnchor(key)end
  field(list,nil,'Detach and keep position','action').action=function()return L.SetReadoutAnchor(key,nil,false)end
  field(list,nil,'Center in row','action').action=function()return L.SetReadoutAnchor(key,nil,true)end
 end
 separator(list,'Effects and priority')
 local picker=field(list,'lanes.'..key..'Items','Priority list (first active wins)','spelllist');picker.laneKey=key
 if bottom then
  picker.noFlash=true;picker.help='The first active effect appears in this position.'
  if E.AddResourceSearchSection then E.AddResourceSearchSection(sections[#sections])end
  return
 end
 list[#list+1]={type='action',label='Apply & edit spells',action=function()return E.OpenResourceSpellEffects(key)end,
  visible=function()return E.SpellEffects and E.OpenResourceSpellEffects end}
 separator(list,'Appearance')
 local ring=field(list,'lanes.'..key..'IconRing','Show timer around icon')
 ring.default=false
 ring.visible=function()
  for _,item in ipairs(L.GetItems(key)or{})do
   if item.type=='spell'or(item.type=='timer'and item.source>=4 and item.source<=6)then return true end
  end
  return false
 end
 ring.tooltip='Wrap this bar’s timed buffs, debuffs and HoTs around their spell icons. The ring keeps the duration bar width and color.'
 field(list,'lanes.'..key..'Opacity','Fill opacity (%)','range',0,100,5)
 field(list,'lanes.'..key..'BackdropColor','Empty backdrop','color').rgbOnly=true
 field(list,'lanes.'..key..'BackdropOpacity','Backdrop opacity (%)','range',0,100,5)
 separator(list,'Advanced')
 field(list,'lanes.'..key..'OocFade','Fade outside combat')
 local ooc=field(list,'lanes.'..key..'OocOpacity','Outside combat opacity (%)','range',0,100,5);ooc.visibleWhen={key='lanes.'..key..'OocFade',equals=true}
 if E.AddResourceSearchSection then E.AddResourceSearchSection(sections[#sections])end
end
for _,key in ipairs(L.keys)do L.EnsureEditorSection(key)end
for _,s in ipairs(sections)do
 if s.id=='health'or s.id=='mana'or s.id=='shield'then
  local key=s.id;local fields=s.fields
  separator(fields,'Appearance and opacity')
  field(fields,key..'.'..(key=='shield'and'meterColor'or'color'),'Fill color','color').rgbOnly=true
  field(fields,key..'.opacity','Fill opacity (%)','range',0,100,5)
  if key~='shield'then field(fields,key..'.background','Empty segment color','color').alpha=true end
  field(fields,key..'.oocFade','Fade outside combat')
  local ooc=field(fields,key..'.oocOpacity','Outside combat opacity (%)','range',0,100,5);ooc.visibleWhen={key=key..'.oocFade',equals=true}
 end
end
for _,s in ipairs(sections)do for _,f in ipairs(s.fields)do
 if f.key and f.key:find('common.',1,true)==1 then f.tooltip=f.tooltip or 'Applies to health, power and shield.'end
end end
schema.sections=sections;schema.compactControls=true
schema.focusSections=true;schema.hideFocusPreview=true;schema.hidePreview=true
schema.actions={{label='Arrange HUD',method='SetUnlocked',toolbarLabel='Arrange HUD',
 tooltip='Move the HUD. Click its handle to adjust spacing and scale.'},{label='Reset resource layout',method='ResetPositions'}}
schema.note='Show the Resources HUD.'

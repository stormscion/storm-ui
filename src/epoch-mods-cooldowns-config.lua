do
local E=EpochModsStormscion
local C,D=E.CPA,E.Cooldowns
local function f(key,label,kind,min,max,step,options)
 return{key=key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options,default=D.defaults[key]}
end
local numbers={f('text','Show countdown numbers'),f('textSize','Text size','range',6,40,1),
 f('fit','Fit text inside icons'),f('decimals','Decimals below 3 seconds'),
 f('format','Time format','select',nil,nil,nil,{'Compact · 2m','Clock · 1:30'}),
 {type='separator',label='Time colors'},f('colorByExpiry','Color by time remaining'),
 f('soonColor','Last 5 seconds','color'),f('shortColor','Up to 1 minute','color'),f('longColor','Long cooldowns','color')}
numbers[1].aliases={'timer text','aura duration text','cooldown numbers'}
for _,field in ipairs(numbers)do
 if field.type=='color'then field.visibleWhen={key='colorByExpiry',equals=true}end
end
local swipe=f('swipe','Show cooldown shading')
swipe.aliases={'swipe','sweep','cooldown spiral'}
local opacity=f('swipeOpacity','Swipe strength (%)','range',0,100,5)
opacity.aliases={'global swipe opacity','cooldown shading opacity'}
local function choice(key,label,options)
 return{key=key,label=label,type='select',options=options,default=1}
end
local auraCountdown=choice('countdownDisplay','Countdown display',
 {'On icon','Below icon','On icon in combat','Below icon in combat','Hidden'})
auraCountdown.module='auras';auraCountdown.default=2
auraCountdown.tooltip='Applies to both player aura rows. Combat-only modes show debuff and defensive buff timers during combat.'
local sections={
 {id='cooldown_numbers',title='Global: Countdown numbers',columns=2,fields=numbers},
 {id='cooldown_swipes',title='Global: Swipes & expiry',columns=2,fields={swipe,opacity,
  f('flash','Pulse shortly before aura expiration'),f('warning','Pulse during final duration (%)','range',1,100,1)}},
 {id='timer_playerAuras',title='Global: Player aura timers',fields={auraCountdown}},
}
local surfaces={}
local visibility={[true]='Show',[false]='Hide'}
local function shared(key,label,options,unit)
 return {key=key,label=label,default=D.defaults[key],options=options,unit=unit}
end
local sharedSwipe=shared('swipe','Shared cooldown shading',visibility)
local sharedStrength=shared('swipeOpacity','Shared swipe strength',nil,'%')
local sharedNumbers=shared('text','Shared countdown numbers',visibility)
local sharedPulse=shared('flash','Shared expiry pulse',visibility)
local function gearFallback()
 return D.Settings().enabled==false and E.ItemRackIntegration and E.ItemRackIntegration.Available()
end
for _,surface in ipairs(D.surfaces)do
 local key='surfaces.'..surface.id..'.'
 local inherit={'Use shared setting','Show','Hide'}
 local fields={choice(key..'swipe','Cooldown shading',inherit),
  {key=key..'customOpacity',label='Override swipe strength',type='toggle',default=false,override=sharedStrength},
  {key=key..'opacity',label='Swipe strength (%)',type='range',min=0,max=100,step=5,default=70,
   override=sharedStrength,visibleWhen={key=key..'customOpacity',equals=true}}}
 fields[1].override=sharedSwipe
 if surface.text then
  local options=surface.combat and {'Use shared setting','Show','Hide','Combat only'}or inherit
  local countdown=choice(key..'text','Countdown numbers',options)
  countdown.override=sharedNumbers
  if surface.combat then countdown.tooltip='Combat only shows countdowns for important effects during combat.'end
  fields[#fields+1]=countdown
 end
 if surface.flash then
  local pulse=choice(key..'flash','Expiry pulse',inherit);pulse.override=sharedPulse
  fields[#fields+1]=pulse
 end
 if surface.id=='actions'then
  local ready=f('actionReadyFlash','Flash when an action cooldown ends')
  ready.aliases={'cooldown complete','cooldown ready'}
  fields[#fields+1]=ready
 end
 if surface.id=='playerBuffs'or surface.id=='playerDebuffs'then
  local buff=surface.id=='playerBuffs'
  fields[#fields+1]={module='auras',key=buff and'buffTimerSize'or'debuffTimerSize',
   label='Countdown font size',type='range',min=6,max=24,default=buff and 18 or 12}
 end
 if surface.id=='equipment'then
  for _,option in ipairs({{'CooldownCount','Gear Rack fallback countdowns'},
   {'LargeNumbers','Larger Gear Rack numbers'},{'Cooldown90','Gear Rack seconds below 90s'}})do
   local field={module='itemrack',key='native.'..option[1],label=option[2],type='toggle',visible=gearFallback}
   if option[1]~='CooldownCount'then field.visibleWhen={key='native.CooldownCount',equals=true}end
   fields[#fields+1]=field
  end
 end
 surfaces[surface.id]={id='timer_'..surface.id,title=surface.title,fields=fields}
end
local function add(id,title)
 local section=surfaces[id];section.title=title or section.title
 sections[#sections+1]=section
end
add('nativeAuras','Global: Blizzard auras')
add('playerBuffs','Buff: Player')
sections[#sections+1]={id='timer_procTracker',title='Buff: Proc tracker',fields={
 {module='auras',key='trackers.procs.showDuration',label='Show countdown numbers',type='toggle',default=false}}}
add('groupBuffs','Buff: Party & raid')
add('playerDebuffs','Debuff: Player')
add('nameplates','Debuff: Nameplates')
add('groupFrames','Debuff: Party & raid')
add('actions')
add('equipment','Equipment & Gear Rack')
add('trinkets')
add('rings')
sections[#sections+1]={id='timer_spellTracker',title='Spell cooldown tracker',fields={
 {module='auras',key='trackers.cooldowns.showDuration',label='Show countdown numbers',type='toggle',default=true}}}
sections[#sections+1]={id='cooldown_ownership',title='Native cooldowns',fields={
 f('enabled','Manage action, equipment and ring cooldowns')}}
C.schemas.cooldowns={title='CD Tracking',description='Shared timer styling with overrides for individual displays.',noMaster=true,
 hideActions=true,focusSections=true,collapsibleSections=true,sections=sections}
function D.OpenPolicy(scope)
 E.OpenConfig()
 if scope and E.SelectConfigSection and E.SelectConfigSection('cooldowns','timer_'..scope)then return true end
 return E.SelectConfigPage('cooldowns')
end
C.LinkTimerPolicy=function(schema,scope)
 schema.sections[#schema.sections+1]={id='timers_icons',title='CD Tracking',fields={
  {type='action',label='Open CD Tracking',method=function()return D.OpenPolicy(scope)end},
 }}
end
for module,scope in pairs({auras='playerAuras',auraTrackers='procTracker',nameplates='nameplates',groupFrames='groupBuffs'})do
 if C.schemas[module]then C.LinkTimerPolicy(C.schemas[module],scope)end
end
end

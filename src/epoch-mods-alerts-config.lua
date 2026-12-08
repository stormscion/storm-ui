do
local E=EpochModsStormscion;local A=E.Alerts
A.KindLabels={SCHOOL_INTERRUPT='Interrupt lockout',STUN='Stun',SILENCE='Silence',INCAP='Incapacitate',FEAR='Fear',HORROR='Horror',CYCLONE='Cyclone',BANISH='Banish',POLYMORPH='Polymorph',SAP='Sap',CHARM='Charm',DISORIENT='Disorient',FREEZE='Freeze',SHACKLE='Shackle',SLEEP='Sleep',ROOT='Root',DISARM='Disarm'}
local function validMessage(text)return type(text)=='string'and#text>0 and#text<=240 and not text:find('[\r\n%z]')end
local sections={}
local function section(title,fields,extra)local s=extra or{};s.title=title;s.fields=fields;sections[#sections+1]=s end
local function f(key,label,kind,min,max,step,options,default)
 return{key=key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options,default=default}
end
section('Loss of Control',{
 f('loc.enabled','Show Loss of Control',nil,nil,nil,nil,nil,true),
 f('loc.frameScale','Display scale','range',.25,2,.05,nil,A.seed.frameScale),
 f('loc.showBackground','Show background',nil,nil,nil,nil,nil,A.seed.showBackground),
 f('loc.showRedLines','Show red lines',nil,nil,nil,nil,nil,A.seed.showRedLines),
 f('loc.enableAnimations','Animate new alerts',nil,nil,nil,nil,nil,true),
 f('loc.enablePulse','Pulse when effects overlap',nil,nil,nil,nil,nil,true),
 f('loc.showStatusText','Show status name',nil,nil,nil,nil,nil,true),
 f('loc.dynamicTextOn','Dynamic text placement',nil,nil,nil,nil,nil,true),
 f('loc.timerDecimal','Decimal timer',nil,nil,nil,nil,nil,A.seed.timerDecimal),
 f('loc.soundEnabled','Play alert sound',nil,nil,nil,nil,nil,false),
 {type='action',label='Reset LoC appearance',method='ResetVisual'},
}, {collapsible=false})
local category={};for _,kind in ipairs(A.Kinds)do if kind~='ANY'then category[#category+1]=f('loc.displayTypeByKind.'..kind,A.KindLabels[kind],'select',nil,nil,nil,{[0]='Off',[1]='Brief alert',[2]='Full duration'},2)end end
section('Control categories',category,{id='control_categories',collapsible=true})
section('Announcement routing',{
 f('routing.partyOnly','Only in party',nil,nil,nil,nil,nil,true),
 f('routing.allowRaid','Allow in raids',nil,nil,nil,nil,nil,false),
},{collapsible=false})
section('Incoming control announcements',{
 f('announcements.channel','Announcement channel','select',nil,nil,nil,A.ChannelLabels,4),
 f('announcements.timer','Include remaining time',nil,nil,nil,nil,nil,true),
 f('announcements.message','Shared message','text',nil,nil,nil,nil,'I am {type}{timer}'),
},{collapsible=false})
local choices={}
for _,kind in ipairs(A.Kinds)do choices[#choices+1]=f('announcements.types.'..kind,A.StatusNames[kind]:gsub('^%l',string.upper),'toggle',nil,nil,nil,nil,false)end
choices[#choices+1]={type='action',label='Reset announcement settings',method='ResetAnnouncements'}
section('Announce selected effects',choices,{collapsible=false})
section('Outgoing interrupts',{
 f('outgoing.enabled','Announce interrupts',nil,nil,nil,nil,nil,false),
 f('outgoing.icon','Show interrupt and silence icons',nil,nil,nil,nil,nil,true),
 f('outgoing.channel','Announcement channel','select',nil,nil,nil,A.ChannelLabels,4),
 f('outgoing.message','Interrupt message','text',nil,nil,nil,nil,A.defaults.outgoing.message),
 f('outgoing.silence','Announce silences without an interrupted cast',nil,nil,nil,nil,nil,false),
 f('outgoing.silenceMessage','Silence message','text',nil,nil,nil,nil,A.defaults.outgoing.silenceMessage),
},{collapsible=false})
local function castsEnabled()
 local s=A.Settings().casts
 return s.resurrections or s.utility
end
local casts={
 f('casts.resurrections','Announce resurrections'),
 f('casts.utility','Announce selected utility spells'),
 f('casts.channel','Announcement channel','select',nil,nil,nil,{'Local','Party','Raid','Group'},4),
 f('casts.resurrectionMessage','Resurrection message','text',nil,nil,nil,nil,A.defaults.casts.resurrectionMessage),
 f('casts.utilityMessage','Utility cast message','text',nil,nil,nil,nil,A.defaults.casts.utilityMessage),
}
casts[1].default=false;casts[1].aliases={'combat res','battle res','battle rez','rebirth','revive','resurrection'}
casts[1].tooltip='Announce player-cast resurrections when a cast begins, including Rebirth. Instant resurrections announce when cast successfully.'
casts[2].default=false;casts[2].tooltip='Announce successful casts of the selected class abilities and any spells you add below.'
casts[3].visible=castsEnabled;casts[3].tooltip='Group uses Party or Raid according to your group. Announcement routing still applies.'
casts[4].visibleWhen={key='casts.resurrections',equals=true}
casts[4].tooltip='Use {target} for the ally’s name and {spell} for the resurrection spell.'
local utilityOnly={key='casts.utility',equals=true}
casts[5].visibleWhen=utilityOnly;casts[5].tooltip='Use {spell} for the spell, {target} for the target, and {onTarget} to add “ on Target” when a target is available.'
for _,spell in ipairs(A.ClassCastSpells())do
 local id=spell[1]
 local name=GetSpellInfo(id)
 if name then
  casts[#casts+1]={key='casts.presets.'..id,label=name,type='toggle',default=true,visibleWhen=utilityOnly}
 end
end
casts[#casts+1]={key='casts.spellIds',label='Additional spells',type='text',default='',findSpell='append',maxLetters=240,
 visibleWhen=utilityOnly,tooltip='Search for spells to add or enter their IDs separated by commas.',validate=function(value)
  if value:find('[^%d%s,;]')then return nil,'Enter spell IDs separated by spaces or commas.'end
  local ids,seen={},{}
  for token in value:gmatch('%d+')do
   local id=tonumber(token)
   if id<1 or id>2147483647 or not GetSpellInfo(id)then return nil,'Unknown spell ID: '..token end
   if not seen[id]then seen[id]=true;ids[#ids+1]=tostring(id)end
  end
  if #ids>24 then return nil,'Use at most 24 additional spells.'end
  return table.concat(ids,', ')
 end}
section('Cast announcements',casts,{id='cast_announcements',collapsible=false})
local effects=E.AlertEffects
local lowChannels=A.Copy(A.ChannelLabels);lowChannels[8]='No chat message'
section('Low resource and potion cooldown',{
 f('low.enabled','Enable low-resource alert',nil,nil,nil,nil,nil,true),
 f('low.resource','Resource','select',nil,nil,nil,{'Mana','Health','Current power'},1),
 f('low.manaThreshold','Below mana (%)','range',1,99,1,nil,5),
 f('low.threshold','Below resource (%)','range',1,99,1,nil,10),
 f('low.channel','Channel','select',nil,nil,nil,lowChannels,2),
 f('low.message','Message','text',nil,nil,nil,nil,'OOM pot CD'),
 f('low.sound','Sound','select',nil,nil,nil,effects.SoundLabels,0),
 {type='action',label='Play selected sound',action=function()effects.PlaySound(A.Settings().low.sound)end,
  tooltip='Play the selected sound locally.'},
 f('low.emote','Voiced emote','select',nil,nil,nil,effects.EmoteLabels,''),
 f('low.cooldown','Minimum repeat interval (s)','range',5,300,5,nil,60),
 f('low.requirePotion','Require potion cooldown',nil,nil,nil,nil,nil,true),
 f('low.combatOnly','Only in combat',nil,nil,nil,nil,nil,true),
 f('low.potionIds','Potion item IDs','text',nil,nil,nil,nil,A.defaults.low.potionIds),
 {type='action',label='Reset low-resource alert',method='ResetLow'},
},{collapsible=false})
section('Troubleshooting',{
 {type='readout',label='Status',readoutHeight=45,readout=function()
  return A.failed or A.waiting or ''
 end},
 {type='action',label='Retry Alerts setup',method='ApplySettings'},
},{collapsible=false,visible=function()return A.failed or A.waiting end})
E.CPA.schemas.alerts={title='Alerts',description='Shows loss-of-control effects and sends the chat announcements you choose.',sections=sections,collapsibleSections=true,hideActions=false}
for _,s in ipairs(sections)do for _,field in ipairs(s.fields)do
 if field.key=='loc.showStatusText'then field.tooltip='Show the control-effect name beside its icon. Uncheck to center the remaining time on the icon instead: whole seconds at one second or more, tenths below one second. Announcements and effect detection are unchanged.'end
 if field.key=='loc.dynamicTextOn'or field.key=='loc.timerDecimal'then field.visibleWhen={key='loc.showStatusText',equals=true}end
 if field.key=='announcements.channel'then field.tooltip='Controls chat announcements only. Party/Raid/Group is silent when that channel is unavailable; the Loss of Control icon stays visible according to its own display settings.'end
 local key=field.key
 if key=='loc.displayTypeByKind.SCHOOL_INTERRUPT'then field.tooltip='Show the interrupting ability when a spell cast is stopped. If the lockout duration is unknown, the icon appears briefly without a countdown.'end
 if key=='routing.partyOnly'then field.tooltip='Restrict chat announcements to a party. Raid announcements have a separate switch.'
 elseif key=='routing.allowRaid'then field.tooltip='Allow any of the rules to announce while in a raid. Set its channel to Group or Raid for group chat.'
 elseif key=='outgoing.enabled'then field.tooltip='Announce confirmed interrupts from you or your pet. Set the message below using {enemy}, {interrupted} and {ability}.'
 elseif key=='outgoing.icon'then field.tooltip='Briefly show the ability icon when your interrupt or silence lands. Incoming loss of control takes priority.'
 elseif key=='outgoing.silence'then field.tooltip='Announce when a tracked silence debuff lands without interrupting a cast. If both events occur, only the interrupt is announced.'
 elseif key=='outgoing.silenceMessage'then field.tooltip='Use {enemy} and {ability} in the message.'
 elseif key=='announcements.message'then field.tooltip='Use {type} for the effect, such as stunned or silenced. Use {timer} for the remaining time when Include remaining time is checked.'
 elseif key=='low.message'then field.tooltip='Use {resource} for the resource name, {percent} for the current percentage, or {potion} for the potion name.'
 elseif key=='low.channel'then field.tooltip='Choose No chat message for a sound-only alert.'
 elseif key=='low.sound'then field.tooltip='Play a local sound when the resource alert fires.'
 elseif key=='low.emote'then field.tooltip='Use a native voiced emote in place of the chat message. The alert uses the same combat and group rules.'
 elseif key=='outgoing.message'then field.tooltip='Use {enemy} for the target, {interrupted} for their cast, and {ability} for your interrupt.'
 elseif key=='low.resource'then field.tooltip='Mana checks the real mana pool, including while shapeshifted. The mana rule also requires a potion on cooldown.'
 elseif key=='low.manaThreshold'then field.visibleWhen={key='low.resource',equals=1};field.tooltip='Announce only when mana is strictly below this percentage and a mana potion is on cooldown.'
 elseif key=='low.threshold'or key=='low.requirePotion'then field.visibleWhen={key='low.resource',notEquals=1}end
 if key=='outgoing.silenceMessage'then field.visible=function()local s=A.Settings().outgoing;return s.enabled and s.silence end
 elseif key and key:find('^outgoing%.')and key~='outgoing.enabled'then field.visibleWhen={key='outgoing.enabled',equals=true}end
 if key=='low.message'or key=='announcements.message'or key=='outgoing.message'or key=='outgoing.silenceMessage'
  or key=='casts.resurrectionMessage'or key=='casts.utilityMessage'then field.maxLetters=240;field.validate=function(text)if not validMessage(text)then return nil,'Use a message from 1 to 240 characters on one line.'end;return text end end
 if field.key=='low.potionIds'then field.validate=function(text)
  if text:find('[^%d%s,;]')then return nil,'Use potion item IDs separated by spaces or commas.'end
  local ids,seen={},{};for token in text:gmatch('%d+')do local id=tonumber(token)
   if id<1 or id>2147483647 then return nil,'Item IDs must be positive integers.'end
   if not seen[id]then seen[id]=true;ids[#ids+1]=tostring(id)end
  end
  if #ids>40 then return nil,'Use at most 40 potion item IDs.'end;return table.concat(ids,', ')
 end end
end end
end

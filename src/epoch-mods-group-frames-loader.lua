do
local E=EpochModsStormscion
local C=E.CPA
local addon='StormUIGroupFrames'
local L={}
E.GroupFramesLoader=L
local defaults={enabled=false,solo=false,role=1,followGroupRole=false,power=2,threatBar=false,personalThreatWarning=true,showHeals=true,showShields=true,fadeOutOfRange=true,
 showHots=true,showDefensives=true,showDispels=true,colorDebuffIcons=true,showMissing=false,showPreparation=true,
 showRoles=true,showLeader=true,showLootMaster=true,showThreat=true,hideNameInCombat=false,
 textOutline=2,rangeDistance=2,rangeOpacity=45,
 party={native=false,showSelf=false,hidePortrait=false,barTexture=1,tooltipsAtFrame=true,width=133,height=33,powerHeight=3,gap=5,scale=100,
  x=26,y=-210,horizontal=false,pets=true},
 raid={native=false,showSelf=false,hidePortrait=false,barTexture=1,width=86,height=28,gap=3,scale=100,
  x=26,y=-245,horizontal=false,groupsVertical=false,groupGap=6,tanks=false,keepTanks=false},
 tanks={x=26,y=-181,horizontal=true},
}
for _,layout in ipairs({defaults.party,defaults.raid})do
 layout.showNames=true;layout.nameSize=9;layout.nameColor={1,1,1}
 layout.healthText=1;layout.healthSize=10;layout.healthColor={1,1,1}
end
C.defaults.groupFrames=defaults
function L.Settings()
 return C.MergeMissing(E.Settings('groupFrames'),defaults)
end
function L.Conflict()
 return IsAddOnLoaded and not not (IsAddOnLoaded('Grid2') or IsAddOnLoaded('Grid2PriestCompact'))
end
function L.Available()
 return GetAddOnMetadata and GetAddOnMetadata(addon,'Version')~=nil
end
local driver=CreateFrame('Frame')
local loaded,failed
local function runtime(forPreview)
 if E.GroupFrames then return E.GroupFrames end
 if InCombatLockdown()then return nil,'Group Frames will initialize when combat ends.'end
 if failed then return nil,'Group Frames could not load. See the first Lua error.'end
 if not L.Available()then return nil,'Restart WoW to load the Group Frames package.'end
 if not forPreview and L.Conflict()then return nil,'Disable Grid2 and reload to use Storm UI group frames.'end
 if not loaded then loaded=LoadAddOn(addon) end
 if not E.GroupFrames then failed=true;return nil,'Group Frames could not load.'end
 return E.GroupFrames
end
function L.ApplySettings()
 local cfg=L.Settings()
 if not cfg.enabled and not E.GroupFrames then return true end
 if InCombatLockdown()then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return true end
 local active=cfg.enabled and not L.Conflict()
 if not active and not E.GroupFrames then return true end
 local frames=runtime()
 if frames then
  frames.Apply(cfg,active)
  if frames.RefreshPreviews then frames.RefreshPreviews()end
 end
 return true
end
function L.Arrange()
 if E.Setup and E.Setup.StartArrangement then return E.Setup.StartArrangement('groupFrames')end
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenArrange()
end
function L.OpenArrangement()
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenArrange(true)
end
function L.AnchorArrangement(toolbar)
 if E.GroupFrames then E.GroupFrames.AnchorArrangement(toolbar)end
end
function L.CloseArrangement()
 if E.GroupFrames then E.GroupFrames.CloseArrangement()end
end
function L.Tracking()
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenTracking()
end
function L.Bindings()
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenBindings()
end
function L.SetProvider(choice)
 local spell=E.Settings('spellRules')
 spell.provider=choice
 if E.GroupFrames then L.ApplySettings()end
end
function L.Status()
 if not L.Available()then return 'Restart WoW to load the Group Frames package.'end
 if L.Conflict()then return 'Grid2 owns your group frames. Disable Grid2 and reload to switch.'end
 return 'Using the '..E.SpellRules.Active()..' spell ruleset.'
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event)
 self:UnregisterEvent(event)
 L.ApplySettings()
end)
local function section(id,title,fields)return {id=id,title=title,fields=fields,collapsible=false}end
local function toggle(key,label,tip)return {key=key,label=label,type='toggle',tooltip=tip}end
local function selectField(key,label,options)return {key=key,label=label,type='select',options=options}end
local barTextureOptions={'Use Unit Frames',unpack(C.BarTextureNames or {})}
local function textureField(key,label)
 return {key=key,label=label,type='select',menu=true,options=barTextureOptions,default=1}
end
local function textFields(layout)
 local names={key=layout..'.showNames',equals=true}
 local health={key=layout..'.healthText',notEquals=3}
 return {
  toggle(layout..'.showNames','Show player names'),
  {key=layout..'.nameSize',label='Name text size',type='range',min=6,max=14,step=1,default=9,visibleWhen=names},
  {key=layout..'.nameColor',label='Name text color',type='color',rgbOnly=true,default={1,1,1},visibleWhen=names},
  selectField(layout..'.healthText','Health readout',{'Missing HP','Current HP','Off'}),
  {key=layout..'.healthSize',label='Health text size',type='range',min=6,max=14,step=1,default=10,visibleWhen=health},
  {key=layout..'.healthColor',label='Health text color',type='color',rgbOnly=true,default={1,1,1},visibleWhen=health},
 }
end
C.RegisterModule('groupFrames',L,{title='Group Frames',focusSections=true,
 note='Party and Raid share spell tracking. Arrange each layout independently.',
 actions={{type='action',label='Arrange group frames',method='Arrange',width=144,toolbar=true,tooltip=L.Status}},
 sections={
  section('group_layout','Layouts',{
   toggle('solo','Show a Storm UI self tile when solo'),
   toggle('party.native','Use Blizzard frames in a party'),
   toggle('raid.native','Use Blizzard frames in a raid'),
   textureField('party.barTexture','Party and solo bar texture'),
   textureField('raid.barTexture','Raid bar texture'),
   toggle('party.tooltipsAtFrame','Anchor party tooltips to frames','Turn this off to use the native bottom-right tooltip position.'),
   selectField('role','Role preset',{'Generalist','Healer','Damage Dealer','Tank','Auto'}),
   toggle('followGroupRole','Follow my assigned group role','Use the role assigned in your party or raid. Use your selected preset when no role is assigned.'),
   selectField('power','Raid and solo power bars',{'Off','Mana only','All power'}),
   selectField('textOutline','Text outline',{'Normal','Thin','Thick'}),
   toggle('fadeOutOfRange','Dim out-of-range group frames'),
   {key='rangeDistance',label='Range threshold',type='select',options={'10 yards','30 yards','40 yards'},default=2,
    visibleWhen={key='fadeOutOfRange',equals=true},tooltip='Uses the client’s proximity checks. Distance can vary slightly by character.'},
   {key='rangeOpacity',label='Out-of-range opacity (%)',type='range',min=5,max=100,step=5,default=45,
    visibleWhen={key='fadeOutOfRange',equals=true}},
  }),
  section('group_party_text','Party text',textFields('party')),
  section('group_raid_text','Raid text',textFields('raid')),
  section('group_tracking','Tracking',{
   {type='action',label='Edit tracked spells',method='Tracking'},
   toggle('showHots','Show my healing-over-time effects'),
   toggle('showDefensives','Show active defensives'),
   toggle('showDispels','Highlight debuffs I can remove'),
   toggle('colorDebuffIcons','Color debuff icon borders'),
   toggle('showPreparation','Show class preparation buffs outside combat'),
   toggle('showMissing','Show missing buffs on party and solo frames', 'Reminds you outside combat. An equivalent effect from another caster satisfies the reminder.'),
   toggle('showThreat','Highlight allies with aggro'),
   toggle('personalThreatWarning','Warn me about my threat','In the Damage Dealer preset, show a warning on your own frame as you approach pulling aggro.'),
   toggle('threatBar','Show threat bars on allies','Show threat against your hostile target in the Generalist, Healer and Tank presets.'),
   {type='action',label='Healing & absorbs settings',action=function()return E.HealingStyle.Open()end},
  }),
  section('group_badges','Group information',{
   toggle('showLeader','Show the group leader'),
   toggle('showRoles','Show tank and healer roles'),
   toggle('showLootMaster','Show the master looter'),
  }),
  section('group_bindings','Bindings',{
   {type='action',label='Configure click bindings',method='Bindings'},
  }),
 }})
end

-- Native class artwork and reversible presentation for Blizzard unit/action frames.
do
local E=EpochModsStormscion
local P,I,C=E.PlayerFrame,E.Interface,E.CPA
if not P or not I or not C then return end
local function yes(value)return value==true or value==1 end
local function vehicle()
 return PlayerFrame and PlayerFrame.state=='vehicle' or UnitHasVehicleUI and yes(UnitHasVehicleUI('player'))
end

local atlas=[[Interface\TargetingFrame\UI-Classes-Circles]]
local cells={WARRIOR=0,MAGE=1,ROGUE=2,DRUID=3,HUNTER=4,SHAMAN=5,PRIEST=6,WARLOCK=7,PALADIN=8,DEATHKNIGHT=9}
local portraits={}
local Class={};P.ClassPortraits=Class
local classHooked
local function portraitFrame(unit)
 if unit=='player'then return PlayerFrame,PlayerPortrait or PlayerFrame and PlayerFrame.portrait end
 return TargetFrame,TargetFramePortrait or TargetFrame and TargetFrame.portrait
end
local function releasePortrait(unit,restoreTexture)
 local record=portraits[unit];if not record then return end
 portraits[unit]=nil
 local texture=record.texture
 texture:SetTexCoord(unpack(record.coords))
 if restoreTexture and texture:GetTexture()==atlas then SetPortraitTexture(texture,unit)end
end
function Class.BeforeAura()
 releasePortrait('player',not SetPortraitToTexture)
end
function Class.Paint(texture,unit)
 local cell=UnitIsPlayer and yes(UnitIsPlayer(unit))and cells[select(2,UnitClass(unit))]
 if not cell then return false end
 local x,y=(cell%4)/4,math.floor(cell/4)/4
 texture:SetTexture(atlas);texture:SetTexCoord(x,x+.25,y,y+.25)
 return true
end
function Class.Update(unit)
 local toggled=unit=='player'and Class.player or unit=='target'and Class.target
 local aura=unit=='player'and P.portrait
 if aura and aura.auraTexture then return end
 local _,texture=portraitFrame(unit)
 local class=toggled and not(unit=='player'and vehicle())and yes(UnitIsPlayer(unit))and select(2,UnitClass(unit))
 local cell=cells[class]
 if not texture or cell==nil then releasePortrait(unit,true);return end
 local record=portraits[unit]
 if record and record.texture~=texture then releasePortrait(unit,true);record=nil end
 if not record then
  record={texture=texture,coords={texture:GetTexCoord()}};portraits[unit]=record
 end
 if record.cell~=cell or texture:GetTexture()~=atlas then
  local x,y=(cell%4)/4,math.floor(cell/4)/4
  texture:SetTexture(atlas);texture:SetTexCoord(x,x+.25,y,y+.25)
  record.cell=cell
 end
end
function Class.Apply()
 local enabled=E.ModuleEnabled('playerframe')
 local settings=E.Settings('playerframe')
 Class.player=enabled and settings.playerClassPortrait==true
 Class.target=enabled and settings.targetClassPortrait==true
 if (Class.player or Class.target)and not classHooked and UnitFramePortrait_Update then
  hooksecurefunc('UnitFramePortrait_Update',function(frame)
   if frame==PlayerFrame then
    local aura=P.portrait
    if aura and aura.nativeArtwork and aura.auraTexture then SetPortraitToTexture(aura.anchor,aura.auraTexture)
    else Class.Update('player')end
   elseif frame==TargetFrame then Class.Update('target')end
  end)
  classHooked=true
 end
 Class.Update('player');Class.Update('target')
end

local actionGroups={}
local legacyBars={'main','bottomLeft','bottomRight','right','right2','stance','pet'}
local function barSettings(settings)
 local bars=settings.actionBarFade
 if type(bars)=='table'then return bars end
 if not yes(settings.actionBarsFadeOutOfCombat)then return end
 bars={}
 for _,id in ipairs(legacyBars)do bars[id]=true end
 settings.actionBarFade=bars
 return bars
end
local records,gryphons,hoverSources={},{},{}
local transitions={}
local active,opacity,combatOnly,noHover={},{},{},{}
local fades={};P.Presentation=fades
function fades.SetActionGroups(groups)actionGroups=groups end
local driver,pending
local function writeAlpha(record,value)
 local widget=record.widget
 local current=widget:GetAlpha()
 -- Track external alpha edits as the new baseline, including mover changes.
 if current~=record.last then record.base=current end
 local desired=record.base*(record.inheritsFade and 1 or value)*(record.layoutAlpha or 1)
 if math.abs(current-desired)>.001 then widget:SetAlpha(desired);current=widget:GetAlpha()end
 record.last=current
end
local function releaseAlpha(record)
 if record.last and record.widget:GetAlpha()==record.last then record.widget:SetAlpha(record.base)end
 record.base,record.last=nil,nil
end
local function isCombat()
 return UnitAffectingCombat and yes(UnitAffectingCombat('player'))or InCombatLockdown()
end
local function hoverMode()
 local focused=GetMouseFocus and GetMouseFocus()
 while focused do
  local record=records[focused]
  local mode=record and record.mode or hoverSources[focused]
  if mode and active[mode]then return mode end
  focused=focused.GetParent and focused:GetParent()
 end
end
local function animate(_,dt)
 if pending then fades.Refresh(false)end
 local step=dt/.18
 for record in pairs(transitions)do
  if record.progress<record.goal then record.progress=math.min(record.goal,record.progress+step)
  else record.progress=math.max(record.goal,record.progress-step)end
  writeAlpha(record,record.progress)
  if record.progress==record.goal then transitions[record]=nil end
 end
 if not next(transitions) and not pending then driver:SetScript('OnUpdate',nil)end
end
local function wake()
 if driver and not driver:GetScript('OnUpdate')then driver:SetScript('OnUpdate',animate)end
end
local function hoverChanged(widget)
 local record=records[widget]
 local mode=record and record.mode or hoverSources[widget]
 if mode and active[mode]and not noHover[mode]and not combatOnly[mode]then pending=true;wake()end
end
function fades.TrackHover(widget,mode)
 if hoverSources[widget]then return end
 hoverSources[widget]=mode
 widget:HookScript('OnEnter',hoverChanged);widget:HookScript('OnLeave',hoverChanged)
end
local function register(widget,mode)
 if not widget or records[widget]then return end
 records[widget]={widget=widget,mode=mode,progress=1,goal=1}
 widget:HookScript('OnEnter',hoverChanged);widget:HookScript('OnLeave',hoverChanged)
end
function fades.TrackActionWidget(widget,mode)
 if active[mode]then register(widget,mode)end
end
function fades.Refresh(fromSettings)
 pending=false
 if not driver then return end
 local fight,vehicleActive=isCombat(),vehicle()
 local hovered=not fight and not vehicleActive and hoverMode()
 for _,record in pairs(records)do
  local mode=record.mode
  if active[mode]and (not vehicleActive or combatOnly[mode])then
   local urgent=mode=='player'and P.CombatGlow and P.CombatGlow.lowActive
   local editing=combatOnly[mode] and I.IsActionBarEditing and I.IsActionBarEditing(mode)
   local goal
   if fight or urgent or (editing and combatOnly[mode]) then goal=1
   elseif combatOnly[mode]then goal=0
   elseif hovered==mode and not noHover[mode]then goal=1
   else goal=opacity[mode]end
   record.goal=goal
   if urgent then record.progress=1 end
   if fromSettings or urgent then writeAlpha(record,record.progress)end
   transitions[record]=record.progress~=goal and true or nil
  else
   transitions[record]=nil;record.progress,record.goal=1,1
   if record.layoutAlpha then writeAlpha(record,1)
   elseif record.last then releaseAlpha(record)end
  end
 end
 if next(transitions)then wake()end
end
function fades.SetLayoutAlpha(widget,mode,alpha,inheritsFade)
 if alpha~=nil then register(widget,mode)end
 local record=records[widget]
 if not record then return end
 record.layoutAlpha=alpha
 record.inheritsFade=inheritsFade
 if alpha==nil and not active[mode]then releaseAlpha(record)
 else writeAlpha(record,active[mode]and record.progress or 1)end
end
local events={'PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','PLAYER_TARGET_CHANGED',
 'UNIT_ENTERED_VEHICLE','UNIT_EXITED_VEHICLE'}
local endCaps={'MainMenuBarLeftEndCap','MainMenuBarRightEndCap'}
local editingActionArt
local function updateDecorations(hide)
 for _,name in ipairs(endCaps)do
  local texture=_G[name]
  if hide and texture then
   local record=gryphons[name]
   if not record or record.widget~=texture then
    if record then releaseAlpha(record)end
    record={widget=texture};gryphons[name]=record
   end
   writeAlpha(record,0)
  elseif gryphons[name]then releaseAlpha(gryphons[name]);gryphons[name]=nil end
 end
end
function fades.SetActionArtHidden(hidden)
 if editingActionArt==hidden then return end
 editingActionArt=hidden
 updateDecorations(hidden or (E.ModuleEnabled('interface')and E.Settings('interface').hideGryphons==true))
end
local function alphaPercent(value)
 return math.max(.1,math.min(1,(tonumber(value)or 35)/100))
end
function fades.Apply()
 local unitSettings,interface=E.Settings('playerframe'),E.Settings('interface')
 local unitsOn,interfaceOn=E.ModuleEnabled('playerframe'),E.ModuleEnabled('interface')
 active.player=unitsOn and unitSettings.playerFadeOutOfCombat==true
 active.target=unitsOn and unitSettings.targetFadeOutOfCombat==true
 local bars=barSettings(interface)
 local anyBar=false
 local fadeOpacity=alphaPercent(interface.actionBarsFadeOpacity)
 for _,group in ipairs(actionGroups)do
  local id=group.id
  combatOnly[id]=interfaceOn and C.Get('interface','actionBarCombatOnly.'..id,false)==true
  noHover[id]=C.Get('interface','actionBarFadeHover.'..id,true)==false
  opacity[id]=alphaPercent(C.Get('interface','actionBarFadeOpacity.'..id,fadeOpacity*100))
  local enabled=interfaceOn and (combatOnly[id] or bars and yes(bars[id]))
  active[id]=enabled
  anyBar=anyBar or enabled
 end
 opacity.player=alphaPercent(unitSettings.unitFadeOpacity);opacity.target=opacity.player
 local hide=interfaceOn and (interface.hideGryphons==true or editingActionArt)
 local use=active.player or active.target or anyBar or hide or Class.player
 if use and not driver then
  driver=CreateFrame('Frame')
  driver:SetScript('OnEvent',function(_,event,unit)
   if unit and (event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE')and unit~='player'then return end
   if event=='PLAYER_ENTERING_WORLD'then fades.Apply()
   else
    if event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE'then
     Class.Update('player')
     if P.CombatGlow then P.CombatGlow.Apply()end
    end
    fades.Refresh(true)
   end
  end)
 end
 if use and not fades.listening then
  for _,event in ipairs(events)do driver:RegisterEvent(event)end
  fades.listening=true
 elseif not use and fades.listening then
  driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil);fades.listening=nil
 end
 if active.player then register(PlayerFrame,'player')end
 if active.target then register(TargetFrame,'target')end
 for _,group in ipairs(actionGroups)do
  if active[group.id]then
   if group.names then
    for _,name in ipairs(group.names)do register(_G[name],group.id)end
   else
    for index=1,group.count do
     register(_G[group.prefix..index],group.id)
     if group.other then register(_G[group.other..index],group.id)end
    end
   end
  end
 end
 if hide or next(gryphons)then updateDecorations(hide)end
 fades.Refresh(true)
end
local applyPlayer=P.ApplySettings
P.ApplySettings=function(...)
 local first,second=applyPlayer(...)
 Class.Apply();fades.Apply()
 return first,second
end
local applyInterface=I.ApplySettings
I.ApplySettings=function(...)
 local first,second=applyInterface(...)
 fades.Apply()
 return first,second
end
local interfaceDefaults={actionBarsFadeOpacity=35,hideGryphons=false}
if E.Profiles then E.Profiles.RegisterDefaults('interface',interfaceDefaults)end
local sections=C.schemas.interface.sections
sections[#sections+1]={id='action_bars',title='Action bars',fields={
 {key='hideGryphons',label='Hide action bar gryphons',type='toggle',default=false,
  tooltip='Hide the two decorations at the ends of the main action bar, including alternate faction artwork.'},
}}
end


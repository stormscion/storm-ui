do
local E=EpochModsStormscion
local G,L=E.GroupFrames,E.GroupFramesLoader
local driver=CreateFrame('Frame')
local members,hosts,visible,cache,dirty={},{},{},{},{}
local active,cfg,compiled,reindex,rangeAt,healAt,role,context,pvp
local unitListening=false
local arrangeLayout,restoreLayout,raidLayout
local assignedRole,tankOrderDirty
local partyOrder={}
local heal,healListening,portrait,portraitAlpha
local native={}
local personalBar,personalDirty,hasOwnTile
local rosterEvents={'PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE','PLAYER_ENTERING_WORLD','PLAYER_ROLES_ASSIGNED','ROLE_CHANGED_INFORM',
 'PARTY_LEADER_CHANGED','PARTY_ASSIGNMENT_UPDATE','PARTY_LOOT_METHOD_CHANGED','RAID_TARGET_UPDATE','PLAYER_TARGET_CHANGED',
 'PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST',
 'PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','SPELLS_CHANGED','UNIT_PET','READY_CHECK','READY_CHECK_CONFIRM','READY_CHECK_FINISHED'}
local unitEvents={'UNIT_AURA','UNIT_HEALTH','UNIT_MAXHEALTH','UNIT_MANA','UNIT_MAXMANA','UNIT_RAGE','UNIT_MAXRAGE',
 'UNIT_ENERGY','UNIT_MAXENERGY','UNIT_RUNIC_POWER','UNIT_MAXRUNIC_POWER','UNIT_DISPLAYPOWER',
 'UNIT_FLAGS','UNIT_CONNECTION','UNIT_THREAT_SITUATION_UPDATE','UNIT_THREAT_LIST_UPDATE'}
local healEvents={'HealComm_HealStarted','HealComm_HealDelayed','HealComm_HealUpdated','HealComm_HealStopped','HealComm_ModifierChanged','HealComm_GUIDDisappeared'}
local function listen(ev,wanted)
 for _,event in ipairs(ev)do
  if wanted then pcall(driver.RegisterEvent,driver,event)else driver:UnregisterEvent(event)end
 end
end
local function listenToUnits(wanted)
 if unitListening==wanted then return end
 unitListening=wanted
 listen(unitEvents,wanted)
end
local function kind()
 if GetNumRaidMembers()>0 then return 'raid' end
 if GetNumPartyMembers()>0 then return 'party' end
 return 'solo'
end
G.Context=kind
local function tick()
 if active and (reindex or next(visible))then driver:SetScript('OnUpdate',G.Tick)
 else driver:SetScript('OnUpdate',nil)end
end
local function invalidate()
 if not active then return end
 reindex=true;tick()
end
local function unitOf(f)
 return SecureButton_GetModifiedUnit and SecureButton_GetModifiedUnit(f)or f:GetAttribute('unit')
end
local hovered
local tooltip={nextUpdate=0}
local function clearTooltip()
 if tooltip.owner and GameTooltip and GameTooltip:IsOwned(tooltip.owner)then GameTooltip:Hide()end
 tooltip.owner=nil;tooltip.nextUpdate=0
end
local function refreshTooltip(now)
 local button,tip=hovered,GameTooltip
 if not button or not tip then return end
 if InCombatLockdown() or not button:IsVisible()then clearTooltip();return end
 if now<tooltip.nextUpdate then return end
 tooltip.nextUpdate=now+.1
 local unit=unitOf(button)
 if not unit or not UnitExists(unit)then clearTooltip();return end
 local aura,band=G.HoverAura(button.tile)
 local index,spell,expires
 if aura then index,spell,expires=aura.index,aura.id,aura.expires end
 local mode=aura and (aura.missing and 'missing' or index and band) or 'unit'
 local remaining=mode=='hotStrip'and math.ceil(math.max(0,expires-now))or nil
 local hotName=remaining and aura.name
 local partyTooltip=button:GetParent()==hosts.party
 local nativeAnchor=partyTooltip and cfg.party.tooltipsAtFrame==false
 if partyTooltip then button.stormFixedTooltipAnchor=true end
 if tooltip.owner==button and tooltip.unit==unit and tooltip.mode==mode and tooltip.index==index
  and tooltip.spell==spell and tooltip.expires==expires and tooltip.nativeAnchor==nativeAnchor
  and tooltip.remaining==remaining and tooltip.hotName==hotName and tip:IsOwned(button)then return end
 tooltip.owner,tooltip.unit,tooltip.mode,tooltip.index,tooltip.spell,tooltip.expires=button,unit,mode,index,spell,expires
 tooltip.nativeAnchor=nativeAnchor
 tooltip.remaining,tooltip.hotName=remaining,hotName
 if nativeAnchor and GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(tip,button)
 else tip:SetOwner(button,'ANCHOR_RIGHT')end
 if mode=='missing'then
  local name=spell and GetSpellInfo(spell)
  tip:SetText(name or 'Buff')
  tip:AddLine('Missing buff',1,.8,.42)
 elseif mode=='hotStrip'then
  tip:SetText(hotName or (spell and GetSpellInfo(spell))or 'Healing over time')
  tip:AddLine(('%ds remaining'):format(remaining),.72,.92,.76)
 elseif mode=='debuff'then tip:SetUnitDebuff(unit,index)
 elseif mode~='unit'then tip:SetUnitBuff(unit,index)
 else tip:SetUnit(unit)end
 tip:Show()
end
local function leaveTooltip(button)
 if hovered==button then hovered=nil;clearTooltip()end
end
local popup
-- Keep bare left and right available for the secure target and menu actions.
local clicks={}
G.ClickBindings=clicks
for _,mod in ipairs({'','shift','ctrl','alt'})do
 for button=mod==''and 3 or 1,3 do
  local prefix=mod==''and ''or mod..'-'
  local label=(mod==''and ''or mod:upper()..' + ')..({'Left','Right','Middle'})[button]
  clicks[#clicks+1]={key=mod..button,label=label,action=prefix..'type'..button,spell=prefix..'spell'..button}
 end
end
local bound={}
local function setBindings(f)
 for _,click in ipairs(clicks)do
  local spell=bound[click.key]
  f:SetAttribute(click.action,spell and 'spell' or nil)
  f:SetAttribute(click.spell,spell)
 end
end
local clicksPending
local function refreshClicks(cfg,active)
 if InCombatLockdown()then clicksPending=true;return end
 clicksPending=nil
 local changed=false
 local known=active and cfg.bindings and E.SpellRules.Spellbook()
 local provider=known and E.SpellRules.Active()
 for _,click in ipairs(clicks)do
  local key=click.key
  local binding=cfg.bindings and cfg.bindings[key]
  local spell=active and binding and type(binding)=='table'and type(binding.id)=='number'and binding.provider==provider and E.SpellRules.Known({binding.id},known)
   and GetSpellInfo(binding.id)or nil
  if spell~=bound[key]then bound[key]=spell;changed=true end
 end
 if changed then for _,f in ipairs(members)do setBindings(f)end end
end
G.RefreshClickBindings=refreshClicks
local function arrangeFromGroup()
 if InCombatLockdown()or not E.Setup then return end
 local ok,message=E.Setup.StartArrangement(nil,true)
 if not ok and message then E.Print(message)end
end
local function menu(button)
 local unit=unitOf(button)
 if not unit or button.pet and unit~='pet' then return end
 popup=popup or CreateFrame('Frame','StormUIGroupUnitMenu',UIParent,'UIDropDownMenuTemplate')
 popup.unit=unit
 UIDropDownMenu_Initialize(popup,function(self)
  local token=self.unit
  local menuType=UnitIsUnit(token,'player')and 'SELF' or token:match('^raid%d+$')and'RAID_PLAYER'
   or token:match('^party%d+$')and'PARTY' or 'PET'
  UnitPopup_ShowMenu(self,menuType,token,UnitName(token),tonumber(token:match('%d+$')))
  if menuType~='PET'and (UIDROPDOWNMENU_MENU_LEVEL or 1)==1 and not InCombatLockdown()
   and E.Setup and E.Setup.StartArrangement then
   UIDropDownMenu_AddButton({text='Arrange frames',notCheckable=true,func=arrangeFromGroup},1)
  end
 end,'MENU')
 ToggleDropDownMenu(1,nil,popup,'cursor',0,0)
end
local function buttonInit(f)
 f:EnableMouse(true)
 f:RegisterForClicks('AnyUp')
 f:SetAttribute('*type1','target');f:SetAttribute('*type2','menu');f.menu=menu
 f:SetAttribute('useparent-toggleForVehicle',true)
 f:SetAttribute('useparent-allowVehicleTarget',true)
 f:HookScript('OnEnter',function(button)hovered=button;refreshTooltip(GetTime())end)
 f:HookScript('OnLeave',leaveTooltip)
 f:HookScript('OnHide',leaveTooltip)
 setBindings(f)
 members[#members+1]=f
end
function StormUIGroupUnit_Load(f)buttonInit(f)end
function StormUIGroupUnit_Changed(_,name)
 if name=='unit'then invalidate()end
end
function StormUIGroupUnit_Visibility()invalidate()end
local function partyButton(parent,unit,petOwner)
 local f=CreateFrame('Button',nil,parent,'StormUIGroupUnitTemplate')
 f:SetAttribute('unit',unit);f.pet=petOwner~=nil;f.petOwner=petOwner
 if petOwner and SecureHandlerWrapScript and SecureHandlerSetFrameRef then
  -- In Wrath, frame attributes are exposed on frame handles.
  SecureHandlerSetFrameRef(parent,unit,f)
  SecureHandlerSetFrameRef(f,'party',parent)
  SecureHandlerWrapScript(f,'OnEnter',parent,[=[
   local party=self:GetFrameRef('party')
   if party then party:SetAttribute('hovered-pet',self:GetAttribute('unit'))end
  ]=])
  local clear=[=[
   local party=self:GetFrameRef('party')
   if party and party:GetAttribute('hovered-pet')==self:GetAttribute('unit') then
    party:SetAttribute('hovered-pet',nil)
   end
  ]=]
  SecureHandlerWrapScript(f,'OnLeave',parent,clear)
  SecureHandlerWrapScript(f,'OnHide',parent,clear)
 end
 if unit~='player' and not petOwner then RegisterUnitWatch(f)end
 return f
end
local function secureHeader(parent,name,filter)
 local f=CreateFrame('Frame','StormUIGroup'..name,parent,'SecureRaidGroupHeaderTemplate')
 f:SetAttribute('template','StormUIGroupUnitTemplate')
 f:SetAttribute('showRaid',true);f:SetAttribute('groupFilter',filter)
 f.initialConfigFunction=function(child)
  child:SetAttribute('initial-width',f.tileWidth)
  child:SetAttribute('initial-height',f.tileHeight)
  RegisterUnitWatch(child)
 end
 return f
end
local function host(name)
 local f=CreateFrame('Frame','StormUIGroup'..name,UIParent,'SecureHandlerStateTemplate')
 f:Hide();return f
end
local function create()
 local p,r,s,t=host('Party'),host('Raid'),host('Solo'),host('Tanks')
 hosts.party,hosts.raid,hosts.solo,hosts.tanks=p,r,s,t
 p.buttons,p.pets,r.headers={},{},{}
 p.self=partyButton(p,'player');p.selfPet=partyButton(p,'pet','player')
 for i=1,4 do
  local unit='party'..i
  p.buttons[i]=partyButton(p,unit);p.pets[i]=partyButton(p,'partypet'..i,unit)
 end
 s.self=partyButton(s,'player')
 if E.Interface and E.Interface.AttachPartyMouseover then E.Interface.AttachPartyMouseover(p)end
 for i=1,8 do r.headers[i]=secureHeader(r,'RaidSubgroup'..i,tostring(i))end
 t.header=secureHeader(t,'AssignedTanks','MAINTANK')
end
local function anchor(f,l,height)
 f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',l.x,l.y)
 f:SetSize(l.width,height or l.height);f:SetScale(l.scale/100)
end
local function styleTile(f)
 local parent=f:GetParent()
 G.Style(f.tile,f:GetWidth(),f.pet,f.partyPowerHeight,parent.barTexture,parent.raidLayout)
end
local function positionTile(f,parent,x,y)
 f:ClearAllPoints();f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
end
local function tileAt(f,parent,width,height,x,y,partyPowerHeight)
 positionTile(f,parent,x,y);f:SetSize(width,height)
 f.partyPowerHeight=partyPowerHeight
 if f.tile then styleTile(f)end
end
local function placeHeader(f,l,horizontal,x,y,tanksFirst)
 f:Hide()
 f:ClearAllPoints();f:SetPoint('TOPLEFT',f:GetParent(),'TOPLEFT',x,y)
 f.tileWidth,f.tileHeight=l.width,l.height
 f.barTexture,f.raidLayout=l.barTexture,l
 f:SetAttribute('point',horizontal and 'LEFT' or 'TOP')
 f:SetAttribute('xOffset',horizontal and l.gap or 0)
 f:SetAttribute('yOffset',horizontal and 0 or -l.gap)
 f:SetAttribute('sortMethod','INDEX')
 if tanksFirst then
  f:SetAttribute('groupingOrder','MAINTANK')
  f:SetAttribute('groupBy','ROLE')
 elseif f:GetAttribute('groupBy')=='ROLE'then
  f:SetAttribute('groupBy',nil)
  f:SetAttribute('groupingOrder',nil)
 end
 local i=1
 while f:GetAttribute('child'..i)do
  local child=f:GetAttribute('child'..i);child:ClearAllPoints()
  child:SetAttribute('initial-width',l.width);child:SetAttribute('initial-height',l.height)
  child:SetSize(l.width,l.height)
  if child.tile then styleTile(child)end
  i=i+1
 end
 f:Show()
end
local partyCondition='[group:raid] hide; [@raid1,exists] hide; [group:party] show; [@party1,exists] show; hide'
local raidCondition='[group:raid] show; [@raid1,exists] show; hide'
local soloCondition='[group:raid] hide; [@raid1,exists] hide; [group:party] hide; [@party1,exists] hide; show'
local function visibility(f,condition)
 if f.groupDriver==condition then return end
 if f.groupDriver then UnregisterStateDriver(f,'visibility')end
 f.groupDriver=condition
 if condition then RegisterStateDriver(f,'visibility',condition)
 else f:Hide()end
end
local function nativeParty(owned)
 for i=1,4 do
  local f=_G['PartyMemberFrame'..i]
  if f and owned and not native[f]then
   native[f]=true
   RegisterStateDriver(f,'visibility','hide')
   f:Hide()
  elseif f and not owned and native[f]then
   UnregisterStateDriver(f,'visibility');native[f]=nil
   if PartyMemberFrame_UpdateMember then PartyMemberFrame_UpdateMember(f)
   elseif kind()=='party' and UnitExists('party'..i) then f:Show()else f:Hide()end
  end
 end
end
local function nativeRaid(owned)
 local f=CompactRaidFrameContainer
 if not f then return end
 if owned and not native[f]then
  native[f]=f:IsShown() and 'shown' or 'hidden'
  RegisterStateDriver(f,'visibility','[group:raid] [@raid1,exists] hide; show')
  if kind()=='raid'then f:Hide()end
 elseif not owned and native[f]then
  UnregisterStateDriver(f,'visibility');G.Show(f,native[f]=='shown');native[f]=nil
 end
end
local function updatePortrait(want)
 local p=PlayerPortrait or PlayerFrame and PlayerFrame.portrait
 local wasHidden=portrait~=nil
 if portrait and (not want or portrait~=p)then
  if portrait:GetAlpha()==0 then portrait:SetAlpha(portraitAlpha)end
  portrait,portraitAlpha=nil,nil
 end
 if want and p then
  if not portrait then portrait,portraitAlpha=p,p:GetAlpha()end
  if p:GetAlpha()~=0 then p:SetAlpha(0)end
 end
 local class=E.PlayerFrame and E.PlayerFrame.ClassPortraits
 if class and wasHidden~=(portrait~=nil)then class.Update('player')end
end
local function placePartyTiles(a,resize)
 local p=hosts.party
 local height,powerHeight=G.PartyGeometry(a)
 if resize then anchor(p,a,height)end
 local strideX=a.horizontal and a.width+a.gap or 0
 local strideY=a.horizontal and 0 or -(height+a.gap)
 local petX=a.horizontal and 0 or a.width+3
 local petY=a.horizontal and -(height+3) or 0
 local first=a.showSelf and 0 or 1
 local nextSlot=0
 wipe(partyOrder)
 if active and cfg.tanksFirst and not a.native and kind()=='party'then
  for i=first,4 do
   local button=i==0 and p.self or p.buttons[i]
   local unit=button:GetAttribute('unit')
   if UnitExists(unit) and ((GetPartyAssignment and GetPartyAssignment('MAINTANK',unit)) or assignedRole(unit)=='tank')then
    partyOrder[i]=nextSlot;nextSlot=nextSlot+1
   end
  end
 end
 for i=0,4 do
  local slot=partyOrder[i]
  if i<first then slot=0
  elseif slot==nil then slot=nextSlot;nextSlot=nextSlot+1 end
  local button,pet=i==0 and p.self or p.buttons[i],i==0 and p.selfPet or p.pets[i]
  local x,y=slot*strideX,slot*strideY
  if resize then
   tileAt(button,p,a.width,height,x,y,powerHeight)
   tileAt(pet,p,a.width*.5,a.height*.5,x+petX,y+petY)
  elseif button.partySlot~=slot then
   positionTile(button,p,x,y)
   positionTile(pet,p,x+petX,y+petY)
  end
  button.partySlot=slot
 end
end
local function sortRaidTanks(layout)
 return cfg.tanksFirst and (not layout.tanks or layout.keepTanks)
end
local function layout()
 local p,r,s,t=hosts.party,hosts.raid,hosts.solo,hosts.tanks
 local settings=arrangeLayout or cfg
 raidLayout=L.RaidLayout(settings.raid,G.ResolveRolePreset(cfg))
 local a,b=settings.party,raidLayout
 p.barTexture,s.barTexture=a.barTexture,a.barTexture
 anchor(r,b);anchor(s,a)
 placePartyTiles(a,true)
 visibility(p.self,active and not a.native and a.showSelf and 'show')
 if not p.self.groupDriver then p.self:Hide()end
 visibility(p.selfPet,active and not a.native and a.showSelf and a.pets and '[@pet,exists] show; hide')
 for i,f in ipairs(p.pets)do visibility(f,active and not a.native and a.pets and ('[@partypet'..i..',exists] show; hide'))end
 tileAt(s.self,s,a.width,a.height,0,0)
 s.self:Show()
 local dx=b.groupsVertical and 0 or b.width+b.groupGap
 local dy=b.groupsVertical and -(b.height+b.groupGap)or 0
 local tanksFirst=sortRaidTanks(b)
 for i,h in ipairs(r.headers)do placeHeader(h,b,b.horizontal,(i-1)*dx,(i-1)*dy,tanksFirst)end
 local tanks=settings.tanks
 t:ClearAllPoints();t:SetPoint('TOPLEFT',UIParent,'TOPLEFT',tanks.x,tanks.y)
 t:SetSize(b.width,b.height);t:SetScale(b.scale/100);placeHeader(t.header,b,tanks.horizontal,0,0)
 visibility(p,active and not a.native and partyCondition)
 visibility(r,active and not b.native and raidCondition)
 visibility(t,active and not b.native and b.tanks and raidCondition)
 visibility(s,active and cfg.solo and soloCondition)
 nativeParty(active and not a.native)
 nativeRaid(active and not b.native)
end
function G.UsesLiveArrangement(mode)
 return not not active and mode==kind() and not cfg[mode].native
end
function G.SetArrangementLayout(settings)
 if not active or (not settings and not arrangeLayout)then return end
 arrangeLayout=settings
 if InCombatLockdown()then restoreLayout=true;return end
 restoreLayout=nil
 layout();invalidate()
end
local roleTokens={TANK='tank',HEALER='healer',DAMAGER='damage',tank='tank',healer='healer',caster='damage',melee='damage'}
local damageOnlyClass={HUNTER=true,MAGE=true,ROGUE=true,WARLOCK=true}
local function groupRole(unit)
 if UnitGroupRolesAssigned then
  local tank,healer,damage,role=UnitGroupRolesAssigned(unit)
  if tank==true or tank==1 then return 'tank'
  elseif healer==true or healer==1 then return 'healer'
  elseif damage==true or damage==1 then return 'damage' end
  local reported=roleTokens[role] or roleTokens[tank]
  if reported then return reported end
 end
end
assignedRole=function(unit)
 local assigned=groupRole(unit)
 if assigned then return assigned end
 local _,class=UnitClass(unit)
 if damageOnlyClass[class]then return 'damage'end
 local talents=LibStub and LibStub:GetLibrary('LibGroupTalents-1.0',true)
 return talents and roleTokens[talents:GetUnitRole(unit)]
end
local presetByRole={healer=2,damage=3,tank=4}
function G.ResolveRolePreset(settings)
 if settings.followGroupRole and kind()~='solo' then
  local assigned=GetPartyAssignment and GetPartyAssignment('MAINTANK','player') and 'tank' or groupRole('player')
  if assigned then return presetByRole[assigned] end
 end
 if settings.role~=5 then return settings.role or 1 end
 return presetByRole[assignedRole('player')] or 1
end
local function hostileTarget()
 return UnitDetailedThreatSituation and UnitExists('target') and UnitCanAttack('player','target')
  and not UnitIsDeadOrGhost('target')
end
local function personalThreat()
 if cfg.personalThreatWarning==false or not hostileTarget() or UnitIsDeadOrGhost('player')then return end
 local tanking,_,scaled=UnitDetailedThreatSituation('player','target')
 if tanking then return 100 end
 if type(scaled)=='number' and scaled>=75 then return scaled end
end
local function updatePersonalBar()
 if not personalBar then return end
 local customGroup=context=='party' and not cfg.party.native or context=='raid' and not cfg.raid.native
 local value=active and role==3 and customGroup and not hasOwnTile and personalThreat() or nil
 G.PaintThreatBar(personalBar,value)
end
local function groupInfo(m,unit)
 m.role,m.leader,m.loot=nil,nil,nil
 local inRaid=context=='raid'
 local i=tonumber(unit:match('^raid(%d+)$'))
 local rank,assignment
 if i then local _,r,_,_,_,_,_,_,_,a=GetRaidRosterInfo(i);rank,assignment=r,a end
 local assigned
 if cfg.showRoles or role==3 or role==4 then
  assigned=(assignment=='MAINTANK' or GetPartyAssignment and GetPartyAssignment('MAINTANK',unit))and 'tank'or assignedRole(unit)
 end
 m.expectedTank=assigned=='tank' or role==4 and UnitIsUnit(unit,'player')
 local ready=GetReadyCheckStatus and GetReadyCheckStatus(unit)
 m.ready=ready
 if ready=='ready'then return '|cff79e28aReady|r'
 elseif ready=='notready'then return '|cffff6e65Not ready|r'
 elseif ready=='waiting'then return '?'
 elseif UnitHasIncomingResurrection and UnitHasIncomingResurrection(unit)then return '|cff9befffRes|r' end
 m.leader=cfg.showLeader and (rank==2 or not inRaid and UnitIsPartyLeader and UnitIsPartyLeader(unit))
 if cfg.showLootMaster and GetLootMethod then
  local method,party,raid=GetLootMethod()
  m.loot=method=='master' and (inRaid and i and raid==i or not inRaid and
    (party==0 and UnitIsUnit(unit,'player') or party and unit=='party'..party))
 end
 if cfg.showRoles then
  if m.expectedTank then m.role='tank'
  elseif assigned=='healer'then m.role='healer' end
 end
end
local function read(m,unit)
 m.hp=UnitHealth(unit)or 0;m.max=UnitHealthMax(unit)or 0
 m.powerType=UnitPowerType(unit)or 0;m.power=UnitPower and UnitPower(unit)or UnitMana(unit)or 0
 m.powerMax=UnitPowerMax and UnitPowerMax(unit)or UnitManaMax(unit)or 0
 m.dead=UnitIsDeadOrGhost(unit);m.ghost=UnitIsGhost and UnitIsGhost(unit)
 m.offline=UnitIsConnected and not UnitIsConnected(unit)
 m.name=UnitName(unit);m.class=select(2,UnitClass(unit));m.combat=InCombatLockdown()
 m.expectedTank=nil
 m.info=not m.pet and groupInfo(m,unit)or nil;m.pvp=pvp
 m.threatStatus=cfg.showThreat and UnitThreatSituation and UnitThreatSituation(unit) or 0
 m.threat=nil
 if role==3 then
  if not m.pet and UnitIsUnit(unit,'player')then m.threat=personalThreat()end
 elseif cfg.threatBar and hostileTarget()then
  m.threat=select(3,UnitDetailedThreatSituation(unit,'target'))
 end
 m.mark=GetRaidTargetIndex and GetRaidTargetIndex(unit);m.target=UnitIsUnit(unit,'target')
end
local function healing(m,unit,guid,now)
 m.heal=cfg.showHeals and heal and (heal:GetHealAmount(guid,heal.ALL_HEALS,now+5)or 0)*(heal:GetHealModifier(guid)or 1)or 0
 m.shield=0
 if cfg.showShields then
  if UnitGetTotalAbsorbs then m.shield=UnitGetTotalAbsorbs(unit)or 0
  elseif LibStub then
   local lib=LibStub:GetLibrary('AbsorbsMonitor-1.0',true)or LibStub:GetLibrary('SpecializedAbsorbs-1.0',true)
   local core=lib and lib.Enabled and lib.Core
   local effects=core and core.activeEffects and core.activeEffects.bySpell and core.activeEffects.bySpell[guid]
   for id,effect in pairs(effects or {})do
    if type(id)=='number'and id>0 and type(effect)=='table'then m.shield=m.shield+(tonumber(effect[3])or 0)end
   end
  end
 end
end
local function dirtyUnit(guid)
 if dirty[guid]~='aura'then dirty[guid]=true end
end
local function healCallback(_,event,...)
 local first=(event=='HealComm_ModifierChanged'or event=='HealComm_GUIDDisappeared')and 1 or 5
 for i=first,select('#',...)do
  local guid=select(i,...)
  if visible[guid]then dirtyUnit(guid)end
 end
end
local function subscribe(wanted)
 wanted=not not (wanted and heal)
 if wanted==not not healListening then return end
 for _,event in ipairs(healEvents)do
  if wanted then heal.RegisterCallback(G,event,healCallback)else heal.UnregisterCallback(G,event)end
 end
 healListening=wanted
end
local function include(f,unit,mode)
 if not f:IsVisible()or not unit or not UnitExists(unit)then return false end
 if mode=='raid'then
  local raid=raidLayout
  if not raid.showSelf and UnitIsUnit(unit,'player')then return false end
  if raid.tanks and not raid.keepTanks and f:GetParent()~=hosts.tanks.header
   and GetPartyAssignment and GetPartyAssignment('MAINTANK',unit)then return false end
 end
 return true
end
-- Borrow the indexed roster without loading Group Frames from nameplates.
function G.VisibleCells()
 if active then return visible end
end
function G.ArrangementBounds(group)
 local root=hosts[group]
 if not root or not root:IsVisible()then return end
 local mode=group=='party'and 'party'or 'raid'
 local uiScale=UIParent:GetEffectiveScale()
 local left,top,right,bottom
 for _,f in ipairs(members)do
  local parent=f:GetParent()
  if (parent==root or parent:GetParent()==root)and include(f,unitOf(f),mode)then
   local x,y=f:GetLeft(),f:GetTop()
   if x and y then
    local scale=f:GetEffectiveScale()/uiScale
    local l,t=x*scale,y*scale
    local r,b=l+f:GetWidth()*scale,t-f:GetHeight()*scale
    left,top=math.min(left or l,l),math.max(top or t,t)
    right,bottom=math.max(right or r,r),math.min(bottom or b,b)
   end
  end
 end
 if left then return left,top,right-left,top-bottom,root:GetEffectiveScale()/uiScale end
end
local function refreshTankOrder(mode)
 if not tankOrderDirty or InCombatLockdown()then return end
 tankOrderDirty=nil
 local settings=arrangeLayout or cfg
 if mode=='party'and not settings.party.native then
  placePartyTiles(settings.party)
 elseif mode=='raid'and not settings.raid.native and sortRaidTanks(settings.raid)and SecureGroupHeader_Update then
  -- Reapply the native roster order when only an assignment changed.
  for _,header in ipairs(hosts.raid.headers)do
   if header:IsVisible()then SecureGroupHeader_Update(header)end
  end
 end
end
local function indexRoster()
 local previousRole=role
 context=kind()
 role=G.ResolveRolePreset(cfg)
 local requested=(arrangeLayout or cfg).raid
 if context=='raid' and not requested.native and L.RaidUsesTiles(requested,role)~=(raidLayout.vertical==true)then
  if InCombatLockdown()then restoreLayout=true else layout()end
 end
 refreshTankOrder(context)
 reindex=false
 local _,instance=IsInInstance()
 pvp=instance=='pvp' or instance=='arena'
 for guid,b in pairs(visible)do visible[guid]=nil;for i=#b,1,-1 do b[i]=nil end end
 local own=false
 for _,f in ipairs(members)do
  local unit=unitOf(f)
  local display=include(f,unit,context)
  if f:IsVisible() and not display and unit and context=='raid' then
   -- Legacy raid headers include the player regardless of showPlayer.
   -- Blank the reserved tile without rewriting the header in combat.
   if not f.selfBlock then
    local block=CreateFrame('Frame',nil,f);block:SetAllPoints(f);block:SetFrameLevel(f:GetFrameLevel()+20);block:EnableMouse(true)
    f.selfBlock=block
   end
   G.Show(f.selfBlock,true)
  elseif f.selfBlock then G.Show(f.selfBlock,false)end
  if display then
   local guid=UnitGUID(unit)
   if guid then
    local m=cache[guid]
    if not m then m={frames={}};cache[guid]=m end
    visible[guid]=m.frames
    m.unit,m.pet,m.rangeUnit=unit,f.pet,f.petOwner or unit
    m.frames[#m.frames+1]=f
    if not f.tile then f.tile=G.Tile(f);styleTile(f)end
    f.tile:Show()
    if UnitIsUnit(unit,'player')then own=true end
    dirty[guid]='aura'
   elseif f.tile then f.tile:Hide()end
  elseif f.tile then f.tile:Hide()end
 end
 for guid in pairs(cache)do if not visible[guid]then cache[guid]=nil;dirty[guid]=nil end end
 local groupLayout=(arrangeLayout or cfg)[context]
 updatePortrait(own and type(groupLayout)=='table' and groupLayout.hidePortrait)
 local hasTiles=next(visible)~=nil
 hasOwnTile=own
 local customGroup=context~='solo' and not cfg[context].native
 listenToUnits(hasTiles or customGroup and role==3 and cfg.personalThreatWarning~=false)
 personalDirty=true
 subscribe(cfg.showHeals and hasTiles)
 if role~=previousRole and G.RefreshEmbeddedPreviews then G.RefreshEmbeddedPreviews()end
 if G.UpdateArrangementBounds then G.UpdateArrangementBounds()end
end
-- Share the exact cached decision used to dim this unit's group tile.
function G.TargetFadeRange()
 if not active or not cfg or cfg.fadeOutOfRange==false then return end
 local guid=UnitGUID('target')
 local m=guid and visible[guid]and #visible[guid]>0 and cache[guid]
 if not m or m.fadeInRange==nil then return end
 local distance=role==2 and 3 or cfg.rangeDistance or 2
 return distance==3 and 40 or distance==1 and 10 or 30,m.fadeInRange
end
local function inGroupRange(unit,distance)
 local range
 if distance~=3 and CheckInteractDistance then range=CheckInteractDistance(unit,distance==1 and 3 or 1)
 elseif UnitInRange then range=UnitInRange(unit)
 else return true end
 return range==true or range==1
end
function G.RefreshBarTextures()
 if not active then return end
 for _,f in ipairs(members)do
  local choice=tonumber(f:GetParent().barTexture)or 1
  if f.tile and choice<=1 then G.SetBarTextures(f.tile)end
 end
end
function G.RefreshTimerPresentation()
 if not active then return end
 local now=GetTime()
 for _,frames in pairs(visible)do
  for _,f in ipairs(frames)do
   if f.tile and f.tile:IsVisible()then G.PaintTimerPresentation(f.tile,now)end
  end
 end
end
local nextAuraPaint,watchPredictions
-- A single active healing strip should not wake the entire raid at 20 Hz.
-- Rebuild this short list on a normal paint. Roster changes and expiration
-- deadlines always take the full path before a cached tile can be reused.
local movingStrips={}
local function trimStrips(keep)
 for i=#movingStrips,keep+1,-1 do movingStrips[i]=nil end
end
function G.Tick()
 local indexed=reindex
 if indexed then indexRoster()end
 if personalDirty then personalDirty=nil;updatePersonalBar()end
 if not next(visible)then trimStrips(0);tick();return end
 local now=GetTime()
 if not indexed and now<(G.nextPaint or 0)then return end
 G.nextPaint=now+.05
 local checkRange=now>=(rangeAt or 0);if checkRange then rangeAt=now+.4 end
 local checkHeal=now>=(healAt or 0);if checkHeal then healAt=now+.25 end
 -- Dirty units still wake the next paint. Idle groups only need the range
 -- and timer pass, or a pending heal check or aura deadline.
 if not indexed and not checkRange and not (checkHeal and watchPredictions)
    and not next(dirty)and (not nextAuraPaint or now<nextAuraPaint)then
  for i=1,#movingStrips do
   local tile=movingStrips[i]
   if tile.hotAura then G.PaintHotStrip(tile,tile.hotAura,now)end
  end
  if hovered then refreshTooltip(now)end
  return
 end
 nextAuraPaint,watchPredictions=nil,nil
 local moving=0
 local missing=G.ShowsMissing(cfg,context)
 local fade=cfg.fadeOutOfRange~=false
 local distance=role==2 and 3 or cfg.rangeDistance or 2
 local textLayout=(arrangeLayout or cfg)[context=='raid'and'raid'or'party']
 for guid,frames in pairs(visible)do
  local m=cache[guid];local unit=m.unit
  local change=dirty[guid]
  local healthChanged,rangeChanged
  if change=='health'then
   -- Keep the full read for life-state changes and resurrection indicators.
   if m.dead or m.dead~=UnitIsDeadOrGhost(unit) or m.ghost~=(UnitIsGhost and UnitIsGhost(unit))
     or m.offline~=(UnitIsConnected and not UnitIsConnected(unit))then
    change=true
   else
    local hp,max=UnitHealth(unit)or 0,UnitHealthMax(unit)or 0
    healthChanged=hp~=m.hp or max~=m.max
    m.hp,m.max=hp,max
   end
  end
  if change and change~='health'then read(m,unit)end
  if (fade or missing)and(checkRange or change=='aura')then
   local self=UnitIsUnit(m.rangeUnit,'player')
   if missing then
    local range=self or inGroupRange(m.rangeUnit,3)
    if range~=m.inRange then change='aura' end
    m.inRange=range
   end
   if fade then
    local range
    if missing and distance==3 then range=m.inRange
    else range=self or inGroupRange(m.rangeUnit,distance)end
    rangeChanged=range~=m.fadeInRange
    m.fadeInRange=range
   end
  end
  if not m.hot or change=='aura'then G.Scan(m,unit,compiled,cfg,context)end
  local healChanged
  -- Health events can be the first signal that the absorb total changed.
  if change or checkHeal and ((m.heal or 0)>0 or (m.shield or 0)>0)then
   local previousHeal,previousShield=m.heal,m.shield
   healing(m,unit,guid,now)
   healChanged=m.heal~=previousHeal or m.shield~=previousShield
  end
  if (change and change~='health')or healthChanged or rangeChanged or healChanged or (m.hotExpiry and now>=m.hotExpiry)then
   for _,f in ipairs(frames)do G.Paint(f.tile,m,cfg,context,role,now,textLayout)end
  elseif m.hotKey or checkRange then
   for _,f in ipairs(frames)do
    local tile=f.tile
    if tile.hotAura then G.PaintHotStrip(tile,tile.hotAura,now)end
    if checkRange then G.PaintTimerPresentation(tile,now)end
   end
  end
  if (m.heal or 0)>0 or (m.shield or 0)>0 then watchPredictions=true end
  if m.hotKey then
   for _,f in ipairs(frames)do
    if f.tile.hotAura then moving=moving+1;movingStrips[moving]=f.tile end
   end
  end
  if m.hotExpiry and (not nextAuraPaint or m.hotExpiry<nextAuraPaint)then nextAuraPaint=m.hotExpiry end
  dirty[guid]=nil
 end
 trimStrips(moving)
 if hovered then refreshTooltip(now)end
end
local tankOrderEvents={PARTY_MEMBERS_CHANGED=true,RAID_ROSTER_UPDATE=true,PARTY_ASSIGNMENT_UPDATE=true,
 PLAYER_ROLES_ASSIGNED=true,ROLE_CHANGED_INFORM=true,PLAYER_ENTERING_WORLD=true}
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_REGEN_DISABLED'then clearTooltip()end
 if event=='PLAYER_REGEN_ENABLED'and restoreLayout then restoreLayout=nil;layout()end
 if cfg.tanksFirst and tankOrderEvents[event]then tankOrderDirty=true end
 if event=='SPELLS_CHANGED'then compiled=G.Compile(cfg);refreshClicks(cfg,active)
 elseif event=='PLAYER_REGEN_ENABLED'and clicksPending then refreshClicks(cfg,active)end
 if event=='PLAYER_TARGET_CHANGED'then
  personalDirty=nil;updatePersonalBar()
  for guid in pairs(visible)do dirtyUnit(guid)end
  return
 end
 local threatUpdate=event=='UNIT_THREAT_SITUATION_UPDATE' or event=='UNIT_THREAT_LIST_UPDATE'
 local targetLost=unit=='target' and (event=='UNIT_HEALTH' or event=='UNIT_FLAGS')
  and UnitIsDeadOrGhost('target')
 if threatUpdate or targetLost then
  if role==3 then
   personalDirty=true
   local guid=UnitGUID('player')
   if guid and visible[guid]then dirtyUnit(guid)end
   if not next(visible)then personalDirty=nil;updatePersonalBar()end
  end
  if unit=='target' and (threatUpdate and cfg.showThreat or cfg.threatBar and role~=3)then
   for guid in pairs(visible)do dirtyUnit(guid)end
  end
 end
 if event:sub(1,5)=='UNIT_' and event~='UNIT_PET' then
  if unit then
   local guid=UnitGUID(unit)
   if guid and visible[guid] then
    if event=='UNIT_AURA'or event=='UNIT_FLAGS'or event=='UNIT_CONNECTION'then dirty[guid]='aura'
    elseif event=='UNIT_HEALTH' or event=='UNIT_MAXHEALTH'then
     if not dirty[guid]then dirty[guid]='health'end
    else dirtyUnit(guid)end
   end
  end
 else invalidate()end
end)
function G.Apply(settings,on)
 G.RefreshHealStyle(settings)
 if InCombatLockdown()then return end
 cfg,active=settings,on
 tankOrderDirty=nil
 if not active then arrangeLayout=nil end
 restoreLayout=nil
 refreshClicks(cfg,active)
 if active and not hosts.party then create()end
 if active and not personalBar and PlayerFrame and PlayerFrameHealthBar then
  personalBar=G.CreateThreatBar(PlayerFrameHealthBar,PlayerFrameHealthBar,-1)
  personalBar:SetFrameLevel(PlayerFrameHealthBar:GetFrameLevel()+3)
 end
 if not hosts.party then return end
 heal=E.HealPredictionBackend and E.HealPredictionBackend.GetLibrary()
  or LibStub and LibStub:GetLibrary('LibHealComm-4.0',true)
 compiled=active and G.Compile(cfg)
 layout()
 listen(rosterEvents,active)
 if not active then
  listenToUnits(false)
  hovered=nil;clearTooltip()
  subscribe(false);updatePortrait(false);updatePersonalBar()
  visible,cache,dirty={},{},{}
  reindex=nil
 else
  reindex=true
 end
 tick()
end
end

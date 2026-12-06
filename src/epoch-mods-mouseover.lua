-- Secure key entry points for the native action bars. Their 3.3.5 bindings
-- call the cast handler directly, so wrapping each button's OnClick is insufficient.
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end

local setting='mouseover.enabled'
local bars={
 {binding='ACTIONBUTTON',base='ActionButton'},
 {binding='MULTIACTIONBAR1BUTTON',base='MultiBarBottomLeftButton',page=6},
 {binding='MULTIACTIONBAR2BUTTON',base='MultiBarBottomRightButton',page=5},
 {binding='MULTIACTIONBAR3BUTTON',base='MultiBarRightButton',page=3},
 {binding='MULTIACTIONBAR4BUTTON',base='MultiBarLeftButton',page=4},
}
local bindingModifiers={'SHIFT-','CTRL-','ALT-','CTRL-SHIFT-','ALT-SHIFT-','ALT-CTRL-','ALT-CTRL-SHIFT-'}
local BUTTONS_PER_BAR,LAST_NORMAL_PAGE=12,10
local bookType=BOOKTYPE_SPELL or 'spell'
local owner,loggedIn,party
local active=false
local prowlCondition,rankRouting
local rankOptions='[mod:alt,nomod:shift,nomod:ctrl] alt; [mod:shift,nomod:alt,nomod:ctrl] shift'
local buttons,slots,macros={},{},{}
local slotMacros,macroRanges,petMacros,spellNames={},{},{},{}
local driver=CreateFrame('Frame')
local events={'UPDATE_BINDINGS','UPDATE_MACROS','ACTIONBAR_SLOT_CHANGED','SPELLS_CHANGED',
 'LEARNED_SPELL_IN_TAB','PLAYER_TALENT_UPDATE','PLAYER_ENTERING_WORLD'}

local secureClick=[=[
 if down or button~='LeftButton' then return end
 local bar=self:GetFrameRef('bar')
 local frame=self:GetFrameRef('native')
 local fixedPage=self:GetAttribute('page')
 local page=fixedPage or GetActionBarPage()
 local bonus=self:GetFrameRef('bonus')
 local vehicle=self:GetFrameRef('vehicle')
 local possess=self:GetFrameRef('possess')
 local vehicleActive=(vehicle and vehicle:IsShown()) or SecureCmdOptionParse('[vehicleui] vehicle')
 local data=self:GetFrameRef('state')
 local party=data:GetFrameRef('party')
 local pet=party and party:IsVisible() and party:GetAttribute('hovered-pet')
 local petFrame=pet and party:GetFrameRef(pet)
 if not (petFrame and petFrame:IsVisible() and petFrame:IsUnderMouse() and UnitExists(pet)) then pet=nil end
 local unit=pet or 'mouseover'
 local rankOnly=self:GetAttribute('rank-only')
 local nativeRoute=not rankOnly or self:GetAttribute('native-route')
 local prowl=not fixedPage and data:GetAttribute('prowl-condition')
 local prowlPage=prowl and SecureCmdOptionParse(prowl)
 if prowlPage=='blocked' then prowlPage=nil end
 local offset=not fixedPage and GetBonusBarOffset() or 0
 local bonusActive=(bonus and page==1 and offset>0) or (not prowl and bar and bar:IsShown())
 if vehicleActive then
  frame=self:GetFrameRef('vehicleButton') or (bonusActive and bonus) or frame
 elseif bonusActive then
  frame=bonus
  if page==1 then page=offset>0 and 6+offset or 0 end
 end

 if not frame then return end
 if page<1 or vehicleActive or (possess and possess:IsVisible())
     or frame:GetAttribute('type')~='action' or frame:GetAttribute('unit')
     or frame:GetAttribute('*unit*') or frame:GetAttribute('unit1') then
  if not nativeRoute then return false end
  self:SetAttribute('type','macro')
  self:SetAttribute('macrotext','/click '..frame:GetName())
  return nil,true
 end

 local slot=((prowlPage or page)-1)*12+self:GetAttribute('index')
 if rankOnly then
  local kind,id,subtype,spell=GetActionInfo(slot)
  local rankKey='rank:'..slot
  local matches=kind=='spell' and subtype~='pet' and (spell or id)
      and data:GetAttribute(rankKey)==(spell or id)
  local modifier=matches and SecureCmdOptionParse(self:GetAttribute('rank-options'))
  local rank=modifier and data:GetAttribute(rankKey..':'..modifier)
  if rank and not (IsModifiedClick('SELFCAST') or IsModifiedClick('FOCUSCAST')) then
   local target=''
   if data:GetAttribute('mouseover-enabled') and UnitExists(unit)
       and PlayerCanAssist(unit) and not UnitIsDead(unit) and not UnitIsGhost(unit) then
    target='[target='..unit..',help,nodead][] '
   end
   self:SetAttribute('type','macro')
   self:SetAttribute('macrotext','/cast '..target..rank)
   return nil,true
  end
  if not nativeRoute and not rank then return false end
 end
 self:SetAttribute('type','action')
 self:SetAttribute('action',slot)
 if not data:GetAttribute('mouseover-enabled') or not UnitExists(unit) then return nil,true end
 local nativeModifier=IsModifiedClick('SELFCAST') or IsModifiedClick('FOCUSCAST')
 local kind,id,subtype,spell=GetActionInfo(slot)
 local mode,cast
 if kind=='spell' and subtype~='pet' then
  local key='slot:'..slot
  if not nativeModifier and data:GetAttribute(key)==(spell or id) then mode=data:GetAttribute(key..':mode') end
 elseif kind=='macro' and id then
  local key='macro:'..id
  local petCast=pet and data:GetAttribute(key..':pet')
  if petCast then
   self:SetAttribute('type','macro')
   self:SetAttribute('macrotext',(petCast:gsub('([@=])mouseover(%s*[,%]])','%1'..pet..'%2')))
   return nil,true
  end
  local options=data:GetAttribute(key)
  if options then
   local branch=SecureCmdOptionParse(options)
   if branch then
    local choice=key..':'..branch
    if not nativeModifier or data:GetAttribute(choice..':modifier') then
     mode=data:GetAttribute(choice..':mode')
     cast=data:GetAttribute(choice)
    end
   end
  end
 end
 if not mode then return nil,true end
 local dead=UnitIsDead(unit) or UnitIsGhost(unit)
 local valid
 if mode==4 then
  valid=dead and PlayerCanAssist(unit)
 elseif not dead then
  if mode==1 then valid=PlayerCanAssist(unit)
  elseif mode==2 then valid=PlayerCanAttack(unit)
  elseif mode==3 then valid=PlayerCanAssist(unit) or PlayerCanAttack(unit)
  elseif mode==5 then
   valid=PlayerCanAssist(unit) and
    (pet or UnitPlayerOrPetInParty(unit) or UnitPlayerOrPetInRaid(unit))
  end
 end
 if valid then
  if cast then
   self:SetAttribute('type','macro')
   self:SetAttribute('macrotext',pet and (cast:gsub('%[@mouseover%]','[@'..pet..']')) or cast)
  else
   self:SetAttribute('unit',unit)
  end
 end
 return nil,true
]=]

local secureCleanup=[=[
 self:SetAttribute('type',nil)
 self:SetAttribute('action',nil)
 self:SetAttribute('unit',nil)
 self:SetAttribute('macrotext',nil)
]=]

local function targetMode(id)
 if type(id)~='number' then return end
 local mode=E.MouseoverTargetMode(id)
 if mode==0 then return end
 if mode~=6 then return mode end
 local name=GetSpellInfo(id)
 if not name then return end
 local helpful=IsHelpfulSpell(name)
 local harmful=IsHarmfulSpell(name)
 if helpful and harmful then return 3 end
 if helpful then return 1 end
 if harmful then return 2 end
end

local function trim(text)
 return text:match('^%s*(.-)%s*$')
end

local function spellKey(name)
 return (name:lower():gsub('%s+',' '):gsub(' %(', '('))
end

local function spellbook()
 local learned,names={},{}
 for tab=1,GetNumSpellTabs() do
  local _,_,offset,count=GetSpellTabInfo(tab)
  for index=offset+1,offset+count do
   local name,rank=GetSpellName(index,bookType)
   local link=GetSpellLink(index,bookType)
   local id=link and tonumber(link:match('spell:(%d+)'))
   if name and id then
    local key=spellKey(name)
    local mode=targetMode(id) or 0
    -- Ranks normally share a target rule. Ignore a bare name if learned spells
    -- with that name disagree, and keep the explicit rank choices available.
    local prior=learned[key]
    learned[key]=(prior==nil or prior==mode) and mode or 0
    learned[key..'()']=learned[key]
    names[key],names[key..'()']=name,name
    if rank and rank~='' then
     local ranked=spellKey(name..'('..rank..')');learned[ranked],names[ranked]=mode,name
    end
   end
  end
 end
 return learned,names
end

local modifierNames={shift=true,ctrl=true,alt=true}
local function condition(text)
 text=text:lower():gsub('%s','')
 if text=='nomod' or text=='nomodifier' then return '[nomod]' end
 local key,nativeOnly=text:match('^mod:([a-z]+),(@player)$')
 if nativeOnly and modifierNames[key] then return '[mod:'..key..']',true end
 key=text:match('^mod:([a-z]+)$') or text:match('^modifier:([a-z]+)$')
 if modifierNames[key] then return '[mod:'..key..']' end
end

local function compileMacro(body,learned,names)
 if type(body)~='string' then return end
 local command
 local stops={}
 for line in body:gmatch('[^\r\n]+') do
  line=trim(line)
  if line~='' and line~='#showtooltip' and not line:match('^#showtooltip%s')
      and line~='#show' and not line:match('^#show%s') then
   local lower=line:lower()
   if command then return end
   if lower=='/stopcasting' or lower=='/stopattack' then
    stops[#stops+1]=line
   elseif lower:match('^/cast%s') then
    command=line:match('^%S+%s+(.+)$')
    if not command then return end
   else return end
  end
 end
 if not command then return end
 for clause in command:gmatch('%[([^%]]+)%]')do
  if (clause..','):find('[@=]mouseover%s*,')then
   return nil,nil,(#stops>0 and table.concat(stops,'\n')..'\n' or '')..'/cast '..command
  end
 end
 local castPrefix=(#stops>0 and table.concat(stops,'\n')..'\n' or '')..'/cast [@mouseover] '
 local branches,options={},{}
 local useful,unconditional
 for part in (command..';'):gmatch('(.-);') do
  if unconditional then return end
  part=trim(part)
  local clause,spell=part:match('^%[([^%]]+)%]%s*(.+)$')
  local prefix,nativeOnly
  if clause then prefix,nativeOnly=condition(clause);if not prefix then return end
  else unconditional=true;prefix='';spell=part end
  if spell=='' or spell:find('[%[%]@]') then return end
  local mode=not nativeOnly and learned[spellKey(spell)]
  if mode and mode>0 then useful=true else mode=nil end
  local branch=#branches+1
  branches[branch]=mode and {mode=mode,cast=castPrefix..spell,modifier=prefix:find('^%[mod:')~=nil,spell=names[spellKey(spell)]} or false
  options[branch]=prefix..branch
 end
 if useful then return table.concat(options,';'),branches end
end

local function setSlot(slot,id,mode)
 local previous=slots[slot]
 if previous==id and (not id or owner:GetAttribute('slot:'..slot..':mode')==mode) then return end
 local key='slot:'..slot
 owner:SetAttribute(key,id)
 owner:SetAttribute(key..':mode',mode)
 slots[slot]=id
 spellNames[slot]=id and GetSpellInfo(id)or nil
end

local function setMacro(id,options,branches,petCast)
 local key='macro:'..id
 owner:SetAttribute(key,options)
 owner:SetAttribute(key..':pet',petCast)
 for index=1,math.max(macros[id] or 0,branches and #branches or 0) do
  local branch=branches and branches[index]
  owner:SetAttribute(key..':'..index,branch and branch.cast or nil)
  owner:SetAttribute(key..':'..index..':mode',branch and branch.mode or nil)
  owner:SetAttribute(key..':'..index..':modifier',branch and branch.modifier or nil)
 end
 macros[id]=branches and #branches or nil
 macroRanges[id]=branches and {options=options,branches=branches}or nil
 petMacros[id]=petCast
end

local function collectActions()
 local learned,names,seen,eligible=nil,nil,{},{}
 for slot=1,LAST_NORMAL_PAGE*BUTTONS_PER_BAR do
  local kind,id,subtype,spell=GetActionInfo(slot)
  local mode=kind=='spell' and subtype~='pet' and targetMode(spell or id)
  if mode then
   slotMacros[slot]=nil
   setSlot(slot,spell or id,mode);eligible[slot]=true
  else
   setSlot(slot,nil,nil)
   slotMacros[slot]=kind=='macro'and id or nil
   if kind=='macro' and id then
    if not seen[id] then
     if not learned then learned,names=spellbook()end
     local body=GetMacroBody(id)
     if E.ResolveMacroBody then body=E.ResolveMacroBody(body)end
     local options,branches,petCast=compileMacro(body,learned,names)
     setMacro(id,options,branches,petCast)
     seen[id]=true
    end
    eligible[slot]=macros[id]~=nil or petMacros[id]~=nil
   end
  end
 end
 for id in pairs(macros) do if not seen[id] then setMacro(id,nil,nil) end end
 for id in pairs(petMacros) do if not seen[id] then setMacro(id,nil,nil) end end
 return eligible
end

local rankSlots={}
local function collectRanks(enabled)
 local eligible={}
 local heals=enabled and E.Macros.DruidHealRanks() or {}
 local scanning=next(heals)~=nil
 if not scanning and not next(rankSlots)then return eligible end
 for slot=1,LAST_NORMAL_PAGE*BUTTONS_PER_BAR do
  local id,ranks
  if scanning then
   local kind,actionID,subtype,spell=GetActionInfo(slot)
   id=spell or actionID
   if kind=='spell' and subtype~='pet' and id then ranks=heals[GetSpellInfo(id)]end
  end
  local previous=rankSlots[slot]
  if ranks or previous then
   local key='rank:'..slot
   owner:SetAttribute(key,ranks and id or nil)
   owner:SetAttribute(key..':alt',ranks and ranks.alt or nil)
   owner:SetAttribute(key..':shift',ranks and ranks.shift or nil)
   rankSlots[slot]=ranks
  end
  eligible[slot]=ranks
 end
 return eligible
end

local function mouseoverRange(slot,button)
 local macroID=slotMacros[slot]
 if not slots[slot] and not (macroID and macroRanges[macroID])then return end
 if button.GetAttribute and (button:GetAttribute('type')~='action' or button:GetAttribute('unit')or
     button:GetAttribute('*unit*')or button:GetAttribute('unit1'))then return end
 local kind,id,_,spellID=GetActionInfo(slot)
 local mode,spell
 local nativeModifier=IsModifiedClick and (IsModifiedClick('SELFCAST')or IsModifiedClick('FOCUSCAST'))
 if kind=='spell'and slots[slot]==(spellID or id)and not nativeModifier then
  mode=owner:GetAttribute('slot:'..slot..':mode');spell=spellNames[slot]
 elseif kind=='macro'and macroID==id and SecureCmdOptionParse then
  local macro=macroRanges[id]
  if macro then
   local branch=macro.branches[tonumber(SecureCmdOptionParse(macro.options))]
   if branch and (not nativeModifier or branch.modifier)then mode,spell=branch.mode,branch.spell end
  end
 end
 if not(mode and spell)then return end
 local unit=party and party:IsVisible() and party:GetAttribute('hovered-pet')
 local focus=unit and GetMouseFocus and GetMouseFocus()
 local pet=focus and focus.GetAttribute and focus:GetAttribute('unit')==unit and UnitExists(unit)
 unit=pet and unit or 'mouseover'
 if not UnitExists(unit)then return end
 local dead=UnitIsDead(unit)or UnitIsGhost(unit)
 local friendly=UnitCanAssist('player',unit)
 local valid
 if mode==4 then valid=dead and friendly
 elseif not dead then
  if mode==1 then valid=friendly
  elseif mode==2 then valid=UnitCanAttack('player',unit)
  elseif mode==3 then valid=friendly or UnitCanAttack('player',unit)
  elseif mode==5 then valid=friendly and (pet or (UnitPlayerOrPetInParty and UnitPlayerOrPetInParty(unit))or
   (UnitPlayerOrPetInRaid and UnitPlayerOrPetInRaid(unit)))end
 end
 if valid then return IsSpellInRange(spell,unit),true end
end
function I.ActionMouseoverRangeResolver()
 if not(active and IsSpellInRange and UnitIsDead and UnitIsGhost and UnitCanAssist and UnitCanAttack)then return end
 if not UnitExists('mouseover') and not(party and party:IsVisible() and party:GetAttribute('hovered-pet'))then return end
 local vehicle=UnitHasVehicleUI and UnitHasVehicleUI('player')
 if vehicle==true or vehicle==1 then return end
 if PossessBarFrame and PossessBarFrame:IsVisible()then return end
 return mouseoverRange
end

local function proxy(bar,index,native,rankOnly)
 local name=(rankOnly and 'StormUIRank' or 'StormUIMouseover')..bar.binding..index
 local frame=buttons[name]
 if frame then return frame end
 frame=CreateFrame('Button',name,UIParent,'SecureActionButtonTemplate')
 frame:RegisterForClicks('LeftButtonUp')
 frame:Hide()
 frame:SetAttribute('index',index)
 frame:SetAttribute('page',bar.page)
 frame:SetAttribute('rank-only',rankOnly)
 frame:SetAttribute('rank-options',rankOptions)
 frame:SetAttribute('checkselfcast',true)
 frame:SetAttribute('checkfocuscast',true)
 SecureHandlerSetFrameRef(frame,'state',owner)
 SecureHandlerSetFrameRef(frame,'native',native)
 local possess=PossessBarFrame and PossessBarFrame:IsProtected() and PossessBarFrame or PossessButton1
 if possess and possess:IsProtected() then SecureHandlerSetFrameRef(frame,'possess',possess) end
 if not bar.page then
  if BonusActionBarFrame and _G['BonusActionButton'..index] then
   if BonusActionBarFrame:IsProtected() then SecureHandlerSetFrameRef(frame,'bar',BonusActionBarFrame) end
   SecureHandlerSetFrameRef(frame,'bonus',_G['BonusActionButton'..index])
  end
  local vehicleButton=_G['VehicleMenuBarActionButton'..index]
  if VehicleMenuBar and VehicleMenuBar:IsProtected() then SecureHandlerSetFrameRef(frame,'vehicle',VehicleMenuBar) end
  if vehicleButton and index<=(VEHICLE_MAX_ACTIONBUTTONS or 0) then
   SecureHandlerSetFrameRef(frame,'vehicleButton',vehicleButton)
  end
 end
 SecureHandlerWrapScript(frame,'OnClick',owner,secureClick,secureCleanup)
 buttons[name]=frame
 return frame
end

local function available(binding,command,override)
 return not binding or binding=='' or binding=='NONE' or binding==command or binding==override
end
local function bindBarKey(bar,index,native,command,key)
 if not key then return end
 local bound=GetBindingAction(key,true)
 if not available(bound,command) then return end
 local frame=proxy(bar,index,native)
 local name=frame:GetName()
 SetOverrideBindingClick(owner,false,key,name,'LeftButton')
 -- A modifier used inside a macro may have no explicit key binding. Route
 -- those combinations too, keeping any existing binding or other override.
 if key:match('^[A-Z]+%-') then return end
 for _,prefix in ipairs(bindingModifiers) do
  local modified=prefix..key
  local normal=GetBindingAction(modified,false)
  local current=GetBindingAction(modified,true)
  if available(normal,command) and available(current,command,'CLICK '..name..':LeftButton') then
   SetOverrideBindingClick(owner,false,modified,name,'LeftButton')
  end
 end
end

local function bindRankKey(bar,index,native,command,key,ranks,nativeRoute)
 if not key or key:match('^[A-Z]+%-') or not available(GetBindingAction(key,true),command) then return end
 for _,modifier in ipairs({'alt','shift'})do
  if ranks[modifier]then
   local modified=modifier:upper()..'-'..key
   if available(GetBindingAction(modified,false)) and available(GetBindingAction(modified,true))then
    local frame=proxy(bar,index,native,true)
    frame:SetAttribute('native-route',nativeRoute or nil)
    SetOverrideBindingClick(owner,false,modified,frame:GetName(),'LeftButton')
   end
  end
 end
end

local function applyBindings(eligible,prowl,ranks)
 ClearOverrideBindings(owner)
 for _,bar in ipairs(bars) do
  for index=1,BUTTONS_PER_BAR do
   local slot=bar.page and ((bar.page-1)*BUTTONS_PER_BAR+index) or index
   local hasCandidate=eligible[slot] or (prowl and not bar.page)
   if not hasCandidate and not bar.page then
    for pageSlot=slot+BUTTONS_PER_BAR,LAST_NORMAL_PAGE*BUTTONS_PER_BAR,BUTTONS_PER_BAR do
     if eligible[pageSlot] then hasCandidate=true;break end
    end
   end
   local native=_G[bar.base..index]
   local rank=ranks[slot]
   if native and (hasCandidate or rank) then
    local command=bar.binding..index
    local key,secondKey=GetBindingKey(command)
    if rank then
     bindRankKey(bar,index,native,command,key,rank,hasCandidate)
     bindRankKey(bar,index,native,command,secondKey,rank,hasCandidate)
    end
    if hasCandidate then
     bindBarKey(bar,index,native,command,key)
     bindBarKey(bar,index,native,command,secondKey)
    end
   end
  end
 end
end

local function supportsBindings()
 return E.ModuleEnabled('actionBars')
  and type(SecureHandlerWrapScript)=='function' and type(SecureHandlerSetFrameRef)=='function'
  and type(SetOverrideBindingClick)=='function' and type(ClearOverrideBindings)=='function'
  and type(GetBindingKey)=='function' and type(GetBindingAction)=='function'
end

local function wanted()
 if not supportsBindings()then return false end
 local pages=I.ActionPages
 return C.Get('interface',setting,false)==true and type(GetActionInfo)=='function',
  pages and pages.ProwlBindingCondition(),
  type(GetActionInfo)=='function' and E.Macros and E.Macros.HasDruidRankRouting()
end

local function apply()
 if not loggedIn then return end
 local enabled,prowl,ranks=wanted()
 enabled=not not enabled
 ranks=not not ranks
 if not active and not enabled and not prowlCondition and not prowl and not rankRouting and not ranks then
  driver:UnregisterEvent('PLAYER_REGEN_ENABLED');return
 end
 if InCombatLockdown() then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
 driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
 if enabled then
  if not E.MouseoverTargetMode then LoadAddOn('StormUIMouseoverData')end
  enabled=not not E.MouseoverTargetMode
 end
 if enabled or prowl or ranks then
  if not owner then
   owner=CreateFrame('Frame','StormUIMouseoverOwner',UIParent,'SecureHandlerBaseTemplate')
   if party then SecureHandlerSetFrameRef(owner,'party',party)end
  end
  owner:SetAttribute('mouseover-enabled',enabled or nil)
  owner:SetAttribute('prowl-condition',prowl)
  applyBindings(enabled and collectActions() or {},prowl,collectRanks(ranks))
 elseif owner then
  collectRanks(false)
  ClearOverrideBindings(owner)
  owner:SetAttribute('mouseover-enabled',nil)
  owner:SetAttribute('prowl-condition',nil)
 end
 if active and not enabled then
  for slot in pairs(slots) do setSlot(slot,nil,nil) end
  for id in pairs(macros) do setMacro(id,nil,nil) end
  for id in pairs(petMacros) do setMacro(id,nil,nil) end
  for slot in pairs(slotMacros)do slotMacros[slot]=nil end
 end
 if active~=enabled or prowlCondition~=prowl or rankRouting~=ranks then
  for _,event in ipairs(events) do
   if enabled or ranks or (prowl and (event=='UPDATE_BINDINGS' or event=='PLAYER_ENTERING_WORLD'))then
    driver:RegisterEvent(event)
   else driver:UnregisterEvent(event)end
  end
  active,prowlCondition,rankRouting=enabled,prowl,ranks
 end
end

function I.AttachPartyMouseover(frame)
 party=frame
 if owner then SecureHandlerSetFrameRef(owner,'party',party)end
end

local function applyNextFrame(self)
 self:SetScript('OnUpdate',nil)
 apply()
end

function I.RefreshDruidRankActions()
 if rankRouting then driver:SetScript('OnUpdate',applyNextFrame)end
end

function I.RefreshActionKeyRouting()
 local enabled,prowl,ranks=wanted()
 if enabled~=active or prowl~=prowlCondition or (not not ranks)~=rankRouting then driver:SetScript('OnUpdate',nil);apply()end
end
if I.RegisterSurfaceApply then I.RegisterSurfaceApply('actionBars',I.RefreshActionKeyRouting)
else
 local applyInterface=I.ApplySettings
 I.ApplySettings=function(...)applyInterface(...);I.RefreshActionKeyRouting()end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event)
 if event=='PLAYER_LOGIN' then
  loggedIn=true;self:UnregisterEvent(event);apply()
 elseif event=='PLAYER_REGEN_ENABLED' then
  self:SetScript('OnUpdate',nil);apply()
 else
  self:SetScript('OnUpdate',applyNextFrame)
 end
end)
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='mouseover',title='Mouseover casting',
 icon=[[Interface\Icons\INV_Misc_Spyglass_03]],fields={
  {key=setting,label='Mouseover casting on action-bar keys',type='toggle',default=false,
   tooltip='Press an action-bar key to cast a compatible spell or macro on the unit under your cursor. Hover over a party pet in Group Frames to heal it, even in combat. Supported macros can stop casting or attacking before the cast. Changes to this setting apply outside combat.'},
 }}

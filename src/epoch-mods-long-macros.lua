-- The native action bar still owns macro slots. Longer bodies use stable,
-- character-scoped secure buttons instead of Blizzard's reordering slot IDs.
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not I or not C.schemas.interface then return end
local LIMIT,NATIVE_LIMIT,LIBRARY_LIMIT=1024,255,120
local PREFIX='StormUILongMacro'
local buttons={}
local driver=CreateFrame('Frame')
local installed,refreshPending,stockSave,stockLimit,stockCap
local function enabled()
 return E.ModuleEnabled('interface')and C.Get('interface','longMacros',true)~=false
end
local function storage(character)
 local root=EpochModsStormscionDB
 if not root then return end
 root.macroStorage=root.macroStorage or{shared={},characters={}}
 local db=root.macroStorage
 if not character then return db.shared end
 local name,realm=UnitName('player'),GetRealmName()
 if not(name and realm)then return end
 local key=name..' - '..realm
 db.characters[key]=db.characters[key]or{}
 return db.characters[key]
end
local function splitBody(body)
 if type(body)~='string'then return end
 local first,second=body:match('^([^\n]+)\n([^\n]+)$')
 if first and first:match('^#show')then body=second end
 return body:match('^/click '..PREFIX..'([GC])(%d+)$')
end
local function bodyFor(code,id)
 local scope=storage(code=='C')
 return scope and scope.bodies and scope.bodies[tonumber(id)]
end
local function bind(code,id,body)
 local key=PREFIX..code..id
 local record=buttons[key]
 if not record then
  local button=CreateFrame('Button',key,UIParent,'SecureActionButtonTemplate')
  button:SetAttribute('type','macro')
  record={frame=button};buttons[key]=record
 end
 if record.body~=body then
  record.frame:SetAttribute('macrotext',body)
  record.body=body
 end
end
local function sync()
 if InCombatLockdown()then refreshPending=true;driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
 if refreshPending then refreshPending=nil;driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
 local shared,character=GetNumMacros()
 for group=1,2 do
  local count=group==1 and shared or character
  local offset=group==1 and 0 or(MAX_ACCOUNT_MACROS or 36)
  for slot=offset+1,offset+(count or 0)do
   local _,_,native=GetMacroInfo(slot)
   local code,id=splitBody(native)
   local body=code and bodyFor(code,id)
   if body then bind(code,id,body)end
  end
 end
end
local function storedBody(body)
 local code,id=splitBody(body)
 return code and bodyFor(code,id)or body
end
E.ResolveMacroBody=storedBody
local function write(slot,name,icon,body,isCharacter)
 if InCombatLockdown()or type(body)~='string'or #body>LIMIT then return end
 local native,code,id,scope=body
 if #body>NATIVE_LIMIT then
  scope=storage(isCharacter)
  if not scope then return end
  scope.bodies=scope.bodies or{}
  code=isCharacter and'C'or'G'
  if slot then
   local _,_,prior=GetMacroInfo(slot)
   local priorCode,priorID=splitBody(prior)
   if priorCode==code and scope.bodies[tonumber(priorID)]then id=tonumber(priorID)end
  end
  if not id then scope.nextBody=(scope.nextBody or 0)+1;id=scope.nextBody end
  local tooltip=body:match('^(#show[^\r\n]*)')
  native='/click '..PREFIX..code..id
  if tooltip and #tooltip+#native+1<=NATIVE_LIMIT then native=tooltip..'\n'..native end
 end
 local ok,result
 if slot then ok,result=pcall(EditMacro,slot,name,icon,native)
 else ok,result=pcall(CreateMacro,name,icon,native,isCharacter)end
 local good=ok and type(result)=='number'and result>0
 if good then
  if scope then scope.bodies[id]=body;bind(code,id,body)end
  return result
 end
end
local function macroIconIndex(texture)
 for index=1,GetNumMacroIcons()do if GetMacroIconInfo(index)==texture then return index end end
 return 1
end

local function storedEntries()
 local scope=storage(true)
 if not scope then return end
 local entries=scope.library
 if not entries then entries={};scope.library=entries end
 local owner=UnitName('player')..' - '..GetRealmName()
 for _,entry in ipairs(entries)do
  if not entry.id then
   scope.nextLibrary=(scope.nextLibrary or 0)+1
   entry.id=owner..':'..scope.nextLibrary
  end
 end
 return entries,scope,owner
end

local function findStored(id)
 for index,entry in ipairs(storedEntries()or {})do if entry.id==id then return entry,index end end
end

local M={};E.Macros=M
M.ListStored=storedEntries
M.GetStored=findStored
local function notifyStoredChanged()
 local rings=E.RadialRings
 if rings then
  rings.ApplySettings()
  if rings.editor and rings.editor:IsVisible()then rings.editor.Refresh()end
 end
end

local function addStored(name,texture,body)
 local entries,scope,owner=storedEntries()
 if not entries or #entries>=LIBRARY_LIMIT then return end
 scope.nextLibrary=(scope.nextLibrary or 0)+1
 local entry={id=owner..':'..scope.nextLibrary,name=name,texture=texture,body=body or ''}
 entries[#entries+1]=entry
 return entry
end

local function seedDruidMacros()
 local rules=E.SpellRules
 if not (rules and rules.Active()=='Epoch'and UnitClass and select(2,UnitClass('player'))=='DRUID'
  and UnitName('player')=='Stormscion'and GetRealmName()=='Glittermurk')then return end
 local book=rules.Spellbook(true)
 local entries,scope=storedEntries()
 if not entries then return end
 scope.epochDruidMacros=scope.epochDruidMacros or {}
 local changed
 local function spell(id)
  local name,_,icon=GetSpellInfo(id)
  if name and book[name]then return name,icon end
 end
 local function add(key,label,name,icon,body)
  body=(name and '#showtooltip '..name or '#showtooltip')..'\n'..body
  local record=scope.epochDruidMacros[key]
  if record then
   local entry=findStored(record.id)
   if entry and entry.body==record.body and entry.body~=body then
    if entry.texture==record.icon then entry.texture=icon end
    entry.body,record.body,record.icon=body,body,icon
    changed=true
   end
   return
  end
  local entry=addStored(label,icon,body)
  if entry then
   scope.epochDruidMacros[key]={id=entry.id,body=body,icon=icon}
   changed=true
  end
 end
 local cat,catIcon=spell(768)
 if cat then add('cat','Cat Reset',cat,catIcon,'/cast !'..cat)end
 local bear,bearIcon=spell(9634)
 if not bear then bear,bearIcon=spell(5487)end
 if bear then
  add('bear','Bear Reset',bear,bearIcon,'/cast !'..bear)
  local roar,roarIcon=spell(5209)
  if roar and GetNumShapeshiftForms and GetShapeshiftFormInfo then
   for index=1,GetNumShapeshiftForms()do
    local _,form=GetShapeshiftFormInfo(index)
    if form==bear then
     local commands=('/cast [nostance:%d] !%s\n/cast [stance:%d] %s'):format(index,bear,index,roar)
     add('roar','Bear AoE Taunt',roar,roarIcon,commands)
     break
    end
   end
  end
 end
 local friendly='[target=mouseover,help,nodead][help,nodead][target=player] '
 for _,rule in ipairs({
  {'curse','Cleanse Curse',2782,friendly},
  {'mana','Mouseover Mana',29166,'[mod:shift,target=player]'..friendly},
  {'rejuv','Mouseover Rejuv',774,friendly},
  {'revive','Mouseover Revive',50769,'[nocombat,target=mouseover,help,dead][nocombat,help,dead] '},
 })do
  local name,icon=spell(rule[3])
  if name then add(rule[1],rule[2],name,icon,'/cast '..rule[4]..name)end
 end
 local function downrank(ranks,highest,steps,floor,minimum)
  for number=math.min(highest-1,math.max(floor,highest-steps)),minimum,-1 do
   if ranks[number]then return number end
  end
 end
 -- Stay near the learned top ranks as the character levels. The floors keep
 -- heals useful and preserve the cheap instant Moonfire tag.
 for _,rule in ipairs({
  {8936,4,3}, -- Regrowth
  {5185,4,4}, -- Healing Touch, prefer the level-20 rank or above
  {774,4,4},  -- Rejuvenation
  {8921,3,1,tag=true}, -- Moonfire
  {5176,4,3}, -- Wrath
 })do
  local id,efficientFloor,cheapFloor=unpack(rule)
  local name,icon=spell(id)
  if name then
   local ranks,highest={},0
   for rank in pairs(book[name].ranks or {})do
    local number=tonumber(rank:match('%d+'))
    if number then ranks[number]=rank;highest=math.max(highest,number)end
   end
   local alt=downrank(ranks,highest,2,efficientFloor,rule.tag and 2 or 3)
   local shift
   if rule.tag then shift=ranks[1]and 1
   else shift=downrank(ranks,highest,4,cheapFloor,3)end
   if alt and alt==shift then
    for number=alt+1,highest-1 do
     if ranks[number]then alt=number;break end
    end
   end
   local branches={}
   if alt then branches[#branches+1]='[mod:alt] '..name..'('..ranks[alt]..')' end
   if shift then branches[#branches+1]='[mod:shift] '..name..'('..ranks[shift]..')' end
   branches[#branches+1]=name
   add('ranks'..id,name,nil,icon,'/cast '..table.concat(branches,'; '))
  end
 end
 if changed then
  notifyStoredChanged()
  if MacroFrame and MacroFrame:IsShown()then MacroFrame_Update()end
 end
end

function M.DruidStarterActions()
 local scope=storage(true)
 local records=scope and scope.epochDruidMacros
 local actions={}
 if records and E.SpellRules and E.SpellRules.Active()=='Epoch'then
  for _,key in ipairs({'cat','bear','roar','curse','mana','rejuv','revive'})do
   local record=records[key]
   local entry=record and findStored(record.id)
   if entry then actions[#actions+1]={kind='macro',name=entry.name,storedID=entry.id}end
  end
 end
 return actions
end

local redraw,selectStored
local tiles={}
local selectedStored,search,storedLabel,popupID
local stockSelect,stockDelete,stockOkay,ownedGridHeight
local function accountLimit()return MAX_ACCOUNT_MACROS or 36 end
local function characterLimit()return MAX_CHARACTER_MACROS or 18 end
local function characterTab()return (MacroFrame.macroBase or 0)>0 end
local function selectedEntry()return selectedStored and findStored(selectedStored)end

local function save()
 if not enabled()then return stockSave()end
 if not MacroFrame.textChanged then return true end
 local body=MacroFrameText:GetText()or ''
 if #body>LIMIT then E.Print('Macro text is limited to 1024 bytes.');return false end
 local entry=selectedEntry()
 if entry then
  if entry.body~=body then entry.body=body;notifyStoredChanged()end
 elseif MacroFrame.selectedMacro then
  if InCombatLockdown()then return false end
  local slot=MacroFrame.selectedMacro
  local _,_,native=GetMacroInfo(slot)
  if body~=storedBody(native)and not write(slot,nil,nil,body,slot>accountLimit())then
   E.Print('The macro could not be saved.');return false
  end
 end
 MacroFrame.textChanged=nil
 return true
end

redraw=function()
 if not enabled()then return end
 local entry=characterTab()and selectedEntry()
 if entry then
  if MacroFrame_ShowDetails then MacroFrame_ShowDetails()end
  if MacroFrameSelectedMacroName then MacroFrameSelectedMacroName:SetText(entry.name)end
  if MacroFrameSelectedMacroButtonIcon then MacroFrameSelectedMacroButtonIcon:SetTexture(entry.texture)end
  if not MacroFrame.textChanged and MacroFrameText:GetText()~=entry.body then
   MacroFrameText:SetText(entry.body);MacroFrame.textChanged=nil
  end
  local editing=MacroPopupFrame and MacroPopupFrame:IsShown()
  if MacroEditButton then if editing then MacroEditButton:Disable()else MacroEditButton:Enable()end end
  if MacroDeleteButton then if editing then MacroDeleteButton:Disable()else MacroDeleteButton:Enable()end end
  return
 end
 if not MacroFrame.selectedMacro then return end
 local _,_,native=GetMacroInfo(MacroFrame.selectedMacro)
 local full=storedBody(native)
 if full and full~=MacroFrameText:GetText()then MacroFrameText:SetText(full)end
 MacroFrame.textChanged=nil
end

selectStored=function(id)
 if not findStored(id)or not save()then return end
 selectedStored=id
 MacroFrame.selectedMacro=nil
 MacroFrame_Update()
 if MacroFrameText.ClearFocus then MacroFrameText:ClearFocus()end
end

local function focusActionSlot(frame)
 local name=frame.GetName and frame:GetName()
 if not name or not (name:match('^ActionButton%d+$')or name:match('^BonusActionButton%d+$')
  or name:match('^MultiBar%a+Button%d+$'))then return end
 local slot=frame.action
 if type(slot)=='number'and slot>0 then return slot end
end

local function offerSwap(entry,slot)
 local kind,id
 if GetActionInfo then kind,id=GetActionInfo(slot)end
 if kind~='macro'or type(id)~='number'or id<=accountLimit()or not (StaticPopupDialogs and StaticPopup_Show)then
  E.Print('Character macro slots are full. Drop onto a character macro to swap, or use Radial Rings.')
  return
 end
 local name,texture,native=GetMacroInfo(id)
 if not name or not native then return end
 local body=storedBody(native)
 StaticPopupDialogs.STORM_UI_SWAP_STORED_MACRO={
  text='Replace %s with %s? The old macro moves to storage. Other action buttons using that macro will also change.',
  button1=YES or 'Yes',button2=CANCEL or 'Cancel',timeout=0,whileDead=true,hideOnEscape=true,
  OnAccept=function(_,swap)
   if swap then swap()end
  end}
 StaticPopup_Show('STORM_UI_SWAP_STORED_MACRO',name,entry.name,function()
  if InCombatLockdown()or findStored(entry.id)~=entry then return end
  local currentKind,currentID=GetActionInfo(slot)
  local currentName,currentTexture,currentNative=GetMacroInfo(id)
  if currentKind~='macro'or currentID~=id or currentName~=name or currentTexture~=texture
   or currentNative~=native or storedBody(currentNative)~=body then
   E.Print('The action button changed. Drag the stored macro again.');return
  end
  local entries=storedEntries()
  local archived
  for _,other in ipairs(entries)do
   if other.name==name and other.texture==texture and other.body==body then archived=other;break end
  end
  local added
  if not archived then
   added=addStored(name,texture,body)
   if not added then E.Print('Character macro storage is full. Free a stored slot before swapping.');return end
  end
  if not write(id,entry.name,macroIconIndex(entry.texture),entry.body,true)then
   if added then table.remove(entries,#entries)end
   E.Print('The character macro could not be swapped.');return
  end
  notifyStoredChanged()
  if MacroFrame:IsShown()then MacroFrame_Update()end
 end)
end

local function placeStored(entry,slot)
 if InCombatLockdown()or not (PickupMacro and PlaceAction and GetCursorInfo)or GetCursorInfo()then return end
 local _,count=GetNumMacros()
 local result
 for id=accountLimit()+1,accountLimit()+count do
  local name,texture,native=GetMacroInfo(id)
  if name==entry.name and texture==entry.texture and storedBody(native)==entry.body then result=id;break end
 end
 if not result then
  if count>=characterLimit()then offerSwap(entry,slot);return end
  result=write(nil,entry.name,macroIconIndex(entry.texture),entry.body,true)
 end
 if not result then E.Print('The macro could not be added to the native bar.');return end
 PickupMacro(result)
 if GetCursorInfo()=='macro'then PlaceAction(slot)end
 if MacroFrame:IsShown()then MacroFrame_Update()end
end

local function dragStored(entry)
 if not entry or InCombatLockdown()or not save()then return end
 if GetCursorInfo and GetCursorInfo()then return end
 M.dragging=entry.id
 if SetCursor then SetCursor('CAST_CURSOR')end
end
local function stopStoredDrag()
 local id=M.dragging
 M.dragging=nil
 if not id then return end
 if ResetCursor then ResetCursor()end
 local entry=findStored(id)
 if not entry then return end
 local focus=GetMouseFocus and GetMouseFocus()
 while focus do
  if focus.StormUIStoredMacroDrop then focus.StormUIStoredMacroDrop(entry);return end
  local slot=focusActionSlot(focus)
  if slot then placeStored(entry,slot);return end
  focus=focus.GetParent and focus:GetParent()
 end
end

local function makeTile(i)
 local name='StormUIExtraMacroButton'..i
 local tile=CreateFrame('CheckButton',name,MacroButtonContainer,'MacroButtonTemplate')
 tile.icon=_G[name..'Icon'];tile.label=_G[name..'Name']
 tile:SetScript('OnClick',function(self)
  if self.entry then selectStored(self.entry.id)
  elseif self.slot and save()then
   MacroFrame_SelectMacro(self.slot);MacroFrame_Update()
   if MacroFrameText.ClearFocus then MacroFrameText:ClearFocus()end
  end
 end)
 tile:SetScript('OnDragStart',function(self)
  if self.entry then dragStored(self.entry)
  elseif self.slot and PickupMacro then PickupMacro(self.slot)end
 end)
 tile:SetScript('OnDragStop',stopStoredDrag)
 tiles[i]=tile
 return tile
end

local function updateGrid()
 if not (MacroButtonContainer and MacroButtonScrollFrame and MacroButton1)then return end
 local on=enabled()and characterTab()and MacroFrame:IsShown()
 local query=on and search and (search:GetText()or ''):lower():match('^%s*(.-)%s*$')or ''
 local filtering=query~=''
 local used,last=0,0
 if on then
  local entries=storedEntries()or {}
  local count=characterLimit()
  local columns=NUM_MACROS_PER_ROW or 6
  local cellHeight=MacroButton1:GetHeight()+10
  local cellWidth=MacroButton1:GetWidth()+13
  local function append(position,entry,slot,name,texture)
   local col,row=(position-1)%columns,math.floor((position-1)/columns)
   used=used+1
   local tile=tiles[used]or makeTile(used)
   tile:ClearAllPoints();tile:SetPoint('TOPLEFT',MacroButton1,'TOPLEFT',col*cellWidth,-row*cellHeight)
   tile.entry,tile.slot=entry,slot
   if tile.icon then tile.icon:SetTexture(texture)end
   if tile.label then tile.label:SetText(name)end
   tile:SetChecked((entry and selectedStored==entry.id or slot and MacroFrame.selectedMacro==slot)and 1 or nil)
   tile:Show()
   last=position
  end
  if filtering then
   for i=1,count do
    local native=_G['MacroButton'..i]
    if native then native:Hide()end
    local slot=accountLimit()+i
    local name,texture,body=GetMacroInfo(slot)
    if name and (name:lower():find(query,1,true)or (storedBody(body)or ''):lower():find(query,1,true))then
     append(used+1,nil,slot,name,texture)
    end
   end
  else
   for i=1,count do
    local native=_G['MacroButton'..i]
    if native then native:Show()end
   end
   last=count
  end
  for _,entry in ipairs(entries)do
   if not filtering or entry.name:lower():find(query,1,true)or entry.body:lower():find(query,1,true)then
    append(last+1,entry,nil,entry.name,entry.texture)
   end
  end
  if MacroNewButton and #entries<LIBRARY_LIMIT and not (MacroPopupFrame and MacroPopupFrame:IsShown())then MacroNewButton:Enable()end
  MacroButtonContainer:SetHeight(math.max(MacroButtonScrollFrame:GetHeight(),math.ceil(last/columns)*cellHeight+6))
 elseif ownedGridHeight then
  MacroButtonContainer:SetHeight(ownedGridHeight)
 end
 for i=used+1,#tiles do tiles[i]:Hide()end
 if MacroButtonScrollFrame.UpdateScrollChildRect then MacroButtonScrollFrame:UpdateScrollChildRect()end
 if search then if on then search:Show()else search:Hide()end end
 if storedLabel then if on and selectedStored then storedLabel:Show()else storedLabel:Hide()end end
end

local function openStoredPopup(id)
 if not save()or InCombatLockdown()or not MacroPopupFrame then return end
 local entry=id and findStored(id)
 if id and not entry then return end
 popupID=id or false
 MacroPopupFrame.mode='stormStored'
 MacroPopupFrame.selectedIcon=macroIconIndex(entry and entry.texture)
 MacroPopupFrame.selectedIconTexture=nil
 MacroPopupFrame:Show()
 MacroPopupEditBox:SetText(entry and entry.name or '')
 if MacroPopupOkayButton_Update then MacroPopupOkayButton_Update()end
end

local function removeStored(id)
 local entry,index=findStored(id)
 if not entry or InCombatLockdown()then return end
 local entries=storedEntries()
 table.remove(entries,index)
 if selectedStored==id then selectedStored=nil;MacroFrame.textChanged=nil end
 notifyStoredChanged();MacroFrame_Update()
end

local function deleteSelected(...)
 local entry=selectedEntry()
 if not(enabled()and characterTab()and entry)then return stockDelete(...)end
 if InCombatLockdown()or not save()then return end
 if StaticPopupDialogs and StaticPopup_Show then
  StaticPopupDialogs.STORM_UI_DELETE_STORED_MACRO={
   text='Delete stored macro %s?',button1=DELETE or 'Delete',button2=CANCEL or 'Cancel',
   timeout=0,whileDead=true,hideOnEscape=true,
   OnAccept=function(_,id)removeStored(id)end}
  StaticPopup_Show('STORM_UI_DELETE_STORED_MACRO',entry.name,nil,entry.id)
 else removeStored(entry.id)end
end

local function completePopup(...)
 if MacroPopupFrame.mode~='stormStored'then return stockOkay(...)end
 if InCombatLockdown()then return end
 local name=(MacroPopupEditBox:GetText()or ''):match('^%s*(.-)%s*$')
 if name==''then return end
 local texture=GetMacroIconInfo(MacroPopupFrame.selectedIcon or 1)
 local entry=popupID and findStored(popupID)
 if popupID and not entry then return end
 local created=not entry
 if entry then entry.name,entry.texture=name,texture
 else
  entry=addStored(name,texture,'')
  if not entry then E.Print('The character macro storage is full.');return end
 end
 popupID=nil
 selectedStored=entry.id;MacroFrame.selectedMacro=nil;MacroFrame.textChanged=nil
 MacroPopupFrame:Hide()
 notifyStoredChanged();MacroFrame_Update()
 if created and search and search:GetText()~=''then search:SetText('')end
 if created and MacroButtonScrollFrame and MacroButtonScrollFrame.GetVerticalScrollRange then
  MacroButtonScrollFrame:SetVerticalScroll(MacroButtonScrollFrame:GetVerticalScrollRange())
 end
 if created and MacroFrameText.SetFocus then MacroFrameText:SetFocus()end
end

local function refresh()
 local on=enabled()
 MACROFRAME_CHAR_LIMIT=on and stockLimit:gsub('%d+',tostring(LIMIT))or stockLimit
 MacroFrameText:SetMaxLetters(on and LIMIT or stockCap)
 if not on and selectedStored then selectedStored=nil;MacroFrame.textChanged=nil end
 if MacroFrame:IsShown()then MacroFrame_Update()else updateGrid()end
end

local function install()
 if installed or not (MacroFrame and MacroFrameText and MacroFrame_SaveMacro and hooksecurefunc)
  or type(MACROFRAME_CHAR_LIMIT)~='string'then return end
 installed=true
 stockSave,stockLimit,stockCap=MacroFrame_SaveMacro,MACROFRAME_CHAR_LIMIT,MacroFrameText:GetMaxLetters()
 ownedGridHeight=MacroButtonContainer and MacroButtonContainer:GetHeight()
 MacroFrame_SaveMacro=save
 stockSelect=MacroFrame_SelectMacro
 MacroFrame_SelectMacro=function(id,...)
  if selectedStored then selectedStored=nil;MacroFrame.textChanged=nil end
  return stockSelect(id,...)
 end
 if MacroFrame_DeleteMacro then
  stockDelete=MacroFrame_DeleteMacro;MacroFrame_DeleteMacro=deleteSelected
 end
 if MacroPopupFrame and MacroPopupOkayButton_OnClick then
  stockOkay=MacroPopupOkayButton_OnClick;MacroPopupOkayButton_OnClick=completePopup
  MacroPopupFrame:HookScript('OnHide',function(self)
   if self.mode~='stormStored'then return end
   popupID=nil
   if MacroFrame:IsShown()then updateGrid();redraw()end
  end)
  local function hookButton(button,wantsStorage)
   if not button then return end
   local stock=button:GetScript('OnClick')
   button:SetScript('OnClick',function(self,...)
    if enabled()and characterTab()and wantsStorage()then
     openStoredPopup(self==MacroEditButton and selectedStored or nil)
    elseif stock then stock(self,...)end
   end)
  end
  hookButton(MacroNewButton,function()
   local _,count=GetNumMacros()
   return selectedStored~=nil or count>=characterLimit()
  end)
  hookButton(MacroEditButton,function()return selectedStored~=nil end)
 end
 if MacroButtonContainer and MacroButtonScrollFrame then
  search=CreateFrame('EditBox',nil,MacroFrame,'InputBoxTemplate')
  search:SetSize(76,19)
  search:SetPoint('RIGHT',MacroFrameCloseButton,'LEFT',-1,0)
  search:SetAutoFocus(false)
  local hint=search:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
  hint:SetPoint('LEFT',search,'LEFT',3,0);hint:SetText('Search')
  search:SetScript('OnTextChanged',function(self)
   if self:GetText()==''then hint:Show()else hint:Hide()end
   if MacroFrame:IsShown()then
    MacroButtonScrollFrame:SetVerticalScroll(0)
    updateGrid()
   end
  end)
  search:SetScript('OnEscapePressed',function(self)self:SetText('');self:ClearFocus()end)
  search:SetScript('OnEnterPressed',function(self)self:ClearFocus()end)
  storedLabel=MacroFrame:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
  storedLabel:SetPoint('TOPRIGHT',MacroButtonScrollFrame,'BOTTOMRIGHT',-1,-10);storedLabel:SetText('Stored')
 end
 if MacroFrameSelectedMacroButton then
  local button=MacroFrameSelectedMacroButton
  local stock=button:GetScript('OnDragStart')
  button:SetScript('OnDragStart',function(self,...)
   local entry=selectedEntry()
   if entry then dragStored(entry)elseif stock then stock(self,...)end
  end)
  button:HookScript('OnDragStop',stopStoredDrag)
 end
 local lastBase
 hooksecurefunc('MacroFrame_Update',function()
  if MacroFrame.macroBase~=lastBase then
   lastBase=MacroFrame.macroBase
   if MacroButtonScrollFrame then MacroButtonScrollFrame:SetVerticalScroll(0)end
  end
  updateGrid();redraw()
 end)
 MacroFrame:HookScript('OnHide',function()
  if M.dragging then M.dragging=nil;if ResetCursor then ResetCursor()end end
 end)
 refresh()
 driver:UnregisterEvent('ADDON_LOADED')
end

local originalApply=I.ApplySettings
function I.ApplySettings(...)
 if originalApply then originalApply(...)end
 if installed then refresh()else install()end
end

driver:RegisterEvent('ADDON_LOADED')
driver:RegisterEvent('PLAYER_LOGIN')
driver:RegisterEvent('PLAYER_ENTERING_WORLD')
driver:RegisterEvent('LEARNED_SPELL_IN_TAB')
driver:RegisterEvent('UPDATE_MACROS')
driver:SetScript('OnEvent',function(_,event,name)
 if event=='ADDON_LOADED'then
  if name=='Blizzard_MacroUI'then install()end
 else
  if event=='PLAYER_LOGIN'then install()end
  if event=='PLAYER_ENTERING_WORLD'or event=='LEARNED_SPELL_IN_TAB'then
   if enabled()then seedDruidMacros()end
  end
  if event~='LEARNED_SPELL_IN_TAB'then sync()end
 end
end)

local fields={{key='longMacros',label='Extend macro editor',type='toggle',default=true,
 tooltip='Edit macros up to 1024 bytes. The character tab includes searchable extra slots, also available in Radial Rings.'}}
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='macro_editor',title='Macros',fields=fields}


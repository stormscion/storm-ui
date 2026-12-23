local E=EpochModsStormscion
local R=E.GearRackRuntime
local C=E.CPA
local fallbackItem=[[Interface\Icons\INV_Misc_QuestionMark]]
local emptySlotIcon=[[Interface\PaperDoll\UI-PaperDoll-Slot-Bag]]
local ignoredIcon=[[Interface\Buttons\UI-GroupLoot-Pass-Up]]
local editorWidth=323
local slotNames=R.SlotNames
local paperDollColumns={{1,2,3,15,5,4,19,9},{10,6,7,8,11,12,13,14}}
local paperDollSlotSize=37
local inventoryNames={[0]='Ammo','Head','Neck','Shoulder','Shirt','Chest','Waist','Legs','Feet','Wrist','Hands',
 'Finger0','Finger1','Trinket0','Trinket1','Back','MainHand','SecondaryHand','Ranged','Tabard'}
local slotChoices={}
for slot,name in ipairs(slotNames)do slotChoices[slot]={value=slot,label=name}end
local function place(widget,x,y)
 widget:ClearAllPoints()
 widget:SetPoint('TOPLEFT',widget:GetParent(),'TOPLEFT',x,-y)
 return widget
end
local function note(text)if E.Print then E.Print(text)end end
local function freeToEdit()
 if R.active and not InCombatLockdown()then return true end
 note('Change equipment sets outside combat.')
end
local function names(includeEmpty)
 local entries={}
 if includeEmpty then entries[1]={value=false,label='New set'}end
 local result={}
 for name in pairs(R.Data().sets)do result[#result+1]=name end
 table.sort(result,function(a,b)return a:lower()<b:lower()or a:lower()==b:lower()and a<b end)
 for _,name in ipairs(result)do
  local set=R.Data().sets[name]
  entries[#entries+1]={value=name,label=name,icon=set.icon}
 end
 return entries
end
local function entryMenu(parent,width,x,y,label,options,select,allowInCombat)
 local control
 control=E.ConfigWidgets.dropdown(parent,label,width,function()
  E.ResourceChoiceMenu(control,options(),control.value,function(value)
   if allowInCombat and R.active or freeToEdit()then select(value)end
  end)
 end)
 return place(control,x,y)
end
local function label(parent,text,width,x,y)
 local fs=parent:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 fs:SetJustifyH('LEFT');fs:SetSize(width,16);fs:SetText(text)
 return place(fs,x,y)
end
local function button(parent,text,width,x,y,action)
 return place(E.ConfigWidgets.button(parent,text,width,function()if freeToEdit()then action()end end),x,y)
end
local function tip(control,description)
 if E.ConfigWidgets.tip then E.ConfigWidgets.tip(control,description)end
 return control
end
local function check(parent,text,x,y,width,callback,description)
 local box
 box=place(E.ConfigWidgets.checkbox(parent,text,-y,false,function(value)
  if freeToEdit()then callback(value)else box:SetChecked(not value)end
 end),x,y)
 if box.label then
  box.label:ClearAllPoints()
  box.label:SetPoint('LEFT',box,'RIGHT',6,0)
  box.label:SetWidth(math.min(width,editorWidth-x-22))
  if box.label.SetWordWrap then box.label:SetWordWrap(false)end
 end
 if description then tip(box,description)end
 return box
end
local function closeConfirm(yes,description)
 if not StaticPopupDialogs or not StaticPopup_Show then return end
 StaticPopupDialogs.STORM_UI_GEAR_CONFIRM={
  text=description,button1=YES or'Yes',button2=NO or'No',timeout=0,hideOnEscape=1,
  OnAccept=function()if freeToEdit()then yes()end end,
 }
 StaticPopup_Show('STORM_UI_GEAR_CONFIRM')
end
local function itemButton(parent,slot,x,y,click,size,inset)
 local cell=CreateFrame('Button',nil,parent)
 cell.slot=slot
 cell:SetSize(size or 28,size or 28)
 place(cell,x,y)
 R.CreateItemArt(cell,inset)
 cell:RegisterForClicks('LeftButtonUp','RightButtonUp')
 cell:SetScript('OnClick',function(self,mouse)if freeToEdit()then click(self,mouse)end end)
 local function hideTooltip(self)if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end end
 local function showTooltip(self)
  if not GameTooltip or not R.Data().options.ShowTooltips then return end
  if not self.link and type(self.item)=='string'then
   local _,link,quality,_,texture=R.ItemInfo(self.item)
   if link then self.link=R.ItemLink(self.item);R.PaintItemArt(self,texture or fallbackItem,quality)end
  end
  local fixed=R.IsSetFlyoutTooltip(self)
  GameTooltip:SetOwner(self,fixed and'ANCHOR_NONE'or'ANCHOR_RIGHT')
  if self.link then
   if self.slot and R.GetID(self.slot)==self.item then GameTooltip:SetInventoryItem('player',self.slot)
   else GameTooltip:SetHyperlink(self.link)end
  else
   GameTooltip:SetText(slotNames[self.slot]or'Equipment')
   local status=self.item==nil and 'Ignored when equipping the set.'or self.item==0 and self.emptyHint
    or type(self.item)=='string'and 'Waiting for item details.'
   if status then GameTooltip:AddLine(status,.75,.76,.8,true)end
  end
  if self.missing then GameTooltip:AddLine('Missing from your bags and equipped gear.',1,.32,.25,true)end
  if self.hint then GameTooltip:AddLine(self.hint,.75,.76,.8,true)end
  GameTooltip:Show()
  if fixed then R.PlaceSetTooltip(self)end
  if self.link and E.GearRack and E.GearRack.WatchItemTooltip then E.GearRack.WatchItemTooltip(self,showTooltip)end
 end
 cell.ShowGearTooltip=showTooltip
 cell:SetScript('OnEnter',function(self)showTooltip(self)end)
 cell:SetScript('OnLeave',hideTooltip)
 cell:SetScript('OnHide',hideTooltip)
 function cell:Paint(item)
  local previous,previousLink=self.item,self.link
  self.item,self.link=item,nil
  local icon,quality
  if type(item)=='string'then
   local _,link,itemQuality,_,texture=R.ItemInfo(item)
   icon,quality=texture or fallbackItem,itemQuality
   self.link=link and R.ItemLink(item)
   if not self.link then parent.waitingForItem=true end
  elseif self.placeholder then icon=self.placeholder
  elseif item==0 and not self.ignoredMark then icon=emptySlotIcon end
  R.PaintItemArt(self,icon,quality)
  self.icon:SetDesaturated(type(item)~='string')
  if self.ignoredMark then
   if item==nil then self.ignoredMark:Show()else self.ignoredMark:Hide()end
  end
  if (previous~=item or previousLink~=self.link)and GameTooltip and GameTooltip:IsOwned(self)then showTooltip(self)end
 end
 return cell
end

local function setIconPicker(parent,choose)
 local W=E.ConfigWidgets
 local panel=CreateFrame('Frame',nil,parent)
 panel:SetSize(310,249);place(panel,6,77)
 panel:SetFrameLevel(parent:GetFrameLevel()+8)
 C.SetPanelAppearance(panel,'popup');panel:EnableMouse(true);panel:Hide()
 label(panel,'Choose a set icon',215,12,9)
 button(panel,'Close',56,242,6,function()panel:Hide()end)
 local icons,filtered,cells,page={}, {}, {},1
 local pageSize=32
 local progress=label(panel,'',95,215,215)
 local search=place(W.editBox(panel,286,22),12,32)
 local empty=label(panel,'No matching icons.',268,13,102)
 local function paint()
  local pages=math.max(1,math.ceil(#filtered/pageSize))
  page=math.max(1,math.min(pages,page))
  progress:SetText(('Page %d / %d'):format(page,pages))
  if #filtered==0 then empty:Show()else empty:Hide()end
  for i,cell in ipairs(cells)do
   local icon=filtered[(page-1)*pageSize+i]
   cell.texturePath=icon
   if icon then R.PaintItemArt(cell,icon);cell:Show()else cell:Hide()end
  end
  if page>1 then panel.previous:Enable()else panel.previous:Disable()end
  if page<pages then panel.next:Enable()else panel.next:Disable()end
 end
 local function filter()
  local query=search:GetText():lower():gsub('[_%-]+',' '):match('^%s*(.-)%s*$')
  filtered={}
  for _,icon in ipairs(icons)do
   local name=icon:match('[^\\/]+$')or icon
   if name:lower():gsub('_',' '):find(query,1,true)then filtered[#filtered+1]=icon end
  end
  page=1;paint()
 end
 search:SetScript('OnTextChanged',filter)
 search:SetScript('OnEnterPressed',function(self)self:ClearFocus()end)
 search:SetScript('OnEscapePressed',function(self)self:ClearFocus();panel:Hide()end)
 tip(search,'Filter icons by texture name, for example sword or moon.')
 for i=1,pageSize do
  local cell=CreateFrame('Button',nil,panel)
  cell:SetSize(28,28);place(cell,13+(i-1)%8*35,61+math.floor((i-1)/8)*35)
  R.CreateItemArt(cell)
  cell:SetScript('OnClick',function(self)if self.texturePath and freeToEdit()then choose(self.texturePath);panel:Hide()end end)
  cells[i]=cell
 end
 tip(button(panel,'Automatic',91,12,211,function()choose(nil);panel:Hide()end),'Use the first item in this set as its icon.')
 panel.previous=button(panel,'<',33,129,211,function()page=page-1;paint()end)
 panel.next=button(panel,'>',33,169,211,function()page=page+1;paint()end)
 panel:HookScript('OnHide',function()search:ClearFocus()end)
 C.RegisterEscapeWindow(panel)
 function panel:Open(equipment,current)
  local seen={}
  icons={}
  local function add(texture)
   if type(texture)~='string'or texture==''then return end
   if not texture:find('\\',1,true)and not texture:find('/',1,true)then texture=[[Interface\Icons\]]..texture end
   local key=texture:lower()
   if not seen[key]then seen[key]=true;icons[#icons+1]=texture end
  end
  add(current)
  for slot=0,19 do if type(equipment[slot])=='string'then add(select(5,R.ItemInfo(equipment[slot])))end end
  if GetNumMacroIcons and GetMacroIconInfo then
   for index=1,GetNumMacroIcons()do add(GetMacroIconInfo(index))end
  end
  search:SetText('');filter();self:Show()
 end
 return panel
end
local function createSets(frame)
 local W=E.ConfigWidgets
 local view={draft={},ignored={},cells={}}
 local pending,hovered,delay,away
 local function closePreview()
  pending,hovered=nil,nil
  frame:SetScript('OnUpdate',nil)
  R.CloseFlyout()
 end
 local checkHover
 local function showChoices(cell)
  pending=nil
  if not R.FlyoutState(cell)then
   local slot=cell.slot
   if not R.ShowFlyout(cell,slot,38,nil,function(item)
    view.draft[slot],view.ignored[slot]=item,nil
    view:Paint()
   end,false,true)then return end
  end
  hovered,away=cell,0
  frame:SetScript('OnUpdate',checkHover)
 end
 checkHover=function(_,elapsed)
  if not R.active or InCombatLockdown()then closePreview();return end
  if pending then
   if not pending:IsMouseOver()then pending=nil
   else
    delay=delay-elapsed
    if delay<=0 then showChoices(pending)end
   end
  end
  if hovered then
   local shown,inside=R.FlyoutState(hovered)
   if not shown then hovered=nil
   elseif inside or hovered:IsMouseOver()then
    if away>0 then R.ResumeFlyout(hovered)end
    away=0
   else
    away=away+elapsed
    if away>.20 then R.DismissFlyout(hovered)end
   end
  end
  if not pending and not hovered then frame:SetScript('OnUpdate',nil)end
 end
 local function automaticIcon()
  for slot=0,19 do
   local id=view.draft[slot]
   if type(id)=='string'then
    local icon=select(5,R.ItemInfo(id))
    if icon then return icon end
   end
  end
 end
 function view:PaintKey()
  local key=self.key or ''
  self.bind:SetText(key~='' and (GetBindingText and GetBindingText(key,'KEY_')or key)or 'Set key')
  if key==''then self.clearKey:Disable()else self.clearKey:Enable()end
 end
 function view:StopCapture()
  if self.capturing then
   self.capturing=nil;frame:EnableKeyboard(false);frame:UnregisterEvent('PLAYER_REGEN_DISABLED')
  end
  self.keyStatus:SetText('')
  self:PaintKey()
 end
 function view:Load(name)
  self:StopCapture()
  closePreview()
  self.picker:Hide()
  self.name=name or nil
  local record=self.name and R.Data().sets[self.name]
  local equip=record and record.equip or R.Worn()
  self.draft,self.ignored={},{}
  for slot,item in pairs(equip)do self.draft[slot]=item end
  self.field:SetText(self.name or '')
  self.key=record and record.key
  self.texture=record and not record.autoIcon and record.icon or nil
  local hidden,noPvP=not not(record and record.hidden),not not(record and record.noPvP)
  self.hidden:SetChecked(hidden)
  self.pvp:SetChecked(noPvP)
  self.loaded={equip=equip,key=self.key,texture=self.texture,hidden=hidden,noPvP=noPvP}
  self:PaintKey()
  self:Paint()
 end
 function view:IsDirty()
  local loaded=self.loaded
  local hidden,noPvP=self.hidden:GetChecked(),self.pvp:GetChecked()
  if self.capturing or self.field:GetText()~=(self.name or '')or self.key~=loaded.key or self.texture~=loaded.texture
   or (not not hidden)~=loaded.hidden or (not not noPvP)~=loaded.noPvP then return true end
  for slot=0,19 do
   if self.draft[slot]~=loaded.equip[slot]then return true end
  end
  return false
 end
 -- Count by the same base-ID fallback as the equip planner. A ring or
 -- trinket used twice needs two copies, including any already worn.
 local function availability()
  local counts={}
  local function add(id)
   if id~=0 then
    local base=R.BaseID(id)
    counts[base]=(counts[base]or 0)+1
   end
  end
  for slot=0,19 do add(R.GetID(slot))end
  for bag=0,NUM_BAG_SLOTS or 4 do
   for index=1,GetContainerNumSlots(bag)do add(R.GetID(bag,index))end
  end
  for slot=0,19 do
   local cell=view.cells[slot]
   local id=view.draft[slot]
   local missing=false
   if type(id)=='string'then
    local base=R.BaseID(id)
    missing=(counts[base]or 0)<1
    if not missing then counts[base]=counts[base]-1 end
   end
   cell.icon:SetVertexColor(1,missing and .25 or 1,missing and .2 or 1)
   if cell.missing~=missing then
    cell.missing=missing
    if GameTooltip and GameTooltip:IsOwned(cell)then cell:ShowGearTooltip()end
   end
  end
 end
 frame.availability=availability
 function view:Paint()
  self.menu.value=self.name
  self.menu:SetText(self.name or 'New set')
  R.PaintItemArt(self.icon,self.texture or automaticIcon()or fallbackItem)
  for slot=0,19 do self.cells[slot]:Paint(self.draft[slot])end
  availability()
  local set=self.name and R.Data().sets[self.name]
  if set then self.equip:Enable();self.unequip:Enable();self.delete:Enable()
  else self.equip:Disable();self.unequip:Disable();self.delete:Disable()end
 end
 view.menu=entryMenu(frame,92,48,6,'New set',function()return names(true)end,function(name)
  R.editorSetRequest=nil
  view:Load(name)
  if name and R.Data().options.EquipOnSetPick then R.EquipSet(name)end
 end,true)
 tip(view.menu,'Select a saved set or create a new one.')
 view.field=tip(place(W.editBox(frame,105,23),146,6),'Enter the name for this equipment set.')
 if view.field.SetMaxLetters then view.field:SetMaxLetters(40)end
 local nameHint=label(view.field,'Set name',89,8,4)
 nameHint:SetTextColor(.57,.60,.65)
 local function hint()
  if view.field:GetText()==''then nameHint:Show()else nameHint:Hide()end
 end
 view.field:HookScript('OnTextChanged',hint);hint()
 view.icon=CreateFrame('Button',nil,frame)
 view.icon:SetSize(24,24);place(view.icon,256,5);R.CreateItemArt(view.icon)
 tip(view.icon,'Choose an icon for this set. Automatic uses the first item in the set.')
 view.icon:SetScript('OnClick',function()
  if not freeToEdit()then return end
  view:StopCapture();closePreview()
  if view.picker:IsShown()then view.picker:Hide()else view.picker:Open(view.draft,view.texture)end
 end)
 local function putSlot(slot,x,y,size)
  local cell=itemButton(frame,slot,x,y,function(owner,mouse)
   if mouse~='RightButton'then showChoices(owner);return end
   closePreview()
   if view.draft[slot]~=nil then
    view.ignored[slot],view.draft[slot]=view.draft[slot],nil
   else
    local item=view.ignored[slot]
    if item==nil then item=R.GetID(slot)end
    view.draft[slot],view.ignored[slot]=item,nil
   end
   owner:Paint(view.draft[slot])
   availability()
   R.PaintItemArt(view.icon,view.texture or automaticIcon()or fallbackItem)
  end,size or paperDollSlotSize,1)
  if GetInventorySlotInfo then
   local ok,_,icon=pcall(GetInventorySlotInfo,inventoryNames[slot]..'Slot')
   if ok then cell.placeholder=icon end
  end
  cell.setEditorSlot=true
  cell.ignoredMark=cell:CreateTexture(nil,'OVERLAY')
  cell.ignoredMark:SetTexture(ignoredIcon)
  cell.ignoredMark:SetSize(12,12)
  cell.ignoredMark:SetPoint('BOTTOMRIGHT',cell,'BOTTOMRIGHT',-1,1)
  cell.emptyHint='This slot will be unequipped when you equip the set.'
  cell.hint='Hover or left-click to choose equipment. Right-click to toggle whether the set uses this slot.'
  cell:HookScript('OnEnter',function(self)
   if not R.active or InCombatLockdown()or view.picker:IsShown()or view.capturing or hovered==self then return end
   pending,delay=self,.10
   frame:SetScript('OnUpdate',checkHover)
  end)
  view.cells[slot]=cell
 end
 -- The stock pockets start at (21, 74), (305, 74) and (122, 385).
 -- Offsets here are relative to the editor's (20, 79) origin on the paper doll.
 for column,slots in ipairs(paperDollColumns)do
  for row,slot in ipairs(slots)do putSlot(slot,column==1 and 1 or 285,-5+(row-1)*41)end
 end
 for slot=16,18 do putSlot(slot,102+(slot-16)*42,306)end
 putSlot(0,238,311,27)
 view.bind=tip(button(frame,'Set key',142,54,142,function()
  if view.capturing then view:StopCapture();return end
  view.field:ClearFocus();view.picker:Hide();closePreview()
  view.capturing=true;frame:RegisterEvent('PLAYER_REGEN_DISABLED');frame:EnableKeyboard(true)
  view.bind:SetText('Press a key')
  view.keyStatus:SetText('Esc cancels. Backspace clears.')
 end),'Press a keyboard shortcut, including Shift, Ctrl, or Alt. Save the set to apply it.')
 view.clearKey=tip(button(frame,'Clear',66,202,142,function()
  view:StopCapture();view.key=nil;view:PaintKey()
 end),'Clear the key assigned to this set. Save the set to apply it.')
 view.keyStatus=label(frame,'',214,54,168);view.keyStatus:SetHeight(29);view.keyStatus:SetTextColor(.85,.86,.89)
 frame:SetScript('OnKeyDown',function(_,key)
  if not view.capturing or key:match('^[LR]SHIFT$')or key:match('^[LR]CTRL$')or key:match('^[LR]ALT$')then return end
  view:StopCapture()
  if key=='ESCAPE'or not freeToEdit()then return end
  if key=='BACKSPACE'or key=='DELETE'then view.key=nil;view:PaintKey();return end
  local chord=(IsAltKeyDown()and'ALT-'or'')..(IsControlKeyDown()and'CTRL-'or'')..(IsShiftKeyDown()and'SHIFT-'or'')..key
  local name=view.field:GetText():match('^%s*(.-)%s*$')
  local ok,value=R.CheckSetBinding(name,chord)
  if not ok then view.keyStatus:SetText(value);return end
  view.key=value;view:PaintKey();view.keyStatus:SetText('Save the set to apply this key.')
 end)
 frame:SetScript('OnEvent',function()view:StopCapture()end)
 view.hidden=check(frame,'Hide from quick menu',54,205,192,function()end,'Keep this set in the editor and leave it out of the quick menu.')
 view.pvp=check(frame,'Skip PvP auto-swaps',54,231,192,function()end,'Skip this set when an automatic rule matches in an arena or battleground.')
 tip(button(frame,'Use worn',104,54,64,function()
  closePreview();view.draft,view.ignored=R.Worn(),{};view:Paint()
 end),'Copy what you are wearing into this set, including empty slots.')
 tip(button(frame,'Save',104,164,64,function()
  view:StopCapture()
  local name=view.field:GetText():match('^%s*(.-)%s*$')
  local valid,message=R.CheckSetBinding(name,view.key or '')
  if not valid then view.keyStatus:SetText(message);return end
  if not R.SaveSet(name,view.draft,view.texture or automaticIcon())then note('Enter a set name and include at least one slot.');return end
  local record=R.Data().sets[name]
  record.autoIcon=not view.texture or nil
  record.hidden=view.hidden:GetChecked()and true or nil
  record.noPvP=view.pvp:GetChecked()and true or nil
  local ok,bindingMessage=R.BindSet(name,view.key or '')
  if not ok and bindingMessage then note(bindingMessage)end
  view:Load(name)
  if R.editorSetRequest then R.RefreshEditor()end
 end),'Save the set’s slots, icon, key binding, and options.')
 view.equip=tip(place(W.button(frame,'Equip',104,function()
  if view.name and R.Data().sets[view.name]then R.EquipSet(view.name)
  else note('Choose a saved set to equip.')end
 end),54,96),'Equip the saved set. In combat, remaining gear waits until combat ends.')
 view.unequip=tip(button(frame,'Unequip set',104,164,96,function()
  local ok,message=R.UnequipSet(view.name)
  if not ok and message then note(message)end
 end),'Move the currently worn items that match this set into your bags.')
 view.delete=tip(button(frame,'Delete',78,122,267,function()
  local name=view.name
  if name then closeConfirm(function()R.DeleteSet(name);view:Load(false)end,'Delete this Gear Rack set?')end
 end),'Delete the saved set and its gear-swap rules.')
 view.picker=setIconPicker(frame,function(icon)view.texture=icon;view:Paint()end)
 frame:HookScript('OnHide',function()view:StopCapture();closePreview();view.picker:Hide()end)
 view:Load(false)
 return function()
  local name=frame:IsVisible()and R.GetEditorSet()
  if name and not view:IsDirty()then
   R.editorSetRequest=nil
   view:Load(name)
  else view:Paint()end
 end
end
local function createQueues(frame)
 local currentSlot=13
 local page=1
 local countPerPage=7
 local rows={}
 local function queue()
  local queues=R.Data().queues
  if not queues[currentSlot]then queues[currentSlot]={items={},enabled=false}end
  return queues[currentSlot]
 end
 local heading,empty,enable,dropdown,after,before
 local function paint()
  local settings=queue()
  local maxPage=math.max(1,math.ceil(#settings.items/countPerPage))
  page=math.min(page,maxPage)
  heading:SetText(maxPage>1 and ('Priority order  %d / %d'):format(page,maxPage)or'Priority order')
  if #settings.items==0 then empty:Show()else empty:Hide()end
  enable:SetChecked(settings.enabled)
  dropdown:SetText(slotNames[currentSlot]);dropdown.value=currentSlot
  if page>1 then before:Enable()else before:Disable()end
  if page<maxPage then after:Enable()else after:Disable()end
  for i,view in ipairs(rows)do
   local index=(page-1)*countPerPage+i
   local id=settings.items[index]
   if id then
    view.id=index
    local name,_,quality=R.ItemInfo(id)
    view.icon.slot=currentSlot;view.icon:Paint(id)
    if not name then frame.waitingForItem=true end
    view.text:SetText(index..'.  '..(name or ('Item '..R.BaseID(id))))
    local color=ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if color then view.text:SetTextColor(color.r,color.g,color.b)else view.text:SetTextColor(.9,.91,.94)end
    if index>1 then view.up:Enable()else view.up:Disable()end
    if index<#settings.items then view.down:Enable()else view.down:Disable()end
    view:Show()
   else view.id=nil;view:Hide()end
  end
 end
 dropdown=entryMenu(frame,146,6,8,'Trinket 1',function()return slotChoices end,function(slot)
  R.CloseFlyout();currentSlot=slot;page=1;paint()
 end)
 enable=check(frame,'Enable queue',168,11,130,function(value)queue().enabled=value;R.Schedule()end,
  'Swap this slot to the first eligible item in its priority list when automatic queues are enabled.')
 local add
 add=tip(button(frame,'Add available item',148,6,41,function()
  local opened=R.ShowFlyout(add,currentSlot,38,nil,function(id)
   if id==0 then return end
   local items=queue().items
   for _,existing in ipairs(items)do if existing==id then return end end
   items[#items+1]=id
   page=math.ceil(#items/countPerPage);paint()
  end,false)
  if opened==false then note('No available items for '..slotNames[currentSlot]..'.')end
 end),'Choose equipment from your bags or the selected slot.')
 heading=label(frame,'',180,6,77)
 empty=label(frame,'Add an item to set its priority.',302,6,114)
 empty:SetTextColor(.78,.80,.83)
 before=tip(button(frame,'<',28,248,72,function()page=page-1;paint()end),'Previous page of queued items.')
 after=tip(button(frame,'>',28,284,72,function()page=page+1;paint()end),'Next page of queued items.')
 for i=1,countPerPage do
  local row=CreateFrame('Frame',nil,frame);row:SetSize(310,28)
  place(row,6,101+(i-1)*28)
  row.icon=itemButton(row,currentSlot,0,2,function()end,23)
  row.text=label(row,'',154,31,5)
  if row.text.SetWordWrap then row.text:SetWordWrap(false)end
  local function shift(amount)
   local id=row.id
   local items=queue().items
   if id and items[id+amount]then items[id],items[id+amount]=items[id+amount],items[id];paint()end
  end
  row.up=tip(button(row,'Up',31,188,1,function()shift(-1)end),'Move this item up in priority.')
  row.down=tip(button(row,'Down',48,224,1,function()shift(1)end),'Move this item down in priority.')
  tip(button(row,'X',31,277,1,function()if row.id then table.remove(queue().items,row.id);paint()end end),'Remove this item from the queue.')
  rows[i]=row
 end
 return paint
end
local function createEvents(frame)
 local W=E.ConfigWidgets
 local paints={}
 label(frame,'Choose a saved set for each automatic swap.',308,6,9)
 for i,record in ipairs({{'mounted','Mounted'},{'stealth','Stealthed'},{'swimming','Swimming'}})do
  local trigger,caption=unpack(record)
  local y=34+(i-1)*36
  local menu,enable
  local function paint()
   local rule=R.Data().rules[trigger]
   menu.value=rule and rule.set
   menu:SetText(menu.value or 'Select equipment set')
   enable:SetChecked(rule and rule.enabled or false)
  end
  enable=check(frame,caption,6,y+3,103,function(checked)
   local rule=R.Data().rules[trigger]
   if rule then rule.enabled=checked;R.Schedule()else enable:SetChecked(false)end
  end)
  menu=entryMenu(frame,187,129,y,'Select equipment set',function()return names()end,function(name)
   R.Data().rules[trigger]={set=name,enabled=true};R.Schedule();paint()
  end)
  paints[#paints+1]=paint
 end
 local selected,kind,set
 local picker,condition,setPicker,value,enabled,hint,remove
 local kinds={}
 for _,entry in ipairs(R.CustomRuleKinds)do kinds[entry.value]=entry end
 local function ruleLabel(rule)
  return kinds[rule.kind].label..'  '..rule.value..'  ·  '..rule.set
 end
 local function paintDraft()
  local rule=selected and R.Data().customRules[selected]
  picker.value=selected or false
  picker:SetText(rule and ruleLabel(rule)or 'New custom rule')
  condition.value=kind;condition:SetText(kinds[kind].label)
  setPicker.value=set;setPicker:SetText(set or 'Select equipment set')
  hint:SetText(kinds[kind].hint)
  if rule then remove:Enable()else remove:Disable()end
 end
 local function load(index)
  local rule=index and R.Data().customRules[index]
  selected=rule and index or nil
  kind=rule and rule.kind or 'aura'
  set=rule and rule.set
  value:SetText(rule and rule.value or '')
  enabled:SetChecked(not rule or rule.enabled)
  paintDraft()
 end
 label(frame,'Custom conditions',280,6,151)
 picker=entryMenu(frame,310,6,174,'New custom rule',function()
  local options={{value=false,label='New custom rule'}}
  for index,rule in ipairs(R.Data().customRules)do
   options[#options+1]={value=index,label=ruleLabel(rule)}
  end
  return options
 end,load)
 if next(R.Data().legacyScripts)and W.tip then
  W.tip(picker,'Legacy Lua events are saved as text in StormUIGearRackDB.legacyScripts. Use a supported condition to recreate a swap.')
 end
 condition=entryMenu(frame,144,6,204,'Has a buff',function()return R.CustomRuleKinds end,function(choice)
  kind=choice;value:SetText('');paintDraft()
 end)
 setPicker=entryMenu(frame,159,157,204,'Select equipment set',function()return names()end,function(name)
  set=name;paintDraft()
 end)
 value=place(W.editBox(frame,197,22),6,234)
 if value.SetMaxLetters then value:SetMaxLetters(160)end
 enabled=check(frame,'Enabled',219,237,75,function()end)
 hint=label(frame,'',310,6,262);hint:SetHeight(28);hint:SetTextColor(.78,.80,.83)
 button(frame,'Save rule',92,6,304,function()
  local ok,result=R.SetCustomRule(selected,kind,value:GetText(),set,enabled:GetChecked()and true or false)
  if ok then load(result)
  else note(result or 'Choose a condition and an equipment set.')end
 end)
 remove=button(frame,'Delete rule',96,104,304,function()
  if selected then R.DeleteCustomRule(selected);load(false)end
 end)
 load(false)
 return function()
  for _,paint in ipairs(paints)do paint()end
  if selected and not R.Data().customRules[selected]then load(false)end
 end
end
local function createSlots(frame)
 local W=E.ConfigWidgets
 local slot=1
 local shown,positionHint,picker,field,cell,unequip
 local function paint()
  local data=R.Data()
  local canFloat=R.CanFloatSlot(slot)
  local layout=data.floatingSlots[slot]
  shown:SetChecked(layout and layout.shown)
  if canFloat then
   shown:Enable()
   positionHint:SetText('Shift-drag the button to move it.')
  else
   shown:Disable()
   positionHint:SetText('Trinket buttons use Trinket Mode.')
  end
  picker.value=slot;picker:SetText(slotNames[slot])
  cell.slot=slot
  local item=R.GetID(slot)
  cell:Paint(item)
  if item==0 then unequip:Disable()else unequip:Enable()end
 end
 local function selectSlot(value)
  R.CloseFlyout()
  slot=value
  field:SetText(R.Data().slotKeys[slot]or '')
  paint()
 end
 label(frame,'Equipment slot',240,6,10)
 picker=entryMenu(frame,171,6,30,slotNames[slot],function()return slotChoices end,selectSlot)
 cell=itemButton(frame,slot,191,27,function(owner)R.ShowFlyout(owner,slot)end)
 cell.emptyHint='There is no item equipped in this slot.'
 cell.hint='Click to open the swap menu.'
 unequip=tip(button(frame,'Unequip',80,236,30,function()R.Equip({[slot]=0})end),'Move the equipped item in this slot into your bags.')
 shown=check(frame,'Show floating slot button',6,81,282,function(value)R.SetSlotButton(slot,value);paint()end,
  'Put a movable equipment button on screen. Left-click it to use the item or right-click to swap.')
 positionHint=label(frame,'',300,6,106);positionHint:SetTextColor(.78,.80,.83)
 label(frame,'Key to use the equipped item',295,6,146)
 field=place(W.editBox(frame,139,22),6,171)
 if field.SetMaxLetters then field:SetMaxLetters(32)end
 button(frame,'Save key',83,156,175,function()
  local ok,result=R.BindSlot(slot,field:GetText())
  if ok then selectSlot(slot)
  else note(result or 'Enter a key combination.')end
 end)
 button(frame,'Clear',59,246,175,function()
  if R.BindSlot(slot,'')then selectSlot(slot)end
 end)
 label(frame,'Example  ALT-H',300,6,204):SetTextColor(.78,.80,.83)
 selectSlot(slot)
 return paint
end
local function createOptions(frame)
 local setters={}
 local configs={
  {'trinkets','Show equipped trinkets','Display your equipped trinkets on the screen.'},
  {'EnableQueues','Enable automatic item queues','Allow each enabled queue to pick its highest-priority eligible item.'},
  {'EnableEvents','Enable automatic set swaps','Equip a saved set when a configured event or condition matches.'},
  {'CharacterSheetMenus','Show character sheet swap menus','Enable right-click equipment swap menus on the character sheet.'},
  {'EquipToggle','Select a worn set again to revert it','Choose the active set again to restore what you wore before the swap.'},
  {'EquipOnSetPick','Equip sets selected in the editor','Equip a set as soon as you select it in the Sets tab.'},
  {'AllowEmpty','Offer to unequip in swap menus','Show an unequip choice in equipment swap menus.'},
  {'AllowHidden','Allow Alt-click to hide items','Alt-click an item in a swap menu to hide it from that menu.'},
  {'ShowTooltips','Show item tooltips','Show equipment details on hover in Gear Rack.'},
  {'TooltipFollow','Pin flyout tooltips to the cursor','Put swap-menu tooltips beside the cursor instead of at the edge of the menu.'},
 }
 label(frame,'Equipment and swaps',280,6,8)
 label(frame,'Item menus',280,6,168)
 for i,row in ipairs(configs)do
  local key,text,description=unpack(row)
  local y=i<=6 and 30+(i-1)*21 or 190+(i-7)*21
  local checkbox=check(frame,text,6,y,286,function(value)
   if key=='trinkets'then E.Settings('itemrack').trinkets=value;E.GearRack.ApplySettings()
   else E.GearRack.SetOption('native.'..key,value)end
  end,description)
  setters[#setters+1]=function()
   local value
   if key=='trinkets'then value=E.Settings('itemrack').trinkets else value=R.Data().options[key]end
   checkbox:SetChecked(value)
  end
 end
 tip(button(frame,'Arrange trinkets',122,6,284,function()
  local ok,message=E.GearRack.Unlock(not E.GearRack.IsUnlocked())
  if not ok and message then note(message)end
 end),'Open the trinket position controls.')
 tip(button(frame,'Unhide items',122,135,284,function()R.Data().hidden={};R.CloseFlyout()end),'Show all items you previously hid in swap menus.')
 return function()for _,setter in ipairs(setters)do setter()end end
end
local function createComparison(frame)
 local host=E.GearRack
 local fields={
  {'comparisonSet','Reference equipment','Choose a saved set or the gear you currently wear.'},
  {'comparisonRole','Comparison role','Choose which stats to emphasize. Any role shows the changes without an upgrade mark.'},
 }
 local toggle=check(frame,'Compare items in tooltips and bags',6,12,286,function(value)
  host.SetOption('comparisonEnabled',value)
 end,'Show stat changes in item tooltips and mark clear upgrades in bags.')
 local update={}
 for i,field in ipairs(fields)do
  local key,caption,help=unpack(field)
  local y=47+(i-1)*62
  label(frame,caption,286,6,y)
  local picker=entryMenu(frame,285,6,y+20,'',function()return host.ComparisonOptions(key)end,function(value)
   local ok,message=host.SetOption(key,value)
   if not ok and message then note(message)end
   R.RefreshEditor()
  end)
  tip(picker,help)
  update[i]=function()
   local value=host.GetOption(key)
   picker.value=value
   local shown=key=='comparisonSet'and 'Saved set unavailable'or 'Any role'
   for _,entry in ipairs(host.ComparisonOptions(key))do
    if entry.value==value then shown=entry.label;break end
   end
   picker:SetText(shown)
  end
 end
 local hint=label(frame,'Tooltips also show currently worn gear when you choose a saved set.',284,6,179)
 hint:SetHeight(34)
 if hint.SetWordWrap then hint:SetWordWrap(true)end
 return function()
  toggle:SetChecked(host.GetOption('comparisonEnabled'))
  for _,refresh in ipairs(update)do refresh()end
 end
end
local builders={createOptions,createSets,createEvents,createQueues,createSlots,createComparison}
function R.GetEditor()
 if R.editor then return R.editor end
 local editor=CreateFrame('Frame','StormUIGearRackEditor',UIParent)
 editor:SetSize(editorWidth,344)
 editor:Hide()
 editor:HookScript('OnHide',R.CloseFlyout)
 editor:SetScript('OnEvent',function(_,event)
  local view=editor.views[editor.selected]
  if event=='BAG_UPDATE'or event=='PLAYER_EQUIPMENT_CHANGED'then
   if view and view.availability then view.availability()end
   return
  end
  if view and view.waitingForItem then R.RefreshEditor()end
 end)
 editor:HookScript('OnShow',function()
  editor:RegisterEvent('BAG_UPDATE');editor:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
  editor.watchItems=pcall(editor.RegisterEvent,editor,'GET_ITEM_INFO_RECEIVED')
  R.RefreshEditor()
 end)
 editor:HookScript('OnHide',function()
  editor:UnregisterEvent('BAG_UPDATE');editor:UnregisterEvent('PLAYER_EQUIPMENT_CHANGED')
  if editor.watchItems then editor:UnregisterEvent('GET_ITEM_INFO_RECEIVED');editor.watchItems=nil end
 end)
 editor.views={}
 R.editor=editor
 return editor
end
function R.SelectEditorTab(tab)
 local editor=R.GetEditor()
 R.CloseFlyout()
 local selected=builders[tab]and tab or 2
 for _,view in pairs(editor.views)do view:Hide()end
 if not editor.views[selected]then
  local view=CreateFrame('Frame',nil,editor)
  view:SetAllPoints(editor)
  view.paint=builders[selected](view)
  editor.views[selected]=view
 end
 editor.selected=selected
 editor.views[selected]:Show()
 R.RefreshEditor()
end
function R.RefreshEditor()
 local editor=R.editor
 local view=editor and editor.views[editor.selected]
 if view then view.waitingForItem=nil;view.paint()end
end

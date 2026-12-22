-- Storm UI controls for the character sheet and outfit previews.
do
local E=EpochModsStormscion;local C,M,I=E and E.CPA,E and E.FeatureSettings,E and E.Interface
if not C or not M or not I then return end
local N={};I.Character=N
M.Register('interface','characterSheet',function(s)return{durability=M.On(s,'DurabilityStatus'),vanity=M.On(s,'ShowVanityControls'),alternate=M.On(s,'VanityAltLayout')}end)
M.Register('interface','dressup',function(s)return{enabled=M.On(s,'EnhanceDressup'),hideStats=M.On(s,'HideDressupStats')}end)
local function owns()
 if not E.ModuleEnabled('interface')or not M.CanOwnFeature('characterClaimed')then return false end
 return not(IsAddOnLoaded and(IsAddOnLoaded('ElvUI')or IsAddOnLoaded('CharacterStatsTBC')))
end
local function active(group)
 if not owns()then return false end
 if group=='dressup'then return M.Group('interface','dressup').enabled end
 return M.Group('interface','characterSheet')[group]
end
local controls={};N.controls=controls
local driver=CreateFrame('Frame');N.driver=driver
local function checked(value)return value==true or value==1 end
local function refreshOptions()
 local window=E.configWindow
 for _,page in pairs(window and window.pages or{})do
  if page.module=='interface'and page.refresh then page.refresh()end
 end
end
local function SetScript(group,frame,event,fn)
 frame:SetScript(event,function(...)if active(group)then return fn(...)end end)
end
local function HookScript(group,frame,event,fn)
 frame:HookScript(event,function(...)if active(group)then return fn(...)end end)
end
local function GlobalHook(group,name,fn)
 if not hooksecurefunc or type(_G[name])~='function'then return end
 hooksecurefunc(name,function(...)if active(group)then return fn(...)end end)
end
local tooltipOwner
local function hideTooltip(owner)
 if owner~=tooltipOwner then return end
 if GameTooltip and(not GameTooltip.GetOwner or GameTooltip:GetOwner()==owner)then GameTooltip:Hide()end
 tooltipOwner=nil
end
local function showTooltip(owner,title,details)
 if not GameTooltip then return end
 tooltipOwner=owner
 GameTooltip:SetOwner(owner,'ANCHOR_RIGHT')
 GameTooltip:SetText(title)
 if details then details(GameTooltip)end
 GameTooltip:Show()
end
local function buttonTip(group,button,title)
 SetScript(group,button,'OnEnter',function(self)showTooltip(self,title)end)
 button:SetScript('OnLeave',hideTooltip)
 button:SetScript('OnHide',hideTooltip)
end
local function previewButton(key,parent,anchor,x,label,title,width,click)
 local button=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
 controls[key]=button
 button:SetSize(width,22)
 button:SetText(label)
 button:SetPoint('RIGHT',anchor,'LEFT',x,0)
 buttonTip('dressup',button,title)
 SetScript('dressup',button,'OnClick',click)
 return button
end
local durabilitySlots={
 {'HeadSlot','HEAD','Head'},{'ShoulderSlot','SHOULDER','Shoulder'},{'ChestSlot','CHEST','Chest'},
 {'WristSlot','WRIST','Wrist'},{'HandsSlot','HAND','Hands'},{'WaistSlot','WAIST','Waist'},
 {'LegsSlot','LEGS','Legs'},{'FeetSlot','FEET','Feet'},{'MainHandSlot','WEAPONMAINHAND','Main hand'},
 {'SecondaryHandSlot','WEAPONOFFHAND','Off hand'},{'RangedSlot','RANGED','Ranged'},
}
local function scanDurability(details)
 local remaining,capacity=0,0
 for _,slot in ipairs(durabilitySlots)do
  local id=GetInventorySlotInfo(slot[1])
  if id then
   local current,maximum=GetInventoryItemDurability(id)
   if current and maximum and maximum>0 then
    current=math.max(0,math.min(current,maximum))
    remaining,capacity=remaining+current,capacity+maximum
    if details then details(_G['INVTYPE_'..slot[2]]or slot[3],current/maximum)end
   end
  end
 end
 if capacity>0 then return remaining/capacity end
end
local function reportDurability()
 local remaining=scanDurability()
 if remaining then E.Print(('You have %.0f%% durability.'):format(remaining*100))end
end
local function makeDurability()
 local button=CreateFrame('Button',nil,PaperDollFrame)
 button:SetSize(22,22)
 button:SetPoint('BOTTOMRIGHT',CharacterFrame,'BOTTOMRIGHT',-40,81)
 local icon=button:CreateTexture(nil,'ARTWORK')
 icon:SetAllPoints(button)
 -- The first merchant atlas tile includes the repair hammer and its gold rim.
 icon:SetTexture([[Interface\MerchantFrame\UI-Merchant-RepairIcons]])
 icon:SetTexCoord(0,.28125,0,.5625)
 button:SetHighlightTexture([[Interface\Buttons\UI-Common-MouseHilight]])
 SetScript('durability',button,'OnEnter',function(self)
  showTooltip(self,'Durability',function(tip)
   local function addRow(label,ratio)
    tip:AddDoubleLine(label,('%.0f%%'):format(ratio*100),1,1,1,1-ratio/1.4,.25+ratio*.7,.2)
   end
   local total=scanDurability(addRow)
   if total then addRow('Overall',total)else tip:AddLine('No items with durability equipped.')end
  end)
 end)
 button:SetScript('OnLeave',hideTooltip)
 button:SetScript('OnHide',hideTooltip)
 local death=CreateFrame('Frame')
 SetScript('durability',death,'OnEvent',function(self,event)
  if event~='PLAYER_DEAD'then return end
  self:UnregisterEvent('PLAYER_DEAD')
  reportDurability()
  local untilTime=GetTime()+2
  driver:SetScript('OnUpdate',function(timer)
   if GetTime()<untilTime then return end
   timer:SetScript('OnUpdate',nil)
   if active('durability')then death:RegisterEvent('PLAYER_DEAD')end
  end)
 end)
 GlobalHook('durability','AcceptResurrect',reportDurability)
 return {button=button,death=death}
end
local function bindVanity(key,read,write)
 local checkbox=controls[key]
 local function sync()checkbox:SetChecked(checked(read()))end
 SetScript('vanity',checkbox,'OnClick',function(self,button)
  if not button or button=='LeftButton'then write(checked(self:GetChecked()))end
  sync()
 end)
 HookScript('vanity',checkbox,'OnShow',sync)
 GlobalHook('vanity',key,sync)
 sync()
end
local function makeVanity()
 local function checkbox(key)
  local box=CreateFrame('CheckButton',nil,PaperDollFrame,'ChatConfigCheckButtonTemplate')
  controls[key]=box
  box:SetFrameStrata('HIGH')
  box:SetAlpha(.3)
  box.f=box:CreateFontString(nil,'ARTWORK','GameFontHighlight')
  box.f:SetWordWrap(false)
  SetScript('vanity',box,'OnEnter',function(self)self:SetAlpha(1)end)
  box:SetScript('OnLeave',function(self)self:SetAlpha(.3)end)
  box:SetScript('OnHide',function(self)self:SetAlpha(.3)end)
  return box
 end
 local helm,cloak=checkbox('ShowHelm'),checkbox('ShowCloak')
 local function layout()
  local compact=M.Group('interface','characterSheet').alternate
  helm:ClearAllPoints()
  helm:SetPoint('TOPLEFT',PaperDollFrame,'TOPLEFT',compact and 275 or 65,compact and -224 or -246)
  cloak:ClearAllPoints()
  if compact then cloak:SetPoint('TOP',helm,'BOTTOM',0,6)
  else cloak:SetPoint('TOPLEFT',PaperDollFrame,'TOPLEFT',275,-246)end
  local function placeLabel(box,label,onLeft)
   box.f:SetText(label)
   box.f:ClearAllPoints()
   if onLeft then box.f:SetPoint('RIGHT',box,'LEFT',2,0)else box.f:SetPoint('LEFT',box,'RIGHT',0,0)end
   local width=box.f:GetStringWidth()
   box:SetHitRectInsets(onLeft and -width or 0,onLeft and 0 or -width,0,0)
  end
  placeLabel(helm,compact and 'H' or SHOW_HELM or 'Helm',compact)
  placeLabel(cloak,compact and 'C' or SHOW_CLOAK or 'Cloak',true)
 end
 local function toggleLayout(_,mouse)
  if mouse~='RightButton'or not checked(IsShiftKeyDown())then return end
  local settings=M.Group('interface','characterSheet')
  settings.alternate=not settings.alternate
  layout();refreshOptions()
 end
 SetScript('vanity',helm,'OnMouseDown',toggleLayout)
 SetScript('vanity',cloak,'OnMouseDown',toggleLayout)
 bindVanity('ShowHelm',ShowingHelm,ShowHelm)
 bindVanity('ShowCloak',ShowingCloak,ShowCloak)
 return {layout=layout,helm=helm,cloak=cloak}
end
local function makeDress()
 local clear=previewButton('DressUpNudeBtn',DressUpFrame,DressUpFrameResetButton,-2,'N','Clear the preview outfit',26,function()DressUpModel:Undress()end)
 local player=previewButton('DressUpShowMeBtn',DressUpFrame,clear,-2,'M','Preview your character',26,function()DressUpModel:SetUnit('player')end)
 previewButton('DressUpTargetBtn',DressUpFrame,player,-2,'T','Preview the targeted player',26,function()
  if checked(UnitIsPlayer('target'))then DressUpModel:SetUnit('target')end
 end)
 HookScript('dressup',DressUpFrameResetButton,'OnClick',function()DressUpModel:SetUnit('player')end)
end
local function makeSide()
 local model,reset=SideDressUpModel,SideDressUpModelResetButton
 local clear=previewButton('DressUpSideNudeBtn',reset,reset,-2,'Clear','Clear the preview outfit',48,function()model:Undress()end)
 if type(model.UndressSlot)=='function'then
  previewButton('DressUpSideBtn',reset,clear,-2,'Tabard','Remove the preview tabard',52,function()
   local slot=GetInventorySlotInfo and GetInventorySlotInfo('TabardSlot')
   model:UndressSlot(slot or 19)
  end)
 end
end
local syncVanity
local function extended()
 return I.ExtendedStats and I.ExtendedStats.Enabled()
end
local function hideSmallStats()
 return extended() and C.Get('interface','characterSheet.extendedStatsOpen',false)==true
  or active('dressup')and M.Group('interface','dressup').hideStats
end
local function makeStats()
 local button=CreateFrame('Button',nil,PaperDollFrame,'UIPanelButtonTemplate')
 button:SetPoint('TOPLEFT',PaperDollFrame,'TOPLEFT',64,-47)
 button:SetSize(45,21)
 button:SetText('Stats')
 button:SetScript('OnEnter',function(self)showTooltip(self,extended()and 'Toggle extended stats' or 'Toggle character stats')end)
 button:SetScript('OnLeave',hideTooltip);button:SetScript('OnHide',hideTooltip)
 local function apply()
  local hide=hideSmallStats()
  if hide then
   CharacterResistanceFrame:Hide();CharacterAttributesFrame:Hide()
  else
   CharacterResistanceFrame:Show();CharacterAttributesFrame:Show()
  end
  CharacterModelFrame:ClearAllPoints()
  CharacterModelFrame:SetPoint('TOPLEFT',PaperDollFrame,'TOPLEFT',66,-76)
  CharacterModelFrame:SetPoint('BOTTOMRIGHT',PaperDollFrame,'BOTTOMRIGHT',-86,hide and 134 or 243)
  syncVanity()
 end
 local function toggle()
  if extended()then return I.ExtendedStats.Toggle()end
  if not active('dressup')then return end
  local settings=M.Group('interface','dressup')
  settings.hideStats=not settings.hideStats
  apply();refreshOptions()
 end
 CharacterModelFrame:HookScript('OnMouseDown',function(_,mouse)if mouse=='MiddleButton'then toggle()end end)
 button:SetScript('OnClick',toggle)
 return {apply=apply,button=button}
end
local original,model
local function captureDress()
 original={resetText=DressUpFrameResetButton:GetText(),resetWidth=DressUpFrameResetButton:GetWidth()}
end
function N.SyncStats()
 if not (CharacterModelFrame and CharacterAttributesFrame and CharacterResistanceFrame and PaperDollFrame)then return end
 if original or extended()then
  if not model then
   local f=CharacterModelFrame
   model={width=f:GetWidth(),height=f:GetHeight(),points={},resistance=CharacterResistanceFrame:IsShown(),attributes=CharacterAttributesFrame:IsShown()}
   for i=1,f:GetNumPoints()do model.points[i]={f:GetPoint(i)}end
  end
  if not N.stats then N.stats=makeStats()end
  N.stats.button:Show();N.stats.apply()
  return
 end
 if not model then return end
 N.stats.button:Hide()
 local original=model;model=nil
 CharacterModelFrame:ClearAllPoints();CharacterModelFrame:SetSize(original.width,original.height)
 for _,p in ipairs(original.points)do CharacterModelFrame:SetPoint(unpack(p,1,5))end
 if checked(original.resistance)then CharacterResistanceFrame:Show()else CharacterResistanceFrame:Hide()end
 if checked(original.attributes)then CharacterAttributesFrame:Show()else CharacterAttributesFrame:Hide()end
 syncVanity()
end
local function restoreDress()
 if not original then return end
 DressUpFrameResetButton:SetText(original.resetText);DressUpFrameResetButton:SetWidth(original.resetWidth)
 original=nil
end
syncVanity=function()
 if not N.vanity then return end
 local shown=active('vanity')and not hideSmallStats()
 for _,key in ipairs({'ShowHelm','ShowCloak'})do
  local cb=controls[key];if shown then cb:Show()else cb:Hide()end
  if key=='ShowHelm'then cb:SetChecked(checked(ShowingHelm()))else cb:SetChecked(checked(ShowingCloak()))end
 end
end
local function mainReady()return PaperDollFrame and CharacterFrame end
local function dressReady()
 return mainReady()and CharacterModelFrame and CharacterAttributesFrame and CharacterResistanceFrame
  and DressUpFrame and DressUpFrameResetButton and DressUpModel and DressUpModel.Undress and DressUpModel.SetUnit
end
local dressNames={'DressUpNudeBtn','DressUpShowMeBtn','DressUpTargetBtn','DressUpSideBtn','DressUpSideNudeBtn'}
function N.ApplySettings()
 if InCombatLockdown()then C.RequestApply('interface');return end
 if M.CanOwn()then M.Initialize('interface')end
 local waiting=false
 if active('durability')and mainReady()and GetInventorySlotInfo and GetInventoryItemDurability then
  if not N.durability then N.durability=makeDurability()end
  N.durability.button:Show()
  if not N.deathActive then N.durability.death:RegisterEvent('PLAYER_DEAD');N.deathActive=true end
 else
  if active('durability')and not mainReady()then waiting=true end
  driver:SetScript('OnUpdate',nil);N.deathActive=false
  if N.durability then N.durability.button:Hide();N.durability.death:UnregisterEvent('PLAYER_DEAD')end
 end
 if active('vanity')and mainReady()and ShowingHelm and ShowingCloak and ShowHelm and ShowCloak then
  if not N.vanity then
   N.vanity=makeVanity()
  end
  N.vanity.layout()
 else
  if active('vanity')and not mainReady()then waiting=true end
 end
 if active('dressup')and dressReady()then
  if not original then
   captureDress()
   if not N.dressCreated then makeDress();N.dressCreated=true end
   DressUpFrameResetButton:SetText('R')
   DressUpFrameResetButton:SetWidth(26)
  end
  if not N.sideCreated then
   if SideDressUpModel and SideDressUpModelResetButton and SideDressUpModel.Undress then
    makeSide();N.sideCreated=true;N.tabardSupported=type(SideDressUpModel.UndressSlot)=='function'
   elseif not(IsAddOnLoaded and IsAddOnLoaded('Blizzard_AuctionUI'))and(not SideDressUpModel or not SideDressUpModelResetButton)then waiting=true end
  end
 else
  if active('dressup')then waiting=true end
  restoreDress()
 end
 N.SyncStats()
 local showDress=active('dressup')and original~=nil
 for _,name in ipairs(dressNames)do local button=controls[name];if button then if showDress then button:Show()else button:Hide()end end end
 syncVanity()
 if waiting then driver:RegisterEvent('ADDON_LOADED')else driver:UnregisterEvent('ADDON_LOADED')end
end
local base=I.ApplySettings
I.ApplySettings=function(...)base(...);N.ApplySettings()end
function I.ResetCharacterSheet()return M.Reset('interface','characterSheet')end
function I.ResetDressingRoom()return M.Reset('interface','dressup')end
local schema=C.schemas.interface
schema.sections[#schema.sections+1]={id='characterSheet',title='Character sheet',fields={
 {key='characterSheet.durability',type='toggle',label='Durability details',tooltip='Shows durability details on the character sheet and a summary after death or resurrection.'},
 {key='characterSheet.vanity',type='toggle',label='Helm and cloak controls'},
 {key='characterSheet.alternate',type='toggle',label='Compact helm/cloak layout',tooltip='Uses compact helm and cloak controls. Shift-right-click either checkbox to switch layouts.'},
 {type='action',label='Reset character defaults',method='ResetCharacterSheet'},
}}
schema.sections[#schema.sections+1]={id='dressup',title='Dressing room and model',fields={
 {key='dressup.enabled',type='toggle',label='Dressing room controls',tooltip='Adds controls to clear the outfit, preview your character or target, reset the model and show character stats.'},
 {key='dressup.hideStats',type='toggle',label='Hide character stats',tooltip='Use the stats button or middle-click the model to switch this in the dressing room.'},
 {type='action',label='Reset dressing defaults',method='ResetDressingRoom'},
}}
I.CharacterReady=true
driver:RegisterEvent('PLAYER_LOGIN');driver:SetScript('OnEvent',function(_,event,name)if event=='PLAYER_LOGIN'or(event=='ADDON_LOADED'and(name=='Blizzard_AuctionUI'or name=='Blizzard_CharacterUI'))then N.ApplySettings()end end)
end

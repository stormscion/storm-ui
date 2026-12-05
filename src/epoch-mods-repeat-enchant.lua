do
local E=EpochModsStormscion
local I=E and E.Interface
if not I then return end

local R={}
I.RepeatEnchant=R
local slots={'HeadSlot','ShoulderSlot','BackSlot','ChestSlot','WristSlot','HandsSlot','WaistSlot','LegsSlot','FeetSlot',
 'Finger0Slot','Finger1Slot','MainHandSlot','SecondaryHandSlot','RangedSlot'}
local panel,picker,repeatButton,chooseButton,status,pin,work
local activeEvents={'TRADE_SKILL_UPDATE','TRADE_SKILL_CLOSE','PLAYER_EQUIPMENT_CHANGED','CURRENT_SPELL_CAST_CHANGED',
 'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED'}

local function enabled()
 return E.ModuleEnabled('interface') and E.Settings('interface').repeatEnchant==true
end

local function enchanting()
 local name=GetSpellInfo and GetSpellInfo(7411)
 return name and GetTradeSkillLine and GetTradeSkillLine()==name and not (IsTradeSkillLinked and IsTradeSkillLinked())
end

local function recipe()
 local frame=TradeSkillFrame
 if not frame or not frame:IsShown() or not enchanting() then return end
 local index=frame.selectedSkill
 if type(index)~='number' or index<1 or not GetTradeSkillInfo or not GetTradeSkillRecipeLink or not GetTradeSkillItemLink then return end
 local name,kind,available=GetTradeSkillInfo(index)
 if not name or not kind or kind=='header' or kind=='subheader' then return end
 local output=GetTradeSkillItemLink(index)
 if output and output:find('|Hitem:',1,true) then return end
 local link=GetTradeSkillRecipeLink(index)
 local key=link and (link:match('|Henchant:(%d+)|h') or link:match('|Hspell:(%d+)|h'))
 if key then return key,index,available end
end

local function target(slot)
 if not slot then return end
 local link=GetInventoryItemLink and GetInventoryItemLink('player',slot)
 local item=link and link:match('|H(item:[^|]+)|h')
 local id,enchant,rest
 if item then id,enchant,rest=item:match('^(item:%d+):(%d+):(.*)$') end
 if id then return id..':'..rest,link,enchant end
end

local function confirmation()
 return StaticPopup_Visible and (StaticPopup_Visible('REPLACE_ENCHANT') or StaticPopup_Visible('BIND_ENCHANT') or
  StaticPopup_Visible('TRADE_REPLACE_ENCHANT'))
end

local function busy()
 return (InCombatLockdown and InCombatLockdown()) or (SpellIsTargeting and SpellIsTargeting()) or
  (SpellCanTargetItem and SpellCanTargetItem()) or (GetCursorInfo and GetCursorInfo()) or confirmation()
end

local function canCreate(available)
 local state=TradeSkillCreateButton and TradeSkillCreateButton:IsEnabled()
 return type(available)=='number' and available>0 and (not TradeSkillCreateButton or state==true or state==1)
end

local function setStatus(value)
 if (status:GetText() or '')~=value then status:SetText(value) end
end

local function refresh()
 if not panel then return end
 if not enabled() or not TradeSkillFrame:IsShown() or not enchanting() then
  pin,work=nil,nil
  panel:Hide()
  return
 end
 local key,_,available=recipe()
 local identity,link
 if pin then identity,link=target(pin.slot) end
 if pin and (key~=pin.recipe or identity~=pin.identity) then pin=nil end
 panel:Show()
 local blocked=busy()
 if key and not blocked then chooseButton:Enable() else chooseButton:Disable() end
 if pin and not blocked and canCreate(available) then
  repeatButton:Enable()
 else
  repeatButton:Disable()
 end
 if confirmation() then setStatus('Confirm the enchant in the game dialog.')
 elseif pin then setStatus(link or '')
 elseif key then setStatus('Choose an equipped item to enchant.')
 else setStatus('Select an enchant recipe.') end
end

local function pinSlot(_,slot,wantedRecipe)
 if not enabled() or busy() then return end
 local key=recipe()
 local identity=target(slot)
 if key and key==wantedRecipe and identity then pin={slot=slot,recipe=key,identity=identity} end
 refresh()
end

local function choices()
 local key=recipe()
 if not key then return end
 for _,token in ipairs(slots) do
  local slot=GetInventorySlotInfo(token)
  local identity,link=target(slot)
  if identity then
   local info=UIDropDownMenu_CreateInfo()
   info.text,info.arg1,info.arg2,info.func,info.notCheckable=link,slot,key,pinSlot,true
   UIDropDownMenu_AddButton(info)
  end
 end
end

local function applyOnce()
 if not enabled() or not pin or work or busy() then return end
 local key,index,available=recipe()
 local identity,_,previous=target(pin.slot)
 if key~=pin.recipe or identity~=pin.identity or not canCreate(available) or not DoTradeSkill or
    not SpellCanTargetItem or not UseInventoryItem then
  refresh()
  return
 end
 local selection=pin
 -- Both calls are in this button's hardware click. A target acquired later stays with the native cursor.
 work={selection=selection,enchant=previous}
 DoTradeSkill(index,1)
 if SpellCanTargetItem() and pin==selection and recipe()==key and target(selection.slot)==selection.identity then
  UseInventoryItem(selection.slot)
 end
 work=nil
 refresh()
end

local function create(frame)
 panel=CreateFrame('Frame',nil,frame)
 R.panel=panel
 panel:SetSize(274,48)
 panel:SetClampedToScreen(true)
 panel:SetPoint('TOPRIGHT',frame,'BOTTOMRIGHT',-10,3)
 panel:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',edgeFile='Interface\\DialogFrame\\UI-DialogBox-Border',
  tile=true,tileSize=32,edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 picker=CreateFrame('Frame','StormUIRepeatEnchantPicker',panel,'UIDropDownMenuTemplate')
 picker:Hide()
 UIDropDownMenu_Initialize(picker,choices,'MENU')
 chooseButton=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
 chooseButton:SetSize(119,22);chooseButton:SetPoint('TOPLEFT',8,-5);chooseButton:SetText('Choose item')
 chooseButton:SetScript('OnClick',function() if enabled() and recipe() and not busy() then ToggleDropDownMenu(1,nil,picker,chooseButton,0,0) end end)
 repeatButton=CreateFrame('Button','StormUIRepeatEnchantButton',panel,'UIPanelButtonTemplate')
 repeatButton:SetSize(128,22);repeatButton:SetPoint('TOPRIGHT',-8,-5);repeatButton:SetText('Apply enchant')
 repeatButton:SetScript('OnClick',applyOnce)
 status=panel:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall')
 status:SetPoint('TOPLEFT',chooseButton,'BOTTOMLEFT',3,-1);status:SetPoint('RIGHT',panel,'RIGHT',-9,0)
 status:SetHeight(15);status:SetJustifyH('LEFT');status:SetWordWrap(false)
 frame:HookScript('OnShow',refresh)
 frame:HookScript('OnHide',function()pin,work=nil,nil;panel:Hide()end)
 if hooksecurefunc and TradeSkillFrame_SetSelection then hooksecurefunc('TradeSkillFrame_SetSelection',refresh) end
end

local driver=CreateFrame('Frame')
R.driver=driver
function R.ApplySettings()
 if not enabled() then
  driver:UnregisterEvent('ADDON_LOADED')
  for _,event in ipairs(activeEvents) do driver:UnregisterEvent(event) end
  pin,work=nil,nil
  if panel then panel:Hide() end
  return
 end
 if not (TradeSkillFrame and GetInventorySlotInfo and UIDropDownMenu_Initialize and UIDropDownMenu_CreateInfo and
    UIDropDownMenu_AddButton and ToggleDropDownMenu) then
  driver:RegisterEvent('ADDON_LOADED')
  return
 end
 if InCombatLockdown and InCombatLockdown() then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
 driver:UnregisterEvent('ADDON_LOADED')
 if not panel then create(TradeSkillFrame) end
 for _,event in ipairs(activeEvents) do driver:RegisterEvent(event) end
 refresh()
end

driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,arg1)
 if event=='PLAYER_LOGIN' then driver:UnregisterEvent(event);R.ApplySettings();return end
 if event=='ADDON_LOADED' then if arg1=='Blizzard_TradeSkillUI' then R.ApplySettings() end;return end
 if event=='PLAYER_REGEN_ENABLED' and not panel then R.ApplySettings();return end
 if event=='TRADE_SKILL_CLOSE' then
  pin,work=nil,nil
  if panel then panel:Hide() end
  return
 end
 if event=='PLAYER_EQUIPMENT_CHANGED' and pin and arg1==pin.slot then
  local identity,_,enchant=target(pin.slot)
  if not work or work.selection~=pin or identity~=pin.identity or enchant==work.enchant then pin=nil end
 end
 refresh()
end)

local base=I.ApplySettings
I.ApplySettings=function(...)
 if base then base(...) end
 R.ApplySettings()
end
end

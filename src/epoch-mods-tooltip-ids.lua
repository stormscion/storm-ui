-- Native 3.3.5 tooltip ID display.
do
local E=EpochModsStormscion
local C=E.CPA
-- Identify a tooltip build independently of its reused native frame and owner.
local generations=setmetatable({},{__mode='k'})
local function generation(tooltip)
 local state=generations[tooltip]
 if not state then
  state={version=0}
  generations[tooltip]=state
  if tooltip.HookScript then
   local function clear()
    state.version=state.version+1
   end
   tooltip:HookScript('OnTooltipCleared',clear)
   tooltip:HookScript('OnHide',clear)
  end
 end
 return state
end
function E.TooltipGeneration(tooltip)return generation(tooltip).version end
local schema=C.schemas.interface
if not schema then return end
local function wantsModifier()
 local key=C.Get('interface','tooltipIds.modifier',1)
 if key==2 then return IsControlKeyDown and IsControlKeyDown() end
 if key==3 then return IsShiftKeyDown and IsShiftKeyDown() end
 return IsAltKeyDown and IsAltKeyDown()
end
function E.ShowTooltipIDs()
 if not E.ModuleEnabled('tooltips')then return true end
 local mode=C.Get('interface','tooltipIds.mode',3)
 if mode==1 then return false end
 return mode==2 or not not wantsModifier()
end
local function visible()return E.ModuleEnabled('tooltips')and E.ShowTooltipIDs()end
local labels={spell='SpellID',trade='SpellID',enchant='EnchantID',item='ItemID',macro='MacroID',
 achievement='AchievementID',equipmentset='EquipmentSetID'}
local function line(tooltip,label,id)
 if not label or not id or id==''or id==0 or id=='0'then return end
 local name=tooltip:GetName()
 if name then
  for i=1,tooltip:NumLines()do
   local region=_G[name..'TextLeft'..i]
   local value=region and region:GetText()
   if value and value:find(label..':',1,true)then return end
  end
 end
 tooltip:AddDoubleLine(label..':',tostring(id),1,.82,0,1,1,1)
 return true
end
local function linkIDs(tooltip,link)
 if not visible()or type(link)~='string'then return end
 local kind,id=link:match('^(%a+):(%d+)')
 if not kind then kind,id=link:match('|H(%a+):(%d+)')end
 line(tooltip,labels[kind],id)
end
local function itemIDs(tooltip)
 if not visible()then return end
 local _,link=tooltip:GetItem()
 if not link then return end
 local id,enchant=link:match('item:(%d+):(%-?%d*)')
 line(tooltip,labels.item,id)
 line(tooltip,labels.enchant,enchant)
 if not(GetItemGem and id)then return end
 local gems={}
 for i=1,4 do
  local _,gem=GetItemGem(link,i)
  local gemID=gem and gem:match('item:(%d+)')
  if gemID then gems[#gems+1]=gemID end
 end
 if #gems>0 then line(tooltip,'GemID',table.concat(gems,', '))end
end
local function hookMethod(frame,method,callback)
 if frame and frame[method]and hooksecurefunc then hooksecurefunc(frame,method,callback)end
end
local function install()
 if not(GameTooltip and GameTooltip.HookScript)or (IsAddOnLoaded and IsAddOnLoaded('AnyIDTooltip'))then return end
 for _,name in ipairs({'GameTooltip','ItemRefTooltip','ShoppingTooltip1','ShoppingTooltip2','ItemRefShoppingTooltip1','ItemRefShoppingTooltip2'})do
  local frame=_G[name]
  if frame and frame.HookScript then frame:HookScript('OnTooltipSetItem',itemIDs)end
  hookMethod(frame,'SetHyperlink',linkIDs)
 end
 hookMethod(GameTooltip,'SetAction',function(tooltip,slot)
  if not visible()then return end
  local kind,id=GetActionInfo(slot)
  -- SetAction may already have sized the tooltip before this post-hook runs.
  if line(tooltip,labels[kind],id)and tooltip:IsShown()then tooltip:Show()end
 end)
 for method,query in pairs({SetUnitBuff=UnitBuff,SetUnitDebuff=UnitDebuff,SetUnitAura=UnitAura})do
  local aura=query
  hookMethod(GameTooltip,method,function(tooltip,...)
   if visible()then line(tooltip,labels.spell,select(11,aura(...)))end
  end)
 end
 if ItemRefTooltip and hooksecurefunc and SetItemRef then
  hooksecurefunc('SetItemRef',function(link)linkIDs(ItemRefTooltip,link)end)
 end
 GameTooltip:HookScript('OnTooltipSetSpell',function(tooltip)
  if not visible()then return end
  local _,second,third=tooltip:GetSpell()
  line(tooltip,labels.spell,type(third)=='number'and third or type(second)=='number'and second)
 end)
 GameTooltip:HookScript('OnTooltipSetUnit',function(tooltip)
  if not visible()then return end
  local _,unit=tooltip:GetUnit()
  local guid=unit and UnitGUID(unit)
  if guid and (guid:find('^0xF13')or guid:find('^0xF15'))then
   line(tooltip,'NPC ID',tonumber(guid:sub(7,12),16))
  end
 end)
end
if GameTooltip and GameTooltip.HookScript then
 local driver=CreateFrame('Frame')
 driver:RegisterEvent('PLAYER_LOGIN')
 driver:SetScript('OnEvent',function(self)
  self:UnregisterEvent('PLAYER_LOGIN');install()
 end)
end
schema.sections[#schema.sections+1]={id='tooltipIds',title='Tooltip IDs',fields={
 {key='tooltipIds.mode',type='select',label='Show IDs',default=3,options={'Off','Always','With modifier'},
  tooltip='Displays IDs for spells, items, macros and supported records.'},
 {key='tooltipIds.modifier',type='select',label='Tooltip ID modifier',default=1,options={'Alt','Ctrl','Shift'},
  visible=function()return C.Get('interface','tooltipIds.mode',3)==3 end,tooltip='Hold this key when opening a tooltip to see its IDs.'},
}}
end

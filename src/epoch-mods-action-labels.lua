-- Storm UI's action-button labels and routine error filter.
do
local E=EpochModsStormscion;local M,I=E and E.FeatureSettings,E and E.Interface
if not M or not I then return end
local C=E.CPA;local A={};I.ActionsErrors=A
M.Register('interface','actionLabels',function(s)return{hotkeys=M.On(s,'HideKeybindText'),macros=M.On(s,'HideMacroText')}end)
M.Register('interface','errorFilter',function(s)return{enabled=M.On(s,'HideErrorMessages')}end)
local function owns(module)return E.ModuleEnabled(module)and M.CanOwnFeature('actionsErrorsClaimed')end
local function active(key)return owns('interface')and M.Group('interface',key).enabled end
local hotkeyAlpha=setmetatable({},{__mode='k'});local macroAlpha=setmetatable({},{__mode='k'})
local function hide(saved,font)
 if not font then return end
 if saved[font]==nil then saved[font]=font:GetAlpha()end
 if font:GetAlpha()~=0 then font:SetAlpha(0)end
end
local function restore(saved)
 for font,alpha in pairs(saved)do if font:GetAlpha()==0 then font:SetAlpha(alpha)end;saved[font]=nil end
end
local actionBars={
 'ActionButton','BonusActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton',
 'MultiBarLeftButton','MultiBarRightButton','StormUIProwlButton',
}
local function hideLabels(saved,suffix)
 for _,prefix in ipairs(actionBars)do
  for index=1,12 do hide(saved,_G[prefix..index..suffix])end
 end
end
local fitted=setmetatable({},{__mode='k'})
local function resetFit(label)
 local previous=fitted[label]
 if not previous then return end
 if previous.compact and label:GetText()==previous.compact then label:SetText(previous.text)end
 local font,size,flags=label:GetFont()
 if font==previous.font and size==previous.used then label:SetFont(font,previous.size,flags)end
 fitted[label]=nil
end
function I.CompactHotkey(text)
 local compact=text:gsub('SHIFT%-','s-'):gsub('ALT%-','a-'):gsub('CTRL%-','c-')
  :gsub('([sacSAC])%-','%1')
  :gsub('Num Pad ','N'):gsub('Mouse Button ','M'):gsub('Mouse Wheel Up','WU'):gsub('Mouse Wheel Down','WD')
  :gsub('MWheelUp','WU'):gsub('MWheelDown','WD'):gsub('MOUSEWHEELUP','WU'):gsub('MOUSEWHEELDOWN','WD')
  :gsub('SPACEBAR','Sp'):gsub('Spacebar','Sp'):gsub('Space','Sp'):gsub('BUTTON(%d+)','M%1')
 return compact
end
function A.FitHotkey(button)
 local name=button and button:GetName()
 local label=name and _G[name..'HotKey']
 if not label or not label.GetFont or not E.FitUnitName then return end
 resetFit(label)
 if not owns('actionBars')then return end
 local text=label:GetText()
 if not text or text==''or text==RANGE_INDICATOR then return end
 local width=math.min(label:GetWidth(),button:GetWidth())-2
 local font,size,flags=label:GetFont()
 if not font or not size or width<8 or E.FitUnitName(label,text,width)==text then return end
 -- Preserve the actual key. Compact modifiers first, then shrink only long bindings.
 local compact=I.CompactHotkey(text)
 local used=size
 while used>8 and E.FitUnitName(label,compact,width)~=compact do
  used=used-1;label:SetFont(font,used,flags)
 end
 if E.FitUnitName(label,compact,width)~=compact then
  local suffix=compact:match('%d+$')or ''
  local short=E.FitUnitName(label,compact,width)
  if #suffix>0 and #short>#suffix and not short:find('[\128-\255]')then short=short:sub(1,-1-#suffix)..suffix end
  compact=short
 end
 fitted[label]={text=text,compact=compact,font=font,size=size,used=used}
 label:SetText(compact)
end
local function labels()
 local enabled=owns('actionBars')
 local s=enabled and M.Group('interface','actionLabels')
 if enabled and s.hotkeys then hideLabels(hotkeyAlpha,'HotKey')else restore(hotkeyAlpha)end
 if enabled and s.macros then hideLabels(macroAlpha,'Name')else restore(macroAlpha)end
 if enabled and not s.hotkeys then
  for _,prefix in ipairs(actionBars)do
   for index=1,12 do
    local button=_G[prefix..index]
    if button then A.FitHotkey(button)end
   end
  end
 else for label in pairs(fitted)do resetFit(label)end end
end
A.RefreshLabels=labels
if hooksecurefunc and ActionButton_UpdateHotkeys then
 hooksecurefunc('ActionButton_UpdateHotkeys',function(button)
  local name=button and button.GetName and button:GetName()
  if name and owns('actionBars')and not M.Group('interface','actionLabels').hotkeys then
   A.FitHotkey(button)
  elseif name and (button.stormProwlIndex or name:match('^BonusActionButton%d+$'))and owns('actionBars')and M.Group('interface','actionLabels').hotkeys then
   hide(hotkeyAlpha,_G[name..'HotKey'])
  end
 end)
end
local errorEntry={generation=0}
local criticalErrors={
 'ERR_INV_FULL','ERR_QUEST_LOG_FULL','ERR_RAID_GROUP_ONLY','ERR_PET_SPELL_DEAD',
 'ERR_PLAYER_DEAD','ERR_FEIGN_DEATH_RESISTED','SPELL_FAILED_TARGET_NO_POCKETS','ERR_ALREADY_PICKPOCKETED',
 'ERR_NOT_ENOUGH_MONEY','ERR_VENDOR_NOT_INTERESTED','ERR_VENDOR_DOESNT_BUY',
}
local restrictions={'Requires','mount','gold','money','afford','shapeshift','disarm'}
local function shouldShow(event,message)
 if event~='UI_ERROR_MESSAGE' or type(message)~='string' then return true end
 for _,key in ipairs(criticalErrors)do
  if message==_G[key]then return true end
 end
 for _,word in ipairs(restrictions)do
  if message:find(word,1,true)then return true end
 end
 return false
end
local function errors()
 local frame=UIErrorsFrame;if not frame then return end
 local enabled=active('errorFilter');local current=frame:GetScript('OnEvent')
 if errorEntry.owned then
  if enabled and current==errorEntry.owned then return end
  errorEntry.generation=errorEntry.generation+1
  if current==errorEntry.owned then frame:SetScript('OnEvent',errorEntry.base)else errorEntry.base=current end
  errorEntry.owned=nil
 end
 if enabled then
  local base=frame:GetScript('OnEvent');errorEntry.base=base
  errorEntry.generation=errorEntry.generation+1;local token=errorEntry.generation
  errorEntry.owned=function(self,event,err,...)
   if base and (token~=errorEntry.generation or not active('errorFilter') or shouldShow(event,err))then
    return base(self,event,err,...)
   end
  end
  frame:SetScript('OnEvent',errorEntry.owned)
 end
end
local driver=CreateFrame('Frame');A.driver=driver
local labelEvents={'UPDATE_BINDINGS','PLAYER_ENTERING_WORLD','ADDON_LOADED','UPDATE_BONUS_ACTIONBAR','UPDATE_SHAPESHIFT_FORM','UPDATE_SHAPESHIFT_FORMS'}
local function events(enabled)
 for _,event in ipairs(labelEvents)do if enabled then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
end
local function applyLabels()
 labels()
 local settings=owns('actionBars')and M.Group('interface','actionLabels')
 events(settings and(settings.hotkeys or settings.macros))
end
function A.ApplySettings()applyLabels();errors()end
local base=I.ApplySettings
I.RegisterSurfaceApply('actionBars',applyLabels)
I.ApplySettings=function(...)base(...);errors()end
function I.ResetActionLabels()return M.Reset('interface','actionLabels')end
local schema=C.schemas.interface
schema.sections[#schema.sections+1]={id='actionLabels',title='Action-button labels',fields={
 {key='actionLabels.hotkeys',type='toggle',label='Hide hotkey labels',tooltip='Hides keybinding labels on the main and four extra action bars. The keybindings still work.'},
 {key='actionLabels.macros',type='toggle',label='Hide macro labels',tooltip='Hide native action-button macro names. Macro contents and assignments are unchanged.'},
 {type='action',label='Reset action labels',method='ResetActionLabels'},
}}
schema.sections[#schema.sections+1]={id='errorFilter',title='Error-message filter',fields={
 {key='errorFilter.enabled',type='toggle',label='Hide routine error messages',tooltip='Hides routine red errors. Important errors, such as full bags or insufficient money, and system notices still appear.'},
}}
I.ActionsErrorsReady=true
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN'then A.ApplySettings()
 elseif M.CanOwn()then labels()end
end)
end

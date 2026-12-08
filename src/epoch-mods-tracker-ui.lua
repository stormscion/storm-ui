-- Compact contextual editor for one tracker entry. Previews never emit emotes.
do
local E=EpochModsStormscion;local T=E.PlayerAuras and E.PlayerAuras.Trackers;local W=E.ConfigWidgets
if not T or not W then return end
local window
local function list()return T.List.GetItems(window.group)end
local function index()
 for i,item in ipairs(list())do if item.id==window.id then return i,item end end
end
local function set(key,value)
 local i=index();if not i then window:Hide();return end
 local ok,message=T.List.SetAction(window.group,i,key,value)
 if ok==false and message then E.Print(message)end
 window.refresh();local f=E.configWindow;if f and f.pages[f.selectedTab].refresh then f.pages[f.selectedTab].refresh()end
end
local function build()
 local f=CreateFrame('Frame','StormUITrackerEntry',UIParent);window=f;T.entryWindow=f
 f:SetSize(420,306);f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
 f.uiPopupBounds=true
 f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',function(self)self:StartMoving()end);f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 E.CPA.SetPanelAppearance(f,'window')
 f.title=W.text(f,'Buff entry',14,-14,13,360)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-3,-3);close:SetScript('OnClick',function()f:Hide()end)
 f:SetScript('OnHide',function(self)
  self.threshold:ClearFocus();self:StopMovingOrSizing();E.HideChoiceMenu();E.HideConfigTooltip(self)
 end)
 f.enabled=W.checkbox(f,'Enable entry',-46,false,function(value)set('enabled',value)end,true)
 f.showIcon=W.checkbox(f,'Show tracker icon',-77,false,function(value)set('showIcon',value)end,true)
 f.choices={}
 local function choice(key,label,y,options,isSound)
  local caption=W.text(f,label,14,y,10,140)
  local button=W.dropdown(f,'',isSound and 186 or 240,function(self)
   local _,item=index();if not item then f:Hide();return end
   E.ResourceChoiceMenu(self,options,item[key],function(value)set(key,value)end)
  end);button:SetPoint('TOPLEFT',f,'TOPLEFT',164,y+4)
  local play
  if isSound then
   play=W.button(f,'Play',48,function()
    local _,item=index();if item then T.PlaySound(item[key])end
   end)
   play:SetPoint('LEFT',button,'RIGHT',6,0)
   W.tip(play,'Play the selected '..label:lower()..'.')
  end
  f.choices[key]={button=button,options=options,caption=caption,play=play}
 end
 local sounds,emotes=E.AlertEffects.SoundChoices,E.AlertEffects.EmoteOptions
 choice('startSound','Start sound',-119,sounds,true);choice('endSound','End sound',-151,sounds,true)
 choice('startEmote','Start emote',-183,emotes);choice('endEmote','End emote',-215,emotes)
 f.castOnly=W.checkbox(f,'Start actions on own successful cast',-245,false,function(value)set('castOnly',value)end,true);f.castOnly.label:SetWidth(365)
 f.thresholdLabel=W.text(f,'Target health below (%)',14,-248,10,144)
 f.threshold=W.editBox(f,66,24);f.threshold:SetPoint('TOPLEFT',f,'TOPLEFT',164,-245)
 f.threshold:SetScript('OnEnterPressed',function(box)set('threshold',tonumber(box:GetText()));box:ClearFocus()end)
 f.threshold:SetScript('OnEscapePressed',function(box)f.refresh();box:ClearFocus()end)
 W.tip(f.threshold,'Set the target health percentage that shows this learned spell.')
 local hint=W.text(f,'Set effect and tint in the spell list. Emotes play on real events.',14,-278,9,390)
 f.refresh=function()
  local _,item=index();if not item then f:Hide();return end
  f.title:SetText(T.List.ItemName(item));f.enabled:SetChecked(item.enabled~=false);f.showIcon:SetChecked(item.showIcon~=false);f.castOnly:SetChecked(not not item.castOnly)
  local cooldown=f.group=='cooldowns'
  local castOnly=f.group=='procs'
  local trigger=f.group=='triggers'
  f:SetHeight(cooldown and 112 or (castOnly or trigger)and 306 or 273)
  hint:SetPoint('TOPLEFT',f,'TOPLEFT',14,(castOnly or trigger)and -278 or -245)
  if trigger then
   f.threshold:SetText(tostring(T.TriggerThreshold(item)));f.thresholdLabel:Show();f.threshold:Show()
  else f.thresholdLabel:Hide();f.threshold:Hide()end
  for key,row in pairs(f.choices)do
   if cooldown then
    row.caption:Hide();row.button:Hide()
    if row.play then row.play:Hide()end
   else
    local value=item[key];local selected='None';for _,option in ipairs(row.options)do if option.value==value then selected=option.label end end
    row.button:SetText(selected);row.caption:Show();row.button:Show()
    if row.play then
     if T.SoundPaths[tonumber(value)or 0]then row.play:Enable()else row.play:Disable()end
     row.play:Show()
    end
   end
  end
  if castOnly then f.castOnly:Show();f.castOnly.label:Show()else f.castOnly:Hide();f.castOnly.label:Hide()end
  if cooldown then hint:Hide()else hint:Show()end
 end
 E.CPA.RegisterEscapeWindow(f)
end
function E.OpenTrackerActions(group,position)
 local item=T.List.GetItems(group)[position];if not item then return end
 if not window then build()end
 window.group=group;window.id=item.id;window:SetScale(E.GetConfigScale());window:SetFrameLevel(E.configWindow:GetFrameLevel()+45);window.refresh();window:Show()
end
local before=E.BeforeProfileChange
E.BeforeProfileChange=function(...)if window then window:Hide()end;if before then return before(...)end end
end

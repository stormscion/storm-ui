-- Run from src with run-lua51.py.
local function equal(actual,expected,message)
 assert(actual==expected,('%s (expected %s, got %s)'):format(message,tostring(expected),tostring(actual)))
end

local function noop()end
local methods={}
local function frame(parent)
 return setmetatable({parent=parent,shown=true,scripts={},events={}}, {__index=methods})
end
function CreateFrame(_,name,parent)
 local object=frame(parent)
 if name then _G[name]=object end
 return object
end
function methods:GetParent()return self.parent end
function methods:IsShown()return self.shown end
function methods:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function methods:SetShown(shown)
 if self.shown==shown then return end
 self.shown=shown
 local script=self.scripts[shown and 'OnShow' or 'OnHide']
 if script then script(self)end
end
function methods:Show()self:SetShown(true)end
function methods:Hide()self:SetShown(false)end
function methods:SetScript(event,script)self.scripts[event]=script end
function methods:HookScript(event,script)
 local prior=self.scripts[event]
 self.scripts[event]=function(...)if prior then prior(...)end;script(...)end
end
function methods:RegisterEvent(event)self.events[event]=true end
function methods:UnregisterEvent(event)self.events[event]=nil end
function methods:SetSize(width,height)self.width,self.height=width,height end
function methods:SetWidth(width)self.width=width end
function methods:SetHeight(height)self.height=height end
function methods:GetWidth()return self.width end
function methods:GetHeight()return self.height end
function methods:SetFrameLevel(level)self.level=level end
function methods:GetFrameLevel()return self.level or 0 end
function methods:SetText(text)
 self.text=text
 if self.searchChange then self.searchChange(text)end
end
function methods:GetText()return self.text end
function methods:SetValue(value)
 self.value=value
 if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value)end
end
function methods:GetValue()return self.value end
function methods:CreateTexture()self.art=frame(self);return self.art end
function methods:CreateFontString()return frame(self)end
function methods:GetThumbTexture()return frame(self)end
function methods:SetAlpha(alpha)self.alpha=alpha end
function methods:GetAlpha()return self.alpha or 1 end
function methods:SetVertexColor(...)self.color={...}end
function methods:GetVertexColor()return unpack(self.color or {1,1,1})end
function methods:SetTexture(texture)self.texture=texture end
function methods:SetClassBlipTexture(texture)self.blips=texture end
function methods:IsOwned()return false end
for _,name in ipairs({'SetPoint','ClearAllPoints','SetAllPoints','SetFrameStrata','SetClampedToScreen',
 'EnableMouse','EnableMouseWheel','SetBackdrop','SetBackdropColor','SetHighlightTexture','SetTextColor',
 'SetJustifyH','SetWordWrap','SetAutoFocus','SetMaxLetters','SetFontObject','SetTextInsets','SetTexCoord',
 'SetOrientation','SetValueStep','SetThumbTexture','SetMinMaxValues','Enable','Disable','ClearFocus',
 'SetMovable','RegisterForDrag','StopMovingOrSizing','SetChecked','SetScale'})do methods[name]=noop end
function InCombatLockdown()return false end

do
 EpochModsStormscion={CPA={schemas={interface={sections={}}}},Interface={ApplySettings=noop},
  ModuleEnabled=function()return true end,Settings=function()return {} end}
 QuestLogScrollFrameScrollBar=frame();QuestLogScrollFrameScrollBar:SetValue(0)
 local log={{'Westfall',true},{'A Hero Returns'},{'Lost Supplies'},{'Redridge',1},{'Westfall Supplies'}}
 function GetNumQuestLogEntries()return #log end
 function GetQuestLogTitle(i)return log[i][1],nil,nil,nil,log[i][2]end
 dofile('cpa-common.lua')
 dofile('epoch-mods-quest-log-filter.lua')
 local quest=EpochModsStormscion.QuestSearch
 quest.SetQuery('  WESTFALL supplies  ');quest.BuildMatches()
 equal(table.concat(quest.matches,','),'1,3,4,5','quest tokens can span a title and its category')
 equal(quest.singleMatch,nil,'two matching quests')
 quest.SetQuery('REDRIDGE');quest.BuildMatches()
 equal(table.concat(quest.matches,','),'4,5','category match includes its quests')
 equal(quest.singleMatch,5,'single match keeps the native index')
 log[4][1]='Duskwood'
 quest.driver.scripts.OnEvent(quest.driver,'QUEST_LOG_UPDATE')
 quest.BuildMatches()
 equal(#quest.matches,0,'log updates invalidate matches at the same entry count')
 local panel,scroll,owner=frame(),frame(),frame()
 local abandon,track,share=frame(panel),frame(panel),frame(panel)
 QuestLogFrame,QuestLogControlPanel,QuestLogScrollFrame=owner,panel,scroll
 QuestLogFrameAbandonButton,QuestLogFrameTrackButton,QuestLogFramePushQuestButton=abandon,track,share
 scroll.buttons={frame(scroll)}
 EpochModsStormscion.CPA.IsClientFlag=function(v)return v==true or v==1 end
 function GetQuestLogSelection()return 5 end
 function QuestLogControlPanel_UpdatePosition()panel.parent=owner;panel:Show()end
 function track:IsEnabled()return self.enabled end
 function QuestLogControlPanel_UpdateState()track.enabled=true end
 for i=1,5 do
  scroll.buttons[1]:SetFrameLevel(4+i)
  panel.parent=nil;panel:Hide();track.enabled=false
  quest.SyncFooter()
  assert(panel:IsShown()and panel.parent==owner and track.enabled)
  assert(abandon.level>panel.level and track.level>panel.level and panel.level>scroll.buttons[1].level)
 end
 QuestLogFrame,QuestLogControlPanel,QuestLogScrollFrame=nil,nil,nil
 QuestLogFrameAbandonButton,QuestLogFrameTrackButton,QuestLogFramePushQuestButton=nil,nil,nil
 GetQuestLogSelection,QuestLogControlPanel_UpdatePosition,QuestLogControlPanel_UpdateState=nil,nil,nil
end

do
 local mode,party,raid=1,1,0
 local apply,driver,overlayDriver
 local create=CreateFrame
 CreateFrame=function(...)
  local object=create(...)
  if object:GetParent()==WorldMapButton then overlayDriver=object
  else driver=driver or object end
  return object
 end
 local E={CPA={schemas={interface={sections={}}},Get=function(_,key)return key=='groupMapPins.mode'and mode or 100 end},
  Interface={RegisterSurfaceApply=function(_,fn)apply=fn end},ModuleEnabled=function()return true end}
 EpochModsStormscion=E
 WorldMapButton=frame()
 WorldMapParty1=frame(WorldMapButton);WorldMapParty1.icon=frame(WorldMapParty1)
 local partyPin,stock=WorldMapParty1,WorldMapParty1.icon
 stock:SetAlpha(.6)
 WorldMapRaid1=frame(WorldMapButton);WorldMapRaid1.icon=frame(WorldMapRaid1);WorldMapRaid1.unit='raid1'
 Minimap=frame()
 function GetNumPartyMembers()return party end
 function GetNumRaidMembers()return raid end
 function UnitClass(unit)return nil,unit=='party1'and 'WARRIOR'or 'MAGE'end
 dofile('epoch-mods-map-group-pins.lua')
 apply()
 equal(stock:GetAlpha(),0,'visible party pin uses custom art')
 equal(WorldMapRaid1.art,nil,'inactive raid pin stays untouched')
 local art=partyPin.art
 raid=1;driver.scripts.OnEvent(driver,'RAID_ROSTER_UPDATE')
 equal(stock:GetAlpha(),.6,'party stock alpha restored when joining a raid')
 equal(art:IsShown(),false,'party overlay hidden when joining a raid')
 equal(WorldMapRaid1.icon:GetAlpha(),0,'raid overlay takes over')
 raid=0;driver.scripts.OnEvent(driver,'RAID_ROSTER_UPDATE')
 equal(WorldMapRaid1.icon:GetAlpha(),1,'raid stock alpha restored when leaving a raid')
 equal(partyPin.art,art,'party overlay reused')
 local tick=assert(overlayDriver.scripts.OnUpdate)
 partyPin.icon=frame(partyPin);partyPin.icon:SetAlpha(.8)
 tick(overlayDriver,.15)
 equal(stock:GetAlpha(),.6,'replaced stock art restored')
 equal(partyPin.icon:GetAlpha(),0,'replacement stock art hidden')
 partyPin:Hide();tick(overlayDriver,.15)
 equal(partyPin.icon:GetAlpha(),.8,'a pin hidden between roster updates is restored')
 partyPin:Show();tick(overlayDriver,.15)
 equal(partyPin.icon:GetAlpha(),0,'a visible pin gets its overlay back on the next poll')
 WorldMapButton:Hide()
 equal(partyPin.icon:GetAlpha(),.8,'map hide restores the active stock alpha')
 equal(overlayDriver.scripts.OnUpdate,nil,'map hide stops the poller')
 WorldMapButton:Show()
 mode=3;apply()
 equal(partyPin.icon:GetAlpha(),.8,'Blizzard mode restores stock alpha')
 equal(Minimap.blips,E.Interface.GroupMapPinAtlas(3,100),'Blizzard minimap atlas restored')
 CreateFrame=create
end

do
 local spells,lookups={{id=1,startSound=1},{id=2,startEmote='CHEER'},{id=3,startSound='1'}},0
 local T={defaults={},ClassItems=function()return spells end,ApplySettings=function()return true end,
  GroupLabel=function(key)return key end,TriggerThreshold=function(item)return item.threshold or 20 end,
  Copy=function(item)local clone={};for k,v in pairs(item)do clone[k]=v end;return clone end}
 for _,group in ipairs({'missing','procs','priorityDebuffs','triggers','cooldowns'})do T.defaults[group]={items={}} end
 function GetSpellInfo(id)lookups=lookups+1;return 'Spell '..id,nil,'Icon '..id end
 local W={tip=noop}
 function W.text(parent)return frame(parent)end
 function W.checkbox(parent,_,_,_,change)
  local box=frame(parent);box.label=frame(box);box.change=change;return box
 end
 function W.dropdown(parent)return frame(parent)end
 function W.button(parent)return frame(parent)end
 function W.editBox(parent)return frame(parent)end
 UIParent=frame()
 local E={PlayerAuras={Trackers=T},ConfigWidgets=W,configWindow=frame(),GetConfigScale=function()return 1 end,
  CPA={schemas={},SetPanelAppearance=noop,RegisterEscapeWindow=noop},HideChoiceMenu=noop,HideConfigTooltip=noop}
 EpochModsStormscion=E
 dofile('epoch-mods-alert-effects.lua')
 T.SoundOptions,T.SoundPaths=E.AlertEffects.SoundOptions,E.AlertEffects.SoundPaths
 dofile('cpa-aura-tracker-config.lua')
 dofile('epoch-mods-tracker-ui.lua')
 local items=T.List.GetItems('triggers')
 equal(lookups,3,'full tracker list reads each spell once')
 equal(items[1].icon,'Icon 1','tracker spell icon uses third return value')
 equal(items[1].threshold,20,'tracker display applies default threshold')
 E.OpenTrackerActions('procs',2)
 local window=T.entryWindow
 equal(window.choices.startEmote.button.text,'Cheer','emote label from shared choices')
 local before=lookups
 spells[1],spells[2]=spells[2],spells[1]
 window.enabled.change(false)
 equal(spells[1].enabled,false,'popup follows the selected spell after list reorder')
 equal(spells[2].enabled,nil,'another spell is untouched')
 equal(lookups-before,2,'popup only resolves the selected spell')
 table.remove(spells,1);window.refresh()
 equal(window:IsShown(),false,'popup closes when its entry is removed')
 E.OpenTrackerActions('procs',2)
 equal(window.choices.startSound.button.text,'None','legacy string sound value keeps its label fallback')
end

do
 function UnitFactionGroup()return 'Alliance'end
 function GetItemQualityColor()return 1,1,1 end
 function UIDropDownMenu_Initialize(menu,init)menu.init=init end
 function UIDropDownMenu_SetWidth(menu,width)menu:SetWidth(width)end
 function UIDropDownMenu_SetText(menu,title)menu:SetText(title)end
 function UIDropDownMenu_CreateInfo()return {}end
 local choices={}
 function UIDropDownMenu_AddButton(info)choices[info.arg1]=info end
 local view
 local E={CPA={SetPanelAppearance=noop,Font=noop,RegisterEscapeWindow=function(pane)view=pane end},
  UISearch={Attach=function(box,options)box.searchChange=options.onChange end}}
 EpochModsStormscion=E
 dofile('epoch-mods-dungeon-loot-runtime.lua')
 local loot=E.DungeonLoot
 local canvas=frame();canvas:SetSize(410,265)
 local context={key='ulduar',title='Ulduar',floor=0,kind='raid',difficulty=1,players=10}
 local lines={'^First Boss|Lower Spire',
  'R||100|3|1|3|Blade|Icon||sword','R||101|3|1|1|Blades|Icon||sword','R||103|3|1|2|Balade|Icon||sword',
  'RX||100|3|1|3|Hard Blade|Icon||sword','RX||999|3|1|4|Hard Reward|Icon||',
  'R|H|998|3|1|1|Foreign Blade|Icon||sword'}
 for id=110,129 do lines[#lines+1]=('R||%d|3|1|%d|Reward %d|Icon||'):format(id,id,id)end
 lines[#lines+1]='^Second Boss|Upper Spire'
 lines[#lines+1]='R||130|3|1|1|Second Reward|Icon||'
 local data=table.concat(lines,'\n')
 loot.Open(canvas,context,data)
 local layout=view.bossLayout
 assert(view.pageCount>1,'loot paginates at compact map size')
 view.nextPage.scripts.OnClick()
 equal(view.page,2,'next page selected')
 equal(view.bossLayout,layout,'pagination reuses the layout')
 canvas:SetSize(700,480);canvas.scripts.OnSizeChanged()
 equal(view.pageCount,1,'larger map refits all items')
 assert(view.bossLayout~=layout,'resize invalidates loot layout')
 view.search:SetText('blade sword')
 equal(#view.matches,3,'search includes exact, prefix and fuzzy matches for own faction')
 equal(view.matches[1].item.id,100,'exact term ranks first')
 equal(view.matches[2].item.id,101,'prefix ranks above fuzzy')
 equal(view.matches[3].item.id,103,'fuzzy subsequence remains searchable')
 view.search:SetText('')
 view.next.scripts.OnClick()
 equal(view.bossLayout.items[1].id,130,'boss change replaces the grid contents')
 view.previous.scripts.OnClick()
 view.modeChoice.init();choices.RX.func(nil,'RX')
 equal(view.bosses[view.boss].name,'First Boss','variant keeps selected boss')
 equal(#view.bossLayout.items,24,'hard mode adds loot and deduplicates shared IDs')
 equal(view.bossLayout.items[3].name,'Hard Blade','hard-mode entry wins deduplication')
 view.search:SetText('hard reward')
 equal(view.matches[1].item.id,999,'search index refreshes for hard-mode loot')
 loot.Close()
 equal(view.bossLayout,nil,'closing releases cached layout')
 loot.Open(canvas,context,'^New Boss|\nR||200|3|1|1|New Reward|Icon||')
 equal(view.bossLayout.items[1].id,200,'reopening uses current pack data')
end

print('Quest log, map pins, tracker editor and dungeon loot regressions passed')

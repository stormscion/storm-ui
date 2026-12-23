-- Run from src with run-lua51.py.
local frames,Frame={},{}
Frame.__index=Frame
local function noop()end
for _,method in ipairs({'SetSize','SetPoint','SetFrameLevel','SetFrameStrata','SetClampedToScreen','EnableMouse',
 'SetNormalTexture','SetHighlightTexture','SetWidth','SetJustifyH','SetJustifyV','SetAutoFocus','SetMaxLetters','SetTextInsets','ClearFocus'})do
 Frame[method]=noop
end
function Frame:GetFrameLevel()return 1 end
function Frame:GetWidth()return 1200 end
function Frame:GetHeight()return 800 end
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:Show()
 if self.shown then return end
 self.shown=true
 if self.scripts.OnShow then self.scripts.OnShow(self)end
end
function Frame:Hide()
 if not self.shown then return end
 self.shown=false
 if self.scripts.OnHide then self.scripts.OnHide(self)end
end
function Frame:SetText(text)
 if text==self.text then return end
 self.text=text
 if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self)end
end
function Frame:GetText()return self.text or ''end
function Frame:SetScript(event,handler)self.scripts[event]=handler end
function Frame:HookScript(event,handler)
 local original=self.scripts[event]
 self.scripts[event]=function(...)if original then original(...)end;handler(...)end
end
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
Frame.SetTexture,Frame.SetVertexColor=noop,noop
function Frame:SetOwner(owner)self.owner=owner end
function Frame:GetOwner()return self.owner end
function CreateFrame(kind,_,parent)
 local frame=setmetatable({kind=kind,parent=parent,shown=true,scripts={},events={}},Frame)
 frames[#frames+1]=frame
 return frame
end
function hooksecurefunc(object,key,callback)
 local original=assert(object[key])
 object[key]=function(...)original(...);callback(...)end
end
local function send(event,...)
 for _,frame in ipairs(frames)do
  if frame.events[event]then frame.scripts.OnEvent(frame,event,...)end
 end
end
local function tick()
 for _,frame in ipairs(frames)do
  if frame:IsVisible()and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,.02)end
 end
end
local function fire(event,...)send(event,...);tick()end
local function child(parent,kind,text)
 for _,frame in ipairs(frames)do
  if frame.parent==parent and frame.kind==kind and (not text or frame:GetText():find(text,1,true))then return frame end
 end
 error('Missing '..kind..' '..(text or ''))
end
local function click(frame)
 assert(frame:IsVisible());frame.scripts.OnClick(frame)
end

UIParent=CreateFrame('Frame')
GameTooltip=CreateFrame('GameTooltip')
local realm,player,now='Epoch','Main',3000
local combat,bankOpen=false,false
local slots={[0]={{10,2},{10,1},{14,1},{15,1}},[-1]={{10,5}}}
local names={[10]='Linen Cloth',[12]='Linen Cloth',[14]='Silk Cloth',[15]='Wool Cloth'}
local bankReads,liveSearches=0,0
function time()return now end
function GetRealmName()return realm end
function UnitName()return player end
function GetItemInfo(id)return names[id]end
function InCombatLockdown()return combat end
local settings={professionRecipes=false,professionPricing=false}
local menu
local bags={ApplySettings=function(self)
 if self.searchBox then return end
 self.searchBox=CreateFrame('EditBox',nil,UIParent)
 self.searchBox.searchIcon=CreateFrame('Texture',nil,self.searchBox)
 EpochModsStormscion.InventorySnapshots.AttachSearch()
 self.searchBox:SetScript('OnTextChanged',function()liveSearches=liveSearches+1 end)
end}
local function snapshot(items,seen)return {items=items,seen=seen}end
local oldAlt={bags=snapshot({[10]=6,[12]=2,[13]=4},1800),bank=snapshot({[10]=9},1800)}
EpochModsStormscionDB={
 inventoryHistory={Epoch={Alt=oldAlt,LegacyPaused={bags=snapshot({[10]=99},1)}},
  Other={Main={bags=snapshot({[10]=88},1)},Alt={bags=snapshot({[10]=77},1)}}},
 characters={['LegacyPaused - Epoch']={interface={inventoryHistory=false}}},
}
local E={
 Interface={Professions={states={trainers={}},ApplySettings=noop}},
 Bags={QoL=bags},
 Client={
  GetContainerNumSlots=function(bag)
   if bag==-1 then bankReads=bankReads+1;return bankOpen and 4 or 0 end
   return slots[bag]and 4 or 0
  end,
  GetContainerItem=function(bag,slot)
   local item=slots[bag]and slots[bag][slot]
   if item then return item[1],nil,item[2],item.locked,true end
  end,
 },
 Settings=function()return settings end,ModuleEnabled=function()return true end,
 CPA={SetPanelAppearance=noop,RegisterEscapeWindow=noop,Set=function(_,key,value)settings[key]=value end},
}
EpochModsStormscion=E
dofile('epoch-mods-ui-search.lua')
dofile('epoch-mods-profession-browser.lua')
function E.ResourceChoiceMenu(anchor,options,current,choose)
 menu={anchor=anchor,options=options,current=current,choose=choose};return menu
end
function E.HideChoiceMenu()menu.anchor=nil end
local I=E.InventorySnapshots
local function check(source,expected,live,seen,character)
 local result=assert(I.Query(10,source,character))
 assert(result.count==expected and result.complete==(expected~=nil)and result.live==live and result.seen==seen)
 assert(result.source==source and result.character==(character or player)and result.realm==realm)
 assert(not result.bag and not result.slot and not result.items)
 return result
end

bags:ApplySettings()
local box=bags.searchBox
local launcher=child(box,'Button')
assert(not box.searchIcon:IsShown())
assert(check('bank',nil,false,nil)and bankReads==0)
fire('PLAYER_ENTERING_WORLD')
check('bags',3,true,3000).count=123
check('bags',3,true,3000)
check('bags',6,false,1800,'Alt')
check('bank',9,false,1800,'Alt')
assert(I.Query(999,'bags').count==0 and I.Query(999,'bank').count==nil)
assert(not I.Query(10,'bags','Alt','Other')and not I.Query(10,'bags','LegacyPaused'))
assert(not I.Query(10,'mail')and not I.Query(0,'bags'))
local list,listRealm=I.Characters()
assert(#list==2 and list[1]=='Main'and list[2]=='Alt'and listRealm=='Epoch')
list[2]='Anything'
assert(I.Characters()[2]=='Alt','Queries return detached results')

box:SetText('10')
click(launcher)
local panel=child(box,'Frame')
local picker=child(panel,'Button','Main')
assert(child(panel,'FontString','Bags · 3 (live)'):IsVisible())
assert(child(panel,'FontString','Bank · Unknown'):IsVisible())
click(picker)
assert(#menu.options==2 and menu.options[1].label=='Main (current)')
menu.choose('Alt')
assert(child(panel,'FontString','Bags · 6 (saved 20 min ago)'):IsVisible())
assert(child(panel,'FontString','Bank · 9 (saved 20 min ago)'):IsVisible())
local search=child(panel,'EditBox')
search:SetText('  LINEN CLOTH  ');search.scripts.OnEnterPressed()
local matches=child(panel,'Button','Matches')
click(matches)
assert(#menu.options==2 and menu.options[2].value==12)
menu.choose(12)
assert(child(panel,'FontString','Bags · 2 (saved 20 min ago)'):IsVisible())
assert(child(panel,'FontString','Bank · 0 (saved 20 min ago)'):IsVisible())
search:SetText('Linen');click(child(panel,'Button','Find'))
assert(child(panel,'FontString','No exact match'):IsVisible())
search:SetText('Rare Dust');click(child(panel,'Button','Find'))
local result=child(panel,'FontString','No exact match')
names[13]='Rare Dust';fire('GET_ITEM_INFO_RECEIVED',13,true)
assert(result:GetText():find('Rare Dust',1,true))
search:SetText('|cffffffff|Hitem:13:0|h[Rare Dust]|h|r');search.scripts.OnEnterPressed()
assert(result:GetText()=='Rare Dust  (#13)')
assert(box:GetText()=='10'and liveSearches==1,'Browsing snapshots keeps the live search working independently')

now=3100;bankOpen=true;fire('BANKFRAME_OPENED')
check('bank',5,true,3100)
local records=EpochModsStormscionDB.inventoryHistory.Epoch
local previousBank=records.Main.bank
slots[-1]={{10,3,locked=true}};now=3200
send('PLAYERBANKSLOTS_CHANGED')
assert(check('bank',nil,false,3100).checking)
tick()
assert(check('bank',nil,false,3100).checking and records.Main.bank==previousBank)
local reads=bankReads
bankOpen=false;fire('BANKFRAME_CLOSED')
fire('ITEM_LOCK_CHANGED')
assert(bankReads==reads and records.Main.bank==previousBank)
check('bank',5,false,3100)

-- Split a stack in full bags, then model a sale and an interrupted save.
slots[0]={{10,1},{10,2},{14,1},{15,1}}
fire('BAG_UPDATE',0);check('bags',3,true,3200)
slots[0][2]=nil;now=3300;fire('BAG_UPDATE',0);check('bags',1,true,3300)
local previousBags=records.Main.bags
slots[0][1]={nil,1}
fire('BAG_UPDATE',0)
assert(check('bags',nil,false,3300).checking and records.Main.bags==previousBags)
slots[0][1]={10,1};fire('GET_ITEM_INFO_RECEIVED',10,true)
check('bags',1,true,3300)
previousBags=records.Main.bags

-- A queued event cannot write after pausing. The setting applies in combat too.
click(picker)
GameTooltip.stormInventoryHistory=true
slots[0][1]={10,2};now=3400;send('BAG_UPDATE',0)
combat=true;E.CPA.Set('interface','inventoryHistory',false);tick()
assert(not panel:IsShown()and not launcher:IsShown()and not menu.anchor and not GameTooltip:IsShown())
assert(#I.Characters()==0 and not I.Query(10,'bags','Alt'))
assert(not I.Query(10,'bank').count and records.Main.bank==previousBank and records.Main.bags==previousBags)
assert(not I.Query(10,'bags').checking)
box:SetText('14')
assert(liveSearches==2,'Pausing history leaves the normal bag search usable')

-- Other characters cannot see the paused character, even after changing realms.
combat=false;settings={professionPricing=false,professionRecipes=false}
player='Alt';fire('PLAYER_ENTERING_WORLD')
assert(#I.Characters()==1 and not I.Query(10,'bank','Main'))
realm='Other';slots[0][1]={10,7};fire('PLAYER_ENTERING_WORLD')
check('bags',88,false,1,'Main')
assert(I.Query(10,'bags').count==7 and not I.Query(10,'bags','Main','Epoch'))
realm='Epoch';player='Main';fire('PLAYER_ENTERING_WORLD')
check('bank',5,false,3100)
assert(not records.Main.hidden and I.Query(10,'bank','Alt').count==9)
box:Show();click(launcher);box:Hide()
assert(not panel:IsShown()and not panel.events.GET_ITEM_INFO_RECEIVED)

-- Layout export reads visual settings only, irrespective of recorded characters.
SlashCmdList={}
E.DefaultProfile=function()return {}end
E.Profiles={LayoutContext=function()
 return {},{bags={backgroundOpacity=60},combatText={areas={}},interface=settings}
end}
dofile('epoch-mods-layout-sharing.lua')
local code=assert(E.LayoutSharing.Export('all'))
EpochModsStormscionDB.inventoryHistory=nil
settings.inventoryHistory=false
assert(E.LayoutSharing.Export('all')==code)
print('Inventory snapshots, character search and export privacy regressions passed')

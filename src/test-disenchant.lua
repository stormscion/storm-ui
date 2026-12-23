assert(_VERSION=='Lua 5.1')

local function close(actual,expected)
 assert(type(actual)=='number' and math.abs(actual-expected)<1e-8, tostring(actual)..' ~= '..expected)
end

local function link(id,suffix)
 return ('|cff1eff00|Hitem:%d:0:0:0:0:0:%d:0:0|h[Fixture %d]|h|r'):format(id,suffix or 0,id)
end

local realm,enabled,alt,infoCalls,queryCalls='Wrath',false,false,0,0
local gear={
 [101]={2,4,24,121},
 [102]={3,2,46,236},
 [103]={3,4,46,300},
 [104]={4,4,24,100},
 [105]={2,4,24,55},
 [106]={2,4,24,60},
 [107]={2,4,24,65},
 [108]={2,0,24,15},
 [109]={1,4,10,5},
}
GetRealmName=function() return realm end
GetAuctionItemClasses=function() return 'Waffe','Rüstung' end
GetItemInfo=function(item)
 infoCalls=infoCalls+1
 local id=tonumber(item) or tonumber(item:match('item:(%d+)'))
 local row=assert(gear[id], 'unexpected item metadata lookup for '..tostring(id))
 -- Stock Wrath layout through sell price. The localized class is returned at six.
 local labels={[0]='Verbrauchbar',[2]='Waffe',[4]='Rüstung'}
 return 'Fixture '..id,link(id),row[1],row[3],4,labels[row[2]],'Fixture subclass',row[5]or 1,
  'INVTYPE_CHEST','Interface\\Icons\\Fixture',row[4]
end
time=function() return 100000 end
IsAltKeyDown=function() return alt end

local function nativeTooltip()
 local tip={hooks={},owner={}}
 function tip:HookScript(script,fn) self.hooks[script]=fn end
 function tip:IsShown() return self.link~=nil end
 function tip:GetItem() if self.link then return 'Cached item',self.link end end
 function tip:GetOwner() return self.owner end
 function tip:GetBottom() return 30 end
 function tip:GetEffectiveScale() return 1 end
 return tip
end
UIParent={}
GameTooltip,ItemRefTooltip=nativeTooltip(),nativeTooltip()
local sourceHooks={}
function hooksecurefunc(tip,name,fn)assert(tip==GameTooltip);sourceHooks[name]=fn end
for _,name in ipairs({'SetTradeSkillItem','SetInboxItem','SetLootItem','SetQuestItem','SetQuestLogItem','SetBuybackItem'})do
 GameTooltip[name]=function()end
end
function GetTradeSkillReagentInfo()return 'Reagent',0,3,15 end
function GetTradeSkillNumMade()return 2,2 end
function GetInboxItem()return 'Mail',0,6 end
function GetLootSlotInfo()return 0,'Loot',5 end
function GetQuestItemInfo()return 'Quest',0,7 end
function GetQuestLogChoiceInfo()return 'Choice',0,8 end
function GetBuybackItemInfo()return 'Buyback',0,250,9 end
local panel,driver
CreateFrame=function(kind)
 if kind=='Frame' then
  driver={scripts={}}
  function driver:SetScript(script,fn) self.scripts[script]=fn end
  function driver:RegisterEvent(event)self[event]=true end
  function driver:UnregisterEvent(event)self[event]=nil end
  return driver
 end
 assert(kind=='GameTooltip')
 panel={lines={},draws=0,hides=0}
 function panel:SetClampedToScreen() end
 function panel:EnableMouse(state) assert(not state) end
 function panel:SetOwner(owner) self.owner=owner end
 function panel:ClearLines() self.lines={} end
 function panel:AddLine(text) self.lines[#self.lines+1]=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')end
 function panel:AddDoubleLine(left,right) self:AddLine(left..' '..right) end
 function panel:ClearAllPoints() end
 function panel:SetPoint(point,anchor) self.point,self.anchor=point,anchor end
 function panel:GetHeight() return 80 end
 function panel:GetEffectiveScale() return 1 end
 function panel:Show() self.shown=true;self.draws=self.draws+1 end
 function panel:IsShown() return self.shown end
 function panel:Hide() if self.shown then self.hides=self.hides+1 end;self.shown=false end
 return panel
end

local quotes,quoted,refresh={},{}
local notice,apply
local E={
 CPA={modules={},schemas={interface={sections={{id='tooltipVendor',fields={}}}}},
  Get=function(module,key,fallback)
   assert(module=='interface' and key=='tooltipDisenchant' and fallback==false)
   return enabled
  end,
  Set=function(module,key,value)
   assert(module=='interface')
   if key=='tooltipDisenchant' then enabled=value end
  end},
 Interface={RegisterSurfaceApply=function(surface,fn) assert(surface=='tooltips');apply=fn end,
  ApplySurface=function(surface) assert(surface=='tooltips');apply() end},
 ModuleEnabled=function(module) return module=='tooltips' end,
 MarketPrices={
  Get=function(item,age)
   assert(age==86400 and item.id and item.link and item.name)
   quoted[#quoted+1]=item
   return quotes[item.id]
  end,
  Cut=function() return .15,'Estimated AH fee' end,
  Subscribe=function(owner,fn) assert(owner==driver);notice=fn end,
  Unsubscribe=function(owner) assert(owner==driver);notice=nil end,
 },
 AuctionHouse={QueuePriceRefresh=function(items,label,cb)
  queryCalls=queryCalls+1
  refresh={items=items,label=label,callback=cb}
  return true
 end},
 DisenchantDataWrath={
  provenance='Fixture reference',
  items={[101]=1,[102]=2,[103]=3,[104]=4,[106]=5,[107]=6},
  profiles={{4,2,24,1,25,2,1},{2,3,46,2,125,1,1},{4,3,46,0,0,1,1},{4,4,24,8,50,1,1},
   {4,2,25,1,25,2,1},{4,2,24,1,25,2,0}},
  names={[201]='Fixture dust',[202]='Fixture essence',[203]='Fixture shard',[204]='Fixture crystal'},
  templates={
   [1]={noDrop=0,{201,.75,2,4,1},{202,.22,1,2,1},{203,.03,1,1,1}},
   [2]={noDrop=.25,{204,.75,1,1,0}},
  },
 },
}
local fixtureReference=E.DisenchantDataWrath
E.DisenchantDataWrath=nil
local loads,packInstalled,packPath=0,true
LoadAddOn=function(name)
 assert(name=='StormUIDisenchantDataWrath')
 loads=loads+1
 if not packInstalled then return nil,'MISSING' end
 if packPath then dofile(packPath) else E.DisenchantDataWrath=fixtureReference end
 return true
end
EpochModsStormscion=E
dofile('epoch-mods-disenchant.lua')
local D=E.Disenchant
local setting=E.CPA.schemas.interface.sections[1].fields[1]
assert(setting.key=='tooltipDisenchant' and setting.default==false)
dofile('epoch-mods-interface-sections.lua')
assert(E.Interface.SettingsOwner('tooltipDisenchant')=='tooltips')
assert(E.CPA.schemas.tooltips.sections[1].fields[1]==setting)

local function tick()
 if driver.scripts.OnUpdate then driver.scripts.OnUpdate(driver) end
end
local function modifier(key) driver.scripts.OnEvent(driver,'MODIFIER_STATE_CHANGED',key) end
local function has(pattern)
 for _,row in ipairs(panel.lines) do if row:find(pattern,1,true) then return true end end
end

local itemLink=link(101,-8)
assert(loads==0 and E.DisenchantDataWrath==nil,'loading Storm UI does not load the reference')
GameTooltip.link=itemLink
alt=true
modifier('LALT')
tick()
assert(loads==0 and not panel,'a disabled tooltip does not load the reference')
enabled=true
GameTooltip.link=link(108)
apply()
tick()
assert(loads==0 and not panel,'a localized non-equipment tooltip does not load the reference')
GameTooltip.link=link(109)
GameTooltip.hooks.OnTooltipSetItem()
tick()
assert(loads==0 and has('Cannot be disenchanted'),'the stock quality rule needs no reference pack')
GameTooltip.link=itemLink
GameTooltip.hooks.OnTooltipSetItem()
tick()
assert(loads==1 and has('75% × 2–4'),'the first relevant tooltip loads and uses the pack')
alt=false
modifier('LALT')
enabled=false

local value=D.Value({link=itemLink})
assert(value.status=='available' and value.source=='wrath-stock')
assert(value.vendor==121 and value.item.classID==4 and value.item.itemLevel==24)
assert(value.net==nil and value.gross==nil and value.knownValue==nil and #value.missing==3)
assert(value.outcomes[1].min==2 and value.outcomes[1].max==4)
close(value.outcomes[1].expected,2.25)
close(value.outcomes[2].expected,.33)
close(value.outcomes[3].expected,.03)
assert(quoted[#quoted].link==itemLink,'use the exact gear suffix for the direct quote')
assert(D.Lookup(103).status=='ineligible' and D.Value(103)==nil and D.Materials(103)==nil)
assert(D.Lookup(104).status=='unknown')
assert(D.Lookup(link(106)).status=='unknown','changed stock metadata does not use the stock outcome')
assert(D.Lookup(102).noDrop==.25)
assert(D.Lookup({id=999,classID=4,quality=1,itemLevel=1}).status=='ineligible')
assert(D.Lookup('spell:105')==nil)
assert(loads==1,'lookups reuse the loaded pack')

quotes[201]={unitPrice=10,lowest=7,status='partial',time=time()}
quotes[202]={status='stale'}
quotes[203]={status='empty',unitPrice=100}
quotes[101]={unitPrice=20,status='complete',time=time()}
value=D.Value(itemLink)
assert(not value.complete and #value.stale==1 and #value.missing==1 and #value.unverified==0)
assert(value.outcomes[3].priceStatus=='empty' and value.gross==nil and value.net==nil and value.margin==nil)
close(value.knownGross,22.5)
close(value.knownValue,19.125)
close(value.directNet,17)
quotes[202]={unitPrice=20,source='Auctionator',status='unverified age'}
value=D.Value(itemLink)
assert(#value.unverified==1 and #value.stale==0 and value.net==nil)
quotes[202]={unitPrice=20,status='complete',time=1}
assert(#D.Value(itemLink).stale==1)
quotes[202]={unitPrice=20,status='complete',time=time()}
quotes[203]={unitPrice=100,status='complete',time=time()}
value=D.Value(itemLink)
assert(value.complete and value.cutSource=='Estimated AH fee')
close(value.gross,32.1)
close(value.net,27.285)
close(value.margin,10.285)
local cut=E.MarketPrices.Cut
E.MarketPrices.Cut=nil
assert(D.Value(itemLink).gross and D.Value(itemLink).net==nil)
E.MarketPrices.Cut=cut
quotes[102]={unitPrice=20}
assert(D.Value(link(102)).directGross==nil,'skip a known bind-on-pickup gear quote')

realm='Glittermurk'
assert(D.Value(itemLink).source=='wrath-estimate')
assert(D.Lookup(link(103)).source=='reborn-unknown')
assert(D.Value(link(105))==nil and D.Materials(link(105))==nil,'unknown custom gear in a known band')
assert(D.Lookup(link(106)).status=='unknown')
assert(D.Lookup(link(107)).status=='unknown','only stock items with a Wrath build can seed an estimate')
E.DisenchantDataReborn={
 [105]={provenance='Fixture evidence',classID=4,quality=2,itemLevel=24,
  outcomes={{id=202,name='Fixture essence',chance=1,min=2,max=2}}},
 [103]={provenance='Fixture evidence',classID=4,quality=3,itemLevel=46,eligible=false},
 [106]={provenance='',classID=4,quality=2,itemLevel=24,
  outcomes={{id=202,name='Fixture essence',chance=1,min=1,max=1}}},
}
assert(D.Value(link(105)).source=='reborn-verified')
assert(D.Lookup(link(103)).status=='ineligible')
assert(D.Lookup(link(106)).status=='unknown')

realm='Wrath'
GetContainerNumSlots=function(bag) return bag==0 and 2 or 0 end
GetContainerItemLink=function(_,slot) return slot==1 and itemLink or link(102) end
local items=D.BagItems()
assert(#items==2)
items[#items+1]=101
items[#items+1]=103
local materials,truncated=D.CollectMaterials(items)
assert(#materials==4 and not truncated and queryCalls==0)
assert(materials[1].id==201 and materials[1].name=='Fixture dust' and materials[1].link=='item:201')
local done=function() end
assert(D.QueueMaterialRefresh(items,'Fixture refresh',done))
assert(#refresh.items==4 and refresh.label=='Fixture refresh' and refresh.callback==done and queryCalls==1)
assert(D.QueueMaterialRefresh({103})==false and queryCalls==1)
local limit=D.RefreshLimit
D.RefreshLimit=3
materials,truncated=D.CollectMaterials(items)
assert(#materials==3 and truncated and D.QueueMaterialRefresh(items)==false and queryCalls==1)
D.RefreshLimit=limit

GameTooltip.link=itemLink
alt=true
modifier('LALT')
tick()
assert(not panel.shown,'the feature is opt-in')
enabled=true
apply()
tick()
assert(panel.shown and panel.anchor==GameTooltip and panel.point=='BOTTOMLEFT' and notice)
assert(has('75% × 2–4') and has('Sell 121c') and has('Expected materials (AH net) 27c'))
local reads,draws=infoCalls,panel.draws
for _=1,8 do
 GameTooltip.hooks.OnTooltipCleared()
 GameTooltip.hooks.OnTooltipSetItem()
 tick()
end
assert(infoCalls==reads and panel.draws==draws and queryCalls==1,'native rebuilds do not repopulate or query')
quotes[202]={status='stale'}
quotes[203]=nil
notice()
tick()
assert(has('stale quote') and has('no quote') and has('Priced materials only (AH net)'))
alt=false
modifier('RALT')
assert(not panel.shown and not notice)
local prices=E.MarketPrices
E.MarketPrices=nil
alt=true
modifier('RALT')
tick()
assert(panel.shown and has('75% × 2–4') and has('no quote') and not has('Expected materials (AH net)'))
alt=false
modifier('LALT')
E.MarketPrices=prices
alt=true
GameTooltip.link=nil
ItemRefTooltip.link=link(102)
ItemRefTooltip.hooks.OnTooltipSetItem()
tick()
assert(panel.shown and panel.anchor==ItemRefTooltip and has('No materials 25%'))
E.Interface.ResetWorldTooltipSettings()
tick()
assert(not enabled and not panel.shown)

-- Alt uses the market cache even when the optional disenchant readout is off.
-- The hovered quantity and full stack use the unrounded per-item quote.
do
 local current,quantity,reads=link(108,-7),4,0
 gear[108][5]=20
 local before=loads
 E.AuctionHouse.LastPrice=function(request)
  reads=reads+1
  if request==current then return 10.25 end
 end
 E.Client={GetContainerItem=function(bag,slot)
  assert((bag==0 and slot==3) or (bag==-1 and slot==2))
  return 108,current,quantity
 end}
 ItemRefTooltip.link=nil
 GameTooltip.link=current
 GameTooltip.stormDetailMethod,GameTooltip.stormDetailA,GameTooltip.stormDetailB='SetBagItem',0,3
 GameTooltip.stormDetailOwner=GameTooltip.owner
 alt=true;modifier('LALT');tick()
 assert(panel.shown and #panel.lines==3 and has('Each AH 10.25c')and has('Stack ×4 AH 41c   Sell 60c'))
 assert(has('Full ×20 AH 205c   Sell 300c'))
 assert(not has('Disenchant') and loads==before and queryCalls==1)
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(reads==1,'native hover rebuilds reuse the quote')
 -- Re-entering the same bag slot can clear and re-owner its native tooltip
 -- during the new-item hover fade. A tooltip owned by the hidden tip also hides.
 local hides,draws,listener=panel.hides,panel.draws,notice
 for _=1,6 do
  GameTooltip.link=nil
  GameTooltip.hooks.OnTooltipCleared()
  if panel.owner==GameTooltip then panel:Hide() end
  GameTooltip.hooks.OnHide()
  assert(panel.shown and notice==listener,'same-frame native refresh blinked the Alt readout')
  GameTooltip.link=current
  GameTooltip.hooks.OnTooltipSetItem()
  tick()
 end
 assert(panel.hides==hides and panel.draws==draws and reads==1,'same-slot refresh must not repaint or reprice')
 GameTooltip.link=nil;GameTooltip.hooks.OnHide();tick()
 assert(not panel.shown and not notice and not driver.scripts.OnUpdate,'leaving the slot must clear and idle')
 GameTooltip.link=current;GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(panel.shown and panel.anchor==GameTooltip and notice)
 quantity=8;GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Stack ×8 AH 82c') and #panel.lines==3)
 GameTooltip.stormDetailMethod='SetInventoryItem'
 GameTooltip.owner.GetName=function()return 'BankFrameItem2'end
 quantity=12;GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Stack ×12 AH 123c'))
 GameTooltip.owner.lot={link=current,count=20}
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('In bags ×20 AH 205c')and #panel.lines==2)
 GameTooltip.owner.lot={link=current,count=4,price=41}
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Each Buyout 10.25c   AH 10.25c')and has('Listed ×4 Buyout 41c   AH 41c   Sell 60c'))
 GameTooltip.owner.lot.price=52
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Listed ×4 Buyout 52c')and has('Full ×20 At rate 260c   AH 205c   Sell 300c'))
 GameTooltip.owner.lot=nil
 GameTooltip.stormDetailMethod='SetAuctionItem'
 GetAuctionItemInfo=function()return 'Item',0,4,1,nil,nil,nil,nil,50 end
 GetAuctionItemLink=function()return current end
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Listed ×4 Buyout 50c   AH 41c   Sell 60c'))
 GetAuctionItemLink=function()return link(108,1)end
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(not has('Listed')and not has('Buyout')and #panel.lines==2,'reused row must not price a different variant')
 GameTooltip.stormDetailMethod='SetMerchantItem'
 GetMerchantItemLink=function()return current end
 GetMerchantItemInfo=function()return 'Item',0,300,5,-1,true,false end
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Bundle ×5 Buy 300c   AH 51c   Sell 75c'))
 GetMerchantItemInfo=function()return 'Item',0,300,5,-1,true,true end
 GameTooltip.hooks.OnTooltipSetItem();tick()
 assert(has('Bundle ×5 AH 51c')and not has('Buy '),'a token cost is not a cash price')
 GameTooltip.stormDetailMethod=nil
 D.PriceContext(GameTooltip,current,'Need',3);tick()
 assert(has('Need ×3 AH 31c   Sell 45c')and has('Full ×20 AH 205c'))
 for _,case in ipairs({
  {'SetTradeSkillItem','Need ×3',2,1},{'SetTradeSkillItem','Makes ×2',2},
  {'SetInboxItem','Mail ×6',1,1},{'SetLootItem','Loot ×5',1},
  {'SetQuestItem','Quest ×7','required',1},{'SetQuestLogItem','Reward ×8','choice',1},
  {'SetBuybackItem','Stack ×9',1},
 })do
  GameTooltip.hooks.OnTooltipCleared()
  sourceHooks[case[1]](GameTooltip,case[3],case[4]);tick()
  assert(has(case[2]..' AH ')and has('Each AH 10.25c')and has('Full ×20 AH 205c'),case[1])
 end
 GameTooltip.hooks.OnTooltipCleared()
 local original=GetItemInfo
 GetItemInfo=function()end
 tick()
 assert(driver.GET_ITEM_INFO_RECEIVED and #panel.lines==1 and has('Each AH 10.25c'))
 GetItemInfo=original
 driver.scripts.OnEvent(driver,'GET_ITEM_INFO_RECEIVED',108,true);tick()
 assert(not driver.GET_ITEM_INFO_RECEIVED and has('Full ×20 AH 205c   Sell 300c'))
 alt=false;modifier('LALT');assert(not panel.shown and not notice)
 GameTooltip.link=nil;ItemRefTooltip.link=current
 alt=true;modifier('RALT');tick()
 assert(panel.anchor==ItemRefTooltip and #panel.lines==2 and has('Each AH 10.25c')and has('Full ×20 AH 205c'))
 ItemRefTooltip.link=link(108,1);ItemRefTooltip.hooks.OnTooltipSetItem();tick()
 assert(panel.shown and has('Each Sell 15c')and not has('AH ')and loads==before and queryCalls==1,'no AH quote for a different suffix')
 alt=false;modifier('RALT')
 E.AuctionHouse.LastPrice=nil
end

-- A fresh runtime with the optional addon absent remembers the failed attempt.
E.CPA=nil
E.DisenchantDataWrath=nil
packInstalled=false
dofile('epoch-mods-disenchant.lua')
D=E.Disenchant
assert(D.Lookup(itemLink).reason=='data-unavailable')
assert(D.Value(itemLink)==nil and D.Materials(itemLink)==nil)
assert(loads==2,'an unavailable reference is attempted once')

if arg and arg[1] then
 packPath=arg[1]
 local tocPath=packPath:gsub('Data%.lua$','StormUIDisenchantDataWrath.toc')
 assert(tocPath~=packPath)
 local tocFile=assert(io.open(tocPath,'r'))
 local toc=tocFile:read('*a')
 tocFile:close()
 assert(toc:find('## LoadOnDemand: 1',1,true) and toc:find('## Dependencies: EpochModsStormscion',1,true))
 packInstalled=true
 dofile('epoch-mods-disenchant.lua')
 D=E.Disenchant
 assert(E.DisenchantDataWrath==nil and loads==2)
 local function outcome(id,materialID)
  local lookup=assert(D.Lookup(id))
  assert(lookup.source=='wrath-stock')
  for _,row in ipairs(lookup.outcomes) do if row.id==materialID then return row end end
  error('Missing material '..materialID..' for '..id)
 end
 local stock=D.Lookup(41984)
 assert(stock.template==54 and stock.noDrop==0 and stock.skill==325)
 close(outcome(41984,34057).chance,.005)
 close(outcome(2585,10940).expected,3.75)
 close(outcome(34227,11139).expected,3)
 close(outcome(51959,14344).expected,.75)
 close(D.Lookup(51959).noDrop,.25)
 local crystal=outcome(39721,34057)
 assert(crystal.min==1 and crystal.max==2)
 assert(D.Lookup(23461).status=='ineligible','a loot template does not override RequiredDisenchantSkill = -1')
 assert(D.Lookup(44181).status=='ineligible' and D.Lookup(49623).status=='ineligible')
 assert(loads==3,'a direct ID lookup loads the real generated data once')
end

print('Disenchant runtime and tooltip tests passed (Lua 5.1).')

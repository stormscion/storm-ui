local T=dofile('test-storm-gear-rack-fixture.lua')
local stage=arg and arg[1]
local settings={enabled=true}
local schema
T.E.Settings=function()return settings end
T.E.CPA.RegisterModule=function(_,_,value)schema=value end
local items,statsReads,tooltipReads={},{},{}
local function add(id,where,stats,options)
 local item=options or {}
 item.name,item.where,item.stats=item.name or ('Item '..id),where,stats
 items[id]=item
 return id
end
local function base(link)return tonumber(tostring(link):match('%d+'))end
local function item(id,enchant,instance)
 return ('item:%d:%d:0:0:0:0:0:%d:80'):format(id,enchant or 0,instance or 0)
end
function GetItemInfo(link)
 local entry=items[base(link)]
 if entry and not entry.uncached then
  return entry.name,item(base(link)),3,77,entry.level,nil,entry.subclass,nil,entry.where,'icon',100,nil,entry.subclassID
 end
end
function GetItemStats(link)
 local id=base(link)
 statsReads[id]=(statsReads[id]or 0)+1
 return items[id].stats
end
local playerLevel,dual,titan=40,false,false
function UnitLevel()return playerLevel end
function UnitClass()return 'Warrior','WARRIOR'end
function CanDualWield()return dual end
function CanTitanGrip()return titan end
local wrappedCreate=CreateFrame
local function textEntry(text,color)
 return {GetText=function()return text end,GetTextColor=function()return unpack(color or {1,1,1})end}
end
function CreateFrame(kind,name,...)
 local frame=wrappedCreate(kind,name,...)
 if kind=='GameTooltip'and name=='StormUIGearRackComparisonScan'then
  function frame:SetOwner()end
  function frame:NumLines()return self.lineCount end
  function frame:ClearLines()
   for i=1,self.lineCount or 0 do
    _G[name..'TextLeft'..i],_G[name..'TextRight'..i]=nil,nil
   end
   self.lineCount=0
  end
  function frame:SetHyperlink(link)
   local id=base(link)
   tooltipReads[id]=(tooltipReads[id]or 0)+1
   local entry=assert(items[id])
   if entry.noTooltip then return end
   _G[name..'TextLeft1']=textEntry(entry.name)
   self.lineCount=1
   for i,line in ipairs(entry.lines or {})do
    _G[name..'TextLeft'..(i+1)]=textEntry(line[1],line.color)
    if line.right then _G[name..'TextRight'..(i+1)]=textEntry(line.right,line.rightColor)end
    self.lineCount=i+1
   end
  end
 end
 return frame
end
local function tooltip(name)
 local tip=CreateFrame('GameTooltip',name,UIParent)
 function tip:GetOwner()return self.owner end
 function tip:GetItem()return self.link and items[base(self.link)].name,self.link end
 function tip:ClearLines()self.lines={};self.link=nil;self:Fire('OnTooltipCleared')end
 function tip:AddLine(text)self.lines[#self.lines+1]=text end
 function tip:SetHyperlink(link)
  self:ClearLines()
  self.link=link
  if not self.legacy then self:Fire('OnTooltipSetItem')end
 end
 function tip:SetBagItem(bag,slot)
  self:ClearLines()
  self.link=GetContainerItemLink(bag,slot)
  if self.link and not self.legacy then self:Fire('OnTooltipSetItem')end
 end
 function tip:SetInventoryItem(unit,slot)
  self:ClearLines()
  self.link=GetInventoryItemLink(unit,slot)
  if self.link and not self.legacy then self:Fire('OnTooltipSetItem')end
 end
 return tip
end
GameTooltip=tooltip('GameTooltip')
ItemRefTooltip=tooltip('ItemRefTooltip')
local function native(itemTooltip,link)itemTooltip:SetHyperlink(link)end
local function wrap(owner,key,callback)
 local before=owner[key]
 owner[key]=function(...)
  local result={before(...)}
  callback(...)
  return unpack(result)
 end
end
function hooksecurefunc(owner,key,callback)
 if type(owner)=='string'then wrap(_G,owner,key)else wrap(owner,key,callback)end
end
function ContainerFrame_Update()end
function ContainerFrame_OnShow()end
local bag=CreateFrame('Frame','ContainerFrame1',UIParent)
bag:SetID(0);bag.size=1
local button=CreateFrame('Button','ContainerFrame1Item1',bag)
button:SetID(1)
GameTooltip.owner=button
local sharedRefreshes=0
T.E.RefreshGearAdvice=function()sharedRefreshes=sharedRefreshes+1 end
T.E.PaintGearUpgrade=function(target,link)
 target.advice=link and T.E.GearRack.ItemComparisonStatus(link)=='clear_upgrade'or nil
end

local S='ITEM_MOD_SPELL_POWER_SHORT'
local H='ITEM_MOD_STAMINA_SHORT'
local A='ITEM_MOD_ATTACK_POWER_SHORT'
local C='ITEM_MOD_CRIT_RATING_SHORT'
local F='INVTYPE_FINGER'
local G='INVTYPE_HAND'
local HE='INVTYPE_HEAD'
local red={1,.12,.12}
local green={.1,1,.1}
ITEM_MOD_SPELL_POWER='Increases spell power by %d.'
ITEM_MOD_CRIT_RATING='Improves critical strike rating by %d.'
ITEM_SOCKET_BONUS='Socket Bonus: %s'
EMPTY_SOCKET_RED='Red Socket'

add(100,G,{[S]=10},{name='Worn gloves'})
add(101,G,{[S]=15},{name='Saved gloves'})
add(102,G,{[S]=20},{lines={{'Equip: Increases spell power by 20.',color=green}}})
add(103,G,{[S]=24,[H]=5})
add(104,G,{[S]=15,[H]=9})
add(105,G,{[S]=30},{level=45})
add(106,G,{[S]=30},{lines={{'Classes: Mage',color=red}}})
add(107,G,{[S]=30},{lines={{'Requires Tailoring (400)',color=red}}})
add(108,G,{[S]=30},{lines={{'Gloves',right='Plate',rightColor=red}}})
add(109,G,{[S]=31},{uncached=true})
add(110,G,{[S]=30},{noTooltip=true})
add(111,G,nil)
add(112,'',nil)
add(113,G,{[S]=30},{lines={{'Abyssal Cloth (0/3)'},{'(2) Set: Improves something.'}}})
add(114,G,{[S]=30},{lines={{'Red Socket'},{'Socket Bonus: +4 Spell Power'}}})
add(115,G,{[S]=30},{lines={{'Use: Restore 100 mana.',color=green}}})
add(116,G,{[S]=15,[C]=30},{lines={{'Equip: Improves critical strike rating by 30.',color=green}}})
add(117,G,{[S]=32},{lines={{'Abyssal Cloth (2/3)'},{'Set: Improves something.',color=green}}})
add(118,G,{[S]=25})
add(119,HE,{[H]=15},{lines={{'65 Armor'}}})
add(120,HE,{[H]=20},{lines={{'75 Armor'}}})
add(121,G,{[S]=22},{lines={{'An unusual prerequisite',color=red}}})
add(122,HE,{[H]=10},{lines={{'Abyssal Cloth (1/3)'},{'(2) Set: Improves something.'}}})

dofile('epoch-mods-gear-rack.lua')
T.loadGearRack('Runtime',stage)
local M,R=T.E.GearRack,T.E.GearRackRuntime
T.inventory[10]=item(100)
M.ApplySettings()
assert(M.ItemComparisonStatus(item(102))==nil and tooltipReads[102]==nil,'comparison is opt-in')
assert(schema.sections[3].id=='rack_comparison')
assert(R.SaveSet('Raid',{[10]=101}))
assert(R.SaveSet('Hidden',{[10]=100}))
R.Data().sets.Hidden.hidden=true
local targets=M.ComparisonOptions('comparisonSet')
assert(targets[1].value==''and targets[2].value=='Hidden'and targets[3].value=='Raid')
local function status(id,expected)
 local link=type(id)=='string'and id or item(id)
 local actual,result=M.ItemComparisonStatus(link)
 assert(actual==expected,('%s: expected %s, got %s'):format(link,tostring(expected),tostring(actual)))
 return result
end
local function note(path,fragment)
 return table.concat(path.notes,' '):find(fragment,1,true)
end
local function value(path,label)
 for _,stat in ipairs(path.stats or {})do if stat.label==label then return stat.value,stat.relevant end end
end
assert(M.SetOption('comparisonEnabled',true))
assert(status(102,'unknown').role=='Any role')
assert(M.SetOption('comparisonRole','healing'))
assert(M.SetOption('comparisonSet','Raid'))
assert(value(status(102,'clear_upgrade').paths[1],'Spell power')==5)
local reads=statsReads[102]
local scans=tooltipReads[102]
for _=1,30 do status(102,'clear_upgrade')end
assert(statsReads[102]==reads and tooltipReads[102]==scans,'steady calls reuse parsed data and outcomes')
assert(status(100,'downgrade').reference=='Raid')
assert(value(status(104,'sidegrade').paths[1],'Stamina')==9)
assert(note(status(116,'unknown').paths[1],'combat rating caps'))
assert(status(112,nil)==nil and status('spell:102',nil)==nil)
assert(status(105,'ineligible').reason:find('45'))
assert(status(106,'ineligible').reason=='Classes: Mage')
assert(status(107,'ineligible').reason:find('Tailoring'))
assert(status(108,'ineligible').reason:find('Plate'))
assert(status(109,'unknown').reason:find('Waiting'))
assert(note(status(110,'unknown').paths[1],'unavailable'))
assert(note(status(111,'unknown').paths[1],'unavailable'))
assert(note(status(121,'unknown').paths[1],'requirements'))
assert(note(status(113,'mixed').paths[1],'+1 Abyssal Cloth'))
assert(R.SaveSet('Raid',{[10]=101,[1]=122}))
assert(note(status(113,'mixed').paths[1],'2-piece threshold: Improves something.'))
assert(R.SaveSet('Raid',{[10]=101}))
assert(note(status(114,'mixed').paths[1],'Socket'))
assert(note(status(115,'mixed').paths[1],'Restore 100 mana'))
assert(note(status(item(118,23),'mixed').paths[1],'Adds an enchant'))
assert(note(status('item:118:0:43:0:0:0:0:0:80','mixed').paths[1],'gem'))
assert(note(status('item:118:0:0:0:0:0:-1:0:80','unknown').paths[1],'random affixes'))
C_PlayerInfo={CanUseItem=function(id)return id~=118 end}
assert(status(118,'ineligible').reason:find('character'))
C_PlayerInfo=nil
assert(R.SaveSet('Raid',{[10]=item(101,50)}))
assert(note(status(102,'mixed').paths[1],'Loses an enchant'))
assert(status(item(102,50),'clear_upgrade'))
assert(R.SaveSet('Raid',{[10]=113}))
assert(note(status(102,'mixed').paths[1],'-1 Abyssal Cloth'))
assert(status(117,'clear_upgrade').paths[1].against=='Item 113','equal set membership preserves the piece count')
assert(R.SaveSet('Raid',{[10]=101}))

native(GameTooltip,item(102))
local function lineCount(tip,needle)
 local n=0
 for _,line in ipairs(tip.lines)do if line:find(needle,1,true)then n=n+1 end end
 return n
end
assert(lineCount(GameTooltip,'Raid · Healing · Clear stat upgrade')==1)
assert(lineCount(GameTooltip,'Currently worn · Healing · Clear stat upgrade')==1)
assert(lineCount(GameTooltip,'+5 Spell power')==1 and lineCount(GameTooltip,'+10 Spell power')==1)
assert(not M.AppendItemComparison(GameTooltip,item(102))and lineCount(GameTooltip,'Raid · Healing')==1)
ItemRefTooltip.legacy=true
native(ItemRefTooltip,item(102))
assert(lineCount(ItemRefTooltip,'Raid · Healing')==1,'legacy hyperlink post-hook renders the comparison')
local custom=tooltip('StormUIComparisonTest')
custom:ClearLines()
assert(M.AppendItemComparison(custom,item(102))and not M.AppendItemComparison(custom,item(102)))
custom:ClearLines()
assert(M.AppendItemComparison(custom,item(113))and lineCount(custom,'Tradeoffs')>0)

T.bags[0][1]=item(102)
ContainerFrame_Update(bag)
local function gold()
 for _,frame in ipairs(T.frames)do
  if frame:GetParent()==button and frame.point and frame.point[1]=='TOPRIGHT'and frame:IsShown()then return true end
 end
end
assert(button.advice and gold(),'upgrade marks can coexist with the gold badge')
GameTooltip:SetBagItem(0,1)
assert(lineCount(GameTooltip,'Raid · Healing')==1 and lineCount(GameTooltip,'Outside saved sets')==1)
local driver
for _,frame in ipairs(T.frames)do
 if frame.events.BAG_UPDATE and frame.events.PLAYER_TALENT_UPDATE then driver=frame end
end
assert(driver)
local before=sharedRefreshes
assert(M.SetOption('comparisonEnabled',false))
assert(not button.advice and gold()and sharedRefreshes>before)
assert(M.SetOption('comparisonEnabled',true))
assert(button.advice)
settings.bagDowngrades=false;M.ApplySettings()
assert(button.advice and not gold(),'each badge has its own enable state')
T.bags[0][1]=nil;ContainerFrame_Update(bag)
assert(not button.advice)
T.bags[0][1]=item(109);ContainerFrame_Update(bag)
assert(not button.advice)
items[109].uncached=nil
before=sharedRefreshes
driver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',109,true)
assert(not button.advice and sharedRefreshes==before,'item cache events wait for the batch')
T.advanceFrames(.1)
assert(button.advice and sharedRefreshes==before+1,'item cache events update all open sources')
assert(R.SaveSet('Raid',{[10]=109}))
assert(not button.advice,'saving the reference invalidates cached outcomes')
assert(M.SetOption('comparisonSet',''))
T.inventory[10]=item(109)
driver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED',10)
assert(not button.advice)
T.inventory[10]=item(100)
driver:Fire('OnEvent','UNIT_INVENTORY_CHANGED','player')
assert(button.advice,'legacy inventory event also refreshes the worn reference')
playerLevel=45
driver:Fire('OnEvent','PLAYER_LEVEL_UP',45)
assert(status(105,'clear_upgrade'))
assert(M.SetOption('comparisonSet','Raid'))
R.DeleteSet('Raid')
assert(status(102,'unknown').reason:find('saved set is unavailable'))

local function selected(name,gear,role)
 assert(R.SaveSet(name,gear))
 assert(M.SetOption('comparisonSet',name))
 assert(M.SetOption('comparisonRole',role))
end
selected('Tank',{[1]=119,[10]=103},'tank')
assert(value(status(120,'clear_upgrade').paths[1],'Armor')==10)
assert(value(status(104,'mixed').paths[1],'Stamina')==4)
assert(M.SetOption('comparisonRole','spell'))
assert(R.SaveSet('Tank',{[10]=101}))
assert(status(110,'unknown')and status(102,'clear_upgrade'))
local nativeStats=GetItemStats
GetItemStats=nil
driver:Fire('OnEvent','PLAYER_ENTERING_WORLD')
assert(note(status(102,'unknown').paths[1],'unavailable'),'missing legacy stat API suppresses upgrade marks')
GetItemStats=nativeStats
driver:Fire('OnEvent','PLAYER_ENTERING_WORLD')

add(130,F,{[S]=10})
add(131,F,{[S]=30})
add(132,F,{[S]=21})
add(133,F,{[S]=34})
add(134,F,{[S]=30},{lines={{'Unique-Equipped: Band collection (1)'}}})
add(135,F,{[S]=35},{lines={{'Unique-Equipped: Band collection (1)'}}})
add(136,F,{[S]=48},{lines={{'Unique-Equipped'}}})
add(137,F,{[S]=28},{lines={{'Unique-Equipped: Unrecognized category'}}})
selected('Paired',{[11]=130,[12]=131},'healing')
local paired=status(132,'mixed')
assert(paired.paths[1].slot==11 and paired.paths[1].status=='clear_upgrade')
assert(paired.paths[2].slot==12 and paired.paths[2].status=='downgrade')
assert(#status(133,'clear_upgrade').paths==2)
assert(R.SaveSet('Paired',{[11]=130,[12]=0}))
assert(value(status(133,'clear_upgrade').paths[2],'Spell power')==34,'empty ring slot is distinct from an omitted slot')
assert(R.SaveSet('Paired',{[11]=130,[12]=134}))
paired=status(135,'clear_upgrade')
assert(paired.paths[1].status=='ineligible'and note(paired.paths[1],'unique-equipped'))
assert(R.SaveSet('Paired',{[11]=130,[12]=136}))
assert(status(136,'sidegrade').paths[1].status=='ineligible')
assert(R.SaveSet('Paired',{[11]=130}))
assert(note(status(135,'unknown').paths[1],'specified ring 2'))
assert(R.SaveSet('Paired',{[11]=130,[12]=137}))
assert(note(status(135,'unknown').paths[1],'cannot be checked'))
assert(status(135,'unknown').paths[2].status=='clear_upgrade','replacing the unclassified ring removes its constraint')
local heldRing=item(133,0,200)
assert(R.SaveSet('Paired',{[11]=130,[12]=heldRing}))
assert(note(status(heldRing,'sidegrade').paths[1],'This copy'))
assert(note(status(item(133,24,200),'mixed').paths[1],'This copy'),'a changed enchant does not create another physical copy')
assert(R.SaveSet('Paired',{[11]=130,[12]=133}))
assert(note(status(133,'unknown').paths[1],'separate copy'))
assert(R.SaveSet('Paired',{[10]=100}))
assert(status(133,'unknown').reason:find('does not specify'))

add(140,'INVTYPE_WEAPON',{[A]=15},{subclass='Swords',subclassID=7,
 lines={{'20 - 30 Damage',right='Speed 2.00'},{'(12.5 damage per second)'}}})
add(141,'INVTYPE_SHIELD',{[H]=10},{name='Shield',lines={{'100 Armor'},{'10 Block'}}})
add(142,'INVTYPE_2HWEAPON',{[A]=50},{subclassID=8,lines={{'40 - 60 Damage',right='Speed 2.00'},{'(25.0 damage per second)'}}})
add(143,'INVTYPE_2HWEAPON',{[A]=40},{subclassID=10,lines={{'45 - 55 Damage',right='Speed 2.00'},{'(25.0 damage per second)'}}})
add(144,'INVTYPE_WEAPONOFFHAND',{[A]=24},{subclassID=7,lines={{'20 - 30 Damage',right='Speed 2.00'},{'(12.5 damage per second)'}}})
add(145,'INVTYPE_WEAPON',{[A]=25},{subclassID=7,lines={{'24 - 32 Damage',right='Speed 2.00'},{'(14.0 damage per second)'}}})
selected('Weapons',{[16]=140,[17]=141},'physical')
local path=status(142,'mixed').paths[1]
assert(value(path,'Main hand weapon DPS')==12.5 and value(path,'Stamina')==-10)
assert(value(path,'Armor')==-100 and value(path,'Block value')==-10)
assert(note(path,'Also removes Shield'))
assert(status(144,'ineligible').reason:find('Dual Wield'))
assert(status(145,'clear_upgrade'))
assert(R.SaveSet('Weapons',{[16]=140}))
assert(note(status(142,'unknown').paths[1],'unspecified'))
assert(R.SaveSet('Weapons',{[16]=140,[17]=141}))
dual,titan=true,true
driver:Fire('OnEvent','PLAYER_TALENT_UPDATE')
local titanResult=status(142,'mixed')
assert(#titanResult.paths==2 and not note(titanResult.paths[1],'Also removes Shield'))
assert(note(titanResult.paths[1],'Titan Grip')and value(titanResult.paths[2],'Off hand weapon DPS')==25)
assert(#status(143,'mixed').paths==1 and note(status(143,'mixed').paths[1],'Also removes Shield'))
assert(R.SaveSet('Weapons',{[16]=143,[17]=0}))
assert(note(status(144,'unknown').paths[1],'compatible main hand'))
assert(R.SaveSet('Weapons',{[16]=140,[17]=144}))
assert(status(145,'mixed').paths[1].status=='clear_upgrade')
dual,titan=false,false
driver:Fire('OnEvent','PLAYER_TALENT_UPDATE')
assert(note(status(145,'unknown').paths[1],'off-hand weapon requires Dual Wield'))

local function wand(id,damage,school,spellPower)
 add(id,'INVTYPE_RANGEDRIGHT',{[S]=spellPower},{subclassID=19,
  lines={{damage..' '..school,right='Speed 2.00'},{('(%g damage per second)'):format(damage/2)}}})
end
wand(150,40,'Fire Damage',10)
wand(151,50,'Frost Damage',20)
wand(152,50,'Fire Damage',20)
add(153,'INVTYPE_RANGEDRIGHT',{[S]=10},{subclassID=19,
 lines={{'School unavailable',right='Speed 2.00'},{'(20 damage per second)'}}})
add(154,'INVTYPE_RANGEDRIGHT',{[S]=20},{subclassID=19,
 lines={{'School unavailable',right='Speed 2.00'},{'(25 damage per second)'}}})
selected('Wands',{[18]=150},'spell')
assert(note(status(151,'mixed').paths[1],'Weapon damage type differs'))
assert(status(152,'clear_upgrade'),'single-value damage also verifies matching schools')
assert(R.SaveSet('Wands',{[18]=153}))
assert(note(status(154,'mixed').paths[1],'could not be verified'))

-- Cache notifications cover visible bag slots, their references, and reward
-- rows whose first usable link arrives through another surface.
selected('Cold loads',{[10]=100},'healing')
GameTooltip:Hide()
local bagButtons={[1]=button}
for slot=2,32 do
 bagButtons[slot]=CreateFrame('Button','ContainerFrame1Item'..slot,bag)
 bagButtons[slot]:SetID(slot)
end
bag.size=32
for slot=1,30 do
 add(600+slot,G,{[S]=20},{uncached=true})
 T.bags[0][slot]=item(600+slot)
end
T.bags[0][31],T.bags[0][32]=item(102),item(100)
ContainerFrame_Update(bag)
assert(not button.advice and bagButtons[31].advice and not bagButtons[32].advice)
local readsBySlot={}
local rawGetContainerItemLink=GetContainerItemLink
function GetContainerItemLink(bagID,slot)
 readsBySlot[slot]=(readsBySlot[slot]or 0)+1
 return rawGetContainerItemLink(bagID,slot)
end
local newRewardAdvice
local refreshAdvice=T.E.RefreshGearAdvice
T.E.RefreshGearAdvice=function()
 refreshAdvice()
 local _,link=GetItemInfo(700)
 if link then newRewardAdvice=M.ItemComparisonStatus(link)end
end
add(700,G,{[S]=37},{uncached=true})
before=sharedRefreshes
local function activeUpdates()
 local count=0
 for _,frame in ipairs(T.frames)do if frame:GetScript('OnUpdate')then count=count+1 end end
 return count
end
local updatesBefore=activeUpdates()
for slot=1,30 do
 items[600+slot].uncached=nil
 driver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',600+slot,true)
end
items[700].uncached=nil
driver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',700)
driver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',700,true)
assert(next(readsBySlot)==nil and sharedRefreshes==before)
assert(activeUpdates()==updatesBefore+1,'one update is scheduled for the batch')
T.advanceFrames(.05)
assert(next(readsBySlot)==nil and sharedRefreshes==before)
T.advanceFrames(.05)
for slot=1,30 do assert(bagButtons[slot].advice and readsBySlot[slot]==1)end
assert(not readsBySlot[31]and not readsBySlot[32],'warm slots are left alone')
assert(sharedRefreshes==before+1 and newRewardAdvice=='clear_upgrade','one refresh retries a newly available reward link')
assert(activeUpdates()==updatesBefore,'the one-shot handler detaches after flushing')
T.advanceFrames(1)
assert(sharedRefreshes==before+1,'the batch stops when the queued items have been handled')

add(701,G,{[S]=15},{uncached=true})
assert(R.SaveSet('Cold loads',{[10]=701}))
assert(not button.advice and not bagButtons[31].advice)
items[701].uncached=nil
readsBySlot={}
driver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',701,false)
T.advanceFrames(.1)
assert(not button.advice and next(readsBySlot)==nil,'failed notifications do not trigger a repaint')
driver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',701,true)
T.advanceFrames(.1)
assert(button.advice and bagButtons[31].advice and not bagButtons[32].advice,
 'loading a reference invalidates the bag comparisons that depend on it')
assert(not T.moves,'comparison leaves equipment and bags untouched')

print('Gear Rack comparison covers reference sets, worn gear, roles, restrictions, paired slots, weapons, tooltips, caches, and bag advice')

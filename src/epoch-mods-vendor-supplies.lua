do
local E=EpochModsStormscion
local B=E.Bags
local Q,S=B and B.QoL,E.CPA and E.CPA.schemas.bags
if not Q or not S then return end

local professionSpells={
 [129]=3273,[164]=2018,[165]=2108,[171]=2259,[185]=2550,[186]=2575,
 [197]=3908,[202]=4036,[333]=7411,[755]=25229,[773]=45357,
}
local scanner
local function flagged(value)
 return value==true or (type(value)=='number'and value>0)
end
local function questItem(bag,slot)
 local item,id,active=GetContainerItemQuestInfo(bag,slot)
 return flagged(item)or flagged(id)or flagged(active)
end
local function usableList(config)
 local keep={[6948]=true}
 for token in tostring(config.smartKeep or''):gmatch('%d+')do keep[tonumber(token)]=true end
 for _,class in ipairs(E.ReagentCatalogue or{})do
  for _,item in ipairs(class[3])do keep[item[1]]=true end
 end
 return keep
end
local function number(value)
 return value and tonumber((value:gsub(',','')))
end
local function foodEffect(link)
 if not scanner then scanner=CreateFrame('GameTooltip','StormUIVendorFoodScan',UIParent,'GameTooltipTemplate')end
 scanner:SetOwner(UIParent,'ANCHOR_NONE')
 scanner:ClearLines()
 scanner:SetHyperlink(link)
 local use,extra
 for i=2,scanner:NumLines()do
  local text=_G['StormUIVendorFoodScanTextLeft'..i]
  local v=text and text:GetText()
  if v then
   v=v:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):lower()
   local effect=v:match('^use:%s*(.+)$')
   if effect then
    extra=extra or use~=nil
    use=effect
   elseif v:find('well fed',1,true)then extra=true end
  end
 end
 scanner:Hide()
 if extra or not use then return end
 local effects=use:match('^restores (.-) over [%d%.]+ sec%.%s+must remain seated while %a+%.%s*$')
 if not effects then return end
 local health,mana=effects:match('^([%d.,]+) health and ([%d.,]+) mana$')
 return number(health or effects:match('^([%d.,]+) health$')),
  number(mana or effects:match('^([%d.,]+) mana$'))
end
local function professionRanks()
 if not GetNumSkillLines or not GetSkillLineInfo or not GetSpellInfo then return end
 local names,ranks={},{}
 local primary=(TRADE_SKILLS or'Professions'):gsub(':$','')
 local secondary=(SECONDARY_SKILLS or'Secondary Skills'):gsub(':$','')
 for i=1,GetNumSkillLines()do
  local name,header,expanded,rank=GetSkillLineInfo(i)
  if flagged(header)then
   local label=name and name:gsub(':$','')
   if (label==primary or label==secondary)and not flagged(expanded)then return end
  elseif name and type(rank)=='number'and rank>0 then names[name]=rank end
 end
 for skill,spell in pairs(professionSpells)do
  local name=GetSpellInfo(spell)
  if name and names[name]then ranks[skill]=names[name]end
 end
 return next(ranks)and ranks or nil
end
local function grayMaterials()
 local ranks=professionRanks()
 if not ranks then return end
 if not E.ProfessionTrivialRanks and LoadAddOn then LoadAddOn('StormUIProfessionData')end
 local recipes,thresholds=E.ProfessionRecipes,E.ProfessionTrivialRanks
 if not recipes or not thresholds then return end
 local gray,used={},{}
 for skill,rank in pairs(ranks)do
  for _,recipe in ipairs(recipes[skill]or{})do
   local limit=thresholds[recipe[1]]
   local status=limit and rank>=limit and gray or used
   for i=10,#recipe,2 do status[recipe[i]]=true end
  end
 end
 for id in pairs(used)do gray[id]=nil end
 return gray
end
local function isOutgrown(amount,maximum,best,percent)
 return not amount or (maximum>0 and amount*100<=maximum*percent and best>amount)
end
local function selectSlot(plan,entry)
 local bag=plan[entry.bag]
 if not bag then bag={};plan[entry.bag]=bag end
 bag[entry.slot]=entry
end
function Q.PlanSmartSales(config,explicit)
 local white=config.verifiedWhite~=false
 if not GetContainerItemQuestInfo or (not white and not config.smartFood and not config.smartMaterials)then return end
 local locale=GetLocale and GetLocale()or'enUS'
 local food=config.smartFood and (locale=='enUS'or locale=='enGB')
 local materials=config.smartMaterials and grayMaterials()
 if not white and not food and not materials then return end
 local level,hp,mp,foodClass,foodSubclass,tradeClass
 if food then
  level,hp=UnitLevel('player'),UnitHealthMax('player')
  mp=UnitPowerMax and UnitPowerMax('player',0)
   or (UnitPowerType and UnitPowerType('player')==0 and UnitManaMax and UnitManaMax('player'))or 0
  foodClass,foodSubclass=select(6,GetItemInfo(117))
  foodClass,foodSubclass=foodClass or'Consumable',foodSubclass or'Food & Drink'
 end
 if materials then
  tradeClass=select(6,GetItemInfo(2589))
  if not tradeClass and (locale=='enUS'or locale=='enGB')then tradeClass='Trade Goods'end
 end
 local cap=(tonumber(config.smartSilver)or 10)*100
 local percent=tonumber(config.smartPercent)or 25
 local gap=tonumber(config.smartLevelGap)or 10
 local keep=usableList(config)
 local plan,candidates,effects={},{},{}
 local whiteClass={}
 local bestHealth,bestMana=0,0
 for bag=0,NUM_BAG_SLOTS or 4 do
  for slot=1,GetContainerNumSlots(bag)do
   local texture,count,locked,quality,readable,lootable,link=GetContainerItemInfo(bag,slot)
   if texture and type(count)=='number'and count>0 and not flagged(locked)and not flagged(lootable)
    and (not quality or quality<=1)then
    link=link or GetContainerItemLink(bag,slot)
    local id=type(link)=='string'and tonumber(link:match('item:(%d+)'))
    if id and not explicit[id]and white and not keep[id]and not flagged(readable)
     and B.VerifiedWhiteVendorPrice(id,link,whiteClass)then
     if not questItem(bag,slot)then selectSlot(plan,{bag=bag,slot=slot,count=count,link=link,verifiedWhite=true})end
    elseif id and not explicit[id]and (food or materials)then
     local name,_,rarity,_,required,class,subclass,_,_,_,price=GetItemInfo(link)
     if name and rarity==1 and not questItem(bag,slot)then
      local cheap=not keep[id]and type(price)=='number'and price>0 and price*count<=cap
      if food and foodClass and foodSubclass and class==foodClass and subclass==foodSubclass
       and type(required)=='number'and required<=level then
       local effect=effects[link]
       if not effect then
        local health,mana=foodEffect(link)
        effect={health,mana}
        effects[link]=effect
       end
       local health,mana=effect[1],effect[2]
       bestHealth=math.max(bestHealth,health or 0)
       bestMana=math.max(bestMana,mana or 0)
       if cheap and (health or mana)and level-math.max(1,required)>=gap then
        candidates[#candidates+1]={bag=bag,slot=slot,count=count,link=link,health=health,mana=mana}
       end
      elseif cheap and materials and tradeClass and class==tradeClass and materials[id]then
       selectSlot(plan,{bag=bag,slot=slot,count=count,link=link})
      end
     end
    end
   end
  end
 end
 for _,entry in ipairs(candidates)do
  if isOutgrown(entry.health,hp,bestHealth,percent)and isOutgrown(entry.mana,mp,bestMana,percent)then
   selectSlot(plan,entry)
  end
 end
 return plan
end
function Q.CanSellSupply(plan,bag,slot,count,locked)
 local entry=plan and plan[bag]and plan[bag][slot]
 if not entry or count~=entry.count or flagged(locked)or GetContainerItemLink(bag,slot)~=entry.link or questItem(bag,slot)then return end
 if entry.verifiedWhite then
  local config=E.Settings('bags').vendorSell
  if not config or config.verifiedWhite==false then return end
  local _,_,_,_,readable,lootable=GetContainerItemInfo(bag,slot)
  if flagged(readable)or flagged(lootable)then return end
 end
 return true
end

for _,section in ipairs(S.sections)do
 if section.id=='sell'then
  local active={key='vendorSell.enabled',equals=true}
  local food={key='vendorSell.smartFood',equals=true}
  local function visible()
   local config=E.Settings('bags').vendorSell
   return config and config.enabled
  end
  local function smartVisible()
   local config=E.Settings('bags').vendorSell
   return config and (config.smartFood or config.smartMaterials)
  end
  local function keepVisible()
   local config=E.Settings('bags').vendorSell
   return config and (config.verifiedWhite~=false or config.smartFood or config.smartMaterials)
  end
  local fields={
   {key='vendorSell.verifiedWhite',label='Sell verified white junk',type='toggle',default=true,visibleWhen=active,
    tooltip='Sell common items on the verified vendor-junk list. Profession tools, reagents, consumables, equipment and quest items stay in your bags.'},
   {key='vendorSell.smartFood',label='Sell outgrown food and water',type='toggle',default=false,visibleWhen=active,
    tooltip='Sell cheap plain food and water below both thresholds when you carry a stronger replacement. Buff food is kept.'},
   {key='vendorSell.smartMaterials',label='Sell mats for gray recipes',type='toggle',default=false,visibleWhen=active,
    tooltip='Sell cheap trade goods when every recorded recipe in your trained professions that uses them has gone gray. Keep the profession headers expanded on the Skills tab.'},
   {key='vendorSell.smartPercent',label='Restores at most (% of max)',type='number',min=1,max=100,step=1,default=25,visibleWhen=food,visible=visible},
   {key='vendorSell.smartLevelGap',label='Levels above the item',type='number',min=0,max=60,step=1,default=10,visibleWhen=food,visible=visible},
   {key='vendorSell.smartSilver',label='Smart sale limit per stack (silver)',type='number',min=0,max=1000,step=1,default=10,visibleWhen=active,visible=smartVisible},
   {key='vendorSell.smartKeep',label='Keep from optional sales (item IDs)',type='text',maxLetters=600,default='',validate=Q.ValidateIDs,visibleWhen=active,visible=keepVisible},
  }
  for _,field in ipairs(fields)do table.insert(section.fields,#section.fields,field)end
  break
 end
end
end

-- The tab is a view over the existing profile groups. Each moved control
-- still uses its original module, reset function and apply lifecycle.
local E=EpochModsStormscion
local C,A=E.CPA,E.Automation
if not A or not C or not C.schemas or not C.RegisterModule then return end
local schema={title='Automation',noMaster=true,collapsibleSections=true,hideActions=true,focusSections=true,sections={},
 description='Bag sorting, consumable macros, merchant actions, reagent restocking, and quest and dialogue shortcuts.'}
local function add(section)
 schema.sections[#schema.sections+1]=section
end
local function move(owner,id,icon,columns)
 local source=C.schemas[owner]and C.schemas[owner].sections
 if not source then return end
 for i,section in ipairs(source)do
  if section.id==id then
   table.remove(source,i);section.icon=icon;section.columns=columns
   for _,field in ipairs(section.fields)do field.module=owner end
   add(section)
   return
  end
 end
end
local bags=C.schemas.bags
for _,section in ipairs(bags and bags.sections or{})do
 for i,field in ipairs(section.fields)do
  if field.key=='autoSort'then
   table.remove(section.fields,i);field.module='bags'
   add({id='autoSort',title='Bag and bank sorting',icon='INV_Misc_Bag_08',columns=1,fields={field}})
   break
  end
 end
end
move('bags','fastloot','INV_Misc_LuckyMoneyEnvelope',2)
move('gameplay','quests',[[Interface\GossipFrame\AvailableQuestIcon]],3)
move('gameplay','gossip',[[Interface\GossipFrame\GossipGossipIcon]],1)
move('bags','sell','INV_Misc_Coin_01',2)
move('bags','repair','Trade_BlackSmithing',3)

function A.Open()
 E.OpenConfig()
 E.configWindow.SelectTab(15)
end
for _,owner in ipairs({'bags'})do
 local module,source=C.modules[owner],C.schemas[owner]
 if module and source then
  module.OpenAutomation=A.Open
  source.sections[#source.sections+1]={id='automationLink',title='Automation',icon='INV_Misc_Gear_01',fields={
   {type='action',label='Open Automation settings',method='OpenAutomation'},
  }}
 end
end

local playerClass=UnitClass and select(2,UnitClass('player'))
for _,entry in ipairs(E.ReagentCatalogue)do
 local class,name,items=entry[1],entry[2],entry[3]
 if class==playerClass then
  add({id='restocking',title='Reagent restocking',icon='INV_Misc_Candle_02',columns=2,fields={
   {key='restock.enabled',label='Restock reagents at merchants',type='toggle',default=false,
    tooltip='At the next vendor, buy supplies for the highest learned ranks of your class spells. Hold Shift when opening a vendor to skip restocking, junk sales and repairs.'},
   {key='restock.reserve',label='Keep at least (gold)',type='number',min=0,max=10000,step=1,default=5,
    tooltip='Keeps this amount in your purse after purchases. Uses the current vendor price, including discounts.'},
   {type='action',label='Reset defaults',method='ResetRestocking',
    tooltip='Turn off restocking, restore the 5g reserve, and reset every item to one stack.'},
  }})
  local classIcons={DEATHKNIGHT='Spell_Deathknight_ClassIcon',DRUID='Spell_Nature_Regeneration',MAGE='Spell_Frost_IceStorm',
   PALADIN='Spell_Holy_HolyBolt',PRIEST='Spell_Holy_PowerWordShield',ROGUE='Ability_Stealth',
   SHAMAN='Spell_Nature_Lightning',WARLOCK='Spell_Shadow_ShadowBolt'}
  local fields={}
  for _,item in ipairs(items)do
   local key='restock.items.'..item[1]
   fields[#fields+1]={key=key..'.enabled',label=item[2],itemID=item[1],type='toggle',default=true,
    tooltip='Restock '..item[2]..' when the character has learned a spell that uses it.'}
   fields[#fields+1]={key=key..'.stacks',type='integer',label='Stacks',suffix='× stacks',min=1,max=10,step=1,default=1,
    tooltip='Target number of carried stacks of '..item[2]..'. Purchases follow the vendor bundle size.'}
  end
  local coords=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  local icon=coords and [[Interface\Glues\CharacterCreate\UI-CharacterCreate-Classes]] or classIcons[class]
  local columns={3,2}
  add({id='reagents'..class,title=name..' reagents',icon=icon,iconCoords=coords,columns=columns,detailColumns=columns,
   collapsible=true,fields=fields})
  break
 end
end
C.RegisterModule('automation',A,schema)
if E.Profiles then E.Profiles.RegisterDefaults('automation',{restock={enabled=false,reserve=5,items={}}})end

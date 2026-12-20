-- Bag feature settings and configuration.
local E=EpochModsStormscion
local C=E and E.CPA
local B=E and E.Bags
local M=E and E.FeatureSettings
if not B or not C or not M then return end
local Q={};B.QoL=Q
local function flag(s,key,default)return M.On(s,key,default)end
M.Register('bags','vendorSell',function(s)
 return{enabled=flag(s,'AutoSellJunk'),summary=flag(s,'AutoSellShowSummary',true),exclude=tostring(s.AutoSellExcludeList or''),
  verifiedWhite=true,smartFood=false,smartMaterials=false,smartPercent=25,smartLevelGap=10,smartSilver=10,smartKeep=''}
end)
M.Register('bags','vendorRepair',function(s)return{enabled=flag(s,'AutoRepairGear'),summary=flag(s,'AutoRepairShowSummary',true)}end)
M.Register('bags','fastLoot',function(s)return{enabled=flag(s,'FasterLooting'),inventorySound=tonumber(s.FullInvSound)or 1}end)
M.Register('bags','search',function(s)return{enabled=flag(s,'ShowBagSearchBox')}end)
local function active(key)return E.ModuleEnabled('bags')and M.CanOwn()and M.Group('bags',key).enabled end
Q.Active=active
function Q.ValidateIDs(text)
 text=tostring(text or'');if text:find('[^%d%s,;]')then return nil,'Use item IDs separated by spaces or commas.'end
 local values,seen={},{};for token in text:gmatch('%d+')do local id=tonumber(token);if id<1 or id>2147483647 then return nil,'Enter valid positive item IDs.'end;if not seen[id]then seen[id]=true;values[#values+1]=tostring(id)end end
 return table.concat(values,', ')
end
local apply=B.ApplySettings
B.ApplySettings=function(...)local result,message=apply(...);if Q.ApplySettings then Q.ApplySettings()end;return result,message end
local schema=C.schemas.bags
schema.title='Bags';schema.collapsibleSections=true;schema.sectionColumns=2
schema.description='Hold Shift at a merchant to skip selling and repairs. Search includes open bags and bank storage. Bag and bank sorting remain separate.'
local function section(id,title,fields)for i=#schema.sections,1,-1 do if schema.sections[i].id==id then table.remove(schema.sections,i)end end;table.insert(schema.sections,1,{id=id,title=title,fields=fields})end
local function toggle(key,label,when)return{key=key,label=label,type='toggle',visibleWhen=when}end
local function enabled(key)return{key=key..'.enabled',equals=true}end
local function reset(key,label)
 local method='Reset'..key;B[method]=function()return M.Reset('bags',key)end
 return{type='action',label=label or'Reset defaults',method=method,tooltip='Restore the default switch and settings for this feature.'}
end
section('search','Backpack search',{{key='search.enabled',label='Search bags and bank',type='toggle',
 tooltip='Combine item names and filters such as #bank #mats silk. Hover the search box for all filters. Escape clears the search.'},reset('search')})
section('fastloot','Fast auto-loot',{toggle('fastLoot.enabled','Fast auto-loot'),{key='fastLoot.inventorySound',label='Inventory-full sound',type='range',min=0,max=3,step=1,valueLabels={[0]='Off',[1]='Default',[2]='Gnome',[3]='Dwarf'},onChange=function(value)if Q.PreviewInventorySound then Q.PreviewInventorySound(value)end end,visibleWhen=enabled('fastLoot')},reset('fastLoot')})
section('repair','Repairs',{toggle('vendorRepair.enabled','Repair at merchants'),toggle('vendorRepair.summary','Show repair costs in chat'),
 {type='readout',label='Last repair status',visibleWhen=enabled('vendorRepair'),
  readout=function()return Q.RepairStatus and Q.RepairStatus()or ''end},
 reset('vendorRepair')})
section('sell','Sell junk',{toggle('vendorSell.enabled','Sell junk at merchants'),toggle('vendorSell.summary','Show sale summary',enabled('vendorSell')),{key='vendorSell.exclude',label='Sale exceptions (item IDs)',maxLetters=600,tooltip='Enter item IDs separated by commas or spaces. Gray items on this list are kept, and white items on it are sold. Alt-right-click a common item in your bags to mark it for separate review at a merchant.',type='text',validate=Q.ValidateIDs,visibleWhen=enabled('vendorSell')},reset('vendorSell')})

local T=dofile('test-storm-gear-rack-fixture.lua')
local cfg={enabled=true}
T.E.Settings=function()return cfg end
T.E.CPA.RegisterModule=function()end
dofile('epoch-mods-gear-rack.lua')
dofile('epoch-mods-minimap.lua')
T.E.minimapButton=CreateFrame('Button')
local update=T.E.SetGearRackMinimapIcon
local main,badge
T.E.SetGearRackMinimapIcon=function(name,icon,queued,small)
 main,badge=icon,small
 update(name,icon,queued,small)
end
T.loadGearRack('Runtime',arg[1])
local R=T.E.GearRackRuntime
T.E.GearRack.ApplySettings()
T.inventory[16],T.inventory[1]=T.link(3001),T.link(3002)
T.bags[0]={T.link(62754),T.link(3003)}
T.items={[62754]={'Feral weapon','INVTYPE_2HWEAPON'},[3001]={'Heal weapon','INVTYPE_2HWEAPON'},
 [3002]={'Hat','INVTYPE_HEAD'},[3003]={'Helm','INVTYPE_HEAD'}}
function EquipItemByName(link,slot)
 assert(not T.combat,'insecure equip attempted during combat')
 assert(slot==16 and link==T.bags[0][1])
 T.inventory[16],T.bags[0][1]=link,T.inventory[16]
end
assert(R.SaveSet('Heal',{[16]=3001,[1]=3002},'heal-icon'))
assert(R.SaveSet('Feral',{[16]=62754,[1]=3002,[17]=0},'feral-icon'))
assert(R.BindSet('Feral','F3'))
local function press()
 local b=_G[T.bindings.F3]
 assert(b.template=='SecureActionButtonTemplate'and b.attributes.type=='macro')
 assert(b.attributes.macrotext:match('^/equipslot %[%s*combat%] 16 item:62754:'))
 assert(not b.attributes.macrotext:find(' 1 item:'))
 b:Fire('PreClick')
 assert(main=='heal-icon'and badge=='feral-icon')
end
local function secureWeapon()
 T.inventory[16],T.bags[0][1]=T.bags[0][1],T.inventory[16]
 R.driver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED',16)
 T.tick(3)
end
T.combat=true
press();secureWeapon()
assert(not R.queuedSet and R.current=='Feral'and main=='feral-icon'and not badge and not T.moves)
assert(R.previous[16]==R.ItemID(T.link(3001))and #T.messages==0)
local function reset()
 T.combat=false
 R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
 assert(R.EquipSet('Heal'));T.tick(10)
 assert(main=='heal-icon'and not badge)
end
reset()
assert(R.SaveSet('Feral',{[16]=62754,[1]=3003},'feral-icon'))
T.combat=true
press();secureWeapon()
assert(R.queuedSet and main=='heal-icon'and badge=='feral-icon')
T.combat=false;R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(1)
assert(main=='heal-icon'and badge=='feral-icon')
T.tick(5)
assert(main=='feral-icon'and not badge and not R.queuedSet and T.inventory[1]==T.link(3003))
reset()
T.combat=true;press();T.tick(80)
assert(R.queuedSet and not R.transaction)
assert(R.CancelQueuedSet()and not badge)
press()
T.combat=false;R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(8)
assert(main=='feral-icon'and not badge and not T.held)
print('PASS: F3 secure main hand, mixed set, badge lifecycle, cancellation and deferred completion')

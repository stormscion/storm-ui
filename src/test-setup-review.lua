local E=dofile('test-storm-gear-rack-fixture.lua').E
local live={itemrack={enabled=false,trinkets=true}}
function E.Settings(k)return live[k]end
function E.GetConfigDestination(id)if id=='itemrack'then return {title='Gear Rack'}end end
E.ConfigWidgets={}
dofile('epoch-mods-profiles.lua')
dofile('epoch-mods-setup.lua')
dofile('epoch-mods-setup-ui.lua')
E.ResolveProfileSettings({characters={Hero=live}},'Hero',live)
local P,S=E.Profiles,E.Setup
assert(P.BeginSetup())
function P.ApplySetup()return true end
local plan=P.PlanSetupPreset({itemrack={enabled=true,trinkets=false}},{itemrack={enabled=false,trinkets=false}},S.presetGroups,true)
local inventory
for _,section in ipairs(plan)do if section.id=='inventory'then inventory=section end end
assert(inventory.preserved==1 and S.ReviewSummary(inventory)=='Gear Rack · On')
assert(not P.ApplySetupPreset(plan,{inventory=false},'enhanced',0))
assert(not live.itemrack.enabled)
assert(P.ApplySetupPreset(plan,{inventory=true},'enhanced',0))
assert(live.itemrack.enabled and live.itemrack.trinkets)
assert(P.UndoSetupPreset()and not live.itemrack.enabled and live.itemrack.trinkets)
print('PASS: setup review, selection, custom settings and undo')

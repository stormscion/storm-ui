SlashCmdList={}
local name,realm
function UnitName()return name end
function GetRealmName()return realm end
dofile('epoch-mods-framework.lua')
local E=EpochModsStormscion
local early=E.Settings('playerframe')
local defaults={
 playerframe={enabled=false,nested={scale=0},priestRenew=true},
 interface={minimapTray=true},combatText={allPowerGains=true,powerManaNatural=false},
}
E.bundledDefaults={playerframe={enabled=true,nested={scale=100,spacing=3}}}
EpochModsStormscionDB={defaultProfile=defaults}
name,realm='Tester','Realm'
local p=E.Settings('playerframe')
assert(p~=early and not p.enabled and p.nested.scale==0 and p.nested.spacing==3)
assert(p.priestRenew==nil and defaults.playerframe.priestRenew==nil)
p.nested.scale=10
assert(E.Settings('playerframe')==p and defaults.playerframe.nested.scale==0)
assert(E.DefaultProfile('playerframe').nested.scale==0)
assert(E.DefaultProfile('missing')==nil and E.DefaultProfile('interface').minimapTray==nil)
local all=E.DefaultProfile()
assert(all.combatText.powerEnergyNatural and not all.combatText.powerManaNatural)
assert(all.combatText.allPowerGains==nil and defaults.combatText.allPowerGains)
assert(E.DefaultProfile('combatText').powerRageNatural)
local other={playerframe={priestSpiritTap=true}}
E.ResolveProfileSettings=function()return other end
assert(E.Settings('playerframe')==other.playerframe and other.playerframe.priestSpiritTap==nil)
assert(other.playerframe.nested.scale==0)
print('Settings passed early load, profile switching, migrations and default isolation')

local cfg={}
local function noop()end
function CreateFrame()return {RegisterEvent=noop,SetScript=noop}end
function GetSpellInfo(id)return tostring(id)end
EpochModsStormscion={Settings=function()return cfg end}
dofile('cpa-nameplates.lua')
local N=EpochModsStormscion.Nameplates
local role,power='NONE',3
function UnitGroupRolesAssigned(unit)if unit=='player'then return role end;return cfg.other end
function UnitClass()return 'Druid','DRUID'end
function UnitPowerType()return power end
assert(N.defaults.npTankThreat==2 and not N.TankMode(2))
power=1
local party,raid=0,0
function GetNumPartyMembers()return party end
function GetNumRaidMembers()return raid end
assert(not N.TankMode(2)and not N.TankMode(3))
party=1
assert(N.TankMode(2)and not N.TankMode(1))
role='HEALER'
assert(not N.TankMode(2)and N.TankMode(3))
power=3;role='TANK'
party,raid=0,1
assert(not N.TankMode(2))
raid=10
assert(N.TankMode(2))
role='DAMAGER'
assert(not N.TankMode(2))
role='TANK'
assert(N.TankMode(2))
local threat,combat=nil,true
function UnitExists(unit)return unit=='target'or cfg.other~=nil end
function UnitGUID(unit)return unit end
function UnitIsUnit(a,b)return a==b end
function UnitIsPlayer(unit)return unit~='target'end
function UnitAffectingCombat()return combat end
function UnitInParty()return true end
function UnitThreatSituation(unit)if unit=='player'then return threat end;return 3 end
local function color()return N.TankThreat('target','target')end
assert(not color())
threat=3
assert(color()[2]>color()[1]and not N.TankThreat('target','old'))
threat=2
assert(color()[1]>color()[2]and color()[2]>.5)
threat=1
assert(color()[1]>.9 and color()[2]<.3)
threat=0
assert(color()[1]>.9)
cfg.other='TANK'
assert(color()[3]>color()[2])
combat=false
assert(not color())
print('PASS: tank detection, threat transitions, co-tank and stale identity')

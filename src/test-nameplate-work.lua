-- Same-name enemies are common during pulls. Keep identity conservative and
-- measure the client calls made by one complete match, rather than wall time.
local function noop()end
function CreateFrame()return {RegisterEvent=noop,SetScript=noop}end
function GetSpellInfo(id)return tostring(id),nil,'spell-'..id end
function GetTime()return 12 end
local counts={visible=0,name=0,health=0,max=0,plate=0}
local function read(key)counts[key]=counts[key]+1 end
function UnitExists(unit)return unit=='target'or unit=='mouseover'end
function UnitGUID(unit)return unit=='target'and'guid-a'or'guid-b'end
function UnitName()read('name');return 'Temple Guardian'end
function UnitHealth()read('health');return 75 end
function UnitHealthMax()read('max');return 100 end
function MouseIsOver(p)return p.hover end
EpochModsStormscion={Settings=function()return {}end}
dofile(arg[1]or'cpa-nameplates.lua')
local N=EpochModsStormscion.Nameplates
local plates={}
for i=1,80 do
 local p={shown=i<=40,hover=i==2,alpha=i==1 and 1 or .5}
 function p:IsShown()read('visible');return self.shown end
 function p:GetAlpha()return self.alpha end
 function p:GetText()read('plate');return self.label or '|cffffbb11Temple Guardian|r'end
 function p:GetValue()return self.hp or 75 end
 function p:GetMinMaxValues()return 0,100 end
 plates[i]=p;N.plates[p]={plate=p,name=p,health=p}
end
N.Resolve()
assert(N.visible==40 and N.associated==2 and N.plates[plates[1]].guid=='guid-a'and N.plates[plates[2]].guid=='guid-b')
print(('80 plates, 40 shown: %d visibility, %d name, %d health, %d max, %d plate text reads'):format(
 counts.visible,counts.name,counts.health,counts.max,counts.plate))
if not arg[1]then
 assert(counts.visible==80 and counts.name==2 and counts.health==2 and counts.max==2 and counts.plate<=40)
end
plates[3].alpha=1;plates[2].hover=false;N.Resolve()
assert(N.associated==0 and N.ambiguous>0,'duplicate names must stay ambiguous')
plates[3].hp=10;N.Resolve()
assert(N.associated==1 and N.plates[plates[1]].guid=='guid-a')
plates[1].label='New mob';N.Resolve()
assert(N.associated==0 and not N.plates[plates[1]].guid,'pooled name rebound')
plates[1].label=nil;plates[2].hover=true;N.Resolve()
plates[1].shown=false;plates[2].shown=false;N.Resolve()
assert(N.visible==38 and not N.plates[plates[1]].guid and not N.plates[plates[2]].guid)
for _,p in ipairs(plates)do p.shown=false end
N.Resolve();assert(N.visible==0 and N.associated==0)
plates[1].shown=true;plates[1].hp=75
assert(N.NoteCast(0,'SPELL_CAST_START','guid-a','Temple Guardian',0,0,0,0,123,'Bolt'))
local rec=N.plates[plates[1]];rec.currentCastIconPath='spell-123'
assert(N.CastHint(rec)=='Bolt')
plates[2].shown=true
assert(not N.CastHint(rec),'a new duplicate must invalidate an old cast hint immediately')
print('PASS: nameplate matching, visibility, stale identities and ambiguous casts')

local now,rows,reads=10,{},0
function GetTime()return now end
function GetSpellInfo()end
function UnitGUID()return 'player' end
function UnitDebuff(_,i)
 local a=rows[i]
 if a then return a.name or 'Unknown',nil,'icon',a.count,nil,5,a.finish or 15,nil,nil,nil,a.id end
end
local function noop()end
function CreateFrame(kind,name)
 if kind=='Frame'then return {SetScript=noop}end
 assert(kind=='GameTooltip')
 local line={}
 _G[name..'TextLeft2']=line
 function line:GetText()return self.text end
 return {SetOwner=noop,ClearLines=noop,Hide=noop,NumLines=function()return 2 end,
  SetUnitDebuff=function(_,unit,i)assert(unit=='player');reads=reads+1;line.text=rows[i].text end}
end
EpochModsStormscion={CPA={modules={}}}
dofile('epoch-mods-alerts.lua')
dofile('epoch-mods-control-auras.lua')
dofile('epoch-mods-alerts-engine-owned.lua')
local A=EpochModsStormscion.Alerts
local engine=A.CreateEngine()
engine.Settings=A.Copy(A.seed)
local tracker=engine.Modules.LossOfControlTracker
tracker:Init()
local api=engine.API.C_LossOfControl
local function check(kind)
 tracker:UNIT_AURA('player')
 local e=api.GetActiveLossOfControlData(1)
 assert((e and e.locType)==kind,tostring(kind))
 if e then assert(e.timeRemaining==5 and e.iconTexture=='icon'and e.spellID==rows[1].id)end
end
for _,id in ipairs({11020,22692,34885,46288})do
 rows={{id=id,name='Petrify'}};check('STUN')
end
assert(reads==0)
rows={};check(nil)
for kind,status in pairs(A.StatusNames)do
 rows={{id=999999,text=status..'.\nDamage increased.'}}
 check(kind~='SCHOOL_INTERRUPT'and kind or nil)
 local before=reads;tracker:UNIT_AURA('player');assert(reads==before)
 rows={};check(nil)
end
rows={{id=45524,text='Movement speed reduced. Immune to stuns. Chance to stun.'}}
check(nil)
rows={{id=999999}};check(nil)
rows[1].text='|cffffffffYou are stunned for 5 seconds.|r';check('STUN')
engine.Settings.displayTypeByKind.STUN=0;check(nil)
engine.Settings.customAuras[999999]='ROOT';check('ROOT')
now=15;check(nil)
print('PASS: control spell variants, tooltip detection, filters, caching and expiry')

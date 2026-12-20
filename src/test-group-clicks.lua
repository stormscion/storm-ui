local E={GroupFrames={}}
EpochModsStormscion=E
local noop=function()end
function CreateFrame()return {SetScript=noop}end
-- A loaded secure unit button must still target and open the unit menu with no modifier.
dofile('epoch-mods-group-frames-runtime.lua')
local f={EnableMouse=noop,RegisterForClicks=noop,HookScript=noop,
 SetAttribute=function(self,k,v)self[k]=v end}
StormUIGroupUnit_Load(f)
assert(f['*type1']=='target'and f['*type2']=='menu')
local seen={}
for _,click in ipairs(E.GroupFrames.ClickBindings)do
 assert(not seen[click.key]and not seen[click.action])
 seen[click.key],seen[click.action]=true,true
end
assert(#E.GroupFrames.ClickBindings==10 and seen.type3 and seen['alt-type3']and seen['shift-type1'])
assert(not seen.type1 and not seen.type2)
local combat,learned=false,true
function InCombatLockdown()return combat end
function GetSpellInfo(id)assert(id==123);return 'Renew'end
E.SpellRules={Spellbook=function()return {}end,Active=function()return 'PRIEST'end,
 Known=function()return learned end}
local rule={id=123,provider='PRIEST'}
local cfg={bindings={['3']=rule,ctrl3=rule,alt1=rule,shift1={id=123,provider='DRUID'}}}
local refresh=E.GroupFrames.RefreshClickBindings
refresh(cfg,true)
assert(f.type3=='spell' and f.spell3=='Renew' and f['ctrl-spell3']=='Renew')
assert(f['alt-type1']=='spell' and not f['shift-spell1'])
combat=true
refresh({},false)
assert(f.type3=='spell')
combat,learned=false,false
refresh(cfg,true)
assert(not f.type3 and not f['alt-spell1'] and f['*type1']=='target')

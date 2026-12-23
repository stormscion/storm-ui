-- Reuse the native frame and binding mocks without loading the Gear Rack runtime.
local h=dofile('test-storm-gear-rack-fixture.lua')
local E=h.E
local function noop()end
local T={ready=true,cfg={missing={enabled=true}},learnedSpells={},order={missing={}},models={missing={}},
 groups={},Render=noop,Fail=noop}
E.CPA.schemas.interface={sections={}}
E.PlayerAuras={Trackers=T}
E.Interface={RegisterSurfaceApply=noop}
E.ModuleEnabled=function(module)return module=='auras'end
local focus,saveFailed
function GetMouseFocus()return focus end
function GetCurrentBindingSet()return 2 end
function SetBinding(key,command)
 assert(not h.combat)
 h.nativeBindings[key]=command
 return true
end
function SaveBindings(set)assert(set==2);return not saveFailed end
function GetBindingKey(command)
 for key,action in pairs(h.nativeBindings)do if command==action then return key end end
end
function RegisterStateDriver(button)button:Show()end
function UnregisterStateDriver()end
local ignored,auras,range,usable,cooldown={},{},{},{},{}
function T.BuffRecipientIgnored(model,guid)return ignored[guid]==model end
function UnitGUID(unit)return unit..'-guid'end
function UnitExists(unit)return unit~='party3'end
function UnitBuff(unit,i)
 if auras[unit]and i==1 then return auras[unit],nil,nil,nil,nil,nil,0 end
end
function IsSpellInRange(_,_,unit)return range[unit]and 1 or 0 end
function IsUsableSpell(index)return usable[index]~=false,usable[index]==false end
function GetSpellCooldown(index)if cooldown[index]then return 9,30,1 end;return 0,0,1 end
local function spell(id,name)
 local model={id=id,name=name,item={},icon='icon'..id,group='missing',names={[name]=true}}
 T.models.missing[id]=model
 table.insert(T.order.missing,model)
 T.learnedSpells[name]={name=name,index=id+1000}
 return model
end
local mark=spell(1126,'Mark of the Wild')
local thorns=spell(467,'Thorns')
local third=spell(777,'Extra')
local disabled=spell(778,'Disabled');disabled.item.enabled=false
local unknown=spell(779,'Not learned');T.learnedSpells[unknown.name]=nil
table.insert(T.order.missing,1,{weaponSlot=16,item={}})
h.nativeBindings={}
dofile('cpa-aura-tracker-clicks.lua')
dofile('epoch-mods-action-bindings.lua')
T.SyncCastButtons()
local function press(id,expected,modifier)
 local button=assert(_G['StormUIAutoBuff'..id])
 local function resolve(name)
  local attrs=button.attributes
  return attrs[(modifier or '')..name..'1'] or attrs['*'..name..'1']
 end
 assert(button.template=='SecureActionButtonTemplate'and resolve('type')=='macro')
 button:Fire('PreClick','LeftButton')
 assert(resolve('macrotext')==expected,tostring(resolve('macrotext'))..' expected '..tostring(expected))
 button:Fire('PostClick','LeftButton')
 assert(not resolve('macrotext'))
end
local markCmd,thornCmd='CLICK StormUIAutoBuff1126:LeftButton','CLICK StormUIAutoBuff467:LeftButton'
local selfMark,selfThorn,extra='/cast [nocombat,target=player] Mark of the Wild','/cast [nocombat,target=player] Thorns','/cast [nocombat,target=player] Extra'
assert(#T.BuffBindings()==3 and not T.BuffBinding(disabled.id))
assert(E.Interface.StartQuickBind(),'Bind Mode should work with only the aura module enabled')
local editor=StormUIQuickBinding
local function hover(id)
 for _,frame in ipairs(h.frames)do
  if frame.stormBuffID==id and frame.number and frame:IsVisible()then
   focus=frame;editor:Fire('OnUpdate',.06);return
  end
 end
 error('missing buff button '..id)
end
hover(467)
assert(editor.keyboard and editor.message:GetText():find('Thorns',1,true))
h.shift=true;editor:Fire('OnKeyDown','T');h.shift=nil
assert(h.nativeBindings['SHIFT-T']==thornCmd)
for _,model in ipairs({mark,thorns,third,disabled,unknown})do model.active=true;model.selfMissing=true end
press(467,nil) -- editor active
editor:Fire('OnKeyDown','ESCAPE')
for _,prefix in ipairs({'','shift-','ctrl-','alt-','alt-ctrl-shift-'})do
 press(467,selfThorn,prefix) -- own spell beats earlier tracker entries
end
auras.player='Thorns';press(467,selfMark) -- aura landed before the tracker scan
auras.player=nil;thorns.active=false;press(467,selfMark)
T.groups.missing=CreateFrame('Frame',nil,UIParent)
local holder=T.groups.missing
local icon=CreateFrame('Button',nil,holder);icon.model=mark
holder.buttons={icon};holder.display={mark}
T.SyncCastButtons()
assert(E.Interface.StartQuickBind())
focus=T.castButtons[1];editor:Fire('OnUpdate',.08)
h.nativeBindings.F='JUMP';editor:Fire('OnKeyDown','F')
assert(h.nativeBindings.F=='JUMP')
editor:Fire('OnKeyDown','ENTER')
assert(h.nativeBindings.F==markCmd,'can bind a visible reminder after confirming the conflict')
editor:Fire('OnKeyDown','ESCAPE')
press(467,extra) -- Mark belongs to F
press(1126,selfMark)
mark.active=false;thorns.active=true
icon.model=thorns;holder.display={thorns}
T.SyncCastButtons()
assert(focus.stormBuffID==467 and h.nativeBindings.F==markCmd)
press(1126,extra);press(467,selfThorn)
third.active=false;press(1126,nil)
third.active=true
cooldown[1467]=true;press(467,extra);cooldown[1467]=nil
usable[1467]=false;press(467,extra);usable[1467]=nil
thorns.selfMissing=false;thorns.partyNames=thorns.names
thorns.coverage={targets={{unit='party1',guid='party1-guid'},{unit='party2',guid='party2-guid'}}}
range.party2=true
press(467,'/cast [nocombat,target=party2] Thorns')
ignored['party2-guid']=thorns;press(467,extra);ignored['party2-guid']=nil
auras.party2='Thorns';press(467,extra);auras.party2=nil
thorns.coverage.targets[2].guid='former-member';press(467,extra)
thorns.coverage=nil;thorns.selfMissing=true
T.previewUntil=100;press(467,nil);T.previewUntil=nil
h.combat=true;press(467,nil);h.combat=false
h.dead=true;press(467,nil);h.dead=false
T.cfg.missing.enabled=false;press(467,nil);T.cfg.missing.enabled=true
T.models.missing[467]=nil;press(467,nil);T.models.missing[467]=thorns
assert(E.Interface.StartQuickBind());hover(467)
saveFailed=true;editor:Fire('OnKeyDown','DELETE')
assert(h.nativeBindings['SHIFT-T']==thornCmd,'clearing a binding must roll back if saving fails')
saveFailed=nil;editor:Fire('OnKeyDown','DELETE')
assert(not h.nativeBindings['SHIFT-T'])
editor:Fire('OnKeyDown','ESCAPE')
press(1126,selfThorn)
-- Rebuilding the tracker or learning a higher rank keeps the native binding.
local savedButton=StormUIAutoBuff1126
T.order.missing={third,thorns,mark}
T.learnedSpells[mark.name]={name=mark.name,index=2030}
T.SyncCastButtons()
assert(StormUIAutoBuff1126==savedButton and h.nativeBindings.F==markCmd)
mark.active=true;press(1126,selfMark)
mark.active=false;press(1126,extra)
T.cfg.missing.hidden=true;press(1126,nil);T.cfg.missing.hidden=nil
third.active=false;thorns.active=false;press(1126,nil)
print('PASS: auto-buff bindings, priority and fallbacks, native conflict/save, coverage and combat guards')

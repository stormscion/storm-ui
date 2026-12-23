assert(_VERSION=='Lua 5.1')

local fixture=dofile('test-storm-gear-rack-fixture.lua')
local E=fixture.E
local F=getmetatable(UIParent).__index
function F:SetMinMaxValues()end
function F:SetJustifyV()end
function F:GetTexture()return self.texture end
function F:SetValue(value)self.value=value end
function F:GetValue()return self.value end
function F:SetGradientAlpha(...)self.gradient={...}end
function F:SetTextColor(...)self.textColor={...}end

local cfg={playerSwingPlacement=2,targetSwingPlacement=2,swingWidth=180,swingHeight=14,
 showCastSpark=false,showCastIcon=false,showLagSpark=true}
local lanes={timingGuides=true,swingColor={.8,.1,.2}}
local resource={horizontalTimers=cfg,lanes=lanes}
function E.Settings()return resource end
local guids={player='player-1',target='target-1'}
function UnitGUID(unit)return guids[unit]end
local main,off,ranged=2.5,1.5,3
function UnitAttackSpeed()return main,off end
function UnitRangedDamage()return ranged end
function UnitClass()return 'Warrior','WARRIOR'end
local cast
function UnitCastingInfo()if cast then return cast[1],nil,nil,nil,cast[2]*1000,cast[3]*1000 end end
fixture.spellNames={[75]='Auto Shot',[78]='Heroic Strike',[5019]='Shoot'}

local R={TimerLanes={keys={},Apply=function()end},IsDisplaySuspended=function()return false end}
E.Resources=R
dofile('cpa-resource-swings.lua')
dofile('cpa-horizontal-timers.lua')
local H,S=R.HorizontalTimers,R.Swings
H.LoadSettings();S.Configure();H.Apply()
local player,target=H.bars.playerSwing,H.bars.targetSwing
local function at(time)
 fixture.clock=time
 H.driver:Fire('OnUpdate')
end
local function event(kind,...)
 S.driver:Fire('OnEvent',kind,...)
end
local function log(kind,src,dst,...)
 event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),kind,guids[src],src,0,guids[dst],dst,0,...)
end
local function near(a,b)assert(math.abs(a-b)<.00001,('%s ~= %s'):format(a,b))end

at(10)
assert(not player:IsShown()and not target:IsShown(),'wait for an observed attack')
log('SWING_DAMAGE','player','target',50,0,1,0,0,0,false,false,false,false)
log('SWING_MISSED','target','player','MISS',false)
at(11)
assert(player:IsShown()and target:IsShown()and player.stormStyle and target.stormStyle)
assert(player.name.text=='Auto Attack'and player.time.text=='1.5'and player.time.textColor[3]==.63)
assert(player.glass[1]:IsShown()and player.trim.bezel:IsShown()and player.trim.icon:IsShown())
assert(player.trim.divider:IsShown()and player.trim.edge:IsShown()and player.spark:IsShown()and not player.lag)
near(player:GetValue(),.4)
local start,finish=player.iconSpace,player:GetWidth()-player.inset
near(player.sparkAt,start+(finish-start)*.4)
near(player.zone.left,finish-(finish-start)*.3/2.5)
assert(S.player.main.expires==12.5 and S.target.main.expires==12.5)

cfg.swingStyle=1;H.Apply();at(11)
assert(not player.stormStyle and not target.stormStyle and player.name.text==''and player.time.text=='2')
assert(not player.glass[1]:IsShown()and not player.trim.bezel:IsShown()and not player.trim.edge:IsShown())
assert(player.spark.texture==[[Interface\CastingBar\UI-CastingBar-Spark]] and player.spark:IsShown())
near(player:GetValue(),.4)
assert(S.player.main.expires==12.5 and S.target.main.expires==12.5)

cfg.swingStyle=2;H.Apply()
assert(H.SetLayoutPreview(true)and player.name.text=='Auto Attack'and player.trim.bezel:IsShown())
near(player:GetValue(),.62)
H.SetLayoutPreview(false);at(11)
near(player:GetValue(),.4)
assert(S.player.main.expires==12.5 and S.target.main.expires==12.5)

log('SWING_MISSED','player','target','MISS',true)
assert(S.player.main.expires==12.5,'offhand still leaves mainhand by itself')
main=2;event('UNIT_ATTACK_SPEED','player');at(11)
near(S.player.main.expires,12.2);near(player:GetValue(),.4)
log('SWING_MISSED','target','player','PARRY',true)
near(S.player.main.expires,11.4)
at(11.41)
near(player:GetValue(),1)
assert(player:IsShown()and player.time.text==''and not player.spark:IsShown()and not player.trim.edge:IsShown())
assert(player.zone.right==0,'ready hides the timing guide')
at(12.5)
assert(not target:IsShown(),'target stays hidden on expiry')

cast={'Fireball',12.5,14}
event('UNIT_SPELLCAST_START','player','Fireball');at(13)
assert(not player:IsShown(),'observed cast suppresses the ready display')
event('UNIT_SPELLCAST_INTERRUPTED','player','Fireball');at(13)
assert(player:IsShown()and S.player.main.expires<13)
cast={'Fireball',13,14}
event('UNIT_SPELLCAST_START','player','Fireball');at(14)
event('UNIT_SPELLCAST_SUCCEEDED','player','Fireball');at(14)
assert(S.player.main.expires==16 and player:GetValue()==0)
at(14.1)
event('UNIT_SPELLCAST_SUCCEEDED','player','Heroic Strike')
assert(S.player.main.expires==16,'instant casts do not restart the swing')
at(14.2);log('SPELL_DAMAGE','player','target',78,'Heroic Strike',1)
near(S.player.main.expires,16.2)

event('UNIT_SPELLCAST_SUCCEEDED','player','Auto Shot');at(15.2)
assert(player.name.text=='Ranged Attack'and player.trim.icon.texture==[[Interface\Icons\Ability_Marksmanship]])
near(S.player.ranged.expires,17.2)
log('RANGE_DAMAGE','player','target',75,'Auto Shot',1);at(15.2)
near(S.player.ranged.expires,17.2)
near(player:GetValue(),1/3)
event('STOP_AUTOREPEAT_SPELL');at(15.2)
assert(not player:IsShown())

log('SWING_MISSED','player','target','MISS',false);at(15.3)
assert(player:IsShown())
guids.target='target-2';event('PLAYER_TARGET_CHANGED');at(15.3)
assert(not player:IsShown()and not target:IsShown())

local style=E.CPA.schemas.horizontalBars.sections[2].fields[3]
assert(style.key=='horizontalTimers.swingStyle'and style.visible()and style.default==2)
assert(cfg.resourceStyleOverride and H.ResourceSpark(resource),'old separate swing spark retained')
R.ApplySettings=function()H.LoadSettings();return true end
assert(H.UseSharedStyle()and not cfg.resourceStyleOverride and not H.ResourceSpark(resource))
cfg.showCastSpark=true;cfg.sparkIntensity=40;cfg.timerPrecision=3
cfg.timerFontSize=11;cfg.timerOutline=3
H.LoadSettings()
local enabled,strength=H.ResourceSpark(resource)
assert(enabled and strength==.4 and H.sparkEnabled)
local size,outline,precision=H.TimerText(resource,16,'')
assert(size==11 and outline=='THICKOUTLINE'and precision==3)
local heal=H.CastPalette(false,nil,true)
local channel=H.CastPalette(true,'Arcane Missiles')
local normal=H.CastPalette(false,'Frostbolt')
assert(heal[2]>heal[1]and channel[3]>channel[1]and normal[1]>normal[3])
cfg.contextCastColors=false;lanes.separateChannelColor=true;lanes.channelColor={.12,.24,.48}
assert(H.CastPalette(true,nil,false)==lanes.channelColor)
local manual={.4,.3,.2}
assert(H.CastPalette(false,nil,false,manual,true)==manual)
H.WriteLabels(player,'Teleport: Moonglade',false,11.25)
assert(player.time.text=='11.3')
cfg.timerPrecision=2
H.WriteLabels(player,'Teleport: Moonglade',false,.7)
assert(player.time.text=='1')
print('PASS: Storm and native swing rendering, preview, timing, and observed attack lifecycle')

local sender={resources={horizontalTimers={swingStyle=1,timerOutline=3,timerFontSize=11,sparkIntensity=40,timerPrecision=3}},auras={combatTimers={timelineUpwards=true}}}
local receiver={resources={horizontalTimers={swingStyle=2}},auras={combatTimers={timelineUpwards=false}}}
local profile=sender
function E.DefaultProfile()return {}end
E.Profiles={
 LayoutContext=function()return profile,profile end,
 LayoutEditStatus=function(context)return context==profile end,
 ApplyLayoutEdits=function(_,edits)
  for _,edit in ipairs(edits)do
   local path=edit.path
   profile[path[1]][path[2]][path[3]]=edit.value
  end
  return true
 end,
}
SlashCmdList={}
dofile('epoch-mods-layout-sharing.lua')
local sharing=E.LayoutSharing
local swingCode=assert(sharing.Export('resources'))
local timelineCode=assert(sharing.Export('auras'))
assert(swingCode:find('resources.horizontalTimers.swingStyle=1',1,true))
assert(swingCode:find('resources.horizontalTimers.sparkIntensity=40',1,true))
assert(timelineCode:find('auras.combatTimers.timelineUpwards=1',1,true))
profile=receiver
for _,code in ipairs({swingCode,timelineCode})do assert(sharing.Apply(assert(sharing.Preview(code))))end
assert(receiver.resources.horizontalTimers.swingStyle==1 and receiver.auras.combatTimers.timelineUpwards==true)
assert(sharing.Undo()and receiver.auras.combatTimers.timelineUpwards==false)
assert(not sharing.Preview('SUIL1:resources;resources.horizontalTimers.swingStyle=1.5'))
print('PASS: layout sharing round-trips swing style and timeline direction')

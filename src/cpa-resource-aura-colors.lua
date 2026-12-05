-- Resources paints its own bars using the shared conditional color service.
do
local S=EpochModsStormscion.ConditionalColors
local A={};HUD.AuraColors=A
local metersOnly={'health','mana'}
local bars={health=1,mana=2,cast=3,shield=4,storedMana=5}
local transitions={health={gain={},loss={}},mana={gain={},loss={}}}
local baseColor=HUD.ResourceColor
function A.Color(kind,normal)
 return S.Color('resources',bars[kind],normal)
end
local channelColor={}
function HUD.CastBaseColor(sample)
 local lanes=db.lanes
 if not lanes or not lanes.separateChannelColor or(not sample and not(nativeUnitChannelInfo and nativeUnitChannelInfo('player')))then return db.castColor end
 local chosen=lanes.channelColor or {.25,.8,1}
 for i=1,3 do channelColor[i]=chosen[i]end
 channelColor[4]=db.castColor[4];return channelColor
end
function HUD.EffectiveCastColor()return A.Color('cast',HUD.CastBaseColor(false))end
HUD.ResourceColor=function(kind,s)
 local base=baseColor(kind,s)
 local row=transitions[kind]
 if row then
  local tint=S.Color('resources',bars[kind],base,true)
  row.active=tint~=base
  if row.active then
   for i=1,3 do row.gain[i]=tint[i]+(1-tint[i])*.28;row.loss[i]=tint[i]*.72 end
  end
 end
 return A.Color(kind,base)
end
local nativeTint=HUD.TransitionTint
function HUD.TransitionTint(kind,direction)
 local row=transitions[kind]
 return row and row.active and row[direction]or nativeTint(kind,direction)
end
function A.Paint(quiet)
 if not db or not db.enabled or HUD.IsDisplaySuspended()then return end
 for _,kind in ipairs(metersOnly)do
  local m,s=meters[kind],db[kind]
  if m and s then
   local c=HUD.ResourceColor(kind,s)
   if m.auraR~=c[1]or m.auraG~=c[2]or m.auraB~=c[3]or m.auraA~=c[4]then
    m.auraR,m.auraG,m.auraB,m.auraA=c[1],c[2],c[3],c[4]
    for _,seg in ipairs(m.segments)do
     local bar=seg.bar;bar:SetStatusBarColor(unpack(c))
     local a=pillAnimations[bar]
     if a and a.tint and a.tintDirection then a.tint=HUD.TransitionTint(kind,a.tintDirection)end
    end
   end
   if s.textInherit and not m.spiritTextActive then m.text:SetTextColor(c[1],c[2],c[3],s.textColor[4])end
   Update(kind)
  end
 end
 if HUD.Shield and HUD.Shield.RefreshColor then HUD.Shield.RefreshColor()end
 HUD.PaintCastAuraColor()
 if not quiet then HUD.UpdateHealPrediction();if wakeRuntime then wakeRuntime()end end
end
local function feedsAuras()return db and db.enabled and not HUD.IsDisplaySuspended()end
local client={feedsAuras=feedsAuras,paint=A.Paint,power=function()return selectedPowerType end,
 wake=function()if wakeRuntime then wakeRuntime()end end}
function client.hasManaReadout()
 return feedsAuras()and resourceIsDruid and selectedPowerType~=0
   and db.mana.enabled~=false and db.druidManaReadout~=false and db.statusTextInherit~=false
end
function client.has(bar)
 if bar==3 then
  local horizontal=HUD.HorizontalTimers
  local placement=horizontal and horizontal.Placement and horizontal.Placement(2)
  if placement==2 then return true end
  if not feedsAuras()then return false end
  if placement==3 then return true end
  local settings=db.horizontalTimers
  return not (settings and settings.castPlacement)and db.castEnabled~=false
 end
 if not feedsAuras()then return end
 local meter=db[bar==1 and'health'or bar==2 and'mana'or'shield']
 return meter and meter.enabled~=false
end
function A.Configure()
 S.Attach('resources',client)
end
A.BeginScan,A.Observe,A.EndScan,A.Scan=S.BeginScan,S.Observe,S.Evaluate,S.Scan
A.Animating,A.Tick=S.Animating,S.Tick
A.WatchesPower=S.WatchesPower
end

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
function HUD.MeterReadoutColor(kind,s)
 local base=kind=='shield'and s.meterColor or kind=='storedMana'and s.color or baseColor(kind,s)
 local inherit=db.statusTextInherit~=false
 local alpha=kind=='shield'and inherit and (base[4]or 1)or s.textColor[4]or 1
 if db.statusTextAuraTint then
  local tint=A.Color(kind,base)
  if tint~=base then return tint,alpha,tint end
 end
 return inherit and base or s.textColor,alpha
end
local spiritColor={1,.3,.85}
local function paintTextColor(text,color,alpha)
 if text.readoutR~=color[1]or text.readoutG~=color[2]or text.readoutB~=color[3]or text.readoutA~=alpha then
  text.readoutR,text.readoutG,text.readoutB,text.readoutA=color[1],color[2],color[3],alpha
  text:SetTextColor(color[1],color[2],color[3],alpha)
 end
end
function HUD.PaintMeterReadout(m,s)
 local color,alpha,tint=HUD.MeterReadoutColor(m.kind,s)
 local spirit=m.kind=='mana'and selectedPowerType==0 and m.spiritTextActive
 paintTextColor(m.text,spirit and (tint or spiritColor)or color,spirit and 1 or alpha)
 paintTextColor(m.alertText,tint or spirit and spiritColor or s.lowColor,spirit and 1 or s.lowColor[4]or 1)
end
local channelColor={}
function HUD.CastBaseColor(sample)
 local lanes=db.lanes
 local h=HUD.HorizontalTimers
 if h and h.CastPalette and h.config then
  local chosen=h.CastPalette(sample or HUD.castIsChannel,HUD.castSpellName,sample,db.castColor,true)
  if chosen==db.castColor then return chosen end
  for i=1,3 do channelColor[i]=chosen[i]end
  channelColor[4]=db.castColor[4]or 1;return channelColor
 end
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
local previewDirty,previewTintEnabled
local function refreshTintPreviews()
 if not previewDirty then return end
 previewDirty=nil
 if E.RefreshResourceTintPreviews then E.RefreshResourceTintPreviews()end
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
   HUD.PaintMeterReadout(m,s)
   Update(kind)
  end
 end
 if HUD.Shield and HUD.Shield.RefreshColor then HUD.Shield.RefreshColor()end
 HUD.PaintCastAuraColor()
 local tintEnabled=db.statusTextAuraTint==true
 if tintEnabled or previewTintEnabled then
  local animating=S.Animating()
  previewDirty=true
  if not tintEnabled or not animating then refreshTintPreviews();previewDirty=animating end
 end
 previewTintEnabled=tintEnabled
 if not quiet then HUD.UpdateHealPrediction();if wakeRuntime then wakeRuntime()end end
end
local function feedsAuras()return db and db.enabled and not HUD.IsDisplaySuspended()end
local client={feedsAuras=feedsAuras,paint=A.Paint,power=function()return selectedPowerType end,
 wake=function()if wakeRuntime then wakeRuntime()end end}
function client.hasManaReadout()
 return feedsAuras()and resourceIsDruid and selectedPowerType~=0
   and db.mana.enabled~=false and db.druidManaReadout~=false and db.statusTextAuraTint==true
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
A.Animating=S.Animating
function A.Tick(now)
 local animating=S.Tick(now)
 if previewDirty and not animating then refreshTintPreviews()end
 return animating
end
A.WatchesPower=S.WatchesPower
end

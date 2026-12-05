-- Optional HP/PW:S composition. Shares existing health geometry and scheduler;
-- the separate PSV settings and five timer assignments are never rewritten.
local E=EpochModsStormscion
local R=E and E.Resources
local S=R and R.Shield
local API=R and R.LaneAPI
if not S or not API then return end
local M={cells={},enabled=false};R.MergedShield=M
local function clamp(v)return math.max(0,math.min(1,v))end
local function color(t,r,g,b,a)
 if t.mergeR==r and t.mergeG==g and t.mergeB==b and t.mergeA==a then return end
 t.mergeR,t.mergeG,t.mergeB,t.mergeA=r,g,b,a;t:SetVertexColor(r,g,b,a)
end
local function source(t,bar)
 local path=bar.resourceTexture:GetTexture()
 if t.mergePath~=path then t.mergePath=path;t:SetTexture(path);t.resourceSliceSignature=nil end
end
local function hidden(t)if t:IsShown()then t:Hide()end;t.resourceSliceSignature=nil end
local function number(v,short)
 v=math.max(0,math.floor((v or 0)+.5))
 return short and v>=1000 and string.format('%.1fk',v/1000)or tostring(v)
end
function M.KeepVisible()return M.enabled and(M.unknown or(M.target or 0)>0 or(M.value or 0)>.01)end
local function sample(now)
 if not M.started then return M.value or 0,1 end
 local t=clamp((now-M.started)/M.duration);local ease=t*t*(3-2*t)
 M.value=M.from+(M.target-M.from)*ease
 local alpha=M.alphaFrom+(M.alphaTo-M.alphaFrom)*ease
 M.alpha=alpha;M.animating=t<1
 if t==1 then M.started=nil end
 return M.value,alpha
end
function M.Observe()
 if not M.enabled then return end
 local value=S.engine.GetPowerWordShieldAbsorb()
 local unknown=value==nil;value=math.max(0,tonumber(value)or 0)
 if value==M.target and unknown==M.unknown then return end
 local now=GetTime();local previous,alpha=sample(now)
 M.unknown=unknown;M.target=value;M.from=previous;M.started=now
 M.alphaFrom=alpha;M.alphaTo=value>0 and 1 or 0
 M.duration=(previous==0 or value==0)and .35 or .20;M.animating=true
 if previous==0 and value>0 then M.alphaFrom=0 end
 if M.db.segmentAnimation==false then M.value=value;M.started=nil;M.animating=false end
 API.UpdateHealth();API.Wake()
end
local function hide()
 for _,cell in pairs(M.cells)do cell.host:Hide()end
 local m=R.meters.health
 R.ClearContinuousMeter(m,'shieldLeft');R.ClearContinuousMeter(m,'shieldRight');R.ClearContinuousMeter(m,'shieldSolid')
 M.started=nil;M.animating=false;M.value=0;M.target=nil;M.unknown=false
end
local function cellFor(index,bar)
 local c=M.cells[index]
 if not c then
  c={};M.cells[index]=c
  c.host=CreateFrame('Frame',nil,bar);c.host:SetAllPoints(bar);c.host:SetFrameLevel(bar:GetFrameLevel()+1);c.host:EnableMouse(false)
  c.inner=CreateFrame('Frame',nil,c.host);c.inner:SetPoint('CENTER',bar,'CENTER',0,0)
  c.gold=c.host:CreateTexture(nil,'BACKGROUND')
  c.core=c.host:CreateTexture(nil,'ARTWORK');c.trail=c.host:CreateTexture(nil,'ARTWORK')
  c.prediction=c.host:CreateTexture(nil,'BORDER')
 end
 if not c.host:IsShown()then c.host:Show()end;return c
end
local function coreSlice(c,t,bar,from,to)
 -- Map the outer pill's cut into the inset pill, so fractional cuts remain
 -- vertically aligned even with a thick rim or reversed horizontal clipping.
 local width=bar:GetWidth();local innerWidth=c.inner:GetWidth()
 from=clamp((from*width-(width-innerWidth)/2)/innerWidth)
 to=clamp((to*width-(width-innerWidth)/2)/innerWidth)
 source(t,bar);API.DrawSlice(c.inner,t,from,to)
end
function M.Tick(now)
 if not M.enabled then return false end
 local db=M.db;local cfg=db.shield;local m=R.meters.health
 local value,alpha=sample(now)
 local preview=API.Preview()
 local maximum=preview and 6000 or math.max(0,UnitHealthMax('player')or 0)
 local current=preview and maximum*.72 or math.max(0,UnitHealth('player')or 0)
 if UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')and not preview then current=0;value=0 end
 local count=R.SegmentCount(db.segmentCount)
 local hpUnits=maximum>0 and clamp(current/maximum)*count or 0
 local shieldUnits=maximum>0 and value/maximum*count or 0
 local shieldAlpha=alpha*(cfg.opacity or 100)/100*(S.WarningOpacity and S.WarningOpacity(now)or 1)*(S.OocFactor and S.OocFactor()or 1)
 local shellFraction=math.max(.05,math.min(.5,(tonumber(cfg.shellThickness)or 15)/100))
 local col=S.Color()
 if m.continuous then
  if not M.continuous then for _,cell in pairs(M.cells)do cell.host:Hide()end end
  local width=db.health.width*.91
  local thickness=width*shellFraction
  local shield=clamp(shieldUnits/count)
  local core=math.min(shield,m.continuousValue or hpUnits/count)
  local offset=(width-thickness)/2
  R.DrawContinuousMeter(m,'shieldLeft',thickness,col,0,core,-offset,4,shieldAlpha,db.health.reverse)
  R.DrawContinuousMeter(m,'shieldRight',thickness,col,0,core,offset,4,shieldAlpha,db.health.reverse)
  local solidFrom=shellFraction==.5 and 0 or core
  if shellFraction==.5 then
   R.ClearContinuousMeter(m,'shieldLeft');R.ClearContinuousMeter(m,'shieldRight')
  end
  R.DrawContinuousMeter(m,'shieldSolid',width,col,solidFrom,shield,0,4,shieldAlpha,db.health.reverse)
 else
 if M.continuous then
  R.ClearContinuousMeter(m,'shieldLeft');R.ClearContinuousMeter(m,'shieldRight');R.ClearContinuousMeter(m,'shieldSolid')
 end
 for i,seg in ipairs(m.segments)do
  local c=M.cells[i];local bar=seg.bar
  local index=db.health.reverse and count-i or i-1
  if i<=count and shieldUnits>index then
   c=cellFor(i,bar)
   local hp=bar.resourceVisualFraction
   if hp==nil then hp=clamp(hpUnits-index)end
   local from,to=0,clamp(shieldUnits-index)
   c.from,c.to,c.hp=from,to,hp
   source(c.gold,bar);color(c.gold,col[1],col[2],col[3],shieldAlpha)
   API.DrawSlice(bar,c.gold,from,to)
   if to>0 and shellFraction<.5 then
    local w,h=bar:GetWidth(),bar:GetHeight()
    local bx,by=m.geometry.horizontal and .75 or .90625,m.geometry.horizontal and .90625 or .75
    local thickness=math.min(w*bx,h*by)*shellFraction
    if c.width~=w or c.height~=h or c.thickness~=thickness then
     c.width,c.height,c.thickness=w,h,thickness
     c.inner:SetSize(math.max(.01,w-2*thickness/bx),math.max(.01,h-2*thickness/by))
    end
    c.inner.resourceTexture=bar.resourceTexture;c.inner.resourceOrientation=bar.resourceOrientation;c.inner.resourceReverse=bar.resourceReverse
    local r,g,b,opacity=bar:GetStatusBarColor();local a=(opacity or 1)*bar.resourceTexture:GetAlpha()
    local change=bar.resourceTransition
    local boundary=change and change.tint and math.min(hp,change.baseBoundary)or hp
    color(c.core,r,g,b,a);coreSlice(c,c.core,bar,0,math.min(to,boundary))
    if change and change.tint and hp>boundary then
     local mix=change.tintMix or 0;local tint=change.tint
     color(c.trail,r+(tint[1]-r)*mix,g+(tint[2]-g)*mix,b+(tint[3]-b)*mix,a)
     coreSlice(c,c.trail,bar,boundary,math.min(to,hp))
    else hidden(c.trail)end
    -- Preserve the existing incoming-heal slice above the inset HP core.
    local pfrom,pto=bar.resourcePredictionFrom,bar.resourcePredictionTo
    if pfrom and pto then
     color(c.prediction,r,g,b,(opacity or 1)*(db.healPredictionOpacity or 35)/100)
     coreSlice(c,c.prediction,bar,pfrom,math.min(to,pto))
    else hidden(c.prediction)end
   else hidden(c.core);hidden(c.trail);hidden(c.prediction)end
  elseif c then if c.host:IsShown()then c.host:Hide()end;c.from=0;c.to=0 end
 end
 end
 M.continuous=m.continuous
 if not M.animating and value<=.01 and not M.unknown and M.wasVisible then
  M.wasVisible=false;API.UpdateHealth()
 elseif value>0 or M.unknown then M.wasVisible=true end
 -- UpdateHealth above can start the hide fade after this tick already ran
 -- TickVisibility. Keep the shared scheduler alive to finish that new fade.
 return M.animating or m.visibilityFade~=nil
end
function M.Apply()
 local cfg,db=S.GetSettings();local previous=M.enabled
 M.db=db
 M.enabled=db.enabled and db.health.enabled and cfg.enabled and cfg.displayMode==2 and S.IsActive()or false
 if not M.enabled then
  hide()
  if S.engine and S.IsActive()then S.engine.visualRoot:Show()end
  if previous then API.UpdateHealth()end
  return
 end
 local ns=S.engine
 ns.visualRoot:Hide()
 if M.hooked~=ns then
  local changed=ns.OnChanged
  ns.OnChanged=function(...)if changed then changed(...)end;if M.enabled then M.Observe()end end
  M.hooked=ns
 end
 M.RefreshColor()
 if not previous then M.value=0;M.target=nil;M.alpha=0 end
 if db.segmentAnimation==false and M.target then M.value=M.target;M.started=nil;M.animating=false end
 M.Observe();API.UpdateHealth();M.Tick(GetTime());API.Wake()
end
function M.RefreshColor()
 if not M.enabled then return end
 local cfg=M.db.shield;local col=cfg.textInherit and S.Color()or cfg.textColor
 if M.textR~=col[1]or M.textG~=col[2]or M.textB~=col[3]then
  M.textR,M.textG,M.textB=col[1],col[2],col[3]
  M.textColor=string.format('|cff%02x%02x%02x',math.floor(clamp(col[1])*255+.5),math.floor(clamp(col[2])*255+.5),math.floor(clamp(col[3])*255+.5))
  API.UpdateHealth()
 end
 M.Tick(GetTime());API.Wake()
end
function R.FormatResourceReadout(kind,value)
 if kind~='health'then return value end
 local cfg=M.db and M.db.shield
 local active=M.enabled and not cfg.hideText and((M.target or 0)>0 or M.unknown)
 local stacked=not not(active and cfg.stackedReadout~=false)
 if not active then return value end
 local short=M.db.health.abbreviatedOnly~=false or M.db.shield.abbreviated
 local shield=M.unknown and'?'or number(M.target,short)
 if stacked then return(M.textColor or'|cffffc000')..shield..'|r\n'..value end
 -- A shared k suffix is carried by the first value: 3.5k/1.3.
 if short and(M.target or 0)>=1000 and value:find('k',1,true)then shield=shield:gsub('k$','')end
 local first,rest=value:match('^([^\n]*)(.*)$')
 return first..'/'..(M.textColor or'|cffffc000')..shield..'|r'..rest
end
local apply=S.Apply
S.Apply=function(...)apply(...);M.Apply()end
local preview=R.Preview
R.Preview=function(...)local result=preview(...);M.Observe();if M.enabled then M.Tick(GetTime());API.Wake()end;return result end

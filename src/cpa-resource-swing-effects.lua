-- A restrained counterpart to the cast comet: sharp core, faint glow, short tail.
do
local E=EpochModsStormscion;local R=E and E.Resources;local L=R and R.TimerLanes
if not L then return end
local API=R.LaneAPI;local SPARK=[[Interface\CastingBar\UI-CastingBar-Spark]]
local function hide(slot)
 local fx=slot.swingFX;if fx and fx.shown then fx.host:Hide();fx.shown=false end
end
local function texture(parent)
 local t=parent:CreateTexture(nil,'OVERLAY');t:SetTexture(SPARK);t:SetBlendMode('ADD');t:Hide();return t
end
local function pool(slot)
 if slot.swingFX then return slot.swingFX end
 local host=CreateFrame('Frame',nil,slot.host);host:SetAllPoints(slot.host);host:SetFrameLevel(slot.fill.clip:GetFrameLevel()+4);host:EnableMouse(false)
 local fx={host=host,tail={}};slot.swingFX=fx
 -- Create the bright core last so it remains crisp above the softer artwork.
 fx.halo=texture(host);for i=1,3 do fx.tail[i]=texture(host)end;fx.head=texture(host)
 return fx
end
local function place(t,stroke,f,cross,along,r,g,b,alpha,center)
 local x,y
 if center then x,y=API.SparkPoint(stroke,f)else x,y=API.EdgePoint(stroke,f)end
 if not x then if t:IsShown()then t:Hide()end;return end
 if t.swingX~=x or t.swingY~=y or t.swingRoot~=stroke.root then
  t:ClearAllPoints();t:SetPoint('CENTER',stroke.root,'CENTER',x,y);t.swingX,t.swingY,t.swingRoot=x,y,stroke.root
 end
 local horizontal=stroke.bounds.horizontal;local width,height=horizontal and along or cross,horizontal and cross or along
 if t.swingWidth~=width or t.swingHeight~=height then t:SetSize(width,height);t.swingWidth,t.swingHeight=width,height end
 if t.swingR~=r or t.swingG~=g or t.swingB~=b or t.swingA~=alpha then
  t:SetVertexColor(r,g,b,alpha);t.swingR,t.swingG,t.swingB,t.swingA=r,g,b,alpha
 end
 if not t:IsShown()then t:Show()end
end
local function update(slot)
 local source=slot.playingSource or slot.source;local stroke=slot.fill
 local spark,strength=L.db and L.db.castSpark~=false,1
 if L.db and R.HorizontalTimers and R.HorizontalTimers.ResourceSpark then spark,strength=R.HorizontalTimers.ResourceSpark(L.db)end
 local wanted=L.enabled and L.db and L.db.enabled and spark and(source==9 or source==10)
  and stroke and stroke.bounds and slot.host:IsShown()and(slot.selected and not slot.selected.ready or API.Preview())
 if not wanted then hide(slot);return end
 local fx=pool(slot);local f=math.max(0,math.min(1,stroke.gate:GetValue()))
 local scale=fx.host.GetEffectiveScale and fx.host:GetEffectiveScale()or 1;scale=math.max(.01,scale)
 local px=1/scale;local width=stroke.width or L.config.width
 local alpha=L.FillOpacity(slot.key)*strength
 if fx.alpha~=alpha then fx.host:SetAlpha(alpha);fx.alpha=alpha end
 local r,g,b=stroke.laneColorR or 1,stroke.laneColorG or .15,stroke.laneColorB or .15
 place(fx.halo,stroke,f,width*1.8,7*px,r,g,b,.16,true)
 local bounds=stroke.bounds
 local length=bounds.horizontal and bounds.right-bounds.left or bounds.top-bounds.bottom
 local step=2/math.max(1,length*scale)
 for i,t in ipairs(fx.tail)do
  local at=f-i*step
  if at>=0 then place(t,stroke,at,width*(1-i*.12),3.5*px,r+(1-r)*.2,g+(1-g)*.2,b+(1-b)*.2,.23-i*.055)
  elseif t:IsShown()then t:Hide()end
 end
 place(fx.head,stroke,f,width*1.35,3*px,.85+.15*r,.85+.15*g,.85+.15*b,.72,true)
 if not fx.shown then fx.host:Show();fx.shown=true end
end
local function tick()
 for _,slot in pairs(L.slots)do if slot.fill then update(slot)end end
end
local originalTick=L.Tick
L.Tick=function(...)local alive=originalTick(...);tick();return alive end
local apply=L.Apply
L.Apply=function(...)local a,b=apply(...);tick();return a,b end
end

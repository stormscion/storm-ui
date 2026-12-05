-- A reversible additive rim matched to the active native/expanded player art.
do
local E=EpochModsStormscion;local P=E and E.PlayerFrame
if not P then return end
local F={};P.CombatGlow=F
local function yes(v)return v==true or v==1 end
local function art()
 local expanded=P.ExpandedHealth
 return expanded and expanded.active and expanded.texture or PlayerFrameTexture
end
local function stop()
 F.fighting=false
 if F.host and F.host:IsShown()then F.host:Hide()end
end
local function style()
 local source=art();if not source or not PlayerFrame then return false end
 local path=source:GetTexture();if not path then return false end
 if not F.host then
  F.host=CreateFrame('Frame',nil,PlayerFrame);F.host:SetAllPoints(PlayerFrame);F.host:EnableMouse(false)
  F.halo=F.host:CreateTexture(nil,'OVERLAY');F.rim=F.host:CreateTexture(nil,'OVERLAY')
  F.halo:SetBlendMode('ADD');F.rim:SetBlendMode('ADD')
  F.halo:SetVertexColor(1,.08,.02,.35);F.rim:SetVertexColor(1,.08,.02,.6)
  F.host:Hide()
 end
 local parent=source.GetParent and source:GetParent()or PlayerFrame
 local level=math.max(PlayerFrame:GetFrameLevel(),parent:GetFrameLevel())+1
 if F.level~=level then F.host:SetFrameLevel(level);F.level=level end
 if F.source~=source or F.path~=path then
  F.source,F.path=source,path
  F.rim:ClearAllPoints();F.rim:SetAllPoints(source)
  F.halo:ClearAllPoints();F.halo:SetPoint('TOPLEFT',source,'TOPLEFT',-1.5,1.5);F.halo:SetPoint('BOTTOMRIGHT',source,'BOTTOMRIGHT',1.5,-1.5)
  F.rim:SetTexture(path);F.halo:SetTexture(path)
  F.rim:SetTexCoord(source:GetTexCoord());F.halo:SetTexCoord(source:GetTexCoord())
 end
 return true
end
local function updateWarning(now)
 local active=false
 if F.lowEnabled and PlayerFrameFlash and PlayerFrame then
  local vehicle=PlayerFrame.state=='vehicle'or UnitHasVehicleUI and yes(UnitHasVehicleUI('player'))
  local dead=UnitIsDeadOrGhost and yes(UnitIsDeadOrGhost('player'))
  if not vehicle and not dead then
   local health,maximum=UnitHealth('player'),UnitHealthMax('player')
   active=maximum>0 and health>0 and health/maximum<.2
  end
 end
 if active~=F.lowActive then
  F.lowActive=active
  if active then F.lowStart=now end
  if P.Presentation then P.Presentation.Refresh(false)end
 end
 if not active then
  if F.lowTexture and F.lowTexture:IsShown()then F.lowTexture:Hide()end
  return
 end
 if not F.lowTexture then
  local t=PlayerFrame:CreateTexture(nil,'BACKGROUND',nil,-1)
  t:SetTexture(PlayerFrameFlash:GetTexture());t:SetAllPoints(PlayerFrameFlash)
  t:SetTexCoord(PlayerFrameFlash:GetTexCoord());F.lowTexture=t
 end
 local phase=((now-F.lowStart+.5)%1)*2
 F.lowTexture:SetAlpha((55+200*(1-math.abs(phase-1)))/255)
 if not F.lowTexture:IsShown()then F.lowTexture:Show()end
end
function F.Apply()
 F.lowEnabled=E.ModuleEnabled('playerframe')and E.Settings('playerframe').playerLowHealthPulse==true
 updateWarning(GetTime())
 F.enabled=E.ModuleEnabled('playerframe')and E.Settings('playerframe').playerCombatGlow~=false
 local vehicle=UnitHasVehicleUI and yes(UnitHasVehicleUI('player'))or PlayerFrame and PlayerFrame.state=='vehicle'
 local dead=UnitIsDeadOrGhost and yes(UnitIsDeadOrGhost('player'))
 if not F.enabled or vehicle or dead then stop();return end
 if not style()then stop();return end
 if UnitAffectingCombat then F.fighting=yes(UnitAffectingCombat('player'))
 else F.fighting=PlayerFrame.onHateList or PlayerFrame.inCombat end
 if not F.fighting then stop();return end
 if not F.host:IsShown()then F.host:Show()end
 F.Tick(GetTime())
end
function F.Tick(now)
 if F.lowEnabled then updateWarning(now)end
 if not F.enabled or not F.fighting or not F.host then return end
 if UnitIsDeadOrGhost and yes(UnitIsDeadOrGhost('player'))then stop();return end
 if not style()then stop();return end
 local t=(now%1.2)/1.2;t=1-math.abs(t*2-1);t=t*t*(3-2*t)
 local alpha=.38+.28*t
 if F.alpha~=alpha then F.host:SetAlpha(alpha);F.alpha=alpha end
end
local apply=P.ApplySettings
P.ApplySettings=function(...)local a,b=apply(...);F.Apply();return a,b end
end

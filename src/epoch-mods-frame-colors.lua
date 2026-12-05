-- Storm UI's native unit-frame colours and portrait text visibility.
do
local E=EpochModsStormscion;local C,M,P=E and E.CPA,E and E.FeatureSettings,E and E.PlayerFrame
if not C or not M or not P then return end
local N={};P.NativeAppearance=N
M.Register('playerframe','nativeAppearance',function(s)return{
 enabled=M.On(s,'ClassColFrames'),player=M.On(s,'ClassColPlayer'),target=M.On(s,'ClassColTarget'),hideHits=M.On(s,'NoHitIndicators')}
end)
local function settings()return M.Group('playerframe','nativeAppearance')end
local function owns()return E.ModuleEnabled('playerframe')and M.CanOwnFeature('framesClaimed')end
local function IsPlayer(unit)local v=UnitIsPlayer(unit);return v==true or v==1 end
local function makePlayer()
 local reference=TargetFrameNameBackground
 local frame=CreateFrame('Frame',nil,PlayerFrame)
 frame:Hide()
 frame:SetSize(reference:GetWidth(),reference:GetHeight())
 local _,_,_,x,y=reference:GetPoint()
 frame:SetPoint('TOPLEFT',PlayerFrame,'TOPLEFT',-(x or 0),y or 0)
 local background=frame:CreateTexture(nil,'BORDER')
 background:SetAllPoints(frame)
 background:SetTexture([[Interface\TargetingFrame\UI-TargetingFrame-LevelBackground]])
 frame.t=background
 return frame
end
local driver=CreateFrame('Frame');N.driver=driver
local function enabled(key)return owns()and settings()[key]end
local reactions={friendly={r=0,g=1,b=0},neutral={r=1,g=1,b=0},orange={r=1,g=.5,b=0},hostile={r=1,g=0,b=0}}
local function yes(value)return value==true or value==1 end
local function unitColor(unit)
 if unit~='player'and UnitExists and not yes(UnitExists(unit))then return end
 local key=unit=='player'and'player'or'target'
 local player=IsPlayer(unit)
 if player and enabled('enabled')and settings()[key]then
  local c=RAID_CLASS_COLORS[select(2,UnitClass(unit))];if c then return c end
 end
 local reaction=UnitReaction and UnitReaction(unit,'player')
 if not player and reaction==3 then return reactions.orange end
 if reaction and reaction<4 or(not reaction and UnitIsEnemy and yes(UnitIsEnemy('player',unit)))then return reactions.hostile end
 if player and (UnitIsPVP and yes(UnitIsPVP(unit))or UnitIsPVPFreeForAll and yes(UnitIsPVPFreeForAll(unit)))then return reactions.orange end
 if reaction==4 then return reactions.neutral end
 if reaction and reaction>4 or unit=='player'or not reaction and UnitIsFriend and yes(UnitIsFriend('player',unit))then return reactions.friendly end
end
N.UnitColor=unitColor
local nameColors={}
local function paintName(background,color)
 local record=nameColors[background]
 if not color and not(record and record.owned)then return end
 if not record then
  record={native={background:GetVertexColor()}};nameColors[background]=record
  hooksecurefunc(background,'SetVertexColor',function(_,r,g,b,a)
   if not record.writing then record.native[1],record.native[2],record.native[3],record.native[4]=r,g,b,a or 1 end
  end)
 end
 record.writing=true
 if color then background:SetVertexColor(color.r,color.g,color.b,record.native[4]or 1)
 else background:SetVertexColor(unpack(record.native))end
 record.writing=false;record.owned=not not color
end
local function paintTargets()
 local wanted=owns()
 for _,unit in ipairs({'target','focus'})do
  local background=_G[unit=='target'and'TargetFrameNameBackground'or'FocusFrameNameBackground']
  if background then paintName(background,wanted and unitColor(unit))end
 end
end
local function paintPlayer()
 if N.player and owns()then
  local c=unitColor('player');if c then N.player.t:SetVertexColor(c.r,c.g,c.b)end
 end
end
local S=E.ConditionalColors
local barColors={}
local tintBase={}
local function resolveBar(record)
 local base,native=record.base,record.native
 tintBase[1],tintBase[2],tintBase[3],tintBase[4]=base and base.r or native[1],
  base and base.g or native[2],base and base.b or native[3],native[4]
 local effective=S and record.surface and S.Color('playerframe',record.surface,tintBase)or tintBase
 return base or effective~=tintBase,effective
end
local function writeBar(bar,record)
 local owned,color=resolveBar(record)
 if owned or record.owned then
  if not owned then color=record.native end
  local r,g,b,a=bar:GetStatusBarColor()
  if r~=color[1]or g~=color[2]or b~=color[3]or (a or 1)~=color[4]then
   record.writing=true;bar:SetStatusBarColor(unpack(color,1,4));record.writing=false
  end
 end
 record.owned=not not owned
end
local function setBar(bar,base,surface)
 if not bar or not bar.GetStatusBarColor then return end
 local record=barColors[bar]
 if not record then
  if not base and not(S and surface and S.HasTint('playerframe',surface))then return end
  local r,g,b,a=bar:GetStatusBarColor()
  record={native={r,g,b,a or 1},base=base,surface=surface}
  if not resolveBar(record)then return end
  barColors[bar]=record
  hooksecurefunc(bar,'SetStatusBarColor',function(self,r0,g0,b0,a0)
   if record.writing then return end
   record.native[1],record.native[2],record.native[3],record.native[4]=r0,g0,b0,a0 or 1
   if record.owned then writeBar(self,record)end
  end)
 end
 record.base,record.surface=base,surface
 writeBar(bar,record)
end
local function updateHealthColor(unit)
  local root=unit=='player'and PlayerFrame or TargetFrame
  local bar=root and(root.healthbar or _G[unit=='player'and'PlayerFrameHealthBar'or'TargetFrameHealthBar'])
  local expanded=P.ExpandedHealth;expanded=expanded and(unit=='player'and expanded or expanded.target)
  local active=owns()
  local execute=unit=='target'and active and S and S.TargetHealthColor and S.TargetHealthColor()
  local base=execute or active and expanded and expanded.active and unitColor(unit)
  setBar(bar,base,unit=='player'and 1 or nil)
end
function N.UpdateHealthColors()
 updateHealthColor('player')
 updateHealthColor('target')
end
local function playerTint()
 N.UpdateHealthColors()
 setBar(PlayerFrame and (PlayerFrame.manabar or PlayerFrameManaBar),nil,2)
 setBar(CastingBarFrame,nil,3)
 if PlayerCastingBarFrame~=CastingBarFrame then setBar(PlayerCastingBarFrame,nil,3)end
 if P.RefreshPlayerShieldTint then P.RefreshPlayerShieldTint()end
end
local function shown(frame)return frame and (not frame.IsVisible or frame:IsVisible())end
local tintClient={paint=playerTint,paintTarget=function()updateHealthColor('target')end,
 power=function()return UnitPowerType and UnitPowerType('player')end}
function tintClient.has(bar)
 if bar==3 then return CastingBarFrame~=nil or PlayerCastingBarFrame~=nil end
 if bar==4 and (not E.ModuleEnabled('playerframe')or E.Settings('playerframe').priestAbsorbPlayer==false)then return end
 return shown(PlayerFrame)
end
local tintHooked
local function configureTint()
 if not S then return end
 if tintHooked and S.ApplyTargetHealthColor then S.ApplyTargetHealthColor()end
 if not tintHooked then
  tintHooked=true
  local function hook(frame,bar)
   if not frame then return end
   local function changed()if S.WantsSurface('playerframe',bar)then S.ApplySettings()end end
   frame:HookScript('OnShow',changed);frame:HookScript('OnHide',changed)
  end
  hook(PlayerFrame)
  S.Attach('playerframe',tintClient)
 elseif S.WantsSurface('playerframe')then
  S.ApplySettings()
 end
end
local refreshing=false
local function refresh()
 if refreshing then return end;refreshing=true
 -- FrameXML owns faction updates. Calling them during a roster transition
 -- can reach the client's selection-colour API with a stale unit.
 paintTargets();paintPlayer()
 N.UpdateHealthColors()
 refreshing=false
end
local hooked=false
function N.ApplySettings()
 if InCombatLockdown()then C.RequestApply('playerframe');return end
 if M.CanOwn()then M.Initialize('playerframe')end
 local wanted=owns()
 if not hooked and wanted then
  hooked=true
  if type(TargetFrame_CheckFaction)=='function'then hooksecurefunc('TargetFrame_CheckFaction',function()
   if not refreshing then paintTargets();N.UpdateHealthColors()end
  end)end
  if type(FocusFrame_SetSmallSize)=='function'then hooksecurefunc('FocusFrame_SetSmallSize',function()if owns()then refresh()end end)end
  for _,name in ipairs({'PlayerHitIndicator','PetHitIndicator'})do
   local region=_G[name]
   if region then hooksecurefunc(region,'Show',function(self)if enabled('hideHits')then self:Hide()end end)end
  end
 end
 if wanted and PlayerFrame and TargetFrameNameBackground then
  if not N.player then N.player=makePlayer()end
  paintPlayer()
  N.player:Show()
 elseif N.player then N.player:Hide()end
 if enabled('hideHits')then
  if PlayerHitIndicator then PlayerHitIndicator:Hide()end
  if PetHitIndicator then PetHitIndicator:Hide()end
 end
 driver:UnregisterAllEvents();driver:RegisterEvent('PLAYER_LOGIN')
 if wanted then
  for _,event in ipairs({'PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','UNIT_FACTION','UNIT_FLAGS','PLAYER_FLAGS_CHANGED','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE'})do driver:RegisterEvent(event)end
 end
 if wanted or N.applied then refresh()end
 configureTint()
 N.applied=wanted
end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_LOGIN'then N.ApplySettings()
 elseif(event~='UNIT_FACTION'and event~='UNIT_FLAGS'and event~='PLAYER_FLAGS_CHANGED')or not unit or unit=='player'or unit=='target'or unit=='focus'then refresh()end
end)
driver:RegisterEvent('PLAYER_LOGIN')
local prior=P.ApplySettings
P.ApplySettings=function(...)prior(...);N.ApplySettings()end
function P.ResetNativeAppearance()return M.Reset('playerframe','nativeAppearance')end
local fields=C.schemas.playerframe.sections[1].fields
for _,field in ipairs({
 {key='nativeAppearance.enabled',type='toggle',label='Class colours for players',tooltip='Uses class colours on player units. Compact frames colour the name background and expanded frames colour health. NPC colours follow reaction: friendly green, neutral yellow, unfriendly orange, hostile red.'},
 {key='nativeAppearance.player',type='toggle',label='Player class colour',visibleWhen={key='nativeAppearance.enabled',equals=true}},
 {key='nativeAppearance.target',type='toggle',label='Target / focus class colour',visibleWhen={key='nativeAppearance.enabled',equals=true},tooltip='Overrides hostility colours for player targets. NPCs keep hostility colours. Focus keeps its native compact style.'},
 {key='nativeAppearance.hideHits',type='toggle',label='Hide portrait hit / heal numbers'},
 {type='action',label='Reset frame appearance',method='ResetNativeAppearance'},
})do fields[#fields+1]=field end
N.Ready=true
end

-- Original335 map click coordinates, relative to the visible scaled canvas.
do
local E=EpochModsStormscion;local I,C=E.Interface,E.CPA
if not I or not C or not C.schemas.interface then return end
local W={};E.WorldMapCoordinates=W
if E.Profiles then E.Profiles.RegisterDefaults('interface',{worldMapCoords=true})end
local function active()return E.ModuleEnabled('interface')and E.Settings('interface').worldMapCoords~=false end
local function visible(f)return f and(f.IsVisible and f:IsVisible()or(not f.IsVisible and f:IsShown()))end
function W.Coordinates(canvas,x,y)
 if not canvas or not visible(canvas)then return end
 local scale=canvas:GetEffectiveScale();local cx,cy=canvas:GetCenter();local width,height=canvas:GetWidth(),canvas:GetHeight()
 if not cx or not cy or not scale or scale<=0 or width<=0 or height<=0 then return end
 local px=(x/scale-cx)/width+.5;local py=(cy-y/scale)/height+.5
 if px<-.000001 or px>1.000001 or py<-.000001 or py>1.000001 then return end
 return math.max(0,math.min(100,math.floor(px*100+.000001))),math.max(0,math.min(100,math.floor(py*100+.000001)))
end
function W.Stop()
 if W.host then W.host:SetScript('OnUpdate',nil);W.host:Hide()end
 W.elapsed=0
end
local function layout()
 local host=W.host;local q=WorldMapQuestShowObjectives;local anchor,point,relative,x,y
 -- Leave the original quest control untouched; share its gray footer row.
 if visible(q)then anchor=q;point='RIGHT';relative='LEFT';x=-8;y=0
 elseif visible(WorldMapFrameMiniBorderRight)then anchor=WorldMapDetailFrame;point='TOPRIGHT';relative='BOTTOMRIGHT';x=-8;y=-10
 else anchor=WorldMapPositioningGuide or WorldMapDetailFrame;point='BOTTOMRIGHT';relative='BOTTOMRIGHT';x=-18;y=8 end
 if host.anchor~=anchor or host.anchorPoint~=point then
  host:ClearAllPoints();host:SetPoint(point,anchor,relative,x,y);host.anchor=anchor;host.anchorPoint=point
 end
 local level=WorldMapFrame:GetFrameLevel()+110;if W.level~=level then host:SetFrameLevel(level);W.level=level end
 local path=E.GetUIFontPath();if W.font~=path then W.label:SetFont(path,12,'OUTLINE');W.font=path end
end
function W.Update()
 if not active()or not visible(WorldMapFrame)then W.Stop();return end
 layout()
 local x,y=GetCursorPosition();x,y=W.Coordinates(WorldMapButton or WorldMapDetailFrame,x,y)
 local text=x and('x: '..x..' y: '..y)or'x: -- y: --'
 if W.text~=text then W.label:SetText(text);W.text=text end
end
local function tick(_,elapsed)W.elapsed=(W.elapsed or 0)+elapsed;if W.elapsed<.1 then return end;W.elapsed=0;W.Update()end
local function installTitleDrag()
 local title,N=WorldMapTitleButton,E.NativeLayout
 if W.dragHooked or not title or not N then return end
 W.dragHooked=true
 local start,stop=title:GetScript('OnDragStart'),title:GetScript('OnDragStop')
 local moving
 local function managesDrag()
  return E.ModuleEnabled('interface')and E.Settings('interface').worldMapDrag~=false and not N.LegacyOwns('WorldMapFrame')
 end
 local function drawSelectedBlob(visible)
  local settings=WORLDMAP_SETTINGS
  if settings and settings.selectedQuest and not settings.selectedQuest.completed
    and WorldMapBlobFrame and WorldMapBlobFrame.DrawQuestBlob then
   WorldMapBlobFrame:DrawQuestBlob(settings.selectedQuestId,visible)
  end
 end
 local function finish(save)
  if not moving then return end
  local frame=WorldMapFrame
  frame:StopMovingOrSizing()
  if frame.SetUserPlaced then frame:SetUserPlaced(moving.userPlaced)end
  if N.WorldMapWindowed()then
   local left,right,bottom,top=E.FrameRectInUI(frame)
   frame:ClearAllPoints()
   for _,point in ipairs(moving.points)do frame:SetPoint(unpack(point,1,5))end
   local x,y=UIParent:GetCenter()
   if save and left and x and not InCombatLockdown()then
    local layout=N.Get('WorldMapFrame')or {}
    layout.x,layout.y=(left+right)/2-x,(bottom+top)/2-y
    N.Set('WorldMapFrame',layout,true);N.Apply()
   end
   if WorldMapBlobFrame_CalculateHitTranslations then WorldMapBlobFrame_CalculateHitTranslations()end
  end
  drawSelectedBlob(true)
  frame:SetMovable(moving.movable)
  moving=nil
 end
 title:SetScript('OnDragStart',function(self,...)
  if not managesDrag()then
   if start then start(self,...)end
   return
  end
  if moving or InCombatLockdown()or not N.WorldMapWindowed()or WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.locked then return end
  local frame=WorldMapFrame
  moving={movable=not not frame:IsMovable(),userPlaced=frame.IsUserPlaced and not not frame:IsUserPlaced(),points={}}
  for i=1,frame:GetNumPoints()do moving.points[i]={frame:GetPoint(i)}end
  drawSelectedBlob(false)
  frame:SetMovable(true);frame:StartMoving()
 end)
 title:SetScript('OnDragStop',function(self,...)
  if moving then finish(managesDrag())
  elseif not managesDrag()and stop then stop(self,...)end
 end)
 WorldMapFrame:HookScript('OnHide',function()finish(false)end)
 if type(WorldMap_ToggleSizeUp)=='function'then hooksecurefunc('WorldMap_ToggleSizeUp',function()finish(false)end)end
end
function W.ApplySettings()
 if not WorldMapFrame or not WorldMapDetailFrame then return end
 installTitleDrag()
 if not W.hooked then
  W.hooked=true;WorldMapFrame:HookScript('OnShow',W.ApplySettings);WorldMapFrame:HookScript('OnHide',W.Stop)
 end
 if not active()or not visible(WorldMapFrame)then W.Stop();return end
 if not W.host then
  local f=CreateFrame('Frame',nil,WorldMapFrame);W.host=f;f:SetSize(110,18);f:EnableMouse(false)
  W.label=f:CreateFontString(nil,'OVERLAY');W.label:SetAllPoints(f);W.label:SetJustifyH('RIGHT');W.label:SetJustifyV('MIDDLE')
  W.label:SetTextColor(1,.86,.35,1);W.label:SetShadowColor(0,0,0,.8);W.label:SetShadowOffset(1,-1)
 end
 W.elapsed=0;W.host:Show();W.Update();W.host:SetScript('OnUpdate',tick)
end
local prior=I.ApplySettings;I.ApplySettings=function(...)prior(...);W.ApplySettings()end
local fields={
 {key='worldMapCoords',label='World-map cursor coordinates',type='toggle',default=true,tooltip='Integer cursor coordinates in the map footer. The native quest checkbox keeps its position; coordinates sit immediately to its left when visible.'},
 {key='worldMapDrag',label='Drag compact map by title',type='toggle',default=true,tooltip='Drag the zone name in the compact world map to move it.'},
}
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='map_coordinates',title='World map',collapsible=false,fields=fields}
W.driver=CreateFrame('Frame');W.driver:RegisterEvent('PLAYER_LOGIN');W.driver:RegisterEvent('ADDON_LOADED')
W.driver:SetScript('OnEvent',function(_,event,name)if event=='PLAYER_LOGIN'or name=='Blizzard_WorldMap'then W.ApplySettings()end end)
end

-- Storm UI controls for the native round minimap.
do
local E=EpochModsStormscion;local M,I=E and E.FeatureSettings,E and E.Interface
if not M or not I then return end
local C=E.CPA;local N={};I.Minimap=N
local function number(s,key,default,lo,hi)local v=tonumber(s[key])or default;return math.max(lo,math.min(hi,v))end
M.Register('interface','minimapLayout',function(s)return{enabled=M.On(s,'MinimapModder'),hidden=false,scale=number(s,'MinimapScale',1,1,4),cluster=number(s,'MiniClusterScale',1,1,2),point=s.MinimapA or'TOPRIGHT',relative=s.MinimapR or'TOPRIGHT',x=tonumber(s.MinimapX)or-17,y=tonumber(s.MinimapY)or-45}end)
M.Register('interface','minimapButtons',function(s)return{zoom=M.On(s,'HideMiniZoomBtns'),calendar=M.On(s,'HideMiniCalendar'),map=M.On(s,'HideMiniMapButton',true)}end)
M.Register('interface','minimapPing',function(s)return{enabled=M.On(s,'ShowWhoPinged',true)}end)
local function layout()return M.Group('interface','minimapLayout')end
local function buttons()return M.Group('interface','minimapButtons')end
local function active()return E.ModuleEnabled('minimapControls')and M.CanOwnFeature('minimapClaimed')and layout().enabled end
local yes=E.CPA.IsClientFlag
local driver=CreateFrame('Frame');N.driver=driver
local pingAt
local function stopPing()
 pingAt=nil
 driver:SetScript('OnUpdate',nil)
 if N.ping then N.ping:Hide()end
end
local function pingTick()
 if GetTime()>=pingAt then stopPing()end
end
local records={};local owned=false
local layoutHidden,layoutWasShown,moving
local replaceZone,zoneRegions
local function protected(region)
 return region and region.IsProtected and yes(region:IsProtected())
end
local function canMaskZone(region)
 if not region or not region.Hide or not region.Show or not region.IsShown then return false end
 return not protected(region) and not protected(region.GetParent and region:GetParent())
end
local function maskZone(hide)
 -- The header button can own the Storm UI launcher while the map is hidden.
 -- Keep the button, its anchors and its mouse handling intact.
 if hide and zoneRegions then
  for _,record in ipairs(zoneRegions)do
   if record[1]:IsShown() and canMaskZone(record[1])then record[1]:Hide()end
  end
 elseif hide then
  local text,cap=MinimapZoneText,MinimapBorderTop
  if not (canMaskZone(text) and canMaskZone(cap))then return end
  zoneRegions={{text,yes(text:IsShown())},{cap,yes(cap:IsShown())}}
  text:Hide();cap:Hide()
 elseif not hide and zoneRegions then
  for _,record in ipairs(zoneRegions)do
   if record[2]then record[1]:Show()end
  end
  zoneRegions=nil
 end
end
function N.SetStormBarZoneReplacement(hidden)
 replaceZone=not not hidden
 maskZone(replaceZone)
end
local hiddenDecor={}
local bodyDecor={'MinimapBorder','MinimapNorthTag','MinimapZoomIn','MinimapZoomOut',
 'MiniMapTracking','MiniMapTrackingButton','MiniMapMailFrame','MiniMapBattlefieldFrame',
 'MiniMapWorldMapButton','MiniMapInstanceDifficulty','GameTimeFrame','TimeManagerFrame'}
local function hideMapDecor()
 if MinimapBorderTop:GetParent()~=MinimapCluster then MinimapBorderTop:SetParent(MinimapCluster)end
 if MinimapZoneTextButton:GetParent()~=MinimapCluster then MinimapZoneTextButton:SetParent(MinimapCluster)end
 local function hide(frame)
  if not frame then return end
  if hiddenDecor[frame]==nil then hiddenDecor[frame]=not not frame:IsShown()end
  if frame:IsShown()then frame:Hide()end
 end
 for _,name in ipairs(bodyDecor)do hide(_G[name])end
end
local function restoreMapDecor()
 for frame,shown in pairs(hiddenDecor)do
  if shown then frame:Show()end
  hiddenDecor[frame]=nil
 end
end
local function points(f)local p={};for i=1,f:GetNumPoints()do p[i]={f:GetPoint(i)}end;return p end
local function capture(f,mode)
 if not f then return end
 local r={frame=f,mode=mode};records[#records+1]=r
 if mode:find('parent',1,true)then r.parent=f:GetParent()end
 if mode:find('points',1,true)then r.points=points(f)end
 if mode:find('scale',1,true)then r.scale=f:GetScale()end
 if mode:find('shown',1,true)then r.shown=f:IsShown()end
 if mode:find('level',1,true)then r.level=f:GetFrameLevel()end
 if mode:find('hit',1,true)then r.hit={f:GetHitRectInsets()}end
 if mode:find('alpha',1,true)then r.alpha=f:GetAlpha()end
end
local generation=0;local scripts={}
local function SetScript(frame,event,fn)
 local r=scripts[event];if not r then r={base=frame:GetScript(event)};scripts[event]=r end
 local base,token=r.base,generation
 r.owned=function(...)if active()and generation==token then return fn(...)elseif base then return base(...)end end
 frame:SetScript(event,r.owned)
end
local function restoreScripts()
 generation=generation+1
 for event,r in pairs(scripts)do if r.owned then
  local current=Minimap:GetScript(event)
  if current==r.owned then Minimap:SetScript(event,r.base)else r.base=current end
  r.owned=nil
 end end
end
local flags
local function releaseNativeHeader()
 local native=E.NativeLayout
 if native and native.ReleaseMinimapHeader then native.ReleaseMinimapHeader()end
end
local function refreshNativeHeader()
 local native=E.NativeLayout
 if native and native.RefreshMinimapHeader then native.RefreshMinimapHeader()end
end
local function saveFlags()
 flags={movable=Minimap:IsMovable(),user=Minimap:IsUserPlaced(),clamped=Minimap:IsClampedToScreen(),clamp=Minimap.GetClampRectInsets and{Minimap:GetClampRectInsets()},mouse=MinimapCluster:IsMouseEnabled(),wheel=Minimap.IsMouseWheelEnabled and Minimap:IsMouseWheelEnabled()or false}
 flags.dontSave=Minimap.GetDontSavePosition and Minimap:GetDontSavePosition()or false
end
local function restore()
 restoreScripts();stopPing()
 if N.ping then N.ping:UnregisterEvent('MINIMAP_PING');N.ping:Hide()end
 if not owned then return end;owned=false
 maskZone(false)
 releaseNativeHeader()
 restoreMapDecor()
 if layoutHidden and layoutWasShown then Minimap:Show()end
 layoutHidden,layoutWasShown=nil,nil
 moving=nil
 Minimap:StopMovingOrSizing()
 -- Restore parents before points so native descendants retain their anchors.
 for _,r in ipairs(records)do if r.mode:find('parent',1,true)then r.frame:SetParent(r.parent)end end
 for _,r in ipairs(records)do
  local f=r.frame
  if r.points then f:ClearAllPoints();for _,p in ipairs(r.points)do f:SetPoint(unpack(p))end end
  if r.scale then f:SetScale(r.scale)end
  if r.level then f:SetFrameLevel(r.level)end
  if r.hit then f:SetHitRectInsets(unpack(r.hit))end
  if r.alpha then f:SetAlpha(r.alpha)end
  if r.mode:find('shown',1,true)then if r.shown then f:Show()else f:Hide()end end
 end
 for i=#records,1,-1 do records[i]=nil end
 Minimap:SetMovable(flags.movable);Minimap:SetUserPlaced(flags.user);Minimap:SetDontSavePosition(flags.dontSave);Minimap:SetClampedToScreen(flags.clamped)
 if flags.clamp then Minimap:SetClampRectInsets(unpack(flags.clamp))end
 Minimap:RegisterForDrag();Minimap:EnableMouseWheel(flags.wheel);MinimapCluster:EnableMouse(flags.mouse)
 driver:UnregisterEvent('ADDON_LOADED')
 refreshNativeHeader()
 if E.RefreshMinimapLauncherVisibility then E.RefreshMinimapLauncherVisibility()end
 maskZone(replaceZone)
 local storm=E.StormBar
 if storm and storm.QueueEdges then storm.QueueEdges()end
end
local function begin()
 owned=true;saveFlags()
 capture(Minimap,'points scale level alpha');capture(MinimapCluster,'scale')
 capture(MinimapBackdrop,'points');capture(MinimapBorderTop,'parent points shown')
 capture(MinimapZoneTextButton,'parent points shown hit level');capture(MiniMapInstanceDifficulty,'parent points level')
 capture(MinimapZoomIn,'shown');capture(MinimapZoomOut,'shown');capture(MiniMapWorldMapButton,'shown');capture(GameTimeFrame,'shown')
 capture(MinimapToggleButton,'shown')
end
local function setShown(frame,shown)
 if shown then frame:Show()else frame:Hide()end
end
local function setEnabled(widget,enabled)
 if enabled then widget:Enable()else widget:Disable()end
end
local function place(frame,point,parent,relative,x,y)
 frame:ClearAllPoints();frame:SetPoint(point,parent,relative,x,y)
end
local function applyDecor()
 MinimapBorderTop:SetParent(layoutHidden and MinimapCluster or Minimap)
 MinimapZoneTextButton:SetParent(layoutHidden and MinimapCluster or MinimapBackdrop)
 MiniMapInstanceDifficulty:SetParent(Minimap)
 place(MiniMapInstanceDifficulty,'TOPLEFT',Minimap,'TOPLEFT',-13,5)
 MiniMapInstanceDifficulty:SetFrameLevel(4)
 place(MinimapBorderTop,'TOP',MinimapBackdrop,'TOP',0,20)
 place(MinimapZoneTextButton,'CENTER',MinimapBorderTop,'CENTER',-1,3)
 MinimapZoneTextButton:SetHitRectInsets(30,30,0,0)
 MinimapBorderTop:Show();MinimapZoneTextButton:Show()
end
local function applyMove(first,settings)
 if first then
  Minimap:SetMovable(true)
  Minimap:SetClampedToScreen(true)
  Minimap:SetDontSavePosition(true)
  Minimap:RegisterForDrag('LeftButton')
 end
 place(Minimap,settings.point,UIParent,settings.relative,settings.x,settings.y)
 place(MinimapBackdrop,'TOP',Minimap,'TOP',-9,2)
 SetScript(Minimap,'OnDragStart',function(self,button)
  if button~='LeftButton'or not yes(IsAltKeyDown())or InCombatLockdown()then return end
  local storm=E.StormBar
  if storm and storm.ReleaseEdgePositions then storm.ReleaseEdgePositions()end
  moving=true;self:StartMoving()
 end)
 SetScript(Minimap,'OnDragStop',function(self)
  if not moving then return end
  moving=nil;self:StopMovingOrSizing()
  local point,_,relative,x,y=self:GetPoint()
  if not point then return end
  local current=layout()
  current.point,current.relative,current.x,current.y=point,relative or point,x or 0,y or 0
  local storm=E.StormBar
  if storm and storm.QueueEdges then storm.QueueEdges()end
 end)
end
local function applyWheel()
 Minimap:EnableMouseWheel(true)
 SetScript(Minimap,'OnMouseWheel',function(self,delta)
  if delta==0 then return end
  local last=self:GetZoomLevels()-1
  local zoom=math.max(0,math.min(last,self:GetZoom()+(delta>0 and 1 or -1)))
  self:SetZoom(zoom)
  setEnabled(MinimapZoomIn,zoom<last);setEnabled(MinimapZoomOut,zoom>0)
 end)
end
local function applyClicks(calendar)
 local before=Minimap:GetScript('OnMouseUp')
 SetScript(Minimap,'OnMouseUp',function(self,button,...)
  if button=='RightButton'and E.ToggleMinimapArrangement and not InCombatLockdown()
   and not yes(IsShiftKeyDown())and not yes(IsAltKeyDown())and not yes(IsControlKeyDown())then
   E.ToggleMinimapArrangement();return
  end
  if before then before(self,button,...)end
  if calendar and button=='MiddleButton'and yes(IsShiftKeyDown())and GameTimeFrame_OnClick then GameTimeFrame_OnClick(GameTimeFrame)end
 end)
end
local function makePing()
 local frame=CreateFrame('Frame','StormUIMinimapPing',Minimap)
 frame:SetSize(100,20)
 frame:SetPoint('BOTTOM',Minimap,'BOTTOM',-50,2)
 frame:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]]})
 frame:SetBackdropColor(.04,.06,.09,.85)
 local label=frame:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 label:SetPoint('CENTER',frame,'CENTER')
 if label.SetFont then C.Font(label,11,'OUTLINE')end
 frame.f=label
 frame:Hide()
 frame:SetScript('OnEvent',function(_,_,unit)
  if not active()or layoutHidden or not unit or yes(UnitIsUnit(unit,'player'))then return end
  local name=UnitName(unit)
  if not name then return end
  label:SetFormattedText('%s',name)
  frame:SetWidth(math.max(42,label:GetStringWidth()+14))
  frame:Show()
  pingAt=GetTime()+3;driver:SetScript('OnUpdate',pingTick)
 end)
 local function applyPing()
  if active()and not layoutHidden and M.Group('interface','minimapPing').enabled then
   frame:RegisterEvent('MINIMAP_PING')
  else frame:UnregisterEvent('MINIMAP_PING');stopPing()end
 end
 return frame,applyPing
end
local clockCaptured=false
local function clock()
 if not active()or not (IsAddOnLoaded and IsAddOnLoaded('Blizzard_TimeManager'))or not TimeManagerFrame or not TimeManagerClockButton then return end
 if not clockCaptured then capture(TimeManagerFrame,'points');capture(TimeManagerClockButton,'alpha');clockCaptured=true end
 place(TimeManagerFrame,'TOP',Minimap,'BOTTOM',0,0)
 TimeManagerClockButton:SetAlpha(1)
 if layoutHidden then hideMapDecor()end
 driver:UnregisterEvent('ADDON_LOADED')
end
local mapHooked,toggleHooked,visibilityHooked=false,false,false
local function hookMap()
 if mapHooked or not MiniMapWorldMapButton then return end;mapHooked=true
 hooksecurefunc(MiniMapWorldMapButton,'Show',function()if active()and buttons().map then MiniMapWorldMapButton:Hide()end end)
end
local function hideNativeToggle()
 if not MinimapToggleButton then return end
 if not toggleHooked then
  hooksecurefunc(MinimapToggleButton,'Show',function()if owned and active() then MinimapToggleButton:Hide()end end)
  toggleHooked=true
 end
 MinimapToggleButton:Hide()
end
function N.LayoutSettings()
 if owned and active()then return layout()end
end
function N.IsMoving()return moving==true end
function N.IsHidden()return owned and layoutHidden==true end
local function applyVisibility()
 local settings=N.LayoutSettings()
 if not settings then return end
 local alpha=settings.alpha
 if alpha==nil then for _,record in ipairs(records)do if record.frame==Minimap then alpha=record.alpha;break end end end
 if alpha and Minimap:GetAlpha()~=alpha then Minimap:SetAlpha(alpha)end
 local hidden=settings.hidden or settings.alpha==0
 if hidden and not layoutHidden then
  layoutWasShown=Minimap:IsShown();layoutHidden=true
  if not visibilityHooked then
   Minimap:HookScript('OnShow',function(self)if owned and layoutHidden then self:Hide()end end)
   visibilityHooked=true
  end
  hideMapDecor()
  Minimap:Hide()
  stopPing()
  if N.ping then N.ping:Hide()end
 elseif not hidden and layoutHidden then
  layoutHidden=nil
  restoreMapDecor()
  MinimapBorderTop:SetParent(Minimap)
  MinimapZoneTextButton:SetParent(MinimapBackdrop)
  Minimap:Show()
  layoutWasShown=nil
 elseif layoutHidden then
  hideMapDecor()
 end
 refreshNativeHeader()
 if N.setPing then N.setPing()end
 if E.RefreshMinimapLauncherVisibility then E.RefreshMinimapLauncherVisibility()end
end
function N.SetHidden(hidden)
 local settings=N.LayoutSettings()
 if not settings or InCombatLockdown()then return end
 settings.hidden=not not hidden
 if not hidden and settings.alpha==0 then settings.alpha=nil end
 releaseNativeHeader()
 applyVisibility()
 local storm=E.StormBar
 if storm and storm.QueueEdges then storm.QueueEdges()end
end
function N.ApplySettings()
 if not active()then driver:UnregisterEvent('ADDON_LOADED');restore();clockCaptured=false;return end
 if not Minimap or not MinimapCluster or not MinimapBackdrop or not MinimapBorderTop or not MinimapZoneTextButton or not MiniMapInstanceDifficulty or not MinimapZoomIn or not MinimapZoomOut or not MiniMapWorldMapButton or not GameTimeFrame then return end
 maskZone(false)
 releaseNativeHeader()
 local first=not owned
 if first then begin()else restoreScripts();restoreMapDecor()end
 local settings,controls=layout(),buttons()
 settings.square=nil -- Retire the old saved layout option.
 MinimapCluster:EnableMouse(false)
 MinimapCluster:SetScale(settings.cluster);Minimap:SetScale(settings.scale)
 applyMove(first,settings);applyDecor();applyWheel()
 applyClicks(controls.calendar)
 setShown(MiniMapWorldMapButton,not controls.map)
 setShown(MinimapZoomIn,not controls.zoom);setShown(MinimapZoomOut,not controls.zoom)
 if controls.calendar then GameTimeFrame:Hide()else
  for _,r in ipairs(records)do if r.frame==GameTimeFrame then if r.shown then GameTimeFrame:Show()else GameTimeFrame:Hide()end;break end end
 end
 if not N.ping then N.ping,N.setPing=makePing()end
 hookMap();hideNativeToggle();clock()
 applyVisibility()
 maskZone(replaceZone)
 local storm=E.StormBar
 if storm and storm.QueueEdges then storm.QueueEdges()end
 if not(IsAddOnLoaded and IsAddOnLoaded('Blizzard_TimeManager'))then driver:RegisterEvent('ADDON_LOADED')end
end
I.RegisterSurfaceApply('minimapControls',N.ApplySettings)
function I.ResetMinimapLayout()return M.Reset('interface','minimapLayout')end
function I.ResetMinimapButtons()return M.Reset('interface','minimapButtons')end
function I.ResetMinimapPing()return M.Reset('interface','minimapPing')end
local function field(key,label,kind,extra)local f={key=key,label=label,type=kind or'toggle'};for k,v in pairs(extra or{})do f[k]=v end;return f end
local schema=C.schemas.interface;schema.sectionColumns=2;schema.collapsibleSections=false
table.insert(schema.sections,1,{id='minimapLayout',title='Minimap layout',compact=true,fields={
 field('minimapLayout.enabled','Customize minimap'),
 field('minimapLayout.hidden','Hide minimap','toggle',{default=false,visibleWhen={key='minimapLayout.enabled',equals=true},
  tooltip='Hides the map and its pins while keeping the zone title and Storm UI launcher accessible.'}),
 field('minimapLayout.cluster','Minimap group scale','range',{min=1,max=2,step=.1,tooltip='Scales the minimap and attached frames, including the quest tracker and default right-side action bars.'}),
 {type='action',label='Reset minimap layout',method='ResetMinimapLayout',tooltip='Restore the original enable switch, scales and saved Alt-drag position.'},
}})
table.insert(schema.sections,2,{id='minimapButtons',title='Minimap buttons',fields={
 field('minimapButtons.zoom','Hide zoom buttons'),field('minimapButtons.calendar','Hide calendar','toggle',{tooltip='Shift-middle-click the minimap to open the calendar.'}),field('minimapButtons.map','Hide world-map button'),
 {type='action',label='Reset minimap buttons',method='ResetMinimapButtons'},
}})
table.insert(schema.sections,3,{id='minimapPing',title='Minimap pings',fields={
 field('minimapPing.enabled','Show who pinged','toggle',{tooltip='Shows the name of someone else who pinged the minimap for three seconds, using their class color.'}),
 {type='action',label='Reset ping settings',method='ResetMinimapPing'},
}})
I.MinimapReady=true
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event,name)
 if event=='PLAYER_LOGIN'then self:UnregisterEvent(event);N.ApplySettings()
 elseif name=='Blizzard_TimeManager'then self:UnregisterEvent(event);clock()end
end)
end

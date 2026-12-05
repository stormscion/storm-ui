do
local E=EpochModsStormscion
local I=E.Interface
local N={};E.NativeLayout=N
local original={}
local previews,resolved={},{}
local hooked=setmetatable({},{__mode='k'})
local inputRoots=setmetatable({},{__mode='k'})
local suppressedInput,inputTargets={},{}
local vehicleExit='VehicleMenuBarLeaveButton'
local standaloneExit='MainMenuBarVehicleLeaveButton'
local minimapHeader='MinimapZoneTextButton'
local backpackAnchor='StormUIBackpackAnchor'
local bagAnchorActive,bagAnchorScale=false,1
local attached={
 ComboFrame='TargetFrame',TargetFrameToT='TargetFrame',FocusFrameToT='FocusFrame',
 PetFrame='PlayerFrame',TotemFrame='PlayerFrame',RuneFrame='PlayerFrame',PlayerFrameAlternateManaBar='PlayerFrame',
}
for i=1,4 do
 local member='PartyMemberFrame'..i
 attached[member..'PetFrame']=member
end
function N.AttachedTo(name)return attached[name]end
function N.IsVehicleExit(name)
 return name==vehicleExit or name==standaloneExit
end
local function settings()
 local s=E.Settings('interface')
 return s.nativeLayout
end
function N.Get(name)
 local layouts=settings()
 if name==standaloneExit then name=vehicleExit end
 return layouts and layouts[name]
end
function N.AttachPosition(name,value)
 local parent=attached[name]and _G[attached[name]]
 if parent and value and value.x and value.y then
  local x,y=parent:GetCenter()
  local px,py=UIParent:GetCenter()
  if x and y and px and py then
   local scale=parent:GetEffectiveScale()/UIParent:GetEffectiveScale()
   value.parentOffsetX=(value.x+px)/scale-x
   value.parentOffsetY=(value.y+py)/scale-y
   value.targetOffsetX,value.targetOffsetY=nil,nil
   value.x,value.y=nil,nil
   return true
  end
 end
end
function N.BackpackAnchor()
 if not (ContainerFrame1 and updateContainerFrameAnchors)then return end
 local anchor=_G[backpackAnchor]
 if not anchor then
  anchor=CreateFrame('Frame',backpackAnchor,UIParent)
  anchor:SetSize(158,30);anchor:EnableMouse(false)
 end
 if not bagAnchorActive then
  local x,y=-(CONTAINER_OFFSET_X or 0),CONTAINER_OFFSET_Y or 70
  local point,parent,relative,oldX,oldY=anchor:GetPoint(1)
  if point~='BOTTOMRIGHT'or parent~=UIParent or relative~='BOTTOMRIGHT'or oldX~=x or oldY~=y then
   anchor:ClearAllPoints();anchor:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',x,y)
  end
 end
 return anchor
end

function N.BackpackGuideSize()
 for _,name in ipairs(ContainerFrame1 and ContainerFrame1.bags or {})do
  local frame=_G[name]
  if frame and frame:GetID()==0 then
   local scale=frame:GetScale()/bagAnchorScale
   return frame:GetWidth()*scale,frame:GetHeight()*scale
  end
 end
 return CONTAINER_WIDTH or 192,BACKPACK_HEIGHT or 240
end

function N.IsCarriedBag(id)
 return type(id)=='number'and id>=0 and id<=(NUM_BAG_SLOTS or 4)
end

local function attachBagColumns()
 if not bagAnchorActive then return end
 local anchor=_G[backpackAnchor]
 local previous,previousCarried,stockX,stockY
 for _,name in ipairs(ContainerFrame1.bags or {})do
  local frame=_G[name]
  local carried=N.IsCarriedBag(frame:GetID())
  local point,parent,relative,x,y=frame:GetPoint(1)
  local root=point=='BOTTOMRIGHT'and relative=='BOTTOMRIGHT'and parent==frame:GetParent()
  local stacked=point=='BOTTOMRIGHT'and relative=='TOPRIGHT'and parent==previous and stockX~=nil
  -- Resolve the stock offsets before moving either side of a mixed column.
  if root then stockX,stockY=x,y
  elseif stacked then stockX,stockY=stockX+x,stockY+previous:GetHeight()+y
  else stockX,stockY=nil,nil end
  if carried then
   local scale=frame:GetScale()
   if bagAnchorScale~=1 then frame:SetScale(scale*bagAnchorScale)end
   if root or stacked and not previousCarried then
    frame:SetPoint(point,anchor,'BOTTOMRIGHT',stockX+(CONTAINER_OFFSET_X or 0)/scale,
     stockY-(CONTAINER_OFFSET_Y or 70)/scale)
   end
  elseif stacked and previousCarried then
   frame:SetPoint(point,frame:GetParent(),'BOTTOMRIGHT',stockX,stockY)
  end
  previous,previousCarried=frame,carried
 end
end

function N.Set(name,value,moved)
 local s=E.Settings('interface')
 if not s.nativeLayout then s.nativeLayout={}end
 if moved then N.AttachPosition(name,value)end
 s.nativeLayout[name==standaloneExit and vehicleExit or name]=value
end
function N.SetPreview(name,value)
 previews[name==standaloneExit and vehicleExit or name]=value
end
function N.ClearPreviews()
 if not next(previews)then return end
 for name in pairs(previews)do previews[name]=nil end
 N.Apply()
end
function N.LegacyOwns(name)
 local opt=MovAny and MovAny.frameOptions and MovAny.frameOptions[name]
 return opt and not opt.disabled and(opt.pos or opt.scale or opt.alpha or opt.hidden)
end
function N.WorldMapWindowed()
 return not(WORLDMAP_SETTINGS and WORLDMAP_WINDOWED_SIZE)or WORLDMAP_SETTINGS.size==WORLDMAP_WINDOWED_SIZE
end
local function captureMinimapArt(button)
 local art=MinimapBorderTop
 if not art then return end
 local points={}
 for i=1,art:GetNumPoints()do points[i]={art:GetPoint(i)}end
 local ax,ay=art:GetCenter()
 local bx,by=button:GetCenter()
 local x,y=1,-3
 if ax and ay and bx and by then
  local scale=button:GetEffectiveScale()/art:GetParent():GetEffectiveScale()
  x,y=ax-bx*scale,ay-by*scale
 end
 return {art=art,points=points,x=x,y=y,alpha=art:GetAlpha()}
end
local function restoreMinimapArtPoints(header)
 if not header or not header.moved then return end
 local art=header.art
 art:ClearAllPoints()
 for _,point in ipairs(header.points)do art:SetPoint(unpack(point,1,5))end
 header.moved=nil
end
local function applyWatchVisibility(frame,state,hidden)
 if hidden then
  if state.watchWasShown==nil then state.watchWasShown=not not frame:IsShown()end
  -- The native quest links remain clickable when only the parent's alpha is zero.
  if frame:IsShown()then frame:Hide()end
 elseif state.watchWasShown~=nil then
  local wasShown=state.watchWasShown;state.watchWasShown=nil
  if WatchFrame_Update then WatchFrame_Update()
  elseif wasShown then frame:Show()end
 end
end
local function collectInputTargets(frame)
 if inputTargets[frame]then return end
 inputTargets[frame]=true
 if frame.GetChildren then
  for _,child in ipairs({frame:GetChildren()})do collectInputTargets(child)end
 end
end
local function refreshInput()
 if InCombatLockdown()then return end
 for name,state in pairs(original)do
  if state.inputHidden and name~='WatchFrame'then collectInputTargets(state.frame)end
 end
 -- A child can belong to more than one managed layout. Restore it only
 -- after it leaves the union of hidden frames.
 for frame,state in pairs(suppressedInput)do
  if not inputTargets[frame]then
   if state.mouse then frame:EnableMouse(true)end
   if state.wheel then frame:EnableMouseWheel(true)end
   suppressedInput[frame]=nil
  end
 end
 for frame in pairs(inputTargets)do
  local mouse=frame.IsMouseEnabled and frame:IsMouseEnabled()
  local wheel=frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled()
  if mouse or wheel then
   local state=suppressedInput[frame]or {};suppressedInput[frame]=state
   if mouse then state.mouse=true;frame:EnableMouse(false)end
   if wheel then state.wheel=true;frame:EnableMouseWheel(false)end
  end
  inputTargets[frame]=nil
 end
end
local function restore(frame,state,keepPoints)
 local header=state.minimapArt
 restoreMinimapArtPoints(header)
 if header and header.hidden then header.art:SetAlpha(header.alpha)end
 if state.scaled then frame:SetScale(state.scale)end
 if state.moved and not keepPoints then
  frame:ClearAllPoints()
  for _,point in ipairs(state.points)do frame:SetPoint(unpack(point,1,5))end
 end
 if state.resized then frame:SetSize(state.width,state.height)end
 if state.alphaOwned then frame:SetAlpha(state.alpha)end
 if state.watchWasShown~=nil then applyWatchVisibility(frame,state,false)end
end
local function sameAnchor(frame,index,point,x,y,anchor)
 local p,parent,relative,xx,yy=frame:GetPoint(index)
 return p==point and parent==(anchor or UIParent)and relative=='CENTER'and xx==x and yy==y
end
local function applyMinimapArt(header,frame,moved,hidden)
 if not header then return end
 local art=header.art
 if moved then
  if art:GetNumPoints()~=1 or not sameAnchor(art,1,'CENTER',header.x,header.y,frame)then
   art:ClearAllPoints();art:SetPoint('CENTER',frame,'CENTER',header.x,header.y)
  end
  header.moved=true
 end
 if hidden then
  if art:GetAlpha()~=0 then art:SetAlpha(0)end
 elseif header.hidden then art:SetAlpha(header.alpha)end
 header.hidden=hidden
end
local function positionWatchFrame(frame,state,value,relative)
 -- WatchFrame lays out whole objectives against its bottom edge. Keep the
 -- native stretched height when taking over the top and bottom anchors.
 local edge=math.max(1,UIParent:GetHeight()/2-4)
 local height=math.min(math.max(1,value.height or state.watchHeight or state.height)*relative,edge*2)
 local center=math.max(-edge+height/2,math.min(edge-height/2,value.y))
 local x=value.x/relative+(value.width or state.width)/2
 local top,bottom=(center+height/2)/relative,(center-height/2)/relative
 if frame:GetNumPoints()~=2 or not sameAnchor(frame,1,'TOPRIGHT',x,top)or not sameAnchor(frame,2,'BOTTOMRIGHT',x,bottom)then
  frame:ClearAllPoints()
  frame:SetPoint('TOPRIGHT',UIParent,'CENTER',x,top)
  frame:SetPoint('BOTTOMRIGHT',UIParent,'CENTER',x,bottom)
 end
end
local function positionFrame(name,state,value)
 local frame=state.frame
 local owner=attached[name]
 local parent=owner and _G[owner]
 local dragging=previews[name]==value and value.x and value.y
 if parent and not dragging then
  local x=value.parentOffsetX or value.targetOffsetX
  local y=value.parentOffsetY or value.targetOffsetY
  if not (x and y)and name~='ComboFrame'and N.AttachPosition(name,value)then
   x,y=value.parentOffsetX,value.parentOffsetY
  end
  if x and y then
   local scale=parent:GetEffectiveScale()/frame:GetEffectiveScale()
   x,y=x*scale,y*scale
   if frame:GetNumPoints()~=1 or not sameAnchor(frame,1,'CENTER',x,y,parent)then
    frame:ClearAllPoints();frame:SetPoint('CENTER',parent,'CENTER',x,y)
   end
   state.moved=true
   return
  end
 end
 -- Old saved ComboFrame positions can point at an unrelated screen location.
 -- With no relative offset, its Blizzard anchor is the reliable default.
 if value.x and value.y and (dragging or name~='ComboFrame'and not parent)then
  local relative=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
  if name=='WatchFrame'then positionWatchFrame(frame,state,value,relative)
  else
   local x,y=value.x/relative,value.y/relative
   if frame:GetNumPoints()~=1 or not sameAnchor(frame,1,'CENTER',x,y)then
    frame:ClearAllPoints();frame:SetPoint('CENTER',UIParent,'CENTER',x,y)
   end
   state.appliedX,state.appliedY=x,y
  end
  state.moved=true
 elseif state.moved then
  restoreMinimapArtPoints(state.minimapArt)
  frame:ClearAllPoints()
  for _,point in ipairs(state.points)do frame:SetPoint(unpack(point,1,5))end
  state.moved=nil
 end
end
local function applyLayouts(layouts)
 local fullMap=not N.WorldMapWindowed()
 for name,state in pairs(original)do
  local frame=_G[name]
  local fullscreen=fullMap and name=='WorldMapFrame'
  if frame~=state.frame or type(layouts[name])~='table'or N.LegacyOwns(name)or fullscreen then
   original[name]=nil
   if frame==state.frame and not N.LegacyOwns(name)then restore(frame,state,fullscreen)end
  end
 end
 -- Set all scales before computing absolute anchors for nested unit frames.
 for name,value in pairs(layouts)do
  local frame=_G[name]
  if type(value)=='table'and frame and frame.GetNumPoints and frame.SetScale and not N.LegacyOwns(name)
   and (name~='WorldMapFrame'or not fullMap)then
   local state=original[name]
   if not state then
    local points={}
    for i=1,frame:GetNumPoints()do points[i]={frame:GetPoint(i)}end
    state={frame=frame,points=points,scale=frame:GetScale(),alpha=frame:GetAlpha(),
     width=frame:GetWidth(),height=frame:GetHeight()}
    if name==minimapHeader then state.minimapArt=captureMinimapArt(frame)end
    original[name]=state
   end
   -- Vehicle skins and the standalone exit can publish fresh stock anchors
   -- after login. Keep those anchors for a later layout reset.
   if (N.IsVehicleExit(name)or name=='DurabilityFrame')and state.moved and frame:GetNumPoints()>0
    and not sameAnchor(frame,1,'CENTER',state.appliedX,state.appliedY)then
    state.points={}
    for i=1,frame:GetNumPoints()do state.points[i]={frame:GetPoint(i)}end
   end
   -- Blizzard can lay out the WatchFrame after our first apply at login.
   -- Refresh the native budget whenever its screen-edge anchor reappears.
   if name=='WatchFrame'and frame.GetTop and frame.GetBottom and frame:GetNumPoints()==2
    and select(3,frame:GetPoint(2))=='BOTTOMRIGHT'then
    local top,bottom=frame:GetTop(),frame:GetBottom()
    if top and bottom and top>bottom then
     state.watchHeight=(top-bottom)*frame:GetScale()/state.scale
     if state.moved then state.points={{frame:GetPoint(1)},{frame:GetPoint(2)}} end
    end
   end
   if value.scale then
    if frame:GetScale()~=value.scale then frame:SetScale(value.scale)end
    state.scaled=true
   elseif state.scaled then frame:SetScale(state.scale);state.scaled=nil
   end
  end
 end
 -- Convert old screen positions after the owner has reached its saved position.
 for name,state in pairs(original)do
  if not attached[name]then positionFrame(name,state,layouts[name])end
 end
 for name in pairs(attached)do
  local state=original[name]
  if state then positionFrame(name,state,layouts[name])end
 end
 for name,state in pairs(original)do
   local frame,value=state.frame,layouts[name]
   if value.width or value.height then
    local width,height=value.width or state.width,value.height or state.height
    if frame:GetWidth()~=width or frame:GetHeight()~=height then frame:SetSize(width,height)end
    state.resized=true
   elseif state.resized then frame:SetSize(state.width,state.height);state.resized=nil
   end
   state.hidden,state.opacity=value.hidden,value.alpha
   if value.hidden~=nil or value.alpha~=nil then
    local alpha=value.hidden and 0 or value.alpha or state.alpha
    if frame:GetAlpha()~=alpha then frame:SetAlpha(alpha)end
    state.alphaOwned=true
    if not hooked[frame]and hooksecurefunc then
     hooked[frame]=true
     hooksecurefunc(frame,'SetAlpha',function(self,alpha)
      local record=original[name]
      if record and record.frame==self then
       local limit=record.hidden and 0 or record.opacity
       if limit and alpha>limit then self:SetAlpha(limit)end
      end
     end)
    end
   elseif state.alphaOwned then frame:SetAlpha(state.alpha);state.alphaOwned=nil
   end
   state.inputHidden=value.hidden or value.alpha==0
   if name=='WatchFrame'then applyWatchVisibility(frame,state,state.inputHidden)end
   if (state.inputHidden or name=='DurabilityFrame'and state.moved)and frame.HookScript and not inputRoots[frame]then
    inputRoots[frame]=true
    frame:HookScript('OnShow',function(self)
     local record=original[name]
     if not record or record.frame~=self then return end
     if name=='WatchFrame'and record.inputHidden and self.IsProtected and not self:IsProtected()then
      applyWatchVisibility(self,record,true)
     elseif record.inputHidden or name=='DurabilityFrame'and record.moved then N.Apply()end
    end)
   end
   applyMinimapArt(state.minimapArt,frame,state.moved,state.inputHidden)
 end
 refreshInput()
end
local empty={}
local pending,applying,lastError
function N.Apply()
 if applying then return end
 local layouts=settings()
 if next(previews)or layouts and layouts[vehicleExit]then
  for name in pairs(resolved)do resolved[name]=nil end
  for name,value in pairs(layouts or empty)do resolved[name]=value end
  for name,value in pairs(previews)do resolved[name]=value end
  resolved[standaloneExit]=resolved[vehicleExit]
  layouts=resolved
 end
 if not layouts and not next(original)then return end
 if InCombatLockdown()then pending=true;return end
 pending=nil
 applying=true
 if layouts and layouts[backpackAnchor]then N.BackpackAnchor()end
 local ok,err=pcall(applyLayouts,layouts or empty)
 local active=not not(original[backpackAnchor]and original[backpackAnchor].moved)
 local scale=active and _G[backpackAnchor]:GetScale()or 1
 if ok and (active~=bagAnchorActive or scale~=bagAnchorScale)then
  bagAnchorActive,bagAnchorScale=active,scale
  if ContainerFrame1 and ContainerFrame1.bags and #ContainerFrame1.bags>0 then
   ok,err=pcall(updateContainerFrameAnchors)
  end
 end
 applying=nil
 if not ok and err~=lastError then E.Print('Native layout: '..tostring(err))end
 lastError=not ok and err or nil
end
function N.RefreshVehicleExit()
 if original[vehicleExit] or original[standaloneExit] or previews[vehicleExit] or N.Get(vehicleExit)then N.Apply()end
end
function N.ReleaseMinimapHeader()
 local state=original[minimapHeader]
 if state then
  original[minimapHeader]=nil
  restore(state.frame,state)
 end
end
function N.RefreshMinimapHeader()
 if previews[minimapHeader] or N.Get(minimapHeader) then N.Apply()end
end
local apply=I and I.ApplySettings
if apply then I.ApplySettings=function(...)apply(...);N.Apply()end end
local driver=CreateFrame('Frame')
if type(UIParent_ManageFramePositions)=='function' and hooksecurefunc then
 hooksecurefunc('UIParent_ManageFramePositions',function()if next(original)then N.Apply()end end)
end
if hooksecurefunc then
 if type(updateContainerFrameAnchors)=='function'then hooksecurefunc('updateContainerFrameAnchors',attachBagColumns)end
 if type(VehicleMenuBar_SetSkin)=='function'then
  hooksecurefunc('VehicleMenuBar_SetSkin',N.RefreshVehicleExit)
 end
 local function applyWorldMap()
  if original.WorldMapFrame or previews.WorldMapFrame or N.Get('WorldMapFrame')then N.Apply()end
 end
 for _,method in ipairs({'WorldMapFrame_SetMiniMode','WorldMap_ToggleSizeUp'})do
  if type(_G[method])=='function'then hooksecurefunc(method,applyWorldMap)end
 end
 if WorldMapFrame and WorldMapFrame.HookScript then WorldMapFrame:HookScript('OnShow',applyWorldMap)end
end
driver:RegisterEvent('PLAYER_ENTERING_WORLD')
driver:RegisterEvent('PLAYER_REGEN_ENABLED')
driver:RegisterEvent('UI_SCALE_CHANGED')
driver:RegisterEvent('DISPLAY_SIZE_CHANGED')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED'then if pending then N.Apply()end
 elseif event=='PLAYER_ENTERING_WORLD'then driver:RegisterEvent('ADDON_LOADED');N.Apply()
 elseif settings()or next(previews)then N.Apply()end
end)
end

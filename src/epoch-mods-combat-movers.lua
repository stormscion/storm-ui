-- Layout-only colors shared by the module editors.
do
local E=EpochModsStormscion
local colors={
 actionbars={1,.79,.29},playerframe={.39,.84,1},auras={.74,.53,1},resources={.43,.94,.56},
 combatText={1,.54,.45},displays={1,.71,.36},nameplates={.46,.88,.77},
 alerts={1,.61,.80},experience={.58,.70,1},cooldowns={.88,.65,1},bags={.78,.76,.48},minimap={.48,.86,.91},
}
local neutral={.63,.71,.78}
local movers=setmetatable({},{__mode='k'})
local order={}
local active,sortDriver,serial=nil,nil,0
local focusSelected,dragOwner
local guides
-- Only show the relevant axis near screen center. Never change the drop position.
local function guideOpacity(distance)
 if not distance or distance>12 then return 0 end
 return distance<.51 and .95 or .38
end
local function alignmentTick(self)
 local x,y=dragOwner:GetCenter()
 local scale=dragOwner:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local dx=x and math.abs(x*scale-UIParent:GetWidth()/2)
 local dy=y and math.abs(y*scale-UIParent:GetHeight()/2)
 self.vertical:SetAlpha(guideOpacity(dx));self.horizontal:SetAlpha(guideOpacity(dy))
end
local function setDragOwner(frame)
 dragOwner=frame
 if not frame then
  if guides then guides:SetScript('OnUpdate',nil);guides:Hide()end
  return
 end
 if not guides then
  guides=CreateFrame('Frame',nil,UIParent)
  guides:SetAllPoints(UIParent);guides:SetFrameStrata('FULLSCREEN')
  local function line()
   local t=guides:CreateTexture(nil,'OVERLAY')
   t:SetTexture(1,.8,.35,1);t:SetPoint('CENTER')
   return t
  end
  guides.vertical,guides.horizontal=line(),line()
 end
 guides.vertical:SetSize(1/UIParent:GetEffectiveScale(),UIParent:GetHeight())
 guides.horizontal:SetSize(UIParent:GetWidth(),1/UIParent:GetEffectiveScale())
 guides.vertical:SetAlpha(0);guides.horizontal:SetAlpha(0)
 guides:Show();guides:SetScript('OnUpdate',alignmentTick)
end
function E.MoverColor(module)
 local c=colors[module] or neutral
 return c[1],c[2],c[3]
end
function E.PaintMover(frame,label,module,hidden)
 local r,g,b=E.MoverColor(module)
 local entry=movers[frame]
 local highlighted=entry and (entry.hover or active==frame)
 if highlighted then r,g,b=1,.89,.56 end
 local alpha=highlighted and 1 or hidden and .48 or .92
 local C=E.CPA
 -- Small handles keep their precise hit-box outline. Larger movers share
 -- the panel corners while retaining the module, selection and hidden tints.
 if C and C.GradientBorder and (frame.stormTrim or frame:GetWidth()>=18 and frame:GetHeight()>=18)then
  if not frame.stormTrim then frame:SetBackdropBorderColor(0,0,0,0)end
  C.GradientBorder(frame,7,r,g,b,alpha)
 else frame:SetBackdropBorderColor(r,g,b,alpha)end
 if label then label:SetTextColor(r,g,b,1)end
 if entry then entry.hidden=hidden end
end
local function repaint(frame)
 local entry=frame and movers[frame]
 if entry then E.PaintMover(frame,entry.label,entry.module,entry.hidden)end
end
-- The translucent handle and the visible preview can be independent frames.
-- One Bag also borrows item buttons from several native container parents.
local raised={}
local pendingRestore
local function restoreFocus()
 for frame,strata in pairs(raised)do
  if InCombatLockdown()and frame.IsProtected and frame:IsProtected()then
   if not pendingRestore then
    pendingRestore=CreateFrame('Frame')
    pendingRestore:SetScript('OnEvent',function(self)
     self:UnregisterEvent('PLAYER_REGEN_ENABLED')
     restoreFocus()
    end)
   end
   pendingRestore:RegisterEvent('PLAYER_REGEN_ENABLED')
  else
   if frame:GetFrameStrata()=='FULLSCREEN'then frame:SetFrameStrata(strata)end
   raised[frame]=nil
  end
 end
end
local function raise(frame)
 if not frame or frame==UIParent or frame==WorldFrame or not frame.GetFrameStrata or raised[frame]then return end
 if InCombatLockdown()and frame.IsProtected and frame:IsProtected()then return end
 raised[frame]=frame:GetFrameStrata()
 frame:SetFrameStrata('FULLSCREEN')
end
local function focusPreview(frame)
 if not frame or not movers[frame]then return end
 local unified=E.Bags and E.Bags.Unified
 raise(frame.target)
 if unified and unified.frame and frame.target==unified.frame then
  for _,container in pairs(unified.bags)do raise(container)end
 end
 raise(frame)
 raise(frame.grip or frame.gridGrip)
end
local function suppressInput(frame)
 local mouse=frame:IsMouseEnabled()
 local wheel=frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled()
 frame:EnableMouse(false)
 if frame.IsMouseWheelEnabled then frame:EnableMouseWheel(false)end
 return {frame=frame,mouse=E.CPA.IsClientFlag(mouse),wheel=E.CPA.IsClientFlag(wheel)}
end
local function restoreInput(state)
 local frame=state.frame
 frame:EnableMouse(state.mouse)
 if frame.IsMouseWheelEnabled then frame:EnableMouseWheel(state.wheel)end
end
local backpack
local function coveredByBag(frame,entry)
 if not backpack or frame==backpack or frame==active or not E.FrameRectInUI
  or not backpack:IsVisible()or not backpack.target:IsVisible()or not frame:IsVisible()then return false end
 -- Suppress crossing guides while dragging without polling all frames each tick.
 if backpack.drag then return true end
 local left,right,bottom,top=E.FrameRectInUI(backpack.target)
 local l,r,b,t=E.FrameRectInUI(frame)
 if not left or not l then return false end
 -- Include the name printed above each handle, even when wider than the frame.
 local label=entry.label
 if label and label.GetStringWidth then
  local extra=math.max(0,label:GetStringWidth()*frame:GetEffectiveScale()/UIParent:GetEffectiveScale()-(r-l))/2
  l,r=l-extra,r+extra
 end
 return l<right and r>left and b<top+16 and t+16>bottom
end
local function updateWireframe(frame,entry)
 local isolated=active and (focusSelected or dragOwner==active)and movers[active]and active:IsVisible()
 local preview=frame.previewFrame
 if isolated and active~=frame and frame:IsVisible()and preview and preview~=active.target and preview~=active.previewFrame and preview:IsVisible()then
  if not entry.dimmed then
   entry.dimmed=preview;entry.opacity=preview:GetAlpha()
   preview:SetAlpha(entry.opacity*.15)
  end
 elseif entry.dimmed then
  if math.abs(entry.dimmed:GetAlpha()-entry.opacity*.15)<.005 then
   entry.dimmed:SetAlpha(entry.opacity)
  end
  entry.dimmed,entry.opacity=nil,nil
 end
 local suppress=isolated and active~=frame and frame:IsVisible()
 suppress=suppress or coveredByBag(frame,entry)
 local state=entry.suppressed
 if suppress and not state then
  -- Keep the mover shown so its hide handlers leave the draft and preview intact.
  local grip=frame.grip or frame.gridGrip
  entry.suppressed={alpha=frame:GetAlpha(),input=suppressInput(frame),grip=grip and suppressInput(grip)}
  frame:SetAlpha(0)
 elseif not suppress and state then
  entry.suppressed=nil
  frame:SetAlpha(state.alpha)
  restoreInput(state.input)
  if state.grip then restoreInput(state.grip)end
 end
end
local bagAlphas={}
local function updateWireframes()
 local unified=E.Bags and E.Bags.Unified
 local dim=backpack and active and active~=backpack and (focusSelected or dragOwner==active)
  and active:IsVisible()and backpack:IsVisible()and backpack.target:IsVisible()and unified
 -- Bag icons are attached to native containers separately from the backdrop.
 for frame,alpha in pairs(bagAlphas)do
  if not dim or not frame:IsVisible()or frame~=backpack.target and unified.bags[frame:GetID()]~=frame then
   if math.abs(frame:GetAlpha()-alpha*.18)<.005 then frame:SetAlpha(alpha)end
   bagAlphas[frame]=nil
  end
 end
 if dim then
  local function soften(frame)
   if not bagAlphas[frame]then
    bagAlphas[frame]=frame:GetAlpha()
    frame:SetAlpha(bagAlphas[frame]*.18)
   end
  end
  soften(backpack.target)
  for _,frame in pairs(unified.bags)do soften(frame)end
 end
 for frame,entry in pairs(movers)do updateWireframe(frame,entry)end
end
function E.LayoutMoverChoices()
 local choices={}
 for frame,entry in pairs(movers)do
  if frame:IsVisible()and entry.label and entry.label.GetText then
   local title=entry.label:GetText()
   if title and title~=''then choices[#choices+1]={label=title,value=frame,order=entry.order}end
  end
 end
 table.sort(choices,function(a,b)
  if a.label==b.label then return a.order<b.order end
  return a.label<b.label
 end)
 return choices
end
function E.LayoutMoverTitle()
 local entry=active and movers[active]
 return entry and entry.label and entry.label.GetText and entry.label:GetText()or 'Selected frame'
end
function E.LayoutMoverRect(frame)
 if frame==UIParent then
  local x,y=frame:GetCenter()
  if not(x and y)then return end
  local w,h=frame:GetWidth()/2,frame:GetHeight()/2
  return x-w,x+w,y-h,y+h
 end
 if E.FrameRectInUI then return E.FrameRectInUI(frame.layoutFrame or frame)end
end
local alignEdges={left=1,right=2,bottom=3,top=4}
function E.LayoutAlignOffset(frame,reference,axis)
 if frame==reference then return end
 local source={E.LayoutMoverRect(frame)}
 local target={E.LayoutMoverRect(reference)}
 if not(source[1]and target[1])then return end
 local edge=alignEdges[axis]
 local dx,dy=0,0
 if edge then
  local delta=target[edge]-source[edge]
  if edge<=2 then dx=delta else dy=delta end
 elseif axis=='centerX'then dx=(target[1]+target[2]-source[1]-source[2])/2
 elseif axis=='centerY'then dy=(target[3]+target[4]-source[3]-source[4])/2
 else return end
 local scale=UIParent:GetEffectiveScale()
 return dx*scale,dy*scale
end
function E.SetLayoutMoverFocus(enabled)
 focusSelected=enabled
 updateWireframes()
 E.QueueLayoutMoverOrder()
end
function E.GetSelectedLayoutMover()
 if active and movers[active]and active:IsVisible()then return active end
end
function E.SelectLayoutMover(frame)
 E.CPA.SelectArrangementOwner(frame)
 local previous=active
 if previous~=frame then restoreFocus();if dragOwner then setDragOwner(nil);updateWireframes()end end
 active=frame
 focusPreview(frame)
 if previous~=frame then
  if focusSelected or dragOwner then updateWireframes()end
  if E.Setup and E.Setup.RefreshFocus then E.Setup.RefreshFocus()end
 end
 E.QueueLayoutMoverOrder()
 repaint(previous)
 if frame~=previous then repaint(frame)end
end
local function sortMovers()
 if backpack or next(bagAlphas)then updateWireframes()end
 for i=#order,1,-1 do order[i]=nil end
 for frame,entry in pairs(movers)do
  if not entry.suppressed and frame:IsVisible()then
   local scale=frame:GetEffectiveScale()
   entry.area=frame:GetWidth()*frame:GetHeight()*scale*scale
   order[#order+1]=frame
  end
 end
 table.sort(order,function(a,b)
  if a==active or b==active then return a~=active end
  local x,y=movers[a],movers[b]
  if x.area==y.area then return x.order<y.order end
  return x.area>y.area
 end)
 for i,frame in ipairs(order)do
  local level=48+i*3
  if frame:GetFrameLevel()~=level then frame:SetFrameLevel(level)end
  local grip=frame.grip or frame.gridGrip
  if grip then grip:SetFrameLevel(level+1)end
 end
end
local function sortTick(self)
 self:SetScript('OnUpdate',nil)
 sortMovers()
end
function E.QueueLayoutMoverOrder()
 if not sortDriver then sortDriver=CreateFrame('Frame')end
 sortDriver:SetScript('OnUpdate',sortTick)
end
function E.TrackLayoutMover(frame,label,module)
 local unified=E.Bags and E.Bags.Unified
 if unified and frame.target and frame.target==unified.frame and backpack~=frame then
  backpack=frame
  local function bagVisibilityChanged()
   if frame:IsVisible()then E.QueueLayoutMoverOrder()end
  end
  frame.target:HookScript('OnHide',bagVisibilityChanged)
  frame.target:HookScript('OnShow',bagVisibilityChanged)
 end
 local entry=movers[frame]
 if not entry then
  serial=serial+1
  entry={order=serial};movers[frame]=entry
  frame:SetFrameStrata('DIALOG')
  frame:HookScript('OnEnter',function(self)entry.hover=true;repaint(self)end)
  frame:HookScript('OnLeave',function(self)entry.hover=nil;repaint(self)end)
  frame:HookScript('OnMouseDown',function(self,button)
   if button=='LeftButton'or button=='RightButton'then E.SelectLayoutMover(self)end
   if button=='LeftButton'and IsAltKeyDown and E.CPA.IsClientFlag(IsAltKeyDown())and E.Setup and E.Setup.ToggleFocus then
    E.Setup.ToggleFocus()
   end
  end)
  frame:HookScript('OnDragStart',function(self)
   if active==self and not InCombatLockdown()then setDragOwner(self);updateWireframes()end
  end)
  frame:HookScript('OnDragStop',function(self)
   if dragOwner==self then setDragOwner(nil);updateWireframes()end
  end)
  frame:HookScript('OnShow',function(self)
   updateWireframe(self,entry)
   E.QueueLayoutMoverOrder()
  end)
  frame:HookScript('OnHide',function(self)
   entry.hover=nil
   E.CPA.CloseArrangementPanel(self)
   if active==self then
    restoreFocus();active=nil;setDragOwner(nil)
    if E.Setup then
     if focusSelected and E.Setup.LeaveFocus then E.Setup.LeaveFocus()
     elseif E.Setup.RefreshFocus then E.Setup.RefreshFocus()end
    end
    updateWireframes()
   else updateWireframe(self,entry)end
   repaint(self)
   E.QueueLayoutMoverOrder()
  end)
 end
 entry.label,entry.module=label,module
 if active==frame then focusPreview(frame)end
 updateWireframe(frame,entry)
 repaint(frame);E.QueueLayoutMoverOrder()
end
end

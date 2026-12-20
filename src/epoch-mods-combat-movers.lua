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
function E.MoverColor(module)
 local c=colors[module] or neutral
 return c[1],c[2],c[3]
end
function E.PaintMover(frame,label,module,hidden)
 local r,g,b=E.MoverColor(module)
 local entry=movers[frame]
 local highlighted=entry and (entry.hover or active==frame)
 if highlighted then r,g,b=1,.89,.56 end
 frame:SetBackdropBorderColor(r,g,b,highlighted and 1 or hidden and .48 or .92)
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
function E.SelectLayoutMover(frame)
 E.CPA.SelectArrangementOwner(frame)
 local previous=active
 if previous~=frame then restoreFocus()end
 active=frame
 focusPreview(frame)
 E.QueueLayoutMoverOrder()
 repaint(previous)
 if frame~=previous then repaint(frame)end
end
local function sortMovers()
 for i=#order,1,-1 do order[i]=nil end
 for frame,entry in pairs(movers)do
  if frame:IsVisible()then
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
 local entry=movers[frame]
 if not entry then
  serial=serial+1
  entry={order=serial};movers[frame]=entry
  frame:SetFrameStrata('DIALOG')
  frame:HookScript('OnEnter',function(self)entry.hover=true;repaint(self)end)
  frame:HookScript('OnLeave',function(self)entry.hover=nil;repaint(self)end)
  frame:HookScript('OnMouseDown',function(self,button)
   if button=='LeftButton'or button=='RightButton'then E.SelectLayoutMover(self)end
  end)
  frame:HookScript('OnShow',E.QueueLayoutMoverOrder)
  frame:HookScript('OnHide',function(self)
   entry.hover=nil
   E.CPA.CloseArrangementPanel(self)
   if active==self then restoreFocus();active=nil end
   repaint(self)
   E.QueueLayoutMoverOrder()
  end)
 end
 entry.label,entry.module=label,module
 if active==frame then focusPreview(frame)end
 repaint(frame);E.QueueLayoutMoverOrder()
end
end

-- Temporary drag/scale handles over existing complete module previews.
-- Temporary controls above the live frames. Changes stay in the setup draft.
do
local E=EpochModsStormscion;local S=E.Setup
if not S then return end
local N=E.NativeLayout
local minimapHeader='MinimapZoneTextButton'
local backpackAnchor='StormUIBackpackAnchor'
local handles={};S.handles=handles
local legacyPreviews={}
local WHITE=[[Interface\Buttons\WHITE8X8]]
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function uiScale()return UIParent:GetEffectiveScale()end
local function maReady()
 return MovAny and type(MovAny.frameOptions)=='table'and type(MovAny.GetFrameOptions)=='function'and type(MovAny.SyncFrame)=='function'
end
local function nativeFrame(name)
 if N and not N.LegacyOwns(name)then
  local f=_G[name]
  return f and f.SetScale and f.GetCenter and f.EnableMouse and f
 end
 if not maReady()or(MovAny.NoMove and MovAny.NoMove[name])then return end
 local frame=_G[name]
 if frame and (not MovAny.IsValidObject or MovAny:IsValidObject(frame,true))then return frame end
end
local function nativeCanScale(name)
 if name==minimapHeader then return false end
 if N and not N.LegacyOwns(name)then return true end
 return not((MovAny.NoScale and MovAny.NoScale[name])or(MovAny.ScaleWH and MovAny.ScaleWH[name]))
end
local function usesMapSample(name)
 return name=='WorldMapFrame'and N and N.WorldMapWindowed and not N.WorldMapWindowed()and not N.LegacyOwns(name)
end
local function mapSample()
 local saved=N.Get('WorldMapFrame')
 local scale=saved and saved.scale or 1
 -- The native windowed layouts share height and differ only in frame width.
 local width=WORLDMAP_SETTINGS.advanced and 593 or 623
 return saved and saved.x or 0,saved and saved.y or 0,width,437,scale
end
local function nativeOffset(name,frame,px,py)
 local x,y=frame:GetCenter()
 if x and y then
  local relative=frame:GetEffectiveScale()/uiScale()
  return x*relative-px,y*relative-py
 end
 if N and N.IsVehicleExit(name)then return -245,54-py end
 return 0,0
end
function S.StageNative(name,dx,dy,factor)
 if not S.active or InCombatLockdown()then return false,'Move native samples during setup outside combat.'end
 local f=nativeFrame(name)
 if not f then return false,'This native frame is unavailable.'end
 local m=S.moves[name]
 if not m then
  local px,py=UIParent:GetCenter()
  local legacy=not N or N.LegacyOwns(name)
  if not(px and py)or(legacy and not f:GetCenter())then return false,'Native frame geometry is not available.'end
  local effective=f:GetEffectiveScale()
  local x,y=nativeOffset(name,f,px,py)
  m={ma=legacy and MovAny or nil,options=legacy and MovAny.frameOptions or nil,frame=f,scale=f:GetScale(),effective=effective,
   x=x*uiScale(),y=y*uiScale(),dx=0,dy=0,factor=1}
  if usesMapSample(name)then
   local sx,sy,_,_,scale=mapSample()
   m.x,m.y,m.scale=sx*uiScale(),sy*uiScale(),scale
  end
  S.moves[name]=m
 elseif N and not m.ma and m.previewValue and not m.previewAbsolute and f:GetCenter()
   and (m.previewValue.attachment or m.previewValue.parentOffsetX and not m.previewValue.x)then
  local px,py=UIParent:GetCenter()
  if px and py then
   local x,y=nativeOffset(name,f,px,py)
   m.x,m.y=x*uiScale()-m.dx,y*uiScale()-m.dy
  end
 end
 m.dx=m.dx+(dx or 0);m.dy=m.dy+(dy or 0)
 if factor and factor~=1 and nativeCanScale(name)then
  local low,high=.25,2
  if name==backpackAnchor then low,high=.5,1.5 end
  local scale=math.max(low,math.min(high,m.scale*m.factor*factor))
  if name==backpackAnchor then
   local change=(scale-m.scale*m.factor)*uiScale()/2
   m.dx=m.dx-f:GetWidth()*change;m.dy=m.dy+f:GetHeight()*change
  end
  m.factor=scale/m.scale
 end
 return true
end
function S.StageNativeVisibility(name,hidden)
 if (not N or N.LegacyOwns(name))and(not maReady()or(MovAny.NoHide and MovAny.NoHide[name]))then return false,'Visibility for this native frame is unavailable.'end
 local ok,message=S.StageNative(name,0,0,1)
 if ok then S.moves[name].hidden=not not hidden end
 return ok,message
end
local function legacyGeometry(m,scale,x,y)
 local f,ma=m.frame,m.ma
 local lockedPoint,lockedScale=f.MAPoint,f.MAScaled
 if scale and f:GetScale()~=scale then
  if lockedScale then ma:UnlockScale(f)end
  f:SetScale(scale)
  if lockedScale then ma:LockScale(f)end
 end
 if lockedPoint then ma:UnlockPoint(f)end
 f:ClearAllPoints()
 if x then
  local effective=f:GetEffectiveScale()
  f:SetPoint('CENTER',UIParent,'CENTER',x/effective,y/effective)
 else
  for _,point in ipairs(m.legacyPoints)do f:SetPoint(unpack(point,1,5))end
 end
 if lockedPoint then ma:LockPoint(f)end
end
local function previewLegacyOpacity(m)
 local frame=m.frame
 if not m.legacyOpacity then
  local original={alpha=frame:GetAlpha(),children={}}
  for _,child in pairs(frame.attachedChildren or {})do original.children[child]=child:GetAlpha()end
  m.legacyOpacity=original
 end
 frame:SetAlpha(m.alpha)
 for child in pairs(m.legacyOpacity.children)do child:SetAlpha(m.alpha)end
 if frame.OnMAAlpha then frame:OnMAAlpha(m.alpha)end
end
local function restoreLegacyPreviews()
 if InCombatLockdown()then return end
 for name,m in pairs(legacyPreviews)do
  if m.frame==_G[name] and m.ma==MovAny and m.options==MovAny.frameOptions then
   if m.legacyPoints then legacyGeometry(m,m.scale)end
   local original=m.legacyOpacity
   if original then
    m.frame:SetAlpha(original.alpha)
    if m.frame.OnMAAlpha then m.frame:OnMAAlpha(original.alpha)end
    for child,alpha in pairs(original.children)do child:SetAlpha(alpha)end
    m.legacyOpacity=nil
   end
  end
  legacyPreviews[name]=nil
 end
end
function S.RestoreNativePreviews()
 if N then N.ClearPreviews()end
 restoreLegacyPreviews()
 for _,m in pairs(S.moves)do m.liveGeometry,m.previewAbsolute,m.needsReplay=nil,nil,nil end
end
local function nativeValues(name,m,dx,dy,factor,dragging)
 local value=m.previewValue
 if dragging and value then value=clone(value)end
 if not value then value=clone(N.Get(name)or{})end
 if m.comboPoints then value.comboPoints=m.comboPoints end
 local geometry=dx~=0 or dy~=0 or factor~=1 or m.hasGeometry
 if geometry then
  value.x,value.y=(m.x+dx)/uiScale(),(m.y+dy)/uiScale()
  value.scale=m.scale*factor
 end
 if m.hidden~=nil then value.hidden=m.hidden end
 if m.alpha~=nil then value.alpha=m.alpha end
 if m.width~=nil then value.width=m.width end
 if m.height~=nil then value.height=m.height end
 if not dragging then m.previewValue,m.hasGeometry=value,geometry end
 return value,geometry
end
local function previewNative(name,dx,dy,factor,dragging)
 local m=S.moves[name]
 if not m or InCombatLockdown()then return end
 if m.ma then
  if m.ma~=MovAny or m.options~=MovAny.frameOptions then return end
  if dx~=0 or dy~=0 or factor~=1 or m.legacyPoints then
   if not m.legacyPoints then
    m.legacyPoints={}
    for i=1,m.frame:GetNumPoints()do m.legacyPoints[i]={m.frame:GetPoint(i)}end
   end
   legacyGeometry(m,m.scale*factor,m.x+dx,m.y+dy)
  end
  if m.alpha~=nil then previewLegacyOpacity(m)end
  if m.comboPoints then N.SetPreview(name,{comboPoints=m.comboPoints})end
  legacyPreviews[name]=m
 elseif N then
  local value,geometry=nativeValues(name,m,dx,dy,factor,dragging)
  m.previewAbsolute=geometry and (dragging or value.attachment~=nil)or nil
  N.SetPreview(name,value,value.attachment and m.previewAbsolute)
 end
 m.liveGeometry=true
end
local function settleNativePreview(name)
 local m=S.moves[name]
 local value=m and not m.ma and m.previewValue
 if not value or not N then return end
 if value.attachment then
  if not m.previewAbsolute then return end
  N.UpdateAttachment(value)
  m.previewAbsolute=nil
  N.SetPreview(name,value)
  return true
 end
 return N.AttachPosition and N.AttachPosition(name,value)
end
local function replayNative(name,m)
 if m.ma then previewNative(name,m.dx,m.dy,m.factor)
 elseif N and m.previewValue then N.SetPreview(name,m.previewValue);m.liveGeometry=true
 elseif N then
  N.SetPreview(name,nil)
  if m.dx~=0 or m.dy~=0 or m.factor~=1 or m.hidden~=nil or m.alpha~=nil then
   previewNative(name,m.dx,m.dy,m.factor);settleNativePreview(name)
  end
 end
 m.previewAbsolute,m.needsReplay=nil,nil
end
function S.CommitMoves()
 if InCombatLockdown()then return false,'Apply native layout outside combat.'end
 for name,m in pairs(S.moves)do
  if m.frame~=_G[name]or(m.ma and(not maReady()or m.ma~=MovAny or m.options~=MovAny.frameOptions))then
   return false,'The native frame provider changed during arrangement. Reopen Arrange Frames.'
  end
  if (m.attachmentChanged or m.visibilityChanged)and N.LegacyOwns(name)then
   return false,'The native frame provider changed during arrangement. Reopen Arrange Frames.'
  end
  if m.comboPoints and N.LegacyOwns('ComboFrame')then
   return false,'MoveAnything now controls the native combo points. Reopen Arrange Frames.'
  end
 end
 restoreLegacyPreviews()
 local applied={}
 local ok,err=pcall(function()
  for name,m in pairs(S.moves)do
   local moved=m.dx~=0 or m.dy~=0 or m.factor~=1
   if m.ma and(moved or m.hidden~=nil or m.alpha~=nil)then
    local old=clone(MovAny.frameOptions[name]);local opt=clone(MovAny:GetFrameOptions(name,true,true))
    opt.disabled=nil
    if m.factor~=1 then opt.scale=m.scale*m.factor end
    if moved then
     opt.pos={'CENTER','UIParent','CENTER',(m.x+m.dx)/(m.effective*m.factor),(m.y+m.dy)/(m.effective*m.factor)}
    end
    if m.hidden~=nil then opt.hidden=m.hidden or nil end
    if m.alpha~=nil then opt.alpha=m.alpha end
    applied[#applied+1]={name=name,old=old,new=opt}
    if old and old.hidden and m.hidden==false and MovAny.ShowFrame then MovAny:ShowFrame(m.frame,true)end
    MovAny.frameOptions[name]=opt;MovAny:SyncFrame(name)
   end
  end
 end)
 if not ok then
  for i=#applied,1,-1 do local a=applied[i]
   if MovAny.ResetAll then pcall(MovAny.ResetAll,MovAny,_G[a.name],a.new,true)end
   MovAny.frameOptions[a.name]=a.old
   if a.old then pcall(MovAny.SyncFrame,MovAny,a.name)end
  end
  return false,'MoveAnything could not apply the layout: '..tostring(err)
 end
 if N then
  for name,frame in pairs(S.legacyLayoutFrames or{})do
   local m=S.moves[name]
   local old=N.Get(name)
   local opt=MovAny and MovAny.frameOptions and MovAny.frameOptions[name]
   if opt and(N.LegacyOwns(name)or m and m.ma)and(not old or m)then
    local x,y=frame:GetCenter()
    local px,py=UIParent:GetCenter()
    local effective=frame:GetEffectiveScale()
    if m or(x and px)then
     local value=clone(old or{})
     value.x=m and(m.x+m.dx)/uiScale()or x*effective/uiScale()-px
     value.y=m and(m.y+m.dy)/uiScale()or y*effective/uiScale()-py
     value.scale=m and m.scale*m.factor or frame:GetScale()
     value.alpha=tonumber(opt.alpha)or(not opt.hidden and frame:GetAlpha())or nil
     value.hidden=not not opt.hidden
     N.Set(name,value)
    end
   end
  end
  for name,m in pairs(S.moves)do
   if not m.ma then
    local value=clone(N.Get(name)or {})
    if m.dx~=0 or m.dy~=0 or m.factor~=1 then
     local preview=m.liveGeometry and m.previewValue
     if preview and preview.parentOffsetX and not preview.x then
      value.parentOffsetX,value.parentOffsetY=preview.parentOffsetX,preview.parentOffsetY
      value.x,value.y,value.targetOffsetX,value.targetOffsetY=nil,nil,nil,nil
     else
      value.x,value.y=(m.x+m.dx)/uiScale(),(m.y+m.dy)/uiScale()
     end
     value.scale=m.scale*m.factor
    end
    if m.attachmentChanged or value.attachment and m.hasGeometry then
     local preview=m.previewValue
     value.attachment=clone(preview.attachment)
     value.x,value.y=preview.x,preview.y
    elseif value.attachment and (m.dx~=0 or m.dy~=0)then
     N.UpdateAttachment(value)
    end
    if m.visibilityChanged then value.visibilityRule=m.previewValue.visibilityRule end
    if m.hidden~=nil then value.hidden=m.hidden end
    for _,key in ipairs({'alpha','width','height'})do if m[key]~=nil then value[key]=m[key]end end
    if m.comboPoints then value.comboPoints=N.NormalizeComboPoints(m.comboPoints)end
    if next(value)or m.visibilityChanged or m.comboPoints then N.Set(name,next(value)and value or nil,m.dx~=0 or m.dy~=0)end
   elseif m.comboPoints then
    local value=clone(N.Get(name)or{})
    value.comboPoints=N.NormalizeComboPoints(m.comboPoints)
    N.Set(name,next(value)and value or nil)
   end
  end
 end
 return true
end
local function dragFactor(h,d,dx,dy)
 local change=(dx*d.width-dy*d.height)/math.max(1,d.width*d.width+d.height*d.height)
 return math.max(h.low/d.scale,math.min(h.high/d.scale,1+change))
end
local function cornerOffset(d,factor)
 return d.width*(factor-1)/2,-d.height*(factor-1)/2
end
local function nudge(h,dx,dy)
 if h.capture then h.capture()end
 local ok,message=h.save(dx,dy,1,true)
 if ok==false then
  if message then E.Print(message)end
  return
 end
 h.geometryTouched=true
 S.previewMoved=true
 if h.apply then h.apply()end
 if E.QueueLayoutMoverOrder then E.QueueLayoutMoverOrder()end
 return true
end
local function finishDrag(h)
 local d=h.drag;if not d then return end
 h.drag=nil;h:SetScript('OnUpdate',nil)
 if h.nativeMoving then h.target:StopMovingOrSizing();h.nativeMoving=nil end
 h.target.stormLayoutDragging=nil
 if not S.active or InCombatLockdown()then return end
 local x,y=GetCursorPosition();local dx,dy=x-d.x,y-d.y
 local ok,message
 if d.resize then
  if h.reflow then
   h.reflow(dx,dy,d.columns,d.pitch)
  else
   local factor=dragFactor(h,d,dx,dy)
   h.target:SetScale(d.frameScale)
   local ox,oy=0,0
   if h.cornerScale then ox,oy=cornerOffset(d,factor)end
   ok,message=h.save(ox,oy,factor)
  end
 else
  ok,message=h.save(dx,dy,1)
 end
 if ok==false and message then E.Print(message)else S.previewMoved=true end
 if h.apply then h.apply()end
 if E.QueueLayoutMoverOrder then E.QueueLayoutMoverOrder()end
end
local function startDrag(h,resize,keepEditor)
 if not S.active or InCombatLockdown()then return end
 local x,y=GetCursorPosition();local scale=h.scale()
 h.drag={x=x,y=y,resize=resize,scale=scale,frameScale=h.target:GetScale(),width=h.target:GetWidth()*h.target:GetEffectiveScale(),height=h.target:GetHeight()*h.target:GetEffectiveScale()}
 if resize and h.reflow then h.drag.columns,h.drag.pitch=h.gridSize()end
 if h.capture and not resize then h.capture()end
 if E.SelectLayoutMover then E.SelectLayoutMover(h)end
 if S.visibilityMenu and not keepEditor then S.visibilityMenu:Hide()end
 h.target.stormLayoutDragging=true
 h.geometryTouched=true
 if h.liveDrag then
  if h.beginLiveDrag and h.beginLiveDrag()==false then h.drag=nil;h.target.stormLayoutDragging=nil;return end
  local d=h.drag
  local _,_,_,gx,gy=h.target:GetPoint(1)
  local relative=h.target:GetEffectiveScale()/uiScale()
  d.guideX,d.guideY=(gx or 0)*relative,(gy or 0)*relative
  d.lastX,d.lastY=d.x,d.y
  h:SetScript('OnUpdate',function()
   if InCombatLockdown()then return end
   local cx,cy=GetCursorPosition()
   if d.lastX==cx and d.lastY==cy then return end
   d.lastX,d.lastY=cx,cy
   local dx,dy=cx-d.x,cy-d.y
   local factor=resize and dragFactor(h,d,dx,dy)or 1
   if resize then dx,dy=cornerOffset(d,factor)end
   h.liveDrag(dx,dy,factor)
   h.target:SetScale(d.frameScale*factor)
   local effective=h.target:GetEffectiveScale()
   h.target:ClearAllPoints()
   h.target:SetPoint('CENTER',UIParent,'CENTER',(d.guideX*uiScale()+dx)/effective,(d.guideY*uiScale()+dy)/effective)
  end)
 elseif resize then h:SetScript('OnUpdate',function()
  local d=h.drag;if not d then return end
  local cx,cy=GetCursorPosition()
  if h.reflow then
   if h.reflow(cx-d.x,cy-d.y,d.columns,d.pitch)and h.apply then h.apply()end
  else
   local f=dragFactor(h,d,cx-d.x,cy-d.y)
   h.target:SetScale(d.frameScale*f)
  end
 end)else h.target:SetMovable(true);h.target:StartMoving();h.nativeMoving=true end
end
local function add(target,label,scale,save,apply,low,high,cosmetic,module,independent)
 if not target then return end
 local h=handles[target]
 if not h then
  h=CreateFrame('Frame',nil,independent and UIParent or target);handles[target]=h;h.target=target
  h:SetAllPoints(target);h:SetFrameLevel(target:GetFrameLevel()+80)
  if independent then h:SetFrameStrata('DIALOG')end
  h:EnableMouse(true);h:RegisterForDrag('LeftButton');h:SetBackdrop({edgeFile=WHITE,edgeSize=1});h:SetBackdropBorderColor(.35,.8,1,.8)
  h.label=h:CreateFontString(nil,'OVERLAY');E.CPA.Font(h.label,10,'OUTLINE');h.label:SetPoint('BOTTOM',h,'TOP',0,3)
  h.grip=CreateFrame('Button',nil,h);h.grip:SetSize(12,12);h.grip:SetPoint('BOTTOMRIGHT',h,'BOTTOMRIGHT',0,0)
  h.grip:EnableMouse(true)
  local t=h.grip:CreateTexture(nil,'OVERLAY');t:SetAllPoints(h.grip);t:SetTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
  h.grip.art=t
  h.grip:RegisterForDrag('LeftButton');h.grip:SetScript('OnDragStart',function()startDrag(h,true)end);h.grip:SetScript('OnDragStop',function()finishDrag(h)end)
  h:SetScript('OnDragStart',function()startDrag(h,false)end);h:SetScript('OnDragStop',function()finishDrag(h)end)
  if h.EnableMouseWheel then
   h:EnableMouseWheel(true)
   h:SetScript('OnMouseWheel',function(_,delta)
    if delta==0 or h.drag or InCombatLockdown()or not S.active then return end
    local current=h.scale()
    local value=math.max(h.low,math.min(h.high,current+(delta>0 and .05 or -.05)))
    if value==current then return end
    local ok=h.save(0,0,value/current)
    if ok~=false then
     S.previewMoved=true
     if h.apply then h.apply()end
     local menu=S.visibilityMenu
     if menu and menu.owner==h and menu:IsShown()and h.getOption then
      local box=menu.inputs.scale.box
      local scale=h.getOption('scale')
      if scale and (not box.HasFocus or not box:HasFocus())then box:SetText(tostring(math.floor(scale+.5)))end
      if scale and h.backpackSlider and menu.backpackScale then menu.backpackScale:SetValue(scale)end
     end
    end
   end)
  end
 end
 h.scale,h.save,h.apply,h.low,h.high=scale,save,apply,low or .25,high or 2
 h.nudge=nudge
 -- Only dim standalone samples. Live Blizzard frames and borrowed bag buttons stay untouched.
 if module=='nearby'or module=='combatMeter'or module=='displays'or module=='questing'or module=='itemrack'or module=='auras'or module=='nameplates'then
  h.previewFrame=target
 end
 h.label:SetText(label);h.module=module
 if E.TrackLayoutMover then E.TrackLayoutMover(h,h.label,module)end
 if E.PaintMover then E.PaintMover(h,h.label,module)end
 h:Show();if cosmetic then h.grip:Hide()else h.grip:Show()end
 if not h.session then
  h.points={};for i=1,target:GetNumPoints()do h.points[i]={target:GetPoint(i)}end;h.originalScale=target:GetScale();h.session=true
 end
 return h
end
function S.ClearHandles()
 local combat=InCombatLockdown();S.deferredHandleRestore=combat or nil
 if S.visibilityMenu then S.visibilityMenu:Hide();S.visibilityMenu.owner=nil end
 for _,h in pairs(handles)do
  if h.session then
   if h.drag then
    h.drag=nil;h:SetScript('OnUpdate',nil);h.target.stormLayoutDragging=nil
    local move=h.nativeName and S.moves[h.nativeName]
    if move then move.needsReplay=true end
    for _,name in ipairs(h.nativeDragNames or {})do
     if S.moves[name]then S.moves[name].needsReplay=true end
    end
   end
   if h:IsShown()then h:Hide()end
   if not combat then
    if h.nativeMoving then h.target:StopMovingOrSizing();h.nativeMoving=nil end
    if h.geometryTouched then
     h.target:ClearAllPoints();for _,p in ipairs(h.points)do h.target:SetPoint(unpack(p))end;h.target:SetScale(h.originalScale)
     h.target.anchorScale=nil;h.target.setupScale=1
    end
    h.session=nil;h.geometryTouched=nil;h.restore=nil;h.appliedDraft=nil
   end
  end
 end
end
local nativeGuides={}
local nativeUnits={{'PlayerFrame','Player frame'},{'TargetFrame','Target frame'},{'TargetFrameToT','Target of target'}}
local nativeExtras={{'FocusFrame','Focus'},{'FocusFrameToT','Target of focus'},{'PetFrame','Pet'},
 {'WatchFrame','Quest tracker'},{'ChatFrame1','Main chat'},{'CastingBarFrame','Blizzard cast bar'},
 {'WorldMapFrame','World map'},{'DurabilityFrame','Durability'},{'UIErrorsFrame','Error text'},
 {'BankFrame','Bank'},{'QuestTimerFrame','Quest timer'},
 {'TotemFrame','Totems'},{'RuneFrame','Runes'},
 {'VehicleSeatIndicator','Vehicle seats'}}
local partyFrames={}
local lootRolls={}
for i=1,4 do
 local entry={'GroupLootFrame'..i,'Loot roll '..i}
 lootRolls[#lootRolls+1]=entry;nativeExtras[#nativeExtras+1]=entry
end
for i=1,4 do
 partyFrames[#partyFrames+1]={'PartyMemberFrame'..i,'Party member '..i}
 partyFrames[#partyFrames+1]={'PartyMemberFrame'..i..'PetFrame','Party pet '..i}
end
for i=1,3 do nativeExtras[#nativeExtras+1]={'MirrorTimer'..i,'Breath / environmental timer '..i}end
local function placeGuide(name,frame,dx,dy,factor)
 if not(frame and E.FrameRectInUI)then return end
 local l,r,b,t=E.FrameRectInUI(frame)
 local cx,cy=UIParent:GetCenter()
 if not(cx and cy)then return end
 local guide=nativeGuides[name]
 local x,y,w,h
 local m=S.moves[name]
 if usesMapSample(name)then
  local scale
  x,y,w,h,scale=mapSample()
  if m and m.liveGeometry then x,y,scale=(m.x+m.dx)/uiScale(),(m.y+m.dy)/uiScale(),m.scale*m.factor end
  w,h=w*scale,h*scale
 elseif l then x,y,w,h=(l+r)/2-cx,(b+t)/2-cy,r-l,t-b
 else
  local relative=frame:GetEffectiveScale()/uiScale()
  x,y=nativeOffset(name,frame,cx,cy)
  w,h=frame:GetWidth()*relative,frame:GetHeight()*relative
 end
 if not guide then
  guide=CreateFrame('Frame',nil,UIParent);nativeGuides[name]=guide
  guide:SetFrameStrata('DIALOG');guide:SetClampedToScreen(true)
 end
 if name==backpackAnchor and N.BackpackGuideSize then
  local width,height=N.BackpackGuideSize()
  local scale=frame:GetEffectiveScale()/uiScale()
  width,height=width*scale,height*scale
  x,y=x+(w-width)/2,y+(height-h)/2
  w,h=width,height
 end
 x=x+(dx or 0)/uiScale();y=y+(dy or 0)/uiScale()
 if m and m.width and frame:GetWidth()>0 then w=w*m.width/frame:GetWidth()end
 if m and m.height and frame:GetHeight()>0 then h=h*m.height/frame:GetHeight()end
 guide:SetSize(math.max(64,w),math.max(22,h));guide:SetScale(factor);guide:ClearAllPoints()
 guide:SetPoint('CENTER',UIParent,'CENTER',x/factor,y/factor);guide:Show()
 return guide
end
local function refreshAttachedGuides(owner)
 if not (N and N.AttachedTo)then return end
 for name,guide in pairs(nativeGuides)do
  if guide:IsShown()and name~=owner then
   local parent,visited=N.AttachedTo(name),{}
   while type(parent)=='string'and not visited[parent]do
    if parent==owner then placeGuide(name,nativeFrame(name),nil,nil,1);break end
    visited[parent]=true;parent=N.AttachedTo(parent)
   end
  end
 end
end
local function paintVisibility(h,hidden)
 h.layoutHidden=hidden
 h.label:SetText(hidden and(h.visibilityLabel..' (hidden)')or h.visibilityLabel)
 if E.PaintMover then E.PaintMover(h,h.label,h.module,hidden)
 elseif hidden then h:SetBackdropBorderColor(1,.67,.27,.95)
 else h:SetBackdropBorderColor(.35,.8,1,.8)end
end
local function toggleGuide(h)
 if not S.active or not h or not h.setHidden or h.drag or InCombatLockdown()then return end
 local hidden=not h.layoutHidden
 local ok,message=h.setHidden(hidden)
 if ok==false then if message then E.Print(message)end;return end
 paintVisibility(h,hidden)
 S.previewMoved=true
 if h.apply then h.apply()end
 return true
end
local moverNumbers={{'scale','Scale (%)'},{'alpha','Opacity (%)'},{'width','Width'},{'height','Height'},
 {'tileGap','Member spacing'},{'groupGap','Group spacing'},
 {'iconSize','Icon size'},{'columns','Items per line'},{'limit','Maximum icons'},{'gap','Icon spacing'},
 {'meterSpacing','Meter spacing'},{'segmentSpacing','Segment spacing'},{'pillGap','Pill gap (px)'},
 {'barSpacing','Bar spacing'},{'shieldSpacing','Shield spacing'},{'backdrop','Backdrop (%)'}}
local moverToggles={{'stacks','Show stack counts'},{'borderless','Hide border'},
 {'showCastIcon','Show spell icon'},{'contextCastColors','Color by spell type'},{'showCastSpark','Moving spark'},{'showLagSpark','Lag spark'},
 {'minimalTimeline','Minimal timeline'},{'timelineUpwards','Grow timeline upwards'},
 {'myBuffs','My major buffs'},{'timelineBackground','Timeline background'}}
local function backpackSlider(menu)
 if menu.backpackScale then return menu.backpackScale end
 local W,controls=E.ConfigWidgets,E.UIControls
 local slider=controls.Slider(menu);menu.backpackScale=slider
 slider:SetSize(112,18)
 slider:SetMinMaxValues(50,150);slider:SetValueStep(1)
 slider.label=W.text(menu,'Bag scale',12,0,10,170)
 slider.edit=W.editBox(menu,42,21)
 slider.unit=W.text(menu,'%',0,0,9,12)
 slider.unit:ClearAllPoints();slider.unit:SetPoint('LEFT',slider.edit,'RIGHT',3,0)
 local function restore()
  local owner=menu.owner
  if not owner or not owner.backpackSlider then return end
  local value=owner.getOption('scale')
  slider:SetValue(value);slider.edit:SetText(tostring(value))
 end
 local function commit(value)
  local owner=menu.owner
  if not owner or not owner.backpackSlider or InCombatLockdown()or not S.active then return false end
  owner.setOption('scale',math.max(50,math.min(150,math.floor(value+.5))))
  S.previewMoved=true;owner.apply()
  restore()
 end
 slider:SetScript('OnValueChanged',function(_,value)
  slider.edit:SetText(tostring(math.floor(value+.5)))
 end)
 controls.BindSliderRelease(slider,function()end,function(self,apply)
  if apply then commit(self:GetValue())else restore()end
 end)
 controls.BindNumber(slider.edit,commit,restore)
 if W.tip then W.tip(slider,'Release to resize Bags in this layout draft. Lock layout saves it.')end
 return slider
end

local function showVisibilityMenu(h)
 if not(h.setHidden or h.setOption)or not E.ConfigWidgets then return end
 if E.SelectLayoutMover then E.SelectLayoutMover(h)end
 local menu=S.visibilityMenu
 if not menu then
  menu=CreateFrame('Frame','StormUIArrangeFrameOptions',UIParent);S.visibilityMenu=menu
  menu:SetSize(155,37);menu:SetFrameStrata('FULLSCREEN_DIALOG');menu:SetClampedToScreen(true)
  E.CPA.SetArrangementPanelAppearance(menu)
  E.CPA.ConfigureArrangementPanel(menu)
  menu.title=E.ConfigWidgets.text(menu,'',12,-5,10)
  menu.title:SetHeight(23);menu.title:SetJustifyV('MIDDLE')
  if menu.title.SetWordWrap then menu.title:SetWordWrap(false)end
  menu.toggle=E.ConfigWidgets.button(menu,'',132,function()
   local owner=menu.owner
   if toggleGuide(owner)then showVisibilityMenu(owner)end
  end)
  menu.move=E.ConfigWidgets.button(menu,'Drag to move',162,function()end)
  menu.move:RegisterForDrag('LeftButton')
  menu.move:SetScript('OnDragStart',function(self)
   self.mover=menu.owner
   if self.mover then startDrag(self.mover,false,true)end
  end)
  menu.move:SetScript('OnDragStop',function(self)
   local mover=self.mover;self.mover=nil
   if mover then finishDrag(mover)end
  end)
  menu.inputs={}
  for _,row in ipairs(moverNumbers)do
   local key=row[1]
   local label=E.ConfigWidgets.text(menu,row[2],12,-5,10,104)
   local box=E.ConfigWidgets.editBox(menu,56,21)
   E.UIControls.BindNumber(box,function(value)
    local owner=menu.owner
    if not owner or not owner.setOption or InCombatLockdown()then return false end
    owner.setOption(key,value)
    S.previewMoved=true
    if owner.apply then owner.apply()end
    if owner and menu.owner==owner then showVisibilityMenu(owner)end
   end,function()if menu.owner then showVisibilityMenu(menu.owner)end end)
   menu.inputs[key]={label=label,box=box}
  end
  menu.choices={}
 for _,spec in ipairs({{'growth','Grow first',{'Right','Left','Up','Down'}},{'wrapRows','New rows',{'Down','Up'}},
  {'wrapColumns','New columns',{'Right','Left'}},
  {'alignment','Last line',{'Start','Center','End'}},
  {'timelineAuras','Auras',{'Both','Buffs','Debuffs'}}})do
   local key,caption,values=spec[1],spec[2],spec[3]
   local choices={}
   for index,value in ipairs(values)do choices[index]={value=index,label=value}end
   local label=E.ConfigWidgets.text(menu,caption,12,0,10,72)
   local drop=E.ConfigWidgets.dropdown(menu,'',105,function(self)
    local owner=menu.owner
    if not owner or not owner.getOption or not E.ResourceChoiceMenu then return end
    E.ResourceChoiceMenu(self,choices,owner.getOption(key),function(value)
     if InCombatLockdown()or not S.active then return end
     owner.setOption(key,value);S.previewMoved=true;owner.apply();showVisibilityMenu(owner)
    end)
   end)
   menu.choices[key]={label=label,button=drop,names=values}
  end
  menu.toggles={}
  for _,spec in ipairs(moverToggles)do
   local key=spec[1]
   menu.toggles[key]=E.ConfigWidgets.checkbox(menu,spec[2],-6,false,function(value)
    local owner=menu.owner
    if InCombatLockdown()or not S.active or not owner then return end
    owner.setOption(key,value);S.previewMoved=true;owner.apply()
    if key=='minimalTimeline'then showVisibilityMenu(owner)end
   end)
  end
  menu.stack=menu.toggles.stacks
  if E.ConfigReturnButton then
   menu.openSettings=E.ConfigReturnButton(menu,function()
    local owner=menu.owner
    if owner then return owner.settingsModule or'general',owner.settingsSection end
   end,132)
  end
  menu:HookScript('OnHide',function()
   menu.owner=nil
   for _,row in pairs(menu.inputs)do row.box:ClearFocus()end
  end)
 end
 menu.owner=h
 if not menu.userPlaced then menu:ClearAllPoints();menu:SetPoint('BOTTOM',h,'TOP',0,17)end
 menu:SetWidth(h.setOption and 206 or 155)
 local y=-33
 if h.resetOptions then
  if not menu.reset then
   menu.reset=E.ConfigWidgets.resetButton(menu,'Reset this bar’s position, scale and size.',function()
    local owner=menu.owner
    if not owner or not owner.resetOptions or not S.active or InCombatLockdown()then return end
    owner.resetOptions();S.previewMoved=true;owner.apply();showVisibilityMenu(owner)
   end)
   menu.reset:SetPoint('RIGHT',menu.close,'LEFT',-3,0)
  end
  menu.reset:Show()
 elseif menu.reset then menu.reset:Hide()end
 menu.title:SetWidth(menu:GetWidth()-42-(h.resetOptions and menu.reset:GetWidth()+3 or 0))
 local label=h.label or h.title
 menu.title:SetText(h.visibilityLabel or (label and label.GetText and label:GetText())or'Frame options')
 if h.setHidden then
  menu.toggle:ClearAllPoints();menu.toggle:SetPoint('TOP',menu,'TOP',0,y)
  menu.toggle:Show();y=y-menu.toggle:GetHeight()-6
 else menu.toggle:Hide()end
 if h.module=='auras'and h.getOption then
  menu.move:ClearAllPoints();menu.move:SetPoint('TOP',menu,'TOP',0,y)
  menu.move:Show();y=y-menu.move:GetHeight()-6
 else menu.move:Hide()end
 for _,spec in ipairs(moverNumbers)do
  local key=spec[1]
  local row=menu.inputs[key]
  local value=not (h.backpackSlider and key=='scale')and h.setOption and h.getOption(key)
  if value then
   if key=='columns'then row.label:SetText(h.backpackSlider and 'Bag width (slots)'or spec[2])end
   if key=='limit'then row.label:SetText(h.timerGroup and 'Max timers'or spec[2])end
   row.box:ClearAllPoints();row.box:SetPoint('TOPRIGHT',menu,'TOPRIGHT',-12,y)
   row.label:ClearAllPoints();row.label:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-3)
   row.box:SetText(string.format('%g',value));row.box:Show();row.label:Show()
   y=y-24
  else row.box:Hide();row.label:Hide()end
 end
 for _,key in ipairs({'growth','wrapRows','wrapColumns','alignment','timelineAuras'})do
  local row=menu.choices[key]
  local value=h.setOption and h.getOption(key)
  if value then
   row.label:ClearAllPoints();row.label:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-5)
   row.button:ClearAllPoints();row.button:SetPoint('TOPRIGHT',menu,'TOPRIGHT',-12,y)
   row.button:SetText(row.names[value]);row.button:Show();row.label:Show();y=y-row.button:GetHeight()-3
  else row.button:Hide();row.label:Hide()end
 end
 for _,spec in ipairs(moverToggles)do
  local key=spec[1]
  local toggle=menu.toggles[key]
  local value=h.setOption and h.getOption(key)
  if h.setOption and value~=nil then
   toggle:ClearAllPoints();toggle:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y)
   toggle.label:ClearAllPoints();toggle.label:SetPoint('LEFT',toggle,'RIGHT',6,0)
   toggle:SetChecked(value);toggle:Show();toggle.label:Show();y=y-24
  else toggle:Hide();toggle.label:Hide()end
 end
 if h.backpackSlider then
  local slider=backpackSlider(menu)
  slider.label:ClearAllPoints();slider.label:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-1)
  slider:ClearAllPoints();slider:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-16)
  slider.edit:ClearAllPoints();slider.edit:SetPoint('LEFT',slider,'RIGHT',8,-1)
  local value=h.getOption('scale')
  slider:SetValue(value);slider.edit:SetText(tostring(value))
  slider.label:Show();slider.edit:Show();slider.unit:Show();slider:Show();y=y-40
 elseif menu.backpackScale then
  local slider=menu.backpackScale
  slider:Hide();slider.label:Hide();slider.edit:Hide();slider.unit:Hide()
 end
 if menu.openSettings then
  if h.backpackSlider then menu.openSettings:Hide()
  else
   menu.openSettings:ClearAllPoints();menu.openSettings:SetPoint('TOP',menu,'TOP',0,y)
   menu.openSettings:Show();y=y-menu.openSettings:GetHeight()
  end
 end
 menu:SetHeight(-y+8)
 if not menu.userPlaced and h.module=='auras'and h.getOption and E.FrameRectInUI then
  local left,right=E.FrameRectInUI(h)
  local screenLeft=UIParent.GetLeft and UIParent:GetLeft()or 0
  if right and left then
   menu:ClearAllPoints()
   if UIParent:GetWidth()+screenLeft-right>=menu:GetWidth()+8 or right-screenLeft<UIParent:GetWidth()/2 then
    menu:SetPoint('TOPLEFT',h,'TOPRIGHT',8,0)
   else menu:SetPoint('TOPRIGHT',h,'TOPLEFT',-8,0)end
  end
 end
 menu.toggle:SetText((h.layoutHidden and'Show 'or'Hide ')..(h.visibilitySubject or'frame'))
 E.CPA.ShowArrangementPanel(menu,h)
end
function S.CloseMoverMenu(handle)
 local menu=S.visibilityMenu
 if menu and menu.owner==handle then
  menu:Hide()
 end
end
function S.ToggleMoverMenu(handle)
 if InCombatLockdown()then return end
 local menu=S.visibilityMenu
 if menu and menu.owner==handle and menu:IsShown()then S.CloseMoverMenu(handle)
 else showVisibilityMenu(handle)end
end
local function guideVisibility(h,label,hidden,save,open)
 h.visibilityLabel,h.setHidden=label,save
 paintVisibility(h,hidden)
 if save or h.setOption or open then
  h:SetScript('OnMouseUp',function(self,button)
   if self.drag or InCombatLockdown()then return end
   if button=='RightButton'and (self.nativeName=='MinimapCluster'or self.settingsSection=='minimapLayout')
    and E.ToggleMinimapArrangement and not E.CPA.IsClientFlag(IsShiftKeyDown())then
    E.ToggleMinimapArrangement();return
   end
   if (button=='LeftButton'or button=='RightButton')and E.SelectLayoutMover then E.SelectLayoutMover(self)end
   if button=='LeftButton'then
    if open then open(self)else showVisibilityMenu(self)end
   elseif button=='RightButton'and toggleGuide(self)and S.visibilityMenu and S.visibilityMenu.owner==self and S.visibilityMenu:IsShown()then showVisibilityMenu(self)end
  end)
 end
end
local attachPartyGroup
local nativeSettings={
 PlayerFrame={'playerframe','Health and power bars'},TargetFrame={'playerframe','Health and power bars'},
 TargetFrameToT={'playerframe','Health and power bars'},FocusFrame={'playerframe'},FocusFrameToT={'playerframe'},PetFrame={'playerframe'},
 MinimapCluster={'minimapControls','minimapLayout'},WorldMapFrame={'interface','map_coordinates'},
 CastingBarFrame={'horizontalBars','horizontal_timers'},BankFrame={'bags','unified'},
 [backpackAnchor]={'bags','unified'},
 ChatFrame1={'chat'},UIErrorsFrame={'interface','errors'},
}
local function showNativeBags(hidden)
 if hidden and GetCursorInfo and GetCursorInfo()then return false,'Clear the cursor before hiding the backpack.'end
 if not (OpenBag and CloseBag and IsBagOpen)then return false end
 if hidden then
  local ids={}
  for _,name in ipairs(ContainerFrame1.bags or {})do
   local frame=_G[name]
   if frame and frame:IsShown()then
    local id=frame:GetID()
    if N.IsCarriedBag(id)then ids[#ids+1]=id end
   end
  end
  S.hiddenNativeBags=ids
  for _,id in ipairs(ids)do CloseBag(id)end
 else
  local ids=S.hiddenNativeBags or {};S.hiddenNativeBags=nil
  for _,id in ipairs(ids)do if not IsBagOpen(id)then OpenBag(id)end end
 end
 return true
end
local function attachRangeGuide(guide)
 local range=E.PlayerFrame and E.PlayerFrame.TargetRange
 if not range or not E.ModuleEnabled('playerframe')then return end
 local cfg=E.Settings('playerframe')
 if not cfg.targetRange then return end
 local host=guide.rangeHost
 if not host then
  host=CreateFrame('Frame',nil,guide);guide.rangeHost=host
  host:SetPoint('TOPRIGHT',guide,'TOPRIGHT');host:SetSize(232,100)
  host:EnableMouse(false)
 end
 host:SetScale(guide:GetWidth()/232)
 host:SetFrameLevel(guide:GetFrameLevel()+100)
 range.SetEditing(true)
 local function refresh()
  if host.rangeBadge then host.rangeBadge.stormReanchor=true end
  return range.Preview(host,cfg)
 end
 local badge=refresh()
 local function save(dx,dy,factor)
  range.Move(cfg,dx,dy,factor,host:GetEffectiveScale())
 end
 local h=add(badge,'Target range',function()return (cfg.targetRangeSize or 25)/25 end,
  save,refresh,20/25,44/25,false,'playerframe')
 h.settingsModule,h.settingsSection='playerframe','target_range'
 h.label:ClearAllPoints();h.label:SetPoint('LEFT',h,'RIGHT',6,0)
 h.getOption=function(key)if key=='scale'then return h.scale()*100 end end
 h.setOption=function(key,value)if key=='scale'then save(0,0,value/(100*h.scale()))end end
 h.resetOptions=function()cfg.targetRangeX,cfg.targetRangeY,cfg.targetRangeSize=0,0,25 end
 guideVisibility(h,'Target range',false,nil)
end
function S.CanEditTargetCombo(h)
 return h and h.nativeName=='TargetFrame'and N and N.UpdateComboSample and ComboFrame and not N.LegacyOwns('ComboFrame')
end
function S.MoverComboPoints()
 local move=S.moves.TargetFrame
 local saved=N.Get('TargetFrame')
 return move and move.comboPoints or N.NormalizeComboPoints(type(saved)=='table'and saved.comboPoints)or{}
end
local function refreshComboSample()
 local guide=nativeGuides.TargetFrame
 if not (guide and N and N.SetComboSampleEditing)then return end
 local selected=E.GetSelectedLayoutMover and E.GetSelectedLayoutMover()
 if S.layoutEditing and S.CanEditTargetCombo(selected)and guide:IsShown()and not InCombatLockdown()then
  N.UpdateComboSample(guide,TargetFrame,S.MoverComboPoints())
  N.SetComboSampleEditing(true)
 else
  if guide.comboSample then guide.comboSample.host:Hide()end
  N.SetComboSampleEditing(false)
 end
end
local function attachNativeGuide(name,label)
 local frame=nativeFrame(name)
 if not frame then return end
 local move=S.moves[name]
 local ghost=move and not move.liveGeometry and move
 local guide=placeGuide(name,frame,ghost and ghost.dx,ghost and ghost.dy,ghost and ghost.factor or 1)
 if not guide then return end
 local module='interface'
 local loot=name:match('^GroupLootFrame[1-4]$')
 if name:match('^PartyMemberFrame')then module='party'
 elseif name:match('^PlayerFrame')or name:match('^TargetFrame')or name:match('^FocusFrame')or name=='PetFrame'then module='playerframe'
 elseif name=='MinimapCluster'or name=='WorldMapFrame'or name==minimapHeader then module='minimap'
 elseif name=='BankFrame'or name==backpackAnchor then module='bags'
 elseif name=='CastingBarFrame'then module='resources'
 elseif loot then module='displays'end
 local function currentScale()
  local m=S.moves[name]
  if m then return m.scale*m.factor end
  if usesMapSample(name)then return select(5,mapSample())end
  return frame:GetScale()
 end
 local h=add(guide,label,currentScale,
  function(dx,dy,f)return S.StageNative(name,dx,dy,f)end,
  function()
   local m=S.moves[name]
   if m and (not m.ma or m.liveGeometry or m.dx~=0 or m.dy~=0 or m.factor~=1 or m.alpha~=nil or m.comboPoints)then
    previewNative(name,m.dx,m.dy,m.factor)
    if N then N.Apply();if settleNativePreview(name)then N.Apply()end end
   end
   attachNativeGuide(name,label)
   refreshAttachedGuides(name)
   if loot then for _,entry in ipairs(lootRolls)do if name~=entry[1]then attachNativeGuide(entry[1],entry[2])end end end
   if module=='party'and S.layoutOverview then attachPartyGroup()end
  end,name==backpackAnchor and .5 or .25,name==backpackAnchor and 1.5 or 2,
  name==backpackAnchor or not nativeCanScale(name),module)
 h.nativeName=name
 h.layoutFrame=not usesMapSample(name)and name~=backpackAnchor and frame or nil
 if name==minimapHeader then h:SetFrameLevel(guide:GetFrameLevel()+100)end
 local destination=nativeSettings[name]
 h.settingsModule=destination and destination[1]
 h.settingsSection=destination and destination[2]
 h.beginLiveDrag=function()return S.StageNative(name,0,0,1)end
 h.cornerScale=true
 h.liveDrag=function(dx,dy,factor)
  local m=S.moves[name]
  previewNative(name,m.dx+dx,m.dy+dy,m.factor*factor,true)
  if N then N.Apply()end
  refreshAttachedGuides(name)
 end
 local legacy=not N or N.LegacyOwns(name)
 if N and legacy and S.globalLayout then
  S.legacyLayoutFrames=S.legacyLayoutFrames or{}
  S.legacyLayoutFrames[name]=frame
 end
 local current=legacy and MovAny.frameOptions[name]or N and N.Get(name)
 local hidden=move and move.hidden
 if hidden==nil then hidden=current and not current.disabled and current.hidden end
 local save=not(legacy and MovAny.NoHide and MovAny.NoHide[name])and function(value)return S.StageNativeVisibility(name,value)end or nil
 if name==backpackAnchor then
  h.backpackSlider=true;h.visibilitySubject='bags'
  hidden=S.hiddenNativeBags~=nil;save=showNativeBags
 end
 h.nativeResize=not legacy and name=='UIErrorsFrame'
 h.getOption=function(key)
  if name==minimapHeader then return end
  if name==backpackAnchor then if key=='scale'then return currentScale()*100 end;return end
  local m=S.moves[name]or{}
  if key=='scale'and nativeCanScale(name)then return currentScale()*100 end
  if key=='alpha'and not(legacy and MovAny.NoAlpha and MovAny.NoAlpha[name])then
   local alpha=not legacy and N.UnmaskedAlpha and N.UnmaskedAlpha(name)
   return (m.alpha or current and current.alpha or alpha or frame:GetAlpha())*100
  end
  if not h.nativeResize or (key~='width'and key~='height')then return end
  return m[key]or(key=='width'and frame:GetWidth()or frame:GetHeight())
 end
 h.setOption=function(key,value)
  if name==minimapHeader then return end
  if key=='scale' and nativeCanScale(name)then
   S.StageNative(name,0,0,math.max(25,math.min(200,value))/h.getOption(key))
  elseif key~='scale'and S.StageNative(name,0,0,1)then
   S.moves[name][key]=key=='alpha'and math.max(0,math.min(100,value))/100 or math.max(16,math.min(1500,value))
  end
 end
 guideVisibility(h,label,hidden,save)
 if name=='TargetFrame'then attachRangeGuide(guide);refreshComboSample()end
 return true
end
attachPartyGroup=function()
 local l,r,t
 local names,parents={},{}
 local hidden=true
 local scaleName
 for _,entry in ipairs(partyFrames)do
  local name=entry[1]
  local frame=nativeFrame(name)
  if frame then
   names[#names+1]=name
   parents[frame]=true
   if not scaleName and nativeCanScale(name)then scaleName=name end
   local move=S.moves[name]
   local current=N and not N.LegacyOwns(name)and N.Get(name)or MovAny and MovAny.frameOptions[name]
   local isHidden=move and move.hidden
   if isHidden==nil then isHidden=current and not current.disabled and current.hidden end
   hidden=hidden and isHidden==true
   local left,right,_,top=E.FrameRectInUI(frame)
   if left then l=math.min(l or left,left);r=math.max(r or right,right);t=math.max(t or top,top)end
  end
 end
 if #names==0 then return end
 local cx,cy=UIParent:GetCenter()
 if not cx then return end
 local group=nativeGuides.PartyGroup
 if not group then
  group=CreateFrame('Frame',nil,UIParent);group:SetFrameStrata('DIALOG');group:SetClampedToScreen(true)
  nativeGuides.PartyGroup=group
 end
 local width=l and math.max(100,math.min(220,r-l))or 140
 group:SetSize(width,18);group:ClearAllPoints()
 group:SetPoint('CENTER',UIParent,'CENTER',l and (l+r)/2-cx or -cx+100,t and t-cy+14 or cy-180);group:Show()
 local function scale()
  local move=scaleName and S.moves[scaleName]
  return move and move.scale*move.factor or scaleName and _G[scaleName]:GetScale()or 1
 end
 local function stage(dx,dy,factor)
  local gx,gy=group:GetCenter()
  local pivotX,pivotY=((gx or cx)-cx)*uiScale(),((gy or cy)-cy)*uiScale()
  for _,name in ipairs(names)do S.StageNative(name,0,0,1)end
  for _,name in ipairs(names)do
   local move=S.moves[name]
   if move then
    local x,y=move.x+move.dx,move.y+move.dy
    local inherited=parents[move.frame:GetParent()]
    S.StageNative(name,dx+(x-pivotX)*(factor-1),dy+(y-pivotY)*(factor-1),inherited and 1 or factor)
   end
  end
  return true
 end
 local h=add(group,'Party group',scale,stage,function()
  for _,name in ipairs(names)do local m=S.moves[name];if m then previewNative(name,m.dx,m.dy,m.factor)end end
  if N then
   N.Apply()
   local attachedChanged
   for _,name in ipairs(names)do if settleNativePreview(name)then attachedChanged=true end end
   if attachedChanged then N.Apply()end
  end
  for _,entry in ipairs(partyFrames)do attachNativeGuide(entry[1],entry[2])end
  for _,name in ipairs(names)do refreshAttachedGuides(name)end
  attachPartyGroup()
 end,nil,nil,true,'party')
 h.nativeDragNames=names
 h.visibilitySubject='group'
 h.getOption=function(key)if key=='scale'and scaleName then return scale()*100 end end
 h.setOption=function(key,value)
  if key=='scale'and scaleName then stage(0,0,math.max(25,math.min(200,value))/(scale()*100))end
 end
 guideVisibility(h,'Party group',hidden,function(value)
  local changed=false
  for _,name in ipairs(names)do
   if S.StageNativeVisibility(name,value)then changed=true end
  end
  return changed
 end)
 h.beginLiveDrag=function()
  for _,name in ipairs(names)do S.StageNative(name,0,0,1)end
  return true
 end
 h.liveDrag=function(dx,dy)
  for _,name in ipairs(names)do local m=S.moves[name];if m then previewNative(name,m.dx+dx,m.dy+dy,m.factor,true)end end
  if N then N.Apply()end
  for _,entry in ipairs(partyFrames)do
   if nativeGuides[entry[1]] then placeGuide(entry[1],_G[entry[1]],nil,nil,1)end
  end
  for _,name in ipairs(names)do refreshAttachedGuides(name)end
 end
 return true
end
local function attachMinimap(native)
 local map=E.Interface and E.Interface.Minimap
 local settings=map and map.LayoutSettings and map.LayoutSettings()
 if native then if not settings then return attachNativeGuide('MinimapCluster','Minimap group')end;return end
 if not settings then return end
 local guide=placeGuide('StormUIMinimap',Minimap,nil,nil,1)
 if not guide then return end
 local startX,startY,startScale
 local h=add(guide,'Minimap',function()return settings.scale end,function(dx,dy,f)
  local effective=startScale or Minimap:GetEffectiveScale()
  settings.x=(settings.x+dx/effective)/f;settings.y=(settings.y+dy/effective)/f
  settings.scale=math.max(1,math.min(4,settings.scale*f))
 end,function()
  if startScale and N then N.SetPreview('Minimap',nil);N.Apply()end
  map.ApplySettings();attachMinimap()
 end,1,4,nil,'minimap')
 h.settingsModule,h.settingsSection='minimapControls','minimapLayout'
 if N then
  h.cornerScale=true
  h.beginLiveDrag=function()
   local _,_,_,x,y=guide:GetPoint(1)
   startX,startY,startScale=x or 0,y or 0,Minimap:GetEffectiveScale()
   return true
  end
  local value={}
  h.liveDrag=function(dx,dy,factor)
   value.x,value.y=startX+dx/uiScale(),startY+dy/uiScale()
   value.scale=settings.scale*factor
   N.SetPreview('Minimap',value);N.Apply()
  end
 end
 h.getOption=function(key)
  if key=='scale'then return settings.scale*100 end
  if key=='alpha'then return (settings.alpha or Minimap:GetAlpha())*100 end
 end
 h.setOption=function(key,value)
  if key=='scale'then settings.scale=math.max(1,math.min(4,value/100))
  elseif key=='alpha'then settings.alpha=math.max(0,math.min(100,value))/100 end
 end
 guideVisibility(h,'Minimap',settings.hidden,function(value)settings.hidden=value;return true end)
 return true
end
local function attachDisplayFeeds()
 local M=E.TextDisplays
 local settings=E.Settings('displays')
 for _,key in ipairs({'loot','incoming','outgoing','ready'})do
  local feed=M.feeds[key]
  if feed and feed.root and M.preview[feed.group]==math.huge then
   local count=0
   for _,row in ipairs(feed.rows)do if row.sample and row.started then count=count+1 end end
   if count>0 then
    local d=settings[feed.group]
    local x,y=key=='loot'and'x'or key..'X',key=='loot'and'y'or key..'Y'
    local label=key=='loot'and'Loot & Progress'or key=='ready'and'Ready notices'or(key:gsub('^%l',string.upper)..' combat text')
    feed.root:SetHeight(feed.step*count);feed.root:SetClampedToScreen(true)
    local h=add(feed.root,label,function()return d.scale/100 end,function(dx,dy,f)
     d[x]=math.floor(d[x]+dx/uiScale()+.5);d[y]=math.floor(d[y]+dy/uiScale()+.5)
     d.scale=math.max(50,math.min(175,math.floor(d.scale*f+.5)))
    end,function()M.ApplySettings();attachDisplayFeeds()end,.5,1.75,nil,'displays')
    h.settingsModule,h.settingsSection='displays',key=='loot'and'loot_progress'or nil
    if key=='loot'then
     h.getOption=function(option)
      if option=='scale'then return d.scale end
      if option=='backdrop'then return d.backdrop end
     end
     h.setOption=function(option,value)
      if option=='scale'then d.scale=math.max(50,math.min(175,value))
      elseif option=='backdrop'then d.backdrop=math.max(0,math.min(85,value))end
     end
    end
    guideVisibility(h,label,M.FeedHidden(feed),function(hidden)M.SetFeedHidden(feed,hidden)end)
   end
  end
 end
 if M.Rolls and M.Rolls.enabled and M.preview.loot==math.huge then
  local d=settings.loot
  local p=M.Rolls.Preview(true)
  local h=add(p,'Loot rolls',function()return (d.rollScale or 100)/100 end,function(dx,dy,f)
   if dx~=0 or dy~=0 then
    d.rollPlaced=true
    d.rollX=math.floor(p.baseX+dx/uiScale()+.5);d.rollY=math.floor(p.baseY+dy/uiScale()+.5)
   end
   d.rollScale=math.max(50,math.min(150,math.floor((d.rollScale or 100)*f+.5)))
  end,function()M.Rolls.Preview(true)end,.5,1.5,nil,'displays')
  h.settingsModule,h.settingsSection='displays','loot_progress'
  h.getOption=function(key)if key=='scale'then return d.rollScale or 100 end end
  h.setOption=function(key,value)if key=='scale'then d.rollScale=math.max(50,math.min(150,value))end end
  h.resetOptions=function()d.rollPlaced=false;d.rollScale=100;M.Rolls.Preview(true)end
 end
end
local function attachQuestBanner()
 local B=E.ProgressBanners
 local target=B and B.PreviewQuest(true)
 if not target then return end
 local cfg=E.Settings('questing')
 local label='Quest completion banner'
 local limits=B.QuestSizeLimits
 local function layout()
  if type(cfg.completionBannerLayout)~='table'then cfg.completionBannerLayout={}end
  return cfg.completionBannerLayout
 end
 local function scale()return target:GetScale()end
 local function setSize(key,value)
  local range=limits[key]
  layout()[key]=math.max(range[1],math.min(range[2],math.floor(value+.5)))
 end
 local x,y
 local h=add(target,label,scale,function(dx,dy,factor)
  if dx~=0 or dy~=0 then
   local d=layout()
   d.x=math.floor(x+dx/uiScale()+.5);d.y=math.floor(y+dy/uiScale()+.5)
  end
  if factor~=1 then setSize('scale',scale()*factor*100)end
 end,function()B.PreviewQuest(true)end,limits.scale[1]/100,limits.scale[2]/100,nil,'questing')
 h.capture=function()
  local _,_,_,px,py=target:GetPoint(1)
  x,y=px*scale(),py*scale()
 end
 h.settingsModule,h.settingsSection='questing','quest_context'
 h.getOption=function(key)
  if key=='scale'then return scale()*100 end
  if key=='width'then return target:GetWidth()end
  if key=='height'then return target:GetHeight()end
 end
 h.setOption=function(key,value)if limits[key]then setSize(key,value)end end
 h.resetOptions=function()cfg.completionBannerLayout=nil end
 guideVisibility(h,label,cfg.completionNotice==false,function(hidden)cfg.completionNotice=not hidden end)
 return true
end

function S.AttachUnifiedBag()
 if not S.layoutEditing or not S.editingBags then return end
 local U=E.Bags and E.Bags.Unified
 if not U or not U.ArrangeOutline then return end
 local frame=U.ArrangeOutline()
 local cfg=E.Settings('bags').unified
 local x,y
 local h=add(frame,'Backpack',function()return (cfg.scale or 100)/100 end,function(dx,dy,f)
  if f~=1 then cfg.scale=math.max(50,math.min(150,math.floor((cfg.scale or 100)*f+.5)))
  elseif x and y and (dx~=0 or dy~=0)then cfg.position={x=x+dx/uiScale(),y=y+dy/uiScale()}end
 end,U.ArrangeOutline,.5,1.5,nil,'bags',true)
 h.settingsModule,h.settingsSection='bags','unified'
 h.backpackSlider=true
 h.grip:ClearAllPoints();h.grip:SetPoint('BOTTOMLEFT',h,'BOTTOMLEFT')
 h.grip.art:SetTexCoord(1,0,0,1)
 h.capture=function()
  local relative=frame:GetEffectiveScale()/uiScale()
  x,y=frame:GetRight()*relative-UIParent:GetRight(),frame:GetBottom()*relative-UIParent:GetBottom()
 end
 h.gridSize=function()return frame.columns,40*frame:GetEffectiveScale()end
 h.reflow=function(dx,_,columns,pitch)
  local value=math.max(4,math.min(18,columns+math.floor(-dx/pitch+.5)))
  if value==((cfg.columns or 3)>=4 and cfg.columns or frame.columns)then return false end
  cfg.columns=value;return true
 end
 h.getOption=function(key)
  if key=='scale'then return cfg.scale or 100 end
  if key=='columns'then return (cfg.columns or 3)>=4 and cfg.columns or frame.columns end
 end
 h.setOption=function(key,value)
  if key=='scale'then cfg.scale=math.max(50,math.min(150,math.floor(value+.5)))
  elseif key=='columns'then cfg.columns=math.max(4,math.min(18,math.floor(value+.5)))end
 end
 h.visibilitySubject='backpack'
 guideVisibility(h,'Backpack',false,nil)
end
local function attachCombatMeter()
 local loader=E.CombatMeterLoader
 if not(loader and loader.PaintPreview)then return false end
 local profile=E.Profiles.SetupValues()
 local cfg=loader.SeedSettings(profile.combatMeter or {})
 profile.combatMeter=cfg
 local frame=S.combatMeterSample or loader.MakeView(UIParent)
 S.combatMeterSample=frame
 frame:SetFrameStrata('DIALOG');frame:SetClampedToScreen(true)
 if E.CombatMeter then E.CombatMeter.SetEditing(true)end
 local function refresh()
  loader.Anchor(frame,cfg,true)
  loader.PaintPreview(frame,cfg,true,profile.playerframe and profile.playerframe.unitBarTexture)
 end
 refresh()
 local function save(dx,dy,factor)
  cfg.x=math.floor(cfg.x+dx/uiScale()+.5);cfg.y=math.floor(cfg.y+dy/uiScale()+.5)
  cfg.scale=loader.Clamp(math.floor(cfg.scale*factor+.5),loader.minScale,loader.maxScale,loader.defaultScale)
 end
 local h=add(frame,'Combat Meter',function()return cfg.scale/100 end,save,refresh,loader.minScale/100,loader.maxScale/100,nil,'combatMeter')
 h.settingsModule,h.settingsSection='combatMeter','meter_layout'
 h.gridSize=function()return {cfg.width,cfg.rows,cfg.x,cfg.y},frame:GetEffectiveScale()end
 h.reflow=function(dx,dy,initial,pitch)
  local height=cfg.rowHeight+loader.RowGap(cfg)
  local w=loader.Clamp(math.floor(initial[1]+dx/pitch+.5),210,560,278)
  local rows=loader.Clamp(math.floor(initial[2]-dy/(pitch*height)+.5),3,16,8)
  if w==cfg.width and rows==cfg.rows then return false end
  cfg.width,cfg.rows=w,rows
  cfg.x=initial[3]+(w-initial[1])*cfg.scale/200
  cfg.y=initial[4]-(rows-initial[2])*height*cfg.scale/200
  return true
 end
 guideVisibility(h,'Combat Meter',cfg.hidden,function(hidden)cfg.hidden=hidden or false;refresh()end,function()
  if InCombatLockdown()then return end
  loader.ToggleAppearance(frame,cfg,function()S.previewMoved=true;refresh()end,nil,h)
 end)
 return true
end
local function positioned(id,overview)
 local I=E.Interface
 if id=='experience'then
  S.editingXP=I and I.SetSetupXPMover and I.SetSetupXPMover(true)
  return S.editingXP
 elseif id=='actionbars'then
  S.editingActions=I and I.SetAllActionMovers and I.SetAllActionMovers(true)
  return S.editingActions
 elseif id=='bags'then
  local U=E.Bags and E.Bags.Unified
  if not U or not U.ArrangeOutline then return false end
  if U.open then
   if GetCursorInfo and GetCursorInfo()then return false,'Clear the cursor before arranging bags.'end
   S.restoreUnifiedBag=true;U.Close()
  end
  S.editingBags=true
  S.AttachUnifiedBag()
  return true
 elseif id=='combatText'and E.CombatTextLoader then
  local ok,message=E.CombatTextLoader.Unlock(true,not overview)
  S.editingCombat=ok
  return ok,message
 elseif id=='nearby'and E.Nearby then
  local cfg=E.Settings('nearby')
  local function refresh() E.Nearby.Preview(true)end
  refresh()
  local function save(dx,dy,factor)
   cfg.x=math.floor((cfg.x or 320)+dx/uiScale()+.5)
   cfg.y=math.floor((cfg.y or 120)+dy/uiScale()+.5)
   cfg.scale=math.min(150,math.max(50,math.floor((cfg.scale or 100)*factor+.5)))
  end
  local h=add(E.Nearby.frame,'Nearby',function()return (cfg.scale or 100)/100 end,save,refresh,.5,1.5,nil,'nearby')
  h.settingsModule='nearby'
  return true
 elseif id=='combatMeter'then
  return attachCombatMeter()
 elseif id=='questing'then
  return attachQuestBanner()
 elseif id=='displays'and E.TextDisplays then
  local M=E.TextDisplays;local d=E.Settings('displays')
  M.StopPreview()
  if d.loot.enabled then M.TogglePreview('loot',true)end
  if not E.CombatTextLoader and d.combat.enabled then M.TogglePreview('combat',true)end
  attachDisplayFeeds()
  return d.loot.enabled or not E.CombatTextLoader and d.combat.enabled
 end
end
local function attachHorizontalTimers()
 local H=E.Resources and E.Resources.HorizontalTimers
 if not H or not H.SetLayoutPreview(true)then return false end
 S.editingHorizontal=H
 for _,entry in ipairs(H.entries)do
  local id=entry.id;local bar=H.bars[id]
  if bar and H.Replaces(entry.source)then
   local function save(dx,dy,factor,keyboard)
    local x,y=bar:GetCenter();local px,py=UIParent:GetCenter()
    if not x or not px then return false,'Bar position is unavailable.'end
    local relative=bar:GetEffectiveScale()/uiScale()
    x,y=x*relative-px,y*relative-py
    if keyboard then x,y=x+dx/uiScale(),y+dy/uiScale()end
    H.SetPosition(id,x,y,H.Scale(id)*factor)
    return true
   end
   local h=add(bar,entry.title,function()return H.Scale(id)end,save,H.Apply,.5,2,nil,'resources')
   h.settingsModule,h.settingsSection='horizontalBars',id=='cast'and'horizontal_timers'or'horizontal_swings'
   h.getOption=function(key)
    if key=='scale'then return H.Scale(id)*100 end
    if key=='borderless'then return H.Borderless(id)end
    if id=='cast'and (key~='showCastIcon'or H.config.castStyle~=1)then
     local option=H.CastOption(key)
     if option~=nil then return option end
    end
    local width,height=H.Size(id)
    if key=='width'then return width elseif key=='height'then return height end
   end
   h.setOption=function(key,value)
    if key=='scale'then H.SetLayoutOption(id,key,math.max(.5,math.min(2,value/100)))
    elseif key=='width'then H.SetLayoutOption(id,key,math.max(70,math.min(460,value)))
    elseif key=='height'then H.SetLayoutOption(id,key,math.max(8,math.min(38,value)))
    elseif key=='borderless'then H.SetLayoutOption(id,key,value)
    elseif id=='cast'then H.SetCastOption(key,value)end
   end
   h.resetOptions=function()H.SetLayoutOption(id)end
   guideVisibility(h,entry.title,H.IsHidden(id),function(hidden)H.SetLayoutOption(id,'hidden',hidden or nil)end)
  end
 end
 return true
end
function S.PreviewPositioned(id)
 if not positioned(id)then return false,'This display cannot be previewed right now.'end
 S.ShowPreviewBack(id)
 return true
end
local function gridGrip(h,origin,fallback)
 local corner=fallback
 if origin then
  corner=(origin:find('TOP',1,true)and'BOTTOM'or'TOP')..(origin:find('LEFT',1,true)and'RIGHT'or'LEFT')
 end
 h.grip:ClearAllPoints();h.grip:SetPoint(corner,h,corner)
 local left,top=corner:find('LEFT',1,true),corner:find('TOP',1,true)
 h.grip.art:SetTexCoord(left and 1 or 0,left and 0 or 1,top and 1 or 0,top and 0 or 1)
end
local function reflowCount(growth,dx,dy,columns,pitch,limit)
 local distance=growth==2 and -dx or growth==3 and dy or growth==4 and -dy or dx
 return math.max(1,math.min(limit,columns+math.floor(distance/pitch+.5)))
end
local trackerNumbers={alpha={'opacity',0,100},iconSize={'size',12,64},columns={'perLine',1,20},limit={'limit',1,40},gap={'gap',0,20}}
local trackerFeatures={tracker_missing='missing',tracker_procs='procs',tracker_priorityDebuffs='priorityDebuffs',tracker_triggers='triggers',tracker_cooldowns='cooldowns'}
local trackerSections={missing='tracker_missing',procs='tracker_procs',priorityDebuffs='tracker_priorityDebuffs',triggers='tracker_triggers',cooldowns='tracker_cooldowns'}
local function attachTracker(key)
 local M=E.PlayerAuras;local T=M and M.Trackers
 if not T or not T.ready then return end
 local cfg=T.Settings()
 local target,g=T.groups[key],cfg[key]
 if not target or not T.GroupEnabled(cfg,key)then return end
 local h=add(target,T.GroupLabel(key),function()return g.scale or 1 end,function(dx,dy,f)
  g.x=g.x+dx/uiScale();g.y=g.y+dy/uiScale();g.scale=math.max(.25,math.min(2,(g.scale or 1)*f))
 end,nil,.25,2,nil,'auras')
 h.settingsModule,h.settingsSection='auraTrackers',trackerSections[key]
 local function updateGrip()gridGrip(h,M.GridOrigin and M.GridOrigin(g.growth,g.wrap),'BOTTOMRIGHT')end
 h.apply=function()T.Render(GetTime());updateGrip()end
 h.gridSize=function()return g.perLine,(g.size+g.gap)*target:GetEffectiveScale()end
 h.reflow=function(dx,dy,columns,pitch)
  local value=reflowCount(g.growth,dx,dy,columns,pitch,20)
  if g.perLine==value then return false end
  g.perLine=value;return true
 end
 h.getOption=function(option)
  local field=trackerNumbers[option]
  if field then return g[field[1]] end
  if option=='scale'then return (g.scale or 1)*100 end
  if option=='growth'then return g.growth end
  if option=='alignment'then return g.align or 1 end
  if (option=='wrapRows'and g.growth<=2)or(option=='wrapColumns'and g.growth>2)then return g.wrap end
 end
 h.setOption=function(option,value)
  local field=trackerNumbers[option]
  if field then g[field[1]]=math.max(field[2],math.min(field[3],math.floor(value+.5)))
  elseif option=='scale'then g.scale=math.max(.25,math.min(2,value/100))
  elseif option=='growth'then g.growth=value
  elseif option=='alignment'then g.align=value
  elseif option=='wrapRows'or option=='wrapColumns'then g.wrap=value end
 end
 guideVisibility(h,T.GroupLabel(key),g.hidden==true,function(hidden)
  g.hidden=hidden or nil
 end)
 updateGrip()
 return h
end
local function attachCombatTimers()
 local timers=E.PlayerAuras and E.PlayerAuras.CombatTimers
 if not timers then return end
 local settings=timers.Settings()
 local first
 for _,key in ipairs(timers.keys)do
  local g=settings[key]
  if g.mode>1 then
   if not first then timers.Preview(true);S.editingTimers=timers end
   local function refresh()timers.Preview(true)end
   local h=add(timers.frames[key],timers.labels[key],function()return g.scale end,function(dx,dy,factor)
    g.x,g.y=g.x+dx/uiScale(),g.y+dy/uiScale()
    g.scale=math.max(.5,math.min(2,g.scale*factor))
   end,refresh,.5,2,nil,'auras',true)
   -- Keep the entire scale and all lanes clickable above the sample and HUD.
   if h.SetHitRectInsets then h:SetHitRectInsets(0,0,-15,0)end
   h:SetFrameLevel(math.max(100,timers.frames[key]:GetFrameLevel()+80))
   h.timerGroup=true
   h.settingsModule,h.settingsSection='auraTrackers','tracker_combatTimers'
   local limits={scale={50,200},limit={1,16}}
   if g.mode==2 then limits.width={110,420};limits.height={14,32}
   elseif g.mode==4 then limits.width={200,640};limits.iconSize={22,64}
   else limits.iconSize={22,64}end
   local function field(option)
    if g.mode==4 and settings.minimalTimeline then
     if option=='width'then return 'miniWidth'end
     if option=='iconSize'then return 'miniSize'end
    end
    if option=='width'and g.mode==4 then return 'timelineWidth'end
    return option=='iconSize'and'size'or option
   end
   local function shared(option)
    return g.mode==4 and (option=='minimalTimeline'or option=='timelineUpwards'or option=='timelineAuras'or option=='timelineBackground'
     or option=='myBuffs'and settings.timelineAuras~=3)
   end
   h.getOption=function(option)
    if shared(option)then return settings[option]end
    if not limits[option]then return end
    if option=='scale'then return math.floor(g.scale*100+.5)end
    return g[field(option)]
   end
   h.setOption=function(option,value)
    if shared(option)then settings[option]=value;return end
    local bounds=limits[option];if not bounds then return end
    value=math.max(bounds[1],math.min(bounds[2],math.floor(value+.5)))
    if option=='scale'then g.scale=value/100 else g[field(option)]=value end
   end
   guideVisibility(h,timers.labels[key],g.hidden==true,function(hidden)g.hidden=hidden or nil end)
   first=first or h
  end
 end
 return first
end
local focusButton,bindingOwner,arrowsBound
local arrows={{'UP',0,1},{'DOWN',0,-1},{'LEFT',-1,0},{'RIGHT',1,0}}
function S.ArrangementMover()
 if not S.active or not S.layoutEditing or S.bindingLayout or InCombatLockdown()then return end
 local h=E.GetSelectedLayoutMover and E.GetSelectedLayoutMover()
 if h and not h.drag and not h.dragging then return h end
end
function S.AlignMover(h,reference,axis)
 if not h or h~=S.ArrangementMover()or not h.nudge or reference and not reference:IsVisible()then return false end
 local dx,dy=E.LayoutAlignOffset(h,reference or UIParent,axis)
 if not dx then return false,'Frame geometry is unavailable.'end
 if dx~=0 or dy~=0 then return h:nudge(dx,dy)end
 return true
end
function S.MoverLayoutValue(h)
 local name=h.nativeName
 local move=name and S.moves[name]
 local value=name and N and (move and move.previewValue or N.Get(name))
 return type(value)=='table'and value or {}
end
function S.SetMoverComboPoints(h,value)
 if h~=S.ArrangementMover()or not S.CanEditTargetCombo(h)then return false end
 local ok,message=S.StageNative('TargetFrame',0,0,1)
 if not ok then return false,message end
 S.moves.TargetFrame.comboPoints=N.NormalizeComboPoints(value)or{}
 S.previewMoved=true;h.apply()
 return true
end
function S.SetMoverAttachment(h,target)
 local name=h.nativeName
 if h~=S.ArrangementMover()or not (N and N.CanAttachFrame(name))then return false end
 if target and not N.CanAttach(name,target)then return false,'This attachment would create an anchor cycle or use an unavailable frame.'end
 local ok,message=S.StageNative(name,0,0,1)
 if not ok then return false,message end
 local m=S.moves[name]
 local px,py=UIParent:GetCenter()
 if not(px and py and m.frame:GetCenter())then return false,'Frame geometry is unavailable.'end
 local x,y=nativeOffset(name,m.frame,px,py)
 local value=clone(S.MoverLayoutValue(h))
 value.x,value.y=x,y
 value.attachment=target and {target=target}or nil
 if target and not N.UpdateAttachment(value)then return false,'The attachment target has no usable position.'end
 m.x,m.y=x*uiScale()-m.dx,y*uiScale()-m.dy
 m.previewValue,m.attachmentChanged=value,true
 S.previewMoved=true;h.apply()
 return true
end
function S.SetMoverVisibilityRule(h,rule)
 if h~=S.ArrangementMover()or not(N and N.VisibilityChoices)then return false end
 local name=h.nativeName
 for _,choice in ipairs(N.VisibilityChoices(name)or{})do
  if choice.value==rule then
   local ok,message=S.StageNative(name,0,0,1)
   if not ok then return false,message end
   local m=S.moves[name]
   local value=clone(S.MoverLayoutValue(h))
   value.visibilityRule=rule or nil
   m.previewValue,m.visibilityChanged=value,true
   S.previewMoved=true;h.apply()
   return true
  end
 end
 return false,'This visibility rule is unavailable for the frame.'
end
local function nudgeTarget()
 if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()then return end
 if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()then return end
 local h=S.ArrangementMover()
 if h and h.nudge then return h end
end
local function clearArrowBindings()
 if not arrowsBound then return end
 -- The secure combat state clears the overrides once protected calls are locked.
 if not InCombatLockdown()then ClearOverrideBindings(bindingOwner)end
 arrowsBound=nil
end
local function createArrowBindings()
 bindingOwner=CreateFrame('Frame',nil,UIParent,'SecureHandlerStateTemplate')
 bindingOwner:SetAttribute('_onstate-combat',[[if newstate=='locked' then self:ClearBindings() end]])
 RegisterStateDriver(bindingOwner,'combat','[combat] locked; ready')
 for _,arrow in ipairs(arrows)do
  local button=CreateFrame('Button','StormUIArrangeNudge'..arrow[1],bindingOwner)
  button:RegisterForClicks('LeftButtonDown')
  button:SetScript('OnClick',function()
   local h=nudgeTarget();if not h then return end
   local step=(E.CPA.IsClientFlag(IsShiftKeyDown())and 10 or 1)*uiScale()
   h:nudge(arrow[2]*step,arrow[3]*step)
  end)
  button:Hide()
 end
end
local function updateArrowBindings()
 if not nudgeTarget()then clearArrowBindings();return end
 if arrowsBound or not (SetOverrideBindingClick and ClearOverrideBindings and RegisterStateDriver)then return end
 if not bindingOwner then createArrowBindings()end
 for _,arrow in ipairs(arrows)do
  local key=arrow[1]
  local name='StormUIArrangeNudge'..key
  SetOverrideBindingClick(bindingOwner,false,key,name,'LeftButton')
  SetOverrideBindingClick(bindingOwner,false,'SHIFT-'..key,name,'LeftButton')
 end
 arrowsBound=true
end
function S.RefreshFocus()
 refreshComboSample()
 local f=S.previewBack
 if not focusButton or not f then return end
 local selected=E.GetSelectedLayoutMover()
 focusButton:SetText(S.focused and 'Show all'or 'Focus')
 if f.focusName then
  if S.focused then
   f.focusName:SetText(selected and E.LayoutMoverTitle()or 'Choose a frame')
   f.moveHint:Hide();f.focusName:Show()
   for _,tab in ipairs(f.filters)do tab:Hide()end
   f.bind:Hide();f.addBar:Hide()
   local right=f.cancel:IsShown()and f.cancel or f.settings:IsShown()and f.settings
   local width=f.back:GetWidth()+(right and right:GetWidth()+4 or 0)
   f.back:ClearAllPoints();f.back:SetPoint('TOPLEFT',f,'TOPLEFT',(f:GetWidth()-width)/2,-5)
   if right then right:ClearAllPoints();right:SetPoint('LEFT',f.back,'RIGHT',4,0)end
  else f.focusName:Hide()end
 end
 if S.RefreshLayoutTools then S.RefreshLayoutTools()end
end
function S.LeaveFocus()
 if not S.focused then return false end
 S.focused=nil
 E.SetLayoutMoverFocus(false)
 S.RefreshFocus()
 local f=S.previewBack
 if f and f:IsShown()and S.layoutEditing and f.focusName and focusButton:IsShown()then S.ShowPreviewBack(f.feature)end
 return true
end
function S.ToggleFocus()
 if not S.layoutEditing or InCombatLockdown()or not focusButton or not focusButton:IsVisible()then return end
 if S.LeaveFocus()then return end
 S.focused=true
 E.SetLayoutMoverFocus(true)
 S.RefreshFocus()
end
local function showArrangeTools()
 local W,toolbar=E.ConfigWidgets,S.previewBack
 if not (toolbar and W and E.SetLayoutMoverFocus)then return end
 if not focusButton then
  focusButton=W.button(toolbar,'Focus',76,S.ToggleFocus)
  toolbar.focusButton=focusButton
  focusButton:SetPoint('BOTTOMRIGHT',toolbar,'BOTTOMRIGHT',-6,5)
  focusButton:SetScript('OnUpdate',updateArrowBindings)
  focusButton:HookScript('OnHide',function()
   clearArrowBindings()
   S.LeaveFocus()
  end)
  if W.tip then W.tip(focusButton,'Alt-click a frame to isolate it or return to all frames. Arrow keys move one pixel. Hold Shift for ten. Escape leaves focus after closing settings.')end
 end
 focusButton:Show()
 S.RefreshFocus()
 updateArrowBindings()
end
function S.Arrange(feature)
 if not S.active or InCombatLockdown()then return false,'Arrange setup outside combat.'end
 local trackerKey=trackerFeatures[feature]
 local tracker=trackerKey and E.PlayerAuras and E.PlayerAuras.Trackers
 local featureModule=(trackerKey or feature=='tracker_combatTimers')and'auras'or feature
 if featureModule and featureModule~='minimap'and not S.Enabled(featureModule)then return false,'Enable this feature before arranging it.'end
 if E.StormBar then E.StormBar.RestoreEdges()end
 S.layoutEditing=true;S.holdPreview=true;S.layoutOverview=feature==nil or nil;S.layoutFeature=feature
 local shown,problem=false,nil
 local scope=S.arrangementScope or 'storm'
 local storm=feature and feature~='playerframe' or not feature and scope=='storm'
 if E.StormBar then
  E.StormBar.SetEditing(storm and (not feature or feature=='stormbar')and S.Enabled('stormbar'))
  if feature=='stormbar'then shown=true end
 end
 local native=feature=='playerframe'or not feature and scope=='native'
 if native then
  for name,m in pairs(S.moves)do
   if not m.liveGeometry and (m.dx~=0 or m.dy~=0 or m.factor~=1 or m.hidden~=nil or m.alpha~=nil or m.width or m.height
    or m.attachmentChanged or m.visibilityChanged or m.comboPoints)then
    replayNative(name,m)
   end
  end
  if N then N.Apply()end
  for _,entry in ipairs(nativeUnits)do if attachNativeGuide(entry[1],entry[2])then shown=true end end
  if not feature then
   local interface=E.Interface
   local rep=interface and interface.ReputationGuideTarget and interface.ReputationGuideTarget()
   if rep then
    local guide=placeGuide('ReputationWatchBar',rep,nil,nil,1)
    if guide then
     local h=add(guide,'Reputation bar',nil,nil,nil,nil,nil,true,'interface')
     h:SetScript('OnDragStart',nil);h:SetScript('OnDragStop',nil)
     h:EnableMouseWheel(false);h.nudge=nil;h.visibilitySubject='reputation bar'
     h.settingsModule,h.settingsSection='interface','experience'
     guideVisibility(h,'Reputation bar',E.CPA.Get('interface','experience.hideReputation',false),interface.SetReputationHidden)
     shown=true
    end
   end
   local nativeCast=E.Resources and E.Resources.NativeCastVisibility
   for _,entry in ipairs(nativeExtras)do
    if not(nativeCast and nativeCast.IsHiding and nativeCast.IsHiding(_G[entry[1]]))then attachNativeGuide(entry[1],entry[2])end
   end
   for _,entry in ipairs(partyFrames)do attachNativeGuide(entry[1],entry[2])end
   if not(E.ModuleEnabled('actionBars')and E.CPA.Get('interface','actionLayout.enabled',false))or (N and N.Get('VehicleMenuBar'))then
    attachNativeGuide('VehicleMenuBar','Vehicle controls')
   end
   local fullExit,standaloneExit=VehicleMenuBarLeaveButton,MainMenuBarVehicleLeaveButton
   local exit=fullExit and (fullExit:IsVisible()or not standaloneExit)and fullExit or standaloneExit
   if exit and attachNativeGuide(exit:GetName(),'Leave vehicle button')then shown=true end
   attachPartyGroup();attachMinimap(true)
   if attachNativeGuide(minimapHeader,'Minimap zone title')then shown=true end
   if N and N.BackpackAnchor and N.BackpackAnchor()then
    local bags=E.Settings('bags')
    if IsBagOpen and IsBagOpen(0)and not(bags.enabled~=false and bags.unified and bags.unified.enabled)then
     showNativeBags(true)
    end
    if attachNativeGuide(backpackAnchor,'Backpack anchor')then shown=true end
   end
  end
 end
 if storm then
  if (not feature or feature=='tracker_combatTimers'or feature=='auras')and S.Enabled('auras')then
   local timer=attachCombatTimers()
   if timer then
    shown=true
    if feature=='tracker_combatTimers'then showVisibilityMenu(timer)end
   end
  end
  if tracker and tracker.Preview(trackerKey)then
   S.editingTracker=tracker
   local handle=attachTracker(trackerKey)
   if handle then showVisibilityMenu(handle);shown=true end
  end
  if (not feature or feature=='resources'or feature=='horizontalTimers')and attachHorizontalTimers()then shown=true end
  for _,kind in ipairs({'resources','auras','alerts','nameplates'})do
   if (not feature or feature==kind)and S.Enabled(kind)and E.SetModulePreview(kind,true)then S.AttachPreview(kind);shown=true end
  end
  local rack=E.GearRack or E.ItemRackIntegration
  if (not feature or feature=='itemrack')and S.Enabled('itemrack')and rack
   and rack.CanPreview()and E.SetModulePreview('itemrack',true)then
   S.AttachPreview('itemrack');shown=true
  end
  if not feature or feature=='minimap'then
   if attachMinimap()or feature=='minimap'and attachMinimap(true)then shown=true end
  end
  for _,kind in ipairs({'actionbars','experience','displays','questing','bags','combatMeter','nearby'})do
   if (not feature or feature==kind)and S.Enabled(kind)and(kind~='nearby'or feature or E.Settings('nearby').showList)and(kind~='bags'or E.CPA.Get('bags','unified.enabled',false))then
    local ok,message=positioned(kind,feature==nil)
    if ok then shown=true elseif feature==kind then problem=message end
   end
  end
 end
 local groups=E.GroupFramesLoader
 if groups and (feature=='groupFrames'or not feature and scope=='groupFrames')then
  local ok,message=groups.OpenArrangement()
  if ok then shown=true elseif feature=='groupFrames'then problem=message end
 end
 if (feature=='combatText'or not feature and scope=='combatText')and S.Enabled('combatText')then
  local ok,message=positioned('combatText',feature==nil)
  if ok then shown=true elseif feature=='combatText'then problem=message end
 end
 if feature and not shown then S.EndLayout();return false,problem or'This feature has no layout sample available.'end
 S.ShowPreviewBack(feature=='combatText'and feature or nil)
 showArrangeTools()
 if groups and S.previewBack then groups.AnchorArrangement(S.previewBack)end
 return true
end
function S.SetArrangementFilter(scope)
 if not S.active or not S.layoutOverview or InCombatLockdown()then return false end
 if scope~='storm'and scope~='native'and scope~='groupFrames'and scope~='combatText'then return false end
 if scope==(S.arrangementScope or 'storm')then return true end
 S.arrangementScope=scope
 S.ClosePreviews(true)
 return S.Arrange()
end
function S.EndLayout(keepArrangement)
 local restoreBar=S.layoutEditing
 local I=E.Interface
 if focusButton then focusButton:Hide()end
 if S.layoutEditing then E.CPA.CloseArrangementPanel()end
 if E.GroupFramesLoader then E.GroupFramesLoader.CloseArrangement()end
 S.layoutEditing,S.holdPreview,S.layoutOverview,S.layoutFeature=nil,nil,nil,nil
 refreshComboSample()
 if not keepArrangement then
  S.arrangementScope,S.legacyLayoutFrames=nil,nil
  S.groupArrangeContext,S.groupPreview=nil,nil
  S.RestoreNativePreviews()
 elseif not InCombatLockdown()then
  local replayed
  for name,m in pairs(S.moves)do
   if m.needsReplay then
    replayNative(name,m)
    replayed=true
   end
  end
  if replayed and N then N.Apply()end
 end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if I and S.editingXP and I.SetSetupXPMover then I.SetSetupXPMover(false)end
 if I and S.editingActions then
  if I.LockActionMovers then I.LockActionMovers()end
  if I.CloseActionBarEditor then I.CloseActionBarEditor()end
 end
 if S.editingCombat and E.CombatText then E.CombatText.SetUnlocked(false)end
 if E.PlayerFrame and E.PlayerFrame.TargetRange then E.PlayerFrame.TargetRange.SetEditing(false)end
 if E.Nearby then E.Nearby.StopPreview()end
 if E.ProgressBanners then E.ProgressBanners.PreviewQuest(false)end
 if S.combatMeterSample and S.combatMeterSample:IsShown()then
  if E.CombatMeterLoader then E.CombatMeterLoader.CloseAppearance(S.combatMeterSample)end
  S.combatMeterSample:Hide()
  if E.CombatMeter then E.CombatMeter.SetEditing(false)end
 end
 if S.editingHorizontal then S.editingHorizontal.SetLayoutPreview(false);S.editingHorizontal=nil end
 if S.editingTracker then S.editingTracker.StopPreview();S.editingTracker=nil end
 if S.editingTimers then S.editingTimers.Preview(false);S.editingTimers=nil end
 if S.editingGearRack then
  local rack=E.GearRack or E.ItemRackIntegration
  if rack then rack.CloseTrinketEditor()end
  S.editingGearRack=nil
 end
 S.editingXP,S.editingActions,S.editingCombat,S.editingBags=nil,nil,nil,nil
 S.bagSampleHidden,S.nameplateSampleHidden=nil,nil
 if S.featureSample then S.featureSample:Hide()end
 for _,guide in pairs(nativeGuides)do guide:Hide()end
 if S.hiddenNativeBags then showNativeBags(false)end
 local unified=E.Bags and E.Bags.Unified
 if unified and unified.outline then unified.outline:Hide()end
 if S.restoreUnifiedBag and OpenBag and not IsBagOpen(0)then OpenBag(0)end
 S.restoreUnifiedBag=nil
 if restoreBar and E.StormBar then
  if E.StormBar.Editing()then E.StormBar.SetEditing(false)else E.StormBar.Refresh()end
 end
end
local function layoutNameplateLabels(driver)
 if not S.layoutEditing or not driver.movers[1].target:IsVisible()then return end
 local blocked={}
 local gap=3*uiScale()
 for _,mover in ipairs(driver.movers)do
  local target=mover.target
  local x,y=target:GetCenter()
  if x and y and target:IsVisible()then
   -- Frame coordinates are in each frame's own scale, including aura hover growth.
   local scale=target:GetEffectiveScale()
   x,y=x*scale,y*scale
   local w,h=target:GetWidth()*scale/2,target:GetHeight()*scale/2
   blocked[#blocked+1]={mover=mover,x=x,y=y,left=x-w,right=x+w,bottom=y-h,top=y+h}
  end
 end
 for i=1,#blocked do
  local box=blocked[i]
  local mover=box.mover
  local scale=mover:GetEffectiveScale()
  local label=mover.label
  local halfWidth=label:GetStringWidth()*scale/2
  local left,right=box.x-halfWidth,box.x+halfWidth
  local height=(label.GetStringHeight and label:GetStringHeight()or 10)*scale
  local below=i>1 and box.y<blocked[1].y
  local ownEdge=below and box.bottom or box.top
  local edge=ownEdge+(below and -gap or gap)
  -- Move outward past any intersecting frame or label. A move can cross an earlier obstacle.
  repeat
   local previous=edge
   for _,other in ipairs(blocked)do
    local bottom,top=below and edge-height or edge,below and edge or edge+height
    if left<other.right+gap and right>other.left-gap and bottom<other.top+gap and top>other.bottom-gap then
     edge=below and other.bottom-gap or other.top+gap
    end
   end
  until edge==previous
  local point,relative=below and 'TOP'or'BOTTOM',below and 'BOTTOM'or'TOP'
  local offset=(edge-ownEdge)/scale
  local current,_,_,_,y=label:GetPoint(1)
  if current~=point or math.abs((y or 0)-offset)>.01 then
   label:ClearAllPoints();label:SetPoint(point,mover,relative,0,offset)
  end
  blocked[#blocked+1]={left=left,right=right,bottom=below and edge-height or edge,top=below and edge or edge+height}
 end
end
function S.AttachPreview(kind)
 local function colored(target,label,scale,save,applyChanges,low,high,cosmetic,independent)
  return add(target,label,scale,save,applyChanges,low,high,cosmetic,kind,independent)
 end
 if kind=='combatText'and E.CombatText then S.editingCombat=E.CombatText.SetUnlocked(true)
 elseif kind=='resources'then
  local R=E.Resources
  local target
  for _,key in ipairs({'health','mana','shield'})do
   local meter=R.meters and R.meters[key]
   if meter and meter.root and meter.root:IsShown()then target=meter.root;break end
  end
  target=target or R.meters and R.meters.health and R.meters.health.root
  if not target or not R.GetSettings then return end
  local d=R.GetSettings()
  local h=colored(target,'Resources',function()return d.parallelScale end,function(dx,dy,f)
   d.parallelX=d.parallelX+dx/uiScale();d.parallelY=d.parallelY+dy/uiScale();d.parallelScale=math.max(.1,math.min(3,d.parallelScale*f))
  end,function()R.ApplySettings();S.AttachPreview(kind)end,.1,3,nil,true)
  if h then
   h.settingsModule='resources'
   local function spacingOption(key)
    local field=R.MoverSpacing and R.MoverSpacing[key]
    if field and (not field.visible or field.visible())then return field end
   end
   h.getOption=function(key)
    local field=spacingOption(key)
    if field then return R.Get(field.key)end
   end
   h.setOption=function(key,value)
    local field=spacingOption(key)
    if field then
     value=math.max(field.min,math.min(field.max,value))
     R.Set(field.key,math.floor(value/field.step+.5)*field.step,true)
    end
   end
   guideVisibility(h,'Resources',d.layoutHidden==true,function(hidden)d.layoutHidden=hidden or nil end)
  end
 elseif kind=='playerframe'then
  local V=E.PlayerFrame.PreviewUI
  if not V or not V.root then return end
  for _,unit in ipairs({'player','target','targettarget'})do
   local target=V.samples[unit];local name=unit=='player'and'PlayerFrame'or unit=='target'and'TargetFrame'or'TargetFrameToT'
   if nativeFrame(name)then
    local h=colored(target,unit..' - move / scale',function()local m=S.moves[name];return m and m.factor or 1 end,
     function(dx,dy,f,keyboard)
      local ok,message=S.StageNative(name,dx,dy,f)
      if ok then
       target:SetScale(target:GetScale()*f)
       local p={};for i=1,target:GetNumPoints()do p[i]={target:GetPoint(i)}end
       if keyboard then
        local scale=target:GetEffectiveScale()
        target:ClearAllPoints()
        for _,point in ipairs(p)do
         point[4],point[5]=(point[4]or 0)+dx/scale,(point[5]or 0)+dy/scale
         target:SetPoint(unpack(point,1,5))
        end
       end
       S.moves[name].sample={points=p,scale=target:GetScale()}
      end
      return ok,message
     end,nil,.25,2)
    local move=S.moves[name]
    if move and move.sample and not h.appliedDraft then
     target:ClearAllPoints();for _,p in ipairs(move.sample.points)do target:SetPoint(unpack(p))end;target:SetScale(move.sample.scale)
    end
    h.appliedDraft=true
    h.restore=true
   end
  end
 elseif kind=='itemrack'then
  local rack=E.GearRack or E.ItemRackIntegration
  local h=colored(rack.sample,'Gear Rack trinkets',rack.Scale,function(dx,dy,f)
   rack.Place(dx/uiScale(),dy/uiScale(),f)
  end,function()rack.Preview(true);rack.RefreshTrinketEditor()end)
  if h then
   S.editingGearRack=true
   h.cornerScale=true
   guideVisibility(h,'Gear Rack trinkets',rack.TrinketsHidden(),rack.SetTrinketsHidden,rack.OpenTrinketEditor)
  end
 elseif kind=='auras'then
  local M=E.PlayerAuras
  if not M.Settings or not M.bars then return end
  local s=M.Settings()
  for _,key in ipairs({'Buffs','Debuffs'})do local target=M.bars[key];local scaleKey=key=='Buffs'and'buffScale'or'debuffScale'
   if target and target:IsShown()then
    local x,y,point
    local prefix=key=='Buffs'and'buff'or'debuff'
    local limit=16
    local columnKey=prefix..'IconsPerRow'
    local h=colored(target,key,function()return s[scaleKey]or 1 end,function(dx,dy,f)
     if f~=1 then s[scaleKey]=math.max(.25,math.min(2,(s[scaleKey]or 1)*f))
     elseif dx~=0 or dy~=0 then return M.SaveRowPosition(target,x,y,dx,dy,point)end
    end,function()M.ApplySettings();S.AttachPreview(kind)end)
    h.settingsModule,h.settingsSection='auras',key
    h.capture=function()x,y,point=M.RowPosition(target)end
    local origin=M.RowOrigin and M.RowOrigin(target,s)
    if M.RowFootprint then
     local width,height=M.RowFootprint(target,s)
     if width and height then
      local point=origin or target:GetPoint(1)or'TOPLEFT'
      h:ClearAllPoints();h:SetPoint(point,target,point)
      h:SetSize(width,height)
     end
    end
    local growth=s[prefix..'Growth']or(key=='Buffs'and 1 or 2)
    local corner=growth==2 and 'BOTTOMLEFT'or growth==3 and'TOPRIGHT'or'BOTTOMRIGHT'
    gridGrip(h,origin,corner)
    h.gridSize=function()
     local gap=target.gridGap or 2
     return target.columns,(target.iconSize+gap)*target:GetEffectiveScale()
    end
    h.reflow=function(dx,dy,columns,pitch)
     local growth=s[prefix..'Growth']or(key=='Buffs'and 1 or 2)
     local value=reflowCount(growth,dx,dy,columns,pitch,limit)
     if s[columnKey]==value then return false end
     s[columnKey]=value;return true
    end
    h.getOption=function(key)
     if key=='scale'then return (s[scaleKey]or 1)*100 end
     if key=='gap'then return s[prefix..'Gap']or 2 end
     if key=='columns'then return target.columns end
     if key=='limit'then return target.limit end
     if key=='growth'then return s[prefix..'Growth']or(key=='Buffs'and 1 or 2)end
     if (key=='wrapRows'and growth<=2)or(key=='wrapColumns'and growth>2)then return s[prefix..'Wrap']or 1 end
     if key=='stacks'then return not s['hide'..(target.buff and'Buff'or'Debuff')..'Stacks']end
    end
    h.setOption=function(key,value)
     if key=='scale'then s[scaleKey]=math.max(.25,math.min(2,value/100))
     elseif key=='gap'then s[prefix..'Gap']=math.max(0,math.min(20,math.floor(value+.5)))
     elseif key=='columns'then s[columnKey]=math.max(1,math.min(limit,math.floor(value+.5)))
     elseif key=='limit'then s[prefix..'Limit']=math.max(1,math.min(64,math.floor(value+.5)))
     elseif key=='growth'then s[prefix..'Growth']=value
     elseif key=='wrapRows'or key=='wrapColumns'then s[prefix..'Wrap']=value
     elseif key=='stacks'then s['hide'..(target.buff and'Buff'or'Debuff')..'Stacks']=not value end
    end
    local visibility='showCPA'..key
    guideVisibility(h,key,s[visibility]==false,function(hidden)s[visibility]=not hidden;return true end)
   end
  end
  attachTracker('missing');attachTracker('procs');attachTracker('priorityDebuffs');attachTracker('triggers');attachTracker('cooldowns')
 elseif kind=='nameplates'then
  local N=E.Nameplates;local rec=N.preview
  if rec then local s=E.Settings('nameplates');local h=colored(rec.plate,'Nameplate',function()return(s.npScalePercent or 57.5)/100 end,
   function(_,_,f)s.npScalePercent=math.max(20,math.min(150,(s.npScalePercent or 57.5)*f))end,function()N.ApplySettings();S.AttachPreview(kind)end,.2,1.5,nil,true)
   local movers={h}
   h.nudge=nil
   h.restore=true
   h.settingsModule='nameplates';h.visibilitySubject='sample'
   guideVisibility(h,'Nameplate',S.nameplateSampleHidden,function(hidden)
    S.nameplateSampleHidden=hidden or nil
    rec.plate:SetAlpha(hidden and 0 or 1)
   end)
   for _,row in ipairs({{rec.iconsHost,rec.root,'Debuffs','npXOffset','npYOffset',0,1,'npDebuffs','debuffs'},
                        {rec.buffHost,rec.buffHost,'Buffs','npBuffXOffset','npBuffYOffset',0,-18,'npBuffs','buffs'}})do
    if row[1] and row[2]:GetWidth()>0 and row[1]:IsShown()then
     local handle=colored(row[1],row[3],function()return 1 end,function(dx,dy)
      local scale=row[2]:GetEffectiveScale()
      s[row[4]]=math.max(-200,math.min(200,(s[row[4]]or row[6])+dx/scale))
      s[row[5]]=math.max(-200,math.min(200,(s[row[5]]or row[7])+dy/scale))
     end,function()N.ApplySettings();S.AttachPreview(kind)end,nil,nil,true,true)
     movers[#movers+1]=handle
     handle.settingsModule,handle.settingsSection='nameplates',row[9]
     guideVisibility(handle,row[3],s.npDots==false or s[row[8]]==false,function(hidden)
      s[row[8]]=not hidden
      if not hidden then s.npDots=true end
     end)
    end
   end
   if S.layoutEditing then
    if not h.labelLayout then
     h.labelLayout=CreateFrame('Frame',nil,h)
     h.labelLayout:SetScript('OnUpdate',layoutNameplateLabels)
    end
    h.labelLayout.movers=movers;h.labelLayout:Show();layoutNameplateLabels(h.labelLayout)
   elseif h.labelLayout then
    h.labelLayout:Hide()
    for _,mover in ipairs(movers)do
     mover.label:ClearAllPoints();mover.label:SetPoint('BOTTOM',mover,'TOP',0,3)
    end
   end
  end
 elseif kind=='alerts'then
  local A=E.Alerts;local f=A.controller and A.controller.frame
  if f then local cfg=A.Settings().loc
   local h=colored(f,'Loss of Control',function()return cfg.frameScale or 1 end,function(dx,dy,factor,keyboard)
    if factor~=1 then cfg.frameScale=math.max(.25,math.min(2,(cfg.frameScale or 1)*factor))
    else
     local p,_,rp,x,y=f:GetPoint(1)
     if keyboard then
      local scale=f:GetEffectiveScale()
      x,y=(x or 0)+dx/scale,(y or 0)+dy/scale
     end
     cfg.framePoint,cfg.frameRelative,cfg.frameX,cfg.frameY=p,rp,x,y
    end
   end,function()A.ApplySettings();A.Preview(true);S.AttachPreview(kind)end,.25,2,nil,true)
   if h then
    h.settingsModule='alerts'
    guideVisibility(h,'Loss of Control',cfg.layoutHidden==true,function(hidden)cfg.layoutHidden=hidden or nil end)
   end
  end
 elseif kind=='cooldowns'and E.Cooldowns.preview then
  local f=E.Cooldowns.preview;local h=colored(f,'Sample only; action / gear layout stays with its owner',function()return 1 end,function()end,nil,.25,2,true)
  h.nudge=nil;h.restore=true
 end
end
end

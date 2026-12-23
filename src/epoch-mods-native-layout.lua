do
(function()
local E=EpochModsStormscion
local I=E.Interface
local N={};E.NativeLayout=N
local original={}
local previews,absolutePreviews,resolved={},{},{}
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
-- These native movers use a single screen anchor that we can safely replace.
local attachable={PlayerFrame=true,TargetFrame=true,FocusFrame=true,CastingBarFrame=true,
 ChatFrame1=true,UIErrorsFrame=true}
for i=1,4 do attachable['PartyMemberFrame'..i]=true end
local ruleFrames={DurabilityFrame=true,QuestTimerFrame=true}
for i=1,3 do ruleFrames['MirrorTimer'..i]=true end
for name in pairs(attachable)do ruleFrames[name]=true end

local visibilityChoices={
 {value=false,label='Default visibility'},
 {value='combat',label='During combat'}, {value='peace',label='Outside combat'},
 {value='target',label='With a target'}, {value='noTarget',label='Without a target'},
 {value='group',label='In a group'}, {value='solo',label='While solo'},
}
local function flag(value)return value==true or value==1 end
local function protected(frame)return frame.IsProtected and flag(frame:IsProtected())end
local function combatVisibilitySafe(frame)
 if protected(frame)then return false end
 if frame.GetChildren then
  for _,child in ipairs({frame:GetChildren()})do if not combatVisibilitySafe(child)then return false end end
 end
 return true
end
function N.CanAttachFrame(name)
 return attachable[name] and _G[name] and not N.LegacyOwns(name)
end
local function canSetRule(name)
 return ruleFrames[name] and _G[name] and not N.LegacyOwns(name)
end
function N.VisibilityChoices(name)
 if not canSetRule(name)then return end
 local safe=combatVisibilitySafe(_G[name])
 local choices={}
 for _,choice in ipairs(visibilityChoices)do
  if safe or (choice.value~='combat'and choice.value~='peace')then choices[#choices+1]=choice end
 end
 return choices
end
function N.VisibilityLabel(rule)
 for _,choice in ipairs(visibilityChoices)do if choice.value==rule then return choice.label end end
 return visibilityChoices[1].label
end
function N.IsVehicleExit(name)
 return name==vehicleExit or name==standaloneExit
end
local function settings()
 local s=E.Settings('interface')
 return s and type(s.nativeLayout)=='table'and s.nativeLayout or nil
end
function N.Get(name)
 local layouts=settings()
 if name==standaloneExit then name=vehicleExit end
 return layouts and layouts[name]
end
local function currentValue(name)
 return previews[name] or N.Get(name)
end
function N.UnmaskedAlpha(name)
 local state=original[name]
 if state and state.frame==_G[name]then return state.ruleAlpha end
end
function N.AttachedTo(name)
 local value=currentValue(name)
 local link=type(value)=='table'and value.attachment
 return attached[name] or (type(link)=='table'and link.target)
end
local function validOffset(value)
 return type(value)=='number'and math.abs(value)<=100000
end
local comboAnchors={
 {value='portrait',label='Portrait arc'}, {value='above',label='Above'}, {value='below',label='Below'},
 {value='left',label='Left'}, {value='right',label='Right'}, {value='legacy',label='Saved position'},
}
local comboEdges={above={'TOP',0,11},below={'BOTTOM',0,-11},left={'LEFT',-10,0},right={'RIGHT',10,0}}
N.ComboOffsetLimit=50
N.LegacyComboOffsetLimit=2048
function N.ComboAnchorChoices(anchor)
 local choices={}
 for _,choice in ipairs(comboAnchors)do
  if choice.value~='legacy'or anchor=='legacy'then choices[#choices+1]=choice end
 end
 return choices
end
local function comboOffset(value,limit)
 return validOffset(value)and math.abs(value)<=limit
end
function N.NormalizeComboPoints(value,legacy)
 local anchor,x,y,hidden
 if value==nil and type(legacy)=='table'then
  local limit=N.LegacyComboOffsetLimit
  x,y=legacy.parentOffsetX,legacy.parentOffsetY
  if not(comboOffset(x,limit)and comboOffset(y,limit))then x,y=legacy.targetOffsetX,legacy.targetOffsetY end
  if comboOffset(x,limit)and comboOffset(y,limit)then anchor='legacy'else x,y=nil,nil end
  hidden=flag(legacy.hidden)
 elseif type(value)=='table'then
  anchor=value.anchor
  if anchor~='legacy'and not comboEdges[anchor]then anchor='portrait'end
  local limit=anchor=='legacy'and N.LegacyComboOffsetLimit or N.ComboOffsetLimit
  x,y=comboOffset(value.x,limit)and value.x,comboOffset(value.y,limit)and value.y
  hidden=flag(value.hidden)
 end
 x,y=x or 0,y or 0
 if not hidden and (not anchor or anchor=='portrait')and x==0 and y==0 then return end
 return {anchor=anchor or 'portrait',x=x,y=y,hidden=hidden or nil}
end
function N.TargetComboPoints(layouts)
 if type(layouts)~='table'then return end
 local target=layouts.TargetFrame
 return N.NormalizeComboPoints(type(target)=='table'and target.comboPoints or nil,layouts.ComboFrame)
end
local function migrateComboPoints(layouts)
 if not layouts or layouts.ComboFrame==nil then return end
 local target=layouts.TargetFrame
 local value=N.TargetComboPoints(layouts)
 if value then
  if type(target)~='table'then target={};layouts.TargetFrame=target end
  if target.comboPoints==nil then target.comboPoints=value end
 end
 layouts.ComboFrame=nil
end
local function attachmentTarget(name,value)
 local link=type(value)=='table'and value.attachment
 if type(link)=='table'and type(link.target)=='string'and validOffset(link.x)and validOffset(link.y)
  and N.CanAttachFrame(name)and N.CanAttachFrame(link.target)then return _G[link.target]end
end
local function proposedAnchors(layouts,edges)
 for name in pairs(attachable)do
  local value
  if layouts then value=layouts[name]else value=currentValue(name)end
  local target=attachmentTarget(name,value)
  if target then edges[_G[name]]=target end
 end
end
-- Follow both the saved graph and the client's parent and anchor dependencies.
-- When replacing a managed point, inspect the stock points it can fall back to.
local function dependsOn(frame,child,edges,seen)
 if not frame then return false end
 if frame==child then return true end
 if seen[frame]then return false end
 seen[frame]=true
 local parent=frame.GetParent and frame:GetParent()
 local name=frame.GetName and frame:GetName()
 local fixed=attached[name]
 if dependsOn(parent,child,edges,seen)or fixed and dependsOn(_G[fixed],child,edges,seen)then return true end
 if edges and dependsOn(edges[frame],child,edges,seen)then return true end
 local state=edges and original[name]
 if state and state.frame==frame and state.customAnchor then
  for _,point in ipairs(state.points)do
   local anchor=point[2]or parent
   if type(anchor)=='string'then anchor=_G[anchor]end
   if dependsOn(anchor,child,edges,seen)then return true end
  end
 elseif frame.GetNumPoints then
  for i=1,frame:GetNumPoints()do
   local _,anchor=frame:GetPoint(i)
   anchor=anchor or parent
   if type(anchor)=='string'then anchor=_G[anchor]end
   if dependsOn(anchor,child,edges,seen)then return true end
  end
 end
 return false
end
function N.CanAttach(name,target)
 if not(N.CanAttachFrame(name)and N.CanAttachFrame(target))then return false end
 local edges={};proposedAnchors(nil,edges)
 local child,parent=_G[name],_G[target]
 edges[child]=parent
 return not dependsOn(parent,child,edges,{})
end
function N.AttachPosition(name,value)
 if name=='ComboFrame'then return end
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
function N.UpdateAttachment(value)
 local link=value.attachment
 if type(link)~='table'or type(link.target)~='string'then return end
 local parent=_G[link.target]
 if not(parent and validOffset(value.x)and validOffset(value.y))then return end
 local x,y=parent:GetCenter()
 local px,py=UIParent:GetCenter()
 if not(x and y and px and py)then return end
 local scale=parent:GetEffectiveScale()/UIParent:GetEffectiveScale()
 x,y=(value.x+px)/scale-x,(value.y+py)/scale-y
 if not(validOffset(x)and validOffset(y))then return end
 link.x,link.y=x,y
 return true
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
 if type(s.nativeLayout)~='table'then s.nativeLayout={}end
 if moved then N.AttachPosition(name,value)end
 s.nativeLayout[name==standaloneExit and vehicleExit or name]=value
end
function N.SetPreview(name,value,absolute)
 if name==standaloneExit then name=vehicleExit end
 previews[name],absolutePreviews[name]=value,absolute
end
function N.ClearPreviews()
 if not next(previews)then return end
 for name in pairs(previews)do previews[name],absolutePreviews[name]=nil,nil end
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
local function refreshInput(combat)
 for name,state in pairs(original)do
  if state.inputHidden and name~='WatchFrame'then collectInputTargets(state.frame)end
 end
 -- A child can belong to more than one managed layout. Restore it only
 -- after it leaves the union of hidden frames.
 for frame,state in pairs(suppressedInput)do
  if not inputTargets[frame]and (not combat or not protected(frame))then
   if state.mouse then frame:EnableMouse(true)end
   if state.wheel then frame:EnableMouseWheel(true)end
   suppressedInput[frame]=nil
  end
 end
 for frame in pairs(inputTargets)do
  local mouse=frame.IsMouseEnabled and frame:IsMouseEnabled()
  local wheel=frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled()
  if (mouse or wheel)and (not combat or not protected(frame))then
   local state=suppressedInput[frame]or {};suppressedInput[frame]=state
   if mouse then state.mouse=true;frame:EnableMouse(false)end
   if wheel then state.wheel=true;frame:EnableMouseWheel(false)end
  end
  inputTargets[frame]=nil
 end
end
local function restorePoints(frame,points)
 local x,y=frame:GetCenter()
 frame:ClearAllPoints()
 local restored=false
 for _,point in ipairs(points)do
  local relative=point[2]or frame:GetParent()
  if type(relative)=='string'then relative=_G[relative]end
  if not dependsOn(relative,frame,nil,{})then
   frame:SetPoint(unpack(point,1,5));restored=true
  end
 end
 if not restored and #points>0 then
  local px,py=UIParent:GetCenter()
  local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
  frame:SetPoint('CENTER',UIParent,'CENTER',x and px and x-px*scale or 0,y and py and y-py*scale or 0)
 end
end
local function restore(frame,state,keepPoints)
 local header=state.minimapArt
 restoreMinimapArtPoints(header)
 if header and header.hidden then header.art:SetAlpha(header.alpha)end
 if state.scaled then frame:SetScale(state.scale)end
 if state.moved and not keepPoints then restorePoints(frame,state.points)end
 if state.resized then frame:SetSize(state.width,state.height)end
 if state.alphaOwned then frame:SetAlpha(state.ruleAlpha or state.alpha)end
 if state.watchWasShown~=nil then applyWatchVisibility(frame,state,false)end
end
local function sameAnchor(frame,index,point,x,y,anchor)
 local p,parent,relative,xx,yy=frame:GetPoint(index)
 return p==point and parent==(anchor or UIParent)and relative=='CENTER'and xx==x and yy==y
end
local comboHost,comboState,comboEditing
local function comboPoint(frame,point,owner,relative,x,y)
 local p,parent,r,xx,yy=frame:GetPoint(1)
 if frame:GetNumPoints()==1 and p==point and parent==owner and r==relative and (xx or 0)==x and (yy or 0)==y then return end
 frame:ClearAllPoints();frame:SetPoint(point,owner,relative,x,y)
end
local function positionCombo(state,owner,value)
 local anchor=value and value.anchor or 'portrait'
 local x,y=value and value.x or 0,value and value.y or 0
 local edge=comboEdges[anchor]
 if edge then
  comboPoint(state.frame,'CENTER',owner,edge[1],edge[2]+x,edge[3]+y)
 elseif anchor=='legacy'then
  comboPoint(state.frame,'CENTER',owner,'CENTER',x,y)
 else
  comboPoint(state.frame,'TOPRIGHT',owner,'TOPRIGHT',x-44,y-9)
 end
 local vertical=anchor=='left'or anchor=='right'
 local arrangement=edge and (vertical and 'vertical'or 'horizontal')or 'arc'
 if state.arrangement==arrangement then return end
 for i,point in ipairs(state.points)do
  local along=(i-3)*14
  if arrangement=='arc'then
   if state.stock then restorePoints(point,state.stock[i])end
  else
   comboPoint(point,'TOPLEFT',state.frame,'CENTER',vertical and -6 or along-6,vertical and 8-along or 8)
  end
 end
 state.arrangement=arrangement
end
local function maskCombo(value)
 if not comboState or not comboHost or InCombatLockdown()and protected(comboHost)then return end
 local alpha=(comboEditing or value and value.hidden)and 0 or 1
 if comboHost:GetAlpha()~=alpha then comboHost:SetAlpha(alpha)end
end
function N.SetComboSampleEditing(editing)
 if comboEditing==editing then return end
 comboEditing=editing
 local preview=not InCombatLockdown()and previews.TargetFrame
 if preview then maskCombo(N.NormalizeComboPoints(preview.comboPoints))
 else maskCombo(N.TargetComboPoints(settings()))end
end
local function applyCombo(value)
 local frame,owner=ComboFrame,TargetFrame
 if comboState and (comboState.frame~=frame or not owner or N.LegacyOwns('ComboFrame'))then
  local old=comboState
  if old.frame:GetParent()==comboHost then
   old.frame:SetParent(old.parent)
   if not N.LegacyOwns('ComboFrame')then
    old.frame:SetScale(old.scale);restorePoints(old.frame,old.rootPoints)
   end
   if old.arrangement~='arc'then
    for i,point in ipairs(old.points)do restorePoints(point,old.stock[i])end
   end
  end
  comboState=nil
 end
 if not(frame and owner)or N.LegacyOwns('ComboFrame')then return end
 if not comboState then
  if dependsOn(owner,frame,nil,{})then return end
  comboState={frame=frame,parent=frame:GetParent(),scale=frame:GetScale(),rootPoints={},points={},stock={},arrangement='arc'}
  for i=1,frame:GetNumPoints()do comboState.rootPoints[i]={frame:GetPoint(i)}end
  for i=1,5 do
   local point=_G['ComboPoint'..i]
   if not point then break end
   comboState.points[i]=point;comboState.stock[i]={}
   for j=1,point:GetNumPoints()do comboState.stock[i][j]={point:GetPoint(j)}end
  end
 end
 -- The wrapper inherits target opacity and visibility. Blizzard still owns the
 -- combo frame's Show/Hide, point highlights and fade alpha.
 if not comboHost then comboHost=CreateFrame('Frame',nil,owner)end
 if comboHost:GetParent()~=owner then comboHost:SetParent(owner)end
 if frame:GetParent()~=comboHost then frame:SetParent(comboHost)end
 if frame:GetScale()~=1 then frame:SetScale(1)end
 positionCombo(comboState,owner,value)
 maskCombo(value)
end
function N.UpdateComboSample(guide,owner,value)
 local sample=guide.comboSample
 if not sample then
  local host=CreateFrame('Frame',nil,guide)
  host:SetPoint('CENTER',guide,'CENTER')
  local frame=CreateFrame('Frame',nil,host)
  frame:SetSize(ComboFrame:GetWidth(),ComboFrame:GetHeight())
  sample={host=host,frame=frame,points={},stock={}};guide.comboSample=sample
  local art=[[Interface\ComboFrame\ComboPoint]]
  for i,offset in ipairs({{0,0},{7,-8},{12,-18},{14,-29},{12.5,-40}})do
   local point=CreateFrame('Frame',nil,frame);point:SetSize(i==5 and 15 or 12,i==5 and 18 or 12)
   sample.points[i]=point
   sample.stock[i]={{'TOPRIGHT',frame,'TOPRIGHT',unpack(offset)}}
   local background=point:CreateTexture(nil,'BACKGROUND');background:SetTexture(art)
   background:SetSize(12,16);background:SetPoint('TOPLEFT',point,'TOPLEFT');background:SetTexCoord(0,.375,0,1)
   local fill=point:CreateTexture(nil,'ARTWORK');fill:SetTexture(art)
   fill:SetSize(8,16);fill:SetPoint('TOPLEFT',point,'TOPLEFT',2,0);fill:SetTexCoord(.375,.5625,0,1)
  end
 end
 sample.host:SetSize(owner:GetWidth(),owner:GetHeight())
 sample.host:SetScale(owner:GetEffectiveScale()/guide:GetEffectiveScale())
 positionCombo(sample,sample.host,value)
 sample.frame:SetAlpha(value and value.hidden and .35 or 1)
 sample.host:Show()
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
  if not (x and y)and N.AttachPosition(name,value)then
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
 if validOffset(value.x)and validOffset(value.y)and (dragging or not parent)then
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
  restorePoints(frame,state.points)
  state.moved=nil
 end
end
local function positionCustom(state,value,parent)
 local frame=state.frame
 if not parent:GetCenter()or dependsOn(parent,frame,nil,{})then return false end
 local scale=parent:GetEffectiveScale()/frame:GetEffectiveScale()
 local x,y=value.attachment.x*scale,value.attachment.y*scale
 if frame:GetNumPoints()~=1 or not sameAnchor(frame,1,'CENTER',x,y,parent)then
  frame:ClearAllPoints();frame:SetPoint('CENTER',parent,'CENTER',x,y)
 end
 state.moved,state.customAnchor=true,parent
 return true
end
local function positionAttached(name,parents,layouts)
 local state,parent=original[name],parents[name]
 if not(state and parent)then return end
 parents[name]=nil
 positionAttached(parent:GetName(),parents,layouts)
 if not positionCustom(state,layouts[name],parent)then
  state.customAnchor=nil
  positionFrame(name,state,layouts[name])
 end
end
local function visibilityRule(name,value,frame)
 local rule=value.visibilityRule
 if not rule or not canSetRule(name)then return end
 if rule=='combat'or rule=='peace'then
  if combatVisibilitySafe(frame)then return rule end
 elseif rule=='target'or rule=='noTarget'or rule=='group'or rule=='solo'then return rule end
end
local function ruleHides(rule,combat)
 if rule=='combat'then return not combat end
 if rule=='peace'then return combat end
 if rule=='target'or rule=='noTarget'then
  if UnitExists then return flag(UnitExists('target'))~=(rule=='target')end
 elseif rule=='group'or rule=='solo'then
  if GetNumRaidMembers and GetNumPartyMembers then
   local grouped=GetNumRaidMembers()>0 or GetNumPartyMembers()>0
   return grouped~=(rule=='group')
  end
 end
end
local function applyVisibility(name,state,value,rule,combat)
 local frame=state.frame
 local hiddenByRule=ruleHides(rule,combat)
 local managed=value.hidden~=nil or value.alpha~=nil
 if hiddenByRule and not state.alphaOwned then state.ruleAlpha=frame:GetAlpha()end
 state.hidden,state.opacity=value.hidden or hiddenByRule,value.alpha
 if managed or hiddenByRule then
  local alpha=state.hidden and 0 or value.alpha or state.ruleAlpha or state.alpha
  if frame:GetAlpha()~=alpha then frame:SetAlpha(alpha)end
  state.alphaOwned=true
 elseif state.alphaOwned then
  frame:SetAlpha(state.ruleAlpha or state.alpha);state.alphaOwned=nil
 end
 if not hiddenByRule then state.ruleAlpha=nil end
 state.inputHidden,state.rule=value.hidden or value.alpha==0 or hiddenByRule,rule
 if (managed or rule)and not hooked[frame]and hooksecurefunc and not combat then
  hooked[frame]=true
  hooksecurefunc(frame,'SetAlpha',function(self,alpha)
   local record=original[name]
   if record and record.frame==self then
    local limit=record.hidden and 0 or record.opacity
    if limit and alpha>limit and (not InCombatLockdown()or not protected(self))then self:SetAlpha(limit)end
   end
  end)
 end
end
local hasRules
local function applyLayouts(layouts)
 local fullMap=not N.WorldMapWindowed()
 local edges,parents={},{}
 proposedAnchors(layouts,edges)
 for name in pairs(attachable)do
  local frame=_G[name]
  local parent=frame and edges[frame]
  if parent and not absolutePreviews[name] and not dependsOn(parent,frame,edges,{})then parents[name]=parent end
 end
 for name,state in pairs(original)do
  if state.customAnchor and parents[name]~=state.customAnchor and not N.LegacyOwns(name)then
   local frame=state.frame
   local _,parent=frame:GetPoint(1)
   if parent==state.customAnchor then frame:ClearAllPoints()end
   state.customAnchor=nil
  end
 end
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
  if name~='ComboFrame'and type(value)=='table'and frame and frame.GetNumPoints and frame.SetScale and not N.LegacyOwns(name)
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
  if not attached[name]and not parents[name]then positionFrame(name,state,layouts[name])end
 end
 for name in pairs(parents)do positionAttached(name,parents,layouts)end
 for name in pairs(attached)do
  local state=original[name]
  if state then positionFrame(name,state,layouts[name])end
 end
 hasRules=false
 for name,state in pairs(original)do
   local frame,value=state.frame,layouts[name]
   if value.width or value.height then
    local width,height=value.width or state.width,value.height or state.height
    if frame:GetWidth()~=width or frame:GetHeight()~=height then frame:SetSize(width,height)end
    state.resized=true
   elseif state.resized then frame:SetSize(state.width,state.height);state.resized=nil
   end
   local rule=visibilityRule(name,value,frame)
   hasRules=hasRules or rule~=nil
   applyVisibility(name,state,value,rule,false)
   if name=='WatchFrame'then applyWatchVisibility(frame,state,state.inputHidden)end
   if (rule or state.inputHidden or name=='DurabilityFrame'and state.moved)and frame.HookScript and not inputRoots[frame]then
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
 applyCombo(N.TargetComboPoints(layouts))
 refreshInput()
end
local empty={}
local pending,applying,lastError
local function finishApply(ok,err)
 applying=nil
 if not ok and err~=lastError then E.Print('Native layout: '..tostring(err))end
 lastError=not ok and err or nil
end
local function applyRules(combat)
 local changed
 for name,state in pairs(original)do
  local value=currentValue(name)
  value=type(value)=='table'and value or empty
  local frame=state.frame
  if (state.rule or value.visibilityRule)and frame==_G[name]and not N.LegacyOwns(name)
   and (not combat or combatVisibilitySafe(frame))then
   local rule=visibilityRule(name,value,frame)
   applyVisibility(name,state,value,rule,combat)
   changed=true
  end
 end
 if changed then refreshInput(combat)end
end
local function refreshRules()
 if applying or not hasRules then return end
 applying=true
 finishApply(pcall(applyRules,InCombatLockdown()))
end
function N.Apply()
 if applying then return end
 if InCombatLockdown()then pending=true;refreshRules();return end
 local layouts=settings()
 migrateComboPoints(layouts)
 if next(previews)or layouts and layouts[vehicleExit]then
  for name in pairs(resolved)do resolved[name]=nil end
  for name,value in pairs(layouts or empty)do resolved[name]=value end
  for name,value in pairs(previews)do resolved[name]=value end
  resolved[standaloneExit]=resolved[vehicleExit]
  layouts=resolved
 end
 if not layouts and not next(original)and not (ComboFrame and TargetFrame or comboState)then return end
 pending=nil
 applying=true
 local storm=E.StormBar
 if storm and storm.ReleaseEdgePositions then storm.ReleaseEdgePositions()end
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
 finishApply(ok,err)
 if storm and storm.QueueEdges then storm.QueueEdges()end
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
 hooksecurefunc('UIParent_ManageFramePositions',function()
  if next(original)then N.Apply()end
  local storm=E.StormBar
  if storm and storm.QueueEdges then storm.QueueEdges()end
 end)
end
if hooksecurefunc then
 if type(updateContainerFrameAnchors)=='function'then
  hooksecurefunc('updateContainerFrameAnchors',function()
   attachBagColumns()
   local storm=E.StormBar
   if storm and storm.QueueEdges then storm.QueueEdges()end
  end)
 end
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
driver:RegisterEvent('PLAYER_REGEN_DISABLED')
driver:RegisterEvent('PLAYER_REGEN_ENABLED')
driver:RegisterEvent('PLAYER_TARGET_CHANGED')
driver:RegisterEvent('PARTY_MEMBERS_CHANGED')
driver:RegisterEvent('RAID_ROSTER_UPDATE')
driver:RegisterEvent('UI_SCALE_CHANGED')
driver:RegisterEvent('DISPLAY_SIZE_CHANGED')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED'then if pending then N.Apply()else refreshRules()end
 elseif event=='PLAYER_REGEN_DISABLED'or event=='PLAYER_TARGET_CHANGED'or event=='PARTY_MEMBERS_CHANGED'or event=='RAID_ROSTER_UPDATE'then
  refreshRules()
 elseif event=='PLAYER_ENTERING_WORLD'then driver:RegisterEvent('ADDON_LOADED');N.Apply()
 elseif settings()or next(previews)or ComboFrame and TargetFrame then N.Apply()end
end)
end)()
end

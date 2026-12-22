-- Layout for native buttons, with protected changes applied outside combat.
do
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local groups={
 {id='main',label='Main action bar',prefix='ActionButton',other='BonusActionButton',count=12,mover='MAMainActionBar',actionSlots=true},
 {id='bottomLeft',label='Bottom-left bar',prefix='MultiBarBottomLeftButton',count=12,mover='MultiBarBottomLeft',stockPage=6,actionSlots=true},
 {id='bottomRight',label='Bottom-right bar',prefix='MultiBarBottomRightButton',count=12,mover='MultiBarBottomRight',stockPage=5,actionSlots=true},
 {id='right',label='Right bar 1',prefix='MultiBarRightButton',count=12,mover='MultiBarRight',stockPage=3,actionSlots=true},
 {id='right2',label='Right bar 2',prefix='MultiBarLeftButton',count=12,mover='MultiBarLeft',stockPage=4,actionSlots=true},
 {id='pet',label='Pet bar',prefix='PetActionButton',count=10,mover='PetActionBarFrame'},
 {id='stance',label='Stance and form bar',prefix='ShapeshiftButton',count=10,mover='ShapeshiftBarFrame'},
 {id='possess',label='Possession bar',prefix='PossessButton',count=2,mover='PossessBarFrame',essential=true},
 {id='vehicle',label='Vehicle controls',names={'VehicleMenuBar'},mover='VehicleMenuBar',single=true,essential=true},
 {id='menu',label='Utility menu',names={'CharacterMicroButton','SpellbookMicroButton','TalentMicroButton','AchievementMicroButton',
  'QuestLogMicroButton','SocialsMicroButton','PVPMicroButton','LFDMicroButton','MainMenuMicroButton','HelpMicroButton'},mover='MAMicroButtonsMover'},
 {id='bags',label='Bag buttons',names={'MainMenuBarBackpackButton','CharacterBag0Slot','CharacterBag1Slot','CharacterBag2Slot','CharacterBag3Slot','KeyRingButton'},mover='MABagButtonsMover'},
 {id='paging',label='Page controls',names={'ActionBarUpButton','ActionBarDownButton','MainMenuBarPageNumber'}},
 {id='xp',label='Blizzard XP bar',names={'MainMenuExpBar'},single=true,mover='MainMenuExpBar'},
 {id='reputation',label='Reputation bar',names={'ReputationWatchBar'},single=true,mover='ReputationWatchBar'},
}
local pages=I.ActionPages
local pageLabels={'Main bar','Page 2','Right bar 1','Right bar 2','Bottom-right bar','Bottom-left bar'}
local fixedGroups,detachedGroups={},{}
if pages then
 for _,group in ipairs(groups)do
  if group.stockPage then fixedGroups[group.stockPage]=group end
 end
 for page=2,6 do
  local group={id='page'..page,label='Detached page '..page,prefix='StormUIActionPage'..page..'Button',count=12,page=page,actionSlots=true}
  detachedGroups[page]=group
  groups[#groups+1]=group
 end
end
local states,art,pagingArt={},{},{}
local driver,moving,apply
local movers,unlockAll,unlockSelected={},false,nil
local presentation=E.PlayerFrame and E.PlayerFrame.Presentation
if presentation then presentation.SetActionGroups(groups)end
local events={'PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','UNIT_ENTERED_VEHICLE','UNIT_EXITED_VEHICLE','UI_SCALE_CHANGED','DISPLAY_SIZE_CHANGED',
 'UPDATE_BONUS_ACTIONBAR','UPDATE_SHAPESHIFT_FORMS','UPDATE_POSSESS_BAR','PET_BAR_UPDATE','UPDATE_FACTION','UPDATE_BINDINGS','CURSOR_UPDATE'}
local emptySettings={}
local function get(path,default)return C.Get('interface','actionLayout.'..path,default)end
local function groupSettings(group)return get(group.id,emptySettings)end
local function enabled()return E.ModuleEnabled('actionBars')and get('enabled',false)==true end
local function oneBagEnabled()
 return E.Bags and E.Bags.Unified and E.ModuleEnabled('bags')and C.Get('bags','unified.enabled',false)==true
end
local function editing(group)return unlockAll or unlockSelected==group.id end
function I.IsActionBarEditing(id)
 local frame=movers[id]
 return frame and frame:IsShown() and not InCombatLockdown()
end
local function selected()return groups[get('selected')]end
function I.SelectedActionBar()
 local group=selected()
 if group then return group.id,group.label end
end
local function scale(frame)return frame:GetEffectiveScale()/UIParent:GetEffectiveScale()end
local function center(frame)
 local x,y=frame:GetCenter()
 if x and y then local s=scale(frame);return x*s,y*s end
end
local function offset(frame)
 local x,y=center(frame);local px,py=center(UIParent)
 if x and px then return x-px,y-py end
end
local function cursorOffset()
 local x,y=GetCursorPosition()
 local px,py=UIParent:GetCenter()
 local s=UIParent:GetEffectiveScale()
 if px then return x/s-px,y/s-py end
end
local function setAnchor(frame,point,anchor,relative,x,y)
 local old,oldAnchor,oldRelative,oldX,oldY=frame:GetPoint(1)
 if frame:GetNumPoints()==1 and old==point and oldAnchor==anchor and oldRelative==relative
  and math.abs((oldX or 0)-x)<.0001 and math.abs((oldY or 0)-y)<.0001 then return end
 frame:ClearAllPoints();frame:SetPoint(point,anchor,relative,x,y)
end
local function setCenter(frame,x,y)setAnchor(frame,'CENTER',UIParent,'CENTER',x,y)end
local function setSize(frame,width,height)
 if math.abs(frame:GetWidth()-width)>=.0001 or math.abs(frame:GetHeight()-height)>=.0001 then frame:SetSize(width,height)end
end
local function hasMover(name)
 return name and MovAny and MovAny.IsModified and MovAny:IsModified(name)
end
local function fade(widget,id,alpha,inheritsFade)
 if presentation and presentation.SetLayoutAlpha then presentation.SetLayoutAlpha(widget,id,alpha,inheritsFade);return true end
end
local function restoreParent(state,widget,original)
 if original.trayParent and widget:GetParent()==state.tray.body then widget:SetParent(original.trayParent)end
 original.trayParent=nil
 if original.formParent and widget:GetParent()==original.formGate then widget:SetParent(original.formParent)end
 original.formParent,original.formGate=nil,nil
end
-- The stock bonus art covers the regular row. Moved buttons need explicit
-- secure visibility so an empty form slot cannot expose a regular slot.
local bonusConditions='[bonusbar:1][bonusbar:2][bonusbar:3][bonusbar:4][bonusbar:5]'
local function formGate(state,parent,bonus)
 local gates=state.formGates
 if not gates then gates={};state.formGates=gates end
 local row=gates[bonus]
 if not row then row={};gates[bonus]=row end
 local gate=row[parent]
 if not gate then
  gate=CreateFrame('Frame',nil,parent,'SecureHandlerStateTemplate')
  gate:SetAttribute('useparent*',true)
  row[parent]=gate
 end
 local prowl=pages and pages.ActiveProwlClause()
 local condition
 if bonus then
  condition='[vehicleui] hide; '..(prowl and prowl..' hide; 'or'')..bonusConditions..' show; hide'
 else
  condition='[vehicleui]'..bonusConditions..(prowl and prowl or'')..' hide; show'
 end
 if gate.stormWatchingForm~=condition then
  RegisterStateDriver(gate,'visibility',condition)
  gate.stormWatchingForm=condition
 end
 return gate
end
local function restore(id)
 local state=states[id];if not state then return end
 local hadWidgets=next(state.saved)
 for widget,original in pairs(state.saved)do
  local _,target=widget:GetPoint(1)
  if target==state.host or (state.tray and target==state.tray.body)then
   widget:ClearAllPoints()
   for _,point in ipairs(original.points)do widget:SetPoint(unpack(point,1,5))end
  end
  restoreParent(state,widget,original)
  if widget:GetScale()==original.appliedScale then widget:SetScale(original.scale)end
  if original.mouse~=nil and not widget:IsMouseEnabled()then widget:EnableMouse(original.mouse)end
  if original.fade then fade(widget,id,nil)
  elseif original.alpha and widget:GetAlpha()==original.appliedAlpha then widget:SetAlpha(original.alpha)end
  state.saved[widget]=nil
 end
 if state.formGates then
  for _,row in pairs(state.formGates)do for _,gate in pairs(row)do
   if gate.stormWatchingForm then UnregisterStateDriver(gate,'visibility');gate.stormWatchingForm=nil;gate:Hide()end
  end end
 end
 if state.tray then state.tray:Deactivate()end
 fade(state.host,id,nil)
 state.host:Hide()
 if hadWidgets and id=='vehicle'and E.NativeLayout then E.NativeLayout.RefreshVehicleExit()end
end
local function releaseNativeLayout(id)
 local state=states[id]
 if not state or not next(state.saved)then return true end
 if InCombatLockdown()then return false end
 restore(id)
 return true
end
function I.ReleaseNativeXPLayout()return releaseNativeLayout('xp')end
function I.ReleaseNativeReputationLayout()return releaseNativeLayout('reputation')end
local function nativeWidgets(group)
 local list={}
 if group.names then
  for _,name in ipairs(group.names)do if _G[name] and _G[name].SetScale then list[#list+1]={_G[name],#list+1}end end
 else
  for index=1,group.count do
   local first=_G[group.prefix..index];local second=group.other and _G[group.other..index]
   if first then list[#list+1]={first,index}end
   if second then list[#list+1]={second,index}end
   if group.id=='main'and pages and pages.prowlFrame then
    list[#list+1]={_G['StormUIProwlButton'..index],index}
   end
  end
 end
 return list
end
local function moveOwner(group,list)
 if hasMover(group.mover)then return true end
 for _,entry in ipairs(list)do if hasMover(entry[1]:GetName())then return true end end
end
local function available(group)
 if group.id=='vehicle'and E.NativeLayout and E.NativeLayout.Get(group.mover)then return end
 if (group.page and not pages.ShowPage(group.page)) or (group.id=='xp'and C.Get('interface','experience.mode',1)~=1)
   or (group.id=='reputation'and (C.Get('interface','experience.mode',1)==2 or C.Get('interface','experience.hideReputation',false)))
   or (group.id=='paging'and (get('hideArt',false) or pages and pages.WantsPager()))
   or (group.id=='menu'and UnitHasVehicleUI and UnitHasVehicleUI('player'))then return end
 if group.stockPage and _G[group.mover] and not _G[group.mover]:IsShown()then return end
 local list=nativeWidgets(group)
 if not moveOwner(group,list)then return list end
end
local function backdrop(state,settings)
 local visible=false
 if settings.backdrop and not settings.hidden then
  for widget in pairs(state.saved)do if widget:IsVisible()then visible=true;break end end
 end
 local host=state.host
 if visible==state.backdropVisible then return end
 state.backdropVisible=visible
 host:SetBackdropColor(.025,.025,.035,visible and .82 or 0)
 host:SetBackdropBorderColor(.63,.50,.27,visible and .7 or 0)
end
local function makeState(group)
 local host=CreateFrame('Frame',nil,UIParent);host:SetClampedToScreen(true)
 host:SetBackdrop({bgFile=WHITE,edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
 host:SetFrameStrata('LOW');host:Hide()
 local state={host=host,saved={},hooked=setmetatable({},{__mode='k'})}
 states[group.id]=state
 return state
end
local function useUtilityTray(group,s,list)
 if group.id~='menu' or not s.compact or s.hidden or not I.CreateUtilityTray then return false end
 for _,entry in ipairs(list)do
  local button=entry[1]
  if button.IsProtected and button:IsProtected()then return false end
 end
 return true
end
local function applyGroup(group,active)
 local s=groupSettings(group)
 local list=active and s.custom and available(group)
 if not list or #list==0 then restore(group.id);return end
 local state=states[group.id]or makeState(group)
 local host=state.host;local first=list[1][1]
 local compact=useUtilityTray(group,s,list)
 local separateForms=group.id=='main'and BonusActionBarFrame and BonusActionButton1 and RegisterStateDriver and UnregisterStateDriver
 local singleBag=group.id=='bags'and first==MainMenuBarBackpackButton and oneBagEnabled()
 if compact and not state.tray then
  state.tray=I.CreateUtilityTray(host)
  if presentation then
   presentation.TrackHover(state.tray.trigger,group.id)
   presentation.TrackHover(state.tray.body,group.id)
  end
 end
 local tray=compact and state.tray
 local anchor=tray and tray.body or host
 local scaleChanged=false
 if not state.x then
  local x,y=offset(first)
  state.x,state.y=x or 0,y or -200
 end
 for _,entry in ipairs(list)do
  local widget=entry[1]
  if not state.saved[widget]then
   local points={}
   for i=1,widget:GetNumPoints()do points[i]={widget:GetPoint(i)}end
   state.saved[widget]={points=points,scale=widget:GetScale(),alpha=widget:GetAlpha()}
  end
  local original=state.saved[widget]
  if separateForms and not widget.stormProwlIndex then
   local parent=original.formParent or widget:GetParent()
   if parent then
    local bonus=widget==_G[group.other..entry[2]]
    local gate=formGate(state,parent,bonus)
    original.formParent,original.formGate=parent,gate
    if widget:GetParent()~=gate then widget:SetParent(gate)end
   end
  elseif tray then
   if widget:GetParent()~=anchor then
    original.trayParent=widget:GetParent()
    widget:SetParent(anchor)
   end
  else restoreParent(state,widget,original)end
  original.appliedScale=original.scale*(s.scale or 100)/100
  if math.abs(widget:GetScale()-original.appliedScale)>=.0001 then
   widget:SetScale(original.appliedScale);scaleChanged=true
  end
 end
 local visibleCount=(group.single or singleBag)and 1 or math.min(group.count or #list,s.count or group.count or #list)
 local across=math.max(1,math.min(s.columns or visibleCount,visibleCount))
 local lines=math.ceil(visibleCount/across)
 local dir=s.direction or 1;local vertical=dir>=3
 local gap=get('gap',3)
 if group.id=='menu' or group.id=='bags' then gap=s.gap or gap end
 local fit=scale(first)
 local hitTop=0
 if tray and first.GetHitRectInsets then hitTop=select(3,first:GetHitRectInsets())or 0 end
 local width,height=first:GetWidth()*fit,(first:GetHeight()-hitTop)*fit
 local dx,dy=width+gap,height+gap
 local columns,rows=vertical and lines or across,vertical and across or lines
 -- A row of action slots occupies whole grid cells. Give each outside edge
 -- half a gap so two short rows snap to the same span as one long row.
 local inset=group.actionSlots and gap/2 or 4
 local boxWidth,boxHeight=math.max(1,columns*dx-gap+2*inset),math.max(1,rows*dy-gap+2*inset)
 local triggerSize=32*(s.scale or 100)/100
 setSize(host,tray and triggerSize or boxWidth,tray and triggerSize or boxHeight)
 local position=s.position or emptySettings
 setCenter(host,position.x or state.x,position.y or state.y)
 if not host:IsShown()then host:Show()end
 fade(host,group.id,1)
 if tray then tray:Arrange(boxWidth,boxHeight,triggerSize,dir,(s.opacity or 100)/100,editing(group))
 elseif state.tray then state.tray:Deactivate()end
 for _,entry in ipairs(list)do
  local widget,index=entry[1],entry[2]
  local original=state.saved[widget]
  local step=(index-1)%across;local line=math.floor((index-1)/across)
  local col,row
  if vertical then col=line;row=dir==4 and across-1-step or step
  else col=dir==2 and across-1-step or step;row=line end
  local ratio=scale(widget)
  setAnchor(widget,'CENTER',anchor,'TOPLEFT',(inset+width/2+col*dx)/ratio,-(inset+height/2+row*dy-hitTop*fit/2)/ratio)
  local hidden=s.hidden or s.opacity==0 or not group.essential and index>visibleCount
  if widget.EnableMouse and widget.IsMouseEnabled then
   if hidden then
    local mouse=not not widget:IsMouseEnabled()
    if original.mouse==nil then original.mouse=mouse end
    if mouse then widget:EnableMouse(false)end
   elseif original.mouse~=nil then widget:EnableMouse(original.mouse);original.mouse=nil end
  end
  local alpha=hidden and 0 or (s.opacity or 100)/100
  original.fade=fade(widget,group.id,alpha,not not tray)
  if not original.fade then
   local desired=original.alpha*alpha
   if widget:GetAlpha()~=desired then widget:SetAlpha(desired)end
   original.appliedAlpha=desired
  end
  if widget.HookScript and not state.hooked[widget]then
   local function changed()if state.host:IsShown()then backdrop(state,groupSettings(group))end end
   widget:HookScript('OnShow',changed);widget:HookScript('OnHide',changed)
   state.hooked[widget]=true
  end
 end
 backdrop(state,s)
 if scaleChanged and group.id=='vehicle'and E.NativeLayout then E.NativeLayout.RefreshVehicleExit()end
end
local stockArtTextures={
 'MainMenuBarTexture0','MainMenuBarTexture1','MainMenuBarTexture2','MainMenuBarTexture3',
 'BonusActionBarTexture0','BonusActionBarTexture1',
}
local function stockArt(hidden)
 if presentation and presentation.SetActionArtHidden then presentation.SetActionArtHidden(hidden)end
 for _,name in ipairs(stockArtTextures)do
  local texture=_G[name]
  if texture then
   if hidden then
    local alpha=texture:GetAlpha()
    if not art[name]then art[name]={texture,alpha}end
    if alpha~=0 then texture:SetAlpha(0)end
   elseif art[name]then if texture==art[name][1]and texture:GetAlpha()==0 then texture:SetAlpha(art[name][2])end;art[name]=nil end
  end
 end
end
local pagingWidgets={'ActionBarUpButton','ActionBarDownButton','MainMenuBarPageNumber'}
local function stockPaging(hidden)
 for _,name in ipairs(pagingWidgets)do
  local widget=_G[name]
  local state=pagingArt[name]
  if hidden and widget then
   if not state then
    state={alpha=widget:GetAlpha(),mouse=widget.IsMouseEnabled and not not widget:IsMouseEnabled()}
    pagingArt[name]=state
   end
   if widget:GetAlpha()~=0 then widget:SetAlpha(0)end
   if widget.IsMouseEnabled and widget:IsMouseEnabled()then widget:EnableMouse(false)end
  elseif state and widget then
   if widget:GetAlpha()==0 then widget:SetAlpha(state.alpha)end
   if state.mouse and not widget:IsMouseEnabled()then widget:EnableMouse(true)end
   pagingArt[name]=nil
  end
 end
end
local stackedSlotGap=6
local function verticalSnapClearance(group,neighbor,customNeighbor)
 if not group.actionSlots or not neighbor.actionSlots then return 0 end
 -- Custom bar bounds include half the shared button gap on each side.
 local padding=get('gap',3)*(customNeighbor and 1 or .5)
 return math.max(0,stackedSlotGap-padding)
end
local function snapPosition(group,x,y)
 local host=states[group.id].host
 local w,h=host:GetWidth()/2,host:GetHeight()/2
 local nearX,nearY=9,9
 local snapX,snapY=math.floor(x/8+.5)*8,math.floor(y/8+.5)*8
 for _,neighbor in ipairs(groups)do
  local id=neighbor.id
  local state,mover=states[id],movers[id]
  local reference=state and state.host:IsShown()and state.host or mover and mover:IsShown()and mover
  if id~=group.id and reference then
   local bx,by=offset(reference)
   if bx then
    local bw,bh=reference:GetWidth()/2,reference:GetHeight()/2
    if math.abs(y-by)<h+bh+10 then
     for _,candidate in ipairs({bx-bw-w,bx+bw+w,bx-bw+w,bx+bw-w})do
      local distance=math.abs(candidate-x)
      if distance<nearX then snapX,nearX=candidate,distance end
     end
    end
    if math.abs(x-bx)<w+bw+10 then
     local clearance=verticalSnapClearance(group,neighbor,state and reference==state.host)
     for _,candidate in ipairs({by-bh-h-clearance,by+bh+h+clearance,by-bh+h,by+bh-h})do
      local distance=math.abs(candidate-y)
      if distance<nearY then snapY,nearY=candidate,distance end
     end
    end
   end
  end
 end
 return snapX,snapY
end
local function repairTouchingRows()
 if get('verticalSnapSpacingV1')then return end
 C.Set('interface','actionLayout.verticalSnapSpacingV1',true)
 if not get('snap',true)or get('gap',3)>=stackedSlotGap then return end
 local bars={}
 for _,group in ipairs(groups)do
  local settings,state=groupSettings(group),states[group.id]
  local pos=settings.position
  if group.actionSlots and settings.custom and not settings.hidden and pos and pos.x and pos.y
   and state and state.host:IsShown()then
   bars[#bars+1]={group=group,pos=pos,w=state.host:GetWidth()/2,h=state.host:GetHeight()/2}
  end
 end
 table.sort(bars,function(a,b)return a.pos.y>b.pos.y end)
 for i,bar in ipairs(bars)do
  local shift=0
  for j=1,i-1 do
   local above=bars[j]
   -- Older vertical snaps placed the two host edges exactly together.
   if math.abs(above.pos.y-bar.pos.y-above.h-bar.h)<.05 and math.abs(above.pos.x-bar.pos.x)<above.w+bar.w-.05 then
    shift=math.max(shift,above.shift+verticalSnapClearance(bar.group,above.group,true))
   end
  end
  bar.shift=shift
  if shift>0 then
   local y=bar.pos.y-shift
   C.Set('interface','actionLayout.'..bar.group.id..'.position',{x=bar.pos.x,y=y})
   setCenter(states[bar.group.id].host,bar.pos.x,y)
  end
 end
end
local function dragTick()
 local drag=moving
 if not drag or InCombatLockdown()then return end
 local x,y=cursorOffset()
 if not x or (x==drag.lastX and y==drag.lastY)then return end
 drag.lastX,drag.lastY=x,y
 setCenter(drag.host,x+drag.x,y+drag.y)
end
local function stopDrag()
 local drag=moving
 if not drag then return end
 dragTick()
 moving=nil
 local group,host=drag.group,drag.host
 drag.frame.drag=nil
 drag.frame:SetScript('OnUpdate',nil)
 if InCombatLockdown()then return end
 local x,y=offset(host)
 if not x then applyGroup(group,enabled());return end
 if get('snap',true)and not(IsShiftKeyDown and IsShiftKeyDown())then x,y=snapPosition(group,x,y)end
 C.Set('interface','actionLayout.'..group.id..'.position',{x=x,y=y})
 applyGroup(group,enabled())
end
local function bounds(list,includeEmpty)
 local left,right,bottom,top
 for _,entry in ipairs(list or {})do
  local widget=entry[1]
  if includeEmpty or widget:IsVisible()then
   local x,y=offset(widget)
   if x then
    local ratio=scale(widget)
    local w,h=widget:GetWidth()*ratio/2,widget:GetHeight()*ratio/2
    left,right=math.min(left or x,x-w),math.max(right or x,x+w)
    bottom,top=math.min(bottom or y,y-h),math.max(top or y,y+h)
   end
  end
 end
 if left then return (left+right)/2,(bottom+top)/2,right-left,top-bottom end
end
local function layoutBounds(group,list)
 local x,y,w,h=bounds(list)
 if not x and group.id=='vehicle'and list and #list>0 then
  x,y,w,h=bounds(list,true)
  if not x then return 0,48-UIParent:GetHeight()/2,232,38 end
  return x,y,math.max(96,math.min(w,320)),math.max(h,28)
 end
 if x or not(group.actionSlots and list and #list>0)then return x,y,w,h end
 if group.stockPage then
  local parent=_G[group.mover]
  if not(parent and parent:IsShown() and pages and pages.NativeBarEnabled(group.stockPage))then return end
 end
 if group.id=='main' then
  local parent=list[1][1]:GetParent()
  local bonus=BonusActionButton1 and BonusActionButton1:GetParent()
  if parent and not parent:IsVisible()and not(bonus and bonus:IsVisible())then return end
 end
 return bounds(list,true)
end
local function closestButton(group,x,y)
 local closest,bx,by,distance
 for _,entry in ipairs(available(group)or {})do
  local button=entry[1]
  if button:IsVisible()and button:GetAlpha()>0 then
   local cx,cy=offset(button)
   if cx then
    local d=(cx-x)^2+(cy-y)^2
    if not distance or d<distance then closest,bx,by,distance=button,cx,cy,d end
   end
  end
 end
 return closest,bx,by
end
local refreshMovers
local function enableCustom(group,x,y,vertical)
 local key='actionLayout.'..group.id..'.'
 local settings=groupSettings(group)
 C.Set('interface',key..'custom',true)
 if x and not settings.position then C.Set('interface',key..'position',{x=x,y=y})end
 if vertical and not group.single and not settings.direction then C.Set('interface',key..'direction',3)end
end
function I.EnableActionBarForEdit(key)
 local id,option=key:match('^actionLayout%.([^.]+)%.([^.]+)$')
 if key=='actionLayout.paging.enabled'then id='main'end
 local group=id and selected()
 if not group or group.id~=id or option=='custom' or groupSettings(group).custom or not enabled()then return end
 local x,y,w,h=layoutBounds(group,available(group))
 enableCustom(group,x,y,w and h>w)
end
local function prepare(group,frame)
 if not available(group)then return end
 if not groupSettings(group).custom then
  local x,y=offset(frame)
  if not x then return end
  enableCustom(group,x,y,frame:GetHeight()>frame:GetWidth())
  applyGroup(group,true)
 end
 local state=states[group.id]
 return state and state.host:IsShown() and state.host
end
local function selectBar(group,anchor,open)
 if selected()~=group then C.Set('interface','actionLayout.selected',group.index)end
 if open and I.OpenActionBarEditor then I.OpenActionBarEditor(anchor)
 elseif I.RefreshActionBarEditor then I.RefreshActionBarEditor()end
end
local function buildMover(group)
 local frame=CreateFrame('Button',nil,UIParent);frame:SetFrameStrata('DIALOG');frame:EnableMouse(true)
 frame:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
 frame:SetBackdropColor(.10,.18,.25,.23)
 if E.PaintMover then E.PaintMover(frame,nil,'actionbars')else frame:SetBackdropBorderColor(.5,.8,1,.92)end
 frame.text=frame:CreateFontString(nil,'OVERLAY');C.Font(frame.text,10,'OUTLINE')
 frame.text:SetPoint('BOTTOM',frame,'TOP',0,1);frame.text:SetText(group.label)
 frame:RegisterForDrag('LeftButton');frame:RegisterForClicks('LeftButtonUp','RightButtonUp')
 frame:EnableMouseWheel(true)
 function frame:nudge(dx,dy)
  if InCombatLockdown()or moving or self.drag or not self:IsShown()or not enabled()or (dx==0 and dy==0)then return end
  local x,y=offset(self)
  if not x or not prepare(group,self)then return end
  local uiScale=UIParent:GetEffectiveScale()
  C.Set('interface','actionLayout.'..group.id..'.position',{x=x+dx/uiScale,y=y+dy/uiScale})
  applyGroup(group,true);refreshMovers();selectBar(group)
 end
 frame:SetScript('OnMouseDown',function(self,button)
  if button=='LeftButton'then self.grabX,self.grabY=cursorOffset()end
 end)
 frame:SetScript('OnDragStart',function(self)
  if InCombatLockdown()or moving or self.drag then return end
  if E.SelectLayoutMover then E.SelectLayoutMover(self)end
  local cx,cy=self.grabX,self.grabY
  self.grabX,self.grabY=nil,nil
  if not cx then cx,cy=cursorOffset()end
  if not cx then return end
  local button,bx,by
  if not groupSettings(group).custom then button,bx,by=closestButton(group,cx,cy)end
  local host=prepare(group,self)
  if not host then return end
  local x,y=offset(host)
  if not x then return end
  if button then
   local movedX,movedY=offset(button)
   if movedX then x,y=x+bx-movedX,y+by-movedY end
  end
  moving={group=group,host=host,frame=self,x=x-cx,y=y-cy}
  self.drag=true
  self:ClearAllPoints();self:SetAllPoints(host)
  self:SetScript('OnUpdate',dragTick);dragTick()
  selectBar(group)
 end)
 frame:SetScript('OnDragStop',function()stopDrag();refreshMovers()end)
 frame:SetScript('OnClick',function(self,button)
  if moving or InCombatLockdown()then return end
  if E.SelectLayoutMover then E.SelectLayoutMover(self)end
  if button=='LeftButton'then self.grabX,self.grabY=nil,nil;selectBar(group,self,true);return end
  if button~='RightButton'or not prepare(group,self)then return end
  C.Set('interface','actionLayout.'..group.id..'.hidden',not groupSettings(group).hidden)
  applyGroup(group,true);refreshMovers()
  selectBar(group)
 end)
 frame:SetScript('OnMouseWheel',function(self,delta)
  if delta==0 or moving or InCombatLockdown()then return end
  local current=groupSettings(group).scale or 100
  local nextScale=math.max(45,math.min(160,current+(delta>0 and 5 or -5)))
  if nextScale==current or not prepare(group,self)then return end
  C.Set('interface','actionLayout.'..group.id..'.scale',nextScale)
  applyGroup(group,true);refreshMovers()
  selectBar(group)
 end)
 if not group.single then
  local grip=CreateFrame('Button',nil,frame);frame.gridGrip=grip
  grip:SetSize(12,12);grip:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT')
  local art=grip:CreateTexture(nil,'OVERLAY');art:SetAllPoints(grip)
  art:SetTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
  grip:RegisterForDrag('LeftButton')
  local function stopResize(self)
   if not self:GetScript('OnUpdate')then return end
   frame.drag=nil;self:SetScript('OnUpdate',nil)
  end
  grip:SetScript('OnDragStart',function(self)
   if InCombatLockdown()or moving or frame.drag or not prepare(group,frame)then return end
   if E.SelectLayoutMover then E.SelectLayoutMover(frame)end
   local s=groupSettings(group)
   local maximum=math.min(s.count or group.count or #group.names,group.count or #group.names)
   local vertical=(s.direction or 1)>=3
   local across=math.max(1,math.min(maximum,s.columns or maximum))
   local x,y=cursorOffset()
   local pitch=(vertical and frame:GetHeight()or frame:GetWidth())/across
   if not x or pitch<=0 then return end
   frame.drag=true
   self:SetScript('OnUpdate',function()
    if InCombatLockdown()or not frame:IsShown()then stopResize(self);return end
    local cx,cy=cursorOffset()
    if not cx then return end
    local distance=vertical and y-cy or cx-x
    local value=math.max(1,math.min(maximum,across+math.floor(distance/pitch+.5)))
    local now=groupSettings(group)
    if value~=(now.columns or maximum)then
     C.Set('interface','actionLayout.'..group.id..'.columns',value)
     applyGroup(group,true);refreshMovers();selectBar(group)
    end
   end)
   selectBar(group)
  end)
  grip:SetScript('OnDragStop',stopResize)
  grip:SetScript('OnHide',stopResize)
  grip:SetScript('OnClick',function()
   if InCombatLockdown()then return end
   if E.SelectLayoutMover then E.SelectLayoutMover(frame)end
   selectBar(group,frame,true)
  end)
 end
 if E.TrackLayoutMover then E.TrackLayoutMover(frame,frame.text,'actionbars')end
 frame:Hide();movers[group.id]=frame
 return frame
end
refreshMovers=function()
 local editing=enabled()and not InCombatLockdown()
 local showArtHidden=false
 for _,group in ipairs(groups)do
  local frame=movers[group.id]
  local selectedBar=unlockSelected==group.id
  local list=editing and (unlockAll or selectedBar)and available(group)
  local x,y,w,h
  local state=states[group.id]
  if list and state and state.host:IsShown()then
   x,y=offset(state.host);w,h=state.host:GetWidth(),state.host:GetHeight()
  elseif list then x,y,w,h=layoutBounds(group,list)end
  if x then
   frame=frame or buildMover(group)
   if not moving or moving.group~=group then setCenter(frame,x,y);setSize(frame,w,h)end
   if frame.gridGrip then
    if group.id=='bags'and oneBagEnabled()then frame.gridGrip:Hide()else frame.gridGrip:Show()end
   end
   local hidden=groupSettings(group).hidden==true
   frame.text:SetText(group.label..(hidden and ' (hidden)'or ''))
   if frame.layoutHidden~=hidden then
    frame.layoutHidden=hidden
    if E.PaintMover then E.PaintMover(frame,frame.text,'actionbars',hidden)end
   end
   if not frame:IsShown()then frame:Show()end
   showArtHidden=true
  elseif frame and frame:IsShown()then frame:Hide()end
 end
 stockArt(enabled()and (get('hideArt',false)or showArtHidden))
 if pages then
  local main=states.main and states.main.host
  local settings=groupSettings(groups[1])
  local custom=main and main:IsShown()
  local pager=pages.ApplyPager(enabled() and not(custom and settings.hidden),custom and main,(settings.direction or 1)>=3,
   custom and (settings.scale or 100)/100 or 1)
  if pager then fade(pager,'main',custom and (settings.opacity or 100)/100 or 1)end
 end
 if presentation then presentation.Refresh(false)end
 if I.RefreshXPAnchor then I.RefreshXPAnchor()end
 if E.QueueLayoutMoverOrder then E.QueueLayoutMoverOrder()end
end
local function refresh()
 if InCombatLockdown()then
  local menu=states.menu
  if menu and menu.tray and UnitHasVehicleUI and UnitHasVehicleUI('player')then menu.tray:Deactivate()end
  refreshMovers();return
 end
 local active=enabled()
 local hidePaging=active and (get('hideArt',false) or pages and pages.WantsPager())
 if not active then unlockAll,unlockSelected=false,nil end
 local group=selected()
 if unlockSelected and (not group or unlockSelected~=group.id)then unlockSelected=nil end
 if not hidePaging then stockPaging(false)end
 if pages then pages.ApplyNativeBars(active);pages.ApplyPages(active)end
 local main=groupSettings(groups[1])
 local prowlChanged=pages and pages.ApplyProwlPage(active and main.custom and main.prowlPage and available(groups[1])~=nil)
 for _,group in ipairs(groups)do if not moving or moving.group~=group then applyGroup(group,active)end end
 if active and not moving then repairTouchingRows()end
 if pages then
  for _,group in ipairs(groups)do if group.actionSlots then pages.ApplyButtonLooks(active,group.id,nativeWidgets(group),group.page~=nil)end end
 end
 if hidePaging then stockPaging(true)end
 if prowlChanged and I.RefreshActionKeyRouting then I.RefreshActionKeyRouting()end
 refreshMovers()
 if I.RefreshActionBarEditor then I.RefreshActionBarEditor()end
end
apply=function()
 if not enabled()and not driver then return end
 if enabled()and get('gap')==nil then
  local legacyGap=get('main.gap')
  if legacyGap~=nil then C.Set('interface','actionLayout.gap',legacyGap)end
 end
 if not driver then
  driver=CreateFrame('Frame')
  driver:SetScript('OnEvent',function(_,event,unit)
   if (event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE')and unit and unit~='player'then return end
   if event=='CURSOR_UPDATE'then if pages then pages.RefreshButtonLooks()end;return end
   if event=='PLAYER_REGEN_DISABLED' then
    stopDrag();unlockAll,unlockSelected=false,nil;refreshMovers()
    if I.CloseActionBarEditor then I.CloseActionBarEditor()end
    return
   end
   if event=='PLAYER_REGEN_ENABLED'then apply()else refresh()end
  end)
 end
 refresh()
 if enabled()then for _,event in ipairs(events)do driver:RegisterEvent(event)end
 elseif InCombatLockdown()then driver:RegisterEvent('PLAYER_REGEN_ENABLED')
 else for _,event in ipairs(events)do driver:UnregisterEvent(event)end end
end
function I.ToggleActionMover()
 if InCombatLockdown()or not enabled()then return end
 local group=selected()
 if not group then return end
 stopDrag()
 if unlockSelected==group.id then unlockSelected=nil else unlockSelected=group.id end
 unlockAll=false
 refresh()
end
function I.OnUnifiedBagModeChanged()if enabled()or states.bags then apply()end end
function I.SetAllActionMovers(value)
 if InCombatLockdown()or not enabled()then return end
 stopDrag()
 unlockAll,unlockSelected=not not value,nil
 refresh()
 return unlockAll
end
function I.ToggleAllActionMovers()return I.SetAllActionMovers(not unlockAll)end
function I.ArrangeActionBars()
 if unlockAll or not E.Setup then return I.ToggleAllActionMovers()end
 local ok,message=E.Setup.StartArrangement('actionbars')
 if not ok and message then E.Print(message)end
 return ok
end
local function addableBar(page)
 local detach=page==2 or get('detached.'..page,false)
 local independent=page==4 and not pages.NativeBarEnabled(3)
 local group=(detach or independent)and detachedGroups[page]or fixedGroups[page]
 if group and (not pages.PageEnabled(page)or groupSettings(group).hidden or independent and not detach)then
  return group
 end
end
function I.ActionBarAddChoices()
 if not(pages and unlockAll and enabled())or InCombatLockdown()or UnitHasVehicleUI and UnitHasVehicleUI('player')then return end
 local choices={}
 for page=2,6 do
  if addableBar(page)then choices[#choices+1]={value=page,label=pageLabels[page]}end
 end
 return choices
end
function I.AddActionBar(page)
 if not(pages and unlockAll and enabled())or InCombatLockdown()or UnitHasVehicleUI and UnitHasVehicleUI('player')then return end
 local group=addableBar(page)
 if not group then return end
 if group.page and page~=2 then C.Set('interface','actionLayout.detached.'..page,true)end
 C.Set('interface','actionLayout.pageEnabled.'..page,true)
 if groupSettings(group).hidden then C.Set('interface','actionLayout.'..group.id..'.hidden',false)end
 refresh()
 local frame=movers[group.id]
 if frame and frame:IsShown()then
  if E.SelectLayoutMover then E.SelectLayoutMover(frame)end
  selectBar(group)
 end
end
function I.LockActionMovers()
 if InCombatLockdown() or not(unlockAll or unlockSelected)then return end
 stopDrag();unlockAll,unlockSelected=false,nil;refresh()
end
function I.ResetActionBarLayout()
 local group=selected()
 if not group then return end
 C.Set('interface','actionLayout.'..group.id,{})
 apply()
end
I.RegisterSurfaceApply('actionBars',apply)
if pages and MultiActionBar_Update then
 hooksecurefunc('MultiActionBar_Update',function()if enabled() and not InCombatLockdown() and not pages.UpdatingNativeBars()then refresh()end end)
end
local login=CreateFrame('Frame');login:RegisterEvent('PLAYER_LOGIN')
login:SetScript('OnEvent',function(self)self:UnregisterEvent('PLAYER_LOGIN');apply()end)
local fields={
 {key='actionLayout.enabled',label='Customize action bars',type='toggle',default=false},
 {key='actionLayout.snap',label='Snap moved bars',type='toggle',default=true,
  tooltip='Snap to nearby bar edges or the eight-unit grid when you finish dragging. Stacked action bars keep a small vertical gap.'},
 {key='actionLayout.hideArt',label='Hide native main-bar artwork',type='toggle',default=false,
  tooltip='Hide the original main-bar backdrop, gryphons, and page arrows and number. Paging keybindings still work.'},
 {key='actionLayout.hideStacks',label='Hide action stack counts',type='toggle',default=false,
  tooltip='Hide the quantity printed on consumable and stackable item buttons.'},
 {key='actionLayout.showEmpty',label='Always show empty slots',type='toggle',default=false,
  tooltip='Keep empty action slots visible between drags. Each bar can override this setting in its floating editor.'},
}
for i=2,#fields do fields[i].visible=function()return get('enabled',false)end end
if I.StartQuickBind then
 fields[#fields+1]={type='action',label='Bind Mode',method='StartQuickBind',
  tooltip='Hover a bar slot or a slot in the hidden-action list. Press a key, mouse button or wheel direction to bind it.'}
end
local function hasCustomSelection()
 local group=selected()
 return enabled()and group and groupSettings(group).custom
end
local function canUnlock()return not unlockAll and enabled()and selected()end
local function moverTooltip(group)
 return 'Drag to move '..group..'. Hold Shift on drop to bypass snapping. Click for settings, scroll to resize, or right-click to hide or show supported bars.'
end
fields[#fields+1]={type='action',label='Arrange action bars',method='ArrangeActionBars',toolbar=true,width=146,
 caption=function()return unlockAll and'Lock action bars'or'Arrange action bars'end,
 visible=enabled,tooltip=moverTooltip('any visible bar')}
if pages then
 fields[#fields+1]={label='Action pages',type='separator',visible=enabled}
 for page=2,6 do
  local number=page
  fields[#fields+1]={key='actionLayout.pageEnabled.'..page,label='Enable '..pageLabels[page],type='toggle',default=false,
   visible=enabled,getDefault=function()return pages.PageEnabled(number)end,
   tooltip=page==4 and'Enable Right bar 2. The native version requires Right bar 1. Detach it for independent placement.'or
    'Show this page as a fixed action bar. Page 2 appears as a separate bar when enabled.'}
  if page==2 then
   fields[#fields+1]={label='Page 2 uses a separate bar',type='caption',visible=enabled}
  else
   fields[#fields+1]={key='actionLayout.detached.'..page,label='Detach '..pageLabels[page],type='toggle',default=false,visible=enabled,
    beforeChange=function()pages.RememberPageEnabled(number)end,
    tooltip='Use a standalone bar in place of the Blizzard bar for these slots. The Enable switch controls whether it is shown.'}
  end
 end
 fields[#fields+1]={type='readout',label='MoveAnything ownership',readoutHeight=24,
  visible=function()
   if not enabled()then return false end
   for _,g in ipairs(groups)do if g.actionSlots and moveOwner(g,nativeWidgets(g))then return true end end
  end,
  readout=function()
   local names={}
   for _,g in ipairs(groups)do if g.actionSlots and moveOwner(g,nativeWidgets(g))then names[#names+1]=g.label end end
   return table.concat(names,', ')
  end}
end
local selectedFields={}
I.ActionBarEditorFields=selectedFields
selectedFields[#selectedFields+1]={key='actionLayout.gap',label='Shared button spacing',type='range',min=0,max=18,step=1,default=3,
 visible=function()
  local group=selected()
  return enabled()and group and not group.single and group.id~='menu'and group.id~='bags'
 end,
 tooltip='Sets the space between buttons on all custom action bars. Utility and bag buttons can set their own spacing.'}
selectedFields[#selectedFields+1]={type='action',label='Arrange this bar',method='ToggleActionMover',width=134,
 caption=function()return unlockSelected and'Lock this bar'or'Arrange this bar'end,
 visible=function()return canUnlock()and(not unlockSelected or unlockSelected==selected().id)end,tooltip=moverTooltip('the selected bar')}
selectedFields[#selectedFields+1]={type='action',label='Reset selected bar layout',method='ResetActionBarLayout',
 visible=hasCustomSelection}
for index,group in ipairs(groups)do
 group.index=index
 local prefix='actionLayout.'..group.id..'.'
 local function chosen()return get('enabled',false)and selected()==group end
 local function multipleButtons()return chosen()and (group.id~='bags' or not oneBagEnabled())end
 local editable=chosen
 selectedFields[#selectedFields+1]={key=prefix..'custom',label='Use custom layout',type='toggle',default=false,visible=chosen}
 selectedFields[#selectedFields+1]={key=prefix..'scale',label='Scale (%)',type='range',min=45,max=160,step=5,default=100,visible=editable}
 selectedFields[#selectedFields+1]={key=prefix..'opacity',label='Opacity (%)',type='range',min=20,max=100,step=5,default=100,visible=editable}
 selectedFields[#selectedFields+1]={key=prefix..'backdrop',label='Backdrop',type='toggle',default=false,visible=editable}
 if group.actionSlots then
  selectedFields[#selectedFields+1]={key=prefix..'emptySlots',label='Empty slots',type='select',default=1,
   options={'Inherit','Always show','Show while dragging'},visible=chosen,
   override={key='actionLayout.showEmpty',label='Shared empty slots',default=false,
    options={[true]='Always show',[false]='Show while dragging'}}}
 end
 if group.id=='main' and pages then
  selectedFields[#selectedFields+1]={key=prefix..'prowlPage',label='Separate Prowl page',type='toggle',default=false,
   visible=function()return chosen()and pages.CanUseProwlPage()end,
   tooltip='On the main page, use a separate set of Cat Form actions while prowling. Enter Prowl to set up the slots. The same action-bar keys work on both pages.'}
  selectedFields[#selectedFields+1]={key='actionLayout.showPager',label='Show page arrows and number',type='toggle',default=false,visible=chosen,
   tooltip='Attach compact arrows and the current page number to the main bar. Click the arrows or scroll over the control to switch pages.'}
  selectedFields[#selectedFields+1]={key='actionLayout.paging.enabled',label='Customize Next / Previous Action Bar',type='toggle',default=false,visible=chosen,
   tooltip='Use the selected pages for the arrows and your existing Next and Previous Action Bar bindings. Fixed bars stay out of the rotation.'}
  for page=2,6 do
   selectedFields[#selectedFields+1]={key='actionLayout.paging.pages.'..page,label='Cycle through page '..page,type='toggle',default=true,
    visible=function()return chosen()and get('paging.enabled',false)end,
    tooltip='Include this page when its slots are available. Page 1 is always included.'}
  end
 end
 if group.id=='menu' or group.id=='bags' then
  selectedFields[#selectedFields+1]={key=prefix..'gap',label='Button spacing',type='range',min=0,max=18,step=1,default=3,
   inherit='actionLayout.gap',inheritLabel='Shared button spacing',visible=multipleButtons,
   tooltip='Set the spacing for these buttons. Reset the layout to use the shared spacing again.'}
 end
 if group.id=='menu'then
  selectedFields[#selectedFields+1]={key=prefix..'compact',label='Collapse into a hover tray',type='toggle',default=false,visible=editable,
   tooltip='Hover the utility button to reveal the native icons. Click to pin the tray, or use Escape to close it.'}
 end
 if not group.essential then
  selectedFields[#selectedFields+1]={key=prefix..'hidden',label='Hide bar visually',type='toggle',default=false,visible=editable,
   tooltip='Hides the selected bar and its mouse targets. Existing key bindings remain usable.'}
 end
 if not group.single then
  local max=group.count or #group.names
  selectedFields[#selectedFields+1]={key=prefix..'direction',label='Growth direction',type='select',options={'Right','Left','Down','Up'},default=1,visible=multipleButtons}
  selectedFields[#selectedFields+1]={key=prefix..'columns',label='Buttons per line',type='range',min=1,max=max,step=1,default=max,visible=multipleButtons}
  if not group.essential then selectedFields[#selectedFields+1]={key=prefix..'count',label='Visible buttons',type='range',min=1,max=max,step=1,default=max,visible=multipleButtons}end
 end
end
for _,group in ipairs(groups)do
 local id=group.id
 local function chosen()return enabled() and selected()==group end
 local function canFade()return chosen() and not C.Get('interface','actionBarCombatOnly.'..id,false)end
 local function fading()return canFade() and C.Get('interface','actionBarFade.'..id,false)end
 selectedFields[#selectedFields+1]={label='Visibility',type='separator',visible=chosen}
 selectedFields[#selectedFields+1]={key='actionBarCombatOnly.'..id,label='Show only in combat',type='toggle',default=false,visible=chosen,
  tooltip='Fade this bar out completely outside combat. It stays visible while unlocked so you can edit it.'}
 selectedFields[#selectedFields+1]={key='actionBarFade.'..id,label='Fade outside combat',type='toggle',default=false,visible=canFade,
  tooltip='Dim this bar outside combat using its own fade opacity.'}
 selectedFields[#selectedFields+1]={key='actionBarFadeOpacity.'..id,label='Fade opacity (%)',type='range',min=10,max=100,step=5,default=35,
  inherit='actionBarsFadeOpacity',inheritLabel='Shared fade opacity',visible=fading,
  tooltip='Set the out-of-combat opacity relative to the normal bar opacity.'}
 selectedFields[#selectedFields+1]={key='actionBarFadeHover.'..id,label='Reveal on hover',type='toggle',default=true,visible=fading,
  tooltip='Restore this bar to its normal opacity while the pointer is over its buttons.'}
end
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='action_layout',title='Action bar layout',fields=fields}
end

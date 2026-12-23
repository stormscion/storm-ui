-- Reserve screen space through known layout roots and keep the owners' anchors.
do
local E=EpochModsStormscion
local B=E.StormBar
local roots={
 'PlayerFrame','TargetFrame','FocusFrame','PartyMemberFrame1','PartyMemberFrame2','PartyMemberFrame3','PartyMemberFrame4',
 'StormUIGroupParty','StormUIGroupRaid','StormUIGroupSolo','StormUIGroupTanks',
 'EpochModsPlayerAurasBuffs','EpochModsPlayerAurasDebuffs','BuffFrame',
 'MinimapCluster','Minimap','WatchFrame','QuestTimerFrame','ChatFrame1',
 'MainMenuBar','PetActionBarFrame','ShapeshiftBarFrame','PossessBarFrame','VehicleMenuBar',
 'MultiBarBottomLeft','MultiBarBottomRight','MultiBarRight','MultiBarLeft',
 'StormUIUnifiedBags','StormUIUnifiedBank','BankFrame',
}
-- The action layout creates unnamed hosts. Identify them from their actual
-- button anchors and the backdrop installed by makeState.
local actionRoots={
 {'main','ActionButton1','MainMenuBar'}, {'bottomLeft','MultiBarBottomLeftButton1','MultiBarBottomLeft'},
 {'bottomRight','MultiBarBottomRightButton1','MultiBarBottomRight'},
 {'right','MultiBarRightButton1','MultiBarRight'}, {'right2','MultiBarLeftButton1','MultiBarLeft'},
 {'pet','PetActionButton1','PetActionBarFrame'}, {'stance','ShapeshiftButton1','ShapeshiftBarFrame'},
 {'possess','PossessButton1','PossessBarFrame'}, {'vehicle','VehicleMenuBar','VehicleMenuBar'},
 {'menu','CharacterMicroButton','StormUIUtilityTray'}, {'bags','MainMenuBarBackpackButton','MABagButtonsMover'},
}
for page=2,6 do
 actionRoots[#actionRoots+1]={'page'..page,'StormUIActionPage'..page..'Button1','StormUIActionPage'..page}
end
local bagName='StormUIBackpackAnchor'
local meterName='StormUICombatMeter'
local window={BankFrame=true,StormUIUnifiedBags=true,StormUIUnifiedBank=true}
local legacyMover={MainMenuBar='MAMainActionBar',StormUIUtilityTray='MAMicroButtonsMover'}
local edges={'TOP','BOTTOM','LEFT','RIGHT'}
local names,seenNames={},{}
local function addName(name)
 if not seenNames[name]then names[#names+1]=name;seenNames[name]=true end
end
for _,name in ipairs(roots)do addName(name)end
for _,entry in ipairs(actionRoots)do addName(entry[3])end
addName(bagName);addName(meterName)
B.EdgeNames=names

local positions,shortcuts={},{}
local observed=setmetatable({},{__mode='k'})
local visibilityHooks=setmetatable({},{__mode='k'})
local breathingRoom,zoneReadable,bagLauncher,menuLauncher
local mutating,queued,bagDrag,needsRegen
local driver=CreateFrame('Frame')
local function flag(value)return value==true or value==1 end
local function combat()return InCombatLockdown and flag(InCombatLockdown())end
local function protected(frame)return frame and frame.IsProtected and flag(frame:IsProtected())end
local function legacyOwns(name)
 local native=E.NativeLayout
 if not (native and native.LegacyOwns)then return end
 local alias=legacyMover[name]
 return native.LegacyOwns(name)or alias and native.LegacyOwns(alias)
end
local function editing()
 local setup=E.Setup
 return B.Editing and B.Editing() or setup and setup.layoutEditing
end
local function visible(frame)
 return frame and frame.IsVisible and flag(frame:IsVisible())
end
local function anchorFrame(frame,relative)
 if type(relative)=='string'then return _G[relative]end
 return relative or frame:GetParent()
end
local function points(frame)
 local result={}
 for i=1,frame:GetNumPoints()do result[i]={frame:GetPoint(i)}end
 return result
end
local function offsetPoint(frame,point,x,y)
 frame:SetPoint(point[1],point[2],point[3],(point[4]or 0)+x,(point[5]or 0)+y)
end
local function samePoint(current,base,x,y)
 return current[1]==base[1] and current[2]==base[2] and current[3]==base[3]
  and math.abs((current[4]or 0)-(base[4]or 0)-x)<.001
  and math.abs((current[5]or 0)-(base[5]or 0)-y)<.001
end
local function restorePosition(frame,state)
 -- Owners can republish one point at a time. Release only our surviving offsets.
 for i=1,frame:GetNumPoints()do
  local current={frame:GetPoint(i)}
  local base=state.base[current[1]]
  if base and samePoint(current,base,state.x,state.y)then frame:SetPoint(unpack(base,1,5))end
 end
end
function B.ReleaseEdgePositions()
 if combat()or mutating then return end
 mutating=true
 for frame,state in pairs(positions)do
  restorePosition(frame,state)
  positions[frame]=nil
 end
 mutating=nil
end
local function translate(frame,name,x,y)
 if math.abs(x)<.001 and math.abs(y)<.001 then return end
 local anchors=points(frame)
 if #anchors==0 then return end
 local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local state={base={},x=x/scale,y=y/scale,name=name}
 positions[frame]=state
 for _,point in ipairs(anchors)do
  state.base[point[1]]=point
  offsetPoint(frame,point,state.x,state.y)
 end
end
local function fitAxis(low,high,usableLow,usableHigh,reserveLow,reserveHigh,keepHigh)
 if (not reserveLow or low>=usableLow)and (not reserveHigh or high<=usableHigh)then return 0 end
 if high-low>usableHigh-usableLow then
  -- Inventory windows have their close controls in the upper-right corner.
  if keepHigh then
   local safeHigh=usableLow+math.min(32,usableHigh-usableLow)
   return math.min(usableHigh-high,math.max(safeHigh-high,0))
  end
  return 0
 end
 return math.max(usableLow-low,math.min(0,usableHigh-high))
end
local function usableRect(insets)
 local l,r,b,t=E.FrameRectInUI(UIParent)
 if not l then return end
 l,r,b,t=l+insets.LEFT,r-insets.RIGHT,b+insets.BOTTOM,t-insets.TOP
 if l<r and b<t then return {l,r,b,t}end
end
local function correction(rect,l,r,b,t,keepHigh)
 if not l then return 0,0 end
 return fitAxis(l,r,rect[1],rect[2],breathingRoom.LEFT>0,breathingRoom.RIGHT>0,keepHigh),
  fitAxis(b,t,rect[3],rect[4],breathingRoom.BOTTOM>0,breathingRoom.TOP>0,keepHigh)
end
function B.MovedFrames()
 local labels={}
 for _,state in pairs(positions)do
  labels[#labels+1]=state.name
 end
 table.sort(labels)
 return labels
end
local function observe(frame,dimensions)
 if not frame or observed[frame]then return end
 observed[frame]=true
 if hooksecurefunc and frame.SetPoint then
  hooksecurefunc(frame,'SetPoint',function()B.QueueEdges()end)
  hooksecurefunc(frame,'ClearAllPoints',function()B.QueueEdges()end)
  if dimensions and frame.SetScale then hooksecurefunc(frame,'SetScale',function()B.QueueEdges()end)end
 end
 if frame.HookScript then
  frame:HookScript('OnShow',function()B.QueueEdges()end)
  frame:HookScript('OnHide',function()B.QueueEdges()end)
  if dimensions then frame:HookScript('OnSizeChanged',function()B.QueueEdges()end)end
 end
end
local function watchBagDrag(frame)
 if bagDrag or not hooksecurefunc or not frame or not frame.StartMoving or not frame.StopMovingOrSizing then return end
 bagDrag={frame=frame}
 hooksecurefunc(frame,'StartMoving',function(self)
  if self.movingBag then
   bagDrag.offset=positions[self]
   positions[self]=nil
  end
 end)
 hooksecurefunc(frame,'StopMovingOrSizing',function(self)
  local offset=bagDrag.offset
  bagDrag.offset=nil
  if self.movingBag and offset and (not combat()or not protected(self))then
   -- StartMoving has adopted screen anchors. Convert the drop back to the
   -- bag owner's coordinate space before its drag-stop handler saves it.
   mutating=true
   for _,point in ipairs(points(self))do offsetPoint(self,point,-offset.x,-offset.y)end
   mutating=nil
  end
  B.QueueEdges()
 end)
end
local function actionHost(button)
 if not button then return end
 local point,relative,edge=button:GetPoint(1)
 if point~='CENTER'or edge~='TOPLEFT'then return end
 local host=anchorFrame(button,relative)
 local tray=host and host==StormUIUtilityTray and host
 if tray then host=tray:GetParent()end
 if not host or host:GetName()or host:GetParent()~=UIParent or not host.GetBackdrop then return end
 local backdrop=host:GetBackdrop()
 if backdrop and backdrop.bgFile==[[Interface\Buttons\WHITE8X8]]
  and backdrop.edgeFile==[[Interface\Tooltips\UI-Tooltip-Border]] and backdrop.edgeSize==8 then return host,tray end
end
local function layoutRoots(rect,ignore)
 local candidates,ordered={},{}
 local function add(name,frame,allowHidden)
  if not frame then return end
  observe(frame,true)
  if candidates[frame]or ignore[name]or legacyOwns(name)or not (allowHidden or visible(frame))then return end
  candidates[frame]=name
  ordered[#ordered+1]=frame
 end
 local I=E.Interface
 local pages=I and I.ActionPages
 local map=I and I.Minimap
 local customMap=map and map.LayoutSettings and map.LayoutSettings()
 local mapMoving=map and map.IsMoving and map.IsMoving()
 local skip={}
 for _,entry in ipairs(actionRoots)do
  local id,buttonName,name=unpack(entry)
  local button=_G[buttonName]
  observe(button)
  local host=actionHost(button)
  if not host and pages and pages.pages and id:sub(1,4)=='page'then host=pages.pages[tonumber(id:sub(5))]end
  if I and I.IsActionBarEditing and I.IsActionBarEditing(id)then skip[name]=true
  elseif host then add(name,host)end
 end
 if pages and not skip.MainMenuBar then add('MainMenuBar',pages.prowlFrame)end
 for _,name in ipairs(roots)do
  if not skip[name] and (name~='MinimapCluster'or not customMap)
   and (name~='Minimap'or customMap and not mapMoving)
   and (name~='StormUIUnifiedBags'or not (StormUIUnifiedBags and StormUIUnifiedBags.movingBag))then
   add(name,_G[name],name=='Minimap' and map and map.IsHidden and map.IsHidden())
  end
 end
 watchBagDrag(StormUIUnifiedBags)
 add(meterName,E.CombatMeter and E.CombatMeter.view)
 local visited={}
 local function place(frame)
  if not frame or frame==UIParent or visited[frame] then return end
  visited[frame]=true
  if frame.GetNumPoints then
   for i=1,frame:GetNumPoints()do
    local _,relative=frame:GetPoint(i)
    place(anchorFrame(frame,relative))
   end
  end
  local name=candidates[frame]
  if name then
   local l,r,b,t=E.FrameRectInUI(frame)
   if name=='Minimap' and t and breathingRoom.TOP>0 then
    t=t+((MinimapBorderTop and MinimapBorderTop:IsShown())and 24 or 6)
   end
   translate(frame,name,correction(rect,l,r,b,t,window[name]))
  end
 end
 for _,frame in ipairs(ordered)do place(frame)end
end
local function layoutBags(rect,ignore)
 if ignore[bagName]or legacyOwns(bagName)then return end
 local columns,owners,bounds={},{},{}
 for _,name in ipairs(ContainerFrame1 and ContainerFrame1.bags or {})do
  local frame=_G[name]
  observe(frame,true)
  if visible(frame)and frame:GetNumPoints()==1 and not legacyOwns(name)then
   local point,relative,edge=frame:GetPoint(1)
   local anchor=anchorFrame(frame,relative)
   local group
   if point=='BOTTOMRIGHT'and edge=='BOTTOMRIGHT'and (anchor==UIParent or anchor==_G[bagName])then
    group=anchor
    columns[frame]=group
   elseif point=='BOTTOMRIGHT'and edge=='TOPRIGHT'then group=owners[anchor]end
   if group then
    owners[frame]=group
    local l,r,b,t=E.FrameRectInUI(frame)
    local current=bounds[group]
    if l then
     if current then
      current[1],current[2]=math.min(l,current[1]),math.max(r,current[2])
      current[3],current[4]=math.min(b,current[3]),math.max(t,current[4])
     else bounds[group]={l,r,b,t}end
    end
   end
  end
 end
 for frame,group in pairs(columns)do
  if bounds[group]then translate(frame,bagName,correction(rect,unpack(bounds[group])))end
 end
end

local function canHide(frame)
 if not frame or not frame.IsProtected or protected(frame)then return false end
 if frame.GetChildren then
  for _,child in ipairs({frame:GetChildren()})do
   if not canHide(child)then return false end
  end
 end
 return true
end
local function setShortcut(frame,hidden)
 local state=shortcuts[frame]
 if hidden and not state then
  if not hooksecurefunc or not canHide(frame)then return end
  state={shown=flag(frame:IsShown())}
  shortcuts[frame]=state
  if not visibilityHooks[frame]then
   visibilityHooks[frame]=true
   hooksecurefunc(frame,'Show',function(self)
    local current=shortcuts[self]
    if not current or current.applying or not canHide(self)then return end
    current.shown,current.applying=true,true
    self:Hide()
    current.applying=nil
   end)
   hooksecurefunc(frame,'Hide',function(self)
    local current=shortcuts[self]
    if current and not current.applying then current.shown=false end
   end)
  end
  state.applying=true
  frame:Hide()
  state.applying=nil
 elseif not hidden and state and (not combat()or canHide(frame))then
  shortcuts[frame]=nil
  if state.shown then frame:Show()end
 end
end
function B.HasBagBinding()
 if not GetBindingKey then return end
 local all,allAlt=GetBindingKey('OPENALLBAGS')
 local pack,packAlt=GetBindingKey('TOGGLEBACKPACK')
 return all and all~='' or allAlt and allAlt~='' or pack and pack~='' or packAlt and packAlt~=''
end
local pending={}
local function settings()return E.Settings and E.Settings('stormbar')or B.DB()end
-- Use the last rendered tiles, not the saved rows. Overflow, collapse and
-- hover visibility can all change without a settings edit.
function B.ReplacementState(key)
 local db=settings()
 local zone=key=='replaceZone'
 local bags=key=='hideBags'
 local saved=zone and db[key]~=false or db[key]==true
 local destination=zone and 'zone'or bags and 'bags'or 'menu'
 local reason,target
 if not db.enabled then
  reason,destination='Enable StormBar first.','customize'
 elseif zone then
  local map=E.Interface and E.Interface.Minimap
  if not zoneReadable then reason='Needs readable Zone text on a top or bottom bar.'
  elseif not (map and map.SetStormBarZoneReplacement and MinimapZoneText and MinimapBorderTop)
   or protected(MinimapZoneText)or protected(MinimapBorderTop)
   or protected(MinimapZoneText:GetParent())or protected(MinimapBorderTop:GetParent())then
   reason,destination='Minimap title unavailable or protected.',nil
  end
 else
  local launcher=bags and bagLauncher or not bags and menuLauncher
  local widget=B.widgets and B.widgets[destination]
  if widget and widget.available and not widget.available()then launcher=false end
  local name=bags and 'MainMenuBarBackpackButton'or 'MainMenuMicroButton'
  target=_G[name]
  if not bags then
   local host,tray=actionHost(target)
   if tray then target=host end
  end
  if not launcher and not (bags and B.HasBagBinding())then
   reason=bags and 'Bind a bag key or show Bags on a persistent bar.'or 'Needs a visible, usable Menu on a persistent bar.'
  elseif legacyOwns(bags and 'MABagButtonsMover'or 'MAMicroButtonsMover')or legacyOwns(name)then
   reason,destination='Another layout owns this control.',nil
  elseif not hooksecurefunc or not canHide(target)then
   reason,destination='Native control unavailable or protected.',nil
  elseif UnitHasVehicleUI and flag(UnitHasVehicleUI('player'))then
   reason,destination='Paused in a vehicle.',nil
  elseif editing()then
   reason,destination='Paused while arranging frames.',nil
  end
 end
 local eligible=not reason and breathingRoom~=nil
 if not reason and not eligible then reason='Waiting for StormBar layout.' end
 local queued=pending[key]~=nil and combat()
 local applied=saved
 if queued then applied=pending[key]end
 local paused=not zone and combat() and 'Applies after combat.'
 local effective=eligible and applied and not paused
 local status=queued and 'Applies after combat.'or reason or paused or nil
 return {saved=saved,eligible=eligible,effective=effective,queued=queued,target=target,
  reason=status,destination=reason and destination,
  status=status or (effective and 'On'or 'Off')}
end
local function notify()
 if B.RefreshReplacementControls then B.RefreshReplacementControls()end
end
local function applyReplacements(db)
 local bag,menu
 if db and db.hideBags then
  local state=B.ReplacementState('hideBags')
  if state.effective then bag=state.target end
 end
 if db and db.hideMenu then
  local state=B.ReplacementState('hideMenu')
  if state.effective then observe(MainMenuMicroButton);menu=state.target end
 end
 for frame in pairs(shortcuts)do if frame~=bag and frame~=menu then setShortcut(frame,false)end end
 if bag then setShortcut(bag,true)end
 if menu then setShortcut(menu,true)end
end
local function apply()
 if mutating then return end
 local db=breathingRoom and B.DB()
 db=db and db.enabled and db or nil
 mutating=true
 -- Arrange mode releases frame positions, but a visible location still
 -- replaces the native title. Keep the minimap launcher independent.
 local map=E.Interface and E.Interface.Minimap
 if map and map.SetStormBarZoneReplacement then map.SetStormBarZoneReplacement(db and B.ReplacementState('replaceZone').effective)end
 if editing()then db=nil end
 applyReplacements(db)
 mutating=nil
 notify()
 if combat()then needsRegen=true;return end
 needsRegen=nil
 B.ReleaseEdgePositions()
 if not db or not E.FrameRectInUI then return end
 if breathingRoom.TOP==0 and breathingRoom.BOTTOM==0 and breathingRoom.LEFT==0 and breathingRoom.RIGHT==0 then return end
 local rect=usableRect(breathingRoom)
 if not rect then return end
 mutating=true
 local ignore=db.ignore or {}
 layoutRoots(rect,ignore)
 layoutBags(rect,ignore)
 mutating=nil
end
local function flush()
 driver:SetScript('OnUpdate',nil)
 queued=nil
 apply()
end
function B.SetReplacement(key,value)
 local state=B.ReplacementState(key)
 if value and not state.eligible then notify();return false,state.reason end
 if value==state.saved then return true end
 settings()[key]=value
 if combat()then
  if pending[key]==nil then pending[key]=state.saved else pending[key]=nil end
  needsRegen=true
  notify()
 else flush()end
 return true
end
function B.QueueEdges()
 if not breathingRoom or queued or mutating then return end
 if combat()then needsRegen=true;return end
 queued=true
 driver:SetScript('OnUpdate',flush)
end
function B.RestoreEdges()
 breathingRoom,zoneReadable,bagLauncher,menuLauncher=nil,nil,nil,nil
 flush()
end
function B.ApplyEdges(insets,readable,bags,menu)
 if not B.DB().enabled then B.RestoreEdges();return end
 breathingRoom={}
 for _,edge in ipairs(edges)do
  local value=insets and insets[edge]
  breathingRoom[edge]=type(value)=='number'and value>=0 and value<math.huge and value or 0
 end
 zoneReadable,bagLauncher,menuLauncher=readable,bags,menu
 flush()
end
for _,event in ipairs({
 'PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED',
 'ADDON_LOADED','UNIT_ENTERED_VEHICLE','UNIT_EXITED_VEHICLE','BANKFRAME_OPENED','BANKFRAME_CLOSED',
 -- Item counts update the Bags widget. Bag resize/show/anchor hooks handle geometry.
 'BAG_OPEN','BAG_CLOSED','UPDATE_BINDINGS','ZONE_CHANGED','ZONE_CHANGED_INDOORS','ZONE_CHANGED_NEW_AREA',
})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_REGEN_ENABLED'then
  for key in pairs(pending)do pending[key]=nil end
  if needsRegen then
   if breathingRoom then B.QueueEdges()else apply()end
  elseif breathingRoom then
   mutating=true
   applyReplacements(not editing() and B.DB())
   mutating=nil
   notify()
  end
 elseif event=='PLAYER_REGEN_DISABLED'then
  -- Shortcut availability changes in combat, but opacity never changes geometry.
  if next(shortcuts)then
   mutating=true
   applyReplacements(nil)
   mutating=nil
  end
  notify()
 elseif event=='UPDATE_BINDINGS'or (event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE')and unit=='player'then
  if breathingRoom and not combat()then
   mutating=true
   applyReplacements(not editing() and B.DB())
   mutating=nil
  end
  notify()
  if event~='UPDATE_BINDINGS'then B.QueueEdges()end
 elseif (event~='UNIT_ENTERED_VEHICLE'and event~='UNIT_EXITED_VEHICLE')or unit=='player'then
  B.QueueEdges()
 end
end)
end

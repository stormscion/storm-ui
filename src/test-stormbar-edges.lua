-- Run from src with run-lua51.py.
local function eq(actual,expected)
 assert(actual==expected,tostring(actual)..' ~= '..tostring(expected))
end
local frames,locked,vehicle={},false,false
local F={}
F.__index=F
function CreateFrame(_,name,parent)
 local frame=setmetatable({name=name,parent=parent,anchors={},shown=true,scale=1,
  scripts={},events={},width=100,height=40,alpha=1,level=1,hit={0,0,0,0}},F)
 frames[#frames+1]=frame
 if name then _G[name]=frame end
 return frame
end
function F:GetName()return self.name end
function F:GetParent()return self.parent end
function F:SetParent(parent)self.parent=parent end
function F:GetChildren()
 local children={}
 for _,frame in ipairs(frames)do if frame.parent==self then children[#children+1]=frame end end
 return unpack(children)
end
function F:GetNumPoints()return #self.anchors end
function F:GetPoint(index)return unpack(self.anchors[index or 1]or{},1,5)end
function F:ClearAllPoints()assert(not locked);self.anchors={}end
function F:SetPoint(point,relative,edge,x,y)
 assert(not locked,'unexpected anchor write in combat')
 local anchor={point,relative,edge,x or 0,y or 0}
 for i,current in ipairs(self.anchors)do
  if current[1]==point then self.anchors[i]=anchor;return end
 end
 self.anchors[#self.anchors+1]=anchor
end
function F:SetSize(w,h)self.width,self.height=w,h end
function F:GetWidth()return self.width end
function F:GetHeight()return self.height end
function F:SetScale(scale)self.scale=scale end
function F:GetScale()return self.scale end
function F:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end
local function factors(point)
 return point:find('LEFT')and 0 or point:find('RIGHT')and 1 or .5,
  point:find('BOTTOM')and 0 or point:find('TOP')and 1 or .5
end
local function geometry(frame)
 if frame==UIParent then return 5,5+frame.width,10,10+frame.height end
 local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local width,height=frame.width*scale,frame.height*scale
 local function coordinate(anchor)
  local frameX,frameY=factors(anchor[1])
  local otherX,otherY=factors(anchor[3])
  local relative=type(anchor[2])=='string'and _G[anchor[2]]or anchor[2]or frame:GetParent()
  local l,r,b,t=geometry(relative)
  return l+(r-l)*otherX+anchor[4]*scale,b+(t-b)*otherY+anchor[5]*scale,frameX,frameY
 end
 local x,y,fx,fy=coordinate(assert(frame.anchors[1],frame.name))
 if frame.anchors[2]then
  local x2,y2,fx2,fy2=coordinate(frame.anchors[2])
  if fx2~=fx then width=(x2-x)/(fx2-fx)end
  if fy2~=fy then height=(y2-y)/(fy2-fy)end
 end
 local l,b=x-fx*width,y-fy*height
 return l,l+width,b,b+height
end
function F:GetCenter()
 local l,r,b,t=geometry(self)
 local scale=self:GetEffectiveScale()/UIParent:GetEffectiveScale()
 return (l+r)/2/scale,(b+t)/2/scale
end
function F:IsProtected()return self.protected end
function F:IsShown()return self.shown end
function F:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function F:Show()
 assert(not (locked and self.protected))
 local changed=not self.shown;self.shown=true
 if changed and self.scripts.OnShow then self.scripts.OnShow(self)end
end
function F:Hide()
 assert(not (locked and self.protected))
 local changed=self.shown;self.shown=false
 if changed and self.scripts.OnHide then self.scripts.OnHide(self)end
end
function F:StartMoving()
 local _,r,b=geometry(self)
 local _,pr,pb=geometry(UIParent)
 self:ClearAllPoints()
 self:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',r-pr,b-pb)
end
function F:StopMovingOrSizing()end
function F:GetScript(script)return self.scripts[script]end
function F:SetScript(script,value)self.scripts[script]=value end
function F:HookScript(script,hook)
 local base=self.scripts[script]
 self.scripts[script]=function(...)
  if base then base(...)end
  hook(...)
 end
end
function F:RegisterEvent(event)self.events[event]=true end
function F:UnregisterEvent(event)self.events[event]=nil end
function F:GetAlpha()return self.alpha end
function F:SetAlpha(alpha)self.alpha=alpha end
function F:GetFrameLevel()return self.level end
function F:SetFrameLevel(level)self.level=level end
function F:EnableMouse(mouse)self.mouse=mouse end
function F:IsMouseEnabled()return self.mouse end
function F:EnableMouseWheel(wheel)self.wheel=wheel end
function F:IsMouseWheelEnabled()return self.wheel end
function F:GetHitRectInsets()return unpack(self.hit)end
function F:SetHitRectInsets(...)self.hit={...}end
function F:SetMovable(value)self.movable=value end
function F:IsMovable()return self.movable end
function F:SetUserPlaced(value)self.userPlaced=value end
function F:IsUserPlaced()return self.userPlaced end
function F:SetClampedToScreen(value)self.clamped=value end
function F:IsClampedToScreen()return self.clamped end
function F:SetDontSavePosition(value)self.dontSave=value end
function F:GetDontSavePosition()return self.dontSave end
function F:RegisterForDrag()end
function F:GetBackdrop()return self.backdrop end
function F:CreateFontString()return CreateFrame('FontString',nil,self)end
function F:SetBackdrop()end
function F:SetBackdropColor()end
function hooksecurefunc(owner,key,hook)
 if type(owner)=='string'then owner,key,hook=_G,owner,key end
 local original=assert(owner[key],key)
 owner[key]=function(...)original(...);hook(...)end
end
function InCombatLockdown()return locked and 1 or nil end
function UnitHasVehicleUI()return vehicle and 1 or nil end
local function event(name,unit)
 for _,frame in ipairs(frames)do
  if frame.events[name]then frame.scripts.OnEvent(frame,name,unit)end
 end
end
local function drain()
 for _,frame in ipairs(frames)do
  if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame)end
 end
end
local function anchor(name,point,x,y,parent,relative,w,h,scale)
 parent=parent or UIParent
 local frame=CreateFrame('Frame',name,parent)
 frame:SetSize(w or 100,h or 40)
 frame:SetScale(scale or 1)
 frame:SetPoint(point,relative or parent,point,x,y)
 return frame
end
local function at(frame,x,y)
 local _,_,_,actualX,actualY=frame:GetPoint()
 eq(actualX,x);eq(actualY,y)
end

UIParent=CreateFrame('Frame','UIParent')
UIParent:SetSize(800,600);UIParent:SetScale(.8)
local db={enabled=true,replaceZone=true,hideBags=true,hideMenu=true,ignore={}}
local editing,custom=false,false
local unowned={}
local config={minimapLayout={enabled=false,scale=1,cluster=1,point='TOPRIGHT',relative='TOPRIGHT',x=-17,y=-45},
 minimapButtons={},minimapPing={}}
local B={DB=function()return db end,Editing=function()return editing end}
local I={RegisterSurfaceApply=function()end,IsActionBarEditing=function(id)return custom and id=='right'end}
local E={StormBar=B,Interface=I,FrameRectInUI=geometry,ModuleEnabled=function()return true end,
 NativeLayout={LegacyOwns=function(name)return unowned[name]end},
 CPA={IsClientFlag=function(value)return value==true or value==1 end,schemas={interface={sections={}}}},
 FeatureSettings={Register=function()end,CanOwnFeature=function()return true end,Group=function(_,key)return config[key]end},
}
EpochModsStormscion=E

local player=anchor('PlayerFrame','TOPLEFT',25,-5,nil,nil,100,40,2)
local pet=anchor('PetFrame','TOPLEFT',0,-40,player)
local focus=anchor('FocusFrame','TOPLEFT',0,-150,nil,nil,100,40)
local target=anchor('TargetFrame','TOPRIGHT',-60,-40)
local chat=anchor('ChatFrame1','BOTTOMLEFT',10,12)
local unknown=anchor('ThirdPartyPanel','TOPLEFT',0,0)
local mapGroup=anchor('MinimapCluster','TOPRIGHT',0,0,nil,nil,170,180)
local map=anchor('Minimap','TOPRIGHT',-8,-34,mapGroup)
local backdrop=anchor('MinimapBackdrop','TOPRIGHT',0,0,mapGroup,map)
local cap=anchor('MinimapBorderTop','TOPRIGHT',0,0,mapGroup)
local header=anchor('MinimapZoneTextButton','TOPRIGHT',0,0,mapGroup,cap)
local text=anchor('MinimapZoneText','TOPRIGHT',0,0,header)
local launcher=anchor('EpochModsStormscionMinimapButton','LEFT',0,0,header)
local badge=anchor('MiniMapInstanceDifficulty','LEFT',0,0,map)
anchor('MinimapZoomIn','LEFT',0,0,map)
anchor('MinimapZoomOut','LEFT',0,0,map)
anchor('MiniMapWorldMapButton','LEFT',0,0,map)
anchor('GameTimeFrame','LEFT',0,0,map)
local watch=anchor('WatchFrame','TOPRIGHT',0,-170,nil,mapGroup)
watch:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',0,40)

local nativeBar=anchor('MainMenuBar','BOTTOM',0,0,nil,nil,500,45)
local bagButton=anchor('MainMenuBarBackpackButton','RIGHT',0,0,nativeBar)
local bagSlot=anchor('CharacterBag0Slot','RIGHT',0,0,nativeBar)
local keyring=anchor('KeyRingButton','RIGHT',0,0,nativeBar)
local menuButton=anchor('MainMenuMicroButton','RIGHT',0,0,nativeBar)
local questButton=anchor('QuestLogMicroButton','RIGHT',0,0,nativeBar)
local actionHost=anchor(nil,'CENTER',380,-70,nil,nil,40,150)
actionHost.backdrop={bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=8}
local sideButton=anchor('MultiBarRightButton1','CENTER',0,0)
sideButton:SetPoint('CENTER',actionHost,'TOPLEFT',18,-18)
local detached=anchor(nil,'CENTER',0,-280)
local detachedButton=anchor('StormUIActionPage2Button1','LEFT',0,0,detached)
I.ActionPages={pages={[2]=detached}}
local meter=anchor(nil,'BOTTOMRIGHT',0,5)
E.CombatMeter={view=meter}
local bag1=anchor('ContainerFrame1','BOTTOMRIGHT',0,60)
local bag2=anchor('ContainerFrame2','BOTTOMRIGHT',0,0)
bag2:SetPoint('BOTTOMRIGHT',bag1,'TOPRIGHT',0,0)
local bag3=anchor('ContainerFrame3','BOTTOMRIGHT',-100,60)
bag1.bags={'ContainerFrame1','ContainerFrame2','ContainerFrame3'}
local bag=anchor('StormUIUnifiedBags','BOTTOMRIGHT',-5,50,nil,nil,160,180)
local bank=anchor('BankFrame','TOPRIGHT',0,0,nil,nil,900,680)

dofile('epoch-mods-minimap-controls.lua')
dofile('epoch-mods-stormbar-edges.lua')
local insets={TOP=26,BOTTOM=76,LEFT=26,RIGHT=26}
B.ApplyEdges(insets,true,true,true)
at(player,25,-13);at(pet,0,-40);at(focus,26,-150);at(target,-60,-40)
at(unknown,0,0);at(chat,26,76);at(mapGroup,-26,-26);at(map,-8,-34)
at(nativeBar,0,76);at(actionHost,354,-70)
at(detached,0,-204);at(detachedButton,0,0);at(meter,-26,76)
at(bag1,-26,76);at(bag2,0,0);at(bag3,-126,76);at(bag,-26,76);at(bank,-26,-26)
eq(select(3,watch:GetPoint(2)),'BOTTOMRIGHT')
assert(not cap:IsShown()and not text:IsShown()and launcher:IsVisible()and badge:IsVisible())
assert(not bagButton:IsShown()and not menuButton:IsShown())
assert(bagSlot:IsShown()and keyring:IsShown()and questButton:IsShown())
bagButton:Show();assert(not bagButton:IsShown())
-- A change in item count alone must not re-anchor the entire interface.
drain()
local checks=0
E.FrameRectInUI=function(...)checks=checks+1;return geometry(...)end
for i=1,100 do event('BAG_UPDATE');drain()end
assert(checks==0)
bag:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',-1,2)
drain();assert(checks>0)
bag:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',-5,50)
drain()
E.FrameRectInUI=geometry

-- Owners can republish anchors and toggle their own shortcut visibility.
player:SetPoint('TOPLEFT',UIParent,'TOPLEFT',22,-2)
bagButton:Hide()
drain();at(player,22,-13);at(chat,26,76)
B.ApplyEdges(insets,false,false,false)
assert(not bagButton:IsShown()and menuButton:IsShown()and cap:IsShown()and text:IsShown())
bagButton:Show()
local binding='OPENALLBAGS'
function GetBindingKey(action)if action==binding then return 'B' end end
event('UPDATE_BINDINGS');drain();assert(not bagButton:IsShown())
binding='TOGGLEBACKPACK'
event('UPDATE_BINDINGS');drain();assert(not bagButton:IsShown())
binding=nil
event('UPDATE_BINDINGS');drain();assert(bagButton:IsShown())
local missing=B.ReplacementState('hideBags')
assert(missing.saved and not missing.effective and not missing.eligible and missing.destination=='bags')
assert(B.SetReplacement('hideBags',false))
assert(not B.SetReplacement('hideBags',true)and not db.hideBags)
binding='TOGGLEBACKPACK';event('UPDATE_BINDINGS');drain()
assert(bagButton:IsShown()and B.ReplacementState('hideBags').eligible)
-- Several edits in lockdown coalesce into one native transition after regen.
local hides=0
bagButton:HookScript('OnHide',function()hides=hides+1 end)
locked=true;event('PLAYER_REGEN_DISABLED')
assert(B.SetReplacement('hideBags',true)and B.ReplacementState('hideBags').queued)
assert(B.SetReplacement('hideBags',false)and not B.ReplacementState('hideBags').queued)
assert(B.SetReplacement('hideBags',true)and not B.ReplacementState('hideBags').effective)
assert(hides==0 and bagButton:IsShown())
locked=false;event('PLAYER_REGEN_ENABLED');drain();drain()
assert(hides==1 and B.ReplacementState('hideBags').effective and not B.ReplacementState('hideBags').queued)
binding=nil;event('UPDATE_BINDINGS');drain()
assert(bagButton:IsShown())
B.RestoreEdges()
at(player,22,-2);at(chat,10,12);at(bag1,0,60);at(bag3,-100,60);at(actionHost,380,-70)
eq(select(4,watch:GetPoint(1)),0);eq(select(5,watch:GetPoint(2)),40)
drain();at(player,22,-2)

db.ignore.PlayerFrame=true;unowned.ChatFrame1=true;custom=true
B.ApplyEdges(insets,true,true,true)
at(player,22,-2);at(chat,10,12);at(actionHost,380,-70)
db.ignore.PlayerFrame=nil;unowned.ChatFrame1=nil;custom=false
B.ApplyEdges(insets,true,true,true)
editing=true;B.ApplyEdges(insets,true,true,true);at(player,22,-2)
assert(not text:IsShown()and not cap:IsShown()and bagButton:IsShown())
cap:Show();text:Show();event('ZONE_CHANGED');drain()
assert(not cap:IsShown()and not text:IsShown()and launcher:IsVisible())
editing=false;B.ApplyEdges(insets,true,true,true)

-- The minimap decoration pass can show its cap even while StormBar owns the
-- visual replacement. Disabling decoration restores the original stock state.
config.minimapLayout.enabled=true
I.Minimap.ApplySettings();drain()
assert(not cap:IsShown()and not text:IsShown()and launcher:IsVisible()and badge:IsVisible())
at(mapGroup,0,0);at(map,-26,-45)
B.ApplyEdges({TOP=56},true,true,true)
at(map,-17,-62)
B.ApplyEdges({TOP=56},false,true,true)
assert(text:IsShown() and cap:IsShown())
at(map,-17,-80)
B.ApplyEdges({},false,true,true)
at(map,-17,-45)
B.ApplyEdges(insets,true,true,true)
config.minimapLayout.enabled=false
I.Minimap.ApplySettings();drain()
at(mapGroup,-26,-26);at(map,-8,-34)
assert(not cap:IsShown())

-- An inventory drag saves the unadjusted position even when it starts at a
-- clamped edge. The native layout owner can immediately use that position.
bag.movingBag=true;bag:StartMoving()
bag:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',-36,86)
bag:StopMovingOrSizing();bag.movingBag=nil
at(bag,-15,60)
drain();at(bag,-26,76)

-- A combat cycle without a visibility change must leave anchors untouched.
drain()
local oldPlayer,oldMap,oldGroup=player.anchors,map.anchors,mapGroup.anchors
locked=true;event('PLAYER_REGEN_DISABLED')
locked=false;event('PLAYER_REGEN_ENABLED');drain()
assert(oldPlayer==player.anchors and oldMap==map.anchors and oldGroup==mapGroup.anchors)
assert(not menuButton:IsShown() and not bagButton:IsShown())

-- Combat restores only safe visual and shortcut state and uses the latest
-- request when movement becomes legal again.
locked=true;event('PLAYER_REGEN_DISABLED')
assert(menuButton:IsShown()and bagButton:IsShown())
B.ApplyEdges({TOP=40},false,false,false)
B.ApplyEdges({TOP=34},false,false,false)
at(player,22,-13)
assert(text:IsShown()and cap:IsShown()and launcher:IsVisible())
locked=false;event('PLAYER_REGEN_ENABLED');drain()
at(player,22,-17);at(chat,10,12)
assert(not frames[#frames].scripts.OnUpdate)
player:SetScale(1);event('UI_SCALE_CHANGED');drain()
at(player,22,-34)
player:SetScale(2);drain()
at(player,22,-17)

locked=true;B.RestoreEdges();at(player,22,-17)
locked=false;event('PLAYER_REGEN_ENABLED');at(player,22,-2)

-- The compact tray is its own host. A stock menu button in a protected
-- hierarchy and bag controls with their own actions remain accessible.
local trayHost=anchor(nil,'CENTER',200,0)
trayHost.backdrop=actionHost.backdrop
local tray=anchor('StormUIUtilityTray','RIGHT',0,0,trayHost)
menuButton:SetParent(tray);menuButton:ClearAllPoints();menuButton:SetPoint('CENTER',tray,'TOPLEFT',20,-20)
B.ApplyEdges({},false,false,true)
assert(not trayHost:IsShown()and menuButton:IsShown()and questButton:IsVisible())
vehicle=true;event('UNIT_ENTERED_VEHICLE','player');drain()
assert(trayHost:IsShown())
assert(not B.ReplacementState('hideMenu').effective and not B.ReplacementState('hideMenu').eligible)
vehicle=false;event('UNIT_EXITED_VEHICLE','player');drain()
assert(not trayHost:IsShown())
B.RestoreEdges();assert(trayHost:IsShown())
menuButton:SetParent(nativeBar);menuButton:ClearAllPoints();menuButton:SetPoint('RIGHT',nativeBar,'RIGHT',0,0)
menuButton.protected=true
B.ApplyEdges(insets,false,true,true)
assert(menuButton:IsShown()and not bagButton:IsShown())
local blocked=B.ReplacementState('hideMenu')
assert(not blocked.eligible and blocked.reason:find('protected')and blocked.saved)
assert(B.SetReplacement('hideMenu',false)and not B.SetReplacement('hideMenu',true))
menuButton.protected=false
unowned.MainMenuMicroButton=true
assert(not B.SetReplacement('hideMenu',true))
unowned.MainMenuMicroButton=nil
assert(B.ReplacementState('hideMenu').eligible and not db.hideMenu and menuButton:IsShown())
db.enabled=false
B.ApplyEdges({},true,true,true)
at(player,22,-2)
assert(bagButton:IsShown()and text:IsShown())
print('PASS: StormBar edge offsets, stock and custom roots, inventory, minimap and combat restoration')

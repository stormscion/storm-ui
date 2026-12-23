local function noop()end
local frames={}
local Widget={}
Widget.__index=Widget
function CreateFrame(_,name,parent)
 local frame=setmetatable({name=name,parent=parent,events={},scripts={},hooks={}},Widget)
 frames[#frames+1]=frame
 if name then _G[name]=frame end
 return frame
end
function Widget:RegisterEvent(event)self.events[event]=true end
function Widget:UnregisterEvent(event)self.events[event]=nil end
function Widget:SetScript(script,fn)self.scripts[script]=fn end
function Widget:HookScript(script,fn)
 local list=self.hooks[script] or {}
 list[#list+1]=fn
 self.hooks[script]=list
end
function Widget:Run(script,...)
 if self.scripts[script]then self.scripts[script](self,...)end
 for _,fn in ipairs(self.hooks[script] or {})do fn(self,...)end
end
function Widget:GetName()return self.name end
function Widget:GetID()return self.id end
function Widget:GetParent()return self.parent end
function Widget:IsShown()return self.shown end
function Widget:IsVisible()return self.shown~=false end
function Widget:Show()self.shown=true end
function Widget:Hide()self.shown=false end
function Widget:SetAlpha(alpha)self.alpha=alpha end
function Widget:GetWidth()self.sizeRead=true;return self.size or 36 end
function Widget:GetHeight()self.sizeRead=true;return self.size or 36 end
function Widget:SetScale(scale)self.scale=scale end
function Widget:ClearAllPoints()self.anchor=nil;self.allPoints=nil end
function Widget:SetPoint(point,relative,relativePoint,x,y)
 self.positionWrites=(self.positionWrites or 0)+1
 self.anchor=relative;self[point]={x,y,relativePoint}
end
function Widget:SetAllPoints(relative)
 self:SetPoint('TOPLEFT',relative,'TOPLEFT',0,0)
 self:SetPoint('BOTTOMRIGHT',relative,'BOTTOMRIGHT',0,0)
 self.allPoints=relative
end
function Widget:SetVertexColor(r,g,b)self.color={r,g,b}end
function Widget:SetTexCoord(...)self.crop={...}end
function Widget:SetTexture(texture,tile)self.texture,self.tile=texture,tile end
Widget.SetBlendMode=noop
function Widget:CreateTexture()
 local texture=CreateFrame('Texture',nil,self)
 self.regions=self.regions or {}
 self.regions[#self.regions+1]=texture
 self.glow=self.glow or texture
 return texture
end
function hooksecurefunc(name,fn)
 local original=_G[name]
 _G[name]=function(...)original(...);fn(...)end
end

KEYRING_CONTAINER=-2
NUM_BAG_SLOTS=1
SlashCmdList={}
LOOT_ITEM_SELF='You receive loot: %s.'
LOOT_ITEM_SELF_MULTIPLE='Obtained %2$d of %1$s.'
LOOT_ITEM_PUSHED_SELF='You receive item: %s.'
LOOT_ITEM_CREATED_SELF='You create: %s.'
ITEM_QUALITY_COLORS={[0]={r=.62,g=.62,b=.62},[1]={r=1,g=1,b=1},
 [2]={r=.12,g=1,b=0},[3]={r=0,g=.44,b=.87},[4]={r=.64,g=.21,b=.93}}
local now,cursor=0
local bagScans=0
local cachedQuality={}
local bags={[0]={},[1]={},[-2]={},[5]={}}
local function link(id)return ('|cffffffff|Hitem:%d:0|h[Item %d]|h|r'):format(id,id)end
local function put(bag,slot,id,count,quality)
 bags[bag][slot]=id and {id=id,count=count or 1,quality=quality or 1} or nil
end
function GetTime()return now end
function GetCursorInfo()return cursor end
function GetContainerNumSlots(bag)
 bagScans=bagScans+1
 return bags[bag] and 6 or 0
end
function GetItemInfo(item)return nil,nil,cachedQuality[item]end
function GetContainerItemLink(bag,slot)
 local row=bags[bag] and bags[bag][slot]
 if row and not row.uncached then return link(row.id)end
end
function GetContainerItemInfo(bag,slot)
 local row=bags[bag] and bags[bag][slot]
 if row then return 'icon',row.count,nil,row.quality,nil,nil,GetContainerItemLink(bag,slot)end
end
function ContainerFrame_GenerateFrame(frame,size,bag)frame.size,frame.id=size,bag end
ContainerFrame_Update=noop
local function container(index,bag)
 local name='ContainerFrame'..index
 local frame=CreateFrame('Frame',name)
 local buttons={}
 for slot=1,6 do
  local b=CreateFrame('Button',name..'Item'..slot,frame)
  b.id=slot;buttons[slot]=b
  local art=CreateFrame('Texture',b:GetName()..'IconTexture',b)
  art:SetPoint('TOPLEFT',b,'TOPLEFT',3,-2);art:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-3,2)
  art:Show()
 end
 ContainerFrame_GenerateFrame(frame,6,bag)
 return buttons,frame
end
local pack,firstFrame=container(1,0)
local art=_G[pack[1]:GetName()..'IconTexture']
art.size=64 -- The reported texture size can differ from its inset on screen.
local pouch=container(2,1)
local bank=container(3,5)
local profile={}
local E={Settings=function()return profile end,ModuleEnabled=function()return true end,
 TextDisplays={NewFeed=function()return {}end}}
EpochModsStormscion=E
put(0,1,10,5)
put(0,2,21)
put(5,1,23)
dofile('epoch-mods-bags.lua')
dofile('epoch-mods-loot-progress.lua')
local driver
for _,frame in ipairs(frames)do
 if frame.events.PLAYER_LOGIN then
  frame:Run('OnEvent','PLAYER_LOGIN')
  if frame.events.CHAT_MSG_LOOT then driver=frame;break end
 end
end
assert(driver,'loot tracking is enabled by default')
local function send(event,...)
 if driver.events[event]then driver:Run('OnEvent',event,...)end
end
local function tick(seconds)now=now+(seconds or .15);driver:Run('OnUpdate')end
local function update(bag)send('BAG_UPDATE',bag or 0)end
local function lit(button)return button.glow and button.glow:IsShown()end
local function hasColor(texture,r,g,b)
 local color=texture.color
 return color[1]==r and color[2]==g and color[3]==b
end
local function tint(button,r,g,b)return hasColor(button.glow,r,g,b)end
local function loot(id)send('CHAT_MSG_LOOT',LOOT_ITEM_SELF:format(link(id)))end
assert(not lit(pack[1]) and not lit(pack[2]) and not lit(bank[1]),'login inventory is the baseline')

cursor='item';put(0,2);update();tick()
put(1,2,21);cursor=nil;send('CURSOR_UPDATE');update(1);tick()
put(0,1,10,3);put(0,3,10,2);update();tick()
put(5,1);put(0,4,23);update(5);update();tick()
assert(not lit(pouch[2]) and not lit(pack[3]) and not lit(pack[4]),'moves, splits and bank withdrawals stay clear')
put(0,6,24);update();send('CHAT_MSG_LOOT','Another player receives loot: '..link(24)..'.');tick()
put(1,5,25);update(1);send('CHAT_MSG_LOOT',LOOT_ITEM_CREATED_SELF:format(link(25)));tick()
assert(not lit(pack[6]) and not lit(pouch[5]),'other players and crafting do not count as loot')

put(0,1,10,5);put(1,1,10);update();update(1)
send('CHAT_MSG_LOOT','Obtained 3 of '..link(10)..'.');tick()
assert(lit(pack[1]) and lit(pouch[1]) and not lit(pack[3]),'localized loot fills the existing stack and the overflow slot')
assert(tint(pack[1],1,.75,.22),'common loot glows warm gold')
local panel=CreateFrame('Frame','UnifiedPanel')
local glow,trail,spark=unpack(pack[1].regions)
local layers={glow,trail,spark}
local function checkAnchors(icon)
 for _,layer in ipairs(layers)do
  assert(layer.allPoints==icon and layer.parent==pack[1],'each glow layer fills the inset item texture')
  assert(layer.TOPLEFT[1]==0 and layer.TOPLEFT[2]==0 and layer.TOPLEFT[3]=='TOPLEFT')
  assert(layer.BOTTOMRIGHT[1]==0 and layer.BOTTOMRIGHT[2]==0 and layer.BOTTOMRIGHT[3]=='BOTTOMRIGHT')
 end
end
checkAnchors(art)
local writes=glow.positionWrites+trail.positionWrites+spark.positionWrites
-- One Bag keeps the original container parent and changes only the button's scale and anchors.
firstFrame:SetScale(.72);panel:SetScale(1.16)
pack[1]:SetScale(panel.scale/firstFrame.scale);pack[1]:ClearAllPoints()
pack[1]:SetPoint('TOPLEFT',panel,'TOPLEFT',220,-86)
tick(.15)
assert(lit(pack[1]) and pack[1].anchor==panel and pack[1]:GetParent()==firstFrame)
checkAnchors(art)
assert(glow.crop[1]==.17 and glow.crop[2]==.83)
assert(trail:IsShown() and spark:IsShown())
assert(trail.texture==spark.texture and spark.texture:match('PortraitSpark%.tga$') and trail.tile==false and spark.tile==false)
assert(spark.crop[1]~=pouch[1].regions[3].crop[1] or spark.crop[3]~=pouch[1].regions[3].crop[3])
local function sparkPhase(texture,span)
 local l,r,top,bottom=unpack(texture.crop)
 assert(math.abs((r-l)*span-1)<.000001 and math.abs((bottom-top)*span-1)<.000001)
 -- A fixed icon-sized quad samples the glint's center where both UVs equal .5.
 local x,y=((.5-l)*span-.065)/.87,((.5-top)*span-.065)/.87
 local epsilon=.000001
 assert(x>=-epsilon and x<=1+epsilon and y>=-epsilon and y<=1+epsilon,'the glint center stays within the icon')
 if y<epsilon then return x%4,'top' end
 if x>1-epsilon then return 1+y,'right' end
 if y>1-epsilon then return 3-x,'bottom' end
 assert(x<epsilon,'the glint stays on the perimeter')
 return 4-y,'left'
end
local scans,edges=bagScans,{}
local previous=sparkPhase(spark,.64)
for i=1,32 do
 tick(.15)
 local phase,edge=sparkPhase(spark,.64)
 local trailing=sparkPhase(trail,.48)
 assert(math.abs((phase-previous)%4-.125)<.000001,'the glint makes one clockwise circuit every 4.8 seconds')
 assert(math.abs((phase-trailing)%4-.115)<.000001,'the trail follows the leading spark')
 edges[edge]=true;previous=phase
 checkAnchors(art)
end
assert(edges.left and edges.right and edges.top and edges.bottom,'one slow circuit visits all four edges')
assert(bagScans==scans and #pack[1].regions==3,'animation neither rescans inventory nor creates more textures')
assert(writes==glow.positionWrites+trail.positionWrites+spark.positionWrites and not art.sizeRead,
 'animation has no geometry writes or texture size reads')
local replacement=CreateFrame('Texture',art:GetName(),pack[1]);replacement:Show()
ContainerFrame_Update(firstFrame)
checkAnchors(replacement)
replacement:Hide();ContainerFrame_Update(firstFrame)
assert(not lit(pack[1]) and not spark:IsShown() and not trail:IsShown(),'a hidden icon receives no overlay')
replacement:Show();ContainerFrame_Update(firstFrame)
assert(lit(pack[1]) and spark:IsShown(),'the visible icon recovers its glow')
E.ReducedMotion=function()return true end
E.Bags.RefreshLootMotion();tick()
assert(lit(pack[1]) and not spark:IsShown() and not trail:IsShown() and not driver.scripts.OnUpdate)
pack[1]:Hide();pack[1]:Run('OnHide')
E.ReducedMotion=nil;E.Bags.RefreshLootMotion();ContainerFrame_Update(firstFrame);tick()
assert(not spark:IsShown() and pouch[1].regions[3]:IsShown(),'closed bags stay idle on repaint')
pack[1]:Show();pack[1]:Run('OnShow')
assert(spark:IsShown() and #pack[1].regions==3,'reopening reuses the same glint')
pack[1]:Run('OnEnter');tick(.14)
assert(spark.alpha>0 and spark.alpha<1 and trail.alpha<spark.alpha)
assert(lit(pack[1]) and pack[1].glow.alpha>0 and pack[1].glow.alpha<1 and lit(pouch[1]))
tick(.16)
assert(not lit(pack[1]) and lit(pouch[1]),'hover fades just the viewed stack')
assert(not spark:IsShown() and not trail:IsShown())
put(1,1);put(0,3,10,3);update(1);update();tick()
assert(not lit(pouch[1]) and lit(pack[3]) and not lit(pack[1]),'merging carries the unseen loot to the destination')
put(0,3,10,2);put(1,3,10);update();update(1);tick()
assert(lit(pack[3]) and not lit(pouch[3]),'splitting mixed stacks does not create extra unseen units')
loot(10);put(0,3,10,3);update();tick()
put(0,3,10,1);put(1,3,10,3);update();update(1);tick()
assert(lit(pack[3]) and lit(pouch[3]),'fresh units exceeding the source remainder follow the split')

loot(31);tick()
put(0,5,31);bags[0][5].uncached=true;update();tick()
assert(not lit(pack[5]),'the glow waits for the item link')
bags[0][5].uncached=nil;send('GET_ITEM_INFO_RECEIVED',31);tick()
assert(lit(pack[5]),'a confirmed acquisition survives a short link cache delay')
pack[5]:Run('OnEnter');tick(.1)
ContainerFrame_GenerateFrame(firstFrame,6,5)
assert(not lit(pack[5]),'recycling a native frame cancels its previous fade')
ContainerFrame_GenerateFrame(firstFrame,6,0)
assert(not lit(pack[5]),'reopening does not restore an acknowledged glow')
loot(32);tick(1.1);put(1,4,32);update(1);tick()
assert(not lit(pouch[4]),'an expired loot message does not mark a later inventory change')

put(0,2,33,1,0);loot(33)
put(0,5,34,1,2);loot(34)
put(1,6,35,1,3);loot(35)
put(1,4,36);bags[1][4].quality=nil;loot(36)
update();update(1);tick()
assert(tint(pack[2],1,.75,.22),'poor loot glows warm gold')
assert(tint(pack[5],.12,1,0) and tint(pouch[6],0,.44,.87),'uncommon and rare loot use quality colors')
assert(hasColor(pack[5].regions[2],.12,1,0) and hasColor(pack[5].regions[3],.62+.38*.12,1,.62))
assert(tint(pouch[4],1,.75,.22),'unknown quality starts with the gold fallback')
bagScans=0
send('GET_ITEM_INFO_RECEIVED',999);tick()
assert(bagScans==0,'unrelated cache notifications do not scan any bags')
cachedQuality[link(36)]=4;send('GET_ITEM_INFO_RECEIVED',36);tick()
assert(tint(pouch[4],.64,.21,.93),'late quality data updates the active glow')
bagScans=0
send('GET_ITEM_INFO_RECEIVED',36);tick()
assert(bagScans==0,'resolved quality notifications are ignored')

local key=CreateFrame('Button',nil,panel);key.id=2
E.Bags.AttachLootGlow(key,KEYRING_CONTAINER)
put(-2,2,42);send('CHAT_MSG_LOOT',LOOT_ITEM_PUSHED_SELF:format(link(42)));update(-2);tick()
assert(not lit(key),'a slot without identifiable icon art receives no overlay')
key.art=CreateFrame('Texture',nil,key);key.art:Show()
E.Bags.AttachLootGlow(key,KEYRING_CONTAINER)
assert(lit(key) and key.regions[3].allPoints==key.art,'the keyring uses its inset art and the carried loot state')
profile.newLootGlow=false
assert(E.Bags.ApplyVisualSetting('newLootGlow'))
assert(not driver.events.CHAT_MSG_LOOT and not lit(key) and not lit(pack[3]) and not lit(pouch[3]))
assert(not key.regions[3]:IsShown() and not driver.scripts.OnUpdate,'disable stops all motion')
profile.newLootGlow=true;E.Bags.ApplyVisualSetting('newLootGlow')
assert(driver.events.CHAT_MSG_LOOT and not lit(key) and not lit(pack[3]),'reenabling seeds a clean baseline')
print('PASS: loot glow colors, scaled icon bounds, clockwise motion, hover fade, reduced motion, stack changes and settings')

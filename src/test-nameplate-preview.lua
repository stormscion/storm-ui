local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
local Frame=getmetatable(UIParent).__index
local getWidth,getHeight=Frame.GetWidth,Frame.GetHeight
local function noop()end

function Frame:SetAllPoints(target)self.allPoints=target end
function Frame:ClearAllPoints()self.points={};self.allPoints=nil end
function Frame:SetPoint(...)self.points=self.points or {};self.points[#self.points+1]={...}end
function Frame:GetNumPoints()return self.points and #self.points or 0 end
function Frame:GetPoint(index)if self.points and self.points[index]then return unpack(self.points[index])end end
function Frame:SetScale(scale)self.frameScale=scale end
function Frame:GetScale()return self.frameScale or 1 end
function Frame:GetEffectiveScale()return self:GetScale()*(self.parent and self.parent:GetEffectiveScale()or 1)end
function Frame:GetStringWidth()return #self:GetText()*6 end
function Frame:GetStringHeight()return 10 end
function Frame:GetWidth()
 if self.kind=='FontString'then return self:GetStringWidth()end
 if self.allPoints then return self.allPoints:GetWidth()*self.allPoints:GetEffectiveScale()/self:GetEffectiveScale()end
 if self:GetNumPoints()==2 then
  local _,relative=self:GetPoint(1)
  return relative:GetWidth()*relative:GetEffectiveScale()/self:GetEffectiveScale()
 end
 return getWidth(self)
end
function Frame:GetHeight()
 if self.kind=='FontString'then return self:GetStringHeight()end
 if self.allPoints then return self.allPoints:GetHeight()*self.allPoints:GetEffectiveScale()/self:GetEffectiveScale()end
 return getHeight(self)
end
local function anchorOffset(point,first,last,size)
 if point:find(first,1,true)then return -size/2 end
 if point:find(last,1,true)then return size/2 end
 return 0
end
function Frame:GetCenter()
 if self.allPoints then
  local x,y=self.allPoints:GetCenter()
  local ratio=self.allPoints:GetEffectiveScale()/self:GetEffectiveScale()
  return x*ratio,y*ratio
 end
 local point,relative,anchor,x,y=self:GetPoint(1)
 if not point then return self:GetWidth()/2,self:GetHeight()/2 end
 local rx,ry=relative:GetCenter()
 local ratio=relative:GetEffectiveScale()/self:GetEffectiveScale()
 return (rx+anchorOffset(anchor,'LEFT','RIGHT',relative:GetWidth()))*ratio
  -anchorOffset(point,'LEFT','RIGHT',self:GetWidth())+(x or 0),
  (ry+anchorOffset(anchor,'BOTTOM','TOP',relative:GetHeight()))*ratio
  -anchorOffset(point,'BOTTOM','TOP',self:GetHeight())+(y or 0)
end
function Frame:GetTexture()return self.texture end
for _,method in ipairs({'SetStatusBarTexture','SetStatusBarColor','SetMinMaxValues','SetValue','SetGradientAlpha','SetCooldown'})do
 Frame[method]=noop
end

local cfg={npSpellIds='589'}
E.Settings=function()return cfg end
E.ModuleEnabled=function()return false end
E.Setup={active=true}
function GetSpellInfo(id)return tostring(id),nil,'spell'..id end
function MouseIsOver(frame)return frame:IsMouseOver()end
local function read(path)
 local file=assert(io.open(path));local contents=file:read('*a');file:close();return contents
end
-- The production builder concatenates these inputs into one Lua chunk.
local refresh,overlap=assert(loadstring(read('cpa-nameplates-core.lua')..'\n'..read('cpa-nameplates-view.lua')
 ..'\nreturn refreshUnitFrameBounds,overlapsUnitFrame','nameplate sources'))()
do
 local previous=E.GroupFrames
 local function cell(x)
  local f=CreateFrame('Frame',nil,UIParent)
  f:SetSize(12,10);f:SetScale(2);f.tile=CreateFrame('Frame',nil,f)
  function f:GetLeft()return x end
  function f:GetBottom()return 100 end
  return f
 end
 local a,b=cell(100),cell(130)
 E.GroupFrames={VisibleCells=function()return {one={a,b}}end}
 refresh()
 assert(overlap(205,202,215,210)and overlap(261,202,265,210))
 assert(not overlap(224,202,260,210),'the gap between cells must stay clear')
 a.tile:Hide();refresh()
 assert(not overlap(205,202,215,210)and overlap(261,202,265,210))
 local raid={}
 for i=1,40 do raid[i]={cell(i*30)}end
 E.GroupFrames.VisibleCells=function()return raid end
 refresh()
 for i=1,40 do
  local x=i*60
  assert(overlap(x,200,x+5,210)and not overlap(x+25,200,x+55,210))
 end
 raid[40][1].tile:SetAlpha(0);refresh()
 assert(not overlap(2401,200,2410,210),'transparent cell still blocks plates')
 E.GroupFrames=previous;refresh()
 assert(not overlap(261,202,265,210),'stale cells after roster removal')
end
dofile('epoch-mods-setup-preview.lua')
local S,N=E.Setup,E.Nameplates
N.ApplySettings()
N.Preview(true)
local rec=N.preview
assert(rec.title:GetText()=='Storm UI nameplate preview' and rec.title:IsShown())
assert(rec.plate:GetScale()==.575 and rec.icons[1]:IsShown()and not rec.buffHost)
assert(N.previewUntil==T.clock+10)
N.Preview(false)

S.layoutEditing,S.layoutOverview,S.holdPreview=true,true,true
N.Preview(true);S.AttachPreview('nameplates')
local plate,debuffs,buffs=S.handles[rec.plate],S.handles[rec.iconsHost],S.handles[rec.buffHost]
assert(not rec.title:IsShown()and rec.staticPreview and N.previewUntil==math.huge)
assert(plate.label:GetText()=='Nameplate'and plate.visibilityLabel=='Nameplate')
assert(debuffs.label:GetText()=='Debuffs'and buffs.label:GetText()=='Buffs')

local function bounds(region)
 local x,y=region:GetCenter()
 local scale=region:GetEffectiveScale()
 local w,h=region:GetWidth()/2,region:GetHeight()/2
 return (x-w)*scale,(x+w)*scale,(y-h)*scale,(y+h)*scale
end
local function assertClear(a,b)
 local left,right,bottom,top=bounds(a)
 local bl,br,bb,bt=bounds(b)
 assert(right<=bl or br<=left or top<=bb or bt<=bottom,'Arrange label overlaps '..(b.text or b.kind))
end
local function assertLabelsClear()
 local movers={plate,debuffs,buffs}
 for i,mover in ipairs(movers)do
  for _,other in ipairs(movers)do assertClear(mover.label,other.target)end
  for j=1,i-1 do assertClear(mover.label,movers[j].label)end
 end
end
local function updateLabels()plate.labelLayout:Fire('OnUpdate',.02)end
assertLabelsClear()
assert(buffs.label:GetPoint(1)=='TOP')

-- Both rows can be moved onto the plate and each other using saved offsets.
cfg.npBuffAnchor,cfg.npBuffYOffset,cfg.npYOffset=1,-20,-20
N.ApplySettings();updateLabels()
assertLabelsClear()
cfg.npScalePercent=150
rec.plate.hovered=true
N.ApplySettings();updateLabels()
assert(rec.plate:GetScale()==1.5 and rec.iconsHost:GetScale()>1)
assertLabelsClear()
rec.plate.hovered=nil

-- A native drag moves the row before its settings are saved.
rec.buffHost:ClearAllPoints();rec.buffHost:SetPoint('TOP',rec.plate,'BOTTOM',0,-2)
updateLabels()
assert(buffs.label:GetPoint(1)=='TOP')
assertLabelsClear()

-- A hidden row still has a mover and a longer label in Arrange.
buffs.setHidden(true);buffs.apply()
assert(buffs.label:GetText()=='Buffs (hidden)')
assertLabelsClear()
S.ClearHandles();N.Preview(false)
assert(not plate.labelLayout:IsVisible())

-- Featured Arrange uses a ticking preview. Its scale remains live during a grip drag.
S.layoutOverview=nil
N.Preview(true);S.AttachPreview('nameplates')
assert(not rec.title:IsShown()and not rec.staticPreview)
function GetCursorPosition()return T.cursorX or 0,0 end
plate.grip:Fire('OnDragStart');T.cursorX=-100
plate:Fire('OnUpdate',.02);N.Tick(.15);updateLabels()
assert(rec.plate:GetScale()<1.5)
assertLabelsClear()
plate.grip:Fire('OnDragStop')
assert(rec.plate:GetScale()==cfg.npScalePercent/100)
S.ClearHandles();N.Preview(false)

S.layoutEditing=nil
N.Preview(true);S.AttachPreview('nameplates')
assert(rec.title:IsShown()and not plate.labelLayout:IsShown())
local point,_,relative,_,offset=plate.label:GetPoint(1)
assert(point=='BOTTOM'and relative=='TOP'and offset==3)
S.ClearHandles();N.Preview(false)

S.holdPreview=nil
N.Preview(true)
assert(rec.title:IsShown()and N.previewUntil==T.clock+10)
T.clock=N.previewUntil;N.Tick(.15)
assert(not N.preview and not rec.plate:IsShown())
print('PASS: Arrange nameplate title, label clearance after offsets and scaling, and timed normal preview')

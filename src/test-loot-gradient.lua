local function noop()end
local methods={CreateTexture=true,CreateFontString=true}
local function frame()
 return setmetatable({},{__index=function(_,k)
  if methods[k]then return methods[k]end
  if k:match('^[A-Z]')then return noop end
 end})
end
methods.CreateTexture,methods.CreateFontString=frame,frame
function methods:SetPoint(...)self.point={...}end
function methods:SetText(text)self.text=text end
function methods:GetStringWidth()return #self.text*7 end
function methods:SetGradientAlpha(dir,_,_,_,left,_,_,_,right)
 assert(dir=='HORIZONTAL')
 self.left,self.right=left,right
end
CreateFrame=frame
function GetTime()return 1 end
EpochModsStormscion={CPA={modules={},Font=noop,RegisterModule=noop}}
dofile('epoch-mods-display-core.lua')
local M=EpochModsStormscion.TextDisplays
local feed=M.NewFeed('loot',1,244,30,21,13)
feed.group='loot'
M.Place(feed,0,0,100,40)
local row=M.Show(feed,'Coins')
local tail=row.tail
assert(row.back.left==0 and row.back.right==.4 and tail.left==.4 and tail.right==0)
M.Place(feed,0,0,100,0)
assert(M.Show(feed,'Loot','icon')==row and row.tail==tail)
assert(row.back.right==0 and tail.left==0)
assert(row.name.point[4]==feed.iconSize+10)
assert(M.Show(feed,'Coins')==row and row.name.point[4]==row.icon.point[4])
dofile('epoch-mods-loot-progress.lua')
local loot=M.feeds.loot
M.Place(loot,0,0,100,40)
M.PreviewLoot()
assert(loot.fontSize==14 and loot.iconSize==23)
assert(loot.rows[4].name.point[4]==loot.rows[1].icon.point[4])
assert(loot.rows[4].name.text:find('SilverIcon:14:14',1,true))
assert(loot.rows[3].progress.text=='3/10')
print('PASS: loot gradient, row reuse and transparent backdrop')

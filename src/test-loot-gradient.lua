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
function methods:SetAlpha(alpha)self.alpha=alpha end
function methods:SetSize(width,height)self.width,self.height=width,height end
function methods:GetStringWidth()return #self.text*7 end
function methods:SetGradientAlpha(dir,_,_,_,left,_,_,_,right)
 assert(dir=='HORIZONTAL')
 self.left,self.right=left,right
end
CreateFrame=frame
local now=1
function GetTime()return now end
function wipe(t)for key in pairs(t)do t[key]=nil end end
EpochModsStormscion={CPA={modules={},Font=noop,RegisterModule=noop}}
ITEM_QUALITY_COLORS={[1]={r=1,g=1,b=1},[3]={r=.19,g=.63,b=1}}
dofile('epoch-mods-quality-style.lua')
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
assert(loot.width==244 and loot.step==30 and loot.capacity==6 and loot.fontSize==14 and loot.iconSize==23)
assert(loot.rows[4].name.point[4]==loot.rows[1].icon.point[4])
local gold= [[|cffffd56a1|r|TInterface\MoneyFrame\UI-GoldIcon:14:14:0:0|t]]
local silver= [[|cffd4dbe312|r|TInterface\MoneyFrame\UI-SilverIcon:14:14:0:0|t]]
local copper= [[|cffe398615|r|TInterface\MoneyFrame\UI-CopperIcon:14:14:0:0|t]]
local money='+ '..gold..'  '..silver..'  '..copper
assert(loot.rows[4].name.text==money and loot.rows[4].amount.text=='')
for i=1,3 do assert(loot.rows[i].icon.epochLootBorder[1].alpha==.64)end
assert(loot.rows[3].progress.text=='3/10')

GOLD_AMOUNT='%d Gold'
SILVER_AMOUNT='%d Silver'
COPPER_AMOUNT='%d Copper'
YOU_LOOT_MONEY='You loot %s'
LOOT_MONEY_SPLIT='Your share is %s'
local settings={enabled=true,money=true,x=0,y=0,scale=100,backdrop=0}
M.ApplyLoot(settings)
local firstRow=loot.rows[1]
local firstBorder=firstRow.icon.epochLootBorder[1]
M.LootEvent('CHAT_MSG_MONEY','You loot 1 Gold 12 Silver')
M.LootEvent('CHAT_MSG_MONEY',[[Your share is 5 |TInterface\MoneyFrame\UI-CopperIcon:0|t]])
assert(M.LootTick(now) and firstRow.started==nil)
now=now+.25
assert(not M.LootTick(now) and loot.rows[1]==firstRow and firstRow.name.text==money)
assert(firstBorder.alpha==0 and firstRow.back.right==0 and firstRow.tail.left==0)
M.LootEvent('CHAT_MSG_MONEY','You loot 1 Gold')
now=now+.25
assert(not M.LootTick(now) and loot.rows[2].name.text=='+ '..gold)
settings.money=false
M.LootEvent('CHAT_MSG_MONEY','You loot 1 Gold')
now=now+.25
assert(not M.LootTick(now) and loot.rows[3].started==nil)
LOOT_ITEM_SELF='You receive loot: %s.'
function GetItemInfo()return 'Ring',nil,1,1,1,'Armor',nil,nil,nil,'ring',3 end
dofile('epoch-mods-session-review.lua')
local R=EpochModsStormscion.SessionReview
local a,b='|Hitem:123:0:0:0:0:0:1|h[Ring]|h','|Hitem:123:0:0:0:0:0:2|h[Ring]|h'
settings.items=true;M.ApplyLoot(settings)
M.LootEvent('CHAT_MSG_LOOT',LOOT_ITEM_SELF:format(a));now=now+.25;M.LootTick(now)
assert(#R.loot==0)
settings.history=true;M.ApplyLoot(settings)
for i=1,10 do M.LootEvent('CHAT_MSG_LOOT',LOOT_ITEM_SELF:format(a))end
M.LootEvent('CHAT_MSG_LOOT',LOOT_ITEM_SELF:format(b))
now=now+.25;M.LootTick(now)
assert(#R.loot==2 and R.loot[1].count=='x10'and R.loot[1].link==a and R.loot[2].link==b)
M.PreviewLoot();assert(#R.loot==2)
for i=1,40 do R.Loot(tostring(i))end
assert(#R.loot==30 and R.loot[1].label=='11')
settings.history=false;M.ApplyLoot(settings);assert(#R.loot==0)
print('PASS: loot gradients, progress, aggregated exact variants, opt-in session history and money')

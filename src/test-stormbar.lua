assert(_VERSION=='Lua 5.1')
local d,drivers,time,locked,x,y={}, {},0,false,0,0
local E={Settings=function()return d end,CPA={Font=function(f,n)f.font=n end,RegisterModule=function(id,b,s)assert(id=='stormbar'and s.sections)end}}
EpochModsStormscion=E
E.CPA.SetPanelAppearance=function(panel,role)panel.uiRole=role end
function GetTime()return time end
function InCombatLockdown()return locked end
function UnitAffectingCombat()return locked end
function GetCursorPosition()return x,y end
function IsMouseButtonDown()return false end
function wipe(t)for k in pairs(t)do t[k]=nil end end
local function noop()end
local frame={}
function frame:SetScript(k,v)self.scripts[k]=v end
function frame:RegisterEvent(k)self.events[k]=true;self.eventChanges=self.eventChanges+1 end
function frame:UnregisterEvent(k)self.events[k]=nil;self.eventChanges=self.eventChanges+1 end
function frame:CreateTexture()return CreateFrame()end
function frame:CreateFontString()return CreateFrame()end
function frame:GetWidth()return self.width end
function frame:GetHeight()return self.height end
function frame:SetSize(w,h)assert(w>0 and h>0);self.width=w;self.height=h end
function frame:Hide()self.hidden=true end
function frame:Show()self.hidden=false end
function frame:IsShown()return not self.hidden end
function frame:IsVisible()return not self.hidden end
function frame:GetEffectiveScale()return 1 end
function frame:IsMouseOver()return false end
function frame:SetClampedToScreen()end
function frame:EnableKeyboard()end
function frame:EnableMouse(on)self.mouse=on end
function frame:SetText(s)self.text=s end
function frame:GetStringWidth()return #self.text*self.font*.6 end
for name in ('SetAllPoints SetTexture SetVertexColor SetTexCoord SetGradientAlpha SetAlpha SetFrameStrata SetFrameLevel SetPoint SetWordWrap SetTextColor RegisterForClicks RegisterForDrag ClearAllPoints SetJustifyH SetJustifyV'):gmatch('%S+')do frame[name]=noop end
function frame:SetGradientAlpha(...)self.gradient={...};self.styleWrites=(self.styleWrites or 0)+1 end
function frame:SetTexCoord(...)self.uv={...};self.styleWrites=(self.styleWrites or 0)+1 end
function frame:SetTexture(path)self.texture=path;self.styleWrites=(self.styleWrites or 0)+1 end
function frame:GetTexture()return self.texture end
function frame:SetVertexColor(...)self.color={...};self.styleWrites=(self.styleWrites or 0)+1 end
function frame:SetPoint(...)self.point={...}end
function frame:ClearAllPoints()self.point=nil end
function frame:SetAlpha(a)self.gradient=nil;self.alpha=a end
function CreateFrame()
 local f=setmetatable({events={},scripts={},eventChanges=0},{__index=frame});drivers[#drivers+1]=f;return f
end
UIParent=CreateFrame();UIParent:SetSize(1280,720)
local function load(unit)dofile('epoch-mods-stormbar-'..unit..'.lua')end
load('core')
local B=E.StormBar
local function bar(edge,size)return B.NewBar(edge,size)end
assert(not B.DB().enabled and #d.bars==1)
local old=bar('TOP','full')
old.dual=true;old.rows[2]={{id='guild',anchor='left'}}
local legacy=B.NormalizeBars({old,bar(),bar('RIGHT','normal')})
assert(#legacy==2 and old.size=='full' and #old.rows[1]==15 and old.rows[1][8].id=='guild')
d.bars={bar('TOP','normal'),bar('RIGHT','compact')}
assert(not B.CanPlace(nil,'TOP','compact')and B.CanPlace(nil,'BOTTOM','full'))
assert(B.CanPlace(d.bars[1],'TOP','normal'))
local stacks,insets=B.Stacks(d)
assert(insets.TOP==27 and insets.RIGHT==21 and insets.BOTTOM==0)
assert(B.MoveBar(d.bars[2],'TOP',d.bars[1])=='swap')
local src,dest=d.bars[1].rows[1],d.bars[2].rows[1]
local w=src[2]
B.MoveWidget(src,w,dest,'center',2)
assert(dest[2]==w and w.anchor=='center')
B.MoveWidget(dest,w,dest,'right',4)
assert(dest[3]==w and w.anchor=='right')
for n=90,1200,7 do
 local g={left={},center={},right={}}
 local total=0
 for _,a in ipairs({'left','center','right'})do
  for i=1,7 do
   local t=g[a]
   t[#t+1]={w={id='gold'},width=i*23,small=22}
  end
 end
 B.Place(g,n,8)
 local last=0
 for _,a in ipairs({'left','center','right'})do
  for _,entry in ipairs(g[a])do
   assert(entry.pos>=last and entry.pos+entry.width<=n,n)
   total=total+(entry.more and #entry.more or 1)
   last=entry.pos+entry.width
  end
 end
 assert(total==21)
end
load('widgets');load('sharing')
local b=bar('TOP','compact')
b.rows[1][1].label='Bag, stacks: 12%;='
local code=B.ExportBars({b})
assert(B.ExportBars(assert(B.ImportBars(code)))==code)
assert(not B.ImportBars(code..code:sub(2)))
assert(not B.ImportBars(code:gsub('bags','unknown',1)))
assert(not B.ImportBars(code:gsub('Bag','%%7CBag',1)))
assert(not B.ImportBars(code:gsub('TOP','OFF',1)))
local sharedBar=bar('TOP','compact')
sharedBar.combat='dim'
sharedBar.rows[1]={{id='durability',anchor='left',lowOnly=false},{id='gold',anchor='right',hidden=true}}
local sharedCode=B.ExportBars({sharedBar})
local oldBar='1:bTOP,compact,1,,storm,none,0.95,4,dim,0,1,iconValue,:1durability,left,,,,,,,:1gold,right,,,,,,,'
local oldImport=assert(B.ImportBars(oldBar))[1]
assert(oldImport.combat=='dim' and oldImport.rows[1][1].lowOnly==nil and oldImport.rows[1][2].hidden==nil)
assert(#assert(B.ImportBars('1'))==0 and #assert(B.ImportBars('2'))==0)
assert(not B.ImportBars('3'..sharedCode:sub(2)) and not B.ImportBars('1'..sharedCode:sub(2)))
assert(not B.ImportBars(sharedCode:gsub('0:1gold','2:1gold',1)))
local tileRecord=sharedCode:match('(:1gold[^:]+)$')
assert(not B.ImportBars(sharedCode..tileRecord:rep(63)))
assert(not B.ImportBars(sharedCode..tileRecord:rep(4000)))
load('view');load('interact')
B.CloseEditor=noop;B.RestoreEdges=noop
B.ApplyEdges=function(rect,zone,bags,menu)B.rect=rect;B.readable=zone end
function GetZoneText()return 'Tanaris'end
function GetSubZoneText()return 'Gadgetzan'end
function GetRealZoneText()return 'Tanaris'end
function GetMinimapZoneText()return 'Gadgetzan'end
function GetGameTime()return 19,15 end
function GetMoney()return 617153 end
local fps,fpsCalls,netCalls=60,0,0
local fpsAt,netAt,coordsAt,checkRates
function GetFramerate()
 if checkRates and fpsAt then assert(time-fpsAt>=1)end
 fpsAt=time;fpsCalls=fpsCalls+1;return fps
end
function GetNetStats()
 if checkRates and netAt then assert(time-netAt>=5)end
 netAt=time;netCalls=netCalls+1;return 0,0,84
end
function GetContainerNumSlots()return 16 end
function GetContainerNumFreeSlots()return 12,0 end
function GetInventorySlotInfo()return 1 end
function GetInventoryItemDurability()return 30,40 end
function UnitLevel()return 46 end
function UnitName()return 'Tester'end
function UnitXP()return 123 end
function UnitXPMax()return 1000 end
function GetNumFriends()return 0,0 end
function GetNumGuildMembers()return 0 end
function IsInGuild()return false end
function GetNumQuestLogEntries()return 0,0 end
function date()return '19:15'end
load('runtime')
local driver
for _,f in ipairs(drivers)do if f.events.PLAYER_LOGIN then driver=f end end
local function fire(event,...)
 if driver.events[event]then driver.scripts.OnEvent(driver,event,...)end
end
local function tick(delta)time=time+delta;driver.scripts.OnUpdate(driver,delta)end
fire('PLAYER_LOGIN')
assert(not driver.scripts.OnUpdate)
d.enabled=true;d.bars={b,bar('LEFT','normal')}
B.Refresh();tick(.2)
local p,q=B.panels[1],B.panels[2]
assert(p.count==1 and p.used==7 and B.rect.TOP==21 and not p.line:IsShown())
assert(q.vertical and q:GetHeight()==701 and q.line:IsShown())
assert(q:GetWidth()==25 and q.pool[1].e.iconSize==18 and p.pool[1].e.iconSize==14)
assert(p.bg.gradient[5]<p.bg.gradient[9] and q.bg.gradient[5]>q.bg.gradient[9])
assert(B.readable and d.replaceZone)
do
 local original=b.rows[1]
 b.rows[1]={{id='menu',display='icon'},{id='friends',display='iconValue'},{id='bags',display='icon'}}
 local function checkGaps()
  local a,v,z=p.pool[1].e,p.pool[2].e,p.pool[3].e
  local iconGap=v.pos+v.pad-(a.pos+a.pad+a.iconSize)
  local valueEnd=v.pos+v.pad+v.iconSize+v.gap+math.ceil(p.pool[2].name:GetStringWidth())
  assert(v.tw>0 and z.pos+z.pad-valueEnd==iconGap,'equal space after icons and values')
 end
 for _,size in ipairs({'normal','full','compact'})do
  b.size=size;B.Refresh();checkGaps()
 end
 local previous=GetNumFriends
 function GetNumFriends()return 12,12 end
 fire('FRIENDLIST_UPDATE');tick(.1);checkGaps()
 GetNumFriends=previous;fire('FRIENDLIST_UPDATE');tick(.1);checkGaps()
 b.rows[1]=original;B.Refresh()
end
local repair={id='durability',anchor='right'}
table.insert(b.rows[1],repair)
local durability=GetInventoryItemDurability
local remaining,damageReads=20,0
function GetInventoryItemDurability(slot)
 if slot==5 then damageReads=damageReads+1;return remaining,100 end
end
B.Refresh();tick(.1);assert(p.used==7)
damageReads=0
remaining=19;fire('UPDATE_INVENTORY_DURABILITY');tick(.1);assert(p.used==8 and damageReads==1)
remaining=20;fire('UPDATE_INVENTORY_DURABILITY');tick(.1);assert(p.used==7 and damageReads==2)
remaining=19;fire('PLAYER_EQUIPMENT_CHANGED');tick(.1);assert(p.used==8 and damageReads==3)
remaining=100;fire('PLAYER_EQUIPMENT_CHANGED');tick(.1);assert(p.used==7 and damageReads==4)
B.SetCustomizing(true);tick(.1);assert(p.used==8)
B.SetCustomizing(false);tick(.1);assert(p.used==7)
repair.lowOnly=false;B.Refresh();tick(.1);assert(p.used==8)
GetInventoryItemDurability=durability
table.remove(b.rows[1]);B.Refresh()
-- Moving coordinates should never cause unrelated readouts to be fetched.
function GetCurrentMapContinent()return 1 end
function GetCurrentMapZone()return 1 end
function GetMapZones()return 'Tanaris' end
function GetPlayerMapPosition()
 if checkRates and coordsAt then assert(time-coordsAt>=.25)end
 coordsAt=time;return .25+(time%25)/100,.45
end
table.insert(b.rows[1],{anchor='left',id='coords'})
B.Refresh();tick(1);tick(1)
local originalRead,reads=B.Read,{}
B.Read=function(w,...)reads[w.id]=(reads[w.id] or 0)+1;return originalRead(w,...)end
for i=1,6000 do tick(1/60)end
assert(reads.coords>350 and reads.coords<=400 and not reads.performance and not reads.clock and not reads.bags)
B.Read=originalRead
do
 local originalDraw=B.Draw
 checkRates=true
 for _,values in ipairs({{99,99},{98,99},{99,100}})do
  fps=values[1]
  B.Refresh();tick(2);tick(2)
  local draws={}
  reads={}
  B.Draw=function(panel,...)draws[panel]=(draws[panel] or 0)+1;return originalDraw(panel,...)end
  B.Read=function(w,...)reads[w.id]=(reads[w.id] or 0)+1;return originalRead(w,...)end
  local beforeFPS,beforeNet,subscriptions=fpsCalls,netCalls,driver.eventChanges
  for i=1,3600 do
   fps=values[math.floor((i-1)/60)%2+1]
   tick(1/60)
  end
  B.Draw,B.Read=originalDraw,originalRead
  print(('FPS %d/%d: draws %d/%d, Bags %d, Coordinates %d, Performance %d'):format(
   values[1],values[2],draws[p] or 0,draws[q] or 0,reads.bags or 0,reads.coords or 0,reads.performance or 0))
  assert(not draws[q] and not reads.bags,'FPS width changes must leave unrelated bars and Bags alone')
  assert((draws[p]~=nil)==(values[2]==100))
  assert(driver.eventChanges==subscriptions,'width changes with the same widgets must preserve subscriptions')
  assert(reads.coords>200 and reads.coords<=240)
  assert(fpsCalls-beforeFPS<=60 and netCalls-beforeNet<=12)
 end
 checkRates=false
end
table.remove(b.rows[1]);B.Refresh()
do
 local original,previous=b.rows[1],GetNumFriends
 local side=d.bars[2]
 local sideRow=side.rows[1]
 side.rows[1]={{id='menu',anchor='left'}}
 local rosterReads,online=0,12
 function GetNumFriends()rosterReads=rosterReads+1;return online,online end
 b.rows[1]={{id='performance',anchor='left',value='fps',display='value'},
  {id='friends',anchor='left',label='Roster',display='text'},
  {id='menu',anchor='right',display='icon'}}
 fps=100;tick(2);B.Refresh()
 UIParent:SetSize(216,720);fire('DISPLAY_SIZE_CHANGED');tick(.1)
 assert(p.pool[2].e.more[1].w==b.rows[1][2] and not driver.events.FRIENDLIST_UPDATE)
 rosterReads=0;online=10;fire('FRIENDLIST_UPDATE');tick(.1)
 assert(rosterReads==0)
 fps=99;tick(2)
 assert(p.pool[2].e.text=='Roster 10' and rosterReads==1 and driver.events.FRIENDLIST_UPDATE,
  'shrinking FPS must restore the overflowed widget with a single current read')
 fps=100;tick(2)
 assert(p.pool[2].e.more[1].w==b.rows[1][2] and not driver.events.FRIENDLIST_UPDATE)
 UIParent:SetSize(1280,720);fire('DISPLAY_SIZE_CHANGED');tick(.1)
 assert(p.pool[2].e.text=='Roster 10' and driver.events.FRIENDLIST_UPDATE)
 b.rows[1][2].display='iconText'
 UIParent:SetSize(216,720);fire('DISPLAY_SIZE_CHANGED');tick(.1)
 assert(p.pool[2].e.collapsed and p.pool[2].icon:IsShown() and not p.pool[2].name:IsShown())
 UIParent:SetSize(1280,720);fire('DISPLAY_SIZE_CHANGED');tick(.1)
 assert(not p.pool[2].e.collapsed and p.pool[2].name:IsShown())
 b.rows[1]=original;side.rows[1]=sideRow;GetNumFriends=previous;B.Refresh()
end
do
 local original=b.rows[1]
 b.rows[1]={{id='performance',anchor='left'},{id='coords',anchor='right'}}
 b.hover=true;x,y=600,350
 local beforeFPS,beforeNet,beforeCoords=fpsCalls,netCalls,coordsAt
 B.Refresh();tick(6)
 assert(not p:IsShown() and fpsCalls==beforeFPS and netCalls==beforeNet and coordsAt==beforeCoords)
 x,y=600,719;tick(.1);tick(.15)
 assert(p:IsShown() and fpsCalls==beforeFPS+1 and netCalls==beforeNet+1 and coordsAt>beforeCoords)
 tick(.1)
 assert(fpsCalls==beforeFPS+1 and netCalls==beforeNet+1)
 b.rows[1]=original;b.hover=false;B.Refresh()
end
b.size='full';B.Refresh()
assert(p.count==1 and p:GetHeight()==38 and p.pool[1].e.iconSize==24 and B.rect.TOP==40)
assert(p.pool[4].e.text=='Gadgetzan · Tanaris')
b.size='compact';B.Refresh()
b.rows[1][4].value='subzone';B.Refresh();assert(B.readable)
b.rows[1][4].display='icon';B.Refresh();assert(not B.readable)
b.rows[1][4].display=nil
b.theme='glass';B.Refresh();assert(p.sheen:IsShown())
b.theme='laurel';B.Refresh();assert(p.relief[1]:IsShown() and not p.sheen:IsShown())
local left=d.bars[2]
for _,theme in ipairs({'rock','marble','parchment','tooltip'})do
 b.theme=theme;B.CopyStyle(left,b);B.Refresh()
 assert(B.ImportBars(B.ExportBars(d.bars))[1].theme==theme)
 if theme=='tooltip' then
  assert(not p.relief[1]:IsShown() and p.bg.texture:find('Tooltip'))
 else
  local tile=p.relief[1]
  assert(tile.uv[2]==p.relief[2].uv[1] and #q.relief[1].uv==8)
  local ratio=(tile.uv[2]-tile.uv[1])*(theme=='parchment' and 2 or 1)/(tile.uv[4]-tile.uv[3])
  assert(math.abs(ratio-tile:GetWidth()/tile:GetHeight())<.001)
 end
end
for _,art in ipairs({'wood','silver','dwarf','lion','gryphon','stone','steel'})do
 b.theme='atlas';b.art=art;B.CopyStyle(left,b);B.Refresh()
 assert(p.relief[1].texture:find('WorldMap') and p.relief[1].uv[3]>p.relief[1].uv[4])
 assert(p.art[1].uv[1]<p.art[1].uv[2] and p.art[2].uv[1]>p.art[2].uv[2])
 assert(not q.art[1]:IsShown() and q.art[2]:IsShown() and #q.relief[1].uv==8)
 if art=='dwarf' or art=='lion' then
  for _,figure in ipairs({p.art[1],q.art[2]})do
   assert(math.abs(figure:GetWidth()/figure:GetHeight()-128/(art=='lion' and 86 or 76))<.001)
  end
 end
 assert(B.ImportBars(B.ExportBars(d.bars))[1].art==art)
end
b.edge='BOTTOM';left.edge='RIGHT';b.art='silver';B.CopyStyle(left,b);B.Refresh()
assert(p.art[1].uv[3]>p.art[1].uv[4] and p.relief[1].uv[3]<p.relief[1].uv[4])
assert(q.art[1]:IsShown() and not q.art[2]:IsShown() and q.art[1].uv[1]>q.art[1].uv[2])
b.edge='TOP';left.edge='LEFT';b.art='none';left.art='none';left.theme='storm'
b.theme='storm';B.Refresh();assert(not p.relief[1]:IsShown())
assert(not p.art[1]:IsShown() and not q.art[1]:IsShown())
for i=1,q.used do assert(q.pool[i].e.mode=='icon')end
do
 local previous=d.bars
 local moving=bar('TOP','normal')
 moving.rows[1]={{id='bags',anchor='left'}}
 d.bars={moving}
 local bg,sheen,firstTile=p.bg,p.sheen,p.relief[1]
 local function near(actual,expected)
  assert(math.abs(actual-expected)<.0001,('%s ~= %s'):format(actual,expected))
 end
 for _,edge in ipairs({'TOP','LEFT','BOTTOM','RIGHT','TOP'})do
  if moving.edge~=edge then assert(B.MoveBar(moving,edge))end
  local vertical=edge=='LEFT'or edge=='RIGHT'
  local atStart=edge=='TOP'or edge=='LEFT'
  local outer,inside=5,9
  if edge=='TOP'or edge=='RIGHT'then outer,inside=9,5 end
  moving.theme,moving.opacity,moving.art='glass',.8,'none'
  B.Refresh()
  assert(B.panels[1]==p and p.bar==moving and p.bg==bg and p.sheen==sheen)
  assert(sheen:IsShown() and not firstTile:IsShown())
  local axis=vertical and 'HORIZONTAL'or 'VERTICAL'
  assert(bg.gradient[1]==axis and sheen.gradient[1]==axis)
  local h=B.sizes[moving.size]
  local band=math.floor(h*.48)
  local offset=atStart and h-band or 0
  assert(sheen.point[2]==p and sheen.point[4]==(vertical and offset or 0)
    and sheen.point[5]==(vertical and 0 or -offset),'Glass highlight must sit on the play-area side at '..edge)
  assert(sheen.width==(vertical and band or p.span) and sheen.height==(vertical and p.span or band))
  near(bg.gradient[outer],.8*.68*.88);near(bg.gradient[inside],.8*.68*.16)
  near(sheen.gradient[outer],.8*.68*.05);near(sheen.gradient[inside],.8*.68*.27)
  local reserved=B.rect
  moving.opacity=.4;B.RefreshOpacity()
  near(bg.gradient[outer],.4*.68*.88);near(sheen.gradient[inside],.4*.68*.27)
  assert(B.rect==reserved)
  moving.opacity=0;B.RefreshOpacity()
  assert(bg.gradient[outer]==0 and bg.gradient[inside]==0 and sheen.gradient[outer]==0 and sheen.gradient[inside]==0)
  moving.opacity=.6;B.RefreshOpacity()
  local bgWrites,sheenWrites,frames=bg.styleWrites,sheen.styleWrites,#drivers
  B.Dirty('bags');tick(2)
  assert(bg.styleWrites==bgWrites and sheen.styleWrites==sheenWrites and #drivers==frames)

  for _,theme in ipairs({'laurel','atlas','rock','marble','parchment'})do
   moving.theme,moving.intensity=theme,.5;B.Refresh()
   assert(p.relief[1]==firstTile and firstTile:IsShown() and not sheen:IsShown())
   local artAlpha=.6
   if theme=='laurel'then artAlpha=artAlpha*.5*.65 end
   near(firstTile.color[4],artAlpha)
   local uv=firstTile.uv
   local startUV,endUV=uv[3],uv[4]
   if vertical then startUV,endUV=uv[2],uv[6]end
   if theme=='laurel'or theme=='atlas'then
    local outsideUV,insideUV=startUV,endUV
    if not atStart then outsideUV,insideUV=endUV,startUV end
    near(outsideUV,theme=='laurel'and 1 or 255/256)
    near(insideUV,theme=='laurel'and 0 or 228/256)
   else
    near(startUV,.5-h/256);near(endUV,.5+h/256)
   end
   local reliefWrites=firstTile.styleWrites
   tick(.25)
   assert(firstTile.styleWrites==reliefWrites)
  end
  for _,theme in ipairs({'native','tooltip'})do
   moving.theme,moving.art=theme,'lion'
   B.Refresh()
   assert(not bg.gradient and not sheen:IsShown() and not firstTile:IsShown())
   near(bg.color[4],.6)
   for _,figure in ipairs(p.art)do assert(figure:IsShown() and figure.uv[3]<figure.uv[4])end
  end
 end
 d.bars=previous;B.Refresh()
end
locked=true;fire('PLAYER_REGEN_DISABLED')
assert(p:IsShown() and not p.mouse and not p.pool[1].mouse)
tick(.26);assert(math.abs(p.alpha-.5)<.01)
local progress=p.alpha
locked=false;fire('PLAYER_REGEN_ENABLED');assert(p.alpha==progress and p.mouse)
tick(.06);assert(p.alpha>progress and p.alpha<1)
tick(.4);assert(p.alpha==1)
locked=true;fire('PLAYER_REGEN_DISABLED');tick(.54);assert(not p:IsShown() and not q:IsShown())
locked=false;fire('PLAYER_REGEN_ENABLED');tick(.22);assert(math.abs(p.alpha-.5)<.01)
tick(.23);assert(p.alpha==1)
E.ReducedMotion=function()return true end
locked=true;fire('PLAYER_REGEN_DISABLED');assert(not p:IsShown())
locked=false;fire('PLAYER_REGEN_ENABLED');assert(p:IsShown() and p.alpha==1)
E.ReducedMotion=nil
b.combat='dim';left.combat=false;B.Refresh()
local reserved=B.rect
B.RefreshOpacity()
assert(B.rect==reserved)
local shared=assert(B.ImportBars(B.ExportBars({b,left})))
assert(shared[1].combat=='dim' and shared[2].combat==false)
locked=true;fire('PLAYER_REGEN_DISABLED');tick(.26)
assert(math.abs(p.alpha-.6)<.01 and q.alpha==1)
tick(.28);assert(p:IsShown() and p.mouse and p.alpha==.2 and q.alpha==1)
locked=false;fire('PLAYER_REGEN_ENABLED');tick(.22);assert(math.abs(p.alpha-.6)<.01)
tick(.23);assert(p.alpha==1 and B.rect==reserved)
b.combat=true;left.combat=true
b.hover=true;b.reserve=false;B.Refresh()
assert(not p:IsShown()and B.rect.TOP==0)
x,y=250,719;tick(.1);tick(.15);assert(p:IsShown() and B.readable)
tick(.11);assert(p.alpha>0 and p.alpha<1)
tick(.12);assert(p.alpha==1)
x,y=350,250;tick(.1);tick(.35);tick(.12);assert(p:IsShown() and p.alpha<1 and p.alpha>0 and not p.mouse)
x,y=250,710;tick(.05);assert(p.mouse and p.alpha>0)
tick(.3);assert(p.alpha==1)
x,y=350,250;tick(.1);tick(.35);tick(.3);assert(not p:IsShown() and not B.readable)
B.SetEditing(true);assert(p:IsShown() and B.readable)
function IsShiftKeyDown()return true end
B.UpdateEditor=noop
x,y=640,2
B.BeginDrag(p.pool[1]);B.InteractTick(time);B.EndDrag()
assert(b.edge=='BOTTOM' and b.rows[1][1].id=='bags')
local bottom=B.panels[1]
x,y=640,718
B.BeginDrag(bottom);B.InteractTick(time);B.EndDrag()
assert(b.edge=='TOP')
x,y=350,250
B.SetEditing(false);assert(not p:IsShown())
B.SetCustomizing(true);tick(.3);assert(p:IsShown() and not B.Editing())
x,y=640,2
B.BeginDrag(p.pool[1]);B.InteractTick(time);B.EndDrag()
assert(b.edge=='BOTTOM')
x,y=640,718
B.BeginDrag(B.panels[1]);B.EndDrag()
assert(b.edge=='TOP')
B.SetCustomizing(false);tick(.3);assert(not p:IsShown())
b.hover=false;b.dual=false
for _,mode in ipairs({'icon','iconValue','iconText','value','text','label'})do
 b.display=mode
 B.Refresh();tick(1)
 for i=1,p.used do assert(p.pool[i].e.mode==mode)end
end
local pending=false
function HasNewMail()return pending end
b.rows[1]={{id='mail',anchor='left'}}
B.Refresh()
local tile=p.pool[1]
local empty=tile.e.path
assert(tile.e.mode=='icon' and tile.e.text=='' and not tile.count)
pending=true;fire('UPDATE_PENDING_MAIL');tick(.1)
assert(tile.e.path~=empty and tile.count:IsShown() and tile.count.text=='1+')
function GetInboxNumItems()return 3,3 end
function GetInboxHeaderInfo(i)return nil,nil,'Sender','Subject',nil,nil,nil,nil,i==1 end
fire('MAIL_INBOX_UPDATE');tick(.1)
assert(tile.count.text=='2')
function GetInboxNumItems()return 3,7 end
fire('MAIL_INBOX_UPDATE');tick(.1)
assert(tile.count.text=='2+')
b.rows[1][1].display='text';B.Refresh()
assert(not tile.count:IsShown() and tile.e.text=='Unread mail')
b.rows[1][1].display=nil;B.Refresh()
pending=false;fire('UPDATE_PENDING_MAIL');tick(.1)
assert(tile.e.path==empty and not tile.count:IsShown())
-- Exercise the real tray click handlers, including recycled rows.
for name in ('SetBackdrop SetBackdropColor SetBackdropBorderColor EnableMouseWheel SetHighlightTexture SetWidth'):gmatch('%S+')do frame[name]=noop end
function frame:GetLeft()return 0 end
function frame:GetTop()return 720 end
GameTooltip={IsOwned=function()return false end}
local clicked,context,selected=0
B.Tray=function()return {{label='Character',click=function()clicked=clicked+1 end}}end
B.Context=function(_,_,_,w)context=w end
B.OpenSettings=function(_,_,w)selected=w end
b.rows[1]={{id='menu',anchor='left'}}
B.Refresh()
B.Enter(tile);B.InteractTick(time+.25)
local tray
for _,f in ipairs(drivers)do if f.buttons and f.list then tray=f end end
local row=tray.buttons[1]
row.scripts.OnClick(row,'RightButton')
assert(context==b.rows[1][1] and clicked==0)
B.Enter(tile);B.InteractTick(time+.25)
row.scripts.OnClick(row,'LeftButton')
assert(clicked==1)
B.SetEditing(true)
local overflowBag={id='bags',anchor='left'}
tile.e={more={{w=overflowBag}}}
B.Activate(tile,'LeftButton')
row.scripts.OnClick(row,'LeftButton')
assert(selected==overflowBag)
B.SetEditing(false)
d.enabled=false;B.Refresh()
assert(not p:IsShown()and not driver.scripts.OnUpdate)
local imported=assert(B.ImportBars(sharedCode))[1]
assert(imported.combat=='dim' and imported.rows[1][1].lowOnly==false and imported.rows[1][2].hidden==true,
 'whole-bar sharing must keep explicitly visible Durability and hidden Gold')
do
 -- The sharing transaction drives the same runtime used by the rendering fixtures.
 SlashCmdList={}
 dofile('epoch-mods-profiles.lua')
 dofile('epoch-mods-layout-sharing.lua')
 local character={stormbar=d,bags={overrides={localItem=true}},automation={enabled=true},
  interface={actionLayout={localBinding='SHIFT-B'}}}
 local db={characters={['Tester - Fixture']=character}}
 E.Settings=function(module)
  local profile=E.ResolveProfileSettings(db,'Tester - Fixture',character)
  profile[module]=profile[module]or{}
  return profile[module]
 end
 E.CPA.ApplyNow=function(module)assert(module=='stormbar');B.ApplySettings()end
 local S=E.LayoutSharing
 local diagnostics={}
 E.CountSample=function(key)diagnostics[key]=(diagnostics[key]or 0)+1 end
 x,y=600,350
 for _,state in ipairs({'visible','hover','combat'})do
  local hover=state=='hover'
  local receiver=bar('TOP','compact')
  receiver.hover=hover
  receiver.rows[1]={{id='bags',anchor='left'}}
  d.enabled=true;d.bars={receiver};B.Refresh()
  local originalReads=diagnostics.barRead
  sharedBar.hover=hover
  local transfer='SUIL2:stormbar;stormbar.bars='..B.ExportBars({sharedBar})
  if state=='combat'then locked=true;fire('PLAYER_REGEN_DISABLED');tick(1)end
  local preview=assert(S.Preview(transfer))
  assert(d.bars[1]==receiver and (not p:IsShown())==(state~='visible'))
  if state=='combat'then
   assert(not S.Apply(preview) and d.bars[1]==receiver and not S.CanUndo())
   locked=false;fire('PLAYER_REGEN_ENABLED');tick(1)
  end
  assert(S.Apply(preview))
  if hover then
   assert(not p:IsShown() and diagnostics.barRead==originalReads and not driver.events.UPDATE_INVENTORY_DURABILITY)
   x,y=600,719;tick(.1);tick(.15);tick(.25)
   assert(diagnostics.barRead==originalReads+1 and driver.events.UPDATE_INVENTORY_DURABILITY)
  end
  assert(p:IsShown() and p.used==1 and p.pool[1].e.w.id=='durability' and not driver.events.PLAYER_MONEY)
  assert(diagnostics.barDraw>0 and diagnostics.barRead>0)
  if state=='combat'then
   locked=true;fire('PLAYER_REGEN_DISABLED');tick(1)
   assert(p:IsShown() and p.alpha==.2 and not S.Undo() and S.CanUndo())
   locked=false;fire('PLAYER_REGEN_ENABLED');tick(1)
  end
  character.bags.overrides.localItem=state
  character.automation.enabled=false
  character.interface.actionLayout.localBinding='ALT-B'
  x,y=600,350
  assert(S.Undo() and d.bars[1].rows[1][1].id=='bags' and (not p:IsShown())==hover)
  assert(character.bags.overrides.localItem==state and character.automation.enabled==false
   and character.interface.actionLayout.localBinding=='ALT-B')
 end
end
print('PASS: StormBar layout, drag order, bounded sharing, real widget render, visibility and combat')
do
 local xp={id='xp',anchor='left',track='barLine',display='icon'}
 local rep={id='reputation',anchor='center',track='fill'}
 local db=B.DB()
 local a=bar('TOP','compact')
 db.enabled=true;db.bars={a};a.rows={{xp,rep},{}}
 local current,bonus,max,reads,watched=250,180,1000,0,4500
 function UnitXP()reads=reads+1;return current end
 function GetXPExhaustion()return bonus end
 function UnitXPMax()return max end
 function GetWatchedFactionInfo()if watched then return 'Town',5,3000,9000,watched end end
 for _,edge in ipairs(B.edges)do
  a.edge=edge
  for _,size in ipairs({'compact','normal','full'})do
   a.size=size;B.Refresh()
   local meter=p.progress
   assert(meter.owner.w==xp and meter.value:IsShown()and meter.rest:IsShown())
   local span=p.vertical and meter.value.height or meter.value.width
   assert(span==math.floor(p.span*.25+.5)and meter.rested==.43)
   assert((p.vertical and meter.value.width or meter.value.height)==2)
   assert(p.pool[2].progress.amount==.25 and p.pool[2].progress.style=='fill')
  end
 end
 local count=#drivers
 reads=0;current=251;bonus=900
 fire('PLAYER_XP_UPDATE');tick(.05)
 assert(reads==1 and p.progress.rested==1 and p.progress.amount==.251,'update even when the label stays the same')
 bonus=0;fire('UPDATE_EXHAUSTION');tick(.05)
 assert(not p.progress.rest:IsShown()and #drivers==count)
 current,max=0,0;fire('PLAYER_LEVEL_UP');tick(.05)
 assert(p.progress.amount==.25 and p.progress.tint=='reputation')
 watched=6000;fire('UPDATE_FACTION');tick(.05)
 assert(p.progress.amount==.5 and p.pool[2].progress.amount==.5)
 watched=nil;fire('UPDATE_FACTION');tick(.05)
 assert(not p.progress.rail:IsShown()and not p.pool[2].progress.value:IsShown())
 watched=4500
 B.SetTrack(a.rows[1],rep,'barFill')
 assert(xp.track=='line')
 B.Refresh()
 assert(p.progress.owner.w==rep and p.pool[1].progress.owner.w==xp)
 local token=B.ExportBars({a})
 assert(token:sub(1,2)=='3:' and B.ImportBars(token)[1].rows[1][2].track=='barFill')
 assert(not B.ImportBars(token:gsub(',line',',barLine')))
 assert(not B.ImportBars(token:gsub('1xp,','1gold,')))
 assert(not B.ImportBars(token:gsub('barFill','invalid')))
 xp.track,rep.track=nil,nil;B.Refresh()
 assert(not p.progress.rail:IsShown()and not p.pool[1].progress.rail:IsShown())
 assert(B.ExportBars({a}):sub(1,2)=='2:')
end
print('PASS: StormBar tracks, four edges, three sizes, rested XP, capped reputation, widget pooling and safe sharing')

do
 local a=bar('TOP','compact')
 local xp={id='xp',anchor='left',track='line'}
 d.bars={a};a.rows[1]={xp}
 local portrait,calls='Portrait1',0
 local function paintPortrait(texture,unit)
  assert(unit=='player' and texture:GetTexture()==nil)
  calls=calls+1
  if portrait then texture:SetTexture(portrait)end
 end
 SetPortraitTexture=paintPortrait
 function UnitXP()return 200 end
 function UnitXPMax()return 1000 end

 -- Both saved layouts and fresh tiles pick up the default. Sharing keeps stable icon keys.
 local imported=assert(B.ImportBars(B.ExportBars({a})))[1].rows[1][1]
 assert(imported.icon==nil and select(6,B.Read(imported,a))=='portrait')
 for _,choice in ipairs({'lettering','sparkle'})do
  xp.icon=choice
  assert(B.ImportBars(B.ExportBars({a}))[1].rows[1][1].icon==choice)
 end
 xp.icon='unknown'
 assert(select(6,B.Read(xp,a))=='portrait' and not B.ImportBars(B.ExportBars({a})))
 for _,edge in ipairs({'TOP','LEFT'})do
  for _,size in ipairs({'compact','full'})do
   a.edge,a.size=edge,size
   local expected=size=='compact'and 14 or 24
   for _,choice in ipairs({'portrait','lettering','sparkle'})do
    xp.icon=choice~='portrait'and choice or nil
    B.Refresh()
    local t=p.pool[1]
    assert(t.icon:IsShown()and t.icon.width==expected and t.icon.height==expected)
    assert(t.progress.amount==.2 and t.progress.value:IsShown())
    if choice=='portrait'then
     assert(t.icon:GetTexture()==portrait and t.icon.uv[1]==0 and t.icon.uv[2]==1)
    elseif choice=='lettering'then
     assert(t.iconLettering:IsShown()and t.iconLettering.text=='XP')
     assert(t.iconLettering:GetStringWidth()<=expected)
    else
     assert(t.icon:GetTexture()==B.widgets.xp.icon and not t.iconLettering:IsShown())
     assert(t.icon.uv[1]==.07 and t.icon.color[1]==1)
    end
   end
  end
 end

 xp.icon=nil;a.edge='TOP';B.Refresh()
 local t=p.pool[1]
 local before,entry=calls,t.e
 assert(driver.events.UNIT_PORTRAIT_UPDATE and driver.events.UNIT_MODEL_CHANGED)
 fire('UNIT_PORTRAIT_UPDATE','target');tick(.05)
 fire('PLAYER_XP_UPDATE','player');tick(.05)
 assert(calls==before)
 portrait='Portrait2';fire('UNIT_PORTRAIT_UPDATE','player');tick(.05)
 assert(t.icon:GetTexture()==portrait and calls==before+1 and t.e==entry)
 portrait=nil;fire('UNIT_MODEL_CHANGED','player');tick(.05)
 assert(t.iconLettering:IsShown()and t.icon:GetTexture()~='Portrait2')
 portrait='Portrait3';fire('UPDATE_SHAPESHIFT_FORM');tick(.05)
 assert(t.icon:GetTexture()==portrait and not t.iconLettering:IsShown())
 SetPortraitTexture=nil;B.Refresh()
 assert(t.iconLettering:IsShown())
 SetPortraitTexture=paintPortrait
 function UnitIsVisible()return false end
 before=calls;B.Refresh()
 assert(calls==before and t.iconLettering:IsShown())
 UnitIsVisible=nil
 xp.icon='sparkle'
 t.icon.SetTexture=function(self,path)
  frame.SetTexture(self,path~=B.widgets.xp.icon and path or nil)
 end
 B.Refresh()
 assert(t.iconLettering:IsShown()and not driver.events.UNIT_PORTRAIT_UPDATE)
 t.icon.SetTexture=nil
 xp.icon=nil

 xp.display='text';B.Refresh()
 assert(not t.icon:IsShown()and not t.iconLettering:IsShown()and t.name:IsShown())
 assert(t.progress.value:IsShown()and not driver.events.UNIT_PORTRAIT_UPDATE)

 xp.display='icon';a.size='compact'
 a.rows[1]={{id='bags',anchor='left',display='icon'},{id='gold',anchor='left',display='icon'},xp}
 UIParent:SetSize(85,720);B.Refresh()
 local overflow=p.pool[p.used]
 assert(overflow.e.more[#overflow.e.more].w==xp and driver.events.UNIT_PORTRAIT_UPDATE)
 B.Activate(overflow,'LeftButton')
 local preview=tray.buttons[#tray.list]
 assert(preview.item.w==xp and preview.icon:GetTexture()==portrait)
 portrait='Portrait4';fire('UNIT_PORTRAIT_UPDATE','player');tick(.05)
 assert(preview.icon:GetTexture()==portrait)
 UIParent:SetSize(1280,720);B.Refresh()
end
print('PASS: XP icon modes, sharing, fallback, portrait events, text and progress, and overflow')

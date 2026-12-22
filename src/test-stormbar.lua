assert(_VERSION=='Lua 5.1')
local d,drivers,time,locked,x,y={}, {},0,false,0,0
local E={Settings=function()return d end,CPA={Font=function(f,n)f.font=n end,RegisterModule=function(id,b,s)assert(id=='stormbar'and s.sections)end}}
EpochModsStormscion=E
function GetTime()return time end
function InCombatLockdown()return locked end
function UnitAffectingCombat()return locked end
function GetCursorPosition()return x,y end
function wipe(t)for k in pairs(t)do t[k]=nil end end
local function noop()end
local frame={}
function frame:SetScript(k,v)self.scripts[k]=v end
function frame:RegisterEvent(k)self.events[k]=true end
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
function frame:SetGradientAlpha(...)self.gradient={...}end
function frame:SetTexCoord(...)self.uv={...}end
function frame:SetTexture(path)self.texture=path end
function frame:SetAlpha(a)self.gradient=nil;self.alpha=a end
function CreateFrame()
 local f=setmetatable({events={},scripts={}},{__index=frame});drivers[#drivers+1]=f;return f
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
load('view');load('interact')
B.CloseEditor=noop;B.RestoreEdges=noop
B.ApplyEdges=function(rect,zone,bags,menu)B.rect=rect;B.readable=zone end
function GetZoneText()return 'Tanaris'end
function GetSubZoneText()return 'Gadgetzan'end
function GetRealZoneText()return 'Tanaris'end
function GetMinimapZoneText()return 'Gadgetzan'end
function GetGameTime()return 19,15 end
function GetMoney()return 617153 end
function GetFramerate()return 60 end
function GetNetStats()return 0,0,84 end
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
local function fire(event)driver.scripts.OnEvent(driver,event)end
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
local remaining=20
function GetInventoryItemDurability(slot)if slot==5 then return remaining,100 end end
B.Refresh();tick(.1);assert(p.used==7)
remaining=19;fire('UPDATE_INVENTORY_DURABILITY');tick(.1);assert(p.used==8)
remaining=100;fire('PLAYER_EQUIPMENT_CHANGED');tick(.1);assert(p.used==7)
B.SetCustomizing(true);tick(.1);assert(p.used==8)
B.SetCustomizing(false);tick(.1);assert(p.used==7)
repair.lowOnly=false;B.Refresh();tick(.1);assert(p.used==8)
GetInventoryItemDurability=durability
table.remove(b.rows[1]);B.Refresh()
-- Moving coordinates should never cause unrelated readouts to be fetched.
function GetCurrentMapContinent()return 1 end
function GetCurrentMapZone()return 1 end
function GetMapZones()return 'Tanaris' end
function GetPlayerMapPosition()return .25+(time%25)/100,.45 end
table.insert(b.rows[1],{anchor='left',id='coords'})
B.Refresh();tick(1);tick(1)
local originalRead,reads=B.Read,{}
B.Read=function(w,...)reads[w.id]=(reads[w.id] or 0)+1;return originalRead(w,...)end
for i=1,6000 do tick(1/60)end
assert(reads.coords>350 and reads.coords<=400 and not reads.performance and not reads.clock and not reads.bags)
B.Read=originalRead
table.remove(b.rows[1]);B.Refresh()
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
print('PASS: StormBar layout, drag order, bounded sharing, real widget render, visibility and combat')

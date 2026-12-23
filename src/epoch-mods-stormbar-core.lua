local E=EpochModsStormscion
local B={widgets={},order={},sizes={compact=19,normal=25,full=38},edges={'TOP','BOTTOM','LEFT','RIGHT'}}
E.StormBar=B
B.Replacements={
 {key='replaceZone',label='Replace minimap zone title',tooltip='Needs a readable Zone on a horizontal bar.'},
 {key='hideBags',label='Hide native backpack button',tooltip='Bind a bag key or show Bags on a persistent bar.'},
 {key='hideMenu',label='Replace game menu shortcut',tooltip='Show Menu on a persistent bar.'},
}
local function row(left,middle,right)
 local t={}
 for i,items in ipairs({left,middle,right})do
  for id in items:gmatch('%S+')do t[#t+1]={id=id,anchor=({'left','center','right'})[i]}end
 end
 return t
end
function B.NewBar(edge,size)
 local side=edge=='LEFT'or edge=='RIGHT'
 local first=side and row('storm quests','bags gear','friends menu')or row('bags gold gear','zone','performance clock menu')
 return {enabled=true,edge=edge or'TOP',size=size or'compact',theme='storm',art='none',opacity=.95,
  gap=4,combat=true,hover=false,reserve=true,display='iconValue',
  rows={first,{}}}
end
local styleFields={'theme','art','intensity','opacity'}
function B.CopyStyle(bar,source)
 if source then for _,key in ipairs(styleFields)do bar[key]=source[key] end end
 return bar
end
-- Retain legacy widgets when collapsing double rows and stacked bars.
function B.NormalizeBars(bars)
 local seen={}
 local i=1
 while i<=#bars do
  local bar=bars[i]
  local first=seen[bar.edge]
  if not B.sizes[bar.size]then bar.size='normal'end
  bar.rows=bar.rows or {}
  bar.rows[1]=bar.rows[1]or{}
  if bar.dual then
   for _,w in ipairs(bar.rows[2]or{})do table.insert(bar.rows[1],w)end
  end
  bar.dual=nil;bar.rows[2]={}
  if first then
   if first.enabled==false and bar.enabled~=false then
    bars[first.index],bars[i]=bar,bars[first.index]
    first,bar=bar,first
    first.index=bar.index;bar.index=nil;seen[first.edge]=first
   end
   for _,w in ipairs(bar.rows[1])do
    if bar.enabled==false then w.hidden=true end
    table.insert(first.rows[1],w)
   end
   table.remove(bars,i)
  else
   seen[bar.edge]=bar;bar.index=i;i=i+1
  end
 end
 for _,bar in ipairs(bars)do bar.index=nil;B.CopyStyle(bar,bars[1])end
 return bars
end
function B.DB()
 local d=E.Settings('stormbar')
 if type(d.bars)~='table'then d.bars={B.NewBar()}end
 if not d.singleEdge then
  B.NormalizeBars(d.bars)
  d.singleEdge=true
 end
 if d.replaceZone==nil then d.replaceZone=true end
 if type(d.ignore)~='table'then d.ignore={}end
 return d
end
function B.Vertical(bar)return bar.edge=='LEFT'or bar.edge=='RIGHT'end
-- Keep a widget's text and icon choice orthogonal to its progress layer.
function B.BarTrack(style)return style=='barLine'or style=='barFill'end
function B.SetTrack(row,widget,style)
 if B.BarTrack(style)then
  for _,other in ipairs(row)do
   if other~=widget and B.BarTrack(other.track)then
    other.track=other.track=='barLine'and'line'or'fill'
   end
  end
 end
 widget.track=style
end
function B.CanPlace(bar,edge,size,swap,bars)
 if not B.sizes[size]then return false end
 for _,other in ipairs(bars or B.DB().bars)do
  if other~=bar and other~=swap and other.edge==edge then return false end
 end
 return true
end
function B.MoveBar(bar,edge,before)
 if not B.CanPlace(bar,edge,bar.size)then
  if not before or bar.edge==edge or not B.CanPlace(bar,edge,bar.size,before)or not B.CanPlace(before,bar.edge,before.size,bar)then return false end
  return 'swap'
 end
 if before==bar then return true end
 local bars=B.DB().bars
 for i,v in ipairs(bars)do if v==bar then table.remove(bars,i);break end end
 bar.edge=edge
 for i,v in ipairs(bars)do if v==before then table.insert(bars,i,bar);return true end end
 bars[#bars+1]=bar
 return true
end
function B.MoveWidget(src,w,dest,anchor,index)
 for i,x in ipairs(src)do
  if x==w then
   table.remove(src,i)
   if src==dest and i<index then index=index-1 end
   w.anchor=anchor
   if src~=dest then B.SetTrack(dest,w,w.track)end
   table.insert(dest,math.max(1,math.min(#dest+1,index)),w)
   return
  end
 end
end
function B.Stacks(db)
 local stacks,insets={},{}
 for _,edge in ipairs(B.edges)do stacks[edge]={};insets[edge]=0 end
 for _,bar in ipairs(db.bars)do
  local edge=bar.edge
  if bar.enabled~=false and stacks[edge]and not stacks[edge][1]and B.sizes[bar.size]then
   stacks[edge][1]=bar
   if bar.reserve~=false then insets[edge]=B.sizes[bar.size]+2 end
  end
 end
 return stacks,insets
end

-- Each measured entry has a preferred width and optionally a smaller variant.
-- Keep the center exact and reclaim the crowded side without touching the other.
local function trim(t)
 while t[1]and t[1].divider do table.remove(t,1)end
 while t[#t]and t[#t].divider do table.remove(t)end
end
local function span(t,gap)
 local s=0
 for i,e in ipairs(t)do s=s+e.width+(i>1 and gap or 0)end
 return s
end
local function shrink(t,limit,gap)
 local missing=span(t,gap)-limit
 if missing<=0 then return end
 for i=#t,1,-1 do
  local e=t[i]
  if e.small and e.width>e.small then
   missing=missing-e.width+e.small;e.width=e.small;e.collapsed=true
   if missing<=0 then break end
  end
 end
end
local function fit(t,limit,gap)
 trim(t)
 shrink(t,limit,gap)
 local overflow
 while #t>0 and span(t,gap)>limit do
  if not overflow then
   overflow={width=math.min(24,limit),more={}}
   t[#t+1]=overflow
  end
  if #t==1 then break end
  local i=#t-1
  if i>1 and t[i].w.id=='menu'then i=i-1 end
  local old=table.remove(t,i)
  if not old.divider and old.w.id~='space'then table.insert(overflow.more,1,old)end
 end
 if overflow then
  while #t>1 and t[#t-1].divider do table.remove(t,#t-1)end
  if #overflow.more==0 then table.remove(t)end
 end
 trim(t)
end
function B.Place(groups,length,gap)
 local a,m,z=groups.left,groups.center,groups.right
 local function demand()return 2*math.max(span(a,gap),span(z,gap))+span(m,gap)+2*gap end
 if demand()>length then gap=math.min(2,gap)end
 local side=math.max(span(a,gap),span(z,gap))
 if demand()>length then shrink(m,math.max(length*.32,length-2*(side+gap)),gap)end
 fit(m,math.max(24,length-2*(math.min(side,math.max(24,length*.25))+gap)),gap)
 local mid=span(m,gap)
 local limit=math.max(1,math.floor((length-mid)/2)-(mid>0 and gap or 0))
 fit(a,limit,gap);fit(z,limit,gap)
 local function place(t,x)
  for _,e in ipairs(t)do e.pos=math.floor(x+.5);x=x+e.width+gap end
 end
 place(a,0);place(m,(length-mid)/2);place(z,length-span(z,gap))
 return groups
end

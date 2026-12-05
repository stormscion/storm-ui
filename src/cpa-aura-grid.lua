-- Shared directional grid for tracker icons and opt-in native aura row layouts.
do
local E=EpochModsStormscion;local M=E.PlayerAuras
local function clamp(v,a,b,d)return math.max(a,math.min(b,tonumber(v)or d))end
local origins={{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'},
 {'BOTTOMLEFT','BOTTOMRIGHT'},{'TOPLEFT','TOPRIGHT'}}
function M.GridOrigin(growth,wrap)
 return origins[math.floor(clamp(growth,1,4,1))][math.floor(clamp(wrap,1,2,1))]
end
local function direction(h,s,legacy)
 local prefix=h.buff and'buff'or'debuff'
 local growth=math.floor(clamp(s[prefix..'Growth'],1,4,h.buff and 1 or 2))
 local wrap=math.floor(clamp(s[prefix..'Wrap'],1,2,legacy and h.buff and 2 or 1))
 return prefix,growth,wrap
end
function M.RowOrigin(h,s,legacy)
 local _,growth,wrap=direction(h,s,legacy)
 return M.GridOrigin(growth,wrap)
end
local function dimensions(count,size,per,gap,rowGap,horizontal)
 local main=math.min(math.max(count,1),per);local rows=math.max(1,math.ceil(count/per))
 local mainSize=main*size+(main-1)*gap;local crossSize=rows*size+(rows-1)*rowGap
 return horizontal and mainSize or crossSize,horizontal and crossSize or mainSize,main,rows
end
function M.LayoutGrid(h,count,s)
 local size=clamp(s.size,12,64,24);local per=math.floor(clamp(s.perLine,1,20,5));local gap=clamp(s.gap,0,20,2)
 local rowGap=clamp(s.rowGap,0,24,gap);local growth=clamp(s.growth,1,4,1);local wrap=clamp(s.wrap,1,2,1);local align=clamp(s.align,1,3,1)
 count=math.max(0,count)
 local horizontal=growth<=2
 local width,height,main,rows=dimensions(count,size,per,gap,rowGap,horizontal)
 if h.gridCount==count and h.gridSize==size and h.gridPer==per and h.gridGap==gap and h.gridRowGap==rowGap and h.gridGrowth==growth and h.gridWrap==wrap and h.gridAlign==align then return width,height end
 h.gridCount,h.gridSize,h.gridPer,h.gridGap,h.gridRowGap,h.gridGrowth,h.gridWrap,h.gridAlign=count,size,per,gap,rowGap,growth,wrap,align
 h:SetSize(width,height)
 for i=1,count do
  local row=math.floor((i-1)/per);local column=(i-1)%per;local n=math.min(per,count-row*per)
  local offset=(main-n)*(align==2 and .5 or align==3 and 1 or 0)
  local position=column+offset
  if growth==2 or growth==4 then position=main-1-position end
  local x,y
  if horizontal then x=position*(size+gap);y=(wrap==2 and row or rows-1-row)*(size+rowGap)
  else y=position*(size+gap);x=(wrap==1 and row or rows-1-row)*(size+rowGap)end
  local b=h.buttons[i];b:ClearAllPoints();b:SetPoint('BOTTOMLEFT',h,'BOTTOMLEFT',x,y);b:SetSize(size,size)
 end
 return width,height
end
local function rowGrid(h,s)
 local prefix,growth,wrap=direction(h,s)
 local align=s[prefix..'Align']or 1
 local customGap=tonumber(s[prefix..'Gap'])
 local gap=customGap or 2
 local rowGap=h.timerGap or 5
 local below=M.CountdownBelow(s)
 if growth>2 then gap=math.max(gap,below and rowGap or 0);rowGap=customGap or 5
 elseif customGap then rowGap=math.max(customGap,below and rowGap or 0)end
 return growth,wrap,align,gap,rowGap
end
function M.LegacyRowSize(h,s)
 local prefix,growth,wrap=direction(h,s,true)
 if growth==1 and wrap==(h.buff and 2 or 1)and (s[prefix..'Align']or 1)==1 and s[prefix..'Gap']==nil then
  return h.columns*(h.iconSize+2),math.ceil(h.limit/h.columns)*(h.iconSize+15)
 end
 return h:GetWidth(),h:GetHeight()
end
function M.RowFootprint(h,s)
 if not(h.limit and h.iconSize and h.columns)then return end
 local growth,_,_,gap,rowGap=rowGrid(h,s)
 return dimensions(h.limit,h.iconSize,h.columns,clamp(gap,0,20,2),clamp(rowGap,0,24,5),growth<=2)
end
function M.LayoutExistingGrid(h,s)
 local growth,wrap,align,gap,rowGap=rowGrid(h,s)
 local count=math.min(h.limit,h.visibleCount or 0)
 local width,height=M.LayoutGrid(h,count,{size=h.iconSize,perLine=h.columns,gap=gap,rowGap=rowGap,growth=growth,wrap=wrap,align=align})
 h.maxIconRowWidth=width;h.iconHeight=height
end
local schema=E.CPA.schemas.auras
for _,prefix in ipairs({'buff','debuff'})do
 local prefix=prefix
 local title=prefix=='buff'and'Buffs'or'Debuffs';local section
 for _,s in ipairs(schema.sections)do if s.title==title then section=s end end
 if section then
  local nextField=prefix=='buff'and 3 or 2
  local function add(key,label,kind,options,default,visible)
   local f={key=prefix..key,label=label,type=kind or'select',options=options,default=default,visible=visible}
   table.insert(section.fields,nextField,f);nextField=nextField+1
   return f
  end
  local function vertical()return(E.Settings('auras')[prefix..'Growth']or 1)>2 end
  add('Growth','Grow first','select',{'Right','Left','Up','Down'},prefix=='buff'and 1 or 2).tooltip=
   'Sets the direction from the first icon. For a top-left start, choose Right and set new rows to Down.'
  add('Wrap','New rows go','select',{'Down','Up'},1,function()return not vertical()end)
  add('Wrap','New columns go','select',{'Right','Left'},1,vertical)
  add('Align','Partial line alignment','select',{'Start','Center','End'},1)
 end
end
end

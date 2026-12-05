-- One compact, event-driven player debuff-type row. No timer or cooldown frames.
do
local types={
 {key='Poison',spell=2818,icon=[[Interface\Icons\Ability_Poisons]],color={0,.6,0}},
 {key='Magic',spell=527,icon=[[Interface\Icons\Spell_Holy_DispelMagic]],color={.2,.6,1}},
 {key='Curse',spell=1490,icon=[[Interface\Icons\Spell_Shadow_ChillTouch]],color={.6,0,1}},
 {key='Disease',spell=2944,icon=[[Interface\Icons\Spell_Shadow_DevouringPlague]],color={.6,.4,0}},
 {key='Physical',spell=772,icon=[[Interface\Icons\Ability_Gouge]],color={.9,.15,.1}},
}
local indices={Poison=1,Magic=2,Curse=3,Disease=4}
local active={}
local icons={}
local count=0
HUD.ResourceIconBadge=[[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]]
function HUD.ResourceIconSize(width,scale)
 scale=math.max(.01,scale)
 return math.max(18/scale,math.min(26/scale,width))
end
-- Legacy portrait masking includes the icon's baked rim. Sample the inset
-- artwork directly and form the circle with adjacent horizontal strips.
local stripCount=24
local iconInset=.08
local iconSpan=1-2*iconInset
local strips={}
for i=1,stripCount do
 local top,bottom=(i-1)/stripCount,i/stripCount
 local y=top+bottom-1
 local left=(1-math.sqrt(1-y*y))*.5
 strips[i]={left,top,bottom}
end
function HUD.PaintResourceIcon(cell,path,size,inset)
 inset=inset or 0
 local resized=cell.portraitSize~=size or cell.portraitInset~=inset
 local changed=cell.portraitPath~=path
 local show=not cell.portraitShown
 if not (resized or changed or show)then return end
 if not cell.portrait then cell.portrait={}end
 for i,region in ipairs(strips)do
  local strip=cell.portrait[i]
  if not strip then
   strip=cell:CreateTexture(nil,'ARTWORK');cell.portrait[i]=strip
   local left,top,bottom=unpack(region)
   strip:SetTexCoord(iconInset+left*iconSpan,1-iconInset-left*iconSpan,iconInset+top*iconSpan,iconInset+bottom*iconSpan)
  end
  if resized then
   local left,top,bottom=unpack(region)
   strip:ClearAllPoints()
   strip:SetPoint('TOPLEFT',cell,'TOPLEFT',inset+left*size,-inset-top*size)
   strip:SetPoint('BOTTOMRIGHT',cell,'TOPLEFT',inset+(1-left)*size,-inset-bottom*size)
  end
  if changed then strip:SetTexture(path)end
  if show then strip:Show()end
 end
 cell.portraitSize,cell.portraitInset,cell.portraitPath,cell.portraitShown=size,inset,path,true
end
function HUD.HideResourceIcon(cell)
 if not cell.portraitShown then return end
 for _,strip in ipairs(cell.portrait)do strip:Hide()end
 cell.portraitShown=false
end
local function statusIconArt(index)
 if not icons[index]then
  local info=types[index]
  local _,_,path=nativeGetSpellInfo(info.spell)
  icons[index]=path or info.icon
 end
 return icons[index]
end
function HUD.StatusIconSample(squares)
 local index=3 -- The Curse sample uses the same artwork as live status icons.
 return statusIconArt(index),squares and types[index].color or nil
end
local function scan()
 for i=1,5 do active[i]=nil end
 count=0
 if not UnitDebuff then return end
 local now=GetTime()
 for i=1,40 do
  local name,_,_,_,kind,_,expires=UnitDebuff('player',i)
  if not name then break end
  if not expires or expires==0 or expires>now then
   local index=indices[kind]or 5
   if not active[index]then active[index]=true;count=count+1;if count==5 then break end end
  end
 end
end
local function slot(row,index)
 local cell=row.cells[index]
 if cell then return cell end
 cell=CreateFrame('Frame',nil,row)
 cell.back=cell:CreateTexture(nil,'BACKGROUND')
 cell.back:SetAllPoints(cell)
 cell.art=cell:CreateTexture(nil,'ARTWORK')
 row.cells[index]=cell
 return cell
end
function HUD.PlaceStatusIcons(m,s)
 local row=m.statusIcons
 if not row or not row:IsShown()then return end
 local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
 local height=HUD.ReadoutHeight(m,s)
 local anchor,point,x,y=m.text,'TOP',0,-height-3/scale
 if height==0 then
  anchor,point,x,y=m.segments[1].bar,'BOTTOM',s.textX or 0,-4/scale
 end
 if row.anchor==anchor and row.anchorX==x and row.anchorY==y then return end
 row.anchor,row.anchorX,row.anchorY=anchor,x,y
 row:ClearAllPoints();row:SetPoint('TOP',anchor,point,x,y)
end
function HUD.UpdateStatusIcons(rescan)
 local m=meters.health
 if not m then return end
 local row=m.statusIcons
 local s=db.health
 local sample=preview or unlocked
 local show=db.enabled and s.enabled and s.textEnabled and db.statusIcons~=false and(not HUD.TimerLanes or HUD.TimerLanes.DisplayMode('icon')~='off')
 if rescan and not sample and show then scan()end
 if not show then
  if row then row:Hide()end
  return
 end
 local total=sample and 5 or count
 if total==0 then if row then row:Hide()end;return end
 if not row then
  row=CreateFrame('Frame',nil,m.visual);row.cells={};m.statusIcons=row
  row:SetFrameLevel(m.text:GetParent():GetFrameLevel())
 end
 local scale=m.root:GetScale()
 local effective=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or scale
 local size=HUD.ResourceIconSize(s.width,effective)
 local gap=math.max(1,1/scale)
 local edge=.65/scale
 local layout=row.total~=total or row.size~=size or row.scale~=scale
 if layout then
  row.total,row.size,row.scale=total,size,scale
  row:SetSize(total*size+(total-1)*gap,size)
 end
 local index=0
 for i,info in ipairs(types)do if sample or active[i]then
  index=index+1
  local cell=slot(row,index)
  local artwork=cell.statusType~=info.key or cell.squares~=db.statusIconSquares
  cell.statusType=info.key;cell.squares=db.statusIconSquares
  if layout then
   cell:ClearAllPoints();cell:SetPoint('CENTER',row,'CENTER',(index-(total+1)/2)*(size+gap),0)
   cell:SetSize(size,size)
  end
  if db.statusIconSquares then
   local art=cell.art
   if layout or artwork then
    art:ClearAllPoints();art:SetPoint('TOPLEFT',cell,'TOPLEFT',edge,-edge);art:SetPoint('BOTTOMRIGHT',cell,'BOTTOMRIGHT',-edge,edge)
   end
   if artwork then
    HUD.HideResourceIcon(cell)
    cell.back:SetTexture(0,0,0,.85);cell.back:Show()
    art:SetTexture(1,1,1,1);art:SetVertexColor(unpack(info.color));art:Show()
   end
  else
   if artwork then cell.back:Hide();cell.art:Hide()end
   HUD.PaintResourceIcon(cell,statusIconArt(i),size)
  end
  if not cell:IsShown()then cell:Show()end
 end end
 for i=index+1,#row.cells do if row.cells[i]:IsShown()then row.cells[i]:Hide()end end
 if not row:IsShown()then row:Show()end
 HUD.PlaceStatusIcons(m,s)
end
end

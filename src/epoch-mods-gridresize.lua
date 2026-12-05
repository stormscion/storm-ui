-- Runtime geometry for the current Grid2 profile. Never rewrite user sizes.
do
local E=EpochModsStormscion
local M={};E.GridFrameStyle=M
local function active()
 return Grid2 and Grid2.db and Grid2.db.profile.__stormscionPriestCompact
end
local function pet(frame)return E.GridPets and E.GridPets.IsPet and E.GridPets.IsPet(frame)end
local function dimensions(frame)
 local container=frame.container
 return math.max(1,container:GetWidth()),math.max(1,container:GetHeight())
end
local function backgroundBehindHealth(indicator,frame)
 local bar=frame['health-bar'];if not bar then return end
 -- This Grid2 version gives each multibar texture a higher-level child
 -- frame. Its opaque "background" therefore covers the HP foreground;
 -- a low sublayer cannot cross frame levels. Put it on the bar itself.
 for index,setup in ipairs(indicator.bars or{})do
  if setup.background or setup.sublayer==-1 then
   local texture=bar.myTextures and bar.myTextures[index+1]
   if texture then
    if texture:GetParent()~=bar then texture:SetParent(bar)end
    texture:SetDrawLayer('BACKGROUND',-1)
    if setup.background then texture:ClearAllPoints();texture:SetAllPoints(bar)end
   end
  end
 end
end
local function fitBars(frame)
 local health=frame['health-bar'];if not health then return end
 local w,h=dimensions(frame)
 local indicators=Grid2.indicators
 local hp=indicators['health-bar'];local power=indicators['power-bar']
 local powerHeight=not pet(frame)and power and math.min(h-1,math.max(0,power.dbx.height or h))or 0
 local hw,hh=math.min(w,hp.dbx.width or w),math.max(1,math.min(h-powerHeight,hp.dbx.height or h))
 if health:GetWidth()~=hw or health:GetHeight()~=hh then health:SetSize(hw,hh)end
 local bar=frame['power-bar']
 if bar and power and not pet(frame)then
  local pw,ph=math.min(w,power.dbx.width or w),math.max(1,powerHeight)
  if bar:GetWidth()~=pw or bar:GetHeight()~=ph then bar:SetSize(pw,ph)end
 end
end
local function outline(indicator,frame)
 local f=frame[indicator.name];if not f or not f.pieces then return end
 local n=math.max(.5,math.min(3,frame:GetWidth()/4,frame:GetHeight()/4))
 if indicator.name=='priest-aggro-border'then n=math.min(n*2,math.max(.5,(frame:GetHeight()-1)/2),math.max(.5,(frame:GetWidth()-1)/2))end
 f.epochEdgeThickness=n
 f:ClearAllPoints();f:SetPoint('TOPLEFT',frame,'TOPLEFT',0,0);f:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',0,0)
 for edge,t in pairs(f.pieces)do
  t:ClearAllPoints()
  if #edge>6 then t:SetSize(n,n);t:SetPoint(edge,f,edge)
  elseif edge=='TOP'or edge=='BOTTOM'then
   t:SetHeight(n);t:SetPoint(edge..'LEFT',f,edge..'LEFT',n,0);t:SetPoint(edge..'RIGHT',f,edge..'RIGHT',-n,0)
  else
   t:SetWidth(n);t:SetPoint('TOP'..edge,f,'TOP'..edge,0,-n);t:SetPoint('BOTTOM'..edge,f,'BOTTOM'..edge,0,n)
  end
 end
end
local auraKeys={['priest-long-buffs']=true,['priest-fear-ward']=true,['priest-weakened-soul-top']=true,['debuffs-icons']=true}
function M.AfterLayout(indicator,frame)
 if not active()or not frame.container then return end
 local name=indicator.name
 if name=='health-bar'or name=='power-bar'then
  if name=='health-bar'then backgroundBehindHealth(indicator,frame)end
  fitBars(frame)
  if name=='health-bar'and frame.unit then
   -- Native multibar Layout resets its value; the options height setter only
   -- calls Layout, so repaint immediately rather than waiting for damage.
   indicator:Update(frame,frame.unit)
   local color=Grid2.indicators['health-bar-color'];if color then color:Update(frame,frame.unit)end
  end
  return
 end
 if name=='priest-target-outline'or name=='priest-aggro-border'then outline(indicator,frame);return end
 if pet(frame)then return end
 if not auraKeys[name]and name~='priest-ready-check'and name~='priest-resurrection'and name~='text-center'and name~='priest-name'then return end
 local health=frame['health-bar'];if not health then return end
 fitBars(frame)
 local w,h=health:GetWidth(),health:GetHeight()
 if auraKeys[name]then
  local f=frame[name];if not f then return end
  local heightBudget=math.max(1,(h-2)/2)
  local widthBudget=math.max(1,w-2)
  local x=indicator.dbx.location and indicator.dbx.location.x or 0
  widthBudget=math.max(1,widthBudget-math.abs(x))
  f:SetScale(math.min(1,widthBudget/math.max(1,f:GetWidth()),heightBudget/math.max(1,f:GetHeight())))
 elseif name=='priest-ready-check'or name=='priest-resurrection'then
  local f=frame[name];if not f then return end
  local half=f:GetWidth()/2;local loc=indicator.dbx.location or{}
  local x=math.max(-math.max(0,w/2-half-1),math.min(math.max(0,w/2-half-1),loc.x or 0))
  f:SetScale(math.min(1,math.max(1,h-2)/math.max(1,f:GetHeight())))
  f:ClearAllPoints();f:SetPoint('CENTER',health,'CENTER',x,0)
 elseif name=='text-center'or name=='priest-name'then
  local f=frame[name];local text=f and f.Text;if not text then return end
  text:SetWidth(math.max(1,w-4))
  if name=='text-center'then
   local loc=indicator.dbx.location or{};local room=math.max(0,(h-(indicator.dbx.fontSize or 9)-2)/2)
   text:ClearAllPoints();text:SetPoint('CENTER',health,'CENTER',0,math.max(-room,math.min(room,loc.y or 0)))
  end
 end
 if frame.unit then indicator:Update(frame,frame.unit)end
end
function M.Refresh()
 if not active()or not Grid2Frame then return end
 for _,frame in pairs(Grid2Frame.registeredFrames)do
  for _,indicator in pairs(Grid2.indicators)do M.AfterLayout(indicator,frame)end
 end
end
end

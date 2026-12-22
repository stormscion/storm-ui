local E=EpochModsStormscion
local B,C=E.StormBar,E.CPA
local white=[[Interface\Buttons\WHITE8X8]]
local media=[[Interface\AddOns\EpochModsStormscion\Media\StormBar\]]
local panels,handles={},{}
B.panels=panels
local inner={TOP='BOTTOM',BOTTOM='TOP',LEFT='RIGHT',RIGHT='LEFT'}
local point={TOP='TOPLEFT',BOTTOM='BOTTOMLEFT',LEFT='TOPLEFT',RIGHT='TOPRIGHT'}
local function texture(frame,layer)
 local t=frame:CreateTexture(nil,layer or'ARTWORK')
 t:SetTexture(white)
 return t
end
local function button(parent)
 local f=CreateFrame('Button',nil,parent)
 f:RegisterForClicks('LeftButtonUp','RightButtonUp')
 f:RegisterForDrag('LeftButton')
 f:SetScript('OnEnter',function(self)B.Enter(self)end)
 f:SetScript('OnLeave',function(self)B.Leave(self)end)
 f:SetScript('OnClick',function(self,key)B.Activate(self,key)end)
 f:SetScript('OnDragStart',function(self)B.BeginDrag(self)end)
 f:SetScript('OnDragStop',function()B.EndDrag()end)
 return f
end
local function panel()
 local p=button(UIParent)
 p:SetFrameStrata('MEDIUM')
 p.bg=texture(p,'BACKGROUND');p.bg:SetAllPoints()
 p.line=texture(p,'BORDER');p.line:SetVertexColor(.81,.64,.35,.65)
 p.art={texture(p),texture(p)}
 p.relief={};p.sheen=texture(p,'BORDER')
 p.pool={};p.entries={}
 return p
end
local function anchor(frame,parent,x,y,width,height)
 frame:ClearAllPoints();frame:SetPoint('TOPLEFT',parent,'TOPLEFT',x,-y)
 frame:SetSize(width,height)
end
-- Crops of the native artwork, excluding transparent margins. Corners face
-- inward on both axes. Creatures keep their feet down on every edge.
local ornaments={
 wood={[[Interface\AchievementFrame\UI-Achievement-WoodBorder-Corner]],0,40/64,0,38/64,40/38},
 silver={[[Interface\LFGFrame\UI-LFG-FILIGREE]],12/512,58/512,78/128,108/128,46/30},
 dwarf={[[Interface\MainMenuBar\UI-MainMenuBar-EndCap-Dwarf]],0,1,52/128,1,128/76,true},
 lion={[[Interface\MainMenuBar\UI-MainMenuBar-EndCap-Human]],0,1,42/128,1,128/86,true},
}
local function ends(p,bar,vertical,span,h,depth)
 local art=ornaments[bar.art]
 local corner=art and not art[7]
 local inset=corner and 0 or 1
 local size=h-inset*2
 local length=size
 if art then
  local ratio=art[6]
  -- Fit wide silhouettes into a smaller footprint with uniform scaling.
  if art[7] and not vertical then size=math.min(size,h*1.32/ratio)end
  length=size*(vertical and 1/ratio or ratio)
 end
 local used=0
 for i,t in ipairs(p.art)do
  local joined=vertical and depth[i==1 and 'TOP' or 'BOTTOM']>0
  if joined or not bar.art or bar.art=='none' or span<length*3 or bar.intensity==0 then t:Hide()
  else
   local x=i==1 and inset or span-length-inset
   local cross=corner and 0 or (h-size)/2
   anchor(t,p,vertical and cross or x,vertical and x or cross,vertical and size or length,vertical and length or size)
   local right=bar.edge=='RIGHT' or (not vertical and i==2)
   local bottom=bar.edge=='BOTTOM' or (vertical and i==2)
   local u,v,a,b=0,1,0,1
   if art then u,v,a,b=art[2],art[3],art[4],art[5]end
   if right then u,v=v,u end
   if corner and bottom then a,b=b,a end
   t:SetTexture(art and art[1] or media..bar.art)
   t:SetTexCoord(u,v,a,b)
   t:SetAlpha(bar.intensity or 1);t:Show()
   used=length+inset
  end
 end
 return used+(bar.size=='compact' and 2 or 4)
end
-- Sample a strip of each native material at a fixed aspect ratio. The source
-- width and height may differ, so one screen unit maps to two source pixels.
local materials={
 rock={[[Interface\ItemTextFrame\ItemText-Stone-TopLeft]],256,256,.61,.65,.7},
 parchment={[[Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal]],512,256,.39,.41,.45},
 marble={[[Interface\ItemTextFrame\ItemText-Marble-TopLeft]],256,256,.18,.22,.28},
}
local function skin(p,bar,vertical,span,h,depth)
 local bg=p.bg
 local theme=bar.theme
 local alpha=theme=='clear'and 0 or (bar.opacity or .95)*(theme=='glass'and .68 or 1)
 bg:SetTexture(theme=='native'and [[Interface\DialogFrame\UI-DialogBox-Background]]or
  theme=='tooltip'and [[Interface\Tooltips\UI-Tooltip-Background]]or white)
 bg:SetAlpha(1)
 if theme=='tooltip'then
  bg:SetVertexColor(.15,.18,.23,alpha)
 elseif theme=='native'then
  bg:SetVertexColor(1,1,1,alpha)
 else
  local reverse=bar.edge=='TOP'or bar.edge=='RIGHT'
  bg:SetVertexColor(.03,.04,.055,alpha)
  bg:SetGradientAlpha(vertical and'HORIZONTAL'or'VERTICAL',
   .03,.04,.055,alpha*(reverse and .16 or .88),.03,.04,.055,alpha*(reverse and .88 or .16))
 end
 local sheen=p.sheen
 if theme=='glass'then
  local reverse=bar.edge=='TOP'or bar.edge=='RIGHT'
  local depth=math.floor(h*.48)
  local offset=(bar.edge=='BOTTOM'or bar.edge=='RIGHT')and h-depth or 0
  anchor(sheen,p,vertical and offset or 0,vertical and 0 or offset,vertical and depth or span,vertical and span or depth)
  sheen:SetGradientAlpha(vertical and'HORIZONTAL'or'VERTICAL',
   .67,.83,.96,alpha*(reverse and .05 or .27),.67,.83,.96,alpha*(reverse and .27 or .05))
  sheen:Show()
 else sheen:Hide()end
 -- Crop the last repeat instead of stretching the relief on short rails.
 local atlas=theme=='atlas'
 local material=materials[theme]
 local step=material and (material[2]-32)/2 or 4*h
 local repeats=atlas and 2*math.max(1,math.floor(span/(16*h)+.5)) or (material or theme=='laurel')and math.ceil(span/step)or 0
 if atlas then step=span/repeats end
 for i=1,math.max(repeats,#p.relief)do
  local t=p.relief[i]
  if i>repeats then t:Hide()
  else
   if not t then
    t=texture(p,'BORDER');p.relief[i]=t
   end
   local x=(i-1)*step
   local w=math.min(step,span-x)
   anchor(t,p,vertical and 0 or x,vertical and x or 0,vertical and h or w,vertical and w or h)
   t:SetVertexColor(1,1,1,atlas and alpha or alpha*(bar.intensity or 1)*.65)
   if material then
    local u=i%2==1 and 16/material[2] or 1-16/material[2]
    local v=u+(i%2==1 and 2 or -2)*w/material[2]
    local a,b=.5-h/material[3],.5+h/material[3]
    t:SetTexture(material[1])
    t:SetVertexColor(material[4],material[5],material[6],alpha)
    if vertical then t:SetTexCoord(u,a,v,a,u,b,v,b)else t:SetTexCoord(u,v,a,b)end
   elseif atlas then
    -- Only expose the map's corner at free ends. Mirror adjacent repeats
    -- so the engraved band joins at the same source pixel.
    local first=i==1 and (not vertical or depth.TOP==0)
    local last=i==repeats and (not vertical or depth.BOTTOM==0)
    local u,v=(first or last)and 3/256 or 26/256,230/256
    local a,b=228/256,255/256
    if i%2==0 then u,v=v,u end
    if bar.edge=='TOP' or bar.edge=='LEFT' then a,b=b,a end
    t:SetTexture([[Interface\WorldMap\UI-WorldMap-Bottom1]])
    if vertical then t:SetTexCoord(u,a,v,a,u,b,v,b)else t:SetTexCoord(u,v,a,b)end
   else
    t:SetTexture(media..'laurel')
    if vertical then t:SetTexCoord(0,1,w/(4*h),1,0,0,w/(4*h),0)
   else t:SetTexCoord(0,w/(4*h),0,1)end
   end
   t:Show()
  end
 end
 local line=p.line;line:ClearAllPoints()
 if bar.size=='compact'or alpha==0 then line:Hide()
 else line:SetVertexColor(.81,.64,.35,alpha*.3);line:Show()end
 line:SetPoint(inner[bar.edge],p,inner[bar.edge])
 line:SetSize(vertical and 1 or span,vertical and span or 1)
 return ends(p,bar,vertical,span,h,depth)
end
local function tile(p,n)
 local t=p.pool[n]
 if t then return t end
 t=button(p);p.pool[n]=t;t.panel=p
 t.icon=texture(t);t.icon:SetTexCoord(.07,.93,.07,.93)
 t.badge=texture(t,'OVERLAY');t.badge:SetPoint('BOTTOMRIGHT',t.icon,'BOTTOMRIGHT',2,-2)
 t.name=t:CreateFontString(nil,'OVERLAY','GameFontNormal')
 for _,f in ipairs({t.name})do f:SetWordWrap(false);f:SetJustifyH('LEFT');f:SetJustifyV('MIDDLE')end
 t.name:SetTextColor(.96,.93,.84)
 t.rule=texture(t);t.rule:SetVertexColor(.85,.68,.4,.55)
 local hi=t:CreateTexture(nil,'HIGHLIGHT');hi:SetAllPoints();hi:SetTexture(white);hi:SetVertexColor(.85,.7,.37,.19)
 return t
end
local measure=UIParent:CreateFontString(nil,'OVERLAY','GameFontNormal')
measure:Hide()
local function width(s,font)
 if not s or s==''then return 0 end
 C.Font(measure,font);measure:SetText(s)
 return math.ceil(measure:GetStringWidth())
end
local function read(e,bar)
 local w=e.w
 local icon,value,_,desc,count=B.Read(w,bar)
 e.count=count
 local label=w.label and w.label~=''and w.label or B.widgets[w.id].name
 local mode=e.mode
 local s=mode=='label'and label or(mode=='text'or mode=='iconText')and
  (desc or label)or value or (mode=='value'and label)
 return icon or B.widgets[w.id].icon or [[Interface\Icons\INV_Misc_QuestionMark]],
  mode~='icon'and s or''
end
local function entry(w,h,bar,index)
 local e={index=index,w=w}
 if w.id=='space'or w.id=='divider'then
  e.divider=w.id=='divider';e.width=e.divider and 5 or math.max(1,math.min(128,w.width or 8))
  return e
 end
 if not B.widgets[w.id]then return end
 e.mode=B.Vertical(bar)and'icon'or w.display or B.widgets[w.id].defaultDisplay or bar.display or'iconValue'
 local compact=bar.size=='compact'
 e.font=compact and 11 or 12
 e.iconSize=compact and 14 or bar.size=='full' and 24 or 18
 e.pad=compact and 1 or 2
 e.gap=compact and 3 or 4
 e.hasIcon=e.mode:sub(1,4)=='icon'
 e.path,e.text=read(e,bar)
 e.tw=width(e.text,e.font)
 e.width=2*e.pad+e.tw+(e.hasIcon and (e.iconSize+(e.tw>0 and e.gap or 0))or 0)
 if e.hasIcon and e.mode~='icon'then e.small=e.iconSize+2*e.pad end
 return e
end
local function badge(t,e)
 if e.hasIcon and e.count then
  if not t.count then
   t.count=t:CreateFontString(nil,'OVERLAY','GameFontNormal')
   t.count:SetPoint('TOPRIGHT',t.icon,'TOPRIGHT',2,2)
   t.count:SetTextColor(1,.87,.32)
  end
  C.Font(t.count,e.iconSize<16 and 9 or 10,'THICKOUTLINE')
  t.count:SetText(e.count);t.count:Show()
 elseif t.count then t.count:Hide()end
 if e.hasIcon and e.w.id=='gear'and B.queuedIcon then
  local size=math.max(10,math.floor(e.iconSize*.5))
  t.badge:SetSize(size,size);t.badge:SetTexture(B.queuedIcon);t.badge:Show()
 else t.badge:Hide()end
end
local function draw(p,e,ri,h,offset)
 p.used=p.used+1
 local t=tile(p,p.used)
 t.bar=p.bar;t.e=e;t.ri=ri
 local v=p.vertical
 local pos=e.pos+p.pad
 anchor(t,p,v and offset or pos,v and pos or offset,v and h or e.width,v and e.width or h)
 t:EnableMouse(true);t:Show();t.icon:Hide();t.badge:Hide();t.name:Hide();t.rule:Hide()
 if t.count then t.count:Hide()end
 if e.more then
  C.Font(t.name,13);t.name:SetText('+');t.name:SetJustifyH('CENTER');anchor(t.name,t,0,0,t:GetWidth(),t:GetHeight());t.name:Show()
 elseif not e.mode then
  if e.divider or B.Editing()then
   local a=e.divider and 1 or e.width
   anchor(t.rule,t,(t:GetWidth()-(v and h*.6 or a))/2,(t:GetHeight()-(v and a or h*.6))/2,v and h*.6 or a,v and a or h*.6)
   t.rule:SetAlpha(e.divider and 1 or .32);t.rule:Show()
  end
 else
  local x=e.pad
  if e.hasIcon then
   t.icon:SetTexture(e.path)
   anchor(t.icon,t,v and (h-e.iconSize)/2 or x,(t:GetHeight()-e.iconSize)/2,e.iconSize,e.iconSize)
   t.icon:Show();x=x+e.iconSize+e.gap
   badge(t,e)
  end
  if not e.collapsed and e.tw>0 then
   C.Font(t.name,e.font);t.name:SetText(e.text);t.name:SetJustifyH('LEFT')
   -- Use the trailing inset for glyph overhang without widening the widget.
   anchor(t.name,t,x,0,e.tw+e.pad,h);t.name:Show()
  end
 end
end
local function showDurability()
 if B.Editing() or B.customizing then return true end
 local lowest=B.widgets.durability.data()
 return lowest~=nil and lowest<.20
end
function B.Draw(p)
 local bar=p.bar
 local count=1
 local h=B.sizes[bar.size]/count
 p.used=0;p.count=count;p.showDurability=nil
 for ri=1,count do
  local groups={left={},center={},right={}}
  for i,w in ipairs(bar.rows[ri]or{})do
   if not w.hidden then
    local conditional=w.id=='durability' and w.lowOnly~=false
    if conditional and p.showDurability==nil then p.showDurability=showDurability()end
    local e=(not conditional or p.showDurability) and entry(w,h,bar,i)
    local list=groups[w.anchor]or groups.left
    if e then list[#list+1]=e end
   end
  end
  B.Place(groups,p.span-2*p.pad,bar.gap or 4)
  for _,key in ipairs({'left','center','right'})do
   for _,e in ipairs(groups[key])do draw(p,e,ri,h,(ri-1)*h)end
  end
 end
 for i=p.used+1,#p.pool do p.pool[i]:Hide()end
end
function B.UpdateValues(p,changes)
 if p.showDurability~=nil and (not changes or changes.durability) and p.showDurability~=showDurability()then
  B.Draw(p);return true
 end
 for i=1,p.used do
  local t=p.pool[i];local e=t.e
  if e.mode and (not changes or changes[e.w.id])then
   local path,s=read(e,p.bar)
   if e.w.id=='gear'or e.w.id=='mail'then badge(t,e)end
   if path~=e.path then e.path=path;t.icon:SetTexture(path)end
   if not e.collapsed and s~=e.text then
    if width(s,e.font)~=e.tw then
     B.Draw(p);return true
    end
    t.name:SetText(s);e.text=s
   end
  end
 end
end
local function addHandle(edge,dist,start,span)
 local f=handles[edge]
 if not f then
  f=CreateFrame('Button',nil,UIParent,'UIPanelButtonTemplate');handles[edge]=f
  f:SetFrameStrata('DIALOG');f:SetText('+')
  f:SetScript('OnClick',function()
   if not B.Editing()or InCombatLockdown()then return end
   local d=B.DB();if not B.CanPlace(nil,edge,'compact')then return end
   local bar=B.CopyStyle(B.NewBar(edge,'compact'),d.bars[1] or d.lastStyle)
   bar.rows={{},{}}
   d.bars[#d.bars+1]=bar;B.Refresh();B.OpenSettings(bar)
  end)
 end
 local side=edge=='LEFT'or edge=='RIGHT'
 local pos=start+span*.18
 f:ClearAllPoints();f:SetSize(24,22);f:SetPoint(point[edge],UIParent,point[edge],side and (edge=='LEFT'and dist or -dist)or pos,side and -pos or edge=='TOP'and -dist or dist);f:Show()
end
function B.RefreshOpacity()
 for _,p in ipairs(panels)do
  if p.bar then skin(p,p.bar,p.vertical,p.span,B.sizes[p.bar.size],p.depth)end
 end
end
function B.BuildPanels(stacks)
 for _,f in pairs(handles)do f:Hide()end
 local count=0
 local depth={TOP=0,BOTTOM=0}
 for _,edge in ipairs(B.edges)do
  local side=edge=='LEFT'or edge=='RIGHT'
  local start=side and depth.TOP or 0
  local span=side and UIParent:GetHeight()-start-depth.BOTTOM or UIParent:GetWidth()
  local dist=0
  for _,bar in ipairs(stacks[edge]or{})do
   count=count+1
   local p=panels[count]or panel();panels[count]=p
   local h=B.sizes[bar.size]
   p:SetFrameStrata(B.Editing()and'DIALOG'or'MEDIUM')
   p:SetFrameLevel(B.Editing()and 90 or 8)
   p:ClearAllPoints();p:SetSize(side and h or span,side and span or h)
   p:SetPoint(point[edge],UIParent,point[edge],side and (edge=='LEFT'and dist or -dist)or 0,side and -start or edge=='TOP'and -dist or dist)
   p.bar=bar;p.vertical=side;p.span=span;p.dist=dist;p.start=start
   p.depth=depth
   p.pad=skin(p,bar,side,span,h,depth)
   B.Draw(p)
   dist=dist+h
  end
  depth[edge]=dist
  if stacks[edge]and B.Editing()and B.CanPlace(nil,edge,'compact')then addHandle(edge,dist,start,span)end
 end
 for i=count+1,#panels do panels[i]:Hide();panels[i].bar=nil end
end

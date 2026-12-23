local E=EpochModsStormscion
local B,C=E.StormBar,E.CPA
local white=[[Interface\Buttons\WHITE8X8]]
local media=[[Interface\AddOns\EpochModsStormscion\Media\StormBar\]]
local panels,handles={},{}
B.panels=panels
local anchors={'left','center','right'}
local inner={TOP='BOTTOM',BOTTOM='TOP',LEFT='RIGHT',RIGHT='LEFT'}
local point={TOP='TOPLEFT',BOTTOM='BOTTOMLEFT',LEFT='TOPLEFT',RIGHT='TOPRIGHT'}
local function texture(frame,layer)
 local t=frame:CreateTexture(nil,layer or'ARTWORK')
 t:SetTexture(white)
 return t
end
function B.PaintWidgetIcon(host,path,style,inset)
 local icon=host.icon
 local lettering=host.iconLettering
 if lettering then lettering:Hide()end
 icon:SetVertexColor(1,1,1)
 if style=='portrait'and SetPortraitTexture and (not UnitIsVisible or UnitIsVisible('player'))then
  icon:SetTexture(nil)
  icon:SetTexCoord(0,1,0,1)
  SetPortraitTexture(icon,'player')
  if icon:GetTexture()then return end
 end
 if style~='lettering'and style~='portrait'then
  icon:SetTexCoord(inset,1-inset,inset,1-inset)
  icon:SetTexture(path)
  if style~='sparkle'or icon:GetTexture()then return end
 end
 if not lettering then
  lettering=host:CreateFontString(nil,'OVERLAY','GameFontNormal')
  host.iconLettering=lettering
  lettering:SetPoint('CENTER',icon,'CENTER')
  lettering:SetText('XP')
  lettering:SetTextColor(.93,.82,1)
  lettering:SetWordWrap(false)
 end
 icon:SetTexture(white)
 icon:SetTexCoord(0,1,0,1)
 icon:SetVertexColor(.15,.09,.23)
 local size=icon:GetWidth()
 local font=math.max(9,math.floor(size*.6+.5))
 C.Font(lettering,font,'OUTLINE')
 local width=lettering:GetStringWidth()
 if width>size-1 then C.Font(lettering,math.floor(font*(size-1)/width),'OUTLINE')end
 lettering:Show()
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
 p.pool={};p.used=0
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
local function stripCoords(t,vertical,u,v,a,b)
 if vertical then t:SetTexCoord(u,a,v,a,u,b,v,b)else t:SetTexCoord(u,v,a,b)end
end
local function skin(p,bar,vertical,span,h,depth)
 local bg=p.bg
 local theme=bar.theme
 local edge=bar.edge
 local outsideAtStart=edge=='TOP'or edge=='LEFT'
 -- Gradients start at the bottom or left, while texture anchors start at the top or left.
 local outsideAtMax=edge=='TOP'or edge=='RIGHT'
 local axis=vertical and 'HORIZONTAL'or 'VERTICAL'
 local alpha=theme=='clear'and 0 or (bar.opacity or .95)*(theme=='glass'and .68 or 1)
 bg:SetTexture(theme=='native'and [[Interface\DialogFrame\UI-DialogBox-Background]]or
  theme=='tooltip'and [[Interface\Tooltips\UI-Tooltip-Background]]or white)
 bg:SetAlpha(1)
 if theme=='tooltip'then
  bg:SetVertexColor(.15,.18,.23,alpha)
 elseif theme=='native'then
  bg:SetVertexColor(1,1,1,alpha)
 else
  bg:SetVertexColor(.03,.04,.055,alpha)
  bg:SetGradientAlpha(axis,
   .03,.04,.055,alpha*(outsideAtMax and .16 or .88),.03,.04,.055,alpha*(outsideAtMax and .88 or .16))
 end
 local sheen=p.sheen
 if theme=='glass'then
  local band=math.floor(h*.48)
  local offset=outsideAtStart and h-band or 0
  anchor(sheen,p,vertical and offset or 0,vertical and 0 or offset,vertical and band or span,vertical and span or band)
  sheen:SetGradientAlpha(axis,
   .67,.83,.96,alpha*(outsideAtMax and .27 or .05),.67,.83,.96,alpha*(outsideAtMax and .05 or .27))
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
    stripCoords(t,vertical,u,v,a,b)
   elseif atlas then
    -- Only expose the map's corner at free ends. Mirror adjacent repeats
    -- so the engraved band joins at the same source pixel.
    local first=i==1 and (not vertical or depth.TOP==0)
    local last=i==repeats and (not vertical or depth.BOTTOM==0)
    local u,v=(first or last)and 3/256 or 26/256,230/256
    local a,b=228/256,255/256
    if i%2==0 then u,v=v,u end
    if outsideAtStart then a,b=b,a end
    t:SetTexture([[Interface\WorldMap\UI-WorldMap-Bottom1]])
    stripCoords(t,vertical,u,v,a,b)
   else
    -- The laurel bevel is lit from the top of the source strip.
    local a,b=0,1
    if outsideAtStart then a,b=b,a end
    t:SetTexture(media..'laurel')
    stripCoords(t,vertical,0,w/(4*h),a,b)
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
 t.icon=texture(t)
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
local function read(e,bar,refresh)
 local w=e.w
 local icon,value,_,desc,count,style=B.Read(w,bar,refresh.data)
 e.count,e.iconStyle=count,style
 if w.track then e.fraction,e.rested,e.tint=B.ReadProgress(w,refresh.data)end
 local label=w.label and w.label~=''and w.label or B.widgets[w.id].name
 local mode=e.mode
 local s=mode=='label'and label or(mode=='text'or mode=='iconText')and
  (desc or label)or value or (mode=='value'and label)
 return icon or B.widgets[w.id].icon or [[Interface\Icons\INV_Misc_QuestionMark]],
  mode~='icon'and s or''
end
local function entry(w,bar,index)
 local e={index=index,w=w}
 if w.id=='space'or w.id=='divider'then
  e.divider=w.id=='divider';e.naturalWidth=e.divider and 5 or math.max(1,math.min(128,w.width or 8))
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
 if e.hasIcon and e.mode~='icon'then e.small=e.iconSize+2*e.pad end
 return e
end
local function updateEntry(e,bar,refresh,fresh,new)
 if new and not refresh.active[e.w.id]then B.PrimeSample(e.w.id)end
 local previous=e.naturalWidth
 local path,text=read(e,bar,refresh)
 if text~=e.text or not previous then e.tw=width(text,e.font)end
 e.path,e.text=path,text
 e.naturalWidth=2*e.pad+e.tw+(e.hasIcon and (e.iconSize+(e.tw>0 and e.gap or 0))or 0)
 fresh[e]=true
 return previous~=e.naturalWidth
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
-- A panel and each tile can lazily own one track. Text and icons stay above
-- the fill. The line follows the edge facing the play area on all four sides.
local colors={
 xp={.71,.46,1},rested={.27,.76,1},reputation={.34,.87,.59},hostile={.95,.51,.32},
 bags={.32,.76,.89},durability={.49,.87,.63},warning={1,.43,.23},quests={1,.79,.34},
}
local function clearTrack(host)
 local track=host.progress
 if track then
  track.owner=nil
  track.rail:Hide();track.value:Hide();track.rest:Hide();track.tip:Hide()
 end
end
local function paintTrack(host,p,e)
 local style=e.w.track
 local amount=e.fraction
 if not style or not amount then clearTrack(host);return end
 local track=host.progress
 if not track then
  track={rail=texture(host,'BORDER'),value=texture(host,'BORDER'),
   rest=texture(host,'BORDER'),tip=texture(host,'BORDER')}
  host.progress=track
 end
 local w,h=host:GetWidth(),host:GetHeight()
 local edge=p.bar.edge
 if track.owner==e and track.amount==amount and track.rested==e.rested
  and track.tint==e.tint and track.w==w and track.h==h and track.edge==edge and track.style==style then return end
 track.owner,track.style,track.w,track.h,track.edge=e,style,w,h,edge
 track.amount,track.rested,track.tint=amount,e.rested,e.tint
 local side=p.vertical
 local fill=style=='fill'or style=='barFill'
 local length=side and h or w
 local depth=side and w or h
 local thick=fill and depth or math.min(2,depth)
 local flip=edge=='LEFT'or edge=='TOP'
 local cross=flip and depth-thick or 0
 local function band(region,a,b)
  if b<=a then region:Hide();return false end
  if side then anchor(region,host,cross,length-b,thick,b-a)
  else anchor(region,host,a,cross,b-a,thick)end
  region:Show();return true
 end
 local function color(region,c,alpha)
  local r,g,b=unpack(c)
  local low=alpha*(fill and .28 or .67)
  local reverse=edge=='TOP'or edge=='RIGHT'
  region:SetGradientAlpha(side and 'HORIZONTAL'or'VERTICAL',
   r,g,b,reverse and alpha or low,r,g,b,reverse and low or alpha)
 end
 local endAt=math.min(length,math.floor(amount*length+.5))
 local restAt=math.max(endAt,math.min(length,math.floor((e.rested or 0)*length+.5)))
 band(track.rail,0,length);track.rail:SetVertexColor(.015,.019,.032,fill and .16 or .77)
 if band(track.value,0,endAt)then color(track.value,colors[e.tint],fill and .36 or .96)end
 if band(track.rest,endAt,restAt)then color(track.rest,colors.rested,fill and .20 or .64)end
 if band(track.tip,math.max(0,endAt-1),endAt)then
  track.tip:SetVertexColor(1,.95,.79,fill and .44 or 1)
 end
end
local function paintProgress(t,p,e)
 if B.BarTrack(e.w.track)then paintTrack(p,p,e)
 elseif e.w.track then paintTrack(t,p,e)end
end
local function draw(p,e,ri,h,offset)
 p.used=p.used+1
 local t=tile(p,p.used)
 t.bar=p.bar;t.e=e;t.ri=ri
 local v=p.vertical
 local pos=e.pos+p.pad
 anchor(t,p,v and offset or pos,v and pos or offset,v and h or e.width,v and e.width or h)
 t:EnableMouse(p.visible);t:Show();t.icon:Hide();t.badge:Hide();t.name:Hide();t.rule:Hide()
 if t.iconLettering then t.iconLettering:Hide()end
 if t.count then t.count:Hide()end
 clearTrack(t)
 if e.more then
  C.Font(t.name,13);t.name:SetText('+');t.name:SetJustifyH('CENTER');anchor(t.name,t,0,0,t:GetWidth(),t:GetHeight());t.name:Show()
 elseif not e.mode then
  if e.divider or B.Editing()then
   local a=e.divider and 1 or e.width
   anchor(t.rule,t,(t:GetWidth()-(v and h*.6 or a))/2,(t:GetHeight()-(v and a or h*.6))/2,v and h*.6 or a,v and a or h*.6)
   t.rule:SetAlpha(e.divider and 1 or .32);t.rule:Show()
  end
 else
  paintProgress(t,p,e)
  local x=e.pad
  if e.hasIcon then
   anchor(t.icon,t,v and (h-e.iconSize)/2 or x,(t:GetHeight()-e.iconSize)/2,e.iconSize,e.iconSize)
   B.PaintWidgetIcon(t,e.path,e.iconStyle,.07)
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
local function showDurability(refresh)
 if B.Editing() or B.customizing then return true end
 local lowest=B.ReadData('durability',refresh.data)
 return lowest~=nil and lowest<.20
end
function B.Draw(p,refresh,fresh)
 if E.CountSample then E.CountSample('barDraw') end
 local bar=p.bar
 local h=B.sizes[bar.size]
 fresh=fresh or {}
 if not p.entries then
  p.entries={};p.placed={};p.showDurability=nil
  for i,w in ipairs(bar.rows[1]or{})do
   if not w.hidden then
    local e=entry(w,bar,i)
    if e then
     e.conditional=w.id=='durability'and w.lowOnly~=false
     if e.conditional and p.showDurability==nil then p.showDurability=showDurability(refresh)end
     p.entries[#p.entries+1]=e
    end
   end
  end
 end
 local groups,placed,reflow
 repeat
  groups={left={},center={},right={}};placed={};reflow=false
  for _,e in ipairs(p.entries)do
   if not e.conditional or p.showDurability then
    if not e.naturalWidth then updateEntry(e,bar,refresh,fresh,true)end
    -- Placement may collapse or move entries into overflow. Keep their measured width.
    e.width=e.naturalWidth;e.collapsed=nil
    local list=groups[e.w.anchor]or groups.left
    list[#list+1]=e
   end
  end
  B.Place(groups,p.span-2*p.pad,bar.gap or 4)
  for _,key in ipairs(anchors)do
   for _,e in ipairs(groups[key])do
    if e.mode then
     placed[e]=true
     if not p.placed[e] and not fresh[e] and updateEntry(e,bar,refresh,fresh,true)then reflow=true end
    end
   end
  end
 until not reflow
 p.placed=placed
 local ids={}
 if p.showDurability~=nil then ids.durability=true end
 p.used=0;p.count=1
 clearTrack(p)
 for _,key in ipairs(anchors)do
  for _,e in ipairs(groups[key])do
   if e.mode then ids[e.w.id]=true end
   if e.hasIcon and e.iconStyle=='portrait'then ids.portrait=true end
   if e.more then
    for _,hidden in ipairs(e.more)do
     if hidden.iconStyle=='portrait'then ids.portrait=true;break end
    end
   end
   draw(p,e,1,h,0)
  end
 end
 for i=p.used+1,#p.pool do p.pool[i]:Hide()end
 local previous=p.ids or {}
 p.ids=ids
 for id in pairs(previous)do if not ids[id]then return true end end
 for id in pairs(ids)do if not previous[id]then return true end end
 return false
end
function B.UpdateValues(p,changes,refresh)
 local redraw=false
 local fresh=p.fresh
 if fresh then wipe(fresh)else fresh={};p.fresh=fresh end
 if p.showDurability~=nil and (not changes or changes.durability)then
  local show=showDurability(refresh)
  redraw=p.showDurability~=show
  p.showDurability=show
 end
 for i=1,p.used do
  local t=p.pool[i];local e=t.e
  local iconChanged
  if e.mode and (not e.conditional or p.showDurability) and (not changes or changes[e.w.id])then
   local path,text,style=e.path,e.text,e.iconStyle
   if updateEntry(e,p.bar,refresh,fresh)then redraw=true end
   if not redraw then
    paintProgress(t,p,e)
    if e.w.id=='gear'or e.w.id=='mail'then badge(t,e)end
    iconChanged=path~=e.path or style~=e.iconStyle
    if not e.collapsed and text~=e.text then t.name:SetText(e.text)end
   end
  end
  if not redraw and e.hasIcon and (iconChanged or refresh.portrait and e.iconStyle=='portrait')then
   B.PaintWidgetIcon(t,e.path,e.iconStyle,.07)
  end
 end
 if redraw then return true,B.Draw(p,refresh,fresh)end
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
   p.entries=nil
   dist=dist+h
  end
  depth[edge]=dist
  if stacks[edge]and B.Editing()and B.CanPlace(nil,edge,'compact')then addHandle(edge,dist,start,span)end
 end
 for i=count+1,#panels do panels[i]:Hide();panels[i].bar=nil end
end

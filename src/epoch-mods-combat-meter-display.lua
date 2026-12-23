-- Shared meter display. Setup and config can render a view without the combat collector.
do
local E=EpochModsStormscion
local L,C=E.CombatMeterLoader,E.CPA
local WHITE=[[Interface\Buttons\WHITE8X8]]
local max,min=math.max,math.min
local borderEdges={'TOP','BOTTOM','LEFT','RIGHT'}
local defaultBorderColor={.40,.46,.52}
local headerInset,buttonGap,statusGap=6,2,3
local iconWidth,resetWidth=20,34
local controlsWidth=2*headerInset+5*buttonGap+2*statusGap+6*iconWidth+resetWidth
local headerControls={'damage','healing','interrupts','scope','reset','options','collapse'}
local headerMetrics={damage='Damage',healing='Healing',interrupts='Interrupts'}
local headerScopes={pull='Current',session='Session',total='Total',history='History',encounter='Encounter'}

function L.Label(parent,size)
 local text=parent:CreateFontString(nil,'OVERLAY')
 C.Font(text,size,'OUTLINE')
 text:SetJustifyH('LEFT')
 text:SetJustifyV('MIDDLE')
 return text
end

function L.Button(parent,text,width,onClick)
 local b=CreateFrame('Button',nil,parent)
 b:SetSize(width,20)
 b:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
 b:SetBackdropColor(.035,.044,.055,.9);b:SetBackdropBorderColor(.30,.34,.37,.85)
 b.text=L.Label(b,10);b.text:SetAllPoints(b);b.text:SetJustifyH('CENTER');b.text:SetText(text)
 if onClick then
  local highlight=b:CreateTexture(nil,'HIGHLIGHT')
  highlight:SetTexture(WHITE);highlight:SetAllPoints(b);highlight:SetVertexColor(.8,.84,.9,.12)
  b:SetScript('OnClick',onClick)
 else b:EnableMouse(false)end
 return b
end

local function iconButton(parent,path,onClick)
 local b=L.Button(parent,'',iconWidth,onClick)
 local art=b:CreateTexture(nil,'ARTWORK')
 art:SetSize(14,14);art:SetPoint('CENTER',b,'CENTER');art:SetTexture(path)
 art:SetTexCoord(.075,.925,.075,.925)
 b.icon=art
 return b
end

local function updateHeaderControls(header)
 local frame=header:GetParent()
 -- Check the header bounds even when a child button has mouse focus.
 local revealed=not frame.compactHeader or frame.menu and frame.menuAnchor and frame.menuAnchor:GetParent()==header
  or MouseIsOver and MouseIsOver(header)
 revealed=not not revealed
 if frame.headerControlsVisible==revealed then return end
 frame.headerControlsVisible=revealed
 for _,key in ipairs(headerControls)do
  if revealed then frame[key]:Show()else frame[key]:Hide()end
 end
 if revealed then frame.headerSummary:Hide()else frame.headerSummary:Show()end
end

local function fitHeader(frame,width)
 frame.headerWidth=width
 if not frame.headerTimer then return end
 local summary=frame.headerSummary
 summary:SetText(frame.headerTimer)
 local compact=summary:GetStringWidth()>width-controlsWidth
 if compact then
  local available=width-2*headerInset
  summary:SetText(frame.headerMetric..' · '..frame.headerScope..'  '..frame.headerTimer)
  if summary:GetStringWidth()>available then summary:SetText(frame.headerMetric..'  '..frame.headerTimer)end
  if summary:GetStringWidth()>available then summary:SetText(frame.headerTimer)end
 end
 if frame.compactHeader~=compact then
  frame.compactHeader=compact
  if compact then frame.status:Hide()else frame.status:Show()end
  frame.header:SetScript('OnUpdate',compact and updateHeaderControls or nil)
 end
 updateHeaderControls(frame.header)
end

function L.MakeView(parent,actions,onRowCreated)
 actions=actions or {}
 local frame=CreateFrame('Frame',nil,parent)
 frame:SetBackdrop({bgFile=WHITE,insets={left=2,right=2,top=2,bottom=2}})
 C.GradientBorder(frame,9,.84,.69,.43,.9)
 frame.rows,frame.onRowCreated={},onRowCreated
 local header=CreateFrame('Frame',nil,frame)
 header:SetPoint('TOPLEFT',frame,'TOPLEFT',0,0)
 header:SetPoint('TOPRIGHT',frame,'TOPRIGHT',0,0)
 header:SetHeight(L.header)
 frame.header,frame.headerVisible=header,true
 local handle=frame:CreateTexture(nil,'OVERLAY')
 handle:SetTexture(WHITE);handle:SetVertexColor(.73,.78,.83,.75)
 handle:SetSize(30,2);handle:SetPoint('TOP',frame,'TOP',0,-3);handle:Hide()
 frame.headerHandle=handle
 local content=CreateFrame('Frame',nil,frame)
 content:SetSize(1,1)
 frame.contentAnchor=content
 frame.damage=iconButton(header,L.icons.damage,actions.damage)
 frame.damage:SetPoint('TOPLEFT',header,'TOPLEFT',headerInset,-5)
 frame.healing=iconButton(header,L.icons.healing,actions.healing)
 frame.healing:SetPoint('LEFT',frame.damage,'RIGHT',buttonGap,0)
 frame.interrupts=iconButton(header,L.icons.interrupts,actions.interrupts)
 frame.interrupts:SetPoint('LEFT',frame.healing,'RIGHT',buttonGap,0)
 frame.scope=iconButton(header,L.icons.pull,actions.scope)
 frame.scope:SetPoint('LEFT',frame.interrupts,'RIGHT',buttonGap,0)
 frame.collapse=iconButton(header,L.icons.collapse,actions.collapse)
 frame.collapse:SetPoint('TOPRIGHT',header,'TOPRIGHT',-headerInset,-5)
 frame.options=iconButton(header,L.icons.settings,actions.options)
 frame.options:SetPoint('RIGHT',frame.collapse,'LEFT',-buttonGap,0)
 frame.reset=L.Button(header,'Reset',resetWidth,actions.reset)
 frame.reset:SetPoint('RIGHT',frame.options,'LEFT',-buttonGap,0)
 frame.status=L.Label(header,9);frame.status:SetJustifyH('CENTER')
 frame.status:SetPoint('LEFT',frame.scope,'RIGHT',statusGap,0);frame.status:SetPoint('RIGHT',frame.reset,'LEFT',-statusGap,0)
 frame.headerSummary=L.Label(header,9)
 frame.headerSummary:SetPoint('CENTER',header,'CENTER');frame.headerSummary:Hide()
 frame:SetScript('OnSizeChanged',function(self,width)
  if self.headerWidth~=width then fitHeader(self,width)end
 end)
 frame.empty=L.Label(frame,10);frame.empty:SetJustifyH('CENTER')
 frame.empty:SetPoint('TOPLEFT',content,'TOPLEFT',6,-8)
 frame.empty:SetPoint('RIGHT',frame,'RIGHT',-6,0)
 frame.empty:SetTextColor(.70,.75,.80,1)
 frame:Hide()
 return frame
end

local function layoutHeader(frame)
 local revealed=frame.headerVisible
 local grip=frame.collapsed and not revealed
 local headerSpace=revealed and L.header or 0
 local topPadding=revealed and 0 or 3
 frame:SetHeight(grip and 8 or frame.bodyHeight+headerSpace+topPadding)
 frame.contentAnchor:ClearAllPoints()
 frame.contentAnchor:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-headerSpace-topPadding)
 if revealed then frame.header:Show();updateHeaderControls(frame.header)else frame.header:Hide()end
 if grip then frame.headerHandle:Show()else frame.headerHandle:Hide()end
end

function L.SetHeaderVisible(frame,visible)
 if frame.headerVisible==visible then return end
 frame.headerVisible=visible
 layoutHeader(frame)
 return true
end

local function makeRow(frame)
 local row=CreateFrame('Frame',nil,frame)
 row:SetBackdrop({bgFile=WHITE})
 row.fill=CreateFrame('StatusBar',nil,row)
 row.fill:SetMinMaxValues(0,1)
 row.fill:EnableMouse(false)
 local art=CreateFrame('Frame',nil,row.fill)
 art:SetAllPoints(row)
 art:SetFrameLevel(row.fill:GetFrameLevel()+2)
 row.border={}
 for _,edge in ipairs(borderEdges)do
  local line=art:CreateTexture(nil,'OVERLAY')
  line:SetTexture(WHITE)
  row.border[edge]=line
 end
 row.name,row.value=L.Label(art,10),L.Label(art,10)
 row.value:SetJustifyH('RIGHT')
 row.mark=art:CreateTexture(nil,'OVERLAY')
 row.mark:SetTexture(WHITE);row.mark:SetVertexColor(.98,.80,.45,.86)
 row.mark:SetWidth(2)
 row.icon=art:CreateTexture(nil,'ARTWORK')
 row.icon:SetPoint('LEFT',row,'LEFT',6,0)
 if frame.onRowCreated then frame.onRowCreated(row,frame)end
 return row
end

local function layoutBorder(row,inset,topInset,r,g,b)
 for _,edge in ipairs(borderEdges)do
  local line=row.border[edge]
  local size=edge=='TOP'and topInset or inset
  if size>0 then
   line:ClearAllPoints()
   if edge=='TOP'or edge=='BOTTOM'then
    line:SetPoint(edge..'LEFT',row,edge..'LEFT')
    line:SetPoint(edge..'RIGHT',row,edge..'RIGHT')
    line:SetHeight(size)
   else
    line:SetPoint('TOP'..edge,row,'TOP'..edge,0,-topInset)
    line:SetPoint('BOTTOM'..edge,row,'BOTTOM'..edge,0,inset)
    line:SetWidth(size)
   end
   line:SetVertexColor(r,g,b,.9)
   line:Show()
  else
   line:Hide()
  end
 end
 row.borderSize=inset
end

function L.PaintBackground(frame,cfg)
 local background=L.BackgroundAlpha(cfg)
 frame:SetBackdropColor(.033,.042,.052,background)
 C.SetPanelBorderColor(frame,.84,.69,.43,background>0 and .9 or 0)
 for _,row in ipairs(frame.rows)do row:SetBackdropColor(.065,.075,.087,background)end
end
function L.LayoutView(frame,cfg,expanded,unitTexture)
 local width,rowHeight,count,height=L.Geometry(cfg,expanded)
 frame:SetWidth(width)
 local collapsed=cfg.collapsed and not expanded
 frame.collapsed,frame.bodyHeight=collapsed,height-L.header
 layoutHeader(frame)
 frame.collapse.icon:SetTexture(collapsed and L.icons.expand or L.icons.collapse)
 if collapsed then
  for _,row in ipairs(frame.rows)do row:Hide()end
  frame.empty:Hide()
  L.PaintBackground(frame,cfg)
  return
 end
 local texture=L.Texture(cfg.barTexture,unitTexture)
 local nameIcons=cfg.iconMode and cfg.iconMode>1
 local gap=L.RowGap(cfg)
 local pitch=rowHeight+gap
 local inset=cfg.barBorders~=false and math.floor(L.Clamp(cfg.barBorderSize,0,4,1)+.5)or 0
 local contentHeight=rowHeight-2*inset
 local iconSize=min(contentHeight-2,(cfg.textSize or 10)+5)
 local r,g,b=C.Color(cfg.barBorderColor,defaultBorderColor)
 for i=1,count do
  local row=frame.rows[i]or makeRow(frame)
  frame.rows[i]=row
  -- Adjacent rows share the lower edge of the row above.
  local topInset=(gap>0 or i==1)and inset or 0
  row:SetSize(width-12,rowHeight)
  row:ClearAllPoints();row:SetPoint('TOPLEFT',frame.contentAnchor,'TOPLEFT',6,-(i-1)*pitch)
  row.fill:ClearAllPoints()
  row.fill:SetPoint('TOPLEFT',row,'TOPLEFT',inset,-topInset)
  row.fill:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',-inset,inset)
  row.fill:SetStatusBarTexture(texture)
  row.fillR=nil
  layoutBorder(row,inset,topInset,r,g,b)
  row.mark:ClearAllPoints()
  row.mark:SetPoint('TOPLEFT',row,'TOPLEFT',inset,-topInset)
  row.mark:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',inset,inset)
  row.icon:SetSize(iconSize,iconSize)
  row.nameLeft=nameIcons and iconSize+10 or 6
  row.name:ClearAllPoints();row.name:SetPoint('LEFT',row,'LEFT',row.nameLeft,0)
  row.value:ClearAllPoints();row.value:SetPoint('RIGHT',row,'RIGHT',-6,0)
  row.fontSize=min(cfg.textSize or 10,contentHeight)
  row.valueText,row.nameWidth=nil,nil
  L.Font(row.name,cfg,row.fontSize)
  L.Font(row.value,cfg,row.fontSize)
 end
 for i=count+1,#frame.rows do frame.rows[i]:Hide()end
 L.PaintBackground(frame,cfg)
end

local metrics={'damage','healing','interrupts'}
function L.PaintHeader(frame,kind,scope,seconds,fighting)
 frame.scope.icon:SetTexture(L.icons[scope])
 for _,key in ipairs(metrics)do
  local button=frame[key]
  button.icon:SetAlpha(kind==key and 1 or .58)
  button:SetBackdropBorderColor(.86,.67,.39,kind==key and 1 or .30)
 end
 local clock=math.floor(seconds)
 frame.headerTimer=('%d:%02d'):format(math.floor(clock/60),clock%60)
 frame.headerMetric,frame.headerScope=headerMetrics[kind],headerScopes[scope]
 frame.status:SetText(frame.headerTimer)
 local r,g,b=.73,.78,.83
 if fighting and scope~='history'and scope~='encounter'then r,g,b=1,.80,.43 end
 frame.status:SetTextColor(r,g,b,1);frame.headerSummary:SetTextColor(r,g,b,1)
 fitHeader(frame,frame:GetWidth())
end

local function setFill(row,value,newActor)
 if not newActor and row.displayValue and math.abs(value-row.displayValue)>.003 then
  row.targetValue=value
  row:GetParent().hasAnimation=true
 else
  row.targetValue=nil
  if row.displayValue~=value then
   row.displayValue=value
   row.fill:SetValue(value)
  end
 end
end

function L.TickBars(frame,elapsed)
 if not frame.hasAnimation then return end
 frame.hasAnimation=nil
 local step=1-math.exp(-elapsed*15)
 for _,row in ipairs(frame.rows)do
  local target=row.targetValue
  if target and row:IsShown()then
   local current=row.displayValue+(target-row.displayValue)*step
   if math.abs(target-current)<=.003 then current=target;row.targetValue=nil
   else frame.hasAnimation=true end
   row.displayValue=current
   row.fill:SetValue(current)
  else row.targetValue=nil end
 end
end

function L.PaintRow(row,cfg,actor,kind,seconds,total,largest,role,specIcon,playerGUID)
 local newActor=row.actor~=actor
 row.actor=actor
 local r,g,b=L.Color(cfg,actor.class)
 if r~=row.fillR or g~=row.fillG or b~=row.fillB then
  row.fillR,row.fillG,row.fillB=r,g,b
  row.fill:SetStatusBarColor(r,g,b,.82)
 end
 setFill(row,largest>0 and actor[kind]/largest or 0,newActor)
 local amount=L.Readout(cfg,actor[kind],seconds,total,kind)
 if row.valueText~=amount then
  L.Font(row.value,cfg,row.fontSize)
  row.value:SetText(amount);row.valueText=amount
  local limit=row:GetWidth()-row.nameLeft-48
  local measured=row.value:GetStringWidth()
  if measured>limit then
   L.Font(row.value,cfg,max(7,math.floor(row.fontSize*limit/measured)))
   measured=row.value:GetStringWidth()
  end
  row.valueWidth=measured
 end
 local nameWidth=max(14,row:GetWidth()-row.nameLeft-row.valueWidth-11)
 if newActor or row.nameWidth~=nameWidth then
  row.nameWidth=nameWidth
  row.name:SetWidth(nameWidth)
  row.name:SetText(E.FitUnitName and E.FitUnitName(row.name,actor.name,nameWidth)or actor.name)
 end
 if actor.guid==playerGUID then
  if not row.mark:IsShown()then row.mark:Show()end
 elseif row.mark:IsShown()then row.mark:Hide()end
 local coords,path=L.Icon(cfg.iconMode,actor.class,role,specIcon)
 if coords then
  if path~=row.iconPath then row.iconPath=path;row.icon:SetTexture(path)end
  if coords~=row.iconCoords then row.iconCoords=coords;row.icon:SetTexCoord(unpack(coords))end
  if not row.icon:IsShown()then row.icon:Show()end
 elseif row.icon:IsShown()then row.icon:Hide()end
 if not row:IsShown()then row:Show()end
end

local demo={
 {guid='demo1',name='Alyra',class='MAGE',role='DAMAGER',damage=24612,specIcon=[[Interface\Icons\Spell_Frost_FrostBolt02]]},
 {guid='demo2',name='Brennan',class='WARRIOR',role='TANK',damage=17398,specIcon=[[Interface\Icons\Ability_Warrior_DefensiveStance]]},
 {guid='demo3',name='Liora',class='DRUID',role='HEALER',damage=8903,specIcon=[[Interface\Icons\Spell_Nature_HealingTouch]]},
}

function L.PaintPreview(frame,cfg,expanded,unitTexture)
 L.LayoutView(frame,cfg,expanded,unitTexture)
 L.SetHeaderVisible(frame,expanded==true or not cfg.headerOnHover)
 L.PaintHeader(frame,'damage','pull',51,false)
 frame.empty:Hide()
 if not cfg.collapsed or expanded then
  for i,row in ipairs(frame.rows)do
   local actor=demo[i]
   if actor then L.PaintRow(row,cfg,actor,'damage',51,50913,demo[1].damage,actor.role,actor.specIcon,'demo3')
   else row:Hide()end
  end
 end
 frame:SetAlpha(cfg.hidden and .55 or 1)
 frame:Show()
end
end

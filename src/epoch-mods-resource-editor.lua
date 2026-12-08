-- Native layout preview with one inspector shared by configuration and arrangement.
do
(function()
local E=EpochModsStormscion
local U=E and E.ResourceConfigUI
if not U then return end
local R=function()return E.Resources end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local LINE=[[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\TimerLine.tga]]
local METER_LINE=[[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\MeterLine.tga]]
local ROW_WIDTH,ROW_HEIGHT=332,20
local ROW_TOP,EDITOR_PREVIEW_BOTTOM=146,182
local ACTION_WIDTH=22
local ACTION_COLUMNS={208,232,257,283,308}
local PREVIEW_TOP,PREVIEW_READOUT_SPACE=22,30
local ADD_CONTROLS_Y=(PREVIEW_TOP+EDITOR_PREVIEW_BOTTOM-PREVIEW_READOUT_SPACE)/2
local PREVIEW_X,PREVIEW_ICON=172,15
local PREVIEW_ICON_GAP,PREVIEW_LABEL_WIDTH=4,40
local HOVER_GRACE,TOOLS_WIDTH,TOOLS_SPACE=1.1,98,26
local editor,details
function E.ApplyResourceConfigScale()
 local scale=E.GetConfigScale()
 if details then details:SetScale(details.dock and 1 or scale)end
end
local function visible(w)return w and(w.IsVisible and w:IsVisible()or(not w.IsVisible and w:IsShown()))end
local function status(ok,message)
 if ok==false and message then E.Print(message)end
 if ok~=false then E.RefreshConfigFooterAfterEdit()end
end
local function sideName(model,side)if model.horizontal then return side=='left'and'Top'or'Bottom'end;return side=='left'and'Left'or'Right'end
local function fieldVisible(f)
 if f.visible and not f.visible()then return false end
 local rule=f.visibleWhen;if not rule then return true end
 local value=U.Get('resources',rule.key)
 if rule.notEquals~=nil then return value~=rule.notEquals end
 return value==rule.equals
end
local function clone(t)local r={};for k,v in pairs(t)do r[k]=v end;return r end
local function smallButton(parent,label,width,fn)
 local b=U.Button(parent,label,width,fn);b:SetHeight(ROW_HEIGHT);U.Font(b:GetFontString(),9);return b
end
local function saveDetails(w)
 local point,_,relative,x,y=w:GetPoint()
 EpochModsStormscionDB.resourceDetailsWindow={point=point,relative=relative,x=x,y=y}
end
local function foregroundDetails(w)
 if w.dock then return end
 -- Both windows use DIALOG. A UIParent sibling otherwise starts below the
 -- main window's nested scroll/content frames, exposing their text through
 -- our backdrop. Raise the entire details tree before creating its controls.
 local main=E.configWindow;local level=main and main:GetFrameLevel()or 0
 if main and main.content then level=math.max(level,main.content:GetFrameLevel())end
 w:SetFrameStrata('DIALOG');w:SetFrameLevel(math.max(w:GetFrameLevel(),level+40))
end
local function finishDetails(w,apply)
 local saved=w.resourceSnapshot
 w.resourceSnapshot=nil
 if w.blocker then w.blocker:Hide()end
 if saved and not apply then
  local settings=E.Settings('resources')
  wipe(settings)
  for key,value in pairs(saved)do settings[key]=value end
  E.CPA.RequestApply('resources')
  E.RefreshConfigFooterAfterEdit()
 end
end
local function buildDetails()
 if details then return details end
 local w=CreateFrame('Frame','EpochModsResourceDetails',UIParent);details=w;w.pages={}
 w:SetSize(400,470);w.uiPopupBounds=true;w:SetFrameStrata('DIALOG')
 foregroundDetails(w)
 w.title=U.Text(w,'Resource settings',12,-10,12,254);w.title:SetHeight(18)
 w.subtitle=U.Text(w,'Changes apply live outside combat.',12,-31,9,370);w.subtitle:SetHeight(16)
 U.Divider(w,'TOP',-49,12,.72)
 local function dismiss()
  w:Hide()
  if w.dock and w.dock.page.refresh then w.dock.page.refresh()end
 end
 w:SetScript('OnHide',function()
  if E.HideSpellSearch then E.HideSpellSearch()end
  if w.resourceSnapshot and ColorPickerFrame and ColorPickerFrame:IsShown()then ColorPickerFrame:Hide()end
  finishDetails(w,false)
  if E.RefreshResourceEditor then E.RefreshResourceEditor()end
 end)
 E.CPA.ConfigureArrangementPanel(w,{dismiss=dismiss,onMoved=saveDetails,canDrag=function(self)
  if self.dock or InCombatLockdown()then return false end
  foregroundDetails(self);return true
 end})
 w.apply=smallButton(w,'Apply',80,function()finishDetails(w,true);w:Hide()end)
 w.apply:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',-12,14);w.apply:Hide()
 w:SetScale(E.GetConfigScale())
 w.scroll=CreateFrame('ScrollFrame',nil,w);w.scroll:SetSize(352,350);w.scroll:SetPoint('TOPLEFT',w,'TOPLEFT',12,-54)
 w.content=CreateFrame('Frame',nil,w.scroll);w.content:SetSize(352,350);w.scroll:SetScrollChild(w.content)
 w.bar=CreateFrame('Slider',nil,w);E.UIControls.Scrollbar(w.bar,12,350)
 w.bar:SetPoint('TOPLEFT',w.scroll,'TOPRIGHT',8,0);w.bar:SetValueStep(24)
 local syncing=false
 local function scrollTo(v)
  v=math.max(0,math.min(w.range or 0,tonumber(v)or 0));w.offset=v;w.scroll:SetVerticalScroll(v);w.scroll:SetHorizontalScroll(0)
  if not syncing then syncing=true;w.bar:SetValue(v);syncing=false end
 end
 w.bar:SetScript('OnValueChanged',function(_,v)scrollTo(v)end)
 w.scroll:EnableMouseWheel(true);w.scroll:SetScript('OnMouseWheel',function(_,delta)scrollTo((w.offset or 0)-delta*36)end)
 w.SetScroll=scrollTo
 w.move=smallButton(w,'Swap bar with...',nil,function()
  local key=w.lane;if not key then return end
  local model=R().TimerLanes.GetLayout();local options={}
  for _,side in ipairs({'left','right'})do for _,item in ipairs(model[side].items)do
   if item.kind=='lane'and item.key~=key then options[#options+1]={value=item.key,label=sideName(model,side)..': '..item.role..' - '..item.label}end
  end end
  E.ResourceChoiceMenu(w.move,options,nil,function(target)
   status(R().TimerLanes.SwapAssignments(key,target));E.OpenResourceDetails('lane',target,w.resourceSnapshot~=nil)
  end)
 end);w.move:SetPoint('BOTTOMLEFT',w,'BOTTOMLEFT',12,14)
 w:Hide();return w
end
local function positionDetails(w,dock)
 if w.dock==dock and w.placed then return end
 w.dock,w.placed=dock,true
 w:ClearAllPoints()
 if dock then
  if w.SetParent then w:SetParent(dock)end
  w:SetFrameStrata(dock.GetFrameStrata and dock:GetFrameStrata()or'DIALOG');w:SetFrameLevel(dock:GetFrameLevel()+2)
  w:SetScale(1);w:SetWidth(dock:GetWidth());w:SetClampedToScreen(false)
  w.scroll:SetWidth(dock:GetWidth()-32);w.content:SetWidth(w.scroll:GetWidth())
  w:SetPoint('TOPLEFT',dock,'TOPLEFT',0,-(dock.baseHeight or dock:GetHeight())-8)
 else
  if w.SetParent then w:SetParent(UIParent)end
  w:SetSize(400,470);w:SetClampedToScreen(true);w:SetScale(E.GetConfigScale())
  w.scroll:SetSize(352,350);w.content:SetWidth(352)
  local saved=EpochModsStormscionDB.resourceDetailsWindow or{}
  local valid={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
  if valid[saved.point]and valid[saved.relative]then
   w:SetPoint(saved.point,UIParent,saved.relative,tonumber(saved.x)or 0,tonumber(saved.y)or 0)
  else w:SetPoint('TOPLEFT',E.configWindow or UIParent,'TOPRIGHT',12,0)end
  foregroundDetails(w)
 end
end
local function detailFields(kind,key)
 local lanes=R().TimerLanes;if kind=='lane'and lanes.EnsureEditorSection then lanes.EnsureEditorSection(key)end
 local schema=E.CPA.schemas.resources;local fields={};local id=kind=='lane'and'lane_'..key or key
 local sharedText={readoutFormat=true,['common.abbreviated']=true,['common.fontSize']=true,['common.outline']=true,
  statusTextInherit=true,['common.warnings']=true,statusIcons=true,statusIconSquares=true}
 local segmentText={textEnabled=true,textMode=true,textColor=true,hideText=true,stackedReadout=true,textFontSize=true,textOutline=true}
 for _,section in ipairs(schema.sections)do
  for _,f in ipairs(section.fields)do
   if kind~='status' and section.id==id or kind=='status' and
    (sharedText[f.key] or section.id==key and f.key and segmentText[f.key:match('%.([^.]*)$')])then
    fields[#fields+1]=clone(f)
   end
  end
 end
 if kind=='lane'and not schema.compactControls then
  local sourceKey='lanes.'..key..'Source'
  fields[#fields+1]={key='lanes.castWidth',label='Cast width',type='range',min=3,max=20,step=.5,visibleWhen={key=sourceKey,equals=2}}
  fields[#fields+1]={key='lanes.swingWidth',label='Swing width',type='range',min=1,max=20,step=.5,visible=function()local s=R().GetSettings().lanes[key..'Source'];return s==9 or s==10 end}
  fields[#fields+1]={key='lanes.width',label='Duration bar width',type='range',min=1,max=20,step=.5,visible=function()local s=R().GetSettings().lanes[key..'Source'];return s~=2 and s~=9 and s~=10 end}
  fields[#fields+1]={key='lanes.opacity',label='Fill opacity (all bars)',type='range',min=0,max=100,step=5}
  fields[#fields+1]={key='lanes.backdropColor',label='Backdrop color (all bars)',type='color'}
  fields[#fields+1]={key='lanes.backdropOpacity',label='Backdrop opacity (all bars)',type='range',min=0,max=100,step=5}
 end
 if kind=='lane'and schema.compactControls then
  for _,section in ipairs(schema.sections)do if section.id=='combo'then for _,original in ipairs(section.fields)do
   local field=clone(original);local rule=field.visibleWhen
   field.visible=function()
    local l=R().TimerLanes
    return l.HasListCombo and l.HasListCombo(l.GetItems(key))and(not rule or U.Get('resources',rule.key)==rule.equals)
   end
   fields[#fields+1]=field
  end end end
 end
 for _,f in ipairs(fields)do if f.type=='select'then f.menu=true end end
 return fields
end
function E.RefreshResourceDetails()
 local w=details;if not visible(w)or not w.current then return end
 if not E.ModuleEnabled('resources')then w:Hide();return end
 local page=w.current;local y=-4
 page:SetWidth(w.scroll:GetWidth())
 for _,row in ipairs(page.controls)do row.refresh()end
 local function applicable(row)return fieldVisible(row.field)end
 y=y-U.PlaceSectionResets(page.controls,page,page:GetWidth()-8,y,applicable)
 U.LayoutControlRows(page.controls,applicable,function(row,other,height)
  if row.sectionReset then return end
  row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',6,y)
  if other then other:ClearAllPoints();other:SetPoint('TOPLEFT',page,'TOPLEFT',234,y)end
  y=y-height-2
 end,nil,false)
 local height=math.max(w.dock and 20 or 350,-y+8)
 if w.dock then w.scroll:SetHeight(height);w:SetHeight(62+height+(w.lane and 34 or 0))end
 page:SetHeight(height);w.content:SetHeight(height);w.range=w.dock and 0 or height-350
 w.bar:SetMinMaxValues(0,w.range);w.SetScroll(w.offset or 0)
 if w.range>0 then w.bar:Show()else w.bar:Hide()end
end
function E.OpenResourceSpellEffects(key)
 if InCombatLockdown()then return false,'Edit spell effects outside combat.'end
 if visible(details)then finishDetails(details,true);details:Hide()end
 return E.SpellEffects.Open(1,nil,key)
end
function E.OpenResourceDetails(kind,key,floating)
 if not floating and kind=='meter'and(key=='shield'or key=='lane_appearance')and E.SelectConfigSection then
  if details then details:Hide()end
  if E.SelectConfigSection('resources',key)then return end
 end
 local main=E.configWindow
 local arranging=E.Setup and E.Setup.layoutEditing
 local dock=not floating and not arranging and visible(main)and editor and main.pages[main.selectedTab]==editor.page and editor
 if dock and not visible(dock) and E.SelectConfigSection then E.SelectConfigSection('resources','layout')end
 if dock and not visible(dock)then dock=nil end
 local w=buildDetails()
 if w.resourceSnapshot and not floating then w:Hide()end
 positionDetails(w,dock);foregroundDetails(w)
 E.CPA.SetPanelAppearance(w,'window',floating and 1 or nil)
 if floating then
  w.resourceSnapshot=w.resourceSnapshot or E.CPA.Copy(E.Settings('resources'))
  if main then
   if not w.blocker then
    w.blocker=CreateFrame('Frame',nil,UIParent);w.blocker:EnableMouse(true)
    w.blocker:EnableMouseWheel(true);w.blocker:SetScript('OnMouseWheel',function()end)
   end
   w.blocker:SetAllPoints(main);w.blocker:SetFrameStrata('DIALOG');w.blocker:SetFrameLevel(w:GetFrameLevel()-1);w.blocker:Show()
  end
  w.apply:Show()
 else w.apply:Hide()end
 U.Tip(w.close,floating and 'Cancel changes and return to the preview.' or 'Close settings.')
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if E.HideSpellSearch then E.HideSpellSearch()end
 if ColorPickerFrame and ColorPickerFrame.IsShown and ColorPickerFrame:IsShown()then ColorPickerFrame:Hide()end
 local id=kind..':'..key;local page=w.pages[id]
 if not page then
  page=CreateFrame('Frame',nil,w.content);page:SetSize(352,350);page:SetPoint('TOPLEFT',w.content,'TOPLEFT',0,0)
  page.controls={};page.module='resources';page.refresh=E.RefreshResourceDetails
  for _,field in ipairs(detailFields(kind,key))do
   if field.type=='spelllist'and E.BuildResourceSpellPicker then E.BuildResourceSpellPicker(page,field)else U.Field(page,'resources',field)end
  end
  w.pages[id]=page
 end
 for _,p in pairs(w.pages)do p:Hide()end
 w.current=page;w.lane=kind=='lane'and key or nil;w.context=id;w.offset=0;page:Show()
 w.title:SetText(kind=='status' and 'Status text' or kind=='lane'and'Bar settings'or(key=='lane_appearance'and'Widths, colors and backdrops'or(key=='layout'and'Group layout'or(key:gsub('^%l',string.upper)..' meter'))))
 local subtitle= floating and 'Apply to keep these changes.' or 'Changes apply live outside combat.'
 if kind=='lane'then
  local model=R().TimerLanes.GetLayout()
  for _,side in ipairs({'left','right'})do for _,item in ipairs(model[side].items)do
   if item.key==key and item.kind=='lane'then
    subtitle=sideName(model,side)..' · '..item.label
   end
  end end
 end
 w.subtitle:SetText(subtitle)
 if w.lane then w.move:Show()else w.move:Hide()end
 if dock then w:Show()else E.CPA.ShowArrangementPanel(w)end
 E.RefreshResourceDetails()
 if dock then
  dock.page.refresh()
  local _,_,_,_,y=dock:GetPoint()
  if main.ScrollTo then main.ScrollTo((dock.baseHeight or dock:GetHeight())-(y or 0)-24)end
 end
 return w
end
local function texture(parent,pool,i,level)
 level=level or -2
 parent.previewLayers=parent.previewLayers or{}
 local layer=parent.previewLayers[level]
 if not layer then
  local host=CreateFrame('Frame',nil,parent);host:SetAllPoints(parent);host:EnableMouse(false)
  host:SetFrameLevel(parent:GetFrameLevel()+level+4)
  layer={host=host,textures={},used=0};parent.previewLayers[level]=layer
 end
 local frameLevel=parent:GetFrameLevel()+level+4
 if layer.host:GetFrameLevel()~=frameLevel then layer.host:SetFrameLevel(frameLevel)end
 layer.used=layer.used+1
 local t=layer.textures[layer.used]
 if not t then
  t=layer.host:CreateTexture(nil,'ARTWORK');layer.textures[layer.used]=t;pool[#pool+1]=t
 end
 t.previewLevel=level
 t.previewItemKey=parent.paintingKey
 t:SetAlpha(1)
 return t
end
local function finishPreview(panel)
 for _,layer in pairs(panel.previewLayers or{})do
  for i=layer.used+1,#layer.textures do layer.textures[i]:Hide()end
 end
end
local function previewPill(panel,count,item,x,y,width,height,from,to,col,opacity,level)
 if to<=from then return count end
 if item.previewReverse then from,to=1-to,1-from end
 count=count+1;local t=texture(panel,panel.art,count,level)
 t:SetTexture(item.texture);t:SetTexCoord(from,to,0,1);t:ClearAllPoints()
 t:SetPoint('TOPLEFT',panel,'TOPLEFT',x-width/2+width*from,-y+height/2)
 t:SetSize(width*(to-from),height);t:SetVertexColor(col[1],col[2],col[3],opacity);t:Show()
 return count
end
local function stroke(parent,pool,start,x,y,curve,height,width,color,opacity,fraction,horizontal,level,previewX,from,meter)
 local steps=40;local count=start
 local function point(t)
  local a=x+math.sin(math.pi*t)*curve;local b=y-(t-.5)*height
  if horizontal then return previewX+(t-.5)*height,y-(a-previewX)end
  return a,b
 end
 for i=1,steps do
  local t1=math.max(from or 0,(i-1)/steps);local t2=math.min(i/steps,fraction)
  if t2>t1 then
   count=count+1;local t=texture(parent,pool,count,level)
   local x1,y1=point(t1);local x2,y2=point(t2);local dx,dy=x2-x1,y2-y1
   local len=math.max(.001,math.sqrt(dx*dx+dy*dy));local nx,ny=dy/len*width/2,-dx/len*width/2
   if meter then
    if horizontal then nx,ny=0,-width/2 else nx,ny=-width/2,0 end
   end
   local l,r=math.min(x1,x2)-math.abs(nx),math.max(x1,x2)+math.abs(nx)
   local b,u=math.min(y1,y2)-math.abs(ny),math.max(y1,y2)+math.abs(ny)
   local function uv(a,z)local vx,vy=a-x1+nx,z-y1+ny;local det=2*nx*dy-2*ny*dx;return(vx*dy-vy*dx)/det,1-(2*nx*vy-2*ny*vx)/det end
   local a,b1=uv(l,b);local c,d=uv(l,u);local e,f=uv(r,b);local g,h=uv(r,u)
   t:SetTexture(meter and METER_LINE or LINE);t:SetTexCoord(a,b1,c,d,e,f,g,h);t:ClearAllPoints();t:SetPoint('TOPLEFT',parent,'TOPLEFT',l,-b)
   t:SetSize(math.max(.01,r-l),math.max(.01,u-b));t:SetVertexColor(color[1],color[2],color[3],opacity);t:Show()
  end
 end
 return count
end
local function eachPreviewRegion(panel,visit)
 for _,layer in pairs(panel.previewLayers or {})do
  for i=1,layer.used do visit(layer.textures[i])end
 end
 for _,label in ipairs(panel.readouts or {})do if label:IsShown()then visit(label)end end
 for _,icon in ipairs(panel.icons or {})do if icon:IsShown()then visit(icon)end end
end
local function focusPreview(editor,key)
 if editor.previewHoverKey==key then return end
 editor.previewHoverKey=key
 local function shade(region)
  if region:IsShown()then region:SetAlpha(key and region.previewItemKey~=key and .1 or 1)end
 end
 for _,panel in pairs(editor.panels)do eachPreviewRegion(panel,shade)end
end
local function clearPreviewHover(editor)
 editor:SetScript('OnUpdate',nil)
 local target=editor.previewHoverTarget
 if not target then return end
 local panel=target:GetParent()
 editor.previewHoverTarget=nil
 panel.selection:Hide()
 panel.moveTools:Hide()
 E.HideConfigTooltip(panel.moveTools)
 focusPreview(editor,nil)
end
local function deferPreviewClear(editor)
 local timeLeft=HOVER_GRACE
 editor:SetScript('OnUpdate',function(self,elapsed)
  timeLeft=timeLeft-elapsed
  if timeLeft<=0 then clearPreviewHover(self)end
 end)
end
local function stopPreviewMotion(editor)
 local motion=editor.motion
 motion:SetScript('OnUpdate',nil)
 local done=motion.finish
 motion.finish=nil
 if done then done()end
end
local function animatePreview(editor,duration,step,done)
 stopPreviewMotion(editor)
 local elapsed=0
 editor.motion.finish=function()step(1);if done then done()end end
 editor.motion:SetScript('OnUpdate',function(_,delta)
  elapsed=elapsed+delta
  if elapsed>=duration then stopPreviewMotion(editor)
  else step(elapsed/duration)end
 end)
 step(0)
end
local function fadePreviewItem(editor,panel,item,done)
 if not panel.previewRows[item.key]then done();return end
 clearPreviewHover(editor)
 animatePreview(editor,.12,function(progress)
  eachPreviewRegion(panel,function(region)
   if region.previewItemKey==item.key then region:SetAlpha(1-progress)end
  end)
 end,done)
end
local function movePreview(editor,previewBefore)
 local movers={}
 for _,panel in pairs(editor.panels)do
  eachPreviewRegion(panel,function(region)
   local key=region.previewItemKey
   local old=previewBefore[key]
   local new=panel.previewPositions[key]
   if old and new then
    if old.panel~=panel then movers[#movers+1]={region=region}
    else
     local offset=old.position-new
     if math.abs(offset)>.5 then
      local point,relative,relativePoint,x,y=region:GetPoint()
      movers[#movers+1]={region=region,point=point,relative=relative,relativePoint=relativePoint,x=x,y=y,
       dx=panel.horizontal and 0 or offset,dy=panel.horizontal and offset or 0}
     end
    end
   end
  end)
 end
 if #movers==0 then return end
 animatePreview(editor,.17,function(progress)
  local remaining=(1-progress)^2
  for _,item in ipairs(movers)do
   if item.point then
    local region=item.region
    region:ClearAllPoints()
    region:SetPoint(item.point,item.relative,item.relativePoint,item.x+item.dx*remaining,item.y+item.dy*remaining)
   else
    local hover=editor.previewHoverKey
    item.region:SetAlpha(progress*(hover and item.region.previewItemKey~=hover and .1 or 1))
   end
  end
 end)
end
local function rememberPreviewMove(editor)
 stopPreviewMotion(editor)
 local before={}
 for _,panel in pairs(editor.panels)do
  for key,position in pairs(panel.previewPositions)do before[key]={panel=panel,position=position}end
 end
 editor.previewBeforeMove=before
end
local function showPreviewTools(panel,target)
 local toolbar=panel.moveTools
 local row=panel.previewRows[target.previewKey]
 if not row then toolbar:Hide();return end
 if toolbar.row==row and toolbar:IsShown()then return end
 toolbar.row=row
 local x=math.max(TOOLS_WIDTH/2+6,math.min(panel:GetWidth()-TOOLS_WIDTH/2-6,row.previewX))
 toolbar:ClearAllPoints();toolbar:SetPoint('TOP',panel,'TOPLEFT',x,-panel.toolsTop)
 local offset=row.before.actionAvailable and 0 or 25
 for _,button in ipairs(toolbar.actions)do
  local control=row[button.action]
  local show=control.actionAvailable and (button.horizontal==nil or button.horizontal==panel.horizontal)
  if show then
   button:ClearAllPoints();button:SetPoint('TOPLEFT',toolbar,'TOPLEFT',offset,0)
   if button.action=='transfer'then
    local anchor=panel.moveMenuAnchor
    anchor:ClearAllPoints();anchor:SetPoint('TOPLEFT',panel,'TOPLEFT',x-TOOLS_WIDTH/2+offset,-panel.toolsTop)
   end
   offset=offset+25
   if control.iconDisabled then button:Disable()else button:Enable()end
   button:Show()
  else button:Hide()end
 end
 toolbar:Show()
end
local function previewTarget(panel,x,y,w,h,kind,key,label)
 if not panel.interactive then return end
 local i=panel.hitCount+1;panel.hitCount=i
 local b=panel.hits[i]
 if not b then
  b=CreateFrame('Button',nil,panel);panel.hits[i]=b
  b:SetFrameLevel(panel:GetFrameLevel()+12)
  local owner=panel:GetParent()
  b:SetScript('OnEnter',function(self)
   local previous=owner.previewHoverTarget
   if previous and previous:GetParent()~=panel then clearPreviewHover(owner)end
   owner:SetScript('OnUpdate',nil)
   owner.previewHoverTarget=self
   focusPreview(owner,self.previewKey)
   panel.selection:SetText(self.previewLabel);panel.selection:Show()
   showPreviewTools(panel,self)
  end)
  b:SetScript('OnLeave',function(self)
   if owner.previewHoverTarget==self then deferPreviewClear(owner)end
  end)
  b:SetScript('OnHide',function(self)
   if owner.previewHoverTarget==self then clearPreviewHover(owner)end
  end)
  b:SetScript('OnClick',function(self)
   clearPreviewHover(owner)
   if self.previewKind=='status'and E.SelectConfigSection and E.SelectConfigSection('resources','text')then return end
   E.OpenResourceDetails(self.previewKind,self.previewKey,true)
  end)
 end
 b.previewKind,b.previewKey,b.previewLabel=kind,key,label
 b:ClearAllPoints();b:SetPoint('CENTER',panel,'TOPLEFT',x,-y)
 b:SetSize(math.max(4,w),math.max(4,h));b:Show()
end
local function previewReadoutHeight(model,item)
 local text=(item.placeholder or model.showStatus and item.showStatus~=false)and item.statusText
 if not text or model.predictionOpacity~=nil then return 0 end
 local size=item.previewTextSize and math.max(5,math.min(18,item.previewTextSize*.55))or 7
 local _,breaks=text:gsub('\n','')
 return math.ceil((size+2)*(breaks+1)+2),size
end
local function previewTextWidth(label,text,fontSize)
 local measured=label.GetStringWidth and label:GetStringWidth()or 0
 local longest=0
 text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
 for line in (text..'\n'):gmatch('(.-)\n')do
  longest=math.max(longest,#line)
 end
 return math.max(12,math.ceil(math.max(measured,longest*fontSize*.66)+4))
end
local function previewIconPath(model,item)
 if model.predictionOpacity~=nil then return end
 return item.icons and item.icons[1] or item.showIcon and item.icon
end
local function placePreviewIcon(x,y,occupied,size)
 local left,right=x-size/2,x+size/2
 local previous
 repeat
  previous=y
  for _,box in ipairs(occupied)do
   if right+PREVIEW_ICON_GAP>box.left and left<box.right+PREVIEW_ICON_GAP
      and y+size+PREVIEW_ICON_GAP>box.top and y<box.bottom+PREVIEW_ICON_GAP then
    y=box.bottom+PREVIEW_ICON_GAP
   end
  end
 until previous==y
 occupied[#occupied+1]={left=left,right=right,top=y,bottom=y+size}
 return y
end
local function fitPreviewItems(items,scale,available)
 local visible,positions={},{}
 for index,item in ipairs(items)do
  if item.previewVisible~=false then
   visible[#visible+1]=item;positions[item]=index
  end
 end
 table.sort(visible,function(a,b)
  if a.position==b.position then return positions[a]<positions[b]end
  return a.position<b.position
 end)
 local gap=math.min(9,available/(2*math.max(1,#visible-1)))
 local function place(factor)
  local left,right=math.huge,-math.huge
  local previous,previousX,previousHalf
  for _,item in ipairs(visible)do
   local x=item.position*factor
   local half=item.width*factor/2
   if item.tickerGain then half=math.max(half,(PREVIEW_ICON+3)/2+(item.iconRingWidth or 0)*factor)end
   if previous then
    local bend=math.max(0,(previous.curve-item.curve)*16)
    x=math.max(x,previousX+previousHalf+half+bend*factor+gap)
   end
   local curve=item.curve*16*factor
   left=math.min(left,x-half+math.min(0,curve))
   right=math.max(right,x+half+math.max(0,curve))
   positions[item]=x
   previous,previousX,previousHalf=item,x,half
  end
  return left,right
 end
 local left,right=place(scale)
 if right-left>available then
  local lower,upper=0,scale
  for _=1,10 do
   local trial=(lower+upper)/2
   left,right=place(trial)
   if right-left>available then upper=trial else lower=trial end
  end
  scale=lower
  left,right=place(scale)
 end
 return scale,(left+right)/2,positions
end
local function draw(panel,items,model)
 panel.hits=panel.hits or{};panel.hitCount=0
 for _,hit in ipairs(panel.hits)do hit:Hide()end
 local previewX=panel.previewX or PREVIEW_X
 local previewTop=panel.previewTop or PREVIEW_TOP
 local rowTop=panel.previewBottom or (panel.interactive and EDITOR_PREVIEW_BOTTOM or ROW_TOP)
 for _,layer in pairs(panel.previewLayers or{})do layer.used=0 end
 local low,high=math.huge,-math.huge;local maxHeight=0
 local readoutSpace=PREVIEW_READOUT_SPACE
 for _,item in ipairs(items)do
  if item.previewVisible~=false then
   low=math.min(low,item.position-item.width/2+math.min(0,item.curve*16))
   high=math.max(high,item.position+item.width/2+math.max(0,item.curve*16))
   maxHeight=math.max(maxHeight,item.combo and item.width*5/3 or (item.height or item.width))
   local badgeSize=item.key=='health'and model.previewBadgeSize or PREVIEW_ICON+3
   local badge=previewIconPath(model,item)and badgeSize or 0
   readoutSpace=math.max(readoutSpace,previewReadoutHeight(model,item)+badge+6)
  end
 end
 local span=model.span or 171;local padding=model.padding or 4
 if low==math.huge then
  panel.previewMidY=(previewTop+rowTop)/2
  for _,label in ipairs(panel.readouts or{})do label:Hide()end
  for _,icon in ipairs(panel.icons or{})do icon:Hide()end
  finishPreview(panel);return rowTop
 end
 local previewSpan=math.max(1,rowTop-previewTop-readoutSpace)
 local previewY=previewTop+previewSpan/2
 panel.previewMidY=previewY
 local available=model.horizontal and previewSpan or panel.previewWidth or 260
 local zoom=panel.interactive and .90 or .75
 local scale=math.min(zoom,available/math.max(1,high-low),previewSpan/math.max(1,span+2*padding+maxHeight))
 local center=(low+high)/2*scale
 local displayPositions
 if panel.interactive then scale,center,displayPositions=fitPreviewItems(items,scale,available)end
 local count=0
 panel.readouts=panel.readouts or{};panel.icons=panel.icons or{}
 for _,label in ipairs(panel.readouts)do label:Hide()end
 for _,icon in ipairs(panel.icons)do icon:Hide()end
 local readoutCount=0
 local iconRequests,occupied={},{}
 for _,item in ipairs(items)do
  local position=displayPositions and displayPositions[item] or item.position*scale
  local x=previewX+position-center;local curve=item.curve*16*scale
  if panel.interactive then
   panel.previewCenters[item.key]=model.horizontal and previewX or x
   if item.previewVisible~=false then panel.previewPositions[item.key]=x end
  end
  panel.paintingKey=item.key
  local col=item.enabled and item.color or{.28,.32,.37};local opacity=item.enabled and(item.opacity or 1)or .5
  if item.previewRoute then opacity=opacity*.65 end
  if item.previewVisible~=false then
  if item.kind=='meter'and item.continuous then
   local width=math.max(.5,item.width*scale*.91)
   local height=(span+2*padding)*scale
   local fraction=item.previewFraction or .72
   local background=item.previewBackdrop or{.12,.16,.18,.5}
   count=stroke(panel,panel.art,count,x,previewY,curve,height,width,background,background[4]or opacity,1,model.horizontal,-3,previewX,nil,true)
   local function ribbon(offset,thickness,color,alpha,first,last,level)
    if item.previewReverse then first,last=1-last,1-first end
    count=stroke(panel,panel.art,count,x+offset,previewY,curve,height,thickness,color,alpha,last,model.horizontal,level,previewX,first,true)
   end
   ribbon(0,width,col,opacity,0,fraction,-2)
   if model.predictionOpacity and model.predictionOpacity>0 then
    ribbon(0,width,col,opacity*model.predictionOpacity,fraction,.92,-1)
   elseif item.mergeMode then
    local rim=width*math.min(.5,(item.shellThickness or 15)/100)
    for _,side in ipairs({-1,1})do
     if rim>0 then ribbon(side*(width-rim)/2,rim,item.shieldColor,item.shieldOpacity or opacity,0,.25,-1)end
    end
   end
  elseif item.kind=='meter'then
   for i=1,item.segments do
    local at=(i-1)/math.max(1,item.segments-1)
    local xx=x+math.sin(math.pi*at)*curve;local yy=previewY+(at-.5)*span*scale
    if model.horizontal then xx,yy=previewX+(at-.5)*span*scale,previewY-(xx-previewX)end
    -- Scale the whole group uniformly; independent minimum pill sizes made
    -- narrow layouts overlap their neighboring timer lanes in this preview.
    local width,height=math.max(.5,item.width*scale),math.max(.5,item.height*scale*(item.previewFraction and 1 or .75));if model.horizontal then width,height=height,width end
    local rank=model.horizontal and i-1 or item.segments-i
    if item.previewReverse then rank=item.segments-1-rank end
    local fraction=item.previewFraction or .72
    local hp=math.max(0,math.min(1,item.segments*fraction-rank))
    if item.key~='shield'or model.predictionOpacity~=nil or item.previewFraction or item.mergeMode then
     local background=item.previewBackdrop or {.12,.16,.18,.65}
     count=previewPill(panel,count,item,xx,yy,width,height,0,1,background,background[4]or opacity,-3)
    end
    if model.predictionOpacity~=nil then
     count=previewPill(panel,count,item,xx,yy,width,height,0,hp,col,opacity,-2)
     local predicted=math.max(0,math.min(1,item.segments*.92-rank))
     if model.predictionOpacity>0 then
      count=previewPill(panel,count,item,xx,yy,width,height,hp,predicted,col,opacity*model.predictionOpacity,-1)
     end
    elseif item.mergeMode then
     local shield=math.max(0,math.min(1,item.segments*.25-rank))
     count=previewPill(panel,count,item,xx,yy,width,height,0,hp,col,opacity,-2)
     if shield>0 then
      count=previewPill(panel,count,item,xx,yy,width,height,0,shield,item.shieldColor,item.enabled and(item.shieldOpacity or opacity)or .5,-1)
      local fraction=math.max(.05,math.min(.5,(item.shellThickness or 15)/100))
      if fraction<.5 then
       local inset=math.min(width,height)*fraction
       local iw,ih=math.max(.1,width-2*inset),math.max(.1,height-2*inset)
       local upto=math.max(0,math.min(1,(math.min(hp,shield)*width-inset)/iw))
       count=previewPill(panel,count,item,xx,yy,iw,ih,0,upto,col,opacity,0)
      end
     end
    else count=previewPill(panel,count,item,xx,yy,width,height,0,item.previewFraction and hp or 1,col,opacity)end
   end
  elseif item.combo then
   local native=item.comboStyle==1
   local length=(span+2*padding)*scale
   local meterLength=(item.comboSpan or span)*scale
   local combo=E.Resources.ComboPoints
   local size=combo.FitSize(math.max(.5,(item.comboSize or item.width)*scale),math.min(length,meterLength),item.comboStyle,model.horizontal)
   local fillSize=not native and combo.CustomCircleFillSize(size,scale)
   for i=1,5 do
    local at=combo.PointFraction(i,length,meterLength,size,item.comboStyle,model.horizontal,item.comboCompact)
    local along=(at-.5)*length
    local cross=math.sin(math.pi*at)*curve
    if item.comboCompact then cross=combo.SegmentBend(along,span*scale,model.segmentSteps or 0,curve)end
    local xx=x+cross;local yy=previewY-along
    if model.horizontal then xx,yy=previewX+along,previewY-(xx-previewX)end
    if not native then
     count=count+1
     local border=texture(panel,panel.art,count,-3)
     combo.StyleCustomCircleBorder(border,opacity)
     border:ClearAllPoints();border:SetPoint('CENTER',panel,'TOPLEFT',xx,-yy)
     border:SetSize(size,size);border:Show()
    end
    local function point(ready)
     count=count+1;local t=texture(panel,panel.art,count,ready and-1 or-2)
     t:SetTexture(native and [[Interface\ComboFrame\ComboPoint]]or [[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]])
     t:ClearAllPoints()
     local width,height,dx,dy=size,size,-size/2,size/2
     if native then width,height,dx,dy=combo.NativeArtBounds(size,ready)
     else width,height,dx,dy=fillSize,fillSize,-fillSize/2,fillSize/2 end
     t:SetPoint('TOPLEFT',panel,'TOPLEFT',xx+dx,-yy+dy)
     t:SetSize(width,height)
     if native then t:SetTexCoord(ready and .375 or 0,ready and .5625 or .375,0,1);t:SetVertexColor(1,1,1,opacity)
     else local c=ready and item.comboColor or item.comboEmptyColor;t:SetTexCoord(0,1,0,1);t:SetVertexColor(c[1],c[2],c[3],opacity)end
     t:Show()
    end
    point(false);if i<=3 then point(true)end
   end
  elseif not item.iconRingWidth then
   count=stroke(panel,panel.art,count,x,previewY,curve,(span+2*padding)*scale,math.max(.5,item.width*scale),item.background or model.background,item.backgroundOpacity or model.backgroundOpacity,1,model.horizontal,-3,previewX)
   count=stroke(panel,panel.art,count,x,previewY,curve,(span+2*padding)*scale,math.max(.5,item.width*scale),col,opacity*(item.fillOpacity or model.fillOpacity),item.placeholder and .36 or item.enabled and .65 or .12,model.horizontal,-2,previewX)
  end
  local extent=(span+2*padding)*scale
  for i=1,9 do
   local t=(i-.5)/9
   local hitX=x+math.sin(math.pi*t)*curve;local hitY=previewY+(t-.5)*extent
   local cross=math.max(4,item.width*scale*.91)
   if model.horizontal then previewTarget(panel,previewX+(t-.5)*extent,previewY-(hitX-previewX),extent/9,cross,item.kind,item.key,item.label)
   else previewTarget(panel,hitX,hitY,cross,extent/9,item.kind,item.key,item.label)end
  end
  local endDistance=span/2+(item.kind=='meter'and item.height*(item.previewFraction and .5 or .375)or padding)
  local endX,endY=x,previewY+endDistance*scale
  if model.horizontal then endX,endY=previewX-endDistance*scale,previewY-(x-previewX)end
  local textHeight,fontSize=previewReadoutHeight(model,item)
  if textHeight>0 then
   readoutCount=readoutCount+1;local label=panel.readouts[readoutCount]
   if not label then label=U.Text(panel,'',0,0,7,PREVIEW_LABEL_WIDTH);panel.readouts[readoutCount]=label;label:SetJustifyH('CENTER')end
   U.Font(label,fontSize,item.previewTextOutline)
   if label.SetWordWrap then label:SetWordWrap(false)end
   label:SetWidth(panel:GetWidth())
   label:SetText(item.statusText)
   local width=previewTextWidth(label,item.statusText,fontSize)
   label:SetWidth(width)
   label:ClearAllPoints()
   if model.horizontal then label:SetPoint('TOPRIGHT',panel,'TOPLEFT',endX-3,-endY+fontSize/2)else label:SetPoint('TOP',panel,'TOPLEFT',endX,-endY-2)end
   local color=item.previewTextColor or col
   label:SetTextColor(color[1],color[2],color[3],color[4]or 1);label:SetHeight(textHeight);label.previewItemKey=item.key
   label:SetAlpha(1);label:Show()
   local left=model.horizontal and endX-3-width or endX-width/2
   local top=model.horizontal and endY-fontSize/2 or endY+2
   occupied[#occupied+1]={left=left,right=left+width,top=top,bottom=top+textHeight}
   local kind=item.placeholder and 'lane' or 'status'
   previewTarget(panel,left+width/2,top+textHeight/2,width+4,textHeight+2,kind,item.key,
    item.placeholder and item.label or item.label..' status text')
  end
  local path=previewIconPath(model,item)
  if path then
   local y=endY+textHeight+PREVIEW_ICON_GAP
   if model.horizontal then y=math.max(y,previewTop+previewSpan+PREVIEW_ICON_GAP)end
   local size=item.key=='health'and model.previewBadgeSize or math.max(PREVIEW_ICON-2,math.min(PREVIEW_ICON+3,item.width*scale))
   local width=item.iconRingWidth and item.iconRingWidth*scale or 0
   local iconX=endX
   if item.tickerGain then
    iconX=model.horizontal and previewX or x+curve
    y=(model.horizontal and previewY-(x+curve-previewX)or previewY)-(size+2*width)/2
   end
   iconRequests[#iconRequests+1]={x=iconX,y=y,path=path,color=item.iconColors and item.iconColors[1],key=item.key,size=size,
    label=item.label,ringWidth=width,ringColor=item.color,ringProgress=item.iconRingProgress,tickerGain=item.tickerGain,
    background=item.background or model.background,backdropOpacity=item.backgroundOpacity or model.backgroundOpacity}
  end
  end
 end
 panel.paintingKey=nil
 -- Keep icons centered on their own endpoints and stagger crowded samples.
 for i,request in ipairs(iconRequests)do
  local icon=panel.icons[i]
  local width=request.ringWidth
  local size=request.size+2*width
  local y=request.tickerGain and request.y or placePreviewIcon(request.x,request.y,occupied,size)
  if not panel.previewBottom or y>=0 and y+size<=panel.previewBottom
     and request.x-size/2>=0 and request.x+size/2<=panel:GetWidth()then
   if not icon then
    icon=CreateFrame('Frame',nil,panel);panel.icons[i]=icon
    icon:SetFrameLevel(panel:GetFrameLevel()+6)
    icon.back=icon:CreateTexture(nil,'BACKGROUND');icon.back:SetAllPoints(icon)
    icon.back:SetTexture(R().ResourceIconBadge or [[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]])
    icon.back:SetVertexColor(.12,.15,.18,.95)
    icon.art=icon:CreateTexture(nil,'ARTWORK');icon.art:SetPoint('CENTER',icon,'CENTER')
   end
   local color=request.color
   local lanes=R().TimerLanes
   if request.tickerGain and lanes.PaintTickerFace then
    icon.back:Hide();icon.art:Hide();R().HideResourceIcon(icon)
    local c=request.ringColor
    lanes.PaintTickerFace(icon,request.size,request.tickerGain,1,c[1],c[2],c[3])
   elseif not color and R().PaintResourceIcon then
    if lanes.HideTickerFace then lanes.HideTickerFace(icon)end
    icon.back:Hide();icon.art:Hide()
    R().PaintResourceIcon(icon,request.path,request.size,width)
   else
    if lanes.HideTickerFace then lanes.HideTickerFace(icon)end
    if R().HideResourceIcon then R().HideResourceIcon(icon)end
    if icon.previewPath~=request.path or icon.previewSquare~=not not color then
     icon.art:SetTexture(color and WHITE or request.path);icon.art:SetTexCoord(0,1,0,1)
     icon.previewPath,icon.previewSquare=request.path,not not color
    end
    icon.art:Show()
    if color then
     icon.back:Hide();icon.art:SetSize(size,size);icon.art:SetVertexColor(unpack(color))
    else
     icon.back:Show();icon.art:SetSize(size*.66,size*.66);icon.art:SetVertexColor(1,1,1,1)
    end
   end
   if width>0 and lanes.PaintDurationRing then
    local c=request.ringColor
    lanes.PaintDurationRing(icon,request.size,width,request.ringProgress,c[1],c[2],c[3],request.background,request.backdropOpacity)
   elseif lanes.HideDurationRing then lanes.HideDurationRing(icon)end
   icon:SetSize(size,size);icon:ClearAllPoints();icon:SetPoint('TOP',panel,'TOPLEFT',request.x,-y);icon.previewItemKey=request.key
   icon:SetAlpha(1)
   icon:Show()
   local status=request.key=='health'
   previewTarget(panel,request.x,y+size/2,size,size,status and 'status'or 'lane',request.key,
    status and 'Resource status icons' or request.label)
  end
  if not request.tickerGain then rowTop=math.max(rowTop,math.ceil(y+size+8))end
 end
 finishPreview(panel)
 return rowTop
end
function E.RenderResourceConfigSample(view,mode)
 local resources=R();local lanes=resources and resources.TimerLanes
 if not(lanes and lanes.GetLayout)then return false end
 local sample=view.resourceLayoutSample
 if not sample then
  sample=CreateFrame('Frame',nil,view);sample:SetAllPoints(view);sample.panels={};view.resourceLayoutSample=sample
  for i=1,2 do
   local panel=CreateFrame('Frame',nil,sample);panel.art={};sample.panels[i]=panel
  end
 end
 local model=lanes.GetLayout(true)
 local width=(view:GetWidth()-16)/2;local height=view:GetHeight()-4
 if mode=='text'then
  model.previewBadgeSize=24
 elseif mode then
  local cfg=resources.GetSettings()
  local isolated
  for _,side in ipairs({'left','right'})do
   for _,item in ipairs(model[side].items)do
    if item.enabled~=false and item.previewVisible~=false and item.kind=='meter'and (mode=='healing'and item.key=='health'
       or mode=='shield'and (item.key=='shield'or item.key=='health'and item.mergeMode))then
     isolated=item;break
    end
   end
   if isolated then break end
  end
  if not isolated then sample:Hide();return false end
  if mode=='healing'then
   local opacity=math.max(0,math.min(100,tonumber(cfg.healPredictionOpacity)or 35))
   model.predictionOpacity=cfg.healPrediction==false and 0 or opacity/100
  elseif isolated.mergeMode then
   local shield=cfg.shield
   -- Keep a neutral interior so shell thickness is visible at every setting.
   isolated.color={.10,.12,.15}
   isolated.icons=nil;isolated.iconColors=nil
   isolated.statusText='635';isolated.showStatus=not shield.hideText
   isolated.previewTextColor=cfg.statusTextInherit~=false and isolated.shieldColor or shield.textColor
   isolated.previewTextSize=shield.textFontSize
   isolated.previewTextOutline=({none='',outline='OUTLINE',thick='THICKOUTLINE'})[shield.textOutline]
   model.showStatus=isolated.showStatus
  end
  local panel=sample.panels[1]
  panel:ClearAllPoints();panel:SetPoint('TOPLEFT',sample,'TOPLEFT',8,-2);panel:SetSize(width*2,height)
  panel.previewX,panel.previewTop,panel.previewBottom,panel.previewWidth=width,6,height-2,width*2-26
  draw(panel,{isolated},model);panel:Show();sample.panels[2]:Hide();sample:Show();return true
 end
 for i,side in ipairs({'left','right'})do
  local panel=sample.panels[i]
  panel:SetSize(width,height);panel:ClearAllPoints();panel:SetPoint('TOPLEFT',sample,'TOPLEFT',8+(i-1)*width,-2)
  panel.previewX,panel.previewTop,panel.previewBottom,panel.previewWidth=width/2,6,height-2,width-26
  draw(panel,model[side].items,model);panel:Show()
 end
 sample:Show();return true
end
local function preparePreview(group,lanes)
 for _,item in ipairs(group.items)do
  if item.kind=='lane'and item.enabled and lanes.GetItems then
   if item.previewRoute then item.previewVisible=true end
   local items=lanes.GetItems(item.key)
   local first=items and items[1]
   if not first then
    item.previewVisible=true;item.placeholder=true;item.statusText='–'
    item.color={.69,.71,.75}
   else
    local source=first.source
    if first.type=='timer' and (source==12 or source==13)then
     item.previewVisible=true
     item.tickerGain=source==12 and 20 or 45
     local timer=lanes.BuiltinTimers[source]
     item.icon,item.showIcon=first.icon or timer.icon,true
     item.iconRingWidth,item.iconRingProgress=lanes.CurrentWidth(source,lanes.GetSettings()),.62
     item.color=lanes.ItemColor(first)
    end
   end
  end
 end
end
local function sendBar(anchor,key,side,page)
 local L=R().TimerLanes;local destination=side=='left'and'right'or'left'
 local targets=L.AddTargets(destination);local choices={}
 local inactive=R().GetSettings().lanes[key..'Source']==1
 for _,target in ipairs(targets)do if inactive or(target.count or 0)<(target.max or 5)then choices[#choices+1]={value=target.key,label=target.label,glyph='segment'}end end
 local function move(kind)
  rememberPreviewMove(editor);status(L.SendLane(key,destination,kind));page.refresh()
 end
 if #choices==1 then move(choices[1].value)
 elseif #choices>1 then E.ResourceChoiceMenu(anchor,choices,nil,move)
 else status(false,'Turn off one of the active bars on the other side first.')end
end
local function addPreviewButton(panel,kind,action)
 local button=U.Button(panel,'+',43,action)
 button:SetHeight(24)
 local caption=button:GetFontString()
 caption:ClearAllPoints();caption:SetPoint('CENTER',button,'CENTER',8,0)
 local glyph=U.TypeGlyph(button,kind)
 glyph:SetPoint('CENTER',button,'CENTER',-9,0);glyph:EnableMouse(false)
 U.Tip(button,kind=='segment' and 'Add a health, power or shield segment.' or 'Add a timer, swing, combo point or buff bar.')
 return button
end
local function createPreviewTools(panel,editor)
 local toolbar=CreateFrame('Frame',nil,panel)
 toolbar:SetSize(TOOLS_WIDTH,ROW_HEIGHT)
 toolbar:SetFrameLevel(panel:GetFrameLevel()+13)
 toolbar:EnableMouse(true)
 if toolbar.SetHitRectInsets then toolbar:SetHitRectInsets(-6,-6,-8,-4)end
 local function keepOpen()editor:SetScript('OnUpdate',nil)end
 local function leaveToolbar()
  if editor.previewHoverTarget and editor.previewHoverTarget:GetParent()==panel then deferPreviewClear(editor)end
 end
 toolbar:SetScript('OnEnter',keepOpen)
 toolbar:SetScript('OnLeave',leaveToolbar)
 toolbar.actions={}
 local function add(action,label,icon,horizontal)
  local button=U.IconButton(toolbar,label,icon,nil,ACTION_WIDTH,ROW_HEIGHT)
  button.action,button.horizontal=action,horizontal
  local enter,leave=button:GetScript('OnEnter'),button:GetScript('OnLeave')
  button:SetScript('OnEnter',function(self)keepOpen();enter(self)end)
  button:SetScript('OnLeave',function(self)leave(self);leaveToolbar()end)
  button:SetScript('OnClick',function(self)
   local handler=toolbar.row[action]:GetScript('OnClick')
   if handler then handler(action=='transfer' and panel.moveMenuAnchor or self)end
  end)
  toolbar.actions[#toolbar.actions+1]=button
 end
 add('before','Move bar left','left',false)
 add('after','Move bar right','right',false)
 add('before','Move bar down','down',true)
 add('after','Move bar up','up',true)
 add('transfer','Move to the other side','transfer')
 add('remove','Remove from layout','remove')
 toolbar:Hide()
 return toolbar
end
function E.CreateResourceLayoutEditor(page)
 if not R()or not R().TimerLanes or not R().TimerLanes.GetLayout then return end
 local box=CreateFrame('Frame',nil,page);editor=box;box:SetSize(704,374);box.page=page;box.panels={}
 box.motion=CreateFrame('Frame',nil,box)
 box:SetScript('OnHide',function(self)clearPreviewHover(self);stopPreviewMotion(self)end)
 U.Text(box,'Layout',0,-2,12,250):SetHeight(18)
 U.Divider(box,'TOP',-19,0,.72)
 U.Text(box,'Click to edit. Hover to move or remove.',0,-23,9,700):SetHeight(15)
 for index,side in ipairs({'left','right'})do
  local panel=CreateFrame('Frame',nil,box);box.panels[side]=panel;panel:SetSize(344,280)
  panel:SetPoint('TOPLEFT',box,'TOPLEFT',(index-1)*360,-43);panel.art={};panel.rows={};panel.interactive=true
  panel:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1});panel:SetBackdropColor(.03,.04,.06,.7);panel:SetBackdropBorderColor(.22,.3,.36,1)
  panel.title=U.Text(panel,side=='left'and'Left side'or'Right side',8,-5,10,74);panel.title:SetHeight(16)
  panel.selection=U.Text(panel,'',86,-5,10,246);panel.selection:SetHeight(16)
  panel.selection:SetTextColor(.95,.83,.59);panel.selection:Hide()
  if panel.selection.SetWordWrap then panel.selection:SetWordWrap(false)end
  panel.previewWidth=238;panel.previewCenters={};panel.previewPositions={};panel.previewRows={}
  panel.moveMenuAnchor=CreateFrame('Frame',nil,panel);panel.moveMenuAnchor:SetSize(ACTION_WIDTH,ROW_HEIGHT)
  panel.moveTools=createPreviewTools(panel,box)
  local function addSegment(anchor)
   local options={};local cfg=R().GetSettings()
   for _,kind in ipairs({'health','mana','shield'})do if not(cfg[kind]and cfg[kind].enabled~=false)then options[#options+1]={value=kind,label=({health='Health',mana='Power',shield='Shield'})[kind],glyph='segment',color=({health={.2,1,.2},mana={.2,.5,1},shield={1,.8,.1}})[kind]}end end
   E.ResourceChoiceMenu(anchor,options,nil,function(kind)status(R().TimerLanes.SetSegmentEnabled(kind,true,side));page.refresh()end)
  end
  local function addBar(anchor)
   local L=R().TimerLanes
   local choices={}
   for _,target in ipairs(L.AddTargets(side))do
    if target.count<target.max then
     choices[#choices+1]={value=target.key,label=target.label,glyph=target.independent and'bar'or'segment'}
    end
   end
   local function chooseBar(kind)
    local types={{value=8,label='Custom spell bar',glyph='bar'}}
    for _,source in ipairs(L.BuiltinTimerOrder or {})do
     local timer=L.BuiltinTimers[source]
     local icon=timer.icon or (timer.id and GetSpellInfo and select(3,GetSpellInfo(timer.id)))
     types[#types+1]={value=source,label=timer.name,icon=icon,glyph=not icon and'bar'or nil}
    end
    E.ResourceChoiceMenu(anchor,types,nil,function(source)
     status(L.AddLane(side,kind,source));page.refresh()
    end)
   end
   if #choices==1 then chooseBar(choices[1].value)
   elseif #choices>1 then E.ResourceChoiceMenu(anchor,choices,nil,chooseBar)end
  end
  panel.addControls={}
  for _,edge in ipairs({'LEFT','RIGHT'})do
   panel.addControls[edge]={segment=addPreviewButton(panel,'segment',addSegment),bar=addPreviewButton(panel,'bar',addBar)}
  end


 end
 box.Refresh=function()
  clearPreviewHover(box);stopPreviewMotion(box)
  local previewBefore=box.previewBeforeMove
  box.previewBeforeMove=nil
  for _,panel in pairs(box.panels)do
   wipe(panel.previewCenters);wipe(panel.previewPositions);wipe(panel.previewRows)
  end
  local L=R().TimerLanes;local model=L.GetLayout(true);local cfg=R().GetSettings()
  preparePreview(model.left,L);preparePreview(model.right,L)
  local maxRows=math.max(#model.left.items,#model.right.items)
  local rowTop=math.max(draw(box.panels.left,model.left.items,model),draw(box.panels.right,model.right.items,model))
  local panelHeight=math.max(280,rowTop+TOOLS_SPACE+maxRows*ROW_HEIGHT+8)
  local stacked=E.ConfigStacked and E.ConfigStacked()
  box.baseHeight=stacked and(53+2*panelHeight)or(45+panelHeight)
  local docked=details and details.dock==box and details:IsShown()
  if docked then
   E.RefreshResourceDetails()
   details:ClearAllPoints();details:SetPoint('TOPLEFT',box,'TOPLEFT',0,-box.baseHeight-8)
  end
  box:SetHeight(box.baseHeight+(docked and details:GetHeight()+8 or 0))
  for index,side in ipairs({'left','right'})do
   local panel=box.panels[side];local items=model[side].items
   panel:ClearAllPoints();panel:SetPoint('TOPLEFT',box,'TOPLEFT',stacked and 0 or (index-1)*360,-43-(stacked and (index-1)*(panelHeight+8)or 0))
   panel:SetHeight(panelHeight)
   panel.toolsTop,panel.horizontal=rowTop,model.horizontal==true

   panel.title:SetText(model.horizontal and(side=='left'and'Top side'or'Bottom side')or(side=='left'and'Left side'or'Right side'))
   local targets=L.AddTargets and L.AddTargets(side,model)or{};local room=not L.AddTargets
   for _,target in ipairs(targets)do if(target.count or 0)<(target.max or 5)then room=true end end
   local absent=false;for _,kind in ipairs({'health','mana','shield'})do if cfg[kind]and cfg[kind].enabled==false then absent=true end end
   for edge,controls in pairs(panel.addControls)do
    local x=edge=='LEFT'and 7 or -7
    controls.segment:ClearAllPoints();controls.segment:SetPoint(edge,panel,'TOP'..edge,x,-ADD_CONTROLS_Y+14)
    controls.bar:ClearAllPoints();controls.bar:SetPoint(edge,panel,'TOP'..edge,x,-ADD_CONTROLS_Y-14)
    if absent then controls.segment:Enable()else controls.segment:Disable()end
    if room then controls.bar:Enable()else controls.bar:Disable()end
   end
   for i,item in ipairs(items)do
    local row=panel.rows[i]
    if not row then
     row=CreateFrame('Frame',nil,panel);panel.rows[i]=row;row:SetSize(ROW_WIDTH,ROW_HEIGHT)
     row.check=U.Check(row);row.check:SetPoint('TOPLEFT',row,'TOPLEFT',0,-2)
     row.glyph=U.TypeGlyph(row,'bar');row.glyph:SetPoint('TOPLEFT',row,'TOPLEFT',22,-2);row.glyph:EnableMouse(true)
     row.select=CreateFrame('Button',nil,row);row.select:SetPoint('TOPLEFT',row,'TOPLEFT',41,0);row.select:SetSize(165,ROW_HEIGHT)
     row.label=U.Text(row.select,'',2,-3,9,158);row.label:SetHeight(15)
     row.select:SetScript('OnClick',function()
      local item=row.item
      E.OpenResourceDetails(item.kind,item.key,true)
     end)
     local selected=row.select:CreateTexture(nil,'BACKGROUND');selected:SetAllPoints(row.select)
     selected:SetTexture(WHITE);selected:SetVertexColor(.18,.31,.44,.72);selected:Hide();row.selected=selected
     row.before=U.IconButton(row,'Move this bar left','left',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.after=U.IconButton(row,'Move this bar right','right',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.transfer=U.IconButton(row,'Move to the other side','transfer',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.remove=U.IconButton(row,'Remove from layout','remove',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.before:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[1],0)
     row.after:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[2],0)
     row.transfer:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[3],0)
     row.remove:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[5],0)
     U.Tip(row.before,'Move this bar left across another bar or its resource segment.');U.Tip(row.after,'Move this bar right across another bar or its resource segment.')
    end
    row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',6,-rowTop-TOOLS_SPACE-(i-1)*ROW_HEIGHT);row.item=item
    local inPreview=item.previewVisible~=false and not item.controlOnly
    row.previewX=panel.previewCenters[item.key]
    if inPreview then panel.previewRows[item.key]=row end
    row.before.actionAvailable=item.kind~='meter'
    row.after.actionAvailable=row.before.actionAvailable
    row.transfer.actionAvailable=true;row.remove.actionAvailable=true
    row.label:SetText(item.label..(item.previewRoute and' · '..item.previewRoute or''));row.check:SetChecked(not not item.enabled)
    local meter=item.kind=='meter';local col=item.enabled and item.color or{.28,.32,.37}
    row.glyph:SetKind(meter and'segment'or'bar',col)
    row.select:SetWidth(meter and 211 or 165)
    row.label:SetWidth(meter and 204 or 158)
    local id=item.kind..':'..item.key
    if docked and details.context==id then row.selected:Show()else row.selected:Hide()end
    U.Tip(row.select,'Edit '..item.label..'.'..(item.previewRoute and
     ('\nLive placement: %s. Change this under Cast & Swing.'):format(item.previewRoute)or''))
    row.transfer:SetScript('OnClick',function(self)
     if meter then rememberPreviewMove(box);status(R().SwapSides());page.refresh()
     else sendBar(self,item.key,side,page)end
    end)
    U.Tip(row.transfer,meter and'Swap health and power sides. The attached shield follows its resource.'or'Move this bar to an anchor on the other side without swapping or replacing another bar.')
    U.Tip(row.glyph,meter and'Resource segment: shows health, power or shield as pills.'or'Independent bar: shows a timer, swing, combo points or prioritized effects.')
    U.Tip(row.check,meter and E.ConfigTooltip('resources',{key=item.key..'.enabled',label=item.label})or'Enables this bar using its saved priority list. Uncheck to hide it without deleting the list.')
    row.check:SetScript('OnClick',function(self)
     local enabled=not not self:GetChecked()
     local function toggle()
      if meter then status(L.SetSegmentEnabled(item.key,enabled))else status(L.SetLaneEnabled(item.key,enabled))end
      page.refresh()
     end
     if enabled then toggle()else fadePreviewItem(box,panel,item,toggle)end
    end)
    row.remove:SetScript('OnClick',function()
     fadePreviewItem(box,panel,item,function()
      if meter then status(L.RemoveSegment(item.key))else status(L.RemoveLane(item.key))end
      if details and details.context==(meter and'meter:'or'lane:')..item.key then details:Hide()end
      page.refresh()
     end)
    end)
    U.Tip(row.remove,meter and'Remove this segment from the layout. Add segment restores its saved appearance.'or'Delete this bar and its priority list. Add bar creates a fresh bar.')
    if not meter then
     local before,after=false,false
     for n=1,i-1 do if not items[n].controlOnly then before=true end end
     for n=i+1,#items do if not items[n].controlOnly then after=true end end
     if before then row.before:Enable();row.before:SetScript('OnClick',function()rememberPreviewMove(box);status(L.MoveLane(item.key,-1));page.refresh()end)else row.before:Disable()end
     if after then row.after:Enable();row.after:SetScript('OnClick',function()rememberPreviewMove(box);status(L.MoveLane(item.key,1));page.refresh()end)else row.after:Disable()end
    end
    for _,control in ipairs({row.before,row.after,row.transfer,row.remove})do
     if not inPreview and control.actionAvailable then control:Show()else control:Hide()end
    end
    row:Show()
   end
   for i=#items+1,#panel.rows do panel.rows[i]:Hide()end
  end
  if previewBefore then movePreview(box,previewBefore)end
 end
 box.Refresh();return box
end

function E.RefreshResourceEditor()
 if visible(editor)then editor.Refresh()end
 E.RefreshResourceDetails()
end
end)()
end

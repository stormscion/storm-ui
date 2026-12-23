-- Exercise the actual layout editor, generated Resources and shared cast module.
local function read(path)
 local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local fixture=read('test-cpa-shield.lua')
fixture=fixture:sub(assert(fixture:find('local body=[=[',1,true))+#'local body=[=[')
fixture=fixture:sub(1,assert(fixture:find('local S=R.Shield;S.Apply()',1,true))-1)
local prefix=read('test-cpa-resource.lua')
prefix=prefix:sub(1,assert(prefix:find('dofile(modulePath)',1,true))-1)
EDITOR_ENGINE=arg[3];arg[3]='--owned'
local tests=[=[
assert(loadfile(EDITOR_ENGINE))()
local E,L=EpochModsStormscion,R.TimerLanes
R.Shield.Apply()
local c=L.GetSettings()
for _,k in ipairs(L.keys)do c[k..'Source']=1;c[k..'Deleted']=true end
c.enabled=true;c.priorityBuffsV1=true
for _,kind in ipairs({'health','mana','shield'})do settings[kind].enabled=false;settings[kind].previewRemoved=true end
R.ApplySettings()
UnitClass=function()return 'Druid','DRUID'end
local U={Tip=noop,Divider=noop,Font=E.CPA.Font}
E.ResourceConfigUI=U
E.RefreshConfigFooterAfterEdit=noop;E.ConfigTooltip=noop
E.CPA.SetPanelAppearance=noop
frame.SetBackdrop=noop;frame.SetBackdropBorderColor=noop;frame.SetChecked=noop;frame.SetKind=noop
frame.Enable=function(b)b.disabled=nil end;frame.Disable=function(b)b.disabled=true end
function frame:GetFontString()return self.caption end
function U.Text(p,label,x,y,size,w)
 local fs=p:CreateFontString();fs:SetWidth(w);U.Font(fs,size);fs:SetText(label);return fs
end
function U.Button(p,label,w,click)
 local b=CreateFrame('Button',nil,p);b.caption=U.Text(b,label,0,0,10,w);b:SetWidth(w)
 b:SetScript('OnClick',click);b:SetScript('OnEnter',noop);b:SetScript('OnLeave',noop);return b
end
U.Check=function(p)return CreateFrame('Button',nil,p)end
U.TypeGlyph=U.Check
U.IconButton=function(p,label,_,click,w)return U.Button(p,label,w,click)end
local menu,choose
E.ResourceChoiceMenu=function(_,options,_,fn)
 menu={};choose=fn;for _,o in ipairs(options)do menu[o.value]=o end
end
local function click(b)assert(not b.disabled);assert(b:GetScript('OnClick'))(b)end
local function selectValue(value)
 assert(menu[value]and not menu[value].disabled,'missing choice '..value);choose(value)
end
wipe=wipe or function(t)for k in pairs(t)do t[k]=nil end end
dofile('epoch-mods-resource-editor.lua')
local openDetails=E.OpenResourceDetails
local page=CreateFrame('Frame',nil,UIParent)
local editor=E.CreateResourceLayoutEditor(page);page.refresh=editor.Refresh
local left,right=editor.panels.left,editor.panels.right
local add=left.addControls.LEFT
assert(add.points[5]==right.addControls.RIGHT.points[5]and left.empty:IsShown())
click(add);selectValue('bottom')
assert(menu[12]and menu[13]and not menu[4]and not menu[5])
selectValue('more');assert(menu[4]and menu[5]and not menu[9]);selectValue(12)
local key=c.readouts[1].key
assert(L.IsReadout(key)and left.bottomPool[1]:IsShown()and left.rows[1].item.key==key)
local opened
E.OpenResourceDetails=function(kind,k)opened=kind..':'..k end
click(left.bottomPool[1]);assert(opened=='readout:'..key)
click(add);selectValue('segment');selectValue('health')
assert(settings.health.enabled and not left.empty:IsShown())
click(add);selectValue('bar');assert(menu[9]and menu[11]and not menu[4]);selectValue(9)
assert(#L.GetLayout(true).left.items==2)
local swing=R.HorizontalTimers.ResourceOwner(9)
click(add);selectValue('bar');selectValue(9)
assert(swing and opened=='lane:'..swing and #L.GetLayout(true).left.items==2,'duplicate timer opens its saved bar')
local row=left.rows[3];assert(row.item.key==key)
click(row.transfer);assert(right.bottomPool[1]:IsShown()and not left.bottomPool[1]:IsShown())
click(right.rows[1].remove);assert(not right.bottomPool[1]:IsShown())
click(add);selectValue('bottom');selectValue(8)
assert(opened=='readout:'..c.readouts[1].key)
local H=R.HorizontalTimers
local schema=E.CPA.schemas.resources
local shared=false
for _,section in ipairs(schema.sections)do if section==H.appearance then shared=true end end
assert(shared and H.appearance==E.CPA.schemas.horizontalBars.sections[3])
for _,scale in ipairs({.75,1,1.25})do
 settings.parallelScale=scale
 for _,horizontal in ipairs({true,false})do
  settings.parallelHorizontal=horizontal;R.ApplySettings();editor.Refresh()
  local sample=CreateFrame('Frame',nil,UIParent);sample:SetSize(400,140)
  assert(E.RenderResourceConfigSample(sample))
  assert(sample.resourceLayoutSample.panels[1].bottomPool[1]:IsShown())
  assert(left.bottomPool[1]:IsShown()and left:GetHeight()==right:GetHeight())
  local m=R.meters.health
  local fs=m.root:CreateFontString()
  H.config.timerPrecision=3;H.config.resourceStyleOverride=false;H.config.timerFontSize=13
  R.PlaceTimerReadout(fs,m,m.root,3.52,5.46,2.4,true)
  assert(fs.text=='2.4'and fs.fontSize==13)
  for _,i in ipairs({4,5})do local px=fs.points[i]*m.root:GetEffectiveScale();near(px,math.floor(px+.5))end
 end
end
do
 local descriptor
 for _,section in ipairs(schema.sections)do
  for _,field in ipairs(section.fields)do if field.key=='statusTextAuraTint'then descriptor=field;assert(section.id=='text')end end
 end
 assert(descriptor and descriptor.type=='toggle'and descriptor.default==false)
 local sample=CreateFrame('Frame',nil,UIParent);sample:SetSize(400,140)
 assert(E.RenderResourceConfigSample(sample,'text'))
 local function meterLabel(panels)
  for _,panel in pairs(panels)do
   for _,label in ipairs(panel.readouts or{})do if label:IsShown()and label.previewItemKey=='health'then return label,panel end end
  end
 end
 local label,panel=assert(meterLabel(editor.panels))
 local sampleLabel=assert(meterLabel(sample.resourceLayoutSample.panels))
 local function meterArt()
  for _,layer in pairs(panel.previewLayers)do
   for i=1,layer.used do local art=layer.textures[i];if art.previewTintKind=='health'then return art end end
  end
 end
 local render=editor.Refresh
 local function rejectLayoutRefresh()error('A tint must never refresh the editor layout')end
 editor.Refresh=rejectLayoutRefresh

 local originalAura=UnitAura
 local id=80952
 local active=true
 UnitAura=function(unit,index,filter)
  if index==1 and filter=='HELPFUL'and active then return tostring(id),nil,'icon',1,nil,7,now+7,'player',nil,nil,id end
  return originalAura(unit,index,filter)
 end
 local refresh=E.RefreshResourceTintPreviews
 local repaints=0
 E.RefreshResourceTintPreviews=function()repaints=repaints+1;return refresh()end
 setTint('editorTint',1,id,1,{.8,.17,.46})
 E.ConditionalColors.ApplySettings();advance(.24)
 assert(repaints==0,'off state performs no preview tint work')
 editor.Refresh=render
 R.Set('statusTextAuraTint',true)
 label,panel=assert(meterLabel(editor.panels))
 local art=assert(meterArt())
 local hits,positions=panel.hits,panel.previewPositions
 local points,text=label.points,label.text
 editor.Refresh=rejectLayoutRefresh
 editor.previewHoverKey='health'
 near(label.color[2],.17,'floating layout sample uses active tint')
 near(sampleLabel.color[2],.17,'main readout sample uses active tint')
 near(art.color[2],.17,'the existing bar artwork is recolored alongside its readout')
 assert(meterArt()==art and meterLabel(editor.panels)==label)
 local previous=repaints
 active=false;R.HandleEvent('UNIT_AURA','player');advance(.11)
 assert(repaints==previous,'transition ticks leave the active editor preview alone')
 advance(.13)
 assert(repaints==previous+1,'settled tint changes repaint the preview once')
 near(label.color[2],settings.health.color[2],'expired tint restores the existing label')
 near(sampleLabel.color[2],settings.health.color[2],'expired tint restores the main sample label')
 near(art.color[2],settings.health.color[2],'expired tint restores the existing preview art')
 assert(editor.previewHoverKey=='health'and label.points==points and label.text==text)
 assert(panel.hits==hits and panel.previewPositions==positions and meterArt()==art and meterLabel(editor.panels)==label)
 editor.Refresh=render;UnitAura=originalAura;E.RefreshResourceTintPreviews=refresh
 R.Set('statusTextAuraTint',false)

 EpochModsStormscionDB={}
 E.CPA.ConfigureArrangementPanel=function(w)w.close=CreateFrame('Button',nil,w)end
 E.CPA.ShowArrangementPanel=function(w)w:Show()end
 E.CPA.Copy=function(t)
  if type(t)~='table'then return t end
  local out={};for k,v in pairs(t)do out[k]=E.CPA.Copy(v)end;return out
 end
 E.CPA.RequestApply=function()R.ApplySettings()end
 E.GetConfigScale=function()return 1 end
 E.UIControls={Scrollbar=noop}
 for _,method in ipairs({'EnableMouseWheel','SetScrollChild','SetVerticalScroll','SetHorizontalScroll','SetValueStep','SetMinMaxValues','SetValue'})do frame[method]=noop end
 U.Get=function(_,key)return R.Get(key)end
 U.PlaceSectionResets=function(_,_,_,y)return y end
 U.LayoutControlRows=noop
 function U.Field(parent,_,field)
  parent.controls[#parent.controls+1]={field=field,refresh=noop}
 end
 for _,kind in ipairs({'health','mana','shield'})do
  local inspector=openDetails('status',kind,true)
  local found
  for _,row in ipairs(inspector.current.controls)do if row.field.key=='statusTextAuraTint'then found=row.field end end
  assert(found and found.default==false,'floating status editor exposes the shared opt-in')
  R.Set('statusTextAuraTint',true)
  inspector:Hide();inspector.scripts.OnHide()
  assert(R.Get('statusTextAuraTint')==false,'cancel restores the previous setting')
 end
end
print('PASS: Resources Add menu, class filters, standalone readouts, transfer, custom list, scale, orientation and timer style')
print('PASS: readout tint controls, pooled preview repaint, hover preservation and floating cancel')
do
 c=L.GetSettings()
 while c.readouts[1]do assert(L.ChangeReadout(c.readouts[1].key,'remove'))end
 E.PlayerTimers={SetResourceTickers=noop,GetEnergyTicker=function()return .4,1,1,20,1 end,
  GetManaTicker=function()return .6,1,1,45,1 end}
 c.timerDisplayMode='all'
 R.Set('parallelSwapped',false,true);R.Set('parallelScale',1,true)
 R.Set('health.textEnabled',false,true);R.Set('mana.textEnabled',false,true)
 R.Set('health.enabled',true)
 local ok,lane=L.AddLane('left','health',3);assert(ok,lane)
 local ok,energy=L.AddReadout('left',12);assert(ok,energy)
 local ok,mana=L.AddReadout('left',13);assert(ok,mana)
 assert(L.SetReadoutAnchor(energy,lane))
 local sample=CreateFrame('Frame',nil,UIParent);sample:SetSize(400,140)
 local function button(panel,key)
  for _,b in ipairs(panel.bottomPool or{})do if b.key==key and b:IsShown()then return b end end
  error('Missing preview ticker '..key)
 end
 local function capture(panel,key,value)
  local b=button(panel,key)
  local x,y,size=b.points[4],-b.points[5],b:GetWidth()
  assert(y+size/2<=panel:GetHeight(),'ticker stays inside the preview')
  return {x=x,y=y,size=size,scale=size/value,edge=panel.previewReadoutEdge}
 end
 local function samplePanels()
  assert(E.RenderResourceConfigSample(sample))
  return left,sample.resourceLayoutSample.panels[1]
 end
 for _,horizontal in ipairs({false,true})do
  assert(R.Set('parallelHorizontal',horizontal))
  for _,key in ipairs({energy,mana})do
   assert(R.Set('lanes.'..key..'Size',22,true));assert(R.Set('lanes.'..key..'Gap',4))
  end
  local e,m=L.readoutSlots[energy],L.readoutSlots[mana]
  local ec,mc=e.cell,m.cell
  assert(ec:IsShown()and mc:IsShown(),'both actual power phases render without preview mode')
  assert(ec.points[2]==R.meters.health.root and mc.points[2]==R.meters.health.root)
  near(ec:GetWidth(),22);near(mc:GetWidth(),22)
  local interactive,compact=samplePanels()
  if not horizontal then
   L.EnsureEditorSection(energy)
   local path='lanes.'..energy
   local style
   for _,section in ipairs(schema.sections)do
    for _,field in ipairs(section.fields)do if field.key==path..'TickerStyle'then style=field end end
   end
   assert(style and style.visible()and style.default==1 and R.Get(style.key)==1,'energy ticker starts in fill mode')
   local function verifyStyle(filled)
    editor.Refresh()
    local large,small=samplePanels()
    for _,cell in ipairs({ec,button(large,energy),button(small,energy)})do
     assert((not not cell.tickerFace.fill:IsShown())==filled,'live and editor share the rising circle')
     if not filled then assert(cell.durationRing and cell.durationRing.fill.phase>0,'outer ring follows the energy tick')end
    end
   end
   verifyStyle(true)
   assert(R.Set(style.key,2)and R.Get(style.key)==2)
   verifyStyle(false)
   assert(R.Set(path..'IconRing',false)and not style.visible(),'hide the style when progress is off')
   assert(R.Set(path..'IconRing',true)and style.visible())
   assert(R.Set(style.key,1))
   verifyStyle(true)
   assert(compact.previewCenters[lane],'compact preview has the same lane anchor model')
   assert(math.abs(button(compact,energy).points[4]-compact.previewCenters[lane])<=1,'compact ticker follows its lane')
  end
  local oldLiveX,oldLiveY=ec.points[4],ec.points[5]
  local oldEdit,oldSample=capture(interactive,energy,22),capture(compact,energy,22)
  assert(R.Set('lanes.'..energy..'Gap',20))
  near(ec.points[4],oldLiveX,'vertical gap preserves the live horizontal position')
  near(oldLiveY-ec.points[5],16,'vertical gap moves the live ticker away from its stack')
  interactive,compact=samplePanels()
  for i,panel in ipairs({interactive,compact})do
   local old=i==1 and oldEdit or oldSample
   local new=capture(panel,energy,22)
   near(new.x,old.x,'vertical gap preserves preview x')
   near(new.y-old.y,16*new.scale,'interactive and compact previews render the same vertical gap')
   near(new.y-new.size/2-new.edge,20*new.scale,'visible clearance starts at the bottom of the preview stack')
  end
  assert(R.Set('lanes.'..energy..'Size',44,true));assert(R.Set('lanes.'..mana..'Size',38))
  near(ec:GetWidth(),44,'size grows the attached live ticker')
  near(mc:GetWidth(),38,'size grows the standalone live ticker')
  assert(math.abs(ec.points[4]-mc.points[4])>=(44+38)/2,'live neighbors clear both outer footprints')
  interactive,compact=samplePanels()
  assert(capture(interactive,energy,44).size>oldEdit.size,'interactive size visibly grows')
  assert(capture(compact,energy,44).size>oldSample.size,'compact size visibly grows')
  for _,panel in ipairs({interactive,compact})do
   local a,b=capture(panel,energy,44),capture(panel,mana,38)
   assert(math.abs(a.x-b.x)>=(a.size+b.size)/2,'mixed sizes do not overlap in the preview')
  end
  local previous=mc.points[5]
  assert(R.Set('lanes.'..mana..'Gap',18))
  near(previous-mc.points[5],14,'standalone live ticker also responds to vertical spacing')
  assert(R.Preview(true));near(ec:GetWidth(),44);near(mc:GetWidth(),38);R.Preview(false)
  assert(L.readoutSlots[energy].cell==ec and L.readoutSlots[mana].cell==mc,'geometry edits reuse both cells')
 end
 assert(R.Set('parallelHorizontal',false,true));assert(R.Set('parallelScale',.55,true))
 assert(R.Set('lanes.'..energy..'Size',23,true));assert(R.Set('lanes.'..energy..'Gap',0))
 local energyCell=L.readoutSlots[energy].cell
 local _,endY=L.Point(R.meters.health,0,0)
 assert(energyCell.points[5]+energyCell:GetHeight()/2<=endY+1e-5,'fractional pixel rounding keeps a zero gap clear of the HUD')
 for _,key in ipairs({energy,mana})do
  assert(R.Set('lanes.'..key..'Size',48,true));assert(R.Set('lanes.'..key..'Gap',24))
 end
 sample:SetSize(260,96)
 assert(E.RenderResourceConfigSample(sample))
 local panel=sample.resourceLayoutSample.panels[1]
 local a,b=capture(panel,energy,48),capture(panel,mana,48)
 assert(math.abs(a.x-b.x)>=(a.size+b.size)/2,'large readouts still fit without overlap in a small preview')
 for _,row in ipairs({a,b})do assert(row.x-row.size/2>=0 and row.x+row.size/2<=panel:GetWidth())end
 local inspector=openDetails('readout',energy,true)
 local fields={}
 for _,row in ipairs(inspector.current.controls)do if row.field.key then fields[row.field.key]=row.field end end
 for _,suffix in ipairs({'Size','Gap'})do
  local path='lanes.'..energy..suffix
  assert(fields[path]and fields[path].applyMode=='live','floating and main editor descriptors share the live setting')
 end
 inspector:Hide();inspector.scripts.OnHide()
end
print('PASS: bottom ticker size, vertical gap, attachment alignment and collision clearance in live and both previews')
do
 local lane='anchorFree'
 local path='lanes.comboSpacing'
 local stylePath='lanes.comboStyle'
 L.GetSettings()[lane..'Deleted']=nil
 assert(R.Set('lanes.'..lane..'Source',11,true))
 assert(R.Set('lanes.comboNative',false,true))
 assert(R.Set('lanes.comboCompact',false,true))
 assert(R.Set('lanes.comboSize',14,true))
 assert(R.Set('parallelSpacing',9,true))
 assert(R.Set('parallelCurvature',1.5,true))
 assert(R.Set('segmentCount',21,true))
 local descriptor,styleField
 for _,section in ipairs(schema.sections)do
  for _,field in ipairs(section.fields)do
   if field.key==path then descriptor=field;assert(section.id=='combo'and not section.editorOnly and section.visible())end
   if field.key==stylePath then styleField=field end
  end
 end
 assert(descriptor and descriptor.default==0 and descriptor.min==0 and descriptor.max==20 and descriptor.applyMode=='live')
 assert(styleField and styleField.default==1 and styleField.type=='select' and styleField.options[3]=='Number in a circle')
 for _,horizontal in ipairs({false,true})do
  assert(R.Set('parallelHorizontal',horizontal,true))
  assert(R.Set(path,20))
  editor.Refresh()
  local model=L.GetLayout(true)
  local panel,combo
  for _,side in ipairs({'left','right'})do
   for _,item in ipairs(model[side].items)do
    if item.key==lane then combo,panel=item,editor.panels[side]end
   end
  end
  assert(combo and combo.combo and combo.comboSpacing==20,'preview model carries the updated combo spacing')
  local circles={}
  for _,layer in pairs(panel.previewLayers)do
   for i=1,layer.used do
    local dot=layer.textures[i]
    if dot.previewItemKey==lane and dot.points[1]=='CENTER'and (dot.texture or ''):find('Circle.tga',1,true)then
     circles[#circles+1]=dot
    end
   end
  end
  assert(#circles==5,'preview draws all five circle outlines')
  local axis=horizontal and 4 or 5
  table.sort(circles,function(a,b)return a.points[axis]<b.points[axis]end)
  local scale=circles[3]:GetWidth()/14
  local origin=circles[3].points[axis]
  for i,dot in ipairs(circles)do
   local along=(dot.points[axis]-origin)/scale
   local fraction=.5+along/model.span
   local bend=math.sin(math.pi*math.max(0,math.min(1,fraction)))
   if fraction<0 then bend=fraction*math.pi elseif fraction>1 then bend=(1-fraction)*math.pi end
   local orthogonal=horizontal and 5 or 4
   near(dot.points[orthogonal]-circles[3].points[orthogonal],(bend-1)*combo.curve*16*scale,
    'preview points follow the curve at their own positions')
   near(along,(i-3)*(combo.comboSpan/4-.7*14/2+20),'preview shows the same additional pitch as live')
  end
  for _,dot in ipairs({circles[1],circles[5]})do
   local radius=dot:GetWidth()/2
   local x,y=dot.points[4],-dot.points[5]
   assert(x-radius>=0 and x+radius<=panel:GetWidth()and y-radius>=(panel.previewTop or 22)
    and y+radius<=(panel.previewBottom or 182),'expanded row stays inside the floating preview')
  end
  assert(R.Set(stylePath,3))
  editor.Refresh()
  local number=assert(panel.comboNumbers[lane])
  assert(number:IsShown()and number.readoutText:IsShown()and number.readoutText.text=='3')
  assert(number.readoutText.points[1]=='CENTER'and number.readoutText.points[2]==number)
  assert(number.ready.texture:find('Circle.tga',1,true)and not descriptor.visible())
  if horizontal then
   near(number.points[4],panel.previewCenters[lane],'horizontal preview centers the count along the meter')
   near(number.points[5],-panel.previewMidY+panel.previewPositions[lane]-panel.previewCenters[lane]+combo.curve*16*panel.previewScale)
  else
   near(number.points[4],panel.previewCenters[lane]+combo.curve*16*panel.previewScale)
   near(number.points[5],-panel.previewMidY,'vertical preview centers the count along the meter')
  end
  for _,layer in pairs(panel.previewLayers)do
   for i=1,layer.used do
    local art=layer.textures[i]
    assert(art.previewItemKey~=lane or not (art.texture or ''):find('Circle.tga',1,true),
     'number mode leaves no dot textures on the combo lane')
   end
  end
  local sample=CreateFrame('Frame',nil,UIParent);sample:SetSize(400,140)
  assert(E.RenderResourceConfigSample(sample))
  local sampleCount=0
  for _,samplePanel in ipairs(sample.resourceLayoutSample.panels)do
   local cell=samplePanel.comboNumbers and samplePanel.comboNumbers[lane]
   if cell and cell:IsShown()then
    assert(cell.readoutText.text=='3')
    sampleCount=sampleCount+1
   end
  end
  assert(sampleCount==1,'settings summary previews a single numbered circle')
  assert(R.Set(stylePath,2))
  editor.Refresh()
  assert(not number:IsShown()and descriptor.visible(),'switching back restores dots and hides the preview numeral')
 end
 local inspector=openDetails('lane',lane,true)
 local floatingField,floatingStyle,colors
 for _,row in ipairs(inspector.current.controls)do
  if row.field.key==path then floatingField=row.field end
  if row.field.key==stylePath then floatingStyle=row.field end
  if row.field.key=='lanes.comboColor'then colors=row.field end
 end
 assert(floatingField and floatingField.visible()and floatingField.default==descriptor.default and floatingField.applyMode=='live')
 assert(floatingStyle and floatingStyle.visible()and floatingStyle.menu)
 assert(R.Set(stylePath,3))
 assert(floatingStyle.visible()and not floatingField.visible()and colors.visible())
 assert(R.Set(stylePath,1))
 assert(floatingField.visible()and not colors.visible())
 inspector:Hide();inspector.scripts.OnHide()
end
print('PASS: combo spacing and style controls, single-circle previews in both orientations, and legacy dots')
]=]
assert(loadstring(prefix..fixture..tests,'Resources editor'))()

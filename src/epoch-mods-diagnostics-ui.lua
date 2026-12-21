-- Lazy native UI and isolated resource simulator; never alters live unit APIs.
do
local E=EpochModsStormscion;local D,W=E.Diagnostics,E.ConfigWidgets
if not D or not W then return end
local window
local function output(ok,message)if not ok and message then E.Print(message)end end
local function build()
 local f=CreateFrame('Frame','StormUIDiagnostics',UIParent);window=f;D.window=f
 f:SetSize(580,610);f:SetScale(E.GetConfigScale());f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
 f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',function(self)self:StartMoving()end);f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 E.CPA.SetPanelAppearance(f,'window')
 W.text(f,'Storm UI - Diagnostics',14,-14,15,530)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-3,-3);close:SetScript('OnClick',function()f:Hide()end)
 f.note=W.text(f,'Tools are off by default. Closing this window stops all tools.',14,-42,10,550)
 f.checks={}
 for i,item in ipairs({{'resources','Resources preview'},{'nameplates','Nameplate preview'},{'auras','Player aura preview'},{'healing','Healing preview'},{'playerframe','Unit Frames preview'}})do
  local kind,label=item[1],item[2];local x=14+(i-1)%3*190;local y=-66-math.floor((i-1)/3)*29
  local b=W.checkbox(f,label,y,false,function(value)output(D.Preview(kind,value))end,true)
  b:ClearAllPoints();b:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);b.label:ClearAllPoints();b.label:SetPoint('TOPLEFT',f,'TOPLEFT',x+24,y-5);b.label:SetWidth(155);f.checks[kind]=b
 end
 f.sampling=W.checkbox(f,'Sample FPS, memory and CPU every 5 seconds for 3 minutes',-128,false,function(value)if value then D.StartSampling()else D.StopSampling()end end,true);f.sampling.label:SetWidth(520)
 local sample=W.button(f,'Mark sample',nil,function()output(D.Sample('mark'))end);sample:SetPoint('TOPLEFT',f,'TOPLEFT',14,-162)
 local stop=W.button(f,'Stop all',nil,D.StopAll);stop:SetPoint('LEFT',sample,'RIGHT',8,0)
 local clear=W.button(f,'Clear report',nil,D.ClearReport);clear:SetPoint('LEFT',stop,'RIGHT',8,0)
 local scroll=CreateFrame('ScrollFrame',nil,f);f.reportScroll=scroll;scroll:SetSize(536,108);scroll:SetPoint('TOPLEFT',f,'TOPLEFT',18,-198)
 local report=W.editBox(scroll,536,108);f.report=report;report:SetMultiLine(true);scroll:SetScrollChild(report)
 report:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 scroll:EnableMouseWheel(true);scroll:SetScript('OnMouseWheel',function(_,delta)f.reportOffset=math.max(0,math.min(math.max(0,report:GetHeight()-108),(f.reportOffset or 0)-delta*26));scroll:SetVerticalScroll(f.reportOffset)end)
 W.text(f,'FPS is client-wide. CPU needs profiling. Use /sui sample with this window closed.',14,-311,10,550)
 W.text(f,'Isolated resource simulator',14,-337,12,550)
 f.animate=W.checkbox(f,'Animate simulated resources',-360,false,D.SetSimulation,true);f.animate.label:SetWidth(260)
 local kinds={'mana','energy','rage'};local labels={'Caster / mana','Cat / energy','Bear / rage'};local colors={{.2,.55,1},{1,.8,.1},{1,.15,.15}}
 D.simValue=D.simValue or{.62,.55,.3};D.form=D.form or 1
 local form=W.button(f,labels[D.form],170,function(self)D.form=D.form%3+1;self:SetText(labels[D.form]);f.slider:SetValue(D.simValue[D.form]*100);D.DrawSimulation()end)
 form:SetPoint('TOPLEFT',f,'TOPLEFT',14,-394)
 f.slider=CreateFrame('Slider',nil,f);f.slider:SetSize(340,20);f.slider:SetPoint('TOPLEFT',f,'TOPLEFT',210,-395);f.slider:SetOrientation('HORIZONTAL')
 f.slider:SetMinMaxValues(0,100);f.slider:SetValueStep(1);W.sliderThumb(f.slider,10,20)
 f.slider:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8'});f.slider:SetBackdropColor(.12,.16,.2,1)
 f.pills={};f.readouts={}
 for k in ipairs(kinds)do
  local x=90+(k-1)*190;W.text(f,labels[k],x-65,-428,11,160);f.pills[k]={}
  for i=1,20 do
   local holder=CreateFrame('Frame',nil,f);holder:SetSize(20,6);holder:SetPoint('CENTER',f,'TOPLEFT',x+math.sin(math.pi*(i-1)/19)*8,-576+(i-1)*6.5)
   local bg=holder:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(holder);bg:SetTexture('Interface\\AddOns\\EpochModsStormscion\\Media\\Shield\\Textures\\Scaled\\SegmentRounded16.tga');bg:SetVertexColor(.08,.12,.14,1)
   local fill=holder:CreateTexture(nil,'ARTWORK');fill:SetTexture(bg:GetTexture());fill:SetPoint('LEFT',holder,'LEFT',0,0);fill:SetHeight(6)
   f.pills[k][i]=fill
  end
  f.readouts[k]=W.text(f,'',x-55,-588,11,130)
 end
 D.DrawSimulation=function(now)
  for k,list in ipairs(f.pills)do
   local value=D.simulating and now and(.5+.45*math.sin((now-(D.simStarted or now))*.9+k))or D.simValue[k]
   local color=colors[k];local alpha=k==D.form and 1 or .45
   for i,t in ipairs(list)do local fill=math.max(0,math.min(1,value*20-(i-1)))
    t:SetWidth(math.max(.001,20*fill));t:SetTexCoord(0,fill,0,1);t:SetVertexColor(color[1],color[2],color[3],alpha)
    if fill>0 then t:Show()else t:Hide()end
   end
   local text=k==1 and string.format('%.1fk',value*5)or tostring(math.floor(value*100+.5));if f.readouts[k]:GetText()~=text then f.readouts[k]:SetText(text)end
  end
 end
 f.slider:SetScript('OnValueChanged',function(_,value)D.simValue[D.form]=math.max(0,math.min(1,value/100));D.DrawSimulation()end);f.slider:SetValue(D.simValue[D.form]*100)
 D.Refresh=function()
  for kind,b in pairs(f.checks)do b:SetChecked(D.previews[kind]~=nil)end
  f.sampling:SetChecked(D.sampling==true);f.animate:SetChecked(D.simulating==true)
  local content=D.Report()
  local _,breaks=content:gsub('\n','')
  report:SetText(content)
  report:SetHeight(math.max(108,(breaks+1)*math.max(14,(select(2,report:GetFont())or 11)+3)+12))
  f.reportOffset=math.min(f.reportOffset or 0,report:GetHeight()-108)
  scroll:SetVerticalScroll(f.reportOffset)
 end
 f:SetScript('OnHide',function(self)report:ClearFocus();self:StopMovingOrSizing();D.StopAll()end)
 f:SetScript('OnShow',function()f:SetScale(E.GetConfigScale());D.Refresh()end)
 E.CPA.RegisterEscapeWindow(f)
 D.DrawSimulation();D.Refresh();return f
end
function E.OpenDiagnostics()local f=window or build();f:Show();return f end
end

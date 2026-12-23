local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
local F=getmetatable(UIParent).__index
local function noop()end
F.SetNormalFontObject=noop
F.SetHighlightFontObject=noop
E.CPA.SetArrangementPanelAppearance=noop
E.CPA.RegisterEscapeWindow=noop
E.GetConfigScale=function()return 1 end
E.ConfigWidgets={tip=function(f,text)f.tip=text end,button=function(parent,text,width,click)
 local b=CreateFrame('Button',nil,parent)
 b:SetSize(width,22);b:SetText(text);b:SetScript('OnClick',click)
 return b
end}
E.ConfigWidgets.dropdown=E.ConfigWidgets.button
E.ConfigWidgets.text=function(parent,text)
 local label=parent:CreateFontString()
 label:SetText(text)
 return label
end
E.Setup={active=true,globalLayout=true,layoutOverview=true,layoutEditing=true,editingActions=true,
 Enabled=function()return true end}
E.GroupFramesLoader={Available=function()return true end}
E.CombatTextLoader={}
E.Interface={CanStartQuickBind=function()return true end,ActionBarAddChoices=function()return {1}end}
dofile('epoch-mods-setup-preview.lua')
dofile('epoch-mods-setup-ui.lua')
local S=E.Setup
do
 dofile('epoch-mods-minimap.lua')
 local starts,locks=0,0
 function S.StartArrangement()starts=starts+1;S.globalLayout=true;S.layoutEditing=true;return true end
 function S.Finish(skipConfig)assert(skipConfig);locks=locks+1;S.globalLayout=nil;S.layoutEditing=nil;return true end
 E.ToggleMinimapArrangement()
 E.ToggleMinimapArrangement()
 T.combat=true;E.ToggleMinimapArrangement();T.combat=false
 assert(starts==1 and locks==1 and S.globalLayout)
 local file=assert(io.open('epoch-mods-minimap-controls.lua'))
 local controls=file:read('*a');file:close()
 local oldMap=Minimap
 Minimap=CreateFrame('Frame')
 local native=0
 Minimap:SetScript('OnMouseUp',function()native=native+1 end)
 E.FeatureSettings={Register=noop,CanOwnFeature=function()return true end,Group=function()return {enabled=true}end}
 E.ModuleEnabled=function()return true end
 E.CPA.IsClientFlag=function(v)return v==true or v==1 end
 local clicks,restore=assert(loadstring(controls:match('^(.-)local function makePing')
  ..'return applyClicks,restoreScripts end'))()
 clicks(false)
 Minimap:Fire('OnMouseUp','LeftButton')
 T.shift=true;Minimap:Fire('OnMouseUp','RightButton');T.shift=false
 Minimap:Fire('OnMouseUp','RightButton');Minimap:Fire('OnMouseUp','RightButton')
 assert(starts==1 and locks==1 and native==4,'the bare map keeps its native right-click')
 clicks(true)
 local calendar=0
 GameTimeFrame_OnClick=function()calendar=calendar+1 end
 Minimap:Fire('OnMouseUp','RightButton')
 T.shift=true;Minimap:Fire('OnMouseUp','MiddleButton');T.shift=false
 assert(starts==1 and locks==1 and native==6 and calendar==1,'calendar shortcut preserves native clicks')
 restore();Minimap:Fire('OnMouseUp','RightButton');assert(native==7)
 Minimap=oldMap
end
S.ShowPreviewBack()
local bar=S.previewBack
assert(bar:GetWidth()==380 and bar:GetHeight()==57 and bar.help.tip:find('Shift'))
bar:Fire('OnDragStart');assert(bar.nativeMoving)
bar:Fire('OnDragStop');assert(not bar.nativeMoving)
bar:SetPoint('TOP',UIParent,'TOP',12,-44)
local switches=0
function S.ClosePreviews(keep)
 assert(keep);bar:Hide();switches=switches+1
end
function S.Arrange()S.ShowPreviewBack();return true end
for i,tab in ipairs(bar.filters)do
 tab:Fire('OnClick');tab:Fire('OnClick')
 assert(switches==i-1 and bar.point[4]==12 and bar.point[5]==-44)
 for _,other in ipairs(bar.filters)do assert(other.line:IsShown()==(tab==other))end
end
E.GroupFramesLoader=nil;E.CombatTextLoader=nil
S.ShowPreviewBack()
assert(not bar.filters[2]:IsShown()and not bar.filters[3]:IsShown())
assert(bar.filters[1]:GetWidth()==144 and not bar.moveHint:IsShown())
S.layoutOverview=nil;S.ShowPreviewBack('bags')
assert(bar:GetHeight()==57 and bar.moveHint:IsShown())
S.layoutEditing=nil;S.ShowPreviewBack('bags')
assert(bar:GetHeight()==32 and not bar.moveHint:IsShown())
for _,tab in ipairs(bar.filters)do assert(not tab:IsShown())end
print('PASS: movable Arrange toolbar, exclusive tabs, availability and feature views')

-- Compact General controls. Account font/window/minimap preferences stay global.
do
local E=EpochModsStormscion;local P,W=E.Profiles,E.ConfigWidgets
if not P or not W then return end
local menu,confirm
local function status(ok,message)
 if message then E.Print(message)end
 E.RefreshProfileControls()
 return ok
end
local function cancelConfirm()
 if confirm then confirm.request=nil;confirm:Hide()end
end
local function confirmation(kind,name)
 if not confirm then
  local f=CreateFrame('Frame','StormUIProfileConfirm',UIParent);confirm=f;E.profileConfirm=f
  f:SetSize(420,158);f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true);f:SetClampedToScreen(true)
  f:SetBackdrop({bgFile=[[Interface\DialogFrame\UI-DialogBox-Background]],edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],tile=true,tileSize=32,edgeSize=24,insets={left=6,right=6,top=6,bottom=6}})
  f.title=W.text(f,'',20,-18,13,380);f.title:SetHeight(20)
  f.message=W.text(f,'',20,-45,11,380);f.message:SetHeight(58)
  f.yes=W.button(f,'Yes',nil,function()
   local request=f.request;cancelConfirm();if not request then return end
   local active,shared,who=P.Info()
   if active~=request.active or shared~=request.shared or who~=request.who then return status(false,'Profile changed. Select the operation again.')end
   if request.kind=='delete'then
    if P.CanDelete then local ok,message=P.CanDelete(request.name);if not ok then return status(ok,message)end end
    status(P.Delete(request.name))
   elseif request.kind=='restore'then status(P.RestoreResetBackup(request.index))
   elseif request.kind=='custom'then status(P.RestoreCustom(request.index))
   else status(P.Reset())end
  end);f.yes:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',90,18)
  f.no=W.button(f,'No',nil,cancelConfirm);f.no:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-90,18)
  f:SetScript('OnHide',function()f.request=nil end)
  UISpecialFrames=UISpecialFrames or{};UISpecialFrames[#UISpecialFrames+1]='StormUIProfileConfirm'
 end
 local active,shared,who=P.Info()
 if kind=='delete'and P.CanDelete then local ok,message=P.CanDelete(name);if not ok then return status(ok,message)end end
 confirm.request={kind=kind,name=name or active,active=active,shared=shared,who=who,index=(kind=='restore'or kind=='custom')and name.value or nil}
 if kind=='delete'then
  confirm.title:SetText('Delete unused profile?')
  confirm.message:SetText('Delete "'..name..'"? This profile is unused. This cannot be undone.')
 elseif kind=='custom'then
  confirm.title:SetText('Restore last saved setup?')
  confirm.message:SetText('Restore the settings saved on '..name.label..' into "'..tostring(active)..'"? Use Undo to return to your current settings.')
 elseif kind=='restore'then
  confirm.title:SetText('Restore setup backup?')
  confirm.message:SetText('Restore '..name.label..' into "'..tostring(active)..'"? This replaces the active profile settings.')
 else
  confirm.title:SetText('Reset setup?')
  confirm.message:SetText('Save a timestamped backup of "'..tostring(active)..'", then reset its settings and reopen setup?')
 end
 confirm:SetScale(E.GetConfigScale());confirm:Show()
end
local function choose(anchor,mode)
 local options={};for _,name in ipairs(P.List())do if mode~='delete'or not P.CanDelete or P.CanDelete(name)then options[#options+1]={value=name,label=name}end end
 menu=E.ResourceChoiceMenu(anchor,options,mode=='select'and P.Info()or nil,function(name)
  if mode=='delete'then confirmation('delete',name)else status((mode=='copy'and P.CopyFrom or P.Select)(name))end
 end)
end
function E.BuildProfileControls(page)
 W.heading(page,'Profiles',nil,8,-4)
 page.profileSearchGroup=page.searchCapture
 W.text(page,'Active profile',8,-30,10,100):SetHeight(20)
 page.profile=W.dropdown(page,'',360,function(self)choose(self,'select')end);page.profile:SetPoint('TOPLEFT',page,'TOPLEFT',112,-25)
 page.profile:GetFontString():SetWidth(328);page.profile:GetFontString():SetHeight(18)
 page.sharedProfile=W.checkbox(page,'Shared profile',-28,false,function(value)status(P.UseShared(value))end)
 page.sharedProfile:ClearAllPoints();page.sharedProfile:SetPoint('TOPLEFT',page,'TOPLEFT',490,-28)
 page.sharedProfile.label:ClearAllPoints();page.sharedProfile.label:SetPoint('TOPLEFT',page,'TOPLEFT',514,-29);page.sharedProfile.label:SetWidth(188)
 page.profileStatus=W.text(page,'',8,-122,10,570);page.profileStatus:SetHeight(18)
 local edit=W.editBox(page,260,26);page.profileName=edit;edit:SetPoint('TOPLEFT',page,'TOPLEFT',8,-58)
 edit:SetScript('OnEnterPressed',function(self)
  if not P.draft then status(P.New(self:GetText()))end
  self:ClearFocus()
 end)
 edit:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 local function action(key,label,width,x,y,fn,choice)local b=(choice and W.dropdown or W.button)(page,label,width,fn);b:SetPoint('TOPLEFT',page,'TOPLEFT',x,y);page[key]=b;return b end
 action('newProfile','New',80,278,-59,function()status(P.New(edit:GetText()))end)
 action('renameProfile','Rename',80,368,-59,function()status(P.Rename(edit:GetText()))end)
 action('copyProfile','Copy from...',118,458,-59,function(self)choose(self,'copy')end,true)
 action('deleteProfile','Delete...',114,588,-59,function(self)choose(self,'delete')end,true)
 action('setup','Open setup',112,8,-90,function()E.OpenSetup()end)
 action('resetProfile','Reset setup',118,128,-90,function()confirmation('reset')end)
 action('resetBackups','Setup backups',141,254,-90,function(self)
  local backups=P.ResetBackups()
  E.ResourceChoiceMenu(self,backups,nil,function(index)
   for _,backup in ipairs(backups)do if backup.value==index then return confirmation('restore',backup)end end
  end)
 end,true)
 action('undoProfile','Undo',72,403,-90,function()status(P.Undo())end)
 action('saveSetup','Save setup',112,592,-121,function()status(P.SaveCustom())end)
 if E.CreateFocusChoice then
  local card=E.CreateFocusChoice(page,222,35,true);page.customSetup=card
  card:SetPoint('TOPLEFT',page,'TOPLEFT',482,-85);card.uiLabel='Custom last saved setup'
  card:SetScript('OnClick',function()
   local stamp,revision=P.LastCustom()
   if revision and not P.draft then confirmation('custom',{label=stamp,value=revision})end
  end)
  if page.searchCapture then
   page.searchCapture.controls[#page.searchCapture.controls+1]=card
  end
  W.tip(card,'Restores the last custom settings saved for this character. Configuration edits are saved when you close settings or lock a layout.')
 end
 W.tip(edit,'Enter a profile name to create or rename it. Press Enter to create a new profile from the current module settings.')
 local line=page:CreateTexture(nil,'BACKGROUND');line:SetTexture([[Interface\Buttons\WHITE8X8]]);line:SetVertexColor(.25,.35,.4,1)
 line:SetSize(704,1);line:SetPoint('TOPLEFT',page,'TOPLEFT',8,-146)
 if page.searchCapture then page.searchCapture.controls[#page.searchCapture.controls+1]=line end
 W.tip(page.profile,'Selects the active module profile for this character or its shared assignment. Font, minimap button and configuration-window preferences remain account-wide.')
 W.tip(page.sharedProfile,'Uses the shared module profile when checked. Uncheck to use the character profile. Account font and configuration preferences are always shared.')
 W.tip(page.copyProfile,'Choose another profile to copy over this one. Undo restores the previous module settings.')
 W.tip(page.deleteProfile,'Choose an unused profile, then confirm Yes or No. Active, assigned and Undo-retained profiles cannot be deleted.')
 W.tip(page.setup,'Open setup for this profile. Finish saves the draft. Cancel discards changes made in setup.')
 W.tip(page.resetProfile,'Save a timestamped copy of this profile, then reopen setup with Basic settings. Choose Yes to continue or No to keep your current setup.')
 W.tip(page.resetBackups,'Restore a timestamped settings backup made by Reset setup. Backups are stored in Storm UI SavedVariables.')
 W.tip(page.saveSetup,'Save the current profile settings to this character’s Custom setup checkpoint.')
 W.tip(page.undoProfile,'Restores the module profile state saved before the most recent profile operation.')
end
function E.RefreshProfileControls()
 local f=E.configWindow;local page=f and f.pages[1];if not page or not page.profile then return end
 local name,shared,who=P.Info()
 page.profile:SetText((shared and'Shared: 'or'Character: ')..tostring(name or'Loading'))
 local checked=shared
 if P.pending and P.pending[1]=='shared'then checked=P.pending[2]end
 page.sharedProfile:SetChecked(checked)
 local drafting=not not P.draft
 page.profileStatus:SetText(drafting and'Finish or cancel setup to manage profiles.'or P.pending and'Profile change queued until combat ends.'or('Character: '..tostring(who)..(shared and' | Shared settings'or' | Personal settings')))
 for _,key in ipairs({'profile','sharedProfile','newProfile','renameProfile','copyProfile','deleteProfile'})do
  if drafting then page[key]:Disable()else page[key]:Enable()end
 end
 page.profileName:EnableMouse(not drafting);page.profileName:SetAlpha(drafting and .55 or 1)
 if drafting then page.profileName:ClearFocus()end
 page.setup:SetText(drafting and'Back to setup'or'Open setup')
 if name and not drafting and not P.pending then page.saveSetup:Enable()else page.saveSetup:Disable()end
 if not drafting and P.CanUndo()then page.undoProfile:Enable()else page.undoProfile:Disable()end
 if not P.draft and #P.ResetBackups()>0 then page.resetBackups:Enable()else page.resetBackups:Disable()end
 if P.draft then page.resetProfile:Disable()else page.resetProfile:Enable()end
 local card=page.customSetup
 if card then
  local stamp=P.LastCustom()
  local class=UnitClass and select(2,UnitClass('player'))
  local coords=class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  E.SetFocusChoice(card,'Custom',coords and [[Interface\Glues\CharacterCreate\UI-CharacterCreate-Classes]]or'INV_Misc_Book_11',
   stamp and ('Last saved  '..stamp)or'No custom edits saved',false,coords)
  if SetPortraitTexture and UnitExists and UnitExists('player')then
   card.art:SetTexCoord(0,1,0,1);SetPortraitTexture(card.art,'player')
  end
  if not P.draft and stamp then card:Enable()else card:Disable()end
 end
 if page.generalSamples and E.RefreshGeneralSample then E.RefreshGeneralSample(page,'Profiles')end
end
E.OnProfileApplied=function()
 local f=E.configWindow;if not f then return end
 if f.RefreshSidebar then f.RefreshSidebar(f.selectedTab)end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 for _,page in ipairs(f.pages)do if page.built and page.refresh then page.refresh()end end
 E.RefreshConfigFooter()
end
E.BeforeProfileChange=function()
 cancelConfirm()
 if ColorPickerFrame then
  ColorPickerFrame.func=nil;ColorPickerFrame.opacityFunc=nil;ColorPickerFrame.cancelFunc=nil
  ColorPickerFrame:Hide()
 end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
end
local open=E.OpenConfig
E.OpenConfig=function(...)
 open(...);P.BeginCustomEdit();E.RefreshProfileControls()
 local f=E.configWindow
 if not f.stormProfileHooks then
  local previous=f:GetScript('OnHide')
  f:SetScript('OnHide',function(...)P.EndCustomEdit();cancelConfirm();if E.HideChoiceMenu then E.HideChoiceMenu()end;if previous then previous(...)end end)
  f.stormProfileHooks=true
 end
end
end

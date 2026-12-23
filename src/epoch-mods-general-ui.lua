-- Compact General controls. Account font/window/minimap preferences stay global.
do
local E=EpochModsStormscion;local P,W=E.Profiles,E.ConfigWidgets
if not P or not W then return end
local confirm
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
  if E.CPA and E.CPA.SetPanelAppearance then E.CPA.SetPanelAppearance(f,'popup')
  else E.UIControls.StyleField(f)end
  f.title=W.heading(f,'',nil,20,-16,14);f.title:SetWidth(380)
  f.message=W.text(f,'',20,-45,12,380);f.message:SetHeight(62)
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
 E.ResourceChoiceMenu(anchor,options,mode=='select'and P.Info()or nil,function(name)
  if mode=='delete'then confirmation('delete',name)else status((mode=='copy'and P.CopyFrom or P.Select)(name))end
 end)
end
local function recover(anchor)
 if P.draft then return end
 local backups=P.ResetBackups()
 local options={{value='reset',label='Reset setup…'}}
 if #backups>0 then
  options[#options+1]={heading=true,label='Restore a setup backup'}
  for _,backup in ipairs(backups)do options[#options+1]={value=backup,label=backup.label}end
 end
 E.ResourceChoiceMenu(anchor,options,nil,function(value)
  if P.draft then return end
  if value=='reset'then confirmation('reset')else confirmation('restore',value)end
 end)
end
function E.BuildProfileControls(page)
 page.profileSearchGroup=page.searchCapture
 if page.searchCapture then page.searchCapture.searchText='Last saved Custom checkpoint reset setup restore backup undo' end
 local function label(caption,y)
  local text=W.text(page,caption,8,y,11,100)
  text:SetHeight(24);text:SetJustifyV('MIDDLE')
 end
 label('Active profile',-8)
 page.profile=W.dropdown(page,'',340,function(self)choose(self,'select')end);page.profile:SetPoint('TOPLEFT',page,'TOPLEFT',112,-8)
 page.sharedProfile=W.checkbox(page,'Use shared profile',-12,false,function(value)status(P.UseShared(value))end)
 page.sharedProfile:ClearAllPoints();page.sharedProfile:SetPoint('TOPLEFT',page,'TOPLEFT',468,-12)
 page.sharedProfile.label:ClearAllPoints();page.sharedProfile.label:SetPoint('TOPLEFT',page,'TOPLEFT',490,-12)
 page.sharedProfile.label:SetSize(212,16);page.sharedProfile.label:SetJustifyV('MIDDLE')
 label('Profile name',-40)
 local edit=W.editBox(page,192,24);page.profileName=edit;edit:SetPoint('TOPLEFT',page,'TOPLEFT',112,-40)
 local function nameAction(operation)
  if P.draft then return end
  if status(operation(edit:GetText()))then edit:SetText('');edit:ClearFocus()end
 end
 edit:SetScript('OnEnterPressed',function()
  nameAction(P.New)
 end)
 edit:SetScript('OnEscapePressed',function(self)self:SetText('');self:ClearFocus()end)
 local function action(key,label,width,x,y,fn,choice)local b=(choice and W.dropdown or W.button)(page,label,width,fn);b:SetPoint('TOPLEFT',page,'TOPLEFT',x,y);page[key]=b;return b end
 action('newProfile','New',72,314,-40,function()nameAction(P.New)end)
 action('renameProfile','Rename',80,394,-40,function()nameAction(P.Rename)end)
 action('copyProfile','Copy from…',110,482,-40,function(self)choose(self,'copy')end,true)
 action('deleteProfile','Delete…',96,600,-40,function(self)choose(self,'delete')end,true)
 action('setup','Open setup',112,8,-78,function()E.OpenSetup()end)
 action('saveSetup','Save setup',104,128,-78,function()status(P.SaveCustom())end)
 action('customSetup','Restore saved setup',144,240,-78,function()
  local stamp,revision=P.LastCustom()
  if revision and not P.draft then confirmation('custom',{label=stamp,value=revision})end
 end)
 action('recovery','Setup recovery',132,392,-78,recover,true)
 action('undoProfile','Undo',72,532,-78,function()status(P.Undo())end)
 action('shareLayout','Share layout',92,612,-78,function()
  if P.draft then return end
  if E.OpenLayoutSharing then E.OpenLayoutSharing()
  else E.Print('Layout sharing is unavailable.')end
 end)
 page.profileStatus=W.text(page,'',8,-108,11,508);page.profileStatus:SetHeight(18)
 action('recentVisual','Recent visual changes',174,530,-106,function()E.SessionReview.Open('visual')end)
 W.tip(page.recentVisual,'Review this session’s bar appearance and frame size changes. Revert the latest unchanged value.')
 W.tip(edit,'Enter a profile name to create or rename it. Press Enter to create a new profile from the current module settings.')
 W.tip(page.profile,'Selects the active module profile for this character or its shared assignment. Font, minimap button and configuration-window preferences remain account-wide.')
 W.tip(page.sharedProfile,'Uses the shared module profile when checked. Uncheck to use the character profile. Account font and configuration preferences are always shared.')
 W.tip(page.copyProfile,'Choose another profile to copy over this one. Undo restores the previous module settings.')
 W.tip(page.deleteProfile,'Choose an unused profile, then confirm Yes or No. Active, assigned and Undo-retained profiles cannot be deleted.')
 W.tip(page.setup,'Open setup for this profile. Finish saves the draft. Cancel discards changes made in setup.')
 W.tip(page.recovery,'Reset setup with a timestamped backup, or restore a backup from an earlier reset.')
 W.tip(page.saveSetup,'Save the current profile settings to this character’s Custom setup checkpoint.')
 W.tip(page.customSetup,'Restore this character’s last saved Custom setup. Storm UI also saves edits when you close settings or lock a layout.')
 W.tip(page.undoProfile,'Restores the module profile state saved before the most recent profile operation.')
 W.tip(page.shareLayout,'Copy or import a layout code.')
end
function E.RefreshProfileControls()
 local f=E.configWindow;local page=f and f.pages[1];if not page or not page.profile then return end
 local name,shared=P.Info()
 page.profile:SetText(name or'Loading…')
 local checked=shared
 if P.pending and P.pending[1]=='shared'then checked=P.pending[2]end
 page.sharedProfile:SetChecked(checked)
 local drafting=not not P.draft
 local stamp=P.LastCustom()
 page.profileStatus:SetText(drafting and'Finish or cancel setup to manage profiles.'
  or P.pending and'Profile change queued until combat ends.'
  or stamp and ('Setup last saved '..stamp) or 'No saved setup for this character.')
 for _,key in ipairs({'profile','sharedProfile','newProfile','renameProfile','copyProfile','deleteProfile','recovery','shareLayout'})do
  if drafting then page[key]:Disable()else page[key]:Enable()end
 end
 page.profileName:EnableMouse(not drafting);page.profileName:SetAlpha(drafting and .55 or 1)
 if drafting then page.profileName:ClearFocus()end
 page.setup:SetText(drafting and'Back to setup'or'Open setup')
 if name and not drafting and not P.pending then page.saveSetup:Enable()else page.saveSetup:Disable()end
 if not drafting and P.CanUndo()then page.undoProfile:Enable()else page.undoProfile:Disable()end
 if not drafting and stamp then page.customSetup:Enable()else page.customSetup:Disable()end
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

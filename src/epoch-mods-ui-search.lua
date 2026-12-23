-- Attach search behavior to a field owned and styled by its host.
local addonName,addon=...
local E=addonName=='StormUIClassic' and addon or EpochModsStormscion
local Search={}
E.UISearch=Search

-- The native input border extends five units to the left of its edit region.
-- Keep the supplied width and anchors in the host's existing coordinate system.
local inputID=0
function Search.NativeInput(parent,width,limit)
 -- The 3.3.5 template anchors $parentMiddle to $parentLeft and $parentRight
 -- by global name. Anonymous fields can pull the middle onto a different row.
 inputID=inputID+1
 local box=CreateFrame('EditBox','StormUINativeInput'..inputID,parent,'InputBoxTemplate')
 box:SetSize(width,20);box:SetAutoFocus(false);box:SetMaxLetters(limit)
 box:SetTextInsets(5,5,0,0);box:SetJustifyV('MIDDLE')
 return box
end

-- Keep the full label clickable and preserve the host's scrollable chooser.
function Search.NativeDropdown(parent,name,label,width,handler)
 local button=CreateFrame('Button',nil,parent)
 button:SetSize(width,24)
 local face=CreateFrame('Frame',name,button,'UIDropDownMenuTemplate')
 UIDropDownMenu_SetWidth(face,width-20)
 face:SetPoint('CENTER',button,'CENTER',0,-1)
 local arrow=_G[name..'Button']
 arrow:SetScript('OnClick',function()handler(button)end)
 button:SetScript('OnClick',handler)
 button.SetText=function(_,value)UIDropDownMenu_SetText(face,value)end
 button.GetText=function()return UIDropDownMenu_GetText(face)end
 button:SetText(label)
 return button
end

-- onChange and onSubmit receive the raw text. Only Enter or the returned
-- submit callback invokes onSubmit. The host keeps its own matching rules.
-- onClear also lets a host reset a filter set independently of the edit box.
function Search.Attach(box,options)
 if options.native then
  local icon=box.searchIcon or box:CreateTexture(nil,'ARTWORK')
  icon:SetTexture([[Interface\Common\UI-Searchbox-Icon]])
  icon:SetSize(14,14);icon:SetPoint('LEFT',box,'LEFT',-2,0)
  icon:SetVertexColor(.65,.65,.65)
  box.searchIcon=icon
  box:SetTextInsets(14,19,0,0)
 end
 local hint=options.hint
 if not hint then
  hint=box:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
  hint:SetPoint('LEFT',box,'LEFT',options.native and 14 or options.placeholderX or 6,0)
 end
 hint:SetText(options.placeholder)
 local clear=options.clear
 if not clear then
  clear=CreateFrame('Button',nil,box,'UIPanelCloseButton')
  local size=options.native and 20 or 18
  clear:SetSize(size,size);clear:SetPoint('RIGHT',box,'RIGHT',options.native and 2 or 0,0)
 end
 box.placeholder,box.clearButton=hint,clear

 local function updateHint(value)
  if value==''then hint:Show();clear:Hide()else hint:Hide();clear:Show()end
 end
 local onChange,onClear,onSubmit=options.onChange,options.onClear,options.onSubmit
 local function clearSearch()
  if (box:GetText()or'')~=''then box:SetText('')end
  if onClear then onClear()end
  box:ClearFocus()
 end
 local function submit()
  local value=box:GetText()or''
  box:ClearFocus()
  if onSubmit then onSubmit(value)end
 end
 box:SetScript('OnTextChanged',function(self)
  local value=self:GetText()or''
  updateHint(value)
  if onChange then onChange(value)end
 end)
 box:SetScript('OnEscapePressed',clearSearch)
 box:SetScript('OnEnterPressed',submit)
 clear:SetScript('OnClick',clearSearch)
 updateHint(box:GetText()or'')
 return submit
end

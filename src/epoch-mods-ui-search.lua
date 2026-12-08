-- Attach search behavior to a field owned and styled by its host.
local addonName,addon=...
local E=addonName=='StormUIClassic' and addon or EpochModsStormscion
local Search={}
E.UISearch=Search

-- onChange and onSubmit receive the raw text. Only Enter or the returned
-- submit callback invokes onSubmit. The host keeps its own matching rules.
-- onClear also lets a host reset a filter set independently of the edit box.
function Search.Attach(box,options)
 local hint=options.hint
 if not hint then
  hint=box:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
  hint:SetPoint('LEFT',box,'LEFT',options.placeholderX or 6,0)
 end
 hint:SetText(options.placeholder)
 local clear=options.clear
 if not clear then
  clear=CreateFrame('Button',nil,box,'UIPanelCloseButton')
  clear:SetSize(18,18);clear:SetPoint('RIGHT',box,'RIGHT',0,0)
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

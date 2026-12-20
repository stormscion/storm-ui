-- Fixed-width schema in display order. Positions are ten-thousandths of screen size.
local E=EpochModsStormscion
local T=E.PlayerAuras.CombatTimers
local fields={{'mode',1,4},{'width',110,420},{'height',14,32},{'size',22,64},
 {'timelineWidth',200,640},{'scale',50,200},{'limit',1,16},{'x',-5000,5000},{'y',-5000,5000}}
local modes={'Off','Bars','Icons','Timeline'}
local function factor(k)
 if k=='scale'then return 100 end
 if k=='x'then return 10000/UIParent:GetWidth()end
 if k=='y'then return 10000/UIParent:GetHeight()end
 return 1
end
function T.ExportLayout()
 local cfg,out=T.Settings(),{'SUI1'}
 for _,key in ipairs(T.keys)do
  for _,field in ipairs(fields)do
   local k=field[1]
   local n=math.floor(cfg[key][k]*factor(k)+.5)
   out[#out+1]=math.max(field[2],math.min(field[3],n))
  end
 end
 return table.concat(out,':')
end
function T.ParseLayout(code)
 if type(code)~='string'or #code>180 or code:sub(1,5)~='SUI1:'then return end
 local nextNumber=code:sub(6):gmatch('[^:]+')
 if code:find('::',1,true)or code:sub(-1)==':'then return end
 local result,summary={},{}
 for _,key in ipairs(T.keys)do
  local group={}
  for _,field in ipairs(fields)do
   local token=nextNumber()
   local n=token and token:match('^%-?%d+$')and tonumber(token)
   if not n or n<field[2]or n>field[3]then return end
   group[field[1]]=n/factor(field[1])
  end
  local w,h=UIParent:GetWidth()/2,UIParent:GetHeight()/2
  local width=group.mode==4 and group.timelineWidth or group.mode==3 and group.size or group.width
  group.x=math.max(-w,math.min(w-width*group.scale,group.x))
  group.y=math.min(h,math.max(-h+group.size*group.scale,group.y))
  result[key]=group
  summary[#summary+1]=('%s     %s     %d%%     %d max'):format(T.labels[key],modes[group.mode],math.floor(group.scale*100+.5),group.limit)
 end
 if nextNumber()then return end
 return result,table.concat(summary,'\n')
end
local undo,window
local function profile()return E.Profiles and E.Profiles.activeName end
local function snapshot(cfg)
 local data={}
 for _,key in ipairs(T.keys)do
  data[key]={}
  for _,field in ipairs(fields)do data[key][field[1]]=cfg[key][field[1]]end
 end
 return data
end
function T.ChangeLayout(code,revert)
 if InCombatLockdown and InCombatLockdown()or E.Setup and E.Setup.active then return false,'Finish combat or setup first.'end
 local cfg=T.Settings()
 local data
 if revert then
  if not undo or undo.owner~=cfg or undo.profile~=profile() then return false,'No import to undo for this profile.'end
  data=undo.before
 else
  data=T.ParseLayout(code)
  if not data then return false,'Invalid timer layout.'end
  undo={profile=profile(),owner=cfg,before=snapshot(cfg)}
 end
 for _,key in ipairs(T.keys)do
  for k,v in pairs(data[key])do
   if not revert or cfg[key][k]==undo.applied[key][k]then cfg[key][k]=v end
  end
 end
 if revert then undo=nil else undo.applied=snapshot(cfg)end
 T.Apply()
 local f=E.configWindow
 local page=f and f.pages[f.selectedTab]
 if page and page.refresh then page.refresh()end
 return true
end
function T.OpenSharing()
 local W=E.ConfigWidgets
 if not window then
  local f=CreateFrame('Frame',nil,UIParent)
  window=f
  f:SetSize(420,202);f:SetPoint('CENTER');f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
  E.CPA.SetPanelAppearance(f,'window')
  W.text(f,'Share timer layout',16,-14,15,360)
  W.text(f,'Ctrl+C copies your layout. Paste another code to preview it.',16,-41,11,388)
  local edit=W.editBox(f,388,26);f.edit=edit;edit:SetPoint('TOPLEFT',16,-60);edit:SetMaxLetters(200)
  local info=W.text(f,'',16,-94,11,388);info:SetHeight(58)
  local function change(revert)
   if f.profile~=profile()or f.owner~=T.Settings()then f:Hide();return end
   local ok,msg=T.ChangeLayout(edit:GetText(),revert)
   if ok then f:Hide()else info:SetText(msg)end
  end
  local apply=W.button(f,'Apply',90,function()change(false)end);apply:SetPoint('BOTTOMRIGHT',-16,12)
  local back=W.button(f,'Undo import',118,function()change(true)end);back:SetPoint('BOTTOMLEFT',16,12);f.back=back
  local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-4,-4)
  close:SetScript('OnClick',function()f:Hide()end)
  edit:SetScript('OnEscapePressed',function()f:Hide()end)
  local function validate()
   local data,summary=T.ParseLayout(edit:GetText())
   info:SetText(summary or 'Invalid timer layout.')
   if data and edit:GetText()~=f.original then apply:Enable()else apply:Disable()end
  end
  f.validate=validate;edit:SetScript('OnTextChanged',validate)
  f:SetScript('OnHide',function()edit:ClearFocus()end)
 end
 window.profile=profile()
 window.owner=T.Settings()
 if undo and undo.profile==window.profile and undo.owner==window.owner then window.back:Enable()else window.back:Disable()end
 window.original=T.ExportLayout()
 window:Show();window.edit:SetText(window.original);window.validate();window.edit:SetFocus();window.edit:HighlightText()
end

-- Transient display history. Never part of SavedVariables or layout codes.
do
local E=EpochModsStormscion
local R={visual={},loot={}}
E.SessionReview=R
local window,context
local function insert(list,entry,limit)
 if #list>=limit then table.remove(list,1)end
 table.insert(list,entry)
 if window and window:IsShown()and window.list==list then window:render()end
end
local function profile()
 local id=E.Profiles and E.Profiles.LayoutContext()
 if id~=context then wipe(R.visual);context=id end
 return id
end
function R.Edit(key,label,before,after,read,write,gesture)
 if R.reverting or before==nil or before==after then return end
 local id=profile()
 if not id or not E.Profiles.LayoutEditStatus(id)then return end
 local last=R.visual[#R.visual]
 if gesture and last and last.gesture==gesture and last.key==key and last.after==before then
  before=last.before;table.remove(R.visual)
  if before==after then
   if window and window:IsShown()and window.list==R.visual then window:render()end
   return
  end
 end
 insert(R.visual,{key=key,label=label,before=before,after=after,read=read,write=write,gesture=gesture},10)
end
function R.Revert(entry)
 local id=profile()
 if not id or not entry or R.visual[#R.visual]~=entry then return false,'Choose the latest change for this profile.'end
 local ok,why=E.Profiles.LayoutEditStatus(id)
 if not ok then return false,why end
 if entry.read()~=entry.after then return false,'This setting has changed since the edit.'end
 R.reverting=true
 local applied=pcall(entry.write,entry.before)
 R.reverting=nil
 if not applied or entry.read()~=entry.before then return false,'Could not restore this setting.'end
 table.remove(R.visual)
 return true
end
function R.Loot(label,icon,count,link)
 insert(R.loot,{label=label,icon=icon,count=count,link=link,time=GetTime()},30)
end
function R.ClearLoot()
 wipe(R.loot)
 if window and window.list==R.loot then window:Hide()end
end
local function build()
 local W=E.ConfigWidgets
 local f=CreateFrame('Frame',nil,UIParent)
 f:Hide();f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetSize(444,308);f:SetPoint('CENTER')
 f:EnableMouse(true);f:EnableMouseWheel(true);f:SetMovable(true);f:SetClampedToScreen(true)
 f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
 E.CPA.SetPanelAppearance(f,'window');E.CPA.RegisterEscapeWindow(f)
 CreateFrame('Button',nil,f,'UIPanelCloseButton'):SetPoint('TOPRIGHT',-4,-4)
 local title=W.text(f,'',15,-14,14,380)
 local note=W.text(f,'',15,-244,10,414)
 note:SetHeight(30)
 local rows={}
 for i=1,8 do
  local row=CreateFrame('Button',nil,f);rows[i]=row
  row:SetPoint('TOPLEFT',14,-40-25*(i-1));row:SetSize(416,24)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
  row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetSize(19,19);row.icon:SetPoint('LEFT')
  row.text=W.text(row,'',0,-5,11,296);row.text:SetWordWrap(false)
  row.value=W.text(row,'',300,-5,11,114);row.value:SetJustifyH('RIGHT');row.value:SetWordWrap(false)
  row:SetScript('OnEnter',function(self)
   local e=self.entry;if not e then return end
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
   if e.link then GameTooltip:SetHyperlink(e.link)
   else GameTooltip:SetText(e.label);GameTooltip:AddLine(self.value:GetText(),1,1,1)end
   GameTooltip:Show()
  end)
  row:SetScript('OnLeave',function()GameTooltip:Hide()end)
 end
 local function page(delta)f.offset=f.offset+delta;f:render()end
 local function readable(key,value)
  if key=='stormbar.opacity'or key=='stormbar.intensity'then return math.floor(value*100+.5)..'%'end
  return tostring(value)
 end
 f:SetScript('OnMouseWheel',function(_,d)page(-d)end)
 local prev=W.button(f,'Previous',88,function()page(-8)end);prev:SetPoint('BOTTOMLEFT',14,10)
 local more=W.button(f,'Next',76,function()page(8)end);more:SetPoint('LEFT',prev,'RIGHT',6,0)
 local revert=W.button(f,'Revert latest',125,function()
  local ok,reason=R.Revert(f.latest)
  f:render();if not ok then note:SetText(reason)end
 end)
 revert:SetPoint('BOTTOMRIGHT',-14,10)
 function f:render()
  local visual=self.list==R.visual
  if visual then profile()end
  local n=#self.list
  self.offset=math.max(0,math.min(self.offset,math.max(0,n-8)))
  title:SetText(visual and 'Recent visual changes' or 'Recent loot and progress')
  note:SetText(n==0 and 'No entries this session.'or ('%d–%d of %d  ·  This session only'):format(self.offset+1,math.min(self.offset+8,n),n))
  if self.offset>0 then prev:Enable()else prev:Disable()end
  if self.offset+8<n then more:Enable()else more:Disable()end
  self.latest=visual and self.list[n] or nil
  if self.latest and self.offset==0 then revert:Show()else revert:Hide()end
  for i,row in ipairs(rows)do
   local entry=self.list[n-self.offset-i+1];row.entry=entry
   if entry then
    row.text:ClearAllPoints();row.text:SetPoint('TOPLEFT',entry.icon and 25 or 0,-5)
    row.text:SetWidth(entry.icon and 270 or 295);row.text:SetText(entry.label)
    if entry.icon then row.icon:SetTexture(entry.icon);row.icon:Show()else row.icon:Hide()end
    if visual then row.value:SetText(readable(entry.key,entry.before)..' → '..readable(entry.key,entry.after))
    else
     local age=math.floor((GetTime()-entry.time)/60)
     row.value:SetText((entry.count or '')..'   '..(age==0 and 'Just now'or age..'m ago'))
    end
    row:Show()
   else row:Hide()end
  end
 end
 return f
end
function R.Open(kind)
 window=window or build()
 window.list,window.offset=R[kind],0
 window:SetScale(E.GetConfigScale());window:render();window:Show();window:Raise()
end
end

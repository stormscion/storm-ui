-- Extend actual Grid2 headers/indicators; never replace its secure unit frames.
do
local E=EpochModsStormscion
local M={scale=.5};E.GridPets=M
local G,L
local layoutName='Priest Party - Epoch'
local petKinds={'partypet','raidpet'}
local headerScales=setmetatable({},{__mode='k'})
local function active()
 return G and G.db and G.db.profile.__stormscionPriestCompact
end
local function petHeader(header)
 for _,kind in ipairs(petKinds)do
  for _,h in ipairs(L.groups and L.groups[kind]or{})do if header==h then return true end end
 end
 return false
end
local function isPet(frame,unit)
 if not active()then return false end
 unit=unit or frame.unit
 if type(unit)=='string'then
  if unit=='pet'or unit:match('^partypet%d+$')or unit:match('^raidpet%d+$')then return true end
  if not unit:find('pet',1,true)then return false end
 end
 return frame.GetParent and petHeader(frame:GetParent())or false
end
M.IsPet=isPet
local allowed={['health-bar']=true,['health-bar-color']=true,alpha=true}
local function hideIndicator(indicator,frame)
 local visual=frame[indicator.name]
 if (type(visual)=='table'or type(visual)=='userdata')and visual.Hide then visual:Hide();if visual.bg then visual.bg:Hide()end end
 if indicator.name=='priest-renew-strip'and visual and visual.SetScript then visual:SetScript('OnUpdate',nil)end
 if indicator.name=='border'then
  local c=Grid2Frame.db.profile.frameBorderColor
  frame:SetBackdropBorderColor(c.r,c.g,c.b,c.a)
 end
end
local function healthOnly(indicator,frame,unit)
 local bar=frame['health-bar'];if not bar then return end
 unit=unit or frame.unit
 local maximum=unit and UnitHealthMax(unit)or 0
 local value=maximum>0 and math.max(0,math.min(1,UnitHealth(unit)/maximum))or 0
 local values=bar.myValues
 if values then
  for index in pairs(values)do if type(index)=='number'then values[index]=0 end end
  values[1]=value;bar.myMaxIndex=1
 end
 bar:SetValue(value)
 for index=2,#(bar.myTextures or{})do
  local setup=indicator.bars and indicator.bars[index-1]
  if not(setup and setup.background)then bar.myTextures[index]:Hide()end
 end
 if frame.SetHighlightTexture then frame:SetHighlightTexture(nil)end
end
local indicatorStates=setmetatable({},{__mode='k'})
local function wrapIndicator(indicator)
 if not indicator or indicator.name=='health-bar-color'then return end
 local state=indicatorStates[indicator]or{};indicatorStates[indicator]=state
 for _,method in ipairs({'Create','Layout','OnUpdate','Update','UpdateDB'})do
  if indicator[method]and indicator[method]~=state[method]then
   local native=indicator[method]
   local wrapper
   if method=='UpdateDB'then
    wrapper=function(self,...)
     native(self,...);wrapIndicator(self)
    end
   else
    local updating=method=='Update'or method=='OnUpdate'
    local layingOut=method=='Layout'
    wrapper=function(self,parent,unit,...)
     local pet=isPet(parent,unit)
     if pet and updating and not allowed[self.name]then hideIndicator(self,parent);return end
     if pet and updating and self.name=='health-bar'then healthOnly(self,parent,unit);return end
     native(self,parent,unit,...)
     if layingOut and E.GridFrameStyle then E.GridFrameStyle.AfterLayout(self,parent)end
     if pet then
      if not allowed[self.name]then hideIndicator(self,parent)
      elseif self.name=='health-bar'then healthOnly(self,parent,parent.unit)end
     end
    end
   end
   state[method]=wrapper;indicator[method]=wrapper
  end
 end
end
local function decorateFrames()
 for _,indicator in pairs(G.indicators or{})do wrapIndicator(indicator)end
 local F=Grid2Frame or(G.GetModule and G:GetModule('Grid2Frame',true))
 for _,frame in pairs(F and F.registeredFrames or{})do if isPet(frame)then
  for _,indicator in pairs(G.indicators or{})do
   if indicator.name=='health-bar'then healthOnly(indicator,frame,frame.unit)
   elseif indicator.name=='alpha'then indicator:Update(frame,frame.unit)
   elseif not allowed[indicator.name]then hideIndicator(indicator,frame)end
  end
 end end
end
local function partyHeader()
 return L.groups and L.groups.party and L.groups.party[1]
end
local function styleHeader(header)
 if not petHeader(header)then return end
 if InCombatLockdown()then M.pending=true;return end
 if not active()then
  if headerScales[header]then header:SetScale(headerScales[header]);headerScales[header]=nil end
  return
 end
 if not headerScales[header]then headerScales[header]=header.GetScale and header:GetScale()or 1 end
 header:SetScale(M.scale)
 if L.layoutName==layoutName then
  local party=partyHeader()
  if party then
   header:SetOrientation(true)
   header:ClearAllPoints()
   header:SetPoint('TOPLEFT',party,'BOTTOMLEFT',0,-(L.db.profile.Spacing or 6)/M.scale)
  end
 end
end
function M.Apply()
 if not active()then return end
 if InCombatLockdown()then M.pending=true;return end
 local layout=L.layoutSettings[layoutName]
 if layout then
  local found=false
  for _,entry in ipairs(layout)do if entry.type=='partypet'then found=true end end
  if not found then
   layout[#layout+1]={type='partypet',showPlayer=true,showParty=true,showSolo=true,
    maxColumns=1,unitsPerColumn=5,sortMethod='NAME'}
   L:ReloadLayout()
  end
 end
 decorateFrames()
 for _,kind in ipairs(petKinds)do
  for _,header in ipairs(L.groups and L.groups[kind]or{})do styleHeader(header)end
 end
 if E.GridFrameStyle then E.GridFrameStyle.Refresh()end
 L:UpdateSize();M.pending=nil
end
local function initialize()
 if M.initialized then return end
 G,L=Grid2,Grid2Layout
 if not G or not L or not G.setupFunc or not L.PlaceGroup then return end
 M.initialized=true
 local register=G.RegisterIndicator
 G.RegisterIndicator=function(self,indicator,...)
  local result=register(self,indicator,...);wrapIndicator(indicator);return result
 end
 local load=G.LoadConfig
 if load then G.LoadConfig=function(self,...)
  local result=load(self,...);decorateFrames();return result
 end end
 local place=L.PlaceGroup
 L.PlaceGroup=function(self,header,...)
  place(self,header,...);styleHeader(header)
 end
 local size=L.UpdateSize
 L.UpdateSize=function(self,...)
  size(self,...)
  if not active()or self.layoutName~=layoutName then return end
  if InCombatLockdown()then M.pending=true;return end
  local party=partyHeader();local pets=self.groups and self.groups.partypet and self.groups.partypet[1]
  if not party or not pets then return end
  local spacing=self.db.profile.Spacing or 6
  self.frame:SetWidth(math.max(party:GetWidth(),pets:GetWidth()*M.scale)+spacing*2)
  self.frame:SetHeight(party:GetHeight()+pets:GetHeight()*M.scale+spacing*3)
 end
end
local driver=CreateFrame('Frame');M.driver=driver
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function()initialize();if M.initialized then M.Apply()end end)
initialize()
end

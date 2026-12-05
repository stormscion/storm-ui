-- One center readout: Ghost/Dead icons replace the native health text.
do
local E=EpochModsStormscion
local M={};E.GridReadout=M
local G
local states=setmetatable({},{__mode='k'})
local function active()
 return G and G.db and G.db.profile.__stormscionPriestCompact
end
local function pet(frame,unit)
 if E.GridPets and E.GridPets.IsPet(frame,unit)then return true end
 return type(unit)=='string'and (unit=='pet'or unit:match('^partypet%d+$')or unit:match('^raidpet%d+$'))
end
local function wrap(indicator)
 if not indicator or indicator.name~='text-center'then return end
 local state=states[indicator]or{};states[indicator]=state
 if indicator.OnUpdate and indicator.OnUpdate~=state.update then
  local native=indicator.OnUpdate
  state.update=function(self,frame,unit,...)
   native(self,frame,unit,...)
   local holder=frame[self.name];local text=holder and holder.Text
   if not text then return end
   local offline=unit and UnitIsConnected and not UnitIsConnected(unit)
   if not active()or not unit or pet(frame,unit)or(not offline and not UnitIsDeadOrGhost(unit))then
    if holder.epochStateCentered then
     if holder.epochStatePoint then text:ClearAllPoints();text:SetPoint(holder.epochStatePoint,holder.epochStateRelative,holder.epochStateRP,holder.epochStateX,holder.epochStateY)end
     holder.epochStateCentered=nil
    end
    return
   end
   local health=frame['health-bar']or frame
   local size=math.max(1,math.min(16,health:GetHeight()-2,health:GetWidth()-2))
   local path=offline and [[Interface\CharacterFrame\Disconnect-Icon]]or(UnitIsGhost(unit)and [[Interface\CharacterFrame\TemporaryPortrait-Ghost]]or [[Interface\TargetingFrame\UI-TargetingFrame-Skull]])
   -- Set after the native updater, bypassing its character-count truncation
   -- of texture markup. This replaces the same string, never adds a label.
   if not holder.epochStateCentered then
    if text.GetPoint then holder.epochStatePoint,holder.epochStateRelative,holder.epochStateRP,holder.epochStateX,holder.epochStateY=text:GetPoint()end
    text:ClearAllPoints();text:SetPoint('CENTER',health,'CENTER',0,0);holder.epochStateCentered=true
   end
   text:SetText('|T'..path..':'..size..':'..size..':0:0|t');text:Show()
  end
  indicator.OnUpdate=state.update
 end
 if indicator.UpdateDB and indicator.UpdateDB~=state.db then
  local native=indicator.UpdateDB
  state.db=function(self,...)native(self,...);wrap(self)end
  indicator.UpdateDB=state.db
 end
end
function M.Refresh(unit)
 if not active()then return end
 local indicator=G.indicators and G.indicators['text-center']
 if not indicator then return end
 for _,frame in pairs(Grid2Frame and Grid2Frame.registeredFrames or{})do
  if frame.unit and frame['text-center']and frame['text-center'].Text and (not unit or frame.unit==unit)and not pet(frame,frame.unit)then indicator:Update(frame,frame.unit)end
 end
end
function M.Apply()
 G=Grid2
 if not G or not G.RegisterIndicator then return end
 if not M.initialized then
  M.initialized=true
  local register=G.RegisterIndicator
  G.RegisterIndicator=function(self,indicator,...)
   local result=register(self,indicator,...);wrap(indicator);return result
  end
  local load=G.LoadConfig
  if load then G.LoadConfig=function(self,...)
   local result=load(self,...);M.Apply();return result
  end end
 end
 wrap(G.indicators and G.indicators['text-center']);M.Refresh()
end
local driver=CreateFrame('Frame');M.driver=driver
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','UNIT_FLAGS','UNIT_CONNECTION','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='UNIT_FLAGS'or event=='UNIT_CONNECTION'then M.Refresh(unit)else M.Apply()end
end)
M.Apply()
end

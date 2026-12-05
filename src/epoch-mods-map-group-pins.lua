-- Let Blizzard position and hit-test group members while Storm UI styles their art.
do
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local nativeAtlas=[[Interface\Minimap\PartyRaidBlips]]
local media=[[Interface\AddOns\EpochModsStormscion\Media\Maps\]]
local kinds={'Colors','Icons'}
local classes={WARRIOR=0,PALADIN=1,HUNTER=2,ROGUE=3,PRIEST=4,DEATHKNIGHT=5,SHAMAN=6,MAGE=7,WARLOCK=8,DRUID=10}
local surfaces={}
local unitCells={}
local driver=CreateFrame('Frame')
local mode,scale,raidSize,partySize,miniAtlas
local events={'PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE','PLAYER_ENTERING_WORLD','ADDON_LOADED'}
local function pinScale(value)
 return math.max(60,math.min(140,math.floor((tonumber(value)or 100)/20+.5)*20))
end
function I.GroupMapPinAtlas(kind,size)
 return kinds[kind]and media..kinds[kind]..pinScale(size)..'.tga'or nativeAtlas
end

local function restore(pin)
 if not pin.active then return end
 if pin.stock:GetAlpha()==0 then pin.stock:SetAlpha(pin.stockAlpha)end
 pin.art:Hide()
 pin.active=false
end

local function paint(surface,frame,cell)
 if not frame then return end
 local pin=surface.pins[frame]
 local stock=frame.icon
 if not cell or not stock then if pin then restore(pin)end;return end
 if not pin then
  local art=frame:CreateTexture(nil,'ARTWORK',nil,1)
  art:SetPoint('CENTER',frame,'CENTER')
  pin={stock=stock,art=art};surface.pins[frame]=pin
 elseif pin.stock~=stock then
  restore(pin);pin.stock=stock
 end
 local art=pin.art
 if pin.mode~=mode then art:SetTexture(I.GroupMapPinAtlas(mode,100));pin.mode=mode;pin.cell=nil end
 if pin.cell~=cell then
  local x,y=cell%8,math.floor(cell/8)
  art:SetTexCoord(x/8,(x+1)/8,y/4,(y+1)/4);pin.cell=cell
 end
 if pin.scale~=scale then
  local size=surface.size*scale/100
  art:SetSize(size,size);pin.scale=scale
 end
 local alpha=stock:GetAlpha()
 if not pin.active or alpha~=0 then
  pin.stockAlpha=alpha
  stock:SetAlpha(0)
 end
 -- Keep Blizzard's battleground inactivity tint.
 if stock.GetVertexColor then
  local r,g,b=stock:GetVertexColor()
  if r~=pin.red or g~=pin.green or b~=pin.blue then
   art:SetVertexColor(r,g,b);pin.red,pin.green,pin.blue=r,g,b
  end
 end
 if not pin.active then art:Show();pin.active=true end
end

local function unitCell(unit)
 local cell=unitCells[unit]
 if cell then return cell end
 local class=select(2,UnitClass(unit))
 cell=class and classes[class]
 unitCells[unit]=cell
 return cell
end

local function refresh(surface)
 local current=surface.current
 for frame in pairs(current)do current[frame]=nil end
 local raid=raidSize>0
 local names=raid and surface.raid or surface.party
 for i=1,raid and raidSize or partySize do
  local name=names[i]
  local frame=name and _G[name]
  if frame and frame:IsShown()then
   local unit
   if raid then unit=frame.unit else unit=surface.units[i]end
   local cell=unit and unitCell(unit)
   if cell then current[frame]=true;paint(surface,frame,cell)end
  end
 end
 for frame,pin in pairs(surface.pins)do if not current[frame]then restore(pin)end end
end

local function stopSurface(surface)
 if not surface.ticking then return end
 surface.driver:SetScript('OnUpdate',nil)
 surface.ticking=nil
 for _,pin in pairs(surface.pins)do restore(pin)end
end
local function syncSurface(surface)
 if not(mode and (raidSize>0 or partySize>0)and surface.map:IsVisible())then
  stopSurface(surface)
  return
 end
 surface.elapsed=0
 if not surface.ticking then
  surface.driver:SetScript('OnUpdate',surface.tick)
  surface.ticking=true
 end
 refresh(surface)
end
local function attach(map,prefix,size)
 if not map or surfaces[map]then return end
 local raid,party={},{}
 for i=1,40 do raid[i]=prefix..'Raid'..i end
 for i=1,4 do party[i]=prefix..'Party'..i end
 local surface={map=map,raid=raid,party=party,units={'party1','party2','party3','party4'},
  size=size,pins={},current={},driver=CreateFrame('Frame',nil,map)}
 surface.tick=function(_,elapsed)
  local accumulated=surface.elapsed+elapsed
  if accumulated<.15 then surface.elapsed=accumulated;return end
  surface.elapsed=0
  refresh(surface)
 end
 surfaces[map]=surface
 map:HookScript('OnShow',function()syncSurface(surface)end)
 map:HookScript('OnHide',function()stopSurface(surface)end)
end

local function roster()
 for unit in pairs(unitCells)do unitCells[unit]=nil end
 raidSize=GetNumRaidMembers and GetNumRaidMembers()or 0
 partySize=GetNumPartyMembers and GetNumPartyMembers()or 0
 for _,surface in pairs(surfaces)do syncSurface(surface)end
end

local function applyMini()
 if not Minimap or not Minimap.SetClassBlipTexture then return end
 local wanted=mode and I.GroupMapPinAtlas(mode,scale)
 if wanted==miniAtlas then driver:UnregisterEvent('PLAYER_REGEN_ENABLED');return end
 if InCombatLockdown()and Minimap.IsProtected and Minimap:IsProtected()then
  driver:RegisterEvent('PLAYER_REGEN_ENABLED');return
 end
 driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
 Minimap:SetClassBlipTexture(wanted or nativeAtlas)
 miniAtlas=wanted
end

local function apply()
 local selected=C.Get('interface','groupMapPins.mode',1)
 local wanted=E.ModuleEnabled('minimapControls')and kinds[selected]and selected or nil
 local previous=mode
 mode=wanted
 scale=pinScale(C.Get('interface','groupMapPins.scale',100))
 if mode then
  if not previous then
   for _,event in ipairs(events)do driver:RegisterEvent(event)end
   attach(WorldMapButton,'WorldMap',20)
   attach(BattlefieldMinimap,'BattlefieldMinimap',18)
  end
  roster()
 elseif previous then
  for _,event in ipairs(events)do driver:UnregisterEvent(event)end
  for unit in pairs(unitCells)do unitCells[unit]=nil end
  for _,surface in pairs(surfaces)do stopSurface(surface)end
 end
 applyMini()
end

driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event,addon)
 if event=='PLAYER_LOGIN'then self:UnregisterEvent(event);apply()
 elseif event=='PLAYER_REGEN_ENABLED'then self:UnregisterEvent(event);applyMini()
 elseif mode then
  if event=='ADDON_LOADED'then
   if addon~='Blizzard_BattlefieldMinimap'then return end
   attach(BattlefieldMinimap,'BattlefieldMinimap',18)
  end
  roster()
 end
end)
if I.RegisterSurfaceApply then I.RegisterSurfaceApply('minimapControls',apply)
else
 local applyInterface=I.ApplySettings
 I.ApplySettings=function(...)applyInterface(...);apply()end
end
function I.ResetGroupMapPins()C.Set('interface','groupMapPins',{});apply()end
local fields={
 {key='groupMapPins.mode',label='Party and raid pins',type='select',default=1,
  options={'Class colors','Class icons','Blizzard'},tooltip='Changes party and raid markers on the minimap, world map and zone map.'},
 {key='groupMapPins.scale',label='Pin scale (%)',type='range',min=60,max=140,step=20,default=100,
  visibleWhen={key='groupMapPins.mode',notEquals=3}},
 {type='action',label='Reset group map pins',method='ResetGroupMapPins'},
}
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='minimapGroupPins',title='Group map pins',fields=fields}
end


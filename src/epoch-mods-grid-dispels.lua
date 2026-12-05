-- Retained Grid2 status compatibility; no character imports or account tasks.
do
local M={}
local function gridDispels()
 local G=Grid2;if not G or not G.setupFunc or G.setupFunc['storm-druid-dispels']then return end
 G.setupFunc['storm-druid-dispels']=function(key,dbx)
  local native=G.setupFunc['priest-dispellable'];if not native then return end
  local s=native(key,dbx)
  local colors={Poison={r=.18,g=.8,b=.25,a=1},Curse={r=.65,g=.3,b=.85,a=1}}
  local function read(unit)
   local r=s.records[unit];if r then return r end
   r={n=0,textures={},counts={},expirations={},durations={},colors={},indices={},missing={}};s.records[unit]=r
   if UnitIsDeadOrGhost(unit)then return r end
   for index=1,80 do local name,_,icon,count,kind,duration,expiration=UnitDebuff(unit,index,'RAID');if not name then break end
    if colors[kind]then local i=r.n+1;r.n=i;r.textures[i]=icon;r.counts[i]=count or 1;r.expirations[i]=expiration or 0;r.durations[i]=duration or 0;r.colors[i]=colors[kind];r.indices[i]=index;r.missing[i]=false end
   end
   return r
  end
  s.IsActive=function(_,unit)return read(unit).n>0 end
  s.GetIcons=function(_,unit,max)local r=read(unit);return math.min(r.n,max),r.textures,r.counts,r.expirations,r.durations,r.colors end
  s.GetIcon=function(_,unit)return read(unit).textures[1]end
  s.GetColor=function(_,unit)local r=read(unit);local c=r.colors[1]or dbx.color1;return c.r,c.g,c.b,c.a end
  return s
 end
end
local function gridOptions()
 local O=Grid2Options;if not O or M.optionsRegistered then return end
 O:RegisterStatusOptions('storm-druid-dispels','debuff',function(options,status,args)options:MakeStatusStandardOptions(status,args)end,{title='Removable Curse / Poison'})
 M.optionsRegistered=true
end
gridDispels()
local function ensureGrid()
 local G=Grid2
 if not G or not G.db or not G.db.profile.__stormscionDruidCompact or not G.setupFunc['priest-dispellable']then return end
 if not(G.statuses and G.statuses['priest-dispellable'])and not InCombatLockdown()then G:LoadConfig()end
end

local driver=CreateFrame('Frame')
for _,event in ipairs({'ADDON_LOADED','PLAYER_LOGIN','PLAYER_REGEN_ENABLED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function()gridDispels();gridOptions();ensureGrid()end)
gridOptions()
end

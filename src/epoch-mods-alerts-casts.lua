do
local E=EpochModsStormscion
local A=E.Alerts
-- The spell's localized name covers its ranks and server-specific spell IDs.
local resurrectionSpells={20484,50769,2006,7328,2008}
local castEvents={'UNIT_SPELLCAST_SENT','UNIT_SPELLCAST_START','UNIT_SPELLCAST_SUCCEEDED',
 'UNIT_SPELLCAST_FAILED','UNIT_SPELLCAST_INTERRUPTED'}
local byName,byID={},{}
local targetMemory=20
local corpseLabel='^'..(CORPSE_TOOLTIP or 'Corpse of %s'):gsub('(%W)','%%%1'):gsub('%%%%s','(.+)')..'$'

local function knownName(name)
 if type(name)~='string'then return end
 name=name:match('^%s*(.-)%s*$')
 if name~='' and name~=UNKNOWN and name~=UNKNOWNOBJECT and name:lower()~='unknown'then return name end
end

local function resurrectionTarget(target)
 local name=knownName(target)
 if name then
  name=knownName(name:match(corpseLabel)or name)
  if name then return name end
 end
 -- Released corpses can have a tooltip even when the spell event has no unit name.
 local title=GameTooltipTextLeft1
 if title and title:IsVisible()then
  local text=title:GetText()
  if text then return knownName(text:match(corpseLabel)) end
 end
end

function A.ClassCastSpells()
 local preset=E.ClassBaseline and E.ClassBaseline()
 return preset and preset.announcements or {}
end

function A.ConfigureCastAnnouncements()
 local previous=byName
 byName,byID={},{}
 local cfg=A.cfg and A.cfg.casts
 if cfg and E.ModuleEnabled('alerts')and not A.failed and not A.waiting then
  local function add(id,resurrection,targeted)
   if not id or id<1 or id>2147483647 then return end
   local name=GetSpellInfo(id)
   if not name then return end
   local rule=byName[name]
   if not rule then
    rule=previous[name]
    if not rule or rule.resurrection~=resurrection then rule={}end
    rule.name,rule.resurrection,rule.targeted=name,resurrection,targeted
    byName[name]=rule
   end
   byID[id]=rule
  end
  if cfg.resurrections then
   for _,id in ipairs(resurrectionSpells)do add(id,true,true)end
  end
  if cfg.utility then
   local presets=type(cfg.presets)=='table'and cfg.presets or {}
   for _,spell in ipairs(A.ClassCastSpells())do
    if presets[tostring(spell[1])]~=false then add(spell[1],false,spell[2])end
   end
   local count=0
   for token in tostring(cfg.spellIds):gmatch('%d+')do
    if count==24 then break end
    add(tonumber(token),false,true);count=count+1
   end
  end
 end
 local watched=next(byName)~=nil
 if watched and not next(previous)then A.legacyDirty=true end
 for _,event in ipairs(castEvents)do
  if watched then A.driver:RegisterEvent(event)else A.driver:UnregisterEvent(event)end
 end
end

local function resolve(event,name,rank,line,id)
 if event=='UNIT_SPELLCAST_SENT'then
  if type(line)=='number'then return byID[line]or byName[GetSpellInfo(line)],nil,name end
  return byName[name],nil,line
 end
 if type(rank)=='number'then
  return byID[rank]or byName[GetSpellInfo(rank)],name
 end
 return byID[id]or byName[name],line~=0 and line or nil
end

function A.ReplacesLegacyCast(event,unit,...)
 if unit~='player'or not E.ModuleEnabled('alerts')or not next(byName)then return false end
 if event~='UNIT_SPELLCAST_SENT'and event~='UNIT_SPELLCAST_START'and event~='UNIT_SPELLCAST_SUCCEEDED'then return false end
 return resolve(event,...)~=nil
end

local function announce(rule,target,preview)
 local cfg=A.cfg.casts
 local channel=preview and 'LOCAL'or A.Channel(cfg.channel)
 if channel~='PARTY'and channel~='RAID'and channel~='LOCAL'then return end
 local message=rule.resurrection and cfg.resurrectionMessage or cfg.utilityMessage
 target=target or (rule.resurrection and 'a fallen ally'or '')
 A.Send(channel,A.Format(message,{spell=rule.name,ability=rule.name,target=target,
  onTarget=target~=''and (' on '..target)or ''},false),preview)
end

function A.OnCastAnnouncement(event,unit,...)
 if unit~='player'or A.previewUntil or not next(byName)or not E.ModuleEnabled('alerts')then return end
 local rule,line,target=resolve(event,...)
 if not rule then return end
 local now=GetTime()
 if event=='UNIT_SPELLCAST_SENT'then
  if rule.resurrection then
   rule.target=resurrectionTarget(target)
  else
   rule.target=rule.targeted and type(target)=='string'and target~=''and target or nil
  end
  rule.sentAt=rule.target and now or nil
  return
 end
 local sameCast=rule.started and now-rule.started<targetMemory and (not line or not rule.line or line==rule.line)
 if event=='UNIT_SPELLCAST_START'then
  if not rule.resurrection or sameCast then return end
  rule.started,rule.line=now,line
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'then
  rule.started,rule.line=nil,nil
  if sameCast then return end
 else
  if sameCast then rule.started,rule.line=nil,nil end
  rule.target,rule.sentAt=nil,nil
  return
 end
 target=rule.sentAt and now-rule.sentAt<targetMemory and rule.target or nil
 rule.target,rule.sentAt=nil,nil
 announce(rule,target,false)
end

function A.PreviewCastAnnouncements()
 local seenResurrection,seenUtility
 for _,rule in pairs(byName)do
  if rule.resurrection and not seenResurrection then
   seenResurrection=true;announce(rule,'Party member',true)
  elseif not rule.resurrection and not seenUtility then
   seenUtility=true;announce(rule,rule.targeted and 'Party member'or nil,true)
  end
  if seenResurrection and seenUtility then break end
 end
end
end

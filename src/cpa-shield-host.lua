local E=EpochModsStormscion
local R=E and E.Resources
if not R then return end
local S={};R.Shield=S;E.ResourceShield=S
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local defaults={enabled=true,displayMode=1,shellThickness=15,stackedReadout=true,attach=1,outside=false,width=28,height=11.25,gap=18,opacity=100,
 segmentStyle='rounded',meterColor={1,192/255,0},textColor={1,.91,.43},textFontSize=16,textOutline='thick',textX=0,textY=0,
 hideText=false,abbreviated=false,flashExpiringShield=true,weakenedSoulVisual=true,shieldDurationVisual=true,weakenedSoulColor={190/255,89/255,68/255}}
if E.Profiles then E.Profiles.RegisterDefaults('resources',{shield=defaults})end
local function migrateWarning(s)
 if not s then return end
 if s.flashExpiringShield==nil and s.flashExpiringText~=nil then s.flashExpiringShield=s.flashExpiringText end
 s.flashExpiringText=nil
end
local function settings()
 local db=E.Settings('resources')
 if not db.shield then
  db.shield={}
  db.shield.enabled=true;db.shield.attach=1;db.shield.outside=false
  db.shield.width=28;db.shield.height=11.25;db.shield.gap=18;db.shield.opacity=100-(tonumber(db.shield.transparency)or 0)
  db.shield.locked=true;db.shield.weakenedSoulVisual=true;db.shield.shieldDurationVisual=true
 end
 local s=db.shield
 migrateWarning(s)
 -- Both retired extension (2) and old shell (3) become the sole merged mode.
 if s.displayMode==3 then s.displayMode=2 end
 s.standalone=nil -- retired with the separate addon; keep visual preferences
 local profile=EpochModsStormscionDB and EpochModsStormscionDB.defaultProfile
 if profile and profile.resources then migrateWarning(profile.resources.shield)end
 if profile and profile.resources and profile.resources.shield then profile.resources.shield.standalone=nil end
 for k,v in pairs(defaults)do if s[k]==nil then s[k]=clone(v)end end
 s.textInherit=db.statusTextInherit~=false
 if not s.amberDefaultsV1 then
  local c=s.meterColor
  if c and math.abs(c[1]-1)<.001 and math.abs(c[2]-.91)<.001 and math.abs(c[3]-.43)<.001 then s.meterColor={1,192/255,0}end
  s.amberDefaultsV1=true
 end
 S.config=s;return s,db
end
S.GetSettings=settings
function S.Suspend()
 local ns=S.engine
 if not ns or ns.suspended or not ns.SetSuspended then return end
 if ns.ResetVisual then ns.ResetVisual()end
 ns.SetSuspended(true)
end
function S.IsActive()return S.engine and S.engine.phase=='loaded'and not S.engine.suspended and not S.error or false end
function S.Apply()
 local cfg,db=settings()
 -- Shared lane geometry needs complete defaults on every class, even though
 -- the priest tracking engine itself must remain unloaded elsewhere.
 if select(2,UnitClass('player'))~='PRIEST'then S.Suspend();S.status='Priest only';return end
 if not db.enabled or not cfg.enabled then S.Suspend();S.status='Disabled';return end
 if R.IsDisplaySuspended()then
  S.Suspend();S.status=R.IsLayoutSuspended()and'Hidden by layout'or'Hidden while dead';return
 end
 local anchor=R.meters[cfg.attach==2 and'mana'or'health']
 if not anchor or not anchor.geometry then return end
 if not E.CreateShieldEngine and InCombatLockdown()then S.pendingLoad=true;return end
 S.pendingLoad=nil
 local ok,err=pcall(function()
  if not S.engine then
   if not E.CreateShieldEngine then LoadAddOn('StormUIShieldRuntime')end
   assert(E.CreateShieldEngine,'Storm UI - Shield Runtime is unavailable')
   S.engine=E.CreateShieldEngine(cfg,function(ns)
    S.engine=ns
    ns.ResourceColor=function()return S.Color()end
    ns.ResourceReadoutColor=function()return R.MeterReadoutColor('shield',S.config)end
   end)
  end
  local ns=S.engine;assert(ns.phase=="loaded",ns.startupError or"Shield initialization failed");local resumed=ns.suspended
  ns.SetSuspended(false)
  if resumed then ns.ResetTracking()end
  ns.externalTimers=R.TimerLanes and R.TimerLanes.enabled or false
  ns.fontPath=E.GetUIFontPath and E.GetUIFontPath()
  local g=anchor.geometry
  local direction=g.offset>=0 and -1 or 1;if cfg.outside then direction=-direction end
  local gap=cfg.gap
  if db.lanes and db.lanes.enabled then
   local c=db.lanes;local l=R.TimerLanes
   local w=l and l.WidthFor and l.WidthFor(c.sharedSource,c.sharedItems,c)
   if not w then w=c.sharedSource==2 and(tonumber(c.castWidth)or 6)or((c.sharedSource==9 or c.sharedSource==10)and(tonumber(c.swingWidth)or 10)or(tonumber(c.width)or 4))end
   gap=math.max(gap,w+2*(tonumber(c.gap)or 6))
   if l and l.ResolveShieldGap then gap=math.max(gap,l.ResolveShieldGap(c,db))end
  end
  local offset=g.offset+direction*((db[cfg.attach==2 and'mana'or'health'].width+cfg.width)/2+gap)
  local count=R.SegmentCount(db.segmentCount)
  if db.segmentCount==0 and cfg.displayMode==1 then
   local meter=S.continuous
   if not meter then meter={visual=ns.pillRoot,root=ns.visualRoot,kind=anchor.kind};S.continuous=meter end
   meter.kind=anchor.kind
   meter.geometry={offset=0,spacing=g.spacing,curvature=g.curvature,mirror=g.mirror,horizontal=g.horizontal}
   meter.continuousPadding=cfg.height*.375
   ns.Continuous=function(fraction)
    R.DrawContinuousMeter(meter,'shield',cfg.width*.91,S.Color(),0,math.min(1,fraction),0,1)
   end
  else
   ns.Continuous=nil
   if S.continuous then R.ClearContinuousMeter(S.continuous,'shield')end
  end
  ns.ApplyVisual(cfg.width,cfg.height*math.min(1,19/(count-1)),g.spacing,g.curvature*g.mirror,g.horizontal,anchor.root,
   g.horizontal and 0 or offset,g.horizontal and -offset or 0,anchor.root:GetScale(),count)
 end)
 if not ok then S.Suspend();S.status='Shield unavailable: '..tostring(err);S.error=tostring(err);E.Print('Shield integration: '..S.status)
 else S.error=nil;S.status=S.engine.label or'Integrated PSV'end
end
function S.Color()
 local cfg=S.config or settings()
 return R.AuraColors and R.AuraColors.Color('shield',cfg.meterColor)or cfg.meterColor
end
function S.RefreshColor()
 if S.IsActive()and S.engine.RefreshColors then S.engine.RefreshColors()end
 if S.IsActive()and S.engine.Continuous and S.continuous.ribbons then
  local stroke=S.continuous.ribbons.shield
  if stroke then S.engine.Continuous(stroke.gate:GetValue())end
 end
 if R.MergedShield and R.MergedShield.RefreshColor then R.MergedShield.RefreshColor()end
end
local originalApply=R.ApplySettings
R.ApplySettings=function(...)
 local ok,message=originalApply(...)
 if ok~=false then S.Apply()end
 return ok,message
end
R.Apply=R.ApplySettings
local originalPreview=R.Preview
R.Preview=function(...)
 local result=originalPreview(...)
 if S.engine and not S.engine.suspended then S.engine.Preview(result==true)end
 return result
end
local oldStatus=R.GetStatus
R.GetStatus=function()return(oldStatus and oldStatus()or'')..' | Shield: '..tostring(S.status or'initializing')end
local schema=E.CPA.schemas.resources
local section={id='shield',title='Power Word: Shield',fields={}}
local function add(key,label,kind,min,max,step,options)
 section.fields[#section.fields+1]={key='shield.'..key,label=label,type=kind or'toggle',min=min,max=max,step=step,options=options}
end
add('enabled','Enable shield module')
add('displayMode','Shield layout','select',nil,nil,nil,{'Separate shield curve','Merged: shield shell'})
add('shellThickness','Shell thickness (% of pill height)','range',5,50,1)
section.fields[#section.fields].visibleWhen={key='shield.displayMode',equals=2}
section.fields[#section.fields].tooltip='Gold rim around green HP. At 50%, gold fully covers the protected portion of the pill. Empty HP beneath a shield stays solid gold. Default shell thickness: 15%.'
add('attach','Attach shield to','select',nil,nil,nil,{'Health','Mana'})
add('outside','Place on outer side')
add('gap','Distance from attached meter','range',8,80,1)
add('opacity','Shield opacity (%)','range',0,100,5)
add('width','Segment width','range',8,60,1)
add('height','Segment height','range',3,24,.25)
add('segmentStyle','Segment style','select',nil,nil,nil,{rounded='Rounded pills',chevron='Soft chevrons',curved='Curved rectangles'})
add('meterColor','Shield color','color')
add('weakenedSoulVisual','Show Weakened Soul duration')
add('shieldDurationVisual','Show shield duration')
add('weakenedSoulColor','Weakened Soul color','color')
add('hideText','Hide shield readout')
add('flashExpiringShield','Flash shield below 5 seconds')
add('abbreviated','Abbreviated shield value')
add('textFontSize','Readout font size','range',8,32,1)
add('textOutline','Readout outline','select',nil,nil,nil,{none='None',outline='Outline',thick='Thick outline'})
add('textX','Readout X','range',-100,100,1)
add('textY','Readout Y','range',-100,100,1)
for _,f in ipairs(section.fields)do
 if f.key=='shield.attach'or f.key=='shield.outside'or f.key=='shield.gap'or f.key=='shield.width'or f.key=='shield.height'or f.key=='shield.segmentStyle'or f.key=='shield.textX'or f.key=='shield.textY'or f.key=='shield.textFontSize'or f.key=='shield.textOutline'then
  f.visibleWhen={key='shield.displayMode',equals=1}
 end
end
table.insert(schema.sections,3,section)

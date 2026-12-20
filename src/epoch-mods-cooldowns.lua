-- Scoped original-335 cooldown numbers. No global widget/metatable replacement.
do
local E=EpochModsStormscion
local D={records={},active={},hooks={},loggedIn=false,generation=0};E.Cooldowns=D
local defaults={enabled=true,text=true,textSize=18,fit=true,decimals=true,format=1,swipe=true,swipeOpacity=70,
 actionReadyFlash=true,flash=true,warning=30,colorByExpiry=true,soonColor={1,.22,.18},shortColor={1,.82,.18},longColor={1,1,1}}
D.surfaces={
 {id='actions',title='Action bars',text=true},
 {id='equipment',title='Equipment and Gear Rack',text=true},
 {id='trinkets',title='Trinket Mode',text=true},
 {id='rings',title='Radial Rings',text=true},
 {id='nativeAuras',title='Blizzard player auras'},
 {id='playerBuffs',title='Player buffs',flash=true},
 {id='playerDebuffs',title='Player debuffs',flash=true},
 {id='nameplates',title='Nameplate auras',text=true,combat=true},
 {id='groupBuffs',title='Party and raid buffs',text=true},
 {id='groupFrames',title='Party and raid debuffs',text=true},
}
D.defaults=defaults
local function copy(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=copy(x)end;return t end
local function merge(t,s)for k,v in pairs(s)do if t[k]==nil then t[k]=copy(v)elseif type(v)=='table'and type(t[k])=='table'then merge(t[k],v)end end end
local function migrate(s)
 local a,n=E.Settings('auras')or{},E.Settings('nameplates')or{}
 local i,t=E.Settings('interface')or{},E.Settings('itemrack')or{}
 local enabled=s.enabled~=false
 if s.swipeOpacity==nil then s.swipeOpacity=100 end
 if s.swipe==nil then s.swipe=true end
 if s.text==nil then s.text=true end
 local function override(id,key,value)
  local all=s.surfaces or {};s.surfaces=all
  local surface=all[id] or {};all[id]=surface
  if surface[key]==nil then surface[key]=value end
 end
 local function flag(scope,key,value,default)
  if value~=default then override(scope,key,value and 2 or 3)end
 end
 if s.actions==false then override('actions','text',3);override('rings','text',3)end
 if s.equipment==false then override('equipment','text',3)end
 flag('trinkets','text',t.showText~=false,s.text)
 flag('nativeAuras','swipe',i.stockAuraSwipes==true,s.swipe)
 flag('groupFrames','swipe',true,s.swipe)
 if s.text then override('groupFrames','text',3)end
 if s.swipeOpacity~=100 then override('groupFrames','customOpacity',true);override('groupFrames','opacity',100)end
 local nameplateText=s.nameplates
 if nameplateText==nil or not enabled then nameplateText=n.priestHideNameplateNumbers==false end
 if (enabled and not s.text) or not nameplateText then override('nameplates','text',4)
 else flag('nameplates','text',true,s.text)end
 local nameplateSwipe=s.npSwipe
 if nameplateSwipe==nil then nameplateSwipe=n.npSwipe~=false end
 flag('nameplates','swipe',nameplateSwipe,s.swipe)
 for _,spec in ipairs({{'playerBuffs','Buff','Buffs'},{'playerDebuffs','Debuff','Debuffs'}})do
  local id,kind,plural=unpack(spec)
  flag(id,'swipe',not a['hide'..kind..'Swipe'],s.swipe)
  flag(id,'flash',a['flash'..plural]~=false,true)
 end
 if a.expiryWarningPercent~=nil then s.warning=a.expiryWarningPercent end
 if not enabled and s.swipeOpacity~=100 then
  for _,id in ipairs({'nativeAuras','playerBuffs','playerDebuffs','nameplates','trinkets'})do override(id,'customOpacity',true);override(id,'opacity',100)end
 end
 if not enabled then flag('trinkets','swipe',true,s.swipe)end
 s.iconTimerPolicyVersion=1
end
function D.Settings()
 local s=E.Settings('cooldowns')
 if not s.iconTimerPolicyVersion then migrate(s)end
 if s.iconTimerPolicyVersion==1 then
  local surfaces=s.surfaces
  if surfaces and surfaces.groupBuffs==nil and type(surfaces.groupFrames)=='table'then
   surfaces.groupBuffs=copy(surfaces.groupFrames)
  end
  s.iconTimerPolicyVersion=2
 end
 merge(s,defaults)
 return s
end
-- Preserve the legacy opacity until a profile selects the new defaults.
if E.Profiles then local d=copy(defaults);d.swipeOpacity=100;E.Profiles.RegisterDefaults('cooldowns',d)end

local function setting(value,shared)
 if value==2 then return true end
 if value==3 or value==4 then return false end
 return not not shared
end
local function same(a,b)
 return a and a.swipe==b.swipe and a.alpha==b.alpha and a.text==b.text and a.combatText==b.combatText
  and a.flash==b.flash and a.warning==b.warning
end
local function clamp(value,lo,hi,fallback)
 return math.max(lo,math.min(hi,tonumber(value)or fallback))
end
local function sharedSetting(cfg,key)
 local value=cfg[key]
 if value==nil then return defaults[key]end
 return value
end
local function surfacePolicy(cfg,surface,alpha,warning)
 local override=cfg.surfaces and cfg.surfaces[surface.id]
 if type(override)~='table'then override=nil end
 local swipe=setting(override and override.swipe,sharedSetting(cfg,'swipe'))
 local opacity=tonumber(override and override.customOpacity and override.opacity or nil)
 if opacity and opacity>=0 then opacity=clamp(opacity,0,100,0)/100 else opacity=alpha end
 local mode=override and override.text
 return {swipe=swipe,alpha=swipe and opacity or 0,
  text=surface.text and setting(mode,sharedSetting(cfg,'text'))or false,
  combatText=surface.combat and mode==4 or false,
  flash=surface.flash and setting(override and override.flash,sharedSetting(cfg,'flash'))or false,
  warning=surface.flash and warning or 0}
end
function D.ConfiguredPolicy(scope,cfg)
 cfg=cfg or defaults
 for _,surface in ipairs(D.surfaces)do
  if surface.id==scope then
   return surfacePolicy(cfg,surface,clamp(cfg.swipeOpacity,0,100,70)/100,clamp(cfg.warning,1,100,30)/100)
  end
 end
end
function D.CompilePolicy(cfg)
 local policies,changes={},{}
 local alpha=clamp(cfg.swipeOpacity,0,100,70)/100
 local warning=clamp(cfg.warning,1,100,30)/100
 for _,surface in ipairs(D.surfaces)do
  local id=surface.id
  local rule=surfacePolicy(cfg,surface,alpha,warning)
  local prior=D.policies and D.policies[id]
  if same(prior,rule)then policies[id]=prior else policies[id]=rule;changes[id]=true end
 end
 D.policies=policies
 return changes
end
function D.Policy(scope)
 if not D.policies then D.cfg=D.cfg or D.Settings();D.CompilePolicy(D.cfg)end
 return D.policies[scope]
end
E.CPA.modules.cooldowns=D
local function enabled()return D.cfg and D.cfg.enabled~=false and not D.failed end
D.Enabled=enabled
function D.SwipeOpacity(action)
 if D.cfg and D.cfg.enabled~=false then
  if action and D.cfg.swipe==false then return 0 end
  return (D.cfg.swipeOpacity or 100)/100
 end
 return 1
end
local function visible(f)return f and(f.IsVisible and f:IsVisible()or(not f.IsVisible and f:IsShown()))end
local function plane(cd)local s=cd._Swipe;return s and s.Parent==cd and s or cd end
local function level(r)
 if not r.host then return end
 local v=r.cd:GetFrameLevel()+2;if r.level~=v then r.host:SetFrameLevel(v);r.level=v end
end
local function retire(r)
 D.active[r]=nil;r.nextDraw=nil
 if r.host and r.host:IsShown()then r.host:Hide()end
end
local function restore(r)
 retire(r)
 if not r.owned then return end
 r.writing=true
 local target=plane(r.cd);local alpha=r.castSuppress and 0 or (r.baseAlpha or 1)
 if target:GetAlpha()~=alpha then target:SetAlpha(alpha)end
 if r.oldText and r.oldText:GetAlpha()~=(r.oldAlpha or 1)then r.oldText:SetAlpha(r.oldAlpha or 1)end
 r.cd.noCooldownCount=r.oldNoCount;r.writing=false;r.owned=false
end
local function style(r)
 if not enabled()or r.excluded then return end
 if not r.owned then r.oldNoCount=r.cd.noCooldownCount;r.owned=true end
 local target=plane(r.cd)
 if target~=r.target then r.target=target end
 local alpha=(r.baseAlpha or 1)*D.Policy(r.scope).alpha
 if r.castSuppress or r.cd.stormOwnedSwipe then alpha=0 end
 r.writing=true
 if target:GetAlpha()~=alpha then target:SetAlpha(alpha)end
 if r.oldText and r.oldText:GetAlpha()~=0 then r.oldText:SetAlpha(0)end
 r.cd.noCooldownCount=true;r.writing=false
end
function D.SetActionSwipeSuppressed(cd,suppressed)
 local r=D.records[cd]
 if not r or r.scope~='actions' or r.excluded or (suppressed and not enabled()) then return false end
 if r.castSuppress~=suppressed then
  r.castSuppress=suppressed
  if enabled()then style(r)
  elseif not suppressed and plane(cd):GetAlpha()==0 then
   r.writing=true;plane(cd):SetAlpha(r.baseAlpha or 1);r.writing=false
  end
 end
 return true
end
local function hookAlpha(r)
 -- ClassicAPI can replace this instance method when creating its swipe proxy.
 if r.alphaMethod~=r.cd.SetAlpha then
  local redirected=plane(r.cd)~=r.cd
  hooksecurefunc(r.cd,'SetAlpha',function(self)
   if self~=r.cd or r.writing then return end
   -- A captured pre-proxy native method is also used to hide the original
   -- cooldown and play its ready bling. It is not a requested swipe alpha.
   if not redirected and plane(self)~=self then return end
   r.baseAlpha=plane(self):GetAlpha();if enabled()then style(r)end
  end)
  r.alphaMethod=r.cd.SetAlpha
 end
end
local function host(r)
 if r.host then return true end
 if r.scope~='nameplates'and not r.preview and InCombatLockdown()then D.pending=true;return false end
 local f=CreateFrame('Frame',nil,r.button);r.host=f;f:SetAllPoints(r.cd);f:EnableMouse(false)
 r.label=f:CreateFontString(nil,'OVERLAY');r.label:SetPoint('CENTER',f,'CENTER',0,0);r.label:SetJustifyH('CENTER');f:Hide();level(r);return true
end
function D.Format(remaining)
 if not D.cfg then D.Policy('actions')end
 if remaining<3 and D.cfg.decimals then return string.format('%.1f',math.max(0,remaining))end
 local seconds=math.ceil(remaining-.00001)
 if D.cfg.format==2 and seconds>=60 then return string.format('%d:%02d',math.floor(seconds/60),seconds%60)end
 if seconds<60 then return tostring(seconds)end
 if seconds<3600 then return math.ceil(seconds/60)..'m'end
 if seconds<86400 then return math.ceil(seconds/3600)..'h'end
 return math.ceil(seconds/86400)..'d'
end
local plainColor={1,1,1}
function D.CountdownColor(remaining,cfg)
 cfg=cfg or D.cfg or defaults
 if cfg.colorByExpiry==false or not remaining then return plainColor end
 local key=remaining<=5 and 'soonColor' or remaining<=60 and 'shortColor' or 'longColor'
 return cfg[key] or defaults[key]
end
function D.SetCountdownColor(label,remaining)
 local color=D.CountdownColor(remaining)
 local r,g,b=color[1],color[2],color[3]
 if label.timerRed~=r or label.timerGreen~=g or label.timerBlue~=b then
  label:SetTextColor(r,g,b,1)
  label.timerRed,label.timerGreen,label.timerBlue=r,g,b
 end
end
local function paint(r,now)
 if not enabled()or r.excluded or not D.Policy(r.scope).text or not visible(r.button)or not r.cd:IsShown()then retire(r);return end
 local remaining=r.pausedRemaining or(r.expires-now)
 if r.globalRecovery or (r.scope~='nameplates'and r.duration<=1.5)or remaining<=0 then retire(r);return end
 if not host(r)then return end
 level(r)
 local text=D.Format(remaining);local size=D.cfg.textSize
 if D.cfg.fit then size=math.max(6,math.min(size,r.button:GetHeight()*.7,r.button:GetWidth()/math.max(1,#text*.62)))end
 size=math.floor(size+.5)
 if r.fontGeneration~=D.generation or r.fontSize~=size then r.label:SetFont(E.GetUIFontPath(),size,'OUTLINE');r.fontGeneration=D.generation;r.fontSize=size end
 if r.text~=text then r.label:SetText(text);r.text=text end
 D.SetCountdownColor(r.label,remaining)
 if not r.host:IsShown()then r.host:Show()end
 if r.pausedRemaining then D.active[r]=nil;r.nextDraw=nil;return end
 local quantum=remaining<3 and D.cfg.decimals and .1 or(D.cfg.format==1 and(remaining>86400 and 86400 or remaining>3600 and 3600 or remaining>60 and 60)or 1)
 local step=remaining%quantum;if step<.01 then step=quantum end
 step=math.min(step,remaining>60 and remaining-60 or remaining>5 and remaining-5 or remaining>3 and remaining-3 or remaining)
 r.nextDraw=now+step;D.active[r]=true
 D.nextScan=math.min(D.nextScan or now+.20,r.nextDraw)
 D.Wake()
end
function D.Capture(r,start,duration,enable)
 if not D.loggedIn or not enabled()then return end
 local now=GetTime();start=tonumber(start)or 0;duration=tonumber(duration)or 0
 if r.cd._PauseDuration and duration>=100000 then
  r.pausedRemaining=math.max(0,r.cd._PauseDuration-(r.cd._PauseElapsed or 0));start=now;duration=r.pausedRemaining
 else r.pausedRemaining=nil end
 if enable==0 or duration<=0 or start<0 or start+duration<=now then start=0;duration=0 end
 r.start=start;r.duration=duration;r.expires=start+duration
 hookAlpha(r);style(r)
 if enabled()and not r.excluded then paint(r,now)else restore(r)end
end
local function register(button,cd,scope,oldText,preview)
 if not button or not cd then return end
 local r=D.records[cd];if r then return r end
 if scope~='nameplates'and not preview and InCombatLockdown()then D.pending=true;return end
 r={button=button,cd=cd,scope=scope,start=0,duration=0,expires=0,oldText=oldText,oldNoCount=cd.noCooldownCount,preview=preview,
  target=plane(cd),baseAlpha=plane(cd):GetAlpha(),oldAlpha=oldText and oldText:GetAlpha()or nil}
 D.records[cd]=r;hookAlpha(r)
 hooksecurefunc(cd,'SetCooldown',function(_,start,duration)if enabled()then D.Capture(r,start,duration)end end)
 if cd.SetSwipeTexture then hooksecurefunc(cd,'SetSwipeTexture',function()if enabled()then hookAlpha(r);style(r)end end)end
 cd:HookScript('OnHide',function()retire(r)end)
 cd:HookScript('OnShow',function()if enabled()then style(r);paint(r,GetTime())end end)
 button:HookScript('OnHide',function()retire(r)end)
 button:HookScript('OnShow',function()if enabled()then style(r);paint(r,GetTime())end end)
 if oldText then hooksecurefunc(oldText,'SetAlpha',function(self,value)if not r.writing then r.oldAlpha=value;if enabled()then style(r)end end end)end
 if scope~='nameplates'and enabled()then host(r)end
 return r
end
function D.HandleNameplate(icon,start,duration,now,swipeScale,localText)
 if not D.loggedIn or not enabled()then return false end
 local r=register(icon,icon.cooldown,'nameplates',nil);if not r then return false end
 r.baseAlpha=duration>0 and not icon.cooldown.stormOwnedSwipe and (swipeScale or 1)or 0
 if not localText and icon.label:GetText()~=''then icon.label:SetText('')end
 if r.start~=start or r.duration~=duration then D.Capture(r,start,duration)
 else
  style(r)
  if not D.Policy('nameplates').text then retire(r)
  elseif not r.host or not r.host:IsShown()then paint(r,now)end
 end
 return true
end
function D.RaiseNameplate(icon)
 local r=D.records[icon.cooldown]
 if not r or not r.host then return end
 -- An ancestor level change can move the host while leaving our cache stale.
 r.level=r.host:GetFrameLevel()
 level(r)
end
function D.Wake()
 if not D.driver:GetScript('OnUpdate')then D.driver:SetScript('OnUpdate',D.Tick)end
end
function D.Tick(_,elapsed)
 D.elapsed=(D.elapsed or 0)+elapsed;if D.elapsed<.05 then return end;D.elapsed=0
 if D.refreshPending then
  D.refreshPending=nil
  if enabled()then D.Refresh()end
 end
 local now=GetTime()
 if D.previewUntil and now>=D.previewUntil then D.Preview(not not(E.Setup and E.Setup.holdPreview))end
 if next(D.active) and (not D.nextScan or now>=D.nextScan)then
  -- Keep a periodic visibility check for frames hidden through their parents.
  D.nextScan=now+.20
  for r in pairs(D.active)do
   if now>=r.nextDraw then paint(r,now)
   elseif not visible(r.button)or not r.cd:IsShown()then retire(r)
   else D.nextScan=math.min(D.nextScan,r.nextDraw)end
  end
 end
 if not next(D.active)then
  D.nextScan=nil
  if not D.previewUntil and not D.refreshPending then D.driver:SetScript('OnUpdate',nil)end
 end
end
D.RegisterPreview=register
function D.RegisterRing(button,cd)
 -- The unprotected ring tile owns its cooldown queries.
 return register(button,cd,'rings',nil,true)
end
D.Paint=paint;D.Restore=restore;D.Style=style
D.driver=CreateFrame('Frame')
end

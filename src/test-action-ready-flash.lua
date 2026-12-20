-- Run from src with run-lua51.py.
local function noop() end

local function fixture(saved)
 local now,combat,reads=100,false,0
 local timers,flashes,slots={}, {}, {}
 local cfg=saved or {text=false,iconTimerPolicyVersion=2}
 local E={CPA={modules={},schemas={}},Settings=function()return cfg end,GetUIFontPath=function()return 'font'end,Print=error}
 local env=setmetatable({EpochModsStormscion=E},{__index=_G});env._G=env
 local Frame={};Frame.__index=Frame
 local function frame(_,name,parent)
  return setmetatable({name=name,parent=parent,shown=true,scripts={},alpha=1},Frame)
 end
 function Frame:GetName()return self.name end
 function Frame:SetScript(script,fn)self.scripts[script]=fn end
 function Frame:GetScript(script)return self.scripts[script]end
 function Frame:HookScript(script,fn)
  local prior=self.scripts[script]
  self.scripts[script]=function(...)if prior then prior(...)end;fn(...)end
 end
 function Frame:IsShown()return self.shown end
 function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
 function Frame:Show()
  if self.shown then return end
  self.shown=true
  if self.scripts.OnShow then self.scripts.OnShow(self)end
 end
 function Frame:Hide()
  if not self.shown then return end
  self.shown=false
  if self.scripts.OnHide then self.scripts.OnHide(self)end
 end
 function Frame:SetAlpha(alpha)self.alpha=alpha end
 function Frame:GetAlpha()return self.alpha end
 function Frame:GetFrameLevel()return 1 end
 function Frame:CreateTexture()
  local texture=frame(nil,nil,self)
  return texture
 end
 function Frame:CreateFontString()return frame(nil,nil,self)end
 for _,method in ipairs({'SetAllPoints','SetFrameLevel','EnableMouse','SetTexture','SetPoint','SetJustifyH',
  'SetBlendMode','SetVertexColor','SetCooldown','RegisterEvent','UnregisterEvent'})do Frame[method]=noop end
 function Frame:CreateAnimationGroup()
  local group={scripts={}}
  function group:CreateAnimation(kind)
   local animation={scripts={},SetChange=noop,SetSmoothing=noop,SetScript=Frame.SetScript}
   function animation:SetDuration(duration)group.duration=duration end
   function animation:Play()group:Play()end
   group.animation=animation
   if kind=='Alpha'then group.flash=self.owner end
   return animation
  end
  group.owner=self
  group.SetScript=Frame.SetScript
  function group:Play()
   if self.flash then flashes[#flashes+1]=self.flash end
   timers[self]=now+self.duration
  end
  function group:Stop()timers[self]=nil end
  return group
 end
 env.CreateFrame=function(...)
  assert(not combat,'unexpected frame creation during combat')
  return frame(...)
 end
 env.GetTime=function()return now end
 env.InCombatLockdown=function()return combat end
 env.hooksecurefunc=function(object,key,fn)
  local original=object[key]
  object[key]=function(...)original(...);fn(...)end
 end
 env.GetSpellCooldown=function(id)assert(id==61304);return env.gcdStart or 0,env.gcdDuration or 0 end
 env.GetActionInfo=function(slot)
  local action=slots[slot]
  if action then return action.kind or 'spell',action.id end
 end
 env.GetMacroBody=function()return env.macroBody end
 env.GetMacroSpell=function()return env.macroSpell end
 env.GetActionTexture=function()return env.macroTexture end
 env.GetPetActionInfo=function()return 'Pet ability','Rank 1','icon'end
 env.UnitGUID=function(unit)if unit=='pet'then return env.petGUID end end
 env.GetShapeshiftFormInfo=function()return 'icon','Form'end
 local function read(slot)
  reads=reads+1
  local a=slots[slot]
  if a and (a.raw or a.start and now<a.start+a.duration)then return a.start,a.duration,a.enabled end
  return 0,0,1
 end
 env.GetActionCooldown=read
 env.GetPetActionCooldown=function()return read('pet')end
 env.GetShapeshiftFormCooldown=function()return read('stance')end
 local function button(name,slot)
  local b=frame('Button',name);b.action=slot
  b.cooldown=frame('Cooldown',name..'Cooldown',b)
  env[name]=b
  return b
 end
 local main=button('ActionButton1',1)
 local detached=button('StormUIActionPage2Button1',2)
 local pet=button('PetActionButton1')
 local stance=button('ShapeshiftButton1')
 E.Interface={ActionPages={buttons={detached}}}
 for _,path in ipairs({'epoch-mods-client-compat.lua','epoch-mods-cooldowns.lua',
  'epoch-mods-cooldowns-runtime.lua','epoch-mods-cooldowns-config.lua'})do
  setfenv(assert(loadfile(path)),env)()
 end
 local D=E.Cooldowns
 local function event(name,unit)D.driver.scripts.OnEvent(D.driver,name,unit)end
 local function advance(time)
  now=time
  if D.driver.scripts.OnUpdate then D.driver.scripts.OnUpdate(D.driver,.05)end
  local due={}
  for timer,deadline in pairs(timers)do if deadline<=now then due[#due+1]=timer end end
  for _,timer in ipairs(due)do
   if timers[timer] and timers[timer]<=now then
    timers[timer]=nil
    local onFinished=timer.scripts.OnFinished or timer.animation.scripts.OnFinished
    if onFinished then onFinished(timer)end
   end
  end
  assert(not D.failed,D.failed)
 end
 local function sample(time,name)event(name or 'ACTIONBAR_UPDATE_COOLDOWN');advance(time)end
 event('PLAYER_LOGIN')
 return {env=env,E=E,cfg=cfg,D=D,slots=slots,button=main,detached=detached,pet=pet,stance=stance,
  flashes=flashes,timers=timers,event=event,advance=advance,sample=sample,
  reads=function()return reads end,combat=function(value)combat=value end}
end

do
 local f=fixture()
 f.slots[1]={id=10,start=100,duration=10}
 f.sample(100)
 f.E.ReducedMotion=function()return true end
 f.advance(110)
 assert(#f.flashes==0 and f.cfg.actionReadyFlash,'Reduced motion must preserve the saved flash preference')
end

do
 local f=fixture()
 assert(f.cfg.actionReadyFlash==true)
 local found
 for _,section in ipairs(f.E.CPA.schemas.cooldowns.sections)do
  if section.id=='timer_actions'then
   for _,field in ipairs(section.fields)do if field.key=='actionReadyFlash'then found=field end end
  end
 end
 assert(found and found.default and found.type=='toggle')
 assert(not next(f.timers)and not f.D.driver:GetScript('OnUpdate'))
 f.slots[1]={id=10,start=100,duration=10}
 f.slots[2]={id=20,start=100,duration=20,kind='item'}
 f.sample(100)
 local reads=f.reads()
 f.advance(105)
 assert(f.reads()==reads and not f.D.driver:GetScript('OnUpdate'))
 f.combat(true)
 f.advance(110)
 assert(#f.flashes==1 and f.flashes[1]:IsShown()and f.reads()==reads+1)
 f.advance(110.4)
 assert(not f.flashes[1]:IsShown())
 f.advance(120)
 assert(#f.flashes==2 and f.flashes[1]~=f.flashes[2])
 f.advance(121)
 assert(not next(f.timers)and not f.D.driver:GetScript('OnUpdate'))
 print('PASS: saved default, settings toggle, stock and detached actions, one-shot deadlines and combat visuals')
end

do
 local f=fixture()
 f.slots[1]={id=10,start=100,duration=1.5}
 f.sample(100);f.advance(101.5)
 f.env.gcdStart,f.env.gcdDuration=102,2
 f.slots[1]={id=10,start=102,duration=2}
 f.sample(102);f.advance(104)
 assert(#f.flashes==0 and not next(f.timers))
 f.button.cooldown:SetCooldown(104,6)
 f.advance(110)
 assert(#f.flashes==0 and not next(f.timers),'widget changes cannot arm the flash')
 f.slots[1]={id=10,start=110,duration=5}
 f.sample(110)
 f.slots[1]={id=10,start=114,duration=1.5}
 f.advance(115);f.advance(115.5)
 assert(#f.flashes==0 and not next(f.timers),'a GCD masking readiness is ambiguous')
 print('PASS: short and explicit GCDs, overlapping GCD and widget-only updates')
end

do
 local f=fixture()
 f.slots[1]={id=10,start=100,duration=5}
 f.sample(100)
 f.slots[1].duration=0
 f.sample(102);f.advance(105)
 assert(#f.flashes==0 and not next(f.timers),'early resets cannot flash')
 f.slots[1]={id=10,start=105,duration=5}
 f.sample(105)
 f.button.action=3;f.slots[3]={id=10}
 f.advance(110)
 assert(#f.flashes==0,'paging to a different slot cannot flash')
 f.slots[3]={id=10,start=110,duration=5}
 f.sample(110,'ACTIONBAR_PAGE_CHANGED')
 f.slots[3]={id=11}
 f.advance(115)
 assert(#f.flashes==0,'replacing a slot cannot flash')
 f.slots[3]={id=11,start=115,duration=5}
 f.sample(115)
 f.button:Hide();f.advance(120);f.button:Show();f.advance(121)
 assert(#f.flashes==0,'a hidden cooldown cannot flash on show')
 f.slots[3]={id=11,start=121,duration=5}
 f.sample(121)
 f.slots[3]={id=11,start=124,duration=12,enabled=0,raw=true}
 f.sample(124);f.advance(126)
 assert(#f.flashes==0 and not next(f.timers),'disabled timers cannot flash')
 f.slots[3]={id=11,start=126,duration=5}
 f.sample(126);f.event('PLAYER_LEAVING_WORLD');f.advance(131);f.event('PLAYER_ENTERING_WORLD')
 assert(#f.flashes==0 and not next(f.timers),'zone transitions clear the observation')
 f.slots[3]={id=11,start=131,duration=5}
 f.sample(131);f.advance(140)
 assert(#f.flashes==0 and not next(f.timers),'stale completions cannot flash')
 print('PASS: early resets, paging, replacement, hidden and disabled buttons, zoning and stale timers')
end

do
 local f=fixture({actionReadyFlash=false,text=false,iconTimerPolicyVersion=2})
 f.slots[1]={id=10,start=100,duration=5}
 f.sample(100);f.advance(105)
 assert(not next(f.timers)and #f.flashes==0)
 f.cfg.actionReadyFlash=true;f.D.ApplySettings()
 f.slots[1]={id=10,start=105,duration=5}
 f.sample(105)
 f.slots[1].duration=10
 f.sample(108);f.advance(110)
 assert(#f.flashes==0,'extending the cooldown cancels the old deadline')
 f.advance(115)
 assert(#f.flashes==1)
 f.cfg.actionReadyFlash=false;f.D.ApplySettings()
 assert(not f.flashes[1]:IsShown()and not next(f.timers))
 f.cfg.actionReadyFlash=true;f.D.ApplySettings()
 f.slots[1]={id=10,start=115,duration=5}
 f.sample(115);f.cfg.enabled=false;f.D.ApplySettings();f.advance(120)
 assert(#f.flashes==1 and not next(f.timers))
 print('PASS: persistence of opt-out, runtime toggle and master switch, cooldown extensions')
end

do
 local f=fixture()
 f.env.petGUID='pet-1'
 f.env.macroBody='/cast Spell A';f.env.macroTexture='icon'
 f.slots[1]={id=10,kind='macro',start=100,duration=5}
 f.slots.pet={start=100,duration=5}
 f.slots.stance={start=100,duration=5}
 f.sample(100)
 f.env.petGUID='pet-2';f.env.macroBody='/cast Spell B'
 f.advance(105)
 assert(#f.flashes==1 and f.flashes[1].parent.parent==f.stance)
 f.slots.pet={start=105,duration=5}
 f.sample(105,'PET_BAR_UPDATE_COOLDOWN');f.advance(110)
 assert(#f.flashes==2 and f.flashes[2].parent.parent==f.pet)
 f.env.macroSpell='Spell B'
 f.slots[1]={id=10,kind='macro',start=110,duration=5}
 f.sample(110);f.env.macroSpell='Spell A';f.advance(115)
 assert(#f.flashes==2,'changing a macro target cannot flash')
 print('PASS: stance and pet completions, pet replacement, macro edits and target changes')
end

local function noop()end
local function wipe(t)for key in pairs(t)do t[key]=nil end end
local Frame={}
Frame.__index=Frame
local function frame(_,_,parent)return setmetatable({parent=parent,shown=true,scripts={},points={}},Frame)end
function Frame:SetScript(event,handler)self.scripts[event]=handler end
function Frame:GetScript(event)return self.scripts[event]end
function Frame:CreateTexture()return frame(nil,nil,self)end
function Frame:CreateFontString()return frame(nil,nil,self)end
function Frame:GetParent()return self.parent end
function Frame:GetFrameLevel()return 0 end
function Frame:Show()self.shown=true end
function Frame:Hide()self.shown=false end
function Frame:IsShown()return self.shown end
function Frame:SetText(value)self.text=value end
function Frame:GetStringWidth()return #self.text*5 end
function Frame:SetAlpha(value)self.alpha=value end
function Frame:GetAlpha()return self.alpha or 1 end
function Frame:SetID(id)self.id=id end
function Frame:GetID()return self.id end
function Frame:SetValue(value)self.value=value end
function Frame:SetWidth(value)self.width=value end
function Frame:SetHeight(value)self.height=value end
function Frame:SetSize(width,height)self.width,self.height=width,height end
function Frame:GetWidth()return self.width end
function Frame:GetHeight()return self.height end
function Frame:ClearAllPoints()wipe(self.points)end
function Frame:SetPoint(...)self.points[#self.points+1]={...}end
for _,method in ipairs({'RegisterEvent','UnregisterEvent','EnableMouse','SetAllPoints','SetFrameLevel',
 'SetTexture','SetVertexColor','SetTexCoord','SetTextColor','SetJustifyH','SetJustifyV','SetWordWrap',
 'SetOrientation','SetMinMaxValues','SetStatusBarTexture','SetStatusBarColor','SetCooldown'})do Frame[method]=noop end
local function fixture(E)
 local env=setmetatable({EpochModsStormscion=E,CreateFrame=frame,wipe=wipe},{__index=_G})
 return env,function(path)setfenv(assert(loadfile(path)),env)()end
end

do
 local player={guid='player',damage=50}
 local alpha={guid='a',damage=100}
 local beta={guid='b',damage=100}
 local actors={player=player,a=alpha,b=beta}
 local M={cfg={pinSelf=true},revision=1,playerGUID='player',roster={},
  pull={duration=10,damage=250,actors=actors},view={rows={frame(),frame()},empty=frame()}}
 local L={Geometry=function()return nil,nil,2 end,PaintHeader=noop}
 function L.PaintRow(row,_,actor,_,_,_,largest)row.actor,row.largest=actor,largest end
 local env,load=fixture({CombatMeter=M,CombatMeterLoader=L,CPA={}})
 local passes=0
 env.pairs=function(t)if t==actors then passes=passes+1 end;return pairs(t)end
 env.GameTooltip={IsOwned=function()return false end}
 load('epoch-mods-combat-meter-view.lua')
 local top,pinned=unpack(M.view.rows)
 M.Paint(10,-1)
 assert(top.actor==alpha and pinned.actor==player and top.largest==100 and passes==1)
 M.view.hoverRow=top
 beta.damage,M.pull.damage,M.revision=150,300,2
 M.Paint(10,-1)
 assert(top.actor==alpha and pinned.actor==player and top.largest==150 and passes==2)
 M.view.hoverRow=nil
 M.revision=3
 M.Paint(10,-1)
 assert(top.actor==beta and pinned.actor==player and top.largest==150 and passes==3)
 M.pull,M.revision=nil,4
 M.Paint(10,-1)
 assert(not top.actor and not pinned.actor and M.view.largest==0)
 print('PASS: meter ranking, pinned row, hover stability and fill scaling')
end

do
 local cfg={npSpellIds='20, 10',npBuffSpellIds='20'}
 local reads,settingsReads,now=0,0,10
 local E={Settings=function()settingsReads=settingsReads+1;return cfg end}
 local env,load=fixture(E)
 local buffs={{'Tracked',20,'party1'},{'Minor',60,'target'}}
 local debuffs={{'Second',10,'player'},{'Tracked',20,'party1'},{'Tracked',20,'pet'},
  {'Tracked',20,'player'},{'Unlisted',30,'player'}}
 local function scan(list,index)
  reads=reads+1
  local aura=list[index]
  if aura then return aura[1],nil,'icon',index,nil,12,20,aura[3],nil,nil,aura[2] end
 end
 env.GetTime=function()return now end
 env.GetSpellInfo=function(id)return id==20 and 'Tracked' or 'Second'end
 env.UnitBuff=function(_,index)return scan(buffs,index)end
 env.UnitDebuff=function(_,index)return scan(debuffs,index)end
 load('cpa-nameplates-core.lua')
 local N=E.Nameplates
 settingsReads=0
 local cache=N.ReadAuras('target','one')
 assert(settingsReads==1 and cache.n==3 and cache.debuffs.n==2 and cache.buffs.n==1)
 assert(cache.debuffs.spells[1].index==3 and cache.debuffs.spells[2].spellId==10)
 assert(cache.buffs.spells[1].spellId==20 and cache.buffs.spells[1].helpful)
 local previousReads=reads
 assert(N.ReadAuras('target','one')==cache and reads==previousReads)
 cfg.npOnlyMine,cfg.npDebuffsListedOnly,cfg.npMajorBuffsOnly=false,false,false
 N.driver.scripts.OnEvent(N.driver,'UNIT_AURA','target')
 assert(N.ReadAuras('target','one').n==5 and cache.debuffs.spells[1].index==2)
 cfg.npDebuffs=false
 assert(N.ReadAuras('target','two').n==2 and #cache.debuffs.spells==0)
 buffs={}
 now=11
 assert(N.ReadAuras('target','two').n==0 and #cache.buffs.spells==0)
 print('PASS: nameplate filters, ordering, per-row deduplication and cache invalidation')
end

do
 local log,unitEvent
 local M={OnCombatLog=function(...)log={n=select('#',...),...}end,
  UnitTrigger=function(...)unitEvent={...}end}
 local env,load=fixture({CombatText=M,CPA={}})
 env.CombatLogGetCurrentEventInfo=function()return 4,'SPELL_HEAL',nil,'dest'end
 load('epoch-mods-scroll-runtime.lua')
 local event=M.driver.scripts.OnEvent
 event(M.driver,'COMBAT_LOG_EVENT_UNFILTERED',3,'SPELL_DAMAGE',nil,'source')
 assert(log.n==4 and log[1]==3 and log[2]=='SPELL_DAMAGE' and log[4]=='source')
 event(M.driver,'COMBAT_LOG_EVENT_UNFILTERED')
 assert(log.n==4 and log[1]==4 and log[2]=='SPELL_HEAL' and log[4]=='dest')
 event(M.driver,'UNIT_HEALTH','party1')
 assert(unitEvent[1]=='UNIT_HEALTH' and unitEvent[2]=='party1')
 print('PASS: SCT combat log dispatch across client formats and unit events')
end

do
 local E={CPA={defaults={},RegisterModule=noop,Font=noop,Color=function(value,fallback)return unpack(value or fallback)end}}
 local _,load=fixture(E)
 load('epoch-mods-group-frames-loader.lua')
 load('epoch-mods-group-frames-view.lua')
 local G,L,cfg=E.GroupFrames,E.GroupFramesLoader,E.CPA.defaults.groupFrames
 local layout=L.RaidLayout(cfg.raid,2)
 local parent=frame()
 local heightReads=0
 function parent:GetHeight()heightReads=heightReads+1;return layout.height end
 local tile=G.Tile(parent)
 tile.health:SetSize(80,40)
 G.Style(tile,layout.width,false,nil,layout.barTexture,layout)
 local model={hp=50,max=100,power=50,powerMax=100,powerType=0,name='Player',heal=25,shield=75}
 G.Paint(tile,model,cfg,'raid',2,10,cfg.raid)
 assert(heightReads==1 and tile.heal.points[1][5]==20 and tile.heal.points[2][5]==30)
 assert(tile.absorb.points[2][5]==40 and tile.overflow:IsShown())
 model.hp,model.max=0,0
 G.Paint(tile,model,cfg,'raid',2,10,cfg.raid)
 assert(not tile.heal:IsShown() and not tile.absorb:IsShown() and not tile.overflow:IsShown())
 G.Style(tile,cfg.party.width,false,cfg.party.powerHeight,cfg.party.barTexture)
 model.hp,model.max=50,100
 G.Paint(tile,model,cfg,'party',2,10,cfg.party)
 assert(tile.heal.points[1][4]==40 and tile.heal.points[2][4]==60 and tile.overflow:IsShown())
 model.dead=true
 G.Paint(tile,model,cfg,'party',2,10,cfg.party)
 assert(not tile.heal:IsShown() and not tile.absorb:IsShown() and not tile.overflow:IsShown())
 print('PASS: group prediction geometry, overflow and dead or zero-health guards')
end

do
 local cfg={auras={Debuffs={},countdownDisplay=2},playerframe={}}
 local now,enchantMS,reads,policyReads=10,4000,0,0
 local E={Settings=function(key)return cfg[key]end,ModuleEnabled=function(key)return key=='auras'end,
  CPA={HasManaCycle=function()return false end},Cooldowns={}}
 E.Cooldowns.Policy=function()policyReads=policyReads+1 end
 local env,load=fixture(E)
 env.GetTime=function()return now end
 env.InCombatLockdown=function()return false end
 env.UnitIsDeadOrGhost=function()return false end
 env.GetInventoryItemTexture=function()return 'enchant-icon'end
 env.GetWeaponEnchantInfo=function()reads=reads+1;return true,enchantMS,2,false end
 load('cpa-auras.lua')
 local M=E.PlayerAuras
 local aura=frame()
 aura.icon,aura.duration,aura.count,aura.cooldown=frame(),frame(),frame(),frame()
 local buffs,debuffs=frame(),frame()
 buffs.buff,buffs.buttons,buffs.limit,buffs.iconSize=true,{aura},1,24
 debuffs.visibleCount,debuffs.hasVisibleCountdown=0,true
 M.bars.Buffs,M.bars.Debuffs,M.loggedIn,M.ready=buffs,debuffs,true,true
 assert(E.PlayerTimers.ApplySettings())
 local update=M.driver.scripts.OnUpdate
 update(M.driver,.25)
 assert(reads==1 and policyReads==2 and not debuffs.hasVisibleCountdown)
 assert(aura.enchantSlot==16 and aura.count.text==2 and aura.duration.text=='4s' and aura.duration:IsShown())
 now=13.8
 update(M.driver,.05)
 assert(reads==1 and aura.duration.text=='1s' and aura.icon.alpha<1)
 now=14
 update(M.driver,.05)
 assert(not aura.duration:IsShown() and not buffs.hasVisibleCountdown and aura.icon.alpha==1)
 print('PASS: aura enchant polling, countdown expiry, pulse and empty row cleanup')
 Frame.SetReverse,Frame.SetDrawEdge,Frame.SetFont=noop,noop,noop
 function Frame:SetScale(value)self.scale=value end
 env.UnitClass=function()return 'Druid','DRUID'end
 env.GetSpellInfo=function(id)return 'Spell '..id,nil,'texture'end
 load('cpa-aura-grid.lua')
 local view=frame();view.featureZoom=true
 for _,size in ipairs({{462,112},{210,95},{704,130}})do
  view:SetSize(unpack(size))
  for _,mode in ipairs({2,1,5})do
   for _,title in ipairs({'Both aura rows','Buffs','Debuffs','Debuff backdrop'})do
    cfg.auras.countdownDisplay=mode
    cfg.auras.priestDebuffBackground=title=='Debuff backdrop'
    cfg.auras.buffTimerSize=24
    assert(M.RenderEmbedded(view,{title=title}))
    local h=view.auraSample.buffs
    if not h:IsShown()then h=view.auraSample.debuffs end
    local center=h.points[1][5]
    local bottom=mode==2 and h.timerGap or 0
    assert((center+h.height/2)*h.scale<=size[2]/2-7)
    assert((h.height/2+bottom-center)*h.scale<=size[2]/2-7)
    if title~='Debuff backdrop'then assert(center==bottom/2)end
   end
  end
 end
 print('PASS: aura countdown bounds, hidden and centered timers, zoom and backdrop')
end

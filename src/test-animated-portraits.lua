assert(_VERSION=='Lua 5.1')
local settings,models,events={},{}
local guid={player='P',target='A'}
local disconnected,failed,vehicle,reduced
local targetPlayer,targetInvisible,targetModelMissing,targetNative
local npcPlayer,npcInvisible,npcModelMissing,moduleEnabled
local function noop()end
local function frame()
 return {GetFrameLevel=function()return 4 end,GetAlpha=function(self)return self.alpha or 1 end,
  GetWidth=function(self)return self.width or 64 end,GetHeight=function()return 64 end,
  IsVisible=function()return true end,
  CreateTexture=function(self,_,layer)
   local t={layer=layer,SetAllPoints=function(r,region)r.anchor=region end,ClearAllPoints=noop,
    SetTexture=function(r,path)r.texture=path end,SetVertexColor=function(r,...)r.color={...}end,
    Show=function(r)r.shown=true end,Hide=function(r)r.shown=false end,IsShown=function(r)return r.shown end}
   self.backing=t;return t
  end,
  GetVertexColor=function(self)return self.color or 1,1,1,1 end,
  SetVertexColor=function(self,r)self.color=r end,
  GetTexture=function(self)return self.texture end,SetTexture=function(self,t)self.texture=t end,
  GetTexCoord=function()return 0,1,0,1 end,SetTexCoord=noop}
end
PlayerFrame,TargetFrame,PlayerPortrait,TargetFramePortrait=frame(),frame(),frame(),frame()
function CreateFrame(kind,_,parent)
 if kind=='Frame'and parent and parent.edge then
  local f={SetAllPoints=noop,EnableMouse=noop,SetAlpha=noop,SetScript=function(self,k,v)self[k]=v end,
   Hide=function(self)self.shown=false;if self.OnHide then self:OnHide()end end,Show=function(self)self.shown=true end,
   CreateTexture=function()return {SetPoint=function(self,_,_,_,x,y)self.x,self.y=x,y end,
    SetSize=function(self,w)self.size=w end,SetBlendMode=noop,SetVertexColor=noop,
    SetTexture=noop,Show=noop,Hide=noop}end}
  parent.fx=f;return f
 end
 if kind=='Frame'and parent then
  return {SetAllPoints=noop,EnableMouse=noop,SetFrameLevel=function(_,level)parent.edgeLevel=level end,CreateTexture=function()
   return {SetAllPoints=noop,SetTexture=function(_,file)assert(file=='media/PortraitEdge.tga');parent.edge=true end}
  end}
 end
 if kind=='Frame'then
  events={RegisterEvent=function(self,e)self[e]=true end,UnregisterAllEvents=function(self)
   for e,v in pairs(self)do if v==true then self[e]=nil end end
  end,SetScript=function(self,k,v)self[k]=v end}
  return events
 end
 assert(kind=='PlayerModel')
 local model={EnableMouse=function(_,v)assert(not v)end,SetFrameLevel=function(self,level)self.level=level end,
  GetFrameLevel=function(self)return self.level end,ClearAllPoints=noop,
  SetPoint=function(self,p,anchor,q,x,y)
   assert(p=='CENTER'and(q=='CENTER'or q=='TOPLEFT'))
   self.anchor,self.x,self.y=anchor,x,y
  end,
  IsShown=function(self)return self.shown end,IsVisible=function(self)return self.shown end,
  SetSize=function(self,w,h)assert(w==h);self.side=w end,
  SetScript=function(self,k,v)self[k]=v end,
  HasScript=function(_,k)return k=='OnModelLoaded'end,
  Show=function(self)self.shown=true;if self.OnShow then self:OnShow()end end,Hide=function(self)self.shown=false end,
  ClearModel=function(self)self.guid=nil end,SetCamera=function(self,n)self.camera=n end,
  GetModel=function(self)return self.guid and 'model.mdx'end,
  SetUnit=function(self,unit)
   self.loads=(self.loads or 0)+1
   self.lastUnit=unit
   if unit==failed then return 0 end
   if unit=='target'and targetModelMissing or unit=='npc'and npcModelMissing then return end
   self.guid=guid[unit]
  end}
 models[parent]=model
 return model
end
function UnitGUID(unit)return guid[unit]end
function UnitIsVisible(unit)
 return guid[unit]and not(unit=='target'and targetInvisible or unit=='npc'and npcInvisible)and 1 or 0
end
function UnitIsConnected(unit)return unit==disconnected and 0 or 1 end
function UnitHasVehicleUI()return vehicle and 1 or 0 end
function UnitIsPlayer(unit)return (unit=='player'or unit=='target'and targetPlayer or unit=='npc'and npcPlayer)and 1 or 0 end
function UnitClass()return 'Druid','DRUID'end
function SetPortraitTexture(texture,unit)
 if unit=='target'then texture.texture=targetNative else texture.texture='native'end
end
local hooks={}
function hooksecurefunc(name,fn)
 assert(not hooks[name],'hook installed twice: '..name)
 hooks[name]=fn
 local original=assert(_G[name])
 _G[name]=function(...)original(...);fn(...)end
end
function AuctionFrame_LoadUI()
 if AuctionFrame then return end
 AuctionFrame,AuctionPortraitTexture=frame(),frame()
 AuctionPortraitTexture.width=58
 AuctionPortraitTexture.GetHeight=AuctionPortraitTexture.GetWidth
 function AuctionFrame:HookScript(event,fn)self[event]=fn end
 function AuctionFrame:IsVisible()return self.shown end
 function AuctionFrame:Hide()self.shown=false;if self.OnHide then self:OnHide()end end
 function AuctionFrame_Show()
  if AuctionFrame.shown then return end
  AuctionPortraitTexture.texture='portrait of '..(guid.npc or 'unknown')
  AuctionFrame.shown=true
 end
end
local function clientFlag(v)return v==true or v==1 end
EpochModsStormscion={CPA={media='media/',schemas={interface={sections={}}},IsClientFlag=clientFlag},
 PlayerFrame={},Interface={},Settings=function()return settings end,ModuleEnabled=function()return moduleEnabled~=false end,
 ReducedMotion=function()return reduced end}
dofile('epoch-mods-frame-presentation.lua')
local P=EpochModsStormscion.PlayerFrame
local class=P.ClassPortraits
class.Apply()
assert(not next(models)and not events)
settings.animatedPortraits=2
class.Apply()
local player=models[PlayerFrame]
assert(player.edge and player.shown and player.camera==0 and not models[TargetFrame])
player.camera=1;player:OnUpdate(.02);assert(player.camera==0)
player.camera=1;player:OnUpdate(.2);assert(player.camera==0)
player:OnUpdate(.5);assert(not player.OnUpdate)
player.camera=1;player:OnModelLoaded();assert(player.camera==0 and player.loads==1)
local function checkViewport(model,diameter,opening)
 local diagonal=model.side*math.sqrt(2)
 local limit=diameter*opening/64
 assert(diagonal<=limit and diagonal+math.sqrt(2)>limit)
 assert(math.sqrt((model.side/2+math.abs(model.x))^2+(model.side/2+math.abs(model.y))^2)<diameter*.47,
  'every viewport corner must land inside the opaque round backing')
end
checkViewport(player,64,56)
assert(player.x==2 and player.y==-1 and PlayerFrame.backing.anchor==PlayerPortrait)
assert(PlayerFrame.backing.shown and PlayerFrame.backing.texture=='media/Circle.tga'and PlayerPortrait.color==nil)
PlayerPortrait.width=48
class.Update('player')
checkViewport(player,48,56)
assert(player.loads==1)
PlayerFrame.alpha=.35;class.RefreshOpacity(PlayerFrame)
assert(not player.shown and not PlayerFrame.backing.shown)
player.camera=1;PlayerFrame.alpha=1;class.RefreshOpacity(PlayerFrame)
assert(player.shown and player.loads==1 and player.camera==0)
class.BeforeAura()
P.portrait={auraTexture='buff'}
class.Update('player')
assert(not player.shown and not PlayerFrame.backing.shown and PlayerPortrait.color==nil)
P.portrait=nil
class.Update('player')
assert(player.shown)
settings.animatedPortraits=3
class.Apply()
local target=models[TargetFrame]
assert(not player.shown and target.guid=='A')
checkViewport(target,64,54)
assert(target.x==-2 and target.y==-1 and TargetFrame.backing.shown and TargetFramePortrait.color==nil)
guid.target='B'
events:OnEvent('PLAYER_TARGET_CHANGED')
assert(target.guid=='B')
local loads=target.loads
events:OnEvent('PLAYER_TARGET_CHANGED')
assert(target.loads==loads,'duplicate target event leaves the current model running')
disconnected='target';events:OnEvent('UNIT_CONNECTION','target')
assert(not target.shown and not TargetFrame.backing.shown)
disconnected=nil;failed='target';events:OnEvent('UNIT_CONNECTION','target')
assert(not target.shown and not TargetFrame.backing.shown)
loads=target.loads;class.Update('target')
assert(target.loads==loads,'failed model retries on a model event, not on every repaint')
failed=nil;events:OnEvent('UNIT_MODEL_CHANGED','target')
assert(target.shown and TargetFrame.backing.shown and target.guid=='B')

targetPlayer=true;targetInvisible=true;targetNative='native';guid.target='far'
SetPortraitTexture(TargetFramePortrait,'target')
events:OnEvent('PLAYER_TARGET_CHANGED')
assert(not target.shown and not TargetFrame.backing.shown and TargetFramePortrait.texture=='native',
 'a cached model cannot cover the distant player portrait')
loads=target.loads;events:OnUpdate(.5)
assert(target.loads==loads,'no 3D probes for distant players')

targetModelMissing=true;target.guid=nil
events:OnUpdate(.5)
assert(not target.shown and not TargetFrame.backing.shown and TargetFramePortrait.texture=='native',
 'an empty viewport leaves the native portrait visible')
events:OnUpdate(2)
assert(target.loads==loads,'unavailable distant models are left alone until visibility changes')
targetNative=nil;SetPortraitTexture(TargetFramePortrait,'target')
events:OnEvent('UNIT_PORTRAIT_UPDATE','target')
assert(TargetFramePortrait.texture:find('Classes',1,true),'an empty native portrait uses the class icon')
targetNative='native';targetInvisible=false;targetModelMissing=false
events:OnUpdate(.5)
assert(target.shown and target.guid=='far'and TargetFramePortrait.texture=='native'and events.OnUpdate,
 'animation resumes when the target returns')
loads=target.loads;events:OnUpdate(.5)
assert(target.loads==loads,'visible player models are not reloaded every tick')
targetInvisible=true;events:OnUpdate(.5)
assert(not target.shown and not TargetFrame.backing.shown and TargetFramePortrait.texture=='native',
 'leaving visibility without an event removes the cached viewport and backing')
targetInvisible=false;events:OnUpdate(.5)
assert(target.shown and target.loads==loads+1)
guid.target='pending';targetModelMissing=true
events:OnEvent('PLAYER_TARGET_CHANGED')
loads=target.loads;events:OnUpdate(.5);events:OnUpdate(.5)
assert(target.loads==loads+1 and not target.shown,'visible model retries back off')
guid.target=nil;events:OnUpdate(.5)
assert(not target.shown and not TargetFrame.backing.shown and not events.OnUpdate)
guid.target='far';targetInvisible=true;targetModelMissing=false
events:OnEvent('PLAYER_TARGET_CHANGED')
settings.animatedPortraits=1;class.Apply()
assert(not target.shown and not TargetFrame.backing.shown and not events.OnUpdate)
settings.animatedPortraits=3;class.Apply()
assert(not target.shown and not TargetFrame.backing.shown and events.OnUpdate)
disconnected='target';events:OnEvent('UNIT_CONNECTION','target')
assert(not target.shown and not TargetFrame.backing.shown and not events.OnUpdate)
disconnected=nil
guid.target=nil
events:OnEvent('PLAYER_TARGET_CHANGED')
assert(not target.shown and not TargetFrame.backing.shown and TargetFramePortrait.color==nil and not events.OnUpdate)
targetPlayer=nil;targetInvisible=nil
guid.target='C'
settings.animatedPortraits=4
class.Apply()
assert(player.shown and target.shown)
vehicle=true;events:OnEvent('UNIT_ENTERED_VEHICLE','player');assert(not player.shown and target.shown)
vehicle=false;events:OnEvent('UNIT_EXITED_VEHICLE','player');assert(player.shown)
PlayerPortrait.alpha=0
class.Update('player')
assert(not player.shown)
PlayerPortrait.alpha=1
class.Update('player')
assert(player.shown)
settings.playerClassPortrait=true
settings.animatedPortraits=1
class.Apply()
assert(not player.shown and not target.shown and not events.UNIT_MODEL_CHANGED)
assert(PlayerPortrait.texture:find('Classes',1,true))
local sample=frame()
sample.unit='player';sample.portrait=frame()
function sample:HookScript(event,fn)self[event]=fn end
function UnitExists(unit)return guid[unit]~=nil end
settings.animatedPortraits=4
assert(class.Preview(sample,settings))
local preview=models[sample]
assert(preview.shown and preview.guid=='P')
sample:OnHide();sample:OnShow()
assert(preview.loads==2)
settings.animatedPortraits=1
class.Preview(sample,settings)
assert(not preview.shown and not sample.backing.shown and sample.portrait.color==nil)

-- A scaled preview in the scrolling configuration page has a different
-- coordinate origin from a live or standalone portrait.
local offset=100
local scroll={GetEffectiveScale=function()return .8 end,GetWidth=function()return 720 end,
 GetHeight=function()return 590 end,GetVerticalScroll=function()return offset end,GetHorizontalScroll=function()return 0 end}
local content={GetParent=noop,GetEffectiveScale=scroll.GetEffectiveScale,
 GetLeft=function()return 50 end,GetTop=function()return 800 end}
local window={scroll=scroll,content=content}
EpochModsStormscion.configWindow=window
local embedded=frame()
embedded.unit='target';embedded.portrait=frame()
embedded.GetParent=function()return content end
embedded.GetEffectiveScale=function()return .6 end
embedded.IsVisible=function()return true end
embedded.portrait.GetCenter=function()return 800,800 end
embedded.HookScript=sample.HookScript
settings.animatedPortraits=3
assert(class.Preview(embedded,settings))
local projected=models[window]
assert(projected.shown and projected.anchor==scroll and projected.guid=='C')
assert(math.abs(projected.x-548.5)<.001 and math.abs(projected.y+100.75)<.001)
assert(math.abs(projected.side-target.side*.75)<.001)
assert(projected.side*math.sqrt(2)<64*.75)
offset=145;embedded:OnUpdate()
assert(math.abs(projected.y+55.75)<.001 and projected.loads==1)
offset=210;embedded:OnUpdate()
assert(not projected.shown and not embedded.backing.shown and embedded.portrait.color==nil)
offset=100;embedded:OnUpdate();assert(projected.shown and projected.loads==1)
embedded.alpha=.35;embedded:OnUpdate()
assert(not projected.shown and not embedded.backing.shown,'projected models cannot inherit sample opacity')
embedded.alpha=1;embedded:OnUpdate();assert(projected.shown and projected.loads==1)
local center=embedded.portrait.GetCenter
embedded.portrait.GetCenter=noop;embedded:OnUpdate()
assert(not projected.shown and not embedded.backing.shown)
embedded.portrait.GetCenter=center;embedded:OnUpdate()
assert(projected.shown and embedded.backing.shown and projected.loads==1)
embedded:OnHide();assert(not projected.shown and not embedded.backing.shown)
embedded:OnShow();assert(projected.shown)
settings.animatedPortraits=1;class.Preview(embedded,settings)
embedded:OnUpdate();assert(not projected.shown)

local form,hidden,hp,mp,now=1,false,100,100,0
function UnitClass()return 'Warrior','WARRIOR'end
function GetShapeshiftForm()return form end
function IsStealthed()return hidden end
function UnitPowerType()return 0 end
function UnitHealthMax()return 100 end
function UnitHealth()return hp end
function UnitPowerMax()return 100 end
function UnitPower()return mp end
function UnitIsDeadOrGhost()return false end
function GetTime()return now end
settings.animatedPortraits=2;class.Apply()
events:OnEvent('PLAYER_REGEN_DISABLED')
assert(player.fx.priority==1)
for i=1,9 do
 local f=player.fx
 f:OnUpdate(f.duration/10)
 assert(f.ring.size<=f.diameter)
 for _,star in ipairs(f.stars)do
  assert(math.sqrt(star.x^2+star.y^2)+star.size/math.sqrt(2)<f.diameter/2)
 end
end
form=2;events:OnEvent('UPDATE_SHAPESHIFT_FORM')
assert(player.fx.priority==2)
hidden=true;events:OnEvent('UPDATE_STEALTH');assert(player.fx.inward)
mp=10;events:OnEvent('UNIT_MANA','player');assert(player.fx.priority==4)
hp=15;events:OnEvent('UNIT_HEALTH','player');assert(player.fx.priority==5)
player.fx:OnUpdate(1);assert(not player.fx.OnUpdate and not player.fx.shown)
hp=35;events:OnEvent('UNIT_HEALTH','player')
hp=10;events:OnEvent('UNIT_HEALTH','player');assert(not player.fx.shown)
events:OnEvent('PLAYER_REGEN_DISABLED');assert(player.fx.shown)
reduced=true;class.Apply()
assert(not player.shown and not player.fx.OnUpdate and not player.fx.shown and not events.UNIT_MODEL_CHANGED)
assert(not PlayerFrame.backing.shown and PlayerPortrait.texture:find('Classes',1,true))
assert(not class.Preview(sample,settings)and not preview.shown)
reduced=false;class.Apply();assert(player.shown and events.UNIT_MODEL_CHANGED)
settings.portraitEffects=false;class.Apply()
assert(not events.UNIT_MANA and not events.UPDATE_STEALTH and events.UPDATE_SHAPESHIFT_FORM)

-- Wrath loads Blizzard_AuctionUI before dispatching AuctionFrame_Show.
guid.npc,guid.target='auctioneer one','different target'
AuctionFrame_LoadUI();AuctionFrame_Show()
assert(not models[AuctionFrame]and not events.AUCTION_HOUSE_CLOSED,'player-only leaves the auction portrait static')
local nativePortrait=AuctionPortraitTexture:GetTexture()
settings.animatedPortraits=3;class.Apply()
local auction=models[AuctionFrame]
local backing=AuctionFrame.backing
assert(auction.shown and auction.guid=='auctioneer one'and auction.lastUnit=='npc'and auction.camera==0)
assert(backing.shown and backing.layer=='BORDER'and backing.anchor==AuctionPortraitTexture)
assert(auction.anchor==AuctionPortraitTexture and AuctionPortraitTexture:GetTexture()==nativePortrait)
assert(auction.edgeLevel==auction.level+1)
checkViewport(auction,58,52)
local auctionLoads=auction.loads
guid.target='another target';events:OnEvent('PLAYER_TARGET_CHANGED')
AuctionFrame_LoadUI();AuctionFrame_Show()
assert(auction.shown and auction.guid=='auctioneer one'and auction.loads==auctionLoads and not events.OnUpdate)
auction:OnUpdate(.7);assert(not auction.OnUpdate,'auction camera settling stops after loading')

guid.npc='different interaction';events:OnEvent('GOSSIP_SHOW')
assert(not auction.shown and not backing.shown and not auction.guid and auction.loads==auctionLoads)
AuctionFrame_Show()
events:OnEvent('UNIT_PORTRAIT_UPDATE','npc')
assert(not auction.shown and AuctionPortraitTexture:GetTexture()==nativePortrait)
guid.npc='auctioneer one';events:OnEvent('UNIT_PORTRAIT_UPDATE','npc')
assert(auction.shown and backing.shown)
npcInvisible=true;events:OnEvent('UNIT_PORTRAIT_UPDATE','npc')
assert(not auction.shown and not backing.shown and not auction.OnUpdate)
npcInvisible=false;npcModelMissing=true
events:OnEvent('UNIT_MODEL_CHANGED','npc')
assert(not auction.shown and not backing.shown and AuctionPortraitTexture:GetTexture()==nativePortrait,
 'a nil SetUnit return with an empty model preserves the native portrait')
npcModelMissing=false;events:OnEvent('UNIT_MODEL_CHANGED','npc')
assert(auction.shown and backing.shown and auction.guid=='auctioneer one')
guid.target=guid.npc;auctionLoads=auction.loads
events:OnEvent('UNIT_MODEL_CHANGED','target')
assert(auction.loads==auctionLoads+1 and auction.lastUnit=='npc','only the matched target event refreshes the NPC model')

local getAuctionModel=auction.GetModel
auction.GetModel=nil;events:OnEvent('UNIT_MODEL_CHANGED','npc')
assert(not auction.shown and not backing.shown)
auction.GetModel=getAuctionModel;events:OnEvent('UNIT_MODEL_CHANGED','npc')
assert(auction.shown and backing.shown)

settings.animatedPortraits=4;class.Apply()
assert(auction.shown and player.shown and target.shown)
reduced=true;class.Apply()
assert(not auction.shown and not backing.shown and not auction.OnUpdate and not events.AUCTION_HOUSE_CLOSED)
reduced=false;class.Apply();assert(auction.shown)
moduleEnabled=false;class.Apply();assert(not auction.shown and not backing.shown)
moduleEnabled=true;class.Apply();assert(auction.shown)
events:OnEvent('AUCTION_HOUSE_CLOSED')
class.Apply()
assert(not auction.shown and not backing.shown and not auction.guid)
AuctionFrame:Hide()

guid.npc=nil;AuctionFrame_Show()
guid.npc='different interaction';AuctionFrame_Show();events:OnEvent('UNIT_PORTRAIT_UPDATE','npc')
assert(not auction.shown and not backing.shown,'a session with no opening NPC cannot adopt a later unit')
AuctionFrame:Hide()
npcPlayer=true;AuctionFrame_Show()
assert(not auction.shown and not backing.shown,'the interaction token must identify an NPC')
AuctionFrame:Hide()
npcPlayer=false;guid.npc='auctioneer two';AuctionFrame_Show()
assert(auction.shown and auction.guid=='auctioneer two'and auction.lastUnit=='npc')
AuctionFrame:Hide()
assert(not auction.shown and not backing.shown and not auction.OnUpdate and not auction.guid)

local env=setmetatable({E={ApplyClassDefaults=noop},CreateFrame=function()
 return {RegisterEvent=noop,SetScript=noop}
end},{__index=_G})
setfenv(assert(loadfile('epoch-mods-setup-policy.lua')),env)()
for mode,expected in pairs({basic=1,balanced=1,enhanced=4})do
 assert(env.E.SetupPreset(mode).playerframe.animatedPortraits==expected,mode)
end
print('PASS: animated portrait modes, target changes, auctioneer identity and fallback, aura priority and restoration')

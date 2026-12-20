local settings,models,events={},{}
local guid={player='P',target='A'}
local function noop()end
local function frame()
 return {GetFrameLevel=function()return 4 end,GetAlpha=function(self)return self.alpha or 1 end,
  GetWidth=function(self)return self.width or 64 end,GetHeight=function()return 64 end,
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
  return {SetAllPoints=noop,EnableMouse=noop,CreateTexture=function()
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
 local model={EnableMouse=function(_,v)assert(not v)end,SetFrameLevel=noop,ClearAllPoints=noop,
  SetPoint=function(self,p,anchor,q,x,y)
   if q=='TOPLEFT'then self.anchor,self.x,self.y=anchor,x,y
   else assert(p=='CENTER'and q==p and x==0 and y==0)end
  end,
  IsShown=function(self)return self.shown end,IsVisible=function(self)return self.shown end,
  SetSize=function(self,w,h)assert(w==h);self.side=w end,
  Show=function(self)self.shown=true end,Hide=function(self)self.shown=false end,
  ClearModel=function(self)self.guid=nil end,SetCamera=function(self,n)self.camera=n end,
  SetUnit=function(self,unit)self.guid=guid[unit];self.loads=(self.loads or 0)+1 end}
 models[parent]=model
 return model
end
function UnitGUID(unit)return guid[unit]end
function UnitIsVisible(unit)return guid[unit]~=nil end
function UnitIsPlayer()return true end
function UnitClass()return 'Druid','DRUID'end
function SetPortraitTexture(texture)texture.texture='native'end
EpochModsStormscion={CPA={media='media/',schemas={interface={sections={}}},IsClientFlag=function(v)return v end},
 PlayerFrame={},Interface={},Settings=function()return settings end,ModuleEnabled=function()return true end}
dofile('epoch-mods-frame-presentation.lua')
local P=EpochModsStormscion.PlayerFrame
local class=P.ClassPortraits
class.Apply()
assert(not next(models)and not events)
settings.animatedPortraits=2
class.Apply()
local player=models[PlayerFrame]
assert(player.edge and player.shown and player.camera==0 and not models[TargetFrame])
local function checkViewport(model,diameter,inset)
 local diagonal=model.side*math.sqrt(2)
 local limit=diameter-(inset or 2)
 assert(diagonal<=limit and diagonal+math.sqrt(2)>limit)
end
checkViewport(player,64)
PlayerPortrait.width=48
class.Update('player')
checkViewport(player,48)
assert(player.loads==1)
class.BeforeAura()
P.portrait={auraTexture='buff'}
class.Update('player')
assert(not player.shown and PlayerPortrait.color==1)
P.portrait=nil
class.Update('player')
assert(player.shown)
settings.animatedPortraits=3
class.Apply()
local target=models[TargetFrame]
assert(not player.shown and target.guid=='A')
checkViewport(target,64,4)
guid.target='B'
events:OnEvent('PLAYER_TARGET_CHANGED')
assert(target.guid=='B')
guid.target=nil
events:OnEvent('PLAYER_TARGET_CHANGED')
assert(not target.shown and TargetFramePortrait.color==1)
guid.target='C'
settings.animatedPortraits=4
class.Apply()
assert(player.shown and target.shown)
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
assert(not preview.shown and sample.portrait.color==1)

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
assert(math.abs(projected.x-550)<.001 and math.abs(projected.y+100)<.001)
assert(math.abs(projected.side-target.side*.75)<.001)
assert(projected.side*math.sqrt(2)<64*.75)
offset=145;embedded:OnUpdate()
assert(math.abs(projected.y+55)<.001 and projected.loads==1)
offset=210;embedded:OnUpdate()
assert(not projected.shown and embedded.portrait.color==1)
offset=100;embedded:OnUpdate();assert(projected.shown)
embedded:OnHide();assert(not projected.shown)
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
settings.portraitEffects=false;class.Apply()
assert(not events.UNIT_MANA and not events.UPDATE_STEALTH and events.UPDATE_SHAPESHIFT_FORM)
local env=setmetatable({E={ApplyClassDefaults=noop},CreateFrame=function()
 return {RegisterEvent=noop,SetScript=noop}
end},{__index=_G})
setfenv(assert(loadfile('epoch-mods-setup-policy.lua')),env)()
for mode,expected in pairs({basic=1,balanced=1,enhanced=4})do
 assert(env.E.SetupPreset(mode).playerframe.animatedPortraits==expected,mode)
end
print('PASS: animated portrait modes, target changes, aura priority and restoration')

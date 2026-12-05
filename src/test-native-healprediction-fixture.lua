local T={now=100,objects={},messages={},settings={playerframe={enabled=true}},units={},incoming={},hots={},modifiers={},auras={},effects={},specialEffects={},cpaOwns={}}
local F={}
function F:GetName()return self.name end;function F:GetParent()return self.parent end
function F:SetAllPoints(parent)self.allPoints=parent or self.parent end
function F:EnableMouse()end
function F:SetFrameStrata(s)self.strata=s end;function F:GetFrameStrata()return self.strata or'MEDIUM'end
function F:SetFrameLevel(n)self.level=n end;function F:GetFrameLevel()return self.level or 2 end
function F:Hide()local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self)end end
function F:Show()local changed=not self.shown;self.shown=true;if changed and self.scripts.OnShow then self.scripts.OnShow(self)end end
function F:IsShown()return self.shown end
function F:IsVisible()return self.shown and(not self.parent or self.parent:IsVisible())end
function F:SetScript(e,fn)self.scripts[e]=fn end;function F:GetScript(e)return self.scripts[e]end
function F:HookScript(e,fn)
 local previous=self.scripts[e]
 self.scripts[e]=function(...)if previous then previous(...)end;fn(...)end
end
function F:RegisterEvent(e)self.events[e]=true end;function F:UnregisterEvent(e)self.events[e]=nil end
function F:UnregisterAllEvents()self.events={}end
function F:SetTexture(...)self.texture={...}end
function F:SetVertexColor(...)self.color={...}end
function F:SetAlpha(a)self.alpha=a end;function F:GetAlpha()return self.alpha end
function F:GetEffectiveAlpha()return self.alpha*(self.parent and self.parent:GetEffectiveAlpha()or 1)end
function F:SetPoint(...)self.points[#self.points+1]={...}end;function F:ClearAllPoints()self.points={}end
function F:SetWidth(w)self.width=w end;function F:SetHeight(h)self.height=h end
function F:GetWidth()return self.allPoints and self.allPoints:GetWidth()or self.width end
function F:GetHeight()return self.allPoints and self.allPoints:GetHeight()or self.height end
function F:CreateTexture()return CreateFrame('Texture',nil,self)end
function CreateFrame(kind,name,parent)
 local f=setmetatable({kind=kind,name=name,parent=parent,shown=true,alpha=1,width=100,height=12,points={},events={},scripts={},index=#T.objects+1},{__index=F})
 T.objects[#T.objects+1]=f;if name then _G[name]=f end;return f
end
UIParent=CreateFrame('Frame','UIParent')
for _,spec in ipairs({{'player','PlayerFrame','PlayerFrameHealthBar'},{'target','TargetFrame','TargetFrameHealthBar'},{'targettarget','TargetFrameToT','TargetFrameToTHealthBar'},{'focus','FocusFrame','FocusFrameHealthBar'}})do
 T.units[spec[1]]={guid=spec[1]..'-guid',hp=500,max=1000}
 local f=CreateFrame('Frame',spec[2],UIParent);f.healthbar=CreateFrame('StatusBar',spec[3],f)
end
GetTime=function()return T.now end
UnitExists=function(u)return T.units[u]~=nil end
UnitGUID=function(u)return T.units[u]and T.units[u].guid end
UnitHealth=function(u)return T.units[u]and T.units[u].hp or 0 end
UnitHealthMax=function(u)return T.units[u]and T.units[u].max or 0 end
UnitIsDeadOrGhost=function(u)return T.units[u]and T.units[u].dead or false end
UnitBuff=function(u,i)local a=T.auras[u]and T.auras[u][i];if a then return unpack(a,1,11)end end
GetSpellInfo=function(id)return'Spell'..tostring(id)end
InCombatLockdown=function()return T.combat or false end
local H={ALL_HEALS=23,HOT_HEALS=4}
T.callbacks={}
function H.RegisterCallback(owner,event,fn)T.callbacks[event]={owner=owner,fn=fn}end
function H.UnregisterAllCallbacks(owner)
 for event,cb in pairs(T.callbacks)do if cb.owner==owner then T.callbacks[event]=nil end end
end
function H:GetHealAmount(guid,kind,horizon)
 assert(horizon==T.now+5,'preserve original five-second horizon')
 return(kind==4 and T.hots or T.incoming)[guid]or 0
end
function H:GetHealModifier(guid)return T.modifiers[guid]or 1 end
local A={Enabled=true,Core={Effects={[17]=true,[543]=true,[999]=true},activeEffects={bySpell=T.effects}}}
function A.Unit_EffectsMap(guid)return T.effects[guid]end
function A.Unit_Effect()return 0 end
local S={Enabled=true,Core={Effects={[17]=true},activeEffects={bySpell=T.specialEffects}}}
function S.Unit_EffectsMap(guid)return T.specialEffects[guid]end
LibStub={GetLibrary=function(_,name)
 if name=='LibHealComm-4.0'then return H,117 elseif name=='AbsorbsMonitor-1.0'then return A elseif name=='SpecializedAbsorbs-1.0'then return S end
end}
DEFAULT_CHAT_FRAME={AddMessage=function(_,m)T.messages[#T.messages+1]=m end};SlashCmdList={}
local E={Settings=function(id)T.settings[id]=T.settings[id]or{};return T.settings[id]end,Print=function(s)T.messages[#T.messages+1]=s end}
EpochModsStormscion=E;T.E=E
function E.ModuleEnabled(id)return E.Settings(id).enabled~=false end
E.CPA={schemas={playerframe={sections={}}},RequestApply=function(id)T.pending=id end}
E.PlayerFrame={ApplySettings=function()end,OwnsAbsorb=function(unit)return T.cpaOwns[unit]or false end}
E.HealPredictionBackend={GetLibrary=function()if not T.missingBackend then return H,117 end end}
T.healComm=H
function T.aura(unit,id)
 T.auras[unit]=T.auras[unit]or{};T.auras[unit][#T.auras[unit]+1]={'Spell'..id,'','icon',1,false,30,T.now+30,'player',false,false,id}
end
function T.loadHost()
 dofile('epoch-mods-native-healing.lua');T.N=E.NativeHealPrediction
end
function T.login()T.N.driver.scripts.OnEvent(T.N.driver,'PLAYER_LOGIN')end
function T.loadLegacy()
 local first=#T.objects+1;dofile('staging-cpa-cooperation/TrueWoWHealPrediction.lua');T.legacy=T.objects[first]
end
function T.step(dt)
 T.now=T.now+dt
 local limit=#T.objects
 for i=1,limit do local f=T.objects[i];local fn=f.scripts.OnUpdate;if fn and f:IsVisible()then fn(f,dt)end end
end
return T

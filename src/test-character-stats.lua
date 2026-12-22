local function noop()end
local methods={}
local mt={__index=function(_,key)
 if methods[key]then return methods[key]end
 if key:match('^Set') or key:match('^Enable')or key:match('^Disable')or key:match('^Register')or key:match('^Unregister')then return noop end
end}
function CreateFrame(_,name,parent)
 local f=setmetatable({scripts={},shown=true,width=384,height=512,parent=parent},mt)
 if name then _G[name]=f end
 return f
end
function methods:CreateFontString()return CreateFrame()end
methods.CreateTexture=methods.CreateFontString
methods.GetThumbTexture=methods.CreateFontString
function methods:GetEffectiveScale()return 1 end
function methods:GetLeft()return 0 end
function methods:GetRight()return self.width end
function methods:GetWidth()return self.width end
function methods:GetHeight()return self.height end
function methods:SetSize(w,h)self.width,self.height=w,h end
function methods:GetNumPoints()return 0 end
function methods:ClearAllPoints()self.point=nil end
function methods:SetPoint(...)self.point={...}end
function methods:SetText(t)self.text=t end
function methods:GetText()return self.text end
function methods:SetScript(k,v)self.scripts[k]=v end
methods.HookScript=methods.SetScript
function methods:run(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
function methods:Show()if not self.shown then self.shown=true;self:run('OnShow')end end
function methods:Hide()if self.shown then self.shown=false;self:run('OnHide')end end
function methods:IsShown()return self.shown end
methods.IsVisible=methods.IsShown
UIParent=CreateFrame();UIParent:SetSize(1600,900)
CharacterFrame=CreateFrame();PaperDollFrame=CreateFrame();CharacterModelFrame=CreateFrame()
CharacterAttributesFrame=CreateFrame();CharacterResistanceFrame=CreateFrame()
GameTooltip={GetOwner=noop}
local cfg={['characterSheet.extendedStats']=true}
local dress={enabled=false}
local C={schemas={interface={sections={}}},Font=noop,StyleActionButton=noop,
 Get=function(_,k,d)if cfg[k]==nil then return d end;return cfg[k]end,
 Set=function(_,k,v)cfg[k]=v end}
EpochModsStormscion={CPA=C,Interface={ApplySettings=noop},ModuleEnabled=function()return true end,
 FeatureSettings={Register=noop,CanOwnFeature=function()return true end,Group=function(_,id)return id=='dressup' and dress or {}end}}
local level=46
function UnitArmor()return 500,1000 end
function UnitLevel(unit)return unit=='player'and 46 or level end
function UnitCanAttack()return true end
function PaperDollFrame_GetArmorReduction(armor,lvl)assert(armor==1000);return 100-lvl end
dofile('epoch-mods-character-controls.lua')
dofile('epoch-mods-character-stats.lua')
local I=EpochModsStormscion.Interface
local S=I.ExtendedStats
S.ApplySettings()
local button=I.Character.stats.button
assert(button.text=='Stats' and not S.button)
button:run('OnClick')
local p=S.panel
assert(p:IsShown() and not CharacterAttributesFrame:IsShown() and not CharacterResistanceFrame:IsShown())
assert(p.scrollRange==0 and p.point[5]==-14 and p:GetHeight()==414)
local armor
for _,r in ipairs(p.rows)do if r.caption=='Mitigation'then armor=r end end
assert(armor.value.text=='54.00%')
level=-1;p:run('OnEvent','PLAYER_TARGET_CHANGED');p:run('OnUpdate',.3)
assert(armor.value.text=='51.00%')
PaperDollFrame:Hide();assert(not p:IsShown());PaperDollFrame:Show();assert(p:IsShown())
p.close:run('OnClick');assert(not p:IsShown()and CharacterAttributesFrame:IsShown())
PaperDollFrame:Hide();PaperDollFrame:Show();assert(not p:IsShown())
cfg['characterSheet.extendedStats']=false;S.ApplySettings()
assert(not button:IsShown() and CharacterResistanceFrame:IsShown())
print('PASS: single Stats control, native model, mitigation, panel alignment and reopen state')

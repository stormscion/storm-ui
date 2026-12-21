local function noop()end
local enabled=true
local function own()return enabled end
local function fontString()
 return {size=15,width=36,SetText=function(self,text)self.text=text end,GetText=function(self)return self.text end,
  SetFont=function(self,path,size)self.size=size end,GetFont=function(self)return 'font',self.size,'OUTLINE'end,
  SetWidth=function(self,width)self.width=width end,GetWidth=function(self)return self.width end,
  GetStringWidth=function(self)return #self.text*self.size*.55 end,Hide=noop}
end
UIParent={CreateFontString=fontString}
function CreateFrame()return {RegisterEvent=noop,SetScript=noop}end
EpochModsStormscion={Resources={},CPA={schemas={interface={sections={}}},Font=function(fs,size)fs.size=size end},
 ModuleEnabled=own,Interface={RegisterSurfaceApply=noop},FeatureSettings={Register=noop,CanOwnFeature=own}}
local E=EpochModsStormscion
dofile('epoch-mods-fonts.lua')
dofile('epoch-mods-action-labels.lua')
dofile('cpa-horizontal-timers.lua')
local bar={shapeVersion={width=195},labelSize=15,name=fontString(),time=fontString()}
local cast=E.HorizontalBars.WriteLabels
local name='Teleport: Moonglade'
cast(bar,name,false,3)
assert(bar.name.text==name and bar.time.text=='3' and bar.time.width<30)
local width=bar.time.width
cast(bar,name,false,.6)
assert(bar.time.width==width and bar.time.text=='0.6' and bar.name.text==name)
cast(bar,string.rep('Long',16),false,1)
assert(not bar.name.text:find('%.%.%.') and bar.name:GetStringWidth()+width+15<=195)
cast(bar,'Heal',false,1)
assert(bar.name.size==15 and bar.name.text=='Heal')
cast(bar,'Heal',false,2,'7')
assert(bar.name.text=='Heal','unknown ranks stay hidden')
local lookups=0
function GetNumSpellTabs()return 2 end
function GetSpellTabInfo(i)return nil,nil,i-1,1 end
function GetSpellName(i)lookups=lookups+1;return 'Heal',i==1 and 'Rank 7'or 'Rang 10'end
local lower=E.HorizontalBars.IsDownrank
bar.downrank=lower('Heal','7')
cast(bar,'Heal',false,2,'7')
assert(bar.name.text=='Heal 7')
bar.downrank=lower('Heal','10')
cast(bar,'Heal',false,2,'10')
assert(bar.name.text=='Heal'and not lower('Heal',nil)and not lower('Other','1')and lookups==2)
bar.showRank=true
cast(bar,'Heal',false,2,'7')
assert(bar.name.text=='Heal 7'and bar.time.text=='2')
cast(bar,'Heal',false,1,'10')
assert(bar.name.text=='Heal 10')
cast(bar,'Heal',false,1)
assert(bar.name.text=='Heal')
bar.iconSpace=22
cast(bar,name,false,.5,'12')
assert(bar.name.text:match(' 12$')and bar.name:GetStringWidth()+22+width+15<=195)
local button={GetName=function()return 'ActionButton1'end,GetWidth=function()return 36 end}
ActionButton1HotKey=fontString()
local label=ActionButton1HotKey
local fit=E.Interface.ActionsErrors.FitHotkey
for _,text in ipairs({'s-5','SHIFT-MOUSEWHEELUP','s-Spacebar','c-BUTTON12','s-F12','a-1'})do
 label.text=text;fit(button)
 assert(label:GetStringWidth()<=34 and label.text~=''and not label.text:find('%.%.%.'),text)
 enabled=false;fit(button);assert(label.size==15 and label.text==text);enabled=true
end
print('PASS: compact cast countdown, spell labels and reversible action hotkeys')

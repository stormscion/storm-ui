assert(_VERSION=='Lua 5.1')

local function noop()end
function CreateFrame()return {SetScript=noop,RegisterEvent=noop,UnregisterEvent=noop}end

local style={enabled=true,scale=1}
local groups={tooltipStyle=style,tooltipAnchor={mode=1},tooltipDetails={},tooltipCombat={}}
local ownsTooltips,nameplatesEnabled=true,true
local nameplates={}
local E={
 Interface={RegisterSurfaceApply=noop},
 ModuleEnabled=function(module)return module~='nameplates' or nameplatesEnabled end,
 Settings=function(module)assert(module=='nameplates');return nameplates end,
 Nameplates={},
 FeatureSettings={Register=noop,CanOwnFeature=function()return ownsTooltips end,
  Group=function(_,name)return assert(groups[name],name)end},
 CPA={IsClientFlag=function(v)return v==1 or v==true end,schemas={interface={sections={}}}},
}
EpochModsStormscion=E

local function fontLine()
 return {
  SetText=function(self,text)self.text=text end,
  GetStringWidth=function(self)return #self.text:gsub('\194\160',' ')*6 end,
  GetText=function(self)return self.text end,
  SetTextColor=function(self,...)self.color={...}end,
 }
end
local stars={}
local tooltip={
 HookScript=function(self,event,fn)self[event]=fn end,
 IsShown=noop,GetScale=function()return 1 end,SetScale=noop,
 GetName=function()return 'GameTooltip'end,
 GetUnit=function()return 'Wolf','mouseover'end,
 NumLines=function(self)return self.count end,
 AddLine=function(self,text)
  self.count=self.count+1
  local key='GameTooltipTextLeft'..self.count
  _G[key]=_G[key] or fontLine()
  _G[key]:SetText(text)
 end,
 CreateTexture=function(_,_,layer)
  assert(layer=='OVERLAY')
  local star={
   SetTexture=function(self,path)self.path=path end,
   SetTexCoord=function(self,...)self.coords={...}end,
   SetSize=function(self,...)self.size={...}end,
   SetPoint=function(self,...)self.point={...}end,
   SetDesaturated=function(self,silver)self.silver=silver end,
   SetVertexColor=function(self,...)self.color={...}end,
   Show=function(self)self.shown=true end,
   Hide=function(self)self.shown=false end,
  }
  stars[#stars+1]=star
  return star
 end,
}
GameTooltip=tooltip

local level,reaction,kind,creature=33,2,'normal','Beast'
local tapped,tappedByPlayer,player=false,false,false
function UnitName(unit)if unit=='mouseover'then return 'Wolf'end;return 'Scout'end
function UnitPVPName()return 'Private Wolf'end
function UnitIsPlayer()return player end
function UnitIsTapped()return tapped end
function UnitIsTappedByPlayer()return tappedByPlayer end
function UnitLevel()return level end
function UnitReaction()return reaction end
function UnitClassification()return kind end
function UnitCreatureType()return creature end
function UnitClass()return 'Warrior','WARRIOR'end
function GetGuildInfo()return 'My Guild','Member'end
function UnitIsInMyGuild()return 1 end
function UnitIsUnit()return false end
RAID_CLASS_COLORS={WARRIOR={r=1,g=.5,b=0}}
function GetQuestDifficultyColor(value)
 assert(value==level and value>0)
 if value==33 then return {r=1,g=1,b=0}end
 return {r=0,g=1,b=0}
end

dofile('epoch-mods-tooltip-style.lua')
E.Interface.Tooltips.ApplySettings()

local function hover(...)
 tooltip:OnTooltipCleared()
 tooltip.count=0
 tooltip:AddLine('Native Wolf')
 for index=1,select('#',...)do tooltip:AddLine(select(index,...))end
 tooltip:OnTooltipSetUnit()
end
local function checkLine(index,expected)
 local actual=_G['GameTooltipTextLeft'..index]:GetText()
 assert(actual==expected,('Line %d expected %q, got %q'):format(index,expected,actual))
end

hover('<Pack Leader>','|cffffff00Level 33|r Beast','Level 33 required for quest','NPC ID: 133')
checkLine(1,'|cffffff00[33] Wolf|r')
checkLine(2,'<Pack Leader>');checkLine(3,'Beast')
checkLine(4,'Level 33 required for quest');checkLine(5,'NPC ID: 133')
assert(tooltip:NumLines()==5 and #stars==0)

local indent=('\194\160'):rep(2)
kind='elite'
hover('Level 33 Elite Beast')
checkLine(1,'|cffffff00[33'..indent..'] Wolf|r');checkLine(2,'Beast')
assert(stars[1].shown and not stars[1].silver and stars[1].color[2]==.92)
assert(stars[1].path==[[Interface\Glues\CharacterSelect\Glues-AddOn-Icons]])
assert(table.concat(stars[1].coords,',')=='0.75,1,0,1' and stars[1].size[1]==10)
assert(stars[1].point[2]==GameTooltipTextLeft1 and stars[1].point[4]==19)

kind='rareelite'
hover('Level 33 Elite Beast','Quest objective 1/4')
checkLine(1,'|cffffff00[33'..indent..indent..'] Wolf|r');checkLine(2,'Beast')
checkLine(3,'Quest objective 1/4')
assert(stars[1].shown and not stars[1].silver and stars[2].shown and stars[2].silver)
tooltip:OnHide()
assert(not stars[1].shown and not stars[2].shown)

kind='rare'
hover('Level 33 Beast')
checkLine(1,'|cffffff00[33'..indent..'] Wolf|r');checkLine(2,'Beast')
assert(stars[1].shown and stars[1].silver and not stars[2].shown)
tooltip:OnTooltipCleared()
assert(not stars[1].shown)

nameplates.npCompactClassification=false
kind='rareelite'
hover('Level 33 Elite Beast')
checkLine(1,'|cffffff00[33+ Rare] Wolf|r');checkLine(2,'Beast')
assert(not stars[1].shown and not stars[2].shown)
nameplates.npCompactClassification=true
nameplatesEnabled=false
kind='elite'
hover('Level 33 Elite','Skinnable')
checkLine(1,'|cffffff00[33+] Wolf|r');checkLine(2,'');checkLine(3,'Skinnable')
assert(not stars[1].shown)

nameplatesEnabled=true
level,kind=-1,'worldboss'
hover('Level ?? Beast')
checkLine(1,'|cffff3333[??] Wolf|r');checkLine(2,'Beast')
assert(not stars[1].shown)
hover('Level ?? Corpse','Skinnable')
checkLine(2,'Corpse');checkLine(3,'Skinnable')

level,kind,creature=12,'normal','Wildtier'
UNIT_TYPE_LEVEL_TEMPLATE='Stufe %d: %s'
hover('Stufe 12: Wildtier','Stufe 12: Quest')
checkLine(1,'|cff00ff00[12] Wolf|r');checkLine(2,'Wildtier');checkLine(3,'Stufe 12: Quest')
UNIT_TYPE_LEVEL_TEMPLATE=nil
creature='Beast'
hover('Level 12 (Beast)')
checkLine(2,'Beast')

tapped=true
hover('Level 12 Beast')
checkLine(1,'|cff00ff00[12] |r|cff999999Wolf|r');checkLine(2,'Beast')
tappedByPlayer=1
hover('Level 12 Beast')
checkLine(1,'|cff00ff00[12] Wolf|r')
tapped,tappedByPlayer=false,false

reaction=5
hover('Level 12 Beast')
checkLine(1,'|cff33ff66Wolf|r');checkLine(2,'Level 12 Beast')
reaction=4
hover('Level 12 Beast')
checkLine(1,'|cffffff00Wolf|r');checkLine(2,'Level 12 Beast')

reaction,player=2,1
groups.tooltipDetails.ownRank=true
hover('<My Guild>','Level 12 Human','PvP Enabled')
checkLine(1,'|cffff7f00Private Wolf|r');checkLine(2,'|cff9bb2eaMy Guild - Member|r')
checkLine(3,'Level 12 Human |cffff7f00Warrior|r');checkLine(4,'PvP Enabled')

player=false
groups.tooltipDetails.target=true
hover('Level 12 Beast','Quest objective 2/4')
checkLine(2,'Beast');checkLine(3,'Quest objective 2/4')
checkLine(4,'Target: |cffff7f00Scout|r')
tooltip:OnTooltipSetUnit()
assert(tooltip:NumLines()==4)

style.enabled=false
level,kind=33,'elite'
hover('Level 33 Elite Beast')
checkLine(1,'Native Wolf');checkLine(2,'Level 33 Elite Beast')
assert(table.concat(GameTooltipTextLeft1.color,',')=='1,1,0' and not stars[1].shown)

style.enabled,ownsTooltips=true,false
hover('Level 33 Elite Beast')
checkLine(1,'Native Wolf');checkLine(2,'Level 33 Elite Beast')
assert(not stars[1].shown)

print('PASS: hostile level and classification, nameplate stars, native rows, and tooltip settings (Lua 5.1)')

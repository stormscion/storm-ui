local function noop()end
local called,links=0,0
local function button(id,kind)
 local b={type=kind,GetID=function()return id end,IsShown=function()return true end}
 function b:CreateTexture(_,layer)
  assert(layer=='OVERLAY')
  called=called+1
  return {SetTexture=noop,SetVertexColor=noop,SetSize=noop,
   SetPoint=function(self,_,anchor)self.anchor=anchor end,
   Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end}
 end
 return b
end
local rack={config={enabled=true,comparisonEnabled=true}}
local E={GearRack=rack}
EpochModsStormscion=E
function rack.ItemComparisonStatus(link)
 return link=='item:12'and 'clear_upgrade'or 'mixed'
end
local refresh
function QuestInfo_Display()end
function hooksecurefunc(name,action)assert(name=='QuestInfo_Display');refresh=action end
function GetQuestItemLink(kind,id)links=links+1;assert(kind=='choice'and id==1);return 'item:12'end
function GetQuestLogItemLink(kind,id)links=links+1;assert(kind=='reward'and id==1);return 'item:11'end
QuestInfoFrame={}
QuestInfoRewardsFrame={IsVisible=function()return true end}
QuestInfoItem1,QuestInfoItem1IconTexture=button(1,'choice'),{}
QuestInfoItem2=button(2,'choice');QuestInfoItem2.rewardType='spell'
dofile('epoch-mods-gear-advice.lua')
refresh()
local mark=QuestInfoItem1.stormGearUpgrade
assert(mark[1].anchor==QuestInfoItem1IconTexture and mark[2].visible and called==3 and links==1)
QuestInfoFrame.questLog=true;QuestInfoItem1.type='reward'
E.RefreshGearAdvice()
assert(not mark[1].visible and not mark[2].visible and not mark[3].visible and links==2)
QuestInfoFrame.questLog=false;QuestInfoItem1.type='choice'
refresh();assert(mark[3].visible and called==3)
rack.config.comparisonEnabled=false;refresh()
assert(not mark[1].visible and links==3,'disabled advice must not read item links')
local b=button(1)
E.PaintGearUpgrade(b,'item:11');assert(not b.stormGearUpgrade)
E.PaintGearUpgrade(b,'item:12');assert(b.stormGearUpgrade[1].visible)
E.PaintGearUpgrade(b,nil);assert(not b.stormGearUpgrade[1].visible)
print('PASS: shared gear marks, native quest choices, recycled spell rows and disabled advice')

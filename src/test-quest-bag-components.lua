EpochModsStormscion={}
dofile('epoch-mods-quest-data.lua')
local E=EpochModsStormscion
local D=E.QuestData
dofile('quest-data-local/StormUIQuestDataEpoch/Directory.lua')
D.selected=D.directories.Epoch
D.provider='Epoch'
dofile('quest-data-local/StormUIQuestDataEpochKalimdor/Data.lua')
function InCombatLockdown()return true end
local M={active={},bagItems={},order={},complete={},QuestVisible=function()return true end,
 CharacterCanAccept=function()return true end,EligibilityContext=function()return {}end}
local L={ChainsEnabled=function()return true end}
local file=assert(io.open('epoch-mods-quest-runtime.lua'))
local source=file:read('*a');file:close()
local handlers=assert(source:match('(local function itemStarter.-)local function appendTooltip'))
local append=assert(loadstring('local E,D,M,L=...\n'..handlers..'return appendBagItemQuests'))(E,D,M,L)
local function lines(item)
 local tip={Show=function(self)self.shown=true end,AddLine=function(self,text)self[#self+1]=text end}
 append(tip,item,'',0,1)
 assert((#tip>0)==not not tip.shown)
 return tip
end
for id=9251,9253 do
 assert(not D.ItemStarters(id),'fragments cannot start the quest directly')
 assert(lines(id)[1]=="Combine for quest: Cuergo's Gold")
end
assert(lines(9254)[1]=="Starts quest: Cuergo's Gold")
assert(#lines(6948)==0)
assert(lines(18779)[1]=='Combine for quest: Enchanted Thorium Platemail: Volume I')
M.complete[2882]=true
assert(#lines(9252)==0)
M.bagItems[18779]={{quest={id=7649,title='Volume I'}}}
E.QuestChains={ForQuest=function(id)assert(id==7649);return {step=2}end,
 Append=function(tip,id,route)tip:AddLine('Step '..route.step)end}
local tip=lines(18779)
assert(#tip==2 and tip[1]=='Quest: Volume I'and tip[2]=='Step 2')
print('PASS: assembled quest starters, components, chain steps and duplicate suppression')

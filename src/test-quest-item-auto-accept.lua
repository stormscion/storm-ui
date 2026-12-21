local function noop()end
local config={enabled=true,accept=true,turnIn=true,acceptLowLevel=false,overrideKey=1}
local settings={hideCommissions=true}
local moduleEnabled,canOwn=true,true
local title,questID,starterID,itemID,now,shift,alt,control,npc
local accepted,nativeUses=0,0
local quests={
 [101]={title='A letter from the bags',level=30},
 [102]={title='An old letter',level=8},
 [103]={title='Commission for Supplies',level=30},
}
local starters={[201]='101|A letter from the bags',[202]='102|An old letter',[203]='103|Commission for Supplies'}
EpochModsStormscion={
 CPA={IsClientFlag=function(v)return v==true or v==1 end,RegisterModule=noop},
 FeatureSettings={Register=noop,Initialize=noop,CanOwn=function()return canOwn end,
  Group=function(_,group)return group=='quests'and config or {}end},
 ModuleEnabled=function(group)return group=='gameplay'and moduleEnabled end,
 Settings=function()return settings end,
 Questing={},
 QuestData={selected=true,provider='Epoch',Quest=function(id)return quests[id]end,
  ItemStarters=function(id)return starters[id]end,NPCOffers=noop},
 QuestModel={QuestLevel=function(quest)return quest.level end,NPCId=noop},
}
function CreateFrame()
 return {events={},SetScript=function(self,key,fn)self[key]=fn end,
  RegisterEvent=function(self,event)self.events[event]=true end,
  UnregisterEvent=function(self,event)self.events[event]=nil end,
  UnregisterAllEvents=function(self)self.events={}end}
end
function hooksecurefunc(name,callback)
 local native=_G[name]
 _G[name]=function(...)native(...);callback(...)end
end
function GetAddOnMetadata()return '1'end
function GetNumQuestLogEntries()return 0 end
function GetTitleText()return title end
function GetQuestID()return questID end
function GetContainerItemQuestInfo()return nil,starterID end
function GetContainerItemLink()return itemID and 'item:'..itemID end
function UseContainerItem()nativeUses=nativeUses+1 end
function AcceptQuest()accepted=accepted+1 end
function GetTime()return now end
function UnitGUID()return npc end
function IsShiftKeyDown()return shift end
function IsAltKeyDown()return alt end
function IsControlKeyDown()return control end
QuestDifficultyColors={trivial={},standard={}}
function GetQuestDifficultyColor(level)
 return level<20 and QuestDifficultyColors.trivial or QuestDifficultyColors.standard
end

dofile('epoch-mods-questing-loader.lua')
dofile('epoch-mods-world-gameplay.lua')
local game=EpochModsStormscion.Gameplay
game.ApplySettings()
local frame=game.questsFrame
local function fire(event)
 if frame.events[event]then frame:OnEvent(event)end
end
local function detail(expected,label)
 local before=accepted
 fire('QUEST_DETAIL')
 assert(accepted-before==expected,label)
end
local function use(starts,id)
 starterID,itemID=starts,id
 local before=nativeUses
 UseContainerItem(0,1)
 assert(nativeUses==before+1,'native bag use still runs')
end

now=10;title=quests[101].title;questID=0
detail(0,'unknown direct detail stays manual')
use(101,201);detail(1,'native starter quest ID supplies difficulty')
detail(0,'starter context is consumed')
use(nil,201);detail(1,'the data pack identifies uncached starter items')
use(nil,999);detail(0,'ordinary item provides no quest identity')
use(101,201);title='Unrelated quest';detail(0,'a different detail cannot borrow the starter difficulty')
title=quests[101].title;use(101,201);now=16;detail(0,'expired starter context is discarded')
use(101,201);fire('QUEST_FINISHED');detail(0,'closing the quest clears starter context')
title=quests[102].title;use(102,202);detail(0,'gray quest stays manual')
config.acceptLowLevel=true;use(102,202);detail(1,'gray quest is accepted when enabled')
title=quests[103].title;use(103,203);detail(0,'suppressed commissions stay manual')
title=quests[101].title;shift=1;use(101,201);shift=nil;detail(0,'bypass is honored after releasing Shift')
config.overrideKey=2;alt=true;use(101,201);alt=nil;detail(0,'Alt can bypass a bag offer')
config.overrideKey=3;config.requireKey=true;use(101,201);detail(0,'required Control must be held')
control=1;use(101,201);control=nil;detail(1,'required modifier is read when the item is used')
config.requireKey=false;config.accept=false;use(101,201);detail(0,'accept setting gates bag offers')
config.accept=true;config.turnIn=false;use(101,201);detail(0,'turn-in setting gates quest automation')
config.turnIn=true;config.enabled=false;game.ApplySettings();use(101,201);detail(0,'quest automation can be disabled')
config.enabled=true;game.ApplySettings()
moduleEnabled=false;use(101,201);detail(0,'gameplay module ownership is required')
moduleEnabled=true;canOwn=false;use(101,201);detail(0,'another addon can own gameplay automation')
canOwn=true;config.acceptLowLevel=false
questID=101;detail(1,'native detail ID still supplies difficulty')
questID=0;npc='npc'
function GetNumAvailableQuests()return 1 end
function GetAvailableTitle()return title end
function GetAvailableQuestInfo()return nil end
function SelectAvailableQuest()detail(1,'NPC greeting still supplies native difficulty')end
fire('QUEST_GREETING')

print('PASS: bag quest acceptance, identity, difficulty, settings, modifiers and NPC fallback')

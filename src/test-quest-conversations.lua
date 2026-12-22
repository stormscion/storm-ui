local function noop()end
local config={enabled=true,turnIn=true,accept=true}
EpochModsStormscion={CPA={IsClientFlag=function(v)return v==true or v==1 end,RegisterModule=noop},
 FeatureSettings={Register=noop,CanOwn=function()return true end,Group=function()return config end},
 ModuleEnabled=function()return true end}
function CreateFrame()return {SetScript=function(self,key,fn)self[key]=fn end,RegisterEvent=noop}end
local shift,ready,result,options=false,false,nil,{'Shop','vendor','Please pay your bill','gossip'}
function IsShiftKeyDown()return shift end
function UnitGUID()return 'npc' end
function GetNumGossipOptions()return #options/2 end
function GetGossipOptions()return unpack(options)end
function GetNumGossipActiveQuests()return 1 end
function GetGossipActiveQuests()return 'Report',41,false,ready end
function GetNumGossipAvailableQuests()return 1 end
function GetGossipAvailableQuests()return 'New quest',41,false end
function SelectGossipAvailableQuest()result='offer'end
function SelectGossipActiveQuest()result='ready'end
function SelectGossipOption(i)result=i end
local detail={dialogue='Talk',quest={},ref={id=46199,kind='U'}}
EpochModsStormscion.QuestModel={NPCId=function()return 46199 end,units={[46199]={detail}}}
dofile('epoch-mods-world-gameplay.lua')
local game=EpochModsStormscion.Gameplay
local function check(want)
 result=nil
 game.questsFrame:OnEvent('GOSSIP_SHOW')
 assert(result==want,tostring(result))
end
ready=1;check('ready')
ready=false;shift=true;check(nil)
shift=false;check(2);check(nil)
game.gossipFrame:OnEvent('GOSSIP_CLOSED');check(2)
options={'Option A','gossip','Option B','gossip'};check(nil)
detail.line={done=true};check('offer')
function GetNumGossipActiveQuests()return 0 end
function GetNumGossipAvailableQuests()return 0 end
function IsAltKeyDown()return false end
function EpochModsStormscion.Print()error('Automatic dialogue must stay quiet')end
options={'Shop','vendor'};result=nil
game.gossipFrame:OnEvent('GOSSIP_SHOW');assert(result==1)
print('PASS: ready quests before dialogue before offers, manual override and ambiguous options')

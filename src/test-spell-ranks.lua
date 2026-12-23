-- Run from src with run-lua51.py.
local frames={}
local Frame={}
Frame.__index=Frame
local function noop()end
for _,method in ipairs({
 'SetSize','SetPoint','EnableMouse','SetFrameLevel','SetHitRectInsets','SetBackdrop','SetDesaturated',
 'SetAlpha','SetWidth','SetHeight','SetJustifyH','SetTexture','SetFrameStrata','SetClampedToScreen',
 'SetBackdropColor','RegisterForClicks','SetChecked','Enable','Disable','SetOwner','AddLine',
})do Frame[method]=noop end
function Frame:SetText(value)self.text=value end
function Frame:SetTextColor(red)self.red=red end
function Frame:SetBackdropBorderColor(red)self.border=red end
function Frame:SetHyperlink(link)self.link=link end
function Frame:GetFrameLevel()return 1 end
function Frame:GetName()return self.frameName end
function Frame:Show()self.shown=true end
function Frame:Hide()self.shown=false end
function Frame:IsShown()return self.shown end
function Frame:SetScript(event,handler)self[event]=handler end
Frame.HookScript=Frame.SetScript
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function CreateFrame(_,name,parent)
 local frame=setmetatable({frameName=name,events={},parent=parent},Frame)
 frames[#frames+1]=frame
 if name then _G[name]=frame end
 if name=='StormUIShowFutureSpellRanks'then _G[name..'Text']=CreateFrame('FontString',nil,frame)end
 return frame
end
local function fire(event,...)
 for _,frame in ipairs(frames)do if frame.events[event]then frame:OnEvent(event,...)end end
end
function wipe(t)for key in pairs(t)do t[key]=nil end end
BOOKTYPE_SPELL='spell'
SpellBookFrame=CreateFrame('Frame','SpellBookFrame')
GameTooltip=CreateFrame('Frame','GameTooltip')
SpellBookFrame.bookType,SpellBookFrame.selectedSkillLine=BOOKTYPE_SPELL,2
function SpellBookSkillLineTab_OnClick(line)SpellBookFrame.selectedSkillLine=line end
function hooksecurefunc(name,callback)
 local original=_G[name]
 _G[name]=function(...)original(...);callback()end
end

local class,race,level,guid='DRUID','NightElf',50,'druid'
local spells={
 [33786]={'Cyclone',''},
 [34026]={'Kill Command','Rank 1'},
 [1510]={'Volley','Rank 1'},[14294]={'Volley','Rank 2'},[14295]={'Volley','Rank 3'},
 [23920]={'Spell Reflection',''},
 [11416]={'Portal: Ironforge',''},[11417]={'Portal: Orgrimmar',''},
 [50769]={'Revive','Rank 1'},
 [900001]={'Trainer-only Spell','Rank 1'},
 [900002]={'Updated Spell','Rank 2'},
}
local tabs,services,trade={{'General','General',0,0},{'Balance','Balance',0,0},{'Restoration','Restoration',0,0}},{}
function UnitClass()return class,class end
function UnitRace()return race,race end
function UnitLevel()return level end
function UnitGUID()return guid end
function GetRealmName()return 'Reborn' end
function GetNumSpellTabs()return #tabs end
function GetSpellTabInfo(index)return unpack(tabs[index])end
function GetSpellInfo(id)
 local spell=spells[id]
 if spell then return spell[1],spell[2],'Icon' end
end
local learned={}
function GetSpellName(slot)return GetSpellInfo(learned[slot])end
function GetSpellLink(slot)return 'spell:'..learned[slot] end
function GetNumTrainerServices()return #services end
function GetTrainerServiceInfo(index)return unpack(services[index],1,3)end
local function serviceSchool(index)return services[index][4]end
GetTrainerServiceSkillLine=serviceSchool
function GetTrainerServiceLevelReq(index)
 if services[index][5]then return services[index][5]end
end
function GetTrainerServiceIcon()return 'Trainer Icon'end
function GetTrainerServiceDescription()return 'Trainer description'end
function IsTradeskillTrainer()return trade end

local enabled=true
EpochModsStormscionDB={}
EpochModsStormscion={
 ModuleEnabled=function()return true end,Interface={ApplySettings=noop},
 CPA={SetPanelAppearance=function(frame,role)frame.uiRole=role end,
  Get=function(_,key)return key=='spellBookFutureRanks'and enabled end,schemas={interface={sections={}}}},
}
function LoadAddOn(name)
 assert(name=='StormUISpellRanks')
 dofile('epoch-mods-spell-ranks-data.lua')
end
dofile('epoch-mods-spell-ranks.lua')
SpellBookFrame:Show()
SpellBookFrame:OnShow()
local function row(text)
 local panel=StormUIUnlearnedSpellbook
 assert(panel.uiRole=='window')
 if not panel:IsShown()then return end
 for _,entry in ipairs(panel.rows)do
  if entry:IsShown()and entry.name.text==text then return entry end
 end
end

local cyclone=assert(row('Cyclone'),'Bundled Cyclone is missing before a trainer visit')
assert(cyclone.spell==33786 and cyclone.required==46 and cyclone.border==1)
services={
 {'Balance',nil,'header'},
 {'Cyclone',nil,'available','Balance',47},
 {'Trainer-only Spell','Rank 1','available','',49},
 {'Offer With Unknown Level',nil,'available',nil},
 {'Different Profession',nil,'available','Alchemy',20},
 {'Restoration',nil,'header'},
 {'Restoration Offer',nil,'unavailable',nil,54},
 {'Unrecognized School',nil,'header'},
 {'Ignored Offer',nil,'available',nil,51},
}
fire('TRAINER_SHOW')
assert(row('Cyclone').required==47 and row('Cyclone').spell==33786)
assert(row('Trainer-only Spell Rank 1').required==49)
assert(row('Trainer-only Spell Rank 1').border==1)
assert(row('Offer With Unknown Level').required==nil and row('Offer With Unknown Level').level.text=='Unlearned')
assert(not row('Different Profession') and not row('Restoration Offer') and not row('Ignored Offer'))
row('Offer With Unknown Level'):OnEnter()
assert(GameTooltip.text=='Offer With Unknown Level')
SpellBookSkillLineTab_OnClick(3)
assert(row('Restoration Offer').border~=1)

-- Native trainers can provide the school solely through the current header.
GetTrainerServiceSkillLine=nil
services={{'Restoration',nil,'header'},{'Header Only Offer',nil,'available',nil,29}}
fire('TRAINER_UPDATE')
assert(row('Header Only Offer').required==29)
GetTrainerServiceSkillLine=serviceSchool
fire('TRAINER_CLOSED')
SpellBookSkillLineTab_OnClick(2)
assert(row('Trainer-only Spell Rank 1'))
assert(row('Offer With Unknown Level').level.text=='Level requirement unknown')
assert(row('Cyclone').required==47)

-- A renderer refresh suppresses learned spells and retains higher unlearned ranks.
learned={33786,900001}
tabs[2][4]=2
fire('SPELLS_CHANGED')
assert(not row('Cyclone') and not row('Trainer-only Spell Rank 1'))
services={{'Offer With Unknown Level',nil,'used','Balance',nil}}
fire('TRAINER_SHOW')
assert(not row('Offer With Unknown Level'))
fire('TRAINER_CLOSED')

trade=true
services={{'Balance',nil,'header'},{'Profession Recipe',nil,'available',nil,10}}
fire('TRAINER_SHOW')
assert(not row('Profession Recipe'))
assert(not EpochModsStormscionDB.spellbookTrainerOffers['Reborn:druid'].Balance['profession recipe\t'])
fire('TRAINER_CLOSED')
trade=false

local function switch(newClass,newRace,newGuid,...)
 enabled=false
 EpochModsStormscion.SpellRanks.Apply()
 class,race,guid=newClass,newRace,newGuid
 tabs={{'General','General',0,0},...}
 learned={}
 SpellBookSkillLineTab_OnClick(2)
 enabled=true
 EpochModsStormscion.SpellRanks.Apply()
end
switch('HUNTER','Orc','hunter',{'Beast Mastery','Beast Mastery',0,0},{'Marksmanship','Marksmanship',0,0})
assert(row('Kill Command Rank 1').required==56)
assert(not row('Trainer-only Spell Rank 1'))
services={{'Beast Mastery',nil,'header'},{'Hunter Trainer Spell',nil,'available',nil,12}}
fire('TRAINER_SHOW')
assert(row('Hunter Trainer Spell').required==12)
fire('TRAINER_CLOSED')
SpellBookSkillLineTab_OnClick(3)
assert(row('Volley Rank 1').spell==1510 and not row('Volley Rank 2'))
learned={14294}
tabs[3][4]=1
services={{'Volley','Rank 1','unavailable','Marksmanship',40}}
fire('SPELLS_CHANGED')
fire('TRAINER_SHOW')
assert(not row('Volley Rank 1') and not row('Volley Rank 2') and row('Volley Rank 3').spell==14295)
fire('TRAINER_CLOSED')

switch('WARRIOR','Human','warrior',{'Protection','Protection',0,0})
assert(row('Spell Reflection').required==54 and row('Spell Reflection').border~=1)
fire('PLAYER_LEVEL_UP',54)
assert(row('Spell Reflection').border==1)
switch('MAGE','Human','mage',{'Arcane','Arcane',0,0})
assert(row('Portal: Ironforge') and not row('Portal: Orgrimmar'))
switch('MAGE','Orc','mage2',{'Arcane','Arcane',0,0})
assert(row('Portal: Orgrimmar') and not row('Portal: Ironforge'))
switch('DRUID','NightElf','druid',{'Balance','Balance',0,0})
assert(row('Cyclone').required==47 and row('Trainer-only Spell Rank 1'))
assert(not row('Hunter Trainer Spell'))
print('Spellbook trainer and bundled rank regressions passed')

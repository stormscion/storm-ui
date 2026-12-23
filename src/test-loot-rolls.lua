local function noop()end
local methods={}
local function widget(parent)
 return setmetatable({parent=parent,hooks={},textures={}}, {__index=function(_,k)return methods[k]or (k:match('^[A-Z]')and noop or nil)end})
end
function methods:CreateFontString()return widget(self)end
function methods:CreateTexture(_,layer)
 local texture=widget(self)
 texture.layer=layer
 self.textures[#self.textures+1]=texture
 return texture
end
function methods:SetTexture(path)self.texture=path end
function methods:SetGradientAlpha(...)self.gradient={...}end
function methods:SetVertexColor(...)self.color={...}end
function methods:SetSize(w,h)self.width,self.height=w,h end
function methods:SetWidth(w)self.width=w end
function methods:SetPoint(point,...)self.points=self.points or {};self.points[point]={...}end
function methods:HookScript(key,fn)self.hooks[key]=fn end
methods.SetScript=methods.HookScript
function methods:Show()self.visible=true end
function methods:Hide()self.visible=false end
function methods:IsShown()return self.visible==true end
function methods:SetText(v)self.text=v end
function methods:GetParent()return self.parent end
function CreateFrame(_,name,parent)
 local frame=widget(parent)
 if name then _G[name]=frame end
 return frame
end
local clickedLink
function HandleModifiedItemClick(link)clickedLink=link end
local messages={}
local M={NewFeed=function()return {}end,Register=noop,preview={},feeds={loot={}},
 Show=function(_,text,_,number)messages[#messages+1]={text,number}end}
EpochModsStormscion={TextDisplays=M,CPA={Font=noop}}
dofile('cpa-common.lua')
EpochModsStormscion.CPA.Font=noop
local f=widget()
GroupLootFrame1=f
for _,key in ipairs({'needButton','greedButton','disenchantButton','passButton'})do
 f[key]=widget(f);f[key].stormRollCount=false
end
f.stormRollHook=false
local link='|cff0070dd|Hitem:42:0:0|h[Blade]|h|r'
function GetLootRollItemLink()return link end
function GetLootRollItemInfo()return 'icon','Blade',1,3 end
function UnitName()return 'Me'end
local now=10
function GetTime()return now end
function wipe(t)for k in pairs(t)do t[k]=nil end end
LOOT_ROLL_NEED='%s has selected Need for: %s'
LOOT_ROLL_GREED_SELF='You have selected Greed for: %s'
LOOT_ROLL_PASSED='%s passed on: %s'
LOOT_ROLL_ROLLED_NEED='Need Roll - %d for %s by %s'
LOOT_ROLL_WON='%s won: %s'
LOOT_ROLL_ALL_PASSED='Everyone passed on: %s'
LOOT_ROLL_YOU_WON_NO_SPAM_DE='You won: %2$s |cff818181(Disenchant - %1$d)|r'
LOOT_ROLL_DISENCHANT='%2$s: %1$s entzaubert'
dofile('epoch-mods-loot-progress.lua')
dofile('epoch-mods-loot-rolls.lua')
local R=M.Rolls
M.cfg={loot={}}
function GetNumRaidMembers()return 0 end
function GetNumPartyMembers()return 1 end
function UnitName(u)return u=='player'and 'Me'or 'Ana'end
function UnitClass()return 'Mage','MAGE'end
RAID_CLASS_COLORS={MAGE={r=0,g=1,b=1}}
R.Apply(true)
local function chat(t)M.LootEvent('CHAT_MSG_LOOT',t)end
f.rollID=11
M.LootEvent('START_LOOT_ROLL',11)
M.LootEvent('START_LOOT_ROLL',12)
chat('Ana has selected Need for: '..link)
chat('Ana passed on: '..link)
chat('You have selected Greed for: '..link)
chat(link..': Ben entzaubert')
local first,second=R.history[2],R.history[1]
assert(first.votes.Ana.choice==1 and second.votes.Ana.choice==4)
assert(first.votes.Me.choice==2 and first.votes.Ben.choice==3)
assert(f.needButton.stormRollCount.text==1 and f.greedButton.stormRollCount.visible)
chat('Need Roll - 87 for '..link..' by Ana')
M.LootEvent('CANCEL_LOOT_ROLL',11)
now=now+9
assert(first.counts[1]==1 and first.votes.Ana.number==87)
chat('Ana won: '..link)
assert(first.winner=='Ana'and messages[1][1]=='|cff00ffffAna|r won Blade'and messages[1][2]==87)
local p=R.Preview(false)
local function checkPanelArt(frame)
 local background=frame.textures[1]
 assert(background.layer=='BACKGROUND'and background.gradient[1]=='HORIZONTAL')
 assert(background.gradient[5]<1 and background.gradient[9]<background.gradient[5])
 assert(#frame.stormTrim==12 and frame.stormTrim[1].color[4]==.9)
 assert(frame.stormTrim[2].gradient[1]=='HORIZONTAL'and frame.stormTrim[3].gradient[1]=='VERTICAL')
end
local dice=[[Interface\Buttons\UI-GroupLoot-Dice-Up]]
checkPanelArt(p)
assert(p.width==264 and p.height==84 and p.title.width==178)
assert(p.title.points.TOPLEFT[1]==7 and p.title.textures[1].texture==dice and p.title.label.points.LEFT[3]==18)
assert(first.keep and p.roll==first and p.rows[1].label.text:find('Winner')and p.rows[1].label.text:find('00ffffAna')and p.rows[1].label.text:find('71e68a87'))
assert(p.winnerShade.visible and p.winnerShade.gradient[9]==0)
p.title.hooks.OnClick(p.title)
assert(clickedLink==link)
R.Toggle()
local history=StormUIRollHistory
checkPanelArt(history)
assert(history.width==476 and history.textures[14].texture==dice)
assert(history.rows[2].winnerShade.visible and not history.rows[1].winnerShade.visible)
assert(history.rows[2].result.text==p.rows[1].label.text and history.rows[1].result.text=='Rolling')
clickedLink=nil
history.rows[2].hooks.OnClick(history.rows[2])
assert(clickedLink==link)
R.Toggle()
p.hooks.OnMouseWheel(p,-1)
assert(p.rows[4].pass and p.rows[1].label.text:find('Winner'))
p.close.hooks.OnClick()
assert(p.roll==second and p.title.width==230 and not p.winnerShade.visible and not p.rows[3].label.text:find('Ana'))
p.rows[3].hooks.OnClick(p.rows[3])
assert(p.rows[3].label.text:find('Ana'))
R.Preview(true);assert(p.roll~=second)
local tooltipLines={}
GameTooltip=widget()
function GameTooltip:AddLine(text)tooltipLines[#tooltipLines+1]=text end
p.title.hooks.OnEnter(p.title)
assert(tooltipLines[1]:find('Stormforged Blade') and tooltipLines[2]=='Rolling')
p.title.hooks.OnLeave(p.title)
R.Preview(false);assert(p.roll==second)
GameTooltip=nil
f.rollID=12;f.hooks.OnShow(f)
assert(not f.needButton.stormRollCount.visible and f.passButton.stormRollCount.visible)
chat('Everyone passed on: '..link)
assert(second.passed and #messages==1 and not p.winnerShade.visible and p.rows[1].label.text=='All passed')
M.LootEvent('START_LOOT_ROLL',13)
assert(p.roll.id==13)
chat('You won: '..link..' |cff818181(Disenchant - 99)|r')
assert(R.history[1].winner=='Me'and R.history[1].votes.Me.number==99)
now=now+10;p.hooks.OnUpdate(p)
assert(p.roll.id==13 and p.visible)
for i=14,28 do M.LootEvent('START_LOOT_ROLL',i)end
assert(#R.history==12 and R.history[1].id==28)
p.prev.hooks.OnClick()
assert(p.roll.id==13)
M.LootEvent('CANCEL_LOOT_ROLL',28)
assert(R.history[1].cancelled)
R.Toggle();R.Toggle()
R.Apply(false)
assert(#R.history==0 and not f.passButton.stormRollCount.visible and not p.visible)
print('PASS: native roll art and badges, compact card controls, winner states and history')

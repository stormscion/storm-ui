-- Run from src with run-lua51.py.
local frames,Frame={},{}
Frame.__index=Frame
local function noop()end
for _,method in ipairs({
 'SetPoint','SetClampedToScreen','EnableMouse','EnableMouseWheel','SetAllPoints','SetTexture',
 'SetOrientation','SetValueStep','SetBackdrop','SetBackdropColor','SetNormalTexture','SetPushedTexture',
 'SetDisabledTexture','SetHighlightTexture','SetJustifyH','SetJustifyV','SetWordWrap','SetAutoFocus',
 'SetMaxLetters','SetFontObject','SetTextInsets','SetHitRectInsets','ClearFocus','LockHighlight',
 'UnlockHighlight','SetFrameLevel','Enable','Disable','SetTextColor',
})do Frame[method]=noop end
function Frame:SetSize(w,h)self.width,self.height=w,h end
function Frame:SetWidth(w)self.width=w end
function Frame:SetHeight(h)self.height=h end
function Frame:GetHeight()return self.height end
function Frame:GetFrameLevel()return 1 end
function Frame:GetName()return self.name end
function Frame:GetParent()return self.parent end
function Frame:GetStringWidth()return #self.text*5 end
function Frame:GetText()return self.text end
function Frame:SetText(text)self.text=text;if self.search then self.search.onChange(text)end end
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:Show()
 if self.shown then return end
 self.shown=true
 if self.scripts.OnShow then self.scripts.OnShow(self)end
end
function Frame:Hide()
 if not self.shown then return end
 self.shown=false
 if self.scripts.OnHide then self.scripts.OnHide(self)end
end
function Frame:SetScript(event,callback)self.scripts[event]=callback end
function Frame:HookScript(event,callback)
 local previous=self.scripts[event]
 self.scripts[event]=function(...)
  if previous then previous(...)end
  callback(...)
 end
end
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:SetMinMaxValues(lo,hi)self.lo,self.hi=lo,hi end
function Frame:SetValue(value)
 self.value=math.max(self.lo or 0,math.min(self.hi or 0,value))
 if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,self.value)end
end
function Frame:GetValue()return self.value or 0 end
function Frame:GetChecked()return self.checked end
function Frame:SetThumbTexture()self.thumb=CreateFrame('Texture',nil,self)end
function Frame:GetThumbTexture()return self.thumb end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:SetOwner(owner)self.owner=owner end
function Frame:GetOwner()return self.owner end
function Frame:ClearLines()
 self.lines={}
 if self.scripts.OnTooltipCleared then self.scripts.OnTooltipCleared(self)end
end
function Frame:AddLine(line)self.lines[#self.lines+1]=line end
function Frame:NumLines()return #self.lines end
function Frame:GetItem()return nil,self.link end
function CreateFrame(kind,name,parent)
 local frame=setmetatable({kind=kind,name=name,parent=parent,shown=true,scripts={},events={},lines={}},Frame)
 frames[#frames+1]=frame
 if name then _G[name]=frame end
 return frame
end
function hooksecurefunc(target,method,callback)
 local original=assert(target[method])
 target[method]=function(...)original(...);callback(...)end
end

local function fire(event,...)
 for _,frame in ipairs(frames)do
  if frame.events[event]then frame.scripts.OnEvent(frame,event,...)end
 end
 for _,frame in ipairs(frames)do
  if frame:IsVisible()and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame)end
 end
end
local function control(kind,text)
 for _,frame in ipairs(frames)do
  if frame.kind==kind and frame:IsVisible()and (not text or frame.text==text)then return frame end
 end
 error('Missing '..kind..' '..(text or ''))
end
local function click(frame)frame.scripts.OnClick(frame)end

local names={[401]='Learned Plans',[402]='Owned Plans',[403]='Missing Plans',[404]='Advanced Plans',
 [405]='Cloth Pattern',[406]='Unknown Rank Plans',[407]='Unmapped Plans',[408]='Uncached Pattern',
 [409]='Out of Stock Plans',[410]='Ordinary Sword',[411]='Ambiguous Plans',[500]='Crafted Output',[7288]='Reference Recipe'}
local stock={401,402,403,404,405,406,407,408,409,410,411,500}
local uncached={[408]=true}
local known={[101]=true}
local owned={[402]=1}
local bagSlot=403
local skills={{'Professions',1,1},{'Blacksmithing',nil,nil,100}}
local function link(id)return id and ('|Hitem:%d:0|h[%s]|h'):format(id,names[id])end
local function itemID(value)return type(value)=='number'and value or tonumber(value:match('item:(%d+)'))end
function GetItemInfo(value)
 local id=itemID(value)
 if names[id]and not uncached[id]then
  local class=(id==410 or id==500)and 'Weapon'or 'Recette'
  return names[id],link(id),nil,nil,nil,class
 end
end
function GetItemCount(id,includeBank)assert(includeBank);return owned[id]or 0 end
function GetMerchantNumItems()return #stock end
local reads=0
function GetMerchantItemLink(index)reads=reads+1;return link(stock[index])end
function GetMerchantItemInfo(index)
 local id=stock[index]
 return id and names[id],nil,25,1,id==409 and 0 or -1
end
function GetContainerItemLink()return link(bagSlot)end
function GetNumSkillLines()return #skills end
function GetSkillLineInfo(index)return unpack(skills[index],1,4)end
function GetSpellInfo(id)
 if id==2018 then return 'Blacksmithing' end
 if id==3908 then return 'Tailoring' end
 if id and id>=101 and id<=111 then return 'Recipe spell '..id end
end
function IsSpellKnown(id)return known[id]or false end
function InCombatLockdown()return false end
ITEM_CLASS_RECIPE='Recette'
ITEM_SPELL_KNOWN='Already known'
UIParent=CreateFrame('Frame')
MerchantFrame=CreateFrame('Frame',nil,UIParent);MerchantFrame:Hide()
GameTooltip=CreateFrame('GameTooltip','GameTooltip')
local nativeKnows
function Frame:SetHyperlink(item)
 self:ClearLines();self.link=item
 if not item then return end
 self:AddLine(names[itemID(item)])
 if nativeKnows then
  self:AddLine(ITEM_SPELL_KNOWN)
  local line=CreateFrame('FontString',self.name..'TextLeft2',self);line:SetText(ITEM_SPELL_KNOWN)
 end
 if self.scripts.OnTooltipSetItem then self.scripts.OnTooltipSetItem(self)end
end
function Frame:SetBagItem(bag,slot)self:SetHyperlink(GetContainerItemLink(bag,slot))end
function Frame:SetMerchantItem(index)self:SetHyperlink(GetMerchantItemLink(index))end

local function plan(spell,skill,rank,item)
 return {spell,skill,rank,500,5,0,item,0,0}
end
local recipes={
 [164]={plan(101,164,50,401),plan(102,164,50,402),plan(103,164,100,403),plan(104,164,140,404),
  plan(106,164,0,406),plan(109,164,50,409),plan(110,164,50,411)},
 [197]={plan(105,197,75,405),plan(111,197,75,411)},
}
local settings={professionPricing=false}
local loadable,loads,now=false,0,1
function GetTime()return now end
function LoadAddOn(name)
 assert(name=='StormUIProfessionData');loads=loads+1
 if loadable then EpochModsStormscion.ProfessionRecipes=recipes;return true end
 return nil,'DISABLED'
end
EpochModsStormscion={
 Interface={Professions={states={trainers={}},ApplySettings=noop}},
 Settings=function()return settings end,ModuleEnabled=function()return true end,
 CPA={SetPanelAppearance=noop,RegisterEscapeWindow=noop},
 UISearch={Attach=function(frame,options)frame.search=options end},
}
dofile('epoch-mods-profession-browser.lua')
local B=EpochModsStormscion.Interface.Professions.Browser

local function merchantStatus(index,expected)
 GameTooltip:SetMerchantItem(index)
 local line=GameTooltip.lines[#GameTooltip.lines]
 assert(line and line:find(expected,1,true),tostring(line)..' did not contain '..expected)
end
local function merchantRow(label,mark)
 for _,frame in ipairs(frames)do
  if frame.entry and frame:IsVisible()and frame.entry.label==label then
   assert(mark and frame.right.text==mark,'Unexpected mark for '..label)
   return frame
  end
 end
 assert(not mark,'Missing row for '..label)
end

merchantStatus(3,'[?] Status unknown')
merchantStatus(3,'[?] Status unknown')
assert(loads==1,'Optional pack failure is throttled')
now=now+16
loadable=true
merchantStatus(3,'[M] Missing · Blacksmithing (100)')
merchantStatus(1,'[L] Learned')
merchantStatus(2,'[O] Already owned')
merchantStatus(4,'[S] Insufficient skill')
merchantStatus(6,'[?] Status unknown')
merchantStatus(7,'[?] Status unknown')
merchantStatus(11,'[?] Status unknown')
local spellKnown=IsSpellKnown;IsSpellKnown=nil
merchantStatus(3,'[?] Status unknown')
IsSpellKnown=spellKnown
nativeKnows=true
merchantStatus(3,'[L] Learned')
nativeKnows=false
fire('SPELLS_CHANGED')
GameTooltip:SetBagItem(0,1)
assert(#GameTooltip.lines==2 and GameTooltip.lines[2]:find('[O] Already owned',1,true))
GameTooltip:SetBagItem(0,1)
assert(#GameTooltip.lines==2,'Repeated tooltip population should not duplicate the status')
bagSlot=401;GameTooltip:SetBagItem(0,1)
assert(GameTooltip.lines[2]:find('[L] Learned',1,true))
bagSlot=407;GameTooltip:SetBagItem(0,1)
assert(GameTooltip.lines[2]=='[?] Status unknown')
bagSlot=500;GameTooltip:SetBagItem(0,1)
assert(#GameTooltip.lines==1,'Crafted output is not a plan')
GameTooltip:SetHyperlink(link(403))
assert(#GameTooltip.lines==1,'Discovery is scoped to bag and merchant tooltips')

MerchantFrame:Show();fire('MERCHANT_SHOW')
local open=control('Button','Vendor recipes');click(open)
merchantRow('Learned Plans','[L]');merchantRow('Owned Plans','[O]')
merchantRow('Missing Plans','[M]');merchantRow('Advanced Plans','[S]')
merchantRow('Cloth Pattern','[?]');merchantRow('Uncached Pattern')
merchantRow('Unmapped Plans','[?]');merchantRow('Out of Stock Plans (sold out)','[M]')
merchantRow('Ordinary Sword');merchantRow('Crafted Output')
local row=merchantRow('Missing Plans','[M]');row.scripts.OnEnter(row)
assert(#GameTooltip.lines==2 and GameTooltip.lines[2]:find('[M] Missing',1,true))
row.scripts.OnLeave(row)

local filter=control('CheckButton');filter.checked=true;click(filter)
merchantRow('Cloth Pattern');merchantRow('Unmapped Plans');merchantRow('Missing Plans','[M]')
skills[2]=nil;fire('SKILL_LINES_CHANGED');merchantRow('Missing Plans')
filter.checked=false;click(filter);merchantRow('Missing Plans','[?]')
skills[2]={'Blacksmithing',nil,nil,140};fire('SKILL_LINES_CHANGED');merchantRow('Advanced Plans','[M]')
owned[403]=1;fire('BAG_UPDATE',0);merchantRow('Missing Plans','[O]')
known[103]=true;fire('SPELLS_CHANGED');merchantRow('Missing Plans','[L]')
uncached[408]=nil;fire('GET_ITEM_INFO_RECEIVED',408,true);merchantRow('Uncached Pattern','[?]')

local search=control('EditBox');reads=0;search:SetText('tailoring')
merchantRow('Cloth Pattern','[?]');merchantRow('Learned Plans')
search:SetText('')
assert(reads==0,'Filtering should reuse the visible stock snapshot')
nativeKnows=true;merchantStatus(4,'[L] Learned');fire('UPDATE_FOR_TEST')
merchantRow('Advanced Plans','[L]')
nativeKnows=false
stock={406};fire('MERCHANT_UPDATE');merchantRow('Unknown Rank Plans','[?]');merchantRow('Missing Plans')
fire('MERCHANT_CLOSED');merchantRow('Unknown Rank Plans')
settings.professionRecipes=false;B.Apply()
GameTooltip:SetMerchantItem(1);assert(#GameTooltip.lines==1)
assert(not open:IsShown())
print('Recipe discovery and tooltip regressions passed')

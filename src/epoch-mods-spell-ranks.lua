-- Native spellbook layout with read-only rows for verified class ranks.
do
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local R={};E.SpellRanks=R
local setting='spellBookFutureRanks'
local book=SpellBookFrame
local nativeTalents
local index,rows,dirty={}, {}, true
local known,knownDirty={},true
local knownNames,knownRanks,knownOffers={},{},{}
local trainerOffers,trainerStatus={},{}
local trainerOpen
local selected,page=1,1
local checkbox,driver,panel
local PAGE_SIZE=10
local playerLevel
local earlyTalents='talentsAtLevelOne'
local raceMasks={Human=1,Orc=2,Dwarf=4,NightElf=8,Scourge=16,Tauren=32,Gnome=64,Troll=128,BloodElf=512,Draenei=1024}
local function available()
 return book and GetSpellTabInfo and GetNumSpellTabs and GetSpellLink
end
local function playerBook()return R.active and book.bookType==BOOKTYPE_SPELL end
local function lookup()
 for _,chain in ipairs(E.FutureRankChains)do
  for rank=1,#chain-1,2 do
   local id=chain[rank]
   if index[id]~=nil then index[id]=false
   else index[id]={chain=chain,position=rank}end
  end
 end
end
local function spellID(slot)
 local link=GetSpellLink(slot,BOOKTYPE_SPELL)
 return link and tonumber(link:match('spell:(%d+)'))
end
local function offerKey(name,rank)return name:lower()..'\t'..(rank or ''):lower()end
local function rankNumber(rank)return tonumber((rank or ''):match('(%d+)%s*$'))end
local function refreshKnownSpells()
 if not knownDirty then return end
 wipe(known);wipe(knownNames);wipe(knownRanks);wipe(knownOffers)
 for tab=1,GetNumSpellTabs()do
  local _,_,offset,count=GetSpellTabInfo(tab)
  for slot=(offset or 0)+1,(offset or 0)+(count or 0)do
   local id=spellID(slot)
   if id then known[id]=true end
   local name,rank=GetSpellName(slot,BOOKTYPE_SPELL)
   if name then
    local key=name:lower()
    knownNames[key]=true
    knownOffers[offerKey(name,rank)]=true
    knownRanks[key]=math.max(knownRanks[key]or 0,rankNumber(rank)or 0)
   end
  end
 end
 knownDirty=false
end
local function classTab(name,icon)
 local class=select(2,UnitClass('player'))
 local tabs=E.UnlearnedClassSpells and E.UnlearnedClassSpells[class]
 if not tabs then return end
 local path=type(icon)=='string'and icon:lower()
 for _,tab in ipairs(tabs)do
  if name==tab[1] or path==tab[2]:lower()then return tab end
 end
end
local function loadTrainerOffers()
 local db=EpochModsStormscionDB
 local guid=UnitGUID and UnitGUID('player')
 local realm=GetRealmName and GetRealmName()
 if not guid or not realm or type(db)~='table'then return end
 db.spellbookTrainerOffers=db.spellbookTrainerOffers or {}
 local key=realm..':'..guid
 db.spellbookTrainerOffers[key]=db.spellbookTrainerOffers[key]or {}
 trainerOffers=db.spellbookTrainerOffers[key]
end
local function scanTrainer()
 if not GetNumTrainerServices or not GetTrainerServiceInfo or not IsTradeskillTrainer
     or IsTradeskillTrainer()then return end
 local schools={}
 for line=2,GetNumSpellTabs()do
  local name,icon=GetSpellTabInfo(line)
  local tab=classTab(name,icon)
  if tab then
   if name then schools[name]=tab[1]end
   schools[tab[1]]=tab[1]
  end
 end
 wipe(trainerStatus)
 local header
 for i=1,(GetNumTrainerServices()or 0)do
  local name,rank,status=GetTrainerServiceInfo(i)
  if status=='header'then header=schools[name]
  elseif name and (status=='available'or status=='unavailable'or status=='used')then
   local skill=GetTrainerServiceSkillLine and GetTrainerServiceSkillLine(i)
   local school
   if skill and skill~=''then school=schools[skill]else school=header end
   if school then
    local key=offerKey(name,rank)
    local offers=trainerOffers[school]or {}
    trainerOffers[school]=offers
    if status=='used'then offers[key]=nil
    else
     trainerStatus[school]=trainerStatus[school]or {}
     trainerStatus[school][key]=status
     local level=GetTrainerServiceLevelReq and tonumber((GetTrainerServiceLevelReq(i)))
     offers[key]={name=name,rank=rank,level=level,icon=GetTrainerServiceIcon and GetTrainerServiceIcon(i),
      description=GetTrainerServiceDescription and GetTrainerServiceDescription(i)}
    end
   end
  end
 end
 dirty=true
end
local function inRaceMask(mask,race)
 return race and math.floor(mask/race)%2==1
end
local function addClassSpells(missing,seen,candidates)
 local race=raceMasks[select(2,UnitRace('player'))]
 for i=1,#candidates,5 do
  local spell,level,form,races,excluded=candidates[i],candidates[i+1],candidates[i+2],candidates[i+3],candidates[i+4]
  if not known[spell] and (spell~=5487 or not known[9634])
      and (races==0 or inRaceMask(races,race))and not inRaceMask(excluded,race)then
   local name=GetSpellInfo(spell)
   local key=name and name:lower()
   if key and not seen[key]then
    missing[#missing+1]={spell=spell,level=level,form=form,sortName=key}
    seen[key]=true
   end
  end
 end
end
local function mergeTrainerSpells(school)
 local offers=trainerOffers[school]
 if not offers then return end
 local listed={}
 for _,row in ipairs(rows)do
  local name,rank=GetSpellInfo(row.spell)
  if name then listed[offerKey(name,rank)]=row end
 end
 local status=trainerStatus[school]or {}
 for key,offer in pairs(offers)do
  local name,rank=offer.name:lower(),rankNumber(offer.rank)
  local learned=knownOffers[key]or (rank and (knownRanks[name]or 0)>=rank)or (not rank and knownNames[name])
  if not learned then
   local row=listed[key]
   if not row then
    row={sortName=name,rank=rank and rank*2-1 or 0}
    rows[#rows+1]=row
   end
   row.level,row.offer,row.status=offer.level or row.level,offer,status[key]
  end
 end
end
local function currentRows(line,offset,count,tab)
 if line~=selected then page=1;selected=line;dirty=true end
 if not dirty then return rows end
 refreshKnownSpells();dirty=false
 local latest,names={},{}
 rows={};offset=offset or 0
 for slot=offset+1,offset+(count or 0)do
  local id=spellID(slot)
  local learned=GetSpellName(slot,BOOKTYPE_SPELL)
  if learned then names[learned:lower()]=true end
  local family=id and index[id]
  if family and family.position>(latest[family.chain]or 0)then latest[family.chain]=family.position end
 end
 for chain,position in pairs(latest)do
  for i=position+2,#chain-1,2 do
   local spell=chain[i];local spellName=not known[spell]and GetSpellInfo(spell)
   if spellName then rows[#rows+1]={spell=spell,level=chain[i+1],previous=chain[i-2],sortName=spellName:lower(),rank=i}end
  end
 end
 addClassSpells(rows,names,tab[3])
 mergeTrainerSpells(tab[1])
 table.sort(rows,function(a,b)
  if a.level~=b.level then return (a.level or math.huge)<(b.level or math.huge)end
  if a.sortName~=b.sortName then return a.sortName<b.sortName end
  if (a.rank or 0)~=(b.rank or 0)then return (a.rank or 0)<(b.rank or 0)end
  return (a.spell or 0)<(b.spell or 0)
 end)
 return rows
end
local function toggleTalentPreview(...)
 local level=UnitLevel('player')or 0
 if not E.ModuleEnabled('interface') or C.Get('interface',earlyTalents,true)==false
     or level<1 or level>=(SHOW_TALENT_LEVEL or 10)then return nativeTalents(...)end
 if PlayerTalentFrame and PlayerTalentFrame:IsShown()then
  HideUIPanel(PlayerTalentFrame)
  return
 end
 TalentFrame_LoadUI()
 if PlayerTalentFrame_Toggle then
  local group=GetActiveTalentGroup()
  PlayerTalentFrame_Toggle(false,group and group>0 and group or 1)
 end
end
local function missingForm(form)
 local cat,bear=known[768],known[5487]or known[9634]
 if form==1 and not cat then return GetSpellInfo(768)or'Cat Form'end
 if form==2 and not bear then return GetSpellInfo(5487)or'Bear Form'end
 if form==3 and not(cat or bear)then return (GetSpellInfo(768)or'Cat Form')..' or '..(GetSpellInfo(5487)or'Bear Form')end
end
local function future(parent,position)
 local f=CreateFrame('Frame',nil,parent);f:SetSize(24,24);f:SetPoint('TOPLEFT',parent,'TOPLEFT',14,-38-(position-1)*29);f:EnableMouse(true)
 f:SetFrameLevel(parent:GetFrameLevel()+1)
 f:SetHitRectInsets(0,-201,0,0)
 f:SetBackdrop({edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1})
 f.art=f:CreateTexture(nil,'ARTWORK');f.art:SetPoint('TOPLEFT',f,'TOPLEFT',2,-2);f.art:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-2,2)
 f.art:SetDesaturated(true);f.art:SetAlpha(.62)
 f.name=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');f.name:SetPoint('LEFT',f,'RIGHT',7,6);f.name:SetWidth(194);f.name:SetHeight(13);f.name:SetJustifyH('LEFT')
 f.level=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');f.level:SetPoint('LEFT',f,'RIGHT',7,-7);f.level:SetWidth(194);f.level:SetJustifyH('LEFT')
 f:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  if self.spell then GameTooltip:SetHyperlink('spell:'..self.spell)
  else
   GameTooltip:SetText(self.label)
   if self.description and self.description~=''then GameTooltip:AddLine(self.description,1,1,1,true)end
  end
  if self.required and self.required>0 then GameTooltip:AddLine('Requires level '..self.required,.85,.78,.56)end
  if self.requirement then GameTooltip:AddLine('Requires '..self.requirement,.85,.78,.56)end
  GameTooltip:Show()
 end)
 local function hideTooltip(self)if GameTooltip:GetOwner()==self then GameTooltip:Hide()end end
 f:SetScript('OnLeave',hideTooltip);f:SetScript('OnHide',hideTooltip)
 return f
end
local function showRow(f,row)
 if not row then f:Hide();return end
 local name,rank,icon
 if row.spell then name,rank,icon=GetSpellInfo(row.spell)
 else name,rank,icon=row.offer.name,row.offer.rank,row.offer.icon end
 if not name then f:Hide();return end
 f.spell,f.required=row.spell,row.level
 f.description=row.offer and row.offer.description
 local form=missingForm(row.form)
 local needsRank=row.previous and not known[row.previous]
 f.requirement=row.status~='available'and (form or (needsRank and 'the previous rank'))or nil
 local levelMet=row.level and (playerLevel or UnitLevel('player'))>=row.level
 local ready=row.status=='available'or (levelMet and not f.requirement and row.status~='unavailable')
 local ranked=rank and rank~='' and rank~=SPELLBOOK_SHAPESHIFT and rank~='Shapeshift'
 f.label=name..(ranked and' '..rank or'')
 f.name:SetText(f.label)
 local label=row.level and 'Requires level '..row.level or 'Level requirement unknown'
 if ready then label=row.level and row.level>0 and 'Unlearned · Lv '..row.level or 'Unlearned'
 elseif levelMet or (not row.level and row.status=='unavailable')then
  if form then label='Requires form'
  elseif needsRank then label='Previous rank needed'
  else label='Trainer requirements unmet' end
 end
 f.level:SetText(label)
 if ready then
  f.name:SetTextColor(1,.88,.47);f.level:SetTextColor(1,.72,.29);f:SetBackdropBorderColor(1,.74,.29,.9)
 else
  f.name:SetTextColor(.57,.57,.57);f.level:SetTextColor(.67,.67,.67);f:SetBackdropBorderColor(.42,.42,.42,.48)
 end
 f.art:SetDesaturated(not ready);f.art:SetAlpha(ready and .96 or .62)
 f.art:SetTexture(icon);f:Show()
end
local repaint
local function createPanel()
 local f=CreateFrame('Frame','StormUIUnlearnedSpellbook',book)
 f:SetSize(256,364);f:SetPoint('TOPLEFT',book,'TOPRIGHT',8,-36)
 f:SetFrameStrata('DIALOG');f:SetFrameLevel(book:GetFrameLevel()+1)
 f:SetClampedToScreen(true);f:EnableMouse(true)
 f:SetBackdrop({bgFile=[[Interface\DialogFrame\UI-DialogBox-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=14,insets={left=4,right=4,top=4,bottom=4}})
 f:SetBackdropColor(.94,.94,.94,1)
 f.title=f:CreateFontString(nil,'OVERLAY','GameFontNormal');f.title:SetPoint('TOP',f,'TOP',0,-13)
 f.empty=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');f.empty:SetPoint('TOP',f,'TOP',0,-50)
 f.empty:SetText('No unlearned spells on this tab')
 f.page=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');f.page:SetPoint('BOTTOM',f,'BOTTOM',0,16)
 f.rows={}
 for position=1,PAGE_SIZE do f.rows[position]=future(f,position)end
 local function button(label,x,step)
  local button=CreateFrame('Button',nil,f,'UIPanelButtonTemplate')
  button:SetSize(70,20);button:SetPoint('BOTTOM',f,'BOTTOM',x,10);button:SetText(label)
  button:SetFrameLevel(f:GetFrameLevel()+1);button:EnableMouse(true);button:RegisterForClicks('LeftButtonUp')
  button:SetScript('OnClick',function()page=page+step;repaint()end)
  return button
 end
 f.back=button('Previous',-76,-1);f.next=button('Next',76,1)
 return f
end
repaint=function()
 if not playerBook()or not book:IsShown()then if panel then panel:Hide()end;return end
 local line=book.selectedSkillLine or 1
 local school,icon,offset,count=GetSpellTabInfo(line)
 local candidates=line>1 and classTab(school,icon)
 if not candidates then
  selected=nil
  if panel then panel:Hide()end
  return
 end
 if not panel then panel=createPanel()end
 local entries=currentRows(line,offset,count,candidates)
 local max=math.max(1,math.ceil(#entries/PAGE_SIZE));page=math.max(1,math.min(max,page))
 panel.title:SetText(school and 'Unlearned / '..school or 'Unlearned spells');panel.page:SetText(page..' / '..max)
 if #entries==0 then panel.empty:Show()else panel.empty:Hide()end
 if page>1 then panel.back:Enable()else panel.back:Disable()end
 if page<max then panel.next:Enable()else panel.next:Disable()end
 for i,row in ipairs(panel.rows)do showRow(row,entries[i+(page-1)*PAGE_SIZE])end
 panel:Show()
end
local events={'SPELLS_CHANGED','LEARNED_SPELL_IN_TAB','PLAYER_LEVEL_UP','TRAINER_SHOW','TRAINER_UPDATE','TRAINER_CLOSED'}
function R.Apply()
 local enabled=E.ModuleEnabled('interface')
 if enabled and C.Get('interface',earlyTalents,false)==true and TalentFrame_LoadUI and ToggleTalentFrame then
  if not nativeTalents then nativeTalents=ToggleTalentFrame;ToggleTalentFrame=toggleTalentPreview end
 elseif nativeTalents and ToggleTalentFrame==toggleTalentPreview then
  ToggleTalentFrame=nativeTalents;nativeTalents=nil
 end
 if not available()then return end
 local wanted=enabled and C.Get('interface',setting,false)==true
 if checkbox then
  checkbox:SetChecked(wanted);if enabled and book.bookType==BOOKTYPE_SPELL then checkbox:Show()else checkbox:Hide()end
 end
 if wanted and not R.active then
  if not E.FutureRankChains then LoadAddOn('StormUISpellRanks')end
  if not E.FutureRankChains then if checkbox then checkbox:SetChecked(false)end;return end
  if not next(index)then lookup()end
  for _,event in ipairs(events)do driver:RegisterEvent(event)end
  loadTrainerOffers()
  trainerOpen=ClassTrainerFrame and ClassTrainerFrame:IsShown()
  if trainerOpen then scanTrainer()end
  dirty,knownDirty=true,true
 elseif R.active and not wanted then
  for _,event in ipairs(events)do driver:UnregisterEvent(event)end
  trainerOpen=false;wipe(trainerStatus)
 end
 R.active=wanted;repaint()
end
if available()then
 driver=CreateFrame('Frame')
 driver:RegisterEvent('PLAYER_LOGIN')
 driver:SetScript('OnEvent',function(self,event,newLevel)
  if event=='PLAYER_LOGIN'then self:UnregisterEvent(event);R.Apply()
  elseif event=='TRAINER_SHOW'or event=='TRAINER_UPDATE'then
   if event=='TRAINER_SHOW'then trainerOpen=true end
   if trainerOpen then scanTrainer();repaint()end
  elseif event=='TRAINER_CLOSED'then
   trainerOpen=false;wipe(trainerStatus);dirty=true;repaint()
  else
   if event=='PLAYER_LEVEL_UP'then playerLevel=tonumber(newLevel)end
   dirty,knownDirty=true,true
   repaint()
  end
 end)
 book:HookScript('OnShow',function()
  if not checkbox then
   checkbox=CreateFrame('CheckButton','StormUIShowFutureSpellRanks',book,'OptionsSmallCheckButtonTemplate')
   checkbox:SetPoint('TOPLEFT',book,'TOPLEFT',218,-38);checkbox:SetSize(26,26)
   checkbox:SetHitRectInsets(0,-105,0,0)
   _G[checkbox:GetName()..'Text']:SetText('Show unlearned')
   checkbox:SetScript('OnClick',function(self)C.Set('interface',setting,not not self:GetChecked());R.Apply()end)
  end
  R.Apply()
 end)
 book:HookScript('OnHide',function()if panel then panel:Hide()end end)
 if SpellBookSkillLineTab_OnClick then hooksecurefunc('SpellBookSkillLineTab_OnClick',repaint)end
end
local apply=I.ApplySettings
I.ApplySettings=function(...)apply(...);R.Apply()end
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='spellBookRanks',title='Spellbook',fields={
 {key=setting,default=false,type='toggle',label='Show unlearned class spells',tooltip='Show a read-only list beside the spellbook for the selected school. Visiting a class trainer records additional offers. Gold marks spells that meet the displayed requirements.'},
 {key=earlyTalents,default=false,type='toggle',label='Talent window at level 1',tooltip='Open the talent window with its normal key binding from level 1. Talent points unlock as usual.'},
}}
end

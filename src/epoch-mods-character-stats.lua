-- Additional readouts on the stock paper doll. Native stat formatters also
-- read Epoch's server-provided hit, haste and mana regeneration.
local E=EpochModsStormscion
local C,I=E.CPA,E.Interface
if not C or not I then return end
local S={};I.ExtendedStats=S
local button,panel,dirty,elapsed
local events={'PLAYER_EQUIPMENT_CHANGED','UNIT_STATS','UNIT_AURA','COMBAT_RATING_UPDATE',
 'PLAYER_TALENT_UPDATE','UPDATE_SHAPESHIFT_FORM','PLAYER_LEVEL_UP','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED',
 'UNIT_ATTACK_POWER','UNIT_RANGED_ATTACK_POWER','UNIT_RESISTANCES','UNIT_DEFENSE','PLAYER_DAMAGE_DONE_MODS',
 'PLAYER_TARGET_CHANGED','UNIT_ATTACK','SKILL_LINES_CHANGED'}
local paperDollHooked
local icon=[[Interface\Icons\INV_Misc_Book_11]]
local COLUMN_WIDTH,COLUMN_GAP=168,4
local PANEL_PADDING_HEIGHT=49
local RIGHT_INSET,LEFT_EDGE,TOP_EDGE=34,5,-9
local path='characterSheet.extendedStats'
local function percent(value)
 return type(value)=='number'and string.format('%.2f%%',value)or'—'
end
local function armorPenetration()
 return GetArmorPenetration and GetArmorPenetration()
end
local function mainHandSkill()
 if not UnitAttackBothHands then return end
 local base,modifier=UnitAttackBothHands('player')
 if type(base)=='number'then return base+(modifier or 0)end
end
local function defenseSkill()
 if not UnitDefense then return end
 local base,modifier=UnitDefense('player')
 if type(base)=='number'then return base+(modifier or 0)end
end
-- Reference attack-table entries for ordinary creatures in Classic and 3.3.5.
-- The server's actual hit table also depends on avoidance and encounter rules.
local function glanceChances(level,foe,skill)
 local gap=foe*5-math.min(level*5,skill)
 local classic=math.max(0,math.min(40,10+2*gap))
 local wrath=foe>=level and math.max(0,math.min(40,6+1.2*gap))or 0
 return classic,wrath
end
local function crushChances(level,foe,skill)
 local gap=foe*5-math.min(level*5,skill)
 local classic=gap>=15 and math.min(100,2*gap-15)or 0
 local wrath=foe>=level+4 and math.min(100,2*math.max(gap,20)-15)or 0
 return classic,wrath
end
local meleeEstimates={
 ['Glancing dealt']={skill=mainHandSkill,chances=glanceChances},
 ['Crushing taken']={skill=defenseSkill,chances=crushChances},
}
local function meleeTarget(level)
 if UnitCanAttack and UnitCanAttack('player','target')then
  if UnitPlayerControlled and UnitPlayerControlled('target')then return nil end
  local target=UnitLevel('target')
  if target and target>0 then return target end
 end
 return level+3,true
end
local statGroups={
 {'Melee',{{'Attack power','AttackPower'},{'Hit','Rating',6},{'Crit','MeleeCritChance',nil,9},
   {'Haste',nil,nil,18,'EPOCH_MELEE_HASTE'},{'Expertise','Expertise',nil,24},
   {'Armor penetration',nil,nil,CR_ARMOR_PENETRATION or 25,nil,armorPenetration},{'Glancing dealt'}}},
  {'Ranged',{{'Attack power','RangedAttackPower'},{'Hit','Rating',7},{'Crit','RangedCritChance',nil,10},
   {'Haste',nil,nil,19,'EPOCH_RANGED_HASTE'}}},
  {'Defense',{{'Armor','Armor'},{'Defense','Defense'},{'Dodge','Dodge',nil,3},
   {'Parry','Parry',nil,4},{'Block','Block',nil,5},{'Resilience','Resilience'},{'Crushing taken'}}},
  {'Spell combat',{{'Hit','Rating',8},{'Crit','SpellCritChance',nil,11},{'Haste','SpellHaste',nil,20},
   {'Penetration','SpellPenetration'},{'Bonus healing','SpellBonusHealing'},{'Mana per 5 sec','ManaRegen'}}},
}
local layouts={
 {{'Melee','Ranged','Defense','Spell combat','Spell damage','Resistances','Movement'}},
 {{'Melee','Ranged','Defense','Movement'},{'Spell combat','Spell damage','Resistances'}},
 {{'Melee','Ranged','Movement'},{'Spell combat','Spell damage'},{'Defense','Resistances'}},
}
local schools={{'Holy',1,.86,.39},{'Fire',1,.46,.26},{'Nature',.48,.91,.43},
 {'Frost',.41,.77,1},{'Shadow',.77,.52,.96},{'Arcane',.95,.63,.95}}
local groupIcons={
 Melee='INV_Sword_04',Ranged='Ability_Marksmanship',Defense='INV_Shield_05',
 ['Spell combat']='Spell_Arcane_ArcaneTorrent',['Spell damage']='Spell_Fire_Fireball',
 Resistances='Spell_Holy_DevotionAura',Movement='Ability_Rogue_Sprint',
}
local filters={'All','Melee','Caster'}
local offense={Melee=2,Ranged=2,['Spell combat']=3,['Spell damage']=3}
-- These native rows report a bonus or rating directly. For total chances and
-- regeneration the client does not split most gear and aura modifiers.
local bonusReadouts={Rating=true,SpellHaste=true,SpellBonusHealing=true,SpellPenetration=true,Resilience=true}
local neutralColor=HIGHLIGHT_FONT_COLOR or {r=1,g=1,b=1}
local bonusColor=GREEN_FONT_COLOR or {r=.1,g=1,b=.1}
local penaltyColor=RED_FONT_COLOR or {r=1,g=.1,b=.1}
local function enabled()
 return E.ModuleEnabled('interface')and C.Get('interface',path,false)==true
end
local function addText(frame,name,value,size)
 local fs=frame:CreateFontString(name,'OVERLAY','GameFontHighlightSmall')
 C.Font(fs,size,'');fs:SetText(value);return fs
end
local function makeIcon(parent,path,size)
 local texture=parent:CreateTexture(nil,'ARTWORK')
 texture:SetSize(size,size);texture:SetTexture(path);texture:SetTexCoord(.06,.94,.06,.94)
 return texture
end
local function placePanel()
 if not panel then return end
 local scale=CharacterFrame:GetEffectiveScale();local screenScale=UIParent:GetEffectiveScale()
 local right=CharacterFrame:GetRight();local left=CharacterFrame:GetLeft()
 local screenRight=UIParent:GetRight()
 local width=panel:GetWidth()
 local side='right'
 if right and left and screenRight and (right+width-RIGHT_INSET)*scale>screenRight*screenScale
    and (left-width+LEFT_EDGE)*scale>=(UIParent:GetLeft()or 0)*screenScale then side='left'end
 if panel.side==side then return end
 panel.side=side;panel:ClearAllPoints()
 if side=='left'then panel:SetPoint('TOPRIGHT',CharacterFrame,'TOPLEFT',LEFT_EDGE,TOP_EDGE)
 else panel:SetPoint('TOPLEFT',CharacterFrame,'TOPRIGHT',-RIGHT_INSET,TOP_EDGE)end
end
local function syncButton()
 if not button then return end
 local native=I.Character and I.Character.stats and I.Character.stats.button
 button:ClearAllPoints()
 if native and native:IsShown()then button:SetPoint('LEFT',native,'RIGHT',2,0)
 else button:SetPoint('TOPLEFT',PaperDollFrame,'TOPLEFT',76,-52)end
end
local function comparisonLevel()
 local target=UnitCanAttack and UnitCanAttack('player','target')and UnitLevel('target')
 if target and target>0 then return target end
 local level=UnitLevel('player')
 if type(level)=='number'and level>0 then
  if target==-1 then return level+3,true end
  return level
 end
end
local function tipValue(label,value)
 GameTooltip:AddDoubleLine(label,value,.88,.80,.67,.97,.94,.88)
end
local function tipNote(text)
 GameTooltip:AddLine(text,.88,.80,.67,true)
end
local function tipTitle(text)
 GameTooltip:SetText(text,1,.86,.57)
end
local function showMeleeEstimate(row)
 local estimate=row.meleeEstimate
 local level=UnitLevel('player')
 local target,example
 if type(level)=='number'and level>0 then target,example=meleeTarget(level)end
 local title=row.caption
 if target then title=title..(example and ' · boss (+3)' or ' · level '..target)end
 tipTitle(title)
 if type(level)~='number'or level<1 then return end
 if not target then
  tipNote('Creature attacks only.')
  return
 end
 local skill=estimate.skill()
 if not skill then tipNote('Estimate unavailable.');return end
 local classic,wrath=estimate.chances(level,target,skill)
 tipValue('Classic estimate',percent(classic))
 tipValue('3.3.5 estimate',percent(wrath))
end
local statNotes={
 AttackPower='Increases melee damage.',
 RangedAttackPower='Increases ranged damage.',
 Rating='Reduces the chance to miss.',
 MeleeCritChance='Chance for a melee attack to crit.',
 RangedCritChance='Chance for a ranged attack to crit.',
 SpellCritChance='See Spell damage for crit by school.',
 SpellHaste='Speeds up spellcasting.',
 Expertise='Reduces enemy dodges and parries.',
 Defense='Helps avoid melee attacks and crits.',
 Dodge='Chance to dodge a melee attack.',
 Parry='Chance to parry a melee attack.',
 Block='Chance to block with a shield.',
 Resilience='Protection against damage from players.',
 SpellPenetration='Ignores part of the target’s resistances.',
 SpellBonusHealing='Adds to your healing spells.',
}
local function showTooltip(row)
 GameTooltip:SetOwner(row,'ANCHOR_RIGHT')
 if row.meleeEstimate then
  showMeleeEstimate(row)
  GameTooltip:Show()
  return
 end
 tipTitle(row.school and row.caption..' damage' or row.resistance and row.caption..' resistance' or row.caption)
 if type(row.resistanceValue)=='number'then
  local level=comparisonLevel()
  if level then tipValue('Resist vs. level '..level..' (est.)',percent(math.min(75,math.max(0,row.resistanceValue)*15/math.max(20,level))))end
 elseif row.native=='Armor' and UnitArmor and PaperDollFrame_GetArmorReduction then
  local _,armor=UnitArmor('player')
  local level,estimated=comparisonLevel()
  if type(armor)=='number'and level then
   tipValue('Reduction vs. level '..level..(estimated and ' (est.)' or ''),percent(PaperDollFrame_GetArmorReduction(armor,level)))
  end
 elseif row.school and GetSpellCritChance then
  local crit=GetSpellCritChance(row.school)
  if type(crit)=='number'then tipValue('Crit chance',percent(crit))end
 elseif row.native=='ManaRegen'and UnitHasMana and UnitHasMana('player')then
  local casting
  if EPOCH_MANA_REGEN then casting=EPOCH_MANA_REGEN_CASTING or 0
  elseif GetManaRegen then casting=select(2,GetManaRegen())end
  if type(casting)=='number'then tipValue('While casting',math.floor(casting*5)..' per 5 sec')end
 elseif row==panel.speed and GetUnitSpeed then
  local speed=GetUnitSpeed('player')
  if type(speed)=='number'then tipValue('Movement',string.format('%.1f yd/s',speed))end
 else
  local note=statNotes[row.native]or(row.haste and 'Speeds up attacks.')or(row.readout and 'Ignores part of the target’s armor.')
  if note then tipNote(note)end
 end
 GameTooltip:Show()
end
local function refresh()
 dirty=false
 for _,row in ipairs(panel.rows)do
  row.tooltip,row.tooltip2=nil,nil
  local native=row.native and _G['PaperDollFrame_Set'..row.native]
  local bonus
  if row.haste then
   bonus=_G[row.haste]or(GetCombatRatingBonus and GetCombatRatingBonus(row.rating))
   row.value:SetText(percent(bonus))
  elseif row.readout then
   bonus=row.readout()
   row.value:SetText(percent(bonus))
  elseif row.meleeEstimate then
   local level=UnitLevel('player')
   local value
   if type(level)=='number'and level>0 then
    local target=meleeTarget(level)
    if not target then value=0
    else
     local skill=row.meleeEstimate.skill()
     if skill then value=row.meleeEstimate.chances(level,target,skill)end
    end
   end
   row.value:SetText(value and ('~'..percent(value))or'—')
  elseif row.native=='Rating'and type(_G['COMBAT_RATING_NAME'..row.arg])~='string'then
   bonus=GetCombatRating and GetCombatRating(row.arg)
   row.value:SetText(type(bonus)=='number'and tostring(bonus)or'—')
  elseif native then
   native(row,row.arg or 'player')
   if bonusReadouts[row.native]then
    local shown=tostring(row.value:GetText()or'')
    bonus=tonumber((shown:gsub('%%$','')))
   end
  elseif row.resistance then
   local value
   if UnitResistance then
    local _,effective,positive,negative=UnitResistance('player',row.resistance)
    value=effective
    bonus=(positive or 0)-math.abs(negative or 0)
   end
   row.resistanceValue=value
   row.value:SetText(type(value)=='number'and tostring(value)or'—')
  elseif row.school then
   bonus=GetSpellBonusDamage and GetSpellBonusDamage(row.school)
   row.value:SetText(type(bonus)=='number'and tostring(bonus)or'—')
  else row.value:SetText('—')end
  local color=neutralColor
  if type(bonus)=='number'then
   if bonus>0 then color=bonusColor elseif bonus<0 then color=penaltyColor end
  end
  row.value:SetTextColor(color.r,color.g,color.b)
  row.label:SetText(row.caption)
 end
end
local function refreshSpeed()
 local speed=GetUnitSpeed and GetUnitSpeed('player')
 local label=type(speed)=='number'and string.format('%.0f%%',speed/(BASE_MOVEMENT_SPEED or 7)*100)or'—'
 if panel.speedText~=label then panel.speedText=label;panel.speed.value:SetText(label)end
end
local function tick(_,dt)
 elapsed=elapsed+dt
 if elapsed>=.25 then
  elapsed=0
  if dirty then refresh()end
  placePanel();refreshSpeed()
 end
end
local function layoutPanel(p)
 local columns=tonumber(C.Get('interface',path..'Columns',2))
 local layout=layouts[columns]or layouts[2]
 p.columns=#layout
 local filter=tonumber(C.Get('interface',path..'Filter',1))
 if not filters[filter]then filter=1 end
 p.filterIndex=filter;p.filter:SetText(filters[filter])
 local columnWidth=p.columns==1 and 226 or COLUMN_WIDTH
 local visibleColumns,contentHeight=0,0
 for _,names in ipairs(layout)do
  local y=0
  for _,name in ipairs(names)do
   local box=p.groups[name]
   local show=filter==1 or not offense[name]or offense[name]==filter
   if show then
    box:SetWidth(columnWidth)
    box:ClearAllPoints();box:SetPoint('TOPLEFT',p.content,'TOPLEFT',visibleColumns*(columnWidth+COLUMN_GAP),-y)
    y=y+box:GetHeight()+4
    box:Show()
   else box:Hide()end
  end
  if y>0 then visibleColumns=visibleColumns+1;contentHeight=math.max(contentHeight,y-4)end
 end
 local contentWidth=visibleColumns*columnWidth+(visibleColumns-1)*COLUMN_GAP
 local scale=p:GetEffectiveScale()
 local screenHeight=UIParent:GetHeight()*UIParent:GetEffectiveScale()/scale
 local visibleHeight=math.min(contentHeight,416,math.max(90,screenHeight-66))
 if p.columns==1 then
  local characterHeight=CharacterFrame:GetHeight()*CharacterFrame:GetEffectiveScale()/scale
  visibleHeight=math.max(1,math.min(characterHeight,screenHeight-17)-PANEL_PADDING_HEIGHT)
 end
 p.scrollRange=math.max(0,contentHeight-visibleHeight)
 local scrollSpace=p.columns~=1 and p.scrollRange>0 and 17 or 0
 p:SetSize(contentWidth+22+scrollSpace,visibleHeight+PANEL_PADDING_HEIGHT)
 p.scroll:SetSize(contentWidth,visibleHeight)
 p.content:SetSize(contentWidth,contentHeight)
 p.bar:SetHeight(visibleHeight);p.bar:SetMinMaxValues(0,p.scrollRange);p.bar:SetValue(0)
 p.scroll:SetVerticalScroll(0)
 if scrollSpace>0 then p.bar:Show()else p.bar:Hide()end
 p.title:SetText(contentWidth<270 and 'Stats' or 'Character Stats')
 for i,control in ipairs(p.columnButtons)do if i==p.columns then control:Disable()else control:Enable()end end
 placePanel()
end
local function build()
 local p=CreateFrame('Frame','StormUICharacterStats',PaperDollFrame)
 p:EnableMouse(true);p:SetClampedToScreen(true)
 C.SetPanelAppearance(p,'window')
 local art=p:CreateTexture(nil,'ARTWORK');art:SetSize(20,20);art:SetPoint('TOPLEFT',p,'TOPLEFT',12,-11)
 art:SetTexture(icon);art:SetTexCoord(.08,.92,.08,.92)
 p.title=addText(p,nil,'Character Stats',14);p.title:SetPoint('LEFT',art,'RIGHT',7,0);p.title:SetTextColor(1,.82,.15)
 local close=CreateFrame('Button',nil,p,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',p,'TOPRIGHT',-4,-4);p.close=close
 local function dismiss()C.Set('interface',path..'Open',false);p:Hide()end
 close:SetScript('OnClick',dismiss)
 p.columnButtons={}
 for i=1,3 do
  local count=i
  local control=CreateFrame('Button',nil,p,'UIPanelButtonTemplate')
  control:SetSize(22,20);control:SetPoint('TOPRIGHT',p,'TOPRIGHT',-31-(3-count)*24,-10)
  control:SetText(tostring(count));C.StyleActionButton(control,10)
  control:SetScript('OnClick',function()C.Set('interface',path..'Columns',count);layoutPanel(p)end)
  control:SetScript('OnEnter',function(self)
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(count..(count==1 and ' column' or ' columns'));GameTooltip:Show()
  end)
  control:SetScript('OnLeave',GameTooltip_Hide)
  p.columnButtons[count]=control
 end
 p.filter=CreateFrame('Button',nil,p,'UIPanelButtonTemplate')
 p.filter:SetSize(58,20);p.filter:SetPoint('RIGHT',p.columnButtons[1],'LEFT',-5,0)
 C.StyleActionButton(p.filter,10)
 p.filter:SetScript('OnClick',function()
  C.Set('interface',path..'Filter',p.filterIndex%#filters+1);layoutPanel(p)
 end)
 p.filter:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText('Cycle stat filter: All, Melee, Caster');GameTooltip:Show()
 end)
 p.filter:SetScript('OnLeave',GameTooltip_Hide)
 p.scroll=CreateFrame('ScrollFrame',nil,p);p.scroll:SetPoint('TOPLEFT',p,'TOPLEFT',11,-38)
 p.content=CreateFrame('Frame',nil,p.scroll);p.scroll:SetScrollChild(p.content)
 p.bar=CreateFrame('Slider',nil,p);p.bar:SetOrientation('VERTICAL');p.bar:SetWidth(14)
 p.bar:SetPoint('TOPLEFT',p.scroll,'TOPRIGHT',2,0);p.bar:SetValueStep(1)
 p.bar:SetThumbTexture([[Interface\Buttons\UI-ScrollBar-Knob]])
 p.bar:GetThumbTexture():SetSize(14,23)
 p.bar:SetScript('OnValueChanged',function(_,value)p.scroll:SetVerticalScroll(value)end)
 p.scroll:EnableMouseWheel(true)
 p.scroll:SetScript('OnMouseWheel',function(_,delta)
  local offset=math.max(0,math.min(p.scrollRange,p.bar:GetValue()-delta*45));p.bar:SetValue(offset)
 end)
 p.rows={};p.groups={};local serial=0
 local function row(parent,y,caption)
  serial=serial+1;local name='StormUICharacterStat'..serial
  local line=CreateFrame('Frame',name,parent)
  line:SetSize(153,15);line:SetPoint('TOPLEFT',parent,'TOPLEFT',8,y);line:EnableMouse(true)
  line:SetPoint('TOPRIGHT',parent,'TOPRIGHT',-8,y)
  line.label=addText(line,name..'Label',caption,10)
  line.label:SetPoint('LEFT',line,'LEFT');line.label:SetWidth(110);line.label:SetJustifyH('LEFT')
  line.label:SetTextColor(1,.83,.42)
  line.value=addText(line,name..'StatText','—',10)
  line.value:SetPoint('RIGHT',line,'RIGHT',0,0)
  line.caption=caption;line:SetScript('OnEnter',showTooltip);line:SetScript('OnLeave',GameTooltip_Hide)
  return line
 end
 local function group(title,count)
  local f=CreateFrame('Frame',nil,p.content)
  f:SetSize(COLUMN_WIDTH,27+count*15);p.groups[title]=f
  C.SetPanelAppearance(f,'inset')
  local art=makeIcon(f,[[Interface\Icons\]]..groupIcons[title],12)
  art:SetPoint('TOPLEFT',f,'TOPLEFT',8,-6)
  local h=addText(f,nil,title,11);h:SetPoint('LEFT',art,'RIGHT',4,0);h:SetTextColor(.92,.8,.55)
  return f
 end
 for _,spec in ipairs(statGroups)do
  local box=group(spec[1],#spec[2])
  for index,item in ipairs(spec[2])do
   local line=row(box,-21-(index-1)*15,item[1])
   line.native,line.arg,line.rating,line.haste,line.readout=item[2],item[3],item[4]or item[3],item[5],item[6]
   line.meleeEstimate=meleeEstimates[item[1]]
   p.rows[#p.rows+1]=line
  end
 end
 local damage=group('Spell damage',#schools)
 local resists=group('Resistances',#schools-1)
 for index,school in ipairs(schools)do
  local name=_G['DAMAGE_SCHOOL'..(index+1)]or school[1]
  local line=row(damage,-21-(index-1)*15,name)
  line.school=index+1;line.label:SetTextColor(school[2],school[3],school[4])
  p.rows[#p.rows+1]=line
  if index>1 then
   local resistance=row(resists,-21-(index-2)*15,name)
   resistance.resistance=index;resistance.label:SetTextColor(school[2],school[3],school[4])
   p.rows[#p.rows+1]=resistance
  end
 end
 local movement=group('Movement',1)
 p.speed=row(movement,-21,'Current speed')
 p:SetScript('OnEvent',function(_,event,unit)
  if event=='DISPLAY_SIZE_CHANGED'or event=='UI_SCALE_CHANGED'then layoutPanel(p)
  elseif event:sub(1,5)~='UNIT_'or unit=='player'then dirty=true end
 end)
 p:Hide()
 p:SetScript('OnShow',function()
  for _,event in ipairs(events)do p:RegisterEvent(event)end
  layoutPanel(p);refresh();refreshSpeed();elapsed=0;p:SetScript('OnUpdate',tick)
 end)
 p:SetScript('OnHide',function()
  p:UnregisterAllEvents();p:SetScript('OnUpdate',nil);dirty=false
  local owner=GameTooltip:GetOwner()
  local parent=owner and owner:GetParent()
  if parent==p or (parent and parent:GetParent()==p.content)then GameTooltip:Hide()end
 end)
 C.RegisterEscapeWindow(p,dismiss)
 return p
end
local function setOpen(open)
 if open then
  if not panel then panel=build();S.panel=panel end
  if panel:IsShown()then layoutPanel(panel)else panel:Show()end
 elseif panel then panel:Hide()end
end
local function restoreOpen()
 if enabled()and PaperDollFrame:IsVisible()then setOpen(C.Get('interface',path..'Open',false)==true)end
end
local function toggle()
 if not enabled()or not PaperDollFrame:IsVisible()then return end
 local open=not(panel and panel:IsShown())
 C.Set('interface',path..'Open',open);setOpen(open)
end
local driver=CreateFrame('Frame')
function S.ApplySettings()
 if not enabled()then
  if panel then panel:Hide()end
  if button then button:Hide()end
  driver:UnregisterEvent('ADDON_LOADED')
  return
 end
 if not PaperDollFrame or not CharacterFrame then driver:RegisterEvent('ADDON_LOADED');return end
 driver:UnregisterEvent('ADDON_LOADED')
 if not button then
  button=CreateFrame('Button',nil,PaperDollFrame,'UIPanelButtonTemplate');S.button=button;button:SetSize(24,23)
  local art=button:CreateTexture(nil,'OVERLAY',nil,3);button.icon=art
  art:SetSize(16,16);art:SetPoint('CENTER',button,'CENTER',0,0)
  art:SetTexture(icon);art:SetTexCoord(.08,.92,.08,.92);art:Show()
  button:SetScript('OnClick',toggle)
  button:SetScript('OnEnter',function(self)GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText('Extended character stats');GameTooltip:Show()end)
  button:SetScript('OnLeave',GameTooltip_Hide)
  PaperDollFrame:HookScript('OnShow',function()syncButton();restoreOpen()end)
  PaperDollFrame:HookScript('OnHide',function()if panel then panel:Hide()end end)
 end
 if not paperDollHooked and type(PaperDollFrame_UpdateStats)=='function'then
  hooksecurefunc('PaperDollFrame_UpdateStats',function()if panel and panel:IsVisible()then dirty=true end end);paperDollHooked=true
 end
 syncButton();button:Show();restoreOpen()
end
local base=I.ApplySettings
I.ApplySettings=function(...)base(...);S.ApplySettings()end
driver:RegisterEvent('PLAYER_LOGIN');driver:SetScript('OnEvent',S.ApplySettings)
for _,section in ipairs(C.schemas.interface and C.schemas.interface.sections or{})do if section.id=='characterSheet'then
 local at=#section.fields
 table.insert(section.fields,at,{key=path,type='toggle',label='Extended character stats',default=false,
  tooltip='Adds a button to the character sheet for combat ratings, defenses, school spell damage and movement speed.'})
 break
end end

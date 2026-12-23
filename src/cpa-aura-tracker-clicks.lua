-- Missing-buff reminders: secure group casts, highest learned-rank tooltips.
-- Protected click surfaces are independent of the animated/reflowing artwork.
-- Only out-of-combat code changes them; the secure driver hides them in combat.
do
local E=EpochModsStormscion;local T=E.PlayerAuras.Trackers
local book=BOOKTYPE_SPELL or'spell'
local clicks={}
local lastClickIndex=0
T.castButtons=clicks
local function spellRange(learned,unit)
 if IsSpellInRange then
  local range=IsSpellInRange(learned.index,book,unit)
  if range==nil then range=IsSpellInRange(learned.name,unit)end
  return range
 end
 return UnitInRange and UnitInRange(unit)
end
local function missingNow(unit,names,ids,now)
 for i=1,80 do
  local name,_,_,_,_,_,expires,_,_,_,id=UnitBuff(unit,i)
  if not name then break end
  if (names[name] or ids and ids[id])and (not expires or expires==0 or expires>now)then return false end
 end
 return true
end
local function clickUnit(model,learned)
 local selfMissing=model.selfMissing and not T.BuffRecipientIgnored(model,UnitGUID and UnitGUID('player'))
 local now=GetTime()
 if not model.coverage then
  return selfMissing and missingNow('player',model.names,model.auraIDs,now)and 'player'or nil
 end
 local names,ids=model.partyNames,model.partyAuraIDs
 if selfMissing and missingNow('player',names,ids,now)then return 'player' end
 local fallback
 for _,member in ipairs(model.coverage.targets)do
  local unit=member.unit
  if UnitExists(unit) and (not member.guid or UnitGUID(unit)==member.guid)
   and not T.BuffRecipientIgnored(model,member.guid)
   and (not UnitIsConnected or UnitIsConnected(unit)) and not UnitIsDeadOrGhost(unit)
   and (not UnitCanAssist or UnitCanAssist('player',unit))
   and missingNow(unit,names,ids,now)then
   local range=spellRange(learned,unit)
   if range==1 or range==true then return unit end
   fallback=fallback or unit
  end
 end
 return nil,fallback
end

-- Visible reminder slots change owners as auras come and go. Bind a stable
-- spell ID instead, and choose one eligible recipient on the actual keypress.
local hotkeys,order={},nil
local function enabled()
 local cfg=T.cfg and T.cfg.missing
 return T.ready and not T.failed and cfg and cfg.enabled and not cfg.hidden
  and (tonumber(cfg.opacity)or 100)>0 and E.ModuleEnabled('auras')
end
local function learnedBuff(model)
 if model and model.id and not model.weaponSlot and model.item.enabled~=false and model.item.showIcon~=false then
  return T.learnedSpells[model.name]
 end
end
local function candidate(model)
 local learned=learnedBuff(model)
 if not learned or not model.active then return end
 if IsUsableSpell then
  local usable,low=IsUsableSpell(learned.index,book)
  if low==1 or low==true or not usable or usable==0 then return end
 end
 if GetSpellCooldown then
  local start,duration=GetSpellCooldown(learned.index,book)
  if start and start>0 and duration and duration>1.5 and start+duration>GetTime()then return end
 end
 local unit=clickUnit(model,learned)
 if unit then return learned.name,unit end
end
local function chooseBuff(id)
 if not enabled()or T.previewUntil or E.PlayerAuras.unlocked or UnitIsDeadOrGhost('player')
  or StormUIQuickBinding and StormUIQuickBinding:IsShown()then return end
 local preferred=T.models.missing[id]
 -- A saved binding for a removed or disabled spell must stay inert.
 if not learnedBuff(preferred)then return end
 local spell,unit=candidate(preferred)
 if spell then return spell,unit end
 for _,model in ipairs(T.order.missing)do
  local other=hotkeys[model.id]
  if model~=preferred and model.active and other and not GetBindingKey(other.command)then
   spell,unit=candidate(model)
   if spell then return spell,unit end
  end
 end
end
local function prepareHotkey(button,mouse)
 if mouse~='LeftButton'or InCombatLockdown()then return end
 local spell,unit=chooseBuff(button.buffID)
 -- A secure macro condition also blocks stale actions if combat begins
 -- between the click and cleanup. No player macro slots are consumed.
 button:SetAttribute('*macrotext1',spell and ('/cast [nocombat,target='..unit..'] '..spell)or nil)
end
local function clearHotkey(button)
 if not InCombatLockdown()then button:SetAttribute('*macrotext1',nil)end
end
local function syncHotkeys()
 if order==T.order.missing or not GetBindingKey or not enabled()then return end
 order=T.order.missing
 for _,model in ipairs(order)do
  if model.id and not hotkeys[model.id]then
   local name='StormUIAutoBuff'..model.id
   local button=CreateFrame('Button',name,UIParent,'SecureActionButtonTemplate')
   button:EnableMouse(false)
   button:RegisterForClicks('LeftButtonUp')
   button.buffID=model.id
   button.command='CLICK '..name..':LeftButton'
   -- The modifier belongs to the shortcut, not to the chosen spell.
   button:SetAttribute('*type1','macro')
   button:SetScript('PreClick',prepareHotkey)
   button:SetScript('PostClick',clearHotkey)
   hotkeys[model.id]=button
   _G['BINDING_NAME_'..button.command]='Auto-buff · '..(model.name or model.id)
  end
 end
end
function T.BuffBindings()
 if not enabled()or not GetBindingKey then return end
 if not InCombatLockdown()then syncHotkeys()end
 local result={}
 for _,model in ipairs(T.order.missing)do
  if learnedBuff(model)and hotkeys[model.id]then result[#result+1]=model end
 end
 if #result>0 then return result end
end
function T.BuffBinding(id)
 local button=hotkeys[id]
 local model=button and T.models.missing[id]
 if enabled()and learnedBuff(model)then return button.command,model.name end
end
local function prepareClick(button,mouseButton)
 if mouseButton~='LeftButton' or InCombatLockdown()then return end
 local model=button.model
 local unit=model and model.active and clickUnit(model,button.learned)or nil
 button:SetAttribute('unit1',unit)
 button:SetAttribute('type1',unit and 'spell'or nil)
end
local function ignoreRecipient(button,mouseButton)
 if mouseButton~='RightButton' or InCombatLockdown()then return end
 local model=button.model
 if not model or not model.active then return end
 local unit,fallback=clickUnit(model,button.learned)
 local recipient=unit or fallback
 if not recipient or not T.IgnoreBuffRecipient(model,recipient)then return end
 if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button)then
  if button.active and button.model then T.ShowTooltip(button,button.model)else GameTooltip:Hide()end
 end
end
function T.ShowTooltip(button,model)
 if not model or not GameTooltip then return end
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 if model.weaponSlot then
  GameTooltip:SetText(model.name);GameTooltip:Show();return
 end
 local learned=model.group=='missing'and T.learnedSpells[model.name]
 if learned and GameTooltip.SetSpell then GameTooltip:SetSpell(learned.index,book)
 elseif GameTooltip.SetHyperlink and (not model.automatic or model.spellLink)then GameTooltip:SetHyperlink('spell:'..model.id)
 else GameTooltip:SetText(model.name)end
 if model.group=='priorityDebuffs'and model.active then GameTooltip:AddLine('Missing from your target',1,.77,.42)end
 if model.group=='triggers'then
  GameTooltip:AddLine(('Target health below %d%%'):format(T.TriggerThreshold(model.item)),1,.77,.42)
 end
 local coverage=model.coverage
 if coverage then
  if #coverage.missing>0 then GameTooltip:AddLine('Needs buff: '..table.concat(coverage.missing,', '),1,.7,.27,true)end
  if #coverage.covered>0 then GameTooltip:AddLine('Has buff: '..table.concat(coverage.covered,', '),.52,.92,.64,true)end
 end
 if learned and model.active then
  local command=T.BuffBinding(model.id)
  local key=command and GetBindingKey(command)
  if key then
   GameTooltip:AddLine('Auto-buff · '..(GetBindingText and GetBindingText(key,'KEY_',1)or key),.55,1,.65,true)
  elseif command then
   GameTooltip:AddLine('Assign a shortcut in Bind Mode.',.72,.76,.82,true)
  end
  if InCombatLockdown()then
   GameTooltip:AddLine('Click to buff after combat.',.72,.76,.82,true)
  else
   local unit,fallback=clickUnit(model,learned)
   local _,shortPower
   if IsUsableSpell then _,shortPower=IsUsableSpell(learned.index,book)end
   local recipient=unit and (unit=='player'and 'yourself'or UnitName(unit))
   if shortPower==1 or shortPower==true then
    GameTooltip:AddLine('Not enough mana to cast.',1,.7,.27,true)
   elseif recipient then
    GameTooltip:AddLine('Click to buff '..recipient..'.',.72,.84,1,true)
   elseif fallback then
    GameTooltip:AddLine('No unbuffed ally within spell range.',1,.7,.27,true)
   else
    GameTooltip:AddLine('No eligible ally to buff.',1,.7,.27,true)
   end
   local skip=recipient or fallback and UnitName(fallback)
   if skip then GameTooltip:AddLine('Right-click to skip '..skip..' until reload.',.72,.76,.82,true)end
  end
 end
 GameTooltip:Show()
end
local function hide(button)
 if button.active then
  UnregisterStateDriver(button,'visibility');button:Hide()
  button:SetAttribute('type1',nil);button:SetAttribute('spell1',nil)
  button.active=false;button.model=nil;button.stormBuffID=nil
 end
end
function T.SyncCastButtons()
 if InCombatLockdown()then return end
 syncHotkeys()
 -- These APIs exist on the original 3.3.5 client. No insecure CastSpell call.
 if not RegisterStateDriver or not UnregisterStateDriver then return end
 local h=T.groups.missing;local shown=T.ready and not T.failed and h and h:IsShown()
  and E.ModuleEnabled('auras')and T.cfg.missing.enabled and not T.previewUntil and not E.PlayerAuras.unlocked
 local count=shown and #(h.display or{})or 0
 for i=1,math.max(count,lastClickIndex)do
  local art=shown and h.buttons[i];local model=art and art.model
  local learned=model and art:IsShown() and not model.weaponSlot and model.active and T.learnedSpells[model.name]
  local button=clicks[i]
  if learned and i<=count then
   local x,y=art:GetCenter();local scale=art:GetEffectiveScale()/UIParent:GetEffectiveScale()
   if x and y then
    if not button then
     button=CreateFrame('Button',nil,UIParent,'SecureActionButtonTemplate');clicks[i]=button
     lastClickIndex=math.max(lastClickIndex,i)
     button:RegisterForClicks('LeftButtonUp','RightButtonUp');button:SetAttribute('unit1','player')
     button:SetScript('PreClick',prepareClick)
     button:SetScript('PostClick',ignoreRecipient)
     button:SetScript('OnEnter',function(self)T.ShowTooltip(self,self.model)end)
     button:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end)
    end
    local width,height=art:GetWidth()*scale,art:GetHeight()*scale;x,y=x*scale,y*scale
    local level=art:GetFrameLevel()+1;local strata=art:GetFrameStrata()
    if button.layer~=strata then button:SetFrameStrata(strata);button.layer=strata end
    if button.level~=level then button:SetFrameLevel(level);button.level=level end
    if button.x~=x or button.y~=y or button.width~=width or button.height~=height then
     button:ClearAllPoints();button:SetPoint('CENTER',UIParent,'BOTTOMLEFT',x,y);button:SetSize(width,height)
     button.x,button.y,button.width,button.height=x,y,width,height
    end
    if button.spell~=learned.name or not button.active then
     -- An unranked spell name asks the secure handler for the highest rank.
     button:SetAttribute('spell1',learned.name);button:SetAttribute('type1','spell');button.spell=learned.name
    end
    button.model,button.learned,button.stormBuffID=model,learned,model.id
    if not button.active then RegisterStateDriver(button,'visibility','[combat] hide; show');button.active=true end
   elseif button then hide(button)end
  elseif button then hide(button)end
 end
end
local render=T.Render
T.Render=function(...)local a,b=render(...);T.SyncCastButtons();return a,b end
local fail=T.Fail
T.Fail=function(...)local a,b=fail(...);T.SyncCastButtons();return a,b end
end

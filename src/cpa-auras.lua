-- CPA player aura rows and merged PlayerTimers, adapted to original 3.3.5.
-- No modern aura containers, global API replacements, or player-frame reskin.
local E=assert(EpochModsStormscion,'Epoch Mods framework must load first')
local M={bars={},status='waiting for login',ready=false}
E.PlayerAuras=M
local T={status='waiting for login'};E.PlayerTimers=T
E.CPA=E.CPA or {};E.CPA.schemas=E.CPA.schemas or {}
E.CPA.modules=E.CPA.modules or {};E.CPA.modules.auras=M
local FONT=[[Interface\AddOns\Iosevka\IosevkaTerm-SemiBold.ttf]]
local function fontPath()return E.GetUIFontPath and E.GetUIFontPath()or FONT end
local MEDIA=E.CPA_MEDIA or [[Interface\AddOns\EpochModsStormscion\Media\CPA\]]
local WHITE=[[Interface\Buttons\WHITE8X8]]
local defaults={showCPABuffs=true,showCPADebuffs=true,showWeaponEnchants=true,buffLimit=32,debuffLimit=7,buffIconsPerRow=8,debuffIconsPerRow=7,
 buffIconSize=24,debuffIconSize=24,buffScale=1,debuffScale=1,buffStackSize=9,debuffStackSize=9,buffTimerSize=18,debuffTimerSize=12,
 hideBuffStacks=true,hideDebuffStacks=false,countdownDisplay=2,
 thickTextOutline=true,hideBuffSwipe=false,hideDebuffSwipe=false,
 flashBuffs=true,flashDebuffs=true,hideBlizzardBuffs=true,hideBlizzardDebuffs=true,hideBlizzardWeaponEnchants=true,
 priestDebuffBackground=true,debuffBackgroundOpacity=33,debuffPulseSeconds=1.1,expiryWarningPercent=30}
local timerDefaults={priestFiveSecond=true,priestFiveSecondAlways=true,energyTicker=false,powerTicksOutOfCombat=false}
local playerClass=UnitClass and select(2,UnitClass('player'))
local isRogue=playerClass=='ROGUE'
local hasEnergy=isRogue or playerClass=='DRUID'
local sourcePositions={Buffs={x=252.8291931152344,y=715.2413330078125}}
local categoryColors={magic={r=.10,g=.46,b=1},disease={r=1,g=.80,b=.15},curse={r=.65,g=.30,b=.85},poison={r=.18,g=.80,b=.25},other={r=.92,g=.18,b=.18}}
local categoryOrder={'magic','disease','curse','poison','other'}
local dispelOrder={
 DRUID={'curse','poison','magic','disease','other'},
 MAGE={'curse','magic','disease','poison','other'},
 PALADIN={'magic','poison','disease','curse','other'},
 SHAMAN={'poison','disease','curse','magic','other'},
}
local function defaultDebuffOrder()
 local class=UnitClass and select(2,UnitClass('player'))
 return dispelOrder[class]or categoryOrder
end
local function wasDefaultOrder(order)
 if type(order)~='table'or #order~=#categoryOrder then return false end
 for i,category in ipairs(categoryOrder)do if order[i]~=category then return false end end
 return true
end
local function copy(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=copy(x)end;return t end
local function migrateCountdownDisplay(s)
 local timers=E.Settings('cooldowns')or{}
 local buff,debuff=tonumber(s.buffDurationPlacement),tonumber(s.debuffDurationPlacement)
 local function visibility(scope,placement,legacyHidden)
  local override=timers.surfaces and timers.surfaces[scope]
  local mode=override and tonumber(override.text)
  if mode==2 then return 2 end
  if mode==3 then return 0 end
  if mode==4 or placement==3 or placement==nil and legacyHidden then return 1 end
  return timers.text==false and 0 or 2
 end
 local show=math.max(visibility('playerBuffs',buff,s.hideBuffTimers),
  visibility('playerDebuffs',debuff,s.hideDebuffTimers))
 if show==0 then return 5 end
 local below=buff==2 or debuff==2 or buff~=1 and debuff~=1 and
  (s.buffDurationBelow or s.durationInsideIcons~=true)
 return (below and 2 or 1)+(show==1 and 2 or 0)
end
function M.CountdownBelow(s)return s.countdownDisplay==2 or s.countdownDisplay==4 end
local function countdownVisible(s,combat,important)
 local mode=s.countdownDisplay
 return mode<=2 or mode<=4 and combat and important
end
local function settings()
 local s=E.Settings('auras')
 if type(s.countdownDisplay)~='number'or s.countdownDisplay<1 or s.countdownDisplay>5 then
  s.countdownDisplay=migrateCountdownDisplay(s)
 end
 if s.debuffGrowth==nil then s.debuffGrowth=2 end
 if s.hideBlizzardWeaponEnchants==nil then
  -- Preserve the previous implicit enchant-hiding choice on existing profiles.
  s.hideBlizzardWeaponEnchants=s.hideBlizzardBuffs~=false and s.showCPABuffs~=false and s.showWeaponEnchants~=false
 end
 if not s._cpaAuraMigration then
  for key,value in pairs(defaults)do if s[key]==nil then s[key]=value end end
  -- The account backup is the latest recovered settings evidence; never
  -- overwrite later manual settings or claim the missing Nov17 WTF was found.
  if not s.positionsImported then
   for key,pos in pairs(sourcePositions)do if s[key]==nil then s[key]=copy(pos)end end
   s.positionsImported=true
  end
  local d=s.Debuffs
  if d and not d.point and ((d.x==264.9702758789063 and d.y==573.9894409179688)
      or (d.x==228.2296424352669 and d.y==503.66853033292068))then s.Debuffs=nil end
  local b=s.Buffs
  if d and d.point=='TOPLEFT'and b and b.point=='TOPLEFT'and s.buffWrap==1
      and type(d.x)=='number'and type(d.y)=='number'and type(b.x)=='number'and type(b.y)=='number' then
   local bc,dc=tonumber(s.buffIconsPerRow),tonumber(s.debuffIconsPerRow)
   if bc and bc>0 and dc and s.buffIconSize==22 and s.debuffIconSize==23
       and b.x+24*bc==d.x+25*dc and d.y==b.y-27*math.ceil(32/bc)-12 then s.Debuffs=nil end
  end
  s.debuffColors=s.debuffColors or copy(categoryColors)
  s._cpaAuraMigration=1
 end
 if not s._stormBackdropPriorityV1 or not s.debuffPriorityOrder then
  if not s.debuffPriorityOrder or wasDefaultOrder(s.debuffPriorityOrder)then
   s.debuffPriorityOrder=copy(defaultDebuffOrder())
  end
  s._stormBackdropPriorityV1=true
 end
 if not s._stormReadableBuffTimersV1 then
  local previous=tonumber(s.buffTimerSize)
  if not previous or previous<=12 then s.buffTimerSize=defaults.buffTimerSize end
  s._stormReadableBuffTimersV1=true
 end
 return s
end
M.Settings=settings;M.defaults=defaults
local function enabled()return E.ModuleEnabled('auras')end
local timerKeys={'priestFiveSecond','priestFiveSecondAlways','energyTicker','powerTicksOutOfCombat'}
local function powerTicksVisible(s)
 return InCombatLockdown()or(s or E.Settings('playerframe')).powerTicksOutOfCombat==true
end
local function manaMaximum()
 local value=UnitPowerMax and UnitPowerMax('player',0)
 if type(value)=='number'then return value end
 return UnitManaMax and UnitManaMax('player')or 0
end
local function timerConfigured(s)
 return E.CPA.HasManaCycle()and E.ModuleEnabled('playerframe')and (s or E.Settings('playerframe')).priestFiveSecond~=false
end
local function timerEnabled(s)
 return timerConfigured(s)and E.CPA.ManaCycleAvailable()and manaMaximum()>0
end
local function manaTickerAvailable()
 return T.resourceManaTicker and E.CPA.ManaCycleAvailable()and not UnitIsDeadOrGhost('player')
end
local function energyCircleEnabled(s)
 return isRogue and E.ModuleEnabled('playerframe')and(s or E.Settings('playerframe')).rogueEnergyCircle~=false
end
local function energyTickerConfigured(s)
 return hasEnergy and E.ModuleEnabled('playerframe')and(s or E.Settings('playerframe')).energyTicker==true
end
local function energyTickerAvailable(s)
 return energyTickerConfigured(s)and powerTicksVisible(s)and UnitPowerType and UnitPowerType('player')==3
end
local function trackingEnergy()
 return (T.resourceEnergyTicker or energyTickerConfigured()and powerTicksVisible())
  and UnitPowerType and UnitPowerType('player')==3
  and not UnitIsDeadOrGhost('player')
end
local function timerSettings()
 local s=E.Settings('playerframe')
 for _,key in ipairs(timerKeys)do if s[key]==nil then s[key]=timerDefaults[key]end end
 return s
end
local function clamp(v,lo,hi,default)return math.max(lo,math.min(hi,tonumber(v)or default))end
local function setShown(f,value)
 value=not not value
 if value then if f.epochDesiredShown~=true or not f:IsShown()then f:Show()end
 elseif f.epochDesiredShown~=false or f:IsShown()then f:Hide()end
 f.epochDesiredShown=value
end
local function field(key,kind,label,lo,hi,step)
 local default=defaults[key];if default==nil then default=timerDefaults[key]end
 return {key=key,type=kind,label=label,min=lo,max=hi,step=step or 1,default=default}
end
local sections={}
sections[#sections+1]={title='Both aura rows',fields={field('thickTextOutline','toggle','Thick text outline')}}
for _,kind in ipairs({'Buff','Debuff'})do
 local buff=kind=='Buff';local prefix=buff and 'buff'or 'debuff';local plural=buff and 'Buffs'or 'Debuffs'
 sections[#sections+1]={title=plural,fields={
  field('showCPA'..plural,'toggle','Show '..prefix..' row'),
  field(prefix..'Limit','range','Maximum '..prefix..' icons',1,64),
  field(prefix..'IconsPerRow','range','Icons per row / column',1,16),
  field(prefix..'IconSize','range','Icon size',12,48),
  field(prefix..'Scale','range','Row scale',.25,2,.05),
  field('hide'..kind..'Stacks','toggle','Hide stack counts'),
  field(prefix..'StackSize','range','Stack font size',6,24)}}

end
table.insert(sections[2].fields,2,field('showWeaponEnchants','toggle','Temporary weapon enchants first'))
local nativeSection={title='Blizzard aura frames',fields={
 field('hideBlizzardBuffs','toggle','Hide Blizzard buffs'),
 field('hideBlizzardDebuffs','toggle','Hide Blizzard debuffs'),
 field('hideBlizzardWeaponEnchants','toggle','Hide Blizzard weapon enchants'),
}}
for _,f in ipairs(nativeSection.fields)do
 f.tooltip='Hide only these original Blizzard icons while Player Auras is enabled. Independent of the custom aura rows. Uncheck to restore icons hidden by Storm UI; MoveAnything hidden settings and frame positions are preserved. Changes apply outside combat without reloading.'
end
sections[#sections+1]=nativeSection
sections[#sections+1]={title='Debuff backdrop',fields={field('priestDebuffBackground','toggle','Show priority-colored backdrop'),field('debuffBackgroundOpacity','range','Opacity percent',0,100),field('debuffPulseSeconds','range','Magic / Disease pulse duration',.5,3,.1)}}
local timerSection={id=hasEnergy and'power_tickers'or nil,title=hasEnergy and'Mana & energy'or'Five-second rule',
 fields={field('priestFiveSecond','toggle','Five-second-rule ring'),field('priestFiveSecondAlways','toggle','Show mana regeneration cycle')}}
if isRogue then
 timerSection.title='Energy ticker'
 timerSection.fields={{key='rogueEnergyCircle',type='toggle',label='Show energy circle in combat',default=true,
  tooltip='Shows energy in the level circle during combat and gives it a brief gold tint when you gain energy.'}}
end
if hasEnergy then
 local ticker=field('energyTicker','toggle','Show energy ticker')
 ticker.tooltip='Shows the two-second energy cycle in the level circle while below full energy. The fill matches the energy bar and syncs to observed gains.'
 timerSection.fields[#timerSection.fields+1]=ticker
end
if hasEnergy or E.CPA.HasManaCycle and E.CPA.HasManaCycle()then
 local outside=field('powerTicksOutOfCombat','toggle','Show regeneration ticks out of combat')
 outside.tooltip=hasEnergy and not isRogue
  and 'Show enabled mana and energy cycles in the level circle outside combat while below full power.'
  or 'Show the enabled regeneration cycle in the level circle outside combat while below full power.'
 timerSection.fields[#timerSection.fields+1]=outside
end
E.CPA.schemas.timers={title='Power timers',sections={timerSection}}
E.CPA.schemas.auras={title='Player Auras',sections=sections}
E.CPA.schemas.auras.colors={key='debuffColors',labels={magic='Magic',disease='Disease',curse='Curse',poison='Poison',other='Other'},defaults=copy(categoryColors)}
E.CPA.schemas.auras.priority={key='debuffPriorityOrder',options=copy(categoryOrder)}
local function aura(api,index)
 local name,rank,texture,count,dtype,duration,expires,caster,_,_,id=api('player',index)
 return name,rank,texture,count,dtype,duration,expires,caster,id
end
local function auraRowPosition(holder)
 local scale=holder:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local point=M.RowOrigin and M.RowOrigin(holder,settings())or(not holder.buff and settings().debuffGrowth==2 and'TOPRIGHT'or'TOPLEFT')
 local x=point:find('RIGHT',1,true)and holder:GetRight()or holder:GetLeft()
 local y=point:find('BOTTOM',1,true)and holder:GetBottom()or holder:GetTop()
 if x and y then return x*scale-(UIParent:GetLeft()or 0),y*scale-(UIParent:GetBottom()or 0),point end
end
M.RowPosition=auraRowPosition
function M.SaveRowPosition(holder,x,y,dx,dy,point)
 if not(x and y)then return false,'Aura row geometry is unavailable.'end
 local scale=UIParent:GetEffectiveScale()
 settings()[holder.buff and'Buffs'or'Debuffs']={point=point,x=x+dx/scale,y=y+dy/scale,flowOrigin=M.RowOrigin and true or nil}
 return true
end
local function setRowAnchor(holder,point,relative,x,y)
 if holder.GetPoint then
  local old,parent,edge,xx,yy=holder:GetPoint(1)
  if old==point and parent==UIParent and edge==relative and xx==x and yy==y then return end
 end
 holder:ClearAllPoints();holder:SetPoint(point,UIParent,relative,x,y)
end
local function anchorDefaultDebuffs(holder,s,point,xInset,yInset)
 local buffs=M.bars.Buffs
 local scale=holder:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local right, bottom
 if buffs and s.showCPABuffs~=false and E.FrameRectInUI then
  for _,button in ipairs(buffs.buttons)do
   if button:IsShown()then
    local _,r,b=E.FrameRectInUI(button)
    if r then right=math.max(right or r,r);bottom=math.min(bottom or b,b)end
   end
  end
 end
 if not right and E.FrameRectInUI then
  local _,r,b=E.FrameRectInUI(ConsolidatedBuffs or BuffFrame)
  right,bottom=r,b and b-22
  local previous
  for i=1,32 do
   local button=_G['BuffButton'..i]
   if button and button:IsVisible()then
    local _,_,edge=E.FrameRectInUI(button)
    if edge then previous=math.min(previous or edge,edge)end
   end
  end
  if previous then bottom=previous end
 end
 if right then
  setRowAnchor(holder,point,'BOTTOMLEFT',(right-(UIParent:GetLeft()or 0))/scale-xInset,
   (bottom-(UIParent:GetBottom()or 0)-12)/scale-yInset)
 else setRowAnchor(holder,point,'TOPRIGHT',-180/scale-xInset,-65/scale-yInset)end
end
local function rebase(pos,from,to,width,height,scale)
 local oldRight=from:find('RIGHT',1,true)and 1 or 0
 local newRight=to:find('RIGHT',1,true)and 1 or 0
 local oldTop=from:find('TOP',1,true)and 1 or 0
 local newTop=to:find('TOP',1,true)and 1 or 0
 pos.x=pos.x+(newRight-oldRight)*width*scale
 pos.y=pos.y+(newTop-oldTop)*height*scale
end
local function anchor(holder,isBuff,s)
 if holder.stormLayoutDragging then return end
 local scale=math.max(.25,math.min(2,tonumber(s[isBuff and'buffScale'or'debuffScale'])or 1))
 if (holder.GetScale and holder:GetScale()or holder.setupScale or 1)~=scale then holder:SetScale(scale)end
 holder.setupScale=scale
 local pos=s[isBuff and 'Buffs'or 'Debuffs']
 local origin=M.RowOrigin and M.RowOrigin(holder,s)
 if pos and type(pos.x)=='number'and type(pos.y)=='number'then
  local point=pos.point or'BOTTOMLEFT'
  if origin and holder.iconSize then
   if not pos.flowOrigin then
    local legacy=M.RowOrigin(holder,s,true)
    local width,height=M.LegacyRowSize(holder,s)
    rebase(pos,point,legacy,width,height,scale)
    point=legacy;pos.flowOrigin=true
   end
   if point~=origin then rebase(pos,point,origin,holder.iconSize,holder.iconSize,scale)end
   pos.point=origin;point=origin
  end
  setRowAnchor(holder,point,'BOTTOMLEFT',pos.x/scale,pos.y/scale)
 else
  local width,height
  if origin then width,height=M.RowFootprint(holder,s)end
  local point=origin or'TOPRIGHT'
  local xInset=point:find('LEFT',1,true)and (width or 0)or 0
  local yInset=point:find('BOTTOM',1,true)and (height or 0)or 0
  if isBuff then setRowAnchor(holder,point,'TOPRIGHT',-205/scale-xInset,-13/scale-yInset)
  else anchorDefaultDebuffs(holder,s,point,xInset,yInset)end
 end
end
local function textFlags(s)return s.thickTextOutline and 'THICKOUTLINE'or 'OUTLINE'end
local function formatTime(seconds)
 if seconds<=0 then return ''end
 if seconds<90 then return math.ceil(seconds)..'s'end
 if seconds<5401 then return math.ceil(seconds/60)..'m'end
 if seconds<129601 then return math.ceil(seconds/3600)..'h'end
 return math.ceil(seconds/86400)..'d'
end
M.FormatDuration=formatTime
local function paintCountdown(button,s,remaining,combat,format)
 local visible=remaining>0 and countdownVisible(s,combat,button.combatReadout)
 if visible then
  local text=format(remaining)
  if button.durationValue~=text then button.durationValue=text;button.duration:SetText(text)end
  local D=E.Cooldowns
  if D and D.SetCountdownColor then D.SetCountdownColor(button.duration,remaining)end
  local alpha=combat and button.combatReadout and .96 or .66
  if button.timerAlpha~=alpha then button.duration:SetAlpha(alpha);button.timerAlpha=alpha end
 end
 setShown(button.duration,visible)
 return visible
end
local refresh
local function newButton(holder,index,buff)
 local name=not holder.example and ('EpochModsPlayerAura'..(buff and 'Buff'or 'Debuff')..index)or nil
 local b=CreateFrame('Button',name,holder,name and buff and 'BuffButtonTemplate'or nil)
 b.unit='player';b.filter=buff and 'HELPFUL'or 'HARMFUL';b:SetID(index)
 -- Native template regions are replaced with the source CPA presentation.
 if name then for _,suffix in ipairs({'Icon','Count','Duration'})do local r=_G[name..suffix];if r then r:Hide()end end end
 b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetAllPoints()
 b.cooldown=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');b.cooldown:SetAllPoints();b.cooldown:SetReverse(true);b.cooldown:SetDrawEdge(false);b.cooldown.noCooldownCount=true
 local layer=CreateFrame('Frame',nil,b);layer:SetAllPoints();layer:SetFrameLevel(b.cooldown:GetFrameLevel()+2);layer:EnableMouse(false)
 b.count=layer:CreateFontString(nil,'OVERLAY');b.count:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',1,1)
 b.duration=layer:CreateFontString(nil,'OVERLAY');b.duration:SetJustifyH('CENTER')
 b.buff=buff;b.index=index
 if holder.example then
  b.shade=layer:CreateTexture(nil,'BACKGROUND');b.shade:SetAllPoints(b);b.shade:SetTexture(0,0,0,1);b.shade:Hide()
  b:EnableMouse(false);b:Hide();return b
 end
 b:SetScript('OnEnter',function(self)
  if not self.auraName or not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  if self.previewAura then if GameTooltip.SetHyperlink then GameTooltip:SetHyperlink('spell:'..self.spellId)else GameTooltip:SetText(self.auraName)end
  elseif self.enchantSlot then GameTooltip:SetInventoryItem('player',self.enchantSlot)
  elseif self.buff then GameTooltip:SetUnitBuff('player',self.auraIndex or self.index)else GameTooltip:SetUnitDebuff('player',self.index)end
  GameTooltip:Show()
 end)
 b:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end)
 if buff then
  b:RegisterForClicks('RightButtonUp')
  b:SetScript('OnClick',function(self,button)
   if button~='RightButton'or not self.auraName or self.previewAura then return end
   if self.enchantSlot then
    if TempEnchantButton_OnClick then TempEnchantButton_OnClick(self,button)
    elseif CancelItemTempEnchantment then CancelItemTempEnchantment(self.enchantSlot==16 and 1 or 2)end
    return
   end
   -- Original 3.3.5's own BuffButtonTemplate/OnClick path. Recheck identity
   -- at hardware click time to avoid cancelling a different aura after reindex.
   local name,rank,_,_,_,_,_,_,id=aura(UnitBuff,self.auraIndex or self.index)
   if name==self.auraName and rank==self.auraRank and (not id or not self.spellId or id==self.spellId)then
    if BuffButton_OnClick then BuffButton_OnClick(self,button)end
   elseif refresh then refresh()end
  end)
 end
 b:Hide();return b
end
local function createBar(kind,buff)
 local h=CreateFrame('Frame','EpochModsPlayerAuras'..kind,UIParent)
 h.buttons={};h.buff=buff;h.kind=kind;h:SetMovable(true);h:SetClampedToScreen(not buff)
 local handle=CreateFrame('Button',nil,h);h.dragHandle=handle
 handle:SetSize(90,18);handle:SetPoint(buff and 'BOTTOMLEFT'or 'TOPLEFT',h,buff and 'BOTTOMLEFT'or 'TOPLEFT',0,0)
 handle:SetFrameLevel(h:GetFrameLevel()+10);handle:SetBackdrop({bgFile=WHITE});handle:SetBackdropColor(buff and .3 or .7,.35,buff and .9 or .3,.85)
 local caption=handle:CreateFontString(nil,'OVERLAY');caption:SetFont(fontPath(),11,'OUTLINE');caption:SetPoint('CENTER');caption:SetText('Move '..kind)
 if E.PaintMover then
  handle:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
  E.PaintMover(handle,caption,'auras')
 end
 handle:RegisterForDrag('LeftButton')
 local startX,startY,edgeX,top,point
 handle:SetScript('OnDragStart',function()
  if not M.unlocked or InCombatLockdown()then return end
  edgeX,top,point=auraRowPosition(h);startX,startY=GetCursorPosition()
  h.stormLayoutDragging=true;h:StartMoving()
 end)
 handle:SetScript('OnDragStop',function()
  if not h.stormLayoutDragging then return end
  h:StopMovingOrSizing();h.stormLayoutDragging=nil
  local x,y=GetCursorPosition()
  if not InCombatLockdown()then M.SaveRowPosition(h,edgeX,top,x-startX,y-startY,point)end
  anchor(h,buff,settings())
 end)
 handle:Hide();return h
end
local function layoutButton(h,b,s,index)
 local buff=h.buff;local prefix=buff and"buff"or"debuff"
 local columns,size=h.columns,h.iconSize
 local timerSize=clamp(s[prefix.."TimerSize"],6,24,defaults[prefix.."TimerSize"])*.5
 local below=M.CountdownBelow(s)
  local col=(index-1)%columns;local row=math.floor((index-1)/columns)
  b:ClearAllPoints();b:SetPoint(buff and 'BOTTOMLEFT'or 'TOPLEFT',h,buff and 'BOTTOMLEFT'or 'TOPLEFT',col*(size+2),(buff and 1 or -1)*row*(size+h.timerGap));b:SetSize(size,size)
  b.count:SetFont(fontPath(),clamp(s[prefix..'StackSize'],6,24,9),textFlags(s))
  -- Source duration FontString was permanently scaled .5; direct font size
  -- preserves its visible size on 3.3.5, whose FontStrings lack SetScale.
  b.duration:SetFont(fontPath(),timerSize,textFlags(s))
  b.duration:SetAlpha(.66);b.timerAlpha=.66
  b.duration:ClearAllPoints()
  if below then b.duration:SetPoint('TOP',b,'BOTTOM',0,-1)
  else b.duration:SetPoint('CENTER',b,'CENTER',0,0)end
end
local function layout(h,s)
 local buff=h.buff;local prefix=buff and 'buff'or 'debuff'
 local maximum=64
 local count=math.floor(clamp(s[prefix..'Limit'],1,maximum,buff and 32 or 7))
 if h.example then count=math.min(count,h.exampleCount or 5)end
 local columns=math.floor(clamp(s[prefix..'IconsPerRow'],1,16,buff and 8 or 7))
 local size=clamp(s[prefix..'IconSize'],12,48,24)
 local timerSize=clamp(s[prefix..'TimerSize'],6,24,defaults[prefix..'TimerSize'])*.5
 local below=M.CountdownBelow(s)
 h.timerGap=below and math.max(5,math.ceil(timerSize)+3) or 5
 h.limit=count;h.columns=columns;h.iconSize=size;h.maxIconRowWidth=columns*size+(columns-1)*2;h.iconHeight=size
 h:SetSize((h.example and math.min(columns,count)or columns)*(size+2),math.ceil(count/columns)*(size+15))
 if not h.example and not M.RowOrigin then anchor(h,buff,s)end
 local warmCount=h.example and count or math.min(count,math.max(#h.buttons,buff and 32 or 10))
 for index=1,warmCount do
  local b=h.buttons[index]or newButton(h,index,buff);h.buttons[index]=b
  layoutButton(h,b,s,index)
 end
 for index=count+1,#h.buttons do h.buttons[index]:Hide()end
 if M.LayoutExistingGrid then h.gridCount=nil;M.LayoutExistingGrid(h,s)end
 if h.example then setShown(h,s[buff and 'showCPABuffs'or 'showCPADebuffs']~=false)end
 if h.dragHandle then setShown(h.dragHandle,M.unlocked)end
end
local enchantState={{slot=16},{slot=17}};local enchants={}
local function scanEnchants()
 local changed=false
 if not GetWeaponEnchantInfo then return false end
 local main,mainMS,mainCharges,off,offMS,offCharges=GetWeaponEnchantInfo()
 local now=GetTime();local n=0
 for i,record in ipairs(enchantState)do
  local present;if i==1 then present=main else present=off end
  local ms,charges;if i==1 then ms,charges=mainMS,mainCharges else ms,charges=offMS,offCharges end
  local active=present and present~=0
  local texture=active and GetInventoryItemTexture('player',record.slot)
  if record.active~=not not active or record.texture~=texture or record.charges~=charges then changed=true end
  if active then
   local seconds=math.max(0,(tonumber(ms)or 0)/1000)
   local expiry=seconds>0 and now+seconds or 0
   if not record.expires or math.abs(expiry-record.expires)>.25 then
    changed=true;record.expires=expiry;record.duration=seconds
   end
   record.active=true;record.texture=texture;record.charges=charges
   n=n+1;enchants[n]=record
  else record.active=false;record.texture=nil;record.charges=charges;record.expires=nil end
 end
 for i=#enchants,n+1,-1 do enchants[i]=nil end
 return changed
end
local previewBuffs={1243,139,10060,29166,14752}
local previewDruidBuffs={1126,467,774,29166,8936}
local previewDebuffs={589,116,2818,55078,980}
local previewTypes={'Magic','Magic','Poison','Disease','Curse'}
local function newDebuffBackdrop(row)
 local f=CreateFrame('Frame',nil,row);f:SetFrameLevel(row:GetFrameLevel());f:EnableMouse(false)
 f.leftFade=f:CreateTexture(nil,'BACKGROUND');f.rightFade=f:CreateTexture(nil,'BACKGROUND')
 f.leftFade:SetPoint('TOPLEFT',f,'TOPLEFT');f.leftFade:SetPoint('BOTTOMRIGHT',f,'BOTTOM')
 f.rightFade:SetPoint('TOPLEFT',f,'TOP');f.rightFade:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT')
 f.leftFade:SetTexture(MEDIA..'DebuffGradient.tga');f.leftFade:SetTexCoord(1,0,0,1)
 f.rightFade:SetTexture(MEDIA..'DebuffGradient.tga');f.rightFade:SetTexCoord(0,1,0,1)
 f:Hide();return f
end
local function layoutDebuffBackdrop(f,row,s)
 local count,per,size=row.visibleCount or 0,row.columns,row.iconSize
 local width,height=row:GetWidth(),row:GetHeight()
 if row.gridCount~=count then
  -- The original rightward layout reserves space for empty slots. Use the
  -- visible footprint and its fixed gaps, as the directional grid does.
  local columns,rows=math.min(count,per),math.ceil(count/per)
  width=columns*size+math.max(0,columns-1)*2
  height=rows*size+math.max(0,rows-1)*row.timerGap
 end
 local bottomPad=M.CountdownBelow(s)and row.hasVisibleCountdown and row.timerGap or 3
 local left,right,top,bottom=-size,width+size,row:GetHeight()+3,row:GetHeight()-height-bottomPad
 if f.left==left and f.right==right and f.top==top and f.bottom==bottom then return end
 f.left,f.right,f.top,f.bottom=left,right,top,bottom
 f:ClearAllPoints();f:SetPoint('TOPLEFT',row,'BOTTOMLEFT',left,top)
 f:SetPoint('BOTTOMRIGHT',row,'BOTTOMLEFT',right,bottom)
end
local function paintDebuffBackdrop(f,row,s,color,opacity)
 layoutDebuffBackdrop(f,row,s)
 if f.red~=color.r or f.green~=color.g or f.blue~=color.b then
  f.red,f.green,f.blue=color.r,color.g,color.b
  f.leftFade:SetVertexColor(color.r,color.g,color.b,1);f.rightFade:SetVertexColor(color.r,color.g,color.b,1)
 end
 if math.abs(f:GetAlpha()-opacity)>.000001 then f:SetAlpha(opacity)end
 setShown(f,true)
end
function M.RenderEmbedded(view,section)
 local title=section.title
 local debuff=title=='Debuffs'or title=='Debuff backdrop'or title=='Debuff type colors'or title=='Debuff type priority'
 if not debuff and title~='Buffs'and title~='Both aura rows'then return false end
 local panel=view.auraSample
 if not panel then
  panel=CreateFrame('Frame',nil,view);panel:SetAllPoints(view);view.auraSample=panel
 end
 local key=debuff and'debuffs'or'buffs'
 local h=panel[key]
 if not h then
  h=CreateFrame('Frame',nil,panel);h.buttons={};h.buff=not debuff;h.example=true;panel[key]=h
  if debuff then h.sampleBackdrop=newDebuffBackdrop(h)end
 end
 if panel.buffs then panel.buffs:Hide()end
 if panel.debuffs then panel.debuffs:Hide()end
 local s=settings();local ids=debuff and previewDebuffs or select(2,UnitClass('player'))=='DRUID'and previewDruidBuffs or previewBuffs
 local hidden=s[debuff and'showCPADebuffs'or'showCPABuffs']==false
 if hidden then return false end
 local prefix=debuff and'Debuff'or'Buff'
 local enchant=not debuff and s.showWeaponEnchants~=false
 local detail=view.featureZoom and title=='Debuff backdrop'
 local layoutSettings=s
 if detail then
  -- A single example row gives the gradient room to show both fading edges.
  layoutSettings=setmetatable({debuffLimit=#ids,debuffIconsPerRow=#ids,debuffGrowth=1,debuffWrap=1,debuffGap=5},{__index=s})
 end
 h.exampleCount=#ids;layout(h,layoutSettings)
 h.visibleCount=h.limit;h.hasVisibleCountdown=false
 for i=1,h.limit do
  local b=h.buttons[i]
  local spell=(enchant and i>1)and ids[i-1]or ids[i]
  local name,_,icon=GetSpellInfo(spell)
  if enchant and i==1 then name,icon='Weapon enchant',[[Interface\Icons\Spell_Holy_GreaterHeal]]end
  b.auraName=name or'Sample';b.icon:SetTexture(icon or[[Interface\Icons\INV_Misc_QuestionMark]])
  b.count:SetText(i==2 and'3'or'');setShown(b.count,not s['hide'..prefix..'Stacks'])
  local D=E.Cooldowns
  local policy=D and D.Policy and D.Policy(debuff and 'playerDebuffs'or'playerBuffs')
  local remaining=i==1 and 2.4 or i==2 and 18 or 120
  b.duration:SetText(policy and D.Format(remaining)or formatTime(remaining))
  if D and D.SetCountdownColor then D.SetCountdownColor(b.duration,remaining)end
  local swipe=D and D.SwipeOpacity
  local enchantIcon=enchant and i==1
  local major=not debuff and not enchantIcon and M.IsDefensiveBuff(spell,name)
  local visible=countdownVisible(s,true,debuff or major)
  setShown(b.duration,visible)
  if visible then h.hasVisibleCountdown=true end
  local small=not debuff and not enchantIcon and not major and h.iconSize*(s.buffScale or 1)<=24
  local opacity=policy and policy.alpha or not s['hide'..prefix..'Swipe'] and (swipe and swipe()or 1)or 0
  b.shade:SetAlpha((debuff or major)and .12*opacity or .34*opacity)
  setShown(b.shade,not small and opacity>0)
  b.cooldown:Hide();b:Show()
 end
 if M.LayoutExistingGrid then M.LayoutExistingGrid(h,layoutSettings)end
 local bg=h.sampleBackdrop
 local width,height=h:GetWidth(),h:GetHeight()
 -- The grid ends at the last icon. Fit and center everything drawn below it too.
 local bottom=M.CountdownBelow(s)and h.hasVisibleCountdown and h.timerGap or 0
 local x,y=0,-bottom*.5
 height=height+bottom
 if bg and s.priestDebuffBackground~=false then
  local category=detail and (s.debuffPriorityOrder or defaultDebuffOrder())[1]or'magic'
  local tint=s.debuffColors and s.debuffColors[category]or categoryColors[category]or categoryColors.magic
  paintDebuffBackdrop(bg,h,s,tint,clamp(s.debuffBackgroundOpacity,0,100,33)/100)
  x,y=(bg.left+bg.right-width)*.5,(bg.top+bg.bottom-h:GetHeight())*.5
  width,height=bg.right-bg.left,bg.top-bg.bottom
 elseif bg then setShown(bg,false)end
 local padding=view.featureZoom and 16 or 28
 local fit=math.min((view:GetWidth()-padding)/math.max(1,width),(view:GetHeight()-padding)/math.max(1,height))
 local scale=view.featureZoom and math.min(fit,3.4)or math.min(fit,s[debuff and'debuffScale'or'buffScale']or 1)
 -- Anchor offsets already use the scaled holder's coordinates.
 h:SetScale(scale);h:ClearAllPoints();h:SetPoint('CENTER',panel,'CENTER',-x,-y)
 panel:Show();h:Show();return true
end
local function applyAuraSwipe(b,opacity,now,static)
 local duration,expires=b.auraDuration,b.expires
 if static or b.smallBuff or opacity<=0 or not duration or duration<=0 or not expires or expires<=now then
  b.swipeOpacity=nil
  setShown(b.cooldown,false)
  return
 end
 local start=expires-duration
 b.swipeOpacity=b.combatReadout and opacity*.36 or opacity
 if b.cooldownStart~=start or b.cooldownLength~=duration or not b.cooldown:IsShown()then
  b.cooldown:SetCooldown(start,duration);b.cooldownStart,b.cooldownLength=start,duration
 end
 setShown(b.cooldown,true)
end
local function expiryPulseWindow(buff,s,policy)
 if M.staticPreview then return 0 end
 if policy then return policy.flash and policy.warning or 0 end
 if s[buff and 'flashBuffs'or'flashDebuffs']==false then return 0 end
 return clamp(s.expiryWarningPercent,1,100,30)/100
end
function M.ExpiryPulseAlpha(now)
 -- The native aura fades linearly between 30% and 100% over two 0.75s halves.
 return .3+.7*math.abs((now%1.5)/.75-1)
end
local function paintAuraPulse(b,remaining,warning,now)
 local alpha=1
 if remaining>0 and remaining<=(b.auraDuration or 0)*warning then
  alpha=M.ExpiryPulseAlpha(now)
 end
 if b.iconAlpha~=alpha then b.icon:SetAlpha(alpha);b.iconAlpha=alpha end
 if b.swipeOpacity then
  local swipeAlpha=b.swipeOpacity*alpha
  if b.swipeAlpha~=swipeAlpha then b.cooldown:SetAlpha(swipeAlpha);b.swipeAlpha=swipeAlpha end
 end
end
local function updateRow(h,s)
 local buff=h.buff;local api=buff and UnitBuff or UnitDebuff
 local rowShown=s[buff and 'showCPABuffs'or 'showCPADebuffs']~=false
 local previous=h.visibleCount or 0
 h.visibleCount=0;h.hasVisibleCountdown=false
 local enchantCount=buff and s.showWeaponEnchants~=false and #enchants or 0
 local now,combat=GetTime(),InCombatLockdown()
 local preview=M.previewExpires and M.previewExpires>now
 local static=M.staticPreview and preview
 local samples=preview and (buff and(select(2,UnitClass('player'))=='DRUID'and previewDruidBuffs or previewBuffs)or previewDebuffs)
 local D=E.Cooldowns
 local policy=D and D.Policy and D.Policy(buff and 'playerBuffs'or'playerDebuffs')
 local warning=expiryPulseWindow(buff,s,policy)
 local format=policy and D.Format or formatTime
 local swipe=D and D.SwipeOpacity
 local legacySwipe=not s[buff and 'hideBuffSwipe'or 'hideDebuffSwipe']
 local opacity=policy and policy.alpha or legacySwipe and (swipe and swipe()or 1)or 0
 local smallBuff=buff and h.iconSize*(s.buffScale or 1)<=24
 for index=1,rowShown and h.limit or 0 do
  local enchant=index<=enchantCount and enchants[index]
  local auraIndex=index-enchantCount
  local name,rank,texture,count,dtype,duration,expires,caster,id
  if preview then
   id=samples[index];name=nil;enchant=nil
   if id then name,rank,texture=GetSpellInfo(id);name=name or(buff and'Preview buff'or'Preview debuff');texture=texture or'Interface\\Icons\\INV_Misc_QuestionMark'
    count=index==2 and 3 or 1;dtype=not buff and previewTypes[index]or nil;duration=60
    expires=(M.previewExpires==math.huge and now+10 or M.previewExpires)+index*4;caster='player'
   end
  elseif enchant then name='Temporary weapon enchant';texture=enchant.texture;count=enchant.charges;duration=enchant.duration;expires=enchant.expires;caster='player'
  else name,rank,texture,count,dtype,duration,expires,caster,id=aura(api,auraIndex)
  end
  if not name then break end
  local b=h.buttons[index]
  if not b then b=newButton(h,index,buff);h.buttons[index]=b;layoutButton(h,b,s,index)end
  b.previewAura=not not preview
  b.enchantSlot=enchant and enchant.slot or nil;b.auraIndex=enchant and nil or auraIndex
  if b:GetID()~=(b.enchantSlot or auraIndex)then b:SetID(b.enchantSlot or auraIndex)end
  b.auraName=name;b.auraRank=rank;b.spellId=id;b.auraDuration=duration;b.expires=expires;b.auraCaster=caster;b.debuffType=dtype
   local major=buff and not enchant and M.IsDefensiveBuff(id,name)
   b.smallBuff=smallBuff and not enchant and not major
   b.combatReadout=not buff or major
   h.visibleCount=index
   b.icon:SetTexture(texture);b.count:SetText((count or 0)>1 and count or '')
   setShown(b.count,not s[buff and 'hideBuffStacks'or 'hideDebuffStacks'])
   applyAuraSwipe(b,opacity,now,static)
   local remaining=(expires or 0)-now
   if paintCountdown(b,s,remaining,combat,format)then h.hasVisibleCountdown=true end
   paintAuraPulse(b,remaining,warning,now)
   setShown(b,true)
 end
 for index=h.visibleCount+1,previous do
  local b=h.buttons[index]
  b.auraName=nil;b.previewAura=nil;b.enchantSlot=nil
  b:Hide();b.duration:SetText('');b.durationValue=nil
 end
 if M.LayoutExistingGrid then M.LayoutExistingGrid(h,s)end
 local arranging=preview and E.Setup and E.Setup.layoutEditing
 if arranging and not rowShown then h:SetSize(math.min(h.columns,h.limit)*(h.iconSize+2),h.iconSize)end
 setShown(h,rowShown or arranging)
 if M.RowOrigin or not buff and s.Debuffs==nil then anchor(h,buff,s)end
end
do
local ids={[871]=true,[498]=true,[642]=true,[1022]=true,[22812]=true,[22842]=true,[61336]=true,[33206]=true,
 [47788]=true,[48707]=true,[48792]=true,[55233]=true,[47585]=true,[31224]=true,[5277]=true,[12975]=true,[23920]=true}
local names
function M.IsDefensiveBuff(id,name)
 if ids[id]then return true end
 if not names then
  names={}
  for spell in pairs(ids)do local label=GetSpellInfo(spell);if label then names[label]=true end end
 end
 return names[name]
end
end
local nativeHooksInstalled=false
local stockRecords={};local stockWatches={}
local stockKeys={BuffButton='hideBlizzardBuffs',DebuffButton='hideBlizzardDebuffs',TempEnchant='hideBlizzardWeaponEnchants'}
local function wantsStockHidden(prefix)
 return M.ready and enabled()and settings()[stockKeys[prefix]]==true
end
local function externallyHidden(button)
 local current=button
 for i=1,12 do
  if not current then return false end
  if current.MAHidden then return true end
  local name=current.GetName and current:GetName()
  if name and MovAny and MovAny.GetFrameOptions then
   local option=MovAny:GetFrameOptions(name)
   if option and option.hidden then return true end
  end
  current=current.GetParent and current:GetParent()
 end
 return false
end
local function hideStock(button,prefix,index)
 if not button then return end
 if not stockWatches[button]and button.HookScript then
  stockWatches[button]=true
  button:HookScript('OnShow',function(self)
   if wantsStockHidden(prefix)then
    if not externallyHidden(self)then stockRecords[self]=stockRecords[self]or{prefix=prefix,index=index}end
    self:Hide()
   end
  end)
 end
 if wantsStockHidden(prefix)then
  if button:IsShown()and not externallyHidden(button)then stockRecords[button]=stockRecords[button]or{prefix=prefix,index=index}end
  button:Hide()
 end
end
local function hideStockEnchants()
 for i=1,2 do hideStock(_G['TempEnchant'..i],'TempEnchant',i)end
end
local function stockVisibility()
 if not M.ready then return end
 for _,prefix in ipairs({'BuffButton','DebuffButton'})do for i=1,64 do hideStock(_G[prefix..i],prefix,i)end end
 hideStockEnchants()
end
local function restoreStock()
 local enchants=false;local restoreFirst,restoreSecond
 for button,record in pairs(stockRecords)do
  if not wantsStockHidden(record.prefix)then
   stockRecords[button]=nil
   if not externallyHidden(button)then
    if record.prefix=='TempEnchant'then
     enchants=true;if record.index==1 then restoreFirst=true else restoreSecond=true end
    elseif AuraButton_Update then AuraButton_Update(record.prefix,record.index,record.prefix=='BuffButton'and'HELPFUL'or'HARMFUL')end
   end
  end
 end
 if enchants and TemporaryEnchantFrame_OnUpdate and TemporaryEnchantFrame then
  local first,second=TempEnchant1,TempEnchant2
  local keepFirst=first and not first:IsShown()and not restoreFirst
  local keepSecond=second and not second:IsShown()and not restoreSecond
  -- Native updates determine real enchant presence. Preserve external hiding;
  -- both native enchant slots share one visibility toggle.
  TemporaryEnchantFrame_OnUpdate(TemporaryEnchantFrame,0)
  if first and(keepFirst or externallyHidden(first))then first:Hide()end
  if second and(keepSecond or externallyHidden(second))then second:Hide()end
 end
end
local function installNativeHooks()
 if nativeHooksInstalled then return end
 if hooksecurefunc and AuraButton_Update then
  hooksecurefunc('AuraButton_Update',function(prefix,index)
   if stockKeys[prefix]then hideStock(_G[prefix..index],prefix,index)end
  end)
 end
 if hooksecurefunc and TemporaryEnchantFrame_OnUpdate then hooksecurefunc('TemporaryEnchantFrame_OnUpdate',hideStockEnchants)end
 nativeHooksInstalled=true
end
local function backdrop(s,rescan,now)
 local h=M.bars.Debuffs
 if not h then return end
 if not h.background then h.background=newDebuffBackdrop(h)end
 local f=h.background
 if s.priestDebuffBackground==false or not h:IsShown()or h.visibleCount==0 then setShown(f,false);return end
 local seen=M.debuffSeen
 now=now or GetTime()
 local preview=M.previewExpires and M.previewExpires>now
 if not M.staticPreview and (rescan or not seen)then
  seen=seen or{};M.debuffSeen=seen;for key in pairs(seen)do seen[key]=nil end
  local first=1
  if not preview then
   for i=1,h.visibleCount do
    local dtype=h.buttons[i].debuffType
    local key=dtype and dtype:lower()or 'other'
    seen[categoryColors[key]and key or 'other']=true
   end
   -- The layout scan already checked for the first absent aura. Only read
   -- remaining debuffs beyond the display cap for backdrop priorities.
   first=h.visibleCount==h.limit and h.limit+1 or 81
  end
  for i=first,80 do
   local name,_,_,_,dtype=aura(UnitDebuff,i);if not name then break end
   local key=dtype and dtype:lower()or 'other'
   seen[categoryColors[key]and key or 'other']=true
  end
 end
 local selected
 for _,key in ipairs(s.debuffPriorityOrder or defaultDebuffOrder())do
  if categoryColors[key]and(preview and key=='magic'or not M.staticPreview and seen and seen[key])then selected=key;break end
 end
 if not selected then setShown(f,false);return end
 local c=s.debuffColors and s.debuffColors[selected]or categoryColors[selected]
 f.category=selected
 local opacity=clamp(s.debuffBackgroundOpacity,0,100,33)/100
 local speed=clamp(s.debuffPulseSeconds,.5,3,1.1)
 if not M.staticPreview and (selected=='magic'or selected=='disease')then opacity=opacity*(.5-.5*math.cos(now*math.pi/speed))end
 paintDebuffBackdrop(f,h,s,c,opacity)
end
local function levelAnchor()
 local f=E.PlayerFrame
 return(f and f.GetLevelAnchor and f.GetLevelAnchor())or PlayerLevelText
end
function T.LevelCircleFrameLevel(parent)return parent:GetFrameLevel()+600 end
local function createManaRing(parent,level,example)
 local ring=CreateFrame('Frame',nil,parent);ring:EnableMouse(false);ring:SetSize(22,22)
 ring:SetFrameStrata(parent:GetFrameStrata());ring:SetFrameLevel(example and parent:GetFrameLevel()+4 or T.LevelCircleFrameLevel(parent));ring:SetPoint('CENTER',level,'CENTER',0,0)
 if level~=PlayerFrame then ring.levelText=level end
 ring:Hide();return ring
end
local function powerColor(powerType,previewBar)
 local bar=previewBar
 if not bar then
  local displayed=UnitPowerType and UnitPowerType('player')or 0
  local player=E.PlayerFrame
  if displayed==powerType then
   bar=player and player.GetPowerBar and player.GetPowerBar('player')or PlayerFrameManaBar
  elseif powerType==0 then bar=PlayerFrameAlternateManaBar end
 end
 if bar and bar.GetStatusBarColor then
  local r,g,b=bar:GetStatusBarColor()
  if r and g and b then return r,g,b end
 end
 local color=PowerBarColor and(PowerBarColor[powerType]or PowerBarColor[powerType==3 and'ENERGY'or'MANA'])
 if color then return color.r,color.g,color.b end
 if powerType==3 then return 1,.85,.12 end
 return .1,.45,1
end
local manaCombatIconOwner={}
local function paintResourceRing(ring,progress,mode,seconds,tint,previewBar,fillAlpha)
 local cycle=mode=='lockout'or mode=='regen'or mode=='energyTick'
 E.CPA.SetLevelCircleNative(ring,cycle and ring.levelText or nil)
 if ring==M.ring then
  -- The native swords can show through the translucent cycle backdrop.
  E.CPA.SetLevelCircleNative(manaCombatIconOwner,cycle and PlayerAttackIcon or nil)
 end
 if seconds and not ring.number then
  local text=ring:CreateFontString(nil,'OVERLAY');ring.number=text
  E.CPA.FontLevelCircle(text);text:SetTextColor(1,1,1,1);E.CPA.CenterLevelDigits(text,ring)
 end
 if ring.number then
  if seconds and ring.seconds~=seconds then ring.number:SetText(tostring(seconds));ring.seconds=seconds end
  setShown(ring.number,seconds~=nil)
 end
 if not mode then E.CPA.HideLevelFill(ring);ring.mode=nil;setShown(ring,false);return end
 if ring:GetAlpha()~=1 then ring:SetAlpha(1)end
 local fill=ring.stormLevelFill
 local duration=ring.mode==mode and fill and fill.target<=progress and .055 or nil
 if (mode=='regen'or mode=='energyTick')and progress==1 then duration=nil end
 setShown(ring,true)
 local r,g,b
 if mode=='lockout'then r,g,b=.80,.19,.65
 elseif mode=='energy'or mode=='energyTick'then
  r,g,b=powerColor(3,previewBar)
  if tint then r,g,b=r+(1-r)*tint*.2,g*(1-tint*.18),b+(.3-b)*tint*.3 end
 else r,g,b=powerColor(0,previewBar)end
 E.CPA.PaintLevelFill(ring,progress,r,g,b,duration,mode=='energy'and 1 or nil)
 local texture=ring.stormLevelFill.fill
 fillAlpha=fillAlpha or 1
 if texture:GetAlpha()~=fillAlpha then texture:SetAlpha(fillAlpha)end
 ring.mode=mode
end
local function attachTimers()
 local level=levelAnchor()
 if level and PlayerFrame and not M.ring then M.ring=createManaRing(PlayerFrame,level);M.levelAnchor=level end
 if M.ring and level and level~=M.levelAnchor then
  M.ring:ClearAllPoints();M.ring:SetPoint('CENTER',level,'CENTER',0,0);M.levelAnchor=level
  M.ring.levelText=level~=PlayerFrame and level or nil
 end
end
function T.RenderPreviewRing(parent,level,casting,previewBar,sample)
 local s=E.Settings('playerframe')
 local idle=not casting and s.priestFiveSecondAlways~=false
 local ring=parent.stormPreviewManaRing
 local ticker=energyTickerConfigured(s)and(sample=='energy'or not sample and UnitPowerType and UnitPowerType('player')==3)
 local energy=isRogue and s.rogueEnergyCircle~=false
 local mana=sample=='mana'and timerConfigured(s)or not sample and timerEnabled(s)
 if not ticker and not energy and(not mana or not(casting or idle))then
  if ring then paintResourceRing(ring)end
  return
 end
 if not ring then ring=createManaRing(parent,level,true);parent.stormPreviewManaRing=ring end
 if ticker then paintResourceRing(ring,.62,'energyTick',nil,nil,previewBar)
 elseif energy then paintResourceRing(ring,.68,'energy',nil,.45,previewBar)
 else paintResourceRing(ring,casting and .4 or .62,casting and'lockout'or'regen',casting and 3 or nil,nil,previewBar)end
end
local function manaValue()
 local value=UnitPower and UnitPower('player',0)
 if type(value)=='number'then return value end
 if UnitMana then return UnitMana('player')end
end
local energyCycle={}
local function readEnergy(tickGain)
 local value=(UnitPower and UnitPower('player',3))or(UnitMana and UnitMana('player'))or 0
 local maximum=(UnitPowerMax and UnitPowerMax('player',3))or(UnitManaMax and UnitManaMax('player'))or 0
 local gained=tickGain and M.lastEnergy and value>M.lastEnergy and value-M.lastEnergy
 if trackingEnergy()then
  if gained then M.energyDelta=gained;M.energyDeltaAt=GetTime()end
  if maximum>0 and value<maximum then
   if not M.energyTickAt then energyCycle.mode=nil end
   if gained or not M.energyTickAt then M.energyTickAt=GetTime()end
   M.energyFullAt=nil
  elseif M.energyTickAt then
   M.energyTickAt=nil;M.energyFullAt=GetTime()
  end
 else
  M.energyTickAt=nil;M.energyFullAt=nil
  M.energyDelta=nil
 end
 if gained and not energyTickerAvailable()and InCombatLockdown()then M.energyGainAt=GetTime()end
 M.lastEnergy=value
 M.maxEnergy=maximum
 M.energyFraction=maximum>0 and clamp(value/maximum,0,1,0)or 0
end
local TICK_FADE=.18
local function gainAlpha(now,started)
 if not started then return 0 end
 local elapsed=now-started
 return math.max(0,math.min(1,elapsed/.06,(.55-elapsed)/.40))
end
local function regenProgress(ring,now,epoch,mode)
 local phase=(now-epoch)%2
 if ring.mode~=mode then ring.tickPhase=nil;ring.tickFadeAt=nil end
 if ring.tickPhase and phase<ring.tickPhase and (ring.tickEpoch==epoch or ring.tickPhase>=1.5)then
  ring.tickFadeAt=now-phase
 end
 ring.tickPhase,ring.tickEpoch=phase,epoch
 if ring.tickFadeAt then
  local fade=(now-ring.tickFadeAt)/TICK_FADE
  if fade<1 then return 1,1-fade end
  ring.tickFadeAt=nil
 end
 return phase/2,1
end
function T.GetEnergyTicker(now)
 if not trackingEnergy()then return end
 local alpha=gainAlpha(now,M.energyDeltaAt)
 if M.energyTickAt then
  local progress,fillAlpha=regenProgress(energyCycle,now,M.energyTickAt,'energyTick')
  energyCycle.mode='energyTick'
  return progress,fillAlpha,1,M.energyDelta,alpha
 end
 energyCycle.mode=nil
 if M.energyFullAt then
  local fade=math.max(0,1-(now-M.energyFullAt)/TICK_FADE)
  if fade>0 or alpha>0 then return 1,fade,fade,M.energyDelta,alpha end
 end
end
function T.GetEnergyTickerColor()return powerColor(3)end
local manaCycle={}
local function readTickerMana(gain)
 local mana,max=manaValue(),manaMaximum()
 local previous,previousMax=M.lastMana,M.maxMana
 M.lastMana,M.maxMana=mana,max
 if not E.CPA.ManaCycleAvailable()or UnitIsDeadOrGhost('player')then
  M.manaFullAt=nil;M.manaDelta=nil;manaCycle.mode=nil
  return
 end
 if type(mana)~='number'or M.GetFiveSecondRemaining()>0 then return end
 if gain and previous and mana>previous and (powerTicksVisible()and timerEnabled()or manaTickerAvailable())then
  M.manaTickAt=GetTime()
  M.manaDelta,M.manaDeltaAt=mana-previous,M.manaTickAt
 end
 if mana<max then
  M.manaFullAt=nil
 elseif T.resourceManaTicker and previous and previousMax and previous<previousMax then
  M.manaFullAt=GetTime();M.manaTickAt=nil;manaCycle.mode=nil
 end
end
function T.GetManaTicker(now)
 if not manaTickerAvailable()or type(M.lastMana)~='number'or (M.maxMana or 0)<=0 then return end
 local expires=M.fiveSecondExpires or 0
 if now<expires then return end
 local alpha=gainAlpha(now,M.manaDeltaAt)
 if M.lastMana<M.maxMana then
  M.manaTickAt=M.manaTickAt or (expires>0 and now-expires<2 and expires or now)
  local progress,fillAlpha=regenProgress(manaCycle,now,M.manaTickAt,'mana')
  manaCycle.mode='mana'
  return progress,fillAlpha,1,M.manaDelta,alpha
 end
 manaCycle.mode=nil
 if M.manaFullAt then
  local fade=math.max(0,1-(now-M.manaFullAt)/TICK_FADE)
  if fade>0 or alpha>0 then return 1,fade,fade,M.manaDelta,alpha end
 end
end
function T.GetManaTickerColor()return powerColor(0)end
function T.ManaTickerWaiting(now)
 return manaTickerAvailable()and (M.lastMana or 0)<(M.maxMana or 0)and now<(M.fiveSecondExpires or 0)
end
local function updateTimers(s)
 local interface=E.Interface
 local coverXP=interface and interface.SetManaLevelCircleVisible
 local alive=not UnitIsDeadOrGhost('player')
 local mana=alive and timerEnabled(s)
 local expires=M.fiveSecondExpires or 0
 local locked=mana and expires>0 and GetTime()<expires
 local regen=mana and s.priestFiveSecondAlways~=false and powerTicksVisible(s)
 local active=locked or regen
 local ticker=alive and energyTickerAvailable(s)
 local energy=not ticker and alive and energyCircleEnabled(s)and InCombatLockdown()
 if not active and not manaTickerAvailable()then M.manaTickAt=nil end
 if not energy then M.energyGainAt=nil end
 if (active or ticker or energy)and not M.ring and not InCombatLockdown()then attachTimers()end
 local ring=M.ring
 if not ring then return end
 if not active and not ticker and not energy then
  ring.fullFadeAt=nil;ring.tickPhase=nil;ring.tickFadeAt=nil;paintResourceRing(ring)
  if coverXP then coverXP(false)end
  return
 end
 local now=GetTime()
 local progress,mode,seconds,tint,fillAlpha,full,energyAlpha
 if ticker then
  progress,fillAlpha,energyAlpha=T.GetEnergyTicker(now)
  if progress and energyAlpha>0 then
   mode='energyTick'
   -- Full-power fade is applied to the complete level circle below.
   if not M.energyTickAt then fillAlpha=1 end
  end
 elseif energy then
  mode,progress='energy',M.energyFraction or 0
  if M.energyGainAt then
   tint=math.max(0,1-(now-M.energyGainAt)/.28)
   if tint==0 then M.energyGainAt=nil end
  end
 elseif locked then
  mode,progress='lockout',1-(expires-now)/5
  seconds=math.ceil(expires-now)
 elseif regen then
  local mana=manaValue()
  if type(mana)=='number'and mana<manaMaximum()then
   M.manaTickAt=M.manaTickAt or (expires>0 and now-expires<2 and expires or now)
   mode='regen';progress,fillAlpha=regenProgress(ring,now,M.manaTickAt,mode)
  else M.manaTickAt=nil;full=type(mana)=='number'and'regen' end
 end
 local fadesMana=full and ring.mode==full
 local circlePriority=mode=='lockout'or mode=='regen'or not not fadesMana
  or mode=='energyTick'and not InCombatLockdown()
 local xpWins=interface and interface.IsXPInLevelCircle and interface.IsXPInLevelCircle(circlePriority)
 if fadesMana and not xpWins then
  if not ring.fullFadeAt then ring.fullFadeAt=now;paintResourceRing(ring,1,full)end
  local alpha=1-(now-ring.fullFadeAt)/TICK_FADE
  if alpha>0 then
   ring:SetAlpha(alpha)
   if coverXP then coverXP(true,true)end
   return
  end
 end
 ring.fullFadeAt=nil
 if xpWins then mode,seconds=nil,nil end
 if mode~='regen'and mode~='energyTick'then ring.tickPhase=nil;ring.tickFadeAt=nil end
 paintResourceRing(ring,progress,mode,seconds,tint,nil,fillAlpha)
 if mode=='energyTick'and energyAlpha<1 then ring:SetAlpha(energyAlpha)end
 if coverXP then coverXP(mode~=nil,circlePriority)end
end
function T.IsFiveSecondEnabled()return timerEnabled()end
function T.UsesLevelCircleInCombat()return T.IsFiveSecondEnabled()or energyTickerAvailable()or energyCircleEnabled()end
function T.RefreshLevelCircle()updateTimers(timerSettings())end
local syncEvents
function M.StartFiveSecond()
 if not timerEnabled()and not manaTickerAvailable()then return end
 M.manaTickAt=nil;M.fiveSecondExpires=GetTime()+5
 M.manaFullAt=nil;M.manaDelta=nil;manaCycle.mode=nil
 updateTimers(timerSettings())
 if syncEvents then syncEvents()end
end
function M.GetFiveSecondRemaining()return math.max(0,(M.fiveSecondExpires or 0)-GetTime())end
local function costsMana(name,rank,id)
 local spell=type(id)=='number'and id>0 and id or name
 if not spell then return false end
 if C_Spell and C_Spell.GetSpellPowerCost then
  local ok,costs=pcall(C_Spell.GetSpellPowerCost,spell)
  if ok and type(costs)=='table'then
   for _,cost in ipairs(costs)do if cost.type==0 and(tonumber(cost.cost)or 0)>0 then return true end end
   if #costs>0 then return false end
  end
 end
 -- Original 3.3.5 GetSpellInfo returns cost at4 and powerType at6.
 local _,_,_,cost,_,powerType=GetSpellInfo(spell,rank)
 if (type(cost)~='number'or type(powerType)~='number')and name and spell~=name then
  _,_,_,cost,_,powerType=GetSpellInfo(name,rank)
 end
 return type(cost)=='number'and cost>0 and powerType==0
end
M.CostsMana=costsMana
function T.SetResourceTickers(energy,mana)
 energy=not not(energy and hasEnergy)
 mana=not not(mana and E.CPA.HasManaCycle())
 if (not not T.resourceEnergyTicker)==energy and (not not T.resourceManaTicker)==mana then return end
 T.resourceEnergyTicker,T.resourceManaTicker=energy,mana
 if M.loggedIn then
  if energy or energyTickerAvailable()then readEnergy(false)
  else M.energyTickAt=nil;M.energyFullAt=nil end
  if mana then readTickerMana(false)else M.manaFullAt=nil;manaCycle.mode=nil end
  if syncEvents then syncEvents()end
 end
end
local function wakeResourceTickers()
 if not(T.resourceEnergyTicker or T.resourceManaTicker)then return end
 local lanes=E.Resources and E.Resources.TimerLanes
 if lanes and lanes.WakePowerTicker then lanes.WakePowerTicker()end
end
function T.ApplySettings()
 if not M.loggedIn then return false,'Waiting for player login.'end
 M.pendingTimerSettings=InCombatLockdown() or nil
 local s=timerSettings()
 local energy=energyCircleEnabled(s)or energyTickerConfigured(s)
 if energy or T.resourceEnergyTicker then readEnergy(false)end
 if timerConfigured(s)or T.resourceManaTicker then readTickerMana(false)end
 if M.pendingTimerSettings then updateTimers(s);if syncEvents then syncEvents()end;return false,'Timer anchors will update after combat.'end
 if timerEnabled()or energy then
  attachTimers()
  if M.ring and M.ring.number then E.CPA.FontLevelCircle(M.ring.number)end
  M.energyGainAt=nil
  updateTimers(s);T.status='active'
 else updateTimers(s);T.status='disabled'end
 if syncEvents then syncEvents()end
 return true
end
T.GetFiveSecondRemaining=M.GetFiveSecondRemaining
T.Preview=function()T.ApplySettings();M.StartFiveSecond();return M.ring~=nil end
refresh=function()
 if not M.ready or not enabled()then return end
 local s=settings()
 if not M.staticPreview then scanEnchants()end
 updateRow(M.bars.Buffs,s);updateRow(M.bars.Debuffs,s);backdrop(s,true);stockVisibility()
end
M.Refresh=refresh
local function paintAuraCountdowns(h,s,now,combat,swipeChange)
 h.hasVisibleCountdown=false
 local count=h.visibleCount or 0
 if count==0 then return end
 local D=E.Cooldowns
 local policy=D and D.Policy and D.Policy(h.buff and 'playerBuffs'or'playerDebuffs')
 local format=policy and D.Format or formatTime
 local warning=expiryPulseWindow(h.buff,s,policy)
 for index=1,count do
  local b=h.buttons[index]
  if b.auraName and b:IsShown()then
   if swipeChange and policy then applyAuraSwipe(b,policy.alpha,now,M.staticPreview)end
   local remaining=(b.expires or 0)-now
   if paintCountdown(b,s,remaining,combat,format)then h.hasVisibleCountdown=true end
   paintAuraPulse(b,remaining,warning,now)
  end
 end
end
function M.RefreshTimerPresentation(changed,textChanged)
 if not M.ready or not enabled()then return end
 local now,s,combat=GetTime(),settings(),InCombatLockdown()
 for _,h in pairs(M.bars)do
  local scope=h.buff and 'playerBuffs'or'playerDebuffs'
  if changed[scope]or textChanged then paintAuraCountdowns(h,s,now,combat,changed[scope])end
 end
 if textChanged and M.Trackers and M.Trackers.ready then M.Trackers.Render(now)end
end
function M.Unlock(value)
 M.unlocked=not not value
 for _,h in pairs(M.bars)do setShown(h.dragHandle,M.unlocked)end
end
function M.SetDebuffColor(key,r,g,b)
 if not categoryColors[key]then return false end
 local s=settings();s.debuffColors=s.debuffColors or {}
 s.debuffColors[key]={r=clamp(r,0,1,0),g=clamp(g,0,1,0),b=clamp(b,0,1,0)}
 backdrop(s);return true
end
function M.MoveDebuffPriority(key,direction)
 local s=settings();local list=s.debuffPriorityOrder
 for i,value in ipairs(list)do
  if value==key then local dest=math.max(1,math.min(#list,i+(direction<0 and -1 or 1)));list[i],list[dest]=list[dest],list[i];s.debuffPriorityOrder=list;backdrop(s);return true end
 end
 return false
end
function M.ResetPositions()
 if InCombatLockdown()then M.pendingReset=true;if syncEvents then syncEvents()end;return false,'Positions will reset after combat.'end
 local s=settings();s.Buffs=nil;s.Debuffs=nil
 s.buffScale=1;s.debuffScale=1
 if M.bars.Buffs then anchor(M.bars.Buffs,true,s)end
 if M.bars.Debuffs then anchor(M.bars.Debuffs,false,s)end
 return true
end
function M.ApplySettings()
 if not M.loggedIn then return false,'Waiting for player login.'end
 if InCombatLockdown()then M.pendingSettings=true;if syncEvents then syncEvents()end;return false,'Changes will apply after combat.'end
 M.pendingSettings=nil
 if not enabled()then
  M.previewExpires=0;M.staticPreview=nil
  for _,h in pairs(M.bars)do h:Hide()end
  M.status='disabled';restoreStock();T.ApplySettings();return true
 end
 local s=settings()
 if not M.ready then
  local ok,err=pcall(function()
   M.bars.Buffs=createBar('Buffs',true);M.bars.Debuffs=createBar('Debuffs',false)
   layout(M.bars.Buffs,s);layout(M.bars.Debuffs,s)
  end)
  if not ok then
   for _,h in pairs(M.bars)do h:Hide()end
   M.status='initialization failed: '..tostring(err);M.failure=tostring(err);restoreStock();return false,M.failure
  end
  M.ready=true;installNativeHooks()
 else layout(M.bars.Buffs,s);layout(M.bars.Debuffs,s)end
 T.ApplySettings();M.pendingSettings=nil;M.status='active';refresh();restoreStock();stockVisibility();return true
end
function M.Preview(value)
 if value==false then M.StopPreview();return false end
 if not enabled()or InCombatLockdown()then return false end
 if not M.ready then M.ApplySettings()end
 if not M.ready then return false end
 M.staticPreview=E.Setup and E.Setup.layoutOverview or nil
 M.previewExpires=E.Setup and E.Setup.holdPreview and math.huge or GetTime()+5
 refresh();if syncEvents then syncEvents()end;return true
end
function M.StopPreview()
 if not M.previewExpires or M.previewExpires==0 then return end
 M.previewExpires=0;M.staticPreview=nil
 if M.ready then refresh()end
 if syncEvents then syncEvents()end
end
local driver=CreateFrame('Frame');M.driver=driver
local liveEvents={'PLAYER_ENTERING_WORLD','UNIT_AURA','UNIT_FLAGS','PLAYER_EQUIPMENT_CHANGED','UNIT_INVENTORY_CHANGED'}
local manaEvents={'UNIT_SPELLCAST_SUCCEEDED','UNIT_MANA','UNIT_MAXMANA'}
local energyEvents={'UNIT_ENERGY','UNIT_MAXENERGY'}
local powerEvents={'UNIT_DISPLAYPOWER','UPDATE_SHAPESHIFT_FORM'}
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,unit,name,rank,lineID,spellID)
 if event=='PLAYER_LOGIN'then if driver.UnregisterEvent then driver:UnregisterEvent(event)end;M.loggedIn=true;M.ApplySettings();return end
 if not M.loggedIn then return end
 if event=='PLAYER_REGEN_ENABLED'then if M.pendingReset then M.pendingReset=nil;M.ResetPositions()end;M.ApplySettings();return end
 if event=='PLAYER_REGEN_DISABLED'then
  local s=timerSettings()
  if energyCircleEnabled(s)or energyTickerAvailable(s)or T.resourceEnergyTicker then readEnergy(false)end
  updateTimers(s);syncEvents();wakeResourceTickers();return
 end
 if event=='UNIT_ENERGY'or event=='UNIT_MAXENERGY'then
  if unit=='player'and(energyCircleEnabled()or energyTickerAvailable()or T.resourceEnergyTicker)then
   readEnergy(event=='UNIT_ENERGY');updateTimers(timerSettings());syncEvents();wakeResourceTickers()
  end
  return
 end
 if event=='PLAYER_EQUIPMENT_CHANGED'or(event=='UNIT_INVENTORY_CHANGED'and unit=='player')then if enabled()and not M.staticPreview then refresh()end;return end
 if event=='UPDATE_SHAPESHIFT_FORM'or(event=='UNIT_DISPLAYPOWER'and unit=='player')then
  if timerConfigured()or energyTickerConfigured()or T.resourceEnergyTicker or T.resourceManaTicker then
   if energyTickerConfigured()or T.resourceEnergyTicker then readEnergy(false)end
   if timerConfigured()or T.resourceManaTicker then readTickerMana(false)end
   updateTimers(timerSettings());syncEvents()
   wakeResourceTickers()
   if E.Interface and E.Interface.RefreshXPLevelCircle then E.Interface.RefreshXPLevelCircle()end
  end
  return
 end
 if event=='UNIT_MANA'or event=='UNIT_MAXMANA'then
  if unit=='player'then
   readTickerMana(event=='UNIT_MANA')
   if timerConfigured()then updateTimers(timerSettings())end
   if T.resourceManaTicker then wakeResourceTickers()end
   if event=='UNIT_MAXMANA'then syncEvents()end
  end
  return
 end
 if event=='UNIT_SPELLCAST_SUCCEEDED'then
  if unit=='player'and(timerEnabled()or manaTickerAvailable())and costsMana(name,rank,spellID)then
   M.StartFiveSecond();if T.resourceManaTicker then wakeResourceTickers()end
  end
 elseif event=='UNIT_AURA'or event=='UNIT_FLAGS'then
  if unit=='player'then
   if enabled()and not M.staticPreview then refresh()end
   if event=='UNIT_FLAGS'then
    if energyTickerConfigured()or T.resourceEnergyTicker then readEnergy(false)end
    if T.resourceManaTicker then readTickerMana(false)end
    wakeResourceTickers()
   end
   if timerEnabled()or energyCircleEnabled()or energyTickerAvailable()then
    updateTimers(timerSettings())
    if event=='UNIT_FLAGS'and energyTickerConfigured()then syncEvents()end
   end
  end
 elseif event=='PLAYER_ENTERING_WORLD'then T.ApplySettings();if enabled()then refresh()end end
end)
local elapsed,enchantElapsed=0,0
local function tick(_,delta)
 if not M.loggedIn then return end
 elapsed=elapsed+delta;enchantElapsed=enchantElapsed+delta;if elapsed<.05 then return end;elapsed=0
 local now=GetTime()
 if M.previewExpires and M.previewExpires>0 and now>=M.previewExpires then M.previewExpires=0;refresh()end
 if M.ready and enabled()and not M.staticPreview then
  local s=settings()
  -- Expirations/charges do not reliably emit UNIT_AURA on the original client.
  if enchantElapsed>=.25 then
   enchantElapsed=0
   if scanEnchants()then
    updateRow(M.bars.Buffs,s)
    if not s.Debuffs then anchor(M.bars.Debuffs,false,s)end
    stockVisibility()
   end
  end
  local combat=InCombatLockdown()
  for _,h in pairs(M.bars)do paintAuraCountdowns(h,s,now,combat)end
  backdrop(s,nil,now)
 end
 local energyWasPulsing=M.energyGainAt
 local energyWasVisible=M.ring and M.ring.mode=='energyTick'
 local manaWasLocked=M.ring and M.ring.mode=='lockout'
 updateTimers(timerSettings())
 if energyWasPulsing and not M.energyGainAt or energyWasVisible and M.ring.mode~='energyTick'
  or manaWasLocked and M.ring.mode~='lockout'then syncEvents()end
end
local listening,regenListening,combatListening,energyListening,manaListening,powerListening,updating
syncEvents=function()
 if not M.loggedIn then return end
 local s=E.Settings('playerframe')
 local ticker=energyTickerAvailable(s)
 local energy=not not(energyCircleEnabled(s)or energyTickerConfigured(s)or T.resourceEnergyTicker)
 local mana=not not(timerConfigured(s)and manaMaximum()>0)
 local manaEventsOn=mana or T.resourceManaTicker or false
 local power=not not(manaEventsOn or energyTickerConfigured()or T.resourceEnergyTicker)
 local auras=enabled()
 local ticking=ticker and (M.energyTickAt or M.energyFullAt and GetTime()-M.energyFullAt<TICK_FADE)
 local animateMana=mana and E.CPA.ManaCycleAvailable()
  and (s.priestFiveSecondAlways~=false and powerTicksVisible(s)or M.GetFiveSecondRemaining()>0)
 local animate=not not(auras and not M.staticPreview or animateMana
  or ticking or energy and M.energyGainAt and InCombatLockdown())
 local active=manaEventsOn or energy or auras
 if active~=listening then
  local method=active and driver.RegisterEvent or driver.UnregisterEvent
  if method then for _,event in ipairs(liveEvents)do method(driver,event)end end
  listening=active
 end
 if manaEventsOn~=manaListening then
  local method=manaEventsOn and driver.RegisterEvent or driver.UnregisterEvent
  if method then for _,event in ipairs(manaEvents)do method(driver,event)end end
  manaListening=manaEventsOn
 end
 if energy~=energyListening then
  local method=energy and driver.RegisterEvent or driver.UnregisterEvent
  if method then for _,event in ipairs(energyEvents)do method(driver,event)end end
  energyListening=energy
 end
 local combatEventsOn=energy or mana
 if combatEventsOn~=combatListening then
  if combatEventsOn then driver:RegisterEvent('PLAYER_REGEN_DISABLED')
  elseif driver.UnregisterEvent then driver:UnregisterEvent('PLAYER_REGEN_DISABLED')end
  combatListening=combatEventsOn
 end
 if power~=powerListening then
  local method=power and driver.RegisterEvent or driver.UnregisterEvent
  if method then for _,event in ipairs(powerEvents)do method(driver,event)end end
  powerListening=power
 end
 if updating~=animate then
  elapsed,enchantElapsed=0,0;driver:SetScript('OnUpdate',animate and tick or nil);updating=animate
 end
 local regen=active or not not(M.pendingSettings or M.pendingReset or M.pendingTimerSettings)
 if regen~=regenListening then
  if regen then driver:RegisterEvent('PLAYER_REGEN_ENABLED')
  elseif driver.UnregisterEvent then driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  regenListening=regen
 end
end

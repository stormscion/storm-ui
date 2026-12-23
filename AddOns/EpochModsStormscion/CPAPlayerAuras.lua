-- CPA player aura rows and merged PlayerTimers, adapted to original 3.3.5.
-- No modern aura containers, global API replacements, or player-frame reskin.
local E=assert(EpochModsStormscion,'Epoch Mods framework must load first')
local M={bars={},status='waiting for login',ready=false}
E.PlayerAuras=M
local T={status='waiting for login'};E.PlayerTimers=T
E.CPA=E.CPA or {};E.CPA.schemas=E.CPA.schemas or {}
E.CPA.modules=E.CPA.modules or {};E.CPA.modules.auras=M
local FONT=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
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

;(function()
-- Shared directional grid for tracker icons and opt-in native aura row layouts.
do
local E=EpochModsStormscion;local M=E.PlayerAuras
local function clamp(v,a,b,d)return math.max(a,math.min(b,tonumber(v)or d))end
local origins={{'TOPLEFT','BOTTOMLEFT'},{'TOPRIGHT','BOTTOMRIGHT'},
 {'BOTTOMLEFT','BOTTOMRIGHT'},{'TOPLEFT','TOPRIGHT'}}
function M.GridOrigin(growth,wrap)
 return origins[math.floor(clamp(growth,1,4,1))][math.floor(clamp(wrap,1,2,1))]
end
local function direction(h,s,legacy)
 local prefix=h.buff and'buff'or'debuff'
 local growth=math.floor(clamp(s[prefix..'Growth'],1,4,h.buff and 1 or 2))
 local wrap=math.floor(clamp(s[prefix..'Wrap'],1,2,legacy and h.buff and 2 or 1))
 return prefix,growth,wrap
end
function M.RowOrigin(h,s,legacy)
 local _,growth,wrap=direction(h,s,legacy)
 return M.GridOrigin(growth,wrap)
end
local function dimensions(count,size,per,gap,rowGap,horizontal)
 local main=math.min(math.max(count,1),per);local rows=math.max(1,math.ceil(count/per))
 local mainSize=main*size+(main-1)*gap;local crossSize=rows*size+(rows-1)*rowGap
 return horizontal and mainSize or crossSize,horizontal and crossSize or mainSize,main,rows
end
function M.LayoutGrid(h,count,s)
 local size=clamp(s.size,12,64,24);local per=math.floor(clamp(s.perLine,1,20,5));local gap=clamp(s.gap,0,20,2)
 local rowGap=clamp(s.rowGap,0,24,gap);local growth=clamp(s.growth,1,4,1);local wrap=clamp(s.wrap,1,2,1);local align=clamp(s.align,1,3,1)
 count=math.max(0,count)
 local horizontal=growth<=2
 local width,height,main,rows=dimensions(count,size,per,gap,rowGap,horizontal)
 if h.gridCount==count and h.gridSize==size and h.gridPer==per and h.gridGap==gap and h.gridRowGap==rowGap and h.gridGrowth==growth and h.gridWrap==wrap and h.gridAlign==align then return width,height end
 h.gridCount,h.gridSize,h.gridPer,h.gridGap,h.gridRowGap,h.gridGrowth,h.gridWrap,h.gridAlign=count,size,per,gap,rowGap,growth,wrap,align
 h:SetSize(width,height)
 for i=1,count do
  local row=math.floor((i-1)/per);local column=(i-1)%per;local n=math.min(per,count-row*per)
  local offset=(main-n)*(align==2 and .5 or align==3 and 1 or 0)
  local position=column+offset
  if growth==2 or growth==4 then position=main-1-position end
  local x,y
  if horizontal then x=position*(size+gap);y=(wrap==2 and row or rows-1-row)*(size+rowGap)
  else y=position*(size+gap);x=(wrap==1 and row or rows-1-row)*(size+rowGap)end
  local b=h.buttons[i];b:ClearAllPoints();b:SetPoint('BOTTOMLEFT',h,'BOTTOMLEFT',x,y);b:SetSize(size,size)
 end
 return width,height
end
local function rowGrid(h,s)
 local prefix,growth,wrap=direction(h,s)
 local align=s[prefix..'Align']or 1
 local customGap=tonumber(s[prefix..'Gap'])
 local gap=customGap or 2
 local rowGap=h.timerGap or 5
 local below=M.CountdownBelow(s)
 if growth>2 then gap=math.max(gap,below and rowGap or 0);rowGap=customGap or 5
 elseif customGap then rowGap=math.max(customGap,below and rowGap or 0)end
 return growth,wrap,align,gap,rowGap
end
function M.LegacyRowSize(h,s)
 local prefix,growth,wrap=direction(h,s,true)
 if growth==1 and wrap==(h.buff and 2 or 1)and (s[prefix..'Align']or 1)==1 and s[prefix..'Gap']==nil then
  return h.columns*(h.iconSize+2),math.ceil(h.limit/h.columns)*(h.iconSize+15)
 end
 return h:GetWidth(),h:GetHeight()
end
function M.RowFootprint(h,s)
 if not(h.limit and h.iconSize and h.columns)then return end
 local growth,_,_,gap,rowGap=rowGrid(h,s)
 return dimensions(h.limit,h.iconSize,h.columns,clamp(gap,0,20,2),clamp(rowGap,0,24,5),growth<=2)
end
function M.LayoutExistingGrid(h,s)
 local growth,wrap,align,gap,rowGap=rowGrid(h,s)
 local count=math.min(h.limit,h.visibleCount or 0)
 local width,height=M.LayoutGrid(h,count,{size=h.iconSize,perLine=h.columns,gap=gap,rowGap=rowGap,growth=growth,wrap=wrap,align=align})
 h.maxIconRowWidth=width;h.iconHeight=height
end
local schema=E.CPA.schemas.auras
for _,prefix in ipairs({'buff','debuff'})do
 local prefix=prefix
 local title=prefix=='buff'and'Buffs'or'Debuffs';local section
 for _,s in ipairs(schema.sections)do if s.title==title then section=s end end
 if section then
  local nextField=prefix=='buff'and 3 or 2
  local function add(key,label,kind,options,default,visible)
   local f={key=prefix..key,label=label,type=kind or'select',options=options,default=default,visible=visible}
   table.insert(section.fields,nextField,f);nextField=nextField+1
   return f
  end
  local function vertical()return(E.Settings('auras')[prefix..'Growth']or 1)>2 end
  add('Growth','Grow first','select',{'Right','Left','Up','Down'},prefix=='buff'and 1 or 2).tooltip=
   'Sets the direction from the first icon. For a top-left start, choose Right and set new rows to Down.'
  add('Wrap','New rows go','select',{'Down','Up'},1,function()return not vertical()end)
  add('Wrap','New columns go','select',{'Right','Left'},1,vertical)
  add('Align','Partial line alignment','select',{'Start','Center','End'},1)
 end
end
end

end)()

;(function()
-- Proc spell IDs from AzerothCore item templates and the installed Epoch client DBCs.
EpochModsStormscion.EquipmentProcSpells={
 items={
  [647]={17152},
  [754]={13519},
  [809]={17504},
  [810]={13439},
  [811]={18104},
  [869]={13752},
  [870]={18796},
  [871]={18797},
  [880]={8552},
  [899]={18077},
  [934]={13524},
  [937]={18138},
  [942]={18798},
  [997]={89},
  [1131]={16783},
  [1168]={18817,18818},
  [1204]={17154},
  [1263]={17148},
  [1265]={18208},
  [1318]={13480},
  [1387]={16409},
  [1481]={13440},
  [1482]={13440},
  [1490]={10342},
  [1726]={16401},
  [1727]={13528},
  [1728]={18086},
  [1979]={18828},
  [1982]={18211},
  [1986]={18090},
  [2000]={18091},
  [2099]={29639},
  [2163]={18138},
  [2164]={18107},
  [2205]={18217},
  [2243]={18803},
  [2256]={13440},
  [2263]={14119},
  [2291]={17153},
  [2299]={18199},
  [2824]={29502},
  [2825]={29638},
  [2912]={16409},
  [2915]={16415},
  [2942]={13491},
  [3194]={18205},
  [3336]={18078},
  [3822]={16409},
  [3854]={13439},
  [4090]={13496},
  [4446]={13518},
  [4449]={16400},
  [5182]={18092},
  [5426]={18197},
  [5616]={16406},
  [5752]={16400},
  [5756]={18398},
  [5815]={20869},
  [6220]={13442},
  [6331]={13490},
  [6469]={29653},
  [6472]={18197},
  [6622]={8191},
  [6660]={8348},
  [6738]={16403},
  [6831]={13440},
  [6904]={8313},
  [6909]={13526},
  [7284]={9057},
  [7375]={9159},
  [7717]={9632},
  [7730]={18204},
  [7747]={16784},
  [7753]={18200},
  [7939]={9777},
  [7954]={13534},
  [7959]={9796},
  [7960]={9800},
  [7961]={9806},
  [8006]={13482},
  [8190]={16405},
  [8223]={10351},
  [8224]={16403},
  [8225]={13530},
  [8345]={17769,17770},
  [9372]={11658},
  [9380]={11657},
  [9386]={13438},
  [9412]={29644},
  [9418]={12731},
  [9419]={18083},
  [9423]={13533},
  [9425]={10373},
  [9446]={13482},
  [9453]={11790},
  [9458]={16782},
  [9465]={11791},
  [9467]={3742},
  [9475]={18206},
  [9477]={56},
  [9478]={16405},
  [9485]={11791},
  [9486]={13527},
  [9511]={13486},
  [9608]={11879},
  [9639]={13532},
  [9651]={18081},
  [10567]={29646},
  [10623]={13439},
  [10625]={12685},
  [10626]={12686},
  [10627]={56},
  [10628]={16411},
  [10761]={13439},
  [10772]={18075},
  [10797]={16413},
  [10803]={18088},
  [10804]={18084},
  [10847]={13049},
  [11086]={11657},
  [11121]={16408},
  [11302]={10368},
  [11603]={16405},
  [11607]={15280},
  [11608]={15283},
  [11635]={13526},
  [11684]={15494},
  [11744]={16433},
  [11803]={18086},
  [11809]={16559,16560},
  [11810]={15595},
  [11815]={15601},
  [11817]={15602},
  [11861]={16783},
  [11902]={18089},
  [11920]={16414},
  [12243]={15662},
  [12250]={13440},
  [12463]={14118},
  [12469]={10370},
  [12528]={56},
  [12531]={16454},
  [12582]={16528},
  [12583]={16549},
  [12588]={16550},
  [12590]={16551},
  [12592]={16602},
  [12621]={16603},
  [12628]={16608},
  [12631]={7714},
  [12632]={16614},
  [12641]={16621},
  [12769]={16871},
  [12777]={16898},
  [12781]={16908},
  [12790]={16916},
  [12791]={13318},
  [12792]={18082},
  [12794]={16921},
  [12795]={13318},
  [12796]={56},
  [12797]={16927},
  [12798]={16928},
  [12802]={16939},
  [12969]={17196},
  [12974]={14106},
  [12992]={16413},
  [13016]={13318},
  [13032]={17510},
  [13035]={17511},
  [13040]={29640},
  [13051]={18214},
  [13053]={18211},
  [13054]={14126},
  [13057]={18202},
  [13060]={16405},
  [13146]={29647},
  [13148]={19260},
  [13183]={18203},
  [13198]={17308},
  [13204]={17315},
  [13218]={17331},
  [13243]={17351},
  [13246]={17352},
  [13262]={18112},
  [13285]={17407},
  [13286]={17315},
  [13348]={17483},
  [13361]={17484},
  [13375]={17496},
  [13393]={17500},
  [13399]={18202},
  [13401]={17505},
  [13408]={17506},
  [13953]={18278},
  [13983]={18289},
  [13984]={18276},
  [14024]={19755},
  [14145]={18381},
  [14487]={18276},
  [14531]={18633},
  [14541]={18652},
  [14555]={18833},
  [14557]={18946},
  [14576]={18656},
  [15418]={19874},
  [15814]={16406},
  [15853]={20586},
  [16004]={29641},
  [17002]={17511},
  [17054]={20883},
  [17068]={18138},
  [17071]={21151},
  [17073]={21152},
  [17074]={21170},
  [17075]={21140},
  [17076]={21153},
  [17104]={21186},
  [17111]={7712},
  [17112]={21165},
  [17182]={21162},
  [17193]={21159},
  [17223]={21179},
  [17704]={16407},
  [17705]={21919},
  [17730]={21949},
  [17733]={21951},
  [17738]={21952},
  [17752]={18205},
  [17753]={29655},
  [17766]={21961},
  [17774]={21970},
  [17780]={27860},
  [17802]={21992,27648},
  [17943]={21951},
  [18168]={22600,22619,22848},
  [18202]={22639},
  [18203]={22640},
  [18348]={22850},
  [18410]={22863},
  [18671]={13442},
  [18816]={23267},
  [18825]={16782},
  [18826]={16782},
  [18881]={21162},
  [19019]={21992,27648},
  [19099]={18398},
  [19100]={23592},
  [19158]={21162},
  [19166]={23604},
  [19169]={23605},
  [19170]={18211},
  [19287]={23682},
  [19288]={23684},
  [19289]={23687},
  [19323]={23454},
  [19324]={24388},
  [19334]={23719},
  [19353]={21140},
  [19852]={24585},
  [19874]={24241},
  [19901]={24251},
  [19908]={24254},
  [19910]={18205},
  [19918]={24257},
  [19968]={7712},
  [20035]={24405},
  [20578]={24993},
  [21128]={25768},
  [21134]={26108},
  [21190]={25907},
  [21679]={26415},
  [21780]={26606},
  [21856]={26693},
  [22194]={18350},
  [22198]={27559},
  [22321]={27655},
  [22691]={28414,29155},
  [23051]={871},
  [23221]={29151},
  [23238]={29164},
  [23541]={16916},
  [24122]={31036},
  [24123]={31037},
  [24386]={34263},
  [25828]={32643},
  [25940]={34324},
  [27484]={34260},
  [27683]={33370},
  [27896]={33394},
  [27901]={33489},
  [27920]={33504,39599},
  [27921]={33504,39599},
  [27922]={33513},
  [27924]={33513},
  [27926]={33523},
  [27927]={33523},
  [27949]={34263},
  [27983]={34263},
  [28034]={33649},
  [28108]={33743},
  [28109]={33758},
  [28164]={16409},
  [28190]={33370},
  [28311]={34107},
  [28356]={34135},
  [28357]={34132},
  [28367]={34199},
  [28370]={38346},
  [28418]={34321},
  [28429]={34513},
  [28430]={34513},
  [28437]={21165},
  [28438]={21165},
  [28439]={21165},
  [28441]={34510},
  [28442]={34510},
  [28573]={34580},
  [28578]={34585},
  [28579]={34587},
  [28602]={34597},
  [28774]={34696},
  [28785]={18350},
  [28789]={34747},
  [28823]={18350},
  [28830]={34775},
  [29108]={38162},
  [29109]={38162},
  [29182]={35353},
  [29297]={35078},
  [29301]={35081},
  [29305]={35084},
  [29309]={35087},
  [29348]={35131},
  [29962]={36041},
  [29996]={36070},
  [30090]={36111},
  [30311]={36479},
  [30312]={36478},
  [30316]={36479},
  [30317]={36483},
  [30318]={36482},
  [30418]={16939},
  [30446]={58157},
  [30447]={37198},
  [30448]={37508},
  [30449]={18350},
  [30450]={37174},
  [30619]={38324},
  [30621]={38328,38329},
  [30626]={38348},
  [30627]={42084},
  [30663]={37243},
  [30664]={18350},
  [31193]={24585},
  [31318]={38282},
  [31322]={38284},
  [31323]={38293},
  [31328]={18350},
  [31331]={38307},
  [31332]={38308},
  [31336]={38317},
  [31856]={39439,39441},
  [31857]={39443},
  [31858]={39445},
  [32257]={41038},
  [32262]={40291,40293},
  [32336]={18350},
  [32368]={41043},
  [32375]={40408},
  [32471]={40393},
  [32485]={40459},
  [32487]={40487},
  [32488]={40483},
  [32492]={40461},
  [32493]={40480},
  [32496]={37656},
  [32500]={40972},
  [32505]={40477},
  [32770]={41261},
  [32771]={41263},
  [33077]={42369},
  [33078]={42371},
  [33350]={16916},
  [33502]={43742},
  [33503]={43747},
  [33506]={43751},
  [33507]={43749},
  [33509]={43738},
  [33510]={43740},
  [33842]={43727},
  [33843]={43729},
  [33936]={43839},
  [33937]={43848},
  [33938]={43849},
  [33939]={43839},
  [33940]={43848},
  [33941]={43849},
  [33942]={43839},
  [33943]={43848},
  [33944]={43849},
  [33945]={43839},
  [33946]={43848},
  [33947]={43849},
  [33948]={43839},
  [33949]={43848},
  [33950]={43849},
  [33951]={43839},
  [33952]={43848},
  [33953]={43849},
  [34227]={27868},
  [34427]={45040,45041},
  [34470]={45055},
  [34471]={45062},
  [34472]={45053},
  [34473]={45058},
  [35019]={46089},
  [35020]={46089},
  [35039]={46089},
  [35040]={46093},
  [35041]={46089},
  [35104]={46089},
  [35105]={46089},
  [35106]={46099},
  [37064]={60307},
  [37111]={18350},
  [37220]={60218},
  [37264]={60483},
  [37390]={60302},
  [37559]={54739},
  [37573]={48834},
  [37574]={48836},
  [37575]={48838},
  [37657]={60520},
  [37660]={60479},
  [37835]={49623},
  [38071]={54839},
  [38072]={18350},
  [38212]={54696,54697},
  [38295]={52021},
  [38358]={51353},
  [38359]={51348},
  [38360]={57909},
  [38572]={51351,51360},
  [38579]={51415},
  [38674]={52419},
  [38675]={52424},
  [39229]={60492},
  [39371]={52781},
  [39889]={55748},
  [40255]={60494},
  [40256]={60437},
  [40258]={60530},
  [40322]={60766},
  [40371]={60443},
  [40373]={60488},
  [40382]={60538},
  [40430]={60525},
  [40431]={60314},
  [40432]={60486},
  [40682]={60064},
  [40684]={60065},
  [40685]={60062},
  [40706]={60819},
  [40707]={60795},
  [40708]={60771},
  [40714]={62146},
  [40715]={60828},
  [40767]={55018},
  [40799]={62458},
  [40803]={62458},
  [40806]={62458},
  [40809]={62458},
  [40811]={62458},
  [40865]={55019},
  [41746]={55736},
  [41750]={55756},
  [41753]={55756},
  [42574]={60544},
  [42575]={60565},
  [42582]={60566},
  [42583]={60567},
  [42584]={60568},
  [42585]={60569},
  [42587]={60547},
  [42588]={60549},
  [42589]={60551},
  [42591]={60553},
  [42593]={60544},
  [42594]={60565},
  [42601]={60566},
  [42602]={60567},
  [42603]={60568},
  [42604]={60569},
  [42606]={60547},
  [42607]={60549},
  [42608]={60551},
  [42609]={60553},
  [42611]={60544},
  [42618]={60544},
  [42619]={60547},
  [42620]={60549},
  [42621]={60551},
  [42622]={60553},
  [42655]={62458},
  [42851]={60547},
  [42852]={60549},
  [42853]={60551},
  [42854]={60553},
  [42989]={60196},
  [42990]={60203},
  [43573]={58904},
  [43600]={55756},
  [43601]={55756},
  [43613]={59043},
  [43829]={61671},
  [43838]={61619},
  [44073]={59821},
  [44074]={59789},
  [44096]={59830},
  [44308]={60318},
  [44505]={60871},
  [44912]={60064},
  [44914]={60065},
  [45131]={63250},
  [45144]={64963},
  [45145]={65182},
  [45219]={63250},
  [45286]={65014},
  [45308]={65006},
  [45490]={64741},
  [45507]={64765},
  [45509]={64951},
  [45518]={64713},
  [45522]={64790},
  [45535]={64739},
  [45609]={64772},
  [45866]={65004},
  [45929]={65003},
  [45931]={65019},
  [46017]={64411},
  [46038]={65024},
  [47041]={67696},
  [47059]={67750},
  [47182]={18350},
  [47188]={18350},
  [47213]={67669},
  [47214]={67671},
  [47215]={67666},
  [47216]={67631},
  [47271]={67696},
  [47316]={18350},
  [47432]={67750},
  [47477]={18350},
  [47661]={67371},
  [47662]={67364},
  [47664]={67378},
  [47665]={67388},
  [47666]={67385},
  [47667]={67391},
  [47670]={67360},
  [47671]={67358},
  [47672]={67380},
  [47673]={67383},
  [49074]={60065},
  [49076]={60064},
  [49078]={60062},
  [49296]={69209},
  [49297]={69211},
  [49301]={21179},
  [49302]={21170},
  [49303]={69207},
  [49437]={69180},
  [49465]={69181},
  [49495]={69208},
  [49496]={21170},
  [49497]={21179},
  [49500]={69212},
  [49501]={69210},
  [49888]={71169},
  [49992]={71843},
  [50028]={71864},
  [50034]={71834},
  [50035]={71875},
  [50179]={71870},
  [50198]={71403},
  [50260]={71566},
  [50340]={71570},
  [50341]={71575},
  [50342]={71401},
  [50343]={71541},
  [50344]={71577},
  [50345]={71572},
  [50348]={71643,71644},
  [50349]={71639},
  [50352]={71633},
  [50353]={71600,71601},
  [50355]={71396},
  [50358]={71584},
  [50359]={71610},
  [50360]={71605},
  [50365]={71636},
  [50366]={71641},
  [50397]={72416},
  [50398]={72416},
  [50399]={72418},
  [50400]={72418},
  [50401]={72412},
  [50402]={72412},
  [50403]={72414},
  [50404]={72414},
  [50415]={71838},
  [50442]={18112},
  [50454]={71184},
  [50455]={71187},
  [50456]={71175},
  [50457]={71177},
  [50458]={71199},
  [50459]={71227},
  [50460]={71192},
  [50461]={71197},
  [50462]={71229},
  [50463]={71216},
  [50464]={71220},
  [50638]={71834},
  [50648]={71844},
  [50685]={71866},
  [50692]={71877},
  [50708]={71872},
  [50709]={71839},
  [51414]={62458},
  [51417]={60555},
  [51429]={60555},
  [51437]={60570},
  [51478]={60555},
  [51507]={60555},
  [51513]={60570},
  [52571]={72412},
  [52572]={72412},
  [54569]={75458},
  [54571]={75477},
  [54572]={75466},
  [54588]={75473},
  [54590]={75456},
  [54591]={75480},
 },
 enchants={
  [1]={84631},
  [2]={8034},
  [6]={84631},
  [7]={84570},
  [8]={84571},
  [12]={8037},
  [22]={3409},
  [23]={8692},
  [25]={705},
  [26]={205},
  [29]={84631},
  [35]={5760},
  [36]={6297},
  [42]={6647},
  [43]={9784},
  [44]={7423},
  [63]={7447},
  [124]={8253},
  [203]={16783},
  [205]={16784},
  [253]={7848},
  [285]={8248},
  [286]={7712},
  [287]={7714},
  [288]={7715},
  [289]={7716},
  [290]={7717},
  [291]={7718},
  [292]={7719},
  [323]={8680},
  [324]={8685},
  [325]={8689},
  [463]={9782},
  [503]={84631},
  [524]={10458},
  [543]={10523},
  [563]={10608},
  [564]={10610},
  [603]={11201},
  [623]={11335},
  [624]={11336},
  [625]={11337},
  [626]={84572},
  [627]={84573},
  [643]={11398},
  [683]={84631},
  [703]={13218},
  [704]={13222},
  [705]={13223},
  [706]={13224},
  [803]={13897},
  [912]={13907},
  [1003]={14795},
  [1023]={6347},
  [1663]={84631},
  [1664]={84631},
  [1667]={16352},
  [1668]={16353},
  [1683]={16389},
  [1704]={16624},
  [1723]={16870},
  [1743]={19109},
  [1783]={8516},
  [1803]={17809},
  [1823]={17933},
  [1824]={17934},
  [1825]={17935},
  [1863]={19267},
  [1864]={19268},
  [1865]={19269},
  [1866]={19270},
  [1894]={20005},
  [1898]={20004},
  [1899]={84391},
  [1900]={20007},
  [2630]={84574},
  [2631]={25440},
  [2635]={25501},
  [2637]={25555},
  [2640]={26688},
  [2641]={26890},
  [2642]={26968},
  [2643]={27187},
  [2644]={27189},
  [2673]={28093},
  [2674]={27996},
  [2675]={28005},
  [2714]={29455},
  [2718]={42134},
  [2791]={42137},
  [2828]={18803},
  [2833]={32845},
  [2834]={23454},
  [2835]={32848},
  [3025]={84631},
  [3027]={84631},
  [3031]={84631},
  [3032]={84631},
  [3033]={84631},
  [3034]={84631},
  [3035]={84631},
  [3036]={84631},
  [3037]={84631},
  [3038]={84631},
  [3039]={84631},
  [3040]={84631},
  [3041]={84631},
  [3102]={38616},
  [3155]={39959},
  [3225]={42976},
  [3239]={44525},
  [3241]={44578},
  [3251]={44622},
  [3273]={46579,46629},
  [3345]={51945},
  [3346]={51990},
  [3347]={51997},
  [3348]={51998},
  [3349]={51999},
  [3350]={52000},
  [3366]={56903},
  [3368]={53365},
  [3369]={53386},
  [3370]={50401,51714},
  [3613]={55157},
  [3627]={55382},
  [3630]={32845},
  [3640]={55341},
  [3643]={55379},
  [3722]={55637},
  [3728]={55767},
  [3730]={55775},
  [3748]={56355},
  [3768]={57964},
  [3769]={57965},
  [3770]={57969},
  [3771]={57970},
  [3772]={57974},
  [3773]={57975},
  [3774]={57981},
  [3782]={58797},
  [3783]={58798},
  [3784]={58799},
  [3789]={59620},
  [3790]={59626},
  [3869]={64440},
  [3870]={64568},
  [4212]={85180},
  [4213]={85182},
  [4216]={85187,85188},
  [4249]={86378},
  [4270]={86792},
  [4271]={86795},
  [4272]={86797},
  [4273]={86799},
 },
}

end)()

;(function()
-- Missing buffs, active effects, conditions and spell cooldowns tracked from client events.
do
local E=EpochModsStormscion;local M=E.PlayerAuras
local T={groups={},models={},order={},known={},learnedSpells={},auraPool={},byName={},byID={},ready=false};M.Trackers=T
local WHITE=[[Interface\Buttons\WHITE8X8]]
local missingRim={edgeFile=WHITE,edgeSize=1}
local WHITE_COLOR={1,1,1}
local groupKeys={'missing','procs','priorityDebuffs','triggers','cooldowns'}
local auraGroups={'missing','procs'}
local running={}
local function hasActions(item)
 local cfg=T.cfg
 return (cfg.sounds and ((tonumber(item.startSound)or 0)>0 or (tonumber(item.endSound)or 0)>0))
  or (cfg.emotes and ((item.startEmote and item.startEmote~='') or (item.endEmote and item.endEmote~='')))
end
local sampleSpells={168,6673,774,5277}
local weaponReminders={
 {slot=16,setting='mainHandEnchant',name='Missing main-hand enchant'},
 {slot=17,setting='offHandEnchant',name='Missing off-hand enchant'},
}
local weaponTypes={INVTYPE_WEAPON=true,INVTYPE_WEAPONMAINHAND=true,INVTYPE_WEAPONOFFHAND=true,INVTYPE_2HWEAPON=true}
local function copy(v)if type(v)~='table'then return v end;local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r end
T.Copy=copy
local defaults={effect=2,sounds=true,emotes=true,separateCooldowns=false,hideOtherForms=false,cooldownThresholdEnabled=true,cooldownThreshold=10,
 missing={enabled=true,visibility=2,size=24,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=1,opacity=53,showDuration=false,x=-225,y=155,
  mainHandEnchant=false,offHandEnchant=false,partyCoverage=true,items={}},
 procs={enabled=true,visibility=1,size=33,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,showDuration=false,showCooldowns=false,
  autoExtraAttacks=false,autoEquipmentProcs=false,x=0,y=-170,
  items={}},
 priorityDebuffs={enabled=false,visibility=1,size=28,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,x=0,y=-92,items={}},
 triggers={enabled=false,visibility=1,size=30,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,x=0,y=-128,items={}},
 cooldowns={enabled=true,visibility=1,size=33,scale=1,perLine=5,limit=5,gap=2,growth=1,wrap=1,align=2,opacity=100,showDuration=true,x=0,y=-218,items={}}}
T.defaults=defaults
function T.CooldownPlacement(cfg)
 local mode=tonumber(cfg.cooldownPlacement)
 if mode==1 or mode==2 or mode==3 then return mode end
 if cfg.separateCooldowns then return cfg.cooldowns.enabled and 3 or 1 end
 return cfg.procs.showCooldowns and 2 or 1
end
function T.GroupEnabled(cfg,key)
 if key=='cooldowns'then return T.CooldownPlacement(cfg)==3 end
 return cfg[key].enabled
end
local function trackerHidden(group)
 return group.hidden==true or (tonumber(group.opacity)or 100)<=0
end
function T.GroupLabel(key)
 if key=='missing'then return 'Missing buff tracker' end
 if key=='cooldowns'then return 'Cooldown tracker' end
 if key=='priorityDebuffs'then return 'Priority Debuffs' end
 if key=='triggers'then return 'Triggers' end
 return 'Buff and proc tracker'
end
local families={[1243]={21562},[14752]={27681},[976]={27683},[1126]={21849},[1459]={23028},[20554]={26297,26296},
 [2825]={32182},[32182]={2825}}
local feralFaerieFire=16857
local rules=E.SpellRules
local coverageFamilies={{1126,21849},{467},{1243,21562},{14752,27681},{976,27683},{1459,23028},
 {19740,25782},{19742,25894},{20217,25898},{20911,25899}}
local coverageNames,coverageByID,coverageSets,empty={},{},{},{}
local groupMembers={}
local groupPrefix,groupSize
local function partyNames(spell,id)
 local family,key
 if rules then family,key=rules.PreparationFamily(id)end
 if not family then return coverageNames[spell]end
 local data=coverageSets[key]
 if not data then
  data={names={},ids={}};coverageSets[key]=data
  local function add(spellID)
   local name=GetSpellInfo(spellID)
   if name then data.names[name]=true;coverageNames[name]=data.names end
   data.ids[spellID]=true;coverageByID[spellID]=true
  end
  for _,rank in ipairs(family.ids)do add(rank)end
  for _,rank in ipairs(family.auraIds or {})do add(rank)end
 end
 return data.names,data.ids
end
-- Mutually exclusive choices in preset missing-buff groups satisfy the same reminder.
-- Keep this separate from spell-rank aliases and apply it only to preset entries.
local substitutes={
 [6673]={469},[19740]={19742,20217,20911,25782,25894,25898,25899},
 [21084]={20164,20165,20166,20375,31801,53736},[13165]={13163,5118,13159,13161,20043,34074,61846},
 [324]={52127,974},[168]={7302,6117,30482},[687]={706,28176},
}
local effects=E.AlertEffects
T.SoundOptions,T.SoundPaths,T.PlaySound=effects.SoundOptions,effects.SoundPaths,effects.PlaySound
local function class()return select(2,UnitClass('player'))end
function T.TriggerThreshold(item)
 return math.floor(math.max(1,math.min(100,tonumber(item.threshold)or 20)))
end
function T.PriorityPresets()
 local result={}
 for index,choice in ipairs(rules and rules.Specializations(class())or{})do
  local name=GetTalentTabInfo and GetTalentTabInfo(index)
  result[index]={name or choice[1],unpack(choice[2])}
 end
 return result
end
local function merge(t,s)for k,v in pairs(s)do if t[k]==nil then t[k]=copy(v)elseif type(v)=='table'and type(t[k])=='table'and k~='items'then merge(t[k],v)end end end
function T.GroupDefaults(key,preset)
 if not defaults[key]then return end
 local g=copy(defaults[key])
 preset=preset or(E.TrackerPreset and E.TrackerPreset())
 g.items=preset and preset[key]or{}
 if key=='priorityDebuffs'and (not preset or not preset[key])and class()=='DRUID'and GetSpellInfo(feralFaerieFire)then
  g.items={{id=feralFaerieFire,flash=false}}
 end
 g.enabled=#g.items>0
 if key=='missing'then g.flashEnabled=false end
 if key=='cooldowns'then g.initialized=true end
 return g
end
local function removeBuiltInSurge(cfg)
 if cfg.surgeDefaultRemoved then return end
 cfg.surgeDefaultRemoved=true
 for i=#cfg.procs.items,1,-1 do
  local item=cfg.procs.items[i]
  if item.id==33151 and item.flash==true and item.startSound==4 then
   local n=0;for _ in pairs(item)do n=n+1 end
   if n==3 then table.remove(cfg.procs.items,i)end
  end
 end
 for i=#cfg.cooldowns.items,1,-1 do
  local item=cfg.cooldowns.items[i]
  if item.id==33151 and next(item)=='id'and next(item,'id')==nil then table.remove(cfg.cooldowns.items,i)end
 end
end
function T.Settings()
 local s=E.Settings('auras')
 if not s.trackers then
  local preset=E.TrackerPreset and E.TrackerPreset()
  local cfg={sounds=false,emotes=false}
  for _,key in ipairs(groupKeys)do cfg[key]=T.GroupDefaults(key,preset)end
  cfg.separateCooldowns=cfg.cooldowns.enabled
  s.trackers=cfg
 end
 local missing=s.trackers.missing
 if missing and missing.flashEnabled==nil then
  missing.flashEnabled=false
  for _,item in ipairs(missing.items or{})do if item.flash~=false then missing.flashEnabled=true;break end end
 end
 local cfg=s.trackers
 if not cfg.priorityDebuffs then cfg.priorityDebuffs=T.GroupDefaults('priorityDebuffs')end
 if not cfg.triggers then cfg.triggers=T.GroupDefaults('triggers')end
 merge(cfg,defaults)
 removeBuiltInSurge(cfg)
 if T.CooldownPlacement(cfg)==3 and not cfg.cooldowns.initialized then
  local cooldowns,procs=cfg.cooldowns,cfg.procs
  for _,key in ipairs({'visibility','size','scale','perLine','limit','gap','growth','wrap','align','opacity','x'})do
   cooldowns[key]=procs[key]
  end
  cooldowns.y=procs.y-(procs.size+procs.gap+12)*procs.scale
  for _,item in ipairs(procs.items)do
   if not item.castOnly then
    cooldowns.items[#cooldowns.items+1]={id=item.id,class=item.class,enabled=item.enabled,showIcon=item.showIcon,color=copy(item.color)}
   end
  end
  cooldowns.initialized=true
 end
 return cfg
end
function T.ClassItems(key)
 local result={};for _,item in ipairs(T.Settings()[key].items)do if not item.class or item.class==class()then result[#result+1]=item end end;return result
end
function T.RebuildKnown(force)
 if rules then
  T.known=rules.Spellbook(force)
  T.learnedSpells=T.known
  return
 end
 if T.knownReady and not force then return end;T.knownReady=true
 for k in pairs(T.known)do T.known[k]=nil end
 for k in pairs(T.learnedSpells)do T.learnedSpells[k]=nil end
 if GetSpellName then for i=1,1024 do
  local name,rank=GetSpellName(i,BOOKTYPE_SPELL or'spell');if not name then break end
  T.known[name]=true
  local number=tonumber((rank or''):match('%d+'))or 0
  local old=T.learnedSpells[name]
  if not old or number>=old.rank then T.learnedSpells[name]={index=i,rank=number,name=name}end
 end end
end
local function names(item)
 local r={};local name,_,texture=GetSpellInfo(item.id);if name then r[name]=true end
 for _,id in ipairs(families[item.id]or{})do local n=GetSpellInfo(id);if n then r[n]=true end end
 if item.reminderFamily then
  for _,id in ipairs(substitutes[item.id]or{})do local n=GetSpellInfo(id);if n then r[n]=true end end
 end
 return r,name,texture
end
function T.Compile()
 local cfg=T.Settings();T.cfg=cfg
 coverageNames,coverageByID,coverageSets={},{},{}
 if not rules then
  for _,family in ipairs(coverageFamilies)do
   local names={}
   for _,id in ipairs(family)do local name=GetSpellInfo(id);if name then names[name]=true;coverageNames[name]=names end end
  end
 end
 local feralName=GetSpellInfo(feralFaerieFire)
 T.priorityByName={}
 T.hasFeralPriority=false
 T.weaponReminders={};T.weaponCheckAt=0
 if cfg.hideOtherForms and not E.AuraCooldownForms and LoadAddOn and not InCombatLockdown()then LoadAddOn('StormUISpellRanks')end
 for _,key in ipairs(groupKeys)do
  local old=T.models[key]or{};local result={};T.models[key]=result;T.order[key]={}
  if key=='missing'and T.listeningWeapons then
   for _,spec in ipairs(weaponReminders)do
    if cfg.missing[spec.setting]then
     local model={group=key,weaponSlot=spec.slot,name=spec.name,item={},alpha=0,duration=0,expires=0}
     T.weaponReminders[#T.weaponReminders+1]=model
     T.order[key][#T.order[key]+1]=model
    end
   end
  end
  if key~='cooldowns'or T.CooldownPlacement(cfg)==3 then
  for _,item in ipairs(T.ClassItems(key))do
   local model=old[item.id]or{alpha=0,active=false,duration=0,expires=0};result[item.id]=model
   model.item=item;model.names,model.name,model.icon=names(item);model.id=item.id;model.group=key
   if key=='priorityDebuffs'then
    model.feralOnly=feralName and model.name==feralName
    T.hasFeralPriority=T.hasFeralPriority or model.feralOnly
    model.priorityLearned,model.priorityCooldownUntil,model.prioritySpellSlot=nil,nil,nil
    for _,id in ipairs(rules and rules.EquivalentDebuffIDs(item.id)or {})do
     local name=GetSpellInfo(id);if name then model.names[name]=true end
    end
    for name in pairs(model.names)do
     local matches=T.priorityByName[name]
     if not matches then matches={};T.priorityByName[name]=matches end
     matches[#matches+1]=model
    end
   end
   model.partyNames,model.partyAuraIDs=nil,nil
   if key=='missing'then
    local names,ids=partyNames(model.name,item.id)
    model.auraIDs=ids
    if cfg.missing.partyCoverage~=false then model.partyNames,model.partyAuraIDs=names,ids end
   end
   model.coverage,model.selfMissing=nil,nil
   model.active=false;model.cooldownUntil=nil;model.pendingEnd=nil;model.startFired=true;model.initial=true
   model.formRules=cfg.hideOtherForms and E.AuraCooldownForms and E.AuraCooldownForms[item.id]
   T.order[key][#T.order[key]+1]=model
  end end
 end
end
-- Map localized form names to the installed client's DBC form IDs. Form
-- indexes alone shift when a character learns another stance.
local formSpells={[1]=768,[2]=33891,[3]=783,[4]=1066,[5]=5487,[8]=9634,
 [13]=51713,[16]=2645,[17]=2457,[18]=71,[19]=2458,[22]=47241,[27]=40120,
 [28]=15473,[29]=33943,[30]=1784,[31]=24858,[32]=20711}
local formNames
local function updateForm()
 T.formLow,T.formHigh,T.formID=0,0,nil
 local filter=T.cfg.hideOtherForms and E.AuraCooldownForms
 if not filter and not (T.listeningPriority and T.hasFeralPriority and InCombatLockdown())then return end
 if not formNames then
  formNames={}
  for id,spell in pairs(formSpells)do local name=GetSpellInfo(spell);if name then formNames[name]=id end end
 end
 local id=GetShapeshiftFormID and GetShapeshiftFormID()
 if (not id or id==0)and GetShapeshiftForm and GetShapeshiftFormInfo then
  local index=GetShapeshiftForm()
  if index and index>0 then id=formNames[select(2,GetShapeshiftFormInfo(index))]end
 end
 if filter and class()=='ROGUE' then
  local dance=GetSpellInfo(51713)
  if IsStealthed and IsStealthed()then id=30
  elseif dance and UnitBuff('player',dance)then id=13 end
 end
 T.formID=id
 if not filter then return end
 if type(id)=='number'and id>=1 and id<=64 then
  if id<=32 then T.formLow=2^(id-1)else T.formHigh=2^(id-33)end
 end
end
local function cooldownAllowed(model)
 local r=model.formRules
 if not r or not bit then return true end
 local low,high=T.formLow or 0,T.formHigh or 0
 if bit.band(r[3],low)~=0 or bit.band(r[4],high)~=0 then return false end
 if r[1]==0 and r[2]==0 or bit.band(r[1],low)~=0 or bit.band(r[2],high)~=0 then return true end
 -- Some talents lift a stance restriction. An affirmative usability
 -- result is enough to keep a legal spell visible.
 return model.name and IsUsableSpell and IsUsableSpell(model.name)==true
end
local function refreshCooldowns()
 if not T.listeningCooldowns or not GetSpellCooldown then return end
 local now=GetTime()
 local gcdStart,gcdLength=GetSpellCooldown(61304)
 local key=T.CooldownPlacement(T.cfg)==3 and'cooldowns'or'procs'
 for _,model in ipairs(T.order[key])do
  model.cooldownUntil=nil
  local learned=model.name and T.learnedSpells[model.name]
  if learned and model.item.enabled~=false and model.item.showIcon~=false and not model.item.castOnly then
   local start,duration,enabled=GetSpellCooldown(learned.index,BOOKTYPE_SPELL or'spell')
   if start and start>0 and duration and duration>1.5 and enabled~=0 and start+duration>now
      and not(start==gcdStart and gcdLength and math.abs(duration-gcdLength)<.01)then
    model.cooldownUntil=start+duration
   end
  end
 end
end
local function emit(model,phase)
 if T.previewUntil or T.silent or not E.ModuleEnabled('auras')or not T.cfg[model.group].enabled then return end
 local item=model.item;local prefix=phase=='finish'and'end'or'start'
 if T.cfg.sounds then T.PlaySound(item[prefix..'Sound'])end
 if T.cfg.emotes then effects.PlayEmote(item[prefix..'Emote'])end
end
local function learned(model)
 if not model.name then return false end
 if T.known[model.name]then return true end
 local known=IsSpellKnown and IsSpellKnown(model.id)
 return known==true or known==1
end
local function cacheBuffs()
 for key in pairs(T.byID)do T.byID[key]=nil end;for key in pairs(T.byName)do T.byName[key]=nil end
 for i=1,80 do
  local name,_,icon,count,_,duration,expires,caster,_,_,id=UnitBuff('player',i);if not name then break end
  local a=T.auraPool[i]or{};T.auraPool[i]=a
  a.name=name;a.icon=icon;a.count=count or 0;a.duration=tonumber(duration)or 0;a.expires=tonumber(expires)or 0;a.own=caster=='player'
  if not T.byName[name]or a.own then T.byName[name]=a end;if id then T.byID[id]=a end
 end
end
local function match(model,now)
 local a=T.byID[model.id]
 if not a and model.auraIDs then for id in pairs(model.auraIDs)do if T.byID[id]then a=T.byID[id];break end end end
 if not a then for name in pairs(model.names)do if T.byName[name]then a=T.byName[name];break end end end
 return a and(a.duration<=0 or a.expires>now)and a or nil
end
local function updateGroupMembers(changed)
 local raid=GetNumRaidMembers and GetNumRaidMembers()or 0
 local prefix=raid>0 and 'raid'or 'party'
 local count=raid>0 and math.min(raid,40)or math.min(GetNumPartyMembers and GetNumPartyMembers()or 0,4)
 if prefix~=groupPrefix or count~=groupSize then
  groupPrefix,groupSize=prefix,count
  groupMembers={};changed=nil
 end
 local index=changed and tonumber(changed:match('^'..prefix..'(%d+)$'))
 if changed and (not index or index>count)then return next(groupMembers)~=nil end
 for i=index or 1,index or count do
  local unit=prefix..i
  local name=not UnitIsUnit(unit,'player')and UnitName(unit)
  local present=name and (not UnitIsConnected or UnitIsConnected(unit))and
   (not UnitIsVisible or UnitIsVisible(unit))and not UnitIsDeadOrGhost(unit)
  local member=groupMembers[i]
  if present then
   if not member then member={unit=unit,buffs={}};groupMembers[i]=member end
   local guid=UnitGUID and UnitGUID(unit)
   member.name,member.guid=name,guid
   local buffs=member.buffs
   for key in pairs(buffs)do buffs[key]=nil end
   for j=1,80 do
    local aura,_,_,_,_,_,expires,_,_,_,id=UnitBuff(unit,j)
    if not aura then break end
    if coverageNames[aura]then buffs[aura]=expires or 0 end
    if id and coverageByID[id]then buffs[id]=expires or 0 end
   end
  elseif member then groupMembers[i]=nil end
 end
 return next(groupMembers)~=nil
end
local ignoredRecipients={}
function T.BuffRecipientIgnored(model,guid)
 local ignored=ignoredRecipients[model.name]
 return ignored and guid and ignored[guid]==true
end
function T.IgnoreBuffRecipient(model,unit)
 local guid=UnitGUID and UnitGUID(unit)
 if not guid then return false end
 local ignored=ignoredRecipients[model.name]
 if not ignored then ignored={};ignoredRecipients[model.name]=ignored end
 ignored[guid]=true
 T.Scan(true)
 return true
end
local function groupCoverage(model,now,playerGUID)
 local coverage=model.partyState
 if not coverage then coverage={missing={},covered={},targets={}};model.partyState=coverage end
 local missing,covered,targets=coverage.missing,coverage.covered,coverage.targets
 for i=#missing,1,-1 do missing[i]=nil end
 for i=#covered,1,-1 do covered[i]=nil end
 for i=#targets,1,-1 do targets[i]=nil end
 local selfHas
 for id in pairs(model.partyAuraIDs or empty)do
  local a=T.byID[id]
  if a and (a.duration<=0 or a.expires>now)then selfHas=true;break end
 end
 for name in pairs(model.partyNames)do
  local a=T.byName[name]
  if a and (a.duration<=0 or a.expires>now)then selfHas=true;break end
 end
 local ignoreSelf=T.BuffRecipientIgnored(model,playerGUID)
 model.selfMissing=not ignoreSelf and not selfHas
 if not ignoreSelf then
  if selfHas then covered[1]='You'else missing[1]='You'end
 end
 for i=1,groupSize do
  local member=groupMembers[i]
  if member and not T.BuffRecipientIgnored(model,member.guid)then
   local has
   for id in pairs(model.partyAuraIDs or empty)do
    local expires=member.buffs[id]
    if expires and (expires==0 or expires>now)then has=true;break end
   end
   for name in pairs(model.partyNames)do
    local expires=member.buffs[name]
    if expires and (expires==0 or expires>now)then has=true;break end
   end
   local list=has and covered or missing
   list[#list+1]=member.name
   if not has then targets[#targets+1]=member end
  end
 end
 return coverage
end
local function update(model,a,wanted,now,baseline)
 local was=model.active;local resume=model.pendingEnd~=nil
 if wanted then
  model.active=true;model.pendingEnd=nil
  model.duration=a and a.duration or 0;model.expires=a and a.expires or 0;model.count=a and a.count or 0;model.texture=a and a.icon or model.icon
  if not was and not resume then
   model.startFired=true
   if not baseline and not model.initial and (model.group~='procs'or not model.item.castOnly)then emit(model,'start')end
  end
 elseif was then model.active=false;model.duration=0;model.expires=0;model.pendingEnd=now+.15 end
 model.initial=false
end
local targetHealth=E.CPA.TargetHealth
local triggerModels={}
local function updateTriggers(_,announce)
 if #triggerModels==0 then return end
 local hp,max=targetHealth.health,targetHealth.maximum
 local active=hp and max and E.ModuleEnabled('auras')and not UnitIsDeadOrGhost('player')
 local changed,now
 for _,model in ipairs(triggerModels)do
  local wanted=not not(active and hp*100<max*model.threshold)
  if wanted~=model.active or model.initial then
   now=now or GetTime()
   update(model,nil,wanted,now,not announce)
   changed=true
  end
 end
 if changed and announce~=nil then T.Render(now)end
end
local function syncTriggers()
 if not targetHealth then return end
 for i=#triggerModels,1,-1 do triggerModels[i]=nil end
 local spec=rules and running.triggers and rules.Specialization(class())
 for _,model in ipairs(T.order.triggers or empty)do
  local item=model.item
  if running.triggers and item.enabled~=false and item.showIcon~=false and learned(model)
     and (not item.triggerSpec or item.triggerSpec==spec)
     and (not trackerHidden(T.cfg.triggers)or hasActions(item))then
   model.threshold=T.TriggerThreshold(item)
   triggerModels[#triggerModels+1]=model
  elseif model.active then
   model.active=false;model.pendingEnd=nil
  end
 end
 targetHealth.Listen('spellTriggers',#triggerModels>0 and updateTriggers or nil,true)
end
local priorityPresent={}
local priorityExpires,priorityCooldownWake
local feralForms={[1]=true,[5]=true,[8]=true}
local function priorityTarget()
 return not not(InCombatLockdown()and E.ModuleEnabled('auras')and not UnitIsDeadOrGhost('player')and UnitExists('target')
  and UnitCanAttack('player','target')and not UnitIsDeadOrGhost('target'))
end
local function refreshPrioritySpells(now)
 local models=T.order.priorityDebuffs
 local fight=InCombatLockdown()
 local gcdStart,gcdDuration,gcd
 local book=BOOKTYPE_SPELL or 'spell'
 local changed
 for _,model in ipairs(models)do
  local previous=model.priorityCooldownUntil
  model.priorityLearned,model.priorityCooldownUntil,model.prioritySpellSlot=nil,nil,nil
  if fight and model.item.enabled~=false and model.item.showIcon~=false and learned(model)then
   local known=T.learnedSpells[model.name]
   local slot=known and known.index
   model.priorityLearned,model.prioritySpellSlot=true,slot
   if GetSpellCooldown then
    if gcd==nil then
     gcdStart,gcdDuration=GetSpellCooldown(61304)
     gcd=not not(gcdStart and gcdStart>0 and gcdDuration and gcdDuration>0 and gcdStart+gcdDuration>now)
    end
    local start,duration,enabled=GetSpellCooldown(slot or model.name,slot and book or nil)
    local onGlobalCooldown=gcd and start and duration and math.abs(gcdStart-start)<.01 and math.abs(gcdDuration-duration)<.01
    if start and start>0 and duration and duration>0 and enabled~=0 and enabled~=false and start+duration>now
       and not onGlobalCooldown and (gcdDuration~=nil or duration>1.5)then
     model.priorityCooldownUntil=start+duration
    end
   end
  end
  if previous~=model.priorityCooldownUntil then changed=true end
 end
 return changed
end
local function priorityHasPower(model)
 if not IsUsableSpell then return false end
 local slot=model.prioritySpellSlot
 local usable,shortPower
 if slot then usable,shortPower=IsUsableSpell(slot,BOOKTYPE_SPELL or 'spell')end
 if usable==nil and shortPower==nil then shortPower=select(2,IsUsableSpell(model.name))end
 return shortPower~=true and shortPower~=1
end
local function scanPriorityDebuffs(now,baseline,onlyIfChanged)
 local target=priorityTarget()
 local models=T.order.priorityDebuffs
 local watching,changed,expires
 for _,model in ipairs(models)do
  local deadline=model.priorityCooldownUntil
  local eligible=target and model.priorityLearned and (not model.feralOnly or feralForms[T.formID])
   and (not trackerHidden(T.cfg.priorityDebuffs) or hasActions(model.item))
   and priorityHasPower(model)
  local cooling=deadline and deadline>now
  local check=not not(eligible and not cooling)
  if check~=model.checkTarget then changed=true;model.checkTarget=check end
  if check then watching=true end
  if eligible and cooling then expires=math.min(expires or deadline,deadline)end
 end
 T.priorityTarget=target
 if onlyIfChanged and not changed and priorityCooldownWake==expires then return end
 priorityCooldownWake=expires
 priorityExpires=expires
 for model in pairs(priorityPresent)do priorityPresent[model]=nil end
 if watching then
  for i=1,80 do
   local name,_,_,_,_,_,expires,_,_,_,id=UnitDebuff('target',i)
   if not name then break end
   if not expires or expires<=0 or expires>now then
    local matches=T.priorityByName[name]
    if matches then
     for _,model in ipairs(matches)do
      if model.checkTarget then
       priorityPresent[model]=true
       if expires and expires>now then priorityExpires=math.min(priorityExpires or expires,expires)end
      end
     end
    elseif id then
     local model=T.models.priorityDebuffs[id]
     if model and model.checkTarget then
      priorityPresent[model]=true
      if expires and expires>now then priorityExpires=math.min(priorityExpires or expires,expires)end
     end
    end
   end
  end
 end
 for _,model in ipairs(models)do
  update(model,nil,model.checkTarget and not priorityPresent[model],now,baseline or not model.checkTarget)
  if not model.checkTarget then model.alpha,model.fadeTarget,model.pendingEnd=0,0,nil end
 end
 return true
end
local function updateWeaponReminders(now,visible)
 local equipped,pending=false,false
 if visible then
  for _,model in ipairs(T.weaponReminders)do
   local link=GetInventoryItemLink('player',model.weaponSlot)
   if link~=model.weaponLink or model.weaponPending then
    local equipType=link and select(9,GetItemInfo(link))
    model.weaponLink=link
    model.weaponPending=link and equipType==nil
    model.weaponEquipped=weaponTypes[equipType]==true
    model.icon=model.weaponEquipped and GetInventoryItemTexture('player',model.weaponSlot)
   end
   equipped=equipped or model.weaponEquipped
   pending=pending or model.weaponPending
  end
 end
 local main,off
 if equipped then
  local hasMain,_,_,hasOff=GetWeaponEnchantInfo()
  main,off=hasMain and hasMain~=0,hasOff and hasOff~=0
 end
 for _,model in ipairs(T.weaponReminders)do
  local present=off
  if model.weaponSlot==16 then present=main end
  update(model,nil,visible and model.weaponEquipped and not present,now,true)
 end
 -- Inventory events handle swaps and applications. Check periodically for
 -- expiry or charges running out, which can be silent on the original client.
 T.weaponCheckAt=(equipped or pending)and now+1 or math.huge
end
local equippedProcs,autoModels,autoOrder={},{},{}
local autoItem={flash=false}
local extraIcon=[[Interface\Icons\Ability_MeleeDamage]]
local procEvents={SPELL_DAMAGE=true,SPELL_MISSED=true,SPELL_HEAL=true,SPELL_ENERGIZE=true,
 SPELL_DRAIN=true,SPELL_LEECH=true,SPELL_AURA_APPLIED=true,SPELL_AURA_REFRESH=true,SPELL_AURA_APPLIED_DOSE=true}
local function syncProcEvents()
 local wanted=T.listeningExtraAttacks or not not(T.listeningEquipment and next(equippedProcs))
 if wanted==T.listeningProcs then return end
 local update=wanted and T.driver.RegisterEvent or T.driver.UnregisterEvent
 if update then update(T.driver,'COMBAT_LOG_EVENT_UNFILTERED')end
 T.listeningProcs=wanted
end
local function indexProcSpells(entries,id)
 local spells=entries[id]
 if spells then for _,spell in ipairs(spells)do equippedProcs[spell]=true end end
end
local function refreshEquipment()
 for spell in pairs(equippedProcs)do equippedProcs[spell]=nil end
 local catalogue=T.listeningEquipment and E.EquipmentProcSpells
 if catalogue then
  for slot=1,19 do
   local link=GetInventoryItemLink and GetInventoryItemLink('player',slot)
   local item,enchant
   if link then item,enchant=link:match('item:(%d+):(%d*)')end
   item=tonumber(item)or GetInventoryItemID and GetInventoryItemID('player',slot)
   indexProcSpells(catalogue.items,item)
   indexProcSpells(catalogue.enchants,tonumber(enchant))
  end
 end
 syncProcEvents()
end
local function autoProc(id,name,now,extra,aura)
 local manual=T.models.procs[id]
 if manual and (manual.active or manual.item.enabled==false or manual.item.showIcon==false)then return end
 local m=autoModels[id]
 if not m then
  if #autoOrder>=20 then return end
  local spell,_,icon=GetSpellInfo(id)
  m={id=id,name=spell or name or 'Extra attacks',icon=icon or extraIcon,spellLink=spell~=nil,
   item=autoItem,group='procs',alpha=0,automatic=true}
  autoModels[id]=m;autoOrder[#autoOrder+1]=m
 elseif not aura and (m.aura or m.active and now-m.triggered<.12 and (not extra or (m.count or 0)>=extra))then return end
 m.duration=aura and aura.duration or 2
 m.expires=aura and aura.expires or now+m.duration
 m.texture=aura and aura.icon or m.icon
 m.count=aura and aura.count or extra or (m.active and m.count)or 0
 m.active=true;m.aura=aura and true or nil;m.triggered=now
 if extra then m.extraAttack=true end
 return true
end
local function scanAutoProcs(now,enabled)
 if enabled and T.listeningEquipment then
  for id,a in pairs(T.byID)do
   if equippedProcs[id]and a.own and a.duration>0 and a.expires>now then autoProc(id,a.name,now,nil,a)end
  end
 end
 for _,m in ipairs(autoOrder)do
  if not enabled or not (m.extraAttack and T.cfg.procs.autoExtraAttacks or equippedProcs[m.id])
     or m.aura and not (T.byID[m.id]and T.byID[m.id].own)then m.active=false end
 end
end
local function onAutoProc(event,source,_,_,_,id,name,_,amount)
 if not T.ready or not T.listeningProcs or not id then return end
 local extra=event=='SPELL_EXTRA_ATTACKS'and tonumber(amount)
 if not ((extra and extra>0 and T.cfg.procs.autoExtraAttacks)or equippedProcs[id]and (procEvents[event]or extra and extra>0))then return end
 if not source or source~=UnitGUID('player')or UnitIsDeadOrGhost('player')then return end
 local now=GetTime()
 if autoProc(id,name,now,extra and extra>0 and extra or nil)then T.Render(now)end
end
function T.Scan(baseline,changed)
 if not T.ready then return end
 updateForm()
 local now=GetTime()
 local enabled=E.ModuleEnabled('auras')and not UnitIsDeadOrGhost('player')
 if enabled and (not changed or changed=='player')and(running.missing or running.procs)then cacheBuffs()end
 local playerGUID=running.missing and UnitGUID and UnitGUID('player')
 local party
 if enabled and T.listeningParty then
  for _,model in pairs(T.models.missing)do
   if model.partyNames and model.item.enabled~=false and learned(model)
      and (not trackerHidden(T.cfg.missing) or hasActions(model.item))then party=updateGroupMembers(changed);break end
  end
 end
 for _,key in ipairs(auraGroups)do
  local active=enabled and running[key]
  local hidden=trackerHidden(T.cfg[key])
  for _,model in pairs(T.models[key])do
   local allowed=active and (not hidden or hasActions(model.item))
   local a=allowed and match(model,now)
   local wanted=allowed and model.item.enabled~=false
   if key=='missing'then
    wanted=wanted and learned(model)
    model.coverage=wanted and party and model.partyNames and groupCoverage(model,now,playerGUID)or nil
    if model.coverage then wanted=wanted and #model.coverage.missing>0
    else
     model.selfMissing=not not(wanted and not a and not T.BuffRecipientIgnored(model,playerGUID))
     wanted=model.selfMissing
    end
    a=nil
   else wanted=wanted and a~=nil end
   update(model,a,wanted,now,baseline)
  end
 end
 if T.listeningEquipment or #autoOrder>0 then scanAutoProcs(now,enabled)end
 if T.listeningPriority then
  if not changed then refreshPrioritySpells(now);scanPriorityDebuffs(now,baseline)
  elseif changed=='player'then scanPriorityDebuffs(now,baseline,true)end
 end
 updateTriggers()
 T.Render(now)
end
local function show(f,value)if value then if not f:IsShown()then f:Show()end elseif f:IsShown()then f:Hide()end end
local function icon(h,key)
 local b=CreateFrame('Button',nil,h);b.icon=b:CreateTexture(nil,'ARTWORK')
 if key=='missing'then
  b.icon:SetPoint('TOPLEFT',b,'TOPLEFT',1,-1);b.icon:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-1,1)
  b.icon:SetTexCoord(.07,.93,.07,.93)
  b:SetBackdrop(missingRim)
  b:SetBackdropBorderColor(1,.78,.32,1)
  b.goldEffect=false
 else
  b.icon:SetAllPoints(b)
  b.glow=b:CreateTexture(nil,'OVERLAY')
  b.glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
  b.glow:SetBlendMode('ADD')
  b.glow:SetPoint('TOPLEFT',b,'TOPLEFT',-5,5);b.glow:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',5,-5)
  b.glow:SetVertexColor(1,.8,.25,.65)
  b.glow:Hide()
 end
 b.count=b:CreateFontString(nil,'OVERLAY');b.count:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',0,0)
 b.time=b:CreateFontString(nil,'OVERLAY');b.time:SetPoint('CENTER',b,'CENTER',0,0)
 b:SetScript('OnEnter',function(self)if T.ShowTooltip then T.ShowTooltip(self,self.model)elseif self.model and GameTooltip then GameTooltip:SetOwner(self,'ANCHOR_RIGHT');if GameTooltip.SetHyperlink then GameTooltip:SetHyperlink('spell:'..self.model.id)else GameTooltip:SetText(self.model.name)end;GameTooltip:Show()end end)
 b:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end);b:Hide();return b
end
local function holder(key)
 local h=CreateFrame('Frame','StormUITracker'..key,UIParent);h.buttons={};h:SetMovable(true);h:SetClampedToScreen(true)
 h.handle=CreateFrame('Button',nil,h);h.handle:SetSize(140,18);h.handle:SetPoint('BOTTOMLEFT',h,'TOPLEFT',0,2);h.handle:SetBackdrop({bgFile=WHITE});h.handle:SetBackdropColor(.1,.25,.35,.85)
 local fs=h.handle:CreateFontString(nil,'OVERLAY');E.CPA.Font(fs,10,'OUTLINE');fs:SetPoint('CENTER');h.handle.label=fs
 h.handle:RegisterForDrag('LeftButton');h.handle:SetScript('OnDragStart',function()if M.unlocked then h:StartMoving()end end)
 h.handle:SetScript('OnDragStop',function()
  h:StopMovingOrSizing();local x,y=h:GetCenter();local px,py=UIParent:GetCenter()
  local scale=h.setupScale or 1
  T.cfg[key].x=x*scale-px-(h.centerDX or 0)*scale;T.cfg[key].y=y*scale-py-(h.centerDY or 0)*scale;T.Render(GetTime())
 end);h.handle:Hide();h:Hide();return h
end
local function anchor(h,g,width,height)
 if h.stormLayoutDragging then return end
 local scale=math.max(.25,math.min(2,tonumber(g.scale)or 1))
 if h.anchorX==g.x and h.anchorY==g.y and h.anchorGrowth==g.growth and h.anchorWrap==g.wrap and h.anchorAlign==g.align and h.anchorSize==g.size and h.anchorWidth==width and h.anchorHeight==height and h.anchorScale==scale then return end
 if scale~=1 or h.setupScale then h:SetScale(scale);h.setupScale=scale~=1 and scale or nil end
 h.anchorScale=scale
 h.anchorX,h.anchorY,h.anchorGrowth,h.anchorWrap,h.anchorAlign,h.anchorSize,h.anchorWidth,h.anchorHeight=g.x,g.y,g.growth,g.wrap,g.align,g.size,width,height
 local horizontal=g.growth<=2;local main=g.align==2 and'CENTER'or(g.align==3 and'END'or'START')
 local point,dx,dy
 if horizontal then
  local side=main=='CENTER'and''or((main=='START')==(g.growth==1)and'LEFT'or'RIGHT')
  point=(g.wrap==2 and'BOTTOM'or'TOP')..side;dx=0;dy=g.wrap==2 and-g.size/2 or g.size/2
 else
  local side=main=='CENTER'and''or((main=='START')==(g.growth==3)and'BOTTOM'or'TOP')
  point=side..(g.wrap==1 and'LEFT'or'RIGHT');dx=g.wrap==1 and-g.size/2 or g.size/2;dy=0
 end
 h:ClearAllPoints();h:SetPoint(point,UIParent,'CENTER',g.x/scale+dx,g.y/scale+dy)
 h.centerDX=dx+(point:find('LEFT')and width/2 or point:find('RIGHT')and-width/2 or 0)
 h.centerDY=dy+(point:find('BOTTOM')and height/2 or point:find('TOP')and-height/2 or 0)
end
local function layoutSamples(h,key,count)
 if not h.layoutSamples then
  h.layoutSamples={}
  for i,id in ipairs(sampleSpells)do
   local name,_,icon=GetSpellInfo(id)
   h.layoutSamples[i]={id=id,name=name,icon=icon,alpha=1,group=key,item={flash=false},cooling=key=='cooldowns'}
  end
 end
 return h.layoutSamples,math.min(count,#sampleSpells)
end
local function phase(m,now,wanted)
 local target=wanted and 1 or 0
 if m.fadeTarget==target and m.alpha==target then return false end
 if m.fadeTarget~=target then m.fadeFrom=m.alpha or 0;m.fadeTarget=target;m.fadeStarted=now end
 local t=math.min(1,math.max(0,(now-(m.fadeStarted or now))/.18));t=t*t*(3-2*t)
 m.alpha=(m.fadeFrom or target)+(target-(m.fadeFrom or target))*t
 return t<1
end
local function animate(wanted)
 wanted=not not wanted
 if (not not T.animating)==wanted then return end
 T.animating=wanted
 T.driver:SetScript('OnUpdate',wanted and T.OnUpdate or nil)
end
function T.Render(now)
 if not T.ready then return end
 local colorCountdown=E.Cooldowns and E.Cooldowns.SetCountdownColor
 local alive,cooldownDelay=false,nil;local preview=T.previewUntil and T.previewUntil>now
 if T.listeningPriority and priorityExpires then
  if now>=priorityExpires then scanPriorityDebuffs(now,false)end
  if priorityExpires then cooldownDelay=priorityExpires-now end
 end
 local threshold=T.cfg.cooldownThresholdEnabled and (tonumber(T.cfg.cooldownThreshold)or 10)
 if T.previewUntil and not preview then T.previewUntil,T.previewGroup=nil,nil end
 local dead=UnitIsDeadOrGhost('player')
 local enabled=E.ModuleEnabled('auras')and not dead
 if T.listeningWeapons then
  local g=T.cfg.missing
  local visible=enabled and not trackerHidden(g) and(g.visibility~=2 or not InCombatLockdown())
  if visible~=T.weaponVisible or now>=T.weaponCheckAt then
   T.weaponVisible=visible;updateWeaponReminders(now,visible)
  end
  if T.weaponCheckAt<math.huge then cooldownDelay=math.min(cooldownDelay or math.huge,T.weaponCheckAt-now)end
 end
 for _,key in ipairs(groupKeys)do
  local h=T.groups[key]
  local sample=preview and (not T.previewGroup or T.previewGroup==key)
  if h and T.GroupEnabled(T.cfg,key)then
  local g=T.cfg[key];local combat=InCombatLockdown()
  local allowed=enabled and (key~='priorityDebuffs'and (g.visibility~=2 or not combat)
   or key=='priorityDebuffs'and (combat or sample))
  local cooldownOnly=key=='cooldowns'
  local combined=key=='procs'and T.CooldownPlacement(T.cfg)==2
  local arranging=sample and E.Setup and E.Setup.layoutEditing
  local static=sample and E.Setup and (arranging or E.Setup.layoutOverview or T.previewGroup)
  local hidden=trackerHidden(g)
  local draw=not hidden or arranging
  local display=h.display or{};h.display=display;local n=0
  local ordered=T.order[key]
  for i=1,#ordered+(key=='procs'and #autoOrder or 0)do
   local model=ordered[i]or autoOrder[i-#ordered];local item=model.item
   if model then
    if model.active and key=='procs'and model.duration>0 then
     local delay=model.expires-now
     if delay<=0 then
      if model.automatic then model.active=false else update(model,nil,false,now,false)end
     else cooldownDelay=math.min(cooldownDelay or delay,delay)end
    end
    if model.pendingEnd then
     if now>=model.pendingEnd then model.pendingEnd=nil;if not dead then emit(model,'finish')end else alive=true end
    end
    local remaining=(model.cooldownUntil or 0)-now
    local cooling=(cooldownOnly or combined)and not sample and not model.active and remaining>0 and cooldownAllowed(model)
    local eligible=draw and allowed and item.enabled~=false and item.showIcon~=false
    if model.automatic then
     local manual=T.models.procs[model.id]
     eligible=eligible and not sample and not (manual and manual.active)
    end
    model.cooling=(cooldownOnly and sample)or(cooling and (not threshold or remaining<threshold))
    local wanted=eligible and(sample or model.cooling or model.active)and n<g.limit
    if eligible and cooling then
     -- Hidden cooldowns only need a render when the threshold is crossed.
     local delay
     if not model.cooling then delay=remaining-threshold+.001
     elseif wanted then delay=.20 end
     if delay and (not cooldownDelay or delay<cooldownDelay)then cooldownDelay=delay end
    end
    if static or not draw then model.alpha=wanted and 1 or 0;model.fadeTarget=nil
    elseif phase(model,now,wanted)then alive=true end
    if wanted or(model.alpha or 0)>.001 then n=n+1;display[n]=model end
   end
  end
  if static and allowed and n==0 then
   local examples
   examples,n=layoutSamples(h,key,g.limit)
   for i=1,n do display[i]=examples[i]end
  end
  for i=#display,n+1,-1 do display[i]=nil end
  for i,model in ipairs(display)do
   local b=h.buttons[i]or icon(h,key);h.buttons[i]=b;b.model=model
   local path=model.texture or model.icon or'Interface\\Icons\\INV_Misc_QuestionMark';if b.texturePath~=path then b.icon:SetTexture(path);b.texturePath=path end
   local tint=model.item.color or WHITE_COLOR
   local dim=model.cooling and .58 or 1
   local r,gc,bl=tint[1]*dim,tint[2]*dim,tint[3]*dim
   if b.tintR~=r or b.tintG~=gc or b.tintB~=bl then b.icon:SetVertexColor(r,gc,bl,1);b.tintR,b.tintG,b.tintB=r,gc,bl end
   if b.desaturated~=model.cooling then
    if b.icon.SetDesaturated then b.icon:SetDesaturated(not not model.cooling)end
    b.desaturated=model.cooling
   end
   if b.fontEpoch~=T.fontEpoch then E.CPA.Font(b.count,12,'OUTLINE');E.CPA.Font(b.time,12,'OUTLINE');b.fontEpoch=T.fontEpoch end
   local coverage=not sample and model.coverage
   local missingCount=coverage and #coverage.missing or 0
   local needsBuff=missingCount>0
   local count=needsBuff and missingCount or (model.count or 0)>1 and model.count or ''
   if b.countText~=count then b.count:SetText(count);b.countText=count end
   if b.needsBuff~=needsBuff then
    if needsBuff then b.count:SetTextColor(1,.7,.27)else b.count:SetTextColor(1,1,1)end
    b.needsBuff=needsBuff
   end
   local remaining=sample and (T.previewUntil==math.huge and 15 or T.previewUntil+10-now)
    or math.max(0,(model.cooling and model.cooldownUntil or model.expires)-now)
   local bucket=not model.weaponSlot and(g.showDuration or combined and model.cooling)and math.ceil(remaining)or 0
   if b.timeBucket~=bucket then local text=bucket>0 and M.FormatDuration(remaining)or'';b.time:SetText(text);b.timeBucket=bucket end
   if bucket>0 and colorCountdown then colorCountdown(b.time,remaining)end
   local effect=not model.cooling and model.item.flash~=false and(key~='missing'or T.cfg.missing.flashEnabled~=false)and T.cfg.effect or 1;local pulse=1
   if effect==2 and not static then pulse=.55+.45*(.5+.5*math.cos(now*math.pi*2));alive=true end
   if b.glow then show(b.glow,effect==3 or needsBuff)
   elseif b.goldEffect~=(effect==3)then
    b.goldEffect=effect==3
    b:SetBackdropBorderColor(1,b.goldEffect and .91 or .78,b.goldEffect and .56 or .32,1)
   end
   local alpha=hidden and 0 or model.alpha*g.opacity/100*pulse
   if b.appliedAlpha~=alpha then b:SetAlpha(alpha);b.appliedAlpha=alpha end
   show(b,not hidden and alpha>0)
   if model.active and model.duration>0 and not static and bucket>0 then
    local delay=remaining-bucket+1
    cooldownDelay=math.min(cooldownDelay or delay,delay)
   end
  end
  for i=n+1,#h.buttons do show(h.buttons[i],false)end
  local width,height=M.LayoutGrid(h,n,g)
  anchor(h,g,width,height)
  show(h,arranging or not hidden and allowed and(n>0 or M.unlocked or sample));show(h.handle,M.unlocked)
 end end
 for i=#autoOrder,1,-1 do
  local m=autoOrder[i]
  if not m.active and m.alpha==0 then autoModels[m.id]=nil;table.remove(autoOrder,i)end
 end
 if preview and T.previewUntil<math.huge then alive=true end
 T.elapsed=0
 T.updateInterval=alive and math.min(.02,cooldownDelay or .02)or cooldownDelay
 animate(T.updateInterval~=nil)
end
function T.OnUpdate(_,delta)
 T.elapsed=(T.elapsed or 0)+delta;if T.elapsed<(T.updateInterval or .02)then return end;T.elapsed=0;T.Render(GetTime())
end
function T.ApplySettings()
 if M.CombatTimers then M.CombatTimers.Apply()end
 T.failed=nil;T.applying=true
 T.fontEpoch=(T.fontEpoch or 0)+1
 T.cfg=T.Settings()
 local moduleEnabled=E.ModuleEnabled('auras')
 local enabled=moduleEnabled and(T.cfg.missing.enabled or T.cfg.procs.enabled or T.cfg.priorityDebuffs.enabled
  or T.cfg.triggers.enabled or T.GroupEnabled(T.cfg,'cooldowns'))
 if T.SyncEvents then T.SyncEvents(not not enabled)end
 if not enabled and not T.ready then T.applying=nil;return true end
 T.RebuildKnown();T.Compile()
 autoModels,autoOrder={},{};refreshEquipment()
 refreshCooldowns()
 if not moduleEnabled or T.previewGroup and not T.GroupEnabled(T.cfg,T.previewGroup)then T.previewUntil,T.previewGroup=nil,nil end
 for _,key in ipairs(groupKeys)do
  if moduleEnabled and T.GroupEnabled(T.cfg,key)then
   T.groups[key]=T.groups[key]or holder(key)
   T.groups[key].handle.label:SetText('Move '..T.GroupLabel(key):lower())
  elseif T.groups[key]then
   T.groups[key]:Hide()
   for _,m in pairs(T.models[key])do m.alpha=0;m.fadeTarget=0;m.active=false;m.pendingEnd=nil end
  end
 end
 T.ready=true
 T.applying=nil
 syncTriggers()
 T.Scan(true)
 return T.ready,T.failed
end
function T.Preview(key)
 if not T.ready then T.ApplySettings()end
 if not T.ready or key and not(T.cfg[key]and T.GroupEnabled(T.cfg,key))then return false end
 T.previewGroup=key
 T.previewUntil=E.Setup and E.Setup.holdPreview and math.huge or GetTime()+5;T.Render(GetTime())
 return true
end
function T.StopPreview()T.previewUntil,T.previewGroup=nil,nil;if T.ready then T.Render(GetTime())end end
function T.OnCast(name,id)
 if not T.ready or T.previewUntil or not E.ModuleEnabled('auras')or not running.procs then return end
 local now=GetTime()
 for _,m in pairs(T.models.procs)do if m.item.enabled~=false and m.item.castOnly and(m.id==id or m.names[name])then
  if not m.lastCast or now-m.lastCast>=.5 then m.lastCast=now;emit(m,'start')end
 end end
end
T.driver=CreateFrame('Frame')
local trackerEvents={'PLAYER_ENTERING_WORLD','UNIT_AURA','UNIT_FLAGS','PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','SPELLS_CHANGED','UPDATE_SHAPESHIFT_FORM','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','UNIT_SPELLCAST_SUCCEEDED'}
local priorityPowerEvents={UNIT_MANA=true,UNIT_RAGE=true,UNIT_ENERGY=true,UNIT_FOCUS=true,UNIT_RUNIC_POWER=true,UNIT_DISPLAYPOWER=true}
T.driver:RegisterEvent('PLAYER_LOGIN')
function T.SyncEvents(active)
 local cfg=T.cfg
 for _,key in ipairs(groupKeys)do
  local group=cfg[key]
  local needed=active and T.GroupEnabled(cfg,key)
  if needed and trackerHidden(group) then
   needed=false
   if key~='cooldowns'then
    for _,item in ipairs(group.items)do
     if item.enabled~=false and (not item.class or item.class==class())and hasActions(item)then needed=true;break end
    end
   end
  end
  running[key]=needed
 end
 local priority=false
 if running.priorityDebuffs then
  for _,item in ipairs(cfg.priorityDebuffs.items)do
   if item.enabled~=false and item.showIcon~=false and (not item.class or item.class==class())
      and (not trackerHidden(cfg.priorityDebuffs) or hasActions(item))then priority=true;break end
  end
 end
 if priority~=T.listeningPriority then
  local register=priority and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if register then
   register(T.driver,'PLAYER_TARGET_CHANGED');register(T.driver,'UNIT_HEALTH')
   for event in pairs(priorityPowerEvents)do register(T.driver,event)end
  end
  T.listeningPriority=priority
  if not priority then priorityExpires,priorityCooldownWake=nil,nil;T.priorityTarget=false end
 end
 local cooldowns=(running.cooldowns
  or T.CooldownPlacement(cfg)==2 and running.procs and not trackerHidden(cfg.procs))or false
 local watchCooldowns=cooldowns or priority
 if watchCooldowns~=T.watchCooldowns then
  local update=watchCooldowns and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if update then update(T.driver,'SPELL_UPDATE_COOLDOWN')end
  T.watchCooldowns=watchCooldowns
 end
 T.listeningCooldowns=cooldowns
 local showProcs=running.procs and not trackerHidden(cfg.procs)
 local gear=showProcs and cfg.procs.autoEquipmentProcs or false
 T.listeningExtraAttacks=showProcs and cfg.procs.autoExtraAttacks or false
 local missing=T.cfg.missing
 local coverage=not not(running.missing and missing.partyCoverage~=false)
 if coverage~=T.listeningParty then
  local register=coverage and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if register then register(T.driver,'PARTY_MEMBERS_CHANGED');register(T.driver,'RAID_ROSTER_UPDATE');register(T.driver,'UNIT_CONNECTION')end
  T.listeningParty=coverage
  if not coverage then groupMembers={};groupPrefix,groupSize=nil,nil end
 end
 local weapons=not not(running.missing and not trackerHidden(missing) and(missing.mainHandEnchant or missing.offHandEnchant)
  and GetWeaponEnchantInfo and GetInventoryItemLink and GetInventoryItemTexture and GetItemInfo)
 local watchInventory=gear or weapons
 if watchInventory~=T.listeningInventory then
  local update=watchInventory and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if update then update(T.driver,'PLAYER_EQUIPMENT_CHANGED');update(T.driver,'UNIT_INVENTORY_CHANGED')end
  T.listeningInventory=watchInventory
 end
 T.listeningEquipment=gear;T.listeningWeapons=weapons
 syncProcEvents()
 running.priorityDebuffs=priority
 local triggers=not not(running.triggers and #cfg.triggers.items>0)
 if triggers~=T.listeningTriggers then
  local register=triggers and T.driver.RegisterEvent or T.driver.UnregisterEvent
  if register then register(T.driver,'PLAYER_TALENT_UPDATE');register(T.driver,'ACTIVE_TALENT_GROUP_CHANGED')end
  T.listeningTriggers=triggers
 end
 active=not not(running.missing or running.procs or priority or cooldowns or triggers)
 if T.listening==active then return end
 local register=active and T.driver.RegisterEvent or T.driver.UnregisterEvent
 if register then for _,event in ipairs(trackerEvents)do register(T.driver,event)end end
 T.listening=active
end
T.driver:SetScript('OnEvent',function(_,event,unit,name,rank,lineID,id,...)
 if event=='PLAYER_LOGIN'then if T.driver.UnregisterEvent then T.driver:UnregisterEvent(event)end;T.loggedIn=true;if not T.ready then T.ApplySettings()end;return end
 if not T.loggedIn then return end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then onAutoProc(name,rank,...)
 elseif event=='PLAYER_TARGET_CHANGED'or event=='UNIT_HEALTH'then
  if T.listeningPriority and (event=='PLAYER_TARGET_CHANGED'or unit=='target'and T.priorityTarget~=priorityTarget())then
   local now=GetTime();scanPriorityDebuffs(now,false);T.Render(now)
  end
 elseif event=='PLAYER_EQUIPMENT_CHANGED'or event=='UNIT_INVENTORY_CHANGED'and unit=='player'then
  if T.listeningWeapons then T.weaponCheckAt=0 end
  if T.listeningEquipment then refreshEquipment();T.Scan(false)end
  if T.listeningWeapons and not T.listeningEquipment then T.Render(GetTime())end
 elseif event=='UNIT_AURA'or event=='UNIT_FLAGS'or event=='UNIT_CONNECTION'then
  if unit=='target'and T.listeningPriority then
   local now=GetTime();scanPriorityDebuffs(now,false);T.Render(now)
  elseif unit=='player'or T.listeningParty and unit and (unit:match('^party[1-4]$')or unit:match('^raid%d+$'))then
   T.Scan(false,UnitIsUnit(unit,'player')and 'player'or unit)
  end
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'then if unit=='player'then T.OnCast(name,id)end
 elseif event=='SPELL_UPDATE_COOLDOWN'then
  local priorityInCombat=T.listeningPriority and InCombatLockdown()
  if T.listeningCooldowns or priorityInCombat then
   local now=GetTime()
   refreshCooldowns()
   if priorityInCombat then
    local cooldownChanged=refreshPrioritySpells(now)
    scanPriorityDebuffs(now,false,not cooldownChanged)
   end
   T.Render(now)
  end
 elseif priorityPowerEvents[event]then
  if unit=='player'and T.listeningPriority and InCombatLockdown()then
   local now=GetTime()
   if scanPriorityDebuffs(now,false,true)then T.Render(now)end
  end
 elseif event=='SPELLS_CHANGED'or event=='PLAYER_TALENT_UPDATE'or event=='ACTIVE_TALENT_GROUP_CHANGED'then
  T.RebuildKnown(true);refreshCooldowns();syncTriggers();T.Scan(true)
 else
  if event=='PLAYER_ENTERING_WORLD'and T.listeningEquipment then refreshEquipment()end
  if event=='PLAYER_ENTERING_WORLD'and T.listeningWeapons then T.weaponCheckAt=0 end
  T.Scan(event=='PLAYER_ENTERING_WORLD')
 end
end)
local apply=M.ApplySettings
M.ApplySettings=function(...)local a,b=apply(...);if M.loggedIn then T.ApplySettings()end;return a,b end
local unlock=M.Unlock
M.Unlock=function(value)unlock(value);if T.ready then T.Render(GetTime())end end
local reset=M.ResetPositions
M.ResetPositions=function(...)local a,b=reset(...);if a~=false then for _,key in ipairs(groupKeys)do local g=T.Settings()[key];g.x,g.y,g.scale=defaults[key].x,defaults[key].y,1 end;if T.ready then T.Render(GetTime())end end;return a,b end
local preview,stop=M.Preview,M.StopPreview
M.Preview=function(value,...)
 if value==false then M.StopPreview();return false end
 local result=preview(value,...);if result~=false then T.Preview()end;return result
end
M.StopPreview=function(...)local result=stop(...);T.StopPreview();return result end
function T.Fail(message)
 T.failed='Aura trackers: '..tostring(message);T.ready=false;T.applying=nil;T.previewUntil,T.previewGroup=nil,nil
 animate(false)
 for _,h in pairs(T.groups)do h:Hide()end
 if T.SyncEvents then T.SyncEvents(false)end
 syncTriggers()
 if E.Print then E.Print(T.failed)end
 return false,T.failed
end
for _,name in ipairs({'ApplySettings','Scan','Render','OnCast'})do
 local native=T[name];T[name]=function(...)local ok,a,b=pcall(native,...);if not ok then return T.Fail(a)end;return a,b end
end
end

end)()

;(function()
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

end)()

;(function()
-- One shared spell-list editor; entry-specific actions live in a compact popup.
do
local E=EpochModsStormscion;local M=E.PlayerAuras;local T=M.Trackers
local A={BuiltinTimers={},flashEnabled=true};T.List=A
local function values(key)if T.defaults[key]and T.defaults[key].items then return T.ClassItems(key)end end
local function selected(key,index)local items=values(key);return items and items[index]end
local function save()return T.ApplySettings()end
function A.GetSettings()return A end
local function displayItem(key,item)
 local entry=T.Copy(item)
 local name,_,icon=GetSpellInfo(entry.id)
 entry.type,entry.name,entry.icon='spell',name,icon
 if key=='triggers'then entry.threshold=T.TriggerThreshold(entry)end
 return entry
end
function A.GetItems(key)
 local result={}
 for i,item in ipairs(values(key)or{})do result[i]=displayItem(key,item)end
 return result
end
function A.FindItem(key,id)
 for i,item in ipairs(values(key)or{})do
  if item.id==id then return i,displayItem(key,item)end
 end
end
function A.ItemName(item)
 return (item.enabled==false and'[off] 'or'')..(item.name or GetSpellInfo(item.id)or tostring(item.id))
  ..(item.threshold and (' · < %d%%'):format(item.threshold)or '')
end
function A.ItemColor(item)return item.color or{1,1,1}end
function A.ItemFlashEnabled(item)return item.flash~=false end
function A.AddSpell(key,id)
 id=tonumber(id);if not id or id<1 or id~=math.floor(id)or not GetSpellInfo(id)then return false,'Enter a spell ID available in this client.'end
 local items=T.Settings()[key].items;if #items>=40 then return false,'Use at most 40 entries per group.'end
 for _,item in ipairs(items)do if item.id==id or GetSpellInfo(item.id)==GetSpellInfo(id)then return false,'That spell or rank is already listed (possibly for another class).'end end
 items[#items+1]={id=id,flash=key~='cooldowns'and key~='priorityDebuffs'and key~='triggers',
  threshold=key=='triggers'and 20 or nil};return save()
end
local function priorityPresetOptions()
 local options={}
 for index,preset in ipairs(T.PriorityPresets())do
  options[#options+1]={value=index,label=preset[1]}
 end
 return options
end
function A.AddPriorityPreset(index)
 local preset=T.PriorityPresets()[index]
 if not preset then return false,'This specialization preset is unavailable.'end
 local group=T.Settings().priorityDebuffs
 local seen,pending={},{}
 for _,item in ipairs(group.items)do
  local name=GetSpellInfo(item.id);if name then seen[name]=true end
 end
 for i=2,#preset do
  local id=preset[i];local name
  if E.SpellRules then name=E.SpellRules.Available(id)else name=GetSpellInfo(id)end
  if name and not seen[name]then
   pending[#pending+1]={id=id,flash=false};seen[name]=true
  end
 end
 if #group.items+#pending>40 then return false,'Use at most 40 entries per group.'end
 for _,item in ipairs(pending)do group.items[#group.items+1]=item end
 if #group.items>0 then group.enabled=true end
 return save()
end
function A.RemoveItem(key,index)
 local item=selected(key,index);if not item then return false,'Entry no longer exists.'end
 local items=T.Settings()[key].items;for i,v in ipairs(items)do if v==item then table.remove(items,i);return save()end end
end
function A.MoveItem(key,index,step)
 if step~=1 and step~=-1 then return false,'Invalid priority move.'end
 local visible=values(key);local a,b=visible[index],visible[index+step];if not a or not b then return false,'Cannot move this entry further.'end
 local items=T.Settings()[key].items;local x,y
 for i,item in ipairs(items)do if item==a then x=i elseif item==b then y=i end end
 items[x],items[y]=items[y],items[x];return save()
end
function A.SetItemFlash(key,index,value)local item=selected(key,index);if not item then return false end;item.flash=not not value;return save()end
function A.SetItemColor(key,index,value)
 local item=selected(key,index);if not item then return false end
 if value then for i=1,3 do if type(value[i])~='number'or value[i]<0 or value[i]>1 then return false,'Invalid color.'end end end
 item.color=value and{value[1],value[2],value[3]}or nil;return save()
end
function A.SetAction(key,index,property,value)
 local item=selected(key,index);if not item then return false,'Entry no longer exists.'end
 local allowed={enabled=true,showIcon=true,castOnly=true,startSound=true,endSound=true,startEmote=true,endEmote=true,threshold=key=='triggers'}
 if not allowed[property]then return false,'Unknown entry option.'end
 if property=='startSound'or property=='endSound'then
  if type(value)~='number'or value~=math.floor(value)or value<0 or value>=#T.SoundOptions then return false,'Invalid sound.'end
 elseif property=='startEmote'or property=='endEmote'then
  if not E.AlertEffects.EmoteLabels[value]then return false,'Invalid emote.'end
 elseif property=='threshold'then
  if type(value)~='number'or value~=math.floor(value)or value<1 or value>100 then return false,'Enter a whole percentage from 1 to 100.'end
 elseif type(value)~='boolean'then return false,'Expected an on/off value.'end
 item[property]=value;return save()
end
function T.ResetGroup(key)
 local defaults=T.GroupDefaults(key)
 if not defaults then return false end
 T.Settings()[key]=defaults;return save()
end
local schema={title='Spell Tracking',noMaster=true,hideActions=true,hidePreview=true,focusSections=true,sections={}}
T.ListFields={}
local modes={'Auto (active spec)','General'}
for _,spec in ipairs(E.SpellRules and E.SpellRules.Specializations()or{})do modes[#modes+1]=spec[1]end
function T.RecommendationSpec()
 local mode=tonumber(T.Settings().recommendationSpec)or 1
 if mode>1 then return mode-2 end
end
local function recommendations()
 return E.ClassRecommendations and E.ClassRecommendations(T.RecommendationSpec())
end
local function addRecommended(group)
 if InCombatLockdown and InCombatLockdown()then return false,'Edit trackers outside combat.'end
 local preset=E.TrackerPreset and E.TrackerPreset(T.RecommendationSpec())
 if not preset then return false,'Class recommendations are unavailable.'end
 local cfg=T.Settings();local items=cfg[group].items
 local sources=preset[group]or{}
 local seen,pending={},{}
 for _,item in ipairs(items)do local name=GetSpellInfo(item.id);if name then seen[name]=true end end
 for _,item in ipairs(sources)do
  local name=GetSpellInfo(item.id)
  if name and not seen[name]then pending[#pending+1]=item;seen[name]=true end
 end
 if #pending==0 then return false,'No new recommendations to add.'end
 if #items+#pending>40 then return false,'Use at most 40 entries per group.'end
 for _,item in ipairs(pending)do items[#items+1]=item end
 if group=='cooldowns'then cfg.cooldownPlacement=3;cfg.cooldowns.initialized=true
 else cfg[group].enabled=true end
 return save()
end
local function addResourceBar()
 if InCombatLockdown and InCombatLockdown()then return false,'Edit Resources outside combat.'end
 local lanes=E.Resources and E.Resources.TimerLanes
 local items=E.ClassResourceItems and E.ClassResourceItems(T.RecommendationSpec())
 if not lanes or not lanes.AddLane or not items or #items==0 then return false,'No supported resource effects for this class.'end
 for _,key in ipairs(lanes.keys)do
  local current=lanes.GetItems(key)
  if current and #current==#items then
   local same=true
   for index,item in ipairs(items)do
    if current[index].id~=item.id or current[index].tag~=item.tag then same=false;break end
   end
   if same then return false,'A bar already tracks those effects.'end
  end
 end
 local side
 for _,direction in ipairs({'left','right'})do
  for _,target in ipairs(lanes.AddTargets(direction))do
   if target.count<target.max then side=direction;break end
  end
  if side then break end
 end
 if not side then return false,'Turn off a bar to make room.'end
 local ok,key=lanes.AddLane(side,nil,8,items)
 if not ok then return ok,key end
 if E.SelectConfigPage then E.SelectConfigPage('resources')end
 if E.OpenResourceDetails then E.OpenResourceDetails('lane',key)end
 return true
end
schema.sections[#schema.sections+1]={id='tracker_class_tools',title='Class & Spec',fields={
 {key='trackers.recommendationSpec',label='Specialization recommendations',type='select',options=modes,default=1},
 {label='Suggested utility',type='readout',readoutHeight=31,readout=function()
  local data=recommendations();local names={}
  for _,id in ipairs(data and (data.utility or data.base.portrait)or{})do
   local name=E.SpellRules and E.SpellRules.Available(id)
   if name then names[#names+1]=name end
  end
  return #names>0 and table.concat(names,', ')or 'Choose a specialization to see its utilities.'
 end},
 {type='action',label='Add missing buff suggestions',method=function()return addRecommended('missing')end},
 {type='action',label='Add buff and proc suggestions',method=function()return addRecommended('procs')end},
 {type='action',label='Add priority debuff suggestions',method=function()return addRecommended('priorityDebuffs')end},
 {type='action',label='Add cooldown suggestions',method=function()return addRecommended('cooldowns')end},
 {type='action',label='Add recommended Resources bar',visible=function()
  return E.ModuleEnabled('resources') and E.Resources and E.Resources.TimerLanes
 end,method=addResourceBar},
 {type='action',label='Add spec utility ring',visible=function()
  local data=recommendations();return data and data.utility and E.RadialRings and E.RadialRings.AddStarterPack
 end,method=function()
  local data=recommendations()
  local ok,message=E.RadialRings.AddStarterPack(data.label..' utility',T.RecommendationSpec())
  if not ok then return ok,message end
  if E.SelectConfigPage then E.SelectConfigPage('rings')end
  return true
 end},
}}
table.insert(schema.sections,1,{id='tracker_effects',title='Tracker effects and alerts',collapsible=false,fields={
 {key='trackers.effect',label='Selected icon effect',type='select',options={'None','Soft pulse','Gold edge'},default=2},
 {key='trackers.sounds',label='Enable configured tracker sounds',type='toggle',default=true},
 {key='trackers.emotes',label='Enable configured tracker emotes',type='toggle',default=true},
 {key='trackers.hideOtherForms',label='Hide cooldowns for other forms or stances',type='toggle',default=false,
  tooltip='Hide cooldown icons for spells that require a different form or stance. Their timers continue while hidden.'},
 {key='trackers.cooldownPlacement',label='Spell cooldown placement',type='select',options={'Off','With procs','Own row'},default=1,
  getDefault=function()return T.CooldownPlacement(T.Settings())end,
  tooltip='Choose where spell cooldowns appear. Switching preserves both spell lists and their positions.'},
 {key='trackers.cooldownThresholdEnabled',label='Only show cooldowns near completion',type='toggle',
  default=T.defaults.cooldownThresholdEnabled,visible=function()return T.CooldownPlacement(T.Settings())>1 end},
 {key='trackers.cooldownThreshold',label='Show below (seconds)',type='range',default=T.defaults.cooldownThreshold,min=1,max=120,step=1,
  visible=function()local cfg=T.Settings();return T.CooldownPlacement(cfg)>1 and cfg.cooldownThresholdEnabled end}}})
for _,key in ipairs({'missing','procs','priorityDebuffs','triggers','cooldowns'})do
 local key=key;local d=T.defaults[key];local prefix='trackers.'..key..'.'
 local cooldown=key=='cooldowns'
 local title=T.GroupLabel(key)
 local section={id='tracker_'..key,title=title,collapsible=false,fields={}}
 if cooldown then section.visible=function()return T.CooldownPlacement(T.Settings())==3 end end
 local function field(name,label,kind,a,b,step,options)
  local f={key=prefix..name,label=label,type=kind or'toggle',default=d[name],min=a,max=b,step=step or 1,options=options};section.fields[#section.fields+1]=f;return f
 end
 if not cooldown then field('enabled',key=='triggers'and'Enable triggers'or'Enable this tracker group')end
 if key=='procs'then
  local extra=field('autoExtraAttacks','Track extra attack procs automatically')
  extra.tooltip='Shows an icon and the number of bonus attacks when the player gains them.'
  local gear=field('autoEquipmentProcs','Track equipment procs automatically')
  gear.tooltip='Shows recognized chance effects from equipped weapons, enchants, armor, and trinkets. Active buffs use their remaining duration.'
 end
 if key~='priorityDebuffs'then field('visibility','Visibility','select',nil,nil,nil,{'Always','Outside combat'})end
 if key=='missing'then
  field('partyCoverage','Show group buff reminders').tooltip='Counts party or raid members who need a tracked buff. Click to buff an eligible player in range outside combat.'
  section.fields[#section.fields+1]={type='action',label='Bind auto-buffs',
   tooltip='Hover a spell in the Auto-buff row and press a key. Delete clears it. Outside combat each press tries that spell, then unbound buffs in tracker order.',
   action=function()
    if InCombatLockdown()then return false,'Bind buffs outside combat.'end
    if not T.BuffBindings()then return false,'Enable the missing buff tracker and add a learned buff first.'end
    return E.Interface.StartQuickBind()
   end}
  field('flashEnabled','Flash missing buffs','toggle')
  field('mainHandEnchant','Remind me to enchant my main hand').tooltip='Show a reminder when your main-hand weapon has no temporary enchant.'
  field('offHandEnchant','Remind me to enchant my off hand').tooltip='Show a reminder when your off-hand weapon has no temporary enchant.'
 end
 section.fields[#section.fields+1]={type='action',label='Arrange '..title:lower(),arrange='tracker_'..key,toolbar=true,
  tooltip='Move the tracker and edit icon size, spacing, growth and other display options on its frame.',
  visible=function()return T.GroupEnabled(T.Settings(),key)end}
 local help=key=='missing'and'Reminders stay visible for learned buffs while shapeshifted. '
  or key=='priorityDebuffs'and'In combat, learned spells appear when their own cooldown is ready, you have enough power, and their debuff is missing from your target. Faerie Fire (Feral) requires Cat, Bear, or Dire Bear Form. '
  or key=='triggers'and'Learned spells show below their target-health threshold. '
  or cooldown and'Learned spells appear dimmed while on cooldown, including while their effects are active. '
  or'Active player buffs from any caster. '
 T.ListFields[key]={type='spelllist',label='Tracked spells',laneKey=key,listAPI=function()return A end,module='auras',
  listHeader='Priority and actions',help=help..(cooldown and'Dots open entry settings.'or'Dots open entry actions. Flash uses the shared icon effect.'),
  noFlash=cooldown,
  presetOptions=key=='priorityDebuffs'and priorityPresetOptions or nil,
  applyPreset=key=='priorityDebuffs'and A.AddPriorityPreset or nil,
  editItem=function(group,index)if E.OpenTrackerActions then E.OpenTrackerActions(group,index)end end}
 if key=='triggers'then
  section.searchText='conditions target health execute kill shot hammer of wrath drain soul shadow word death threshold'
  section.fields[#section.fields+1]=T.ListFields[key]
 else
  section.fields[#section.fields+1]={type='action',label='Edit spells',action=function()
   if E.SpellEffects then return E.SpellEffects.Open(key=='priorityDebuffs'and 2 or 1,nil,nil,key)end
  end}
 end
 section.fields[#section.fields+1]={type='action',label=key=='triggers'and'Reset to class defaults'or'Reset this tracker group',
  tooltip=key=='triggers'and'Replaces your trigger list and layout with the class defaults.'or nil,
  method=function()T.ResetGroup(key)end}
 schema.sections[#schema.sections+1]=section
end
for i,title in ipairs({'Buff: Spells','Debuff: Spells'})do
 local kind=i
 schema.sections[#schema.sections+1]={id='tracker_spells_'..i,title=title,fields={},
  searchText=i==1 and'Spell tracking procs buff reminders resource timer bar aura colors tint strength priority cooldown' or
   'Spell tracking priority debuffs Faerie Fire resource timer bar aura colors tint strength priority cooldown',
  buildContent=function(page)return E.SpellEffects.Build(page,kind)end}
end
for _,section in ipairs(schema.sections)do
 for _,field in ipairs(section.fields)do field.module='auras'end
end
schema.note='Track buffs, procs, missing target debuffs, and spell cooldowns.'
E.CPA.schemas.auraTrackers=schema
end

end)()

;(function()
-- Three opt-in displays share one listener and one pool of timed effects.
local E=EpochModsStormscion
local M,C=E.PlayerAuras,E.CPA
local T={keys={'dots','buffs','cooldowns'},frames={}}
M.CombatTimers=T
local labels={dots='My debuffs',buffs='Enemy buffs',cooldowns='Enemy cooldowns'}
T.labels=labels
local defaults={horizon=1,multiTarget=2,timelineBackground=true,timelineUpwards=false,myBuffs=true,outOfCombat=false,icons=true,time=true,names=1,targets=true,keep=true,texture=1,
 dots={mode=1,schoolColors=true,x=-294,y=86},buffs={mode=1,schoolColors=true,x=294,y=86},cooldowns={mode=1,x=294,y=-78}}
for _,key in ipairs(T.keys)do
 local d=defaults[key]
 d.timelineWidth,d.miniWidth,d.miniSize=320,220,22
 d.width,d.height,d.size,d.scale,d.limit=206,18,31,1,6
end
defaults.minimalTimeline,defaults.timelineAuras=false,1
defaults.pinStyle=1
local function included(key,settings)
 return settings[key].mode~=4 or key=='cooldowns' or
  (key=='dots' and settings.timelineAuras~=2)or(key=='buffs' and settings.timelineAuras~=3)
end
function T.Settings()
 local a=E.Settings('auras')
 a.combatTimers=a.combatTimers or {}
 C.MergeMissing(a.combatTimers,defaults)
 return a.combatTimers
end
local fields={}
local function option(path,label,kind,default,options,tip)
 fields[#fields+1]={module='auras',key='combatTimers.'..path,label=label,type=kind,
  default=default,options=options,menu=kind=='select',tooltip=tip}
end
local descriptions={
 dots='Track your timed debuffs on enemies you target, focus or mouse over. The shortest remaining effects appear first.',
 buffs='Show major defensive and offensive buffs such as Evasion and Ice Block. A visible aura supplies its actual expiration when available.',
 cooldowns='Estimate major abilities and interrupts after an enemy player casts them. Talents and server changes can alter these times. A tilde marks estimates.'}
for _,key in ipairs(T.keys)do
 option(key..'.mode',labels[key],'select',1,{'Off','Timer bars','Icons','Timeline'},descriptions[key])
end
option('outOfCombat','Show outside combat','toggle',false,nil,'Show active timers between fights. Each timeline hides when its last timer ends.')
option('dots.schoolColors','Color my debuffs by spell school','toggle',true,nil,'Tint bars, icon borders and timeline markers by spell school. Unrecognized spells stay purple.')
option('buffs.schoolColors','Color enemy buffs by spell school','toggle',true,nil,'Use spell school colors for enemy buffs. Unrecognized spells stay gold.')
option('minimalTimeline','Minimal timeline','toggle',false,nil,'Use three pins at the start, center and end of the scale. Hover an icon for unit names. Minimal width and icon size are saved separately.')
local upwardsLabel='Grow timeline upwards'
option('timelineUpwards',upwardsLabel,'toggle',false,nil,'Put the scale at the bottom and stack timer rows above it.')
option('pinStyle','Timeline pins','select',1,{'Classic','Broad spear','Lancet','Heavy','Needle'},'Choose the gold and iron markers for both timeline layouts.')
option('timelineAuras','Timeline auras','select',1,{'Both','Buffs','Debuffs'},'Filter active timelines by aura type. Enemy cooldowns, timer bars and standalone icons are unchanged.')
option('myBuffs','Show my major buffs on the timeline','toggle',true,nil,'Show major buffs, bursts of speed such as Dash and Sprint, and enabled spell procs lasting up to 60 seconds. Enable Show outside combat to see them between fights.')
option('timelineBackground','Timeline background','toggle',true,nil,'Shade the time scale with a soft gradient. Turn off for a transparent timeline.')
option('horizon','Timeline span','select',1,{'Automatic','30 seconds','1 minute','3 minutes','5 minutes','10 minutes'},
 'Icons travel left toward Now. Automatic uses one minute for effects and five minutes for cooldowns. Longer timers wait at the far edge.')
option('multiTarget','Multi-target tracking','select',2,{'Current target','Smart grouping','Individual targets'},
 'On your debuff timeline, Smart grouping keeps target and focus separate. Others shows one icon per spell with the target count and earliest expiry. Hover for details.')
option('keep','Keep other timers on target change','toggle',true,nil,'Keep off-target bars, standalone icons, enemy buffs and cooldowns. The debuff timeline uses Multi-target tracking instead.')
option('names','Spell names on bars','select',1,{'Full','Short','Hidden'})
option('targets','Show unit names','toggle',true,nil,'Label each timeline row once on the left. Also show names on bars and below standalone icons.')
option('time','Show remaining time','toggle',true)
option('icons','Show icons beside bars','toggle',true)
option('texture','Bar texture','select',1,C.BarTextureNames)
fields[#fields+1]={type='action',module='auras',label='Arrange timers',toolbar=true,arrange='tracker_combatTimers',
 tooltip='Move each enabled display independently. Click it to adjust scale, dimensions and the number of timers.',
 visible=function()local s=T.Settings();return s.dots.mode>1 or s.buffs.mode>1 or s.cooldowns.mode>1 end}
fields[#fields+1]={type='action',module='auras',label='Share timer layout',action=function()return T.OpenSharing()end,
 tooltip='Copy or import timer positions, sizes and display modes. Preview changes before applying them.'}
local sections=C.schemas.auraTrackers.sections
sections[#sections+1]={id='tracker_combatTimers',title='Combat timers',collapsible=false,fields=fields}

-- Representative rank, base cooldown and optional active duration in seconds.
-- The combat log has no authoritative enemy cooldown or talent information.
local catalog={
 {5277,180,15},{31224,90,5},{13750,180,15},{13877,120,15},{1856,180},{1766,10},{14185,480},
 {871,300,12},{12975,180,20},{1719,300,12},{12292,180,30},{6552,10},{72,12},{23920,10,5},{46924,90,6},
 {642,300,12},{498,180,12},{1022,300,10},{1044,25,6},{31884,180,20},{633,1200},
 {19263,90,5},{3045,300,15},{19574,120,10},{34471,0,10},{23989,180},{34490,20},
 {45438,300,10},{12042,120,15},{12472,180,20},{2139,24},{11958,480},{1953,15},
 {33206,180,8},{10060,120,15},{47788,180,10},{47585,120,6},{15487,45},
 {48792,120,12},{55233,60,10},{48707,45,5},{49039,120,10},{47528,10},{47476,120},
 {30823,60,15},{2825,300,40},{32182,300,40},{57994,6},{16166,180,15},
 {18708,180,15},{47241,180,30},{6789,120},{30283,20},
 {22812,60,12},{5217,30,6},{50334,180,15},{22842,180,10},{29166,180,10},{17116,180,10},
}
local resets={[14185]={[5277]=true,[1856]=true},[11958]={[45438]=true,[12472]=true},
 [23989]={[19263]=true,[3045]=true,[34490]=true}}
local spells,byName,observed,schools={},{},{},{}
local readSpellInfo=E.Client and E.Client.GetSpellInfo or function()end
for _,data in ipairs(catalog)do spells[data[1]]=data end
local function indexSpells()
 if next(byName)then return end
 for _,data in ipairs(catalog)do
  local name,_,art=readSpellInfo(data[1])
  if name then data.art=art;byName[name]=data end
 end
end
local cfg,driver,player,target,focus,editing,inCombat
local function readCombat()
 if UnitAffectingCombat then return C.IsClientFlag(UnitAffectingCombat('player'))end
 return C.IsClientFlag(InCombatLockdown())
end
local watched={dots={},buffs={},cooldowns={},personal={}}
local personalTimeline
local active,counts={},{}
local dirty,nextExpiry,nextMotion,nextText=true,math.huge,math.huge,0
local function remove(key,id)
 if watched[key][id]then watched[key][id]=nil;counts[key]=counts[key]-1;dirty=true end
end
local function put(key,guid,unitName,spell,name,art,duration,expires,estimate,stacks)
 local list=watched[key]
 local id=guid..':'..(key=='personal'and spell or name)
 local entry=list[id]
 if not entry then
  if counts[key]>=64 then
   local oldest
   for k,v in pairs(list)do if not oldest or v.expires<list[oldest].expires then oldest=k end end
   remove(key,oldest)
  end
  entry={guid=guid,name=name,unit=unitName or '?',spell=spell,art=art}
  list[id]=entry;counts[key]=counts[key]+1
 end
 if spell and spell~=entry.spell then entry.spell=spell;dirty=true end
 if art and art~=entry.art then entry.art=art;dirty=true end
 if entry.expires==expires and entry.duration==duration and entry.estimate==estimate and entry.stacks==stacks then return entry end
 entry.duration,entry.expires,entry.estimate,entry.stacks=duration,expires,estimate,stacks
 dirty=true
 driver:Show()
 return entry
end
local units={'target','focus','mouseover'}
local revision=0
-- Resolve ranks by localized name once per settings change, never per frame.
local personalSpells={}
local function includePersonal(id)
 if not id then return end
 personalSpells[id]=true
 local name=readSpellInfo(id)
 if name then personalSpells[name]=true end
end
-- Real player auras only. Do not invent enemy cooldowns for these ranks
-- or require the spellbook's load-on-demand rank database.
local personalRanks={
 1850,9821,33357, -- Dash
 22842,22895,22896, -- Frenzied Regeneration
 5229,61336, -- Enrage, Survival Instincts
 2983,8696,11305, -- Sprint
}
local function indexPersonal()
 wipe(personalSpells)
 for _,id in ipairs(personalRanks)do includePersonal(id)end
 for _,data in ipairs(catalog)do if data[3]then includePersonal(data[1])end end
 local base=E.ClassBaseline and E.ClassBaseline()
 if base and base.major then for _,id in ipairs(base.major)do includePersonal(id)end end
 local trackers=M.Trackers
 if trackers and trackers.ClassItems and trackers.Settings().procs.enabled then
  for _,item in ipairs(trackers.ClassItems('procs'))do
   if item.enabled~=false and not item.castOnly then includePersonal(item.id)end
  end
 end
end
local function scanPlayer()
 if not personalTimeline or not player or not UnitBuff then return end
 revision=revision+1
 local now=GetTime()
 for i=1,40 do
  local name,_,art,count,_,duration,expires,_,_,_,id=UnitBuff('player',i)
  if not name then break end
  -- Use original duration so long buffs never appear in their final minute.
  if duration and duration>0 and duration<=60 and expires and expires>now
   and (personalSpells[id]or personalSpells[name])then
   local entry=put('personal',player,YOU or 'You',id,name,art,duration,expires,false,count)
   entry.personal,entry.seen=true,revision
  end
 end
 for id,v in pairs(watched.personal)do
  if v.seen~=revision then remove('personal',id)end
 end
end
local function scan(unit)
 local guid=UnitGUID(unit)
 if not guid or not C.IsClientFlag(UnitCanAttack('player',unit))then return end
 local now=GetTime()
 revision=revision+1
 for _,key in ipairs(T.keys)do
  if key~='cooldowns'and active[key]then
   local dots=key=='dots'
   local read=UnitBuff
   if dots then read=UnitDebuff end
   if type(read)=='function'then
    for i=1,40 do
     local name,_,art,count,_,duration,expires,caster,_,_,id=read(unit,i)
     if not name then break end
     local data=not dots and (spells[id]or byName[name])
     if dots and (caster=='player'or caster and C.IsClientFlag(UnitIsUnit(caster,'player')))or data and data[3]then
      if expires and expires>now and duration and duration>0 then
       if dots and id then observed[id]=duration end
       put(key,guid,UnitName(unit),id,name,art,duration,expires,false,count).seen=revision
      else
       local previous=watched[key][guid..':'..name]
       if previous then previous.seen=revision end
      end
     end
    end
    for k,v in pairs(watched[key])do
     if v.guid==guid and v.seen~=revision then remove(key,k)end
    end
   end
  end
 end
end
local function clearUnit(guid)
 for key,list in pairs(watched)do
  for id,v in pairs(list)do if v.guid==guid then remove(key,id)end end
 end
end
local function enemyPlayer(flags)
 return flags and bit.band(flags,0x440)==0x440
end
local function noteSchool(id,school)
 if id and id>0 and school and school>0 and schools[id]~=school then
  schools[id]=school;dirty=true;driver:Show()
 end
end
local function combat(_,event,source,sourceName,sourceFlags,dest,destName,destFlags,id,name,school,kind)
 if event=='UNIT_DIED'or event=='UNIT_DESTROYED'then clearUnit(dest);return end
 if not name then return end
 if event=='SPELL_AURA_REMOVED'then
  if not dest then return end
  if active.dots and (source==player or not source)then remove('dots',dest..':'..name)end
  if active.buffs then remove('buffs',dest..':'..name)end
  return
 end
 local cast=event=='SPELL_CAST_SUCCESS'
 if not cast and event~='SPELL_AURA_APPLIED'and event~='SPELL_AURA_REFRESH'then return end
 if not cast and active.dots and source==player and kind=='DEBUFF'and dest then
  noteSchool(id,school)
  if not observed[id]then return end
  -- Off-target refreshes have no duration in the log. Use only a duration
  -- previously seen for this exact rank, until a unit scan can correct it.
  local known=watched.dots[dest..':'..name]
  local now=GetTime()
  if not known or known.estimate or known.expires-now<known.duration-.3 then
   local _,_,art=readSpellInfo(id)
   put('dots',dest,destName,id,name,art,observed[id],now+observed[id],true)
  end
  return
 end
 local data=spells[id]or byName[name]
 if not data then return end
 local now=GetTime()
 if cast and active.cooldowns and source and enemyPlayer(sourceFlags)then
  local reset=resets[data[1]]
  if reset then
   for timerID,entry in pairs(watched.cooldowns)do
    local tracked=spells[entry.spell]or byName[entry.name]
    if entry.guid==source and tracked and reset[tracked[1]]then remove('cooldowns',timerID)end
   end
  end
  if data[2]>0 then put('cooldowns',source,sourceName,id,name,data.art,data[2],now+data[2],true)end
 elseif not cast and active.buffs and dest and data[3]and kind=='BUFF'and enemyPlayer(destFlags)then
  local known=watched.buffs[dest..':'..name]
  if not known or known.estimate then put('buffs',dest,destName,id,name,data.art,data[3],now+data[3],true)end
  noteSchool(id,school)
 end
end

local colors={dots={.52,.32,.74},buffs={.79,.48,.14},cooldowns={.23,.53,.73},personal={.31,.80,.57}}
local samples={dots={{172,18,13},{980,24,8},{348,15,4}},buffs={{5277,15,9},{45438,10,3}},cooldowns={{1766,10,6},{5277,180,87},{1856,180,123}}}
local function short(name)
 local initials=name:gsub('(%S+)%s*',function(word)return word:match('^.[\128-\191]*')end)
 return #initials>1 and name:find(' ')and initials or name
end
local function title(v,settings)
 local spell=settings.names==1 and v.name or settings.names==2 and short(v.name)or ''
 if v.stacks and v.stacks>1 then spell=spell..' ×'..v.stacks end
 if settings.targets then return spell==''and v.unit or spell..' · '..v.unit end
 return spell
end
local rim={edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1}
local function tooltip(row)
 local v=row.entry
 if not v then return end
 if not GameTooltip:IsOwned(row)then GameTooltip:SetOwner(row,'ANCHOR_RIGHT')end
 GameTooltip:SetText(v.name,1,.82,.25)
 if v.members then
  local now=GetTime()
  for _,member in ipairs(v.members)do
   local left=member.remaining or member.expires-now
   if left>0 then
    GameTooltip:AddDoubleLine(member.unit,(member.estimate and '~'or '')..M.FormatDuration(left),1,1,1,1,.82,.25)
   end
  end
 else GameTooltip:AddLine(v.unit,1,1,1)end
 if v.estimate then GameTooltip:AddLine('Estimated from the observed spell.',.7,.8,.9)end
 GameTooltip:Show()
end
local function newRow(f)
 local r=CreateFrame('Frame',nil,f)
 r:SetBackdrop(rim)
 local bar=CreateFrame('StatusBar',nil,r);r.bar=bar
 bar:SetMinMaxValues(0,1)
 local back=bar:CreateTexture(nil,'BACKGROUND')
 back:SetAllPoints(bar);back:SetTexture(.035,.04,.055,.87)
 local icon=r:CreateTexture(nil,'ARTWORK');r.icon=icon
 icon:SetTexCoord(.07,.93,.07,.93)
 local swipe=CreateFrame('Cooldown',nil,r,'CooldownFrameTemplate');r.swipe=swipe
 swipe:SetAllPoints(icon);swipe:EnableMouse(false);swipe.noCooldownCount=true
 if swipe.SetDrawEdge then swipe:SetDrawEdge(false)end
 local overlay=CreateFrame('Frame',nil,r);overlay:SetAllPoints(r)
 overlay:SetFrameLevel(swipe:GetFrameLevel()+2)
 for _,key in ipairs({'title','time'})do
  local text=overlay:CreateFontString(nil,'OVERLAY')
  text:SetWordWrap(false);r[key]=text
 end
 r.overlay=overlay
 r:SetScript('OnEnter',tooltip)
 local function clear(self)if GameTooltip:IsOwned(self)then GameTooltip:Hide()end end
 r:SetScript('OnLeave',clear);r:SetScript('OnHide',clear)
 return r
end
local spans={0,30,60,180,300,600}
local marks={0,3,10,20,30,60,120,180,300,600}
local amber={.96,.75,.46}
local function axisX(axis,seconds)
 return axis.pad+axis.factor*math.log(1+math.min(seconds,axis.span)/3)
end
local function stripe(parent,layer)
 local t=parent:CreateTexture(nil,layer)
 t:SetTexture(1,1,1,1)
 return t
end
-- Reuse the same dark metal T and gold inlay on both timeline scales.
local function stylePin(texture,style,up)
 if texture.stormPinStyle==style and texture.stormPinUp==up then return end
 if texture.stormPinStyle~=style then
  texture:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\TimelinePin]]..style..'.tga')
 end
 texture:SetTexCoord(0,1,up and 1 or 0,up and 0 or 1)
 texture.stormPinStyle,texture.stormPinUp=style,up
end
local function scalePin(axis,index)
 local pin=CreateFrame('Frame',nil,axis)
 local height=index==2 and 6 or 7
 pin:SetSize(height*.72,height)
 pin.art=pin:CreateTexture(nil,'ARTWORK')
 pin.art:SetAllPoints(pin)
 return pin
end
local function prepareAxis(f,key,g,settings,tint)
 local a=f.axis
 if not a then
  a=CreateFrame('Frame',nil,f);f.axis=a
  a.ticks={};a.labels={};a.lanes={};a.ordered={}
  -- Fade the tinted backing to transparent at both ends of the scale.
  a.shade={}
  for i=1,2 do
   local bg=stripe(a,'BACKGROUND');a.shade[i]=bg
   bg:SetTexture([[Interface\Buttons\WHITE8X8]])
   if i==1 then
    bg:SetPoint('TOPLEFT',a,'TOPLEFT');bg:SetPoint('BOTTOMRIGHT',a,'BOTTOM')
   else
    bg:SetPoint('TOPLEFT',a,'TOP');bg:SetPoint('BOTTOMRIGHT',a,'BOTTOMRIGHT')
   end
  end
  a.line=stripe(a,'ARTWORK');a.line:SetHeight(2)
  a.line:SetVertexColor(.51,.60,.69,.68)
  a.hot=stripe(a,'OVERLAY');a.hot:SetHeight(2)
  a.hot:SetTexture([[Interface\Buttons\WHITE8X8]])
  a.hot:SetGradientAlpha('HORIZONTAL',amber[1],amber[2],amber[3],.94,amber[1],amber[2],amber[3],0)
 end
 a.span=spans[settings.horizon]or 0
 if a.span==0 then a.span=key=='cooldowns'and 300 or 60 end
 local mini=settings.minimalTimeline
 local up=settings.timelineUpwards==true
 local edge=up and 'BOTTOM'or 'TOP'
 local opposite=up and 'TOP'or 'BOTTOM'
 local direction=up and 1 or -1
 if a.up~=up then
  a:ClearAllPoints();a:SetPoint(edge..'LEFT',f,edge..'LEFT',0,0)
  a.up=up
 end
 local width=mini and g.miniWidth or g.timelineWidth
 local size=mini and g.miniSize or g.size
 local margin=math.max(mini and 11 or 16,math.ceil(size/2))
 a.gutter=not mini and settings.targets and math.min(94,math.floor(width*.25))or 0
 a.pad=margin+a.gutter
 local length=width-a.pad-margin
 a.factor=length/math.log(1+a.span/3)
 a:SetSize(width,mini and 14 or 23)
 a:Show()
 a.size=size;a.pitch=size+(mini and 2 or 5)
 a.start=mini and 16 or 27
 a.depth=nil
 local style=math.max(1,math.min(5,math.floor(tonumber(settings.pinStyle)or 1)))
 if mini then
  a.line:Hide();a.hot:Hide()
  for _,bg in ipairs(a.shade)do bg:Hide()end
  for i,tick in pairs(a.ticks)do tick:Hide();a.labels[i]:Hide()end
  a.pins=a.pins or {}
  for i=1,3 do
   local pin=a.pins[i]or scalePin(a,i)
   a.pins[i]=pin
   stylePin(pin.art,style,up)
   pin:SetScale(math.min(1.5,math.max(1,1/(g.scale or 1))))
   pin:SetPoint('CENTER',a,'LEFT',(a.pad+(i-1)*length/2)/pin:GetScale(),0)
   pin:Show()
  end
  return
 end
 if a.pins then for _,pin in ipairs(a.pins)do pin:Hide()end end
 a.line:Show();a.hot:Show()
 if a.tint~=tint then
  a.tint=tint
  local r,g,b=.024+tint[1]*.10,.035+tint[2]*.10,.055+tint[3]*.12
  a.shade[1]:SetGradientAlpha('HORIZONTAL',r,g,b,0,r,g,b,.76)
  a.shade[2]:SetGradientAlpha('HORIZONTAL',r,g,b,.76,r,g,b,0)
 end
 for _,bg in ipairs(a.shade)do if settings.timelineBackground then bg:Show()else bg:Hide()end end
 a.line:ClearAllPoints();a.line:SetPoint(edge..'LEFT',a,edge..'LEFT',a.pad,direction*17)
 a.line:SetWidth(length)
 a.hot:SetPoint('LEFT',a.line,'LEFT',0,0);a.hot:SetWidth(axisX(a,3)-a.pad)
 -- Reserve space for both endpoints even on narrow timelines.
 local spacing=math.max(46,math.ceil(34/(g.scale or 1)))
 local last=-spacing
 for i,seconds in ipairs(marks)do
  local tick=a.ticks[i]
  local x=axisX(a,seconds)
  if seconds==0 or seconds==a.span or seconds<a.span and x-last>=spacing and x<=a.pad+length-spacing then
   if not tick then
    tick=stripe(a,'OVERLAY');a.ticks[i]=tick
    local text=a:CreateFontString(nil,'OVERLAY');a.labels[i]=text
    C.Font(text,10,'OUTLINE')
    text:SetText(seconds==0 and 'Now'or seconds<60 and seconds..'s'or (seconds/60)..'m')
    if seconds<=3 then text:SetTextColor(unpack(amber))
    else text:SetTextColor(.80,.84,.88)end
   end
   local endpoint=seconds==0 or seconds==a.span
   stylePin(tick,style,up)
   tick:SetSize(endpoint and 4 or 3.5,endpoint and 5 or 4)
   tick:ClearAllPoints();tick:SetPoint(edge,a,edge..'LEFT',x,direction*17);tick:Show()
   local text=a.labels[i]
   text:ClearAllPoints();text:SetPoint(opposite,tick,edge,0,-direction);text:Show()
   last=x
  elseif tick then tick:Hide();a.labels[i]:Hide()end
 end
end
local function byTime(a,b)
 local x,y=a.remaining or a.expires,b.remaining or b.expires
 if x~=y then return x<y end
 if a.guid~=b.guid then return a.guid<b.guid end
 return a.name<b.name
end
local function byUnit(a,b)
 if a.guid==b.guid then return byTime(a,b)end
 if a.personal or b.personal then return a.personal==true end
 if a.guid==target then return true end
 if b.guid==target then return false end
 if a.guid==focus then return true end
 if b.guid==focus then return false end
 return a.guid<b.guid
end
-- The list arrives in expiry order. Collapse before applying the icon limit
-- so a single AoE cannot displace the current target's timers.
local function groupDebuffs(f,list,mode,preview)
 local current=preview and 'A'or target
 local focused=not preview and focus
 local pools=f.debuffGroups
 if not pools then pools={{},{},{},{},bySpell={}};f.debuffGroups=pools end
 for i=1,4 do wipe(pools[i])end
 for _,group in pairs(pools.bySpell)do wipe(group.members)end
 for _,v in ipairs(list)do
  local rank=v.personal and 2 or v.guid==current and 1 or v.guid==focused and 3 or 4
  if rank<=2 or mode~=1 then
   if rank==4 and mode==2 then
    local group=pools.bySpell[v.name]
    if not group then
     group={guid='others',unit='Others',name=v.name,members={}}
     pools.bySpell[v.name]=group
    end
    local members=group.members
    if #members==0 then
     group.spell,group.art,group.duration=v.spell,v.art,v.duration
     group.remaining,group.expires,group.estimate=v.remaining,v.expires,v.estimate
     pools[4][#pools[4]+1]=group
    end
    members[#members+1]=v
   else
    local bucket=pools[rank];bucket[#bucket+1]=v
   end
  end
 end
 for spell,group in pairs(pools.bySpell)do if #group.members==0 then pools.bySpell[spell]=nil end end
 wipe(list)
 for i=1,4 do for _,v in ipairs(pools[i])do list[#list+1]=v end end
end
local function layout(f,key,settings,list,preview,now)
 local g=settings[key]
 local bars=g.mode==2
 f.timeline=g.mode==4
 if f.timeline and key=='dots'then groupDebuffs(f,list,settings.multiTarget,preview)end
 if #list==0 and not(preview and f.timeline)then f.count=0;f:Hide();return end
 local mini=f.timeline and settings.minimalTimeline
 local size=bars and g.height or mini and g.miniSize or g.size
 local width=bars and g.width or size
 local n=math.min(#list,g.limit)
 local tint=colors[key]
 local step=bars and size+3 or width+4
 local height=bars and n*step-3 or size+(settings.targets and 13 or 0)
 if f.timeline then
  prepareAxis(f,key,g,settings,tint)
  -- Unit order on screen is independent of priority at the display limit.
  local ordered=f.axis.ordered
  wipe(ordered)
  for i=1,n do ordered[i]=list[i]end
  table.sort(ordered,mini and byTime or byUnit)
  list=ordered
  f:SetWidth(f.axis:GetWidth())
 else
  if f.axis then f.axis:Hide()end
  f:SetSize(bars and width or n*step-4,height)
 end
 f:SetAlpha(preview and g.hidden and .45 or 1)
 for i=1,n do
  local v=list[i]
  -- A refreshed or re-sorted spell keeps its transition, even if its row changes.
  if not preview and not v.appeared then v.appeared=now end
  local tint=v.personal and colors.personal or g.schoolColors and E.SpellSchoolTint(schools[v.spell]or E.SpellStyle(v.spell))or colors[key]
  local r=f.rows[i]or newRow(f);f.rows[i]=r
  if v.members and #v.members>1 then
   if not r.quantity then
    r.quantity=r.overlay:CreateFontString(nil,'OVERLAY')
    r.quantity:SetPoint('BOTTOMRIGHT',r,'BOTTOMRIGHT',1,-1)
   end
   C.Font(r.quantity,math.max(9,math.min(12,math.floor(size*.34))),'OUTLINE')
   r.quantity:SetText('×'..#v.members);r.quantity:Show()
  elseif r.quantity then r.quantity:Hide()end
  r.tint=tint;r.entry=v;r:EnableMouse(not preview)
  r:SetSize(width,size)
  r:ClearAllPoints();r.x=nil;r.lane=nil;r.urgent=nil
  if f.timeline then
   if not r.stem then
    r.stem=stripe(r,'BACKGROUND');r.stem:SetWidth(1)
   end
   r.firstUnit=not mini and (i==1 or list[i-1].guid~=v.guid)
   if mini then r.stem:Hide()
   else
    r.stem:ClearAllPoints()
    if f.axis.up then r.stem:SetPoint('TOP',r,'BOTTOM',0,0)
    else r.stem:SetPoint('BOTTOM',r,'TOP',0,0)end
    r.stem:SetVertexColor(tint[1],tint[2],tint[3],.78);r.stem:Show()
   end
  else
   if r.stem then r.stem:Hide()end
   r:SetPoint('TOPLEFT',f,'TOPLEFT',bars and 0 or (i-1)*step,bars and -(i-1)*step or 0)
  end
  r:SetBackdropBorderColor(tint[1],tint[2],tint[3],.96)
  local icon=r.icon
  icon:SetSize(size-2,size-2);icon:SetPoint('TOPLEFT',r,'TOPLEFT',1,-1)
  icon:SetTexture(v.art or [[Interface\Icons\INV_Misc_QuestionMark]])
  if not bars or settings.icons then icon:Show()else icon:Hide()end
  local time,label=r.time,r.title
  time:ClearAllPoints();label:ClearAllPoints()
  local font=math.max(9,math.min(13,math.floor(size*.62)))
  C.Font(label,bars and font or 9,'OUTLINE')
  C.Font(time,bars and font or math.max(9,math.min(12,math.floor(size*.37))),'OUTLINE')
  if bars then
   local inset=settings.icons and size or 1
   r.bar:ClearAllPoints();r.bar:SetPoint('TOPLEFT',r,'TOPLEFT',inset,-1)
   r.bar:SetPoint('BOTTOMRIGHT',r,'BOTTOMRIGHT',-1,1)
   r.bar:SetStatusBarTexture(C.ResolveBarTexture(settings.texture))
   r.bar:SetStatusBarColor(unpack(tint));r.bar:Show();r.swipe:Hide()
   time:SetPoint('RIGHT',r,'RIGHT',-5,0)
   label:SetPoint('LEFT',r,'LEFT',inset+5,0);label:SetJustifyH('LEFT')
   local available=width-inset-(settings.time and 50 or 10)
   local text=title(v,settings)
   label:SetWidth(available)
   label:SetText(E.FitUnitName and E.FitUnitName(label,text,available)or text)
  else
   r.bar:Hide()
   if not preview and not f.timeline then
    r.swipe:SetCooldown(v.expires-v.duration,v.duration);r.swipe:Show()
   else r.swipe:Hide()end
   time:SetPoint('CENTER',r,'CENTER',0,0)
   if f.timeline then
    label:SetText('')
    if settings.targets and r.firstUnit then
     C.Font(label,11,'OUTLINE');label:SetJustifyH('RIGHT')
     label:SetWidth(f.axis.gutter-5);label:SetWordWrap(false)
     label:SetText(E.FitUnitName and E.FitUnitName(label,v.unit,f.axis.gutter-5)or v.unit)
    end
   else
    label:SetPoint('TOP',r,'BOTTOM',0,-1);label:SetJustifyH('CENTER')
    label:SetWidth(width+2)
    label:SetText(settings.targets and (E.FitUnitName and E.FitUnitName(label,v.unit,width+2)or v.unit)or '')
   end
  end
  if settings.time then time:Show()else time:Hide()end
  if GameTooltip:IsOwned(r)then
   if preview then GameTooltip:Hide()else tooltip(r)end
  end
  r.last=nil;r:Show()
 end
 for i=n+1,#f.rows do
  local r=f.rows[i]
  if GameTooltip:IsOwned(r)then GameTooltip:Hide()end
  if r.stem then r.stem:Hide()end
  r.entry=nil;r:Hide()
 end
 f.count=n;f:Show()
end
local fadeIn,fadeOut=.14,.22
local function updateRows(f,settings,now)
 local a=f.timeline and f.axis
 local edge=a and a.up and 'BOTTOM'or 'TOP'
 local direction=a and a.up and 1 or -1
 local depth,opacity,firstLane=0,0,1
 local animate=not (E.ReducedMotion and E.ReducedMotion())
 f.nextFade=math.huge
 if a then wipe(a.lanes)end
 for i=1,f.count do
  local row=f.rows[i];local v=row.entry
  local left=v.remaining or math.max(0,v.expires-now)
  local alpha=1
  if animate and v.appeared and not v.remaining then
   local progress=math.min(1,(now-v.appeared)/fadeIn,left/fadeOut)
   if progress<1 then
    progress=math.max(0,progress)
    alpha=progress*progress*(3-2*progress)
    f.nextFade=now
   else f.nextFade=math.min(f.nextFade,v.expires-fadeOut)end
  end
  if row.opacity~=alpha then row:SetAlpha(alpha);row.opacity=alpha end
  if alpha>opacity then opacity=alpha end
  if a then
   if row.firstUnit then firstLane=depth+1 end
   local x,lane=axisX(a,left),firstLane
   while a.lanes[lane] and x-a.lanes[lane]<a.size+4 do lane=lane+1 end
   a.lanes[lane]=x;depth=math.max(depth,lane)
   if row.lane~=lane or math.abs(row.x-x)>=.1 then
    local y=a.start+(lane-1)*a.pitch
    row:SetPoint(edge,f,edge..'LEFT',x,direction*y)
    if row.lane~=lane then
     if not settings.minimalTimeline then row.stem:SetHeight(lane==1 and 7 or 4)end
     if row.firstUnit and settings.targets then
      row.title:SetPoint('RIGHT',f,edge..'LEFT',a.gutter-5,direction*(y+a.size/2))
     end
    end
    row.x,row.lane=x,lane
   end
   if row.urgent~=(left<=3)then
    row.urgent=left<=3
    if row.urgent then row:SetBackdropBorderColor(unpack(amber))
    else row:SetBackdropBorderColor(unpack(row.tint))end
   end
  end
  if row.bar:IsShown()then row.bar:SetValue(left/v.duration)end
  if v.members and row.tooltipSecond~=math.floor(now)then
   row.tooltipSecond=math.floor(now)
   if GameTooltip:IsOwned(row)then tooltip(row)end
  end
  if settings.time and row.last~=math.ceil(left)then
   row.last=math.ceil(left)
   row.time:SetText((v.estimate and '~'or '')..M.FormatDuration(left))
   if left<=3 then row.time:SetTextColor(unpack(amber))else row.time:SetTextColor(1,1,1)end
  end
 end
 if a and f.count==0 then opacity=.5 end
 if a and a.opacity~=opacity then a:SetAlpha(opacity);a.opacity=opacity end
 if a and depth~=a.depth then a.depth=depth;f:SetHeight(depth==0 and a:GetHeight()or a.start+depth*a.pitch)end
end
local function frame(key,parent)
 local f=CreateFrame('Frame',nil,parent or UIParent)
 f.rows={};f.list={}
 if not parent then
  f:SetClampedToScreen(true);T.frames[key]=f
 end
 return f
end
local function sample(f,key,settings)
 wipe(f.list)
 for i,item in ipairs(samples[key])do
  local name,_,art=readSpellInfo(item[1])
  f.list[i]={guid=i==1 and 'A'or 'B',spell=item[1],name=name or 'Spell',unit=i==1 and 'Vale'or 'Nyx',art=art,duration=item[2],remaining=item[3],estimate=key=='cooldowns'}
 end
 if settings[key].mode==4 then
  if not included(key,settings)then wipe(f.list)
  elseif key=='dots'and settings.multiTarget==2 then
   local other=f.list[2]
   f.list[#f.list+1]={guid='C',unit='Ash',spell=other.spell,name=other.name,art=other.art,duration=other.duration,remaining=11}
  end
  if settings.myBuffs and key==personalTimeline then
   local name,_,art=readSpellInfo(22812)
   f.list[#f.list+1]={guid='self',spell=22812,name=name or 'Barkskin',unit=YOU or 'You',art=art,duration=12,remaining=6,personal=true}
  end
  table.sort(f.list,byTime)
 end
 layout(f,key,settings,f.list,true);updateRows(f,settings,0)
end
function T.Embedded(view)
 local s=T.Settings()
 local key
 for _,k in ipairs(T.keys)do
  if s[k].mode==4 then key=k;break end
  if not key and s[k].mode>1 then key=k end
 end
 key=key or 'dots'
 local f=view.timerSample or frame(key,view);view.timerSample=f
 if s[key].mode==1 then s=C.Copy(s);s[key].mode=2 end
 sample(f,key,s)
 f:SetScale(math.min(1.3,(view:GetWidth()-20)/f:GetWidth(),(view:GetHeight()-26)/f:GetHeight()))
 f:SetPoint('CENTER',view,'CENTER',0,-5)
 return labels[key]
end
local function earlier(a,b)
 if a.guid~=b.guid then
  if a.guid==target then return true end
  if b.guid==target then return false end
 end
 if a.expires~=b.expires then return a.expires<b.expires end
 if a.guid~=b.guid then return a.guid<b.guid end
 return a.name<b.name
end
local function render(now)
 local more=false
 local visible=inCombat or cfg.outOfCombat
 nextMotion=math.huge
 for _,key in ipairs(T.keys)do
  local g=cfg[key]
  local f=T.frames[key]
  local preview=editing and g.mode>1
  local personal=key==personalTimeline and counts.personal>0
  if dirty and (preview or visible and (active[key]and counts[key]>0 or personal))then
   f=f or frame(key)
   if not f.stormLayoutDragging then
    local origin=g.mode==4 and cfg.timelineUpwards==true and 'BOTTOMLEFT'or 'TOPLEFT'
    f:SetScale(g.scale);f:ClearAllPoints();f:SetPoint(origin,UIParent,'CENTER',g.x/g.scale,g.y/g.scale)
   end
   if preview then sample(f,key,cfg)
   else
    wipe(f.list)
    for _,v in pairs(watched[key])do
     if key=='dots'and g.mode==4 or cfg.keep or v.guid==target then f.list[#f.list+1]=v end
    end
    if personal then
     for _,v in pairs(watched.personal)do f.list[#f.list+1]=v end
    end
    if #f.list>0 then table.sort(f.list,g.mode==4 and byTime or earlier);layout(f,key,cfg,f.list,false,now)
    else f:Hide()end
   end
  elseif dirty and f then f:Hide()end
  if not preview and f and f:IsShown()then
   updateRows(f,cfg,now)
   if f.count>0 then nextMotion=math.min(nextMotion,g.mode==3 and f.nextFade or now)end
  end
  if counts[key]>0 or personal then more=true end
 end
 dirty=false
 if visible and more and not editing then driver:Show()else driver:Hide()end
end
local function tick()
 local now=GetTime()
 -- Run motion at frame rate. Only revisit the full cache when an effect
 -- changes or expires, including timers hidden by the display limit.
 if dirty or now>=nextExpiry then
  nextExpiry=math.huge
  for key,list in pairs(watched)do
   for id,v in pairs(list)do
    if v.expires<=now then remove(key,id)
    elseif v.expires<nextExpiry then nextExpiry=v.expires end
   end
  end
  render(now)
  nextText=now+.08
  return
 end
 if editing or now<nextMotion and now<nextText then return end
 local textDue=now>=nextText
 nextMotion=math.huge
 for _,key in ipairs(T.keys)do
  local f=T.frames[key]
  if f and f:IsShown()and f.count>0 then
   local icons=cfg[key].mode==3
   if not icons or now>=f.nextFade or textDue and cfg.time then updateRows(f,cfg,now)end
   nextMotion=math.min(nextMotion,icons and f.nextFade or now)
  end
 end
 if textDue then nextText=now+.08 end
end
local function clear()
 wipe(observed)
 wipe(schools)
 for key,list in pairs(watched)do wipe(list);counts[key]=0 end
 dirty=true
end
local function event(_,kind,unit,...)
 if kind=='COMBAT_LOG_EVENT_UNFILTERED'then combat(unit,...)return end
 if kind=='UNIT_AURA'and unit=='player'then
  if personalTimeline then scanPlayer();if dirty then driver:Show()end end
  return
 end
 if kind=='UNIT_AURA'and unit~='target'and unit~='focus'and unit~='mouseover'then return end
 if kind=='PLAYER_ENTERING_WORLD'then clear();inCombat=readCombat()
 elseif kind=='PLAYER_REGEN_DISABLED'or kind=='PLAYER_REGEN_ENABLED'then
  inCombat=kind=='PLAYER_REGEN_DISABLED'
  dirty=true
 end
 local previous,oldFocus=target,focus
 target=UnitGUID('target');focus=UnitGUID('focus')
 if kind=='PLAYER_ENTERING_WORLD'or kind=='PLAYER_REGEN_DISABLED'or kind=='PLAYER_REGEN_ENABLED'then
  player=UnitGUID('player');scanPlayer()
 end
 if active.dots or active.buffs then
  if kind=='UNIT_AURA'then scan(unit)
  elseif kind=='PLAYER_TARGET_CHANGED'then scan('target')
  elseif kind=='PLAYER_FOCUS_CHANGED'then scan('focus')
  elseif kind=='UPDATE_MOUSEOVER_UNIT'then scan('mouseover')
  else for _,token in ipairs(units)do scan(token)end end
 end
 if dirty or previous~=target or oldFocus~=focus then dirty=true;driver:Show()end
end
function T.Apply()
 cfg=T.Settings()
 inCombat=readCombat()
 local enabled=E.ModuleEnabled('auras')
 local any=false
 personalTimeline=nil
 for _,key in ipairs(T.keys)do
  local g=cfg[key]
  local shown=enabled and g.mode>1 and not g.hidden
  active[key]=shown and included(key,cfg)
  if shown and cfg.myBuffs and cfg.timelineAuras~=3 and g.mode==4 then personalTimeline=personalTimeline or key end
  if active[key]then any=true else wipe(watched[key]);counts[key]=0 end
  counts[key]=counts[key]or 0
 end
 if not personalTimeline then wipe(watched.personal)end
 counts.personal=personalTimeline and counts.personal or 0
 if driver then driver:UnregisterAllEvents()end
 if not any and not personalTimeline and not editing then
  if driver then clear();render(GetTime())end
  return
 end
 if not driver then
  driver=CreateFrame('Frame');driver:SetScript('OnEvent',event);driver:SetScript('OnUpdate',tick)
 end
 if active.buffs or active.cooldowns then indexSpells()end
 if personalTimeline then indexPersonal()end
 if not active.dots then wipe(observed)end
 player=UnitGUID('player');target=UnitGUID('target');focus=UnitGUID('focus')
 if any or personalTimeline then
  driver:RegisterEvent('PLAYER_REGEN_DISABLED');driver:RegisterEvent('PLAYER_REGEN_ENABLED')
  if any then driver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')end
  driver:RegisterEvent('PLAYER_ENTERING_WORLD')
  driver:RegisterEvent('PLAYER_TARGET_CHANGED')
  if active.dots or active.buffs or personalTimeline then driver:RegisterEvent('UNIT_AURA')end
  scanPlayer()
  if active.dots or active.buffs then
   driver:RegisterEvent('PLAYER_FOCUS_CHANGED');driver:RegisterEvent('UPDATE_MOUSEOVER_UNIT')
   for _,unit in ipairs(units)do scan(unit)end
  end
 end
 dirty=true;tick(driver,0)
end
function T.Preview(value)
 if not value and not editing then return end
 editing=value;T.Apply()
end

end)()

;(function()
-- Fixed-width schema in display order. Positions are ten-thousandths of screen size.
local E=EpochModsStormscion
local T=E.PlayerAuras.CombatTimers
local fields={{'mode',1,4},{'width',110,420},{'height',14,32},{'size',22,64},
 {'timelineWidth',200,640},{'scale',50,200},{'limit',1,16},{'x',-5000,5000},{'y',-5000,5000}}
local modes={'Off','Bars','Icons','Timeline'}
local function factor(k)
 if k=='scale'then return 100 end
 if k=='x'then return 10000/UIParent:GetWidth()end
 if k=='y'then return 10000/UIParent:GetHeight()end
 return 1
end
function T.ExportLayout()
 local cfg,out=T.Settings(),{'SUI1'}
 for _,key in ipairs(T.keys)do
  for _,field in ipairs(fields)do
   local k=field[1]
   local n=math.floor(cfg[key][k]*factor(k)+.5)
   out[#out+1]=math.max(field[2],math.min(field[3],n))
  end
 end
 return table.concat(out,':')
end
function T.ParseLayout(code)
 if type(code)~='string'or #code>180 or code:sub(1,5)~='SUI1:'then return end
 local nextNumber=code:sub(6):gmatch('[^:]+')
 if code:find('::',1,true)or code:sub(-1)==':'then return end
 local result,summary={},{}
 for _,key in ipairs(T.keys)do
  local group={}
  for _,field in ipairs(fields)do
   local token=nextNumber()
   local n=token and token:match('^%-?%d+$')and tonumber(token)
   if not n or n<field[2]or n>field[3]then return end
   group[field[1]]=n/factor(field[1])
  end
  local w,h=UIParent:GetWidth()/2,UIParent:GetHeight()/2
  local width=group.mode==4 and group.timelineWidth or group.mode==3 and group.size or group.width
  group.x=math.max(-w,math.min(w-width*group.scale,group.x))
  group.y=math.min(h,math.max(-h+group.size*group.scale,group.y))
  result[key]=group
  summary[#summary+1]=('%s     %s     %d%%     %d max'):format(T.labels[key],modes[group.mode],math.floor(group.scale*100+.5),group.limit)
 end
 if nextNumber()then return end
 return result,table.concat(summary,'\n')
end
local undo,window
local function profile()return E.Profiles and E.Profiles.activeName end
local function snapshot(cfg)
 local data={}
 for _,key in ipairs(T.keys)do
  data[key]={}
  for _,field in ipairs(fields)do data[key][field[1]]=cfg[key][field[1]]end
 end
 return data
end
function T.ChangeLayout(code,revert)
 if InCombatLockdown and InCombatLockdown()or E.Setup and E.Setup.active then return false,'Finish combat or setup first.'end
 local cfg=T.Settings()
 local data
 if revert then
  if not undo or undo.owner~=cfg or undo.profile~=profile() then return false,'No import to undo for this profile.'end
  data=undo.before
 else
  data=T.ParseLayout(code)
  if not data then return false,'Invalid timer layout.'end
  undo={profile=profile(),owner=cfg,before=snapshot(cfg)}
 end
 for _,key in ipairs(T.keys)do
  for k,v in pairs(data[key])do
   if not revert or cfg[key][k]==undo.applied[key][k]then cfg[key][k]=v end
  end
 end
 if revert then undo=nil else undo.applied=snapshot(cfg)end
 T.Apply()
 local f=E.configWindow
 local page=f and f.pages[f.selectedTab]
 if page and page.refresh then page.refresh()end
 return true
end
function T.OpenSharing()
 local W=E.ConfigWidgets
 if not window then
  local f=CreateFrame('Frame',nil,UIParent)
  window=f
  f:SetSize(420,202);f:SetPoint('CENTER');f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true)
  E.CPA.SetPanelAppearance(f,'window')
  W.text(f,'Share timer layout',16,-14,15,360)
  W.text(f,'Ctrl+C copies your layout. Paste another code to preview it.',16,-41,11,388)
  local edit=W.editBox(f,388,26);f.edit=edit;edit:SetPoint('TOPLEFT',16,-60);edit:SetMaxLetters(200)
  local info=W.text(f,'',16,-94,11,388);info:SetHeight(58)
  local function change(revert)
   if f.profile~=profile()or f.owner~=T.Settings()then f:Hide();return end
   local ok,msg=T.ChangeLayout(edit:GetText(),revert)
   if ok then f:Hide()else info:SetText(msg)end
  end
  local apply=W.button(f,'Apply',90,function()change(false)end);apply:SetPoint('BOTTOMRIGHT',-16,12)
  local back=W.button(f,'Undo import',118,function()change(true)end);back:SetPoint('BOTTOMLEFT',16,12);f.back=back
  local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-4,-4)
  close:SetScript('OnClick',function()f:Hide()end)
  edit:SetScript('OnEscapePressed',function()f:Hide()end)
  local function validate()
   local data,summary=T.ParseLayout(edit:GetText())
   info:SetText(summary or 'Invalid timer layout.')
   if data and edit:GetText()~=f.original then apply:Enable()else apply:Disable()end
  end
  f.validate=validate;edit:SetScript('OnTextChanged',validate)
  f:SetScript('OnHide',function()edit:ClearFocus()end)
 end
 window.profile=profile()
 window.owner=T.Settings()
 if undo and undo.profile==window.profile and undo.owner==window.owner then window.back:Enable()else window.back:Disable()end
 window.original=T.ExportLayout()
 window:Show();window.edit:SetText(window.original);window.validate();window.edit:SetFocus();window.edit:HighlightText()
end

end)()

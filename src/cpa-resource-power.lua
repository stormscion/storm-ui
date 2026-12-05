-- Druid forms change only power data/color; positions, curves and casts stay.
local energyColor={1,.85,.12,1};local rageColor={1,.16,.12,1}
local focusColor={1,.5,.25,1};local runicColor={0,.82,1,1}
local formColor={1,1,1,1}
function HUD.PowerType()return selectedPowerType end
function HUD.PowerLabel()return selectedPowerType==3 and'Energy'or selectedPowerType==1 and'Rage'or selectedPowerType==2 and'Focus'or selectedPowerType==6 and'Runic power'or'Mana'end
function HUD.RefreshEnemyTarget()
 local wanted=UnitExists and UnitExists('target')and UnitCanAttack and UnitCanAttack('player','target')
  and(not UnitIsDeadOrGhost or not UnitIsDeadOrGhost('target'))or false
 wanted=not not wanted;local changed=HUD.enemyTarget~=wanted;HUD.enemyTarget=wanted;return changed
end
function HUD.TargetPowerVisible(kind,s)
 return kind=='mana'and s.showOnEnemyTarget~=false and(selectedPowerType==1 or selectedPowerType==3)and HUD.enemyTarget
end
function HUD.ResourceColor(kind,s)
 if kind=='mana'then
  local col=selectedPowerType==3 and(db.druidEnergyColor or energyColor)or selectedPowerType==1 and(db.druidRageColor or rageColor)or selectedPowerType==2 and focusColor or selectedPowerType==6 and runicColor
  if col then formColor[1],formColor[2],formColor[3],formColor[4]=col[1],col[2],col[3],s.color[4]or 1;return formColor end
 end
 return s.color
end
function HUD.SyncPowerType()
 resourceIsDruid=select(2,UnitClass('player'))=='DRUID'
 local power=nativeUnitPowerType and nativeUnitPowerType('player')or 0
 if resourceIsDruid and db.druidActivePower==false then power=0 end
 if power~=1 and power~=2 and power~=3 and power~=6 then power=0 end
 if power==selectedPowerType then return false end
 selectedPowerType=power
 local m=meters.mana
 if m then
  -- A form switch is not a gain/loss of the previous resource.
  for _,segment in ipairs(m.segments)do
   local bar=segment.bar;pillAnimations[bar]=nil;bar.resourceVisualFraction=nil;bar.resourceTargetFraction=nil;bar.resourceTransition=nil
   if bar.resourceTransitionTexture then bar.resourceTransitionTexture:Hide();bar.resourceTransitionTexture.resourceSliceSignature=nil end
   bar.resourceFadeAlpha=nil;syncPillOpacity(bar)
  end
 end
 return true
end
function HUD.ApplyPowerColor()
 if not resourceIsDruid and selectedPowerType==0 then return end
 local m=meters.mana;if not m then return end
 local s=db.mana;local col=HUD.ResourceColor('mana',s)
 local r,g,b,a=col[1],col[2],col[3],s.color[4]or 1
 if m.auraR~=r or m.auraG~=g or m.auraB~=b or m.auraA~=a then
  m.auraR,m.auraG,m.auraB,m.auraA=r,g,b,a
  for _,segment in ipairs(m.segments)do segment.bar:SetStatusBarColor(r,g,b,a)end
 end
 if s.textInherit and(selectedPowerType~=0 or not m.spiritTextActive)then
  local a=s.textColor[4]
  if m.powerTextR~=r or m.powerTextG~=g or m.powerTextB~=b or m.powerTextA~=a then
   m.text:SetTextColor(r,g,b,a);m.powerTextR,m.powerTextG,m.powerTextB,m.powerTextA=r,g,b,a
  end
 end
end
function HUD.FormatFormPowerReadout(kind,value,mana)
 if kind~='mana'or not resourceIsDruid or selectedPowerType==0 or db.druidManaReadout==false then return value end
 local col=db.mana.textColor
 if db.statusTextInherit~=false then
  col=HUD.AuraColors and HUD.AuraColors.Color('storedMana',db.mana.color)or db.mana.color
 end
 local tint=string.format('|cff%02x%02x%02x',math.floor(col[1]*255+.5),math.floor(col[2]*255+.5),math.floor(col[3]*255+.5))
 mana=mana or casterMana();local short=db.mana.abbreviatedOnly~=false
 local formatted=short and AbbreviateNumbers(mana)or tostring(math.floor(mana))
 return value..'\n'..tint..formatted..'|r'
end
local powerWarning=UpdateWarning
UpdateWarning=function(m,kind)
 if kind=='mana'and selectedPowerType~=0 then
  m.spiritTextActive=nil;m.spiritTextPulseStarted=nil;m.spiritTextFrom=nil
  m.alertAnimation:Stop();m.alertPulse:SetAlpha(1);m.alertGate:SetAlpha(0);m.text:SetAlpha(1)
  m.text:SetTextHeight(db.mana.fontSize*db.mana.textScale/100)
  return
 end
 powerWarning(m,kind)
end

-- One mana-gain pulse of opacity and text height during Spirit Tap.
do
local expires=0
local spiritName
local nativeWarning=UpdateWarning
function HUD.ScanSpiritText()
 spiritName=spiritName or nativeGetSpellInfo(15271)
 expires=0
 for index=1,80 do
  local name,_,_,_,_,_,expiration,_,_,_,id=UnitBuff('player',index)
  if not name then break end
  if id==15271 or(spiritName and name==spiritName)then
   expires=expiration and expiration>0 and expiration or math.huge;break
  end
 end
end
local function textHeight(m,factor,force)
 local height=db.mana.fontSize*db.mana.textScale/100*factor
 if force or m.spiritTextHeight~=height then m.text:SetTextHeight(height);m.spiritTextHeight=height end
end
local function phaseAt(m,now)
 local start=m.spiritTextPulseStarted
 if not start then return 0,false end
 local age=math.max(0,now-start)
 if age>=.5 then return 0,false end
 if age<.25 then return(m.spiritTextFrom or 0)+(1-(m.spiritTextFrom or 0))*age/.25,true end
 return 1-(age-.25)/.25,true
end
local function restore(m)
 local s=db.mana
 textHeight(m,1,true);m.spiritTextHeight=nil
 if s.textColorMode==3 then
  local c=db.shield and db.shield.textColor or s.color
  m.text:SetTextColor(c[1],c[2],c[3],s.textColor[4])
 elseif s.textInherit then local c=HUD.ResourceColor('mana',s);m.text:SetTextColor(c[1],c[2],c[3],s.textColor[4])
 else m.text:SetTextColor(unpack(s.textColor))end
 m.alertText:SetTextColor(unpack(s.lowColor))
 nativeWarning(m,'mana')
end
local function refresh(m,now,force)
 local s=db.mana
 local enabled=db.enabled and s.enabled and s.textEnabled and s.spiritTapText~=false
  and HUD.ReadoutMode(s)~=1 and now<expires
 if not enabled then
  if m.spiritTextActive then m.spiritTextActive=nil;m.spiritTextPulseStarted=nil;m.spiritTextFrom=nil;restore(m)end
  return false
 end
 if not m.spiritTextActive or force then
  m.text:SetTextColor(1,.3,.85,1);m.alertText:SetTextColor(1,.3,.85,1)
 end
 m.spiritTextActive=true
 -- The magenta readout replaces the low-mana flash while Spirit Tap lasts.
 m.alertAnimation:Stop();m.alertPulse:SetAlpha(1);m.alertGate:SetAlpha(0)
 local phase,running=phaseAt(m,now)
 if not running then m.spiritTextPulseStarted=nil;m.spiritTextFrom=nil end
 m.text:SetAlpha(.5+.5*phase);textHeight(m,1+.33*phase,force)
 return running and m.root:IsVisible()and m.root:GetAlpha()>0 and m.visual:GetAlpha()>0
end
UpdateWarning=function(m,kind)
 nativeWarning(m,kind)
 if kind=='mana'then refresh(m,GetTime(),true)end
end
function HUD.SpiritManaTick(current,previous)
 local m=meters.mana;local s=db and db.mana;local now=GetTime()
 if not m or not s or current<=previous or now>=expires or not db.enabled or not s.enabled or not s.textEnabled or s.spiritTapText==false then return end
 if HUD.ReadoutMode(s)==1 then return end
 local phase=phaseAt(m,now)
 m.spiritTextFrom=phase;m.spiritTextPulseStarted=now
 refresh(m,now,false)
 if wakeRuntime then wakeRuntime()end
end
function HUD.TickSpiritText(now)
 local m=meters.mana
 if not m or not db then return false end
 if not m.spiritTextActive and now>=expires then return false end
 return refresh(m,now,false)
end
end

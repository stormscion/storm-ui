-- CPA player/target enhancements on the original 3.3.5 unit-frame API.
-- Native unit buttons and casting logic remain Blizzard-owned.
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local M={entries={},rangeButtons={},suppressed=setmetatable({},{__mode='k'})}
E.PlayerFrame=M;C.modules.playerframe=M
local valueUnits={'player','target'}
local absorbUnits={'player','target','targettarget','focus'}
local nativeValueTexts={'HealthBarText','HealthBarTextLeft','HealthBarTextRight','ManaBarText','ManaBarTextLeft','ManaBarTextRight'}
local barValueTexts={'TextString','LeftText','RightText'}
local valueKinds={'health','power','formMana'}
local WHITE=[[Interface\Buttons\WHITE8X8]]
local WHITE_COLOR={1,1,1,1}
local EMPTY={}
local absorbKeys={player='priestAbsorbPlayer',target='priestAbsorbTarget',targettarget='priestAbsorbTargetTarget',focus='priestAbsorbFocus'}
local frameKeys={player='PlayerFrame',target='TargetFrame',targettarget='TargetFrameToT',focus='FocusFrame'}
local function shown(frame,wanted)
 wanted=not not wanted
 if wanted then if frame.epochDesiredShown~=true or not frame:IsShown()then frame:Show()end
 elseif frame.epochDesiredShown~=false or frame:IsShown()then frame:Hide()end
 frame.epochDesiredShown=wanted
end
local function alpha(frame,value)if math.abs(frame:GetAlpha()-value)>.000001 then frame:SetAlpha(value)end end
local function visible(frame)
 if not frame then return false end
 if frame.IsVisible then if not frame:IsVisible()then return false end
 elseif frame.IsShown and not frame:IsShown()then return false end
 local opacity=frame.GetEffectiveAlpha or frame.GetAlpha
 return not opacity or opacity(frame)>0
end
local defaults={enabled=true,playerSmoothBars=false,playerCombatGlow=true,priestPlayerValues=true,priestTargetValues=true,priestValueFontSize=9,
 playerLowHealthPulse=false,playerFadeOutOfCombat=false,targetFadeOutOfCombat=false,unitFadeOpacity=35,
 portraitEffects=true,targetRange=false,targetRangeSize=25,targetRangeX=0,targetRangeY=0,targetRangeColor={r=.82,g=.93,b=1},targetRangeHideUnknown=true,
 playerClassPortrait=false,targetClassPortrait=false,animatedPortraits=1,playerEliteDragon=false,playerEliteDragonStyle=1,
 priestPlayerValueX=0,priestPlayerValueY=0,priestTargetValueX=0,priestTargetValueY=0,
 priestPortrait=true,priestPortraitTimer=true,priestPortraitSize=22,priestPortraitX=0,priestPortraitY=0,priestPortraitScale=142,
 priestAbsorbPlayer=true,priestAbsorbTarget=true,priestAbsorbTargetTarget=true,priestAbsorbFocus=true,
 priestAbsorbSchoolColor=true,priestAbsorbColor={r=1,g=1,b=1},priestAbsorbOpacity=70,
 priestRangeTint=true,priestManaTint=true,priestRangeStrength=100,priestRangeSize=15,
}
local db
local function settings()
 if db then return db end
 db=C.Seed('playerframe',defaults,{priestValueFontSize=9,priestPlayerValueX=0,priestPlayerValueY=0,priestTargetValueX=0,priestTargetValueY=0})
 if not db.nativeBarTextureV1 then db.playerSmoothBars=false;db.nativeBarTextureV1=true end
 if not db.rangeIndicatorV2 then
  if db.targetRangeSize==20 or (not db.compactTargetRangeV1 and db.targetRangeSize==32)then
   db.targetRangeSize=defaults.targetRangeSize
  end
  db.rangeIndicatorV2=true
 end
 if not db.smallActionCornersV1 then
  if db.priestRangeSize==40 then db.priestRangeSize=15 end
  db.smallActionCornersV1=true
 end
 if not db.fullPortraitCoverageV1 then
  if db.priestPortraitScale==120 then db.priestPortraitScale=142 end
  db.fullPortraitCoverageV1=true
 end
 if db.unitHealthTexture==nil then db.unitHealthTexture=db.playerSmoothBars and 2 or 1 end
 if db.unitPowerTexture==nil then db.unitPowerTexture=db.playerSmoothBars and 2 or 1 end
 -- One shared choice; retain old per-bar values as reversible legacy data.
 if db.unitBarTexture==nil then db.unitBarTexture=db.unitHealthTexture end
 if not db.unitTextureSetV2 then
  db.unitTextureLegacyChoice=db.unitBarTexture
  if db.unitBarTexture==6 then db.unitBarTexture=2 end
  db.unitTextureSetV2=true
 end
 return db
end
-- The tick, event and apply paths already check the module before painting.
local function option(key)return settings()[key]~=false end
local function enabled(key)return E.ModuleEnabled('playerframe')and option(key)end
local function health(unit)
 local key=frameKeys[unit];if not key then return end
 local frame=unit=='targettarget'and TargetFrame and TargetFrame.totFrame or _G[key]
 if unit=='targettarget'and not frame then frame=TargetofTargetFrame end
 local host=frame and frame.fcui and frame.fcui.host
 local custom=host and host.fcui
 local bar=(custom and custom.health)or(frame and frame.healthbar)or _G[key..'HealthBar']
 if unit=='targettarget'and not bar then bar=TargetofTargetHealthBar end
 return bar,frame
end
local targetTargetTrim
local function applyTargetTargetTrim()
 local bar,root=health('targettarget')
 local name=root and root.GetName and root:GetName()
 local frame=(name and _G[name..'TextureFrame'])or TargetFrameToTTextureFrame
 local prediction=settings().nativeHealPrediction
 if type(prediction)~='table'then prediction=nil end
 local wanted=E.ModuleEnabled('playerframe')and(enabled('priestAbsorbTargetTarget')or not prediction or(prediction.enabled~=false and prediction.targettarget~=false))
 if targetTargetTrim and(not wanted or targetTargetTrim.frame~=frame)then
  local s=targetTargetTrim;if s.frame:GetFrameLevel()==s.ours then s.frame:SetFrameLevel(s.level)end;targetTargetTrim=nil
 end
 if wanted and bar and frame and frame~=root then
  targetTargetTrim=targetTargetTrim or{frame=frame,level=frame:GetFrameLevel()}
  -- Keep the stock mini-frame trim/name above fills, and the edge beam above trim.
  local level=math.max(targetTargetTrim.level,bar:GetFrameLevel()+20)
  if frame:GetFrameLevel()~=level then frame:SetFrameLevel(level)end
  targetTargetTrim.ours=level
 end
end
local function power(unit)
 local frame=_G[unit=='player'and 'PlayerFrame'or 'TargetFrame']
 local host=frame and frame.fcui and frame.fcui.host
 return (host and host.fcui and host.fcui.power)or(frame and frame.manabar)or _G[(unit=='player'and 'PlayerFrame'or 'TargetFrame')..'ManaBar']
end
M.GetPowerBar=power
function M.GetLevelAnchor()return PlayerLevelText or PlayerFrameLevelText or PlayerFrame end
local function suppress(region,wanted)
 if not region or not region.SetAlpha then return end
 if wanted then
  if M.suppressed[region]==nil then M.suppressed[region]=region:GetAlpha() end
  if region:GetAlpha()~=0 then region:SetAlpha(0)end
 elseif M.suppressed[region]~=nil then region:SetAlpha(M.suppressed[region]);M.suppressed[region]=nil end
end
local function silenceBar(bar,wanted)
 if bar then for _,key in ipairs(barValueTexts)do suppress(bar[key],wanted)end end
end
local function silence(unit,wanted)
 local prefix=unit=='player'and 'PlayerFrame'or 'TargetFrame'
 for _,key in ipairs(nativeValueTexts)do suppress(_G[prefix..key],wanted)end
 silenceBar(health(unit),wanted);silenceBar(power(unit),wanted)
 if unit=='player'and M.entries.player and M.entries.player.formManaBar then
  silenceBar(M.entries.player.formManaBar,wanted)
  suppress(PlayerFrameAlternateManaBarText,wanted)
 end
end
local smoothBars=setmetatable({},{__mode='k'})
function M.BarTexture(kind,selection)
 local selected=selection or settings().unitBarTexture
 return C.ResolveBarTexture(selected)
end
function M.ShieldFillTexture()
 return M.BarTexture('health')
end
function M.ApplyBarStyle()
 local db=settings()
 for _,bar in ipairs({health('player'),power('player'),health('target'),power('target')})do
  if bar then
   local prior=smoothBars[bar]
   local selected=db.unitBarTexture
   selected=selected or(db.playerSmoothBars and 2 or 1)
   local path=E.ModuleEnabled('playerframe')and C.ResolveBarTexture(selected,true)
   if path then
    local texture=bar:GetStatusBarTexture()
    if not prior then prior={texture=texture and texture:GetTexture()};smoothBars[bar]=prior end
    if not texture or texture:GetTexture()~=path then bar:SetStatusBarTexture(path)end
   elseif prior then
    bar:SetStatusBarTexture(prior.texture);smoothBars[bar]=nil
   end
  end
 end
 local groups=E.GroupFrames
 if groups and groups.RefreshBarTextures then groups.RefreshBarTextures()end
 local meter=E.CombatMeter
 if meter and meter.RefreshTexture then meter.RefreshTexture()end
end
local function label(bar)
 local f=CreateFrame('Frame',nil,bar);f:SetAllPoints(bar);f:SetFrameLevel(bar:GetFrameLevel()+70);f:EnableMouse(false)
 local text=f:CreateFontString(nil,'OVERLAY');text:SetShadowColor(0,0,0,.7);text:SetShadowOffset(1,-1);text:SetTextColor(1,1,1,1)
 return f,text
end
local function showValues(entry,wanted)
 shown(entry.healthHolder,wanted);shown(entry.powerHolder,wanted)
 if entry.formManaHolder then shown(entry.formManaHolder,wanted and visible(entry.formManaBar))end
end
local function attachValues(unit)
 local hb,frame=health(unit);local pb=power(unit)
 if not hb or not pb then return end
 local formMana=unit=='player'and UnitClass and select(2,UnitClass('player'))=='DRUID'and PlayerFrameAlternateManaBar or nil
 local entry=M.entries[unit]
 if not entry or not entry.healthHolder or entry.healthBar~=hb or entry.powerBar~=pb or entry.formManaBar~=formMana then
  if entry then
   if entry.healthHolder then showValues(entry,false)end
   if entry.formManaBar and entry.formManaBar~=formMana then silence(unit,false)end
   if entry.absorb then entry.absorb:Hide()end
  end
  entry={unit=unit,healthBar=hb,powerBar=pb,formManaBar=formMana,frame=frame};M.entries[unit]=entry
  entry.healthHolder,entry.health=label(hb);entry.powerHolder,entry.power=label(pb)
  if formMana then entry.formManaHolder,entry.formMana=label(formMana)end
 end
 local side=unit=='player'and 'RIGHT'or 'LEFT'
 local prefix=unit=='player'and 'priestPlayerValue'or 'priestTargetValue'
 for _,kind in ipairs(valueKinds)do
  local text=entry[kind]
  if text then
   C.Font(text,db.priestValueFontSize,'OUTLINE')
   text:ClearAllPoints();text:SetPoint(side,entry[kind..'Bar'],side,(side=='RIGHT'and -4 or 4)+(db[prefix..'X']or 0),db[prefix..'Y']or 0);text:SetJustifyH(side)
  end
 end
end
local function updateValues(unit)
 local entry=M.entries[unit];if not entry or not entry.healthHolder then return end
 local show=option(unit=='player'and 'priestPlayerValues'or 'priestTargetValues')
 silence(unit,show)
 if not show or not visible(entry.frame)or not UnitExists(unit)then showValues(entry,false);return end
 showValues(entry,true)
 local hasMana=entry.formManaHolder and entry.formManaHolder:IsShown()
 local raw=MouseIsOver and (MouseIsOver(entry.frame)or MouseIsOver(entry.healthBar)or MouseIsOver(entry.powerBar)
  or (hasMana and MouseIsOver(entry.formManaBar)))or false
 local h,p=UnitHealth(unit),C.Power(unit)
 if entry.lastHealth~=h or entry.lastRaw~=raw then entry.health:SetText(raw and tostring(h)or C.Number(h));entry.lastHealth=h end
 if entry.lastPower~=p or entry.lastRaw~=raw then entry.power:SetText(raw and tostring(p)or C.Number(p));entry.lastPower=p end
 if hasMana then
  local mana=UnitPower and UnitPower('player',0)or entry.formManaBar:GetValue()
  if entry.lastFormMana~=mana or entry.lastRaw~=raw then
   entry.formMana:SetText(raw and tostring(mana)or C.Number(mana));entry.lastFormMana=mana
  end
 else entry.lastFormMana=nil end
 entry.lastRaw=raw
end
-- Preserve the source priority order. Spells absent from Epoch never create
-- placeholder icons; rank/localized-name aliases are resolved from this client.
local priorities={
 {key='spirit',priority=10,ids={15271}}, {key='innervate',priority=20,ids={29166}},
 {key='externalPI',priority=30,ids={10060}}, {key='bloodlust',priority=40,ids={2825,32182}},
 {key='ownPI',priority=70,ids={10060},mine=true}, {key='focus',priority=80,ids={14751},mine=true},
 {key='berserk',priority=90,ids={20554,26297},mine=true}, {key='regen',priority=95,ids={1260270},mine=true}}
local candidates={};local trinkets={}
function M.RefreshPortraitSpells()
 candidates={};trinkets={}
 local active=priorities
 if E.Settings('playerframe')._stormConservative and E.ClassBaseline then
  local baseline=E.ClassBaseline()
  active={};for i,id in ipairs(baseline.portrait or baseline.major or{})do active[#active+1]={key='class'..id,priority=50+i,ids={id}}end
 end
 for _,slot in ipairs(active)do
  for _,id in ipairs(slot.ids)do
   local name=GetSpellInfo(id)
   if name then candidates[name]=candidates[name]or {};table.insert(candidates[name],slot)end
  end
 end
 for _,slot in ipairs({13,14})do
  local item=GetInventoryItemLink and GetInventoryItemLink('player',slot)
  if not item and GetInventoryItemID then item=GetInventoryItemID('player',slot)end
  if item and GetItemSpell then local name,id=GetItemSpell(item);if name then trinkets[name]=true end;if id then trinkets[id]=true end end
 end
end
local function attachPortrait()
 local portrait=PlayerPortrait or (PlayerFrame and PlayerFrame.portrait)
 if not portrait or not PlayerFrame then return end
 if M.portrait then return end
 local f=CreateFrame('Frame',nil,PlayerFrame);f.anchor=portrait;f:SetPoint('CENTER',portrait,'CENTER',0,0);f:SetFrameLevel(PlayerFrame:GetFrameLevel()+120);f:EnableMouse(false)
 local disk=f:CreateTexture(nil,'BACKGROUND');f.disk=disk;disk:SetAllPoints(f);disk:SetTexture(C.media..'Circle.tga');disk:SetVertexColor(0,0,0,1)
 f.icon=f:CreateTexture(nil,'ARTWORK');f.icon:SetAllPoints(f)
 f.text=f:CreateFontString(nil,'OVERLAY');f.text:SetTextColor(1,1,1,1)
 f:Hide();M.portrait=f
end
local function restorePortrait(f)
 if not f then return end
 local hadAura=f.auraTexture~=nil
 f.fadeTarget=nil;f.fadeOut=nil;f.fadeCurrent=nil;f:SetAlpha(1)
 suppress(f.anchor,false)
 if f.nativeArtwork then
  if SetPortraitTexture then SetPortraitTexture(f.anchor,'player')
  else f.anchor:SetTexture(f.originalTexture)end
  if f.originalCoords then f.anchor:SetTexCoord(unpack(f.originalCoords));f.originalCoords=nil end
  f.nativeArtwork=nil;f.auraTexture=nil
 end
 if f.portraitAlpha~=nil then f.anchor:SetAlpha(f.portraitAlpha);f.portraitAlpha=nil end
 f.auraTexture=nil
 if hadAura and M.ClassPortraits then M.ClassPortraits.Update('player')end
end
local function fadePortrait(f,target,from)
 f.fadeFrom=from or f.fadeCurrent or 1;f.fadeCurrent=f.fadeFrom
 f.fadeTarget=target;f.fadeElapsed=0
 f:SetAlpha(f.fadeFrom)
 if f.nativeArtwork then f.anchor:SetAlpha((f.portraitAlpha or 1)*f.fadeFrom)end
end
function M.TickPortrait(dt)
 local f=M.portrait;if not f or f.fadeTarget==nil then return end
 f.fadeElapsed=f.fadeElapsed+dt
 local t=math.min(1,f.fadeElapsed/(f.fadeOut and .18 or .16));local ease=t*t*(3-2*t)
 local alpha=f.fadeFrom+(f.fadeTarget-f.fadeFrom)*ease
 f.fadeCurrent=alpha;f:SetAlpha(alpha)
 if f.nativeArtwork then
  if f.anchor:GetTexture()~=f.auraTexture then SetPortraitToTexture(f.anchor,f.auraTexture)end
  f.anchor:SetAlpha((f.portraitAlpha or 1)*alpha)
 end
 if t==1 then
  f.fadeTarget=nil
  if f.fadeOut then f:Hide();restorePortrait(f)end
 end
end
function M.SelectPortraitAura()
 local best
 for i=1,80 do
  local name,_,texture,_,_,duration,expiration,caster,_,_,id=UnitBuff('player',i)
  if not name then break end
  local own=C.IsMine(caster)
  local priority=(own and (trinkets[id]or trinkets[name]))and 60 or 0
  local slots=candidates[name]
  if slots then for _,slot in ipairs(slots)do if not slot.mine or own then priority=math.max(priority,slot.priority)end end end
  if priority>0 and (not best or priority>best.priority)then best={id=id,name=name,texture=texture,duration=duration or 0,expires=expiration or 0,priority=priority}end
 end
 return best
end
local function updatePortrait(rescan)
 local f=M.portrait;if not f then return end
 local _,class=UnitClass('player')
 if not option('priestPortrait')or class~='PRIEST'or not visible(PlayerFrame)then
  if f:IsShown()or f.auraTexture or f.fadeTarget then f:Hide();restorePortrait(f)end
  M.portraitAura=nil;M.portraitNeedsScan=true
  return
 end
 if rescan or M.portraitNeedsScan then M.portraitAura=M.SelectPortraitAura();M.portraitNeedsScan=nil end
 local aura=M.portraitAura
 if not aura or (aura.expires>0 and aura.expires<=GetTime())then
  if f.auraTexture then
   if not f.fadeOut then f.fadeOut=true;fadePortrait(f,0)end
   if f.textValue~=''then f.text:SetText('');f.textValue=''end
  else shown(f,false);restorePortrait(f)end
  return
 end
 local changed=f.auraTexture~=aura.texture or f.fadeOut
 local fadeFrom=f.fadeOut and f.auraTexture==aura.texture and f.fadeCurrent or 0
 if f.portraitAlpha==nil then f.portraitAlpha=f.anchor:GetAlpha()end
 local scale=1
 if f.anchor.GetEffectiveScale and f.GetEffectiveScale then scale=scale*f.anchor:GetEffectiveScale()/f:GetEffectiveScale()end
 local width,height=f.anchor:GetWidth()*scale,f.anchor:GetHeight()*scale
 if f:GetWidth()~=width then f:SetWidth(width)end
 if f:GetHeight()~=height then f:SetHeight(height)end
 if not f.auraTexture and M.ClassPortraits then M.ClassPortraits.BeforeAura()end
 if SetPortraitToTexture then
  -- Reuse the actual portrait region: native circular crop, original dimensions
  -- and original layer behind the metal trim. A floating enlarged circle cannot
  -- both cover the avatar and preserve the trim correctly on this client.
  if not f.nativeArtwork then
   f.originalTexture=f.anchor:GetTexture();f.originalCoords={f.anchor:GetTexCoord()}
  end
  if f.auraTexture~=aura.texture or f.anchor:GetTexture()~=aura.texture then SetPortraitToTexture(f.anchor,aura.texture)end
  f.nativeArtwork=true;f.auraTexture=aura.texture;shown(f.icon,false);shown(f.disk,false)
 else f.icon:SetTexture(aura.texture);f.icon:Show();f.disk:Show();suppress(f.anchor,true)end
 f.auraTexture=aura.texture
 if changed then f.fadeOut=nil;fadePortrait(f,1,fadeFrom)end
 C.Font(f.text,db.priestPortraitSize,'OUTLINE')
 if f.textX~=db.priestPortraitX or f.textY~=db.priestPortraitY then
  f.textX=db.priestPortraitX;f.textY=db.priestPortraitY;f.text:ClearAllPoints();f.text:SetPoint('CENTER',f,'CENTER',f.textX,f.textY)
 end
 local text=option('priestPortraitTimer')and aura.expires>0 and tostring(math.ceil(math.max(0,aura.expires-GetTime())))or''
 if f.textValue~=text then f.textValue=text;f.text:SetText(text)end
 shown(f,true)
end
-- Read tracker metadata only; total/capacity/calibration remain library-owned.
local schoolOrder={2,16,64,32,4,8,1,0}
local schoolColors={[0]={.8,.8,.8},[1]={.8,.65,.4},[2]={1,.85,.25},[4]={1,.35,.1},[8]={.3,1,.3},[16]={.3,.8,1},[32]={.65,.35,1},[64]={1,.5,.9}}
local shieldSchools={[17]=2,[47753]=2,[58597]=2,[11426]=16,[1463]=64,[543]=4,[6143]=16,[6229]=32,[7812]=32,[48707]=32,[50461]=32,[62606]=1,[64413]=2}
local shieldNames={}
local function refreshShieldNames()
 for id,school in pairs(shieldSchools)do local name=GetSpellInfo(id);if name then shieldNames[name]=school end end
end
refreshShieldNames()
local function effectsMap(unit,backend)
 if not LibStub then return end
 local name=backend=='SpecializedAbsorbs'and'SpecializedAbsorbs-1.0'or'AbsorbsMonitor-1.0'
 local lib=LibStub:GetLibrary(name,true);local guid=UnitGUID(unit)
 if not lib or not guid then return end
 local query=lib.Unit_EffectsMap or lib.UnitEffectsMap
 if query then return query(guid)end
 return lib.Core and lib.Core.activeEffects and lib.Core.activeEffects.bySpell and lib.Core.activeEffects.bySpell[guid]
end
local auraSchool={}
local function refreshShieldAura(unit)
 if not option(absorbKeys[unit])or not visible(health(unit))or not UnitExists(unit)then auraSchool[unit]=nil;return end
 local selected
 for i=1,80 do
  local name,_,_,_,_,_,_,_,_,_,id=UnitBuff(unit,i);if not name then break end
  local school=shieldSchools[id]or shieldNames[name]
  if school then selected=school;break end
 end
 local record=auraSchool[unit]or{};auraSchool[unit]=record
 record.guid=UnitGUID(unit);record.school=selected or 0
end
local function absorbCoordSame(v,expected)return type(v)=='number'and math.abs(v-expected)<.00001 end
local function absorbUVMatches(texture,left,right,top,bottom)
 if not texture.GetTexCoord then return true end
 local a,b,c,d,e,f,g,h=texture:GetTexCoord()
 if e~=nil then
  return absorbCoordSame(a,left)and absorbCoordSame(b,top)and absorbCoordSame(c,left)and absorbCoordSame(d,bottom)and absorbCoordSame(e,right)and absorbCoordSame(f,top)and absorbCoordSame(g,right)and absorbCoordSame(h,bottom)
 end
 return absorbCoordSame(a,left)and absorbCoordSame(b,right)and absorbCoordSame(c,top)and absorbCoordSame(d,bottom)
end
local shieldBase={}
local function absorbColor(school,player)
 local color=schoolColors[school]or schoolColors[0]
 local r,g,b=color[1],color[2],color[3]
 if db.priestAbsorbSchoolColor==false then r,g,b=C.Color(db.priestAbsorbColor,WHITE_COLOR)end
 if player and E.ConditionalColors then
  shieldBase[1],shieldBase[2],shieldBase[3]=r,g,b
  local tint=E.ConditionalColors.Color('playerframe',4,shieldBase)
  r,g,b=tint[1],tint[2],tint[3]
 end
 return r,g,b,math.max(0,math.min(100,tonumber(db.priestAbsorbOpacity)or 70))/100
end
M.AbsorbColor=absorbColor
local function paintAbsorbColor(texture,school,player)
 texture.absorbSchool=school
 local r,g,b,opacity=absorbColor(school,player)
 if texture.absorbR~=r or texture.absorbG~=g or texture.absorbB~=b or texture.absorbA~=opacity then
  texture:SetVertexColor(r,g,b,opacity);texture.absorbR,texture.absorbG,texture.absorbB,texture.absorbA=r,g,b,opacity
 end
end
local function absorbPiece(texture,bar,x,w,height,school,inset,player)
 local path=M.ShieldFillTexture()
 local left,right,top,bottom=0,1,0,1
 local reset=not absorbUVMatches(texture,left,right,top,bottom)
 if texture.GetTexture and texture:GetTexture()~=path then reset=true end
 if reset or texture.lastX~=x or texture.lastWidth~=w or texture.lastHeight~=height or texture.inset~=inset then
  texture:ClearAllPoints();texture:SetPoint('TOPLEFT',bar,'TOPLEFT',x,-inset);texture:SetPoint('BOTTOMLEFT',bar,'BOTTOMLEFT',x,inset);texture:SetWidth(w)
  texture:SetTexture(path)
  if texture.SetHorizTile then texture:SetHorizTile(false)end;if texture.SetVertTile then texture:SetVertTile(false)end
  texture:SetTexCoord(left,right,top,bottom)
  texture.lastX,texture.lastWidth,texture.lastHeight=x,w,height
  texture.inset=inset
 end
 paintAbsorbColor(texture,school,player)
 shown(texture,true)
end
local function paintAbsorbEdge(mark,school,player)
 mark.school=school
 local r,g,b,opacity=absorbColor(school,player)
 if mark.r==r and mark.g==g and mark.b==b and mark.opacity==opacity then return end
 mark.r,mark.g,mark.b,mark.opacity=r,g,b,opacity
 mark.core:SetVertexColor(r,g,b,opacity)
 if mark.left.SetGradientAlpha then
  mark.left:SetGradientAlpha('HORIZONTAL',r,g,b,0,r,g,b,opacity*.5)
  mark.right:SetGradientAlpha('HORIZONTAL',r,g,b,opacity*.5,r,g,b,0)
 else mark.left:SetVertexColor(r,g,b,opacity*.25);mark.right:SetVertexColor(r,g,b,opacity*.25)end
end
local function absorbEdge(frame,bar,school,visible,inset,player)
 local mark=frame.edge
 if not visible then
  if mark then shown(mark.core,false);shown(mark.left,false);shown(mark.right,false)end
  return
 end
 if not mark then
  mark={};frame.edge=mark
  mark.host=CreateFrame('Frame',nil,frame);mark.host:EnableMouse(false);mark.host:SetAllPoints(bar)
  -- A narrow core and two horizontal alpha ramps form one soft vertical beam.
  -- The core ends at full health; its own layer keeps it visible over the trim.
  for _,key in ipairs({'left','right','core'})do
   local t=mark.host:CreateTexture(nil,'OVERLAY');mark[key]=t;t:SetTexture(WHITE)
   if t.SetBlendMode then t:SetBlendMode(key=='core'and'BLEND'or'ADD')end
  end
  mark.core:SetWidth(1.5)
  mark.left:SetPoint('TOPRIGHT',mark.core,'TOPLEFT',0,0);mark.left:SetPoint('BOTTOMRIGHT',mark.core,'BOTTOMLEFT',0,0);mark.left:SetWidth(3)
  mark.right:SetPoint('TOPLEFT',mark.core,'TOPRIGHT',0,0);mark.right:SetPoint('BOTTOMLEFT',mark.core,'BOTTOMRIGHT',0,0);mark.right:SetWidth(2)
 end
 local level=math.max(frame:GetFrameLevel()+1,bar:GetFrameLevel()+25)
 if mark.host:GetFrameLevel()~=level then mark.host:SetFrameLevel(level)end
 if mark.inset~=inset then
  mark.core:ClearAllPoints();mark.core:SetPoint('TOPRIGHT',bar,'TOPRIGHT',0,-inset);mark.core:SetPoint('BOTTOMRIGHT',bar,'BOTTOMRIGHT',0,inset);mark.inset=inset
 end
 paintAbsorbEdge(mark,school,player)
 shown(mark.left,true);shown(mark.right,true);shown(mark.core,true)
end
M.DrawAbsorbPiece=absorbPiece;M.DrawAbsorbEdge=absorbEdge
function M.RefreshPlayerShieldTint()
 local frame=M.entries.player and M.entries.player.absorb
 if not frame or not visible(frame)then return end
 for _,texture in ipairs(frame.textures)do
  if texture.absorbSchool and texture:IsShown()then paintAbsorbColor(texture,texture.absorbSchool,true)end
 end
 local mark=frame.edge
 if mark and mark.school and mark.core:IsShown()then paintAbsorbEdge(mark,mark.school,true)end
end
local function updateAbsorb(unit)
 local entry=M.entries[unit]
 local bar=option(absorbKeys[unit])and health(unit)
 if not visible(bar)or not UnitExists(unit)or UnitIsDeadOrGhost(unit)then
  auraSchool[unit]=nil
  if entry and entry.absorb then shown(entry.absorb,false)end
  return
 end
 if not auraSchool[unit]then refreshShieldAura(unit)end
 if not entry then entry={unit=unit,healthBar=bar};M.entries[unit]=entry end
 if not entry.absorb then
  local f=CreateFrame('Frame',nil,bar);f:EnableMouse(false);f:SetAllPoints(bar);f:SetFrameLevel(bar:GetFrameLevel()+16)
  f.texture=f:CreateTexture(nil,'OVERLAY');f.textures={f.texture};f.amounts={};entry.absorb=f
 end
 local f=entry.absorb
 local amount,backend=C.Absorbs(unit);entry.absorbBackend=backend
 local maximum=UnitHealthMax(unit);local current=math.max(0,math.min(UnitHealth(unit),maximum))
 local width,height=bar:GetWidth(),bar:GetHeight();local remaining=maximum>0 and math.min(amount,maximum-current)or 0
 if amount<=0 or maximum<=0 or width<=0 or height<=4 then shown(f,false);return end
 for _,school in ipairs(schoolOrder)do f.amounts[school]=0 end
 local mapped=0
 for id,effect in pairs(effectsMap(unit,backend)or EMPTY)do
  if type(id)=='number'and id>0 and type(effect)=='table'then
   local value=math.max(0,tonumber(effect[3])or 0)
   local school=shieldSchools[id]or shieldNames[GetSpellInfo(id)]or 0
   if not schoolColors[school]then school=0 end
   f.amounts[school]=f.amounts[school]+value;mapped=mapped+value
  end
 end
 if mapped==0 then
  local cached=auraSchool[unit];local school=cached and cached.guid==UnitGUID(unit)and cached.school or 0
  f.amounts[school]=amount
 elseif mapped<amount then f.amounts[0]=f.amounts[0]+amount-mapped end
 local x=current/maximum*width;local count=0;local edgeSchool
 local inset=M.HealthInset and M.HealthInset(unit)or 2
 for _,school in ipairs(schoolOrder)do
  if not edgeSchool and f.amounts[school]>0 then edgeSchool=school end
  local value=math.min(remaining,f.amounts[school])
  if value>0 then
   count=count+1;local texture=f.textures[count]
   if not texture then texture=f:CreateTexture(nil,'OVERLAY');f.textures[count]=texture end
   local w=value/maximum*width;absorbPiece(texture,bar,x,w,height,school,inset,unit=='player');x=x+w;remaining=remaining-value
  end
 end
 for i=count+1,#f.textures do shown(f.textures[i],false)end
 -- The normal band is clipped to missing HP. Show a single edge beam when
 -- positive absorption extends past maximum HP, including at full health.
 absorbEdge(f,bar,edgeSchool or 0,amount>maximum-current,inset,unit=='player')
 shown(f,true)
end
function M.OwnsAbsorb(unit)
 local entry=M.entries[unit]
 return not not(entry and entry.absorb and entry.healthBar:GetHeight()>4 and entry.absorbBackend~='unavailable'and enabled(absorbKeys[unit]))
end
function M.ActionCornerStyle()
 if not E.ModuleEnabled('playerframe')then return end
 local s=settings()
 return s.priestRangeTint,s.priestManaTint and UnitPowerType('player')==0,
  s.priestRangeSize/100,s.priestRangeStrength/100
end
function M.CreateActionCorners(host,icon)
 local r=host:CreateTexture(nil,'OVERLAY');r:SetTexture(WHITE);r:SetVertexColor(1,.12,.12,1);r:Hide()
 local m=host:CreateTexture(nil,'OVERLAY');m:SetTexture(WHITE);m:SetVertexColor(.1,.35,1,1);m:Hide()
 return {icon=icon,range=r,mana=m}
end
local function actionIcon(button)
 return button.icon or (button.GetName and _G[(button:GetName()or '')..'Icon'])
end
function M.ActionCornerSize(relativeTo,fraction)
 local button=visible(BonusActionButton1)and BonusActionButton1 or ActionButton1
 local icon=button and actionIcon(button)
 if not icon then return end
 local width,height=icon:GetWidth(),icon:GetHeight()
 if width<=0 or height<=0 then return end
 local scale=button:GetEffectiveScale()/relativeTo:GetEffectiveScale()
 return width*fraction*scale,height*fraction*scale
end
local function cornerAxis(iconSize,requested)
 local size=math.max(0,math.min(iconSize,requested))
 return size,math.min(2,(iconSize-size)/2)
end
function M.PaintActionCorners(entry,rangeShown,manaShown,fraction,strength,iconSize,referenceWidth,referenceHeight)
 if rangeShown or manaShown then
  local icon=entry.icon;local w,h=iconSize or icon:GetWidth(),iconSize or icon:GetHeight()
  -- At full coverage, use the local icon even when a ring has a reference action button.
  local width,x=cornerAxis(w,fraction>=1 and w or referenceWidth or w*fraction)
  local height,y=cornerAxis(h,fraction>=1 and h or referenceHeight or h*fraction)
  if entry.width~=width or entry.height~=height or entry.insetX~=x or entry.insetY~=y then
   entry.range:ClearAllPoints();entry.range:SetPoint('TOPRIGHT',icon,'TOPRIGHT',-x,-y);entry.range:SetWidth(width);entry.range:SetHeight(height)
   entry.mana:ClearAllPoints();entry.mana:SetPoint('TOPLEFT',icon,'TOPLEFT',x,-y);entry.mana:SetWidth(width);entry.mana:SetHeight(height)
   entry.width,entry.height,entry.insetX,entry.insetY=width,height,x,y
  end
  if rangeShown then alpha(entry.range,strength)end
  if manaShown then alpha(entry.mana,strength)end
 end
 shown(entry.range,rangeShown);shown(entry.mana,manaShown)
end
local function attachRange(button)
 if M.rangeButtons[button]then return end
 local icon=actionIcon(button)
 if icon then M.rangeButtons[button]=M.CreateActionCorners(button,icon)end
end
function M.ScanActions()
 if not enabled('priestRangeTint')and not enabled('priestManaTint')then M.actionsPending=nil;return end
 if InCombatLockdown()then M.actionsPending=true;return end
 for _,prefix in ipairs({'ActionButton','BonusActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton','MultiBarRightButton','MultiBarLeftButton'})do
  for i=1,12 do local button=_G[prefix..i];if button then attachRange(button)end end
 end
 M.actionsPending=nil
end
local function updateActions()
 local showRange,showMana,fraction,strength=M.ActionCornerStyle()
 local nativeTarget=showRange and UnitExists('target')
 local resolver=showRange and E.Interface and E.Interface.ActionMouseoverRangeResolver and E.Interface.ActionMouseoverRangeResolver()
 for button,entry in pairs(M.rangeButtons)do
  if (showRange or showMana)and visible(button)then
  local action=button.action or (ActionButton_GetPagedID and ActionButton_GetPagedID(button))
  local range,usingMouseover
  if resolver and action then range,usingMouseover=resolver(action,button)end
  if not usingMouseover and nativeTarget and action and IsActionInRange then range=IsActionInRange(action)end
  local _,noMana;if showMana and action and IsUsableAction then _,noMana=IsUsableAction(action)end
  local rangeShown=showRange and (usingMouseover or nativeTarget)and(range==false or range==0)
  M.PaintActionCorners(entry,rangeShown,noMana,fraction,strength)
  else shown(entry.range,false);shown(entry.mana,false)end
 end
end
local stockPortraitFrame=[[Interface\TargetingFrame\UI-TargetingFrame]]
local dragonTextures={stockPortraitFrame..'-Elite',stockPortraitFrame..'-Rare-Elite'}
local dragonArt
local function applyPlayerDragon(wanted)
 local art=PlayerFrameTexture
 local style=wanted and db.playerEliteDragon==true and (dragonTextures[db.playerEliteDragonStyle]or dragonTextures[1])
 if dragonArt and (not style or art~=dragonArt.region)then
  local previous=dragonArt;dragonArt=nil
  if previous.region:GetTexture()==previous.applied then previous.region:SetTexture(previous.original)end
 end
 if not style or not art or not art.GetTexture then return end
 local current=art:GetTexture()
 if dragonArt and current~=dragonArt.applied then dragonArt=nil end
 if not dragonArt then
  if type(current)~='string'or current:lower():gsub('%.blp$',''):gsub('%.tga$','')~=stockPortraitFrame:lower()then return end
  -- The stock player trim already mirrors the target atlas. Keep its UVs,
  -- geometry and visibility, including Blizzard's separate vehicle trim.
  dragonArt={region=art,original=current}
 end
 if current~=style then art:SetTexture(style)end
 dragonArt.applied=art:GetTexture()
end
local setDriverState
function M.ApplySettings()
 settings()
 local wanted=E.ModuleEnabled('playerframe')
 if InCombatLockdown()then M.pending=true;setDriverState(wanted and M.active,true);return end
 applyPlayerDragon(wanted)
 applyTargetTargetTrim()
 M.ApplyBarStyle()
 if not wanted then
  for _,unit in ipairs(valueUnits)do
   local entry=M.entries[unit];if entry and entry.healthHolder then showValues(entry,false)end
   silence(unit,false)
  end
  for _,entry in pairs(M.entries)do if entry.absorb then entry.absorb:Hide()end end
  if M.portrait then M.portrait:Hide();restorePortrait(M.portrait)end
  for _,entry in pairs(M.rangeButtons)do entry.range:Hide();entry.mana:Hide()end
  M.pending=nil;M.active=false;setDriverState(false,false);return
 end
 attachValues('player');attachValues('target');attachPortrait();M.ScanActions();M.RefreshPortraitSpells();refreshShieldNames()
 for _,unit in ipairs(absorbUnits)do refreshShieldAura(unit)end
 for _,unit in ipairs(valueUnits)do updateValues(unit)end
 for _,unit in ipairs(absorbUnits)do updateAbsorb(unit)end
 updatePortrait(true);updateActions();M.pending=nil;M.active=true;setDriverState(true,false)
end
local driver=CreateFrame('Frame');M.driver=driver
local activeEvents={'PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','PLAYER_REGEN_DISABLED','PLAYER_ENTER_COMBAT','PLAYER_LEAVE_COMBAT','PLAYER_DEAD','PLAYER_ALIVE','UNIT_FLAGS','UNIT_AURA','UNIT_TARGET','PLAYER_EQUIPMENT_CHANGED','ACTIONBAR_PAGE_CHANGED','ACTIONBAR_SLOT_CHANGED','UPDATE_BONUS_ACTIONBAR','SPELLS_CHANGED'}
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_LOGIN'then driver:UnregisterEvent(event)
 elseif not E.ModuleEnabled('playerframe')and event~='PLAYER_REGEN_ENABLED'then return end
 if event=='UNIT_FLAGS'and unit~='player'then return end
 if event=='UNIT_AURA'then
  if unit=='player'then updatePortrait(true)end
  if absorbKeys[unit]then refreshShieldAura(unit);updateAbsorb(unit)end
  local alias=option(absorbKeys.targettarget)and unit and unit~='targettarget'and UnitIsUnit and UnitIsUnit(unit,'targettarget')
  if alias==true or alias==1 then refreshShieldAura('targettarget');updateAbsorb('targettarget')end
  return
 elseif event=='UNIT_TARGET'then
  if unit=='target'then refreshShieldAura('targettarget');updateAbsorb('targettarget')end
  return
 end
 M.ApplySettings()
end)
local elapsed,actions=0,0
local function tick(_,dt)
 if not E.ModuleEnabled('playerframe')then return end
 if visible(PlayerFrame)then M.TickPortrait(dt)end
 elapsed=elapsed+dt;actions=actions+dt;if elapsed<.05 then return end;elapsed=0
 if M.CombatGlow then M.CombatGlow.Tick(GetTime())end
 for _,unit in ipairs(valueUnits)do updateValues(unit)end
 for _,unit in ipairs(absorbUnits)do updateAbsorb(unit)end
 updatePortrait(false)
 if actions>=.2 then actions=0;if db.priestRangeTint or db.priestManaTint then updateActions()end end
end
local watching,watchingRegen=false,false
local function needsUpdates()
 return db.priestPlayerValues or db.priestTargetValues or db.priestPortrait or db.priestRangeTint or db.priestManaTint
  or db.priestAbsorbPlayer or db.priestAbsorbTarget or db.priestAbsorbTargetTarget or db.priestAbsorbFocus
  or db.playerCombatGlow or db.playerLowHealthPulse
end
local updating=false
setDriverState=function(active,pending)
 active=not not active
 if active~=watching then
  local subscription=active and driver.RegisterEvent or driver.UnregisterEvent
  for _,event in ipairs(activeEvents)do subscription(driver,event)end
  watching=active
 end
 local update=not not(active and needsUpdates())
 if update~=updating then
  updating=update;driver:SetScript('OnUpdate',update and tick or nil)
  elapsed,actions=0,0
 end
 local regen=active or pending
 if regen~=watchingRegen then
  if regen then driver:RegisterEvent('PLAYER_REGEN_ENABLED')else driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  watchingRegen=regen
 end
end
local function toggle(key,label,default)return {key=key,label=label,type='toggle',default=default~=false}end
local function number(key,label,min,max,step,default)return {key=key,label=label,type='number',min=min,max=max,step=step,default=default}end
local rangeEnabled={key='targetRange',equals=true}
local rangeFields={
 {key='targetRange',label='Show target range',type='toggle',default=defaults.targetRange,
  tooltip='Estimated yards. A down arrow means within that distance, an up arrow means farther away. Green means in range for your class or form, amber means too close, red means out of range and gray follows dimmed group frames. Drag the circle in Arrange frames.'},
 number('targetRangeSize','Badge diameter',20,44,1,defaults.targetRangeSize),
 number('targetRangeX','Horizontal offset',-100,100,1,defaults.targetRangeX),
 number('targetRangeY','Vertical offset',-50,50,1,defaults.targetRangeY),
 {key='targetRangeColor',label='Neutral text color',type='color',default=defaults.targetRangeColor},
 toggle('targetRangeHideUnknown','Hide when range is unknown'),
}
for i=2,#rangeFields do rangeFields[i].visibleWhen=rangeEnabled end
C.schemas.playerframe={title='Unit Frames',sections={
 {title='Health and power bars',fields={
 toggle('playerCombatGlow','Player combat border glow'),
 {key='playerLowHealthPulse',label='Pulse player border at low health',type='toggle',default=false,
  tooltip='Pulse the Blizzard player-frame rim below 20% health in either frame style. The low-health warning keeps the player frame readable outside combat.'},
 {key='unitBarTexture',label='Health and power texture',type='select',menu=true,default=1,options=C.BarTextureNames,tooltip='Applies to health and power bars on the player and target, in both frame styles. Select Blizzard to use the game textures.'},
 {key='openConditionalColors',label='Bar colors',type='action',visible=function()return E.ConditionalColors~=nil end,
  action=function()E.ConditionalColors.OpenConfig()end}}},
 {title='Health and power values',fields={toggle('priestPlayerValues','Player values'),toggle('priestTargetValues','Target values'),
 number('priestValueFontSize','Value text size',6,24,1,9),number('priestPlayerValueX','Player text X',-100,100,1,0),number('priestPlayerValueY','Player text Y',-50,50,1,0),number('priestTargetValueX','Target text X',-100,100,1,0),number('priestTargetValueY','Target text Y',-50,50,1,0)}},
 {title='Visibility outside combat',fields={
  {key='playerFadeOutOfCombat',label='Fade player frame',type='toggle',default=false,tooltip='Dim the player frame outside combat. Hover the frame to see it at its normal opacity.'},
  {key='targetFadeOutOfCombat',label='Fade target frame',type='toggle',default=false,tooltip='Dim the target frame outside combat. Hover the frame to see it at its normal opacity.'},
  number('unitFadeOpacity','Outside combat opacity (%)',10,100,5,35)}},
 {title='Portraits',fields={
 {key='animatedPortraits',label='Animated portraits',type='select',menu=true,default=1,
  options={'Off','Player only','Target only','Both'},
  tooltip='Show animated 3D portraits in place of class icons. Priority buffs still appear over the player portrait.'},
 {key='portraitEffects',label='Animated player transitions',type='toggle',default=true,
  visible=function()local mode=E.Settings('playerframe').animatedPortraits;return mode==2 or mode==4 end,
  tooltip='Briefly highlight combat entry, form and stance changes, stealth, low health and low mana.'},
 {key='playerEliteDragon',label='Player elite dragon',type='toggle',default=false,
  tooltip='Adds a mirrored dragon border to the player portrait in the standard and expanded frames.'},
 {key='playerEliteDragonStyle',label='Dragon color',type='select',menu=true,options={'Gold','Silver'},default=1,
  visibleWhen={key='playerEliteDragon',equals=true}},
 {key='playerClassPortrait',label='Player class icon',type='toggle',default=false,tooltip='Use the native circular class icon for the player. The priority buff portrait takes precedence while it is active.'},
 {key='targetClassPortrait',label='Target class icon',type='toggle',default=false,tooltip='Use the native circular class icon for player targets. NPCs keep their regular portrait.'},
 toggle('priestPortrait','Priority buff portrait'),toggle('priestPortraitTimer','Portrait countdown'),number('priestPortraitSize','Countdown size',8,32,1,22),number('priestPortraitX','Countdown X',-30,30,1,0),number('priestPortraitY','Countdown Y',-30,30,1,0)}},
 {id='target_range',title='Target range',fields=rangeFields},
 {title='Absorb buffer',fields={toggle('priestAbsorbPlayer','Player absorb buffer'),toggle('priestAbsorbTarget','Target absorb buffer'),toggle('priestAbsorbTargetTarget','Target of target absorb buffer'),toggle('priestAbsorbFocus','Focus absorb buffer'),
 number('priestAbsorbOpacity','Opacity (%)',0,100,1,70),
 toggle('priestAbsorbSchoolColor','Color by spell school'),
 {key='priestAbsorbColor',label='Custom shield color',type='color',default={r=1,g=1,b=1},visibleWhen={key='priestAbsorbSchoolColor',equals=false}}}},
 {title='Action button range and mana',fields={toggle('priestRangeTint','Red out-of-range corner'),toggle('priestManaTint','Blue insufficient-mana corner'),number('priestRangeStrength','Corner opacity (%)',0,100,1,100),number('priestRangeSize','Corner size (%)',1,100,1,15)}}}}

-- Isolated sample frames: no secure templates, live unit writes or fake auras.
-- All widgets are lazy and reused. Only the open preview has an update script.
do
local E=EpochModsStormscion;local P,C=E.PlayerFrame,E.CPA
if not P or not C then return end
local V={active=false};P.PreviewUI=V
local WHITE=[[Interface\Buttons\WHITE8X8]]
local NATIVE=[[Interface\TargetingFrame\UI-TargetingFrame]]
local MEDIA=[[Interface\AddOns\EpochModsStormscion\Media\UnitFrames\]]
local units={'player','target','targettarget'}
local GREEN={r=0,g=1,b=0};local RED={r=1,g=0,b=0}
local BLUE={.1,.35,1};local ENERGY={1,.85,.12};local RAGE={1,.15,.15}
local FOCUS={1,.5,.25};local RUNIC={0,.82,1}
local skins={elite='-Elite',rare='-Rare',rareelite='-Rare-Elite'}
local function shown(f,value)if value then f:Show()else f:Hide()end end
local function text(parent,size)
 local f=parent:CreateFontString(nil,'OVERLAY');C.Font(f,size or 10,'OUTLINE');return f
end
local function place(region,relative,x,y,w,h)
 region:ClearAllPoints();region:SetPoint('TOPLEFT',relative,'TOPLEFT',x,y);region:SetSize(w,h)
end
local function texture(parent,layer,path)
 local t=parent:CreateTexture(nil,layer or'ARTWORK');t:SetTexture(path or WHITE);return t
end
local function color(t,c,a)t:SetVertexColor(c.r or c[1],c.g or c[2],c.b or c[3],a or 1)end
local function bar(parent)
 local b=CreateFrame('StatusBar',nil,parent);b:SetMinMaxValues(0,1)
 local back=texture(b,'BACKGROUND');back:SetAllPoints(b);back:SetVertexColor(0,0,0,.5)
 return b
end
local function makeSample(parent,unit,x,y,mini)
 local f=CreateFrame('Frame',nil,parent);f:EnableMouse(false);f.unit=unit;f.mini=mini
 place(f,parent,x,y,mini and 128 or 232,mini and 64 or 100)
 f.portrait=texture(f,'BACKGROUND');f.hp=bar(f);f.power=bar(f)
 f.nameBg=texture(f,'BACKGROUND');f.nameBg:SetVertexColor(0,1,0,.35)
 f.trim=CreateFrame('Frame',nil,f);f.trim:SetAllPoints(f);f.trim:SetFrameLevel(f.hp:GetFrameLevel()+20)
 f.art=texture(f.trim,'ARTWORK');f.art:SetAllPoints(f)
 f.glow=texture(f.trim,'OVERLAY');f.glow:SetAllPoints(f);f.glow:SetBlendMode('ADD');f.glow:SetVertexColor(1,.08,.02,.2)
 f.labels=CreateFrame('Frame',nil,f);f.labels:SetAllPoints(f);f.labels:SetFrameLevel(f.trim:GetFrameLevel()+1)
 f.name=text(f.labels,10);f.level=text(f.labels,10);f.hpText=text(f.labels,9);f.powerText=text(f.labels,9)
 f.threat=text(f.labels,8);f.threat:SetPoint('BOTTOM',f.hp,'TOP',0,3);f.threat:SetText('22%')
 f.countdown=text(f.labels,22)
 f.overlay=CreateFrame('Frame',nil,f.hp);f.overlay:SetAllPoints(f.hp);f.overlay:SetFrameLevel(f.hp:GetFrameLevel()+5)
 f.heal=texture(f.overlay,'OVERLAY');f.hot=texture(f.overlay,'ARTWORK')
 f.absorb=CreateFrame('Frame',nil,f.hp);f.absorb:SetAllPoints(f.hp);f.absorb:SetFrameLevel(f.hp:GetFrameLevel()+16)
 f.shield=texture(f.absorb,'OVERLAY')
 f.extra=bar(f);f.extraText=text(f.labels,9)
 f.caption=text(f.labels,10);f.caption:SetPoint('TOP',f,'BOTTOM',0,5)
 return f
end
local function makeActions(parent)
 local box=CreateFrame('Frame',nil,parent);box:SetSize(88,38);box.icons={}
 for i,id in ipairs({17,139})do
  local cell=CreateFrame('Frame',nil,box);place(cell,box,(i-1)*40,0,32,32)
  cell.icon=texture(cell,'ARTWORK');cell.icon:SetAllPoints(cell);cell.icon:SetTexture(select(3,GetSpellInfo(id))or[[Interface\Icons\INV_Misc_QuestionMark]])
  cell.corners=P.CreateActionCorners(cell,cell.icon)
  box.icons[i]=cell
 end
 return box
end
local function makeCast(parent)
 local cast=bar(parent)
 cast.label=text(cast,12);cast.label:SetPoint('CENTER',cast,'CENTER',0,0);cast.label:SetText('Healing spell')
 cast.spark=texture(cast,'OVERLAY',[[Interface\CastingBar\UI-CastingBar-Spark]]);cast.spark:SetBlendMode('ADD')
 return cast
end
local function make()
 if V.root then return end
 local f=CreateFrame('Frame','StormUIUnitFramePreview',UIParent);V.root=f
 f:SetSize(534,292);f:SetFrameStrata('DIALOG');f:SetFrameLevel(100);f:SetClampedToScreen(true)
 f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
 f:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1});f:SetBackdropColor(.035,.045,.055,.96);f:SetBackdropBorderColor(.35,.5,.6,1)
 local title=text(f,12);title:SetPoint('TOPLEFT',f,'TOPLEFT',12,-10);title:SetText('Unit Frames - preview')
 local hint=text(f,9);hint:SetPoint('TOPLEFT',f,'TOPLEFT',12,-30);hint:SetText('Drag this window. Samples use the current settings; live frames stay unchanged.')
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-2,-2)
 close:SetScript('OnClick',function()if E.SetModulePreview then E.SetModulePreview('playerframe',false)else P.Preview(false)end end)
 f:SetScript('OnDragStart',function(self)self:StartMoving()end)
 f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing();V.moved=true end)
 f:SetScript('OnHide',function()
  V.active=false;f:SetScript('OnUpdate',nil)
  if not V.notifying and E.IsModulePreviewActive and E.IsModulePreviewActive('playerframe')then
   V.notifying=true;E.SetModulePreview('playerframe',false);V.notifying=false
  end
 end)
 f:SetScript('OnEvent',function(_,event)if event=='PLAYER_REGEN_DISABLED'then
  if E.SetModulePreview then E.SetModulePreview('playerframe',false)else P.Preview(false)end
 end end)
 f:RegisterEvent('PLAYER_REGEN_DISABLED')
 V.samples={player=makeSample(f,'player',8,-64),target=makeSample(f,'target',244,-64),targettarget=makeSample(f,'targettarget',340,-204,true)}
 local extras=makeActions(f);V.actions=extras;place(extras,f,32,-215,88,38)
 extras.label=text(extras,9);extras.label:SetPoint('TOP',extras,'BOTTOM',0,0);extras.label:SetText('Action corners')
 local link=CreateFrame('Button',nil,f,'UIPanelButtonTemplate');V.healingLink=link;place(link,f,147,-228,176,24);link:SetText('Healing / Absorbs')
 link:SetScript('OnClick',function()P.OpenHealingSettings()end)
 V.cast=makeCast(f);V.cast:SetPoint('TOP',f,'TOP',0,-177)
 f:Hide()
end
local function valueText(label,bar,value,unit,settings,power)
 local player=unit=='player';local side=player and'RIGHT'or'LEFT'
 local key=player and'priestPlayerValue'or'priestTargetValue'
 label:ClearAllPoints();label:SetPoint(side,bar,side,(player and-4 or 4)+(settings[key..'X']or 0),settings[key..'Y']or 0)
 label:SetJustifyH(side);C.Font(label,settings.priestValueFontSize or 9,'OUTLINE')
 label:SetText(C.Number(value));shown(label,settings[player and'priestPlayerValues'or'priestTargetValues']~=false)
end
local function paintSample(f,settings,now,section,casting,ticker)
 local unit,mini=f.unit,f.mini;local player=unit=='player'
 local colors=section=='Colors'
 local expanded=settings.expandedHealth==true and not mini
 local x=mini and 45 or player and 106 or 7
 local y=mini and-18 or expanded and-22 or-41
 local w,h=mini and 66 or 119,mini and 10 or expanded and 29 or 12
 if expanded and P.ExpandedHealth then x,y,w,h=P.ExpandedHealth.BarGeometry(unit)end
 place(f.hp,f,x,y,w,h);place(f.power,f,x,mini and-29 or-52,w,mini and 6 or 12)
 f.hp:SetStatusBarTexture(P.BarTexture('health'));f.power:SetStatusBarTexture(P.BarTexture('power'))
 local tint=P.NativeAppearance and P.NativeAppearance.UnitColor and P.NativeAppearance.UnitColor(unit)
 tint=tint or(player and GREEN or RED)
 if expanded then f.hp:SetStatusBarColor(tint.r,tint.g,tint.b,1)else f.hp:SetStatusBarColor(0,1,0,1)end
 local power=type(ticker)=='number'and ticker or ticker=='energy'and 3 or ticker=='mana'and 0 or player and UnitPowerType('player')or 0
 local pc=power==1 and RAGE or power==3 and ENERGY or power==2 and FOCUS or power==6 and RUNIC or BLUE
 f.power:SetStatusBarColor(pc[1],pc[2],pc[3],1);f.power:SetValue(.68)
 local pct=unit=='target'and 1 or .60;f.hp:SetValue(pct)
 local suffix=not player and UnitClassification and skins[UnitClassification(unit)]or''
 suffix=suffix or''
 local art=mini and [[Interface\TargetingFrame\UI-TargetofTargetFrame]]or expanded and(MEDIA..'UI-TargetingFrame'..suffix..'.blp')or(NATIVE..suffix)
 f.art:SetTexture(art);f.glow:SetTexture(art)
 if not mini then f.art:SetTexCoord(player and 1 or .09375,player and .09375 or 1,0,.78125);f.glow:SetTexCoord(f.art:GetTexCoord())else f.art:SetTexCoord(0,1,0,1)end
 place(f.nameBg,f,x,-22,w,18);color(f.nameBg,tint,.35);shown(f.nameBg,not expanded and not mini)
 place(f.portrait,f,mini and 5 or player and 42 or 126,mini and-6 or-12,mini and 36 or 64,mini and 36 or 64)
 local animatePlayer=settings.animatedPortraits==2 or settings.animatedPortraits==4
 local showBuff=not animatePlayer and not colors and player and settings.priestPortrait~=false and select(2,UnitClass('player'))=='PRIEST'
 local icon=showBuff and select(3,GetSpellInfo(17))or nil
 local guid=UnitGUID and UnitGUID(unit)
 local animated=not mini and P.ClassPortraits and P.ClassPortraits.Preview and P.ClassPortraits.Preview(f,settings,icon)
 local class=not animated and not icon and not mini and settings[player and'playerClassPortrait'or'targetClassPortrait']==true
 if f.portraitIcon~=icon or f.portraitUnit~=unit or f.portraitGuid~=guid or f.portraitClass~=class then
  f.portrait:SetTexCoord(0,1,0,1)
  if class and P.ClassPortraits and P.ClassPortraits.Paint and P.ClassPortraits.Paint(f.portrait,unit)then
  elseif icon and SetPortraitToTexture then SetPortraitToTexture(f.portrait,icon)
  elseif SetPortraitTexture then SetPortraitTexture(f.portrait,UnitExists(unit)and unit or'player')
  else f.portrait:SetTexture(icon or'Interface\\Icons\\INV_Misc_QuestionMark')end
  f.portraitIcon,f.portraitUnit,f.portraitGuid,f.portraitClass=icon,unit,guid,class
 end
 f.countdown:ClearAllPoints();f.countdown:SetPoint('CENTER',f.portrait,'CENTER',settings.priestPortraitX or 0,settings.priestPortraitY or 0)
 C.Font(f.countdown,settings.priestPortraitSize or 22,'OUTLINE');f.countdown:SetText('8');shown(f.countdown,showBuff and settings.priestPortraitTimer~=false)
 f.name:ClearAllPoints();f.name:SetPoint('BOTTOM',f.hp,'TOP',0,expanded and 3 or 0)
 local threat=unit=='target'and TargetFrame and(TargetFrame.threatNumericIndicator or TargetFrameNumericalThreat)
 local hasThreat=expanded and threat and threat:IsShown()
 shown(f.threat,hasThreat)
 if hasThreat then f.name:ClearAllPoints();f.name:SetPoint('BOTTOM',f.threat,'TOP',0,3)end
 if not expanded then f.name:ClearAllPoints();f.name:SetPoint('CENTER',f,'TOPLEFT',mini and 80 or player and 165 or 66,mini and-10 or-30)end
 local nameWidth=mini and 66 or 119
 local name=UnitName(unit)or(mini and'Target of target'or player and'Player'or'Target')
 f.name:SetSize(nameWidth,14);f.name:SetText(E.FitUnitName and E.FitUnitName(f.name,name,nameWidth)or name)
 f.name:SetTextColor(1,.82,0,1);shown(f.name,not(player and expanded and settings.hideExpandedPlayerName))
 local level=UnitLevel and UnitLevel(unit)or 0;level=tonumber(level)or 0
 f.level:ClearAllPoints();f.level:SetPoint('CENTER',f,'TOPLEFT',player and 53 or 179,-66);f.level:SetText(tostring(level>0 and level or 60));f.level:SetTextColor(1,.82,0,1);shown(f.level,not mini)
 valueText(f.hpText,f.hp,pct*6000,unit,settings);valueText(f.powerText,f.power,power==0 and 3400 or 68,unit,settings,true)
 if mini then f.hpText:Hide();f.powerText:Hide()end
 local N=E.NativeHealPrediction;local cfg=N and N.GetSettings and N.GetSettings()or settings.nativeHealPrediction
 local heals=not colors and section~='Unit frame shields'and cfg and cfg.enabled~=false and cfg[unit]~=false and pct<1
 local inset=mini and 0 or expanded and 0 or 2
 local dh=math.max(1,h-2*inset);local direct,a,hot,ha
 if N and N.Palette then direct,a=N.Palette('direct');hot,ha=N.Palette('hot')end
 if heals and direct then
  place(f.heal,f.hp,pct*w,-inset,.15*w,dh);color(f.heal,direct);f.heal:SetAlpha(a);shown(f.heal,cfg.direct~=false)
  local path=P.BarTexture('health')
  if f.healPath~=path then f.heal:SetTexture(path);f.hot:SetTexture(path);f.healPath=path end
  place(f.hot,f.hp,(pct+(cfg.direct~=false and .15 or 0))*w,-inset,.12*w,dh);color(f.hot,hot);f.hot:SetAlpha(ha);shown(f.hot,cfg.hots~=false)
 else f.heal:Hide();f.hot:Hide()end
 local absorbKey=player and'priestAbsorbPlayer'or mini and'priestAbsorbTargetTarget'or'priestAbsorbTarget'
 if not colors and section~='Unit frame healing'and settings[absorbKey]~=false then
  f.absorb:Show()
  if pct<1 then P.DrawAbsorbPiece(f.shield,f.hp,pct*w,.24*w,h,2,inset)else f.shield:Hide()end
  P.DrawAbsorbEdge(f.absorb,f.hp,2,pct==1,inset)
 else f.absorb:Hide()end
 local formMana=not colors and player and select(2,UnitClass('player'))=='DRUID'and(power==1 or power==3)and PlayerFrameAlternateManaBar
 if formMana then
  place(f.extra,f,114,-65,formMana:GetWidth(),formMana:GetHeight())
  local fill=formMana:GetStatusBarTexture()
  f.extra:SetStatusBarTexture(fill and fill:GetTexture()or [[Interface\TargetingFrame\UI-StatusBar]])
  f.extra:SetStatusBarColor(formMana:GetStatusBarColor());f.extra:SetValue(.6)
  valueText(f.extraText,f.extra,2040,unit,settings,true)
 else
  shown(f.extraText,false)
 end
 shown(f.extra,formMana)
 if not colors and player and E.PlayerTimers and E.PlayerTimers.RenderPreviewRing then
  local bar=power==3 and f.power or formMana and f.extra or power==0 and f.power or nil
  E.PlayerTimers.RenderPreviewRing(f.labels,f.level,casting,bar,ticker)
 end
 shown(f.glow,not colors and player and settings.playerCombatGlow~=false)
 if not colors and player and settings.playerCombatGlow~=false then f.glow:SetAlpha(.55+.2*math.cos(now*math.pi*2/1.2))end
 local fade=section=='Visibility outside combat'and settings[player and'playerFadeOutOfCombat'or'targetFadeOutOfCombat']
 f:SetAlpha(fade and (settings.unitFadeOpacity or 35)/100 or 1)
 if unit=='target'and P.TargetRange and (not section or section=='Target range')then P.TargetRange.Preview(f.labels,settings,f.portrait)end
 if ticker=='energy'then f.caption:SetText(settings.energyTicker and'Energy regeneration'or'Energy in combat')
 elseif ticker=='mana'then f.caption:SetText(casting and'After spending mana'or'Regenerating mana')
 else f.caption:SetText(player and'Player'or mini and'Target of target'or'Target')end
 f.expanded,f.healthInset=expanded,inset
end
function V.RenderColors(view,bar,power,tint,weight)
 local sample=view.colorSample
 if not sample then
  sample=makeSample(view,'player',0,0);view.colorSample=sample
  sample:ClearAllPoints();sample:SetPoint('TOP',view,'TOP',-16,0)
  sample.caption:Hide()
 end
 paintSample(sample,E.Settings('playerframe'),0,'Colors',false,power)
 local fill=bar==1 and sample.hp or bar==2 and sample.power
 if not fill or weight<=0 then return end
 local r,g,b,a=fill:GetStatusBarColor()
 local x,y,z=C.Color(tint)
 fill:SetStatusBarColor(r+(x-r)*weight,g+(y-g)*weight,b+(z-b)*weight,a)
end
local function paintActions(actions,settings,embedded)
 local fraction=(settings.priestRangeSize or 15)/100;local alpha=(settings.priestRangeStrength or 100)/100
 for i,cell in ipairs(actions.icons)do
  local on=settings[i==1 and'priestRangeTint'or'priestManaTint']~=false
  P.PaintActionCorners(cell.corners,on and i==1,on and i==2,fraction,alpha,32)
  shown(cell,embedded or on)
 end
 shown(actions,embedded or settings.priestRangeTint~=false or settings.priestManaTint~=false)
end
local function paintCast(cast,settings,progress,embedded)
 local renderer=E.Resources and E.Resources.HorizontalTimers
 local custom=renderer and (E.Settings('resources').horizontalTimers or{}).cast==true
 shown(cast,embedded or custom)
 if not custom and not embedded then return end
 local width,height=195,13;if renderer then width,height=renderer.Size('cast')end
 local resource=E.Settings('resources');local lanes=resource.lanes or{}
 cast:SetSize(width,height);cast:SetValue(progress)
 cast:SetStatusBarTexture([[Interface\TargetingFrame\UI-StatusBar]])
 cast:SetStatusBarColor(C.Color(lanes.castColor,{1,.7,0,1}))
 local borderless=renderer and renderer.Borderless('cast')
 cast:SetBackdrop({edgeFile=WHITE,edgeSize=1});cast:SetBackdropBorderColor(.53,.47,.36,borderless and 0 or 1)
 C.Font(cast.label,math.max(7,math.min(15,height-2)),'OUTLINE')
 cast.label:ClearAllPoints();cast.label:SetPoint('RIGHT',cast,'RIGHT',-5,0);cast.label:SetText('0.9')
 cast.spark:SetSize(9,height+5);cast.spark:ClearAllPoints();cast.spark:SetPoint('CENTER',cast,'LEFT',width*progress,0)
 shown(cast.spark,resource.castSpark~=false)
end
-- Separate per-pane samples. The movable preview and live frames retain
-- their own parents, events and settings lifecycles.
function V.RenderEmbedded(view,section)
 local panel=view.unitFrameSample
 if not panel then
  panel=CreateFrame('Frame',nil,view);view.unitFrameSample=panel;panel:SetAllPoints(view)
  local clip=CreateFrame('ScrollFrame',nil,panel);clip:SetAllPoints(panel);clip:EnableMouse(false)
  panel.content=CreateFrame('Frame',nil,clip);clip:SetScrollChild(panel.content)
  panel.scene=CreateFrame('Frame',nil,panel.content);panel.scene:SetPoint('CENTER',panel.content,'CENTER',0,-2)
 end
 local title=section.title
 local settings=E.Settings('playerframe');local scene=panel.scene
 -- Unit samples already scale to fit. Keep their coordinates in the settings
 -- page's space, with no nested scrolling surface between it and the portrait.
 local host=(title=='Action button range and mana'or section.id=='horizontal_timers')and panel.content or panel
 if scene:GetParent()~=host then
  scene:ClearAllPoints();scene:SetParent(host);scene:SetPoint('CENTER',host,'CENTER',0,-2)
 end
 panel.content:SetSize(view:GetWidth(),view:GetHeight());panel:Show()
 for _,unit in ipairs({'player','target','casting','actions','cast','range'})do if panel[unit]then panel[unit]:Hide()end end
 if panel.xp then panel.xp:Hide()end
 if panel.xpFill then panel.xpFill:Hide()end
 if title=='Action button range and mana'then
  if not panel.actions then panel.actions=makeActions(scene);panel.actions:SetPoint('CENTER',scene,'CENTER',4,-4)end
  scene:SetSize(110,64);scene:SetScale(view.featureZoom and math.min((view:GetWidth()-16)/110,(view:GetHeight()-8)/64)or 1);paintActions(panel.actions,settings,true)
 elseif section.id=='target_range'then
  if not panel.range then
   panel.range=makeSample(scene,'target',16,-68);panel.range.caption:Hide()
  end
  scene:SetSize(350,176);scene:SetScale(math.min(1,(view:GetWidth()-14)/350,(view:GetHeight()-6)/176))
  panel.range:Show();paintSample(panel.range,settings,0,title,false)
 elseif section.id=='experience'then
  local I=E.Interface
  if not panel.player then panel.player=makeSample(scene,'player',0,0)end
  local player=panel.player
  local levelCircle=C.Get('interface','experience.levelCircle',false)
  local besideName=not levelCircle and settings.expandedHealth and not settings.hideExpandedPlayerName
  local width=besideName and 272 or 232
  scene:SetSize(width,100);scene:SetScale(math.min(1.45,(view:GetWidth()-20)/width,(view:GetHeight()-14)/100))
  paintSample(player,settings,0,title,false)
  player.caption:Hide();player.glow:Hide()
  local progress,rested=I.XPSampleProgress()
  if levelCircle then
   local r,g,b=I.XPCircleColor(progress)
   local manaRing=player.labels.stormPreviewManaRing
   if manaRing then manaRing:Hide()end
   player.level:SetText(tostring(math.floor(progress*100)));player.level:SetTextColor(r,g,b,1)
   if C.FontLevelCircle then C.FontLevelCircle(player.level)end
   if C.PaintLevelFill then
    if not panel.xpFill then
     local fill=CreateFrame('Frame',nil,player.labels);panel.xpFill=fill
     fill:SetSize(22,22);fill:SetFrameLevel(player.labels:GetFrameLevel())
     fill:SetPoint('CENTER',player,'TOPLEFT',53,-66)
    end
    C.CenterLevelDigits(player.level,panel.xpFill)
    C.PaintLevelFill(panel.xpFill,progress,r*.76,g*.76,b*.76)
    panel.xpFill:Show()
   end
   player.level:Show()
  else
   if not panel.xp then panel.xp=text(player.labels,9);panel.xp:SetSize(47,13)end
   local pos=C.Get('interface','experience.readoutPosition',{})
   local offset=besideName and I.XPNameReadoutOffset(player.name)
   panel.xp:ClearAllPoints()
   panel.xp:SetJustifyH(offset and'LEFT'or'CENTER')
   if offset then panel.xp:SetPoint('LEFT',player.name,'CENTER',offset,0)
   elseif type(pos)=='table'and pos.x and pos.y then panel.xp:SetPoint('CENTER',player,'CENTER',pos.x,pos.y)
   else panel.xp:SetPoint('TOPLEFT',player,'TOPLEFT',62,-77)end
   if rested>0 then panel.xp:SetTextColor(.52,.78,1,1)else panel.xp:SetTextColor(.83,.61,1,1)end
   panel.xp:SetText(('%0.1f%%'):format(progress*100));panel.xp:Show()
  end
  player:Show()
 elseif section.id=='horizontal_timers'then
  if not panel.cast then panel.cast=makeCast(scene);panel.cast:SetPoint('CENTER',scene,'CENTER')end
  scene:SetSize(410,80);scene:SetScale(math.min(1,(view:GetWidth()-20)/410));paintCast(panel.cast,settings,.66,true)
 elseif title=='Energy ticker'then
  if not panel.player then panel.player=makeSample(scene,'player',0,0)end
  scene:SetSize(232,104);scene:SetScale(math.min(1,(view:GetWidth()-14)/232,(view:GetHeight()-6)/104))
  panel.player.caption:Show()
  paintSample(panel.player,settings,0,title,false,'energy')
  panel.player:Show()
 else
  if not panel.player then panel.player=makeSample(scene,'player',0,0)end
  local timers=section.id=='power_tickers'or title=='Five-second rule'
  local key=timers and'casting'or'target'
  if not panel[key]then panel[key]=makeSample(scene,key=='casting'and'player'or'target',242,0)end
  scene:SetSize(474,104);scene:SetScale(math.min(1,(view:GetWidth()-14)/474,(view:GetHeight()-6)/104))
  C.Font(panel.player.level,10,'OUTLINE')
  panel.player.caption:Show()
  local second=timers and(section.id=='power_tickers'and settings.energyTicker and'energy'or'mana')or nil
  panel.player:Show();panel[key]:Show()
  paintSample(panel.player,settings,0,title,false,timers and'mana'or nil)
  paintSample(panel[key],settings,0,title,second=='mana',second)
 end
end
function V.Refresh()
 if not V.active then return end
 if not E.ModuleEnabled('playerframe')then P.Preview(false);return end
 local scale=E.GetConfigScale and E.GetConfigScale()or .67
 if V.scale~=scale then V.root:SetScale(scale);V.scale=scale end
 local settings=E.Settings('playerframe');local now=GetTime()
 shown(V.healingLink,not(E.Setup and E.Setup.active))
 for _,unit in ipairs(units)do paintSample(V.samples[unit],settings,now)end
 paintActions(V.actions,settings)
 paintCast(V.cast,settings,(now%2.5)/2.5)
end
function P.Preview(value)
 if value==false then V.active=false;if V.root then V.root:Hide();V.root:SetScript('OnUpdate',nil)end;return false end
 if InCombatLockdown()or not E.ModuleEnabled('playerframe')then return false end
 make();V.active=true
 if not V.moved then V.root:ClearAllPoints();V.root:SetPoint('CENTER',UIParent,'CENTER',250,-80)end
 V.root:Show();V.Refresh();V.elapsed=0
 V.root:SetScript('OnUpdate',function(_,dt)V.elapsed=V.elapsed+dt;if V.elapsed>=.1 then V.elapsed=0;V.Refresh()end end)
 return true
end
function P.StopPreview()P.Preview(false)end
local apply=P.ApplySettings
P.ApplySettings=function(...)local a,b=apply(...);V.Refresh();return a,b end
end

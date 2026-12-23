-- In-panel examples use their own regions and read settings only.
do
local E=EpochModsStormscion
local U=E.ResourceConfigUI
local white=[[Interface\Buttons\WHITE8X8]]
local status=[[Interface\TargetingFrame\UI-StatusBar]]
local art=[[Interface\Icons\]]
local colors={
 gold={1,.79,.35},ink={.93,.92,.88},muted={.66,.71,.75},back={.065,.075,.083},
 blue={.28,.59,.95},green={.32,.82,.33},red={.83,.23,.19},purple={.65,.38,.91},
}
local function clamp(value,lo,hi,fallback)return math.max(lo,math.min(hi,tonumber(value)or fallback))end
local function rgba(value,fallback)
 if type(value)=='table'then
  local r,g,b=value.r or value[1],value.g or value[2],value.b or value[3]
  if r and g and b then return {r,g,b,value.a or value[4]or 1}end
 end
 return fallback
end
local function place(region,frame,x,y,w,h)
 region:ClearAllPoints();region:SetPoint('TOPLEFT',frame,'TOPLEFT',x,-y);region:SetWidth(w);region:SetHeight(h)
end
local function paint(view,x,y,w,h,color,texture,crop,alpha,layer)
 if w<=0 or h<=0 then return end
 local index=view.textureCount+1;view.textureCount=index
 local region=view.textures[index]
 if not region then region=view:CreateTexture(nil,'ARTWORK');view.textures[index]=region end
 if region.SetDrawLayer then region:SetDrawLayer(layer or'ARTWORK')end
 region:SetTexture(texture or white)
 if crop then region:SetTexCoord(.08,.92,.08,.92)else region:SetTexCoord(0,1,0,1)end
 region:SetVertexColor(color[1],color[2],color[3],alpha or color[4]or 1)
 place(region,view,x,y,w,h);region:Show()
 return region
end
local function text(view,value,x,y,width,size,color,align,tone)
 local index=view.labelCount+1;view.labelCount=index
 local label=view.labels[index]
 if not label then label=U.Text(view.labelsHost,'',0,0,size,width);view.labels[index]=label end
 U.Font(label,size,'OUTLINE',not tone);label:SetJustifyH(align or'LEFT');label:SetJustifyV('MIDDLE')
 if tone then E.UIControls.TextTone(label,tone,color)
 else label:SetTextColor(unpack(color or colors.ink))end
 label:SetText(value or'')
 local height=tone and E.ConfigFontSize(size)or size
 place(label,view,x,y,width,height+4);label:Show()
 return label
end
local function icon(view,key,x,y,size,rim,alpha)
 paint(view,x,y,size,size,rim or{.40,.36,.30},nil,nil,alpha,'BORDER')
 paint(view,x+1,y+1,size-2,size-2,colors.back,nil,nil,alpha)
 local texture=type(key)=='number'and key or key and(key:find('\\',1,true)and key or art..key)or [[Interface\Buttons\UI-EmptySlot]]
 paint(view,x+2,y+2,size-4,size-4,colors.ink,texture,key,alpha,'OVERLAY')
end
local function bar(view,x,y,w,h,value,color,texture)
 local index=view.barCount+1;view.barCount=index
 local meter=view.bars[index]
 if not meter then
  meter=CreateFrame('StatusBar',nil,view);view.bars[index]=meter
  meter:SetMinMaxValues(0,1)
  meter:SetBackdrop({edgeFile=white,edgeSize=1})
  meter:SetBackdropBorderColor(.45,.40,.32,1)
  local track=meter:CreateTexture(nil,'BACKGROUND')
  track:SetTexture(white);track:SetVertexColor(unpack(colors.back));track:SetAllPoints(meter)
  meter.accent=meter:CreateTexture(nil,'OVERLAY')
  meter.secondary=meter:CreateTexture(nil,'OVERLAY')
 end
 place(meter,view,x,y,w,h)
 meter:SetStatusBarTexture(texture or status);meter:SetStatusBarColor(color[1],color[2],color[3],color[4]or 1)
 meter:SetValue(value);meter:SetAlpha(1);meter.accent:Hide();meter.secondary:Hide();meter:Show()
 return meter
end
local function accent(meter,x,y,w,h,color,texture,alpha,secondary)
 local region=secondary and meter.secondary or meter.accent
 place(region,meter,x,y,w,h);region:SetTexture(texture or white)
 region:SetVertexColor(color[1],color[2],color[3],alpha or 1);region:Show()
end
local function top(view,value)text(view,value,11,8,view:GetWidth()-22,10,colors.gold)end
local function foot(view,value)text(view,value,11,view:GetHeight()-21,view:GetWidth()-22,9,colors.muted)end
local function centeredIcons(view,count,size,gap)
 size=math.min(size,math.floor((view:GetWidth()-24-(count-1)*gap)/count))
 return (view:GetWidth()-count*size-(count-1)*gap)/2,size
end
local function lookup(module,view)
 local profile=view and view.savedSampleProfile
 if not profile then return function(key,fallback)return U.Get(module,key,fallback)end end
 return function(key,fallback)
  local value=profile[module]
  for part in key:gmatch('[^.]+')do
   if type(value)~='table'then return fallback end
   value=value[part]
   if value==nil then return fallback end
  end
  return value
 end
end
local bagItems={
 {'INV_Misc_Rune_01'}, {'INV_Letter_15','gold'}, {'INV_Misc_Herb_07'}, {'INV_Potion_76'},
 {'INV_Potion_54'}, {'INV_Fabric_Linen_02'}, {'INV_Wand_07','purple'}, {'INV_Sword_04','blue'},
 {'INV_Chest_Cloth_17','green'}, {'INV_Boots_05'}, {'INV_Jewelry_Ring_05','blue'}, {'INV_Shield_06','green'},
}
local function bagItem(view,index,x,y,size,borders,alpha)
 local entry=bagItems[index]
 icon(view,entry[1],x,y,size,(borders or entry[2]=='gold')and colors[entry[2]],alpha)
end
local function bags(view,section,get)
 local borders=get('equipmentQualityBorders',true)
 local id=section.id or section.title
 if id=='Sorting'or section.positioning then
  local grouped=get('groupSimilar',true)
  top(view,grouped and'Equipment group'or'Bag slot order')
  local order=get('qualityFirst',true)and grouped and{7,8,9,10}or{9,10,7,8}
  for index,key in ipairs(order)do
   local x=17+(index-1)*53
   bagItem(view,key,x,37,34,borders)
   if index<4 then text(view,'>',x+36,45,13,11,colors.gold)end
  end
  foot(view,get('sortByValue',true)and'Vendor value breaks ties within each group.'or'Order within groups follows subcategory and name.')
 elseif id=='Equipment quality borders'then
  top(view,'Equipment and quest borders')
  local names={'Uncommon','Rare','Epic','Quest'}
  local start,size=centeredIcons(view,4,view.featureZoom and 49 or 34,24)
  for index,key in ipairs({9,8,7,2})do
   local x=start+(index-1)*(size+24)
   bagItem(view,key,x,28,size,borders)
   text(view,names[index],x-9,29+size,size+18,9,(borders or key==2)and colors[bagItems[key][2]]or colors.muted,'CENTER')
  end
  foot(view,get('excludeBagBarQualityBorders',true)and'Equipped bag buttons are excluded.'or'Equipped bag buttons can receive a border.')
 elseif id=='search'then
  top(view,'Backpack search')
  local enabled=get('search.enabled',true)
  if enabled then
   paint(view,15,30,199,18,{.33,.31,.27});paint(view,16,31,197,16,colors.back)
   text(view,'mana',23,31,180,10)
  end
  for index,key in ipairs({3,5,4,9,6,1})do
   bagItem(view,key,15+(index-1)*33,enabled and 54 or 42,28,borders,enabled and key~=4 and .27 or 1)
  end
  foot(view,enabled and'Matching items stay bright.'or'Search is disabled.')
 else
  local unified=get('unified.enabled',false)
  local columns=clamp(get('unified.columns'),3,18,3)
  if columns==3 then columns=8 end
  local count=unified and columns or 8
  local size=math.min(27,math.floor((view:GetWidth()-44)/count)-2,clamp(get('unified.scale'),50,150,100)*.27)
  local pinned=get('hearthstoneCorner','topleft')
  top(view,unified and'Unified backpack'or'Separate carried bags')
  for row=0,1 do for index=1,count do
   local key=(index+row*count-1)%#bagItems+1
   if id=='Hearthstone position'then
    local corner=(row==0 and'top'or'bottom')..(index==1 and'left'or index==count and'right'or'')
    key=corner==pinned and 1 or math.max(2,key)
   end
   local x=14+(index-1)*(size+2)+(not unified and index>4 and 9 or 0)
   local y=29+row*(size+2)
   local slot=row*count+index
   if view.setupPreview and GetContainerNumSlots and GetContainerItemInfo and slot<=GetContainerNumSlots(0)then
    local texture,stack,_,quality=GetContainerItemInfo(0,slot)
    local tint=borders and quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    icon(view,texture,x,y,size,tint and {tint.r,tint.g,tint.b})
    if stack and stack>1 then text(view,tostring(stack),x,y+size-13,size-2,9,colors.ink,'RIGHT')end
   else bagItem(view,key,x,y,size,borders)end
  end end
  foot(view,unified and(columns..' columns  /  '..get('unified.scale',100)..'% scale')or'Bag affinities apply in separate windows.')
 end
end
local function resources(view,section,get)
 if section.id=='shield'then
  top(view,'Shield segment')
  if not get('shield.enabled',false)then foot(view,'Shield segment is disabled.');return end
 end
 local health=rgba(get('health.color'),colors.green)
 local cat=view.sampleScene=='cat'
 local manaTick=view.sampleScene=='manaTick'
 local power=cat and rgba(get('druidEnergy.color'),colors.gold)or rgba(get('mana.color'),colors.blue)
 local width=clamp(get('common.width'),8,60,26)
 local cast=rgba(get('lanes.castColor'),colors.gold)
 local channel=get('lanes.separateChannelColor',false)
 local manaOn=get('mana.enabled',true)
 local hpOn=get('health.enabled',true)
 local shieldOn=get('shield.enabled',false)
 local merge=shieldOn and hpOn and get('shield.displayMode',1)==2
 local shield=rgba(get('shield.color'),colors.gold)
 local right=view:GetWidth()-100
 top(view,cat and'Cat Form'or manaTick and'Mana regeneration'or view.sampleScene=='healing'and'Incoming heal'or(section.id=='lane_appearance'and(channel and'Channel color'or'Cast color')or'Resource segments'))
 local x=math.floor(view:GetWidth()*.28)
 local rounded=[[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\SegmentCurved.tga]]
 for i=0,7 do
  local curve=math.sin(i/7*math.pi)*10
  local y=28+i*7
  if manaOn then paint(view,x-curve,y,width,6,power,rounded,nil,i>1 and 1 or .27)end
  if hpOn then
   local incoming=view.sampleScene=='healing'and i<2
   paint(view,right+curve,y,width,6,health,rounded,nil,incoming and .58 or (i>0 and 1 or .27))
  end
  if shieldOn and i>=3 then
   if merge then
    local shell=math.max(1,6*clamp(get('shield.shellThickness'),5,50,15)/100)
    paint(view,right+curve,y,width,shell,shield,rounded,nil,nil,'OVERLAY')
   else
    local anchor=get('shield.attach',1)==2 and x-width-26 or right-width-18
    paint(view,anchor+(anchor<x and-curve or curve),y,width,6,shield,rounded)
   end
  end
 end
 if get('lanes.enabled',true)and get('lanes.timerDisplayMode','all')~='off'then
  paint(view,x-23,30,clamp(get('lanes.castWidth'),3,20,8)*.75,49,channel and rgba(get('lanes.channelColor'),colors.blue)or cast)
  paint(view,right+width+15,38,2,41,rgba(get('lanes.hotColor'),colors.green))
 end
 if get('common.textEnabled',true)then
  local mode=get('readoutFormat',2)
  for i,kind in ipairs({'mana','health'})do
   if get(kind..'.enabled',true)then
    local at=i==1 and x or right;local color=i==1 and power or health
    local value=get('common.abbreviated',true)and(i==1 and'2.9k'or'2.1k')or(i==1 and'2900'or'2100')
    if cat and i==1 then value='68' end
    local percent=i==1 and(cat and'68%'or'58%')or'72%'
    text(view,mode==3 and percent or value,at-5,83,58,10,color)
    if mode==5 then text(view,percent,at-5,97,58,9,colors.ink)end
   end
  end
 end
 if cat or manaTick then
  local lanes=E.Resources and E.Resources.TimerLanes
  if lanes and lanes.PaintTickerFill then
   local ticker=view.tickerSample
   if not ticker then ticker=CreateFrame('Frame',nil,view);view.tickerSample=ticker;ticker:SetSize(40,40)end
   ticker:ClearAllPoints();ticker:SetPoint('CENTER',view,'TOPLEFT',math.floor(view:GetWidth()/2),-57)
   local phase=view.sampleClock and (view.sampleClock%2)/2 or .68
   local gain=cat and 20 or 45
   local alpha=view.sampleClock and math.max(0,1-phase/.23)or .84
   lanes.PaintTickerFill(ticker,34,phase,power[1],power[2],power[3],1,gain,alpha)
   ticker:Show()
  end
 end
end
local function hexColor(hex)
 local value=type(hex)=='string'and hex:gsub('^#','')or''
 if not value:match('^%x%x%x%x%x%x$')then return colors.gold end
 return {tonumber(value:sub(1,2),16)/255,tonumber(value:sub(3,4),16)/255,tonumber(value:sub(5,6),16)/255}
end
local function nameplates(view,section,get)
 local title=section.title
 local aura=title:lower():find('aura')or title=='Buffs'or title=='Debuffs'
 local hover=title=='Name color on hover'
 local casting=view.sampleScene=='casting'
 local width=100+clamp(get('npScalePercent'),20,150,57.5)*.9
 local x=math.floor((view:GetWidth()-width)/2)
 local size=clamp(get('npNameSizePercent'),25,100,67)*.12+5
 if hover and get('npNameHoverFull',true)then size=17 end
 top(view,casting and'Enemy casting'or hover and'Hovered nameplate'or aura and'Enemy aura positions'or'Enemy nameplate')
 text(view,'Jungle Stalker',x,65-size,width,size,hover and get('npNameHoverColorEnabled',true)and hexColor(get('npNameHoverColor'))or colors.ink,'CENTER')
 bar(view,x,69,width-28,12,.7,colors.red)
 paint(view,x+width-27,68,27,14,{.37,.24,.05});text(view,'41',x+width-26,68,25,10,colors.gold,'CENTER')
 if get('npAlwaysHealth',true)or(hover and get('npHoverHealth',true))then text(view,'2.1k',x,68,width-28,10,colors.ink,'CENTER')end
 if casting then
  bar(view,x,89,width-28,11,.65,colors.gold)
  text(view,'Fireball',x,86,width-28,10,colors.ink,'CENTER')
 end
 if casting or not(aura and get('npDots',true))then return end
 local iconSize=clamp(get('npIconSize'),8,23,18)
 for i,prefix in ipairs({'npDebuff','npBuff'})do
  if get(i==1 and'npDebuffs'or'npBuffs',i==1)then
   local anchor=get(prefix..'Anchor',i==1 and 1 or 2)
   local xx=anchor==3 and x-iconSize-6 or anchor==4 and x+width+6 or x+width/2-iconSize/2
   local yy=anchor==1 and 23 or anchor==2 and 86 or 67
   xx=clamp(xx+clamp(get(i==1 and'npXOffset'or'npBuffXOffset'),-200,200,0)*.2,5,view:GetWidth()-iconSize-5,xx)
   yy=clamp(yy-clamp(get(i==1 and'npYOffset'or'npBuffYOffset'),-200,200,0)*.2,21,view:GetHeight()-iconSize-6,yy)
   icon(view,i==1 and'Spell_Shadow_ShadowWordPain'or'Spell_Holy_PowerWordShield',xx,yy,iconSize,i==1 and colors.red or colors.blue)
  end
 end
end
local function units(view,section,get)
 local id=section.title
 if id=='Blizzard cast bar'then
  top(view,'Blizzard player cast bar')
  local visibility=E.Resources and E.Resources.NativeCastVisibility
  local native=CastingBarFrame or PlayerCastingBarFrame
  if native and visibility and visibility.IsHiding(native)then
   foot(view,'Hidden by Storm UI.');return
  end
  local custom=get('castBarAdjust',false)
  local scale=custom and clamp(get('castBarScale'),50,150,100)/100 or 1
  local w=custom and math.min(view:GetWidth()-42,clamp(get('castBarWidth'),70,260,145)*scale)or 160
  local h=custom and math.min(33,clamp(get('castBarHeight'),5,24,10)*scale)or 10
  local x=(view:GetWidth()-w)/2
  local meter=bar(view,x,57,w,h,.66,colors.gold)
  local border=custom and rgba(get('castBarBorderColor'),colors.gold)or{.45,.40,.32,1}
  meter:SetBackdropBorderColor(unpack(border))
  if not custom or not get('castBarHideSpark',false)then accent(meter,w*.66-2,-2,3,h+4,{1,.95,.72})end
  text(view,'Flash Heal',x,40,w,10,colors.ink,'CENTER')
 elseif id=='Action button range and mana'then
  top(view,'Action button corners')
  icon(view,'Spell_Holy_FlashHeal',30,34,40);icon(view,'Spell_Shadow_ShadowWordPain',82,34,40)
  local size=clamp(get('priestRangeSize'),1,100,15)*.36
  local alpha=clamp(get('priestRangeStrength'),0,100,100)/100
  if get('priestRangeTint',false)then paint(view,32,36,size,size,colors.red,nil,nil,alpha,'OVERLAY')end
  if get('priestManaTint',false)then paint(view,84,36,size,size,colors.blue,nil,nil,alpha,'OVERLAY')end
  foot(view,'Out of range  /  Insufficient mana')
 else
  local expanded=get('expandedHealth',false)
  local texture=E.PlayerFrame and E.PlayerFrame.BarTexture and E.PlayerFrame.BarTexture(nil,view.sampleCompare and get('unitBarTexture',1))
  local width=math.floor((view:GetWidth()-53)/2)-46
  top(view,id=='Visibility outside combat'and'Outside combat'or expanded and'Expanded health'or'Player and target')
  local function drawUnit(name,x,portrait,health,power,hpText,mpText,alpha,showValues,isPlayer)
   icon(view,portrait,x,43,35,colors.gold,alpha)
   local left=x+42
   text(view,name,left,30,width,10,colors.gold)
   local y=expanded and 44 or 46
   local meter=bar(view,left,y,width,expanded and 25 or 13,health,
    {isPlayer and .29 or .81,isPlayer and .72 or .24,.24,alpha},texture)
   bar(view,left,74,width,12,power,{.20,.45,.96,alpha},texture)
   if showValues then
    local font=clamp(get('priestValueFontSize'),6,15,9)
    text(view,hpText,left+4,y+(expanded and 4 or -1),width-8,font,{.93,.95,.96,alpha},'RIGHT')
    text(view,mpText,left+4,72,width-8,math.min(font,11),{.93,.95,.96,alpha},'RIGHT')
   end
   if isPlayer and id=='Health and power bars'and get('playerCombatGlow',false)then
    accent(meter,0,-2,width,2,colors.red)
   end
  end
  local outside=id=='Visibility outside combat'and clamp(get('unitFadeOpacity'),10,100,35)/100 or 1
  local pArt=get('playerClassPortrait',false)and'Spell_Holy_InnerFire'or'INV_Misc_Head_Human_02'
  if id=='Five-second rule'and get('priestFiveSecond',true)then pArt='Spell_Frost_Stun'end
  local tArt=get('targetClassPortrait',false)and'Ability_BackStab'or'Ability_Hunter_Pet_Cat'
  drawUnit('Player',17,pArt,.79,.61,'2.1k','2.9k',get('playerFadeOutOfCombat',false)and outside or 1,get('priestPlayerValues',true),true)
  drawUnit('Target',math.floor(view:GetWidth()/2)+4,tArt,.66,.45,'1.8k','980',get('targetFadeOutOfCombat',false)and outside or 1,get('priestTargetValues',true))
 end
end
local auraArt={'Spell_Holy_PowerWordShield','Spell_Holy_Renew','Spell_Holy_Devotion','Spell_Shadow_ShadowWordPain','Spell_Nature_NullifyPoison'}
local debuffTypes={'magic','disease','curse','poison','other'}
local debuffLabels={magic='Magic',disease='Disease',curse='Curse',poison='Poison',other='Other'}
local debuffArt={magic='Spell_Frost_FrostBolt02',disease='Spell_Nature_NullifyDisease',curse='Spell_Shadow_CurseOfTounges',
 poison='Spell_Nature_CorrosiveBreath',other='Ability_Gouge'}
local function debuffExample(view,section,get)
 local order=section.title=='Debuff type priority'and get('debuffPriorityOrder',debuffTypes)or debuffTypes
 local defaults=E.CPA.schemas.auras and E.CPA.schemas.auras.colors
 defaults=defaults and defaults.defaults
 local start,size=centeredIcons(view,#debuffTypes,54,24)
 for i=1,#debuffTypes do
  local key=order[i]or debuffTypes[i]
  local tint=rgba(get('debuffColors.'..key),rgba(defaults and defaults[key],colors.blue))
  local x=start+(i-1)*(size+24)
  paint(view,x-7,16,size+14,68,tint,nil,nil,.36,'BACKGROUND')
  icon(view,debuffArt[key],x,23,size,tint)
  text(view,debuffLabels[key],x-7,87,size+14,10,tint,'CENTER')
 end
end
local function auras(view,section,get)
 local title=section.title
 local debuff=title=='Debuffs'or title=='Debuff backdrop'or title=='Debuff type colors'
 local kind=debuff and'Debuff'or'Buff';local prefix=kind:lower()
 local native=title=='Blizzard aura frames'
 local enabled=native and not get('hideBlizzard'..kind..'s',false)or not native and get('showCPA'..kind..'s',true)
 local tracker=section.id=='tracker_missing'and'missing'or section.id=='tracker_procs'and'procs'
  or section.id=='tracker_priorityDebuffs'and'priorityDebuffs'or section.id=='tracker_cooldowns'and'cooldowns'
 local trackerKey=tracker and('trackers.'..tracker..'.')
 if tracker then enabled=get(trackerKey..'enabled',true)end
 top(view,tracker and title or debuff and'Debuff row'or'Buff row')
 if not enabled then foot(view,'This row is hidden.');return end
 local sizeKey=tracker and(trackerKey..'size')or(prefix..'IconSize')
 local scaleKey=tracker and(trackerKey..'scale')or(prefix..'Scale')
 local perKey=tracker and(trackerKey..'perLine')or(prefix..'IconsPerRow')
 local limitKey=tracker and(trackerKey..'limit')or(prefix..'Limit')
 local size=math.min(36,math.max(13,clamp(get(sizeKey),12,64,28)*clamp(get(scaleKey),.25,2,1)))
 local per=clamp(get(perKey),1,20,6)
 local count=clamp(get(limitKey),1,5,5)
 local entries=tracker and get(trackerKey..'items',{})
 local alpha=tracker and clamp(get(trackerKey..'opacity'),0,100,100)/100 or 1
 if tracker=='cooldowns'then alpha=alpha*.65 end
 local rows=math.ceil(count/per)
 local step=math.min(size+10,math.floor(67/rows))
 if rows>1 then size=math.min(size,step-3)end
 local start,gap=19,7
 if view.featureZoom then
  gap=clamp(get(tracker and(trackerKey..'gap')or(prefix..'Gap')),0,20,2)
  local columns=math.min(count,per)
  start,size=centeredIcons(view,columns,math.min(63,math.floor(78/rows)-10),gap)
  step=size+10
 end
 if title=='Debuff backdrop'and get('priestDebuffBackground',false)then
  paint(view,14,22,view:GetWidth()-28,75,rgba(get('debuffColors.magic'),colors.blue),nil,nil,clamp(get('debuffBackgroundOpacity'),0,100,50)/100)
 end
 for i=1,count do
  local x=start+((i-1)%per)*(size+gap);local y=29+math.floor((i-1)/per)*step
  local entry=entries and entries[i]
  local texture=entry and GetSpellInfo and select(3,GetSpellInfo(entry.id))
  icon(view,texture or auraArt[debuff and((i+2)%#auraArt+1)or i],x,y,size,debuff and rgba(get('debuffColors.magic'),colors.blue)or colors.gold,alpha)
  if not tracker and not get('hide'..kind..'Swipe',false)and size>=20 then paint(view,x+3,y+3,size*.46,size-6,colors.back,nil,nil,.49,'OVERLAY')end
  local countdown=get('countdownDisplay',2)
  local showTime=tracker and get(trackerKey..'showDuration',false)
   or not tracker and (countdown<=2 or countdown<=4 and debuff)
  if showTime and size>=20 then
   local below=not tracker and (countdown==2 or countdown==4)
   text(view,i==1 and'12s'or'2m',x,y+(below and size or size-11),size,8,colors.gold,'CENTER')
  end
 end
end
local function healing(view,section)
 local shared=lookup('healing',view)
 local unit=lookup('playerframe',view);local hud=lookup('resources',view);local groupSettings=lookup('groupFrames',view)
 local function sharedPalette(kind)
  local tint=rgba(shared(kind..'Color'),kind=='hot'and{.3,1,.4}or{.1,1,.2})
  return tint,clamp(shared('opacity'),0,100,35)/100
 end
 local function resourcePalette(kind)
  local health=rgba(hud('health.color'),{.1,1,.2})
  local tint=kind=='hot'and rgba(hud('lanes.hotColor'),{.3,1,.4})or health
  return tint,clamp(hud('healPredictionOpacity'),0,100,35)/100*(health[4]or 1)
 end
 local function nativePalette(kind)
  if not view.savedSampleProfile and E.NativeHealPrediction and E.NativeHealPrediction.Palette then
   return E.NativeHealPrediction.Palette(kind)
  end
  if unit('nativeHealPrediction.sharedStyle',false)then return sharedPalette(kind)end
  if unit('nativeHealPrediction.matchResources',false)then return resourcePalette(kind)end
  return rgba(unit('nativeHealPrediction.'..kind..'Color'),{.1,1,.2}),clamp(unit('nativeHealPrediction.opacity'),0,100,30)/100
 end
 local function shieldPalette()
  local tint=unit('priestAbsorbSchoolColor',true)and colors.gold or rgba(unit('priestAbsorbColor'),colors.gold)
  local texture=E.PlayerFrame and E.PlayerFrame.ShieldFillTexture and E.PlayerFrame.ShieldFillTexture()
  return tint,clamp(unit('priestAbsorbOpacity'),0,100,70)/100,texture
 end
 local function hotAccent(meter,x,width,height,tint,alpha)
  local inset=math.floor(height/4)
  accent(meter,x,inset,width,height-2*inset,tint,status,alpha,true)
 end
 if section.title=='Healing / Absorbs'then
  top(view,'Health overlays')
  local heal=unit('nativeHealPrediction.enabled',true)
  local width=math.min(view.featureZoom and view:GetWidth()or 254,view:GetWidth()-138)
  local rows={
   {'Direct heal',heal and unit('nativeHealPrediction.direct',true),'direct'},
   {'Healing over time',heal and unit('nativeHealPrediction.hots',true),'hot'},
   {'Absorb shield',unit('priestAbsorbPlayer',true),'shield'},
  }
  for i,row in ipairs(rows)do
   local y=29+(i-1)*25
   text(view,row[1],13,y,106,10,row[2]and colors.ink or colors.muted)
   local meter=bar(view,122,y,width,14,.54,colors.green)
   if row[2]then
    local tint,alpha,texture
    if row[3]=='shield'then tint,alpha,texture=shieldPalette()else tint,alpha=nativePalette(row[3])end
    if row[3]=='hot'then hotAccent(meter,width*.54,width*.15,14,tint,alpha)
    else accent(meter,width*.54,0,width*.29,14,tint,texture,alpha)end
   else text(view,'Off',124,y,50,9,colors.muted)end
  end
  return
 end
 local shield=section.title=='Unit frame shields'
 local resource=section.title=='Resources healing'
 local group=section.title=='Group frame healing'
 local sharedAppearance=section.title=='Shared healing appearance'
 local enabled,palette
 if shield then enabled,palette=unit('priestAbsorbPlayer',true),shieldPalette
 elseif resource then
  enabled=hud('healPrediction',true)
  palette=hud('healPredictionSharedStyle',false)and sharedPalette or resourcePalette
 elseif group then
  enabled=groupSettings('showHeals',true)
  if groupSettings('healSharedStyle',false)then palette=sharedPalette
  else palette=function()return rgba(groupSettings('healColor'),{.30,1,.43}),clamp(groupSettings('healOpacity'),0,100,43)/100 end end
 elseif sharedAppearance then enabled,palette=true,sharedPalette
 else enabled,palette=unit('nativeHealPrediction.enabled',true),nativePalette end
 top(view,shield and'Active shield'or'Incoming healing')
 local width=math.min(view:GetWidth()-40,view.featureZoom and view:GetWidth()or 260)
 local height=view.featureZoom and 31 or 21
 local meter=bar(view,20,46,width,height,.56,colors.green)
 local direct=enabled and (shield or resource or group or sharedAppearance or unit('nativeHealPrediction.direct',true))
 local hot=enabled and not(shield or resource or group)and(sharedAppearance or unit('nativeHealPrediction.hots',true))
 local offset=width*.56
 local legendY=46+height+6
 if direct then
  local tint,alpha,texture=palette('direct')
  local size=width*(hot and .17 or .24)
  accent(meter,offset,0,size,height,tint,texture,alpha)
  offset=offset+size
  if not shield then
   paint(view,20,legendY+3,11,10,tint,nil,nil,alpha)
   text(view,'Direct heal',36,legendY,67,9)
  end
 end
 if hot then
  local tint,alpha=palette('hot')
  hotAccent(meter,offset,width*.12,height,tint,alpha)
  local x=direct and 108 or 20
  paint(view,x,legendY+5,11,6,tint,status,nil,alpha)
  text(view,'Healing over time',x+16,legendY,103,9)
 end
 text(view,'56%',20,46+(height-16)/2,width*.53,12,colors.ink,'CENTER')
 if shield and enabled then foot(view,'Shield extends from current health.')
 elseif not(direct or hot)then foot(view,'This overlay is disabled.')end
end
-- Use the same 64-phase atlas as the nameplate renderer. A frozen sample
-- never starts a native cooldown timer and playback uses the sample clock.
local swipeAtlas=[[Interface\AddOns\EpochModsStormscion\Media\NameplateSwipe.blp]]
local function cooldowns(view,section,get)
 local expiring=view.sampleScene=='expiry';local combat=view.sampleScene=='combat'
 top(view,expiring and'Near expiry'or combat and'In combat'or'Active cooldowns')
 local D=E.Cooldowns
 local palette={colorByExpiry=get('colorByExpiry',true),
  soonColor=rgba(get('soonColor'),colors.red),shortColor=rgba(get('shortColor'),colors.gold),
  longColor=rgba(get('longColor'),colors.ink)}
 local size=clamp(get('textSize'),6,22,18)
 local start,edge=centeredIcons(view,3,view.featureZoom and 63 or 42,22)
 if view.featureZoom then size=size*1.25 end
 local scope=section.id and section.id:match('^timer_(.+)')
 local playerAura=scope=='playerAuras'or scope=='playerBuffs'or scope=='playerDebuffs'
 local policyScope=scope=='playerAuras'and'playerBuffs'or scope
 local policy
 if policyScope and D and D.ConfiguredPolicy then
  local snapshot=view.savedSampleProfile
  local config
  if snapshot then config=snapshot.cooldowns else config=E.Settings('cooldowns')end
  policy=D.ConfiguredPolicy(policyScope,config)
 end
 local opacity=policy and(policy.swipe and policy.alpha or 0)or(get('swipe',true)and clamp(get('swipeOpacity'),0,100,60)/100 or 0)
 local showText=get('text',true);if policy then showText=policy.text or policy.combatText and combat end
 local aura=lookup('auras',view)
 local below=false
 if playerAura then
  local display=aura('countdownDisplay',2)
  below=display==2 or display==4
  showText=display<=2 or display<=4 and combat
  local prefix=scope=='playerDebuffs'and'debuff'or'buff'
  size=aura(prefix..'TimerSize',prefix=='buff'and 18 or 12)*.75
  if prefix=='buff'and (tonumber(aura('buffIconSize'))or 24)*(tonumber(aura('buffScale'))or 1)<=24 then opacity=0 end
 elseif scope=='procTracker'or scope=='spellTracker'then
  showText=aura(scope=='procTracker'and'trackers.procs.showDuration'or'trackers.cooldowns.showDuration',scope=='spellTracker')
  opacity=0
 end
 local elapsed=view.sampleClock or 0
 local pulse=E.PlayerAuras and E.PlayerAuras.ExpiryPulseAlpha
 local warning=policy and policy.flash and policy.warning or 0
 if section.id=='cooldown_swipes' and get('flash',true)then warning=clamp(get('warning'),1,100,30)/100 end
 local durations={6,40,120}
 local sampleSeconds=expiring and{2.4,3.7,4.8}or{2.4,18,90}
 for i=1,3 do
  local x=start+(i-1)*(edge+22)
  local remaining=math.max(0,sampleSeconds[i]-elapsed)
  local alpha=pulse and remaining>0 and remaining<=durations[i]*warning and pulse(elapsed)or 1
  icon(view,auraArt[i],x,30,edge,nil,alpha)
  if opacity>0 and remaining>0 then
   local phase=math.min(63,math.floor((1-remaining/durations[i])*64))
   local u,v=(phase%8)*32,math.floor(phase/8)*32
   local shade=paint(view,x+2,32,edge-4,edge-4,{0,0,0},swipeAtlas,nil,opacity*alpha,'OVERLAY')
   shade:SetTexCoord((u+.5)/256,(u+31.5)/256,(v+.5)/256,(v+31.5)/256)
  end
  if showText and remaining>0 then
   local value
   if remaining<3 and get('decimals',true)then value=('%.1f'):format(remaining)
   else
    local seconds=math.ceil(remaining)
    if get('format',1)==2 and seconds>=10 then value=('%d:%02d'):format(math.floor(seconds/60),seconds%60)
    elseif seconds>=60 then value=math.ceil(seconds/60)..'m'
    elseif seconds>=10 then value=seconds..'s'
    else value=tostring(seconds)end
   end
   local color=D and D.CountdownColor and D.CountdownColor(remaining,palette)or colors.ink
   text(view,value,x,below and(31+edge)or 30+(edge-size-4)/2,edge,size,color,'CENTER')
  end
 end
end
local function alerts(view,section,get)
 local title=section.title
 if title=='Loss of Control'or section.id=='control_categories'then
  top(view,'Loss of Control')
  if not get('loc.enabled',true)or get('loc.displayTypeByKind.STUN',2)==0 then foot(view,'The stun example is hidden.');return end
  local size=clamp(42*clamp(get('loc.frameScale'),.25,2,1),28,54,42)
  if get('loc.showBackground',false)then paint(view,17,28,218,60,{.16,.045,.049})end
  if get('loc.showRedLines',false)then
   paint(view,17,28,218,1,colors.red);paint(view,17,88,218,1,colors.red)
  end
  icon(view,'Ability_Gouge',27,58-size/2,size,colors.red)
  local time=get('loc.timerDecimal',false)and'3.4'or'3'
  if get('loc.showStatusText',true)then text(view,'Stunned  '..time..'s',37+size,49,146,12,colors.gold)
  else text(view,time,27,51,size,13,colors.ink,'CENTER')end
 else
  local low=title=='Low resource and potion cooldown'
  local value=low and get('low.message','OOM pot CD')or title=='Outgoing interrupts'and get('outgoing.message','Interrupted {enemy}: {interrupted}')or get('announcements.message','I am {type}{timer}')
  local example=tostring(value):gsub('{%s*(%w+)%s*}',{type='stunned',timer=get('announcements.timer',true)and' (3s)'or'',enemy='Jungle Stalker',interrupted='Heal',ability='Kick'})
  top(view,'Chat message example')
  paint(view,12,34,view:GetWidth()-24,41,colors.back)
  text(view,example,19,42,view:GetWidth()-38,11)
  if low then
   local mana=get('low.resource',1)==1
   foot(view,'Threshold: '..(mana and get('low.manaThreshold',5)or get('low.threshold',10))..'%')
  end
 end
end
local function displays(view,section,get)
 local id=section.id
 local loot=id=='loot_progress'
 top(view,loot and'Loot and progress'or id=='text_ready'and'Ready notices'or'Combat text')
 if loot then
  local scale=clamp(get('loot.scale'),50,175,100)/100
  local backdrop=clamp(get('loot.backdrop'),0,85,12)/100
  local width=math.min(view:GetWidth()-30,math.max(156,214*scale))
  local entries={}
  local function line(texture,value,color)entries[#entries+1]={texture,value,color}end
  if get('loot.items',true)and get('loot.minValue',0)<=860 then line('INV_Sword_04','+ Knightly Sword',colors.blue)end
  if get('loot.money',true)then line([[Interface\MoneyFrame\UI-SilverIcon]],'+ 12s 5c',colors.gold)end
  if get('loot.professions',true)then line('Trade_LeatherWorking','+ Leatherworking 75',colors.green)end
  if get('loot.skills',true)then line('Ability_MeleeDamage','+ Defense 45',colors.green)end
  if get('loot.quests',true)then line('INV_Letter_15','+ Supply Order x2',colors.gold)end
  if #entries==0 then foot(view,'These loot categories are hidden.');return end
  local size=math.min(math.floor((view:GetHeight()-26)/#entries)-2,math.max(13,math.floor(19*scale+.5)))
  for i,entry in ipairs(entries)do
   local texture,value,color=unpack(entry)
   local x,y=16,23+(i-1)*(size+2)
   if backdrop>0 then paint(view,x,y,width,size,colors.back,nil,nil,backdrop)end
   icon(view,texture,x+2,y,size,color)
   text(view,value,x+size+7,y+(size-15)/2,width-size-7,11,color)
  end
 else
  local ready=id=='text_ready'
  local icons=ready or get('combat.icons',true)
  if icons then icon(view,'Spell_Holy_FlashHeal',23,34,36,colors.gold)end
  text(view,ready and'Flash Heal ready'or'-372',icons and 70 or 23,40,150,14,ready and colors.gold or colors.red)
  if not ready and get('combat.outgoing',true)then text(view,'+844',view:GetWidth()-109,63,94,14,colors.green)end
 end
end
local function combatText(view,section,get)
 top(view,'Incoming and outgoing')
 local icons=get('icons',true)
 local incoming=icons and get('areas.incoming.icons',true)
 local damage=incoming and get('areas.incoming.damageIcons',false)
 local healing=incoming and get('areas.incoming.healingIcons',false)
 local outgoing=icons and get('areas.outgoing.icons',true)and get('areas.outgoing.damageIcons',true)
 if damage then icon(view,'Ability_MeleeDamage',20,32,19,colors.red)end
 if healing then icon(view,'Spell_Holy_FlashHeal',20,58,19,colors.green)end
 if outgoing then icon(view,'Ability_MeleeDamage',view:GetWidth()-39,44,19,colors.gold)end
 local size=math.min(20,get('normalSize',17))
 text(view,'-372',damage and 45 or 20,34,90,size,colors.red)
 text(view,'+844',healing and 45 or 20,60,90,size,colors.green)
 text(view,'486',view:GetWidth()-(outgoing and 128 or 104),47,84,size,colors.gold,'RIGHT')
end
local function chat(view,section,get)
 top(view,'Chat window')
 paint(view,12,27,view:GetWidth()-24,66,colors.back)
 text(view,'[Party]',19,36,46,10,get('colors.raid',false)and colors.gold or colors.blue)
 text(view,'[Adventurer]: Ready when you are.',65,36,view:GetWidth()-78,10,get('colors.classNames',true)and colors.blue or colors.ink)
 text(view,'[Party] [Scout]: One more pull.',19,55,view:GetWidth()-38,10,colors.muted)
 if not get('layout.buttons',false)then text(view,'^',view:GetWidth()-29,69,13,10,colors.gold)end
end
local minimapAtlas=[[Interface\Minimap\UI-Minimap-Border]]
-- Goldshire's terrain tile in both 3.3.5 clients.
local minimapTerrain=[[Textures\Minimap\e63e31460d03784c923ddf09b8040232.blp]]
local mapControlRing=[[Interface\Minimap\MiniMap-TrackingBorder]]
local function minimapSample(view,get)
 local custom=get('minimapLayout.enabled',false)
 local hidden=custom and get('minimapLayout.hidden',false)
 local size=clamp(55*(custom and get('minimapLayout.scale',1)or 1),45,view:GetHeight()-41,55)
 local cx=math.floor(view:GetWidth()/2)
 local x,y=cx-size/2,23
 local api=E.Interface
 local function banner(left,top,width,height)
  local texture=paint(view,left,top,width,height,colors.ink,minimapAtlas,nil,nil,'OVERLAY')
  texture:SetTexCoord(82/256,254/256,0,28/256)
 end
 local function button(left,top,path,diameter)
  local size=diameter or 16
  local artwork=paint(view,left+2,top+2,size-4,size-4,colors.ink,path,nil,nil,'OVERLAY')
  if SetPortraitToTexture then SetPortraitToTexture(artwork,path)end
  local rim=paint(view,left,top,size,size,colors.ink,mapControlRing,nil,nil,'OVERLAY')
  rim:SetTexCoord(0,40/64,0,40/64)
 end
 local width=size+15
 banner(cx-width/2,7,width,16)
 text(view,'Elwynn Forest',cx-width/2+3,8,width-6,9,colors.gold,'CENTER')
 if hidden then
  button(cx-width/2-16,7,[[Interface\Icons\Trade_Engineering]])
  return
 end

 -- The legacy client has no texture masks for ordinary regions. Crop the tile
 -- in horizontal strips so every visible pixel stays within the ring.
 local strips=48
 for row=1,strips-2 do
  local top,bottom=row/strips,(row+1)/strips
  local fromCenter=math.max(.5-top,bottom-.5)
  local inset=.5-math.sqrt(.25-fromCenter*fromCenter)
  local tile=paint(view,x+inset*size,y+size*top,size*(1-2*inset),size/strips+.15,colors.ink,minimapTerrain)
  tile:SetTexCoord(inset,1-inset,top,bottom)
 end
 local margin=size*7/138
 local ring=paint(view,x-margin,y-margin,size+2*margin,size+2*margin,colors.ink,minimapAtlas,nil,nil,'OVERLAY')
 ring:SetTexCoord(92/256,244/256,29/256,181/256)
 paint(view,cx-4,y-3,8,8,colors.ink,[[Interface\Minimap\CompassNorthTag]],nil,nil,'OVERLAY')
 paint(view,cx-6,y+size*.48-6,12,12,colors.ink,[[Interface\Minimap\Rotating-MinimapArrow]],nil,nil,'OVERLAY')

 local clockY=y+size-1
 local clockX=cx
 local clock=paint(view,clockX-13,clockY,26,12,colors.ink,[[Interface\TimeManager\ClockBackground]],nil,nil,'OVERLAY')
 clock:SetTexCoord(1/64,52/64,1/64,25/64)
 text(view,'23:13',clockX-13,clockY,26,8,colors.ink,'CENTER')
 button(x-3,y+size-2,[[Interface\Icons\Trade_Engineering]],14)
 button(x-14,y+9,[[Interface\Minimap\Tracking\None]],16)
 if not custom or not get('minimapButtons.calendar',false)then
  button(x+size-1,y-4,[[Interface\Icons\INV_Misc_Note_01]],16)
 end
 if not custom or not get('minimapButtons.map',true)then
  button(x-17,y+27,[[Interface\Icons\INV_Misc_Map_01]],16)
 end
 if not custom or not get('minimapButtons.zoom',false)then
  local zx,zy=x+size-2,y+size-30
  paint(view,zx,zy,12,12,colors.ink,[[Interface\Minimap\UI-Minimap-ZoomInButton-Up]],nil,nil,'OVERLAY')
  paint(view,zx,zy+12,12,12,colors.ink,[[Interface\Minimap\UI-Minimap-ZoomOutButton-Up]],nil,nil,'OVERLAY')
 end
 local mode=get('groupMapPins.mode',1)
 if mode~=3 and lookup('minimapControls',view)('enabled',true) and api and api.GroupMapPinAtlas then
  local atlas=api.GroupMapPinAtlas(mode,get('groupMapPins.scale',100))
  for i,cell in ipairs({3,7,10})do
   local pin=paint(view,x+size*(.13+i*.17),y+size*(.49+(i%2)*.16),10,10,colors.ink,atlas,nil,nil,'OVERLAY')
   local col,row=cell%8,math.floor(cell/8)
   pin:SetTexCoord(col/8,(col+1)/8,row/4,(row+1)/4)
  end
 end
end
local function interface(view,section,get)
 local id=section.id or section.title
 if id=='action_layout'or id=='action_bars'then
  top(view,'Action bar outside combat')
  local barID=E.Interface and E.Interface.SelectedActionBar and E.Interface.SelectedActionBar()or 'main'
  if get('actionBarCombatOnly.'..barID,false)then
   text(view,'Visible in combat',17,43,150,11,colors.ink)
  else
   local fade=get('actionBarFadeOpacity.'..barID,get('actionBarsFadeOpacity'))
   local alpha=get('actionBarFade.'..barID,false)and clamp(fade,10,100,35)/100 or 1
   local start,size=centeredIcons(view,#auraArt,view.featureZoom and 59 or 45,7)
   for i,key in ipairs(auraArt)do
    local button=view.setupPreview and _G['ActionButton'..i]
    local texture=button and GetActionTexture and GetActionTexture(button.action or i)
    local x=start+(i-1)*(size+7)
    icon(view,texture or key,x,31,size,colors.muted,alpha)
    local bind=button and GetBindingKey and GetBindingKey('ACTIONBUTTON'..i)
    if bind then text(view,bind,x,32,size-3,9,colors.ink,'RIGHT')end
   end
  end
 elseif id=='action_cast'then
  top(view,'Cast and channel')
  local start,size=centeredIcons(view,2,63,25)
  icon(view,'Spell_Fire_FireBolt02',start,28,size,colors.gold)
  icon(view,'Spell_Frost_FrostBolt02',start+size+25,28,size,colors.blue)
  local I=E.Interface
  if I and I.ShowActionCastSample and get('actionCast.enabled',false)then
   I.ShowActionCastSample(view,start+2,30,size-4,29,get('actionCast.direction',1)==2,view.sampleClock or 1.05)
  else foot(view,'Cast effects are off.')end
 elseif id=='experience'then
  local mode=get('experience.mode',1)
  if mode==3 then
   local preview=not view.savedSampleProfile and E.PlayerFrame and E.PlayerFrame.PreviewUI
   if preview and preview.RenderEmbedded then preview.RenderEmbedded(view,{id='experience',title='Experience display'});return end
   units(view,{title='Health and power bars'},lookup('playerframe',view))
   foot(view,'Experience on the player frame')
   return
  end
  top(view,mode==2 and'Compact experience bar'or'Blizzard experience bar')
  local color=rgba(get('experience.color'),colors.purple)
  local rested=rgba(get('experience.restedColor'),{.72,.48,.94})
  local I=E.Interface
  local xp,bonus=.58,.24
  if I and I.XPSampleProgress then xp,bonus=I.XPSampleProgress()end
  local scale=clamp(get('experience.scale'),50,160,100)/100
  local maxWidth=view:GetWidth()-34
  local width=mode==2 and math.min(maxWidth,clamp(get('experience.width'),70,1800,250)*scale)or maxWidth
  local height=mode==2 and math.min(28,clamp(get('experience.height'),3,24,9)*scale)or 12
  local x=(view:GetWidth()-width)/2
  local meter=bar(view,x,31,width,height,xp,mode==2 and color or colors.purple)
  meter:SetBackdropBorderColor(.45,.40,.32,mode==2 and 0 or 1)
  meter:SetAlpha(mode==2 and clamp(get('experience.opacity'),25,100,100)/100 or 1)
  if bonus>0 then accent(meter,width*xp,0,width*bonus,height,mode==2 and rested or colors.blue,status,.72)end
  local start,size=centeredIcons(view,#auraArt,33,6)
  for i,key in ipairs(auraArt)do icon(view,key,start+(i-1)*(size+6),66,size,colors.muted)end
 elseif id=='characterSheet'then
  top(view,'Extended character stats')
  local half=math.floor(view:GetWidth()/2)-14
  local columns={
   {{'INV_Sword_04','Attack power','826'},{'Ability_MeleeDamage','Melee crit','18.4%'},{'Spell_Holy_DevotionAura','Armor','2,184'}},
   {{'Spell_Fire_FireBolt02','Fire damage','162'},{'Spell_Frost_FrostBolt02','Frost damage','138'},{'Ability_Rogue_Sprint','Movement','100%'}},
  }
  for col,rows in ipairs(columns)do
   local x=12+(col-1)*(half+4)
   paint(view,x,25,half,78,colors.back)
   for i,row in ipairs(rows)do
    local y=30+(i-1)*23
    icon(view,row[1],x+7,y,17,colors.muted)
    text(view,row[2],x+28,y+1,half-68,9,colors.gold)
    text(view,row[3],x+half-52,y+1,44,9,colors.ink,'RIGHT')
   end
  end
 elseif id:find('^minimap')then
  minimapSample(view,get)
 elseif id:find('^tooltip')then
  top(view,'Unit tooltip')
  local width=math.min(view:GetWidth()-58,185*clamp(get('tooltipStyle.scale'),.5,2,1))
  local showID=E.ShowTooltipIDs and E.ShowTooltipIDs()
  local height=showID and 70 or 56
  local mode=get('tooltipAnchor.mode',1)
  local follows=get('tooltipAnchor.follow',false)
  local x,y=17,27
  local cx,cy
  if follows or mode==3 or mode==4 then
   local corner=follows and get('tooltipAnchor.corner',1)or 1
   local dx,dy=get(follows and'tooltipAnchor.followX'or'tooltipAnchor.cursorX',14),
    -get(follows and'tooltipAnchor.followY'or'tooltipAnchor.cursorY',-12)
   dx=clamp(dx,-72,72,14)*.48;dy=clamp(dy,-56,56,12)*.48
   local right,bottom=corner==2 or corner==4,corner==3 or corner==4
   cx=right and view:GetWidth()-49 or 41
   cy=bottom and view:GetHeight()-23 or 30
   x=clamp(cx+dx-(right and width or 0),13,view:GetWidth()-width-13,17)
   y=clamp(cy+dy-(bottom and height or 0),23,view:GetHeight()-height-8,27)
  end
  paint(view,x,y,width,height,{.28,.28,.32});paint(view,x+1,y+1,width-2,height-2,colors.back)
  text(view,'Ratchet Bruiser',x+7,y+5,width-14,11,colors.gold);text(view,'Level 57 Humanoid',x+7,y+21,width-14,10)
  if showID then text(view,'NPC ID: 9524',x+7,y+37,width-14,10,colors.ink)end
  if not get('tooltipStyle.hideHealth',false)then bar(view,x+8,y+height-11,width-17,4,1,colors.green)end
  if cx then paint(view,cx,cy,21,21,colors.ink,[[Interface\Cursor\Point]],nil,nil,'OVERLAY')end
 end
end
local function general(view,section)
 local group=section.title
 local width=view:GetWidth()
 if group=='Profiles'then
  local p=E.Profiles
  local settings=p and p.SetupValues()or{}
  local selected=settings._stormSetup and settings._stormSetup.preset
  top(view,'Setup choices')
  for i,option in ipairs(E.Setup and E.Setup.presets or{})do
   local w=math.floor((width-52)/3)
   local x=12+(i-1)*(w+14)
   local active=selected==option.id
   paint(view,x,29,w,39,active and{.18,.27,.33}or colors.back)
   icon(view,option.icon,x+6,36,24,active and colors.gold or nil)
   text(view,option.name,x+37,32,w-45,12,active and colors.gold or colors.ink)
   text(view,option.summary,x+37,49,w-45,9,colors.muted)
  end
 elseif group=='Readability'then
  E.UIControls.ThemeBackdrop(view,{.64,.64,.67,1},{.52,.56,.59,.9})
  text(view,E.GetConfigFont().label,12,8,width-24,10,colors.gold,nil,'accent')
  text(view,'Aa Bb Cc  0123456789',12,27,width-24,19,colors.ink,nil,'ink')
  text(view,'Health   Mana   Experience',12,59,width-24,10,colors.muted,nil,'muted')
 end
end
local function questing(view,section)
 local get=lookup('questing',view)
 local loader=E.QuestingLoader
 if not loader then return end
 local on=get('enabled',false)
 local width=view:GetWidth()
 local prefs={}
 for _,key in ipairs({'mapClustering','zoneClustering','miniClustering','mapOffers','starters','miniOffers',
    'mapScaleOverride','worldPinScale','miniPinScale'})do prefs[key]=get(key)end
 local function draw(which,left,mapWidth,legend)
  local mini=which=='minimap'
  local visible=on and get(mini and'minimap'or'worldMap',true)
  text(view,mini and'Minimap'or'Zone map',left,8,mapWidth,10,colors.gold)
  local backdrop=paint(view,left,23,mapWidth,78,colors.ink,[[Interface\WorldMap\Elwynn\Elwynn6]],false,visible and .9 or .4,'BORDER')
  if backdrop then
   if mini then backdrop:SetTexCoord(.25,.69,.24,.66)else backdrop:SetTexCoord(.05,.82,.12,.79)end
  end
  if not visible then
   text(view,on and'Pins hidden'or'Questing disabled',left+3,53,mapWidth-6,10,colors.ink,'CENTER')
   return
  end
  local entries={{'kill','Kill',.22,17},{'collect','Collect',.67,32},{'interact','Interact',.43,55},
   {'explore','Explore',.78,16},{'turnin','Turn in',.19,48}}
  if loader.MapOffers(prefs,which)then entries[#entries+1]={'start','Available',.8,55}end
  local size=loader.PinSize(14,loader.MapPinScale(prefs,which),get('iconScale',100))
  if loader.MapClustering(prefs,which)==1 then
   paint(view,left+mapWidth*.16-size/2,23+32-size/2,size,size,colors.ink,loader.art.kill,nil,nil,'OVERLAY')
   paint(view,left+mapWidth*.43-size/2,23+17-size/2,size,size,colors.ink,loader.art.kill,nil,nil,'OVERLAY')
  end
  for index,entry in ipairs(entries)do
   paint(view,left+mapWidth*entry[3]-size/2,23+entry[4]-size/2,size,size,colors.ink,loader.art[entry[1]],nil,nil,'OVERLAY')
   if legend then
    local column=(width-mapWidth-39)/2
    local x=31+mapWidth+((index-1)%2)*column
    local y=31+math.floor((index-1)/2)*21
    paint(view,x,y,14,14,colors.ink,loader.art[entry[1]],nil,nil,'OVERLAY')
    text(view,entry[2],x+18,y,column-19,10,colors.ink)
   end
  end
 end
 if section.id=='quest_pins'then
  local mapWidth=(width-42)/2
  draw('zone',16,mapWidth);draw('minimap',26+mapWidth,mapWidth)
 else draw(section.id=='quest_minimap'and'minimap'or'zone',16,math.min(155,width*.44),true)end
end
local raidPreviewChoices={
 {value=10,label='10-player raid'},
 {value=20,label='20-player raid'},
 {value=25,label='25-player raid'},
 {value=40,label='40-player raid'},
}
E.RaidPreviewChoices=raidPreviewChoices
local function raidPreviewSection(section)
 return section and(section.id=='group_raid_tiles'or section.id=='group_raid_text')
end
local function groupSample(view,section,get)
 local tiles=section.id=='group_raid_tiles'
 local raid=raidPreviewSection(section)
 local missing=view.sampleScene=='missing'
 if (raid or view.setupPreview)and E.GroupFramesLoader and E.GroupFramesLoader.RenderPreview and
  E.GroupFramesLoader.RenderPreview(view,tiles and'healingTiles'or view.sampleScene,view.savedSampleProfile,raid and'raid'or'party')then
  top(view,raid and (view.raidPreviewSize or 20)..'-player raid preview'or missing and'Missing group buff'or'Incoming party healing')
  return
 end
 top(view,raid and'Raid frames'or section.id=='group_party_text'and'Party frames'or missing and'Missing group buff'or'Incoming party healing')
 if E.GroupFrames and E.GroupFrames.RenderConfigEmbedded then
  E.GroupFrames.RenderConfigEmbedded(view,view.sampleScene,view.savedSampleProfile,raid and'raid'or'party')
  return
 end
 local width=math.min(145,math.floor((view:GetWidth()-40)/3))
 for i=1,3 do
  local x=14+(i-1)*(width+6)
  local hp=bar(view,x,42,width,25,.55+i*.1,i==3 and colors.green or colors.blue)
  if not missing and i==1 and get('showHeals',true)then accent(hp,width*.65,0,width*.2,25,colors.green,nil,.45)end
  text(view,({'Alyra','Brennan','Liora'})[i],x,46,width,10,colors.ink,'CENTER')
  if missing and i==2 then icon(view,'Spell_Holy_WordFortitude',x+2,70,16,colors.gold,.76)end
 end
end
local function combatMeter(view,_,get)
 local L=E.CombatMeterLoader
 if not(L and L.PaintPreview)then return end
 local cfg={}
 for key,fallback in pairs(E.CPA.defaults.combatMeter)do cfg[key]=get(key,fallback)end
 local sample=view.combatMeterSample or L.MakeView(view)
 view.combatMeterSample=sample
 local width,_,_,height,scale=L.Geometry(cfg)
 local fit=math.min(scale,math.max(1,view:GetWidth()-16)/width,math.max(1,view:GetHeight()-16)/height)
 sample:SetScale(fit)
 sample:ClearAllPoints();sample:SetPoint('TOP',view,'TOP',0,-8/fit)
 L.PaintPreview(sample,cfg,false,lookup('playerframe',view)('unitBarTexture',1))
end
-- Setup examples share the inspector's region pools. Never open the real
-- inventory, send a sighting, or make a secure action button for a sample.
local setupExamples={}
function setupExamples.general(view)
 chat(view,{},lookup('chat',view))
end
function setupExamples.itemrack(view)
 local get=lookup('itemrack',view)
 top(view,'Equipped trinkets')
 local start,size=centeredIcons(view,2,52,5)
 for i=1,2 do
  local texture=GetInventoryItemTexture and GetInventoryItemTexture('player',12+i)
  local quality=texture and GetInventoryItemQuality and GetInventoryItemQuality('player',12+i)
  local tint=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  local rim=tint and {tint.r,tint.g,tint.b}or colors.muted
  local x=start+(i-1)*(size+5)
  icon(view,texture or [[Interface\PaperDoll\UI-PaperDoll-Slot-Trinket]],x,31,size,rim)
 end
 foot(view,get('trinkets',true)and 'Hover a slot to choose a replacement.'or'Trinket buttons are hidden.')
end
function setupExamples.dungeonLoot(view)
 top(view,'The Deadmines  /  Edwin VanCleef')
 for i,entry in ipairs({{'INV_Sword_24','Cruel Barb','One-Hand'},{'INV_Chest_Leather_07',"Blackened Defias Armor",'Chest'}})do
  local y=26+(i-1)*41
  paint(view,12,y,view:GetWidth()-24,38,colors.back)
  icon(view,entry[1],15,y+2,34,colors.blue)
  text(view,entry[2],58,y+10,224,12,colors.blue)
  text(view,entry[3],view:GetWidth()-117,y+10,95,10,colors.muted,'RIGHT')
 end
end
function setupExamples.stormbar(view)
 local width=view:GetWidth()
 top(view,'StormBar')
 paint(view,8,34,width-16,30,colors.back)
 paint(view,8,63,width-16,1,colors.gold)
 icon(view,'INV_Misc_Bag_08',15,39,20,colors.gold)
 text(view,'12/66',40,41,52,11,colors.gold)
 text(view,'Gadgetzan',width/2-55,41,110,11,colors.gold,'CENTER')
 text(view,'19:15',width-78,41,40,11,colors.muted,'RIGHT')
 icon(view,'INV_Misc_Gear_01',width-34,39,20,colors.gold)
 text(view,'Right-click to customize. Drag in Arrange frames.',13,78,width-26,10,colors.muted)
end
function setupExamples.nearby(view)
 local rows=E.Nearby and E.Nearby.SampleRows
 local palette=E.ProgressBanners and E.ProgressBanners.NearbyColors
 if not rows then top(view,'Nearby targets unavailable');return end
 for i,entry in ipairs(rows)do
  local y=8+(i-1)*34
  local tint=palette and palette[entry.kind]or colors.gold
  paint(view,12,y,view:GetWidth()-24,31,colors.back)
  paint(view,12,y,2,31,tint)
  icon(view,entry.icon,18,y+2,27,tint)
  text(view,entry.name,54,y+7,184,12,tint)
  text(view,entry.label,view:GetWidth()-164,y+8,141,10,colors.muted,'RIGHT')
 end
end
function setupExamples.rings(view)
 if E.RadialRings and E.RadialRings.RenderSetupSample then return E.RadialRings.RenderSetupSample(view)end
 local cx,cy=math.floor(view:GetWidth()/2),math.floor(view:GetHeight()/2)
 for i,key in ipairs({'INV_Potion_54','INV_Misc_Food_15','INV_Drink_07','INV_Misc_Bandage_08','INV_Potion_76','INV_Misc_Rune_01'})do
  local angle=(i-1)*math.pi/3
  icon(view,key,cx-13+math.floor(43*math.cos(angle)),cy-13+math.floor(43*math.sin(angle)),26,i==1 and colors.gold or colors.muted)
 end
 icon(view,'INV_Jewelry_Ring_03',cx-14,cy-14,28,colors.gold)
end
function setupExamples.mouseover(view)
 local x=math.floor((view:GetWidth()-292)/2)
 top(view,'Mouseover casting')
 bar(view,x,40,185,27,.62,colors.green)
 text(view,'Alyra',x+8,46,120,11,colors.ink)
 text(view,'62%',x+126,46,51,11,colors.ink,'RIGHT')
 paint(view,x+82,48,27,27,{1,1,1},[[Interface\Cursor\Point]],false,1,'OVERLAY')
 icon(view,'Spell_Holy_FlashHeal',x+232,30,46,colors.gold)
 foot(view,'Cast on the hovered unit without changing targets.')
end
local renderers={general=general,bags=bags,resources=resources,nameplates=nameplates,playerframe=units,auras=auras,questing=questing,
 horizontalBars=units,auraTrackers=auras,groupFrames=groupSample,
 healing=healing,cooldowns=cooldowns,alerts=alerts,displays=displays,combatText=combatText,combatMeter=combatMeter,chat=chat,interface=interface,actionBars=interface,minimapControls=interface,tooltips=interface}
local defaults={general={title='Window and minimap'},bags={id='unified',title='Bag layout'},resources={id='layout',title='Layout'},
 horizontalBars={id='horizontal_timers',title='Cast bars'},auraTrackers={id='tracker_missing',title='Missing buff tracker'},
 nameplates={id='appearance',title='Appearance'},playerframe={title='Health and power bars'},auras={title='Buffs'},
 healing={title='Healing / Absorbs'},cooldowns={id='cooldown_numbers',title='Cooldown numbers'},alerts={title='Loss of Control'},
 displays={id='loot_progress',title='Loot & Progress'},combatText={id='combat_appearance',title='Shared appearance'},
 chat={title='Chat colors'},interface={id='experience',title='Experience display'},actionBars={id='action_layout',title='Action bar layout'},minimapControls={id='minimapLayout',title='Minimap'},tooltips={id='tooltipStyle',title='Tooltips'},questing={id='quest_pins',title='Map pins'},
 groupFrames={title='Party and Raid'},combatMeter={id='meter_display',title='Combat Meter'}}
function E.HasConfigSample(module,section)
 if section and section.id=='setupExample'then return setupExamples[module]~=nil end
 if not renderers[module]then return false end
 if not section then return true end
 local id=section.id or section.title
 if module=='horizontalBars'then return id=='horizontal_timers'or id=='cast_swing_appearance'end
 if module=='interface'then return id=='experience'or id=='characterSheet'end
 if module=='actionBars'then return id=='action_layout'or id=='action_bars'or id=='action_cast'end
 if module=='minimapControls'or module=='tooltips'then return true end
 if module=='bags'then return id=='unified'or id=='Sorting'or id=='Equipment quality borders'or id=='search'or id=='Hearthstone position'or section.positioning end
 if module=='chat'then return id=='colors'or id=='layout'end
 if module=='questing'then return id=='quest_pins'or id=='quest_map'or id=='quest_minimap'end
 return true
end
function E.CreateConfigSample(parent,width,height)
 local frame=CreateFrame('Frame',nil,parent);frame:SetSize(width,height)
 frame:SetBackdrop({bgFile=[[Interface\RaidFrame\UI-RaidFrame-GroupBg]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=10,
  insets={left=3,right=3,top=3,bottom=3}})
 frame:SetBackdropColor(.64,.64,.67,1);frame:SetBackdropBorderColor(.52,.56,.59,.9)
 frame.textures={};frame.labels={};frame.bars={}
 frame.labelsHost=CreateFrame('Frame',nil,frame);frame.labelsHost:SetAllPoints(frame)
 if frame.GetFrameLevel and frame.labelsHost.SetFrameLevel then frame.labelsHost:SetFrameLevel(frame:GetFrameLevel()+3)end
 return frame
end
function E.RenderConfigSample(view,module,section)
 view.textureCount=0;view.labelCount=0;view.barCount=0
 section=section or defaults[module]
 if view.unitFrameSample then view.unitFrameSample:Hide()end
 if view.ringSample then view.ringSample:Hide()end
 if view.nameplateSample then view.nameplateSample:Hide()end
 if view.groupFrameSample then view.groupFrameSample:Hide()end
 if view.tickerSample then view.tickerSample:Hide()end
 if view.auraSample then view.auraSample:Hide()end
 if view.setupAuras then for _,panel in ipairs(view.setupAuras)do panel:Hide()end end
 if view.timerSample then view.timerSample:Hide()end
 if view.resourceLayoutSample then view.resourceLayoutSample:Hide()end
 if view.combatMeterSample then view.combatMeterSample:Hide()end
 if view.actionCastSample and not(module=='actionBars'and section.id=='action_cast'and U.Get('interface','actionCast.enabled',false))then
  view.actionCastSample:Hide()
 end
 local render=renderers[module]
 local useLivePainter=not view.savedSampleProfile and not view.sampleScene
 local units=useLivePainter and E.PlayerFrame and E.PlayerFrame.PreviewUI
 local resourceHealing=module=='healing'and section.title=='Resources healing'
 local resourceSample=resourceHealing and'healing'or(module=='resources'and (section.id=='shield'or section.id=='text')and section.id or nil)
 if section.id=='setupExample'and setupExamples[module]then
  setupExamples[module](view)
 elseif section.id=='tracker_combatTimers'and E.PlayerAuras and E.PlayerAuras.CombatTimers then
  top(view,E.PlayerAuras.CombatTimers.Embedded(view))
 elseif module=='auras'and section.title=='Setup aura rows'then
  local get=lookup('auras',view)
  local custom=get('enabled',true)and(get('showCPABuffs',true)or get('showCPADebuffs',true))
  local live=custom and useLivePainter and E.PlayerAuras and E.PlayerAuras.RenderEmbedded
  if live then
   view.setupAuras=view.setupAuras or {}
   local width=math.floor(view:GetWidth()/2)
   for i,title in ipairs({'Buffs','Debuffs'})do
    local panel=view.setupAuras[i]
    if not panel then
     panel=CreateFrame('Frame',nil,view);panel.featureZoom=true;view.setupAuras[i]=panel
    end
    place(panel,view,(i-1)*width,21,width,view:GetHeight()-22)
    text(view,title,(i-1)*width,6,width,10,colors.gold,'CENTER')
    if live(panel,{title=title})then panel:Show()
    else text(view,'Hidden',(i-1)*width,58,width,10,colors.muted,'CENTER')end
   end
  else
  top(view,custom and'Storm UI buff and debuff rows'or'Blizzard buff and debuff rows')
  for i,key in ipairs(auraArt)do
   local size=custom and clamp(get('buffIconSize'),16,33,22)or 29
   icon(view,key,16+(i-1)*(size+(custom and 2 or 7)),30,size,custom and colors.blue or colors.muted)
   local debuffSize=custom and clamp(get('debuffIconSize'),16,33,23)or 29
   if i<=3 then icon(view,auraArt[#auraArt-i+1],16+(i-1)*(debuffSize+5),73,debuffSize,colors.red)end
  end
  end
 elseif (module=='playerframe'or section.id=='horizontal_timers'or section.id=='cast_swing_appearance')and units and units.RenderEmbedded then
  units.RenderEmbedded(view,section.id=='cast_swing_appearance'and defaults.horizontalBars or section)
 elseif useLivePainter and(module=='nameplates'or module=='questing'and section.id=='quest_badges')and E.Nameplates and E.Nameplates.RenderEmbedded then
  E.Nameplates.RenderEmbedded(view,section)
 elseif useLivePainter and(module=='resources'or resourceHealing)and E.RenderResourceConfigSample and E.RenderResourceConfigSample(view,resourceSample)then
 elseif module=='auras'and view.featureZoom and (section.title=='Debuff type colors'or section.title=='Debuff type priority')then
  debuffExample(view,section,lookup('auras',view))
 elseif useLivePainter and module=='auras'and E.PlayerAuras and E.PlayerAuras.RenderEmbedded and E.PlayerAuras.RenderEmbedded(view,section)then
 elseif render then render(view,section,lookup(module=='auraTrackers'and'auras'or render==interface and'interface'or module,view))end
 for i=view.textureCount+1,#view.textures do view.textures[i]:Hide()end
 for i=view.labelCount+1,#view.labels do view.labels[i]:Hide()end
 for i=view.barCount+1,#view.bars do view.bars[i]:Hide()end
end
local scenes={
 groupFrames={{value='healing',label='Incoming heal'},{value='missing',label='Missing group buff'}},
 resources={{value='default',label='Resources'},{value='healing',label='Incoming heal'},{value='cat',label='Cat Form'},{value='manaTick',label='Mana tick'}},
 nameplates={{value='default',label='Enemy nameplate'},{value='casting',label='Enemy casting'}},
}
local cooldownScenes={'active','combat','expiry'}
local inspectors=setmetatable({},{__mode='k'})
local function inspectorRender(inspector)
 local sample=inspector.sample
 if inspector.raidPreview then sample.raidPreviewSize=inspector.scene end
 sample.sampleScene=not inspector.raidPreview and inspector.scene~='default'and inspector.scene or nil
 sample.savedSampleProfile=inspector.original and inspector.snapshot or nil
 sample.sampleCompare=inspector.snapshot~=nil
 sample.sampleClock=inspector.elapsed
 E.RenderConfigSample(sample,inspector.module,inspector.section)
end
local function stopInspector(inspector)
 if not inspector.playing then return end
 inspector:SetScript('OnUpdate',nil);inspector.playing=nil;inspector.elapsed=nil
 inspector.play:SetText('Play')
end
local function reducedMotion()return E.ReducedMotion and E.ReducedMotion()end
local function updateInspectorMotion(inspector)
 local module,section=inspector.module,inspector.section
 local reduced=reducedMotion()
 if reduced then stopInspector(inspector)end
 local animate=module=='cooldowns'or not reduced and (module=='actionBars'and section and section.id=='action_cast'
  or module=='resources'and(inspector.scene=='cat'or inspector.scene=='manaTick'))
 if animate then
  inspector.play:ClearAllPoints();inspector.play:SetPoint('TOPLEFT',inspector,'TOPLEFT',inspector.scenes and 164 or 0,0)
  inspector.play:SetText(reduced and'Next state'or inspector.playing and'Stop'or'Play')
  inspector.play:Show()
 else inspector.play:Hide()end
 if inspector.scenes or animate or inspector.snapshot then inspector:Show()else inspector:Hide()end
end
function E.RefreshConfigPreviewMotion()
 for inspector in pairs(inspectors)do
  local wasPlaying=inspector.playing
  if inspector.section and (wasPlaying or inspector.sample:IsVisible())then
   updateInspectorMotion(inspector)
   if wasPlaying and not inspector.playing then inspectorRender(inspector)end
  end
 end
end
local function inspectorTick(inspector,elapsed)
 inspector.elapsed=inspector.elapsed+elapsed
 inspector.untilPaint=inspector.untilPaint-elapsed
 if inspector.elapsed>=6 then
  stopInspector(inspector);inspectorRender(inspector)
 elseif inspector.untilPaint<=0 then
  inspector.untilPaint=.075;inspectorRender(inspector)
 end
end
function E.AttachConfigPreviewControls(sample)
 local inspector=CreateFrame('Frame',nil,sample)
 inspector.sample=sample;inspector:SetSize(sample:GetWidth(),25)
 inspector:SetPoint('TOPLEFT',sample,'BOTTOMLEFT',0,-3)
 inspector.selector=U.Dropdown(inspector,'Scenario',156,function(self)
  E.ResourceChoiceMenu(self,inspector.scenes,inspector.scene,function(value)
   stopInspector(inspector);inspector.scene=value
   for _,choice in ipairs(inspector.scenes)do if choice.value==value then self:SetText(choice.label);break end end
   if E.DisplayConfigInspector then E.DisplayConfigInspector(inspector,inspector.module,inspector.section,inspector.snapshot)end
  end)
 end)
 inspector.selector:SetPoint('TOPLEFT',inspector,'TOPLEFT',0,0)
 inspector.compare=U.Button(inspector,'Show current',106,function()
  stopInspector(inspector);inspector.original=not inspector.original
  inspector.compare:SetText(inspector.original and'Show draft'or'Show current')
  inspectorRender(inspector)
 end)
 inspector.compare:SetPoint('TOPRIGHT',inspector,'TOPRIGHT',0,0)
 inspector.play=U.Button(inspector,'Play',90,function()
  if inspector.playing then stopInspector(inspector);inspectorRender(inspector);return end
  if inspector.module=='cooldowns'then
   local index=inspector.nextCooldownScene
   inspector.scene=cooldownScenes[index]
   inspector.nextCooldownScene=index%#cooldownScenes+1
  end
  if reducedMotion()then inspectorRender(inspector);return end
  inspector.playing=true;inspector.elapsed=0;inspector.untilPaint=0
  inspector.play:SetText('Stop');inspector:SetScript('OnUpdate',inspectorTick)
  inspectorRender(inspector)
 end)
 inspector:SetScript('OnHide',stopInspector)
 inspectors[inspector]=true
 inspector:Hide()
 return inspector
end
function E.DisplayConfigInspector(inspector,module,section,snapshot)
 local id=section and (section.id or section.title)
 if inspector.module~=module or inspector.sectionID~=id or inspector.snapshot~=snapshot then
  stopInspector(inspector)
  inspector.module,inspector.sectionID,inspector.snapshot=module,id,snapshot
  inspector.raidPreview=module=='groupFrames'and raidPreviewSection(section)
  inspector.scenes=inspector.raidPreview and raidPreviewChoices or scenes[module]
  inspector.scene=inspector.raidPreview and(inspector.sample.raidPreviewSize or 20)or inspector.scenes and inspector.scenes[1].value
  inspector.nextCooldownScene=1
  inspector.original=nil;inspector.compare:SetText('Show current')
 end
 inspector.section=section
 local choices=inspector.scenes
 if choices then
  for _,choice in ipairs(choices)do if choice.value==inspector.scene then inspector.selector:SetText(choice.label);break end end
  inspector.selector:Show()
 else inspector.selector:Hide()end
 if snapshot then inspector.compare:Show()else inspector.compare:Hide()end
 inspector:SetWidth(inspector.sample:GetWidth())
 updateInspectorMotion(inspector)
 inspectorRender(inspector)
end
local beforeProfileChange=E.BeforeProfileChange
E.BeforeProfileChange=function(...)
 for inspector in pairs(inspectors)do stopInspector(inspector)end
 if beforeProfileChange then beforeProfileChange(...)end
end
function E.RefreshGeneralSample(page,group)
 local sample=page.generalSamples and page.generalSamples[group]
 if sample then E.RenderConfigSample(sample,'general',{title=group})end
end
end

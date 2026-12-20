-- Storm UI tooltip appearance and placement.
do
local E=EpochModsStormscion;local M,I=E and E.FeatureSettings,E and E.Interface
if not M or not I then return end
local C=E.CPA;local T={};I.Tooltips=T
local function number(s,key,default,lo,hi)return math.max(lo,math.min(hi,tonumber(s[key])or default))end
M.Register('interface','tooltipStyle',function(s)return{enabled=M.On(s,'TipModEnable'),scale=number(s,'LeaPlusTipSize',1,.5,2),hideHealth=M.On(s,'TipNoHealthBar')}end)
M.Register('interface','tooltipDetails',function(s)return{target=M.On(s,'TipShowTarget',true),ownRank=M.On(s,'TipShowRank'),otherRank=M.On(s,'TipShowOtherRank')}end)
M.Register('interface','tooltipCombat',function(s)return{hide=M.On(s,'TipHideInCombat'),shift=M.On(s,'TipHideShiftOverride',true)}end)
M.Register('interface','tooltipAnchor',function(s)return{mode=math.floor(number(s,'TooltipAnchorMenu',1,1,4)),x=number(s,'TipOffsetX',-13,-5000,5000),y=number(s,'TipOffsetY',94,-5000,5000),cursorX=number(s,'TipCursorX',0,-128,128),cursorY=number(s,'TipCursorY',0,-128,128),follow=false,corner=1,followX=14,followY=-12}end)
local function ownsTooltips()
 return E.ModuleEnabled('tooltips')and M.CanOwnFeature('tooltipsClaimed')
end
local function appearance()return M.Group('interface','tooltipStyle')end
local function placement()return M.Group('interface','tooltipAnchor')end
local function active()return ownsTooltips()and appearance().enabled end
local TipDrag
local function makeDrag()
 local marker=CreateFrame('Frame',nil,UIParent)
 marker:SetFrameStrata('TOOLTIP')
 marker:SetSize(130,64)
 marker:SetMovable(true)
 marker:SetClampedToScreen(true)
 marker:EnableMouse(true)
 marker:SetBackdrop({
  bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=12,insets={left=3,right=3,top=3,bottom=3},
 })
 marker:SetBackdropColor(.08,.18,.29,.95)
 marker:SetBackdropBorderColor(.45,.66,.81,1)
 local label=marker:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 label:SetPoint('CENTER',marker,'CENTER')
 label:SetText('Tooltip position')
 marker:Hide()
 return marker
end
local function setDragScripts()
 TipDrag:SetScript('OnMouseDown',function(marker,button)
  if button=='RightButton'then marker:Hide()
  elseif button=='LeftButton'and ownsTooltips()and not InCombatLockdown()then
   marker.dragging=true;marker:StartMoving()
  end
 end)
 TipDrag:SetScript('OnMouseUp',function(marker,button)
  if button~='LeftButton'or not marker.dragging then return end
  marker.dragging=nil;marker:StopMovingOrSizing()
  local point,parent,relative,x,y=marker:GetPoint()
  if point~='BOTTOMRIGHT'or parent~=UIParent or relative~='BOTTOMRIGHT'then
   local right,bottom=marker:GetRight(),marker:GetBottom()
   local rootRight,rootBottom=UIParent:GetRight(),UIParent:GetBottom()
   if not(right and bottom and rootRight and rootBottom)then return end
   local ratio=UIParent:GetEffectiveScale()/marker:GetEffectiveScale()
   x,y=right-rootRight*ratio,bottom-rootBottom*ratio
  end
  if x and y then
   local anchor=placement()
   anchor.x,anchor.y=x,y
   marker:ClearAllPoints();marker:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',x,y)
  end
 end)
 TipDrag:SetScript('OnHide',function(marker)
  marker.dragging=nil;marker:StopMovingOrSizing()
  T.driver:UnregisterEvent('PLAYER_REGEN_DISABLED')
 end)
end
local yes=E.CPA.IsClientFlag
local function plain(text)return (text or ''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')end
local function fontLine(tooltip,index)return _G[tooltip:GetName()..'TextLeft'..index]end
local function colorCode(r,g,b)return string.format('|cff%02x%02x%02x',r*255,g*255,b*255)end
local function classColor(unit)
 local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[select(2,UnitClass(unit))]
 return color and colorCode(color.r,color.g,color.b)or '|cffffffff'
end
local function enemyColor(level)
 local color=level and level>0 and GetQuestDifficultyColor and GetQuestDifficultyColor(level)
 if color then return color.r,color.g,color.b end
 return 1,.2,.2
end
local function tappedByOthers(unit)
 return yes(UnitIsTapped(unit))and not (UnitIsTappedByPlayer and yes(UnitIsTappedByPlayer(unit)))
end
local function unitColor(unit,isPlayer,reaction,difficulty)
 if isPlayer then return classColor(unit)end
 if tappedByOthers(unit)then return '|cff999999'end
 if difficulty then return difficulty end
 if reaction==4 then return '|cffffff00'end
 if reaction and reaction>4 then return '|cff33ff66'end
 return '|cffffffff'
end
local function hideWorldUnit(tooltip)
 local combat=M.Group('interface','tooltipCombat')
 if combat.hide and GetMouseFocus()==WorldFrame and UnitAffectingCombat('player')
  and select(2,tooltip:GetUnit())and(not combat.shift or not IsShiftKeyDown())then
  tooltip:Hide()
  return true
 end
end
local function levelText(level)
 local format=TOOLTIP_UNIT_LEVEL or 'Level %s'
 return format:find('%%d')and format:format(level)or format:format(tostring(level))
end
local function stripMobLevel(tooltip,unit,level)
 local creature=UnitCreatureType(unit)
 local corpse=CORPSE or 'Corpse'
 local rows={}
 if level>0 then
  rows[(UNIT_LEVEL_TEMPLATE or 'Level %d'):format(level)]=''
  rows[(UNIT_PLUS_LEVEL_TEMPLATE or 'Level %d Elite'):format(level)]=''
  rows[(UNIT_LEVEL_DEAD_TEMPLATE or 'Level %d Corpse'):format(level)]=corpse
  if creature and creature~=''then
   rows[(UNIT_TYPE_LEVEL_TEMPLATE or 'Level %d %s'):format(level,creature)]=creature
   rows[(UNIT_TYPE_PLUS_LEVEL_TEMPLATE or 'Level %d Elite %s'):format(level,creature)]=creature
   rows[(TOOLTIP_UNIT_LEVEL_TYPE or 'Level %s (%s)'):format(tostring(level),creature)]=creature
  end
 else
  rows[UNIT_LETHAL_LEVEL_TEMPLATE or 'Level ??']=''
  rows[UNIT_LETHAL_LEVEL_DEAD_TEMPLATE or 'Level ?? Corpse']=corpse
  if creature and creature~=''then
   rows[(UNIT_TYPE_LETHAL_LEVEL_TEMPLATE or 'Level ?? %s'):format(creature)]=creature
  end
 end
 for index=2,tooltip:NumLines()do
  local line=fontLine(tooltip,index)
  local replacement=line and rows[plain(line:GetText())]
  if replacement then line:SetText(replacement);return end
 end
end
local mobStars={}
local function clearMobStars()
 for _,star in ipairs(mobStars)do star:Hide()end
end
local function showMobStar(tooltip,title,index,silver,x,size)
 local star=mobStars[index]
 if not star then
  star=tooltip:CreateTexture(nil,'OVERLAY')
  -- Same atlas crop as the nameplate classification star.
  star:SetTexture([[Interface\Glues\CharacterSelect\Glues-AddOn-Icons]])
  star:SetTexCoord(.75,1,0,1)
  mobStars[index]=star
 end
 star:SetSize(size,size)
 star:SetPoint('LEFT',title,'LEFT',x,0)
 star:SetDesaturated(silver)
 if silver then star:SetVertexColor(1,1,1,1)else star:SetVertexColor(1,.92,.65,1)end
 star:Show()
end
local function mobPrefix(tooltip,title,level,kind)
 local elite=kind=='elite'or kind=='rareelite'
 local rare=kind=='rare'or kind=='rareelite'
 local label=level>0 and tostring(level)or '??'
 local stars=level>0 and (elite or rare)and E.Nameplates and E.ModuleEnabled('nameplates')
  and E.Settings('nameplates').npCompactClassification~=false
 if stars then
  -- Measure in the title font so the silver/gold textures sit inside the brackets.
  local count=elite and rare and 2 or 1
  title:SetText('['..label)
  local x=title:GetStringWidth()
  title:SetText('X\194\160X')
  local padded=title:GetStringWidth()
  title:SetText('XX')
  local space=math.max(1,padded-title:GetStringWidth())
  local length=math.ceil(11*count/space)
  local step=length*space/count
  for i=1,count do
   showMobStar(tooltip,title,i,not elite or i==2,x+(i-.5)*step-5,10)
  end
  label=label..('\194\160'):rep(length)
 else
  if elite then label=label..'+'end
  if rare then label=label..' '..(ITEM_QUALITY3_DESC or 'Rare')end
 end
 return '['..label..'] '
end
local targetLine,lastTargetText
local function formatUnit(tooltip)
 local _,unit=tooltip:GetUnit()
 if not unit or hideWorldUnit(tooltip)then return end
 local name,realm=UnitName(unit)
 if not name then return end
 local details=M.Group('interface','tooltipDetails')
 local player=yes(UnitIsPlayer(unit))
 local reaction=not player and UnitReaction(unit,'player')
 local hostile=reaction and reaction<4
 local level=hostile and UnitLevel(unit)
 local difficulty=hostile and colorCode(enemyColor(level))
 local first=fontLine(tooltip,1)
 if first then
  local title=player and (UnitPVPName(unit)or name)or name
  if realm and realm~=''then title=title..' - '..realm end
  local color=unitColor(unit,player,reaction,difficulty)
  if level and (level>0 or level==-1)then
   local kind=UnitClassification(unit)
   local prefix=mobPrefix(tooltip,first,level,kind)
   title=difficulty..prefix..(color~=difficulty and '|r'..color or '')..title
   stripMobLevel(tooltip,unit,level)
  else title=color..title end
  first:SetText(title..'|r')
 end
 if player then
  local guild,rank=GetGuildInfo(unit)
  local sameGuild=yes(UnitIsInMyGuild(unit))
  local showRank=sameGuild and details.ownRank or not sameGuild and details.otherRank
  local prefix=levelText(UnitLevel(unit)or 0)
  local class=UnitClass(unit)
  for index=2,tooltip:NumLines()do
   local line=fontLine(tooltip,index)
   local content=line and plain(line:GetText())
   if guild and (content==guild or content=='<'..guild..'>' or rank and content==guild..' - '..rank)then
    line:SetText('|cff9bb2ea'..guild..(showRank and rank and ' - '..rank or '')..'|r')
   elseif class and content and content:find(prefix,1,true)==1 and not content:find(class,1,true)then
    line:SetText(content..' '..classColor(unit)..class..'|r')
   end
  end
 end
 local target=unit..'target'
 local targetName=details.target and UnitName(target)
 if targetName then
  local value=yes(UnitIsUnit(target,'player'))and '|c12ff4400'..(YOU or 'YOU')or classColor(target)..targetName
  local text=(TARGET or 'Target')..': '..value..'|r'
  if targetLine and targetLine:GetText()==lastTargetText then targetLine:SetText(text)
  else tooltip:AddLine(text);targetLine=fontLine(tooltip,tooltip:NumLines())end
  lastTargetText=text
 elseif targetLine and targetLine:GetText()==lastTargetText then
  targetLine:SetText('');targetLine,lastTargetText=nil,nil
 end
end
local scaleNames={'GameTooltip','FriendsTooltip','AutoCompleteBox','ItemRefTooltip','ItemRefShoppingTooltip1','ItemRefShoppingTooltip2','ShoppingTooltip1','ShoppingTooltip2','EmbeddedItemTooltip','NamePlateTooltip','TRP3_MainTooltip','TRP3_CharacterTooltip'}
local scales=setmetatable({},{__mode='k'});local showHooks=setmetatable({},{__mode='k'})
local hooked=false;local suppressed=false;local wasActive=false
local follow,follower
local corners={'TOPLEFT','TOPRIGHT','BOTTOMLEFT','BOTTOMRIGHT'}
local function followCursor(frame)
 local tooltip=GameTooltip
 local owner=tooltip:GetOwner()
 if not follow or not tooltip:IsShown()or (owner and owner.stormFixedTooltipAnchor)then frame:Hide();return end
 local corner=corners[follow.corner]or corners[1]
 local scale=tooltip:GetEffectiveScale()
 local rootScale=UIParent:GetEffectiveScale()
 if scale<=0 or rootScale<=0 then return end
 local cursorX,cursorY=GetCursorPosition()
 local width,height=tooltip:GetWidth(),tooltip:GetHeight()
 local right=UIParent:GetWidth()*rootScale/scale
 local top=UIParent:GetHeight()*rootScale/scale
 local x,y=cursorX/scale+(follow.followX or 14),cursorY/scale+(follow.followY or -12)
 if corner=='TOPRIGHT'or corner=='BOTTOMRIGHT'then x=x-width end
 if corner=='TOPLEFT'or corner=='TOPRIGHT'then y=y-height end
 x=math.max(0,math.min(right-width,x));y=math.max(0,math.min(top-height,y))
 if frame.x==x and frame.y==y and frame.owner==owner then return end
 frame.x,frame.y,frame.owner=x,y,owner
 tooltip:ClearAllPoints();tooltip:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',x,y)
end
local function startFollow()
 if not follow then return end
 local owner=GameTooltip:GetOwner()
 if owner and owner.stormFixedTooltipAnchor then return end
 if not follower then
  follower=CreateFrame('Frame');follower:SetScript('OnUpdate',followCursor)
 end
 follower.x=nil;follower:Show();followCursor(follower)
end
local function applyDefaultAnchor(tooltip,parent)
 if tooltip~=GameTooltip or not parent or parent.stormFixedTooltipAnchor or not ownsTooltips()then return end
 local anchor=M.Group('interface','tooltipAnchor')
 if follow then
  tooltip:SetOwner(parent,'ANCHOR_NONE');tooltip.default=1
  if tooltip:IsShown()then startFollow()end
  return
 end
 if anchor.mode==1 then return end
 -- The native default handler has already placed the tooltip on UIParent.
 -- Release that point before transferring it to a native cursor anchor.
 tooltip:ClearAllPoints()
 if anchor.mode==2 then
  tooltip:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',anchor.x,anchor.y)
 else
  local mode=anchor.mode==3 and 'ANCHOR_CURSOR' or 'ANCHOR_CURSOR_RIGHT'
  tooltip:SetOwner(parent,mode,anchor.cursorX,anchor.cursorY)
  tooltip.default=1
 end
end
local function hideHealth(bar)
 if active()and appearance().hideHealth then
  suppressed=suppressed or bar:IsShown();bar:Hide()
 end
end
local function scaleObjects()
 if not active()then
  for frame,scale in pairs(scales)do frame:SetScale(scale);scales[frame]=nil end
  return
 end
 local scale=appearance().scale
 for _,name in ipairs(scaleNames)do
  local frame=_G[name]
  if frame then
   if not showHooks[frame]and frame.HookScript then
    showHooks[frame]=true
    frame:HookScript('OnShow',function(self)
     if active()then if scales[self]==nil then scales[self]=self:GetScale()end;self:SetScale(appearance().scale)end
    end)
   end
   if scales[frame]==nil then scales[frame]=frame:GetScale()end
   if frame:GetScale()~=scale then frame:SetScale(scale)end
  end
 end
end
local function installHooks()
 if hooked or not GameTooltip then return end;hooked=true
 if GameTooltip_SetDefaultAnchor then hooksecurefunc('GameTooltip_SetDefaultAnchor',applyDefaultAnchor)end
 GameTooltip:HookScript('OnTooltipSetUnit',function(self)
  clearMobStars()
  if not ownsTooltips()then return end
  if appearance().enabled then formatUnit(self);return end
  -- Preserve the native title and layout when custom styling is off.
  local _,unit=self:GetUnit()
  local reaction=unit and UnitReaction(unit,'player')
  if reaction and reaction<4 and not yes(UnitIsPlayer(unit))and not tappedByOthers(unit)then
   local title=fontLine(self,1)
   if title then title:SetTextColor(enemyColor(UnitLevel(unit)))end
  end
 end)
 -- An addon that appends a line can call Show after the unit hook. Keep the
 -- world-unit combat rule consistent in either addon load order.
 GameTooltip:HookScript('OnShow',function(self)
  if active()then hideWorldUnit(self)end
  if self:IsShown()then startFollow()end
 end)
 GameTooltip:HookScript('OnTooltipCleared',clearMobStars)
 GameTooltip:HookScript('OnHide',function()
  clearMobStars()
  if follower then follower:Hide();follower.x=nil end
 end)
 if GameTooltipStatusBar then GameTooltipStatusBar:HookScript('OnShow',hideHealth)end
end
local driver=CreateFrame('Frame');T.driver=driver
function T.ApplySettings()
 local enabled=active()
 local anchor=placement()
 local wasFollowing=follow
 follow=ownsTooltips()and anchor.follow and anchor or nil
 if ownsTooltips()then installHooks()end
 if wasFollowing and not follow then
  if follower then follower:Hide()end
  if GameTooltip and GameTooltip:IsShown()then GameTooltip:Hide()end
 end
 scaleObjects()
 -- Existing native unit content is refreshed by its owner on the next hover.
 -- Never rebuild it here: other addons may already have appended ID/quest lines.
 if(enabled or wasActive)and GameTooltip and GameTooltip:IsShown()and select(2,GameTooltip:GetUnit())then GameTooltip:Hide()end
 if enabled then
  if appearance().hideHealth and GameTooltipStatusBar then hideHealth(GameTooltipStatusBar)
  elseif suppressed and GameTooltipStatusBar then
   suppressed=false
   if GameTooltip:IsShown()and select(2,GameTooltip:GetUnit())then GameTooltipStatusBar:Show()end
  end
  driver:RegisterEvent('ADDON_LOADED')
 else
  driver:UnregisterEvent('ADDON_LOADED');suppressed=false
 end
 if T.drag then
  TipDrag:SetScale(appearance().scale)
  if not ownsTooltips() or anchor.mode~=2 then
   TipDrag:StopMovingOrSizing();TipDrag:Hide();driver:UnregisterEvent('PLAYER_REGEN_DISABLED')
  end
 end
 if follow and GameTooltip and GameTooltip:IsShown()then startFollow()end
 wasActive=enabled
end
function I.MoveTooltipAnchor()
 local anchor=placement()
 if not ownsTooltips()or anchor.mode~=2 or InCombatLockdown()then return false end
 if not T.drag then
  TipDrag=makeDrag();T.drag=TipDrag;setDragScripts()
  local window=E.configWindow
  if window and window.HookScript then window:HookScript('OnHide',function()TipDrag:StopMovingOrSizing();TipDrag:Hide()end)end
  for _,page in pairs(window and window.pages or{})do if page.module=='tooltips'and page.HookScript then page:HookScript('OnHide',function()TipDrag:StopMovingOrSizing();TipDrag:Hide()end)end end
 end
 TipDrag:StopMovingOrSizing();TipDrag:ClearAllPoints();TipDrag:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',anchor.x,anchor.y);TipDrag:SetScale(appearance().scale)
 if TipDrag:IsShown()then TipDrag:Hide()else TipDrag:Show();driver:RegisterEvent('PLAYER_REGEN_DISABLED')end
 return true
end
function I.PreviewTooltipPlacement()
 if not follow or not GameTooltip or not E.configWindow then return false end
 if GameTooltip:IsShown()and GameTooltip:GetOwner()==E.configWindow then GameTooltip:Hide();return true end
 GameTooltip:SetOwner(E.configWindow,'ANCHOR_NONE')
 GameTooltip:SetText('Tooltip placement')
 GameTooltip:AddLine('Move the pointer to preview the selected corner and offsets.',1,1,1,true)
 GameTooltip:Show()
 return true
end
I.RegisterSurfaceApply('tooltips',T.ApplySettings)
local function reset(group,method)I[method]=function()return M.Reset('interface',group)end;return{type='action',label='Reset defaults',method=method}end
local function field(key,label,kind,extra)local f={key=key,label=label,type=kind or'toggle'};for k,v in pairs(extra or{})do f[k]=v end;return f end
local schema=C.schemas.interface
local function cursorSelected()local mode=placement().mode;return mode==3 or mode==4 end
local function useNativePlacement()return not placement().follow end
local function fixedSelected()return useNativePlacement()and placement().mode==2 end
local function showCursorOffsets()return useNativePlacement()and cursorSelected()end
local sections={
 {id='tooltipStyle',title='Tooltip appearance',fields={field('tooltipStyle.enabled','Customize tooltip appearance'),field('tooltipStyle.scale','Tooltip scale','range',{min=.5,max=2,step=.05}),field('tooltipStyle.hideHealth','Hide tooltip health bar'),reset('tooltipStyle','ResetTooltipStyle')}},
 {id='tooltipDetails',title='Unit tooltip details',fields={field('tooltipDetails.target','Show the unit\'s target'),field('tooltipDetails.ownRank','Show your guild rank'),field('tooltipDetails.otherRank','Show other players\' guild ranks'),reset('tooltipDetails','ResetTooltipDetails')}},
 {id='tooltipCombat',title='Tooltips during combat',fields={field('tooltipCombat.hide','Hide world-unit tooltips'),field('tooltipCombat.shift','Hold Shift to show','toggle',{visibleWhen={key='tooltipCombat.hide',equals=true},tooltip='Only world-unit tooltips are hidden. Tooltips opened from UI frames remain visible.'}),reset('tooltipCombat','ResetTooltipCombat')}},
 {id='tooltipAnchor',title='Tooltip placement',fields={
 field('tooltipAnchor.follow','Always follow cursor','toggle',{tooltip='Keeps tooltips attached to your cursor and inside the screen.'}),
 field('tooltipAnchor.corner','Tooltip corner','select',{options={'Top left','Top right','Bottom left','Bottom right'},visibleWhen={key='tooltipAnchor.follow',equals=true}}),
 field('tooltipAnchor.followX','Horizontal offset','range',{min=-128,max=128,step=1,visibleWhen={key='tooltipAnchor.follow',equals=true}}),
 field('tooltipAnchor.followY','Vertical offset','range',{min=-128,max=128,step=1,visibleWhen={key='tooltipAnchor.follow',equals=true}}),
 {type='action',label='Preview cursor placement',method='PreviewTooltipPlacement',visibleWhen={key='tooltipAnchor.follow',equals=true}},
 field('tooltipAnchor.mode','Position','select',{menu=true,visible=useNativePlacement,options={'Game default','Fixed position','At cursor','Right of cursor'},tooltip='Positions tooltips that use the game\'s default placement. Both cursor options use the X and Y offsets.'}),
 field('tooltipAnchor.cursorX','Cursor X','range',{min=-128,max=128,step=1,visible=showCursorOffsets}),
 field('tooltipAnchor.cursorY','Cursor Y','range',{min=-128,max=128,step=1,visible=showCursorOffsets}),
 {type='action',label='Move tooltip marker',method='MoveTooltipAnchor',visible=fixedSelected,tooltip='Drag the blue marker to set the tooltip position. Right-click the marker to close it.'},
 reset('tooltipAnchor','ResetTooltipAnchor'),
 }},
}
for _,section in ipairs(sections)do schema.sections[#schema.sections+1]=section end
I.TooltipsReady=true
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN'then T.ApplySettings()
 elseif event=='PLAYER_REGEN_DISABLED'then if T.drag then TipDrag:StopMovingOrSizing();TipDrag:Hide()end;driver:UnregisterEvent('PLAYER_REGEN_DISABLED')
 elseif event=='ADDON_LOADED'and active()then scaleObjects()end
end)
end

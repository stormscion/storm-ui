-- CPA nameplate presentation for original 3.3.5. Native tokens or unique
-- observable target/mouseover matches supply data; NPC names alone do not.
local E=EpochModsStormscion
if not E then return end
E.CPA=E.CPA or {};E.CPA.schemas=E.CPA.schemas or {}
local N={plates=setmetatable({},{__mode='k'}),version=1}
E.Nameplates=N
E.CPA.modules=E.CPA.modules or {};E.CPA.modules.nameplates=N
local FONT=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local WHITE=[[Interface\Buttons\WHITE8X8]]
local BORDER=[[Interface\Tooltips\Nameplate-Border]]
local PLATE_STRATA='BACKGROUND'
local defaults={npDots=true,npSpellIds='2944, 589, 15286',npOnlyMine=true,npSwipe=true,
 npHoverIconGrow=true,npHoverIconGrowth=33,npIconSize=18,npXOffset=0,npYOffset=1,npLowerAuraIcons=false,
 priestHideNameplateNumbers=true,npScalePercent=57.5,npNameSizePercent=67,npNameHoverFull=true,
 npNameHoverColorEnabled=false,npNameHoverColor='FFD100',npHoverHealth=true,npAlwaysHealth=true}
defaults.npFitCollision=true;defaults.npOpaque=true;defaults.npAggroGlow=true;defaults.npCompactClassification=true
defaults.npTankThreat=2
defaults.npDebuffs=true;defaults.npBuffs=true;defaults.npDebuffsListedOnly=true;defaults.npMajorBuffsOnly=true
defaults.npComboPoints=false
defaults.npAllPlateDebuffs=false
defaults.npDebuffAnchor=1;defaults.npBuffAnchor=2;defaults.npBuffXOffset=0;defaults.npBuffYOffset=-18;defaults.npMaxIcons=8
defaults.npBuffSpellIds='17, 642, 871, 1022, 1044, 1463, 1719, 2825, 5277, 6346, 10060, 11426, 12042, 12292, 12472, 12975, 22812, 22842, 23920, 29166, 31224, 31884, 32182, 33206, 45438, 47585'
local retiredSettings={'npBackdrop','npGradientStyle','npGradientReach','npGradientVerticalReach','npGradientOpacity','npGradientColor','npHoverGradient','npHoverAlways','npHoverGradientColor','npVerticalBackdropV1','npDevouringPlague','npShadowWordPain','npVampiricEmbrace','npFlash','npRefreshFraction','npSize575V1'}
local function settings()return E.Settings('nameplates')end
local function value(key)local v=settings()[key];if v==nil then return defaults[key]end;return v end
local function on(key)return value(key)~=false end
local function number(key,min,max)local v=tonumber(value(key))or defaults[key]or 0;return math.max(min,math.min(max,v))end
local function enabled()return E.ModuleEnabled('nameplates')end
local function show(f,yes)
 yes=not not yes
 if yes then if f.epochDesiredShown~=true or not f:IsShown()then f:Show()end
 elseif f.epochDesiredShown~=false or f:IsShown()then f:Hide()end
 f.epochDesiredShown=yes
end
local function field(key,label,kind,min,max,step)
 return {key=key,label=label,type=kind or 'toggle',default=defaults[key],min=min,max=max,step=step}
end
local function validateIds(text)
 text=tostring(text or'')
 if text:find('[^%d%s,;]')then return nil,'Use positive spell IDs separated by spaces or commas.'end
 local ids,seen={},{}
 for token in text:gmatch('%d+')do
  local id=tonumber(token)
  if not id or id<1 or id>2147483647 then return nil,'Spell IDs must be positive integers.'end
  if not seen[id]then seen[id]=true;ids[#ids+1]=tostring(id)end
 end
 if #ids>40 then return nil,'Use at most 40 spell IDs.'end
 return table.concat(ids,', ')
end
N.ValidateSpellIds=validateIds
local function validateHex(text)
 text=tostring(text or''):gsub('^#',''):upper()
 if #text~=6 or text:find('[^%x]')then return nil,'Enter a six-digit color, for example FFD100.'end
 return text
end
local function auraRowsVisible()return on('npDots')and(on('npDebuffs')or on('npBuffs'))end
E.CPA.schemas.nameplates={title='Nameplates',description='Customize enemy names, health text and aura icons.',sections={
 {id='appearance',title='Appearance',fields={
  field('npScalePercent','Nameplate size (%)','number',20,150,.5),field('npNameSizePercent','NPC name size (%)','number',25,100,1),
  field('npAlwaysHealth','Always show health'),field('npHoverHealth','Show health on hover'),
  field('npFitCollision','Match spacing to nameplate size'),field('npOpaque','Keep nameplates opaque'),
  {key='npAggroGlow',label='Show aggro glow',type='toggle',default=true,
   tooltip='Adds a glow along the nameplate edge. It follows tank threat colors when available.'},
  {key='npTankThreat',label='Tank threat colors',type='select',menu=true,options={'Off','Automatic','Always in groups'},default=2,
   tooltip='Only in party or raid combat. Green means secure, amber means losing your lead, red means lost aggro, and blue means another tank has aggro. Automatic checks your role or tank stance.'},
  {key='npCompactClassification',label='Compact elite and rare icons',type='toggle',default=true,
   tooltip='Shows a gold elite star by the level and a silver rare star at the left of the health bar. Turn off to restore the full dragon border.'},
  {label='Target health color',type='action',visible=function()return E.ConditionalColors~=nil end,
   action=function()return E.ConditionalColors.OpenTargetHealth()end},
  {type='separator',label='Name on hover'},field('npNameHoverFull','Full-size name on hover'),field('npNameHoverColorEnabled','Change name color on hover'),
  {key='npNameHoverColor',label='Hover color',type='text',hexColor=true,maxLetters=7,default=defaults.npNameHoverColor,validate=validateHex,visibleWhen={key='npNameHoverColorEnabled',equals=true}},
 }},
 {id='debuffs',title='Debuffs',visible=function()return on('npDots')end,fields={
  field('npDebuffs','Show enemy debuffs'),
  {key='npComboPoints',label='Show combo points',type='toggle',default=false,
   tooltip='Shows the active combo-point count first in your target’s debuff row. Uses one slot in the row.'},
  field('npOnlyMine','Only my debuffs'),field('npDebuffsListedOnly','Only listed debuffs'),
  {key='npSpellIds',label='Debuff spell IDs',type='text',findSpell='append',default=defaults.npSpellIds,validate=validateIds,visibleWhen={key='npDebuffsListedOnly',equals=true},tooltip='Choose spells or enter IDs separated by commas or spaces. Matching ranks are included.'},
  field('npDebuffAnchor','Debuff position','select'),field('npXOffset','Debuff X','number',-200,200,1),field('npYOffset','Debuff Y','number',-200,200,1),
 }},
 {id='buffs',title='Buffs',visible=function()return on('npDots')end,fields={
  field('npBuffs','Show enemy buffs'),field('npMajorBuffsOnly','Only listed buffs'),
  {key='npBuffSpellIds',label='Buff spell IDs',type='text',findSpell='append',default=defaults.npBuffSpellIds,validate=validateIds,visibleWhen={key='npMajorBuffsOnly',equals=true},tooltip='Choose buffs or enter spell IDs to show on enemy nameplates.'},
  field('npBuffAnchor','Buff position','select'),field('npBuffXOffset','Buff X','number',-200,200,1),field('npBuffYOffset','Buff Y','number',-200,200,1),
 }},
 {id='auraIcons',title='Aura display',fields={
  field('npDots','Show aura icons'),field('npMaxIcons','Maximum icons per row','number',1,20,1),field('npIconSize','Icon size','number',8,60,1),
  {key='npAllPlateDebuffs',type='toggle',label='Show auras on all plates',default=false,
   tooltip='Show buffs, debuffs and enabled quest badges on visible enemies. On older clients, timed auras need a target or hover to be identified first.'},
  field('npLowerAuraIcons','Keep aura icons in the background'),
  field('npHoverIconGrow','Enlarge aura icons on hover'),field('npHoverIconGrowth','Hover growth (%)','number',0,100,1),
 }},
}}
for _,section in ipairs(E.CPA.schemas.nameplates.sections)do
 for _,f in ipairs(section.fields)do
  if f.key=='npDebuffAnchor'or f.key=='npBuffAnchor'then f.options={'Above','Below','Left','Right'}end
  if section.id=='debuffs'and f.key~='npDebuffs'then f.visible=function()return on('npDebuffs')end end
  if section.id=='buffs'and f.key~='npBuffs'then f.visible=function()return on('npBuffs')end end
  if f.key=='npAllPlateDebuffs'then
   f.visible=function()
    return auraRowsVisible()or(E.QuestingLoader and E.ModuleEnabled('questing')and E.Settings('questing').nameplateIcons~=false)
   end
  elseif section.id=='auraIcons'and f.key~='npDots'then f.visible=auraRowsVisible end
  if f.key=='npHoverHealth'then f.visibleWhen={key='npAlwaysHealth',equals=false}
  elseif f.key=='npHoverIconGrowth'then f.visibleWhen={key='npHoverIconGrow',notEquals=false}end
 end
end
N.defaults=defaults
local spellMap,tracked,buffMap={},{},{}
local function refreshSpells()
 for k in pairs(spellMap)do spellMap[k]=nil end
 for k in pairs(buffMap)do buffMap[k]=nil end
 tracked={}
 local canonical=validateIds(value('npSpellIds'))or defaults.npSpellIds
 for token in canonical:gmatch('%d+')do
  local id=tonumber(token);local name,_,icon=GetSpellInfo(id)
  tracked[#tracked+1]={id=id,name=name,texture=icon};spellMap[id]=#tracked
  if name then spellMap[name]=#tracked end
 end
 for token in (validateIds(value('npBuffSpellIds'))or defaults.npBuffSpellIds):gmatch('%d+')do
  local id=tonumber(token);local name=GetSpellInfo(id);buffMap[id]=true;if name then buffMap[name]=true end
 end
end
refreshSpells()
local unitAuras={}
local auraDirty={}
local function own(caster)return caster=='player'or caster=='pet'or(caster and UnitIsUnit and UnitIsUnit(caster,'player'))end
local function auraPriority(a,b)return a.kind<b.kind end
local function scanAuras(unit,guid)
 local now=GetTime();local cache=unitAuras[unit]
 if cache and cache.guid==guid and not auraDirty[unit]and now-cache.time<.5 then return cache end
 cache=cache or {spells={}};cache.guid=guid;cache.time=now;cache.n=0;unitAuras[unit]=cache;auraDirty[unit]=nil
 cache.revision=(cache.revision or 0)+1
 local cfg=settings()
 local seen=cache.seen or {};cache.seen=seen
 local onlyMine=cfg.npOnlyMine~=false
 for group=1,2 do
  local helpful=group==2
  local api,allowed,listed,filter
  if helpful then api,allowed,listed,filter=UnitBuff,cfg.npBuffs,cfg.npMajorBuffsOnly,buffMap
  else api,allowed,listed,filter=UnitDebuff,cfg.npDebuffs,cfg.npDebuffsListedOnly,spellMap end
  if allowed~=false and api then
   for key in pairs(seen)do seen[key]=nil end
   for index=1,40 do
    local name,_,texture,count,_,duration,expires,caster,_,_,id=api(unit,index)
    if not name then break end
    local identity=tostring(id or name)
    if (listed==false or filter[id]or filter[name])and not seen[identity]and(helpful or not onlyMine or own(caster))then
     seen[identity]=true;cache.n=cache.n+1
     local a=cache.spells[cache.n]or {};cache.spells[cache.n]=a
     local priority=spellMap[id]or spellMap[name]
     a.name=name;a.texture=texture;a.count=count or 0;a.duration=tonumber(duration)or 0
     a.expires=tonumber(expires)or 0;a.index=index;a.kind=(group-1)*1000+(priority or index+100);a.helpful=helpful
     a.spellId=id;a.caster=caster
    end
   end
  end
 end
 for i=#cache.spells,cache.n+1,-1 do cache.spells[i]=nil end
 table.sort(cache.spells,auraPriority)
 cache.debuffs=cache.debuffs or{spells={}};cache.buffs=cache.buffs or{spells={}}
 cache.debuffs.n=0;cache.buffs.n=0
 for _,a in ipairs(cache.spells)do local row=a.helpful and cache.buffs or cache.debuffs;row.n=row.n+1;row.spells[row.n]=a end
 for group=1,2 do
  local row=group==1 and cache.debuffs or cache.buffs
  for i=#row.spells,row.n+1,-1 do row.spells[i]=nil end
 end
 return cache
end
N.ReadAuras=scanAuras
local function regions(frame)return {frame:GetRegions()}end
local function isFont(v)return v and v.GetObjectType and v:GetObjectType()=='FontString'end
local function isStatus(v)return v and v.GetObjectType and v:GetObjectType()=='StatusBar'end
local function discoverParts(plate)
 local uf=plate.UnitFrame
 local bars=uf and uf.HealthBarsContainer
 local health=(bars and(bars.healthBar or bars.HealthBar))or(uf and(uf.healthBar or uf.healthbar))
 if not health and plate.GetChildren then
  for _,child in ipairs({plate:GetChildren()})do if isStatus(child)then health=child;break end end
 end
 local name=uf and uf.name
 if not(name and name.GetText)then
  local r=regions(plate);name=isFont(r[7])and r[7]or nil
  if not name then for _,v in ipairs(r)do
   if isFont(v)then local text=v:GetText();if type(text)=='string'and text~=''and not text:match('^[%d%?%+]+$')then name=v end end
  end end
 end
 return health,name
end
function N.IsPlate(plate)
 if not plate or not plate.GetRegions then return false end
 for _,r in ipairs(regions(plate))do
  if r and r.GetObjectType and r:GetObjectType()=='Texture'and r:GetTexture()==BORDER then return true end
 end
 return false
end
local function cleanName(text)
 if type(text)~='string'then return nil end
 return(text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('^%s+',''):gsub('%s+$',''))
end
local function hovered(plate)
 if GetMouseFocus then
  local focus=GetMouseFocus()
  for _=1,12 do
   if not focus then break end
   if focus==plate then return true end
   focus=focus.GetParent and focus:GetParent()or nil
  end
 end
 return MouseIsOver and MouseIsOver(plate)or false
end
-- Off-target spell labels require a uniquely visible caster name PLUS its
-- native spell icon. Duplicate names/hints remain blank rather than guessed.
local castHints={}
local function plateName(rec)
 local raw=rec.name and rec.name:GetText()
 if rec.questRawName~=raw then rec.questRawName,rec.questName=raw,cleanName(raw)end
 return rec.questName
end
-- A show/hide can occur between two combat events. Check uniqueness against
-- live plates here, even if the last render had a single candidate.
local function uniqueCaster(name)
 if not name or name==''then return false end
 local found=false
 for _,rec in pairs(N.plates)do
  if rec.plate:IsShown()and plateName(rec)==name then
   if found then return false end
   found=true
  end
 end
 return found
end
function N.NoteCast(_,kind,guid,name,_,_,_,_,spellID,spellName)
 if(kind~='SPELL_CAST_START'and kind~='SPELL_CAST_SUCCESS')or not guid or not name or not spellName then return end
 if not uniqueCaster(name)then return end
 local _,_,icon,_,_,_,duration=GetSpellInfo(spellID)
 if not icon then return end
 local now=GetTime()
 for key,hint in pairs(castHints)do if hint.expires<now then castHints[key]=nil end end
 castHints[guid]={unitName=name,spellName=spellName,icon=icon,expires=now+(type(duration)=='number'and duration>0 and duration/1000+1 or 30)}
 return true
end
function N.CastHint(rec)
 if not rec.name or not rec.currentCastIconPath then return end
 local name=plateName(rec)
 local match,now=nil,GetTime()
 for _,hint in pairs(castHints)do
  if hint.expires>=now and hint.unitName==name and hint.icon==rec.currentCastIconPath then
   if match then return end;match=hint
  end
 end
 if match and uniqueCaster(name)then return match.spellName,match.icon end
end
function N.IsHovered(rec)
 return hovered(rec.plate)or(not rec.preview and rec.guid and UnitExists('mouseover')and UnitGUID('mouseover')==rec.guid)or false
end
function N.HoverNameColor()
 local hex=validateHex(value('npNameHoverColor'))or defaults.npNameHoverColor
 return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255
end
local function resetIdentity(rec)
 rec.tankColor=nil
 rec.guid=nil;rec.unit=nil;rec.aura=nil;rec.lastGuid=nil;rec.castMemory=nil;rec.currentCastIconPath=nil
 rec.observedAuras=nil
 rec.cameraAuras=nil
 rec.layoutKey=nil
 if rec.questBadge then show(rec.questBadge,false)end
 if rec.classificationBadge then show(rec.classificationBadge,false)end
 if rec.classificationRareBadge then show(rec.classificationRareBadge,false)end
 if rec.raidBadge then show(rec.raidBadge,false)end
 if rec.comboBadge then show(rec.comboBadge,false)end
 rec.classificationRightInset,rec.silverBadge,rec.leftBadgeInset,rec.raidBadge=nil,nil,nil,nil
 if rec.root then rec.root:Hide()end
end
local applyPlateScale
local pendingPlates={}
local SWIPE_ATLAS=[[Interface\AddOns\EpochModsStormscion\Media\NameplateSwipe.blp]]
local function createAuraTile(parent)
 local tile=CreateFrame('Frame',nil,parent);tile:EnableMouse(false)
 tile.icon=tile:CreateTexture(nil,'ARTWORK');tile.icon:SetAllPoints(tile)
 return tile
end
local function createIcon(parent)
 local f=createAuraTile(parent)
 f.icon:SetTexCoord(.08,.92,.08,.92)
 local sweep=f:CreateTexture(nil,'OVERLAY');sweep:SetAllPoints(f);sweep.epochAuraSwipe=true
 local loaded=sweep:SetTexture(SWIPE_ATLAS);sweep:Hide()
 if loaded~=false and sweep:GetTexture()~=nil then f.sweep=sweep;sweep:SetVertexColor(0,0,0,.66)end
 f.cooldown=CreateFrame('Cooldown',nil,f,'CooldownFrameTemplate');f.cooldown:SetAllPoints(f);f.cooldown:EnableMouse(false)
 if f.cooldown.SetDrawEdge then f.cooldown:SetDrawEdge(false)end
 if f.cooldown.SetDrawBling then f.cooldown:SetDrawBling(false)end
 if f.cooldown.SetHideCountdownNumbers then f.cooldown:SetHideCountdownNumbers(true)end
 f.cooldown.noCooldownCount=true
 f.cooldown.stormOwnedSwipe=f.sweep~=nil
 if f.sweep then f.cooldown:SetAlpha(0)end
 f.label=f:CreateFontString(nil,'OVERLAY');f.label:SetFont(FONT,9,'OUTLINE');f.label:SetPoint('CENTER',f,'CENTER',0,0);f.label:SetText('')
 f:Hide();return f
end
local function makeDisplay(rec)
 local plate=rec.plate
 local root=CreateFrame('Frame',nil,plate);rec.root=root;root:EnableMouse(false)
 if not rec.embedded then root:SetFrameStrata(rec.preview and'HIGH'or PLATE_STRATA)end
 root:SetFrameLevel(plate:GetFrameLevel()+10)
 rec.iconsHost=CreateFrame('Frame',nil,root);rec.iconsHost:EnableMouse(false);rec.iconsHost:SetFrameLevel(root:GetFrameLevel()+3)
 rec.icons={}
 root:Hide()
end
local function comboBadge(rec)
 local badge=rec.comboBadge
 if badge then return badge end
 badge=createAuraTile(rec.iconsHost);rec.comboBadge=badge
 badge.icon:SetTexture([[Interface\Buttons\WHITE8X8]])
 local edge=badge:CreateTexture(nil,'OVERLAY');badge.edge=edge
 edge:SetAllPoints(badge);edge:SetTexture([[Interface\Buttons\UI-Quickslot2]])
 edge:SetTexCoord(12/64,51/64,12/64,51/64)
 local label=badge:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall');badge.label=label
 local font,_,flags=label:GetFont()
 badge.font,badge.outline=font or FONT,flags and flags~='' and flags or 'OUTLINE'
 label:SetPoint('CENTER',badge,'CENTER',0,0)
 return badge
end
local function setAuraRowLevel(host,icons,level)
 if not host then return end
 if host:GetFrameLevel()~=level then host:SetFrameLevel(level)end
 for _,icon in ipairs(icons)do
  if icon:GetFrameLevel()~=level+1 then icon:SetFrameLevel(level+1)end
  if icon.cooldown:GetFrameLevel()~=level+2 then icon.cooldown:SetFrameLevel(level+2)end
  if E.Cooldowns then E.Cooldowns.RaiseNameplate(icon)end
 end
end
local function syncAuraLevels(rec,force)
 if rec.preview then return end
 -- The client already uses BACKGROUND for our plate visuals. Keep the rows
 -- at the bottom of that strata so target and hover priority cannot raise them.
 local level=on('npLowerAuraIcons')and 0 or rec.root:GetFrameLevel()+3
 if rec.auraLevel==level and not force then
  if level~=0 or (rec.iconsHost:GetFrameLevel()==0 and (not rec.buffHost or rec.buffHost:GetFrameLevel()==0))then return end
 end
 rec.auraLevel=level
 setAuraRowLevel(rec.iconsHost,rec.icons,level)
 setAuraRowLevel(rec.buffHost,rec.buffIcons,level)
 if rec.comboBadge then rec.comboBadge:SetFrameLevel(level+1)end
end
local paintHealthFill,restoreHealthFill,refreshUnitFrameBounds,syncPlateVisibility,syncPreviewThreat,stackPlates
local plateSerial=0
function N.AddPlate(plate,trusted)
 if N.plates[plate]then return N.plates[plate]end
 if not trusted and not N.IsPlate(plate)then return end
 local health,name=discoverParts(plate)
 if not health then return end
 plateSerial=plateSerial+1
 local rec={plate=plate,health=health,name=name,stackSerial=plateSerial}
 N.plates[plate]=rec;makeDisplay(rec)
 if enabled()and plate:IsShown()then applyPlateScale(plate);paintHealthFill(rec)
 elseif not plate:IsShown()then rec.health=nil;rec.name=nil end
 if plate.HookScript then
  plate:HookScript('OnHide',function()
   pendingPlates[rec]=nil;resetIdentity(rec);restoreHealthFill(rec)
  end)
  plate:HookScript('OnShow',function()
   resetIdentity(rec)
   -- The client can fire OnShow while its pooled regions are being rebound.
   rec.health=nil;rec.name=nil;rec.rebind=true
   pendingPlates[rec]=true
  end)
 end
 return rec
end
local function healthMatches(rec,fraction)
 if not rec.health or not fraction then return false end
 local lo,hi=rec.health:GetMinMaxValues();local hp=rec.health:GetValue()
 if type(lo)~='number'or type(hi)~='number'or type(hp)~='number'or hi<=lo then return false end
 return math.abs((hp-lo)/(hi-lo)-fraction)<=.015
end
local function enemy(unit)
 return UnitExists(unit)and UnitGUID(unit)and(not UnitCanAttack or UnitCanAttack('player',unit))and(not UnitIsDeadOrGhost or not UnitIsDeadOrGhost(unit))
end
-- Wrath clients may return three role flags instead of a role token.
local function tankRole(unit)
 if GetPartyAssignment and GetPartyAssignment('MAINTANK',unit)then return true end
 if UnitGroupRolesAssigned then
  local tank,heal,damage,role=UnitGroupRolesAssigned(unit)
  if tank==true or tank==1 or tank=='TANK'or role=='TANK'then return true end
  if heal==true or heal==1 or damage==true or damage==1 or tank=='HEALER'or tank=='DAMAGER'
   or role=='HEALER'or role=='DAMAGER'then return false end
 end
end
function N.TankMode(mode)
 if mode==1 then return false end
 if (GetNumPartyMembers and GetNumPartyMembers()or 0)==0
  and (GetNumRaidMembers and GetNumRaidMembers()or 0)<=1 then return false end
 if mode==3 then return true end
 local assigned=tankRole('player')
 if assigned~=nil then return assigned end
 local group=E.Settings('groupFrames')
 if group and group.enabled and group.role==4 then return true end
 local class=select(2,UnitClass('player'))
 if class=='DRUID'then return UnitPowerType('player')==1 end
 if class=='WARRIOR'then return GetShapeshiftForm()==2 end
 local spell=class=='PALADIN'and 25780 or class=='DEATHKNIGHT'and 48263
 local buff=spell and GetSpellInfo(spell)
 return buff and UnitBuff('player',buff)~=nil or false
end
local tankColors={secure={.12,.76,.39},risk={1,.62,.08},lost={.96,.15,.13},other={.2,.55,1}}
function N.TankThreat(unit,guid)
 if not unit or not guid or UnitGUID(unit)~=guid or not enemy(unit)or UnitIsPlayer(unit)
  or not UnitAffectingCombat(unit)or not UnitThreatSituation then return end
 local status=UnitThreatSituation('player',unit)
 if status==3 then return tankColors.secure end
 if status==2 then return tankColors.risk end
 local victim=unit..'target'
 if UnitExists(victim)and not UnitIsUnit(victim,'player')and UnitIsPlayer(victim)
  and (UnitInParty(victim)or UnitInRaid(victim))and (UnitThreatSituation(victim,unit)or 0)>=2 then
  return tankRole(victim)and tankColors.other or tankColors.lost
 end
 if status==0 or status==1 then return tankColors.lost end
end
local function updateComboPoints()
 N.comboGUID,N.comboPoints=nil,nil
 if not N.comboTracking or not enemy('target') or UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')then return end
 local class=select(2,UnitClass('player'))
 if class=='DRUID'and UnitPowerType and UnitPowerType('player')~=3 then return end
 local points=tonumber(GetComboPoints('player','target'))
 if points and points>0 then N.comboGUID,N.comboPoints=UnitGUID('target'),math.min(5,math.floor(points))end
end
local function rememberRow(row,source,now,timedOnly)
 row.n=0
 for i=1,source.n do
  local live=source.spells[i]
  if live.expires>now or (not timedOnly and live.expires==0)then
   row.n=row.n+1
   local saved=row.spells[row.n]or{};row.spells[row.n]=saved
   saved.spellId=live.spellId;saved.name=live.name;saved.casterGUID=live.caster and UnitGUID(live.caster);saved.texture=live.texture
   saved.expires=live.expires;saved.duration=live.duration;saved.index=nil;saved.helpful=live.helpful
  end
 end
end
local function rememberAuras(rec,key,data,now,timedOnly)
 local snapshot=rec[key]
 if not snapshot then snapshot={debuffs={spells={}},buffs={spells={}}};rec[key]=snapshot end
 if snapshot.source==data and snapshot.revision==data.revision and snapshot.guid==data.guid then return snapshot end
 snapshot.guid=data.guid;snapshot.source=data;snapshot.revision=data.revision
 snapshot.name=rec.name and cleanName(rec.name:GetText())
 rememberRow(snapshot.debuffs,data.debuffs,now,timedOnly)
 rememberRow(snapshot.buffs,data.buffs,now,timedOnly)
 return snapshot
end
local function removeObserved(row,i)
 local removed=row.spells[i]
 for j=i,row.n-1 do row.spells[j]=row.spells[j+1]end
 row.spells[row.n]=removed;row.n=row.n-1
end
local function expireObserved(row,now)
 for i=row.n,1,-1 do
  local expires=row.spells[i].expires
  if expires>0 and expires<=now then removeObserved(row,i)end
 end
end
local alternateUnits={'focus','pettarget'}
local function retainedAuras(rec,key,now)
 local snapshot=rec[key]
 if not snapshot then return end
 local low=rec.health:GetMinMaxValues()
 if not snapshot.name or not rec.name or snapshot.name~=cleanName(rec.name:GetText()) or rec.health:GetValue()<=low then
  rec[key]=nil;return
 end
 if key=='observedAuras'then for _,unit in ipairs(alternateUnits)do
  if UnitGUID(unit)==snapshot.guid and enemy(unit)then
   return rememberAuras(rec,key,scanAuras(unit,snapshot.guid),now,true)
  end
 end end
 expireObserved(snapshot.debuffs,now);expireObserved(snapshot.buffs,now)
 return snapshot
end
local function noteAuraRemoval(_,event,source,_,_,dest,_,_,id,name,_,auraType)
 local died=event=='UNIT_DIED'or event=='UNIT_DESTROYED'
 if not dest or (not died and event~='SPELL_AURA_REMOVED')then return end
 local rowKey=auraType=='DEBUFF'and'debuffs'or auraType=='BUFF'and'buffs'
 if not died and not rowKey then return end
 local changed
 local function update(rec,key)
  local snapshot=rec[key]
  if not snapshot or snapshot.guid~=dest then return end
  if died then rec[key]=nil;changed=true;return end
  local row=snapshot[rowKey]
  for i=row.n,1,-1 do
   local aura=row.spells[i]
   local same=aura.spellId and aura.spellId==id or not aura.spellId and aura.name==name
   if same and(not aura.casterGUID or not source or aura.casterGUID==source)then removeObserved(row,i);changed=true end
  end
 end
 for _,rec in pairs(N.plates)do
  update(rec,'observedAuras');update(rec,'cameraAuras')
 end
 return changed
end
local assigned,candidates,bodyCandidates,known={},{},{},{}
local shownPlates={}
local matchUnits={'target','mouseover'}
local function clear(t)for k in pairs(t)do t[k]=nil end end
function N.Resolve()
 clear(assigned);local ambiguous=0;local modern=0
 N.targetGUID=enemy('target')and UnitGUID('target')or nil
 N.mouseoverGUID=enemy('mouseover')and UnitGUID('mouseover')or nil
 local function bind(rec,unit)
  if not enemy(unit)then return end
  local guid=UnitGUID(unit);local old=assigned[rec]
  if old==false then return end
  if old and old.guid~=guid then assigned[rec]=false;ambiguous=ambiguous+1
  elseif not old then
   local binding=rec.binding or{};rec.binding=binding;binding.unit=unit;binding.guid=guid;assigned[rec]=binding
  end
 end
 local function bindNative(plate,unit)
  if not plate or not plate:IsShown()or type(unit)~='string'or not enemy(unit)then return end
  local rec=N.AddPlate(plate,true)
  if rec then
   if assigned[rec]==nil then modern=modern+1 end
   bind(rec,unit)
  end
 end
 -- Newer clients can enumerate the live frame tokens directly, including
 -- token numbers beyond the compatibility lookup's 1–40 range.
 local enumerated
 if C_NamePlate and C_NamePlate.GetNamePlates then
  local ok,plates=pcall(C_NamePlate.GetNamePlates)
  if ok and type(plates)=='table'then
   enumerated=true
   for _,plate in ipairs(plates)do
    local unit=plate.namePlateUnitToken
    if plate:IsShown()and type(unit)~='string'then enumerated=false end
    bindNative(plate,unit)
   end
  end
 end
 if not enumerated and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
  local visible
  for plate in pairs(N.plates)do if plate:IsShown()then visible=true;break end end
  if visible then
   for i=1,40 do
    local unit='nameplate'..i
    local ok,plate=pcall(C_NamePlate.GetNamePlateForUnit,unit)
    if ok then bindNative(plate,unit)end
   end
  end
 end
 -- Resolve, stack and paint the same snapshot. The native pool may have many
 -- more allocated plates than are on screen after a large pull.
 local count=0
 for _,rec in pairs(N.plates)do
  if rec.plate:IsShown()then
   count=count+1;shownPlates[count]=rec
   if N.targetGUID or N.mouseoverGUID then rec.matchName=plateName(rec)end
  elseif rec.guid or rec.unit or rec.aura or rec.observedAuras or rec.cameraAuras then
   resetIdentity(rec)
  end
 end
 for i=#shownPlates,count+1,-1 do shownPlates[i]=nil end
 for _,unit in ipairs(matchUnits)do
  local guid
  if unit=='target'then guid=N.targetGUID else guid=N.mouseoverGUID end
  if count>0 and guid then
   local name=UnitName(unit)
   local fraction
   clear(candidates);clear(bodyCandidates);clear(known)
   for _,rec in ipairs(shownPlates)do
    if name and rec.matchName==name then
     if fraction==nil then
      local maximum=UnitHealthMax(unit)or 0
      fraction=maximum>0 and (UnitHealth(unit)or 0)/maximum or false
     end
     if healthMatches(rec,fraction)then
      bodyCandidates[#bodyCandidates+1]=rec
      local identity=assigned[rec]
      if identity and identity.guid==guid then known[#known+1]=rec end
      local qualified=unit=='target'and rec.plate:GetAlpha()>=.99 or unit=='mouseover'and hovered(rec.plate)
      if qualified then candidates[#candidates+1]=rec end
     end
    end
   end
   -- A single selected (alpha=1) target or a single hovered rectangle must
   -- match name and health. Multiple indistinguishable candidates stay blank.
   if #candidates==0 and unit=='mouseover'then
    -- A model hover supplies a real mouseover unit but no hovered plate frame.
    -- Prefer an already proven target/native GUID, otherwise require exactly
    -- one visible matching name+health. Duplicate ambiguous units stay blank.
    if #known==1 then candidates[1]=known[1]elseif #bodyCandidates==1 then candidates[1]=bodyCandidates[1]end
   end
   if #candidates==1 then bind(candidates[1],unit)
   elseif #candidates>1 then ambiguous=ambiguous+1 end
  end
 end
 N.associated=0;N.visible=count
 for _,rec in ipairs(shownPlates)do
  local assignment=assigned[rec]
  if assignment then
   if rec.observedAuras and rec.observedAuras.guid~=assignment.guid then rec.observedAuras=nil end
   if rec.cameraAuras and rec.cameraAuras.guid~=assignment.guid then rec.cameraAuras=nil end
   rec.unit=assignment.unit;rec.guid=assignment.guid;N.associated=N.associated+1
  else rec.unit=nil;rec.guid=nil;rec.aura=nil end
 end
 N.ambiguous=ambiguous;N.modernCount=modern
 return assigned
end
local function rightAuraOffset(rec,x)
 -- Keep the user offset relative to the bar, with a minimum gap past the star.
 local inset=rec.classificationRightInset
 return 4+(inset and math.max(x,inset)or x)
end
local function layout(rec,isHover,combo,debuffCount,buffCount)
 local version,width=N.configVersion or 0,rec.health:GetWidth()
 local scale=isHover and on('npHoverIconGrow')and(1+number('npHoverIconGrowth',0,100)/100)or 1
 if rec.iconsHost:GetScale()~=scale then rec.iconsHost:SetScale(scale)end
 if rec.buffHost and rec.buffHost:GetScale()~=scale then rec.buffHost:SetScale(scale)end
 if rec.layoutKey==version and rec.layoutWidth==width
    and rec.layoutDebuffs==debuffCount and rec.layoutBuffs==buffCount and rec.layoutCombo==combo then return end
 rec.layoutKey,rec.layoutWidth,rec.layoutDebuffs,rec.layoutBuffs,rec.layoutCombo=version,width,debuffCount,buffCount,combo
 local size=number('npIconSize',8,60)
 local function place(row,anchor,x,y,count)
  row:ClearAllPoints()
  if anchor==1 then row:SetPoint('BOTTOMLEFT',rec.health,'TOPLEFT',x,y+16);row:SetPoint('BOTTOMRIGHT',rec.health,'TOPRIGHT',x,y+16);row:SetHeight(size)
  elseif anchor==2 then row:SetPoint('TOPLEFT',rec.health,'BOTTOMLEFT',x,y);row:SetPoint('TOPRIGHT',rec.health,'BOTTOMRIGHT',x,y);row:SetHeight(size)
  else
   local offset=anchor==3 and x-math.max(4,rec.leftBadgeInset or 0)or rightAuraOffset(rec,x)
   row:SetSize(size*math.max(1,count),size)
   row:SetPoint(anchor==3 and'RIGHT'or'LEFT',rec.health,anchor==3 and'LEFT'or'RIGHT',offset,y)
  end
 end
 local function placeIcon(icon,row,index)
  icon:ClearAllPoints()
  icon:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',index*size,0)
  icon:SetSize(size,size)
 end
 local columns=debuffCount+combo
 place(rec.root,number('npDebuffAnchor',1,4),number('npXOffset',-200,200),number('npYOffset',-200,200),columns)
 rec.iconsHost:ClearAllPoints();rec.iconsHost:SetPoint('BOTTOMLEFT',rec.root,'BOTTOMLEFT',0,0);rec.iconsHost:SetSize(size*math.max(1,columns),size)
 if combo==1 then
  local badge=rec.comboBadge
  placeIcon(badge,rec.iconsHost,0)
  badge.label:SetFont(badge.font,math.max(6,math.floor(size*.66+.5)),badge.outline)
 end
 for i=1,debuffCount do placeIcon(rec.icons[i],rec.iconsHost,i-1+combo)end
 if rec.buffHost then
  place(rec.buffHost,number('npBuffAnchor',1,4),number('npBuffXOffset',-200,200),number('npBuffYOffset',-200,200),buffCount)
  for i=1,buffCount do placeIcon(rec.buffIcons[i],rec.buffHost,i-1)end
 end
end
local function cooldown(icon,aura,now)
 local cd=icon.cooldown
 local expires,duration=aura.expires,aura.duration
 local valid=duration>0 and expires>now
 local start=0
 if valid then
  -- The same aura can report slightly different timestamps via target and
  -- mouseover. Keep the running timer when the difference is rounding noise.
  if icon.lastExpiration and icon.lastExpiration>now
   and math.abs(icon.lastExpiration-expires)<.1 and math.abs(icon.lastDuration-duration)<.1 then
   expires,duration=icon.lastExpiration,icon.lastDuration
  end
  start=expires-duration
  if icon.lastExpiration~=expires or icon.lastDuration~=duration then
   if cd.SetCooldown then cd:SetCooldown(start,duration)
   elseif CooldownFrame_SetTimer then CooldownFrame_SetTimer(cd,start,duration,1)end
   if not cd:IsShown()then cd:Show()end
   icon.lastExpiration,icon.lastDuration=expires,duration
  end
 else duration=0;icon.lastExpiration,icon.lastDuration=nil,nil end
 local D=E.Cooldowns
 local cfg=D and D.cfg
 local policy=D and D.Policy and D.Policy('nameplates')
 local swipe
 if policy then swipe=policy.alpha
 elseif cfg then swipe=cfg.npSwipe and math.max(0,math.min(100,tonumber(cfg.swipeOpacity)or 100))/100 or 0
 else swipe=on('npSwipe')and 1 or 0 end
 local important=not aura.helpful or buffMap[aura.spellId]or buffMap[aura.name]
 local shade=important and .36 or 1
 local combatText=important and InCombatLockdown()
 local localText,legacyText
 if policy then localText=combatText and policy.combatText
 elseif cfg then legacyText=cfg.text~=false and cfg.nameplates==true
 else legacyText=combatText or not on('priestHideNameplateNumbers')end
 local alpha=valid and shade*swipe or 0
 if cd.SetDrawSwipe then
  local draw=alpha>0 and not icon.sweep
  if icon.drawSwipe~=draw then cd:SetDrawSwipe(draw);icon.drawSwipe=draw end
 end
 if icon.sweep then
  local sweep=icon.sweep
  if alpha>0 then
   local phase=math.min(63,math.floor(math.max(0,now-start)*64/duration))
   if icon.sweepPhase~=phase then
    local x,y=(phase%8)*32,math.floor(phase/8)*32
    sweep:SetTexCoord((x+.5)/256,(x+31.5)/256,(y+.5)/256,(y+31.5)/256)
    icon.sweepPhase=phase
   end
   if sweep:GetAlpha()~=alpha then sweep:SetAlpha(alpha)end
  end
  show(sweep,alpha>0)
  alpha=0
 end
 local handled=D and D.HandleNameplate(icon,start,duration,now,shade,localText)
 if handled and not localText then return end
 if not handled and cd:GetAlpha()~=alpha then cd:SetAlpha(alpha)end
 local number
 if policy then number=policy.text or localText
 else number=legacyText end
 local label=number and valid and (policy and D.Format(expires-now)or tostring(math.ceil(expires-now)))or''
 if (icon.label:GetText()or'')~=label then icon.label:SetText(label)end
 if label~='' and D and D.SetCountdownColor then D.SetCountdownColor(icon.label,expires-now)end
end
local function drawAuraIcon(rec,icon,aura,now,sampleLabel)
 if not aura then show(icon,false);icon.auraIndex=nil;icon.auraUnit=nil;return end
 if icon.icon:GetTexture()~=aura.texture then icon.icon:SetTexture(aura.texture)end
 icon.auraIndex=aura.index;icon.auraUnit=rec.unit
 if rec.embedded or rec.staticPreview then
  show(icon.cooldown,false)
  if icon.sweep then show(icon.sweep,false)end
  local label=rec.demoNumbers and sampleLabel or''
  if (icon.label:GetText()or'')~=label then icon.label:SetText(label)end
 else cooldown(icon,aura,now)end
 show(icon,true)
end
local function selectedPlate(rec,hover)
 return rec.guid and(rec.guid==N.targetGUID or rec.guid==N.mouseoverGUID or hover)
end
local function render(rec,camera)
 if not rec.plate:IsShown()then resetIdentity(rec);return end
 local hover=rec.embedded and rec.demoHover or not rec.embedded and N.IsHovered(rec)
 local auras=on('npDots')
 local all=auras and on('npAllPlateDebuffs')
 local debuffs=auras and on('npDebuffs')
 local buffs=auras and on('npBuffs')
 local selected=selectedPlate(rec,hover)
 local now=GetTime()
 local data=rec.preview and rec.aura or(auras and rec.unit and rec.guid and(buffs or debuffs and (all or selected))and scanAuras(rec.unit,rec.guid))
 if auras and not rec.preview then
  if all then
   if data then
    if rec.unit=='target'or rec.unit=='mouseover'then rememberAuras(rec,'observedAuras',data,now,true)end
   elseif not rec.guid then data=retainedAuras(rec,'observedAuras',now)end
  elseif camera and not rec.guid then
   data=retainedAuras(rec,'cameraAuras',now)
   hover=not not data
  elseif data and hover then rememberAuras(rec,'cameraAuras',data,now,false)
  elseif not camera then rec.cameraAuras=nil end
 end
 local harmful=data and(rec.preview or selected or all or camera and hover)and(data.debuffs or data)
 local helpful=data and data.buffs
 local limit=number('npMaxIcons',1,20)
 local arranging=rec.preview and E.Setup and E.Setup.layoutEditing
 local points=debuffs and on('npComboPoints')and (rec.preview and 5 or rec.guid and rec.guid==N.comboGUID and N.comboPoints)
 local combo=points and 1 or 0
 local newBadge=points and not rec.comboBadge
 if newBadge then comboBadge(rec)end
 if rec.comboBadge then show(rec.comboBadge,points)end
 local n=(arranging or debuffs)and harmful and math.min(limit-combo,harmful.n)or 0
 local nb=(arranging or buffs)and helpful and math.min(limit,helpful.n)or 0
 show(rec.root,n+nb+combo>0)
 if n+nb+combo==0 then return end
 local grew=newBadge or n>#rec.icons or nb>(rec.buffIcons and #rec.buffIcons or 0)
 for i=#rec.icons+1,n do rec.icons[i]=createIcon(rec.iconsHost)end
 if nb>0 and not rec.buffHost then rec.buffHost=CreateFrame('Frame',nil,rec.root);rec.buffHost:EnableMouse(false);rec.buffIcons={}end
 if rec.buffIcons then for i=#rec.buffIcons+1,nb do rec.buffIcons[i]=createIcon(rec.buffHost)end end
 syncAuraLevels(rec,grew)
 layout(rec,hover,combo,n,nb)
 if points and rec.comboBadge.count~=points then
  local badge=rec.comboBadge
  badge.label:SetText(tostring(points));badge.count=points
  if points==5 then
   badge.edge:SetVertexColor(1,.77,.39,1)
   badge.icon:SetVertexColor(.22,.14,.065,1)
   badge.label:SetTextColor(1,.95,.76,1)
  else
   badge.edge:SetVertexColor(.8,.8,.8,1)
   badge.icon:SetVertexColor(.13,.12,.10,1)
   badge.label:SetTextColor(1,.85,.53,1)
  end
 end
 for i,icon in ipairs(rec.icons)do
  drawAuraIcon(rec,icon,debuffs and i<=n and harmful.spells[i],now,'8')
 end
 if rec.buffIcons then for i,icon in ipairs(rec.buffIcons)do
  drawAuraIcon(rec,icon,buffs and i<=nb and helpful.spells[i],now,'12')
 end end
end
local classificationGap=.5
local function placeLeftBadge(rec,badge,offset)
 if badge and badge.epochDesiredShown then
  if badge.epochLeftAnchor~=rec.health or badge.epochLeftOffset~=offset then
   badge:ClearAllPoints();badge:SetPoint('RIGHT',rec.health,'LEFT',offset,0)
   badge.epochLeftAnchor,badge.epochLeftOffset=rec.health,offset
  end
  return offset-badge:GetWidth()-2
 end
 return offset
end
local function layoutLeftBadges(rec)
 local hp,body=rec.healthBounds,rec.bodyBounds
 local edge=-classificationGap
 if hp and body then edge=edge+body.x-body.width/2-(hp.x-hp.width/2)end
 local offset=placeLeftBadge(rec,rec.silverBadge,edge)
 offset=placeLeftBadge(rec,rec.raidBadge,offset)
 if rec.questBadge and rec.questBadge.epochDesiredShown then
  offset=placeLeftBadge(rec,rec.questBadge,math.min(offset,-6))
 end
 local inset=offset<edge and -offset or nil
 if rec.leftBadgeInset~=inset then rec.leftBadgeInset=inset;rec.layoutKey=nil end
end
local function paintQuestBadge(rec,symbol,size)
 local loader=E.QuestingLoader
 local texture=symbol and loader and loader.art[symbol]
 local badge=rec.questBadge
 if not texture then if badge then show(badge,false)end;return end
 if not badge then
  if not rec.art and InCombatLockdown()then return end
  badge=(rec.art or rec.plate):CreateTexture(nil,'OVERLAY')
  rec.questBadge=badge
 end
 if badge.questArt~=texture then badge:SetTexture(texture);badge.questArt=texture end
 if badge.questSize~=size then badge:SetWidth(size);badge:SetHeight(size);badge.questSize=size end
 show(badge,true)
end
local function questSymbol(rec,badges,names,fallback)
 if not badges then return end
 if rec.guid then
  local id=E.QuestModel and E.QuestModel.NPCId(rec.guid)
  return id and badges[id]
 end
 if not rec.name then return end
 local name=plateName(rec)
 local entry=names and names[name]
 if entry==nil and fallback then entry=fallback[name]end
 return entry and entry.symbol
end
local scanElapsed=0
local worldChildCount
local function countWorldChildren()
 return WorldFrame and WorldFrame.GetNumChildren and WorldFrame:GetNumChildren()
end
local function refreshPreview(now,force)
 local rec=N.preview
 if not rec then return end
 if now>=N.previewUntil then N.Preview(false);return end
 if rec.staticPreview and not force then return end
 show(rec.title,not (E.Setup and E.Setup.layoutEditing))
 local scale=number('npScalePercent',20,150)/100
 if not rec.plate.stormLayoutDragging and rec.plate:GetScale()~=scale then rec.plate:SetScale(scale)end
 if rec.staticPreview then
  local D=E.Cooldowns
  local policy=D and D.Policy and D.Policy('nameplates')
  local cfg=D and D.cfg
  if policy then rec.demoNumbers=policy.text
  elseif cfg then rec.demoNumbers=cfg.text~=false and cfg.nameplates==true
  else rec.demoNumbers=not on('priestHideNameplateNumbers')end
 end
 render(rec);syncPreviewThreat(rec,true)
end
function N.Discover(childCount)
 if WorldFrame and WorldFrame.GetChildren then
  scanElapsed=0
  worldChildCount=childCount or countWorldChildren()
  for _,plate in ipairs({WorldFrame:GetChildren()})do
   if not N.plates[plate]then N.AddPlate(plate,false)end
  end
 end
end
local function rebindShownPlates()
 for rec in pairs(pendingPlates)do
  if rec.plate:IsShown()then
   rec.health,rec.name=discoverParts(rec.plate)
   if rec.health then
    pendingPlates[rec]=nil;rec.rebind=nil
    applyPlateScale(rec.plate)
   end
  else pendingPlates[rec]=nil end
 end
end
function N.Tick(elapsed,worldChecked)
 if not enabled()and not N.preview then return end
 if enabled()then
  scanElapsed=scanElapsed+elapsed
  local childCount=not worldChecked and countWorldChildren()
  -- The per-frame count check finds newly allocated plates immediately. Retry
  -- less often on a stable tree to catch late art and same-count replacements.
  if (childCount and childCount~=worldChildCount)or scanElapsed>=(worldChildCount and 1 or .5)then
   N.Discover(childCount)
  end
  rebindShownPlates()
  N.Resolve()
  if N.visible==0 then
   if N.preview and not N.preview.staticPreview then refreshPreview(GetTime())end
   return
  end
  refreshUnitFrameBounds()
  local quest=E.Questing
  local badges,names,size,fallback
  if quest and quest.NameplateContext then badges,names,size,fallback=quest.NameplateContext()end
  N.tanking=UnitAffectingCombat('player')and N.TankMode(value('npTankThreat'))
  stackPlates()
  local nearby=E.Nearby
  local observe=nearby and nearby.active and nearby.CheckPlates()
  local camera=(IsMouselooking and IsMouselooking())or(IsMouseButtonDown and IsMouseButtonDown('RightButton'))
  for _,rec in ipairs(shownPlates)do
   if rec.health then
    if observe and rec.health:GetValue()>0 then
     nearby.Plate(plateName(rec),rec.guid,questSymbol(rec,badges,names,fallback))
    end
    rec.tankColor=N.tanking and N.TankThreat(rec.unit,rec.guid)or nil
    applyPlateScale(rec.plate)
    paintHealthFill(rec)
    if badges or rec.questBadge then paintQuestBadge(rec,questSymbol(rec,badges,names,fallback),size)end
    layoutLeftBadges(rec)
    render(rec,camera)
    syncPlateVisibility(rec)
   else resetIdentity(rec)end
  end
 end
 if N.preview and not N.preview.staticPreview then refreshPreview(GetTime())end
end
function N.GetStatus()
 if not enabled()then return 'Disabled.'end
 if(N.modernCount or 0)>0 then return 'Native nameplate unit identities available.'end
 if on('npAllPlateDebuffs')then return 'Legacy client: timed auras stay on verified plates after targeting or hovering.'end
 return 'Legacy client: debuffs use target and mouseover.'
end
local liveEvents={'PLAYER_TARGET_CHANGED','UPDATE_MOUSEOVER_UNIT','UNIT_AURA','SPELLS_CHANGED','COMBAT_LOG_EVENT_UNFILTERED','RAID_TARGET_UPDATE'}
local comboEvents={'UNIT_COMBO_POINTS','UPDATE_SHAPESHIFT_FORM','PLAYER_DEAD','PLAYER_ALIVE'}
function N.ApplySettings()
 if E.GetUIFontPath then FONT=E.GetUIFontPath()end
 local cfg=settings()
 for key,default in pairs(defaults)do if cfg[key]==nil then cfg[key]=default end end
 for _,key in ipairs(retiredSettings)do
  cfg[key]=nil
  local saved=EpochModsStormscionDB and EpochModsStormscionDB.defaultProfile
  if saved and saved.nameplates then saved.nameplates[key]=nil end
 end
 refreshSpells()
 local filter=table.concat({
  tostring(on('npDebuffs')),tostring(on('npBuffs')),tostring(on('npOnlyMine')),
  on('npDebuffsListedOnly')and tostring(value('npSpellIds'))or '*',
  on('npMajorBuffsOnly')and tostring(value('npBuffSpellIds'))or '*'
 },':')
 if not enabled()or not on('npDots')or not on('npAllPlateDebuffs')or N.observedFilter~=filter then
  for _,rec in pairs(N.plates)do rec.observedAuras=nil;rec.cameraAuras=nil end
 end
 N.observedFilter=filter
 N.configVersion=(N.configVersion or 0)+1
 for unit in pairs(unitAuras)do unitAuras[unit]=nil end
 local live=not not enabled()
 local class=UnitClass and select(2,UnitClass('player'))
 local comboLive=not not(live and on('npComboPoints')and on('npDots')and on('npDebuffs')and GetComboPoints
  and (class=='DRUID'or class=='ROGUE'))
 if N.comboTracking~=comboLive then
  local subscribe=comboLive and N.driver.RegisterEvent or N.driver.UnregisterEvent
  for _,event in ipairs(comboEvents)do subscribe(N.driver,event)end
  N.comboTracking=comboLive
 end
 updateComboPoints()
 if N.renderLive~=live then
  for _,event in ipairs(liveEvents)do
   if live then N.driver:RegisterEvent(event)else N.driver:UnregisterEvent(event)end
  end
  N.renderLive=live
 end
 if E.ConditionalColors and E.ConditionalColors.ApplyTargetHealthColor then E.ConditionalColors.ApplyTargetHealthColor()end
 if N.renderLive then
  N.driver:SetScript('OnUpdate',N.OnUpdate)
  N.Tick(.5)
 else
  for _,rec in pairs(N.plates)do resetIdentity(rec);restoreHealthFill(rec)end
  if not N.preview or N.preview.staticPreview then N.driver:SetScript('OnUpdate',nil)end
 end
 refreshPreview(GetTime(),true)
 if E.QuestingLoader and E.QuestingLoader.RefreshNameplates then E.QuestingLoader.RefreshNameplates()end
end
function N.ResetPositions()
 local cfg=settings();for _,key in ipairs({'npXOffset','npYOffset','npDebuffAnchor','npBuffAnchor','npBuffXOffset','npBuffYOffset'})do cfg[key]=defaults[key]end;N.ApplySettings()
end
function N.Preview(visible,colonValue)
 if type(visible)=='table'then visible=colonValue end
 if visible==nil then visible=not N.preview end
 if not visible then
  if N.preview then N.preview.root:Hide();N.preview.plate:Hide();N.preview.plate:SetAlpha(1);N.preview=nil end
  if not enabled()then N.driver:SetScript('OnUpdate',nil)end
  return
 end
 local rec=N.previewRecord
 if not rec then
  local plate=CreateFrame('Frame',nil,UIParent);plate:SetPoint('CENTER',UIParent,'CENTER',0,100);plate:SetSize(110,14)
  local hp=CreateFrame('StatusBar',nil,plate);hp:SetAllPoints(plate);hp:SetStatusBarTexture(WHITE);hp:SetStatusBarColor(.25,.25,.3,1);hp:SetMinMaxValues(0,1);hp:SetValue(.7)
  local title=plate:CreateFontString(nil,'OVERLAY');title:SetFont(FONT,11,'OUTLINE');title:SetPoint('BOTTOM',plate,'TOP',0,3);title:SetText('Storm UI nameplate preview')
  rec={plate=plate,health=hp,title=title,preview=true,aura={n=0,spells={},buffs={n=0,spells={}}}};makeDisplay(rec);N.previewRecord=rec
 end
 rec.aura.n=0
 for _,spell in ipairs(tracked)do
  rec.aura.n=rec.aura.n+1
  rec.aura.spells[rec.aura.n]={texture=spell.texture or'Interface\\Icons\\INV_Misc_QuestionMark',duration=15,expires=GetTime()+15}
 end
 local now=GetTime()
 local hold=E.Setup and E.Setup.holdPreview
 if hold and rec.aura.n==0 then
  rec.aura.n=1;rec.aura.spells[1]={texture=[[Interface\Icons\Ability_Gouge]],duration=15,expires=now+15}
 end
 rec.aura.buffs.n=hold and 1 or 0
 if hold then rec.aura.buffs.spells[1]={texture=[[Interface\Icons\Spell_Holy_PowerWordShield]],duration=15,expires=now+15}end
 N.Preview(false);rec.plate:Show();rec.layoutKey=nil;N.preview=rec
 N.previewUntil=hold and math.huge or now+10
 rec.staticPreview=not not(E.Setup and E.Setup.layoutOverview)
 if enabled()or not rec.staticPreview then N.driver:SetScript('OnUpdate',N.OnUpdate)end
 refreshPreview(now,true)
end
local total,renderDirty=0,false
function N.OnUpdate(_,elapsed)
 if N.renderLive then
  -- Native plates may be created or shown between ordinary data refreshes.
  -- Rebuild the visual before the next draw, after the native show callback
  -- has finished rebinding its regions. Enumeration stays off the hot path.
  local childCount=countWorldChildren()
  local added=childCount and childCount~=worldChildCount
  local pending=next(pendingPlates)
  if added or pending then
   refreshUnitFrameBounds()
   if added then N.Discover(childCount)end
   if pending then rebindShownPlates()end
  end
 end
 total=total+elapsed;if total<.15 and not renderDirty then return end
 local dt=total;total,renderDirty=0,false;N.Tick(dt,true)
end
local driver=CreateFrame('Frame');N.driver=driver
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit,...)
 if event=='PLAYER_REGEN_ENABLED'and N.RestorePendingCollision then N.RestorePendingCollision()end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then
  if enabled()then
   local removed=noteAuraRemoval(unit,...)
   if N.NoteCast(unit,...)or removed then renderDirty=true end
  end
  return
 end
 if event=='PLAYER_LOGIN'or event=='PLAYER_ENTERING_WORLD'then N.ApplySettings()
 elseif event=='SPELLS_CHANGED'then N.ApplySettings()
 elseif event=='UNIT_AURA'then if unit then auraDirty[unit]=true end
 elseif event=='UNIT_COMBO_POINTS'or event=='UPDATE_SHAPESHIFT_FORM'or event=='PLAYER_DEAD'or event=='PLAYER_ALIVE'then
  if N.comboTracking and (event~='UNIT_COMBO_POINTS'or unit==nil or unit=='player')then updateComboPoints();renderDirty=true end
 elseif event=='PLAYER_TARGET_CHANGED'then
  if N.comboTracking then updateComboPoints()end
  if enabled()then N.Tick(.15)end
 elseif enabled()then N.Tick(.15)end
end)

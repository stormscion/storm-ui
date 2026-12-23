-- GENERATED: edit core/view inputs, then run build-epoch-mods.py.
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

-- Owned visuals share one scale. Native roots/bars supply position/data; masked artwork is restored on disable.
local views=setmetatable({},{__mode='k'})
local skullTexture=[[Interface\TargetingFrame\UI-TargetingFrame-Skull]]
local skullPath=skullTexture:lower()
local function threatTexture(path)
 if type(path)~='string'then return false end
 local p=path:lower()
 return p==[[interface\targetingframe\ui-targetingframe-flash]]or p:find('glow',1,true)~=nil
end
local function hoverTexture(path)
 return type(path)=='string'and path:lower():gsub('/','\\'):gsub('%.blp$','')==[[interface\tooltips\nameplate-glow]]
end
local function visible(piece)
 if piece.IsVisible then return piece:IsVisible()end
 return piece:IsShown()
end
local function centerInPlate(piece,plate)
 local x,y=piece:GetCenter();local px,py=plate:GetCenter()
 if not x or not y or not px or not py then return end
 local a=piece.GetEffectiveScale and piece:GetEffectiveScale()or 1
 local b=plate.GetEffectiveScale and plate:GetEffectiveScale()or 1
 return(x*a-px*b)/b,(y*a-py*b)/b,a/b
end
-- The stock border is a 128x32 atlas with the health opening at pixels
-- [6,105] x [19,28]. Its region/frame bounds include transparent padding and
-- the level socket. Native StatusBar bounds are NOT this painted opening.
-- Convert asset UVs through the actual region UV transform, then into the
-- owned view. This stays inside the same artwork at every configured scale.
local function borderOpening(info,cast)
 local c=info.coords or{0,1,0,1}
 local ux,uy,dx,dy,rx,ry
 if #c==4 then ux,uy=c[1],c[3];dx,dy=0,c[4]-c[3];rx,ry=c[2]-c[1],0
 else ux,uy=c[1],c[2];dx,dy=c[3]-ux,c[4]-uy;rx,ry=c[5]-ux,c[6]-uy end
 local det=rx*dy-ry*dx
 -- The upright health border; rotated copies of this atlas are cast borders.
 if not det or det<=0 or rx<=0 or dy<=0 then return end
 local function point(u,v)
  local du,dv=u-ux,v-uy
  local s,t=(du*dy-dv*dx)/det,(rx*dv-ry*du)/det
  if s<0 or s>1 or t<0 or t>1 then return end
  return info.x+(s-.5)*info.width,info.y+(.5-t)*info.height
 end
 local left,top=point((cast and 23 or 6)/128,(cast and 11 or 19)/32);local right,bottom=point((cast and 122 or 105)/128,(cast and 20 or 28)/32)
 if not left or not right or right<=left or top<=bottom then return end
 local bodyLeft,bodyTop=point(2/128,17/32);local bodyRight,bodyBottom=point(126/128,30/32)
 local levelLeft,levelTop=point(108/128,17/32);local levelRight,levelBottom=point(125/128,30/32)
 return{x=(left+right)/2,y=(top+bottom)/2,width=right-left,height=top-bottom,
  body=bodyLeft and bodyRight and{x=(bodyLeft+bodyRight)/2,y=(bodyTop+bodyBottom)/2,width=bodyRight-bodyLeft,height=bodyTop-bodyBottom}or nil,
  level=levelLeft and levelRight and{x=(levelLeft+levelRight)/2,y=(levelTop+levelBottom)/2,width=levelRight-levelLeft,height=levelTop-levelBottom}or nil,
 }
end
local function collectNative(rec)
 local list,bars,seen={},{},{}
 local function add(region)
  if not seen[region]then seen[region]=true;list[#list+1]=region end
 end
 local maxLevel=rec.plate:GetFrameLevel()
 local function walk(frame)
  if frame==rec.view or frame==rec.root then return end
  -- Leave standalone quest-marker overlays (such as pfQuest's icon frame)
  -- with their original owner, including when they are pooled and hidden.
  if frame~=rec.plate and frame~=rec.plate.UnitFrame and frame.Icon
   and frame:GetFrameLevel()==1 and frame:GetFrameStrata()=='BACKGROUND'then return end
  maxLevel=math.max(maxLevel,frame:GetFrameLevel())
  if frame.GetObjectType and frame:GetObjectType()=='StatusBar'then
   local fill=frame:GetStatusBarTexture()
   bars[#bars+1]={source=frame,nativeFill=fill};if fill then add(fill)end
  end
  for _,r in ipairs({frame:GetRegions()})do add(r)end
  for _,child in ipairs({frame:GetChildren()})do walk(child)end
 end
 walk(rec.plate)
 return list,bars,maxLevel
end
local function restoreView(rec)
 local state=views[rec.plate];if not state or not state.active then return end
 state.active=false
 if state.collisionWidth then
  if InCombatLockdown()then rec.pendingCollisionRestore=true
  else rec.plate:SetWidth(state.collisionWidth);rec.plate:SetHeight(state.collisionHeight);rec.pendingCollisionRestore=nil end
 end
 for _,info in ipairs(state.regions)do
  if info.font then info.source:SetAlpha(info.alpha);if info.widthMasked then info.source:SetWidth(info.sourceWidth)end
  elseif info.raid then info.source:SetAlpha(info.alpha)
  else
   info.source:SetTexture(info.path)
   if(info.glow or info.hoverArt or info.castMasked)and info.coords then info.source:SetTexCoord(unpack(info.coords))end
   if info.castMasked then info.source:SetWidth(info.nativeWidth or info.width);info.source:SetHeight(info.nativeHeight or info.height)end
  end
 end
 rec.castMemory=nil
 if rec.castRow then rec.castRow:Hide()end
 if rec.levelSkull then rec.levelSkull:Hide()end
 if rec.view then rec.view:Hide()end
 rec.health=rec.sourceHealth or rec.health
 for source in pairs(rec.copies)do rec.copies[source]=nil end
 for source in pairs(rec.barCopies)do rec.barCopies[source]=nil end
 for _,bar in pairs(rec.barPool)do bar.frame.epochSource=nil end
 views[rec.plate]=nil
end
local syncView,drawCastRow
local function setText(region,value)if region:GetText()~=value then region:SetText(value)end end
local function setAlpha(region,value)if region:GetAlpha()~=value then region:SetAlpha(value)end end
local function copyUV(copy,source)
 local a,b,c,d,e,f,g,h=source:GetTexCoord()
 local j,k,l,m,n,o,p,q=copy:GetTexCoord()
 if a~=j or b~=k or c~=l or d~=m or e~=n or f~=o or g~=p or h~=q then
  if e~=nil then copy:SetTexCoord(a,b,c,d,e,f,g,h)else copy:SetTexCoord(a,b,c,d)end
 end
end
-- Position the entire cast atlas (icon + bar), using the painted HP +
-- level width rather than unrelated native cast-frame dimensions/offsets.
local function castLayout(rec,shield)
 local body=rec.bodyBounds;if not body then return end
 local key=shield and'castShieldLayout'or'castNormalLayout'
 local cached=rec[key]
 if cached and cached.bodyX==body.x and cached.bodyY==body.y and cached.bodyWidth==body.width and cached.bodyHeight==body.height then return cached end
 local left,right,top=shield and 0 or 2,shield and 127 or 126,shield and 4 or 6
 local width=body.width*128/(right-left);local height=body.height*32/13
 local x=body.x-(left+right-128)/256*width
 local y=body.y-body.height/2-2-(.5-top/32)*height
 cached=cached or{fill={}};rec[key]=cached
 cached.bodyX,cached.bodyY,cached.bodyWidth,cached.bodyHeight=body.x,body.y,body.width,body.height
 cached.x,cached.y,cached.width,cached.height=x,y,width,height
 local fill=cached.fill
 fill.x,fill.y,fill.width,fill.height=x+(72.5/128-.5)*width,y+(.5-15.5/32)*height,99/128*width,9/32*height
 return cached
end
local function shieldCastActive(state)
 for _,info in ipairs(state.regions)do if info.castShield and type(info.source:GetTexture())=='string'and visible(info.source)and info.source:GetAlpha()>0 then return true end end
 return false
end
local function classifyPiece(info,rec)
 local parent=info.source:GetParent()
 if info.classified and info.classifiedPath==info.path and info.classifiedParent==parent then return end
 info.classified=true;info.classifiedPath=info.path;info.classifiedParent=parent
 local path=type(info.path)=='string'and info.path:lower():gsub('/','\\'):gsub('%.blp$','')or''
 if not info.font then info.skull=info.nativeSkull or path==skullPath end
 if not info.font then
  info.raid=info.raid or info.nativeRaid or path==[[interface\targetingframe\ui-raidtargetingicons]]
   or path:match([[^interface\targetingframe\ui%-raidtargetingicon_[1-8]$]])~=nil
 end
 if path==[[interface\tooltips\nameplate-castbar]]or path==[[interface\tooltips\nameplate-castbar-shield]]then
  info.cast=true;info.castTrim=true;info.castShield=path:find('shield',1,true)~=nil
 elseif info.source:GetParent()==rec.plate and path:find([[interface\icons\]],1,true)==1 then
  info.cast=true;info.castIcon=true
 end
end
local function rememberUV(info,a,b,c,d,e,f,g,h)
 if(a or 0)==0 and(b or 0)==0 and(c or 0)==0 and(d or 0)==0 and(e or 0)==0 and(f or 0)==0 and(g or 0)==0 and(h or 0)==0 then return end
 local coords=info.coords or{};info.coords=coords
 coords[1],coords[2],coords[3],coords[4],coords[5],coords[6],coords[7],coords[8]=a,b,c,d,e,f,g,h
end
local function collapseUV(source)
 local a,b,c,d,e,f,g,h=source:GetTexCoord()
 if a~=0 or b~=0 or c~=0 or d~=0 or(e~=nil and(e~=0 or f~=0 or g~=0 or h~=0))then source:SetTexCoord(0,0,0,0)end
end
local function maskCastArt(info)
 if info.font or info.managed then return end
 local source=info.source;local w,h=source:GetWidth(),source:GetHeight()
 if w>.001 then info.nativeWidth=w end;if h>.001 then info.nativeHeight=h end
 if w~=.001 then source:SetWidth(.001)end;if h~=.001 then source:SetHeight(.001)end;info.castMasked=true
 if info.castTrim then collapseUV(source)end
end
-- EliteNameplateIcon is a padded 64x32 atlas, not a centered ring.
-- Its open level area is around (12,13); anchor that area to the gold
-- socket while retaining the native texture dimensions and shared scale.
local function elitePosition(info,socket,w,h)
 local c=info.coords or{0,1,0,1}
 local ux,uy,dx,dy,rx,ry
 if #c==4 then ux,uy=c[1],c[3];dx,dy=0,c[4]-c[3];rx,ry=c[2]-c[1],0
 else ux,uy=c[1],c[2];dx,dy=c[3]-ux,c[4]-uy;rx,ry=c[5]-ux,c[6]-uy end
 local det=rx*dy-ry*dx
 if det==0 then return end
 local du,dv=12/64-ux,13/32-uy
 local s,t=(du*dy-dv*dx)/det,(rx*dv-ry*du)/det
 return socket.x-(s-.5)*w-5,socket.y-(.5-t)*h
end
local function usableSkull(info)
 if not info.copy or not info.validGeometry or type(info.path)~='string'or info.path==''then return false end
 local source=info.source
 if source.GetVertexColor and select(4,source:GetVertexColor())==0 then return false end
 local a,b,c,d,e,f=source:GetTexCoord()
 if e~=nil then return (c-a)*(f-b)~=(d-b)*(e-a)end
 return a~=b and c~=d
end
local function refreshCastPieces(state,readLevel)
 local activeLayout=castLayout(state.rec,shieldCastActive(state))
 local nativeSkull,level,showSkull
 for _,info in ipairs(state.regions)do
  local latest=not info.font and info.source:GetTexture()
  if type(latest)=='string'then info.path=latest elseif info.castMasked and not info.managed then info.path=nil end
  classifyPiece(info,state.rec)
  if info.cast or info.level or info.skull or info.elite then
  local source=info.source;local x,y,scale=centerInPlate(source,state.rec.plate)
  local path=not info.font and source:GetTexture()
  if type(path)=='string'then info.path=path end
  local layout=(info.castTrim and castLayout(state.rec,info.castShield))or activeLayout
  local socket=state.rec.levelBounds
  if socket and (info.level or info.skull)then x,y=socket.x,socket.y end
  local castW,castH
  if layout and info.castTrim then x,y=layout.x,layout.y;castW,castH=layout.width,layout.height
  elseif layout and info.castIcon then x,y=layout.x+(12/128-.5)*layout.width,layout.fill.y;castW,castH=14/128*layout.width,14/32*layout.height
  elseif layout and info.cast and info.font then x,y=layout.fill.x,layout.fill.y;castW,castH=layout.fill.width-4,layout.fill.height end
  if x then
   local w,h=castW or source:GetWidth()*(scale or 1),castH or source:GetHeight()*(scale or 1)
   if socket and info.elite then local ex,ey=elitePosition(info,socket,w,h);if ex then x,y=ex,ey end end
   if socket and(info.level or info.skull)then
    if info.level then w,h=socket.width-2,socket.height-2 end
    if info.skull then
     if w<=0 or h<=0 then w,h=socket.height,socket.height end
     local ratio=math.min(socket.width/w,socket.height/h);w,h=w*ratio,h*ratio
    end
   end
   if not info.validGeometry or x~=info.x or y~=info.y or w~=info.width or h~=info.height then
    info.x,info.y,info.width,info.height=x,y,w,h;info.validGeometry=true
    if info.copy then
     info.copy:ClearAllPoints();info.copy:SetPoint('CENTER',state.rec.view,'CENTER',x,y);info.copy:SetSize(w,h)
    end
   end
   if not info.font and source.GetTexCoord then rememberUV(info,source:GetTexCoord())end
  end
  if readLevel and info.level then
   level=level or info
   local text=source:GetText()
   if visible(source)and (text=='??'or text=='?'or text=='-1'or text=='0')then showSkull=true end
  elseif readLevel and info.skull and visible(source)and source:GetAlpha()>0 then
   showSkull=true
   if not nativeSkull and usableSkull(info)then nativeSkull=info end
  end
  if info.cast and state.rec.bodyBounds then maskCastArt(info)end
 end end
 local unit=state.rec.unit
 if readLevel and not showSkull and unit and UnitLevel then
  local value=UnitLevel(unit)
  showSkull=type(value)=='number'and value<=0
 end
 return nativeSkull,level,showSkull
end
local function syncFallbackSkull(rec,level,wanted)
 local bounds=rec.levelBounds or level and level.validGeometry and level
 if not wanted or not bounds then
  if rec.levelSkull then show(rec.levelSkull,false)end
  return
 end
 local skull=rec.levelSkull
 if not skull then
  skull=rec.art:CreateTexture(nil,'OVERLAY');skull:SetTexture(skullTexture)
  rec.levelSkull=skull
 end
 local size=math.min(bounds.width,bounds.height)
 if not rec.levelBounds then size=math.max(8,math.min(13,size))end
 if skull.epochX~=bounds.x or skull.epochY~=bounds.y or skull.epochSize~=size then
  skull:ClearAllPoints();skull:SetPoint('CENTER',rec.view,'CENTER',bounds.x,bounds.y);skull:SetSize(size,size)
  skull.epochX,skull.epochY,skull.epochSize=bounds.x,bounds.y,size
 end
 show(skull,true)
end
local function refreshCastBar(state,b,partsReady)
 if not partsReady then refreshCastPieces(state)end
 local x,y,scale=centerInPlate(b.source,state.rec.plate)
 local layout=castLayout(state.rec,shieldCastActive(state))
 if not x and not layout then return end
 local width,height=b.source:GetWidth()*(scale or 1),b.source:GetHeight()*(scale or 1)
 if layout then local fit=layout.fill;x,y,width,height=fit.x,fit.y,fit.width,fit.height end
 if b.x~=x or b.y~=y or b.width~=width or b.height~=height then
  b.x,b.y,b.width,b.height=x,y,width,height;b.last=nil
  b.frame:ClearAllPoints();b.frame:SetPoint('CENTER',state.rec.view,'CENTER',x,y);b.frame:SetSize(width,height)
 end
end
-- Pixel-measured inner contour of the native 128x32 HP border. Each strip
-- stops at the gold outline; the middle reaches into the two rounded caps.
local healthRows={{6,105,19,20},{5,106,20,21},{4,107,21,26},{5,106,26,27},{6,105,27,28}}
local function layoutHealthRows(b,owned)
 if not owned.rows then
  owned.rows={}
  for i,shape in ipairs(healthRows)do
   local fill=i==3 and owned.fill or owned.body:CreateTexture(nil,'BORDER')
   local bg=i==3 and owned.bg or owned.body:CreateTexture(nil,'BACKGROUND')
   if i~=3 then bg:SetTexture(.075,.045,.04,1)end
   owned.rows[i]={fill=fill,bg=bg}
  end
 end
 b.rows=owned.rows
 local sx,sy=b.width/99,b.height/9
 for i,row in ipairs(b.rows)do
  local shape=healthRows[i]
  row.fill:ClearAllPoints();row.fill:SetPoint('TOPLEFT',b.frame,'TOPLEFT',(shape[1]-6)*sx,-(shape[3]-19)*sy)
  row.bg:ClearAllPoints();row.bg:SetPoint('TOPLEFT',b.frame,'TOPLEFT',(shape[1]-6)*sx,-(shape[3]-19)*sy)
  row.bg:SetSize((shape[2]-shape[1])*sx,(shape[4]-shape[3])*sy)
 end
end
local function styleFill(fill,path,r,g,b,a,height)
 if fill:GetTexture()~=path then fill:SetTexture(path)end
 local red,green,blue,alpha=fill:GetVertexColor()
 if math.abs(red-r)>.00001 or math.abs(green-g)>.00001 or math.abs(blue-b)>.00001 or math.abs((alpha or 1)-a)>.00001 then fill:SetVertexColor(r,g,b,a)end
 if math.abs(fill:GetHeight()-height)>.00001 then fill:SetHeight(height)end
end
local function paintHealthRows(b,f,path,r,g,blue,a,sourceShown,opacity)
 local cut=4+103*f;local sx,sy=b.width/99,b.height/9
 for i,row in ipairs(b.rows)do
  local shape=healthRows[i];local right=math.min(shape[2],cut)
  local width=math.max(0,right-shape[1])*sx
  local t=row.fill
  styleFill(t,path,r,g,blue,a,(shape[4]-shape[3])*sy)
  t:SetWidth(math.max(.001,width))
  if width>0 then t:SetTexCoord((shape[1]-4)/103,(right-4)/103,(shape[3]-19)/9,(shape[4]-19)/9)end
  setAlpha(row.bg,opacity);setAlpha(t,opacity)
  show(row.bg,sourceShown);show(t,sourceShown and f>0 and width>0 and b.height>0)
 end
end
local classificationTexture=[[Interface\Glues\CharacterSelect\Glues-AddOn-Icons]]
local classificationSize=10
local function paintClassificationStar(rec,field,wanted,silver,x,y)
 local badge=rec[field]
 if not wanted then
  if badge then show(badge,false)end
  return
 end
 if not badge then
  badge=rec.art:CreateTexture(nil,'OVERLAY')
  badge:SetTexture(classificationTexture)
  badge:SetTexCoord(.75,1,0,1)
  badge:SetSize(classificationSize,classificationSize)
  rec[field]=badge
 end
 if x and (badge.epochLeftAnchor or badge.epochX~=x or badge.epochY~=y)then
  badge:ClearAllPoints();badge:SetPoint('CENTER',rec.view,'CENTER',x,y)
  badge.epochX,badge.epochY=x,y
  badge.epochLeftAnchor=nil
 end
 if badge.epochSilver~=silver then
  badge:SetDesaturated(silver)
  if silver then badge:SetVertexColor(1,1,1,1)
  else badge:SetVertexColor(1,.92,.65,1)end
  badge.epochSilver=silver
 end
 show(badge,true)
end
local function paintClassification(rec,kind,edge,y,healthRight)
 local right,center
 local rareElite=kind=='rareelite'
 local silver=kind=='rare'
 if kind and not silver then
  center=edge+classificationGap+classificationSize/2
  right=edge+classificationGap+classificationSize
 end
 local inset=right and right-healthRight or nil
 if rec.classificationRightInset~=inset then rec.classificationRightInset=inset;rec.layoutKey=nil end
 paintClassificationStar(rec,'classificationBadge',kind,silver,center,y)
 paintClassificationStar(rec,'classificationRareBadge',rareElite,true)
 rec.silverBadge=silver and rec.classificationBadge or rareElite and rec.classificationRareBadge or nil
end
local function syncClassification(rec,compact,nativeElite,showSkull,level)
 local hp=rec.healthBounds
 local bounds=rec.levelBounds or level and level.validGeometry and level or rec.bodyBounds or hp
 if compact and not showSkull and bounds then
  local kind=rec.unit and UnitClassification and UnitClassification(rec.unit)
  if kind=='elite'or kind=='rareelite'or kind=='rare'or nativeElite and not kind then
   paintClassification(rec,kind or'elite',bounds.x+bounds.width/2,bounds.y,hp and hp.x+hp.width/2 or bounds.x+bounds.width/2)
   return
  end
 end
 paintClassification(rec,nil)
end
local function syncBar(state,b)
 local source=b.source
 if b.nativeFill and b.nativeFill:GetTexture()~=nil then b.nativeFill:SetTexture(nil)end
 if b.cast and not b.castActive then show(b.frame,false);return end
 local low,high=source:GetMinMaxValues();local value=source:GetValue()
 local f=high>low and math.max(0,math.min(1,(value-low)/(high-low)))or 0
 local r,g,blue,a=1,0,0,1
 if source.GetStatusBarColor then r,g,blue,a=source:GetStatusBarColor()end
 local colors=E.ConditionalColors
 local guid=state.rec and state.rec.guid
 local execute=b.roundedHealth and guid and colors and colors.TargetHealthColor and colors.TargetHealthColor(guid)
 local threat=b.roundedHealth and state.tankColor
 if execute then r,g,blue=execute.r,execute.g,execute.b
 elseif threat then r,g,blue=threat[1],threat[2],threat[3]end
 -- Do not copy the old alpha-zero suppression into the new owned fill.
 local opacity=source:GetAlpha();if b.frame:GetAlpha()~=opacity then b.frame:SetAlpha(opacity)end
 local sourceShown=visible(source)
 show(b.frame,sourceShown)
 local width,height=math.max(0,b.width-2),math.max(0,b.height-2)
 local old=b.last
 if not old or old.value~=value or old.low~=low or old.high~=high or old.r~=r or old.g~=g or old.b~=blue or old.a~=a
  or b.body and (old.shown~=sourceShown or old.opacity~=opacity)then
  local path=b.path or [[Interface\TargetingFrame\UI-StatusBar]]
  if b.roundedHealth then
   paintHealthRows(b,f,path,r,g,blue,a or 1,sourceShown,opacity)
  else
   if b.body then
    setAlpha(b.bg,opacity);setAlpha(b.fill,opacity);show(b.bg,sourceShown)
   end
   styleFill(b.fill,path,r,g,blue,a or 1,math.max(.001,height))
   b.fill:SetWidth(math.max(.001,width*f))
   b.fill:SetTexCoord(0,f,0,1)
   show(b.fill,(not b.body or sourceShown)and f>0 and width>0 and height>0)
  end
  old=old or{};b.last=old;old.value,old.low,old.high,old.r,old.g,old.b,old.a=value,low,high,r,g,blue,a
  old.shown,old.opacity=sourceShown,opacity
 end
end
local THREAT_GLOW=[[Interface\AddOns\EpochModsStormscion\Media\CPA\CastGlow.tga]]
local THREAT_OPACITY=.72
local function tintThreat(glow,color)
 if glow.tint==color then return end
 glow.tint=color
 local r,g,b=1,.06,.04
 if color then r,g,b=unpack(color)end
 for i=1,2 do glow.halves[i]:SetGradientAlpha('HORIZONTAL',r,g,b,i-1,r,g,b,2-i)end
end
local function createThreatGlow(parent)
 local glow=CreateFrame('Frame',nil,parent);glow:EnableMouse(false)
 glow.halves={};glow.tint=false
 glow:SetFrameLevel(parent:GetFrameLevel()+1);glow.epochThreatGlow=true
 for i=1,2 do
  local left=i==1
  local half=glow:CreateTexture(nil,'ARTWORK');half.epochThreatGlow=true
  half:SetPoint('TOPLEFT',glow,left and'TOPLEFT'or'TOP');half:SetPoint('BOTTOMRIGHT',glow,left and'BOTTOM'or'BOTTOMRIGHT')
  half:SetTexture(THREAT_GLOW);half:SetTexCoord(.10,.90,1,.50);half:SetBlendMode('BLEND')
  glow.halves[i]=half
 end
 tintThreat(glow,nil)
 return glow
end
local function positionThreatGlow(glow,anchor,x,top,width,height)
 glow:ClearAllPoints();glow:SetPoint('BOTTOM',anchor,'CENTER',x,top)
 glow:SetSize(width,height*1.33)
end
syncPreviewThreat=function(rec,wanted)
 wanted=wanted and on('npAggroGlow')
 if wanted and not rec.threatGlow then
  local glow=createThreatGlow(rec.plate);rec.threatGlow=glow
  local width,height=rec.plate:GetWidth(),rec.plate:GetHeight()
  positionThreatGlow(glow,rec.plate,rec.embedded and-8.5 or 0,rec.embedded and-1 or height/2,
   rec.embedded and rec.health:GetWidth()or width,rec.embedded and 13 or height)
  glow:SetAlpha(THREAT_OPACITY)
 end
 if rec.threatGlow then tintThreat(rec.threatGlow,rec.tankColor);show(rec.threatGlow,wanted)end
end
local function syncThreat(rec,source,info,state)
 local bounds=rec.bodyBounds or rec.healthBounds
 local health=rec.healthBounds or bounds
 local glow=rec.threatGlow
 local sourceAlpha=bounds and visible(source)and source:GetAlpha()
 local shown=sourceAlpha and sourceAlpha>0 and type(info.path)=='string'
 local a=1
 if shown then
  local r,g,b,alpha=source:GetVertexColor()
  a=alpha or 1;shown=a>0
  -- Unmatched legacy plates only supply the native red/orange/yellow glow.
  -- A missing glow alone says nothing about whether the mob is engaged.
  if shown and N.tanking and not rec.unit and r>.8 and b<.35 then
   state.tankColor=g<.25 and tankColors.secure or g<.8 and tankColors.risk or tankColors.lost
  end
 end
 if state.tankColor and bounds then shown=true;sourceAlpha=1;a=1 end
 shown=shown and on('npAggroGlow')
 if not shown then if glow then show(glow,false)end;return end
 if not glow then glow=createThreatGlow(rec.view);rec.threatGlow=glow end
 if glow.bounds~=bounds or glow.healthBounds~=health then
  positionThreatGlow(glow,rec.view,health.x,bounds.y+bounds.height/2,health.width,bounds.height)
  glow.bounds,glow.healthBounds=bounds,health
 end
 tintThreat(glow,state.tankColor)
 setAlpha(glow,sourceAlpha*a*THREAT_OPACITY)
 show(glow,true)
end
local function prepareView(rec)
 rec.sourceHealth=rec.health.epochSource or rec.health
 rec.levelBounds=nil;rec.bodyBounds=nil;rec.healthBounds=nil
 local nativeRegions,bars,level=collectNative(rec)
 -- Wrath's first root region is threatglow, but its filename is
 -- UI-TargetingFrame-Flash, not a "glow" asset. Identify its native slot even
 -- when C++ has not assigned artwork yet; gaining threat can assign it later.
 local nativeRoot={rec.plate:GetRegions()}
 local uf=rec.plate.UnitFrame
 local unitRaidIcon=uf and (uf.raidTargetIcon or uf.RaidTargetIcon or uf.RaidTargetFrame and uf.RaidTargetFrame.Icon)
 local nativeThreat
 if isFont(nativeRoot[7])and nativeRoot[2]and nativeRoot[2].GetTexture and nativeRoot[2]:GetTexture()==BORDER then
  nativeThreat=nativeRoot[1]
 end
 -- Snapshot ALL geometry and source art before suppressing any native piece.
 local infos,managed={},{}
 for _,b in ipairs(bars)do b.cast=b.source~=rec.sourceHealth;if b.nativeFill then managed[b.nativeFill]=b end end
 for _,source in ipairs(nativeRegions)do
  local x,y,scale=centerInPlate(source,rec.plate)
  do
   local validGeometry=x~=nil;x,y,scale=x or 0,y or 0,scale or 1
   local font=isFont(source);local path=not font and source:GetTexture()or nil
   local info={source=source,x=x,y=y,width=source:GetWidth()*scale,height=source:GetHeight()*scale,
    alpha=font and 1 or source:GetAlpha(),path=path,font=font,managed=managed[source],
    coords=not font and source.GetTexCoord and{source:GetTexCoord()}or nil,validGeometry=validGeometry}
   info.cast=nativeThreat and(source==nativeRoot[3]or source==nativeRoot[4]or source==nativeRoot[5])or false
   local parent=source:GetParent()
   while parent and parent~=rec.plate do
    for _,b in ipairs(bars)do if b.cast and parent==b.source then info.cast=true end end
    parent=parent:GetParent()
   end
   if font then
    -- Native nameplate text can be recycled by the client. Its font is never
    -- read or changed. The owned copy uses the same font as the preview.
    info.size=12*scale;info.flags='OUTLINE'
    info.sourceWidth=source:GetWidth()
    local text=source:GetText()or''
    info.level=(nativeThreat and source==nativeRoot[8])or(not info.cast and (text:match('^[%d%?%+]+$')~=nil or text=='-1'))
   else
    info.detectGlow=not nativeThreat
    info.hoverArt=(nativeThreat and source==nativeRoot[6])or(info.detectGlow and hoverTexture(path))
    info.glow=source==nativeThreat or(info.detectGlow and not info.hoverArt and threatTexture(path))
    info.nativeSkull=nativeThreat and source==nativeRoot[9]
    info.nativeRaid=source==unitRaidIcon or nativeThreat and source==nativeRoot[10]
    info.elite=(nativeThreat and source==nativeRoot[11])or(type(path)=='string'and path:lower():gsub('/','\\'):gsub('%.blp$','')==[[interface\tooltips\elitenameplateicon]])
   end
   info.castTrim=nativeThreat and(source==nativeRoot[3]or source==nativeRoot[4])
   info.castShield=nativeThreat and source==nativeRoot[4]
   info.castIcon=nativeThreat and source==nativeRoot[5]
   classifyPiece(info,rec)
   infos[#infos+1]=info
  end
 end
 for _,b in ipairs(bars)do
  local x,y,scale=centerInPlate(b.source,rec.plate)
  b.x=x or 0;b.y=y or 0;b.width=b.source:GetWidth()*(scale or 1);b.height=b.source:GetHeight()*(scale or 1)
  if b.source==rec.sourceHealth then
   local best,distance
   for _,info in ipairs(infos)do
    if type(info.path)=='string'and info.path:lower()==BORDER:lower()then
     local opening=borderOpening(info)
     if opening then
      local d=(opening.x-b.x)^2+(opening.y-b.y)^2
      if not distance or d<distance then best,distance=opening,d end
     end
    end
   end
   if best then
    b.x,b.y,b.width,b.height=best.x,best.y,best.width,best.height;b.roundedHealth=true
    rec.healthBounds={basis='stock-border-art',x=b.x,y=b.y,width=b.width,height=b.height}
    rec.levelBounds=best.level;rec.bodyBounds=best.body
   end
  end
  b.path=b.nativeFill and b.nativeFill:GetTexture()
  -- Repair legacy alpha-only suppression, but leave live C++ bar state alone.
  if b.nativeFill and b.nativeFill:GetAlpha()==0 and b.path==nil then b.nativeFill:SetAlpha(1)end
 end
 if not rec.view then
  rec.view=CreateFrame('Frame',nil,rec.plate);rec.view:EnableMouse(false);rec.view:SetFrameStrata(PLATE_STRATA)
  rec.view:SetPoint('CENTER',rec.plate,'CENTER',0,0);rec.view:SetSize(256,96)
  rec.textCopies={};rec.textureCopies={};rec.barPool={};rec.copies={};rec.barCopies={}
  rec.art=CreateFrame('Frame',nil,rec.view);rec.art:SetAllPoints(rec.view);rec.art:EnableMouse(false)
 end
 rec.view:SetFrameLevel(level+3);rec.art:SetFrameLevel(level+7)
 local state={active=true,rec=rec,regions=infos,bars=bars,baseLevel=level+3}
 views[rec.plate]=state
 for _,copy in ipairs(rec.textCopies)do copy:Hide()end
 for _,copy in ipairs(rec.textureCopies)do copy:Hide()end
 for _,copy in pairs(rec.barPool)do
  copy.frame:Hide()
  if copy.body then
   copy.fill:Hide();copy.bg:Hide()
   if copy.rows then for _,row in ipairs(copy.rows)do row.fill:Hide();row.bg:Hide()end end
  end
 end
 if rec.threatGlow then rec.threatGlow:Hide()end
 for index,b in ipairs(bars)do
  local isHealth=b.source==rec.sourceHealth
  local key=isHealth and 'health'or index
  local owned=rec.barPool[key]
  if not owned then
   local frame=CreateFrame('Frame',nil,rec.view);frame:EnableMouse(false)
   -- Paint the health body and trim together so whole plates stack in one order.
   local parent=isHealth and rec.art or frame
   local bg=parent:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(frame)
   if isHealth then bg:SetTexture(.075,.045,.04,1)else bg:SetTexture(0,0,0,.5)end
   local fill=parent:CreateTexture(nil,isHealth and 'BORDER'or 'ARTWORK');fill:SetPoint('TOPLEFT',frame,'TOPLEFT',1,-1)
   frame.GetMinMaxValues=function(self)return self.epochSource:GetMinMaxValues()end
   frame.GetValue=function(self)return self.epochSource:GetValue()end
   owned={frame=frame,fill=fill,bg=bg,body=isHealth and parent or nil};rec.barPool[key]=owned
  end
  rec.barCopies[b.source]=owned
  b.frame,b.fill,b.bg,b.body=owned.frame,owned.fill,owned.bg,owned.body
  b.frame:SetFrameLevel(rec.view:GetFrameLevel()+2)
  b.frame:ClearAllPoints();b.frame:SetPoint('CENTER',rec.view,'CENTER',b.x,b.y);b.frame:SetSize(b.width,b.height)
  if b.roundedHealth then layoutHealthRows(b,owned)
  elseif owned.rows then
   for _,row in ipairs(owned.rows)do row.fill:Hide();row.bg:Hide()end
   owned.bg:ClearAllPoints();owned.bg:SetAllPoints(b.frame);owned.bg:Show()
   b.fill:ClearAllPoints();b.fill:SetPoint('TOPLEFT',b.frame,'TOPLEFT',1,-1)
  end
  b.frame.epochSource=b.source
  if b.source==rec.sourceHealth then
   rec.health=b.frame;rec.healthFill=b.fill
  end
  if not b.source.epochViewHook then
   local watched=b.source
   b.source:HookScript('OnValueChanged',function()
    local s=views[rec.plate]
    if not (s and s.active)then return end
    for _,live in ipairs(s.bars)do if live.source==watched then
     if live.cast then
      local low,high=watched:GetMinMaxValues();local value=watched:GetValue()
      if not live.castActive or value<=low or value>=high
       or live.castLow and (live.castLow~=low or live.castHigh~=high)then drawCastRow(s);return end
     end
     syncBar(s,live)
     return
    end end
   end)
   if b.cast then
    local function visibilityChanged()local live=views[rec.plate];if live and live.active then syncView(live)end end
    b.source:HookScript('OnShow',visibilityChanged);b.source:HookScript('OnHide',visibilityChanged)
   end
   b.source.epochViewHook=true
  end
 end
 local textCount,textureCount=0,0
 for _,info in ipairs(infos)do
  if not info.managed and not info.glow and not info.cast then
   local pool,index
   if info.font then textCount=textCount+1;pool,index=rec.textCopies,textCount
   else textureCount=textureCount+1;pool,index=rec.textureCopies,textureCount end
   local copy=pool[index]
   if not copy then
    if info.font then copy=rec.art:CreateFontString(nil,'OVERLAY')else copy=rec.art:CreateTexture(nil,'ARTWORK')end
    pool[index]=copy
   end
   info.copy=copy;copy:ClearAllPoints();copy:SetPoint('CENTER',rec.view,'CENTER',info.x,info.y)
   copy.epochLeftAnchor=nil
   rec.copies[info.source]=copy
   if info.font then
    copy:SetFont(FONT,info.size,info.flags);copy:SetJustifyH('CENTER');copy:SetJustifyV('MIDDLE');copy:SetWidth(math.max(info.width,info.source==rec.name and 180 or 1));copy:SetHeight(math.max(info.height,info.size+3))
    if info.level or info.source==rec.name then copy:SetShadowColor(0,0,0,.8);copy:SetShadowOffset(.5,-.5)end
   else copy:SetSize(info.width,info.height)end
  end
 end
 if not rec.hpText then
  rec.hpText=rec.art:CreateFontString(nil,'OVERLAY');rec.hpText:SetJustifyH('CENTER');rec.hpText:SetJustifyV('MIDDLE')
 end
 rec.hpText:ClearAllPoints();rec.hpText:SetPoint('CENTER',rec.health,'CENTER',0,0)
 rec.hpText:SetFont(FONT,math.min(9,math.max(4,rec.health:GetHeight()-3))+2,'OUTLINE')
 rec.hpText:SetSize(math.max(1,rec.health:GetWidth()-4),rec.health:GetHeight());rec.hpText:SetTextColor(1,1,1,1);rec.hpText:Hide()
 rec.root:SetParent(rec.view);rec.root:SetScale(1);rec.root:SetFrameLevel(rec.view:GetFrameLevel()+10)
 return state
end
local function unitCast(unit)
 if UnitCastingInfo then
  local name,_,_,icon=UnitCastingInfo(unit)
  if name then return name,icon end
 end
 if UnitChannelInfo then
  local name,_,_,icon=UnitChannelInfo(unit)
  return name,icon
 end
end
local function castingInfo(rec,b)
 local text=b.source.spellName
 if type(text)=='string'and text~=''then return text end
 for _,info in ipairs(views[rec.plate].regions)do
  if info.cast and info.font then local value=info.source:GetText();if value and value~=''then return value end end
 end
 if N.CastHint then local name,icon=N.CastHint(rec);if name then rec.castMemory={name=name,icon=icon};return name,icon end end
 if rec.castMemory then return rec.castMemory.name,rec.castMemory.icon end
end
drawCastRow=function(state,partsReady)
 local rec=state.rec;local active,name,icon
 for _,b in ipairs(state.bars)do if b.cast then
  local source=b.source
  local wanted
  if not active and visible(source)then
   if rec.unit and (UnitCastingInfo or UnitChannelInfo)then
    name,icon=unitCast(rec.unit)
    wanted=not not(name and name~='')
    b.castLow,b.castHigh,b.castValue=nil,nil,nil
   else
    -- A newly exposed legacy bar can still carry the previous mob's art and
    -- value. Confirm movement within the same range before drawing it.
    local low,high=source:GetMinMaxValues();local value=source:GetValue()
    local sameRange=b.castLow==low and b.castHigh==high
    local moving=b.castValue~=nil and b.castValue~=value
    wanted=low<value and value<high and sameRange and (b.castActive or moving)
    b.castLow,b.castHigh,b.castValue=low,high,value
   end
  else
   b.castLow,b.castHigh,b.castValue=nil,nil,nil
  end
  b.castActive=not not wanted
  if wanted then active=b;refreshCastBar(state,b,partsReady)end
  syncBar(state,b)
 end end
 if not active or not rec.bodyBounds then
  if rec.castRow then show(rec.castRow,false)end
  if active and active.frame:GetParent()==rec.castRow then active.frame:SetParent(rec.view)end
  rec.castMemory,rec.currentCastIconPath=nil,nil
  return
 end
 local shield=shieldCastActive(state);local layout=castLayout(rec,shield)
 if not rec.castRow then
  local row=CreateFrame('Frame',nil,rec.view);rec.castRow=row;row:EnableMouse(false)
  row.art=CreateFrame('Frame',nil,row);row.art:SetAllPoints(row);row.art:EnableMouse(false)
  row.border=row.art:CreateTexture(nil,'ARTWORK');row.border:SetAllPoints(row)
  row.icon=row.art:CreateTexture(nil,'OVERLAY')
  row.labelHolder=CreateFrame('Frame',nil,row);row.labelHolder:EnableMouse(false)
  row.label=row.labelHolder:CreateFontString(nil,'OVERLAY');row.label:SetJustifyH('CENTER');row.label:SetJustifyV('MIDDLE');row.label:SetTextColor(1,1,1,1)
 end
 local row=rec.castRow
 local wantedLevel=rec.view:GetFrameLevel()+1
 local level=row:GetFrameLevel()
 if level~=wantedLevel then row:SetFrameLevel(wantedLevel);level=row:GetFrameLevel()end
 if row.art:GetFrameLevel()~=level+3 then row.art:SetFrameLevel(level+3)end
 if row.labelHolder:GetFrameLevel()~=level+4 then row.labelHolder:SetFrameLevel(level+4)end
 if row.layoutX~=layout.x or row.layoutY~=layout.y or row.width~=layout.width or row.height~=layout.height then
  row:ClearAllPoints();row:SetPoint('CENTER',rec.view,'CENTER',layout.x,layout.y);row:SetSize(layout.width,layout.height)
  row.layoutX,row.layoutY,row.width,row.height=layout.x,layout.y,layout.width,layout.height
  row.icon:ClearAllPoints();row.icon:SetPoint('CENTER',row,'CENTER',(12/128-.5)*layout.width,(.5-15.5/32)*layout.height)
  row.icon:SetSize(14/128*layout.width,14/32*layout.height)
 end
 local border=shield and [[Interface\Tooltips\Nameplate-CastBar-Shield]]or[[Interface\Tooltips\Nameplate-CastBar]]
 if row.border:GetTexture()~=border then row.border:SetTexture(border);row.border:SetTexCoord(0,1,0,1)end
 if active.frame:GetParent()~=row then active.frame:SetParent(row)end
 if active.frame:GetFrameLevel()~=level+1 then active.frame:SetFrameLevel(level+1)end
 if row.labelBar~=active.frame or row.labelBarWidth~=active.width or row.labelBarHeight~=active.height then
  row.labelHolder:SetAllPoints(active.frame)
  if row.labelBar~=active.frame then row.label:ClearAllPoints();row.label:SetPoint('CENTER',active.frame,'CENTER',0,0)end
  row.labelBar,row.labelBarWidth,row.labelBarHeight=active.frame,active.width,active.height
 end
 local nativeIcon
 for _,info in ipairs(state.regions)do if info.castIcon and visible(info.source)then nativeIcon=info.path;break end end
 rec.currentCastIconPath=nativeIcon
 if name then
  local memory=rec.castMemory or {};rec.castMemory=memory
  memory.name,memory.icon=name,icon
 else name,icon=castingInfo(rec,active)end
 icon=icon or nativeIcon
 if row.icon:GetTexture()~=icon then row.icon:SetTexture(icon);row.icon:SetTexCoord(.08,.92,.08,.92)end;show(row.icon,not not icon)
 local text=name or'';local width=math.max(1,active.width-4)
 local size=math.max(5,math.min(8,math.floor(width/math.max(1,#text*.65))))
 if row.labelFont~=FONT or row.labelSize~=size then row.label:SetFont(FONT,size,'OUTLINE');row.labelFont,row.labelSize=FONT,size end
 if row.labelWidth~=width or row.labelHeight~=active.height then row.label:SetSize(width,active.height);row.labelWidth,row.labelHeight=width,active.height end
 setText(row.label,text)
 setAlpha(active.frame,1);setAlpha(row,active.source:GetAlpha());show(row,true)
end
local function syncRaidIcon(info,chosen)
 local source,copy=info.source,info.copy
 local path=source:GetTexture()
 local alpha=source:GetAlpha()
 if alpha>0 then info.alpha=alpha end
 local hasArt=type(path)=='string'and path~=''
 local wanted=not chosen and hasArt and visible(source)
 if wanted then
  if copy:GetTexture()~=path then copy:SetTexture(path)end
  if copy:GetWidth()~=12 or copy:GetHeight()~=12 then copy:SetSize(12,12)end
  if not copy.epochOverlay then copy:SetDrawLayer('OVERLAY');copy.epochOverlay=true end
  copyUV(copy,source)
  local r,g,b,a=1,1,1,1
  if source.GetVertexColor then r,g,b,a=source:GetVertexColor()end
  a=a or 1
  if info.copyR~=r or info.copyG~=g or info.copyB~=b or info.copyA~=a then
   copy:SetVertexColor(r,g,b,a);info.copyR,info.copyG,info.copyB,info.copyA=r,g,b,a
  end
  setAlpha(copy,info.alpha)
 end
 if hasArt then setAlpha(source,0)end
 show(copy,wanted)
 return wanted and copy or chosen
end
local stackedPlates={}
local function backToFront(a,b)
 if a.stackPriority~=b.stackPriority then return a.stackPriority<b.stackPriority end
 if a.stackNativeLevel~=b.stackNativeLevel then return a.stackNativeLevel<b.stackNativeLevel end
 if a.stackY~=b.stackY then return a.stackY>b.stackY end
 return a.stackSerial<b.stackSerial
end
stackPlates=function()
 local count,base=0,4
 local target=UnitExists('target')and UnitGUID('target')
 for _,rec in ipairs(shownPlates)do
  local plate=rec.plate
  if rec.health then
   count=count+1;stackedPlates[count]=rec
   local _,y=plate:GetCenter()
   rec.stackY=y and math.floor(y*plate:GetEffectiveScale()/2)or math.huge
   rec.stackNativeLevel=plate:GetFrameLevel()
   rec.stackPriority=N.IsHovered(rec)and 2 or(rec.guid and rec.guid==target and 1 or 0)
   local state=views[plate]
   base=math.max(base,state and state.active and state.baseLevel or rec.stackNativeLevel+3)
  end
 end
 table.sort(stackedPlates,backToFront)
 -- Equal levels can batch draw layers across frames. Give each live body its own level.
 -- Leave room above the front plate for its auras on the original client.
 base=math.min(base,101-count)
 for index=1,count do
  stackedPlates[index].stackLevel=math.max(1,base+index-1)
  stackedPlates[index]=nil
 end
end
syncView=function(state)
 local nativeSkull,level,showSkull=refreshCastPieces(state,true)
 local rec=state.rec;local hover=N.IsHovered(rec)
 state.tankColor=rec.tankColor
 local compact,nativeElite=on('npCompactClassification'),false
 local raidBadge
 -- Keep native alpha available for target identification.
 local parent=on('npOpaque')and UIParent or rec.plate
 if rec.view:GetParent()~=parent then rec.view:SetParent(parent);rec.view:ClearAllPoints();rec.view:SetPoint('CENTER',rec.plate,'CENTER',0,0)end
 local base=rec.stackLevel or state.baseLevel
 if state.stackBase~=base or rec.art:GetFrameLevel()~=base+6 or rec.view:GetFrameLevel()~=base then
  state.stackBase=base
  local function level(frame,wanted)if frame and frame:GetFrameLevel()~=wanted then frame:SetFrameLevel(wanted)end end
  level(rec.view,base);level(rec.art,base+6);level(rec.root,base+10)
  level(rec.threatGlow,base+1)
  for _,bar in ipairs(state.bars)do level(bar.frame,base+2)end
  syncAuraLevels(rec,true)
 end
 for _,info in ipairs(state.regions)do
  local source=info.source
  if info.font and info.cast then
   setAlpha(source,0);if source:GetWidth()~=.001 then source:SetWidth(.001)end;info.widthMasked=true;if info.copy then show(info.copy,false)end
  elseif info.font then
   if source:GetAlpha()>0 then info.alpha=source:GetAlpha()end
   setAlpha(source,0)
   if source==rec.name or info.level then if source:GetWidth()~=.001 then source:SetWidth(.001)end;info.widthMasked=true end -- prevent native hover alpha resets exposing a second text layer
   local copy=info.copy;local value=source:GetText()or''
   if source~=rec.name then setText(copy,value)end
   if info.level then
    local socket=rec.levelBounds
    local width,height=socket and socket.width-2 or 15,socket and socket.height-2 or 11
    local text=source:GetText()or''
    local size=math.max(4,math.floor(math.min(10,height-1,(width-1)/(math.max(2,#text)*.65))))
    if info.levelSize~=size then copy:SetFont(FONT,size,'OUTLINE');info.levelSize=size end
    if copy:GetWidth()~=width then copy:SetWidth(width)end;if copy:GetHeight()~=height then copy:SetHeight(height)end
   end
   local r,g,b,a=1,1,1,1;if source.GetTextColor then r,g,b,a=source:GetTextColor()end
   if source==rec.name then
    local player=rec.unit and UnitIsPlayer and UnitIsPlayer(rec.unit)
    local factor=(player or(hover and on('npNameHoverFull')))and 1 or number('npNameSizePercent',25,100)/100
    local size=info.size*factor
    if info.nameSize~=size or info.nameFont~=FONT then copy:SetFont(FONT,size,'OUTLINE');info.nameSize,info.nameFont=size,FONT end
    local width=math.max(info.width,180)
    if info.fittedName~=value or info.fittedSize~=size or info.fittedFont~=FONT or info.fittedWidth~=width then
     setText(copy,E.FitUnitName and E.FitUnitName(copy,value,width)or value)
     info.fittedName,info.fittedSize,info.fittedFont,info.fittedWidth=value,size,FONT,width
    end
    local height=math.ceil(math.max(size+2,copy.GetStringHeight and copy:GetStringHeight()or size)+2)
    if info.nameHeight~=height then copy:SetHeight(height);info.nameHeight=height end;copy:SetJustifyV('BOTTOM')
    local body=rec.bodyBounds;local hp=rec.healthBounds
    if body and hp then
     local y=body.y+body.height/2+2+1+.5
     if info.nameAnchorX~=hp.x or info.nameAnchorY~=y then
      copy:ClearAllPoints();copy:SetPoint('BOTTOM',rec.view,'CENTER',hp.x,y);info.nameAnchorX,info.nameAnchorY=hp.x,y
     end
    end
    if hover then
     if on('npNameHoverColorEnabled')then r,g,b=N.HoverNameColor()else r,g,b=1,209/255,0 end
    end
   end
   if info.textR~=r or info.textG~=g or info.textB~=b or info.textA~=(a or 1)then copy:SetTextColor(r,g,b,a or 1);info.textR,info.textG,info.textB,info.textA=r,g,b,a or 1 end
   setAlpha(copy,info.alpha);show(copy,visible(source)and info.validGeometry and (not info.level or not showSkull))
  elseif info.raid and info.copy then
   raidBadge=syncRaidIcon(info,raidBadge)
  else
   local path=source:GetTexture();if type(path)=='string'then info.path=path end
   if info.detectGlow and not info.glow and not info.hoverArt then
    info.hoverArt=hoverTexture(info.path);info.glow=not info.hoverArt and threatTexture(info.path)
   end
   -- Removing the texture alone lasts only until the next native threat
   -- update. Collapse the glow UV too, as legacy nameplate replacements do,
   -- so a C++ texture rebind cannot flash the original oversized glow.
   if info.glow then
    syncThreat(rec,source,info,state)
   end
   if info.glow or(info.hoverArt and info.path)then collapseUV(source)end
   if info.copy then
    local r,g,b,a=1,1,1,1;if source.GetVertexColor then r,g,b,a=source:GetVertexColor()end
    if compact and info.elite and type(info.path)=='string'and visible(source)and source:GetAlpha()>0 then
     nativeElite=true
    end
    if info.glow or info.hoverArt or info.cast or compact and info.elite then
     show(info.copy,false)
    else
     local copy=info.copy
     -- Elite trim shares the artwork layer, so draw the skull above it.
     local skullLayer=info.skull or nil
     if copy.epochOverlay~=skullLayer then
      copy:SetDrawLayer(skullLayer and 'OVERLAY'or 'ARTWORK')
      copy.epochOverlay=skullLayer
     end
     if type(info.path)=='string'then
      if copy:GetTexture()~=info.path then copy:SetTexture(info.path)end
      if info.copyR~=r or info.copyG~=g or info.copyB~=b or info.copyA~=(a or 1)then copy:SetVertexColor(r,g,b,a or 1);info.copyR,info.copyG,info.copyB,info.copyA=r,g,b,a or 1 end
      setAlpha(copy,source:GetAlpha())
      if source.GetTexCoord then copyUV(copy,source)end
      show(copy,visible(source)and info.validGeometry and (not info.skull or nativeSkull==info))
     else show(copy,false)end
    end
   end
   if(not info.cast or info.managed)and source:GetTexture()~=nil then source:SetTexture(nil)end
  end
 end
 rec.raidBadge=raidBadge
 syncFallbackSkull(rec,level,showSkull and not nativeSkull)
 syncClassification(rec,compact,nativeElite,showSkull,level)
 for _,b in ipairs(state.bars)do if not b.cast then syncBar(state,b)end end
 drawCastRow(state,true)
 local showHP=(on('npAlwaysHealth')or(hover and on('npHoverHealth')))and rec.unit and UnitExists(rec.unit)
 if showHP then
  local hp=math.max(0,UnitHealth(rec.unit)or 0)
  if rec.lastHealthValue~=hp or rec.hpText:GetText()==nil then
   local formatted=E.CPA.Number and E.CPA.Number(hp)or(hp>=1000 and string.format('%.1fk',math.floor(hp/100)/10)or tostring(math.floor(hp)))
   setText(rec.hpText,formatted);rec.lastHealthValue=hp
  end
 end
 show(rec.hpText,showHP)
 local scale=number('npScalePercent',20,150)/100
 local parentScale=parent.GetEffectiveScale and parent:GetEffectiveScale()or 1
 -- The configured size is in UI units. Native projection can change a
 -- plate's effective scale during target, hover and cooldown updates.
 local uiScale=UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()or 1
 local visualScale=scale*uiScale/math.max(.00001,parentScale)
 if math.abs(rec.view:GetScale()-visualScale)>.000001 then rec.view:SetScale(visualScale)end
 if not InCombatLockdown()then
  local plate=rec.plate
  if on('npFitCollision')and rec.bodyBounds then
   if not state.collisionWidth then
    rec.collisionWidth=rec.collisionWidth or plate:GetWidth();rec.collisionHeight=rec.collisionHeight or plate:GetHeight()
    state.collisionWidth,state.collisionHeight=rec.collisionWidth,rec.collisionHeight
   end
   local nativeScale=plate:GetEffectiveScale()
   local collisionScale=scale*uiScale/math.max(.00001,nativeScale)
   local w=math.max(24,rec.bodyBounds.width*collisionScale+4)
   local h=math.max(12,(rec.bodyBounds.height+16)*collisionScale+4)
   if math.abs(plate:GetWidth()-w)>.01 then plate:SetWidth(w)end
   if math.abs(plate:GetHeight()-h)>.01 then plate:SetHeight(h)end
  elseif state.collisionWidth then
   if plate:GetWidth()~=state.collisionWidth then plate:SetWidth(state.collisionWidth)end
   if plate:GetHeight()~=state.collisionHeight then plate:SetHeight(state.collisionHeight)end
  end
 end
end
local unitBounds={{},{},{}}
local cells={count=0}
local function screenBounds(frame)
 local x,y=frame:GetLeft(),frame:GetBottom()
 if x and y then
  local scale=frame.GetEffectiveScale and frame:GetEffectiveScale()or frame:GetParent():GetEffectiveScale()
  return x*scale,y*scale,(x+frame:GetWidth())*scale,(y+frame:GetHeight())*scale
 end
end
local function readUnitFrameBounds(frame,bounds)
 if frame and visible(frame)and frame:GetAlpha()>.001 then
  bounds.left,bounds.bottom,bounds.right,bounds.top=screenBounds(frame)
 else bounds.left=nil end
end
refreshUnitFrameBounds=function()
 readUnitFrameBounds(PlayerFrame,unitBounds[1]);readUnitFrameBounds(TargetFrame,unitBounds[2])
 readUnitFrameBounds(Minimap,unitBounds[3])
 local groups=E.GroupFrames
 local roster=groups and groups.VisibleCells and groups.VisibleCells()
 cells.count=0
 if not roster then return end
 local l,b,r,t=math.huge,math.huge,-math.huge,-math.huge
 for _,frames in pairs(roster)do
  for _,frame in ipairs(frames)do
   local tile=frame.tile
   if tile and visible(tile)and (tile.GetEffectiveAlpha and tile:GetEffectiveAlpha()or tile:GetAlpha())>.001 then
    local x,y,right,top=screenBounds(frame)
    if x then
     local i=cells.count+1
     local rect=cells[i]or {}
     cells[i],cells.count=rect,i
     rect.left,rect.bottom,rect.right,rect.top=x,y,right,top
     l,b,r,t=math.min(l,x),math.min(b,y),math.max(r,right),math.max(t,top)
    end
   end
  end
 end
 cells.left,cells.bottom,cells.right,cells.top=l,b,r,t
end
local function overlapsUnitFrame(left,bottom,right,top)
 for _,bounds in ipairs(unitBounds)do
  if bounds.left and left<bounds.right and right>bounds.left and bottom<bounds.top and top>bounds.bottom then return true end
 end
 if cells.count>0 and left<cells.right and right>cells.left and bottom<cells.top and top>cells.bottom then
  for i=1,cells.count do
   local bounds=cells[i]
   if left<bounds.right and right>bounds.left and bottom<bounds.top and top>bounds.bottom then return true end
  end
 end
 return false
end
local function pieceOverlapsUnitFrame(piece)
 if not piece or not piece:IsShown()then return false end
 local x,y,right,top=screenBounds(piece)
 return x and overlapsUnitFrame(x,y,right,top)
end
local function plateOverlapsUnitFrame(rec)
 if cells.count==0 and not(unitBounds[1].left or unitBounds[2].left or unitBounds[3].left)then return false end
 local x,y=rec.plate:GetCenter()
 if not(x and y)then return false end
 local plateScale=rec.plate:GetEffectiveScale()
 x,y=x*plateScale,y*plateScale
 local body=rec.bodyBounds or rec.healthBounds
 local scale=rec.view:GetEffectiveScale()
 if body then
  local left,bottom=x+(body.x-body.width/2)*scale,y+(body.y-body.height/2)*scale
  local right,top=left+body.width*scale,bottom+body.height*scale
  local name=rec.copies[rec.name]
  local width=name and name.GetStringWidth and math.min(name:GetWidth(),name:GetStringWidth())or body.width
  left,right=math.min(left,x-width*scale/2),math.max(right,x+width*scale/2)
  local nameHeight=(name and name:GetHeight()or 0)+4
  local glow=rec.threatGlow
  local glowHeight=glow and glow.epochDesiredShown and glow:GetHeight()or 0
  top=top+math.max(nameHeight,glowHeight)*scale
  if overlapsUnitFrame(left,bottom,right+16*scale,top)then return true end
 elseif pieceOverlapsUnitFrame(rec.health)then return true end
 if pieceOverlapsUnitFrame(rec.castRow)then return true end
 if pieceOverlapsUnitFrame(rec.questBadge)or pieceOverlapsUnitFrame(rec.raidBadge)or pieceOverlapsUnitFrame(rec.classificationBadge)
    or pieceOverlapsUnitFrame(rec.classificationRareBadge)then return true end
 if rec.root.epochDesiredShown then
  for _,icon in ipairs(rec.icons)do if pieceOverlapsUnitFrame(icon)then return true end end
  if rec.buffIcons then for _,icon in ipairs(rec.buffIcons)do if pieceOverlapsUnitFrame(icon)then return true end end end
 end
 return false
end
syncPlateVisibility=function(rec)
 -- Suppress the intersecting view when HUD textures share the client layer.
 if not rec.view then return end
 local wanted=visible(rec.plate)and(not on('npOpaque')or rec.plate:GetAlpha()>.001)
 show(rec.view,wanted and not plateOverlapsUnitFrame(rec))
end
applyPlateScale=function(plate)
 local rec=N.plates[plate];if not rec then return end
 local state=views[plate]
 local rebuild=not state or not state.active
 if rebuild then state=prepareView(rec)end
 syncView(state)
 if rebuild then syncPlateVisibility(rec)end
end
restoreHealthFill=restoreView
paintHealthFill=function()end -- applyPlateScale already synchronizes the whole view
function N.RestorePendingCollision()
 if InCombatLockdown()then return end
 for _,rec in pairs(N.plates)do if rec.pendingCollisionRestore then
  rec.plate:SetWidth(rec.collisionWidth);rec.plate:SetHeight(rec.collisionHeight);rec.pendingCollisionRestore=nil
 end end
end
-- An owned, stationary example uses the same stock contour and aura anchors
-- as a live plate. It never joins the world plate table or scans units.
function N.RenderEmbedded(view,section)
 local panel=view.nameplateSample
 if not panel then
  panel=CreateFrame('Frame',nil,view);panel:SetAllPoints(view);panel:Hide()
  local plate=CreateFrame('Frame',nil,panel);plate:SetSize(128,32)
  local hp=CreateFrame('Frame',nil,plate);hp:SetSize(99,9);hp:SetPoint('TOPLEFT',plate,'TOPLEFT',6,-19)
  local trim=CreateFrame('Frame',nil,plate);trim:SetAllPoints(plate);trim:SetFrameLevel(hp:GetFrameLevel()+1)
  local owned={body=trim,fill=trim:CreateTexture(nil,'BORDER'),bg=trim:CreateTexture(nil,'BACKGROUND')}
  owned.bg:SetTexture(.075,.045,.04,1)
  local geometry={frame=hp,width=99,height=9}
  layoutHealthRows(geometry,owned)
  paintHealthRows(geometry,.72,[[Interface\TargetingFrame\UI-StatusBar]],.87,.10,.08,1,true,1)
  local border=trim:CreateTexture(nil,'ARTWORK');border:SetAllPoints(plate);border:SetTexture(BORDER)
  local name=trim:CreateFontString(nil,'OVERLAY');name:SetFont(FONT,13,'OUTLINE')
  name:SetPoint('BOTTOM',hp,'TOP',0,4);name:SetText('Jungle Stalker')
  local level=trim:CreateFontString(nil,'OVERLAY');level:SetFont(FONT,8,'OUTLINE')
  level:SetPoint('CENTER',plate,'TOPLEFT',116,-23);level:SetTextColor(.39,.93,.26,1);level:SetText('41')
  local amount=trim:CreateFontString(nil,'OVERLAY');amount:SetFont(FONT,8,'OUTLINE')
  amount:SetPoint('CENTER',hp,'CENTER',0,0);amount:SetText('2.1k')
  local rec={plate=plate,view=plate,art=trim,health=hp,geometry=geometry,preview=true,embedded=true,name=name,amount=amount,
   aura={debuffs={n=1,spells={{}}},buffs={n=1,spells={{}}}}}
  makeDisplay(rec);panel.rec=rec;view.nameplateSample=panel
 end
 local rec=panel.rec
 local appearance=section.id=='appearance'
 rec.tankColor=appearance and N.TankMode(value('npTankThreat'))and tankColors.secure or nil
 local tint=rec.tankColor
 paintHealthRows(rec.geometry,.72,[[Interface\TargetingFrame\UI-StatusBar]],tint and tint[1]or .87,tint and tint[2]or .10,tint and tint[3]or .08,1,true,1)
 local hover=section.title=='Name color on hover'or section.id=='auraIcons' and on('npHoverIconGrow')
  or appearance and(on('npNameHoverColorEnabled')or not on('npAlwaysHealth')and on('npHoverHealth'))
 local showThreat=(appearance or section.title=='Spacing and readability')and on('npAggroGlow')
 syncPreviewThreat(rec,showThreat)
 local size=number('npIconSize',8,60)
 local data=rec.aura
 local function auraSample(which,setting,fallback)
  local spell=tonumber(tostring(value(setting)):match('%d+'))or fallback
  local texture=GetSpellInfo and select(3,GetSpellInfo(spell))
  data[which].spells[1].texture=texture or [[Interface\Icons\INV_Misc_QuestionMark]]
 end
 auraSample('debuffs','npSpellIds',589);auraSample('buffs','npBuffSpellIds',17)
 rec.demoHover=hover;rec.demoNumbers=E.Cooldowns and E.Settings('cooldowns').nameplates==true
 rec.name:SetFont(FONT,hover and on('npNameHoverFull')and 13 or 13*number('npNameSizePercent',25,100)/100,'OUTLINE')
 if hover then
  if on('npNameHoverColorEnabled')then rec.name:SetTextColor(N.HoverNameColor())else rec.name:SetTextColor(1,.82,0,1)end
 else rec.name:SetTextColor(1,1,1,1)end
 show(rec.amount,on('npAlwaysHealth')or(hover and on('npHoverHealth')))
 -- Shrink the complete group if extreme aura offsets would cross the pane.
 local left,right,top,bottom=-64,64,32,-18
 local compact=appearance and on('npCompactClassification')
 paintClassification(rec,compact and'elite',69,-7.5,41)
 if compact then right=69+classificationGap+classificationSize end
 local quest=section.id=='quest_badges'and E.QuestingLoader
 local badgeSize
 if quest and E.ModuleEnabled('questing')then
  local cfg=E.Settings('questing')
  if cfg.nameplateIcons~=false then badgeSize=quest.PinSize(14,cfg.nameplateScale)end
 end
 paintQuestBadge(rec,badgeSize and'collect',badgeSize)
 layoutLeftBadges(rec)
 for _,prefix in ipairs({'npDebuff','npBuff'})do
  if on('npDots')and on(prefix=='npDebuff'and'npDebuffs'or'npBuffs')then
   local anchor=number(prefix..'Anchor',1,4)
   local x=number(prefix=='npDebuff'and'npXOffset'or'npBuffXOffset',-200,200)
   local y=number(prefix=='npDebuff'and'npYOffset'or'npBuffYOffset',-200,200)
   local grow=hover and on('npHoverIconGrow')and(1+number('npHoverIconGrowth',0,100)/100)or 1
   local height=size*grow
   local count=prefix=='npDebuff'and on('npComboPoints')and math.min(2,number('npMaxIcons',1,20))or 1
   local width=height*count
   local ax=anchor==3 and x-62-size*count-math.max(4,rec.leftBadgeInset or 0)or anchor==4 and 41+rightAuraOffset(rec,x) or x-58
   local ay=anchor==1 and y+13 or anchor==2 and y-12-height or y-8-height/2
   left,right=math.min(left,ax),math.max(right,ax+width)
   top,bottom=math.max(top,ay+height),math.min(bottom,ay)
  end
 end
 if badgeSize then left=math.min(left,-64)-badgeSize-7 end
 local scale=math.min(number('npScalePercent',20,150)/65,(view:GetWidth()-16)/(right-left),(view:GetHeight()-12)/(top-bottom))
 rec.plate:SetScale(scale);rec.plate:ClearAllPoints();rec.plate:SetPoint('CENTER',panel,'CENTER',-(left+right)*scale/2,-(top+bottom)*scale/2)
 panel:Show();rec.layoutKey=nil;render(rec)
end

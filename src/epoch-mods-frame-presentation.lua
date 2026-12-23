-- Native class artwork and reversible presentation for Blizzard unit/action frames.
do
local E=EpochModsStormscion
local P,I,C=E.PlayerFrame,E.Interface,E.CPA
if not P or not I or not C then return end
local yes=E.CPA.IsClientFlag
local function vehicle()
 return PlayerFrame and PlayerFrame.state=='vehicle' or UnitHasVehicleUI and yes(UnitHasVehicleUI('player'))
end

local atlas=[[Interface\TargetingFrame\UI-Classes-Circles]]
local cells={WARRIOR=0,MAGE=1,ROGUE=2,DRUID=3,HUNTER=4,SHAMAN=5,PRIEST=6,WARLOCK=7,PALADIN=8,DEATHKNIGHT=9}
local portraits={}
local Class={};P.ClassPortraits=Class
local models,modelEvents={},nil
local function reducedMotion()return E.ReducedMotion and E.ReducedMotion()end
function Class.Animated(mode,unit)
 if reducedMotion()then return false end
 return mode==4 or mode==2 and unit=='player'or mode==3 and unit=='target'
end
local animated=Class.Animated
-- Only live player portraits own a transition driver. All textures are
-- pooled and the driver sleeps between short, event-triggered effects.
local healthTint,manaTint={1,.12,.06},{.1,.54,1}
local stealthTint,revealTint={.68,.36,1},{.61,.91,1}
local stances={{1,.72,.23},{.27,.71,1},{1,.22,.09}}
local forms={[1]={1,.45,.17},[3]={1,.84,.19},[0]={.33,1,.56}}
local state={}
local function finishEffect(f)
 f:SetScript('OnUpdate',nil);f:Hide();f.priority=0
end
local function drawEffect(f,elapsed)
 f.elapsed=f.elapsed+elapsed
 local p=f.elapsed/f.duration
 if p>=1 or reducedMotion()then finishEffect(f);return end
 local intensity=math.sin(math.pi*p)
 local radius=f.diameter*.415
 if f.warning then
  intensity=math.sin(math.pi*2*p)^2
  radius=radius*(.9+.1*intensity)
 else
  local progress=1-(1-p)^3
  radius=radius*(f.inward and 1-.58*progress or .56+.44*progress)
  for i,star in ipairs(f.stars)do
   local angle=math.pi*(progress*(f.inward and -1 or 1)+i)
   star:SetPoint('CENTER',f,'CENTER',math.cos(angle)*radius*.86,math.sin(angle)*radius*.86)
  end
 end
 f.ring:SetSize(radius*2.28,radius*2.28)
 f:SetAlpha(intensity)
end
local function flash(tint,priority,inward)
 if reducedMotion()then return end
 local record=models.player
 if not record or not record.texture or not record.model:IsVisible()then return end
 local f=record.fx
 if not f then
  f=CreateFrame('Frame',nil,record.model);record.fx=f
  f:SetAllPoints(record.model);f:EnableMouse(false);f.priority=0
  local function art(file)
   local texture=f:CreateTexture(nil,'OVERLAY')
   texture:SetTexture(C.media..file);texture:SetBlendMode('ADD');return texture
  end
  f.ring=art('PortraitHalo.tga');f.ring:SetPoint('CENTER')
  f.stars={art('PortraitSpark.tga'),art('PortraitSpark.tga')}
  f:SetScript('OnHide',function(self)self:SetScript('OnUpdate',nil);self.priority=0 end)
 end
 if f.priority>priority then return end
 f.priority=priority;f.warning=priority>=4;f.inward=inward
 f.diameter=record.aperture
 -- Sparks draw above the edge fade. Reserve their half-diagonal inside the rim.
 local size=f.diameter*.18
 for _,star in ipairs(f.stars)do star:SetSize(size,size)end
 f.elapsed=0;f.duration=f.warning and .76 or inward and .34 or .42
 f.ring:SetVertexColor(unpack(tint))
 for _,star in ipairs(f.stars)do
  if f.warning then star:Hide()else star:SetVertexColor(unpack(tint));star:Show()end
 end
 f:Show();drawEffect(f,0);f:SetScript('OnUpdate',drawEffect)
end
local function lowResource(health,prime)
 local key=health and 'hp'or 'mana'
 local power=not health and UnitPowerType('player')
 if power and power~=0 then state[key]=nil;return end
 local value=health and UnitHealth('player')or UnitPower('player',0)
 local maximum=health and UnitHealthMax('player')or UnitPowerMax('player',0)
 if maximum<=0 or UnitIsDeadOrGhost('player')then state[key]=nil;return end
 local ratio=value/maximum
 local cutoff=health and .20 or .15
 if ratio>=cutoff+.05 then state[key]=false
 elseif ratio<cutoff then
  local timer=key..'At'
  if not prime and state[key]==false and GetTime()>=(state[timer]or 0)then
   state[timer]=GetTime()+8
   flash(health and healthTint or manaTint,health and 5 or 4)
  end
  state[key]=true
 elseif state[key]==nil then state[key]=false end
end
local function seedState()
 state.form=GetShapeshiftForm and GetShapeshiftForm()or 0
 state.hidden=IsStealthed and yes(IsStealthed())or false
 state.class=UnitClass and select(2,UnitClass('player'))
 local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[state.class]
 state.tint=color and {color.r,color.g,color.b}or revealTint
 if UnitHealth and UnitPower then lowResource(true,true);lowResource(false,true)end
end
local function transition(event,unit)
 if event=='UNIT_HEALTH'or event=='UNIT_MANA'then
  if unit=='player'then lowResource(event=='UNIT_HEALTH')end
 elseif event=='PLAYER_REGEN_DISABLED'then flash(state.tint,1)
 elseif event=='UPDATE_STEALTH'then
  local hidden=yes(IsStealthed())
  if hidden~=state.hidden then state.hidden=hidden;flash(hidden and stealthTint or revealTint,3,hidden)end
 elseif event=='UPDATE_SHAPESHIFT_FORM'then
  local form=GetShapeshiftForm()or 0
  if state.form==form then return end
  state.form=form
  Class.Update('player',true)
  lowResource(false,true)
  local tint=state.class=='WARRIOR'and stances[form]or state.class=='DRUID'and forms[UnitPowerType('player')]
  flash(tint or state.tint,2,form==0)
 else return false end
 return true
end
local function concealModel(record)
 record.model:SetScript('OnUpdate',nil)
 if record.model:IsShown()then
  if record.fx then finishEffect(record.fx)end
  record.model:Hide()
 end
 if record.backing:IsShown()then record.backing:Hide()end
end
local function hideModel(record)
 if not record or not record.texture then return end
 concealModel(record)
 record.model:ClearModel()
 record.texture,record.guid,record.unit,record.loaded=nil,nil,nil,nil
end
-- Wrath draws PlayerModel viewports independently of ScrollFrame content.
-- Project the portrait from the scroll child into the window's coordinate
-- system, keeping the viewport outside the scroll child altogether.
local function previewWindow(frame)
 local window=E.configWindow
 if not window or not window.content then return end
 while frame and frame.GetParent do
  if frame==window.content then return window end
  frame=frame:GetParent()
 end
end
local function positionPreview(record,sample)
 local window,texture,model=record.window,record.texture,record.model
 if not texture or not sample:IsVisible()then return false end
 local scroll,content=window.scroll,window.content
 local x,y=texture:GetCenter()
 local left,top=content:GetLeft(),content:GetTop()
 if not x or not y or not left or not top then return false end
 local scale=sample:GetEffectiveScale()/scroll:GetEffectiveScale()
 local pageScale=content:GetEffectiveScale()/scroll:GetEffectiveScale()
 x=(x+record.offsetX)*scale-left*pageScale-scroll:GetHorizontalScroll()
 y=(y+record.offsetY)*scale-top*pageScale+scroll:GetVerticalScroll()
 local side=record.side*scale
 local half=side/2
 if record.x~=x or record.y~=y or record.size~=side then
  model:ClearAllPoints()
  model:SetPoint('CENTER',scroll,'TOPLEFT',x,y)
  model:SetSize(side,side)
  record.x,record.y,record.size=x,y,side
 end
 -- The projected model inherits the window's alpha, so use the native image
 -- when the sample is demonstrating a reduced opacity.
 if sample.GetEffectiveAlpha and window.GetEffectiveAlpha then
  if sample:GetEffectiveAlpha()<window:GetEffectiveAlpha()-.001 then return false end
 elseif sample:GetAlpha()<.999 then return false end
 return x>=half and x+half<=scroll:GetWidth()and y<=-half and half-y<=scroll:GetHeight()
end
local function portraitCamera(model)
 if model.SetCamera then model:SetCamera(0)
 elseif model.SetPortraitZoom then model:SetPortraitZoom(1)
 else return false end
 return true
end
-- A late model load or a re-shown viewport can reset to the full-body camera.
-- Older clients have no model-loaded callback. Retry briefly, then go idle.
local function settleCamera(model,elapsed)
 local age=model.cameraAge
 model.cameraAge=age+elapsed
 if age==0 or age<.15 and model.cameraAge>=.15 or model.cameraAge>=.6 then
  portraitCamera(model)
 end
 if model.cameraAge>=.6 then model:SetScript('OnUpdate',nil)end
end
local function restoreCamera(model)
 if not portraitCamera(model)then return false end
 model.cameraAge=0
 model:SetScript('OnUpdate',settleCamera)
 return true
end
local function presentModel(record,preview)
 -- Model and texture layers blend separately on Wrath. Use the intact 2D
 -- portrait while the containing frame fades so the backing stays seamless.
 if not record.loaded or record.parent:GetAlpha()<.999 or preview and not positionPreview(record,preview)then
  concealModel(record);return false
 end
 if not record.backing:IsShown()then record.backing:Show()end
 if not record.model:IsShown()then record.model:Show()end
 return true
end
-- The 64px texture extends under the metal trim. Center within the smaller
-- opening, and keep the entire rectangular viewport inside that opening.
local squareDiagonal=math.sqrt(2)
local function sizeModel(record,texture,unit)
 local diameter=math.min(texture:GetWidth(),texture:GetHeight())
 if diameter<=0 then return false end
 if record.diameter==diameter and record.layoutUnit==unit and record.anchor==texture then return true end
 local aperture=diameter*(unit=='npc'and 52 or unit=='target'and 54 or 56)/64
 local side=math.floor(aperture/squareDiagonal)
 if side<1 then return false end
 record.diameter,record.layoutUnit,record.anchor=diameter,unit,texture
 record.offsetX=diameter*(unit=='npc'and 0 or unit=='target'and -2 or 2)/64
 record.offsetY=unit=='npc'and 0 or -diameter/64
 record.aperture,record.side=aperture,side
 record.backing:ClearAllPoints()
 record.backing:SetAllPoints(texture)
 if not record.window then
  local model=record.model
  model:ClearAllPoints()
  model:SetPoint('CENTER',texture,'CENTER',record.offsetX,record.offsetY)
  model:SetSize(record.side,record.side)
 end
 return true
end
local function targetPlayer(unit)
 return unit=='target'and yes(UnitIsPlayer(unit))
end
local function hasModelFile(model)
 local file=model.GetModel and model:GetModel()
 return file and file~=''and file~=0
end
local function hasTargetModel(model)
 if not model.GetModel then return yes(UnitIsVisible('target'))end
 return hasModelFile(model)
end
local function showModel(key,parent,texture,unit,force)
 local record=models[key]
 local auction=key=='auction'
 local guid=UnitGUID(unit)
 local visible=guid and yes(UnitIsVisible(unit))
 local playerTarget=guid and targetPlayer(unit)
 if not guid or not (visible or playerTarget)or UnitIsConnected and not yes(UnitIsConnected(unit))
  or not parent or not texture or texture:GetAlpha()==0 or texture.IsShown and not yes(texture:IsShown())then
  hideModel(record);return false
 end
 if not record then
  local window=key==parent and previewWindow(parent)
  local model=CreateFrame('PlayerModel',nil,window or parent)
  model:Hide()
  model:EnableMouse(false)
  model:SetFrameLevel(parent:GetFrameLevel()+1)
  -- The edge texture fades to the same black as the opaque part of the disk.
  -- Give the viewport its own backing so the native texture stays untouched.
  -- AuctionPortraitTexture is in BACKGROUND and its metal rim is in ARTWORK.
  local backing=parent:CreateTexture(nil,auction and 'BORDER'or 'OVERLAY')
  backing:SetTexture(C.media..'Circle.tga');backing:SetVertexColor(0,0,0,1);backing:Hide()
  local edge=CreateFrame('Frame',nil,model)
  edge:SetAllPoints(model);edge:EnableMouse(false)
  if edge.SetFrameLevel then edge:SetFrameLevel(model:GetFrameLevel()+(auction and 1 or 3))end
  local shade=edge:CreateTexture(nil,'OVERLAY')
  shade:SetAllPoints(edge);shade:SetTexture(C.media..'PortraitEdge.tga')
  record={model=model,backing=backing,window=window,parent=parent};models[key]=record
  local function shown(self)
   if record.loaded then restoreCamera(self)end
  end
  model:SetScript('OnShow',shown)
  if model.HasScript then
   local ok,supported=pcall(model.HasScript,model,'OnModelLoaded')
   if ok and yes(supported)then model:SetScript('OnModelLoaded',shown)end
  end
  if key==parent then
   if window then
    parent:HookScript('OnUpdate',function(self)
     if record.loaded then presentModel(record,self)end
    end)
   end
   parent:HookScript('OnHide',function()
    hideModel(record)
   end)
   parent:HookScript('OnShow',function()
    if record.previewSettings then Class.Preview(parent,record.previewSettings)end
   end)
  end
 end
 if not sizeModel(record,texture,key==parent and parent.unit or unit)then
  hideModel(record);return false
 end
 local wasVisible=record.visible
 record.texture,record.visible=texture,visible
 local preview=record.window and parent
 if record.guid~=guid then record.retryDelay,record.retryIn=.5,.5 end
 -- A cached filename can survive zoning even when the viewport is black.
 if not visible then
  if record.loaded or record.guid~=guid or wasVisible then
   concealModel(record)
   record.model:ClearModel()
   if key=='target' then SetPortraitTexture(texture,unit)end
  end
  record.guid,record.unit,record.loaded=guid,unit,nil
  return false
 end
 if force or not wasVisible or record.guid~=guid or record.unit~=unit then
  local model=record.model
  record.guid,record.unit,record.loaded=guid,unit,nil
  if preview then positionPreview(record,preview)end
  model:ClearModel()
  model:Show()
  local loaded=model:SetUnit(unit)
  -- Wrath's SetUnit can return nil even when it populated the viewport.
  if loaded==false or loaded==0 or playerTarget and not hasTargetModel(model)or auction and not hasModelFile(model)then
   concealModel(record);return false
  end
  if not restoreCamera(model)then concealModel(record);return false end
  record.loaded=true
 end
 presentModel(record,preview)
 return record.loaded
end
function Class.Preview(frame,settings,icon,force)
 local active=animated(settings.animatedPortraits,frame.unit)and not icon
 local result
 if active and frame:IsVisible()then
  local unit=yes(UnitExists(frame.unit))and frame.unit or 'player'
  result=showModel(frame,frame,frame.portrait,unit,force)
 else hideModel(models[frame])end
 local record=models[frame]
 if record then record.previewSettings=active and settings or nil end
 return result
end
function Class.RefreshOpacity(frame)
 local record=frame==PlayerFrame and models.player or frame==TargetFrame and models.target
 if record and record.loaded then presentModel(record)end
end
local classHooked
local function portraitFrame(unit)
 if unit=='player'then return PlayerFrame,PlayerPortrait or PlayerFrame and PlayerFrame.portrait end
 return TargetFrame,TargetFramePortrait or TargetFrame and TargetFrame.portrait
end
local function releasePortrait(unit,restoreTexture)
 local record=portraits[unit];if not record then return end
 portraits[unit]=nil
 local texture=record.texture
 texture:SetTexCoord(unpack(record.coords))
 if restoreTexture and texture:GetTexture()==atlas then SetPortraitTexture(texture,unit)end
end
function Class.BeforeAura()
 hideModel(models.player)
 releasePortrait('player',not SetPortraitToTexture)
end
function Class.Paint(texture,unit)
 local cell=UnitIsPlayer and yes(UnitIsPlayer(unit))and cells[select(2,UnitClass(unit))]
 if not cell then return false end
 local x,y=(cell%4)/4,math.floor(cell/4)/4
 texture:SetTexture(atlas);texture:SetTexCoord(x,x+.25,y,y+.25)
 return true
end
local watchingTarget,watchElapsed
local function watchTarget(_,elapsed)
 watchElapsed=watchElapsed+elapsed
 if watchElapsed<.5 then return end
 local waited=watchElapsed;watchElapsed=0
 local record=models.target
 if not record or not record.texture or UnitGUID('target')~=record.guid then
  Class.Update('target');return
 end
 local visible=yes(UnitIsVisible('target'))
 local lost=record.loaded and not hasTargetModel(record.model)
 if lost then
  record.loaded=nil
  concealModel(record)
 end
 if visible~=record.visible then
  Class.Update('target',visible and not record.loaded)
 elseif visible and not record.loaded then
  -- Visible models may arrive after the portrait event. Back off between attempts.
  record.retryIn=record.retryIn-waited
  if record.retryIn<=0 then
   record.retryDelay=math.min(record.retryDelay*2,4)
   record.retryIn=record.retryDelay
   Class.Update('target',true)
  end
 elseif lost then
  Class.Update('target')
 end
end
function Class.Update(unit,force)
 local toggled=unit=='player'and Class.player or unit=='target'and Class.target
 local aura=unit=='player'and P.portrait
 if aura and aura.auraTexture then hideModel(models.player);return end
 local frame,texture=portraitFrame(unit)
 local loaded
 if animated(Class.mode,unit)and not (unit=='player'and vehicle())then
  releasePortrait(unit,true)
  loaded=showModel(unit,frame,texture,unit,force)
 else hideModel(models[unit])end
 local modelRecord=unit=='target'and models.target
 local playerTarget=modelRecord and modelRecord.texture and targetPlayer(unit)
 -- A player can leave render range without a portrait event.
 local watch=playerTarget or false
 if unit=='target'and modelEvents and watchingTarget~=watch then
  watchingTarget,watchElapsed=watch,0
  modelEvents:SetScript('OnUpdate',watch and watchTarget or nil)
 end
 if loaded then return end
 -- Leave the native portrait in place when it is available. A class icon
 -- still identifies the player if the client supplies neither portrait.
 local useClass=toggled or playerTarget and not texture:GetTexture()
 local class=useClass and not(unit=='player'and vehicle())and yes(UnitIsPlayer(unit))and select(2,UnitClass(unit))
 local cell=cells[class]
 if not texture or cell==nil then releasePortrait(unit,true);return end
 local record=portraits[unit]
 if record and record.texture~=texture then releasePortrait(unit,true);record=nil end
 if not record then
  record={texture=texture,coords={texture:GetTexCoord()}};portraits[unit]=record
 end
 if record.cell~=cell or texture:GetTexture()~=atlas then
  local x,y=(cell%4)/4,math.floor(cell/4)/4
  texture:SetTexture(atlas);texture:SetTexCoord(x,x+.25,y,y+.25)
  record.cell=cell
 end
end
local auctionFrame,auctionOpen,auctionGUID,auctionLoaderHooked
local function closeAuctionPortrait()
 auctionOpen,auctionGUID=nil,nil
 hideModel(models.auction)
end
local function updateAuctionPortrait(force)
 if not auctionGUID or not animated(Class.mode,'target')or not auctionFrame:IsVisible()
  or UnitGUID('npc')~=auctionGUID or yes(UnitIsPlayer('npc'))then
  hideModel(models.auction);return
 end
 local record=models.auction
 if record and record.loaded and not hasModelFile(record.model)then hideModel(record)end
 showModel('auction',auctionFrame,AuctionPortraitTexture,'npc',force)
end
local function hookAuctionPortrait()
 if auctionFrame or not AuctionFrame or not AuctionPortraitTexture or not AuctionFrame_Show then return end
 auctionFrame=AuctionFrame
 auctionFrame:HookScript('OnHide',closeAuctionPortrait)
 -- UIParent calls this for AUCTION_HOUSE_SHOW after loading Blizzard_AuctionUI.
 -- Capture the same interaction token Blizzard uses to paint the portrait.
 hooksecurefunc('AuctionFrame_Show',function()
  if not auctionOpen and auctionFrame:IsVisible()then
   auctionOpen=true
   if not yes(UnitIsPlayer('npc'))then auctionGUID=UnitGUID('npc')end
  end
  updateAuctionPortrait()
 end)
end
function Class.Apply()
 local enabled=E.ModuleEnabled('playerframe')
 local settings=E.Settings('playerframe')
 Class.player=enabled and settings.playerClassPortrait==true
 Class.target=enabled and settings.targetClassPortrait==true
 Class.mode=enabled and settings.animatedPortraits or 1
 if hooksecurefunc then
  hookAuctionPortrait()
  if not auctionFrame and AuctionFrame_LoadUI and not auctionLoaderHooked then
   hooksecurefunc('AuctionFrame_LoadUI',hookAuctionPortrait)
   auctionLoaderHooked=true
  end
 end
 Class.effects=animated(Class.mode,'player')and settings.portraitEffects~=false
 if not Class.effects and models.player and models.player.fx then finishEffect(models.player.fx)end
 local active=animated(Class.mode,'player')or animated(Class.mode,'target')
 if active and not modelEvents then
  modelEvents=CreateFrame('Frame')
  modelEvents:SetScript('OnEvent',function(_,event,unit)
   if event=='PLAYER_ENTERING_WORLD'then
    closeAuctionPortrait()
    if Class.effects then seedState()end
    Class.Update('player',true);Class.Update('target',true)
   elseif event=='PLAYER_TARGET_CHANGED'then
    Class.Update('target');updateAuctionPortrait()
   elseif event=='AUCTION_HOUSE_CLOSED'then closeAuctionPortrait()
   elseif event=='GOSSIP_SHOW'then updateAuctionPortrait()
   elseif event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE'or event=='UNIT_CONNECTION'then
    if unit=='player'or unit=='target'then Class.Update(unit)end
    if unit=='npc'then updateAuctionPortrait()end
   elseif Class.effects and transition(event,unit)then return
   elseif event=='UPDATE_SHAPESHIFT_FORM'then Class.Update('player',true)
   else
    if (unit=='player'or unit=='target')and animated(Class.mode,unit)then Class.Update(unit,true)end
    if auctionGUID and unit and (unit=='npc'or UnitGUID(unit)==auctionGUID)then updateAuctionPortrait(true)end
   end
  end)
 end
 if modelEvents then
  modelEvents:UnregisterAllEvents()
  if active then
   modelEvents:RegisterEvent('PLAYER_ENTERING_WORLD')
   modelEvents:RegisterEvent('UNIT_MODEL_CHANGED')
   modelEvents:RegisterEvent('UNIT_PORTRAIT_UPDATE')
   modelEvents:RegisterEvent('UNIT_CONNECTION')
   if animated(Class.mode,'player')then
    modelEvents:RegisterEvent('UPDATE_SHAPESHIFT_FORM')
    modelEvents:RegisterEvent('UNIT_ENTERED_VEHICLE');modelEvents:RegisterEvent('UNIT_EXITED_VEHICLE')
   end
   if Class.effects then
    seedState()
    modelEvents:RegisterEvent('UPDATE_STEALTH');modelEvents:RegisterEvent('PLAYER_REGEN_DISABLED')
    modelEvents:RegisterEvent('UNIT_HEALTH');modelEvents:RegisterEvent('UNIT_MANA')
   end
   if animated(Class.mode,'target')then
    modelEvents:RegisterEvent('PLAYER_TARGET_CHANGED')
    modelEvents:RegisterEvent('AUCTION_HOUSE_CLOSED');modelEvents:RegisterEvent('GOSSIP_SHOW')
   end
  end
 end
 if (active or Class.player or Class.target)and not classHooked and UnitFramePortrait_Update then
  hooksecurefunc('UnitFramePortrait_Update',function(frame)
   if frame==PlayerFrame then
    local aura=P.portrait
    if aura and aura.nativeArtwork and aura.auraTexture then SetPortraitToTexture(aura.anchor,aura.auraTexture)
    else Class.Update('player')end
   elseif frame==TargetFrame then Class.Update('target')end
  end)
  classHooked=true
 end
 Class.Update('player');Class.Update('target')
 updateAuctionPortrait()
end

local Range={};P.TargetRange=Range
do
local target,book='target',BOOKTYPE_SPELL or'spell'
local interval,unknown=.2,'?'
local defaultColor={.82,.93,1,1}
local circleArt=[[Interface\Minimap\UI-Minimap-Background]]
local interactIndexes={3,2,4}
-- Approximate 3.3.5 interaction thresholds vary with the player's race.
local interactRanges={8,9,28}
local raceRanges={Tauren={6,7,25},Scourge={7,8,27}}
local spellEvents={SPELLS_CHANGED=true,LEARNED_SPELL_IN_TAB=true,PLAYER_TALENT_UPDATE=true,
 ACTIVE_TALENT_GROUP_CHANGED=true,GLYPH_ADDED=true,GLYPH_REMOVED=true,GLYPH_UPDATED=true,
 UPDATE_SHAPESHIFT_FORM=true,PLAYER_EQUIPMENT_CHANGED=true}
local targetEvents={'PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','UNIT_FACTION','UNIT_FLAGS'}
local driver,spellChecks,thresholds

-- Resolve localized spell names once per spellbook change, including learned
-- melee abilities whose database range is zero. The latter only inform color.
local choices={
 WARRIOR={100,20252,78,1715,355},ROGUE={1833,6770,1776,1752,53},
 DRUID={16979,49376,1082,6807,5176,8921},HUNTER={75,3044,2973},
 PALADIN={20271,35395,879},SHAMAN={403,8042,17364},MAGE={116,133},
 PRIEST={585,589,8092},WARLOCK={686,172},DEATHKNIGHT={49576,45477,49998},
}
local heals={DRUID={774,5185},PRIEST={2061,2050},PALADIN={19750,635},SHAMAN={8004,331}}
local function learnChecks(checks,learned)
 local class=UnitClass and select(2,UnitClass('player'))
 checks.class=class
 for _,list in ipairs({choices[class]or {},heals[class]or {}})do
  for _,id in ipairs(list)do
   local name=GetSpellInfo(id)
   if name then checks[id]=learned[name]end
  end
 end
end
local function preferred(checks,reaction)
 local class=checks.class
 if reaction=='friendly'then
  local spells=heals[class]
  if spells then return checks[spells[1]]or checks[spells[2]]end
 elseif class=='WARRIOR'then
  local stance=GetShapeshiftForm and GetShapeshiftForm()
  if stance==3 then return checks[20252]or checks[1715]end
  if stance==2 then return checks[355]or checks[1715]end
  return checks[100]or checks[1715]or checks[78]
 elseif class=='DRUID'then
  local power=UnitPowerType('player')
  if power==1 then return checks[16979]or checks[6807]end
  if power==3 then return checks[49376]or checks[1082]end
  return checks[5176]or checks[8921]
 elseif class=='ROGUE'then
  if IsStealthed and yes(IsStealthed())then return checks[1833]or checks[1776]or checks[6770]or checks[1752]end
  return checks[1776]or checks[1752]or checks[53]
 elseif class=='SHAMAN'and checks[17364]then return checks[17364]
 elseif class=='DEATHKNIGHT'and checks[49576]then return checks[49576]
 else
  local list=choices[class]
  if list then return checks[list[1]]or checks[list[2]]or checks[list[3]]end
 end
end
local colors={hit={.32,1,.35},miss={1,.29,.23},close={1,.72,.18},dim={.65,.65,.65}}
local function collectSpells()
 local checks={friendly={},hostile={}}
 if not (GetNumSpellTabs and GetSpellTabInfo and GetSpellLink and GetSpellInfo and IsSpellInRange)then return checks end
 local learned={}
 for tab=1,GetNumSpellTabs()do
  local _,_,offset,count=GetSpellTabInfo(tab)
  for slot=offset+1,offset+count do
   if not IsPassiveSpell or not yes(IsPassiveSpell(slot,book))then
    local link=GetSpellLink(slot,book)
    local id=link and tonumber(link:match('spell:(%d+)'))
    if id then
     -- The 3.3.5 return list includes cost, funnel and power type.
     local name,_,_,_,_,_,_,minimum,maximum=GetSpellInfo(id)
     if name and type(minimum)=='number'and type(maximum)=='number'and minimum>=0 and maximum>=minimum then
      learned[name]={slot=slot,minimum=minimum,maximum=maximum}
     end
    end
   end
  end
 end
 learnChecks(checks,learned)
 for _,spell in pairs(learned)do
  if spell.maximum>spell.minimum then
  local helpful=IsHelpfulSpell and yes(IsHelpfulSpell(spell.slot,book))
  local harmful=IsHarmfulSpell and yes(IsHarmfulSpell(spell.slot,book))
  if helpful or not harmful then table.insert(checks.friendly,spell)end
  if harmful or not helpful then table.insert(checks.hostile,spell)end
  end
 end
 local function compare(a,b)
  if a.maximum~=b.maximum then return a.maximum<b.maximum end
  if a.minimum~=b.minimum then return a.minimum>b.minimum end
  return a.slot>b.slot
 end
 table.sort(checks.friendly,compare);table.sort(checks.hostile,compare)
 return checks
end

local function estimate()
 if UnitIsVisible and not yes(UnitIsVisible(target)) or UnitIsDeadOrGhost and yes(UnitIsDeadOrGhost(target))
  or UnitIsUnit and yes(UnitIsUnit('player',target)) then return end
 local reaction
 if UnitCanAttack and yes(UnitCanAttack('player',target))then reaction='hostile'
 elseif UnitCanAssist and yes(UnitCanAssist('player',target))then reaction='friendly'end
 local lower,upper,probe,resultForProbe,checked
 if reaction then
  spellChecks=spellChecks or collectSpells()
  probe=preferred(spellChecks,reaction)
  for _,spell in ipairs(spellChecks[reaction])do
   if not lower or spell.maximum>lower then
    local result=IsSpellInRange(spell.slot,book,target)
    if spell==probe then resultForProbe,checked=result,true end
    if yes(result)then
     if spell.minimum>0 and (not lower or spell.minimum>lower)then lower=spell.minimum end
     upper=spell.maximum;break
    -- A failed check can extend the lower bound only outside its dead zone.
    elseif (result==0 or result==false)and (spell.minimum==0 or lower and lower>=spell.minimum)then
     lower=spell.maximum
    end
   end
  end
 end
 -- Refine only thresholds inside the spell bounds. An interaction uses a
 -- different distance check and can disagree with a spell near the edge.
 if CheckInteractDistance then
  for i,distance in ipairs(thresholds)do
   if (not lower or distance>lower)and (not upper or distance<upper)then
    if yes(CheckInteractDistance(target,interactIndexes[i]))then upper=distance;break end
    lower=distance
   end
  end
 end
 local color
 if probe then
  if not checked then resultForProbe=IsSpellInRange(probe.slot,book,target)end
  if yes(resultForProbe)then
   color='hit'
   if probe.maximum>0 and (not upper or probe.maximum<upper)then upper=probe.maximum end
   if probe.minimum>0 and (not lower or lower<probe.minimum)then lower=probe.minimum end
   if lower and upper and lower>=upper then lower=nil end
  elseif resultForProbe==0 or resultForProbe==false then
   color=probe.minimum>0 and upper and upper<=probe.minimum and 'close'or 'miss'
  end
 end
 if reaction=='friendly'and E.GroupFrames and E.GroupFrames.TargetFadeRange then
  local limit,inside=E.GroupFrames.TargetFadeRange()
  if limit and inside==false then
   color='dim'
   if limit==40 and (not upper or upper>40)then lower=math.max(lower or 0,40)end
  elseif limit and inside then
   if limit==40 and (not lower or lower<40)then upper=math.min(upper or 40,40)end
   color=color or 'hit'
  end
 end
 return lower,upper,color
end

local function formatRange(lower,upper,compact)
 if compact then
  if upper then return tostring(math.ceil(upper)),-1 end
  if lower then return tostring(math.floor(lower)),1 end
  return unknown
 end
 if lower and upper then return ('%d–%d'):format(math.floor(lower),math.ceil(upper))end
 if upper then return ('≤%d'):format(math.ceil(upper))end
 if lower then return ('>%d'):format(math.floor(lower))end
 return unknown
end

local function fitNumerals(badge)
 local label,diameter=badge.label,badge.diameter
 local compact=diameter<28
 local size=math.floor(diameter*(compact and .51 or .45))
 C.Font(label,size,'OUTLINE')
 local width=label:GetStringWidth()
 local height=label.GetStringHeight and label:GetStringHeight()or size
 local diagonal=math.sqrt(width*width+height*height)
 local available=diameter-(diameter<28 and 2 or 6)
 if diagonal>available then
  C.Font(label,math.max(1,math.floor(size*available/diagonal)),'OUTLINE')
 end
end

-- Draw the bound independently of the font so it never shifts the digits.
local function updateBound(badge,direction)
 if badge.direction==direction then return end
 badge.direction=direction
 for i,line in ipairs(badge.arrow)do
  if direction then
   line:ClearAllPoints()
   line:SetPoint('CENTER',badge,'CENTER',0,direction*(math.floor(badge.diameter*.4)-i+1))
   line:Show()
  else line:Hide()end
 end
end

local function layoutBadge(host,settings,live,portrait)
 local badge=host.rangeBadge
 if not badge then
  badge=CreateFrame('Frame',nil,host);host.rangeBadge=badge
  badge:EnableMouse(false);badge:Hide()
  if live then badge:SetClampedToScreen(true)end
  local disk=badge:CreateTexture(nil,'BACKGROUND');badge.disk=disk
  disk:SetAllPoints(badge);disk:SetTexture(circleArt);disk:SetVertexColor(.08,.12,.16,.94)
  local rim=badge:CreateTexture(nil,'ARTWORK');badge.rim=rim
  rim:SetTexture([[Interface\Minimap\MiniMap-TrackingBorder]]);rim:SetTexCoord(0,40/64,0,40/64)
  rim:SetPoint('CENTER',badge,'CENTER',0,0)
  local label=badge:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');badge.label=label
  label:SetPoint('CENTER',badge,'CENTER',0,1);label:SetWordWrap(false)
  badge.arrow={}
  for i=1,3 do
   local line=badge:CreateTexture(nil,'OVERLAY')
   line:SetTexture(1,.87,.5,1);line:SetSize(2*i-1,1);line:Hide()
   badge.arrow[i]=line
  end
  label:SetJustifyH('CENTER');label:SetJustifyV('MIDDLE')
 end
 local diameter=math.max(20,math.min(44,tonumber(settings.targetRangeSize)or 25))
 local fontPath=E.GetUIFontPath and E.GetUIFontPath()
 if badge.diameter~=diameter or badge.fontPath~=fontPath then
  badge.diameter,badge.fontPath=diameter,fontPath
  badge:SetSize(diameter,diameter)
  badge.rim:SetSize(diameter*1.28,diameter*1.28)
  if badge.direction then
   local dir=badge.direction;badge.direction=nil;updateBound(badge,dir)
  end
  if badge.value then fitNumerals(badge)end
 end
 local x,y=settings.targetRangeX or 0,settings.targetRangeY or 0
 if badge.x~=x or badge.y~=y or badge.portrait~=portrait or badge.stormReanchor then
  badge:ClearAllPoints()
  if portrait then badge:SetPoint('CENTER',portrait,'TOPRIGHT',x-29,y+4)
  else badge:SetPoint('CENTER',host,'TOPRIGHT',x-71,y-8)end
  badge.x,badge.y,badge.portrait,badge.stormReanchor=x,y,portrait,nil
 end
 local r,g,b,a=C.Color(settings.targetRangeColor,defaultColor)
 badge.base={r,g,b,a}
 if badge.r~=r or badge.g~=g or badge.b~=b or badge.a~=a then
  badge.label:SetTextColor(r,g,b,a);badge.r,badge.g,badge.b,badge.a=r,g,b,a
 end
end

local function paintBadge(host,value,state,direction)
 local badge=host.rangeBadge
 if not badge then return end
 local c=colors[state]or badge.base
 if badge.r~=c[1]or badge.g~=c[2]or badge.b~=c[3]then
  badge.r,badge.g,badge.b=c[1],c[2],c[3]
  badge.label:SetTextColor(badge.r,badge.g,badge.b,badge.a)
 end
 updateBound(badge,direction)
 if badge.value==value then return end
 badge.value=value
 if value then
  badge.label:SetText(value);badge:Show();fitNumerals(badge)
 else badge:Hide()end
end

local function refreshBadge(frame)
 local lower,upper,state=estimate()
 frame.rangeState=state
 if frame.lower~=lower or frame.upper~=upper or not frame.reading then
  frame.lower,frame.upper=lower,upper
  frame.reading,frame.direction=formatRange(lower,upper,frame.rangeBadge.diameter<28)
 end
 paintBadge(frame,(frame.reading~=unknown or frame.showUnknown)and frame.reading or nil,state,frame.direction)
end

local function stopPolling(frame)
 frame:SetScript('OnUpdate',nil)
 frame.reading=nil
 paintBadge(frame,nil)
end
local function tick(frame,dt)
 frame.elapsed=frame.elapsed+dt
 if frame.elapsed<interval then return end
 frame.elapsed=0
 if not yes(UnitExists(target))then stopPolling(frame);return end
 refreshBadge(frame)
end
local function startPolling(frame)
 if not yes(frame:IsVisible())or not yes(UnitExists(target))then stopPolling(frame);return end
 frame.elapsed=0
 frame:SetScript('OnUpdate',tick)
 refreshBadge(frame)
end

function Range.Apply()
 local settings=E.Settings('playerframe')
 if Range.editing or not (TargetFrame and E.ModuleEnabled('playerframe')and settings.targetRange==true)then
  if driver and driver:IsShown()then
   driver:UnregisterAllEvents();driver:Hide();spellChecks=nil
  end
  return
 end
 if not driver then
  driver=CreateFrame('Frame',nil,TargetFrame);driver:Hide();driver:SetAllPoints(TargetFrame)
  -- Expanded health draws its own rim above the native health bar.
  driver:SetFrameLevel(TargetFrame:GetFrameLevel()+80)
  driver:SetScript('OnShow',startPolling);driver:SetScript('OnHide',stopPolling)
  driver:SetScript('OnEvent',function(frame,event,unit)
   if spellEvents[event]then spellChecks=nil;return end
   if event=='PLAYER_ENTERING_WORLD'then spellChecks=nil
   elseif (event=='UNIT_FACTION'or event=='UNIT_FLAGS')and unit~=target and unit~='player'then return end
   startPolling(frame)
  end)
 end
 local top=math.max(TargetFrame:GetFrameLevel()+80,
  TargetFrameTextureFrame and TargetFrameTextureFrame:GetFrameLevel()+2 or 0,
  TargetFrameHealthBar and TargetFrameHealthBar:GetFrameLevel()+24 or 0)
 if driver:GetFrameLevel()~=top then driver:SetFrameLevel(top)end
 layoutBadge(driver,settings,true,TargetFramePortrait or TargetFrame.portrait)
 driver.rangeBadge:SetFrameLevel(top+1)
 driver.showUnknown=settings.targetRangeHideUnknown==false
 if not driver:IsShown()then
  local race=UnitRace and select(2,UnitRace('player'))
  thresholds=raceRanges[race]or interactRanges
  for event in pairs(spellEvents)do driver:RegisterEvent(event)end
  for _,event in ipairs(targetEvents)do driver:RegisterEvent(event)end
  driver:Show()
 else
  driver.reading,driver.direction=formatRange(driver.lower,driver.upper,driver.rangeBadge.diameter<28)
  paintBadge(driver,(driver.reading~=unknown or driver.showUnknown)and driver.reading or nil,driver.rangeState,driver.direction)
 end
end

function Range.Move(cfg,dx,dy,factor,scale)
 local function clamp(n,lo,hi)return math.max(lo,math.min(hi,math.floor(n+.5)))end
 cfg.targetRangeX=clamp((cfg.targetRangeX or 0)+dx/scale,-100,100)
 cfg.targetRangeY=clamp((cfg.targetRangeY or 0)+dy/scale,-50,50)
 cfg.targetRangeSize=clamp((cfg.targetRangeSize or 25)*factor,20,44)
end
function Range.SetEditing(value)
 if Range.editing==value then return end
 Range.editing=value
 if driver then
  Range.Apply()
 end
end
function Range.Preview(host,settings,portrait)
 if settings.targetRange==true then
  layoutBadge(host,settings,false,portrait)
  local value,direction=formatRange(28,40,host.rangeBadge.diameter<28)
  paintBadge(host,value,'hit',direction)
  return host.rangeBadge
 else paintBadge(host,nil)end
end
end

local actionGroups={}
local legacyBars={main=true,bottomLeft=true,bottomRight=true,right=true,right2=true,stance=true,pet=true}
local records,gryphons,hoverSources={},{},{}
local transitions={}
local active,opacity,noHover={},{},{}
local fades={};P.Presentation=fades
function fades.SetActionGroups(groups)actionGroups=groups end
local function getInterface(key,default)return C.Get('interface',key,default)end
local function alphaPercent(value)
 return math.max(0,math.min(1,(tonumber(value)or 35)/100))
end
function fades.ActionBarOutsideCombatOpacity(id,get)
 get=get or getInterface
 local value=tonumber(get('actionBarOutsideCombatOpacity.'..id))
 if value then return math.max(0,math.min(100,value))end
 if yes(get('actionBarCombatOnly.'..id))then return 0 end
 local bars=get('actionBarFade')
 local legacyFade
 if type(bars)=='table'then legacyFade=yes(bars[id])
 else legacyFade=legacyBars[id]and yes(get('actionBarsFadeOutOfCombat'))end
 if legacyFade then
  return math.max(10,alphaPercent(get('actionBarFadeOpacity.'..id,get('actionBarsFadeOpacity')))*100)
 end
 return 100
end
local driver,pending
local function writeAlpha(record,value)
 local widget=record.widget
 local current=widget:GetAlpha()
 -- Track external alpha edits as the new baseline, including mover changes.
 if current~=record.last then record.base=current end
 local desired=record.base*(record.inheritsFade and 1 or value)*(record.layoutAlpha or 1)
 if math.abs(current-desired)>.001 or desired==0 and current~=0 then
  widget:SetAlpha(desired);current=widget:GetAlpha()
  Class.RefreshOpacity(widget)
 end
 record.last=current
end
local function releaseAlpha(record)
 if record.last and record.widget:GetAlpha()==record.last then
  record.widget:SetAlpha(record.base)
  Class.RefreshOpacity(record.widget)
 end
 record.base,record.last=nil,nil
end
local function isCombat()
 return UnitAffectingCombat and yes(UnitAffectingCombat('player'))or InCombatLockdown()
end
local function hoverMode()
 local focused=GetMouseFocus and GetMouseFocus()
 while focused do
  local record=records[focused]
  local mode=record and record.mode or hoverSources[focused]
  if mode and active[mode]then return mode end
  focused=focused.GetParent and focused:GetParent()
 end
end
local function animate(_,dt)
 if pending or reducedMotion()then fades.Refresh(false)end
 for record in pairs(transitions)do
  record.elapsed=record.elapsed+dt
  local t=math.min(1,record.elapsed/.18)
  if t==1 then record.progress=record.goal
  else record.progress=record.origin+(record.goal-record.origin)*t*t*(3-2*t)end
  writeAlpha(record,record.progress)
  if t==1 then transitions[record]=nil end
 end
 if not next(transitions) and not pending then driver:SetScript('OnUpdate',nil)end
end
local function wake()
 if driver and not driver:GetScript('OnUpdate')then driver:SetScript('OnUpdate',animate)end
end
local function hoverChanged(widget)
 local record=records[widget]
 local mode=record and record.mode or hoverSources[widget]
 if mode and active[mode]and not noHover[mode]then pending=true;wake()end
end
function fades.TrackHover(widget,mode)
 if hoverSources[widget]then return end
 hoverSources[widget]=mode
 widget:HookScript('OnEnter',hoverChanged);widget:HookScript('OnLeave',hoverChanged)
end
local function register(widget,mode)
 if not widget or records[widget]then return end
 records[widget]={widget=widget,mode=mode,progress=1,goal=1}
 widget:HookScript('OnEnter',hoverChanged);widget:HookScript('OnLeave',hoverChanged)
end
function fades.TrackActionWidget(widget,mode)
 register(widget,mode)
end
function fades.Refresh(fromSettings)
 pending=false
 if not driver then return end
 local fight,vehicleActive=isCombat(),vehicle()
 local hovered=not fight and not vehicleActive and hoverMode()
 local binding=StormUIQuickBinding and StormUIQuickBinding:IsShown()
 local snap=reducedMotion()
 for _,record in pairs(records)do
  local mode=record.mode
  local bar=mode~='player'and mode~='target'
  local hidden=bar and opacity[mode]==0
  if active[mode]and (not vehicleActive or hidden)then
   local urgent=mode=='player'and P.CombatGlow and P.CombatGlow.lowActive
   local editing=bar and (binding or I.IsActionBarEditing and I.IsActionBarEditing(mode))
   local goal
   if fight or urgent or editing then goal=1
   elseif hovered==mode and not noHover[mode]then goal=1
   else goal=opacity[mode]end
   if record.goal~=goal then
    record.goal,record.origin,record.elapsed=goal,record.progress,0
   end
   if snap or urgent or editing then record.progress=goal end
   if fromSettings or snap or urgent or editing then writeAlpha(record,record.progress)end
   transitions[record]=record.progress~=goal and true or nil
  else
   transitions[record]=nil;record.progress,record.goal=1,1
   if record.layoutAlpha then writeAlpha(record,1)
   elseif record.last then releaseAlpha(record)end
  end
 end
 if next(transitions)then wake()
 elseif driver:GetScript('OnUpdate')then driver:SetScript('OnUpdate',nil)end
end
function P.RefreshPresentationMotion()
 Class.Apply()
 fades.Refresh(false)
end
function fades.SetLayoutAlpha(widget,mode,alpha,inheritsFade)
 if alpha~=nil then register(widget,mode)end
 local record=records[widget]
 if not record then return end
 record.layoutAlpha=alpha
 record.inheritsFade=inheritsFade
 if alpha==nil and not active[mode]then releaseAlpha(record)
 else writeAlpha(record,active[mode]and record.progress or 1)end
end
local events={'PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','PLAYER_TARGET_CHANGED',
 'UNIT_ENTERED_VEHICLE','UNIT_EXITED_VEHICLE'}
local endCaps={'MainMenuBarLeftEndCap','MainMenuBarRightEndCap'}
local editingActionArt
local function updateDecorations(hide)
 for _,name in ipairs(endCaps)do
  local texture=_G[name]
  if hide and texture then
   local record=gryphons[name]
   if not record or record.widget~=texture then
    if record then releaseAlpha(record)end
    record={widget=texture};gryphons[name]=record
   end
   writeAlpha(record,0)
  elseif gryphons[name]then releaseAlpha(gryphons[name]);gryphons[name]=nil end
 end
end
function fades.SetActionArtHidden(hidden)
 if editingActionArt==hidden then return end
 editingActionArt=hidden
 updateDecorations(hidden or (E.ModuleEnabled('interface')and E.Settings('interface').hideGryphons==true))
end
local function applyFades(actionBarsOnly)
 local interface=E.Settings('interface')
 local interfaceOn,barsOn=E.ModuleEnabled('interface'),E.ModuleEnabled('actionBars')
 if not actionBarsOnly then
  local unitSettings,unitsOn=E.Settings('playerframe'),E.ModuleEnabled('playerframe')
  active.player=unitsOn and unitSettings.playerFadeOutOfCombat==true
  active.target=unitsOn and unitSettings.targetFadeOutOfCombat==true
  opacity.player=alphaPercent(unitSettings.unitFadeOpacity);opacity.target=opacity.player
 end
 local anyBar=false
 for _,group in ipairs(actionGroups)do
  local id=group.id
  opacity[id]=fades.ActionBarOutsideCombatOpacity(id)/100
  noHover[id]=opacity[id]==0 or getInterface('actionBarFadeHover.'..id,true)==false
  local enabled=barsOn and opacity[id]<1
  active[id]=enabled
  anyBar=anyBar or enabled
 end
 local hide=interfaceOn and (interface.hideGryphons==true or editingActionArt)
 local use=active.player or active.target or anyBar or hide or Class.player
 if use and not driver then
  driver=CreateFrame('Frame')
  driver:SetScript('OnEvent',function(_,event,unit)
   if unit and (event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE')and unit~='player'then return end
   if event=='PLAYER_ENTERING_WORLD'then fades.Apply()
   else
    if event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE'then
     Class.Update('player')
     if P.CombatGlow then P.CombatGlow.Apply()end
    end
    fades.Refresh(true)
   end
  end)
 end
 if use and not fades.listening then
  for _,event in ipairs(events)do driver:RegisterEvent(event)end
  fades.listening=true
 elseif not use and fades.listening then
  driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil);fades.listening=nil
 end
 if active.player then register(PlayerFrame,'player')end
 if active.target then register(TargetFrame,'target')end
 for _,group in ipairs(actionGroups)do
  if active[group.id]then
   if group.names then
    for _,name in ipairs(group.names)do register(_G[name],group.id)end
   else
    for index=1,group.count do
     register(_G[group.prefix..index],group.id)
     if group.other then register(_G[group.other..index],group.id)end
    end
   end
  end
 end
 if hide or next(gryphons)then updateDecorations(hide)end
 fades.Refresh(true)
end
function fades.Apply()
 applyFades()
end
if I.RegisterSurfaceApply then I.RegisterSurfaceApply('actionBars',function()applyFades(true)end)end
local applyPlayer=P.ApplySettings
P.ApplySettings=function(...)
 local first,second=applyPlayer(...)
 Class.Apply();Range.Apply();fades.Apply()
 return first,second
end
local applyInterface=I.ApplySettings
I.ApplySettings=function(...)
 local first,second=applyInterface(...)
 fades.Apply()
 return first,second
end
local interfaceDefaults={actionBarsFadeOpacity=35,hideGryphons=false}
if E.Profiles then E.Profiles.RegisterDefaults('interface',interfaceDefaults)end
local sections=C.schemas.interface.sections
sections[#sections+1]={id='action_bars',title='Action bars',fields={
 {key='hideGryphons',label='Hide action bar gryphons',type='toggle',default=false,
  tooltip='Hide the two decorations at the ends of the main action bar, including alternate faction artwork.'},
}}
end


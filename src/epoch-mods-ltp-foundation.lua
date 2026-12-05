-- Per-feature settings and reset baselines. All SavedVariables writes happen
-- inside WoW, after its loader has supplied the actual account/character data.
do
local E=EpochModsStormscion
local M={definitions={},claimed=false}
E.FeatureSettings=M
E.LTPMigration=M -- Keep the legacy import entry point for older installations.
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function missing(t,b)for k,v in pairs(b)do if t[k]==nil then t[k]=clone(v)elseif type(v)=='table'and type(t[k])=='table'then missing(t[k],v)end end end
local function store()
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 local d=EpochModsStormscionDB
 d.ltpMigration=d.ltpMigration or{version=1,baselines={},frames={}}
 d.ltpMigration.baselines=d.ltpMigration.baselines or{}
 d.ltpMigration.frames=d.ltpMigration.frames or{}
 return d.ltpMigration
end
local function character()return(UnitName('player')or'?')..' - '..(GetRealmName()or'?')end
function M.Source()return store().source or{}end
function M.On(source,key,fallback)if source[key]==nil then return fallback or false end;return source[key]=='On'or source[key]==true end
function M.Register(module,key,make)M.definitions[module..'.'..key]={module=module,key=key,make=make}end
local conservativeBaselines={}
local function baseline(module,key,settings)
 local definition=M.definitions[module..'.'..key];assert(definition,'Unknown settings group')
 if settings._stormConservative then
  local id=module..'.'..key
  if not conservativeBaselines[id]then
   local value=clone(definition.make({}))
   local preset=E.ConservativeProfile(module)
   for k,v in pairs(preset[key]or{})do value[k]=clone(v)end
   conservativeBaselines[id]=value
  end
  return conservativeBaselines[id]
 end
 local saved=store();local who=character();saved.baselines[who]=saved.baselines[who]or{}
 local baselines=saved.baselines[who]
 if not baselines[module..'.'..key]then baselines[module..'.'..key]=clone(definition.make(M.Source()))end
 return baselines[module..'.'..key]
end
function M.Group(module,key)
 local settings=E.Settings(module);local defaults=baseline(module,key,settings)
 if type(settings[key])~='table'then settings[key]=clone(defaults)else missing(settings[key],defaults)end
 return settings[key]
end
function M.Reset(module,key)
 M.Group(module,key)
 local settings=E.Settings(module);settings[key]=clone(baseline(module,key,settings))
 if E.CPA and E.CPA.ApplyNow then
  local owner=module=='interface'and E.Interface and E.Interface.SettingsOwner and E.Interface.SettingsOwner(key)or module
  if InCombatLockdown and InCombatLockdown()and E.CPA.RequestApply then E.CPA.RequestApply(owner)else E.CPA.ApplyNow(owner)end
 end
 return true
end
function M.Initialize(module)for _,d in pairs(M.definitions)do if d.module==module then M.Group(module,d.key)end end end
function M.CanOwn()
 return M.claimed or not(IsAddOnLoaded and IsAddOnLoaded('Leatrix_Plus'))
end
function M.CanOwnFeature(claim)
 return not(IsAddOnLoaded and IsAddOnLoaded('Leatrix_Plus'))or M.claimed and M[claim]
end
local keys={'AutoSellJunk','AutoRepairGear','FasterLooting','ShowBagSearchBox','AutomateQuests','AutomateGossip','MaxCameraZoom','SetWeatherDensity'}
local chatKeys={'ClassColorsInChat','UnivGroupColor','MaxChatHstory','RestoreChatMessages','NoChatButtons','UnclampChat','UseEasyChatResizing','UseArrowKeysInChat','MoreFontSizes','AltClickInv'}
-- Read-only handoff: the accepted effective geometry already belongs to MA.
-- Do not import LTP's stale anchors or replace any native movement function.
function M.FrameMoverReady()
 if not(IsAddOnLoaded and IsAddOnLoaded('MoveAnything')and MovAny and type(MovAny.GetProfileName)=='function')then return false end
 local profile=MovAny:GetProfileName()
 local options=MoveAnything_CharacterSettings and MoveAnything_CharacterSettings[profile]
 local saved=store();local who=character();local capture=saved.frames[who]
 local accepted=saved.moverHandoff and saved.moverHandoff[who]
 for _,name in ipairs({'PlayerFrame','TargetFrame'})do
  local opt=options and options[name];local pos=opt and opt.pos
  if not opt or opt.disabled or opt.hidden or type(opt.scale)~='number'or opt.scale<=0 or type(pos)~='table'or not _G[pos[2]]or type(pos[4])~='number'or type(pos[5])~='number'then return false end
  if not accepted then
   local c=capture and capture[name]
   if not c or pos[1]~=c.point or pos[2]~=c.relativeFrame or pos[3]~=c.relativePoint or math.abs(opt.scale-c.scale)>.001 or math.abs(pos[4]-c.x)>.02 or math.abs(pos[5]-c.y)>.02 then return false end
  end
 end
 saved.moverHandoff=saved.moverHandoff or{}
 if not accepted then saved.moverHandoff[who]={owner='MoveAnything',profile=profile,verifiedCapture=true}end
 return true
end
function M.Claim(source,controls)
 local db=LeaPlusDB
 if type(db)~='table'then return false end
 local marker=db.EpochModsStage2
 local owned={};for _,key in ipairs(keys)do owned[#owned+1]=key end
 local chatReady=E.Chat and E.Chat.PreserveLegacyHistory and type(E.Chat.ImportLegacy)=='function'
 local minimapReady=E.Interface and E.Interface.MinimapReady and source.SquareMinimap~='On'and db.SquareMinimap~='On'
 M.minimapClaimed=minimapReady and true or false
 local tooltipsReady=E.Interface and E.Interface.TooltipsReady
 M.tooltipsClaimed=tooltipsReady and true or false
 local actionsReady=E.Interface and E.Interface.ActionsErrorsReady
 M.actionsErrorsClaimed=actionsReady and true or false
 local professionsReady=E.Interface and E.Interface.ProfessionsReady and not(IsAddOnLoaded and IsAddOnLoaded('ElvUI'))
 M.professionsClaimed=professionsReady and true or false
 local characterReady=E.Interface and E.Interface.CharacterReady and not(IsAddOnLoaded and(IsAddOnLoaded('ElvUI')or IsAddOnLoaded('CharacterStatsTBC')))
 M.characterClaimed=characterReady and true or false
 local framesReady=E.PlayerFrame and E.PlayerFrame.NativeAppearance and E.PlayerFrame.NativeAppearance.Ready and not(IsAddOnLoaded and IsAddOnLoaded('ElvUI'))
 M.framesClaimed=framesReady and true or false
 local moverReady=M.FrameMoverReady();M.moverDelegated=moverReady and true or false
 for _,key in ipairs({'ClassColFrames','NoHitIndicators','FrmEnabled'})do
  if (key=='FrmEnabled'and moverReady)or(key~='FrmEnabled'and framesReady)then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 -- User delegates auctions entirely to Auctionator; no duplicate host feature
 -- or changes to Auctionator preferences. Preserve the old source for rollback.
 local auctionDelegated=IsAddOnLoaded and IsAddOnLoaded('Auctionator')
 M.auctionDelegated=auctionDelegated and true or false
 if auctionDelegated then owned[#owned+1]='AhExtras'
 elseif marker and marker.original and marker.original.AhExtras~=nil then
  source.AhExtras=marker.original.AhExtras;db.AhExtras=marker.original.AhExtras;marker.original.AhExtras=nil
 end
 for _,key in ipairs({'DurabilityStatus','ShowVanityControls','EnhanceDressup'})do
  if characterReady then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 for _,key in ipairs({'EnhanceProfessions','EnhanceTrainers'})do
  if professionsReady then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 for _,key in ipairs({'HideKeybindText','HideMacroText','HideErrorMessages'})do
  if actionsReady then owned[#owned+1]=key
  elseif marker and marker.original and marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end
 end
 if tooltipsReady then owned[#owned+1]='TipModEnable'
 elseif marker and marker.original and marker.original.TipModEnable~=nil then
  source.TipModEnable=marker.original.TipModEnable;db.TipModEnable=marker.original.TipModEnable;marker.original.TipModEnable=nil
 end
 if minimapReady then owned[#owned+1]='MinimapModder'
 elseif marker and marker.original and marker.original.MinimapModder~=nil then
  source.MinimapModder=marker.original.MinimapModder;db.MinimapModder=marker.original.MinimapModder;marker.original.MinimapModder=nil
 end
 if chatReady then for _,key in ipairs(chatKeys)do owned[#owned+1]=key end
 elseif marker and marker.original then
  for _,key in ipairs(chatKeys)do if marker.original[key]~=nil then source[key]=marker.original[key];db[key]=marker.original[key];marker.original[key]=nil end end
 end
 if not marker then
  marker={version=1,original={}}
  for _,key in ipairs(owned)do marker.original[key]=source[key]or db[key]or'Off'end
  db.EpochModsStage2=marker
 end
 marker.original=marker.original or{}
 marker.version=(framesReady or moverReady)and 10 or auctionDelegated and 9 or characterReady and 8 or professionsReady and 7 or actionsReady and 6 or tooltipsReady and 5 or minimapReady and 4 or chatReady and 3 or 2
 for _,key in ipairs(owned)do if marker.original[key]==nil then marker.original[key]=source[key]or db[key]or'Off'end end
 local snapshot={}
 for key,value in pairs(db)do
  if type(key)=='string'and not key:find('^ChatHistory')and(type(value)=='string'or type(value)=='number'or type(value)=='boolean')then snapshot[key]=value end
 end
 for key,value in pairs(marker.original)do snapshot[key]=value end
 snapshot.Frames=clone(db.Frames)
 store().source=snapshot
 M.claimed=true
 for _,module in ipairs({'bags','interface','gameplay'})do M.Initialize(module)end
 if framesReady then M.Initialize('playerframe')end
 if chatReady then M.Initialize('chat');E.Chat.ImportLegacy(db)end
 for _,key in ipairs(owned)do
  source[key]='Off';db[key]='Off'
  local button=controls and controls[key]
  if button then
   button:SetChecked(false);button:Disable()
   button.tiptext=key=='FrmEnabled'and'Frame movement is handled by MoveAnything. Your accepted positions and scales are preserved there.'or key=='AhExtras'and'Auction features are handled by Auctionator. Epoch Mods leaves Auctionator settings unchanged.'or'This feature is managed in Epoch Mods. Its imported on/off setting and related preferences can be reset there.'
  end
 end
 return true
end
-- Capture the effective mover result once, after other login handlers settle.
local driver=CreateFrame('Frame');M.driver=driver
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self)
 local saved=store();local who=character()
 if saved.frames[who]then return end
 local elapsed=0
 self:SetScript('OnUpdate',function(frame,dt)
  elapsed=elapsed+dt;if elapsed<1 then return end;frame:SetScript('OnUpdate',nil)
  local frames={}
  for _,name in ipairs({'PlayerFrame','TargetFrame'})do
   local unitFrame=_G[name]
   if unitFrame and unitFrame.GetPoint then
    local point,parent,relative,x,y=unitFrame:GetPoint(1)
    frames[name]={point=point,relativeFrame=parent and parent.GetName and parent:GetName()or'UIParent',relativePoint=relative,x=x,y=y,scale=unitFrame:GetScale()}
   end
  end
  saved.frames[who]=frames
 end)
end)
end

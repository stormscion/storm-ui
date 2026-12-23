-- Shared settings/lifecycle helpers for the four independently switchable CPA ports.
local E=EpochModsStormscion
E.CPA=E.CPA or {}
local C=E.CPA
C.schemas=C.schemas or {};C.defaults=C.defaults or {};C.modules=C.modules or {}
C.font=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
C.media=[[Interface\AddOns\EpochModsStormscion\Media\CPA\]]
C.BarTextureNames={'Blizzard','Smooth','Flat','Soft fade','Gloss'}
local frameMedia=[[Interface\AddOns\EpochModsStormscion\Media\UnitFrames\]]
local barTextures={[2]=frameMedia..'Smooth.tga',[3]=[[Interface\Buttons\WHITE8X8]],
 [4]=frameMedia..'SoftFade.tga',[5]=frameMedia..'Gloss.tga'}
function C.ResolveBarTexture(selection,customOnly)
 return barTextures[selection]or not customOnly and [[Interface\TargetingFrame\UI-StatusBar]]or nil
end
-- Wrath APIs can return either a boolean or a numeric flag. Zero is truthy in Lua.
function C.IsClientFlag(value)return value==true or value==1 end
function C.Copy(t)
 if type(t)~='table'then return t end
 local r={};for k,v in pairs(t)do r[k]=C.Copy(v)end;return r
end
function C.MergeMissing(target,defaults)
 for k,v in pairs(defaults or {})do
  if target[k]==nil then target[k]=C.Copy(v)
  elseif type(v)=='table'and type(target[k])=='table'then C.MergeMissing(target[k],v)end
 end
 return target
end
function C.Get(module,path,fallback)
 local t=E.Settings(module)
 for key in tostring(path):gmatch('[^.]+')do if type(t)~='table'then return fallback end;t=t[key]end
 if t==nil then return fallback end;return t
end
function C.Set(module,path,value)
 local keys={};for key in tostring(path):gmatch('[^.]+')do keys[#keys+1]=key end
 local t=E.Settings(module)
 for i=1,#keys-1 do local key=keys[i];if type(t[key])~='table'then t[key]={}end;t=t[key]end
 if keys[#keys]then t[keys[#keys]]=C.Copy(value)end
end
do
 local proxy
 local registered,visible={},{}
 local function frontWindow()
  for index=#visible,1,-1 do
   local frame=visible[index]
   if frame:IsVisible()then return frame end
  end
 end
 local function updateProxy()
  if frontWindow()then proxy:Show()else proxy:Hide()end
 end
 local function removeWindow(frame)
  for index=#visible,1,-1 do
   if visible[index]==frame then table.remove(visible,index);break end
  end
 end
 local function hideWindow(frame)
  removeWindow(frame)
  updateProxy()
 end
 local function showWindow(frame)
  removeWindow(frame)
  visible[#visible+1]=frame
  updateProxy()
 end
 local function dismissWindow(frame)frame:Hide()end
 function C.RegisterEscapeWindow(frame,dismiss)
  if registered[frame]then return end
  registered[frame]=dismiss or dismissWindow
  if not proxy then
   -- FrameXML hides every entry in UIMenus. One proxy consumes one layer.
   local name='StormUIEscapeWindow'
   proxy=CreateFrame('Frame',name,UIParent)
   proxy:Hide()
   proxy:SetScript('OnHide',function(self)
    if self:IsShown()then return end
    local active=frontWindow()
    if active then registered[active](active);updateProxy()end
   end)
   local menus=UIMenus or UISpecialFrames or{}
   if not UIMenus then UISpecialFrames=menus end
   menus[#menus+1]=name
  end
  frame:HookScript('OnShow',showWindow)
  frame:HookScript('OnHide',hideWindow)
  if frame:IsVisible()then showWindow(frame)end
 end
end
function C.Color(value,fallback)
 value=type(value)=='table'and value or fallback or {1,1,1,1}
 return value.r or value[1]or 1,value.g or value[2]or 1,value.b or value[3]or 1,value.a or value[4]or 1
end
local targetHealth={}
C.TargetHealth=targetHealth
do
 local thresholds,values={},{}
 local driver
 local events={'PLAYER_TARGET_CHANGED','PLAYER_ENTERING_WORLD','UNIT_HEALTH','UNIT_MAXHEALTH','UNIT_FACTION'}
 local function readTarget()
  local guid=UnitGUID and UnitGUID('target')
  if not guid then return end
  local attackable=UnitCanAttack and UnitCanAttack('player','target')
  if attackable~=true and attackable~=1 then return end
  local health,maximum=UnitHealth('target'),UnitHealthMax('target')
  if health and maximum and health>0 and maximum>0 then return guid,health,maximum end
 end
 local function saveTarget(guid,health,maximum)
  targetHealth.guid,targetHealth.health,targetHealth.maximum=guid,health,maximum
  targetHealth.lowGUID=guid and health*5<maximum and guid or nil
 end
 local function update(_,event,unit)
  if unit and event~='PLAYER_ENTERING_WORLD' and unit~='target'and not(event=='UNIT_FACTION'and unit=='player')then return end
  local guid,health,maximum=readTarget()
  if guid==targetHealth.guid and health==targetHealth.health and maximum==targetHealth.maximum then return end
  local low=targetHealth.lowGUID
  saveTarget(guid,health,maximum)
  local announce=event~='PLAYER_ENTERING_WORLD'
  if low~=targetHealth.lowGUID then
   for _,changed in pairs(thresholds)do changed(targetHealth.lowGUID,announce)end
  end
  for _,changed in pairs(values)do changed(guid,announce)end
 end
 function targetHealth.Listen(key,changed,watchValues)
  local wasActive=next(thresholds)~=nil or next(values)~=nil
  thresholds[key]=not watchValues and changed or nil
  values[key]=watchValues and changed or nil
  if changed and not wasActive then
   saveTarget(readTarget())
   if not driver then driver=CreateFrame('Frame');driver:SetScript('OnEvent',update)end
   for _,event in ipairs(events)do driver:RegisterEvent(event)end
  elseif wasActive and not next(thresholds)and not next(values)then
   for _,event in ipairs(events)do driver:UnregisterEvent(event)end
   saveTarget()
  end
 end
end
local appliedFonts=setmetatable({},{__mode='k'})
function C.ApplyFont(fs,path,size,flags)
 local prior=appliedFonts[fs]
 if prior and prior.path==path and prior.size==size and prior.flags==flags then return true end
 if not fs:SetFont(path,size,flags)then return false end
 prior=prior or {};appliedFonts[fs]=prior
 prior.path,prior.size,prior.flags=path,size,flags
 return true
end
function C.Font(fs,size,flags)
 return C.ApplyFont(fs,E.GetUIFontPath and E.GetUIFontPath()or C.font,size or 12,flags or'OUTLINE')
end
function C.StyleActionButton(button,size,flags)
 button.uiRole='action'
 local caption=button:GetFontString()
 if caption then C.Font(caption,size or 11,flags or '')end
end
function C.FontLevelCircle(fs)C.Font(fs,9,'THICKOUTLINE')end
function C.CenterLevelDigits(text,circle)
 -- Center the outlined glyphs within the medallion without moving its fill.
 text:ClearAllPoints()
 text:SetJustifyH('CENTER');text:SetJustifyV('MIDDLE')
 text:SetPoint('CENTER',circle,'CENTER',.75,-.25)
end
local manaCycleClass
function C.HasManaCycle()
 if not manaCycleClass and UnitClass then manaCycleClass=select(2,UnitClass('player'))end
 return manaCycleClass~='WARRIOR'and manaCycleClass~='ROGUE'and manaCycleClass~='DEATHKNIGHT'
end
function C.ManaCycleAvailable(powerType)
 if not C.HasManaCycle()then return false end
 if powerType==nil and UnitPowerType then powerType=UnitPowerType('player')end
 if powerType and powerType~=0 then return false end
 return not(manaCycleClass=='DRUID'and GetShapeshiftForm and (GetShapeshiftForm()or 0)>0)
end
local levelOwners,nativeLevelText={},{}
function C.SetLevelCircleNative(owner,anchor)
 local previous=levelOwners[owner]
 if previous==anchor then return end
 if previous then
  local state=nativeLevelText[previous];state.count=state.count-1
  if state.count==0 then
   if previous:GetAlpha()==0 then previous:SetAlpha(state.alpha)end
   nativeLevelText[previous]=nil
  end
 end
 levelOwners[owner]=anchor
 if anchor then
  local state=nativeLevelText[anchor]
  if state then state.count=state.count+1
  else nativeLevelText[anchor]={count=1,alpha=anchor:GetAlpha()};anchor:SetAlpha(0)end
 end
end
-- The strip between the stock backpack's header and slots contains plain
-- leather. Repeat that crop so taller bags keep the same texture scale.
local bagAppearance=setmetatable({},{__mode='k'})
local function nativeBagBackground(frame,inset,shade,state)
 local strips=state.textures
 local top,bottom=31/256,47/256
 local stripHeight=36
 local previousHeight
 local function layout(self)
  local height=math.max(0,(self:GetHeight()or 0)-2*inset)
  if height==previousHeight then return end
  previousHeight=height
  local count=math.ceil(height/stripHeight)
  for index=1,count do
   local strip=strips[index]
   local offset=(index-1)*stripHeight
   if not strip then
    strip=self:CreateTexture(nil,'BACKGROUND',nil,-1)
    strip:SetTexture([[Interface\ContainerFrame\UI-BackpackBackground]])
    strip:SetVertexColor(shade,shade,shade,1)
    if state.opacity~=1 then strip:SetAlpha(state.opacity)end
    strip:SetPoint('TOPLEFT',self,'TOPLEFT',inset,-inset-offset)
    strip:SetPoint('TOPRIGHT',self,'TOPRIGHT',-inset,-inset-offset)
    strips[index]=strip
   end
   local heightLeft=math.min(stripHeight,height-offset)
   local from,to=top,bottom
   if index%2==0 then from,to=to,from end
   strip:SetTexCoord(112/256,245/256,from,from+(to-from)*heightLeft/stripHeight)
   strip:SetHeight(heightLeft)
   strip:Show()
  end
  for index=count+1,#strips do strips[index]:Hide()end
 end
 frame:HookScript('OnSizeChanged',layout)
 layout(frame)
end
function C.SetBagPanelAppearance(frame,native)
 C.HideGradientBorder(frame)
 frame:SetBackdrop({edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],edgeSize=24})
 local state={textures={},opacity=1,border={1,1,1,1}}
 bagAppearance[frame]=state
 if native then nativeBagBackground(frame,7,.9,state);return end
 -- The full image avoids streaking on the original client's tall backdrops.
 local background=frame:CreateTexture(nil,'BACKGROUND',nil,-1)
 background:SetPoint('TOPLEFT',frame,'TOPLEFT',7,-7)
 background:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-7,7)
 background:SetTexture([[Interface\RaidFrame\UI-RaidFrame-GroupBg]])
 background:SetTexCoord(0,1,0,1)
 state.textures[1]=background
end
function C.SetBagInsetAppearance(frame,native)
 C.HideGradientBorder(frame)
 frame:SetBackdrop({bgFile=not native and [[Interface\Tooltips\UI-Tooltip-Background]]or nil,
  edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12,
  insets={left=4,right=4,top=4,bottom=4}})
 local state={textures={},opacity=1,border={.62,.56,.48,.92}}
 bagAppearance[frame]=state
 if native then nativeBagBackground(frame,4,.54,state)
 else
  state.fill={.22,.185,.155,.98}
  frame:SetBackdropColor(unpack(state.fill))
 end
 frame:SetBackdropBorderColor(unpack(state.border))
end
function C.SetBagBackgroundOpacity(frame,opacity)
 local state=bagAppearance[frame]
 if not state or state.opacity==opacity then return end
 state.opacity=opacity
 for _,texture in ipairs(state.textures)do texture:SetAlpha(opacity)end
 if state.fill then
  local r,g,b,a=unpack(state.fill)
  frame:SetBackdropColor(r,g,b,a*opacity)
 end
 local r,g,b,a=unpack(state.border)
 frame:SetBackdropBorderColor(r,g,b,a*opacity)
end
local white=[[Interface\Buttons\WHITE8X8]]
-- Mirror one rounded corner of the native tooltip atlas. Each half edge
-- starts at the tangent of the curve and fades into its opposite half.
-- The 12 regions belong to the surface, so resizing needs no update script.
local trimTile=[[Interface\Tooltips\UI-Tooltip-Border]]
local function buildBorder(frame,radius)
 local trim={radius=radius}
 local function piece(u,v,s,t)
  local tex=frame:CreateTexture(nil,'ARTWORK')
  trim[#trim+1]=tex
  tex:SetTexture(trimTile);tex:SetTexCoord(u,s,v,t)
  return tex
 end
 local u0,u1,v0,v1=64/128,72/128,0,8/16
 for _,vertical in ipairs({'TOP','BOTTOM'})do
  local top=vertical=='TOP'
  local v,t=top and v0 or v1,top and v1 or v0
  for _,horizontal in ipairs({'LEFT','RIGHT'})do
   local left=horizontal=='LEFT'
   local u,s=left and u0 or u1,left and u1 or u0
   local corner=vertical..horizontal
   local cap=piece(u,v,s,t)
   cap:SetPoint(corner,frame,corner,0,0);cap:SetSize(radius,radius)
   local across=piece(u1,v,u1+1/128,t)
   across:SetPoint(corner,frame,corner,left and radius or -radius,0)
   across:SetPoint(vertical..(left and 'RIGHT'or 'LEFT'),frame,vertical,0,0)
   across:SetHeight(radius)
   local down=piece(u,v1,s,v1+1/16)
   down:SetPoint(corner,frame,corner,0,top and -radius or radius)
   down:SetPoint((top and 'BOTTOM'or 'TOP')..horizontal,frame,horizontal,0,0)
   down:SetWidth(radius)
  end
 end
 frame.stormTrim=trim
 return trim
end
local function fadeEdge(edge,axis,reverse,r,g,b,a,ma)
 local mr,mg,mb=r*.82,g*(.65/.78),math.min(1,b*1.25)
 if reverse then edge:SetGradientAlpha(axis,mr,mg,mb,ma,r,g,b,a)
 else edge:SetGradientAlpha(axis,r,g,b,a,mr,mg,mb,ma)end
end
function C.SetPanelBorderColor(frame,r,g,b,a)
 local trim=frame.stormTrim
 if not trim or trim.hidden then frame:SetBackdropBorderColor(r,g,b,a);return end
 a=a or 1
 if trim.r==r and trim.g==g and trim.b==b and trim.a==a then return end
 trim.r,trim.g,trim.b,trim.a=r,g,b,a
 -- A confirmation floats over a similarly colored panel. Keep its long
 -- edges visible even halfway between the illuminated corners.
 local middle=a*(frame.uiRole=='confirmation'and .76 or .42)
 for index=1,12,3 do
  trim[index]:SetVertexColor(r,g,b,a)
  fadeEdge(trim[index+1],'HORIZONTAL',index==4 or index==10,r,g,b,a,middle)
  fadeEdge(trim[index+2],'VERTICAL',index<=4,r,g,b,a,middle)
 end
end
function C.HideGradientBorder(frame)
 local trim=frame.stormTrim
 if trim and not trim.hidden then
  for _,region in ipairs(trim)do region:Hide()end
  trim.hidden=true
  if E.UIControls and E.UIControls.ClearTheme then E.UIControls.ClearTheme(frame)end
 end
end
function C.GradientBorder(frame,radius,r,g,b,a)
 local trim=frame.stormTrim or buildBorder(frame,radius)
 if trim.hidden then
  for _,region in ipairs(trim)do region:Show()end
  trim.hidden=nil
 end
 if r then C.SetPanelBorderColor(frame,r,g,b,a)end
 return trim
end
local panelBackdrop={bgFile=white,insets={left=2,right=2,top=2,bottom=2}}
local panelFill,panelBorder={.035,.045,.06,.98},{.95,.76,.41,.96}
local panelRoles={
 window={panelFill,panelBorder},
 toolbar={panelFill,panelBorder},
 popup={{.042,.054,.071,1},{.92,.74,.43,.92}},
 confirmation={{.053,.072,.102,1},{1,.82,.41,1}},
 preview={{.64,.64,.67,1},{.74,.62,.44,.78},
  {bgFile=[[Interface\RaidFrame\UI-RaidFrame-GroupBg]],insets=panelBackdrop.insets}},
 inset={{.055,.069,.085,1},{.74,.62,.44,.78}},
 control={{.10,.12,.15,1},{.64,.56,.43,.85}},
}
local contrastRim={1,.93,.68,1}
function C.SetPanelAppearance(frame,role,opacity)
 local style=panelRoles[role]
 local fill=style[1]
 if opacity and opacity~=fill[4]then fill={fill[1],fill[2],fill[3],opacity}end
 frame.uiRole=role
 frame:SetBackdrop(style[3]or panelBackdrop)
 C.GradientBorder(frame,role=='control'and 6 or role=='confirmation'and 12 or 9)
 if E.UIControls and E.UIControls.ThemeBackdrop then
  E.UIControls.ThemeBackdrop(frame,fill,style[2],contrastRim)
 else
  frame:SetBackdropColor(unpack(fill))
  C.SetPanelBorderColor(frame,unpack(style[2]))
 end
end
function C.SetArrangementPanelAppearance(frame)
 C.SetPanelAppearance(frame,'toolbar')
end
do
 local active,owner
 function C.CloseArrangementPanel(mover)
  if mover and owner~=mover then return end
  local frame=active
  active,owner=nil,nil
  if frame then frame:Hide()end
 end
 function C.SelectArrangementOwner(frame)
  if active and owner~=frame then C.CloseArrangementPanel()end
 end
 function C.ShowArrangementPanel(frame,mover)
  if active~=frame then C.CloseArrangementPanel()end
  active,owner=frame,mover
  frame:Show()
 end
 function C.ConfigureArrangementPanel(frame,options)
  options=options or{}
  local grip=options.grip or frame
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:SetClampedToScreen(true)
  if frame.SetDontSavePosition then frame:SetDontSavePosition(true)end
  if grip~=frame then grip:EnableMouse(true)end
  grip:RegisterForDrag('LeftButton')
  grip:SetScript('OnDragStart',function()
   if options.canDrag then
    if not options.canDrag(frame)then return end
   elseif InCombatLockdown()then return end
   frame.arrangementMoving=true
   frame:StartMoving()
  end)
  local function stopMoving()
   if not frame.arrangementMoving then return end
   frame:StopMovingOrSizing()
   frame.arrangementMoving=nil
   frame.userPlaced=true
   if frame.SetUserPlaced then frame:SetUserPlaced(false)end
   if options.onMoved then options.onMoved(frame)end
  end
  grip:SetScript('OnDragStop',stopMoving)
  local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton')
  close:SetSize(24,24);close:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-2,-2)
  close:SetScript('OnClick',function()if options.dismiss then options.dismiss(frame)else frame:Hide()end end)
  frame.close=close
  frame:HookScript('OnHide',function()
   if active==frame then
    active,owner=nil,nil
    -- A parent such as UIParent can hide a still-shown floating panel.
    if frame:IsShown()then frame:Hide()end
   end
   stopMoving()
   if E.HideChoiceMenu then E.HideChoiceMenu()end
   if E.HideConfigTooltip then E.HideConfigTooltip(frame)end
  end)
  C.RegisterEscapeWindow(frame,options.dismiss)
 end
end
-- The stock and expanded frame skins share the same level medallion.
-- Keep the tinted disc inside its opening and leave the stock rim visible.
local LEVEL_INSET=16
local function paintLevelFill(f,value)
 f.value=value
 local fill=f.fill
 if value<=0 then fill:Hide();return end
 fill:SetHeight(LEVEL_INSET*value)
 fill:SetTexCoord(0,1,1-value,1)
 fill:Show()
end
local function levelFillStep(f,elapsed)
 f.elapsed=f.elapsed+elapsed
 local progress=math.min(1,f.elapsed/f.duration)
 local eased=progress*progress*(3-2*progress)
 paintLevelFill(f,f.start+(f.target-f.start)*eased)
 if progress==1 then f:SetScript('OnUpdate',nil)end
end
function C.PaintLevelFill(parent,value,r,g,b,duration,backdropOpacity)
 local f=parent.stormLevelFill
 if not f then
  f=CreateFrame('Frame',nil,parent);parent.stormLevelFill=f
  f:SetSize(LEVEL_INSET,LEVEL_INSET);f:SetPoint('CENTER',parent,'CENTER')
  f:SetFrameLevel(math.max(0,parent:GetFrameLevel()-1));f:EnableMouse(false)
  local disk=f:CreateTexture(nil,'BACKGROUND');f.disk=disk;disk:SetAllPoints(f)
  disk:SetTexture(C.media..'Circle.tga');disk:SetVertexColor(.055,.045,.032,1)
  local fill=f:CreateTexture(nil,'ARTWORK');f.fill=fill
  fill:SetTexture(C.media..'Circle.tga');fill:SetWidth(LEVEL_INSET);fill:SetPoint('BOTTOM',f,'BOTTOM')
 end
 backdropOpacity=backdropOpacity or .66
 if f.diskOpacity~=backdropOpacity then f.disk:SetAlpha(backdropOpacity);f.diskOpacity=backdropOpacity end
 local hidden=not f:IsShown()
 if hidden then f:Show()end
 if f.r~=r or f.g~=g or f.b~=b then
  f.fill:SetVertexColor(r,g,b,.59);f.r,f.g,f.b=r,g,b
 end
 value=math.max(0,math.min(1,value))
 if f.target==value and not hidden then return end
 f.target=value
 if not f.value or hidden or not duration then
  f:SetScript('OnUpdate',nil);paintLevelFill(f,value)
 else
  f.start,f.elapsed,f.duration=f.value,0,duration
  f:SetScript('OnUpdate',levelFillStep)
 end
end
function C.HideLevelFill(parent)
 local f=parent.stormLevelFill
 if f then f:Hide();f:SetScript('OnUpdate',nil)end
end
function C.Number(n)
 n=tonumber(n)or 0
 if n>=1e6 then return string.format('%.1fm',math.floor(n/1e5)/10)end
 if n>=1000 then return string.format('%.1fk',math.floor(n/100)/10)end
 return tostring(math.floor(n))
end
function C.Power(unit)
 return (UnitPower and UnitPower(unit))or(UnitMana and UnitMana(unit))or 0
end
function C.MaxPower(unit)
 return (UnitPowerMax and UnitPowerMax(unit))or(UnitManaMax and UnitManaMax(unit))or 0
end
function C.Absorbs(unit)
 local guid=UnitGUID(unit)
 if not guid or not LibStub then return 0,'unavailable' end
 local backend
 local am=LibStub:GetLibrary('AbsorbsMonitor-1.0',true)
 if am and am.Unit_Total then
  local amount=am.Unit_Total(guid)
  backend='AbsorbsMonitor'
  if type(amount)=='number'then return math.max(0,amount),backend end
 end
 local sa=LibStub:GetLibrary('SpecializedAbsorbs-1.0',true)
 if sa and sa.UnitTotal then
  local amount=sa.UnitTotal(guid)
  backend=backend or'SpecializedAbsorbs'
  if type(amount)=='number'then return math.max(0,amount),'SpecializedAbsorbs'end
 end
 -- Empty samples during aura refresh do not mean the library vanished. Keep
 -- visual ownership stable, while retaining the alternate numeric-data path.
 return 0,backend or'unavailable'
end
function C.IsMine(caster)return caster=='player'or(caster and UnitIsUnit and UnitIsUnit(caster,'player'))or false end
function C.Seed(module,defaults,source)
 C.defaults[module]=defaults or{}
 local db=E.Settings(module)
 if not db.cpaMigrationVersion then
  if not db._stormConservative then C.MergeMissing(db,source or {})end
  db.cpaMigrationVersion=1
 end
 C.MergeMissing(db,defaults or {})
 return db
end
local pending,spare={},{};local elapsed=0
local driver,tick
local exports={auras='PlayerAuras',playerframe='PlayerFrame',nameplates='Nameplates',resources='Resources',bags='Bags'}
function C.ApplyNow(module)
 local object=C.modules[module]or E[exports[module]or module]
 if object and object.ApplySettings then
  local ok,err=pcall(object.ApplySettings)
  if not ok then
   object.error=tostring(err)
   E.Print(module..': '..tostring(err))
   return false
  end
  object.error=nil
 end
 -- Timers are rendered by the aura port, configured under Unit Frames.
 if module=='playerframe'and E.PlayerTimers and E.PlayerTimers.ApplySettings then
  local ok,err=pcall(E.PlayerTimers.ApplySettings)
  if not ok then E.Print('Player timers: '..tostring(err))end
 end
 return true
end
function C.RequestApply(module)
 pending[module]=true
 if driver and not InCombatLockdown()then driver:SetScript('OnUpdate',tick)end
end
function C.RegisterModule(id,module,schema)
 C.modules[id]=module
 if schema then C.schemas[id]=schema end
end
driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_REGEN_ENABLED')
driver:SetScript('OnEvent',function()
 if next(pending)then elapsed=1;driver:SetScript('OnUpdate',tick)end
end)
tick=function(self,dt)
 if not next(pending)or InCombatLockdown()then self:SetScript('OnUpdate',nil);return end
 elapsed=elapsed+dt;if elapsed<.05 then return end;elapsed=0
 local jobs=pending;pending=spare;spare=jobs
 for id in pairs(jobs)do jobs[id]=nil;C.ApplyNow(id)end
 if not next(pending)then self:SetScript('OnUpdate',nil)end
end
C.driver=driver

-- Shared client emotes and sounds for live alerts and tracker entries.
do
local E=EpochModsStormscion
-- Append sounds so existing numeric selections keep their meaning.
local sounds={
 [0]={'None'},
 {'Raid warning',[[Sound\Interface\RaidWarning.wav]]},
 {'Ready check',[[Sound\Interface\ReadyCheck.wav]]},
 {'Bell',[[Sound\Interface\AlarmClockWarning3.wav]]},
 {'Thunder',[[Interface\AddOns\EpochModsStormscion\Media\Trackers\thunder.wav]]},
 {'Heartbeat',[[Interface\AddOns\EpochModsStormscion\Media\Trackers\heartbeat.wav]]},
 {'Tutorial ping',[[Sound\Interface\igTextPopupPing02.wav]]},
 {'Whisper ping',[[Sound\Interface\iTellMessage.wav]]},
 {'Target click',[[Sound\Interface\iSelectTarget.wav]]},
 {'Button tap',[[Sound\Interface\iUIInterfaceButtonA.wav]]},
 {'Map tick',[[Sound\Interface\uMiniMapZoom.wav]]},
 {'Short beep',[[Sound\Interface\VoiceChatOn.wav]]},
 {'Loot pickup',[[Sound\Interface\UiLootPickUpItem.wav]]},
 {'Coin jingle',[[Sound\Interface\LootCoinSmall.wav]]},
 {'Page turn',[[Sound\Interface\iAbilitiesTurnPageA.wav]]},
 {'Book shut',[[Sound\Interface\iAbilitiesCloseA.wav]]},
 {'Metal draw',[[Sound\Interface\UnsheathMetal.wav]]},
 {'Shield clang',[[Sound\Item\Weapons\Mace2HMetal\2hMaceMetalHitMetalShield1a.wav]]},
 {'Wood knock',[[Sound\Effects\DeathImpacts\mDeathImpactSmallWoodA.wav]]},
 {'Electric zap',[[Sound\Doodad\ID_Forge_Zap02.wav]]},
 {'Gem chime',[[Sound\Interface\JewelcraftingFinalize.wav]]},
}
local FX={
 SoundOptions={},SoundPaths={},SoundLabels={},SoundChoices={},SoundKeys={},SoundIDs={},
 -- Tokens verified against the original client's EmotesText and EmotesTextSound tables.
 EmoteLabels={['']='None',ATTACKMYTARGET='Attack my target',CHARGE='Charge',CHEER='Cheer',
  CONGRATULATE='Congratulations',FLEE='Flee',FLIRT='Flirt',FOLLOW='Follow me',
  HEALME='Heal me',HELLO='Hello',HELPME='Help me',INCOMING='Incoming',JOKE='Joke',
  LAUGH='Laugh',NO='No',OOM='Out of mana',OPENFIRE='Open fire',ROAR='Roar',SIGH='Sigh',
  THANK='Thank you',TRAIN='Train',WAIT='Wait',WHISTLE='Whistle',YAWN='Yawn'},
}
for index=0,#sounds do
 local label,path=unpack(sounds[index])
 FX.SoundOptions[index+1],FX.SoundLabels[index],FX.SoundPaths[index]=label,label,path
 FX.SoundChoices[index+1]={value=index,label=label}
 local key=path and 'Storm UI: '..label or ''
 FX.SoundKeys[index],FX.SoundIDs[key]=key,index
end
FX.EmoteOptions={}
for token,label in pairs(FX.EmoteLabels)do
 FX.EmoteOptions[#FX.EmoteOptions+1]={value=token,label=label}
end
table.sort(FX.EmoteOptions,function(a,b)
 if a.value=='' or b.value==''then return a.value==''and b.value~=''end
 return a.label<b.label
end)
function FX.PlaySound(index)
 local path=FX.SoundPaths[tonumber(index)or 0]
 return path and PlaySoundFile and pcall(PlaySoundFile,path)
end
function FX.PlayEmote(token)
 return token~='' and FX.EmoteLabels[token] and DoEmote and pcall(DoEmote,token)
end
E.AlertEffects=FX
end


-- Client-independent spell families. Providers can override cast and aura IDs
-- independently. Features save the family key, never a guessed rank.
do
local E=EpochModsStormscion
local S={providers={}};E.SpellRules=S
local standard,dispels
local learnedByName,learnedSlots,bookDriver
local preparation={
 'druid.mark','druid.thorns','priest.fortitude','priest.spirit','priest.shadowProtection',
 'mage.intellect','paladin.might','paladin.wisdom','paladin.kings','paladin.sanctuary',
}
-- IDs that can satisfy a reminder or a missing-debuff check. Some hits use an
-- effect ID separate from their cast, and a few equivalent raid effects can
-- satisfy a priority check even when they come from another class.
local equivalent={
 [16857]={770},[770]={16857},
 [33876]={33878,46857},[33878]={33876,46857},
 [7386]={8647,55749},[8647]={7386,55749},
 [45477]={55095},[45462]={55078},[20271]={20185},[53408]={20186},
}
local specs={
 WARRIOR={
  {'Arms',{7386,12294},{12292,12328},{12294,772}},
  {'Fury',{7386,1160},{1719,12292},{23881}},
  {'Protection',{7386,6343,1160},{871,12975,2565},{469,50720}},
 },
 PALADIN={
  {'Holy',{20271},{31884,20216,54428},{53563,4987}},
  {'Protection',{53408},{498,642,54428},{20925,20911}},
  {'Retribution',{53408},{31884,642,54428},{20066,20375}},
 },
 HUNTER={
  {'Beast Mastery',{1130,1978},{19574,3045,19263},{883,982,136}},
  {'Marksmanship',{1130,1978},{3045,19263,23989},{34477,34490}},
  {'Survival',{1130,1978,3674},{3045,19263,53301},{3674,19386}},
 },
 ROGUE={
  {'Assassination',{1943,703},{5277,31224,14177},{5171,57934}},
  {'Combat',{8647,1943},{13750,13877,51690},{5171,57934}},
  {'Subtlety',{16511,1943},{1856,14185,31224},{5171,57934}},
 },
 PRIEST={
  {'Discipline',{589},{33206,10060,14751},{17,139,527}},
  {'Holy',{589},{47788,14751,64843},{139,33076,527}},
  {'Shadow',{589,34914,2944},{47585,34433,15286},{589,34914,2944}},
 },
 DEATHKNIGHT={
  {'Blood',{45477,45462},{48792,48707,55233},{48263,57330}},
  {'Frost',{45477,45462},{48792,48707,51271},{48266,47528}},
  {'Unholy',{45477,45462},{48792,48707,49222},{48265,46584}},
 },
 SHAMAN={
  {'Elemental',{8050},{16166,30823},{57994,52127}},
  {'Enhancement',{17364,8050},{30823,51533},{8232,324}},
  {'Restoration',{8050},{16188,16190},{61295,974,51886}},
 },
 MAGE={
  {'Arcane',{31589},{12042,12043,45438},{1459,12051}},
  {'Fire',{44457},{11129,45438},{44457,130}},
  {'Frost',{116},{12472,45438,11958},{11426,475}},
 },
 WARLOCK={
  {'Affliction',{1490,172,30108},{18708,17941},{30108,47897}},
  {'Demonology',{1490,348,172},{18708,47241,63167},{691,698}},
  {'Destruction',{1490,348},{18708,34936,17962},{17877,30283}},
 },
 DRUID={
  {'Balance',{770,5570,8921},{22812,29166,33831},{24858,2782}},
  {'Feral',{16857,33876},{22812,5217,50334},{768,5487,5215,1079}},
  {'Restoration',{770},{22812,29166,17116},{774,8936,33763,48438}},
 },
}
local function defaults()
 if standard then return end
 standard={
 ['priest.renew']={kind='hot',class='PRIEST',ids={139,6074,6075,6076,6077,6078,10927,10928,10929,25315,25221,25222,48067,48068}},
 ['priest.fortitude']={kind='prep',class='PRIEST',ids={1243,1244,1245,2791,10937,10938,21562,21564,25389,25392,48161,48162}},
 ['priest.spirit']={kind='prep',class='PRIEST',ids={14752,14818,14819,27841,27681,25312,32999,48073,48074}},
 ['priest.shadowProtection']={kind='prep',class='PRIEST',ids={976,10957,10958,27683,25433,39374,48169,48170}},
 ['priest.fearWard']={kind='utility',class='PRIEST',ids={6346}},
 ['priest.shield']={kind='defensive',ids={17,592,600,3747,6065,6066,10898,10899,10900,10901,25217,25218,48065,48066}},
 ['priest.weakenedSoul']={kind='debuff',ids={6788}},
 ['priest.painSuppression']={kind='defensive',ids={33206},priority=95},
 ['priest.guardianSpirit']={kind='defensive',ids={47788},priority=95},
 ['druid.rejuvenation']={kind='hot',class='DRUID',ids={774,1058,1430,2090,2091,3627,8910,9839,9840,9841,25299,26981,26982,48440,48441}},
 ['druid.regrowth']={kind='hot',class='DRUID',ids={8936,8938,8939,8940,8941,9750,9856,9857,9858,26980,48442,48443}},
 ['druid.lifebloom']={kind='hot',class='DRUID',ids={33763,48450,48451}},
 ['druid.wildGrowth']={kind='hot',class='DRUID',ids={48438,53248,53249,53251}},
 ['druid.mark']={kind='prep',class='DRUID',ids={1126,5232,6756,5234,8907,9884,9885,21849,21850,26990,26991,48469,48470}},
 ['druid.thorns']={kind='prep',class='DRUID',ids={467,782,1075,8914,9756,9910,26992,53307}},
 ['druid.barkskin']={kind='defensive',ids={22812},priority=75},
 ['druid.survivalInstincts']={kind='defensive',ids={61336},priority=90},
 ['warrior.wall']={kind='defensive',ids={871},priority=100},
 ['warrior.lastStand']={kind='defensive',ids={12975},priority=90},
 ['warrior.block']={kind='defensive',ids={2565},priority=65},
 ['warrior.battleShout']={kind='prep',class='WARRIOR',ids={6673,5242,6192,11549,11550,11551,25289,2048,47436}},
 ['warrior.commandingShout']={kind='prep',class='WARRIOR',ids={469,47440}},
 ['warrior.vigilance']={kind='utility',class='WARRIOR',ids={50720}},
 ['mage.intellect']={kind='prep',class='MAGE',ids={1459,1460,1461,10156,10157,23028,27126,27127,42995,43002}},
 ['mage.iceBlock']={kind='defensive',ids={45438},priority=100},
 ['paladin.might']={kind='prep',class='PALADIN',ids={19740,19834,19835,19836,19837,19838,25291,25782,25916,27140,27141,48931,48932,48933,48934}},
 ['paladin.wisdom']={kind='prep',class='PALADIN',ids={19742,19850,19852,19853,19854,25290,25894,25918,27142,27143,48935,48936,48937,48938}},
 ['paladin.kings']={kind='prep',class='PALADIN',ids={20217,25898}},
 ['paladin.sanctuary']={kind='prep',class='PALADIN',ids={20911,25899}},
 ['paladin.beacon']={kind='utility',class='PALADIN',ids={53563}},
 ['paladin.protection']={kind='defensive',ids={1022,5599,10278},priority=100},
 ['paladin.sacrifice']={kind='defensive',ids={6940,20729,27147},priority=85},
 ['paladin.divineProtection']={kind='defensive',ids={498,5573},priority=95},
 ['paladin.divineShield']={kind='defensive',ids={642,1020},priority=100},
 ['paladin.forbearance']={kind='debuff',ids={25771}},
 ['shaman.riptide']={kind='hot',class='SHAMAN',ids={61295,61299,61300,61301}},
 ['shaman.earthShield']={kind='utility',class='SHAMAN',ids={974,32593,32594,49283,49284}},
 ['shaman.rage']={kind='defensive',ids={30823},priority=80},
 ['hunter.mendPet']={kind='hot',class='HUNTER',ids={136,3111,3661,3662,13542,13543,13544,27046,48989,48990}},
 ['hunter.deterrence']={kind='defensive',ids={19263},priority=90},
 ['rogue.tricks']={kind='utility',class='ROGUE',ids={57933},casts={57934}},
 ['rogue.evasion']={kind='defensive',ids={5277,26669},priority=80},
 ['rogue.cloak']={kind='defensive',ids={31224},priority=90},
 ['warlock.soulstone']={kind='utility',class='WARLOCK',ids={20707,20762,20763,20764,20765,27239,47883}},
 ['warlock.sacrifice']={kind='defensive',ids={7812,19438,19440,19441,19442,19443,27273,47985,47986},priority=70},
 ['deathknight.icebound']={kind='defensive',ids={48792},priority=95},
 ['deathknight.shell']={kind='defensive',ids={48707},priority=85},
 ['deathknight.vampiricBlood']={kind='defensive',ids={55233},priority=90},
 ['pvp.polymorph']={kind='debuff',ids={118,12824,12825,12826,28271,28272,41334,61721,61780},priority=90,pvp=true},
 ['pvp.fear']={kind='debuff',ids={5782,6213,6215,8122,8124,10888,10890},priority=85,pvp=true},
 ['pvp.blind']={kind='debuff',ids={2094},priority=90,pvp=true},
 ['pvp.cyclone']={kind='debuff',ids={33786},priority=95,pvp=true},
 ['pvp.sap']={kind='debuff',ids={6770,2070,11297,51724},priority=85,pvp=true},
}
 dispels={
 PRIEST={{'Magic',{527,988,32375}},{'Disease',{528,552}}},
 DRUID={{'Curse',{2782}},{'Poison',{8946,2893}}},
 MAGE={{'Curse',{475}}},
 PALADIN={{'Magic',{4987}},{'Disease',{1152,4987}},{'Poison',{1152,4987}}},
 SHAMAN={{'Curse',{51886}},{'Disease',{2870,51886}},{'Poison',{526,51886}}},
}
 S.providers.Standard={families=standard,dispels=dispels}
 S.providers.Epoch={families={
  ['druid.mark']={kind='prep',class='DRUID',ids=standard['druid.mark'].ids,auraIds={85829}},
  ['deathknight.icebound']=false,['deathknight.shell']=false,['deathknight.vampiricBlood']=false,
 },dispels={}}
end
function S.Register(key,data) defaults();S.providers[key]=data end
function S.Specializations(class)
 class=class or (UnitClass and select(2,UnitClass('player')))
 return specs[class] or {}
end
function S.Specialization(class)
 local choices=S.Specializations(class)
 local selected,highest=nil,0
 local group=GetActiveTalentGroup and GetActiveTalentGroup()
 if GetTalentTabInfo then
  for i in ipairs(choices)do
   local _,_,spent=GetTalentTabInfo(i,nil,nil,group)
   local points=tonumber(spent)or 0
   if points>highest then highest=points;selected=i
   elseif points==highest then selected=nil end
  end
 end
 return selected
end
local debuffsByName
function S.EquivalentDebuffIDs(id)
 if equivalent[id] then return equivalent[id]end
 if not GetSpellInfo then return end
 if not debuffsByName then
  debuffsByName={}
  for spell,aliases in pairs(equivalent)do
   local name=GetSpellInfo(spell);if name then debuffsByName[name]=aliases end
  end
 end
 return debuffsByName[GetSpellInfo(id)]
end
function S.PreparationFamily(id)
 for _,key in ipairs(preparation)do
  local family=S.Family(key)
  if family then
   for _,spell in ipairs(family.ids)do if spell==id then return family,key end end
   for _,spell in ipairs(family.auraIds or {})do if spell==id then return family,key end end
  end
 end
end
function S.Available(id,provider)
 defaults()
 local data=S.providers[provider or S.Active()]
 for key,family in pairs(data and data.families or {})do
  if family==false then
   local original=standard[key]
   for _,spell in ipairs(original and (original.casts or original.ids)or{})do
    if spell==id then return end
   end
  end
 end
 if GetSpellInfo then return GetSpellInfo(id)end
end
function S.Active()
 local profile=E.Settings('spellRules')
 if profile.provider=='Standard' or profile.provider=='Epoch' or S.providers[profile.provider] then return profile.provider end
 local realm=GetRealmName and (GetRealmName() or ''):lower() or ''
 return (realm=='glittermurk' or realm:find('epoch',1,true)) and 'Epoch' or 'Standard'
end
function S.ResourceCost(spell)
 if not GetSpellInfo then return end
 -- The 3.3.5 API returns cost and power type in slots four and six.
 local name,_,icon,cost,_,power=GetSpellInfo(spell)
 if not name then return end
 if C_Spell and C_Spell.GetSpellPowerCost then
  local costs=C_Spell.GetSpellPowerCost(spell)
  -- A single-resource budget is only meaningful for a single cost.
  if type(costs)=='table'and #costs==1 then cost,power=costs[1].cost,costs[1].type
  elseif type(costs)=='table'and #costs>1 then cost,power=nil,nil end
 end
 if type(cost)~='number'or type(power)~='number'then cost,power=nil,nil end
 return cost,power,name,icon
end
function S.Family(key,provider)
 defaults()
 local data=S.providers[provider or S.Active()]
 local family=data and data.families and data.families[key]
 if family~=nil then return family or nil end
 return standard[key]
end
function S.EachFamily(provider)
 defaults()
 local data=S.providers[provider]
 local all={}
 for key in pairs(standard)do all[key]=S.Family(key,provider)end
 for key in pairs(data and data.families or{})do all[key]=S.Family(key,provider)end
 return all
end
function S.InvalidateSpellbook()
 learnedByName,learnedSlots=nil,nil
end
local function watchSpellbook()
 if bookDriver or not CreateFrame then return end
 bookDriver=CreateFrame('Frame')
 for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','SPELLS_CHANGED','LEARNED_SPELL_IN_TAB','PLAYER_TALENT_UPDATE'})do
  bookDriver:RegisterEvent(event)
 end
 bookDriver:SetScript('OnEvent',S.InvalidateSpellbook)
end
function S.Spellbook(refresh)
 if refresh then S.InvalidateSpellbook()end
 if learnedByName then return learnedByName,learnedSlots end
 watchSpellbook()
 local known,slots={},{}
 local book=BOOKTYPE_SPELL or 'spell'
 local function add(slot)
  if not GetSpellName then return end
  local name,rank=GetSpellName(slot,book)
  if not name then return end
  local link=GetSpellLink and GetSpellLink(slot,book)
  local id=type(link)=='string'and tonumber(link:match('spell:(%d+)'))
  rank=rank or ''
  local number=tonumber(rank:match('%d+'))or 0
  local entry=known[name]or{ranks={},name=name}
  entry.ranks[rank]=slot
  slots[#slots+1]={id=id,name=name,number=number}
  if not entry.number or number>=entry.number then
   entry.highest,entry.number,entry.rank,entry.id,entry.index=rank,number,number,id,slot
  end
  known[name]=entry
  return true
 end
 if GetNumSpellTabs and GetSpellTabInfo and (GetNumSpellTabs()or 0)>0 then
  for tab=1,GetNumSpellTabs()do
   local _,_,offset,count=GetSpellTabInfo(tab)
   for slot=(offset or 0)+1,(offset or 0)+(count or 0)do add(slot)end
  end
 else
  for slot=1,1024 do if not add(slot)then break end end
 end
 learnedByName,learnedSlots=known,slots
 return known,slots
end
function S.Known(ids,known)
 known=known or S.Spellbook()
 for _,id in ipairs(ids or {})do
  local ready=IsSpellKnown and IsSpellKnown(id)
  if ready==true or ready==1 then return true end
  local name=GetSpellInfo(id)
  if name and known[name] then return true end
 end
 return false
end
function S.Dispels(class,known,provider)
 defaults()
 local data=S.providers[provider or S.Active()]
 local types=data and data.dispels and data.dispels[class]
 if types==nil then types=dispels[class] end
 local result={}
 for _,rule in ipairs(types or {})do
  if S.Known(rule[2],known)then result[rule[1]]=true end
 end
 return result
end
function S.IsMine(caster)
 return caster=='player' or caster and UnitIsUnit(caster,'player')
end
end


do
local E=EpochModsStormscion
local C=E.CPA
local addon='StormUIGroupFrames'
local L={}
E.GroupFramesLoader=L
L.RolePresetNames={'Generalist','Healer','Damage Dealer','Tank','Auto'}
L.NameVisibilityLabels={'On','Off','Out of combat only'}
L.RaidLayoutModes={'Follow role preset','Horizontal bars','Healing tiles'}
L.RaidTileMinSize=36
L.RaidTileMaxSize=76
local defaults={enabled=false,solo=false,role=1,followGroupRole=false,tanksFirst=false,power=2,threatBar=false,personalThreatWarning=true,showHeals=true,showShields=true,fadeOutOfRange=true,
 showHots=true,showDefensives=true,showDispels=true,colorDebuffIcons=true,showMissing=false,showPreparation=true,
 showRoles=true,showLeader=true,showLootMaster=true,showThreat=true,
 textOutline=2,nameLimit=0,fitNames=false,rangeDistance=2,rangeOpacity=45,
 party={native=false,showSelf=false,hidePortrait=false,barTexture=1,tooltipsAtFrame=true,width=133,height=33,powerHeight=3,gap=5,scale=100,
  x=26,y=-210,horizontal=false,pets=true},
 raid={native=false,showSelf=false,hidePortrait=false,barTexture=1,width=86,height=28,gap=3,scale=100,
  x=26,y=-245,horizontal=false,groupsVertical=false,groupGap=6,tanks=false,keepTanks=false,layoutMode=1,
  tile={width=50,height=50,gap=3,groupGap=3,horizontal=true,groupsVertical=true,showSelf=true,
   nameAnchor=3,healthAnchor=1,hotAnchor=3,defensiveAnchor=1,debuffAnchor=2,prepAnchor=3,
   badgeAnchor=1,markAnchor=4,powerEdge=3,hotEdge=2,threatEdge=4}},
 tanks={x=26,y=-181,horizontal=true},
}
for _,layout in ipairs({defaults.party,defaults.raid})do
 layout.nameVisibility=1;layout.nameSize=9;layout.nameColor={1,1,1}
 layout.healthText=1;layout.healthSize=10;layout.healthColor={1,1,1}
end
C.defaults.groupFrames=defaults
function L.NameVisibility(layout,settings)
 return layout.nameVisibility or (layout.showNames==false and 2)or (settings.hideNameInCombat and 3)or 1
end
function L.RaidUsesTiles(layout,role)
 local mode=layout and layout.layoutMode
 return mode==3 or (mode~=2 and role==2)
end
function L.RaidLayout(raid,role)
 -- Groups always stack perpendicular to their five members, including older profiles.
 if not L.RaidUsesTiles(raid,role)then
  if raid and (not raid.horizontal)~=(not raid.groupsVertical)then
   return setmetatable({horizontal=not not raid.groupsVertical},{__index=raid})
  end
  return raid
 end
 local saved=raid.tile or defaults.raid.tile
 local effective={vertical=true,tile=saved}
 for _,key in ipairs({'width','height','gap','groupGap','horizontal','groupsVertical','showSelf'})do
  local value=saved[key]
  if value==nil then value=defaults.raid.tile[key] end
  effective[key]=value
 end
 effective.horizontal=effective.groupsVertical
 local minSize,maxSize=L.RaidTileMinSize,L.RaidTileMaxSize
 effective.width=math.max(minSize,math.min(maxSize,tonumber(effective.width)or defaults.raid.tile.width))
 effective.height=math.max(minSize,math.min(maxSize,tonumber(effective.height)or defaults.raid.tile.height))
 return setmetatable(effective,{__index=raid})
end
function L.Settings()
 local settings=E.Settings('groupFrames')
 for _,key in ipairs({'party','raid'})do
  local layout=settings[key]or{}
  layout.nameVisibility=L.NameVisibility(layout,settings)
  layout.showNames=nil
  settings[key]=layout
 end
 settings.hideNameInCombat=nil
 return C.MergeMissing(settings,defaults)
end
function L.Conflict()
 return IsAddOnLoaded and not not (IsAddOnLoaded('Grid2') or IsAddOnLoaded('Grid2PriestCompact'))
end
function L.Available()
 return GetAddOnMetadata and GetAddOnMetadata(addon,'Version')~=nil
end
local driver=CreateFrame('Frame')
local loaded,failed
local function runtime(forPreview)
 if E.GroupFrames then return E.GroupFrames end
 if InCombatLockdown()then return nil,'Group Frames will initialize when combat ends.'end
 if failed then return nil,'Group Frames could not load. See the first Lua error.'end
 if not L.Available()then return nil,'Restart WoW to load the Group Frames package.'end
 if not forPreview and L.Conflict()then return nil,'Disable Grid2 and reload to use Storm UI group frames.'end
 if not loaded then loaded=LoadAddOn(addon) end
 if not E.GroupFrames then failed=true;return nil,'Group Frames could not load.'end
 return E.GroupFrames
end
function L.RenderPreview(view,scene,profile,context)
 local frames=runtime(true)
 if not frames or not frames.RenderConfigEmbedded then return false end
 frames.RenderConfigEmbedded(view,scene,profile,context)
 return true
end
function L.ApplySettings()
 local cfg=L.Settings()
 if not cfg.enabled and not E.GroupFrames then return true end
 if InCombatLockdown()then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return true end
 local active=cfg.enabled and not L.Conflict()
 if not active and not E.GroupFrames then return true end
 local frames=runtime()
 if frames then
  frames.Apply(cfg,active)
  if frames.RefreshPreviews then frames.RefreshPreviews()end
 end
 return true
end
function L.Arrange()
 if E.Setup and E.Setup.StartArrangement then return E.Setup.StartArrangement('groupFrames')end
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenArrange()
end
function L.OpenArrangement()
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenArrange(true)
end
function L.AnchorArrangement(toolbar)
 if E.GroupFrames then E.GroupFrames.AnchorArrangement(toolbar)end
end
function L.CloseArrangement()
 if E.GroupFrames then E.GroupFrames.CloseArrangement()end
end
function L.Tracking()
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenTracking()
end
function L.Bindings()
 local frames,reason=runtime(true)
 if not frames then return false,reason end
 return frames.OpenBindings()
end
function L.SetProvider(choice)
 local spell=E.Settings('spellRules')
 spell.provider=choice
 if E.GroupFrames then L.ApplySettings()end
end
function L.Status()
 if not L.Available()then return 'Restart WoW to load the Group Frames package.'end
 if L.Conflict()then return 'Grid2 owns your group frames. Disable Grid2 and reload to switch.'end
 return 'Using the '..E.SpellRules.Active()..' spell ruleset.'
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event)
 self:UnregisterEvent(event)
 L.ApplySettings()
end)
local function section(id,title,fields)return {id=id,title=title,fields=fields,collapsible=false}end
local function toggle(key,label,tip)return {key=key,label=label,type='toggle',tooltip=tip}end
local function selectField(key,label,options)return {key=key,label=label,type='select',options=options}end
local barTextureOptions={'Use Unit Frames',unpack(C.BarTextureNames or {})}
local function textureField(key,label)
 return {key=key,label=label,type='select',menu=true,options=barTextureOptions,default=1}
end
local function textFields(layout)
 local names={key=layout..'.nameVisibility',notEquals=2}
 local health={key=layout..'.healthText',notEquals=3}
 return {
  {key=layout..'.nameVisibility',label='Show player names',type='select',options=L.NameVisibilityLabels,menu=true,default=1},
  {key=layout..'.nameSize',label='Name text size',type='range',min=6,max=14,step=1,default=9,visibleWhen=names},
  {key='fitNames',label='Fit names to width',type='toggle',default=false,visibleWhen=names,
   tooltip='Party and raid frames shrink each long name individually, down to size 6. This overrides the character limit.'},
  {key='nameLimit',label='Name character limit',type='range',min=0,max=24,step=1,default=0,
   visibleWhen=names,visible=function()return not L.Settings().fitNames end,
   tooltip='Shared by party and raid frames. Set 0 to use all available space. Long names are cut without dots.'},
  {key=layout..'.nameColor',label='Name text color',type='color',rgbOnly=true,default={1,1,1},visibleWhen=names},
  selectField(layout..'.healthText','Health readout',{'Missing HP','Current HP','Off'}),
  {key=layout..'.healthSize',label='Health text size',type='range',min=6,max=14,step=1,default=10,visibleWhen=health},
  {key=layout..'.healthColor',label='Health text color',type='color',rgbOnly=true,default={1,1,1},visibleWhen=health},
 }
end
local function raidTileFields()
 local fields={{key='raid.layoutMode',label='Raid layout',type='select',menu=true,options=L.RaidLayoutModes,default=1,
  tooltip='Follow role preset uses healing tiles for Healer and horizontal bars for the other roles. Arrange group frames to size and move either layout.'}}
 local text={'Top','Center','Bottom'}
 local corner={'Top left','Top right','Bottom left','Bottom right'}
 local edge={'Off','Top','Left','Right','Bottom'}
 local function place(key,label,choices)
  fields[#fields+1]={key='raid.tile.'..key,label=label,type='select',menu=true,options=choices,
   default=defaults.raid.tile[key],visibleWhen={key='raid.layoutMode',notEquals=2}}
 end
 place('nameAnchor','Player name',text)
 place('healthAnchor','Health and status text',text)
 place('hotAnchor','Healing-over-time icon',corner)
 place('debuffAnchor','Debuff icon',corner)
 place('defensiveAnchor','Defensive icon',corner)
 place('prepAnchor','Preparation icon',corner)
 place('badgeAnchor','Role and leadership icons',corner)
 place('markAnchor','Raid target marker',corner)
 place('powerEdge','Power bar edge',edge)
 place('hotEdge','Healing-over-time bar edge',edge)
 place('threatEdge','Threat bar edge',edge)
 return fields
end
C.RegisterModule('groupFrames',L,{title='Group Frames',focusSections=true,
 note='Party and Raid share spell tracking. Arrange each layout independently.',
 actions={{type='action',label='Arrange group frames',method='Arrange',width=144,toolbar=true,tooltip=L.Status}},
 sections={
  section('group_layout','Layouts',{
   toggle('solo','Show a Storm UI self tile when solo'),
   toggle('party.native','Use Blizzard frames in a party'),
   toggle('raid.native','Use Blizzard frames in a raid'),
   toggle('tanksFirst','Tanks first','Put tanks first in your party and assigned main tanks first within each raid subgroup. Role changes that require moving frames wait until combat ends.'),
   textureField('party.barTexture','Party and solo bar texture'),
   textureField('raid.barTexture','Raid bar texture'),
   toggle('party.tooltipsAtFrame','Anchor party tooltips to frames','Turn this off to use the native bottom-right tooltip position.'),
   selectField('role','Role preset',L.RolePresetNames),
   toggle('followGroupRole','Follow my assigned group role','Use the role assigned in your party or raid. Use your selected preset when no role is assigned.'),
   selectField('power','Raid and solo power bars',{'Off','Mana only','All power'}),
   selectField('textOutline','Text outline',{'Normal','Thin','Thick'}),
   toggle('fadeOutOfRange','Dim out-of-range group frames'),
   {key='rangeDistance',label='Range threshold',type='select',options={'10 yards','30 yards','40 yards'},default=2,
    visibleWhen={key='fadeOutOfRange',equals=true},tooltip='Healer uses the client’s 40-yard group range. This setting applies to the other presets.'},
   {key='rangeOpacity',label='Out-of-range opacity (%)',type='range',min=5,max=100,step=5,default=45,
    visibleWhen={key='fadeOutOfRange',equals=true}},
  }),
  section('group_party_text','Party text',textFields('party')),
  section('group_raid_text','Raid text',textFields('raid')),
  section('group_raid_tiles','Raid healing tiles',raidTileFields()),
  section('group_tracking','Tracking',{
   {type='action',label='Edit tracked spells',method='Tracking'},
   toggle('showHots','Show my healing-over-time effects'),
   toggle('showDefensives','Show active defensives'),
   toggle('showDispels','Highlight debuffs I can remove'),
   toggle('colorDebuffIcons','Color debuff icon borders'),
   toggle('showPreparation','Show class preparation buffs outside combat'),
   toggle('showMissing','Show missing buffs on party and solo frames', 'Reminds you outside combat. An equivalent effect from another caster satisfies the reminder.'),
   toggle('showThreat','Highlight allies with aggro'),
   toggle('personalThreatWarning','Warn me about my threat','In the Damage Dealer preset, show a warning on your own frame as you approach pulling aggro.'),
   toggle('threatBar','Show threat bars on allies','Show threat against your hostile target in the Generalist, Healer and Tank presets.'),
   {type='action',label='Healing & absorbs settings',action=function()return E.HealingStyle.Open()end},
  }),
  section('group_badges','Group information',{
   toggle('showLeader','Show the group leader'),
   toggle('showRoles','Show tank and healer roles'),
   toggle('showLootMaster','Show the master looter'),
  }),
  section('group_bindings','Bindings',{
   {type='action',label='Configure click bindings',method='Bindings'},
  }),
 }})
end


-- Keep settings, styling and group eligibility in the host. The collector is a separate addon.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local id,addon='combatMeter','StormUICombatMeter'
local L={header=30,padding=8,defaultScale=60,minScale=40,maxScale=160,historyLimit=8,encounterLimit=12}
E.CombatMeterLoader=L
L.icons={
 damage=[[Interface\Icons\INV_Sword_04]],healing=[[Interface\Icons\Spell_Holy_Heal]],
 interrupts=[[Interface\Icons\Ability_Kick]],recap=[[Interface\Icons\Ability_Rogue_FeignDeath]],
 pull=[[Interface\Icons\INV_Misc_PocketWatch_01]],session=[[Interface\Icons\INV_Misc_Book_09]],
 history=[[Interface\Icons\INV_Misc_Note_01]],total=[[Interface\Icons\INV_Misc_Book_09]],
 settings=[[Interface\Icons\INV_Misc_Gear_01]],encounter=[[Interface\Icons\INV_Misc_Note_01]],
 collapse=[[Interface\Buttons\UI-MinusButton-Up]],expand=[[Interface\Buttons\UI-PlusButton-Up]],
}

function L.GroupSize()
 return GetNumRaidMembers and GetNumRaidMembers() or 0,GetNumPartyMembers and GetNumPartyMembers() or 0
end

function L.Available()
 if not GetAddOnInfo then return LoadAddOn~=nil end
 local name,_,_,enabled,loadable,reason=GetAddOnInfo(addon)
 return name and (loadable or enabled and reason=='DEMAND_LOADED')
end

local function clamp(value,low,high,fallback)
 return math.max(low,math.min(high,tonumber(value)or fallback))
end
L.Clamp=clamp
function L.RowGap(cfg)return clamp(cfg.rowGap,0,12,2)end
function L.Geometry(cfg,expanded)
 local width=clamp(cfg.width,210,560,278)
 local rowHeight=clamp(cfg.rowHeight,15,34,20)
 local rows=math.floor(clamp(cfg.rows,3,16,8))
 local fullHeight=L.header+L.padding+rows*rowHeight+(rows-1)*L.RowGap(cfg)
 local height=cfg.collapsed and not expanded and L.header or fullHeight
 return width,rowHeight,rows,height,clamp(cfg.scale,L.minScale,L.maxScale,L.defaultScale)/100,fullHeight
end
function L.Anchor(frame,cfg,expanded)
 local _,_,_,_,scale,fullHeight=L.Geometry(cfg,expanded)
 frame:SetScale(scale)
 frame:ClearAllPoints()
 frame:SetPoint('TOP',UIParent,'CENTER',(cfg.x or 0)/scale,(cfg.y or 0)/scale+fullHeight/2)
end
function L.BackgroundAlpha(cfg)
 if cfg.showBackground==false then return 0 end
 return clamp(cfg.background,0,100,80)/100
end

-- Use the meter's outer edge, and the selected row's top when aligning a tooltip.
function L.PlaceBeside(popup,owner,align,gap)
 local rect=E.FrameRectInUI
 local left,right,bottom,top
 local screenLeft,screenRight,screenBottom,screenTop
 if rect then
  left,right,bottom,top=rect(owner)
  screenLeft,screenRight,screenBottom,screenTop=rect(UIParent)
 end
 popup:ClearAllPoints()
 if not(left and right and top and bottom and screenLeft and screenRight and screenTop and screenBottom)then
  popup:SetPoint('TOPLEFT',owner,'TOPRIGHT',gap,0)
  return
 end
 local scale=popup:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local width,height=popup:GetWidth()*scale,popup:GetHeight()*scale
 local rowTop=top
 if align then
  local _,_,_,alignedTop=rect(align)
  rowTop=alignedTop or top
 end
 local x,y
 if screenRight-right>=width+gap then
  x=right+gap
 elseif left-screenLeft>=width+gap then
  x=left-gap-width
 else
  x=clamp(right-width,screenLeft,screenRight-width,screenLeft)
  if screenTop-top>=height+gap or screenTop-top>=bottom-screenBottom then y=top+gap+height
  else y=bottom-gap end
 end
 y=y or clamp(rowTop,screenBottom+height,screenTop,top)
 popup:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',(x-screenLeft)/scale,(y-screenBottom)/scale)
end

local fonts={'Use Storm UI font'}
for _,font in ipairs(E.fontChoices or {})do fonts[#fonts+1]=font.label end
local outlines={'','OUTLINE','THICKOUTLINE'}
function L.Font(label,cfg,size)
 local choice=E.fontChoices and E.fontChoices[(tonumber(cfg.font)or 1)-1]
 C.ApplyFont(label,choice and choice.path or E.GetUIFontPath(),size or cfg.textSize or 10,outlines[cfg.outline]or 'OUTLINE')
end
local textures={'Use Unit Frames',unpack(C.BarTextureNames)}
function L.Texture(choice,unitChoice)
 choice=tonumber(choice)
 if choice and choice>1 then return C.ResolveBarTexture(choice-1)end
 return C.ResolveBarTexture(unitChoice or C.Get('playerframe','unitBarTexture',1))
end
function L.Color(cfg,class)
 local color=cfg.classColors~=false and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
 if color then return color.r*.74+.05,color.g*.74+.05,color.b*.74+.05 end
 color=cfg.barColor
 if type(color)=='table' then return color.r or color[1]or .28,color.g or color[2]or .46,color.b or color[3]or .60 end
 return .28,.46,.60
end
local CLASS_ICONS=[[Interface\Glues\CharacterCreate\UI-CharacterCreate-Classes]]
local ROLE_ICONS=[[Interface\LFGFrame\UI-LFG-ICON-PORTRAITROLES]]
local roleCoords={TANK={0,19/64,22/64,41/64},HEALER={20/64,39/64,1/64,20/64},DAMAGER={20/64,39/64,22/64,41/64}}
local specCoords={.08,.92,.08,.92}
function L.Icon(mode,class,role,specIcon)
 if mode==2 and CLASS_ICON_TCOORDS then return CLASS_ICON_TCOORDS[class],CLASS_ICONS end
 if mode==3 then return roleCoords[role],ROLE_ICONS end
 if mode==4 and specIcon then return specCoords,specIcon end
end
function L.FullNumber(value)
 local text=tostring(math.floor(value+.5))
 local first,rest=text:match('^(%d+)(%d%d%d)$')
 if not first then return text end
 return first:reverse():gsub('(%d%d%d)','%1,'):reverse():gsub('^,','')..','..rest
end
function L.Readout(cfg,amount,seconds,total,kind)
 local format=cfg.numberFormat==2 and L.FullNumber or C.Number
 local value=format(amount)
 if kind~='interrupts'and cfg.readout~=2 then
  local rate=format(amount/math.max(1,seconds))
  value=cfg.readout==3 and rate or value..' / '..rate
 end
 if cfg.showShare then value=value..string.format('  %d%%',math.floor(total>0 and amount/total*100+.5 or 0))end
 return value
end

local events={'PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE','PLAYER_ENTERING_WORLD','ZONE_CHANGED_NEW_AREA','PLAYER_LOGOUT'}
local watcher=CreateFrame('Frame')
local ready,defaults
local function report(message)
 if L.warning~=message then L.warning=message;E.Print(message)end
 return false,message
end
function L.ApplySettings(event)
 if E.Profiles and E.Profiles.draft then return true end
 if not ready then return true end
 local cfg=L.SeedSettings(E.Settings(id))
 local enabled=cfg.enabled==true
 for _,event in ipairs(events)do
  if enabled then watcher:RegisterEvent(event)else watcher:UnregisterEvent(event)end
 end
 local raid,party=L.GroupSize()
 local eligible=enabled and (raid>0 or party>0 or cfg.trackSolo==true)
 if eligible and not E.CombatMeter then
  if InCombatLockdown() then watcher:RegisterEvent('PLAYER_REGEN_ENABLED');return true end
  watcher:UnregisterEvent('PLAYER_REGEN_ENABLED')
  if not L.Available()then return report('Install the Combat Meter package and restart WoW.')end
  local loaded,reason=LoadAddOn(addon)
  if not loaded or not E.CombatMeter then return report('Combat Meter could not load ('..tostring(reason or 'missing runtime')..').')end
 end
 watcher:UnregisterEvent('PLAYER_REGEN_ENABLED')
 L.warning=nil
 if E.CombatMeter then E.CombatMeter.ApplySettings(eligible,cfg,event)end
 return true
end

local function field(key,label,kind,default,options,min,max,step,tooltip)
 return {key=key,label=label,type=kind,default=default,options=options,min=min,max=max,step=step,tooltip=tooltip,
  applyMode=kind=='range'and'live'or nil}
end
local schema={
 title='Combat Meter',focusSections=true,hidePreview=true,
 description='Damage, effective healing, interrupts, and death recaps for your group. The meter loads when you join a party or raid.',
 actions={{label='Arrange frames',method='Unlock'}},
 sections={
  {id='meter_sessions',title='Sessions',fields={
   field('autoSession','Start a new session in a new instance','toggle',true,nil,nil,nil,nil,
    'Keep up to eight recent sessions. Returning to the same run preserves its totals.'),
   field('trackSolo','Track solo combat','toggle',false),
   field('trackInterruptUses','Track observed interrupt uses in parties','toggle',false,nil,nil,nil,nil,
    'Show locally observed uses and estimated cooldowns in Raid tools. Unseen uses, talents and resets are unknown.'),
  }},
  {id='meter_display',title='Bars and readout',fields={
   field('classColors','Use class colors','toggle',true),
   {key='barColor',label='Bar color',type='color',rgbOnly=true,default={.28,.46,.60},visibleWhen={key='classColors',equals=false}},
   field('barTexture','Bar texture','select',1,textures),
   field('barBorders','Show bar borders','toggle',true),
   {key='barBorderColor',label='Bar border color',type='color',rgbOnly=true,default={.40,.46,.52},
    visibleWhen={key='barBorders',notEquals=false}},
   {key='barBorderSize',label='Border thickness (px)',type='range',default=1,min=0,max=4,step=1,applyMode='live',
    tooltip='Set to 0 to hide the bar border.',visibleWhen={key='barBorders',notEquals=false}},
   field('iconMode','Icon next to name','select',1,{'None','Class','Role','Specialization'}),
   field('numberFormat','Number format','select',1,{'Compact','Full'}),
   field('readout','Bar readout','select',1,{'Total and rate','Total only','DPS / HPS only'}),
   field('showShare','Show share of group total','toggle',false),
   field('pinSelf','Pin my row','toggle',false),
   field('font','Text font','select',1,fonts),
   field('textSize','Text size','range',10,nil,8,20,1),
   field('outline','Text outline','select',2,{'Normal','Thin','Thick'}),
  }},
  {id='meter_layout',title='Layout and opacity',fields={
   field('scale','Full scale (%)','range',L.defaultScale,nil,L.minScale,L.maxScale,1),
   field('width','Panel width','range',278,nil,210,560,1),
   field('rowHeight','Bar height','range',20,nil,15,34,1),
   field('rowGap','Bar spacing (px)','range',2,nil,0,12,1),
   field('rows','Visible rows','range',8,nil,3,16,1),
   field('headerOnHover','Show header on hover only','toggle',false,nil,nil,nil,nil,
    'Keep the bars at the top of the meter until you hover to reveal its controls.'),
   field('showBackground','Show panel background','toggle',true),
   field('background','Background opacity','range',80,nil,0,100,1),
   field('idleOpacity','Out of combat opacity','range',30,nil,0,100,1),
   field('combatOpacity','In combat opacity','range',100,nil,0,100,1),
  }},
 },
}
defaults={enabled=false,x=320,y=-155,hidden=false,collapsed=false}
local fields,visualSettings={},{}
for _,section in ipairs(schema.sections)do
 for _,option in ipairs(section.fields)do
  defaults[option.key]=option.default
  fields[option.key]=option
  visualSettings[option.key]=section.id~='meter_sessions'
  if option.key=='background'or option.key=='idleOpacity'or option.key=='combatOpacity'then option.applyMode='live' end
 end
end
function L.ApplyVisualSetting(key)
 if not visualSettings[key]then return false end
 local meter=E.CombatMeter
 if meter then
  if (key=='background'or key=='showBackground')and meter.view then L.PaintBackground(meter.view,meter.cfg)
  else meter.RefreshAppearance()end
 end
 return true
end
function L.SeedSettings(cfg)
 if not cfg.compactScaleV1 then
  -- The first build seeded 100% automatically. Keep explicitly resized layouts.
  if cfg.scale==100 and (cfg.width==nil or cfg.width==278)and(cfg.rowHeight==nil or cfg.rowHeight==20)
   and(cfg.rows==nil or cfg.rows==8)then cfg.scale=L.defaultScale end
  cfg.compactScaleV1=true
 end
 return C.MergeMissing(cfg,defaults)
end

local appearance
local function setAppearance(panel,key,value)
 if panel.sync or not panel.cfg or panel.cfg[key]==value then return end
 panel.cfg[key]=value
 if (key=='background'or key=='showBackground')and E.CombatMeter and panel.owner==E.CombatMeter.view then
  L.PaintBackground(panel.owner,panel.cfg)
 else panel.apply()end
end
local function addRange(panel,key,y)
 local W,field=E.ConfigWidgets,fields[key]
 local controls=E.UIControls
 local caption,unit=field.label:match('^(.-) %((%%)%)$')
 if not unit then caption,unit=field.label:match('^(.-) %((px)%)$') end
 local label=W.text(panel,caption or field.label,12,-y-3,10,115)
 local slider=controls.Slider(panel)
 slider:SetSize(72,17);slider:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-83,-y-2)
 slider:SetMinMaxValues(field.min,field.max);slider:SetValueStep(field.step or 1)
 local box=W.editBox(panel,46,20);box:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-28,-y)
 if unit then
  local suffix=W.text(panel,unit,0,0,9,16)
  suffix:ClearAllPoints();suffix:SetPoint('LEFT',box,'RIGHT',3,0)
 end
 if W.tip and E.ConfigTooltip then
  local content=E.ConfigTooltip('combatMeter',field)
  W.tip(slider,content);W.tip(box,content)
 end
 panel.edits[#panel.edits+1]=box
 local function refresh()
  if not panel.cfg then return end
  local value=clamp(panel.cfg[key],field.min,field.max,field.default)
  panel.sync=true
  slider:SetValue(value);box:SetText(tostring(value))
  panel.sync=nil
  if key=='background'or key=='barBorderSize'then
   local enabled=key=='background'and panel.cfg.showBackground~=false or key=='barBorderSize'and panel.cfg.barBorders~=false
   slider:EnableMouse(enabled);box:EnableMouse(enabled)
   local alpha=enabled and 1 or .4
   slider:SetAlpha(alpha);box:SetAlpha(alpha);label:SetAlpha(alpha)
   if not enabled then box:ClearFocus()end
  end
 end
 slider:SetScript('OnValueChanged',function(_,value)
  if panel.sync or not panel.cfg then return end
  value=math.floor(value+.5)
  box:SetText(tostring(value))
  setAppearance(panel,key,value)
 end)
 controls.BindNumber(box,function(value)
  if not panel.cfg then return false end
  setAppearance(panel,key,math.floor(clamp(value,field.min,field.max,field.default)+.5))
  refresh()
 end,refresh)
 panel.refreshers[key]=refresh
end
local function addChoice(panel,key,y)
 local W,field=E.ConfigWidgets,fields[key]
 W.text(panel,field.label,12,-y-4,10,125)
 local choices={}
 for index,label in ipairs(field.options)do choices[index]={value=index,label=label}end
 local drop=W.dropdown(panel,'',131,function(anchor)
  if not panel.cfg then return end
  panel.menu=E.ResourceChoiceMenu(anchor,choices,panel.cfg[key],function(value)
   if not panel.cfg then return end
   setAppearance(panel,key,value)
   panel.refreshers[key]()
  end)
 end)
 drop:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-y)
 panel.refreshers[key]=function()drop:SetText(field.options[panel.cfg[key]]or field.options[field.default])end
end
local function addToggle(panel,key,y)
 local W,field=E.ConfigWidgets,fields[key]
 local checkbox=W.checkButton(panel);checkbox:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-y-2)
 W.text(panel,field.label,36,-y-3,10,200)
 if checkbox.SetHitRectInsets then checkbox:SetHitRectInsets(-2,-190,-3,-3)end
 checkbox:SetScript('OnClick',function(self)
  setAppearance(panel,key,not not self:GetChecked())
  if panel.cfg and key=='showBackground'then panel.refreshers.background()end
  if panel.cfg and key=='classColors'and panel.refreshers.barColor then panel.refreshers.barColor()end
  if panel.cfg and key=='barBorders'then
   panel.refreshers.barBorderSize()
   if panel.refreshers.barBorderColor then panel.refreshers.barBorderColor()end
  end
 end)
 panel.refreshers[key]=function()checkbox:SetChecked(panel.cfg[key]~=false)end
end
local pickerLayout,pickerHooked
local function restoreColorPicker(picker)
 if not pickerLayout then return end
 local previous=pickerLayout;pickerLayout=nil
 picker.stormColorOwner=nil
 picker:ClearAllPoints()
 for _,point in ipairs(previous.points)do picker:SetPoint(unpack(point,1,5))end
 picker:SetFrameStrata(previous.strata)
end
local function placeColorPicker(panel)
 local picker=ColorPickerFrame
 if not (picker and picker.stormColorOwner==panel and picker:IsShown())then return end
 if not pickerLayout then
  local points={}
  for i=1,picker:GetNumPoints()do points[i]={picker:GetPoint(i)}end
  pickerLayout={points=points,strata=picker:GetFrameStrata()}
  if not pickerHooked then picker:HookScript('OnHide',restoreColorPicker);pickerHooked=true end
 end
 picker:SetFrameStrata('TOOLTIP')
 L.PlaceBeside(picker,panel,nil,8)
 if picker.Raise then picker:Raise()end
end
local function addColor(panel,key,y,enabled)
 local U,W=E.ResourceConfigUI,E.ConfigWidgets
 if not(U and U.OpenColor and U.ColorSwatch)then return end
 local field=fields[key]
 W.text(panel,field.label,12,-y-4,10,120)
 local control=U.ColorSwatch(panel,64,20)
 control:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-y-2)
 local function refresh()
  local r,g,b=C.Color(panel.cfg[key],field.default)
  control.swatch:SetVertexColor(r,g,b,1)
  if enabled(panel.cfg)then control:Enable();control:SetAlpha(1)
  else control:Disable();control:SetAlpha(.46)end
 end
 control:SetScript('OnClick',function()
  local cfg=panel.cfg
  if not cfg then return end
  U.OpenColor(id,field,function()if panel.cfg==cfg then refresh()end end,{
   owner=panel,
   get=function()return cfg[key]end,
   set=function(value)if panel.cfg==cfg then setAppearance(panel,key,value)end end,
  })
  placeColorPicker(panel)
 end)
 if U.Tip then U.Tip(control,'Choose '..field.label:lower())end
 panel.refreshers[key]=refresh
end
local function createAppearance()
 local W=E.ConfigWidgets
 local panel=CreateFrame('Frame','StormUICombatMeterAppearance',UIParent)
 panel:SetSize(286,480);panel:SetFrameStrata('FULLSCREEN_DIALOG');panel:SetClampedToScreen(true);panel:EnableMouse(true)
 C.SetPanelAppearance(panel,'window')
 local header=CreateFrame('Frame',nil,panel);panel.header=header
 header:SetPoint('TOPLEFT',panel,'TOPLEFT',1,-1)
 header:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-28,-1)
 header:SetHeight(28)
 W.text(header,'Combat Meter',11,-8,12,225)
 panel.refreshers,panel.edits={},{}
 for index,key in ipairs({'scale','width','rowHeight','rowGap','rows','textSize'})do addRange(panel,key,32+(index-1)*24)end
 addToggle(panel,'showBackground',176)
 addRange(panel,'background',200)
 addChoice(panel,'barTexture',224)
 addChoice(panel,'iconMode',248)
 addToggle(panel,'classColors',272)
 addToggle(panel,'barBorders',296)
 addColor(panel,'barColor',320,function(cfg)return cfg.classColors==false end)
 addRange(panel,'barBorderSize',344)
 addColor(panel,'barBorderColor',368,function(cfg)return cfg.barBorders~=false end)
 addChoice(panel,'readout',392)
 addToggle(panel,'headerOnHover',416)
 if E.ConfigReturnButton then
  local settings=E.ConfigReturnButton(panel,function()return id,'meter_layout'end,132)
  settings:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-12,10)
 end
 panel:SetScript('OnHide',function(self)
  if ColorPickerFrame and ColorPickerFrame.stormColorOwner==self then
   ColorPickerFrame.stormColorOwner=nil;ColorPickerFrame:Hide()
  end
  for _,box in ipairs(self.edits)do box:ClearFocus()end
  local visibility=self.visibility
  self.owner,self.cfg,self.apply,self.visibility,self.menu,self.layoutMover=nil,nil,nil,nil,nil,nil
  if visibility then visibility(false)end
 end)
 C.ConfigureArrangementPanel(panel,{grip=header,onMoved=placeColorPicker,
  canDrag=function(self)return not self.layoutMover or not InCombatLockdown()end})
 panel:Hide()
 return panel
end
function L.ToggleAppearance(owner,cfg,apply,visibility,mover)
 if not E.ConfigWidgets then return end
 local panel=appearance or createAppearance();appearance=panel
 if panel:IsShown()then
  local same=panel.owner==owner
  panel:Hide()
  if same then return end
 end
 panel.owner,panel.cfg,panel.apply,panel.visibility=owner,cfg,apply,visibility
 panel.layoutMover=mover
 for _,refresh in pairs(panel.refreshers)do refresh()end
 panel:SetScale(E.GetConfigScale and E.GetConfigScale()or 1)
 if not panel.userPlaced then L.PlaceBeside(panel,owner,nil,8)end
 C.ShowArrangementPanel(panel,mover or owner)
 if visibility then visibility(true)end
end
function L.CloseAppearance(owner)
 if appearance and appearance.owner==owner then appearance:Hide()end
end
E.Profiles.RegisterDefaults(id,defaults)
C.defaults[id]=defaults
C.RegisterModule(id,L,schema)
watcher:RegisterEvent('PLAYER_LOGIN')
watcher:SetScript('OnEvent',function(self,event)
 if event=='PLAYER_LOGIN'then
  self:UnregisterEvent(event)
  ready=true
 end
 if event=='PLAYER_LOGOUT'then
  if E.CombatMeter then E.CombatMeter.SaveHistory()end
 else L.ApplySettings(event)end
end)
end


-- Shared meter display. Setup and config can render a view without the combat collector.
do
local E=EpochModsStormscion
local L,C=E.CombatMeterLoader,E.CPA
local WHITE=[[Interface\Buttons\WHITE8X8]]
local max,min=math.max,math.min
local borderEdges={'TOP','BOTTOM','LEFT','RIGHT'}
local defaultBorderColor={.40,.46,.52}
local headerInset,buttonGap,statusGap=6,2,3
local iconWidth,resetWidth=20,34
local controlsWidth=2*headerInset+5*buttonGap+2*statusGap+6*iconWidth+resetWidth
local headerControls={'damage','healing','interrupts','scope','reset','options','collapse'}
local headerMetrics={damage='Damage',healing='Healing',interrupts='Interrupts'}
local headerScopes={pull='Current',session='Session',total='Total',history='History',encounter='Encounter'}

function L.Label(parent,size)
 local text=parent:CreateFontString(nil,'OVERLAY')
 C.Font(text,size,'OUTLINE')
 text:SetJustifyH('LEFT')
 text:SetJustifyV('MIDDLE')
 return text
end

function L.Button(parent,text,width,onClick)
 local b=CreateFrame('Button',nil,parent)
 b:SetSize(width,20)
 b:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
 b:SetBackdropColor(.035,.044,.055,.9);b:SetBackdropBorderColor(.30,.34,.37,.85)
 b.text=L.Label(b,10);b.text:SetAllPoints(b);b.text:SetJustifyH('CENTER');b.text:SetText(text)
 if onClick then
  local highlight=b:CreateTexture(nil,'HIGHLIGHT')
  highlight:SetTexture(WHITE);highlight:SetAllPoints(b);highlight:SetVertexColor(.8,.84,.9,.12)
  b:SetScript('OnClick',onClick)
 else b:EnableMouse(false)end
 return b
end

local function iconButton(parent,path,onClick)
 local b=L.Button(parent,'',iconWidth,onClick)
 local art=b:CreateTexture(nil,'ARTWORK')
 art:SetSize(14,14);art:SetPoint('CENTER',b,'CENTER');art:SetTexture(path)
 art:SetTexCoord(.075,.925,.075,.925)
 b.icon=art
 return b
end

local function updateHeaderControls(header)
 local frame=header:GetParent()
 -- Check the header bounds even when a child button has mouse focus.
 local revealed=not frame.compactHeader or frame.menu and frame.menuAnchor and frame.menuAnchor:GetParent()==header
  or MouseIsOver and MouseIsOver(header)
 revealed=not not revealed
 if frame.headerControlsVisible==revealed then return end
 frame.headerControlsVisible=revealed
 for _,key in ipairs(headerControls)do
  if revealed then frame[key]:Show()else frame[key]:Hide()end
 end
 if revealed then frame.headerSummary:Hide()else frame.headerSummary:Show()end
end

local function fitHeader(frame,width)
 frame.headerWidth=width
 if not frame.headerTimer then return end
 local summary=frame.headerSummary
 summary:SetText(frame.headerTimer)
 local compact=summary:GetStringWidth()>width-controlsWidth
 if compact then
  local available=width-2*headerInset
  summary:SetText(frame.headerMetric..' · '..frame.headerScope..'  '..frame.headerTimer)
  if summary:GetStringWidth()>available then summary:SetText(frame.headerMetric..'  '..frame.headerTimer)end
  if summary:GetStringWidth()>available then summary:SetText(frame.headerTimer)end
 end
 if frame.compactHeader~=compact then
  frame.compactHeader=compact
  if compact then frame.status:Hide()else frame.status:Show()end
  frame.header:SetScript('OnUpdate',compact and updateHeaderControls or nil)
 end
 updateHeaderControls(frame.header)
end

function L.MakeView(parent,actions,onRowCreated)
 actions=actions or {}
 local frame=CreateFrame('Frame',nil,parent)
 frame:SetBackdrop({bgFile=WHITE,insets={left=2,right=2,top=2,bottom=2}})
 C.GradientBorder(frame,9,.84,.69,.43,.9)
 frame.rows,frame.onRowCreated={},onRowCreated
 local header=CreateFrame('Frame',nil,frame)
 header:SetPoint('TOPLEFT',frame,'TOPLEFT',0,0)
 header:SetPoint('TOPRIGHT',frame,'TOPRIGHT',0,0)
 header:SetHeight(L.header)
 frame.header,frame.headerVisible=header,true
 local handle=frame:CreateTexture(nil,'OVERLAY')
 handle:SetTexture(WHITE);handle:SetVertexColor(.73,.78,.83,.75)
 handle:SetSize(30,2);handle:SetPoint('TOP',frame,'TOP',0,-3);handle:Hide()
 frame.headerHandle=handle
 local content=CreateFrame('Frame',nil,frame)
 content:SetSize(1,1)
 frame.contentAnchor=content
 frame.damage=iconButton(header,L.icons.damage,actions.damage)
 frame.damage:SetPoint('TOPLEFT',header,'TOPLEFT',headerInset,-5)
 frame.healing=iconButton(header,L.icons.healing,actions.healing)
 frame.healing:SetPoint('LEFT',frame.damage,'RIGHT',buttonGap,0)
 frame.interrupts=iconButton(header,L.icons.interrupts,actions.interrupts)
 frame.interrupts:SetPoint('LEFT',frame.healing,'RIGHT',buttonGap,0)
 frame.scope=iconButton(header,L.icons.pull,actions.scope)
 frame.scope:SetPoint('LEFT',frame.interrupts,'RIGHT',buttonGap,0)
 frame.collapse=iconButton(header,L.icons.collapse,actions.collapse)
 frame.collapse:SetPoint('TOPRIGHT',header,'TOPRIGHT',-headerInset,-5)
 frame.options=iconButton(header,L.icons.settings,actions.options)
 frame.options:SetPoint('RIGHT',frame.collapse,'LEFT',-buttonGap,0)
 frame.reset=L.Button(header,'Reset',resetWidth,actions.reset)
 frame.reset:SetPoint('RIGHT',frame.options,'LEFT',-buttonGap,0)
 frame.status=L.Label(header,9);frame.status:SetJustifyH('CENTER')
 frame.status:SetPoint('LEFT',frame.scope,'RIGHT',statusGap,0);frame.status:SetPoint('RIGHT',frame.reset,'LEFT',-statusGap,0)
 frame.headerSummary=L.Label(header,9)
 frame.headerSummary:SetPoint('CENTER',header,'CENTER');frame.headerSummary:Hide()
 frame:SetScript('OnSizeChanged',function(self,width)
  if self.headerWidth~=width then fitHeader(self,width)end
 end)
 frame.empty=L.Label(frame,10);frame.empty:SetJustifyH('CENTER')
 frame.empty:SetPoint('TOPLEFT',content,'TOPLEFT',6,-8)
 frame.empty:SetPoint('RIGHT',frame,'RIGHT',-6,0)
 frame.empty:SetTextColor(.70,.75,.80,1)
 frame:Hide()
 return frame
end

local function layoutHeader(frame)
 local revealed=frame.headerVisible
 local grip=frame.collapsed and not revealed
 local headerSpace=revealed and L.header or 0
 local topPadding=revealed and 0 or 3
 frame:SetHeight(grip and 8 or frame.bodyHeight+headerSpace+topPadding)
 frame.contentAnchor:ClearAllPoints()
 frame.contentAnchor:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-headerSpace-topPadding)
 if revealed then frame.header:Show();updateHeaderControls(frame.header)else frame.header:Hide()end
 if grip then frame.headerHandle:Show()else frame.headerHandle:Hide()end
end

function L.SetHeaderVisible(frame,visible)
 if frame.headerVisible==visible then return end
 frame.headerVisible=visible
 layoutHeader(frame)
 return true
end

local function makeRow(frame)
 local row=CreateFrame('Frame',nil,frame)
 row:SetBackdrop({bgFile=WHITE})
 row.fill=CreateFrame('StatusBar',nil,row)
 row.fill:SetMinMaxValues(0,1)
 row.fill:EnableMouse(false)
 local art=CreateFrame('Frame',nil,row.fill)
 art:SetAllPoints(row)
 art:SetFrameLevel(row.fill:GetFrameLevel()+2)
 row.border={}
 for _,edge in ipairs(borderEdges)do
  local line=art:CreateTexture(nil,'OVERLAY')
  line:SetTexture(WHITE)
  row.border[edge]=line
 end
 row.name,row.value=L.Label(art,10),L.Label(art,10)
 row.value:SetJustifyH('RIGHT')
 row.mark=art:CreateTexture(nil,'OVERLAY')
 row.mark:SetTexture(WHITE);row.mark:SetVertexColor(.98,.80,.45,.86)
 row.mark:SetWidth(2)
 row.icon=art:CreateTexture(nil,'ARTWORK')
 row.icon:SetPoint('LEFT',row,'LEFT',6,0)
 if frame.onRowCreated then frame.onRowCreated(row,frame)end
 return row
end

local function layoutBorder(row,inset,topInset,r,g,b)
 for _,edge in ipairs(borderEdges)do
  local line=row.border[edge]
  local size=edge=='TOP'and topInset or inset
  if size>0 then
   line:ClearAllPoints()
   if edge=='TOP'or edge=='BOTTOM'then
    line:SetPoint(edge..'LEFT',row,edge..'LEFT')
    line:SetPoint(edge..'RIGHT',row,edge..'RIGHT')
    line:SetHeight(size)
   else
    line:SetPoint('TOP'..edge,row,'TOP'..edge,0,-topInset)
    line:SetPoint('BOTTOM'..edge,row,'BOTTOM'..edge,0,inset)
    line:SetWidth(size)
   end
   line:SetVertexColor(r,g,b,.9)
   line:Show()
  else
   line:Hide()
  end
 end
 row.borderSize=inset
end

function L.PaintBackground(frame,cfg)
 local background=L.BackgroundAlpha(cfg)
 frame:SetBackdropColor(.033,.042,.052,background)
 C.SetPanelBorderColor(frame,.84,.69,.43,background>0 and .9 or 0)
 for _,row in ipairs(frame.rows)do row:SetBackdropColor(.065,.075,.087,background)end
end
function L.LayoutView(frame,cfg,expanded,unitTexture)
 local width,rowHeight,count,height=L.Geometry(cfg,expanded)
 frame:SetWidth(width)
 local collapsed=cfg.collapsed and not expanded
 frame.collapsed,frame.bodyHeight=collapsed,height-L.header
 layoutHeader(frame)
 frame.collapse.icon:SetTexture(collapsed and L.icons.expand or L.icons.collapse)
 if collapsed then
  for _,row in ipairs(frame.rows)do row:Hide()end
  frame.empty:Hide()
  L.PaintBackground(frame,cfg)
  return
 end
 local texture=L.Texture(cfg.barTexture,unitTexture)
 local nameIcons=cfg.iconMode and cfg.iconMode>1
 local gap=L.RowGap(cfg)
 local pitch=rowHeight+gap
 local inset=cfg.barBorders~=false and math.floor(L.Clamp(cfg.barBorderSize,0,4,1)+.5)or 0
 local contentHeight=rowHeight-2*inset
 local iconSize=min(contentHeight-2,(cfg.textSize or 10)+5)
 local r,g,b=C.Color(cfg.barBorderColor,defaultBorderColor)
 for i=1,count do
  local row=frame.rows[i]or makeRow(frame)
  frame.rows[i]=row
  -- Adjacent rows share the lower edge of the row above.
  local topInset=(gap>0 or i==1)and inset or 0
  row:SetSize(width-12,rowHeight)
  row:ClearAllPoints();row:SetPoint('TOPLEFT',frame.contentAnchor,'TOPLEFT',6,-(i-1)*pitch)
  row.fill:ClearAllPoints()
  row.fill:SetPoint('TOPLEFT',row,'TOPLEFT',inset,-topInset)
  row.fill:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',-inset,inset)
  row.fill:SetStatusBarTexture(texture)
  row.fillR=nil
  layoutBorder(row,inset,topInset,r,g,b)
  row.mark:ClearAllPoints()
  row.mark:SetPoint('TOPLEFT',row,'TOPLEFT',inset,-topInset)
  row.mark:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',inset,inset)
  row.icon:SetSize(iconSize,iconSize)
  row.nameLeft=nameIcons and iconSize+10 or 6
  row.name:ClearAllPoints();row.name:SetPoint('LEFT',row,'LEFT',row.nameLeft,0)
  row.value:ClearAllPoints();row.value:SetPoint('RIGHT',row,'RIGHT',-6,0)
  row.fontSize=min(cfg.textSize or 10,contentHeight)
  row.valueText,row.nameWidth=nil,nil
  L.Font(row.name,cfg,row.fontSize)
  L.Font(row.value,cfg,row.fontSize)
 end
 for i=count+1,#frame.rows do frame.rows[i]:Hide()end
 L.PaintBackground(frame,cfg)
end

local metrics={'damage','healing','interrupts'}
function L.PaintHeader(frame,kind,scope,seconds,fighting)
 frame.scope.icon:SetTexture(L.icons[scope])
 for _,key in ipairs(metrics)do
  local button=frame[key]
  button.icon:SetAlpha(kind==key and 1 or .58)
  button:SetBackdropBorderColor(.86,.67,.39,kind==key and 1 or .30)
 end
 local clock=math.floor(seconds)
 frame.headerTimer=('%d:%02d'):format(math.floor(clock/60),clock%60)
 frame.headerMetric,frame.headerScope=headerMetrics[kind],headerScopes[scope]
 frame.status:SetText(frame.headerTimer)
 local r,g,b=.73,.78,.83
 if fighting and scope~='history'and scope~='encounter'then r,g,b=1,.80,.43 end
 frame.status:SetTextColor(r,g,b,1);frame.headerSummary:SetTextColor(r,g,b,1)
 fitHeader(frame,frame:GetWidth())
end

local function setFill(row,value,newActor)
 if not newActor and row.displayValue and math.abs(value-row.displayValue)>.003 then
  row.targetValue=value
  row:GetParent().hasAnimation=true
 else
  row.targetValue=nil
  if row.displayValue~=value then
   row.displayValue=value
   row.fill:SetValue(value)
  end
 end
end

function L.TickBars(frame,elapsed)
 if not frame.hasAnimation then return end
 frame.hasAnimation=nil
 local step=1-math.exp(-elapsed*15)
 for _,row in ipairs(frame.rows)do
  local target=row.targetValue
  if target and row:IsShown()then
   local current=row.displayValue+(target-row.displayValue)*step
   if math.abs(target-current)<=.003 then current=target;row.targetValue=nil
   else frame.hasAnimation=true end
   row.displayValue=current
   row.fill:SetValue(current)
  else row.targetValue=nil end
 end
end

function L.PaintRow(row,cfg,actor,kind,seconds,total,largest,role,specIcon,playerGUID)
 local newActor=row.actor~=actor
 row.actor=actor
 local r,g,b=L.Color(cfg,actor.class)
 if r~=row.fillR or g~=row.fillG or b~=row.fillB then
  row.fillR,row.fillG,row.fillB=r,g,b
  row.fill:SetStatusBarColor(r,g,b,.82)
 end
 setFill(row,largest>0 and actor[kind]/largest or 0,newActor)
 local amount=L.Readout(cfg,actor[kind],seconds,total,kind)
 if row.valueText~=amount then
  L.Font(row.value,cfg,row.fontSize)
  row.value:SetText(amount);row.valueText=amount
  local limit=row:GetWidth()-row.nameLeft-48
  local measured=row.value:GetStringWidth()
  if measured>limit then
   L.Font(row.value,cfg,max(7,math.floor(row.fontSize*limit/measured)))
   measured=row.value:GetStringWidth()
  end
  row.valueWidth=measured
 end
 local nameWidth=max(14,row:GetWidth()-row.nameLeft-row.valueWidth-11)
 if newActor or row.nameWidth~=nameWidth then
  row.nameWidth=nameWidth
  row.name:SetWidth(nameWidth)
  row.name:SetText(E.FitUnitName and E.FitUnitName(row.name,actor.name,nameWidth)or actor.name)
 end
 if actor.guid==playerGUID then
  if not row.mark:IsShown()then row.mark:Show()end
 elseif row.mark:IsShown()then row.mark:Hide()end
 local coords,path=L.Icon(cfg.iconMode,actor.class,role,specIcon)
 if coords then
  if path~=row.iconPath then row.iconPath=path;row.icon:SetTexture(path)end
  if coords~=row.iconCoords then row.iconCoords=coords;row.icon:SetTexCoord(unpack(coords))end
  if not row.icon:IsShown()then row.icon:Show()end
 elseif row.icon:IsShown()then row.icon:Hide()end
 if not row:IsShown()then row:Show()end
end

local demo={
 {guid='demo1',name='Alyra',class='MAGE',role='DAMAGER',damage=24612,specIcon=[[Interface\Icons\Spell_Frost_FrostBolt02]]},
 {guid='demo2',name='Brennan',class='WARRIOR',role='TANK',damage=17398,specIcon=[[Interface\Icons\Ability_Warrior_DefensiveStance]]},
 {guid='demo3',name='Liora',class='DRUID',role='HEALER',damage=8903,specIcon=[[Interface\Icons\Spell_Nature_HealingTouch]]},
}

function L.PaintPreview(frame,cfg,expanded,unitTexture)
 L.LayoutView(frame,cfg,expanded,unitTexture)
 L.SetHeaderVisible(frame,expanded==true or not cfg.headerOnHover)
 L.PaintHeader(frame,'damage','pull',51,false)
 frame.empty:Hide()
 if not cfg.collapsed or expanded then
  for i,row in ipairs(frame.rows)do
   local actor=demo[i]
   if actor then L.PaintRow(row,cfg,actor,'damage',51,50913,demo[1].damage,actor.role,actor.specIcon,'demo3')
   else row:Hide()end
  end
 end
 frame:SetAlpha(cfg.hidden and .55 or 1)
 frame:Show()
end
end


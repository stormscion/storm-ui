-- Shared settings/lifecycle helpers for the four independently switchable CPA ports.
local E=EpochModsStormscion
E.CPA=E.CPA or {}
local C=E.CPA
C.schemas=C.schemas or {};C.defaults=C.defaults or {};C.modules=C.modules or {}
C.font=[[Interface\AddOns\Iosevka\IosevkaTerm-SemiBold.ttf]]
C.media=[[Interface\AddOns\EpochModsStormscion\Media\CPA\]]
C.BarTextureNames={'Blizzard','Smooth','Flat','Soft fade','Gloss'}
local frameMedia=[[Interface\AddOns\EpochModsStormscion\Media\UnitFrames\]]
local barTextures={[2]=frameMedia..'Minimalist.tga',[3]=[[Interface\Buttons\WHITE8X8]],
 [4]=frameMedia..'BantoBar.tga',[5]=frameMedia..'LiteStep.tga'}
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

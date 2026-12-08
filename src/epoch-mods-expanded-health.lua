-- Complete UnitFramesImproved skins paired with their original expanded-bar geometry.
-- Native secure buttons, unit events, portraits and Storm UI status text remain in place.
do
local E=EpochModsStormscion;local P,C=E.PlayerFrame,E.CPA
if not P or not C or not C.schemas.playerframe or not C.schemas.playerframe.sections[1]then return end
local X={unit='player',target={unit='target'}};P.ExpandedHealth=X
local records={X,X.target};local applying=false
function X.BarGeometry(unit)
 -- The skin covers the first three rows of the original fill. BantoBar has
 -- a two-texel highlight at each edge, so fit it inside the visible opening.
 local banto=E.Settings('playerframe').unitBarTexture==4
 return unit=='player'and 106 or 7,banto and-25 or-22,119,banto and 26 or 29
end
function P.HealthInset(unit)
 if unit=='targettarget'then return 0 end
 local r=unit=='player'and X or unit=='target'and X.target
 return r and r.active and 0 or 2
end
local MEDIA=[[Interface\AddOns\EpochModsStormscion\Media\UnitFrames\]]
local prefix=[[interface\targetingframe\ui-targetingframe]]
local paths={[prefix]='',[prefix..'-elite']='-Elite',[prefix..'-rare']='-Rare',[prefix..'-rare-elite']='-Rare-Elite'}
if E.Profiles then E.Profiles.RegisterDefaults('playerframe',{expandedHealth=false})end
local function points(region)local t={};for i=1,region:GetNumPoints()do t[i]={region:GetPoint(i)}end;return t end
local function samePoints(region,saved)
 if region:GetNumPoints()~=#saved then return false end
 for i,p in ipairs(saved)do local a,b,c,d,e=region:GetPoint(i);if a~=p[1]or b~=p[2]or c~=p[3]or math.abs((d or 0)-(p[4]or 0))>.05 or math.abs((e or 0)-(p[5]or 0))>.05 then return false end end
 return true
end
local function place(region,saved)region:ClearAllPoints();for _,p in ipairs(saved)do region:SetPoint(unpack(p))end end
local function wanted()return not X.failed and E.ModuleEnabled('playerframe')and E.Settings('playerframe').expandedHealth==true end
local function widgets(r)
 if r.unit=='player'then return PlayerFrame,PlayerFrameTexture,PlayerFrameHealthBar,PlayerName end
 local f=TargetFrame
 return f,f and(f.borderTexture or TargetFrameTextureFrameTexture or TargetFrameTexture),f and(f.healthbar or TargetFrameHealthBar),
  TargetFrameTextureFrameName or TargetName or(f and f.name),TargetFrameNameBackground or(f and f.nameBackground)
end
local function vehicle(r)
 return r.unit=='player'and(PlayerFrame.state=='vehicle'or(UnitHasVehicleUI and(UnitHasVehicleUI('player')==true or UnitHasVehicleUI('player')==1)))
end
local function skin(art)
 local path=art and art:GetTexture()
 if type(path)=='string'then return paths[path:lower():gsub('%.blp$',''):gsub('%.tga$','')]end
end
local function supported(r,root,art,bar,name)
 if not root or not art or not bar or not name or root.fcui or not art.GetTexCoord or skin(art)==nil then return false end
 local a,b,c,d,e,f,g,h=art:GetTexCoord();local left=r.unit=='player'and 1 or .09375;local right=r.unit=='player'and .09375 or 1
 if e then return math.abs(a-left)<.000001 and b==0 and math.abs(c-left)<.000001 and math.abs(d-.78125)<.000001 and math.abs(e-right)<.000001 and f==0 and math.abs(g-right)<.000001 and math.abs(h-.78125)<.000001 end
 return math.abs(a-left)<.000001 and math.abs(b-right)<.000001 and c==0 and math.abs(d-.78125)<.000001
end
local function hook(r,region,key,callback,owner)
 if not region or not region[key]then return end
 r.hooks=r.hooks or{};r.hooks[region]=r.hooks[region]or{}
 local id=owner or key
 if r.hooks[region][id]then return end
 hooksecurefunc(region,key,callback);r.hooks[region][id]=true
end
-- Track the latest native intent, even when the game changes these layers in combat.
local function suppress(r,region,hide)
 if not region then return end
 r.layers=r.layers or{};local state=r.layers[region]
 if not state then
  state={alpha=region:GetAlpha(),shown=region:IsShown(),hide=hide};r.layers[region]=state
  hook(r,region,'SetAlpha',function(self,a)
   local s=r.layers and r.layers[self]
   if s and not r.writing then
    s.alpha=a;r.writing=true;self:SetAlpha(0);r.writing=false
    if self==r.art and r.texture then r.texture:SetAlpha(a)end
   end
  end)
  hook(r,region,'Show',function(self)
   local s=r.layers and r.layers[self]
   if s and s.hide and not r.writing then s.shown=true;r.writing=true;self:Hide();r.writing=false end
  end)
  hook(r,region,'Hide',function(self)local s=r.layers and r.layers[self];if s and s.hide and not r.writing then s.shown=false end end)
 end
 r.writing=true;region:SetAlpha(0);if hide then region:Hide()end;r.writing=false
end
local function releaseLayers(r)
 local layers=r.layers;r.layers=nil;r.writing=true
 for region,s in pairs(layers or{})do region:SetAlpha(s.alpha);if s.hide then if s.shown then region:Show()else region:Hide()end end end
 r.writing=false
end
local function tint(r)
 if r.active and r.texture then
  r.texture:SetVertexColor(r.art:GetVertexColor())
  local state=r.layers and r.layers[r.art];r.texture:SetAlpha(state and state.alpha or 1)
 end
end
local function near(a,b,epsilon)return a==b or(type(a)=='number'and type(b)=='number'and math.abs(a-b)<(epsilon or .000001))end
local function indicatorColor(source,copy,getter,setter)
 if not source[getter]then return end
 local red,green,blue,alpha=source[getter](source);alpha=alpha or 1
 local r,g,b,a;if copy[getter]then r,g,b,a=copy[getter](copy)end
 if not near(red,r)or not near(green,g)or not near(blue,b)or not near(alpha,a)then copy[setter](copy,red,green,blue,alpha)end
end
local function indicatorUV(source,copy)
 local a,b,c,d,e,f,g,h=source:GetTexCoord();local u,v,w,x,y,z,aa,bb=copy:GetTexCoord()
 local same
 if e==nil and y~=nil then
  same=near(u,a)and near(v,c)and near(w,a)and near(x,d)and near(y,b)and near(z,c)and near(aa,b)and near(bb,d)
 else same=near(a,u)and near(b,v)and near(c,w)and near(d,x)and near(e,y)and near(f,z)and near(g,aa)and near(h,bb)end
 if not same then if e==nil then copy:SetTexCoord(a,b,c,d)else copy:SetTexCoord(a,b,c,d,e,f,g,h)end end
end
local function syncIndicators(r)
 if not r.indicatorHost then return end
 local layerLevel=r.trim:GetFrameLevel()+1
 if r.indicatorHost:GetFrameLevel()~=layerLevel then r.indicatorHost:SetFrameLevel(layerLevel)end
 for _,item in pairs(r.indicators)do
  local source,copy=item.source,item.copy
  local layer=r.layers and r.layers[source]
  local alpha=layer and layer.alpha or source:GetAlpha()
  local parent=source:GetParent();local scale=1
  if parent and parent.GetEffectiveScale and r.indicatorHost.GetEffectiveScale then scale=parent:GetEffectiveScale()/r.indicatorHost:GetEffectiveScale()end
  if item.text then
   local path,size,flags=item.fontPath,item.fontSize,item.fontFlags
   if path and size then
    E.CPA.ApplyFont(copy,path,size*scale,flags or'')
   end
   local text=source:GetText()or'';if(copy:GetText()or'')~=text then copy:SetText(text)end
   indicatorColor(source,copy,'GetTextColor','SetTextColor');indicatorColor(source,copy,'GetShadowColor','SetShadowColor')
   if source.GetShadowOffset then
    local x,y=source:GetShadowOffset();local a,b=copy:GetShadowOffset()
    if not near(x,a)or not near(y,b)then copy:SetShadowOffset(x,y)end
   end
  else
   local path=source:GetTexture();if copy:GetTexture()~=path then copy:SetTexture(path)end;indicatorUV(source,copy)
   local width,height=source:GetWidth()*scale,source:GetHeight()*scale
   if not near(copy:GetWidth(),width,.001)then copy:SetWidth(width)end
   if not near(copy:GetHeight(),height,.001)then copy:SetHeight(height)end
   indicatorColor(source,copy,'GetVertexColor','SetVertexColor')
  end
  if not near(copy:GetAlpha(),alpha)then copy:SetAlpha(alpha)end
  if r.active and source:IsShown()then if not copy:IsShown()then copy:Show()end
  elseif copy:IsShown()then copy:Hide()end
 end
 if not r.indicatorHost:IsShown()then r.indicatorHost:Show()end
end
local function indicators(r)
 if r.unit~='target'then return end
 local level=r.root.levelText or TargetFrameTextureFrameLevelText
 local skull=r.root.highLevelTexture or TargetFrameTextureFrameHighLevelTexture
 if not level and not skull then return end
 if not r.indicatorHost then
  r.indicatorHost=CreateFrame('Frame',nil,r.trim);r.indicatorHost:EnableMouse(false)
  r.indicatorHost:SetAllPoints(r.trim)
  r.indicators={}
 end
 for index=1,2 do
  local source=index==1 and level or skull
  local item=r.indicators[index]
  if source and(not item or item.source~=source)then
   if item then item.copy:Hide()end
   local copy=index==1 and r.indicatorHost:CreateFontString(nil,'OVERLAY')or r.indicatorHost:CreateTexture(nil,'OVERLAY')
   copy:SetPoint('CENTER',source,'CENTER',0,0)
   item={source=source,copy=copy,text=index==1};r.indicators[index]=item
   if item.text then
    item.fontPath,item.fontSize,item.fontFlags=source:GetFont()
    hook(r,source,'SetFont',function(_,path,size,flags)
     local current=r.indicators[index]
     if current and current.source==source then
      current.fontPath,current.fontSize,current.fontFlags=path,size,flags
      if r.active and not r.writing then syncIndicators(r)end
     end
    end,'indicator:font')
   end
   suppress(r,source,false)
   local function changed()if r.active and not r.writing then syncIndicators(r)end end
   for _,key in ipairs({'SetText','SetTextColor','SetVertexColor','SetAlpha','SetShadowColor','SetShadowOffset','Show','Hide','SetTexture','SetTexCoord'})do hook(r,source,key,changed,'indicator:'..key)end
  end
  if source then suppress(r,source,false)end
 end
 syncIndicators(r)
end
local function artwork(r)
 -- The native UVs map atlas pixels24..256 x0..100 onto the232x100 unit frame.
 -- One complete matched skin replaces every border, including the old name divider.
 if not r.trim then
  r.trim=CreateFrame('Frame',nil,r.root);r.trim:EnableMouse(false)
  r.trim:SetWidth(232);r.trim:SetHeight(100);r.trim:SetPoint('TOPLEFT',r.root,'TOPLEFT',0,0)
  r.texture=r.trim:CreateTexture(nil,'ARTWORK');r.texture:SetAllPoints(r.trim)
 end
 r.trim:SetFrameLevel(r.original.bar:GetFrameLevel()+20)
 -- Native level/skull/PvP/leader regions must remain above the complete skin.
 -- Keep their native fonts, difficulty colours, visibility and ring anchors.
 local parent=r.art:GetParent()
 if parent and parent~=r.root and not InCombatLockdown()then
  if not r.foreground then r.foreground={frame=parent,level=parent:GetFrameLevel()}end
  r.foreground.ours=math.max(r.foreground.level,r.trim:GetFrameLevel()+1)
  parent:SetFrameLevel(r.foreground.ours)
 end
 r.texture:SetTexture(MEDIA..'UI-TargetingFrame'..skin(r.art)..'.blp')
 if r.unit=='player'then r.texture:SetTexCoord(1,.09375,0,.78125)else r.texture:SetTexCoord(.09375,1,0,.78125)end
 suppress(r,r.art,false)
 if r.unit=='player'then
  if E.Settings('playerframe').hideExpandedPlayerName then
   suppress(r,r.name,false)
  elseif r.layers[r.name] then
   local state=r.layers[r.name]
   r.layers[r.name]=nil
   r.writing=true;r.name:SetAlpha(state.alpha);r.writing=false
  end
  for _,key in ipairs({'PlayerStatusTexture','PlayerStatusGlow','PlayerAttackGlow','PlayerAttackBackground','PlayerFrameFlash'})do suppress(r,_G[key],true)end
  local native=P.NativeAppearance;suppress(r,native and native.player,true)
 else
  suppress(r,r.nameBg,true);suppress(r,TargetFrameFlash,true);suppress(r,r.root.threatIndicator,true)
 end
 tint(r);r.texture:Show();r.trim:Show();indicators(r)
end
local function restore(r,visualOnly)
 local changed=r.active or r.original~=nil;r.active=false
 if r.trim then r.trim:Hide()end
 releaseLayers(r)
 if visualOnly then r.pending=true;return changed end
 local state=r.original
 if state then
  if math.abs(state.bar:GetWidth()-119)<.05 then state.bar:SetWidth(state.oldWidth)end
  if state.height and math.abs(state.bar:GetHeight()-state.height)<.05 then state.bar:SetHeight(state.oldHeight)end
  if samePoints(state.bar,state.ours)then place(state.bar,state.points)end
 end
 if r.foreground then
  local f=r.foreground
  if f.frame:GetFrameLevel()==f.ours then f.frame:SetFrameLevel(f.level)end
  r.foreground=nil
 end
 if r.nameFit then
  local fit=r.nameFit;r.nameFit=nil
  local label=fit.label
  if near(label:GetWidth(),fit.width,.05)then label:SetWidth(fit.nativeWidth)end
  if label:GetText()==fit.fitted then label:SetText(fit.raw)end
 end
 for region,s in pairs(r.texts or{})do if samePoints(region,s.ours)then place(region,s.points);region:SetJustifyH(s.justify)end end
 r.texts=nil;r.original=nil;r.art=nil;r.nameBg=nil;r.pending=nil;r.headerAnchor=nil
 return changed
end
function X.Restore(visualOnly)local changed=false;for _,r in ipairs(records)do if restore(r,visualOnly)then changed=true end end;return changed end
local function textPoint(r,region,point,relative,relativePoint,x,y,justify)
 if not region then return end;r.texts=r.texts or{}
 if not r.texts[region]then r.texts[region]={points=points(region),justify=region:GetJustifyH()}end
 region:ClearAllPoints();region:SetPoint(point,relative,relativePoint,x,y);region:SetJustifyH(justify);r.texts[region].ours=points(region)
end
local function targetHeader(r)
 if not r.active or not r.original then return end
 local threat=r.root.threatNumericIndicator or TargetFrameNumericalThreat
 local anchor=threat and threat:IsShown()and threat or r.original.bar
 local state=r.texts and r.texts[r.name]
 if r.headerAnchor==anchor and state and samePoints(r.name,state.ours)then return end
 textPoint(r,r.name,'BOTTOM',anchor,'TOP',0,3,'CENTER');r.headerAnchor=anchor
end
local function fitTargetName(r)
 local label=r.name
 if not (E.FitUnitName and label.GetText and label.SetText and label.GetFont)then return end
 local fit=r.nameFit
 if not fit then
  fit={label=label,nativeWidth=label:GetWidth()}
  r.nameFit=fit
  local function update(self,changedText)
   local state=r.nameFit
   if self~=r.name or not r.active or not state or state.writing then return end
   if changedText then state.raw=self:GetText()end
   fitTargetName(r)
  end
  hook(r,label,'SetText',function(self)update(self,true)end)
  hook(r,label,'SetFormattedText',function(self)update(self,true)end)
  hook(r,label,'SetFont',function(self)update(self,false)end)
 end
 local current=label:GetText()
 if current~=fit.fitted then fit.raw=current end
 local width=r.original.bar:GetWidth()-4
 local path,size,flags=label:GetFont()
 if not near(label:GetWidth(),width,.05)then label:SetWidth(width)end
 if fit.name~=fit.raw or fit.width~=width or fit.path~=path or fit.size~=size or fit.flags~=flags then
  fit.name,fit.width,fit.path,fit.size,fit.flags=fit.raw,width,path,size,flags
  fit.fitted=E.FitUnitName(label,fit.raw,width)
 end
 if current~=fit.fitted then
  fit.writing=true;label:SetText(fit.fitted);fit.writing=nil
 end
end
function X.Finish()
 local db=E.Settings('playerframe')
 for _,r in ipairs(records)do if r.active then
  local target=r.unit=='target';local bar=r.original.bar;local side=target and'LEFT'or'RIGHT'
  local entry=P.entries[r.unit];local offset=(target and 4 or-4)+(db[target and'priestTargetValueX'or'priestPlayerValueX']or 0)
  if entry and entry.health then textPoint(r,entry.health,side,bar,side,offset,db[target and'priestTargetValueY'or'priestPlayerValueY']or 0,side)end
  local text=target and(TargetFrameTextureFrameHealthBarText or TargetFrameHealthBarText)or PlayerFrameHealthBarText
  textPoint(r,text,side,bar,side,target and 4 or-4,0,side)
  if bar.TextString~=text then textPoint(r,bar.TextString,side,bar,side,target and 4 or-4,0,side)end
  if target then
   local threat=r.root.threatNumericIndicator or TargetFrameNumericalThreat
   if threat then
    local function changed()targetHeader(r)end
    hook(r,threat,'Show',changed,'header:Show');hook(r,threat,'Hide',changed,'header:Hide')
   end
   targetHeader(r);fitTargetName(r)
   textPoint(r,r.root.deadText or TargetFrameTextureFrameDeadText or TargetDeadText,'CENTER',bar,'CENTER',0,0,'CENTER')
  else
   textPoint(r,r.name,'BOTTOM',bar,'TOP',0,3,'CENTER')
  end
 end end
 if E.Interface and E.Interface.RefreshXPReadoutAnchor then E.Interface.RefreshXPReadoutAnchor()end
end
local function hookArt(r)
 hook(r,r.art,'SetVertexColor',function()tint(r)end)
 for _,key in ipairs({'SetTexture','SetTexCoord'})do hook(r,r.art,key,function()if (r.active or wanted())and not r.writing then X.Recheck()end end)end
end
local function placeBar(r)
 local state=r.original;local bar=state.bar
 local x,y,width,height=X.BarGeometry(r.unit)
 if state.height==height and samePoints(bar,state.ours)and math.abs(bar:GetWidth()-width)<=.05
  and math.abs(bar:GetHeight()-height)<=.05 then return false end
 bar:ClearAllPoints();bar:SetPoint('TOPLEFT',r.root,'TOPLEFT',x,y);bar:SetWidth(width);bar:SetHeight(height)
 state.height=height;state.ours=points(bar)
 return true
end
local function applyRecord(r)
 local root,art,bar,name,bg=widgets(r)
 local use=wanted()and root and not vehicle(r)and supported(r,root,art,bar,name)
 if InCombatLockdown()then if r.original or use then r.pending=true;C.RequestApply('playerframe')end;return false end
 if not use then return restore(r)end
 if r.original and(r.root~=root or r.art~=art or r.original.bar~=bar)then restore(r)end
 if r.active then
  -- Never recapture an already expanded bar as its own compact baseline.
  -- 3.3.5 geometry getters round at UI/mover scales, often by more than1e-6.
  local changed=placeBar(r)
  artwork(r);return changed
 end
 r.root,r.art,r.name,r.nameBg=root,art,name,bg
 r.original={bar=bar,oldWidth=bar:GetWidth(),oldHeight=bar:GetHeight(),points=points(bar)};r.active=true
 hookArt(r)
 placeBar(r)
 artwork(r);return true
end
function X.Apply()
 if E.Settings('playerframe').expandedHealth~=true then X.failed=nil end
 local changed=false;for _,r in ipairs(records)do if applyRecord(r)then changed=true end end;return changed
end
local previous=P.ApplySettings
local hooked=false
P.ApplySettings=function(...)
 if applying then return end
 applying=true
 local args={...}
 local ok,err=pcall(function()
  previous(unpack(args))
  if wanted()and not hooked then
   hooked=true
   for _,key in ipairs({'PlayerFrame_ToPlayerArt','PlayerFrame_ToVehicleArt','TargetFrame_CheckClassification','TargetFrame_CheckFaction'})do
    if type(_G[key])=='function'then hooksecurefunc(key,X.Recheck)end
   end
  end
  if X.Apply()then previous(unpack(args))end
  X.Finish()
 end)
 applying=false
 if not ok then
  X.failed=tostring(err)
  if InCombatLockdown()then pcall(X.Restore,true);C.RequestApply('playerframe')else pcall(X.Restore)end
  if E.Print then E.Print('Expanded health: '..X.failed..'. Native layout restored when out of combat.')end
 end
end
function X.Recheck()
 if applying then return end
 if InCombatLockdown()then
  for _,r in ipairs(records)do
   local root,art,bar,name=widgets(r)
   if r.active then
    if vehicle(r)or not supported(r,root,art,bar,name)then restore(r,true)else artwork(r)end
   end
   r.pending=true
  end
  if P.NativeAppearance and P.NativeAppearance.UpdateHealthColors then P.NativeAppearance.UpdateHealthColors()end
  C.RequestApply('playerframe');return
 end
 P.ApplySettings()
end
local fields=C.schemas.playerframe.sections[1].fields
fields[#fields+1]={key='expandedHealth',label='Expanded player / target health',type='toggle',default=false,tooltip='Use tall health and slim power bars, with names above the health bar. Inherits UI and frame scale. Vehicles and special skins keep their native layout.'}
fields[#fields+1]={key='hideExpandedPlayerName',label='Hide player name in expanded view',type='toggle',default=false,visibleWhen={key='expandedHealth',equals=true}}
end

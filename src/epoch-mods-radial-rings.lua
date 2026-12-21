-- Independent radial action menu for the legacy secure-action API.
do
local E=EpochModsStormscion
local C=E.CPA
if not C or not C.RegisterModule then return end
local R={runtime={}}
E.RadialRings=R
local defaults={enabled=false,scale=75,cursor=true,hold=true,animate=true}
local MAX_RINGS,MAX_SLICES=8,12
-- Representative spell IDs. The ring resolves each family against the active spellbook.
local classRings={
 WARRIOR={
  {'Shouts and stance',{6673,469,12328,2457,71,2458}}, -- Battle Shout, Commanding Shout, Sweeping Strikes, stances
  {'Warrior cooldowns',{871,1719,12975,12292,20230,2565}},
 },
 PALADIN={
  {'Blessings',{19740,19742,20217,20911,25782,25894,25898,25899,1044,1022,6940}},
  {'Auras',{465,7294,19746,19876,19888,19891,32223}},
  {'Seals and defense',{21084,20375,20164,20165,20166,642,498,54428}},
 },
 HUNTER={
  {'Aspects',{13165,13163,5118,13159,20043,34074,61846}},
  {'Pet and utility',{883,982,2641,136,19574,5384,19263,34477}},
 },
 ROGUE={
  {'Rogue utility',{1784,921,1804,6770,1725,57934,51722}},
  {'Rogue cooldowns',{5277,1856,2983,31224,13750,13877,14185,14177}},
 },
 PRIEST={
  {'Priest buffs',{588,1243,976,14752,17,6346,21562,27681,27683}},
  {'Priest utility',{1706,528,527,552,10060,33206,34433,47585}},
 },
 DEATHKNIGHT={
  {'Presences',{48266,48263,48265}},
  {'Death Knight utility',{57330,48707,48792,49039,55233,49222,50977,42650}},
 },
 SHAMAN={
  {'Totems',{8071,8075,8143,2484,8512,8177,3599,8190,5394,5675,8166,3738}},
  {'Weapon imbues',{8017,8024,8033,8232,51730}},
  {'Shaman utility',{324,52127,974,2645,546,131,526,2870,16188,30823,2825,32182}},
 },
 MAGE={
  {'Mage buffs',{1459,23028,168,6117,30482,604,1008}},
  {'Mage utility',{130,12051,11426,45438,12042,12472,66,475}},
 },
 WARLOCK={
  {'Warlock buffs',{687,706,28176,5697,693,6229,19028}},
  {'Demons and utility',{688,697,712,691,18708,29858,18540,1122}},
 },
 DRUID={
  {'Druid buffs',{1126,21849,467,16864,29166,22812}},
  {'Shapeshifts',{5487,9634,768,1066,783,24858,33891,33943,40120}},
  {'Druid utility',{20484,2782,2893,1850,5215,5229,16689}},
 },
}
local poisonItems={
 {'Instant Poison',{21927,8928,8927,8926,6950,6949,6947}},
 {'Deadly Poison',{22054,22053,20844,8985,8984,2893,2892}},
 {'Wound Poison',{22055,10922,10921,10920,10918}},
 {'Crippling Poison',{3776,3775}},
 {'Mind-numbing Poison',{9186,6951,5237}},
}
local marks={'Star','Circle','Diamond','Triangle','Moon','Square','Cross','Skull','Clear mark'}
local function starterPacks(class,specialization)
 local packs={}
 local function add(name,actions)
  packs[#packs+1]={name=name,rotation=0,actions=actions,starter=true}
 end
 add('Travel',{{kind='item',id=6948}})
 add('Consumables',{
  {kind='macro',name='AutoPotHP',label='Health potion'},
  {kind='macro',name='AutoPotMP',label='Mana potion'},
  {kind='macro',name='AutoHP',label='Food'},
  {kind='macro',name='AutoMP',label='Drink'},
 })
 local markerActions={}
 for i=1,#marks do markerActions[i]={kind='mark',id=i%#marks}end
 add('Raid marks',markerActions)
 for _,definition in ipairs(classRings[class]or{})do
  local actions={}
  for i,id in ipairs(definition[2])do actions[i]={kind='spell',id=id,autoRank=true}end
  add(definition[1],actions)
 end
 if class=='DRUID'and E.Macros and E.Macros.DruidStarterActions then
  local actions=E.Macros.DruidStarterActions()
  if #actions>0 then
   actions[#actions+1]={kind='spell',id=5217,autoRank=true}
   add('Feral macros',actions)
  end
 end
 if class=='ROGUE'then
  local actions={}
  for i,poison in ipairs(poisonItems)do actions[i]={kind='poison',id=i,label=poison[1]}end
  add('Poisons',actions)
 end
 local recommendations=E.ClassRecommendations and E.ClassRecommendations(specialization)
 if recommendations and recommendations.utility then
  local actions={}
  for _,id in ipairs(recommendations.utility)do
   if not E.SpellRules or E.SpellRules.Available(id)then actions[#actions+1]={kind='spell',id=id,autoRank=true}end
  end
  if #actions>0 then add(recommendations.label..' utility',actions)end
 end
 return packs
end
local function copy(value)return C.Copy(value)end
local function settings()
 local s=E.Settings('rings')
 local scale=tonumber(s.scale)
 s.scale=scale and scale==scale and math.max(45,math.min(135,scale))or defaults.scale
 if s.cursor==nil then s.cursor=defaults.cursor end
 if s.hold==nil then s.hold=defaults.hold end
 if s.animate==nil then s.animate=defaults.animate end
 if type(s.rings)~='table'then s.rings={}end
 return s
end
function R.StarterPacks()
 local names,choices={},{}
 for _,ring in ipairs(settings().rings)do
  if type(ring.name)=='string'then names[ring.name:lower()]=true end
 end
 local class=UnitClass and select(2,UnitClass('player'))
 for _,pack in ipairs(starterPacks(class))do
  if not names[pack.name:lower()]then choices[#choices+1]={label=pack.name,value=pack.name}end
 end
 return choices
end
function R.AddStarterPack(name,specialization)
 if InCombatLockdown and InCombatLockdown()then return false,'Edit rings outside combat.'end
 local s=settings()
 if #s.rings>=MAX_RINGS then return false,'Use at most eight rings.'end
 for _,ring in ipairs(s.rings)do
  if type(ring.name)=='string'and type(name)=='string'and ring.name:lower()==name:lower()then return false,'That ring already exists.'end
 end
 local class=UnitClass and select(2,UnitClass('player'))
 for _,pack in ipairs(starterPacks(class,specialization))do
  if pack.name==name then
   s.rings[#s.rings+1]=pack;R.ApplySettings()
   return true,#s.rings
  end
 end
 return false,'Choose a starter ring.'
end
local function locked()return InCombatLockdown and InCombatLockdown()end
local function conflict()return IsAddOnLoaded and IsAddOnLoaded('OPie')end
local function position(index,count,rotation,radius)
 local angle=math.rad(rotation)+(index-1)*2*math.pi/math.max(1,count)
 return math.sin(angle)*radius,math.cos(angle)*radius
end
R.Position=position
local DEAD_ZONE=.29
local DEFAULT_DISTANCE=94
local QUICK_MOVEMENT_SQ=64
local FADE_IN,FADE_OUT=.27,.37
local SPELL_TOOLTIP_DELAY=.5
local ANNULUS=[[Interface\AddOns\EpochModsStormscion\Media\RadialRings\Annulus]]
local function ringDistance(data)
 local value=tonumber(data.distance)
 if not value or value~=value then return DEFAULT_DISTANCE end
 return math.max(72,math.min(160,value))
end
local function geometry(data,s,count,limit)
 local scale=s.scale/100
 local radius,size=ringDistance(data)*scale,44*scale
 -- Cap icon width to the chord between adjacent slices on dense rings.
 if count>1 then size=math.min(size,1.6*radius*math.sin(math.pi/count))end
 local edge=radius+size/2+12*scale
 if limit and edge>limit then
  local fit=limit/edge
  radius,size,edge=radius*fit,size*fit,limit
 end
 return radius,size,edge,edge*DEAD_ZONE
end
local function sliceAt(x,y,dead,edge,count,rotation)
 local distance=x*x+y*y
 if count==0 or distance<=dead*dead or distance>=edge*edge then return end
 local angle=math.deg(math.atan2(x,y))-rotation
 return math.floor((angle/(360/count)+.5)%count)+1
end
local actionColors={item={.32,.8,.74},macro={.61,.65,.94},mark={1,.76,.34},poison={.47,.82,.38}}
local neutral={.65,.73,.83}
local spellStyle=E.SpellStyle
local function actionColor(action)
 if action.kind~='spell'then return unpack(actionColors[action.kind] or neutral)end
 return unpack(E.SpellSchoolTint(spellStyle(action.id))or neutral)
end
local function selectionBorder(view,tile,r,g,b)
 local border=view.selectionBorder
 if not tile then
  if border then border:Hide()end
  return
 end
 if not border then
  border=CreateFrame('Frame',nil,view)
  border.lines={}
  for _,side in ipairs({'TOP','RIGHT','BOTTOM','LEFT'})do
   local line=border:CreateTexture(nil,'OVERLAY')
   line:SetTexture([[Interface\Buttons\WHITE8X8]])
   line:SetPoint(side,border,side)
   line.side=side
   border.lines[#border.lines+1]=line
  end
  view.selectionBorder=border
 end
 border:ClearAllPoints()
 border:SetPoint('TOPLEFT',tile,'TOPLEFT',-2,2)
 border:SetPoint('BOTTOMRIGHT',tile,'BOTTOMRIGHT',2,-2)
 border:SetFrameLevel(tile:GetFrameLevel()+1)
 local length=tile:GetWidth()+4
 local thickness=math.max(2,tile:GetWidth()*.05)
 for _,line in ipairs(border.lines)do
  if line.side=='TOP'or line.side=='BOTTOM'then line:SetSize(length,thickness)
  else line:SetSize(thickness,length-2*thickness)end
  line:SetVertexColor(.32+r*.68,.32+g*.68,.32+b*.68,1)
 end
 border:Show()
end
-- Each wedge has a filtered alpha edge on the diagonal and the same radial
-- fade. Rotate its UVs in place so both the live wheel and editor pool one
-- region per action.
local function layoutMesh(mesh,count,rotation)
 if count==mesh.count and rotation==mesh.rotation then return end
 mesh.count,mesh.rotation=count,rotation
 local path=count>1 and ANNULUS..count or ANNULUS
 local loaded=true
 for index=1,count do
  local texture=mesh.slices[index]
  if not texture then
   texture=mesh:CreateTexture(nil,'BACKGROUND');texture:SetAllPoints(mesh);mesh.slices[index]=texture
  end
  local ok=texture:SetTexture(path,false,false)
  loaded=loaded and ok~=false and texture:GetTexture()~=nil
  local angle=math.rad(rotation)+(index-1)*2*math.pi/count
  local c,s=math.cos(angle)*.5,math.sin(angle)*.5
  texture:SetTexCoord(.5-c-s,.5+s-c,.5-c+s,.5+s+c,.5+c-s,.5-s-c,.5+c+s,.5-s+c)
  texture:Show()
 end
 for i=count+1,#mesh.slices do mesh.slices[i]:Hide()end
 if not loaded then
  -- New media may need a client restart. Keep the action icons usable.
  for i=1,count do mesh.slices[i]:Hide()end
 end
end
local function selectionColor(view,index)
 if view.selectionUnavailable then return .58,.58,.58 end
 return unpack(view.colors[index])
end
local function tintSlice(view,index,selected)
 local mesh=view.mesh
 if not mesh then return end
 local slice=mesh.slices[index]
 local r,g,b,alpha=.53,.55,.58,.33
 if selected then r,g,b=selectionColor(view,index);alpha=.50 end
 if slice then slice:SetVertexColor(r,g,b,alpha)end
end
local function highlight(view,index,unavailable)
 if view.selected==index and view.selectionUnavailable==unavailable then return end
 if view.selected and view.selected~=index then tintSlice(view,view.selected,false)end
 view.selected,view.selectionUnavailable=index,unavailable
 if index then
  tintSlice(view,index,true)
  selectionBorder(view,view.tiles[index],selectionColor(view,index))
 else selectionBorder(view)end
end
local function paintWedges(view,actions,rotation,mesh)
 highlight(view,nil)
 if not mesh then
  mesh=CreateFrame('Frame',nil,view)
  mesh.slices={}
 end
 if mesh.wheel~=view then
  mesh:SetParent(view)
  mesh:ClearAllPoints();mesh:SetAllPoints(view)
  mesh:SetFrameLevel(view:GetFrameLevel())
  mesh.wheel=view
 end
 view.mesh=mesh
 view.colors=view.colors or {}
 view.wedgeCount,view.rotation=#actions,rotation
 layoutMesh(mesh,#actions,rotation)
 for i,action in ipairs(actions)do
  local color=view.colors[i] or {}
  color[1],color[2],color[3]=actionColor(action)
  view.colors[i]=color
  tintSlice(view,i,false)
 end
 return mesh
end
local function cursorIn(frame)
 local cx,cy=frame:GetCenter()
 if not cx or not cy then return end
 local x,y=GetCursorPosition()
 local scale=frame:GetEffectiveScale()
 return x/scale-cx,y/scale-cy
end
local labelMeasure
local function fitLabel(label,text,width,wrapWidth)
 label:SetWordWrap(false)
 if wrapWidth then label:SetWidth(width);label:SetHeight(0)end
 if not text or text==''or not width or width<=0 then return end
 local path,size,flags=label:GetFont()
 if not path or not size then return end
 if not labelMeasure then
  labelMeasure=UIParent:CreateFontString(nil,'ARTWORK');labelMeasure:Hide()
  if labelMeasure.SetNonSpaceWrap then labelMeasure:SetNonSpaceWrap(true)end
 end
 local originalSize=size
 local minSize=math.min(size,8)
 labelMeasure:SetWidth(0)
 labelMeasure:SetWordWrap(false)
 labelMeasure:SetFont(path,size,flags)
 labelMeasure:SetText(text)
 if wrapWidth and labelMeasure:GetStringWidth()>width then
  label:SetWordWrap(true)
  label:SetWidth(wrapWidth)
  labelMeasure:SetWidth(wrapWidth)
  labelMeasure:SetWordWrap(true)
  while size>minSize and labelMeasure:GetStringHeight()>size*2+2 do
   size=math.max(minSize,size-1)
   labelMeasure:SetFont(path,size,flags)
  end
  label:SetHeight(size*2+2)
 elseif not wrapWidth then
  while size>minSize and labelMeasure:GetStringWidth()>width do
   size=math.max(minSize,size-1)
   labelMeasure:SetFont(path,size,flags)
  end
  label:SetWordWrap(labelMeasure:GetStringWidth()>width)
 end
 if size~=originalSize then label:SetFont(path,size,flags)end
end
local knownSpells
local function spellbook()
 if E.SpellRules then return E.SpellRules.Spellbook()end
 if knownSpells then return knownSpells end
 local known={}
 local book=BOOKTYPE_SPELL or'spell'
 for tab=1,GetNumSpellTabs and GetNumSpellTabs()or 0 do
  local _,_,offset,count=GetSpellTabInfo(tab)
  for slot=offset+1,offset+count do
   local name,rank=GetSpellName(slot,book)
   if name then
    local entry=known[name]or{ranks={}}
    rank=rank or ''
   entry.ranks[rank]=slot
    local number=tonumber(rank:match('%d+'))or 0
    if not entry.number or number>=entry.number then
     local link=GetSpellLink and GetSpellLink(slot,book)
     entry.highest,entry.number,entry.id=rank,number,link and tonumber(link:match('spell:(%d+)'))
    end
    known[name]=entry
   end
  end
 end
 knownSpells=known
 return known
end
local function bestPoison(family)
 for _,id in ipairs(poisonItems[family][2])do
  if GetItemCount and (GetItemCount(id)or 0)>0 then return id end
 end
end
local function storedMacro(action)
 return action.storedID and E.Macros and E.Macros.GetStored(action.storedID)
end
local function available(action)
 if action.kind=='spell'then
  local name,rank,icon=GetSpellInfo(action.id or action.name)
  local known=name and spellbook()[name]
  rank=action.rank or rank or ''
  if known and (action.autoRank or known.ranks[rank])then
   return {kind='spell',id=action.autoRank and known.id or action.id,name=name,
    rank=action.autoRank and known.highest or rank,icon=icon,
    slot=known.ranks[action.autoRank and known.highest or rank]}
  end
 elseif action.kind=='poison'then
  local item=bestPoison(action.id)
  if item then return {kind='item',id=item,name=action.label}end
 elseif action.kind=='macro'then
  if action.storedID then return storedMacro(action) and action end
  local id=GetMacroIndexByName(action.name)
  if id and id>0 then return action end
 else return action end
end
local function ringActions(ring,editor)
 local actions,slots={},{}
 for i,action in ipairs(ring.actions)do
  local resolved=available(action)
  if resolved or editor and not ring.starter then
   actions[#actions+1]=resolved or action
   slots[#slots+1]=i
  end
 end
 return actions,slots
end
local stock={}
local function refreshPoisonStock()
 local changed=false
 for i=1,#poisonItems do
  local id=bestPoison(i)
  if id~=stock[i]then stock[i]=id;changed=true end
 end
 return changed
end
local function caption(action)
 if action.kind=='spell'then
  if action.icon then return action.name,action.icon,action.rank end
  local name,rank,icon=GetSpellInfo(action.id or action.name)
  return name or action.name,icon,action.rank or rank
 elseif action.kind=='item'then
  local name,_,_,_,_,_,_,_,_,icon=GetItemInfo(action.id)
  return name or action.name or ('Item '..action.id),icon
 elseif action.kind=='macro'then
  if action.storedID then
   local entry=storedMacro(action)
   return action.label or (entry and entry.name) or action.name,entry and entry.texture
  end
  local id=GetMacroIndexByName(action.name)
  if id and id>0 then
   local name,icon=GetMacroInfo(id)
   return action.label or name,icon
  end
  return action.label or action.name
 elseif action.kind=='mark'then
  return marks[action.id==0 and #marks or action.id],
   action.id==0 and [[Interface\Buttons\UI-GroupLoot-Pass-Up]] or ([[Interface\TargetingFrame\UI-RaidTargetingIcon_]]..action.id)
 elseif action.kind=='poison'then return action.label
 end
end
local function setAction(button,action,name,rank)
 button:SetAttribute('type',nil)
 button:SetAttribute('macro',nil)
 button:SetAttribute('macrotext',nil)
 if not action then button:Hide();return end
 if action.kind=='spell'and name then
  button:SetAttribute('spell',rank and rank~=''and name..'('..rank..')'or name)
  button:SetAttribute('type','spell')
 elseif action.kind=='item'then
  button:SetAttribute('item','item:'..action.id)
  button:SetAttribute('type','item')
 elseif action.kind=='macro'then
  if action.storedID then
   local entry=storedMacro(action)
   if entry then button:SetAttribute('macrotext',entry.body);button:SetAttribute('type','macro')end
  else
   local id=GetMacroIndexByName(action.name)
   if id and id>0 then button:SetAttribute('macro',id);button:SetAttribute('type','macro')end
  end
 elseif action.kind=='mark'then
  button:SetAttribute('macrotext',('/run if UnitExists("target") then SetRaidTarget("target",%d) end'):format(action.id))
  button:SetAttribute('type','macro')
 end
 button:Show()
end
-- Both protected inputs use this angular hit test. The mouse surface handles
-- clicks in the full wedge, while the key can commit a direction on release.
local pickSnippet=[=[
 local dx,dy=x-t:GetAttribute('originX'),y-t:GetAttribute('originY')
 local dist=dx*dx+dy*dy
 local dead,edge=t:GetAttribute('dead'),t:GetAttribute('selectionEdge')
 local count=t:GetAttribute('count')
 if count>0 and dist>dead*dead and dist<edge*edge then
  local angle=math.deg(math.atan2(dx,dy))-t:GetAttribute('rotation')
  local index=math.floor((angle/(360/count)+.5)%count)+1
  return 'radial'..index,index
 end
]=]
local triggerScript=[=[
 local ring=self:GetFrameRef('ring')
 local state=self:GetFrameRef('state')
 local area=self:GetFrameRef('area')
 local width,height=self:GetAttribute('width'),self:GetAttribute('height')
 local mx,my=area:GetMousePosition()
 local x,y=mx and mx*width,my and my*height
 if down then
  if self:GetAttribute('pressed') then return false end
  self:SetAttribute('pressed',true)
  if ring:IsShown() then
   self:SetAttribute('closing',not self:GetAttribute('hold'))
   return false
  end
  local id=self:GetAttribute('ringIndex')
  local previous=state:GetAttribute('openRing')
  if previous and previous~=id then
   local old=state:GetFrameRef('ring'..previous)
   if old then old:Hide()end
  end
  self:SetAttribute('closing',nil)
  self:SetAttribute('pressX',x)
  self:SetAttribute('pressY',y)
  local cx,cy=width/2,height/2
  if x and y and self:GetAttribute('cursor') then cx,cy=x,y end
  local edge=self:GetAttribute('edge')
  cx=math.max(edge,math.min(width-edge,cx))
  cy=math.max(edge,math.min(height-edge,cy))
  ring:ClearAllPoints()
  ring:SetPoint('CENTER',area,'BOTTOMLEFT',cx,cy)
  self:SetAttribute('originX',cx)
  self:SetAttribute('originY',cy)
  ring:Show()
  state:SetAttribute('openRing',id)
  self:GetFrameRef('cancelOwner'):SetBindingClick(true,'BUTTON2',self:GetAttribute('surfaceName'),'RightButton')
  return false
 end
 self:SetAttribute('pressed',nil)
 if not ring:IsShown() then return false end
 if self:GetAttribute('closing') then return button,false end
 local px,py=self:GetAttribute('pressX'),self:GetAttribute('pressY')
 local remembered=self:GetAttribute('lastUsed')
 if remembered and x and y and px and py then
  local dx,dy=x-px,y-py
  if dx*dx+dy*dy<=self:GetAttribute('quickMovementSq') then
   return 'radial'..remembered,remembered
  end
 end
 if not self:GetAttribute('hold') then return false end
 if x and y then
  local t=self
]=]..pickSnippet..[=[
 end
 return button,false
]=]
local surfaceScript=[=[
 local t=self:GetFrameRef('trigger')
 if not t:GetFrameRef('ring'):IsShown() then return false end
 if button=='RightButton' then return button,false end
 if button~='LeftButton' or down then return false end
 local mx,my=t:GetFrameRef('area'):GetMousePosition()
 if mx and my then
  local x,y=mx*t:GetAttribute('width'),my*t:GetAttribute('height')
]=]..pickSnippet..[=[
 end
 return button,false
]=]
local closeTrigger=[=[
 local t=self:GetFrameRef('trigger') or self
 if type(message)=='number' then
  t:SetAttribute('lastUsed',t:GetAttribute('quick'..message) and message or nil)
 end
 t:SetAttribute('closing',nil)
 t:GetFrameRef('ring'):Hide()
 local state=t:GetFrameRef('state')
 if state:GetAttribute('openRing')==t:GetAttribute('ringIndex') then
  t:GetFrameRef('cancelOwner'):ClearBinding('BUTTON2')
  state:SetAttribute('openRing',nil)
 end
]=]
local function decorate(button)
 local icon=button:CreateTexture(nil,'ARTWORK')
 icon:SetTexCoord(.08,.92,.08,.92);button.icon=icon
 local rim=button:CreateTexture(nil,'OVERLAY')
 rim:SetTexture([[Interface\Buttons\UI-Quickslot2]])
 rim:SetAllPoints(button)
 rim:SetTexCoord(12/64,51/64,12/64,51/64)
end
local function sizeIcon(button,size)
 local iconSize=size*.85
 button:SetSize(size,size)
 button.iconSize=iconSize
 button.icon:ClearAllPoints()
 button.icon:SetPoint('CENTER',button,'CENTER')
 button.icon:SetWidth(iconSize);button.icon:SetHeight(iconSize)
end
-- A non-secure sample. Only the artwork and hit testing are shared with live rings.
function R.RenderSetupSample(view)
 local wheel=view.ringSample
 if not wheel then
  wheel=CreateFrame('Frame',nil,view);view.ringSample=wheel
  wheel:SetPoint('CENTER');wheel:EnableMouse(true)
  local icons={'INV_Potion_54','INV_Misc_Food_15','INV_Drink_07','INV_Misc_Bandage_08','INV_Potion_76','INV_Misc_Rune_01'}
  local actions={}
  wheel.tiles={}
  for i,key in ipairs(icons)do
   actions[i]={kind='item'}
   local tile=CreateFrame('Frame',nil,wheel);wheel.tiles[i]=tile
   decorate(tile);tile.icon:SetTexture([[Interface\Icons\]]..key)
  end
  paintWedges(wheel,actions,0)
  local center=wheel:CreateTexture(nil,'OVERLAY')
  center:SetPoint('CENTER');center:SetTexCoord(.08,.92,.08,.92)
  wheel.centerIcon=center
  local function selectSlice(index)
   if wheel.selected==index then return end
   highlight(wheel,index)
   if index then center:SetTexture(wheel.tiles[index].icon:GetTexture());center:Show()
   else center:Hide()end
  end
  local function hover()
   local x,y=cursorIn(wheel)
   if x then selectSlice(sliceAt(x,y,wheel.dead,wheel.edge,wheel.wedgeCount,0))end
  end
  local function idle()
   wheel:SetScript('OnUpdate',nil);selectSlice(1)
  end
  wheel:SetScript('OnEnter',function()wheel:SetScript('OnUpdate',hover);hover()end)
  wheel.resetSample=idle
  wheel:SetScript('OnLeave',idle)
  wheel:SetScript('OnHide',idle)
 end
 local edge=math.min(view:GetHeight(),view:GetWidth())/2-4
 wheel.edge,wheel.dead=edge,edge*DEAD_ZONE
 wheel:SetSize(edge*2,edge*2);wheel.centerIcon:SetSize(edge*.36,edge*.36)
 highlight(wheel,nil)
 for i,tile in ipairs(wheel.tiles)do
  local x,y=position(i,#wheel.tiles,0,edge*.68)
  sizeIcon(tile,edge*.48);tile:ClearAllPoints();tile:SetPoint('CENTER',wheel,'CENTER',x,y)
 end
 wheel:Show()
 wheel.resetSample()
end
local function itemID(link)
 if type(link)=='string'then return tonumber(link:match('item:(%d+)'))end
end
local function macroSpellSlot(name,rank)
 if type(name)=='number'then name,rank=GetSpellInfo(name)end
 if type(name)~='string'then return end
 local family=spellbook()[name]
 if not family then
  local canonical=GetSpellInfo(name)
  family=canonical and spellbook()[canonical]
 end
 if family then return family.ranks[rank and rank~=''and rank or family.highest]end
end
local function displayMacro(action)
 local entry=storedMacro(action)
 local id=not action.storedID and GetMacroIndexByName(action.name)
 if not entry and (not id or id==0)then return end
 local body=entry and entry.body
 if not entry then
  local _,_,native=GetMacroInfo(id)
  body=E.ResolveMacroBody and E.ResolveMacroBody(native) or native
  -- A ring-only AutoMP/AutoHP can retain the native tooltip association
  -- for an exhausted item after EditMacro. Read the single /use directly.
  if action.name=='AutoMP'or action.name=='AutoHP'then
   local item=body and tonumber(body:match('^%s*#showtooltip[^\r\n]*[\r\n]+%s*/use%s+item:(%d+)%s*$'))
   if item then return nil,item,nil,true end
  end
 end
 if id and GetMacroItem then
  local name,link=GetMacroItem(id)
  local item=itemID(link)or itemID(name)
  if item then return nil,item end
 end
 if id and GetMacroSpell then
  local name,rank,spellID=GetMacroSpell(id)
  local slot=macroSpellSlot(name,rank)
  if slot then return slot,nil,spellID or type(name)=='number'and name end
 end
 -- Macros used only in a ring can lack a native tooltip association. Inspect
 -- their active display command without executing it or changing the macro.
 for line in (body or ''):gmatch('[^\r\n]+')do
  local command,options=line:match('^%s*([/#]%a+)%s+(.+)$')
  if command then command=command:lower()end
  if command=='#showtooltip'or command=='/use'or command=='/cast'or command=='/castsequence'then
   local value
   if SecureCmdOptionParse then value=SecureCmdOptionParse(options)
   elseif not options:find('[',1,true)and not options:find(';',1,true)then value=options end
   if value and value~=''then
    local item
    if command=='/castsequence'then
     if QueryCastSequence then
      local step,sequenceItem,sequenceSpell=QueryCastSequence(value)
      item=itemID(sequenceItem)
      if not item and (step==nil or step==1)then
       item=itemID((value:gsub('^reset=[^%s]+%s+','')):match('^[^,]+'))
      end
      value=sequenceSpell
     else value=value:gsub('^reset=[^%s]+%s+',''):match('^[^,]+')end
    end
    item=item or itemID(value)
    if not item and value then
     local _,link=GetItemInfo(value)
     item=itemID(link)
    end
    if item then return nil,item end
    if value then
     local name,rank=value:match('^%s*(.-)%s*%(([^()]*)%)%s*$')
     local slot=macroSpellSlot(name or value,rank)
     if slot then return slot end
    end
   end
  end
 end
end
local function refreshMacroActions(record)
 for i,action in ipairs(record.actions)do
  if action.kind=='macro'then
   local tile=record.icons[i]
   local preferred
   tile.actionSlot,tile.actionItem,tile.macroSpellID,preferred=displayMacro(action)
   local _,icon=caption(action)
   local placeholder=not icon or type(icon)=='string'and icon:lower():find('inv_misc_questionmark',1,true)
   local item=tile.actionItem
   if item and (preferred or placeholder)then
    icon=GetItemIcon and GetItemIcon(item)or select(10,GetItemInfo(item))or icon
   end
   icon=icon or [[Interface\Icons\INV_Misc_QuestionMark]]
   if tile.macroIcon~=icon then tile.macroIcon=icon;tile.icon:SetTexture(icon)end
  end
 end
end
local function paintItemCounts(record)
 for i=1,#record.actions do
  local tile=record.icons[i]
  local quantity
  local item=tile.actionItem
  if item and GetItemCount then
   local count=GetItemCount(item)or 0
   local stackSize=count<=1 and GetItemInfo and select(8,GetItemInfo(item))
   if count>1 or (tonumber(stackSize)or 0)>1 then quantity=count end
  end
  if quantity and not tile.itemCount then
   local overlay=CreateFrame('Frame',nil,tile)
   overlay:SetAllPoints(tile);overlay:SetFrameLevel(tile:GetFrameLevel()+3);overlay:EnableMouse(false)
   tile.itemCount=overlay:CreateFontString(nil,'OVERLAY','NumberFontNormalSmall')
   tile.itemCount:SetPoint('BOTTOMRIGHT',tile.icon,'BOTTOMRIGHT',1,0)
  end
  if tile.itemCount then tile.itemCount:SetText(quantity and tostring(quantity)or '')end
 end
end
local function activeCooldown(start,duration,enabled,now)
 return start and start>0 and duration and duration>0 and enabled~=0 and enabled~=false and start+duration>now
end
local function ringGCD(now)
 if not GetSpellCooldown then return end
 local start,duration,enabled=GetSpellCooldown(61304)
 if activeCooldown(start,duration,enabled,now)then return start,duration end
end
local function actionCooldown(action,tile,now,gcdStart,gcdDuration)
 local slot,item=tile.actionSlot,tile.actionItem
 local spellID=action.kind=='spell'and action.id or tile.macroSpellID
 local book=BOOKTYPE_SPELL or'spell'
 local start,duration,enabled
 if slot and GetSpellCooldown then
  start,duration,enabled=GetSpellCooldown(slot,book)
  if enabled==0 or enabled==false then return nil,nil,nil,true end
  if activeCooldown(start,duration,enabled,now)then
   local gcd=gcdStart and math.abs(start-gcdStart)<.01 and math.abs(duration-gcdDuration)<.01
   return start,duration,gcd
  end
  if gcdStart and enabled~=0 and enabled~=false then
   if not spellID and GetSpellLink then
    local link=GetSpellLink(slot,book)
    spellID=link and tonumber(link:match('spell:(%d+)'))
   end
   local _,usesGCD=spellStyle(spellID)
   if usesGCD then return gcdStart,gcdDuration,true end
  end
 elseif item and GetItemCooldown then
  start,duration,enabled=GetItemCooldown(item)
  if enabled==0 or enabled==false then return nil,nil,nil,true end
  if activeCooldown(start,duration,enabled,now)then return start,duration end
 end
end
local function spellUsability(slot,book)
 local usable,noMana=IsUsableSpell(slot,book)
 if usable==nil and noMana==nil then
  local name,rank=GetSpellName(slot,book)
  if name then return IsUsableSpell(rank and rank~=''and name..'('..rank..')'or name)end
 end
 return usable,noMana
end
local selectionStatuses={
 mana={'OOM',.63,.78,.95},
 power={'Low',.87,.76,.54},
 range={'‹ ›',.88,.65,.55},
 cooldown={'CD',.87,.76,.54},
 missing={'×',.78,.81,.85},
 unusable={'×',.78,.81,.85},
}
local blockedGlyph=[[Interface\RAIDFRAME\ReadyCheck-NotReady]]
local function powerStatus()
 local power=UnitPowerType and UnitPowerType('player')
 return (not power or power==0)and 'mana'or 'power'
end
local function actionStatus(record,index,now,gcdStart,gcdDuration)
 local tile=record.icons[index]
 local slot,item=tile.actionSlot,tile.actionItem
 local unusable
 if item then
  if GetItemCount and (GetItemCount(item)or 0)==0 and not (IsEquippedItem and IsEquippedItem(item))then return 'missing' end
  if IsUsableItem then
   local usable,noMana=IsUsableItem(item)
   if noMana==true or noMana==1 then return powerStatus()end
   unusable=usable~=true and usable~=1
  end
 elseif slot then
  local book=BOOKTYPE_SPELL or'spell'
  if IsUsableSpell then
   local usable,noMana=spellUsability(slot,book)
   if noMana==true or noMana==1 then return powerStatus()end
   unusable=usable~=true and usable~=1
  end
  if IsSpellInRange and UnitExists('target')then
   local inRange=IsSpellInRange(slot,book,'target')
   if inRange==0 or inRange==false then return 'range' end
  end
 else return
 end
 local start,_,_,disabled=actionCooldown(record.actions[index],tile,now,gcdStart,gcdDuration)
 if start then return 'cooldown' end
 if disabled or unusable then return 'unusable' end
end
local function paintAvailability(record)
 local now=GetTime()
 local gcdStart,gcdDuration=ringGCD(now)
 for i=1,#record.actions do
  local tile=record.icons[i]
  local status=actionStatus(record,i,now,gcdStart,gcdDuration)
  local unavailable=status~=nil
  tile.actionStatus=status
  if tile.unavailable~=unavailable then
   tile.icon:SetDesaturated(unavailable)
   local shade=unavailable and .55 or 1
   tile.icon:SetVertexColor(shade,shade,shade)
   tile.unavailable=unavailable
  end
 end
end
local function paintCooldowns(record)
 local D=E.Cooldowns
 local policy=D and D.Policy and D.Policy('rings')
 local enabled=D and D.Enabled and D.Enabled()
 local alpha=policy and (enabled and policy.alpha or 1)or D and D.SwipeOpacity and D.SwipeOpacity(true)or 1
 local numbers=enabled and (policy and policy.text or not policy and D.cfg.text and D.cfg.actions)
 local now=GetTime()
 local gcdStart,gcdDuration
 if alpha>0 or numbers then gcdStart,gcdDuration=ringGCD(now)end
 for i,action in ipairs(record.actions)do
  local tile=record.icons[i];local cd=tile.cooldown
  local start,duration,gcd
  if alpha>0 or numbers then start,duration,gcd=actionCooldown(action,tile,now,gcdStart,gcdDuration)end
  if start and (alpha>0 or numbers and not gcd and duration>1.5)then
   if not cd then
    cd=CreateFrame('Cooldown',nil,tile,'CooldownFrameTemplate');tile.cooldown=cd
    cd:SetAllPoints(tile.icon);cd:EnableMouse(false);cd.noCooldownCount=true
    if cd.SetDrawEdge then cd:SetDrawEdge(false)end
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true)end
   end
   local shared=enabled and D.RegisterRing and D.RegisterRing(tile,cd)
   local changed
   if shared then changed=shared.globalRecovery~=gcd;shared.globalRecovery=gcd
   else cd:SetAlpha(alpha)end
   if cd.start~=start or cd.duration~=duration then
    cd.start,cd.duration=start,duration
    CooldownFrame_SetTimer(cd,start,duration,1)
   end
   cd:Show()
   if shared then
    if shared.start~=start or shared.duration~=duration then D.Capture(shared,start,duration,1)
    elseif changed then D.Paint(shared,now)end
   end
  elseif cd then cd:Hide();cd.start=nil end
 end
end
function R.RefreshTimerPresentation()
 for _,record in ipairs(R.runtime)do
  if record.ring:IsShown()then paintCooldowns(record)end
 end
end
local cooldownEvents={'ACTIONBAR_UPDATE_COOLDOWN','SPELL_UPDATE_COOLDOWN','BAG_UPDATE_COOLDOWN'}
local macroEvents={'MODIFIER_STATE_CHANGED','PLAYER_TARGET_CHANGED','UPDATE_SHAPESHIFT_FORM','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','UPDATE_MACROS'}
local function watchActions(record,enabled)
 local view=record.view
 local watch=enabled and view.RegisterEvent or view.UnregisterEvent
 for _,event in ipairs(cooldownEvents)do watch(view,event)end
 if record.hasItems or record.hasMacros then watch(view,'BAG_UPDATE')end
 if record.hasMacros then
  for _,event in ipairs(macroEvents)do watch(view,event)end
 end
end
local function paintSpellCorners(record)
 local M=E.PlayerFrame
 if not M then return end
 local showRange,showMana,fraction,strength=M.ActionCornerStyle()
 local referenceWidth,referenceHeight
 if showRange or showMana then
  referenceWidth,referenceHeight=M.ActionCornerSize(record.view,fraction)
 end
 local target=showRange and IsSpellInRange and UnitExists('target')
 local book=BOOKTYPE_SPELL or'spell'
 for i=1,#record.actions do
  local tile=record.icons[i]
  local slot=tile.actionSlot
  local rangeShown,manaShown
  if slot and target then
   local inRange=IsSpellInRange(slot,book,'target')
   rangeShown=inRange==0 or inRange==false
  end
  if slot and showMana and IsUsableSpell then
   local _,noMana=spellUsability(slot,book)
   manaShown=noMana==true or noMana==1
  end
  if (rangeShown or manaShown)and not tile.corners then
   local host=CreateFrame('Frame',nil,tile)
   host:SetAllPoints(tile);host:SetFrameLevel(tile:GetFrameLevel()+2);host:EnableMouse(false)
   tile.corners=M.CreateActionCorners(host,tile.icon)
  end
  if tile.corners then
   M.PaintActionCorners(tile.corners,rangeShown,manaShown,fraction,strength,tile.iconSize,referenceWidth,referenceHeight)
  end
 end
end
local function fadeTo(view,target,duration)
 if duration==0 then
  view.fadeTo=nil;view.alpha=target;view:SetAlpha(target)
  if target>0 then view:Show()else view:Hide()end
  return
 end
 local alpha=view.alpha or 0
 view.fadeFrom,view.fadeTo,view.fadeLength,view.fadeTime=alpha,target,duration,0
 if target>0 then view:Show()end
end
local function stepFade(view,elapsed)
 if not view.fadeTo then return end
 view.fadeTime=math.min(view.fadeLength,view.fadeTime+elapsed)
 local pct=view.fadeTime/view.fadeLength
 local smooth=pct*pct*(3-2*pct)
 local alpha=view.fadeFrom+(view.fadeTo-view.fadeFrom)*smooth
 view.alpha=alpha;view:SetAlpha(alpha)
 if pct<1 then return end
 view.fadeTo=nil
 if alpha==0 then view:Hide()end
end
local function resetView(view)
 view.fadeTo=nil;view.alpha=0
 view:SetAlpha(0);view:Hide()
end
local function createBase()
 if R.owner then return end
 local owner=CreateFrame('Frame','StormUIRadialBindingOwner',UIParent,'SecureHandlerBaseTemplate')
 R.owner=owner
 R.cancelOwner=CreateFrame('Frame',nil,UIParent,'SecureHandlerBaseTemplate')
 local area=CreateFrame('Frame',nil,UIParent,'SecureHandlerBaseTemplate')
 area:SetAllPoints(UIParent)
 R.area=area
end
local liveMesh
local function createRing(index)
 local record=R.runtime[index]
 if record then return record end
 local ring=CreateFrame('Frame',nil,UIParent,'SecureHandlerBaseTemplate')
 ring:SetFrameStrata('DIALOG');ring:Hide()
 local view=CreateFrame('Frame',nil,UIParent)
 view:SetFrameStrata('DIALOG');view:EnableMouse(false)
 view.stormFixedTooltipAnchor=true
 resetView(view)
 local label=view:CreateFontString(nil,'ARTWORK','GameFontNormal')
 label:SetPoint('CENTER');label:SetJustifyH('CENTER');label:SetJustifyV('MIDDLE')
 if label.SetNonSpaceWrap then label:SetNonSpaceWrap(true)end
 local labelPath,labelSize,labelFlags=label:GetFont()
 local function setCenterName(text)
  if labelPath then label:SetFont(labelPath,labelSize,labelFlags)end
  fitLabel(label,text,view.dead*1.82,view.centerWrapWidth)
  label:SetText(text)
 end
 local glyph=view:CreateTexture(nil,'ARTWORK')
 glyph:SetPoint('CENTER');glyph:SetTexture(blockedGlyph);glyph:Hide()
 if glyph.SetDesaturated then glyph:SetDesaturated(true)end
 glyph:SetVertexColor(.78,.81,.85,.86)
 local trigger=CreateFrame('Button','StormUIRadialKey'..index,UIParent,'SecureActionButtonTemplate')
 trigger:SetSize(1,1);trigger:SetPoint('BOTTOMLEFT',UIParent,'BOTTOMLEFT',-2,-2)
 trigger:SetAttribute('ringIndex',index)
 SecureHandlerSetFrameRef(trigger,'area',R.area)
 SecureHandlerSetFrameRef(trigger,'ring',ring)
 SecureHandlerSetFrameRef(trigger,'state',R.owner)
 SecureHandlerSetFrameRef(trigger,'cancelOwner',R.cancelOwner)
 SecureHandlerSetFrameRef(R.owner,'ring'..index,ring)
 SecureHandlerWrapScript(trigger,'OnClick',R.owner,triggerScript,closeTrigger)
 local surface=CreateFrame('Button','StormUIRadialSurface'..index,ring,'SecureActionButtonTemplate')
 trigger:SetAttribute('surfaceName',surface:GetName())
 surface:SetAllPoints(R.area);surface:EnableMouse(true)
 surface:RegisterForClicks('LeftButtonUp','RightButtonDown','RightButtonUp')
 SecureHandlerSetFrameRef(surface,'trigger',trigger)
 SecureHandlerWrapScript(surface,'OnClick',R.owner,surfaceScript,closeTrigger)
 record={ring=ring,view=view,label=label,statusGlyph=glyph,trigger=trigger,surface=surface,buttons={},icons={},names={},sourceActions={}}
 view.tiles=record.icons
 local cornerElapsed=0
 local hoveredSlice,hoverStart
 local function resetSpellTooltip(index)
  if GameTooltip and GameTooltip:GetOwner()==view then GameTooltip:Hide()end
  hoveredSlice,hoverStart=index,index and GetTime()
 end
 local function updateSpellTooltip(index)
  local action=index and record.actions[index]
  if not action or action.kind~='spell'then index=nil end
  if index~=hoveredSlice then resetSpellTooltip(index);return end
  local tip=GameTooltip
  if not index or not tip or GetTime()-hoverStart<SPELL_TOOLTIP_DELAY then return end
  if tip:IsShown()then
   local owner=tip:GetOwner()
   if owner and owner~=WorldFrame and owner~=UIParent then return end
   if not tip.GetUnit or not select(2,tip:GetUnit())then return end
   tip:Hide()
  end
  tip:SetOwner(view,'ANCHOR_NONE')
  tip:ClearAllPoints()
  tip:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',-12,12)
  tip:ClearLines()
  tip:SetSpell(action.slot,BOOKTYPE_SPELL or 'spell')
  tip:Show()
 end
 local function updateSelection(refresh)
  local x,y=cursorIn(view)
  local index,hovered
  if x then
   hovered=sliceAt(x,y,view.dead,view.selectionEdge,view.wedgeCount,view.rotation)
   index=hovered
   local remembered=trigger:GetAttribute('pressed')and trigger:GetAttribute('lastUsed')
   local px,py=trigger:GetAttribute('pressX'),trigger:GetAttribute('pressY')
   if remembered and px and py then
    local dx,dy=x+trigger:GetAttribute('originX')-px,y+trigger:GetAttribute('originY')-py
    if dx*dx+dy*dy<=QUICK_MOVEMENT_SQ then index=remembered end
   end
  end
  updateSpellTooltip(hovered==index and hovered or nil)
  local changed=index~=view.selected
  if not changed and not refresh then return end
  local status=index and record.icons[index].actionStatus
  if not changed and view.selectionStatus==status then return end
  view.selectionStatus=status
  highlight(view,index,status and true or nil)
  local readout=status and selectionStatuses[status]
  if (status=='unusable'or status=='missing')and glyph:GetTexture()then
   setCenterName('');glyph:Show()
  elseif readout then
   glyph:Hide()
   setCenterName(readout[1]);label:SetTextColor(readout[2],readout[3],readout[4])
  else
   glyph:Hide()
   local color=NORMAL_FONT_COLOR
   setCenterName(record.names[index]or '')
   label:SetTextColor(color and color.r or 1,color and color.g or .82,color and color.b or 0)
  end
 end
 ring:SetScript('OnShow',function()
  view:ClearAllPoints()
  view:SetPoint('CENTER',R.area,'BOTTOMLEFT',trigger:GetAttribute('originX'),trigger:GetAttribute('originY'))
  if liveMesh and liveMesh.wheel~=view then
   local previous=liveMesh.wheel
   highlight(previous,nil)
   resetView(previous)
   previous.mesh=nil
  end
  liveMesh=paintWedges(view,record.actions,record.data.rotation,liveMesh)
  view.selectionStatus=nil
  setCenterName('');glyph:Hide()
  fadeTo(view,1,record.animate and FADE_IN or 0)
  watchActions(record,true)
  if record.hasMacros then refreshMacroActions(record)end
  paintCooldowns(record)
  paintItemCounts(record)
  paintAvailability(record)
  cornerElapsed=0;paintSpellCorners(record)
  updateSelection()
 end)
 ring:SetScript('OnHide',function()
  resetSpellTooltip()
  watchActions(record,false)
  if view:IsShown()then fadeTo(view,0,record.animate and FADE_OUT or 0)end
 end)
 view:SetScript('OnEvent',function(_,event,bag)
  if not ring:IsShown()then return end
  if event=='BAG_UPDATE'then
   bag=tonumber(bag)
   if bag and (bag<0 or bag>(NUM_BAG_SLOTS or 4))then return end
  end
  if record.hasMacros then
   refreshMacroActions(record);paintItemCounts(record);paintSpellCorners(record)
  elseif event=='BAG_UPDATE'then paintItemCounts(record)end
  if event~='BAG_UPDATE'or record.hasMacros then paintCooldowns(record)end
  paintAvailability(record)
  updateSelection(true)
 end)
 view:SetScript('OnUpdate',function(_,elapsed)
  stepFade(view,elapsed)
  if ring:IsShown()then
   cornerElapsed=cornerElapsed+elapsed
   local refresh=cornerElapsed>=.2
   if refresh then cornerElapsed=0;paintSpellCorners(record);paintAvailability(record)end
   updateSelection(refresh)
  end
 end)
 R.runtime[index]=record
 return record
end
local function setRing(record,data,s,actions,slots)
 local count=#actions
 local radius,size,edge,dead=geometry(data,s,count)
 -- Extend reach beyond the icon without resizing the drawn ring.
 local iconEdge=radius+size/2
 local selectionEdge=iconEdge+4*(radius*2-iconEdge)
 local view=record.view
 record.ring:SetSize(edge*2,edge*2)
 view:SetSize(edge*2,edge*2);view.edge,view.dead,view.selectionEdge=edge,dead,selectionEdge
 view.centerWrapWidth=math.max(dead*1.82,1.6*(radius-size/2))
 record.ring:Hide();record.label:SetText('');record.label:SetWidth(dead*1.82)
 local glyphSize=math.min(16,dead*.8)
 record.statusGlyph:SetSize(glyphSize,glyphSize);record.statusGlyph:Hide()
 record.actions=actions;record.animate=s.animate;record.hasItems=false;record.hasMacros=false
 local t=record.trigger
 local remembered=record.data==data and record.sourceActions[t:GetAttribute('lastUsed')]
 record.data=data
 local lastUsed
 t:SetAttribute('hold',s.hold)
 t:RegisterForClicks('AnyDown','AnyUp')
 t:SetAttribute('pressed',nil)
 t:SetAttribute('count',count);t:SetAttribute('rotation',data.rotation)
 t:SetAttribute('edge',edge)
 t:SetAttribute('selectionEdge',selectionEdge)
 t:SetAttribute('dead',dead)
 t:SetAttribute('quickMovementSq',QUICK_MOVEMENT_SQ)
 t:SetAttribute('cursor',s.cursor)
 t:SetAttribute('width',UIParent:GetWidth());t:SetAttribute('height',UIParent:GetHeight())
 for i=1,count do
  if actions[i].kind=='item'then record.hasItems=true end
  if actions[i].kind=='macro'then record.hasMacros=true end
  local button=record.buttons[i]
  if not button then
   button=CreateFrame('Button',nil,record.ring,'SecureActionButtonTemplate')
   button:RegisterForClicks('AnyUp');button:EnableMouse(false)
   -- The native click action takes a real button. Restricted code selects
   -- its suffix instead of writing a restricted frame handle to clickbutton.
   for _,input in ipairs({t,record.surface})do
    input:SetAttribute('*type-radial'..i,'click')
    input:SetAttribute('*clickbutton-radial'..i,button)
   end
   record.buttons[i]=button
  end
  local tile=record.icons[i]
  if not tile then
   tile=CreateFrame('Frame',nil,view);decorate(tile)
   record.icons[i]=tile
  end
  tile.actionSlot=actions[i].slot
  tile.actionItem=actions[i].kind=='item'and actions[i].id or nil
  tile.macroSpellID=nil
  tile.macroIcon=nil
  local name,icon,rank=caption(actions[i])
  tile.icon:SetTexture(icon or [[Interface\Icons\INV_Misc_QuestionMark]])
  sizeIcon(tile,size);tile:ClearAllPoints()
  local x,y=position(i,count,data.rotation,radius)
  tile:SetPoint('CENTER',view,'CENTER',x,y);tile:Show()
  setAction(button,actions[i],name,rank)
  local source=data.actions[slots[i]]
  local quick=source.quick~=false
  t:SetAttribute('quick'..i,quick)
  if quick and source==remembered then lastUsed=i end
  record.sourceActions[i]=source
  record.names[i]=name
 end
 for i=count+1,#record.buttons do
  setAction(record.buttons[i]);record.icons[i]:Hide();record.sourceActions[i]=nil;record.names[i]=nil
 end
 t:SetAttribute('lastUsed',lastUsed)
end
local function refresh(_,event,name)
 if event=='ADDON_LOADED'and name~='OPie'then return end
 if event=='BAG_UPDATE'then
  local bag=tonumber(name)
  if bag and (bag<0 or bag>4)then return end
  if not refreshPoisonStock()then return end
 elseif event=='SPELLS_CHANGED'or event=='LEARNED_SPELL_IN_TAB'or event=='PLAYER_TALENT_UPDATE'then
  knownSpells=nil
  if E.SpellRules then E.SpellRules.Spellbook(true)end
 end
 R.ApplySettings()
 if R.editor and R.editor:IsVisible()then R.editor.Refresh()end
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',refresh)
function R.ApplySettings()
 local s=settings()
 if locked()then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
 driver:UnregisterAllEvents()
 if R.owner then
  ClearOverrideBindings(R.owner);ClearOverrideBindings(R.cancelOwner);R.owner:SetAttribute('openRing',nil)
  for _,record in ipairs(R.runtime)do record.ring:Hide();resetView(record.view)end
 end
 if not s.enabled then knownSpells=nil;return end
 driver:RegisterEvent('ADDON_LOADED')
 for _,event in ipairs({'UPDATE_MACROS','SPELLS_CHANGED','LEARNED_SPELL_IN_TAB','PLAYER_TALENT_UPDATE'})do
  driver:RegisterEvent(event)
 end
 local wantsPoison=false
 for _,ring in ipairs(s.rings)do for _,action in ipairs(ring.actions)do
  if action.kind=='poison'then wantsPoison=true;break end
 end end
 if wantsPoison then
  refreshPoisonStock()
  driver:RegisterEvent('BAG_UPDATE')
 end
 if conflict() or not SecureHandlerWrapScript or not SetOverrideBindingClick then return end
 local keys={}
 for i,data in ipairs(s.rings)do
  if i>MAX_RINGS then break end
  local key=data.key
  if type(key)=='string'and key~=''and not keys[key] and (not GetBindingAction or (GetBindingAction(key)or'')=='')then
   local actions,slots=ringActions(data)
   if #actions>0 then
    keys[key]=true
    if not R.owner then createBase()end
    local record=createRing(i);setRing(record,data,s,actions,slots)
    SetOverrideBindingClick(R.owner,false,key,record.trigger:GetName(),'LeftButton')
   end
  end
 end
 for _,event in ipairs({'DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED','UPDATE_BINDINGS'})do driver:RegisterEvent(event)end
end
local function findActions(query)
 local results,seen={},{}
 local function add(action)
  local name,icon,rank=caption(action)
  if not name then return end
  local key=action.kind..':'..(action.storedID or name)
  if seen[key]or #results>=60 then return end
  if name:lower():find(query,1,true)or tostring(action.id or '')==query then
   seen[key]=true
   results[#results+1]={value=action,name=name,detail=action.kind=='spell'and (rank and rank~=''and rank or 'Spell')
    or action.kind=='macro'and(action.storedID and 'Stored macro' or 'Macro')or'Item',
    icon=icon,id=action.kind=='spell'and action.id or nil}
  end
 end
 local id=tonumber(query:match('^item:(%d+)$'))
 if id and id>0 then query=tostring(id);add({kind='item',id=id});return results end
 local spellID=tonumber(query:match('^%d+$'))
 if spellID and spellID>0 then add({kind='spell',id=spellID})end
 local book=BOOKTYPE_SPELL or 'spell'
 for tab=1,GetNumSpellTabs()do
  local _,_,offset,count=GetSpellTabInfo(tab)
  for i=offset+count,offset+1,-1 do
   local name,rank=GetSpellName(i,book)
   if name then
    local link=GetSpellLink and GetSpellLink(i,book)
    add({kind='spell',id=link and tonumber(link:match('spell:(%d+)')),name=name,rank=rank})
   end
  end
 end
 local shared,personal=GetNumMacros()
 for i=1,shared do local name=GetMacroInfo(i);if name then add({kind='macro',name=name})end end
 for i=1,personal do local name=GetMacroInfo((MAX_ACCOUNT_MACROS or 36)+i);if name then add({kind='macro',name=name})end end
 for _,entry in ipairs(E.Macros and E.Macros.ListStored() or {})do
  add({kind='macro',name=entry.name,storedID=entry.id})
 end
 for bag=0,4 do for slot=1,GetContainerNumSlots(bag)do
  local link=GetContainerItemLink(bag,slot)
  local item=link and tonumber(link:match('item:(%d+)'))
  if item then add({kind='item',id=item})end
 end end
 table.sort(results,function(a,b)
  if a.name~=b.name then return a.name<b.name end
  return a.detail<b.detail
 end)
 return results
end
local function cursorAction()
 local kind,id,book=GetCursorInfo()
 if kind=='item'and type(id)=='number'then return{kind=kind,id=id}end
 if kind=='spell'and id and book==(BOOKTYPE_SPELL or 'spell')then
  local name,rank=GetSpellName(id,book);local link=GetSpellLink and GetSpellLink(id,book)
  if name then return{kind='spell',id=link and tonumber(link:match('spell:(%d+)')),name=name,rank=rank}end
 elseif kind=='macro'and id then
  local name=GetMacroInfo(id);if name then return{kind=kind,name=name}end
 end
end
local function profiles()
 local db=EpochModsStormscionDB
 db.radialProfiles=db.radialProfiles or {}
 return db.radialProfiles
end
local function button(parent,text,w,x,y,fn)
 local b=E.ResourceConfigUI.Button(parent,text,w,fn)
 b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
 return b
end
local function confirmRingChange(key,message,name,apply)
 if not StaticPopupDialogs or not StaticPopup_Show then return end
 StaticPopupDialogs[key]={text=message,button1=YES or'Yes',button2=CANCEL or'Cancel',
  timeout=0,whileDead=true,hideOnEscape=true,OnAccept=function(_,action)if action then action()end end}
 return StaticPopup_Show(key,name,nil,apply)
end
function R.BuildEditor(parent)
 local U=E.ResourceConfigUI
 local f=CreateFrame('Frame',nil,parent)
 R.editor=f
 f:SetSize(704,443)
 f:SetScript('OnHide',function()
  f.capturing=nil;f:EnableKeyboard(false);E.HideChoiceMenu()
  if E.HideSpellSearch then E.HideSpellSearch()end
  if StaticPopup_Hide then
   StaticPopup_Hide('STORM_UI_RING_DELETE');StaticPopup_Hide('STORM_UI_RING_LAYOUT_LOAD')
  end
 end)
 local function edited()R.ApplySettings();f.render()end
 local function selected()return settings().rings[f.selected or 0]end
 local function append(action)
  local ring=selected();if not ring or not action or #ring.actions>=MAX_SLICES then return end
  ring.actions[#ring.actions+1]=action
  edited()
  return true
 end
 local function edit(parent,width,x,y,maxLength,onAccept)
  local e=U.EditBox(parent,width,24)
  e:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);e:SetMaxLetters(maxLength)
  e:SetScript('OnEnterPressed',function(self)onAccept(self:GetText());self:ClearFocus()end)
  return e
 end
 local function checkbox(parent,label,x,y,key)
  local b=U.Check(parent);b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  U.Text(b,label,24,-3,11,260)
  b:SetScript('OnClick',function(self)settings()[key]=self:GetChecked()and true or false;edited()end)
  b.key=key
  return b
 end
 local function trim(s)return (s or ''):match('^%s*(.-)%s*$')end
 local global=CreateFrame('Frame',nil,f);global:SetPoint('TOPLEFT',8,-38);global:SetSize(690,396)
 local options={checkbox(global,'Position at cursor',9,-5,'cursor'),checkbox(global,'Hold the key and release on a slice',9,-33,'hold')}
 options[#options+1]=checkbox(global,'Fade rings in and out',341,-5,'animate')
 U.Tip(options[#options],'Show and hide rings instantly when this is off.')
 U.Text(global,'Scale (%)',9,-69,11,74)
 local scale=edit(global,60,90,-63,3,function(v)local n=tonumber(v);if n then settings().scale=math.max(45,math.min(135,n));edited()end end)
 U.Text(global,'Saved layouts',9,-122,12,500)
 U.Text(global,'Save a copy of these rings to reuse on another character.',9,-147,11,654)
 local profile=edit(global,215,9,-175,42,function()end)
 local layoutStatus=U.Text(global,'',9,-206,10,654)
 button(global,'Add starter ring',128,235,-61,function(anchor)
  local choices=R.StarterPacks()
  if #settings().rings>=MAX_RINGS then layoutStatus:SetText('Use at most eight rings.');return end
  if #choices==0 then layoutStatus:SetText('All starter rings have been added.');return end
  E.ResourceChoiceMenu(anchor,choices,nil,function(name)
   local ok,index=R.AddStarterPack(name)
   if ok then f.selected=index;f.render()
   else layoutStatus:SetText(index or 'Could not add the starter ring.')end
  end)
 end)
 button(global,'Save new layout',138,235,-175,function()
  local name=trim(profile:GetText())
  if name==''then layoutStatus:SetText('Enter a name for this layout.');return end
  if profiles()[name]then layoutStatus:SetText('A layout with that name already exists.');return end
  local s=settings()
  profiles()[name]=copy({rings=s.rings,hold=s.hold,cursor=s.cursor,scale=s.scale,animate=s.animate})
  profile:SetText('');profile:ClearFocus();f.render()
  layoutStatus:SetText('Saved layout: '..name)
 end)
 button(global,'Load layout',112,379,-175,function(anchor)
  local choices={}
  for name in pairs(profiles())do choices[#choices+1]={label=name,value=name}end
  if #choices==0 then layoutStatus:SetText('Save a layout first.');return end
  table.sort(choices,function(a,b)return a.label<b.label end)
  E.ResourceChoiceMenu(anchor,choices,nil,function(name)
   local s,saved=settings(),profiles()[name]
   if not saved then layoutStatus:SetText('The saved layout is unavailable.');return end
   confirmRingChange('STORM_UI_RING_LAYOUT_LOAD','Load "%s" and replace the active rings and their settings?',name,function()
    if settings()~=s or profiles()[name]~=saved then layoutStatus:SetText('The active or saved layout changed. Choose the layout again.');return end
    for k,v in pairs(saved)do s[k]=copy(v)end
    f.selected=0;edited();layoutStatus:SetText('Loaded layout: '..name)
   end)
  end)
 end)
 local details=CreateFrame('Frame',nil,f);details:SetPoint('TOPLEFT',8,-38);details:SetSize(690,396)
 local nameInput=edit(details,153,9,-2,18,function(v)local n=trim(v);if n~=''then selected().name=n;edited()end end)
 U.Text(details,'Rotation',177,-7,11,56)
 local rotation=edit(details,51,237,-2,5,function(v)local n=tonumber(v);if n then selected().rotation=n%360;edited()end end)
 local status=U.Text(details,'',336,-37,10,340)
 local bind=button(details,'Set key',119,302,-2,function()
  f.capturing=true
  f:EnableKeyboard(true);status:SetText('Press a key. Escape cancels. Backspace clears.')
 end)
 U.Text(details,'Distance',433,-7,11,58)
 local distance=edit(details,54,500,-2,3,function(value)
  local number=tonumber(value)
  if not number then return end
  local data=selected();data.distance=number;data.distance=ringDistance(data);edited()
 end)
 U.Tip(distance,'Set the distance from the center to the icons for this ring. Range 72–160 at 100% scale.')
 local function captureKey(_,key)
  if not f.capturing then return end
  if key=='LSHIFT'or key=='RSHIFT'or key=='LCTRL'or key=='RCTRL'or key=='LALT'or key=='RALT'then return end
  f.capturing=nil;f:EnableKeyboard(false)
  local data=selected();if not data or key=='ESCAPE'then f.render();return end
  if key=='BACKSPACE'or key=='DELETE'then data.key=nil;edited();return end
  key=(IsAltKeyDown()and'ALT-'or'')..(IsControlKeyDown()and'CTRL-'or'')..(IsShiftKeyDown()and'SHIFT-'or'')..key
  local action=GetBindingAction and GetBindingAction(key)
  if action and action~=''then status:SetText('Already bound to '..action);return end
  for _,ring in ipairs(settings().rings)do if ring~=data and ring.key==key then status:SetText('Another ring uses that key.');return end end
  data.key=key;edited()
 end
 f:SetScript('OnKeyDown',captureKey)
 local mouseKeys={RightButton='BUTTON2',MiddleButton='BUTTON3',Button4='BUTTON4',Button5='BUTTON5'}
 bind:SetScript('OnMouseDown',function(self,mouse)
  if mouseKeys[mouse]then captureKey(self,mouseKeys[mouse])end
 end)
 button(details,'Delete ring',94,588,-2,function()
  local s,data=settings(),selected()
  if not data then return end
  f.capturing=nil;f:EnableKeyboard(false);status:SetText('')
  confirmRingChange('STORM_UI_RING_DELETE','Delete the "%s" ring?',data.name,function()
   if settings()~=s then return end
   for index,ring in ipairs(s.rings)do
    if ring==data then table.remove(s.rings,index);f.selected=0;edited();return end
   end
  end)
 end)
 local addAction=button(details,'Search actions',128,9,-34,function(self)
  if E.ShowSpellSearch then
   E.ShowSpellSearch(self,append,{title='Find a spell, macro or item',find=findActions})
  end
 end)
 U.Tip(addAction,'Search as you type. Enter a spell ID or item:ID to find an action directly.')
 local hint=U.Text(details,'Drag an action onto the preview to add it.',9,-65,10,340)
 local consumableSetup=button(details,'Consumable macros',150,150,-34,function()
  if E.SelectConfigSection and E.SelectConfigSection('automation','consumableMacros')then return end
  if E.SelectConfigPage then E.SelectConfigPage('automation')end
 end)
 consumableSetup:Hide()
 U.Text(details,'Quick cast',183,-83,9,59)
 local preview=CreateFrame('Button',nil,details);preview:SetSize(330,328);preview:SetPoint('TOPRIGHT',-5,-60)
 preview:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12})
 preview:SetBackdropColor(.07,.09,.11,1)
 preview:EnableMouseWheel(true)
 preview:SetScript('OnMouseWheel',function(_,delta)
  local data=selected()
  if not data then return end
  data.rotation=(data.rotation+delta*15)%360
  edited()
 end)
 U.Tip(rotation,'Enter an angle in degrees or scroll over the preview to rotate the ring.')
 local previewWheel=CreateFrame('Frame',nil,preview);previewWheel:SetPoint('CENTER')
 local center=U.Text(previewWheel,'',0,0,11,100);center:ClearAllPoints();center:SetPoint('CENTER');center:SetJustifyH('CENTER')
 center:SetJustifyV('MIDDLE')
 if center.SetNonSpaceWrap then center:SetNonSpaceWrap(true)end
 local function setPreviewName(text)
  U.Font(center,11)
  fitLabel(center,text,previewWheel.dead and previewWheel.dead*1.82,previewWheel.centerWrapWidth)
  center:SetText(text)
 end
 local previewNames={}
 local function previewSelection()
  local x,y=cursorIn(previewWheel)
  local index
  if x then index=sliceAt(x,y,previewWheel.dead,previewWheel.edge,previewWheel.wedgeCount,previewWheel.rotation)end
  if index~=previewWheel.selected then
   highlight(previewWheel,index)
   setPreviewName(previewNames[index] or '')
  end
 end
 preview:SetScript('OnEnter',function(self)self:SetScript('OnUpdate',previewSelection)end)
 preview:SetScript('OnLeave',function(self)
  self:SetScript('OnUpdate',nil)
  if previewWheel.mesh then highlight(previewWheel,nil)end
  setPreviewName('')
 end)
 preview:SetScript('OnReceiveDrag',function()if append(cursorAction())then ClearCursor()end end)
 preview.StormUIStoredMacroDrop=function(entry)
  return append({kind='macro',name=entry.name,storedID=entry.id})
 end
 local rows,slices,tabs={},{},{}
 previewWheel.tiles=slices
 local globalTab=button(f,'Global',66,15,-1,function()f.selected=0;f.render()end)
 local plus=button(f,'+',29,89,-1,function()
  local rings=settings().rings
  if #rings>=MAX_RINGS then return end
  rings[#rings+1]={name='Ring '..(#rings+1),rotation=0,actions={}}
  f.selected=#rings;edited()
 end)
 local notice=U.Text(f,'',15,-429,10,670)
 function f.render()
  f.capturing=nil;f:EnableKeyboard(false)
  local s=settings();local data=selected()
  if data then globalTab:UnlockHighlight()else globalTab:LockHighlight()end
  for i=1,#s.rings do
   local tab=tabs[i]
   if not tab then
    tab=button(f,'',65,89+(i-1)*69,-1,function()f.selected=i;f.render()end)
    local caption=tab:GetFontString()
    if caption.SetNonSpaceWrap then caption:SetNonSpaceWrap(true)end
    U.Tip(tab,function(self)return self.ringName end)
    tabs[i]=tab
   end
   local label=s.rings[i].name
   tab.ringName=label
   local caption=tab:GetFontString()
   U.Font(caption,11)
   fitLabel(caption,label,tab:GetWidth()-14)
   tab:SetText(label)
   if f.selected==i then tab:LockHighlight()else tab:UnlockHighlight()end
   tab:Show()
  end
  for i=#s.rings+1,#tabs do tabs[i]:Hide()end
  plus:ClearAllPoints();plus:SetPoint('TOPLEFT',f,'TOPLEFT',89+#s.rings*69,-1)
  if #s.rings>=MAX_RINGS then plus:Hide()else plus:Show()end
  notice:SetText(conflict()and 'Disable standalone OPie and reload to activate Storm UI ring bindings.'or '')
  if not data then
   details:Hide();global:Show();scale:SetText(tostring(s.scale))
   for _,b in ipairs(options)do b:SetChecked(s[b.key])end
   return
  end
  global:Hide();details:Show();nameInput:SetText(data.name);rotation:SetText(tostring(data.rotation));status:SetText('')
  distance:SetText(tostring(ringDistance(data)))
  bind:SetText(data.key or 'Set key');setPreviewName('')
  local actions,slots=ringActions(data,true)
  f.actionSlots=slots
  local count=#actions
  local radius,size,edge,dead=geometry(data,s,count,158)
  previewWheel:SetSize(edge*2,edge*2);previewWheel.edge,previewWheel.dead=edge,dead
  previewWheel.centerWrapWidth=math.max(dead*1.82,1.6*(radius-size/2))
  center:SetWidth(dead*1.82)
  paintWedges(previewWheel,actions,data.rotation,previewWheel.mesh)
  if #data.actions>=MAX_SLICES then addAction:Disable()else addAction:Enable()end
  local wantsMacros=count<#data.actions and data.starter and data.name=='Consumables'
  if wantsMacros then consumableSetup:Show()else consumableSetup:Hide()end
  local message='Drag an action onto the preview to add it.'
  if count==0 and data.starter then
   message=data.name=='Consumables'and'Enable Consumable macros in Automation to fill this ring.'
    or data.name=='Poisons'and'Available poisons appear here when carried.'
    or 'Actions appear here as you learn them.'
  elseif count<#data.actions then message='Other starter actions appear when available.'
  elseif #data.actions>=MAX_SLICES then message='This ring has 12 slices.'end
  hint:SetText(message)
  for i,action in ipairs(actions)do
   local row=rows[i]
   if not row then
    row=CreateFrame('Frame',nil,details);row:SetSize(328,23);row:SetPoint('TOPLEFT',8,-101-(i-1)*23)
    row.label=U.Text(row,'',2,-5,10,173)
    row.quick=U.Check(row)
    row.quick:SetSize(17,17);row.quick:SetPoint('TOPLEFT',row,'TOPLEFT',192,-3)
    row.quick:SetScript('OnClick',function(self)
     local action=selected().actions[f.actionSlots[i]]
     action.quick=not not self:GetChecked()
     edited()
    end)
    U.Tip(row.quick,'After using this slice, tap the ring key to repeat it. Move the cursor to choose a different wedge.')
    local function move(direction)
     local from,to=f.actionSlots[i],f.actionSlots[i+direction]
     if not from or not to then return end
     local a=selected().actions
     a[from],a[to]=a[to],a[from];edited()
    end
    button(row,'Up',30,225,0,function()move(-1)end):SetHeight(22)
    button(row,'Dn',30,257,0,function()move(1)end):SetHeight(22)
    button(row,'X',30,289,0,function()table.remove(selected().actions,f.actionSlots[i]);edited()end):SetHeight(22)
    rows[i]=row
   end
   local label,icon=caption(action)
   row.label:SetText(i..'. '..(label or action.name or 'Unknown action'));row:Show()
   row.quick:SetChecked(data.actions[slots[i]].quick~=false)
   previewNames[i]=label
   local slice=slices[i]
   if not slice then
    slice=CreateFrame('Frame',nil,previewWheel);decorate(slice);slices[i]=slice
   end
   slice.icon:SetTexture(icon or [[Interface\Icons\INV_Misc_QuestionMark]])
   local x,y=position(i,count,data.rotation,radius);sizeIcon(slice,size)
   slice:ClearAllPoints();slice:SetPoint('CENTER',previewWheel,'CENTER',x,y);slice:Show()
  end
  for i=count+1,#rows do rows[i]:Hide();slices[i]:Hide();previewNames[i]=nil end
 end
 f.selected=0
 f.Refresh=f.render
 return f
end
if E.Profiles then E.Profiles.RegisterDefaults('rings',defaults)end
local schema={title='Radial Rings',sections={
 {id='ring_editor',title='Configure rings',buildContent=R.BuildEditor,
  searchText='Search actions, spells, macros, items, ring scale, icon distance, quick cast, rotation, key binding, position at cursor, saved layouts.'},
}}
if C.LinkTimerPolicy then C.LinkTimerPolicy(schema,'rings')end
C.RegisterModule('rings',R,schema)
end

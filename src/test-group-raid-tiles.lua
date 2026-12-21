local settings={party={width=138},raid={width=90,height=28,horizontal=false,showSelf=false}}
local E={CPA={defaults={}}}
EpochModsStormscion=E
function E.Settings()return settings end
function E.CPA.RegisterModule()end
function E.CPA.Font(frame,size)frame.fontSize=size end
function E.CPA.Color(color,fallback)return unpack(color or fallback)end
function E.CPA.MergeMissing(target,defaults)
 for key,value in pairs(defaults)do
  if type(value)=='table'then
   target[key]=target[key] or {}
   E.CPA.MergeMissing(target[key],value)
  elseif target[key]==nil then target[key]=value end
 end
 return target
end

local Frame={}
function CreateFrame(_,name,parent)
 local frame=setmetatable({parent=parent,points={},children={},scripts={},shown=true,width=0,height=0},{__index=Frame})
 if name then _G[name]=frame end
 if parent then parent.children[#parent.children+1]=frame end
 return frame
end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:EnableMouse()end
function Frame:RegisterEvent()end
function Frame:SetScript(event,callback)self.scripts[event]=callback end
function Frame:SetTexture(texture)self.texture=texture end
function Frame:SetTexCoord()end
function Frame:SetVertexColor(...)self.color={...}end
function Frame:SetDesaturated()end
function Frame:SetStatusBarTexture()end
function Frame:SetStatusBarColor()end
function Frame:SetMinMaxValues()end
function Frame:SetJustifyV()end
function Frame:SetTextColor()end
function Frame:SetCooldown()end
function Frame:SetFrameLevel(level)self.level=level end
function Frame:GetFrameLevel()return self.level or 0 end
function Frame:SetScale(scale)self.scale=scale end
function Frame:SetPoint(...)self.points[#self.points+1]={...}end
function Frame:ClearAllPoints()self.points={}end
function Frame:SetAllPoints(anchor)self.allPoints=anchor or self.parent end
function Frame:SetSize(width,height)self.width,self.height=width,height end
function Frame:SetWidth(width)self.width=width end
function Frame:SetHeight(height)self.height=height end
function Frame:SetText(value)self.text=value end
function Frame:GetStringWidth()
 self.measures=(self.measures or 0)+1
 local _,characters=self.text:gsub('[^\128-\191]','')
 return characters*self.fontSize*.6
end
function Frame:SetWordWrap(value)self.wrap=value end
function Frame:SetJustifyH(value)self.justify=value end
function Frame:SetOrientation(value)self.orientation=value end
function Frame:SetValue(value)self.value=value end
function Frame:SetAlpha(value)self.alpha=value end
function Frame:GetParent()return self.parent end
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:Show()self.shown=true end
function Frame:Hide()self.shown=false end
local function dimension(frame,method,key,offset)
 if frame.allPoints then return frame.allPoints[method](frame.allPoints)end
 local first,last=unpack(frame.points)
 if first and last and first[1]=='TOPLEFT' and last[1]=='BOTTOMRIGHT' and first[2]==last[2]
  and type(first[2])=='table'then
  return first[2][method](first[2])+last[offset]-first[offset]
 end
 return frame[key]
end
function Frame:GetWidth()return dimension(self,'GetWidth','width',4)end
function Frame:GetHeight()return dimension(self,'GetHeight','height',5)end

dofile('epoch-mods-group-frames-loader.lua')
dofile('epoch-mods-group-frames-view.lua')
local L,G=E.GroupFramesLoader,E.GroupFrames
local cfg=L.Settings()
local raw=cfg.raid
local horizontal=L.RaidLayout(raw,1)
assert(horizontal==raw and horizontal.width==90 and not horizontal.showSelf)
local healing=L.RaidLayout(raw,2)
assert(healing.vertical and healing.width==50 and healing.height==50 and healing.showSelf)
assert(healing.horizontal and healing.groupsVertical)
assert(not L.RaidLayout({horizontal=true,groupsVertical=false},1).horizontal)
assert(L.RaidLayout({horizontal=false,groupsVertical=true},1).horizontal)
assert(not L.RaidLayout({tile={horizontal=true,groupsVertical=false}},2).horizontal)
raw.layoutMode=2
assert(L.RaidLayout(raw,2)==raw)
raw.layoutMode=3
assert(L.RaidLayout(raw,1).vertical)
assert(raw.width==90 and cfg.party.width==138)

local parent=CreateFrame('Button')
parent:SetSize(healing.width,healing.height)
local tile=G.Tile(parent)
local aura={kind='hot',icon='hot',expires=13,duration=6,priority=1}
local model={name='Player',class='PRIEST',hp=500,max=1000,heal=200,shield=600,powerType=0,
 power=60,powerMax=100,role='healer',leader=true,loot=true,mark=1,hot={aura},
 defensive={{kind='defensive',icon='defensive',duration=0}},debuff={{icon='debuff',duration=0}}}
G.Style(tile,healing.width,nil,nil,nil,healing)
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.health.orientation=='VERTICAL' and tile.health.value==.5)
assert(tile.name.points[1][1]=='BOTTOM' and tile.name.justify=='CENTER' and tile.name.text=='Player')
assert(cfg.fitNames==false and cfg.nameLimit==0)
model.name='Stormscion'
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.name.text=='Storms' and tile.name.fontSize==9)
local measured=tile.name.measures
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.name.measures==measured,'unchanged names should not be remeasured')
cfg.nameLimit=3
model.name='Åé猫wolf'
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.name.text=='Åé猫')
cfg.fitNames=true
model.name='Andromed'
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.name.text==model.name and tile.name.fontSize==7)
model.name='Verylongplayername'
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.name.fontSize==6 and tile.name.text=='Verylongpl')
model.name='Player'
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.name.fontSize==9 and tile.name.text=='Player')
cfg.fitNames,cfg.nameLimit=false,0
assert(tile.hp.points[1][1]=='TOP' and tile.hp.text=='-500')
assert(tile.power.orientation=='VERTICAL' and tile.power.points[1][1]=='TOPLEFT')
assert(tile.hot.orientation=='HORIZONTAL' and tile.hot:IsShown())
assert(tile.overflow.points[1][1]=='TOPLEFT' and tile.overflow:IsShown())
local length=tile.health:GetHeight()
assert(tile.heal.points[1][1]=='BOTTOMLEFT' and tile.heal.points[1][5]==length*.5)
assert(tile.heal.points[2][5]==length*.7)
assert(tile.absorb.points[2][5]==length)
assert(tile.groups.debuff[1].points[1][1]=='TOPRIGHT')

raw.tile.powerEdge,raw.tile.hotEdge=5,1
raw.tile.healthAnchor=3
raw.tile.hotAnchor,raw.tile.defensiveAnchor,raw.tile.debuffAnchor=1,1,1
raw.tile.badgeAnchor,raw.tile.markAnchor=1,1
G.Style(tile,healing.width,nil,nil,nil,healing)
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.power.orientation=='HORIZONTAL' and tile.power.points[1][1]=='BOTTOMLEFT')
assert(not tile.hot:IsShown() and tile.groups.hot[1]:IsShown(),'hidden strip leaves the HoT icon')
assert(tile.hp.points[1][1]=='BOTTOM' and tile.hp.points[1][5]>tile.name.points[1][5])
local ids={}
for _,icon in ipairs({tile.groups.debuff[1],tile.groups.hot[1],tile.groups.defensive[1],
 tile.badges.role,tile.badges.leader,tile.badges.loot,tile.mark})do
 if icon:IsShown()then
  local anchor=icon.points[1]
  assert(anchor[1]=='TOPLEFT')
  local key=anchor[4]..'/'..anchor[5]
  assert(not ids[key],'crowded indicators share no slots')
  ids[key]=true
 end
end

parent:SetSize(raw.width,raw.height)
G.Style(tile,raw.width,nil,nil,nil,raw)
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.health.orientation=='HORIZONTAL' and tile.name.points[1][1]=='TOPLEFT')
cfg.nameLimit=4
G.Paint(tile,model,cfg,'party',1,10)
assert(tile.name.text=='Play')
cfg.nameLimit=0
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.hp.points[1][1]=='CENTER' and tile.mark.points[1][1]=='LEFT')
assert(tile.overflow.points[1][1]=='TOPRIGHT' and tile.heal.points[1][1]=='TOPLEFT')
assert(tile.groups.debuff[1].points[1][1]=='BOTTOMRIGHT' and tile.hot:IsShown())
parent:SetSize(healing.width,healing.height)
G.Style(tile,healing.width,nil,nil,nil,healing)
model.dead,model.hp=true,0
G.Paint(tile,model,cfg,'raid',2,10)
assert(tile.stateIcon:IsShown() and tile.stateIcon.points[1][1]=='BOTTOM')
assert(tile.name.text=='Player' and tile.hp.text=='' and not tile.heal:IsShown())
print('PASS: healing raid layout defaults, edge bars, vertical prediction, indicator packing and style switching')

GetTime=function()return 10 end
G.ResolveRolePreset=function(options)return options.role end
G.Compile=function()return {ids={}}end
dofile('epoch-mods-group-frames-editor.lua')
local preview=CreateFrame('Frame')
preview:SetSize(480,248)
raw.tile=nil
cfg=L.Settings()
G.RenderConfigEmbedded(preview,'healingTiles',nil,'raid')
local shown=preview.groupFrameSample.tiles
assert(#shown==20 and preview.groupFrameSample.grid.scale==1)
for i=1,20 do assert(shown[i]:IsShown() and shown[i].art.name.text~='')end
assert(shown[20].points[1][4]==212 and shown[20].points[1][5]==-159,'four rows of five')
assert(shown[3].art.stateIcon:IsShown() and shown[4].art.stateIcon:IsShown())
assert(shown[7].art.hp.text=='Offline')
assert(shown[8].art.info.text=='|cff79e28aReady|r' and shown[9].art.info.text=='|cffff6e65No|r')
assert(shown[10].art.info.text=='?' and shown[11].art.info.text=='|cff9befffRes|r')
assert(shown[2].art.overflow:IsShown() and shown[13].art.hotAura and shown[16].art.heal:IsShown())
assert(shown[1].art.heal:IsShown() and not shown[1].art.hotAura)
assert(shown[6].art.hotAura and not shown[6].art.heal:IsShown())
assert(shown[15].art.alpha<1 and shown[20].art.health.value==1)
cfg.raid.tile.horizontal,cfg.raid.tile.groupsVertical=false,false
G.RenderConfigEmbedded(preview,'healingTiles',nil,'raid')
assert(shown[20].points[1][4]==159 and shown[20].points[1][5]==-212,'four columns of five')
G.RenderConfigEmbedded(preview,nil,nil,'party')
assert(shown[3]:IsShown() and not shown[4]:IsShown() and not shown[20]:IsShown())
print('PASS: twenty-member raid preview, sample statuses, subgroup directions and party preview cleanup')

function Frame:SetBackdrop()end
function Frame:SetBackdropColor()end
function Frame:SetBackdropBorderColor()end
function Frame:SetFrameStrata()end
function Frame:SetClampedToScreen()end
function Frame:SetMovable()end
function Frame:EnableMouseWheel()end
function Frame:RegisterForDrag()end
function Frame:RegisterForClicks()end
function Frame:LockHighlight()end
function Frame:UnlockHighlight()end
function Frame:SetValueStep()end
function Frame:SetChecked(value)self.checked=value end
function Frame:Enable()self.disabled=false end
function Frame:Disable()self.disabled=true end
local function widget(parent,label,width,callback)
 local frame=CreateFrame('Button',nil,parent);frame:SetSize(width,24);frame:SetText(label)
 frame:SetScript('OnClick',callback)
 return frame
end
local function label(parent,value,_,_,size,width)
 local frame=parent:CreateFontString();frame:SetText(value);frame:SetWidth(width);E.CPA.Font(frame,size)
 return frame
end
E.ConfigWidgets={button=widget,dropdown=widget,text=label,editBox=function(parent)return widget(parent,'',68)end,
 checkbox=function(parent,text,_,_,change)return widget(parent,text,100,function(self)change(self.checked)end)end}
E.ResourceConfigUI={Dropdown=widget,Button=widget,Text=label,Font=E.CPA.Font,Get=function(_,_,fallback)return fallback end}
E.UIControls={BindNumber=function()end,BindSliderRelease=function()end,Slider=function(parent)return CreateFrame('Slider',nil,parent)end}
E.CPA.SetPanelAppearance=function()end
E.CPA.SetArrangementPanelAppearance=function()end
E.CPA.ConfigureArrangementPanel=function()end
E.CPA.RegisterEscapeWindow=function()end
local activeMenu
function E.ResourceChoiceMenu(_,options,current,choose)activeMenu={options=options,current=current,choose=choose}end
local function click(frame)frame.scripts.OnClick(frame)end
local function chooseSize(control,count,current)
 click(control)
 assert(activeMenu.current==current and #activeMenu.options==4)
 for i,size in ipairs({10,20,25,40})do assert(activeMenu.options[i].value==size)end
 activeMenu.choose(count)
end
local function visibleCount(frames,count)
 local total=0
 for _,frame in ipairs(frames)do if frame:IsShown()then total=total+1 end end
 assert(total==count,('expected %d shown, got %d'):format(count,total))
end
local function checkRaidBounds(view)
 local grid=view.groupFrameSample.grid
 assert(grid.width*grid.scale<=view.width-28 and grid.height*grid.scale<=view.height-34)
 for _,tile in ipairs(view.groupFrameSample.tiles)do
  if tile:IsShown()then
   local point=tile.points[1]
   assert(point[4]>=0 and point[4]+tile.width<=grid.width)
   assert(point[5]<=0 and -point[5]+tile.height<=grid.height)
  end
 end
end
local function hasLabel(view,value)
 for _,label in ipairs(view.labels)do if label:IsShown()and label.text==value then return true end end
end
dofile('epoch-mods-config-focus-samples.lua')
local view=E.CreateConfigSample(nil,230,248)
local inspector=E.AttachConfigPreviewControls(view)
local tileSection={id='group_raid_tiles'}
E.DisplayConfigInspector(inspector,'groupFrames',tileSection)
local tiles=view.groupFrameSample.tiles
visibleCount(tiles,20)
assert(hasLabel(view,'20-player raid preview')and inspector.selector.text=='20-player raid')
local before=20
for _,count in ipairs({40,25,10,20})do
 chooseSize(inspector.selector,count,before)
 visibleCount(tiles,count)
 assert(hasLabel(view,count..'-player raid preview'))
 assert(tiles[count].art.name.text~='' and tiles[count].points[1][4]==(count/5-1)*53)
 checkRaidBounds(view)
 before=count
end
chooseSize(inspector.selector,25,20)
cfg.raid.tile.horizontal,cfg.raid.tile.groupsVertical=true,true
G.RefreshEmbeddedPreviews()
visibleCount(tiles,25)
assert(tiles[25].points[1][4]==212 and tiles[25].points[1][5]==-212)
checkRaidBounds(view)
E.DisplayConfigInspector(inspector,'groupFrames',{id='group_raid_text'})
visibleCount(tiles,25)
E.DisplayConfigInspector(inspector,'groupFrames',{id='group_party_text'})
visibleCount(tiles,3)
assert(inspector.selector.text=='Incoming heal')
E.DisplayConfigInspector(inspector,'groupFrames',tileSection)
visibleCount(tiles,25)
print('PASS: editor raid size selector, 40-player fit, draft refresh and section switching')

UIParent=CreateFrame('Frame');UIParent:SetSize(800,500)
function InCombatLockdown()return false end
function UnitName()return 'Localplayer' end
function UnitClass()return 'Priest','PRIEST' end
function wipe(table)for key in pairs(table)do table[key]=nil end end
function G.Context()return 'solo' end
local live=false
function G.UsesLiveArrangement(context)return live and context=='raid' end
local liveDraft
function G.SetArrangementLayout(layout)liveDraft=layout end
function G.ArrangementBounds(group)
 if not liveDraft then return end
 local layout=liveDraft[group]
 local scale=liveDraft.raid.scale/100
 return UIParent:GetLeft()+layout.x*scale,UIParent:GetTop()+layout.y*scale,120,80,scale
end
function Frame:GetScale()return self.scale or 1 end
function Frame:GetEffectiveScale()return self:GetScale()*(self.parent and self.parent:GetEffectiveScale()or 1)end
function UIParent:GetLeft()return 16 end
function UIParent:GetTop()return 305 end
function Frame:GetLeft()return self.dragX or UIParent:GetLeft()/self:GetScale()+self.points[1][4]end
function Frame:GetTop()return self.dragY or UIParent:GetTop()/self:GetScale()+self.points[1][5]end
function Frame:StartMoving()end
function Frame:StopMovingOrSizing()end
function E.TrackLayoutMover(frame)
 assert(frame.scripts.OnDragStart and frame.scripts.OnDragStop and frame.scripts.OnHide and frame.scripts.OnClick)
end
E.Setup={groupArrangeContext='raid'}
cfg.raid.tile.width,cfg.raid.tile.height=76,76
cfg.raid.tile.horizontal,cfg.raid.tile.groupsVertical=true,true
cfg.raid.scale=160
local x,y=cfg.raid.x,cfg.raid.y
assert(G.OpenArrange(true))
local toolbar=StormUIGroupArrange
local mover=toolbar.mover
assert(toolbar.options.title.text=='Raid layout · Generalist'and mover.title.text=='Raid group · Generalist')
assert(toolbar.raidSize.text=='20-player raid')
visibleCount(mover.children,21) -- Tiles and the mover title.
local direction=toolbar.options.fields.groupsVertical
assert(direction:IsShown()and not toolbar.options.fields.horizontal:IsShown())
local function checkGrid(vertical)
 direction:SetChecked(vertical);click(direction)
 local tiles={}
 for _,child in ipairs(mover.children)do if child.art then tiles[#tiles+1]=child.points[1]end end
 assert(#tiles>=20)
 assert((tiles[1][4]==tiles[5][4])==not vertical and (tiles[1][5]==tiles[5][5])==vertical)
 assert((tiles[1][4]==tiles[6][4])==vertical and (tiles[1][5]==tiles[6][5])==not vertical)
end
checkGrid(false);checkGrid(true)
before=20
for _,count in ipairs({40,25,10,20})do
 chooseSize(toolbar.raidSize,count,before)
 visibleCount(mover.children,count+1)
 assert(toolbar.raidSize.text==count..'-player raid')
 assert(mover.width*mover.scale<=UIParent.width and mover.height*mover.scale<=UIParent.height)
 before=count
end
chooseSize(toolbar.raidSize,40,20)
UIParent:SetSize(450,300)
toolbar.scripts.OnEvent(toolbar,'DISPLAY_SIZE_CHANGED')
assert(mover.width*mover.scale<=450 and mover.height*mover.scale<=300)
assert(toolbar.width*toolbar.scale<=450)
local function checkToolbarControls(controls)
 local right=0
 for _,control in ipairs(controls)do
  local point=control.points[1]
  assert(control:IsShown() and point[4]>=right and point[5]<=0)
  right=point[4]+control.width
  assert(right<=toolbar.width and -point[5]+control.height<=toolbar.height)
 end
end
checkToolbarControls({toolbar.party,toolbar.raid,toolbar.preview,toolbar.self,toolbar.raidSize})
assert(cfg.raid.scale==160 and cfg.raid.x==x and cfg.raid.y==y and cfg.raid.raidPreviewSize==nil)
click(toolbar.preview)
visibleCount(mover.children,1)
chooseSize(toolbar.raidSize,25,40)
visibleCount(mover.children,26)
click(toolbar.party)
assert(not toolbar.raidSize:IsShown())
local resolve=G.ResolveRolePreset
for i,label in ipairs({'Generalist','Healer','DPS','Tank'})do
 G.ResolveRolePreset=function()return i end
 G.UpdateArrangementBounds()
 assert(toolbar.options.title.text=='Party layout · '..label and mover.title.text=='Party group · '..label)
end
G.ResolveRolePreset=resolve
click(toolbar.raid)
assert(toolbar.raidSize.text=='25-player raid')
live=true;G.UpdateArrangementBounds()
assert(not toolbar.raidSize:IsShown() and toolbar.preview.text=='Live frames')
live=false;G.UpdateArrangementBounds()
visibleCount(mover.children,26)
G.CloseArrangement()
assert(G.OpenArrange(true) and toolbar.raidSize.text=='20-player raid')
G.CloseArrangement()
print('PASS: Arrange raid size selector, viewport fit, preview toggle and live-frame transition')

local function near(value,expected)assert(math.abs(value-expected)<1e-8,('%s ~= %s'):format(value,expected))end
UIParent:SetScale(.8)
cfg.party.scale=125
assert(G.OpenArrange(true))
click(toolbar.party)
local partyX,partyY=cfg.party.x,cfg.party.y
local raidX,raidY=cfg.raid.x,cfg.raid.y
mover:nudge(.8,-8)
near(cfg.party.x,partyX+.8);near(cfg.party.y,partyY-8)
assert(cfg.raid.x==raidX and cfg.raid.y==raidY and mover.previewFrame==toolbar.threatDemo)

local left,top=mover:GetLeft(),mover:GetTop()
mover.scripts.OnDragStart(mover)
mover:nudge(8,8)
near(cfg.party.x,partyX+.8);near(cfg.party.y,partyY-8)
mover.dragX,mover.dragY=left+4,top-4
mover.scripts.OnDragStop(mover)
mover.dragX,mover.dragY=nil,nil
near(cfg.party.x,partyX+5);near(cfg.party.y,partyY-12)

click(toolbar.raid)
chooseSize(toolbar.raidSize,40,20)
local scale=mover:GetEffectiveScale()
assert(scale<UIParent:GetEffectiveScale()*cfg.raid.scale/100)
local xBefore,yBefore=mover.points[1][4],mover.points[1][5]
mover:nudge(.8,8)
near((mover.points[1][4]-xBefore)*scale,.8)
near((mover.points[1][5]-yBefore)*scale,8)

cfg.raid.tanks=true
live=true;G.UpdateArrangementBounds()
local tanks=toolbar.tankMover
local tankX,tankY=cfg.tanks.x,cfg.tanks.y
raidX,raidY=cfg.raid.x,cfg.raid.y
scale=UIParent:GetEffectiveScale()*cfg.raid.scale/100
assert(tanks:IsVisible() and mover.liveScale==1.6 and mover:GetScale()==1)
mover:nudge(8,-.8)
near(cfg.raid.x,raidX+8/scale);near(cfg.raid.y,raidY-.8/scale)
tanks:nudge(-.8,8)
near(cfg.tanks.x,tankX-.8/scale);near(cfg.tanks.y,tankY+8/scale)
local combat=true
function InCombatLockdown()return combat end
tanks:nudge(8,8)
near(cfg.tanks.x,tankX-.8/scale);near(cfg.tanks.y,tankY+8/scale)
combat=false;live=false
G.CloseArrangement()
mover:nudge(8,8)
near(cfg.raid.x,raidX+8/scale);near(cfg.raid.y,raidY-.8/scale)

function E.CPA.Copy(source)return E.CPA.MergeMissing({},source)end
function G.Context()return 'raid'end
assert(G.OpenArrange(false))
chooseSize(toolbar.raidSize,40,20)
checkToolbarControls({toolbar.party,toolbar.raid,toolbar.preview,toolbar.self,toolbar.raidSize,toolbar.lock,toolbar.cancel})
assert(toolbar.width*toolbar.scale<=UIParent.width)
xBefore=mover.points[1][4]
mover:nudge(8,0)
near((mover.points[1][4]-xBefore)*mover:GetEffectiveScale(),8)
click(toolbar.cancel)
near(cfg.raid.x,raidX+8/scale)
print('PASS: scaled party, fitted raid and live tank nudges, drag/combat guards, cancel and compact controls')

local heal=E.CreateConfigSample(nil,310,117)
local unitHealing={title='Unit frame healing'}
local profile={playerframe={nativeHealPrediction={hotColor={.2,.3,.4},directColor={.2,.3,.4},opacity=80}}}
heal.savedSampleProfile=profile
E.NativeHealPrediction={Palette=function()error('saved previews should use the saved palette')end}
E.RenderConfigSample(heal,'healing',unitHealing)
local meter=heal.bars[1]
assert(meter.accent:IsShown()and meter.secondary:IsShown())
assert(meter.accent.height==meter.height and meter.secondary.height<meter.height)
assert(meter.accent.color[1]==.2 and meter.secondary.color[1]==.2 and meter.secondary.color[4]==.8)
assert(meter.secondary.points[1][4]==meter.accent.points[1][4]+meter.accent.width)
assert(hasLabel(heal,'Direct heal')and hasLabel(heal,'Healing over time'))
profile.playerframe.nativeHealPrediction.direct=false
E.RenderConfigSample(heal,'healing',unitHealing)
assert(not meter.accent:IsShown()and meter.secondary:IsShown()and meter.secondary.points[1][4]==meter.width*.56)
assert(not hasLabel(heal,'Direct heal')and hasLabel(heal,'Healing over time'))
profile.playerframe.nativeHealPrediction.hots=false
E.RenderConfigSample(heal,'healing',unitHealing)
assert(not meter.accent:IsShown()and not meter.secondary:IsShown())
profile.healing={directColor={.4,.6,.7},hotColor={.6,.8,.9},opacity=60}
E.RenderConfigSample(heal,'healing',{title='Shared healing appearance'})
assert(meter.accent:IsShown()and meter.accent.color[1]==.4 and meter.accent.color[4]==.6)
assert(meter.secondary:IsShown()and meter.secondary.color[1]==.6 and meter.secondary.color[4]==.6)
print('PASS: distinct direct and HoT previews, saved colors, independent toggles and shared appearance')

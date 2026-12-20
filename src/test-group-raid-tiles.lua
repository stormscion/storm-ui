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
function CreateFrame(_,_,parent)
 return setmetatable({parent=parent,points={},shown=true,width=0,height=0},{__index=Frame})
end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:EnableMouse()end
function Frame:RegisterEvent()end
function Frame:SetScript()end
function Frame:SetTexture()end
function Frame:SetTexCoord()end
function Frame:SetVertexColor()end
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
assert(shown[15].art.alpha<1 and shown[20].art.health.value==1)
cfg.raid.tile.horizontal,cfg.raid.tile.groupsVertical=false,false
G.RenderConfigEmbedded(preview,'healingTiles',nil,'raid')
assert(shown[20].points[1][4]==159 and shown[20].points[1][5]==-212,'four columns of five')
G.RenderConfigEmbedded(preview,nil,nil,'party')
assert(shown[3]:IsShown() and not shown[4]:IsShown() and not shown[20]:IsShown())
print('PASS: twenty-member raid preview, sample statuses, subgroup directions and party preview cleanup')

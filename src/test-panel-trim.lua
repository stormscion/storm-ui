-- Exercise the shared border renderer with the live theme and mover paths.
local T=dofile('test-storm-gear-rack-fixture.lua')
local E,C=T.E,T.E.CPA
local F=getmetatable(UIParent).__index
function F:SetBackdropColor(...)self.fill={...}end
local contrast=false
function E.HigherContrast()return contrast end
dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-combat-movers.lua')
local U=E.UIControls
for _,role in ipairs({'window','toolbar','popup','confirmation','preview','inset','control'})do
 local panel=CreateFrame('Frame')
 panel:SetSize(160,48)
 C.SetPanelAppearance(panel,role,.71)
 local trim=assert(panel.stormTrim)
 assert(#trim==12 and panel.fill[4]==.71 and not panel.backdrop.edgeFile)
 if role=='confirmation'then assert(trim[2].gradient[9]>.7 and trim[3].gradient[5]>.7)end
 local original=trim[1].color[1]
 local regions=#T.frames
 panel:SetSize(80,24)
 C.SetPanelAppearance(panel,role,.62)
 assert(#T.frames==regions and trim==panel.stormTrim and panel.fill[4]==.62)
 assert(not panel.scripts.OnUpdate and not panel.scripts.OnSizeChanged)
 contrast=true;U.RefreshContrast()
 assert(trim[1].color[1]==1 and trim[2].gradient[2]==1 and panel.fill[4]==1)
 contrast=false;U.RefreshContrast()
 assert(trim[1].color[1]==original and panel.fill[4]==.62)
 C.SetBagInsetAppearance(panel)
 for _,t in ipairs(trim)do assert(not t:IsShown(),'native inset must not have a second outline')end
 local native=panel.borderColor
 contrast=true;U.RefreshContrast();contrast=false
 assert(panel.borderColor==native,'old theme must not repaint the native border')
 C.SetPanelAppearance(panel,role)
 assert(#T.frames==regions)
 for _,t in ipairs(trim)do assert(t:IsShown())end
end
local field=CreateFrame('EditBox')
U.StyleField(field)
local border=field.stormTrim
assert(border.radius==6)
U.ThemeColor(field,'SetBackdropBorderColor',{1,.4,.2,1},{1,.6,.4,1})
assert(border[1].color[2]==.4 and border[3].gradient[7]==.4)
contrast=true;U.RefreshContrast()
assert(border[1].color[2]==.6)
local handle=CreateFrame('Frame')
handle:SetSize(240,54)
E.PaintMover(handle,nil,'actionbars',false)
assert(handle.stormTrim[1].color[4]==.92 and handle.borderColor[4]==0)
local count=#T.frames
E.PaintMover(handle,nil,'actionbars',true)
assert(handle.stormTrim[1].color[4]==.48 and #T.frames==count)
local thin=CreateFrame('Frame');thin:SetSize(84,7)
E.PaintMover(thin,nil,'experience')
assert(not thin.stormTrim and thin.borderColor[4]==.92)
print('PASS: rounded panels, texture reuse, contrast, native restoration and mover colors')

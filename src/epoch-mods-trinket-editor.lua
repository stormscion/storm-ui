do
local E=EpochModsStormscion
local M,U=E.GearRack or E.ItemRackIntegration,E.ResourceConfigUI
if not M or not U then return end

local WIDTH=356
local editor

function M.ScaleTrinketEditor()
 if editor and not editor.moving then editor:SetScale(E.GetConfigScale())end
end

function M.CloseTrinketEditor()
 if editor then editor:Hide()end
end

function M.RefreshTrinketEditor()
 if not editor or not editor:IsShown()then return end
 for _,row in ipairs(editor.rows)do row.refresh()end
 local pitch=36+U.Get('itemrack','swapSpacing',4)
 local scale=M.GetOption('swapScale')/100*.72
 for i,icon in ipairs(editor.icons)do
  icon:SetSize(36*scale,36*scale)
  icon:ClearAllPoints()
  icon:SetPoint('BOTTOM',editor,'BOTTOM',(i-2)*pitch*scale,12+36*(1.44-scale)/2)
 end
end

local function build()
 local frame=CreateFrame('Frame','StormUITrinketEditor',UIParent)
 editor=frame
 frame.controls,frame.rows={},{}
 frame.refresh=M.RefreshTrinketEditor
 frame.uiPopupBounds=true
 frame:SetFrameStrata('FULLSCREEN_DIALOG')
 frame:SetWidth(WIDTH)
 frame:SetMovable(true);frame:SetDontSavePosition(true)
 frame:EnableMouse(true);frame:SetClampedToScreen(true)
 E.CPA.SetArrangementPanelAppearance(frame)
 local title=U.Text(frame,'Gear Rack trinkets',12,-7,14)
 title:SetHeight(23);title:SetTextColor(1,.86,.56,1)
 if title.SetWordWrap then title:SetWordWrap(false)end
 local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',frame,'TOPRIGHT',2,2)
 close:SetScript('OnClick',M.CloseTrinketEditor)
 local link=E.ConfigReturnButton(frame,function()return 'itemrack','trinket_mode'end,86)
 link:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-29,-7)
 local lock=U.Button(frame,'Lock layout',79,function()
  local ok,message=M.Unlock(false)
  if not ok and message then E.Print(message)end
 end)
 lock:SetPoint('RIGHT',link,'LEFT',-4,0)
 title:SetWidth(WIDTH-12-29-link:GetWidth()-4-lock:GetWidth()-6)
 U.Divider(frame,'TOP',-33,8,.72)
 local y=-38
 for _,field in ipairs(M.TrinketEditorFields)do
  local row=U.Field(frame,'itemrack',field)
  row:SetPoint('TOPLEFT',frame,'TOPLEFT',8,y)
  y=y-row.layoutHeight
  frame.rows[#frame.rows+1]=row
 end
 U.Divider(frame,'TOP',y-3,8,.5)
 local preview=U.Text(frame,'Swap menu preview',12,y-9,10,155)
 preview:SetHeight(15)
 frame:SetHeight(-y+91)
 frame.icons={}
 for i,texture in ipairs({'INV_Jewelry_Talisman_08','INV_Jewelry_TrinketPVP_01','INV_Jewelry_Talisman_07'})do
  local icon=frame:CreateTexture(nil,'ARTWORK')
  icon:SetTexture([[Interface\Icons\]]..texture)
  icon:SetTexCoord(.08,.92,.08,.92)
  frame.icons[i]=icon
 end
 frame:RegisterForDrag('LeftButton')
 frame:SetScript('OnDragStart',function(self)self.moving=true;self:StartMoving()end)
 local function stopMoving(self)
  if not self.moving then return end
  self:StopMovingOrSizing();self.moving=nil;self.userPlaced=true
  M.ScaleTrinketEditor()
 end
 frame:SetScript('OnDragStop',stopMoving)
 frame:SetScript('OnHide',function(self)stopMoving(self);E.HideConfigTooltip(self)end)
 UISpecialFrames=UISpecialFrames or {}
 UISpecialFrames[#UISpecialFrames+1]=frame:GetName()
 frame:Hide()
 return frame
end

function M.OpenTrinketEditor(anchor)
 if InCombatLockdown()or not M.IsUnlocked()then return end
 if E.SelectLayoutMover then E.SelectLayoutMover(anchor)end
 local frame=editor or build()
 frame:SetFrameLevel(58)
 M.ScaleTrinketEditor()
 frame:Show()
 M.RefreshTrinketEditor()
 if not frame.userPlaced then E.PlaceConfigPopup(frame,anchor,WIDTH,frame:GetHeight())end
 return frame
end
end

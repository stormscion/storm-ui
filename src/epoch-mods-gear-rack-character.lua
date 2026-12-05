do
local E=EpochModsStormscion
local M=E.GearRack
if not M then return end

local PANE='StormUIGearRackCharacterPane'
local pane,content,characterTab,watched
local buttons={}
local views={{2,'Sets',50},{5,'Slots',50},{4,'Queues',58},{3,'Events',55},{1,'Options',61}}
local editorBackdrop={bgFile=[[Interface\DialogFrame\UI-DialogBox-Background]],
 edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],tile=true,tileSize=32,edgeSize=20,
 insets={left=3,right=3,top=3,bottom=3}}

local function hideFloatingEditor()
 local runtime=E.GearRackRuntime
 if runtime and runtime.CloseFlyout then runtime.CloseFlyout()end
end

function M.CloseCharacterSheet()
 if CharacterFrame and CharacterFrame:IsShown()then HideUIPanel(CharacterFrame)end
end

local function open(tab)
 local ok,message=M.OpenOptions(tab)
 if not ok and message then E.Print(message)end
end

local function placeTab()
 if not characterTab then return end
 for i=characterTab:GetID()-1,1,-1 do
  local previous=_G['CharacterFrameTab'..i]
  if previous and previous:IsShown()then
   characterTab:ClearAllPoints()
   characterTab:SetPoint('LEFT',previous,'RIGHT',-15,0)
   return
  end
 end
end

local function createTab()
 local index=(CharacterFrame.numTabs or 5)+1
 while _G['CharacterFrameTab'..index]do index=index+1 end
 local tab=CreateFrame('Button','CharacterFrameTab'..index,CharacterFrame,'CharacterFrameTabButtonTemplate')
 characterTab=tab
 tab:SetID(index);tab:SetText('Gear Rack')
 tab:SetScript('OnClick',function()open(content and content.selected or 2)end)
 PanelTemplates_SetNumTabs(CharacterFrame,index)
 PanelTemplates_TabResize(tab,0)
 if PanelTemplates_UpdateTabs then PanelTemplates_UpdateTabs(CharacterFrame)end
 -- Native controls such as Currency can appear later in the session.
 for i=1,index-1 do
  local native=_G['CharacterFrameTab'..i]
  if native then
   native:HookScript('OnShow',placeTab)
   native:HookScript('OnHide',placeTab)
  end
 end
 return tab
end

local function stockBackdrop(frame)
 local folder=[[Interface\PaperDollInfoFrame\UI-Character-CharacterTab-]]
 for _,tile in ipairs({
  {'L1',0,0,256},{'R1',256,0,128},
  {'BottomLeft',0,-256,256},{'BottomRight',256,-256,128},
 })do
  local art=frame:CreateTexture(nil,'BACKGROUND')
  art:SetTexture(folder..tile[1])
  art:SetSize(tile[4],256)
  art:SetPoint('TOPLEFT',frame,'TOPLEFT',tile[2],tile[3])
 end
end

local function createPane(editor)
 local frame=CreateFrame('Frame',PANE,CharacterFrame)
 frame:Hide()
 frame:SetAllPoints(CharacterFrame);frame:SetID(characterTab:GetID())
 frame:EnableMouse(true)
 if frame.SetHitRectInsets then frame:SetHitRectInsets(0,30,0,84)end
 stockBackdrop(frame)
 frame:HookScript('OnHide',hideFloatingEditor)
 E.CPA.RegisterEscapeWindow(frame,'StormUIGearRackEscape',function()
  hideFloatingEditor()
  M.CloseCharacterSheet()
 end)
 CHARACTERFRAME_SUBFRAMES[#CHARACTERFRAME_SUBFRAMES+1]=PANE

 local body=CreateFrame('Frame',nil,frame)
 -- Fill the opening from below the toolbar down to the native tab trim.
 body:SetPoint('TOPLEFT',frame,'TOPLEFT',12,-71);body:SetSize(339,360)
 body:SetFrameLevel(frame:GetFrameLevel()+3)

 for index,view in ipairs(views)do
  local id,label,width=unpack(view)
  local button=CreateFrame('Button',nil,frame,'UIPanelButtonTemplate')
  buttons[id]=button
  button:SetSize(width,20);button:SetText(label)
  button:SetFrameLevel(frame:GetFrameLevel()+5)
  if index==1 then button:SetPoint('TOPLEFT',frame,'TOPLEFT',55,-51)
  else button:SetPoint('LEFT',buttons[views[index-1][1]],'RIGHT',4,0)end
  button:SetScript('OnClick',function()open(id)end)
 end

 -- Keep the editor under one parent when switching Character tabs.
 editor:Hide()
 editor:SetParent(body);editor:SetScale(1);editor:SetMovable(false)
 editor:SetFrameStrata(body:GetFrameStrata());editor:SetFrameLevel(body:GetFrameLevel()+2)
 -- Keep the editor's origin fixed to the stock artwork used by Sets.
 editor:ClearAllPoints();editor:SetPoint('TOPLEFT',frame,'TOPLEFT',20,-79)
 return frame,body
end

function M.ApplyCharacterSheet(enabled)
 if not CharacterFrame or not CHARACTERFRAME_SUBFRAMES or not PanelTemplates_SetNumTabs then return end
 if not enabled then
  if pane then
   pane.hidden=true
   if pane:IsShown()then
    CharacterFrame_ShowSubFrame('PaperDollFrame')
    PanelTemplates_SetTab(CharacterFrame,1)
   end
  end
  if characterTab then characterTab:Hide()end
  return
 end
 if not characterTab and not CharacterFrame:IsShown()then
  if not watched then
   watched=true
   CharacterFrame:HookScript('OnShow',function()
    if E.ModuleEnabled('itemrack')then M.ApplyCharacterSheet(true)end
   end)
  end
  return
 end
 if not characterTab then createTab()end
 if pane then pane.hidden=nil end
 placeTab();characterTab:Show()
end

function M.OpenCharacterOptions(editor,tab)
 if not CharacterFrame or not CHARACTERFRAME_SUBFRAMES or not ToggleCharacter or not PanelTemplates_SetTab then return false end
 if not characterTab then createTab()end
 if not pane then pane,content=createPane(editor)end
 pane.hidden=nil
 placeTab();characterTab:Show()
 if not pane:IsVisible()then ToggleCharacter(PANE)end
 if not pane:IsVisible()then return false end
 if E.configWindow and E.configWindow:IsShown()then
  local setup=E.Setup
  local closing=setup and setup.closing
  if setup then setup.closing=true end
  E.configWindow:Hide()
  if setup then setup.closing=closing end
 end
 if content.selected~=tab then
  if tab==2 then
   content:SetBackdrop(nil)
  else
   content:SetBackdrop(editorBackdrop)
   content:SetBackdropColor(.76,.76,.76,1)
  end
  content.selected=tab
 end
 editor:Show();E.GearRackRuntime.SelectEditorTab(tab)
 for id,button in pairs(buttons)do
  if id==tab then button:LockHighlight()else button:UnlockHighlight()end
 end
 return true
end
end

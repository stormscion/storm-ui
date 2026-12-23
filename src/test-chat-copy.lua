assert(_VERSION=='Lua 5.1')

local E={CPA={},FeatureSettings={},CanonicalChatLine=function(line)return line end}
EpochModsStormscion=E
local enabled,owns=false,true
local history={}
local now=1000
function E.ModuleEnabled(module) assert(module=='chat');return enabled end
function E.FeatureSettings.CanOwn() return owns end
function E.FeatureSettings.Register() end
function E.FeatureSettings.Initialize() end
local input={}
function E.FeatureSettings.Group(_,group) return group=='history' and history or group=='input' and input or {} end
function E.CPA.RegisterModule(module,object) assert(module=='chat' and object==E.Chat) end
function E.CPA.IsClientFlag(value) return value==1 or value==true end
local escapeWindow
function E.CPA.RegisterEscapeWindow(frame) escapeWindow=frame end
function E.CPA.SetPanelAppearance(frame,role)frame.uiRole=role end
function UnitName() return 'Storm' end
function GetRealmName() return 'Epoch' end
function GetTime() return now end
function time() return now end
local sizes={[1]=26,[2]=16,[3]=12}
function GetChatWindowInfo(index) return 'Chat',sizes[index],nil,nil,nil,nil,index==1 end

local Frame={}
local copyButton,focusedEdit,mouseFocus,mouseDown,typing
local function emit(frame,script,...)
 local handler=frame.scripts[script]
 if handler then handler(frame,...) end
 for _,hook in ipairs(frame.hooks[script] or {}) do hook(frame,...) end
end
function Frame:Show()
 if self.shown then return end
 self.shown=true
 emit(self,'OnShow')
end
function Frame:Hide()
 if not self.shown then return end
 self.shown=false
 emit(self,'OnHide')
end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:IsMouseOver() return self.mouseOver and 1 or 0 end
function Frame:SetScript(script,handler) self.scripts[script]=handler end
function Frame:GetScript(script) return self.scripts[script] end
function Frame:HookScript(script,hook)
 self.hooks[script]=self.hooks[script] or {}
 table.insert(self.hooks[script],hook)
end
function Frame:RegisterEvent(event) self.events[event]=true end
function Frame:UnregisterEvent(event) self.events[event]=nil end
function Frame:SetAllPoints(anchor) self.anchor=anchor end
function Frame:ClearAllPoints() self.anchor,self.point,self.points=nil,nil,{} end
function Frame:SetPoint(point,...)
 self.point={point,...}
 self.points[point]=self.point
end
function Frame:SetWidth(width)
 self.width=width
 emit(self,'OnSizeChanged',width,self.height or 0)
end
function Frame:SetHeight(height) self.height=height end
function Frame:SetSize(width,height) self:SetHeight(height);self:SetWidth(width) end
function Frame:GetWidth()
 if self.width then return self.width end
 if self.anchor then return self.anchor:GetWidth() end
 local left,right=self.points.TOPLEFT,self.points.BOTTOMRIGHT
 if left and right then return self.parent:GetWidth()-left[4]+right[4] end
 return 0
end
function Frame:SetMultiLine(value) self.multiline=value end
function Frame:SetAutoFocus(value) self.autoFocus=value end
function Frame:EnableMouse(value) self.mouse=value end
function Frame:EnableMouseWheel(value) self.mouseWheel=value end
function Frame:SetFont(...) self.font={...} end
function Frame:GetFont() return unpack(self.font) end
function Frame:SetFontObject(font) self.fontObject=font;self.font=nil end
function Frame:SetTextColor(...) self.color={...} end
function Frame:SetMaxBytes(limit) self.maxBytes=limit end
function Frame:SetMaxLetters(limit) self.maxLetters=limit end
function Frame:SetScrollChild(child)
 assert(child.width>0 and child.height>0,'the scroll child needs a size before registration')
 self.child=child
end
function Frame:UpdateScrollChildRect() self.refreshed=true end
function Frame:GetVerticalScrollRange() return self.child.text:find('\n',1,true) and 60 or 0 end
function Frame:SetVerticalScroll(offset) self.scrollOffset=offset end
function Frame:SetCursorPosition(offset) self.cursor=offset end
function Frame:SetText(value)
 assert(type(value)=='string')
 if value~='' then
  assert(self.width==self.parent:GetWidth() and self.width>1 and not self.points.TOPRIGHT,
   'the multiline edit box needs the viewport width before setting text')
  assert(self.maxBytes==0 and self.maxLetters==0 and self.color[1]>.8 and self.color[4]==1)
 end
 self.text=value
 emit(self,'OnTextChanged',0)
end
function Frame:SetFocus()
 if focusedEdit and focusedEdit~=self then focusedEdit:ClearFocus() end
 focusedEdit=self
end
function Frame:ClearFocus()
 if focusedEdit~=self then return end
 focusedEdit=nil
 emit(self,'OnEditFocusLost')
end
function Frame:GetNormalTexture() return self end
function Frame:CreateTexture() return CreateFrame('Texture',nil,self) end
function Frame:SetFrameStrata(strata) self.strata=strata end
function Frame:GetFrameStrata() return self.strata or 'LOW' end
function Frame:GetFrameLevel() return 2 end
function Frame:SetClampRectInsets(...) self.insets={...} end
for _,method in ipairs({'SetAlpha','SetBackdrop','SetBackdropColor',
 'SetBackdropBorderColor','SetAltArrowKeyMode','SetFrameLevel','SetTexture',
 'SetVertexColor','SetNormalTexture','SetHighlightTexture','SetClampedToScreen','RegisterForClicks'}) do
 Frame[method]=function()end
end

function CreateFrame(kind,name,parent,template)
 local frame=setmetatable({scripts={},hooks={},events={},points={},shown=true,parent=parent},{__index=Frame})
 if name then _G[name]=frame end
 if kind=='Button' and not name then copyButton=frame end
 if template=='UIPanelScrollFrameTemplate' then
  frame:SetScript('OnMouseWheel',function(self,delta)
   self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self.scrollOffset-delta*20)))
  end)
 end
 return frame
end

UIParent=CreateFrame('Frame','UIParent')
ChatFontNormal={}
GameTooltip={
 SetOwner=function(self,owner) self.owner=owner end,
 IsOwned=function(self,owner) return self.owner==owner and 1 or 0 end,
 SetText=function(self,text) self.text=text end,
 Show=function(self) self.shown=true end,
 Hide=function(self) self.owner=nil;self.shown=false end,
}
function GetMouseFocus() return mouseFocus end
function IsMouseButtonDown() return mouseDown and 1 or 0 end
function ChatEdit_GetActiveWindow() return typing end
function ScrollingEdit_OnCursorChanged(edit,_,y) edit.cursorY=y end
function ScrollingEdit_OnUpdate(edit,_,scroll)
 if edit.cursorY then scroll:SetVerticalScroll(-edit.cursorY);edit.cursorY=nil end
end
function hooksecurefunc(target,name,hook)
 if type(target)=='string' then target,name,hook=_G,target,name end
 local native=assert(target[name])
 target[name]=function(...)
  local result=native(...)
  hook(...)
  return result
 end
end

local function chatWindow(name,tabName,lines,font)
 local chat=CreateFrame('ScrollingMessageFrame',name,UIParent)
 chat.lines,chat.font,chat.reads=lines,font,0
 chat.accessIDs,chat.maxLines={},128
 chat:SetWidth(400)
 function chat:GetNumMessages() return #self.lines end
 function chat:GetMessageInfo(index) self.reads=self.reads+1;return self.lines[index] end
 function chat:AddMessage(line,_,_,_,_,prepend,accessID)
  local index=(prepend==true or prepend==1) and 1 or #self.lines+1
  table.insert(self.lines,index,line)
  table.insert(self.accessIDs,index,accessID or false)
  if #self.lines>self.maxLines then table.remove(self.lines,1);table.remove(self.accessIDs,1) end
 end
 function chat:Clear() self.lines,self.accessIDs={},{} end
 function chat:GetMaxLines() return self.maxLines end
 function chat:SetMaxLines(limit)
  self.maxLines=limit
  while #self.lines>limit do table.remove(self.lines,1);table.remove(self.accessIDs,1) end
 end
 function chat:RemoveMessagesByAccessID(accessID)
  for index=#self.lines,1,-1 do
   if self.accessIDs[index]==accessID then
    table.remove(self.lines,index)
    table.remove(self.accessIDs,index)
   end
  end
 end
 for index=1,#lines do chat.accessIDs[index]=false end
 local tab=CreateFrame('Button',tabName,UIParent)
 return chat,tab
end

local general,generalTab=chatWindow('ChatFrame1','ChatFrame1Tab',{'General only'},{'General.ttf',14,''})
local trade,tradeTab=chatWindow('ChatFrame3','ChatFrame3Tab',{
 '[19:42] |Hchannel:channel:2|h[Trade]|h |Hplayer:Storm:1|h[|cffffffffStorm|r]|h: '..
 '|TInterface\\Icons\\Item:16|t|cffa335ee|Hitem:123|h[Café Sword]|h|r',
 '[19:43] |A:icon:16:16|a|Hurl:https://example.com|hhttps://example.com|h ||cffff0000',
 '[19:44] |Hspell:42|h[Name ||h suffix]|h',
 'Incomplete |Hitem:999 and |Ttexture',
},{'Trade.ttf',17,'OUTLINE'})
trade.isDocked=1
trade:Hide()
CHAT_FRAMES={'ChatFrame1','ChatFrame3'}
GENERAL_CHAT_DOCK={selected=general}
function FCFDock_GetSelectedWindow(dock) return dock.selected end
function FloatingChatFrame_OnLoad() end
function FCF_OpenTemporaryWindow()
 if ChatFrame51 then return ChatFrame51 end
 local whisper=chatWindow('ChatFrame51','ChatFrame51Tab',{},{'Whisper.ttf',12,''})
 whisper:SetWidth(280)
 FloatingChatFrame_OnLoad(whisper)
 whisper.GetMessageInfo=false
 whisper:AddMessage('[20:00] private')
 table.insert(CHAT_FRAMES,'ChatFrame51')
 return whisper
end

local nativeClicks,nativeEnters=0,0
local function nativeClick() nativeClicks=nativeClicks+1 end
local function nativeEnter() nativeEnters=nativeEnters+1 end
local function nativeWheel() end
tradeTab:SetScript('OnClick',nativeClick)
tradeTab:SetScript('OnEnter',nativeEnter)
trade:SetScript('OnMouseWheel',nativeWheel)

local stockSizes={9,12,14,16}
CHAT_FONT_HEIGHTS=stockSizes
function FCF_SetChatWindowFontSize(_,frame,value)
 assert(frame==general and value==14)
 sizes[1]=value
end
local nativeSetter=FCF_SetChatWindowFontSize
dofile('epoch-mods-chat-controls.lua')
local driver=E.Chat.driver
E.Chat.ApplySettings()
mouseFocus=tradeTab
emit(tradeTab,'OnEnter')
assert(not copyButton and nativeEnters==1,'disabled Chat leaves native hover alone')

enabled=true
E.Chat.ApplySettings()
assert(CHAT_FONT_HEIGHTS==stockSizes and #stockSizes==4 and FCF_SetChatWindowFontSize==nativeSetter)
assert(#tradeTab.hooks.OnEnter==1 and trade.reads==0,'one hook per tab, no history scrape at setup')
assert(tradeTab:GetScript('OnClick')==nativeClick and trade:GetScript('OnMouseWheel')==nativeWheel)
emit(tradeTab,'OnClick','LeftButton')
emit(tradeTab,'OnClick','RightButton')
assert(nativeClicks==2 and not escapeWindow)

typing={text='unsent draft'}
emit(tradeTab,'OnEnter')
assert(not copyButton and typing.text=='unsent draft','hover leaves the active chat draft alone')
typing=nil

local function open(tab)
 mouseFocus=tab
 emit(tab,'OnEnter')
 assert(copyButton:IsShown() and copyButton.point[2]==tab and copyButton.point[5]==-7,
  'hover tucks the icon into the requested tab')
 mouseFocus=copyButton
 emit(copyButton,'OnUpdate',.01)
 assert(copyButton:IsShown(),'icon remains available while hovered')
 emit(copyButton,'OnEnter')
 assert(GameTooltip.shown and GameTooltip.text=='Copy chat')
 emit(copyButton,'OnClick','LeftButton')
 assert(not GameTooltip.shown and not copyButton:IsShown())
 assert(escapeWindow:IsShown())
 return escapeWindow,StormUIChatCopyScroll,StormUIChatCopyScroll.child
end

local panel,scroll,edit=open(tradeTab)
assert(panel.uiRole=='popup')
local expected=table.concat({
 '[19:42] [Trade] [Storm]: [Café Sword]',
 '[19:43] https://example.com ||cffff0000',
 '[19:44] [Name ||h suffix]',
 'Incomplete ||Hitem:999 and ||Ttexture',
},'\n')
assert(panel.anchor==general and GENERAL_CHAT_DOCK.selected==general,'inactive docked tab uses the visible chat area')
assert(general.reads==0 and trade.reads==4 and edit.text==expected,edit.text)
assert(edit.font[1]=='Trade.ttf' and edit.font[2]==17 and edit.font[3]=='OUTLINE')
assert(edit.multiline and edit.mouse and not edit.autoFocus and focusedEdit==edit)
assert(not edit:GetScript('OnKeyDown'),'native EditBox handles Ctrl+A and Ctrl+C')
assert(scroll.mouseWheel and scroll.refreshed and scroll.scrollOffset==60 and edit.cursor==#expected)
assert(edit.width==366,'the edit box fits the selected chat viewport')
general:SetWidth(334)
emit(scroll,'OnSizeChanged',scroll:GetWidth())
assert(edit.width==300,'the edit box follows viewport resizing')
emit(scroll,'OnMouseWheel',1)
assert(scroll.scrollOffset==40)
emit(edit,'OnCursorChanged',0,-20)
emit(panel,'OnUpdate',.01)
assert(scroll.scrollOffset==20,'keyboard selection follows the cursor')

trade.lines[5]='New message'
assert(edit.text==expected and trade.reads==4,'open text is a snapshot')
edit.text='Pasted text'
emit(edit,'OnTextChanged',1)
assert(edit.text==expected,'user edits do not overwrite the snapshot')

panel.mouseOver,mouseDown=true,true
emit(panel,'OnUpdate',.01)
panel.mouseOver=false
emit(panel,'OnUpdate',.01)
assert(panel:IsShown(),'dragging a selection outside keeps the panel open')
mouseDown=false
emit(panel,'OnUpdate',.01)
mouseDown=true
emit(panel,'OnUpdate',.01)
assert(not panel:IsShown() and not focusedEdit and edit.text=='','outside click clears the popup and focus')
mouseDown=false

open(tradeTab)
assert(edit.text==expected..'\nNew message','reopening refreshes the buffer')
emit(edit,'OnEscapePressed')
assert(not panel:IsShown() and not focusedEdit)

local whisper=FCF_OpenTemporaryWindow()
open(ChatFrame51Tab)
assert(panel.anchor==whisper and edit.text=='[20:00] private' and scroll.scrollOffset==0,
 'fallback captures temporary-window text added before the open-window hook')
assert(edit.width==246,'the reused panel fits the temporary window')
FCF_OpenTemporaryWindow()
assert(#ChatFrame51Tab.hooks.OnEnter==1)
ChatFrame51Tab:Hide()
emit(panel,'OnUpdate',.01)
assert(not panel:IsShown(),'closing the source tab dismisses its snapshot')

local gm,gmTab=chatWindow('GMChatFrame','GMChatTab',{'GM message'},{})
emit(driver,'OnEvent','ADDON_LOADED','Blizzard_GMChatUI')
open(gmTab)
assert(panel.anchor==gm and edit.text=='GM message','late GM window gets the same copy control')
assert(edit.fontObject==ChatFontNormal and not edit.font,'a missing source font uses the default chat font')
owns=false
E.Chat.ApplySettings()
assert(not panel:IsShown() and not focusedEdit and not copyButton:IsShown())
emit(generalTab,'OnEnter')
assert(not copyButton:IsShown(),'ownership loss disables the copy control')

owns=true
E.Chat.ApplySettings()
mouseFocus=generalTab
emit(generalTab,'OnEnter')
mouseFocus=UIParent
emit(copyButton,'OnUpdate',.01)
assert(not copyButton:IsShown(),'icon hides when the mouse leaves')

general.lines={}
open(generalTab)
assert(edit.text=='' and scroll.scrollOffset==0,'empty buffers still open safely')
emit(panel,'OnHide')
assert(not panel:IsShown() and not focusedEdit,'hiding the parent closes the snapshot')

for index=1,4096 do general.lines[index]=('[21:00] message %d'):format(index) end
open(generalTab)
assert(general.reads==4096 and edit.text==table.concat(general.lines,'\n'),'copies the full extended buffer')
emit(edit,'OnEscapePressed')

general:Clear()
general:AddMessage('native text')
general:AddMessage('fallback text')
general:AddMessage('fallback after error')
general:AddMessage('fallback after empty result')
general:AddMessage('native text')
local readMessage=general.GetMessageInfo
general.GetMessageInfo=function(self,index)
 if index==2 then return nil end
 if index==3 then error('message unavailable') end
 if index==4 then return '' end
 return readMessage(self,index)
end
open(generalTab)
assert(edit.text==table.concat(general.lines,'\n'),'partial native reads retain captured rows and genuine repeats')
emit(edit,'OnEscapePressed')

general.GetNumMessages=function() return 0 end
general:SetMaxLines(3)
general:AddMessage('live whisper',nil,nil,nil,nil,false,5)
general:RemoveMessagesByAccessID(5)
general:AddMessage('prepended',nil,nil,nil,nil,1)
open(generalTab)
assert(edit.text=='prepended\nfallback after empty result\nnative text',
 'fallback handles eviction, access-ID removal and prepends even with a zero native count')
emit(edit,'OnEscapePressed')

general.GetNumMessages=false
general.GetMessageInfo=false
general:SetMaxLines(4096)
for index=0,4096 do general:AddMessage(('Captured message %d'):format(index)) end
open(generalTab)
assert(#general.lines==4096 and edit.text==table.concat(general.lines,'\n'),
 'fallback matches the full extended buffer after eviction with both readers missing')
emit(edit,'OnEscapePressed')

history.restore=true
EpochModsStormscionDB.chatHistory['Storm-Epoch']={name='Storm-Epoch',time=now,windows={
 [1]={'[20:30] |cffffffffRestored first|r','[20:31] Restored second'},
}}
general.GetNumMessages=function() error('message count unavailable') end
general.GetMessageInfo=false
general:SetMaxLines(128)
EpochModsStormscionDB.chatFontSizes={['Storm-Epoch']={26,16,25},Other={27}}
emit(driver,'OnEvent','PLAYER_LOGIN')
assert(sizes[1]==14 and sizes[2]==16 and sizes[3]==12)
assert(not EpochModsStormscionDB.chatFontSizes['Storm-Epoch'] and EpochModsStormscionDB.chatFontSizes.Other[1]==27)
assert(CHAT_FONT_HEIGHTS==stockSizes and FCF_SetChatWindowFontSize==nativeSetter)
now=now+1
emit(driver,'OnUpdate',1)
general:AddMessage('[20:32] Live after restore')
open(generalTab)
assert(edit.text=='[20:30] Restored first\n[20:31] Restored second\nRestored 2 message from previous session\n[20:32] Live after restore',
 'restore replay clears stale fallback and includes old messages, notice and new messages in order')
emit(driver,'OnEvent','PLAYER_LOGOUT')
local saved=EpochModsStormscionDB.chatHistory['Storm-Epoch'].windows[1]
assert(#saved==3 and saved[1]=='[20:30] |cffffffffRestored first|r' and saved[3]=='[20:32] Live after restore',
 'logout can preserve fallback history without carrying over the restore notice')
enabled=false
E.Chat.ApplySettings()
assert(not panel:IsShown() and not focusedEdit)

print('Chat copy layout, snapshots, native readers, fallback, restore, and module lifecycle passed (Lua 5.1).')

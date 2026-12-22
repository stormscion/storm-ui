-- Storm UI chat controls and bounded reload history.
do
local E=EpochModsStormscion;local C,M=E and E.CPA,E and E.FeatureSettings
if not C or not M then return end
local H={};E.Chat=H
-- Some realm notices reach FrameXML without a matching localized template.
-- Filter only those notices before the native handler calls format().
if ChatFrame_AddMessageEventFilter then
 ChatFrame_AddMessageEventFilter('CHAT_MSG_CHANNEL_NOTICE',function(_,_,kind)
  if type(kind)~='string' or kind==''then return true end
  local key='CHAT_'..kind..'_NOTICE'
  return not(_G[key..'_BN']or _G[key])
 end)
end
local function imported(s,key)return M.On(s,key)end
M.Register('chat','colors',function(s)return{classNames=imported(s,'ClassColorsInChat'),raid=imported(s,'UnivGroupColor')}end)
M.Register('chat','history',function(s)return{extended=imported(s,'MaxChatHstory'),restore=imported(s,'RestoreChatMessages')}end)
M.Register('chat','layout',function(s)return{buttons=imported(s,'NoChatButtons'),unclamp=imported(s,'UnclampChat'),resize=imported(s,'UseEasyChatResizing')}end)
M.Register('chat','input',function(s)return{arrows=imported(s,'UseArrowKeysInChat'),invite=imported(s,'AltClickInv')}end)
local features={classes={'colors','classNames'},raid={'colors','raid'},scrollback={'history','extended'},restore={'history','restore'},buttons={'layout','buttons'},unclamp={'layout','unclamp'},resize={'layout','resize'},arrows={'input','arrows'},invite={'input','invite'}}
local function ownsChat()return E.ModuleEnabled('chat')and M.CanOwn()end
local function active(key)local p=features[key];return ownsChat()and M.Group('chat',p[1])[p[2]]end
local yes=C.IsClientFlag
local driver=CreateFrame('Frame');H.driver=driver
local gmPanel,gmArt,gmClamp
local function updateGMChat()
 local frame,tab=GMChatFrame,GMChatTab
 if not frame or not tab then return end
 if not ownsChat()then
  if gmArt then
   gmPanel:Hide()
   for _,texture in ipairs(gmArt)do texture:Show()end
   frame:SetClampRectInsets(unpack(gmClamp))
   gmArt,gmClamp=nil,nil
  end
  return
 end
 if not gmPanel then
  gmPanel=CreateFrame('Frame',nil,frame)
  gmPanel:SetFrameStrata(frame:GetFrameStrata()=='BACKGROUND'and'BACKGROUND'or'LOW')
  gmPanel:SetFrameLevel(math.max(0,math.min(frame:GetFrameLevel(),tab:GetFrameLevel())-1))
  -- The inherited scroll buttons sit 32 pixels to the left of the message frame.
  gmPanel:SetPoint('TOPLEFT',tab,'TOPLEFT',-38,3)
  gmPanel:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',8,-9)
  gmPanel:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
    edgeSize=14,insets={left=4,right=4,top=4,bottom=4}})
  gmPanel:SetBackdropColor(.045,.05,.065,.94)
  gmPanel:SetBackdropBorderColor(.8,.79,.75,1)
  local divider=gmPanel:CreateTexture(nil,'ARTWORK')
  divider:SetTexture([[Interface\Buttons\WHITE8X8]])
  divider:SetVertexColor(.62,.58,.46,.36)
  divider:SetPoint('TOPLEFT',tab,'BOTTOMLEFT',-32,0)
  divider:SetPoint('TOPRIGHT',tab,'BOTTOMRIGHT',1,0)
  divider:SetHeight(1)
 end
 if not gmArt then
  gmArt={}
  local function hideArt(texture)
   if texture and texture:IsShown()then gmArt[#gmArt+1]=texture;texture:Hide()end
  end
  for _,suffix in ipairs(CHAT_FRAME_TEXTURES or {})do
   if suffix~='ResizeBottomRightTexture'then hideArt(_G['GMChatFrame'..suffix])end
  end
  for _,suffix in ipairs({'Left','Middle','Right'})do hideArt(_G['GMChatTab'..suffix])end
  gmClamp=frame.GetClampRectInsets and {frame:GetClampRectInsets()}or {-35,0,30,0}
  frame:SetClampRectInsets(-38,8,33,-9)
 end
 gmPanel:Show()
end

local function findChatEscape(line, start, marker)
 local pipe=line:find('|',start,true)
 while pipe do
  local code=line:sub(pipe+1,pipe+1)
  if code==marker then return pipe end
  -- Skip both halves of a literal pipe when looking for the closing tag.
  pipe=line:find('|',pipe+(code=='|' and 2 or 1),true)
 end
end

local function copyChatLine(line)
 local parts={}
 local start,linkEnd=1,nil
 while start<=#line do
  local pipe=line:find('|',start,true)
  if not pipe then parts[#parts+1]=line:sub(start);break end
  parts[#parts+1]=line:sub(start,pipe-1)
  local code=line:sub(pipe+1,pipe+1)
  local nextByte
  if code=='c' and line:sub(pipe+2,pipe+9):match('^%x%x%x%x%x%x%x%x$') then
   nextByte=pipe+10
  elseif pipe==linkEnd then
   linkEnd=nil
   nextByte=pipe+2
  elseif code=='r' then
   nextByte=pipe+2
  elseif code=='T' or code=='A' then
   local finish=findChatEscape(line,pipe+2,code=='T' and 't' or 'a')
   if finish then nextByte=finish+2 end
  elseif code=='H' and not linkEnd then
   local label=findChatEscape(line,pipe+2,'h')
   linkEnd=label and findChatEscape(line,label+2,'h')
   if linkEnd then nextByte=label+2 end
  end
  if not nextByte then
   -- SetText accepts UI escapes. Keep literal pipes escaped in the edit box.
   parts[#parts+1]='||'
   nextByte=pipe+(code=='|' and 2 or 1)
  end
  start=nextByte
 end
 return table.concat(parts)
end

local chatCaptures=setmetatable({},{__mode='k'})
local function nativeChatCount(chat)
 if type(chat.GetNumMessages)~='function' then return 0 end
 local ok,count=pcall(chat.GetNumMessages,chat)
 if ok and type(count)=='number' and count>=0 and count%1==0 then return count end
 return 0
end

local function trimChatCapture(capture)
 local first=math.max(capture.first,capture.last-capture.limit+1)
 for index=capture.first,first-1 do capture.lines[index]=nil end
 capture.first=first
end

local function trackChatMessages(chat)
 if type(chat.AddMessage)~='function' then return end
 local capture=chatCaptures[chat]
 if not capture then
  capture={}
  chatCaptures[chat]=capture
  -- Observe the final per-window text, including history replay and direct AddMessage calls.
  hooksecurefunc(chat,'AddMessage',function(_,line,_,_,_,kind,prepend,accessID)
   if not capture.lines or not ownsChat() or type(line)~='string' then return end
   if yes(prepend) then
    if capture.last-capture.first+1>=capture.limit then return end
    capture.first=capture.first-1
    capture.lines[capture.first]={line,kind,accessID}
   else
    capture.last=capture.last+1
    capture.lines[capture.last]={line,kind,accessID}
    trimChatCapture(capture)
   end
  end)
  if chat.Clear then
   hooksecurefunc(chat,'Clear',function()
    if capture.lines then capture.lines,capture.first,capture.last={},1,0 end
   end)
  end
  if chat.SetMaxLines then
   hooksecurefunc(chat,'SetMaxLines',function(frame,limit)
    if not capture.lines then return end
    capture.limit=frame.GetMaxLines and frame:GetMaxLines() or limit
    trimChatCapture(capture)
   end)
  end
  if chat.RemoveMessagesByAccessID then
   hooksecurefunc(chat,'RemoveMessagesByAccessID',function(_,accessID)
    if not capture.lines or accessID==nil then return end
    local nextIndex=capture.first
    for index=capture.first,capture.last do
     local row=capture.lines[index]
     capture.lines[index]=nil
     if not row or row[3]~=accessID then
      capture.lines[nextIndex]=row
      nextIndex=nextIndex+1
     end
    end
    capture.last=nextIndex-1
   end)
  end
 end
 if not capture.lines then
  -- Leave room for any pre-existing native messages without re-reading them at setup.
  capture.limit=chat.GetMaxLines and chat:GetMaxLines() or 4096
  capture.lines,capture.last={},nativeChatCount(chat)
  capture.first=math.max(1,capture.last-capture.limit+1)
 end
end

local function readChatMessages(chat,limit)
 local capture=chatCaptures[chat]
 local captured=capture and capture.lines
 local read=type(chat.GetMessageInfo)=='function' and chat.GetMessageInfo
 if read then
  local count=nativeChatCount(chat)
  local rows,hasNative={},false
  for index=limit and math.max(1,count-limit+1) or 1,count do
   -- Match captured rows to the native buffer's newest end. Earlier rows may predate the hook.
   local row=captured and captured[capture.last-count+index]
   local ok,line,_,kind=pcall(read,chat,index)
   if ok and type(line)=='string' and (line~='' or not row) then
    row,hasNative={line,kind},true
   end
   if row then rows[#rows+1]=row end
  end
  if hasNative then return rows end
 end

 local rows={}
 if captured then
  local first=limit and math.max(capture.first,capture.last-limit+1) or capture.first
  for index=first,capture.last do
   local row=captured[index]
   if row then rows[#rows+1]=row end
  end
 end
 return rows
end

local copyPanel,copyButton
local copyTabs={}
local function canCopyChat()
 -- Taking focus from IM chat mode would clear the player's draft.
 return ownsChat() and not MOVING_CHATFRAME and not ChatEdit_GetActiveWindow()
end

local function createCopyPanel()
 local panel=CreateFrame('Frame',nil,UIParent)
 panel:Hide()
 panel:SetFrameStrata('MEDIUM')
 panel:EnableMouse(true)
 panel:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12})
 panel:SetBackdropColor(.035,.04,.055,1)
 panel:SetBackdropBorderColor(.5,.55,.62,1)

 local scroll=CreateFrame('ScrollFrame','StormUIChatCopyScroll',panel,'UIPanelScrollFrameTemplate')
 scroll:SetPoint('TOPLEFT',panel,'TOPLEFT',7,-6)
 scroll:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-27,6)
 scroll:EnableMouseWheel(true)
 local edit=CreateFrame('EditBox',nil,scroll)
 edit:SetMultiLine(true)
 edit:SetAutoFocus(false)
 edit:EnableMouse(true)
 edit:SetAltArrowKeyMode(false)
 edit:SetFontObject(ChatFontNormal)
 edit:SetTextColor(.95,.95,.95,1)
 edit:SetMaxBytes(0)
 edit:SetMaxLetters(0)
 -- Give the scroll child a size before loading text. Multiline height grows with the text.
 edit:SetSize(1,1)
 edit:SetPoint('TOPLEFT',scroll,'TOPLEFT')
 scroll:SetScrollChild(edit)
 scroll:SetScript('OnSizeChanged',function(self,width)
  if width>0 then
   edit:SetWidth(width)
   self:UpdateScrollChildRect()
  end
 end)
 panel.scroll,panel.edit=scroll,edit

 edit:SetScript('OnEscapePressed',function()panel:Hide()end)
 edit:SetScript('OnEditFocusLost',function()
  if not yes(panel:IsMouseOver()) then panel:Hide() end
 end)
 edit:SetScript('OnTextChanged',function(self,userInput)
  if yes(userInput) then self:SetText(panel.snapshot) end
 end)
 edit:SetScript('OnCursorChanged',ScrollingEdit_OnCursorChanged)
 panel:SetScript('OnUpdate',function(self,elapsed)
  local mouseDown=yes(IsMouseButtonDown())
  -- Observe outside clicks without intercepting them or dismissing during a selection drag.
  if not canCopyChat() or not yes(self.tab:IsVisible()) or not yes(self.anchor:IsVisible())
     or (mouseDown and not self.mouseDown and not yes(self:IsMouseOver())) then
   self:Hide()
   return
  end
  self.mouseDown=mouseDown
  ScrollingEdit_OnUpdate(edit,elapsed,scroll)
 end)
 panel:SetScript('OnHide',function(self)
  -- Hiding UIParent can fire OnHide while the panel itself is still marked shown.
  if yes(self:IsShown()) then self:Hide() end
  edit:ClearFocus()
  edit:SetText('')
  self.tab,self.anchor,self.snapshot=nil,nil,nil
  self:ClearAllPoints()
 end)
 C.RegisterEscapeWindow(panel)
 return panel
end

local function openChatCopy(chat,tab)
 if not canCopyChat() or not yes(tab:IsVisible()) then return end
 local anchor=chat
 if yes(chat.isDocked) and not yes(chat:IsVisible()) then
  anchor=FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
 end
 if not anchor or not yes(anchor:IsVisible()) then return end

 local lines={}
 for _,row in ipairs(readChatMessages(chat)) do
  lines[#lines+1]=copyChatLine(row[1])
 end

 copyPanel=copyPanel or createCopyPanel()
 local panel=copyPanel
 panel.snapshot=table.concat(lines,'\n')
 panel.tab,panel.anchor,panel.mouseDown=tab,anchor,yes(IsMouseButtonDown())
 panel:ClearAllPoints()
 panel:SetAllPoints(anchor)
 local edit,scroll=panel.edit,panel.scroll
 local font,size,flags=chat:GetFont()
 if font and size and size>0 then
  edit:SetFont(font,size,flags)
 else
  edit:SetFontObject(ChatFontNormal)
 end
 panel:Show()
 edit:SetWidth(math.max(1,scroll:GetWidth()))
 edit:SetText(panel.snapshot)
 edit:SetFocus()
 edit:SetCursorPosition(#panel.snapshot)
 scroll:UpdateScrollChildRect()
 scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
end

local function createCopyButton()
 -- Parent to UIParent so the dock's scroll frame cannot clip the icon above a tab.
 local button=CreateFrame('Button',nil,UIParent)
 button:Hide()
 button:SetSize(16,16)
 button:SetFrameStrata('MEDIUM')
 button:SetClampedToScreen(true)
 button:RegisterForClicks('LeftButtonUp')
 button:SetNormalTexture([[Interface\Buttons\UI-GuildButton-PublicNote-Up]])
 button:GetNormalTexture():SetAlpha(.68)
 button:SetHighlightTexture([[Interface\Buttons\UI-Common-MouseHilight]],'ADD')
 button:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_TOP')
  GameTooltip:SetText('Copy chat')
  GameTooltip:Show()
 end)
 local function hideTooltip(self)
  if yes(GameTooltip:IsOwned(self)) then GameTooltip:Hide() end
 end
 button:SetScript('OnLeave',hideTooltip)
 button:SetScript('OnHide',function(self)
  if yes(self:IsShown()) then self:Hide() end
  hideTooltip(self)
 end)
 button:SetScript('OnClick',function(self)
  self:Hide()
  openChatCopy(self.chat,self.tab)
 end)
 button:SetScript('OnUpdate',function(self)
  local focus=GetMouseFocus()
  if not canCopyChat() or not yes(self.tab:IsVisible())
     or (focus~=self.tab and focus~=self) then self:Hide() end
 end)
 return button
end

local function attachCopyButton(chat,tab)
 if not chat or not tab then return end
 trackChatMessages(chat)
 if copyTabs[tab] then return end
 copyTabs[tab]=true
 tab:HookScript('OnEnter',function(self)
  if not canCopyChat() then return end
  copyButton=copyButton or createCopyButton()
  copyButton.chat,copyButton.tab=chat,self
  copyButton:ClearAllPoints()
  copyButton:SetPoint('BOTTOMRIGHT',self,'TOPRIGHT',-2,-7)
  copyButton:Show()
 end)
end

local function applyChatCopy()
 if ownsChat() then
  attachCopyButton(ChatFrame1,ChatFrame1Tab)
  for _,name in ipairs(CHAT_FRAMES or {}) do attachCopyButton(_G[name],_G[name..'Tab']) end
  attachCopyButton(GMChatFrame,GMChatTab)
 else
  for _,capture in pairs(chatCaptures) do capture.lines=nil end
  if copyButton then copyButton:Hide() end
  if copyPanel then copyPanel:Hide() end
 end
end

local jobs={}
local function cancel(key)jobs[key]=nil;if not next(jobs)then driver:SetScript('OnUpdate',nil)end end
local function after(key,delay,fn)
 jobs[key]={at=GetTime()+delay,run=fn}
 driver:SetScript('OnUpdate',function(self)
  local now=GetTime()
  for key,job in pairs(jobs)do if now>=job.at then jobs[key]=nil;job.run()end end
  if not next(jobs)then self:SetScript('OnUpdate',nil)end
 end)
end
local scripts={buttons=setmetatable({},{__mode='k'}),resize=setmetatable({},{__mode='k'})}
local generations={buttons=0,resize=0}
local function binders(key)
 local function set(frame,event,fn)
  if not frame then return end
  local entries=scripts[key][frame];if not entries then entries={};scripts[key][frame]=entries end
  local entry=entries[event];if not entry then entry={base=frame:GetScript(event)};entries[event]=entry end
  local base,generation=entry.base,generations[key]
  local owned=function(...)
   if active(key)and generation==generations[key]then if fn then return fn(...)end
   elseif base then return base(...)end
  end
  frame:SetScript(event,owned);entry.owned=owned
 end
 local function hook(frame,event,fn)
  if not frame then return end
  local previous=frame:GetScript(event)
  set(frame,event,function(...)if previous then previous(...)end;return fn(...)end)
 end
 return set,hook
end
local function restoreScripts(key)
 generations[key]=generations[key]+1
 for frame,entries in pairs(scripts[key])do for event,entry in pairs(entries)do
  local current=frame:GetScript(event)
  if entry.owned then if current==entry.owned then frame:SetScript(event,entry.base)else entry.base=current end end
  entry.owned=nil
 end end
end
local hidden=CreateFrame('Frame');hidden:Hide()
local props=setmetatable({},{__mode='k'})
local function capture(frame,mode)
 if not frame then return end
 local record=props[frame];if not record then record={};props[frame]=record end
 if record.owned then return end;record.owned=true;record.mode=mode
 if mode:find('parent',1,true)then record.parent=frame:GetParent()end
 if mode:find('shown',1,true)then record.shown=frame:IsShown()end
 if mode:find('size',1,true)then record.width=frame:GetWidth();record.height=frame:GetHeight()end
 if mode:find('alpha',1,true)then record.alpha=frame:GetAlpha()end
 if mode:find('input',1,true)then
  if frame.IsMouseEnabled then record.mouse=not not frame:IsMouseEnabled()end
  if frame.IsMouseWheelEnabled then record.wheel=not not frame:IsMouseWheelEnabled()end
 end
end
local function restoreProps()
 for frame,r in pairs(props)do if r.owned then
  if r.mode:find('parent',1,true)then frame:SetParent(r.parent)end
  if r.mode:find('size',1,true)then frame:SetSize(r.width,r.height)end
  if r.mode:find('alpha',1,true)then frame:SetAlpha(r.alpha)end
  if r.mouse~=nil then frame:EnableMouse(r.mouse)end
  if r.wheel~=nil then frame:EnableMouseWheel(r.wheel)end
  if r.mode:find('shown',1,true)then if r.shown then frame:Show()else frame:Hide()end end
  r.owned=false
 end end
end
local buttonWheel=setmetatable({},{__mode='k'})
local unread=setmetatable({},{__mode='k'})
local function makeButtons()
 local SetScript,HookScript=binders('buttons')
 local scrollMethods={{'ScrollDown','PageDown','ScrollToBottom'},{'ScrollUp','PageUp','ScrollToTop'}}
 return function(name)
  local cf,tab=_G[name],_G[name..'Tab']
  local bar,bottom=_G[name..'ButtonFrame'],_G[name..'ButtonFrameBottomButton']
  if not(cf and tab and bar and bottom)then return end
  for _,suffix in ipairs({'Up','Down','Minimize'})do
   local button=_G[name..'ButtonFrame'..suffix..'Button']
   if button then capture(button,'parent shown');button:SetParent(hidden);button:Hide()end
  end
  capture(bar,'size alpha input');capture(bottom,'size input')
  bar:SetAlpha(0);bar:SetSize(.1,.1)
  bottom:SetSize(.1,.1)
  local wheel=buttonWheel[cf];if not wheel then local value;if cf.IsMouseWheelEnabled then value=cf:IsMouseWheelEnabled()else value=cf:GetScript('OnMouseWheel')~=nil end;wheel={value=value==true or value==1};buttonWheel[cf]=wheel end;wheel.owned=true
  cf:EnableMouseWheel(true)
  SetScript(cf,'OnMouseWheel',function(frame,delta)
   if delta==0 then return end
   local methods=scrollMethods[delta>0 and 2 or 1]
   local method=methods[yes(IsControlKeyDown())and 3 or yes(IsShiftKeyDown())and 2 or 1]
   frame[method](frame)
  end)
  HookScript(tab,'OnClick',function(_,button)if button=='LeftButton'then cf:ScrollToBottom()end end)
  local glow=unread[tab]
  if not glow then
   glow=tab:CreateTexture(nil,'BACKGROUND')
   glow:SetPoint('BOTTOMLEFT',tab,'BOTTOMLEFT');glow:SetPoint('BOTTOMRIGHT',tab,'BOTTOMRIGHT')
   glow:SetTexture([[Interface\ChatFrame\ChatFrameTab-NewMessage]])
   glow:SetHeight(18);glow:Hide()
   unread[tab]=glow;tab.stormChatUnread=glow
  end
  local flash=_G[name..'ButtonFrameBottomButtonFlash']
  if flash and flash.GetScript then
   HookScript(flash,'OnShow',function()glow:Show()end)
   HookScript(flash,'OnHide',function()glow:Hide()end)
   if flash:IsShown()then glow:Show()else glow:Hide()end
  end
  for _,frame in ipairs({bar,bottom})do
   if frame.IsMouseEnabled and frame:IsMouseEnabled()then frame:EnableMouse(false)end
   if frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled()then frame:EnableMouseWheel(false)end
  end
 end
end
local applyButtons=makeButtons()
local function restoreButtons()
 restoreScripts('buttons');restoreProps()
 for _,glow in pairs(unread)do glow:Hide()end
 for cf,r in pairs(buttonWheel)do if r.owned then cf:EnableMouseWheel(r.value);r.owned=false end end
end
local function makeResize()
 local _,HookScript=binders('resize')
 local resizing
 return function()
  if not ChatFrame1Tab or not ChatFrame1 then return end
  HookScript(ChatFrame1Tab,'OnMouseDown',function(_,button)
   if button=='LeftButton'and yes(select(8,GetChatWindowInfo(1)))then
    resizing=true;ChatFrame1:StartSizing('TOP')
   end
  end)
  HookScript(ChatFrame1Tab,'OnMouseUp',function(_,button)
   if button=='LeftButton'and resizing then
    resizing=nil;ChatFrame1:StopMovingOrSizing();FCF_SavePositionAndDimensions(ChatFrame1)
   end
  end)
 end
end
local applyResize=makeResize()
local locked=setmetatable({},{__mode='k'})
local function lockClassOption(item)
 if not item then return end
 if not locked[item]then locked[item]={enabled=item:IsEnabled(),alpha=item:GetAlpha()}end
 item:Disable();item:SetAlpha(.3)
end
local classBusy=false
local savedClasses={}
local function colorNames(kind)
 local info=kind and ChatTypeInfo[kind]
 if not info then return end
 if savedClasses[kind]==nil then savedClasses[kind]=yes(info.colorNameByClass)end
 if not yes(info.colorNameByClass)then ToggleChatColorNamesByClassGroup(true,kind)end
end
local function applyClasses()
 if classBusy then return end;classBusy=true
 for index=1,18 do
  local key='ChatConfigChatSettingsLeftCheckBox'..index
  local check=_G[key..'Check']
  if check then colorNames(check:GetParent().type);lockClassOption(_G[key..'ColorClasses'])end
 end
 for index=1,50 do
  colorNames('CHANNEL'..index)
  lockClassOption(_G['ChatConfigChannelSettingsLeftCheckBox'..index..'ColorClasses'])
 end
 classBusy=false
end
local function disableClasses()
 classBusy=true
 for kind,shown in pairs(savedClasses)do
  ToggleChatColorNamesByClassGroup(shown,kind);savedClasses[kind]=nil
 end
 for item,r in pairs(locked)do if yes(r.enabled)then item:Enable()else item:Disable()end;item:SetAlpha(r.alpha);locked[item]=nil end
 classBusy=false
end
local raidColors={RAID={party='PARTY',fallback={.67,.67,1}},RAID_LEADER={party='PARTY_LEADER',fallback={.46,.78,1}}}
local savedRaid={}
local function setRaidColors(enabled)
 for kind,style in pairs(raidColors)do
  local info=ChatTypeInfo[kind]
  if enabled and info then
   if not savedRaid[kind]then savedRaid[kind]={info.r,info.g,info.b}end
   local color=ChatTypeInfo[style.party]
   if color then ChangeChatColor(kind,color.r,color.g,color.b)else ChangeChatColor(kind,unpack(style.fallback))end
  elseif savedRaid[kind]then
   ChangeChatColor(kind,unpack(savedRaid[kind]));savedRaid[kind]=nil
  end
 end
end
local function identity()return(UnitName('player')or'?')..'-'..(GetRealmName()or'?')end
-- Retire only this character's old Storm UI choices. Never replace a later
-- native selection or change the client's list of available heights.
local function retireChatSizes()
 local db=EpochModsStormscionDB
 local all=db and db.chatFontSizes
 if type(all)~='table' then return end
 local key=identity()
 local saved=all[key]
 if type(saved)~='table' or not CHAT_FONT_HEIGHTS or not GetChatWindowInfo or not FCF_SetChatWindowFontSize then return end
 local native={}
 for _,size in ipairs(CHAT_FONT_HEIGHTS)do native[size]=true end
 for id,size in pairs(saved)do
  if type(id)=='number' and id>=1 and id<=(NUM_CHAT_WINDOWS or 10) and not native[size]then
   local frame=_G['ChatFrame'..id]
   if frame and select(2,GetChatWindowInfo(id))==size then
    FCF_SetChatWindowFontSize(nil,frame,native[14]and 14 or CHAT_FONT_HEIGHTS[1])
   end
  end
 end
 all[key]=nil
 if not next(all)then db.chatFontSizes=nil end
end
local savedWindow=setmetatable({},{__mode='k'})
local function windows()
 for i=1,50 do
  local frame=_G['ChatFrame'..i]
  if frame then
   local saved=savedWindow[frame];if not saved then saved={};savedWindow[frame]=saved end
   if active('scrollback')then
    if not saved.max then saved.max=frame:GetMaxLines()end
    if frame:GetMaxLines()~=4096 then frame:SetMaxLines(4096)end
   elseif saved.max then if frame:GetMaxLines()==4096 then frame:SetMaxLines(saved.max)end;saved.max=nil end
   if active('unclamp')then
    if not saved.insets then saved.insets=frame.GetClampRectInsets and{frame:GetClampRectInsets()}or{-35,35,26,-50}end
    frame:SetClampRectInsets(0,0,0,0)
   elseif saved.insets then frame:SetClampRectInsets(unpack(saved.insets));saved.insets=nil end
   local edit=_G['ChatFrame'..i..'EditBox']
   if edit then
    if active('arrows')then if saved.arrows==nil then local mode=edit.GetAltArrowKeyMode and edit:GetAltArrowKeyMode();saved.arrows=mode==nil or mode==true or mode==1 end;edit:SetAltArrowKeyMode(false)
    elseif saved.arrows~=nil then edit:SetAltArrowKeyMode(saved.arrows);saved.arrows=nil end
   end
   if active('buttons')then applyButtons('ChatFrame'..i)end
  end
 end
end
local inviteInstalled=false
local function installInvite()
 if inviteInstalled or type(SetItemRef)~='function'then return end;inviteInstalled=true
 local originSetItemRef=SetItemRef
 SetItemRef=function(link,...)
  local player=type(link)=='string'and link:match('^player:([^:]+)')
  if player and active('invite')and yes(IsAltKeyDown())then InviteUnit(player);return end
  return originSetItemRef(link,...)
 end
end
local CanonicalChatLine=E.CanonicalChatLine
H.CanonicalLine=CanonicalChatLine
local function chatWindowsWithHistory()
 local index=0
 return function()
  while index<50 do
   index=index+1
   local frame=_G['ChatFrame'..index]
   if index~=2 and frame then
    local getWindowInfo=FCF_GetChatWindowInfo or GetChatWindowInfo
    if yes(select(7,getWindowInfo(index)))or yes(frame.isDocked)then return index,frame end
   end
  end
 end
end
local function cache()
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 local db=EpochModsStormscionDB;db.chatHistory=db.chatHistory or{}
 local key=identity();db.chatHistory[key]=db.chatHistory[key]or{version=1,windows={}}
 local c=db.chatHistory[key];c.windows=c.windows or{};return c
end
local function notice(line)return type(line)=='string'and line:match('^|cffffd800Restored %d+ message from previous session|r$')end
function H.ImportLegacy(db)
 local c=cache();if c.imported then return end
 local copied={}
 if db.ChatHistoryName==identity()then
  for i=1,50 do if i~=2 and type(db['ChatHistory'..i])=='table'then
   local source=db['ChatHistory'..i];local lines={}
   for n=math.max(1,#source-127),#source do local line=source[n];if type(line)=='string'and not notice(line)then lines[#lines+1]=CanonicalChatLine(line)end end
   if #lines>0 then copied[i]=lines end
  end end
 end
 if not c.time then c.name=db.ChatHistoryName;c.time=db.ChatHistoryTime;c.windows=copied end
 c.imported=true
end
local function mirror(c)
 if type(LeaPlusDB)~='table'then return end
 LeaPlusDB.ChatHistoryName=c.name;LeaPlusDB.ChatHistoryTime=c.time
 for i=1,50 do
  local lines=c.windows[i]
  if lines then local copy={};for n,line in ipairs(lines)do copy[n]=line end;LeaPlusDB['ChatHistory'..i]=copy else LeaPlusDB['ChatHistory'..i]=nil end
  LeaPlusDB['ChatTemp'..i]=nil;LeaPlusDB['ChatHistory'..i..'Count']=nil
 end
end
function H.SaveHistory()
 if not active('restore')then return end
 local c=cache()
 c.name,c.time,c.imported=identity(),time(),true
 c.windows={}
 for index,frame in chatWindowsWithHistory()do
  local lines={}
  for _,row in ipairs(readChatMessages(frame,128))do
   if not notice(row[1])then lines[#lines+1]=CanonicalChatLine(row[1],row[2])end
  end
  if #lines>0 then c.windows[index]=lines end
 end
 mirror(c)
end
local restoreAttempted=false
local function restoreHistory()
 if restoreAttempted then return end;restoreAttempted=true
 if not active('restore')then return end
 local c=cache();local age=c.time and(time()-c.time)
 if c.name~=identity()or not age or age<0 or age>10 then return end
 for index,frame in chatWindowsWithHistory()do
  local lines=c.windows[index]
  if type(lines)=='table'and #lines>0 then
   trackChatMessages(frame)
   frame:Clear()
   local count=0
   for line=math.max(1,#lines-127),#lines do
    if type(lines[line])=='string'then frame:AddMessage(lines[line]);count=count+1 end
   end
   if count>0 then frame:AddMessage(('|cffffd800Restored %d message from previous session|r'):format(count))end
  end
 end
end
local function clearHistory()
 local c=cache();c.windows={};c.name=nil;c.time=nil;mirror(c)
end
local classWas,raidWas,resizeWas
local applying=false
function H.ApplySettings()
 if applying then return end;applying=true;M.Initialize('chat')
 updateGMChat()
 applyChatCopy()
 restoreButtons()
 if active('buttons')then
  for _,name in ipairs({'ChatFrameMenuButton','FriendsMicroButton'})do local b=_G[name];if b then capture(b,'parent');b:SetParent(hidden)end end
 end
 windows()
 restoreScripts('resize');if active('resize')then applyResize()elseif resizeWas and ChatFrame1 then ChatFrame1:StopMovingOrSizing()end;resizeWas=active('resize')
 if active('invite')then installInvite()end
 if active('classes')then after('classes',.1,function()if active('classes')then applyClasses()end end)
 elseif classWas then cancel('classes');disableClasses()end;classWas=active('classes')
 local raid=active('raid')
 if raid or raidWas then setRaidColors(raid)end;raidWas=raid
 if not active('restore')then cancel('restore')end
 if not M.Group('chat','history').restore then clearHistory()end
 applying=false
end
local nativeHook=hooksecurefunc
if type(FloatingChatFrame_OnLoad)=='function' then
 nativeHook('FloatingChatFrame_OnLoad',function(chat)if ownsChat()then trackChatMessages(chat)end end)
end
for _,name in ipairs({'FCF_OpenTemporaryWindow','FCF_OpenNewWindow'})do if type(_G[name])=='function'then nativeHook(name,function()if ownsChat()then H.ApplySettings()end end)end end
if type(ChatConfig_CreateCheckboxes)=='function'then nativeHook('ChatConfig_CreateCheckboxes',function()if active('classes')then applyClasses()end end)end
local function toggle(key,label,tooltip)return{key=key,label=label,type='toggle',tooltip=tooltip}end
local function reset(key)local method='Reset'..key;H[method]=function()return M.Reset('chat',key)end;return{type='action',label='Reset defaults',method=method,tooltip='Restore the default switches and settings for this section.'}end
C.RegisterModule('chat',H,{title='Chat',sectionColumns=2,collapsibleSections=false,hideActions=true,description='Customize chat colors, history, window controls and shortcuts.',sections={
 {id='colors',title='Chat colors',fields={toggle('colors.classNames','Color names by class'),toggle('colors.raid','Use party colors in raids'),reset('colors')}},
 {id='history',title='History',fields={toggle('history.extended','4,096-line scrollback'),toggle('history.restore','Restore recent chat after reload','Restore up to 128 lines per chat window after a reload within 10 seconds. The combat log is excluded. Turning this off clears the saved history.'),reset('history')}},
 {id='layout',title='Frame controls',fields={toggle('layout.buttons','Hide chat buttons','Use the mouse wheel to scroll. Hold Shift to scroll a page or Control to jump to the top or bottom. Click the chat tab to return to the latest message.'),toggle('layout.unclamp','Allow dragging to screen edge'),toggle('layout.resize','Resize from the main chat tab'),reset('layout')}},
 {id='input',title='Typing and shortcuts',fields={toggle('input.arrows','Arrow keys without Alt'),toggle('input.invite','Alt-click names to invite'),reset('input')}},
}})
H.PreserveLegacyHistory=true
driver:RegisterEvent('PLAYER_LOGIN');driver:RegisterEvent('PLAYER_LOGOUT');driver:RegisterEvent('ADDON_LOADED')
driver:SetScript('OnEvent',function(self,event,name)
 if event=='PLAYER_LOGOUT'then H.SaveHistory()
 elseif event=='ADDON_LOADED'then
  if name=='Blizzard_GMChatUI'then updateGMChat();applyChatCopy();self:UnregisterEvent(event)end
 else
  if GMChatFrame then self:UnregisterEvent('ADDON_LOADED')end
  retireChatSizes()
  H.ApplySettings()
  if active('restore')then after('restore',1,restoreHistory)else restoreAttempted=true end
 end
end)
end

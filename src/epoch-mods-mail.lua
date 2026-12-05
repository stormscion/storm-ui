-- Native inbox bulk opening. Each server request must settle before the next.
do
local E=EpochModsStormscion
local frame=CreateFrame('Frame')
local button,pending,nextStep,checkingUntil
local opened=0
local interval,timeout=.35,5
local function messageOpen()return OpenMailFrame and OpenMailFrame:IsShown()end

local function activeInbox()
 return InboxFrame and InboxFrame:IsVisible() and not messageOpen()
  and E.ModuleEnabled('interface')
end

local function read(index)
 local _,_,sender,subject,money,cod,_,items,wasRead,_,_,_,gm=GetInboxHeaderInfo(index)
 return sender,subject,money or 0,cod or 0,tonumber(items)or (items==true and 1 or 0),wasRead==1 or wasRead==true,gm==1 or gm==true
end

local function attachments(index,reported)
 if reported==0 or not GetInboxItem then return reported end
 local count,last=0,nil
 for slot=1,ATTACHMENTS_MAX_RECEIVE or 16 do
  local name,texture,quantity=GetInboxItem(index,slot)
  if name or texture or (tonumber(quantity)or 0)>0 or (GetInboxItemLink and GetInboxItemLink(index,slot))then
   count=count+1;last=slot
  end
 end
 return math.max(count,reported),last
end

local function request(message,now,money,items,slot)
 pending=message
 message.money,message.items,message.deadline=money,items,now+timeout
 if money>0 and TakeInboxMoney then TakeInboxMoney(message.index)
 elseif slot and TakeInboxItem then TakeInboxItem(message.index,slot)
 elseif money>0 or items>0 then AutoLootMailItem(message.index)
 else GetInboxText(message.index)end
end

local function finish(message)
 if not nextStep then return end
 nextStep,pending,checkingUntil=nil,nil,nil
 frame:SetScript('OnUpdate',nil)
 frame:UnregisterEvent('MAIL_FAILED')
 button:SetText('Open all')
 if message then E.Print(message)end
end

local function step()
 local now=GetTime()
 if now<nextStep then return end
 if not activeInbox()then finish();return end
 nextStep=now+interval
 local loaded,total=GetInboxNumItems()
 if pending then
  local done=loaded<pending.loaded
  if not done then
   local sender,subject,money,cod,items,wasRead,gm=read(pending.index)
   done=sender~=pending.sender or subject~=pending.subject
   if not done then
    if gm or cod~=0 then finish('Mail opening stopped. Check the last message.');return end
    local count,slot=attachments(pending.index,items)
    if pending.money>0 or pending.items>0 then
     if count<pending.items or money<pending.money then
      if count>0 or money>0 or not wasRead then request(pending,now,money,count,slot);return end
      done=true
     end
    else done=wasRead end
   end
  end
  if done then pending=nil;opened=opened+1
  elseif now>=pending.deadline then finish('Mail opening stopped. The server did not finish the last message.');return
  else return end
 end
 -- Read by inbox index so native page selectors and the current page stay put.
 for index=loaded,1,-1 do
  local sender,subject,money,cod,items,wasRead,gm=read(index)
  if subject and not gm and cod==0 and (not wasRead or items>0 or money>0)then
   checkingUntil=nil
   local count,slot=attachments(index,items)
   request({index=index,sender=sender,subject=subject,loaded=loaded},now,money,count,slot)
   return
  end
 end
 if total and total>loaded and CheckInbox then
  if not checkingUntil then checkingUntil=now+timeout;CheckInbox()end
  if now<checkingUntil then return end
  finish(('Processed %d. More messages are still waiting on the server.'):format(opened))
 else
  finish(opened==1 and 'Processed 1 message.'or opened>1 and ('Processed %d messages.'):format(opened)
   or 'No unread mail or eligible attachments to collect.')
 end
end

local function showButton()
 if not (InboxFrame and GetInboxNumItems and GetInboxHeaderInfo and AutoLootMailItem and GetInboxText)then return end
 if not button then
  button=CreateFrame('Button',nil,InboxFrame,'UIPanelButtonTemplate')
  -- Match the centerline of the native page buttons in the inbox's scale.
  button:SetSize(104,22);button:SetPoint('CENTER',InboxFrame,'BOTTOMLEFT',182,104)
  button:SetText('Open all')
  button:SetScript('OnClick',function()
   if nextStep then finish('Mail opening stopped.');return end
   if messageOpen()then E.Print('Close the open message before opening all mail.');return end
   if not activeInbox()then return end
   opened=0;nextStep=GetTime()
   button:SetText('Stop');frame:RegisterEvent('MAIL_FAILED');frame:SetScript('OnUpdate',step)
   step()
  end)
  button:SetScript('OnEnter',function(self)
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText('Open all mail')
   GameTooltip:AddLine(messageOpen()and'Close the open message before opening all mail.'
    or'Open unread mail and collect items and money across all inbox pages. Cash-on-delivery and GM messages are skipped.',1,1,1,true)
   GameTooltip:Show()
  end)
  button:SetScript('OnLeave',function(self)if GameTooltip:IsOwned(self)then GameTooltip:Hide()end end)
  InboxFrame:HookScript('OnHide',function()finish()end)
 end
 if E.ModuleEnabled('interface')then button:Show()else button:Hide()end
end

frame:SetScript('OnEvent',function(_,event)
 if event=='MAIL_SHOW'then showButton()
 elseif event=='MAIL_CLOSED'then finish()
 elseif event=='MAIL_FAILED'then finish('Mail opening stopped. Check the last message and your bag space.')end
end)
frame:RegisterEvent('MAIL_SHOW');frame:RegisterEvent('MAIL_CLOSED')
end

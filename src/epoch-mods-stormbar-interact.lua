local E=EpochModsStormscion
local B=E.StormBar
local function cursor()
 local x,y=GetCursorPosition()
 local s=UIParent:GetEffectiveScale()
 return x/s,y/s
end
local function localXY(p)
 local x,y=cursor()
 local dx,dy=x-p:GetLeft(),p:GetTop()-y
 if p.vertical then return dy,dx end
 return dx,dy
end
local function destination(p)
 local along=localXY(p)
 local ri=1
 local anchor=along<p.span/3 and'left'or along>p.span*2/3 and'right'or'center'
 local index=#p.bar.rows[ri]+1
 local min=math.huge
 local line=along
 for i=1,p.used do
  local t=p.pool[i];local e=t.e
  if ri==t.ri and e.w then
   local delta=along-(p.pad+e.pos+e.width/2)
   local distance=math.abs(delta)-e.width/2
   if distance<min and distance<28 then
    min=distance;anchor=e.w.anchor;index=e.index+(delta>0 and 1 or 0)
    line=p.pad+e.pos+(delta>0 and e.width or 0)
   end
  end
 end
 return ri,anchor,index,line
end
local hover,at,closeAt,pinned,tray,drag,ghost,detail,detailAction
local function close()
 if detail then detail:Hide();detailAction:Hide()end
 if hover and GameTooltip:IsOwned(hover)then GameTooltip:Hide()end
 if tray then tray:Hide()end
 hover,at,closeAt,pinned=nil,nil,nil,nil
end
B.ClosePopups=close
local function attach(frame,owner)
 local edge=owner.bar.edge
 local p1,p2='TOP','BOTTOM'
 if edge=='BOTTOM'then p1,p2='BOTTOM','TOP'
 elseif edge=='LEFT'then p1,p2='LEFT','RIGHT'
 elseif edge=='RIGHT'then p1,p2='RIGHT','LEFT'end
 frame:ClearAllPoints();frame:SetPoint(p1,owner,p2)
end
local function invoke(w,t)
 if B.Click(w,t)==false then return false end
 return true
end
local function pinDetails(t)
 if not detail then
  detail=CreateFrame('GameTooltip','StormBarDetails',UIParent,'GameTooltipTemplate')
  detail:SetClampedToScreen(true)
  detailAction=CreateFrame('Button',nil,detail,'UIPanelButtonTemplate')
  detailAction:SetSize(125,21)
  detailAction:SetScript('OnClick',function(self)
   local action=self.action;close()
   if not InCombatLockdown()then action.click()end
  end)
  if UISpecialFrames then table.insert(UISpecialFrames,'StormBarDetails')end
 end
 local w=t.e.w
 detail:SetOwner(t,'ANCHOR_NONE');detail:ClearLines()
 B.Tooltip(w,detail)
 local action=B.widgets[w.id].pinAction
 if action then
  detail:AddLine(' ');detail:AddLine(' ')
  detailAction.action=action;detailAction:SetText(action.label)
  detailAction:SetPoint('BOTTOM',detail,'BOTTOM',0,6);detailAction:Show()
 end
 attach(detail,t);detail:Show()
end
local function showTray(t,list)
 if not tray then
  tray=CreateFrame('Frame',nil,UIParent)
  tray:SetFrameStrata('FULLSCREEN_DIALOG');tray:SetClampedToScreen(true);tray:EnableMouse(true)
  tray:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1})
  tray:SetBackdropColor(.03,.04,.06,.97);tray:SetBackdropBorderColor(.42,.35,.22,.95)
  tray.buttons={}
  tray:EnableMouseWheel(true)
  tray:SetScript('OnMouseWheel',function(self,d)
   self.offset=math.max(0,math.min(#self.list-12,self.offset-d*3));self.render()
  end)
  tray.render=function()
   for i,b in ipairs(tray.buttons)do
    local item=tray.list[i+tray.offset]
    if item then
     b.item=item;b.label:SetText(item.label or'')
     B.PaintWidgetIcon(b,item.icon,item.iconStyle,0);b:Show()
    else b:Hide()end
   end
  end
  for i=1,12 do
   local b=CreateFrame('Button',nil,tray);tray.buttons[i]=b
   b:SetPoint('TOPLEFT',6,-5-(i-1)*24);b:SetSize(202,24)
   b:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
   b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetSize(18,18);b.icon:SetPoint('LEFT',3,0)
   b.label=b:CreateFontString(nil,'OVERLAY','GameFontNormal');b.label:SetPoint('LEFT',27,0)
   b.label:SetWidth(172);b.label:SetJustifyH('LEFT');b.label:SetWordWrap(false)
   b:RegisterForClicks('LeftButtonUp','RightButtonUp')
   b:SetScript('OnClick',function(self,key)
    local item,owner=self.item,hover
    close()
    if InCombatLockdown()then return end
    if not owner or not item then return end
    if key=='RightButton'then B.Context(owner,owner.bar,owner.ri,item.w or owner.e.w)
    elseif B.Editing()then B.OpenSettings(owner.bar,owner.ri,item.w or owner.e.w)
    elseif item.click then item.click(self)end
   end)
  end
 end
 tray.list=list;tray.offset=0;tray.render()
 tray:SetSize(214,10+math.min(12,#list)*24);attach(tray,t);tray:Show()
end
function B.RefreshTrayPortrait()
 if not tray or not tray:IsShown()then return end
 for _,b in ipairs(tray.buttons)do
  if b:IsShown()and b.item.iconStyle=='portrait'then B.PaintWidgetIcon(b,b.item.icon,'portrait',0)end
 end
end
local function show(t,tipOnly)
 local e=t.e
 if not e or not e.mode and not e.more then return end
 if e.more then
  local list={}
  for _,x in ipairs(e.more)do
   local w=x.w
   local icon,value,_,_,_,style=B.Read(w,t.bar)
   list[#list+1]={label=B.widgets[w.id].name..'  '..(value or''),icon=icon,iconStyle=style,w=w,click=function()invoke(w,t)end}
  end
  showTray(t,list);return
 end
 local items=not tipOnly and not B.Editing()and not InCombatLockdown()and B.Tray and B.Tray(e.w,t.bar)
 if items and #items>0 then showTray(t,items);return end
 GameTooltip:SetOwner(t,'ANCHOR_NONE')
 GameTooltip:ClearLines()
 B.Tooltip(e.w,GameTooltip)
 if B.Editing()or B.customizing then GameTooltip:AddLine('Drag to move. Shift-drag to move the bar.',1,.8,.3)end
 attach(GameTooltip,t);GameTooltip:Show()
end
function B.Enter(t)
 if pinned or drag or not t.e then return end
 close();hover=t;at=GetTime()+.18
end
function B.Leave(t)
 if t==hover and not pinned then at=nil;closeAt=GetTime()+.3 end
end
function B.Activate(t,key)
 if drag or not t.bar then return end
 if InCombatLockdown()then
  if key=='LeftButton'and t.e and t.e.mode then B.Click(t.e.w,t)end
  return
 end
 local same=pinned and hover==t
 close()
 if same and key=='LeftButton'then return end
 local e=t.e
 local ri,_,idx=destination(t.panel or t)
 if key=='RightButton'then B.Context(t,t.bar,t.ri or ri,e and e.w,idx)
 elseif e and e.more then hover=t;pinned=true;show(t)
 elseif B.Editing()or not e or not e.mode then B.OpenSettings(t.bar,t.ri or ri,e and e.w)
 elseif not invoke(e.w,t)then hover=t;pinned=true;pinDetails(t)end
end
function B.HoldEdge(edge)
 return hover and hover.bar and hover.bar.edge==edge or B.ContextOnEdge and B.ContextOnEdge(edge)
end
local function target()
 for _,p in ipairs(B.panels)do
  if p.bar and p:IsShown()and p:IsMouseOver()then return p end
 end
end
local function edgeAt()
 local x,y=cursor()
 local distances={TOP=UIParent:GetHeight()-y,BOTTOM=y,LEFT=x,RIGHT=UIParent:GetWidth()-x}
 local edge,min=nil,100
 for k,v in pairs(distances)do if v<min then edge,min=k,v end end
 return edge
end
local function barTarget(panel)
 local edge=panel and panel.bar.edge or edgeAt()
 if not edge then return end
 for _,bar in ipairs(B.DB().bars)do
  if bar.edge==edge then return edge,bar end
 end
 return edge
end
function B.BeginDrag(t)
 if not (B.Editing()or B.customizing)or InCombatLockdown()then return end
 if t.panel and IsShiftKeyDown and IsShiftKeyDown()then t=t.panel end
 if t.e and t.e.more then return end
 close()
 drag=t
 if not ghost then
  ghost=CreateFrame('Frame',nil,UIParent);ghost:SetFrameStrata('TOOLTIP');ghost:SetSize(240,28);ghost:SetClampedToScreen(true)
  local bg=ghost:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetTexture(0,0,0,.93)
  ghost.label=ghost:CreateFontString(nil,'OVERLAY','GameFontNormal');ghost.label:SetPoint('CENTER')
  ghost.mark=CreateFrame('Frame',nil,UIParent);ghost.mark:SetFrameStrata('TOOLTIP')
  ghost.line=ghost.mark:CreateTexture(nil,'OVERLAY')
  ghost.line:SetAllPoints();ghost.line:SetTexture(1,.75,.24,1)
  ghost:EnableKeyboard(true);ghost:SetScript('OnKeyDown',function(_,key)if key=='ESCAPE'then B.EndDrag(true)end end)
 end
 ghost:Show()
end
local function swap(a,b)
 if InCombatLockdown()then return end
 local list=B.DB().bars
 local ai,bi
 for i,v in ipairs(list)do if v==a then ai=i elseif v==b then bi=i end end
 if ai and bi and B.CanPlace(a,b.edge,a.size,b)and B.CanPlace(b,a.edge,b.size,a)then
  a.edge,b.edge=b.edge,a.edge;list[ai],list[bi]=b,a;B.Refresh();B.UpdateEditor()
 end
end
function B.EndDrag(cancel)
 if not drag then return end
 local t=drag;drag=nil;ghost:Hide();ghost.mark:Hide()
 if cancel or not (B.Editing()or B.customizing)or InCombatLockdown()then return end
 local p=target()
 if t.e then
  if not p then return end
  local ri,a,i=destination(p)
  B.MoveWidget(t.bar.rows[t.ri],t.e.w,p.bar.rows[ri],a,i)
 else
  local edge,other=barTarget(p)
  local source=t.bar
  if not edge or edge==source.edge then return end
  local ok=B.MoveBar(source,edge,other)
  if ok=='swap'then
   StaticPopupDialogs.STORMBAR_SWAP={text='Swap these StormBars?',button1=YES,button2=CANCEL,
    timeout=0,whileDead=true,hideOnEscape=true,OnAccept=function()
     if (B.Editing()or B.customizing)and other.edge==edge then swap(source,other)end
    end}
   StaticPopup_Show('STORMBAR_SWAP');return
  elseif not ok then E.Print('No space on that edge.');return end
 end
 B.Refresh();B.UpdateEditor()
end
function B.InteractTick(now)
 if drag then
  local x,y=cursor();local p=target()
  ghost:ClearAllPoints();ghost:SetPoint('BOTTOM',UIParent,'BOTTOMLEFT',x,y+15)
  ghost.mark:Hide()
  if drag.e and p then
   local ri,a,_,line=destination(p)
   local h=B.sizes[p.bar.size]/p.count
   local offset=(ri-1)*h
   ghost.mark:ClearAllPoints();ghost.mark:SetSize(p.vertical and h or 2,p.vertical and 2 or h)
   ghost.mark:SetPoint('TOPLEFT',p,'TOPLEFT',p.vertical and offset or line,p.vertical and -line or -offset)
   ghost.line:SetAlpha(1);ghost.mark:Show();ghost.line:Show()
   local w=drag.e.w
   ghost.label:SetText((B.widgets[w.id]and B.widgets[w.id].name or w.id)..'  /  '..p.bar.edge..'  /  '..a)
  elseif not drag.e then
   local edge,other=barTarget(p)
   if edge and edge~=drag.bar.edge then
    local side=edge=='LEFT'or edge=='RIGHT'
    local h=B.sizes[drag.bar.size]
    ghost.mark:ClearAllPoints()
    ghost.mark:SetPoint(edge,UIParent,edge)
    ghost.mark:SetSize(side and h or UIParent:GetWidth(),side and UIParent:GetHeight()or h)
    ghost.line:SetAlpha(.27);ghost.mark:Show();ghost.line:Show()
    ghost.label:SetText((other and 'Swap bars' or 'Move bar')..'  /  '..edge)
   else ghost.label:SetText('Drag to another edge')end
  else ghost.label:SetText('Drop here to cancel')end
 elseif hover then
  if not hover:IsVisible()then close()
  elseif at and now>=at then at=nil;show(hover)
  elseif tray and tray:IsShown()and tray:IsMouseOver()then closeAt=nil
  elseif pinned and detail and detail:IsShown()and detail:IsMouseOver()then return
  elseif pinned and hover.e and not hover.e.more and detail and not detail:IsShown()then close()
  elseif pinned then
   if (IsMouseButtonDown('LeftButton')or IsMouseButtonDown('RightButton'))and not hover:IsMouseOver()then close()end
  elseif not hover:IsMouseOver()then
   closeAt=closeAt or now+.3;if now>=closeAt then close()end
  end
 end
end

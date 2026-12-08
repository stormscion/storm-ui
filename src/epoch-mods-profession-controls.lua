-- Storm UI trainer and profession layouts use the stock list and detail frames.
do
local E=EpochModsStormscion;local M,I=E and E.FeatureSettings,E and E.Interface
if not M or not I then return end
local C=E.CPA;local P={};I.Professions=P
M.Register('interface','professions',function(s)return{enabled=M.On(s,'EnhanceProfessions')}end)
M.Register('interface','trainers',function(s)return{enabled=M.On(s,'EnhanceTrainers'),trainAll=M.On(s,'ShowTrainAllBtn',true)}end)
local function active(group)
 return E.ModuleEnabled('interface')and M.CanOwnFeature('professionsClaimed')
  and not(IsAddOnLoaded and IsAddOnLoaded('ElvUI'))and M.Group('interface',group).enabled
end
local panelWidth,panelHeight=714,512
local listTop,detailsTop,contentBottom=96,75,482
local rowHeight=16 -- Matches the native FauxScrollFrame scroll increment.
local rows=math.floor((contentBottom-listTop)/rowHeight)
local listHeight=rows*rowHeight
local detailsHeight=contentBottom-detailsTop
local trainerDetailsHeight=contentBottom-listTop
-- The native trainer footer recess runs from atlas y=155 to y=173 in the
-- slice ending at y=184. Its center is 20 units above the frame bottom.
local trainerFooterCenter,trainerFooterButtonHeight=20,18
local states={trainers={root='ClassTrainerFrame',rowPrefix='ClassTrainerSkill',count='CLASS_TRAINER_SKILLS_DISPLAYED'},professions={root='TradeSkillFrame',rowPrefix='TradeSkillSkill',count='TRADE_SKILLS_DISPLAYED'}}
P.states=states
local hooks={};local nativeHook=hooksecurefunc
local function ScopedHook(group,id,target,method,fn)
 if type(target)=='string'then fn=method;method=nil;if type(_G[target])~='function'then return end
 elseif not target or type(target[method])~='function'then return end
 local key=group..':'..tostring(id);local h=hooks[key]
 if h then h.callback=fn;return end
 h={callback=fn};hooks[key]=h
 local callback=function(...)if states[group].owned and active(group)then return h.callback(...)end end
 if method then nativeHook(target,method,callback)else nativeHook(target,callback)end
end
local function ScopedHookScript(group,id,frame,event,fn)
 local key=group..':'..tostring(id);local h=hooks[key]
 if h then h.callback=fn;return end
 h={callback=fn};hooks[key]=h
 frame:HookScript(event,function(...)if states[group].owned and active(group)then return h.callback(...)end end)
end
local function Inset(group,id,parent,layer)
 local st=states[group];st.insets=st.insets or{}
 local t=st.insets[id];if not t then t=(parent or _G[st.root]):CreateTexture(nil,layer or 'BACKGROUND');st.insets[id]=t end
 t:Show();return t
end
local function capture(st,obj,mask)
 if not obj then return end
 local r={object=obj};st.saved[#st.saved+1]=r
 for property in mask:gmatch('%S+')do
  if property=='points'then r.points={};for i=1,obj:GetNumPoints()do r.points[i]={obj:GetPoint(i)}end
  elseif property=='size'then r.size={obj:GetWidth(),obj:GetHeight()}
  elseif property=='width'then r.width=obj:GetWidth()
  elseif property=='scale'then r.scale=obj:GetScale()
  elseif property=='alpha'then r.alpha=obj:GetAlpha()
  elseif property=='shown'then r.shown=obj:IsShown()
  elseif property=='text'then r.text=obj:GetText();r.hasText=true
  elseif property=='texture'then r.texture=obj:GetTexture();r.hasTexture=true;r.coords={obj:GetTexCoord()}
  elseif property=='level'then r.level=obj:GetFrameLevel()
  elseif property=='wrap'then if obj.CanWordWrap then r.wrap=obj:CanWordWrap()else r.wrap=true end
  elseif property=='justify'then r.justify=obj:GetJustifyH()end
 end
end
local panelKeys={'defined','enabled','area','pushable','xoffset','yoffset','bottomClampOverride','width','height','whileDead','showFailedFunc'}
local specifications={
 trainers={ClassTrainerFrame='size',ClassTrainerNameText='points',ClassTrainerListScrollFrame='points size',ClassTrainerDetailScrollFrame='points size',ClassTrainerDetailScrollFrameTop='alpha',ClassTrainerDetailScrollFrameBottom='alpha',ClassTrainerExpandTabLeft='shown',ClassTrainerHorizontalBarLeft='shown points',ClassTrainerTrainButton='points size',ClassTrainerCancelButton='size points text',ClassTrainerFrameCloseButton='points',ClassTrainerFrameFilterDropDown='points',ClassTrainerMoneyFrame='points scale',ClassTrainerGreetingText='shown',ClassTrainerSkillHighlightFrame='width'},
 professions={TradeSkillFrame='size',TradeSkillFrameTitleText='points',TradeSkillListScrollFrame='points size',TradeSkillDetailScrollFrame='points size',TradeSkillDetailScrollFrameTop='alpha',TradeSkillDetailScrollFrameBottom='alpha',TradeSkillExpandTabLeft='shown',TradeSkillHorizontalBarLeft='size shown',TradeSkillFrameBottomLeftTexture='shown',TradeSkillFrameBottomRightTexture='shown',TradeSkillRankFrameSkillRank='points',TradeSkillCreateButton='points',TradeSkillCancelButton='size points text',TradeSkillFrameCloseButton='points',TradeSkillInvSlotDropDown='points',TradeSkillSubClassDropDown='points',TradeSkillFrameEditBox='points level',TradeSkillFrameAvailableFilterCheckButton='points',TradeSkillFrameAvailableFilterCheckButtonText='width wrap justify',TradeSkillHighlightFrame='width'},
}
-- GetRegions order is not a texture contract: fonts and later artwork can
-- move its numeric slots. Identify native art before adding our own insets.
local function artRoles(group)
 local st=states[group];if st.art then return st.art end
 local root=_G[st.root];if not root then return end
 local art={}
 if group=='professions'then
  -- Linked recipes change these two paths before the layout may first open.
  art.bottomLeft,art.bottomRight=TradeSkillFrameBottomLeftTexture,TradeSkillFrameBottomRightTexture
 end
 for _,region in ipairs({root:GetRegions()})do
  local path=region.GetTexture and region:GetTexture()
  if type(path)=='string'then
   path=path:lower():gsub('/','\\'):gsub('%.blp$',''):gsub('%.tga$','')
   if path:find('ui%-classtrainer%-topleft$')then art.topLeft=region
   elseif path:find('ui%-classtrainer%-topright$')then art.topRight=region
   elseif not art.bottomLeft and path:find('ui%-classtrainer%-botleft$')then art.bottomLeft=region
   elseif not art.bottomRight and path:find('ui%-classtrainer%-botright$')then art.bottomRight=region
   elseif path:find('ui%-classtrainer%-horizontalbar$')then
    if region==_G[group=='trainers'and'ClassTrainerHorizontalBarLeft'or'TradeSkillHorizontalBarLeft']then art.dividerLeft=region
    else art.dividerRight=region end
   end
  end
 end
 if not(art.topLeft and art.topRight and art.bottomLeft and art.bottomRight and art.dividerLeft and art.dividerRight)then return end
 st.art=art;return art
end
local function begin(group)
 local st=states[group];local root=_G[st.root]
 st.saved={};st.rows=_G[st.count];st.panel=UIPanelWindows[st.root];st.attributes={}
 for _,key in ipairs(panelKeys)do st.attributes[key]=root:GetAttribute('UIPanelLayout-'..key)end
 for name,mask in pairs(specifications[group])do capture(st,_G[name],mask)end
 if group=='professions'then capture(st,TradeSkillRankFrame,'points')end
 local name=group=='trainers'and'ClassTrainer'or'TradeSkill'
 if group=='professions'then
  capture(st,TradeSkillListScrollFrameScrollBar,'points')
  capture(st,TradeSkillDetailScrollFrameScrollBar,'points')
 end
 capture(st,_G[name..'ExpandButtonFrame'],'points')
 st.listScrollArt={}
 for _,region in ipairs({_G[name..'ListScrollFrame']:GetRegions()})do
  local path=region.GetTexture and region:GetTexture()
  if type(path)=='string' and path:lower():find('ui-classtrainer-scrollbar',1,true)then
   st.listScrollArt[#st.listScrollArt+1]=region
   capture(st,region,'alpha')
  end
 end
 local regions=assert(artRoles(group),'Native profession/trainer artwork could not be identified')
 for role,region in pairs(regions)do
  capture(st,region,(role=='topLeft'or role=='topRight')and'texture points size shown'or'shown')
 end
 for i=1,group=='trainers'and math.max(11,st.rows)or st.rows do capture(st,_G[st.rowPrefix..i],'points width size')end
 st.owned=true
end
local function panel(group,restore)
 local st=states[group];local root=_G[st.root]
 if restore then
  UIPanelWindows[st.root]=st.panel
  for _,key in ipairs(panelKeys)do root:SetAttribute('UIPanelLayout-'..key,st.attributes[key])end
 else
  for key,value in pairs(UIPanelWindows[st.root])do root:SetAttribute('UIPanelLayout-'..key,value)end
  root:SetAttribute('UIPanelLayout-defined',true);root:SetAttribute('UIPanelLayout-enabled',true)
 end
 if UpdateUIPanelPositions and root:IsShown()then UpdateUIPanelPositions()end
end
local function restore(group)
 local st=states[group];if not st.owned then return end;st.owned=false
 _G[st.count]=st.rows
 for _,r in ipairs(st.saved)do
  local o=r.object
  if r.points then o:ClearAllPoints();for _,point in ipairs(r.points)do o:SetPoint(unpack(point))end end
  if r.size then o:SetSize(unpack(r.size))end
  if r.width then o:SetWidth(r.width)end
  if r.scale then o:SetScale(r.scale)end
  if r.alpha then o:SetAlpha(r.alpha)end
  if r.shown~=nil then if r.shown then o:Show()else o:Hide()end end
  if r.hasText then o:SetText(r.text)end
  if r.hasTexture then o:SetTexture(r.texture);o:SetTexCoord(unpack(r.coords))end
  if r.level then o:SetFrameLevel(r.level)end
  if r.wrap~=nil then o:SetWordWrap(r.wrap)end
  if r.justify then o:SetJustifyH(r.justify)end
 end
 for _,texture in pairs(st.insets or{})do texture:Hide()end
 for i=st.rows+1,rows do local row=_G[st.rowPrefix..i];if row then row:Hide()end end
 panel(group,true);st.saved=nil
 if _G[st.root]:IsShown()then
  local update=group=='trainers'and ClassTrainerFrame_Update or TradeSkillFrame_Update
  if update then update()end
 end
end
local function place(frame,point,other,relative,x,y)
 if frame then frame:ClearAllPoints();frame:SetPoint(point,other,relative,x,y)end
end
local trainerArt=[[Interface\ClassTrainerFrame\UI-ClassTrainer-]]
local tradeBottom=[[Interface\TradeSkillFrame\UI-TradeSkill-BotLeft]]
local listBackdrop=[[Interface\RaidFrame\UI-RaidFrame-GroupBg]]
local function windowSlice(group,id,path,x,y,w,h,u,v,uw,vh,sourceWidth,sourceHeight,parent,layer)
 local texture=Inset(group,id,parent,layer)
 texture:SetTexture(path)
 texture:SetTexCoord(u/sourceWidth,(u+uw)/sourceWidth,v/sourceHeight,(v+vh)/sourceHeight)
 texture:SetSize(w,h)
 place(texture,'TOPLEFT',_G[states[group].root],'TOPLEFT',x,-y)
end
local function scrollTrack(group,name,x,y,height)
 local scrollbar=_G[name..'ScrollBar']
 if not scrollbar then return end
 local path=trainerArt..'ScrollBar'
 windowSlice(group,name..'TrackTop',path,x,y,30,24,0,0,30,24,64,128,scrollbar)
 windowSlice(group,name..'TrackMiddle',path,x,y+24,30,height-48,0,24,30,80,64,128,scrollbar)
 windowSlice(group,name..'TrackBottom',path,x,y+height-24,30,24,34,104,30,24,64,128,scrollbar)
end
local function trainerSlice(...)
 windowSlice('trainers',...)
end
local function applyTrainerArt(root,art)
 for _,region in pairs(art)do region:Hide()end

 -- The stock atlas leaves 34px of transparent space beyond the close button.
 -- Keep both caps at native size and extend the two center sections together.
 local topLeft,topRight=trainerArt..'TopLeft',trainerArt..'TopRight'
 local bottomLeft,bottomRight=trainerArt..'BotLeft',trainerArt..'BotRight'
 local portraitWidth,rightCap=76,panelWidth-62
 local headerSplit=portraitWidth+math.floor((rightCap-portraitWidth)*180/(180+66)+.5)
 art.topLeft:SetTexCoord(0,portraitWidth/256,0,listTop/256)
 art.topLeft:SetSize(portraitWidth,listTop)
 place(art.topLeft,'TOPLEFT',root,'TOPLEFT',0,0);art.topLeft:Show()
 art.topRight:SetTexCoord(66/128,1,0,listTop/256)
 art.topRight:SetSize(62,listTop)
 place(art.topRight,'TOPRIGHT',root,'TOPRIGHT',0,0);art.topRight:Show()
 trainerSlice('headerLeft',topLeft,portraitWidth,0,headerSplit-portraitWidth,listTop,76,0,180,96,256,256)
 trainerSlice('headerRight',topRight,headerSplit,0,rightCap-headerSplit,listTop,0,0,66,96,128,256)

 -- Both side-by-side wells use dark client art, matching the native trainer
 -- fonts and requirement colors. Sample the backdrop at a uniform scale.
 local wellHeight,divider,rightEdge=trainerDetailsHeight,341,panelWidth-44
 local detailEdge=divider+8
 local leftWidth,rightWidth=divider-17,rightEdge-detailEdge
 local detailSample=256*rightWidth/wellHeight
 trainerSlice('recipe',listBackdrop,17,listTop,leftWidth,wellHeight,0,0,256*leftWidth/wellHeight,256,256,256)
 trainerSlice('details',listBackdrop,detailEdge,listTop,rightWidth,wellHeight,256-detailSample,0,detailSample,256,256,256)
 trainerSlice('divider',topLeft,divider,listTop,8,wellHeight,12,96,8,160,256,256)
 local halfHeight=wellHeight/2
 trainerSlice('leftEdgeTop',topLeft,0,listTop,17,halfHeight,0,96,17,160,256,256)
 trainerSlice('leftEdgeBottom',bottomLeft,0,listTop+halfHeight,17,halfHeight,0,0,17,154,256,256)
 trainerSlice('rightEdgeTop',topRight,rightEdge,listTop,44,halfHeight,84,96,44,160,128,256)
 trainerSlice('rightEdgeBottom',bottomRight,rightEdge,listTop+halfHeight,44,halfHeight,84,0,44,154,128,256)

 -- Retain the stock wallet recess around the expanded wallet's x=71 center.
 local footerHeight=panelHeight-contentBottom
 trainerSlice('footerLeft',bottomLeft,0,contentBottom,17,footerHeight,0,154,17,30,256,256)
 trainerSlice('wallet',bottomLeft,17,contentBottom,108,footerHeight,17,154,167,30,256,256)
 trainerSlice('footerJoin',bottomLeft,125,contentBottom,13,footerHeight,184,154,13,30,256,256)
 trainerSlice('footer',bottomLeft,138,contentBottom,rightEdge-138,footerHeight,197,154,59,30,256,256)
 trainerSlice('footerRight',bottomRight,rightEdge,contentBottom,44,footerHeight,84,154,44,30,128,256)

 scrollTrack('trainers','ClassTrainerListScrollFrame',316,listTop-2,listHeight+4)
 scrollTrack('trainers','ClassTrainerDetailScrollFrame',646,listTop-5,wellHeight+6)
end
local function professionSlice(...)
 windowSlice('professions',...)
end
local questLogArt=[[Interface\QuestFrame\UI-QuestLogDualPane-Left]]
local function professionWellSlice(id,x,y,w,h,u,v,uw,vh)
 professionSlice(id,questLogArt,x,y,w,h,u,v,uw,vh,512,512,nil,'BORDER')
end
local function professionScrollTrack(name,x,top,height)
 -- Use the Quest Log's opaque gutter, keeping the arrow recesses at native size.
 local cap=22
 professionWellSlice(name..'TrackTop',x,top,24,cap,322,70,24,cap)
 professionWellSlice(name..'TrackMiddle',x,top+cap,24,height-2*cap,322,92,24,298)
 professionWellSlice(name..'TrackBottom',x,top+height-cap,24,cap,322,390,24,cap)

 local viewport,slider=_G[name],_G[name..'ScrollBar']
 if slider then
  -- The 16px slider and its arrows sit in the center of the gutter.
  place(slider,'TOPLEFT',viewport,'TOPRIGHT',4,-16)
  slider:SetPoint('BOTTOMLEFT',viewport,'BOTTOMRIGHT',4,16)
 end
end
local function applyProfessionArt(root,art)
 for _,region in pairs(art)do region:Hide()end
 -- The native frame reserves 34 pixels of transparent space on the right.
 -- Keep the portrait ring and close cap at their original size and extend the middle.
 local rightCap=panelWidth-62
 art.topLeft:SetTexCoord(0,76/256,0,96/256)
 art.topLeft:SetSize(76,96)
 place(art.topLeft,'TOPLEFT',root,'TOPLEFT',0,0);art.topLeft:Show()
 art.topRight:SetTexCoord(66/128,1,0,52/256)
 art.topRight:SetSize(62,52)
 place(art.topRight,'TOPRIGHT',root,'TOPRIGHT',0,0);art.topRight:Show()
 professionSlice('header',trainerArt..'TopLeft',76,0,rightCap-76,96,76,0,180,96,256,256)
 professionSlice('rightShoulder',trainerArt..'TopRight',rightCap,52,62,44,66,52,62,44,128,256)

 -- Slate between the panes, native metal down the sides, and a plain footer.
 -- The bottom crop starts below the stock trainer and profession button recesses.
 professionSlice('slate',trainerArt..'TopLeft',17,92,panelWidth-61,412,96,34,144,49,256,256)
 professionSlice('leftEdge',trainerArt..'TopLeft',0,96,17,408,0,96,17,160,256,256)
 professionSlice('rightEdge',trainerArt..'TopRight',panelWidth-44,96,44,408,84,96,44,160,128,256)
 professionSlice('bottomLeft',tradeBottom,0,504,17,8,0,177,17,8,256,256)
 professionSlice('bottom',tradeBottom,17,504,panelWidth-61,8,24,177,211,8,256,256)
 professionSlice('bottomRight',trainerArt..'BotRight',panelWidth-44,504,44,8,84,176,44,8,128,256)

 local listWellTop,detailWellTop=listTop-2,detailsTop-2
 professionWellSlice('recipe',17,listWellTop,302,listHeight+4,13,70,309,342)
 professionSlice('details',listBackdrop,349,detailWellTop,299,detailsHeight+4,
  0,0,256*299/(detailsHeight+4),256,256,256,nil,'BORDER')
 professionScrollTrack('TradeSkillListScrollFrame',319,listWellTop,listHeight+4)
 professionScrollTrack('TradeSkillDetailScrollFrame',648,detailWellTop,detailsHeight+4)
end
local function expandWindow(group)
 local st=states[group]
 local trainer=group=='trainers'
 local name=trainer and'ClassTrainer'or'TradeSkill'
 local root=_G[st.root]
 local left,right=_G[name..'ListScrollFrame'],_G[name..'DetailScrollFrame']
 UIPanelWindows[st.root]={area='override',pushable=0,xoffset=0,yoffset=12,width=panelWidth,height=panelHeight,whileDead=1}
 root:SetSize(panelWidth,panelHeight)
 if trainer then applyTrainerArt(root,st.art)else applyProfessionArt(root,st.art)end
 place(_G[trainer and 'ClassTrainerNameText'or'TradeSkillFrameTitleText'],'TOP',root,'TOP',0,-16)
 place(_G[name..'FrameCloseButton'],'TOPRIGHT',root,'TOPRIGHT',-30,-8)
 place(left,'TOPLEFT',root,'TOPLEFT',24,-listTop);left:SetSize(295,listHeight)
 place(right,'TOPLEFT',root,'TOPLEFT',352,-(trainer and listTop or detailsTop))
 right:SetSize(296,trainer and trainerDetailsHeight or detailsHeight)
 place(_G[name..'ExpandButtonFrame'],'TOPLEFT',root,'TOPLEFT',19,-70)
 _G[name..'DetailScrollFrameTop']:SetAlpha(0)
 _G[name..'DetailScrollFrameBottom']:SetAlpha(0)
 for _,region in ipairs(st.listScrollArt)do region:SetAlpha(0)end
 for i=1,rows do
  local rowName=st.rowPrefix..i
  local row=_G[rowName]
  if not row then row=CreateFrame('Button',rowName,root,st.rowPrefix..'ButtonTemplate');row:SetID(i);row:Hide()end
  place(row,'TOPLEFT',left,'TOPLEFT',0,-(i-1)*rowHeight)
  row:SetSize(293,rowHeight)
 end
 _G[st.count]=rows
 local highlight=_G[name..(trainer and'SkillHighlightFrame'or'HighlightFrame')]
 highlight:SetWidth(290)
 ScopedHook(group,'highlight',highlight,'Show',function()highlight:SetWidth(290)end)
 local close=_G[name..'CancelButton']
 close:SetSize(80,trainer and trainerFooterButtonHeight or 22);close:SetText(CLOSE or'Close')
 if trainer then
  ClassTrainerTrainButton:SetHeight(trainerFooterButtonHeight)
  place(ClassTrainerTrainButton,'LEFT',root,'BOTTOMLEFT',252,trainerFooterCenter)
  place(close,'RIGHT',root,'BOTTOMRIGHT',-42,trainerFooterCenter)
  local money=ClassTrainerMoneyFrame
  local originalScale=money:GetScale()
  local function fitTrainerMoney()
   -- MoneyFrame_Update includes a blank 13px after the visible denominations.
   local padding=13
   local scale=math.min(originalScale,98/math.max(1,money:GetWidth()-padding))
   if money:GetScale()~=scale then money:SetScale(scale)end
   place(money,'CENTER',root,'BOTTOMLEFT',71/scale+padding/2,trainerFooterCenter/scale)
  end
  fitTrainerMoney()
  ScopedHookScript(group,'moneyWidth',money,'OnSizeChanged',fitTrainerMoney)
  place(ClassTrainerFrameFilterDropDown,'TOPRIGHT',root,'TOPRIGHT',-64,-34)
  ClassTrainerGreetingText:Hide()
  local function preserveTrainerRows()
   _G[st.count]=rows
   left:SetHeight(listHeight);right:SetHeight(trainerDetailsHeight)
  end
  for _,method in ipairs({'ClassTrainer_SetToClassTrainer','ClassTrainer_SetToTradeSkillTrainer'})do
   ScopedHook(group,method,method,preserveTrainerRows)
  end
  ScopedHook(group,'rowWidth','ClassTrainerFrame_Update',function()
   for i=1,rows do _G[st.rowPrefix..i]:SetWidth(293)end
  end)
 else
  place(close,'BOTTOMRIGHT',root,'BOTTOMRIGHT',-42,5)
  place(TradeSkillCreateButton,'BOTTOMLEFT',root,'BOTTOMLEFT',508,5)
  local rank=TradeSkillRankFrame
  if rank then
   place(rank,'TOPLEFT',root,'TOPLEFT',70,-38)
   place(TradeSkillRankFrameSkillRank,'CENTER',rank,'CENTER',0,0)
  end
  place(TradeSkillSubClassDropDown,'TOPLEFT',root,'TOPLEFT',338,-40)
  place(TradeSkillInvSlotDropDown,'TOPLEFT',root,'TOPLEFT',507,-40)
  place(TradeSkillFrameAvailableFilterCheckButton,'TOPLEFT',root,'TOPLEFT',65,-51)
  local label=TradeSkillFrameAvailableFilterCheckButtonText
  label:SetWidth(110);label:SetWordWrap(false);label:SetJustifyH('LEFT')
  place(TradeSkillFrameEditBox,'TOPRIGHT',root,'TOPLEFT',320,-52)
  TradeSkillFrameEditBox:SetFrameLevel(3)
  ScopedHook(group,'rowWidth','TradeSkillFrame_Update',function()
   for i=1,rows do _G[st.rowPrefix..i]:SetWidth(293)end
  end)
 end
end
local function yes(value)return value==true or value==1 end
local function CanTrainLayout()return states.trainers.owned and active('trainers')end
local function CanTrain()return CanTrainLayout()and M.Group('interface','trainers').trainAll and ClassTrainerFrame:IsShown()and not InCombatLockdown()end
local function createTraining()
 local button=CreateFrame('Button','StormUITrainAllButton',ClassTrainerFrame,'UIPanelButtonTemplate')
 button:SetSize(94,trainerFooterButtonHeight);button:SetText('Train All')
 place(button,'LEFT',ClassTrainerFrame,'BOTTOMLEFT',344,trainerFooterCenter)
 local watcher=CreateFrame('Frame')
 local running,scanning,dirty=false,false,false
 local budget,count,deadline=0,0,0
 local pending={}
 local function scan()
  if scanning or running or not CanTrain() then return end
  scanning=true
  local original,expanded
  if GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter then
   original=GetTrainerServiceTypeFilter('unavailable')
   if not yes(original)then expanded=true;SetTrainerServiceTypeFilter('unavailable',1)end
  end
  local startable,total,totalCost,ready={},0,0,0
  for i=1,GetNumTrainerServices()do
   local name,_,kind=GetTrainerServiceInfo(i)
   if name and kind=='available'then startable[name]=true;ready=ready+1 end
  end
  for i=1,GetNumTrainerServices()do
   local name,_,kind=GetTrainerServiceInfo(i)
   if name and (kind=='available'or kind=='unavailable'and startable[name])then
    local level=GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i)or 0
    local skill
    if IsTradeskillTrainer and IsTradeskillTrainer()and GetTrainerServiceSkillReq then
     skill=select(3,GetTrainerServiceSkillReq(i))
    end
    if kind=='available'or level<=(UnitLevel and UnitLevel('player')or math.huge)and skill~=0 and skill~=false then
     total=total+1;totalCost=totalCost+math.max(0,GetTrainerServiceCost(i)or 0)
    end
   end
  end
  if expanded then SetTrainerServiceTypeFilter('unavailable',original or 0)end
  scanning=false;count,budget=total,totalCost
  if CanTrain()and ready>0 and not running then button:Enable()else button:Disable()end
 end
 local function stop(reset)
  running,dirty=false,false;watcher:SetScript('OnUpdate',nil)
  if reset then pending={}end
 end
 local function key(name,rank)return name..'\n'..(rank or'')end
 local function buy()
  if not running or not CanTrain()then stop();return end
  local rows,money,waiting={},GetMoney(),false
  for i=GetNumTrainerServices(),1,-1 do
   local name,rank,kind=GetTrainerServiceInfo(i)
   if name and kind=='available'then rows[#rows+1]={i,key(name,rank),math.max(0,GetTrainerServiceCost(i)or 0)}end
  end
  local available={}
  for _,row in ipairs(rows)do available[row[2]]=true end
  for id,cost in pairs(pending)do
   if available[id]then money=money-cost;waiting=true else pending[id]=nil end
  end
  for _,row in ipairs(rows)do
   if not running or not CanTrain()then stop();return end
   local name,rank,kind=GetTrainerServiceInfo(row[1])
   if name and kind=='available'and key(name,rank)==row[2]and not pending[row[2]]and money>=row[3]then
    money=money-row[3];pending[row[2]]=row[3];waiting=true
    deadline=1.5
    BuyTrainerService(row[1])
   end
  end
  if not waiting or not CanTrain()then stop();scan()end
 end
 local function update(_,dt)
  deadline=deadline-dt
  if not CanTrain()or deadline<=0 then stop();scan();return end
  if dirty then dirty=false;buy()end
 end
 button:SetScript('OnClick',function()
  if not CanTrain()or running then return end
  running=true;deadline=1.5;button:Disable();watcher:SetScript('OnUpdate',update)
  buy()
 end)
 button:SetScript('OnEnter',function(self)
  if count==0 or not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_TOP')
  GameTooltip:ClearLines()
  GameTooltip:AddLine(('Train %d %s for %s'):format(count,count==1 and'skill'or'skills',GetCoinTextureString(budget)))
  GameTooltip:Show()
 end)
 button:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end)
 watcher:SetScript('OnEvent',function(_,event)
  if event=='TRAINER_CLOSED'then stop(true)
  elseif running then dirty=true
  else scan()end
 end)
 return {button=button,stop=stop,scan=scan,watcher=watcher}
end
local function stop()
 if P.training then P.training.stop();P.training.watcher:UnregisterEvent('TRAINER_UPDATE');P.training.watcher:UnregisterEvent('TRAINER_CLOSED')end
 if P.training then P.training.button:Hide()end
end
local function openTrainer()
 if not CanTrainLayout()then return end
 if not P.training then P.training=createTraining()end
 if M.Group('interface','trainers').trainAll then P.training.button:Show()else stop();return end
 if CanTrain()then
  P.training.watcher:RegisterEvent('TRAINER_UPDATE');P.training.watcher:RegisterEvent('TRAINER_CLOSED')
  P.training.scan()
 else P.training.button:Disable()end
end
local function closedTrainer()
 if P.training then P.training.stop(true);P.training.watcher:UnregisterEvent('TRAINER_UPDATE');P.training.watcher:UnregisterEvent('TRAINER_CLOSED')end
end
local function ready(group)
 local st=states[group];if not _G[st.root]or not _G[st.count]then return false end
 for name in pairs(specifications[group])do if not _G[name]then return false end end
 return artRoles(group)~=nil
end
local driver=CreateFrame('Frame');P.driver=driver
function P.ApplySettings()
 if InCombatLockdown()then C.RequestApply('interface');return end
 if not M.CanOwn()then stop();restore('trainers');restore('professions');driver:UnregisterEvent('ADDON_LOADED');driver:UnregisterEvent('PLAYER_REGEN_DISABLED');driver:UnregisterEvent('PLAYER_REGEN_ENABLED');return end
 M.Initialize('interface')
 local waiting=false
 for _,group in ipairs({'professions','trainers'})do
  local st=states[group]
  if active(group)and ready(group)then
   if not st.owned then
    begin(group)
    expandWindow(group)
    if group=='trainers'then
     ScopedHookScript('trainers','open',ClassTrainerFrame,'OnShow',openTrainer)
     ScopedHookScript('trainers','close',ClassTrainerFrame,'OnHide',closedTrainer)
    end
    panel(group,false)
   end
   if group=='trainers'then openTrainer()end
  else
   if active(group)then waiting=true end
   if group=='trainers'then stop()end
   restore(group)
  end
 end
 if waiting then driver:RegisterEvent('ADDON_LOADED')else driver:UnregisterEvent('ADDON_LOADED')end
 if active('trainers')then
  driver:RegisterEvent('PLAYER_REGEN_DISABLED');driver:RegisterEvent('PLAYER_REGEN_ENABLED')
 else driver:UnregisterEvent('PLAYER_REGEN_DISABLED');driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
end
local base=I.ApplySettings
I.ApplySettings=function(...)base(...);P.ApplySettings()end
function I.ResetProfessions()
 local s=E.Settings('interface')
 s.repeatEnchant=false;s.professionSearch=true;s.professionRecipes=true
 return M.Reset('interface','professions')
end
function I.ResetTrainers()
 E.Settings('interface').trainerSearch=true
 return M.Reset('interface','trainers')
end
local schema=C.schemas.interface
schema.sections[#schema.sections+1]={id='professions',title='Professions',compact=true,fields={
 {key='professions.enabled',type='toggle',label='Wide profession window',tooltip='Uses a wider profession window with more recipes visible beside the recipe details.'},
 {key='professionSearch',type='toggle',default=true,label='Recipe search',tooltip='Search learned recipes and categories, including recipes in collapsed categories.'},
 {key='professionRecipes',type='toggle',default=true,label='Unlearned recipe browser',tooltip='Open a side panel with unlearned recipes, skill requirements and available acquisition information.'},
 {key='repeatEnchant',type='toggle',default=false,label='Repeat enchant on selected gear',tooltip='Adds a button to repeat the selected enchant on an equipped item. Each application still uses the native overwrite confirmation.'},
 {type='action',label='Reset profession settings',method='ResetProfessions'},
}}
schema.sections[#schema.sections+1]={id='trainers',title='Trainers',fields={
 {key='trainers.enabled',type='toggle',label='Expanded trainer window'},
 {key='trainerSearch',type='toggle',default=true,label='Trainer search',tooltip='Search the current trainer’s services, including collapsed categories.'},
 {key='trainers.trainAll',type='toggle',label='Show Train All button',tooltip='Click Train All at a trainer to learn available skills. Training stops if you close the window, enter combat, or run out of money.'},
 {type='action',label='Reset trainer settings',method='ResetTrainers'},
}}
I.ProfessionsReady=true
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,name)
 if event=='PLAYER_REGEN_DISABLED'then closedTrainer()
 elseif event=='PLAYER_REGEN_ENABLED'then openTrainer()
 elseif event=='PLAYER_LOGIN'or(event=='ADDON_LOADED'and(name=='Blizzard_TrainerUI'or name=='Blizzard_TradeSkillUI'))then P.ApplySettings()end
end)
end

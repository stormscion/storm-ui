local E=EpochModsStormscion
local M,L,C=E.CombatMeter,E.CombatMeterLoader,E.CPA
local WHITE=[[Interface\Buttons\WHITE8X8]]
local MELEE=[[Interface\Icons\INV_Sword_04]]
local UNKNOWN_ICON=[[Interface\Icons\INV_Misc_QuestionMark]]
local max,min=math.max,math.min
local label,button=L.Label,L.Button
local metric='damage'
local metrics={'damage','healing','interrupts'}
local historySelection
local scope='pull'
local offset=0
local sorted,shown,spellRows,reportRows={},{},{},{}
local paintTooltip,openDetails,paintDetails,closeDetails
local openRecap,paintRecap
local openReview,paintReview,openTools
local segmentSeconds
local default={damage='Damage',healing='Healing',interrupts='Interrupts'}
local rateUnit={damage='DPS',healing='HPS'}
local function value(data,kind)return data and data[kind]or 0 end
local function ranked(a,b)
 local x,y=value(a,metric),value(b,metric)
 return x>y or x==y and a.guid<b.guid
end

local function clearTooltip(frame)
 if frame.hoverRow and GameTooltip:IsOwned(frame.hoverRow)then GameTooltip:Hide()end
 frame.hoverRow=nil
end
local function hover(frame,value)
 local wanted=value or MouseIsOver and MouseIsOver(frame)
 if frame.hovered==wanted then return end
 frame.hovered=wanted
 M.Wake()
end
local function addHover(region,frame,enter,leave)
 region:SetScript('OnEnter',function(self)
  hover(frame,true)
  if enter then enter(self)end
 end)
 region:SetScript('OnLeave',function(self)
  if leave then leave(self)end
  hover(frame,false)
 end)
end
local function tip(button,frame,caption)
 addHover(button,frame,function(b)
  GameTooltip:SetOwner(b,'ANCHOR_TOP')
  GameTooltip:SetText(type(caption)=='function'and caption()or caption,1,.82,.45)
  GameTooltip:Show()
 end,function(b)if GameTooltip:IsOwned(b)then GameTooltip:Hide()end end)
end
local function switch(value)
 metric=value
 offset=0
 M.Changed()
end
local function retained(selection)
 local history=selection.encounter and M.encounters or M.history
 for _,entry in ipairs(history or {})do if entry==selection then return true end end
end
local function segmentFor(selection)
 if type(selection)=='table'then return retained(selection)and selection or nil end
 if selection=='total'then return M.GetTotal()end
 if selection=='session'then return M.session end
 return M.pull
end
local function currentSegment()
 if historySelection and not retained(historySelection)then
  scope,historySelection,offset='pull',nil,0
 end
 return segmentFor(historySelection or scope)
end
local function chooseScope(value)
 if value=='recap'then openRecap();return end
 if value=='review'then openReview();return end
 if value=='tools'then openTools();return end
 if type(value)=='table'then scope,historySelection=value.encounter and 'encounter'or 'history',value
 else scope,historySelection=value,nil end
 offset=0
 M.Changed()
end
local function showMenu(anchor,entries,value,choose)
 local menu=E.ResourceChoiceMenu(anchor,entries,value,choose)
 local frame=M.view
 frame.menu=menu and menu:IsShown()and menu or nil
 frame.menuAnchor=frame.menu and anchor or nil
 M.Wake()
end
local function segmentName(data)
 if data.encounter and not data.encounterID then return 'Pull  •  '..data.name end
 return data.name..(data.result and '  •  '..data.result or '')
end
local function encounterCaption(data)
 return segmentName(data)..(data.date and '  '..data.date:sub(6)or '')
end
local function scopeEntries(includeRecap)
 local name=M.session and M.session.name
 local entries={{value='pull',label='Pull',icon=L.icons.pull},
  {value='session',label=name and 'Session  •  '..name or 'Session',icon=L.icons.session},
  {value='total',label='Total',icon=L.icons.total}}
 if includeRecap then
  entries[#entries+1]={value='review',label='Encounter review',icon=L.icons.encounter}
  entries[#entries+1]={value='recap',label='Death recap',icon=L.icons.recap}
  entries[#entries+1]={value='tools',label='Raid tools & defensives',icon=L.icons.settings}
 end
 if M.instanceName then
  table.insert(entries,1,{label='Current instance  •  '..M.instanceName,heading=true})
 end
 if #M.encounters>0 then entries[#entries+1]={label='Recent encounters and pulls',heading=true,separator=true}end
 for _,encounter in ipairs(M.encounters)do
  entries[#entries+1]={value=encounter,label=encounterCaption(encounter),icon=L.icons.encounter}
 end
 if #M.history>0 then entries[#entries+1]={label='Recent sessions',heading=true,separator=true}end
 for _,session in ipairs(M.history)do
  entries[#entries+1]={value=session,label=session.name..'  '..session.date,icon=L.icons.history}
 end
 return entries
end
local function openScope(button)
 showMenu(button,scopeEntries(true),historySelection or scope,chooseScope)
end
function M.RefreshAppearance()
 if M.view and M.view:IsShown()then M.ShowView();M.Changed()end
end
local function openAppearance()
 local frame=M.view
 if frame.menu and frame.menu.anchor==frame.menuAnchor then E.HideChoiceMenu()end
 closeDetails()
 if M.recap then M.recap:Hide()end
 if M.review then M.review:Hide()end
 if M.tools then M.tools:Hide()end
 L.ToggleAppearance(frame,M.cfg,M.RefreshAppearance,function(visible)
  frame.appearanceOpen=visible
  M.Wake()
 end)
end
local function report(frame)
 local raid,party=L.GroupSize()
 local channels={{value='PARTY',label='Party',disabled=party==0},
  {value='RAID',label='Raid',disabled=raid==0},{value='SAY',label='Say'},
  {value='GUILD',label='Guild',disabled=not (IsInGuild and IsInGuild())}}
 showMenu(frame,channels,party>0 and 'PARTY'or raid>0 and 'RAID'or 'SAY',function(channel)
  local data=currentSegment()
  if not data or not SendChatMessage then return end
  wipe(reportRows)
  for _,actor in pairs(data.actors)do
   if value(actor,metric)>0 then reportRows[#reportRows+1]=actor end
  end
  table.sort(reportRows,ranked)
  local seconds=max(1,segmentSeconds(data,GetTime()))
  local fmt=M.cfg.numberFormat==2 and L.FullNumber or C.Number
  local unit=rateUnit[metric]
  local title=default[metric]..' ('..segmentName(data)..')'
  for i=1,min(5,#reportRows)do
   local actor=reportRows[i]
   local prefix=i==1 and 'Storm UI '..title..' - 'or ''
   local line=('%s%d. %s - %s'):format(prefix,i,actor.name,fmt(actor[metric]))
   if unit then line=line..(' (%s %s)'):format(fmt(actor[metric]/seconds),unit)end
   SendChatMessage(line,channel)
  end
  wipe(reportRows)
 end)
end
local function openContext(frame)
 local data=currentSegment()
 local options={{value='arrange',label='Arrange frames',disabled=InCombatLockdown()},
  {value='appearance',label='Open options',icon=L.icons.settings},
  {value='report',label='Report top 5',disabled=value(data,metric)<=0},
  {value='review',label='Encounter review',icon=L.icons.encounter},
  {value='recap',label='Death recap',icon=L.icons.recap},
  {value='tools',label='Raid tools & defensives',icon=L.icons.settings}}
 showMenu(frame,options,nil,function(value)
  if value=='appearance'then openAppearance()
  elseif value=='report'then report(frame)
  elseif value=='review'then openReview()
  elseif value=='tools'then openTools()
  elseif value=='recap'then openRecap()
  elseif E.Setup and not InCombatLockdown()then
   local ok,message=E.Setup.StartArrangement('combatMeter')
   if not ok and message then E.Print(message)end
  end
 end)
end
local function collapse()
 M.cfg.collapsed=not M.cfg.collapsed
 clearTooltip(M.view)
 M.RefreshAppearance()
end
local function reset()
 M.Reset(GetTime())
 scope,historySelection='session',nil
 offset=0
 M.Changed()
end

local function scroll(frame,delta)
 local nextOffset=min(frame.scrollLimit or 0,max(0,offset-delta))
 if nextOffset==offset then return end
 clearTooltip(frame)
 offset=nextOffset
 M.Changed()
end

local function bindRow(row,frame)
 row:EnableMouse(true)
 row:EnableMouseWheel(true)
 row:SetScript('OnMouseWheel',function(_,delta)scroll(frame,delta)end)
 row:SetScript('OnMouseUp',function(self,mouseButton)
  if mouseButton=='RightButton'and self.actor then openDetails(self.actor)end
 end)
 addHover(row,frame,function(self)
  if not self.actor then return end
  frame.hoverRow=self
  paintTooltip(self,true)
 end,function(self)
  if frame.hoverRow==self then clearTooltip(frame)end
  M.Changed()
 end)
end

local function createView()
 local frame=L.MakeView(UIParent,{
  damage=function()switch('damage')end,healing=function()switch('healing')end,
  interrupts=function()switch('interrupts')end,
  scope=openScope,collapse=collapse,options=openAppearance,reset=reset,
 },bindRow)
 frame:SetFrameStrata('MEDIUM');frame:SetClampedToScreen(true);frame:EnableMouse(true)
 frame:EnableMouseWheel(true)
 frame:SetScript('OnMouseWheel',scroll)
 frame:SetScript('OnMouseUp',function(self,mouseButton)
  if mouseButton=='RightButton'then openContext(self)end
 end)
 addHover(frame,frame)
 tip(frame.damage,frame,'Damage')
 tip(frame.healing,frame,'Healing')
 tip(frame.interrupts,frame,'Interrupts')
 tip(frame.scope,frame,function()
  local caption=historySelection and segmentName(historySelection)
   or scope=='pull'and 'Pull'or scope=='session'and 'Session'or 'Total'
  return caption..' • Views, encounter review and raid tools'
 end)
 tip(frame.reset,frame,'Start a new session')
 tip(frame.options,frame,'Combat Meter options')
 tip(frame.collapse,frame,function()return M.cfg.collapsed and 'Expand readout'or 'Collapse readout' end)
 return frame
end

function M.RefreshTexture()
 local frame=M.view
 if not frame or not frame:IsShown()or (M.cfg.barTexture or 1)>1 then return end
 local texture=L.Texture(1)
 for _,row in ipairs(frame.rows)do row.fill:SetStatusBarTexture(texture)end
end

function M.ShowView()
 local frame=M.view or createView();M.view=frame
 L.LayoutView(frame,M.cfg)
 L.SetHeaderVisible(frame,not M.cfg.headerOnHover or not not (frame.hovered or frame.menu or frame.appearanceOpen))
 L.Anchor(frame,M.cfg)
 frame.revision=nil
 if not frame:IsShown()then
  frame:SetAlpha(M.fighting and (M.cfg.combatOpacity or 100)/100 or (M.cfg.idleOpacity or 30)/100)
  frame:Show()
 end
end

function M.HideView()
 local frame=M.view
 M.CancelInspections()
 clearTooltip(frame)
 for _,button in ipairs({frame.damage,frame.healing,frame.interrupts,frame.scope,frame.reset,frame.options,frame.collapse})do
  if GameTooltip:IsOwned(button)then GameTooltip:Hide();break end
 end
 if frame.menu and frame.menu.anchor==frame.menuAnchor then E.HideChoiceMenu()end
 L.CloseAppearance(frame)
 closeDetails()
 if M.recap then M.recap:Hide()end
 if M.review then M.review:Hide()end
 if M.tools then M.tools:Hide()end
 frame.hovered,frame.menu,frame.menuAnchor=nil,nil,nil
 frame:Hide()
end

function M.ClearView()
 wipe(sorted);wipe(shown)
 offset=0
 scope,historySelection='pull',nil
 local frame=M.view
 if not frame then return end
 for _,row in ipairs(frame.rows)do row.actor=nil end
 frame.data=nil
end

function M.Fade(elapsed)
 local frame=M.view
 if frame.menu and (not frame.menu:IsShown()or frame.menu.anchor~=frame.menuAnchor)then frame.menu,frame.menuAnchor=nil,nil end
 local interacting=not not (frame.hovered or frame.menu or frame.appearanceOpen)
 if L.SetHeaderVisible(frame,not M.cfg.headerOnHover or interacting)
  and frame.hoverRow and GameTooltip:IsOwned(frame.hoverRow)then
  L.PlaceBeside(GameTooltip,frame,frame.hoverRow,8)
 end
 local combat=M.fighting or M.playerCombat
 local opacity=(combat and M.cfg.combatOpacity or M.cfg.idleOpacity)or (combat and 100 or 30)
 local target=interacting and 1 or opacity/100
 local current=frame:GetAlpha()
 local delta=target-current
 if math.abs(delta)<=.004 then
  if delta~=0 then frame:SetAlpha(target)end
  return frame.menu~=nil
 end
 local step=elapsed*5
 frame:SetAlpha(delta>0 and min(target,current+step)or max(target,current-step))
 return true
end

local function spellText(spell)
 if spell.id==0 then return MELEE,'Melee' end
 if not spell.id then return UNKNOWN_ICON,spell.name or 'Unknown ability' end
 if spell.id<0 then return UNKNOWN_ICON,'Other spells' end
 local name,_,icon=GetSpellInfo(spell.id)
 return icon or UNKNOWN_ICON,name or spell.name or tostring(spell.id)
end
local function detailSpell(spell)
 local icon,name=spellText(spell)
 if spell.stoppedID or spell.stoppedName then
  local _,cast=spellText({id=spell.stoppedID,name=spell.stoppedName})
  name=name..' → '..cast
 end
 return icon,name
end
segmentSeconds=function(data,now)
 if not data then return 0 end
 if M.fighting then
  if data==M.pull then return M.FightTime(now)end
  if data==M.session or data==M.aggregate then return data.duration+M.FightTime(now)end
 end
 return data.duration
end
local function detailMetric(panel,kind)
 panel.metric=kind
 panel.offset=0
 panel.revision=nil
 paintDetails(GetTime())
end
local function detailRow(panel,index)
 local row=CreateFrame('Frame',nil,panel)
 row:SetSize(338,23);row:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-157-(index-1)*24)
 local stripe=row:CreateTexture(nil,'BACKGROUND')
 stripe:SetAllPoints(row);stripe:SetTexture(WHITE)
 stripe:SetVertexColor(.21,.28,.34,index%2==0 and .30 or .14)
 row.icon=row:CreateTexture(nil,'ARTWORK')
 row.icon:SetSize(19,19);row.icon:SetPoint('LEFT',row,'LEFT',4,0)
 row.icon:SetTexCoord(.08,.92,.08,.92)
 row.name=label(row,11);row.name:SetPoint('LEFT',row,'LEFT',29,0);row.name:SetWidth(180)
 row.amount=label(row,10);row.amount:SetJustifyH('RIGHT');row.amount:SetPoint('RIGHT',row,'RIGHT',-48,0)
 row.share=label(row,10);row.share:SetJustifyH('RIGHT');row.share:SetPoint('RIGHT',row,'RIGHT',-5,0)
 row.share:SetTextColor(.72,.80,.87,1)
 return row
end
local function createDetails()
 local panel=CreateFrame('Frame','StormUICombatMeterDetails',UIParent)
 panel:SetSize(362,425);panel:SetFrameStrata('DIALOG');panel:EnableMouse(true);panel:EnableMouseWheel(true)
 panel:SetClampedToScreen(true);C.SetPanelAppearance(panel,'window')
 panel:SetMovable(true)
 local header=CreateFrame('Frame',nil,panel)
 panel.header=header
 header:SetPoint('TOPLEFT',panel,'TOPLEFT',1,-1);header:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-1,-1);header:SetHeight(63)
 header:EnableMouse(true);header:RegisterForDrag('LeftButton')
 header:SetScript('OnDragStart',function()panel.moving=true;panel:StartMoving()end)
 header:SetScript('OnDragStop',function()
  panel:StopMovingOrSizing();panel.moved=true;panel.moving=nil
  if panel.SetUserPlaced then panel:SetUserPlaced(false)end
 end)
 local gradient=header:CreateTexture(nil,'BACKGROUND')
 gradient:SetAllPoints(header);gradient:SetTexture(WHITE);panel.gradient=gradient
 local close=CreateFrame('Button',nil,header,'UIPanelCloseButton')
 close:SetSize(24,24);close:SetPoint('TOPRIGHT',header,'TOPRIGHT',-2,-2)
 close:SetScript('OnClick',function()panel:Hide()end)
 panel.classIcon=header:CreateTexture(nil,'ARTWORK')
 panel.classIcon:SetSize(34,34);panel.classIcon:SetPoint('LEFT',header,'LEFT',12,0)
 panel.specIcon=header:CreateTexture(nil,'ARTWORK')
 panel.specIcon:SetSize(26,26);panel.specIcon:SetPoint('LEFT',panel.classIcon,'RIGHT',5,0)
 panel.specIcon:SetTexCoord(.08,.92,.08,.92)
 panel.title=label(header,15)
 panel.title:SetTextColor(1,.91,.68,1)
 panel.identityText=label(header,10)
 panel.identityText:SetTextColor(.83,.87,.90,1)
 panel.scope=button(panel,'Pull',136,function(self)
  panel.menu=E.ResourceChoiceMenu(self,scopeEntries(),panel.selection,function(value)
   if not panel:IsShown()then return end
   panel.selection,panel.offset,panel.revision=value,0,nil
   paintDetails(GetTime())
  end)
 end)
 panel.scope:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-70)
 for i,kind in ipairs(metrics)do
  local tab=button(panel,default[kind],64,function()detailMetric(panel,kind)end)
  tab:SetPoint('TOPLEFT',panel,'TOPRIGHT',-210+(i-1)*67,-70)
  panel[kind]=tab
 end
 panel.summary=label(panel,10);panel.summary:SetJustifyH('RIGHT')
 panel.summary:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-99)
 panel.context=label(panel,9);panel.context:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-100)
 panel.context:SetWidth(168);panel.context:SetTextColor(.72,.80,.87,1)
 panel.peak=label(panel,10);panel.peak:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-119)
 panel.peak:SetWidth(336);panel.peak:SetTextColor(.94,.83,.58,1)
 panel.columns=label(panel,9);panel.columns:SetPoint('TOPLEFT',panel,'TOPLEFT',16,-138)
 panel.columns:SetText('Spell');panel.columns:SetTextColor(.72,.80,.87,1)
 panel.totals=label(panel,9);panel.totals:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-17,-138)
 panel.totals:SetText('Amount    Share');panel.totals:SetTextColor(.72,.80,.87,1)
 panel.footer=label(panel,9);panel.footer:SetPoint('BOTTOMLEFT',panel,'BOTTOMLEFT',12,13)
 panel.footer:SetTextColor(.72,.80,.87,1)
 panel.page=label(panel,9);panel.page:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-13,13)
 panel.page:SetTextColor(.72,.80,.87,1)
 panel.rows,panel.spells={},{}
 for i=1,10 do panel.rows[i]=detailRow(panel,i)end
 panel:SetScript('OnMouseWheel',function(self,delta)
  local value=max(0,min(max(0,#self.spells-#self.rows),(self.offset or 0)-delta))
  if value==self.offset then return end
  self.offset=value;self.paintedOffset=nil
  paintDetails(GetTime())
 end)
 panel:SetScript('OnHide',function(self)
  if self.menu and self.menu.anchor==self.scope then E.HideChoiceMenu()end
  if self.moving then self:StopMovingOrSizing();self.moving=nil end
  self.data,self.guid,self.revision,self.live,self.menu,self.identity,self.selection=nil,nil,nil,nil,nil,nil,nil
  self.identitySource=nil
  wipe(self.spells)
 end)
 panel:Hide()
 C.RegisterEscapeWindow(panel)
 return panel
end

local function paintIdentity(panel,actor,now,live)
 local identity=actor or panel.identity
 local specName,specIcon=identity.specName,identity.specIcon
 if live then specName,specIcon=M.Specialization(identity,now)end
 local class=identity.class
 local className=identity.className or (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class])or class or ''
 local first=panel.identitySource~=identity
 if not first and panel.specName==specName and panel.specTexture==specIcon then return end
 panel.identitySource,panel.specName,panel.specTexture=identity,specName,specIcon
 local coords,path=L.Icon(2,class)
 if coords then panel.classIcon:SetTexture(path);panel.classIcon:SetTexCoord(unpack(coords));panel.classIcon:Show()
 else panel.classIcon:Hide()end
 if specIcon then panel.specIcon:SetTexture(specIcon);panel.specIcon:Show()else panel.specIcon:Hide()end
 local inset=specIcon and 83 or coords and 53 or 12
 panel.title:ClearAllPoints();panel.title:SetPoint('TOPLEFT',panel.header,'TOPLEFT',inset,-12)
 panel.title:SetWidth(331-inset)
 panel.title:SetText(identity.name)
 panel.identityText:ClearAllPoints();panel.identityText:SetPoint('TOPLEFT',panel.header,'TOPLEFT',inset,-35)
 panel.identityText:SetText(className..(specName and '  •  '..specName or ''))
 local r,g,b=L.Color({classColors=true},class)
 panel.gradient:SetGradientAlpha('HORIZONTAL',r,g,b,.53,r*.39,g*.39,b*.39,.12)
end

paintDetails=function(now)
 local panel=M.details
 if not panel or not panel:IsShown()or not panel.identity then return end
 local data=segmentFor(panel.selection)
 if not data and type(panel.selection)=='table'then
  panel.selection,panel.offset='pull',0
  data=M.pull
 end
 local changedData=panel.data~=data
 local actor=data and data.actors[panel.guid]
 panel.data=data
 local kind=panel.metric
 local live=type(panel.selection)~='table'
 paintIdentity(panel,actor,now,live and actor~=nil)
 local redraw=changedData or panel.revision==nil or (live or panel.live)and panel.revision~=M.revision
 panel.live=live
 if redraw then
  if actor then M.RankSpells(actor,kind,panel.spells,true)else wipe(panel.spells)end
  panel.revision=M.revision
 end
 local amount=value(actor,kind)
 local seconds=segmentSeconds(data,now)
 local unit=rateUnit[kind]
 local summary=L.FullNumber(amount)
 if unit then summary=summary..'  /  '..L.FullNumber(amount/max(1,seconds))..' '..unit
 else summary=summary..(amount==1 and ' interrupt'or ' interrupts')end
 panel.summary:SetText(summary)
 if not redraw and panel.offset==panel.paintedOffset then return end
 for _,key in ipairs(metrics)do
  panel[key].text:SetTextColor(kind==key and 1 or .70,kind==key and .82 or .74,.55)
 end
 local selected=panel.selection
 local caption=selected=='pull'and 'Pull'or selected=='session'and 'Session'or selected=='total'and 'Total'or segmentName(data)
 if E.FitUnitName then caption=E.FitUnitName(panel.scope.text,caption,panel.scope:GetWidth()-22)end
 panel.scope.text:SetText(caption..' ▾')
 local context=data and segmentName(data)or ''
 panel.context:SetText(E.FitUnitName and E.FitUnitName(panel.context,context,168)or context)
 panel.columns:SetText(kind=='interrupts'and 'Interrupt → stopped cast'or 'Spell')
 panel.totals:SetText(kind=='interrupts'and 'Count    Share'or 'Amount    Share')
 local peak=actor and (kind=='damage'and actor.peakDamage or kind=='healing'and actor.peakHealing)
 if peak then
  local art,name=spellText(peak)
  local label=kind=='damage'and 'Biggest hit'or 'Biggest heal'
  local value=L.FullNumber(peak.total)..(peak.critical and ' (crit)'or '')
  panel.peak:SetText(label..'  '..value..'  |T'..art..':14:14|t '..name)
 else panel.peak:SetText('')end
 local count=#panel.spells
 panel.offset=max(0,min(panel.offset,count-#panel.rows))
 panel.paintedOffset=panel.offset
 for i,row in ipairs(panel.rows)do
  local spell=panel.spells[i+panel.offset]
  if spell then
   local icon,name=detailSpell(spell)
   row.icon:SetTexture(icon)
   row.name:SetText(E.FitUnitName and E.FitUnitName(row.name,name,180)or name)
   row.amount:SetText(L.FullNumber(spell.total))
   row.share:SetText(('%d%%'):format(math.floor(amount>0 and spell.total/amount*100+.5 or 0)))
   row:Show()
  else row:Hide()end
 end
 local extra=actor and (kind=='damage'and actor.overkill or actor.overheal)or 0
 local pet=value(actor,kind=='damage'and 'petDamage'or kind=='healing'and 'petHealing'or 'petInterrupts')
 local footer=extra>0 and (kind=='damage'and 'Overkill  'or 'Overhealing  ')..L.FullNumber(extra)or ''
 if pet>0 then footer=footer..(footer~=''and '  •  'or '')..'Pets  '..L.FullNumber(pet)end
 if count==0 and footer==''then footer='No '..default[kind]:lower()..' recorded'end
 panel.footer:SetText(footer)
 panel.page:SetText(count>#panel.rows and ('%d–%d of %d'):format(panel.offset+1,panel.offset+#panel.rows,count)or '')
end

closeDetails=function()
 if M.details then M.details:Hide()end
end
openDetails=function(actor)
 local data=currentSegment()
 if not data then return end
 clearTooltip(M.view)
 L.CloseAppearance(M.view)
 if M.recap then M.recap:Hide()end
 if M.review then M.review:Hide()end
 if M.tools then M.tools:Hide()end
 local panel=M.details or createDetails();M.details=panel
 panel.data,panel.guid,panel.metric,panel.offset,panel.revision=data,actor.guid,metric,0,nil
 panel.identity,panel.selection=actor,historySelection or scope
 panel:SetScale(E.GetConfigScale and E.GetConfigScale()or 1)
 if not panel.moved then L.PlaceBeside(panel,M.view,nil,8)end
 panel:Show()
 paintDetails(GetTime())
end

paintTooltip=function(row,acquire)
 local frame=M.view
 local actor=row.actor
 if not actor or not acquire and not GameTooltip:IsOwned(row)then return end
 if acquire then GameTooltip:SetOwner(row,'ANCHOR_NONE')end
 GameTooltip:ClearLines()
 GameTooltip:AddDoubleLine(actor.name,L.FullNumber(actor[metric])..' '..default[metric]:lower(),1,.82,.44,.96,.95,.93)
 local duration=math.floor(frame.seconds or 0)
 local clock=('%d:%02d'):format(math.floor(duration/60),duration%60)
 local unit=rateUnit[metric]
 if unit then
  local rate=L.FullNumber(actor[metric]/max(1,frame.seconds or 0))
  GameTooltip:AddDoubleLine(clock,rate..' '..unit,.73,.78,.83,.80,.90,1)
 else GameTooltip:AddLine(clock,.73,.78,.83) end
 for i,spell in ipairs(M.RankSpells(actor,metric,spellRows))do
  if i==1 then GameTooltip:AddLine(' ')end
  local icon,name=detailSpell(spell)
  local share=actor[metric]>0 and math.floor(spell.total/actor[metric]*100+.5)or 0
  GameTooltip:AddDoubleLine('|T'..icon..':13:13:0:0:64:64:5:59:5:59|t  '..name,
   L.FullNumber(spell.total)..('  %d%%'):format(share),.94,.94,.94,.94,.94,.94)
 end
 local pet=value(actor,metric=='damage'and 'petDamage'or metric=='healing'and 'petHealing'or 'petInterrupts')
 if pet>0 then GameTooltip:AddDoubleLine('Pet contribution',L.FullNumber(pet),.72,.78,.83,1,.82,.50)end
 if metric=='damage'and actor.overkill>0 then
  GameTooltip:AddDoubleLine('Raw damage',L.FullNumber(actor.damage+actor.overkill),.72,.78,.83,.87,.88,.89)
  GameTooltip:AddDoubleLine('Overkill',L.FullNumber(actor.overkill),.72,.78,.83,.87,.88,.89)
 elseif metric=='healing'and actor.overheal>0 then
  GameTooltip:AddDoubleLine('Overhealing',L.FullNumber(actor.overheal),.72,.78,.83,.87,.88,.89)
 end
 GameTooltip:Show()
 L.PlaceBeside(GameTooltip,frame,row,8)
end

local noDeaths={}
local function deathCaption(death)
 return death.name..(death.when and '  •  '..date('%H:%M:%S',death.when)or '')
end

local function createRecap()
 local panel=CreateFrame('Frame','StormUICombatMeterRecap',UIParent)
 panel:SetSize(430,416);panel:SetClampedToScreen(true);panel:SetFrameStrata('DIALOG')
 panel:EnableMouse(true);panel:EnableMouseWheel(true)
 C.SetPanelAppearance(panel,'window')
 local title=label(panel,14);title:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-10);title:SetText('Death recap')
 local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-2,-2)
 close:SetScript('OnClick',function()panel:Hide()end)
 panel.back=button(panel,'Back to review',106,function()
  openReview(panel.pinnedPull,panel.reviewTab,panel.reviewFilter)
 end)
 panel.back:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-38,-5)
 panel.picker=button(panel,'Deaths',220,function(self)
  local entries={}
  for _,death in ipairs(panel.deaths)do entries[#entries+1]={value=death,label=deathCaption(death)}end
  panel.menu=E.ResourceChoiceMenu(self,entries,panel.selected,function(death)
   if not panel:IsShown()then return end
   panel.selected,panel.offset,panel.revision,panel.paintedOffset=death,0,nil,nil
   paintRecap(panel.pinnedPull or currentSegment())
  end)
 end)
 panel.picker:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-35)
 panel.context=label(panel,10);panel.context:SetWidth(178)
 panel.context:SetJustifyH('RIGHT');panel.context:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-39)
 panel.summary=label(panel,10);panel.summary:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-66)
 panel.summary:SetTextColor(.83,.88,.93)
 panel.page=label(panel,9);panel.page:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-12,10)
 panel.page:SetTextColor(.72,.80,.87)
 panel.rows={}
 for i=1,10 do
  local row=CreateFrame('Frame',nil,panel)
  row:SetSize(406,31);row:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-85-(i-1)*31)
  local stripe=row:CreateTexture(nil,'BACKGROUND')
  stripe:SetAllPoints(row);stripe:SetTexture(WHITE);stripe:SetVertexColor(.21,.28,.34,i%2==0 and .30 or .14)
  row.icon=row:CreateTexture(nil,'ARTWORK')
  row.icon:SetSize(19,19);row.icon:SetPoint('LEFT',row,'LEFT',5,0)
  row.name=label(row,10);row.name:SetPoint('TOPLEFT',row,'TOPLEFT',29,-3);row.name:SetWidth(314)
  row.note=label(row,9);row.note:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',29,4);row.note:SetWidth(370)
  row.note:SetTextColor(.72,.80,.87)
  row.amount=label(row,10);row.amount:SetPoint('TOPRIGHT',row,'TOPRIGHT',-5,-3)
  panel.rows[i]=row
 end
 panel:SetScript('OnMouseWheel',function(self,delta)
  local count=self.selected and #(self.selected.events or noDeaths)or 0
  local offset=max(0,min(count-#self.rows,self.offset-delta))
  if offset==self.offset then return end
  self.offset,self.revision=offset,nil
  paintRecap(self.pinnedPull or currentSegment())
 end)
 panel:SetScript('OnHide',function(self)
  if self.menu and self.menu.anchor==self.picker then E.HideChoiceMenu()end
  self.menu,self.data,self.deaths,self.selected,self.revision,self.pinnedPull=nil,nil,nil,nil,nil,nil
  self.reviewTab,self.reviewFilter,self.requestedDeath=nil,nil,nil
  self.paintedOffset=nil
 end)
 panel:Hide()
 C.RegisterEscapeWindow(panel)
 return panel
end

local function fit(label,text,width)
 label:SetText(E.FitUnitName and E.FitUnitName(label,text,width)or text)
end
local function placePanel(panel)
 local scale=E.GetConfigScale and E.GetConfigScale()or 1
 local width,height=UIParent:GetWidth(),UIParent:GetHeight()
 if width>16 and height>16 then scale=min(scale,(width-16)/panel:GetWidth(),(height-16)/panel:GetHeight())end
 panel:SetScale(scale)
 L.PlaceBeside(panel,M.view,nil,8)
end
local function paintRecapRow(row,event)
 local icon,name=spellText(event)
 row.icon:SetTexture(icon)
 local stamp=event.ago>=.05 and ('−%.1fs'):format(event.ago)or '0.0s'
 fit(row.name,stamp..'  '..name,314)
 local note=event.source or (event.id and 'Unknown source'or 'Environment')
 if event.periodic then note=note..'  •  Periodic' end
 if event.critical then note=note..'  •  Critical' end
 if event.extra>0 then note=note..'  •  '..L.FullNumber(event.extra)..(event.kind=='heal'and ' overheal'or ' overkill')end
 if event.absorbed>0 then note=note..'  •  '..L.FullNumber(event.absorbed)..' absorbed' end
 fit(row.note,note,370)
 local amount=L.FullNumber(event.amount)
 if event.kind=='heal'then
  row.amount:SetText('+'..amount);row.amount:SetTextColor(.52,.91,.62)
 elseif event.kind=='absorb'then
  row.amount:SetText(event.amount>0 and amount..' absorb'or 'Absorbed');row.amount:SetTextColor(.65,.83,1)
 else
  row.amount:SetText(event.kind=='instant'and 'Instant kill'or '−'..amount);row.amount:SetTextColor(1,.62,.51)
 end
 row:Show()
end

paintRecap=function(data)
 local panel=M.recap
 if not panel or not panel:IsShown()then return end
 data=panel.pinnedPull or data
 if panel.revision==M.revision and panel.data==data then return end
 local changedData=panel.data~=data
 local deaths=data and data.deaths or noDeaths
 local selected
 if not changedData then
  for _,death in ipairs(deaths)do if panel.selected==death then selected=death;break end end
 end
 selected=selected or panel.requestedDeath or deaths[1]
 panel.requestedDeath=nil
 local changedDeath=selected~=panel.selected
 if changedDeath then panel.offset=0 end
 panel.selected,panel.deaths,panel.data,panel.revision=selected,deaths,data,M.revision
 if not changedData and not changedDeath and panel.paintedOffset==panel.offset then return end
 panel.paintedOffset=panel.offset
 fit(panel.context,data and segmentName(data)or '',178)
 fit(panel.picker.text,selected and deathCaption(selected)..'  ▾'or 'No deaths recorded',206)
 if selected then panel.picker:Enable()else panel.picker:Disable()end
 local events=selected and selected.events or noDeaths
 local elapsed=selected and selected.elapsed and math.floor(selected.elapsed)
 panel.summary:SetText(not selected and ''or #events==0 and 'No recent damage or healing was logged.'
  or elapsed and ('%d:%02d into pull  •  Recent damage and healing'):format(math.floor(elapsed/60),elapsed%60)
  or 'Recent damage and healing')
 for i,row in ipairs(panel.rows)do
  local event=events[i+panel.offset]
  if event then paintRecapRow(row,event)else row:Hide()end
 end
 panel.page:SetText(#events>#panel.rows and ('%d–%d of %d  •  Scroll'):format(panel.offset+1,panel.offset+#panel.rows,#events)or '')
end

openRecap=function(death,pull,reviewTab,reviewFilter)
 closeDetails()
 clearTooltip(M.view)
 L.CloseAppearance(M.view)
 if M.review then M.review:Hide()end
 if M.tools then M.tools:Hide()end
 local panel=M.recap or createRecap();M.recap=panel
 panel.offset,panel.revision,panel.requestedDeath,panel.selected,panel.pinnedPull=0,nil,death,nil,pull
 panel.reviewTab,panel.reviewFilter=reviewTab,reviewFilter
 if reviewTab then panel.back:Show()else panel.back:Hide()end
 placePanel(panel)
 panel:Show()
 paintRecap(pull or currentSegment())
end

local function clockText(seconds)
 local whole=max(0,math.floor(seconds))
 return ('%d:%02d'):format(math.floor(whole/60),whole%60)
end

local function tabState(control,selected)
 control.text:SetTextColor(selected and 1 or .76,selected and .83 or .81,selected and .52 or .87)
 control:SetBackdropBorderColor(.84,.64,.36,selected and 1 or .28)
end

local function pageRows(panel)
 local count=#panel.items
 panel.offset=max(0,min(panel.offset,count-#panel.rows))
 panel.page:SetText(count>#panel.rows and ('%d–%d of %d  •  Scroll'):format(
  panel.offset+1,panel.offset+#panel.rows,count)or '')
end

local function listPanel(name,title,rowTop,height,repaint)
 local panel=CreateFrame('Frame',name,UIParent)
 panel:SetSize(446,height);panel:SetClampedToScreen(true);panel:SetFrameStrata('DIALOG')
 panel:EnableMouse(true);panel:EnableMouseWheel(true)
 C.SetPanelAppearance(panel,'window')
 local heading=label(panel,14);heading:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-10);heading:SetText(title)
 local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-2,-2)
 close:SetScript('OnClick',function()panel:Hide()end)
 panel.summary=label(panel,10);panel.summary:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-65)
 panel.summary:SetTextColor(.87,.90,.95)
 panel.hint=label(panel,9);panel.hint:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-84)
 panel.hint:SetTextColor(.71,.78,.85)
 panel.page=label(panel,9);panel.page:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-12,10)
 panel.page:SetTextColor(.71,.78,.85)
 panel.items,panel.rows,panel.offset={}, {},0
 for i=1,8 do
  local row=CreateFrame('Frame',nil,panel)
  row:SetSize(422,30);row:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-rowTop-(i-1)*31)
  local stripe=row:CreateTexture(nil,'BACKGROUND')
  stripe:SetAllPoints(row);stripe:SetTexture(WHITE);stripe:SetVertexColor(.21,.28,.34,i%2==0 and .30 or .14)
  row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetSize(18,18)
  row.icon:SetPoint('LEFT',row,'LEFT',6,0);row.icon:SetTexCoord(.075,.925,.075,.925)
  row.name=label(row,10);row.name:SetPoint('TOPLEFT',row,'TOPLEFT',31,-3)
  row.note=label(row,9);row.note:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',31,4);row.note:SetTextColor(.72,.80,.87)
  row.status=label(row,10);row.status:SetPoint('TOPRIGHT',row,'TOPRIGHT',-7,-3)
  panel.rows[i]=row
 end
 panel:SetScript('OnMouseWheel',function(self,delta)
  local nextOffset=max(0,min(#self.items-#self.rows,self.offset-delta))
  if nextOffset==self.offset then return end
  self.offset=nextOffset
  repaint()
 end)
 panel:SetScript('OnHide',function(self)
  if self.menu and self.menu.anchor==self.menuAnchor then E.HideChoiceMenu()end
  for _,control in ipairs(self.markers or noDeaths)do
   if GameTooltip:IsOwned(control)then GameTooltip:Hide();break end
  end
  self.menu,self.menuAnchor,self.timed=nil,nil,nil
  self.revision,self.raidRevision,self.defensiveRevision,self.interruptRevision,self.second=nil,nil,nil,nil,nil
  wipe(self.items)
 end)
 panel:Hide()
 C.RegisterEscapeWindow(panel)
 return panel
end

local function panelMenu(panel,anchor,entries,value,choose)
 panel.menu=E.ResourceChoiceMenu(anchor,entries,value,choose)
 panel.menuAnchor=anchor
end

local function showPanel(panel)
 closeDetails()
 clearTooltip(M.view)
 L.CloseAppearance(M.view)
 if M.recap then M.recap:Hide()end
 if panel~=M.review and M.review then M.review:Hide()end
 if panel~=M.tools and M.tools then M.tools:Hide()end
 panel.offset=0
 placePanel(panel)
 panel:Show()
end

local filters={{value='all',label='All events'},{value='defensive',label='Defensives'},
 {value='interrupt',label='Interrupts'},{value='dispel',label='Dispels & steals'},{value='death',label='Deaths'}}
local defensiveFilters={{value='all',label='All observed'},{value='support',label='Group & external'},
 {value='personal',label='Personal'}}
local function filterLabel(choices,value)
 for _,choice in ipairs(choices)do if choice.value==value then return choice.label..'  ▾'end end
end

local function choosePanelTab(panel,tab,repaint)
 panel.tab,panel.offset,panel.revision,panel.second=tab,0,nil,nil
 repaint()
end

local function reviewData(panel)
 local selection=panel.selection
 if type(selection)=='table'then
  if selection==M.pull then return selection end
  local saved=selection.encounter and selection or M.GetPullSnapshot(selection)
  if saved and retained(saved)then panel.selection=saved;return saved end
  panel.selection=nil
 elseif selection=='pull'and M.pull then return M.pull end
 if historySelection and historySelection.encounter and retained(historySelection)then return historySelection end
 return M.pull or M.encounters[1]
end

local function openReviewReport(panel,anchor)
 local raid,party=L.GroupSize()
 local data=panel.data
 local incoming=data and data.analysis and data.analysis.incoming
 if not incoming or not data.deathCount or not data.interrupts then return end
 panelMenu(panel,anchor,{{value='PARTY',label='Party',disabled=party==0},
  {value='RAID',label='Raid',disabled=raid==0}},raid>0 and 'RAID'or 'PARTY',function(channel)
  local currentRaid,currentParty=L.GroupSize()
  if not panel:IsShown()or not data or data~=reviewData(panel)or not SendChatMessage
   or channel=='RAID'and currentRaid==0 or channel=='PARTY'and currentParty==0 then return end
  local title=E.FitUnitName and E.FitUnitName(panel.context,segmentName(data),210)or segmentName(data):sub(1,70)
  local deaths,interrupts=data.deathCount,data.interrupts
  SendChatMessage(('Storm UI • %s (%s) • %s damage taken, %d %s, %d %s'):format(
   title,clockText(segmentSeconds(data,GetTime())),L.FullNumber(incoming.total),deaths,deaths==1 and 'death'or 'deaths',
   interrupts,interrupts==1 and 'interrupt'or 'interrupts'),channel)
 end)
end

local function createReview()
 local function repaint()paintReview(GetTime())end
 local panel=listPanel('StormUICombatMeterReview','Encounter review',132,402,repaint)
 panel.summary:ClearAllPoints();panel.summary:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-89)
 panel.summary:SetWidth(422)
 panel.hint:ClearAllPoints();panel.hint:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-109)
 panel.hint:SetWidth(422)
 panel.picker=button(panel,'Choose pull',422,function(self)
  local entries={{value='meter',label='Follow meter selection',icon=L.icons.pull}}
  if M.pull then entries[#entries+1]={value='pull',label='Current pull  •  '..segmentName(M.pull),icon=L.icons.pull}end
  for _,pull in ipairs(M.encounters)do
   entries[#entries+1]={value=pull,label=encounterCaption(pull),icon=L.icons.encounter}
  end
  panelMenu(panel,self,entries,panel.selection or 'meter',function(choice)
   if not panel:IsShown()then return end
   panel.selection=choice~='meter'and choice or nil
   choosePanelTab(panel,'summary',repaint)
  end)
 end)
 panel.context=panel.picker.text
 panel.picker:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-35)
 panel.overview=button(panel,'Summary',76,function()choosePanelTab(panel,'summary',repaint)end)
 panel.overview:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-61)
 panel.incoming=button(panel,'By ability',82,function()choosePanelTab(panel,'incoming',repaint)end)
 panel.incoming:SetPoint('LEFT',panel.overview,'RIGHT',4,0)
 panel.players=button(panel,'By player',81,function()choosePanelTab(panel,'players',repaint)end)
 panel.players:SetPoint('LEFT',panel.incoming,'RIGHT',4,0)
 panel.timeline=button(panel,'Timeline',70,function()choosePanelTab(panel,'timeline',repaint)end)
 panel.timeline:SetPoint('LEFT',panel.players,'RIGHT',4,0)
 panel.healing=button(panel,'Healing',74,function()choosePanelTab(panel,'healing',repaint)end)
 panel.healing:SetPoint('LEFT',panel.timeline,'RIGHT',4,0)
 panel.filterButton=button(panel,'All events',125,function(self)
  panelMenu(panel,self,filters,panel.filter,function(choice)
   panel.filter=choice
   choosePanelTab(panel,'timeline',repaint)
  end)
 end)
 panel.filterButton:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-101)
 panel.report=button(panel,'Report pull',76,function(self)openReviewReport(panel,self)end)
 panel.report:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-38,-6)
 panel:HookScript('OnHide',function(self)
  self.data,self.selection,self.reviewSummary=nil,nil,nil
  for _,row in ipairs(self.rows)do
   if GameTooltip:IsOwned(row)then GameTooltip:Hide()end
   row.death,row.action,row.filter,row.fullTitle,row.fullNote=nil,nil,nil,nil,nil
  end
 end)
 local function hideTip(row)if GameTooltip:IsOwned(row)then GameTooltip:Hide()end end
 for _,row in ipairs(panel.rows)do
  row.name:SetWidth(285);row.note:SetWidth(382)
  row:SetScript('OnEnter',function(self)
   if not self.fullTitle then return end
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
   GameTooltip:SetText(self.fullTitle,1,.82,.45,1,true)
   if self.fullNote~=''then GameTooltip:AddLine(self.fullNote,.82,.87,.92,true)end
   GameTooltip:Show()
  end)
  row:SetScript('OnLeave',hideTip)
  row:SetScript('OnHide',function(self)
   hideTip(self)
   self.death,self.action,self.filter,self.fullTitle,self.fullNote=nil,nil,nil,nil,nil
  end)
  row:SetScript('OnMouseUp',function(self,key)
   if key~='LeftButton'or not self:IsShown()or not panel:IsShown()or panel.data~=reviewData(panel)then return end
   if self.death or self.action=='recap'then openRecap(self.death,panel.data,panel.tab,panel.filter)
   elseif self.action then
    if self.filter then panel.filter=self.filter end
    choosePanelTab(panel,self.action,repaint)
   end
  end)
 end
 return panel
end

local function incomingOrder(a,b)
 if a.total~=b.total then return a.total>b.total end
 if a.absorbed~=b.absorbed then return a.absorbed>b.absorbed end
 if a.hits~=b.hits then return a.hits>b.hits end
 return tostring(a.id or a.guid or a.name)<tostring(b.id or b.guid or b.name)
end
local function timelineOrder(a,b)return a.sequence>b.sequence end
local function paintIncoming(row,entry,byPlayer)
 local icon,name,coords
 if byPlayer then
  coords,icon=L.Icon(2,entry.class)
  icon,name=icon or UNKNOWN_ICON,entry.name
 else icon,name=spellText(entry)end
 row.icon:SetTexture(icon)
 if coords then row.icon:SetTexCoord(unpack(coords))else row.icon:SetTexCoord(.075,.925,.075,.925)end
 fit(row.name,name,265)
 local note=('%d hits'):format(entry.hits)
 if entry.absorbed>0 then note=note..'  •  '..L.FullNumber(entry.absorbed)..' absorbed' end
 if entry.unknownAbsorbs>0 then note=note..('  •  %d unquantified absorbs'):format(entry.unknownAbsorbs)end
 if entry.peak and entry.peak>0 then
  note=note..'  •  Peak '..L.FullNumber(entry.peak)
  if byPlayer then
   local _,spell=spellText({id=entry.spellID,name=entry.spellName})
   note=note..' from '..spell
   if entry.source then note=note..' ('..entry.source..')'end
  else note=note..' on '..entry.victim end
 end
 fit(row.note,note,383)
 row.status:SetText(L.FullNumber(entry.total));row.status:SetTextColor(1,.72,.60)
end

local function paintTimeline(row,entry,data)
 local icon,name=detailSpell(entry)
 local note=entry.source or ''
 if entry.kind=='death'then
  icon,name=L.icons.recap,'Death'
  if entry.deathNumber then
   for _,death in ipairs(data.deaths or noDeaths)do if death.number==entry.deathNumber then row.death=death;break end end
  end
  note=note..(row.death and '  •  Click for recap'or '  •  Recap outside retained history')
 elseif entry.kind=='interrupt'then
  if entry.pet then note=note..' ('..entry.pet..')' end
  if entry.target then note=note..'  •  '..entry.target end
 elseif entry.kind=='dispel'then
  local removedIcon,removed=spellText({id=entry.removedID,name=entry.removedName})
  icon,name=removedIcon,(entry.stolen and 'Stole 'or 'Dispelled ')..removed
  if entry.pet then note=note..' ('..entry.pet..')'end
  note=note..' → '..(entry.target or UNKNOWN or 'Unknown')
 elseif entry.target and entry.target~=entry.source then note=note..' → '..entry.target end
 row.icon:SetTexture(icon)
 row.icon:SetTexCoord(.075,.925,.075,.925)
 fit(row.name,name,320)
 fit(row.note,note,380)
 row.status:SetText(clockText(entry.elapsed));row.status:SetTextColor(.76,.84,.95)
end

local function breakdownText(healing)
 if healing.unknown==healing.events then return 'Healing breakdown unknown' end
 local total=healing.effective+healing.overheal
 local percent=total>0 and (' (%.0f%%%s)'):format(100*healing.overheal/total,
  healing.unknown>0 and ' of known healing'or '')or ''
 return ('%s effective  •  %s overheal%s'):format(L.FullNumber(healing.effective),L.FullNumber(healing.overheal),percent)
end

local function missingHealing(count)
 return ('%d %s without a breakdown'):format(count,count==1 and 'heal'or 'heals')
end

local function paintHealing(row,actor)
 local coords,icon=L.Icon(2,actor.class)
 row.icon:SetTexture(icon or UNKNOWN_ICON)
 if coords then row.icon:SetTexCoord(unpack(coords))else row.icon:SetTexCoord(.075,.925,.075,.925)end
 fit(row.name,actor.name,320)
 local review=actor.healingReview
 local note=review.unknown>0 and '  •  '..missingHealing(review.unknown)or ''
 fit(row.note,breakdownText(review)..note,382)
 row.status:SetText('')
end

local function summaryRow(row,icon,title,note,status,action,filter,death)
 row.action,row.filter,row.death=action,filter,death
 row.fullTitle,row.fullNote=title,note
 row.icon:SetTexture(icon);row.icon:SetTexCoord(.075,.925,.075,.925)
 fit(row.name,title,268)
 fit(row.note,note,382)
 row.status:SetText((status or '')..((action or death)and '  ›'or ''))
 row.status:SetTextColor(.93,.83,.61)
 row:EnableMouse(true)
 row:Show()
end

local function observedCount(count)
 return count and count..' observed'or 'Unavailable'
end

local function momentSource(entry)
 local source=entry.source or 'Unknown source'
 if entry.pet then source=source..' ('..entry.pet..')'end
 if entry.target and entry.target~=entry.source then source=source..' → '..entry.target end
 return source
end

local function momentRow(row,kind,icon,title,count,entry)
 local note='No matching events observed.'
 if not count then note='This pull lacks recorded '..title:lower()..'.'
 elseif entry then
  local spell
  if kind=='dispel'then
   icon,spell=spellText({id=entry.removedID,name=entry.removedName})
   spell=(entry.stolen and 'Stole 'or 'Dispelled ')..spell
  else icon,spell=detailSpell(entry)end
  note='Latest at '..clockText(entry.elapsed)..'  •  '..spell..'  •  '..momentSource(entry)
 elseif count>0 then note='Individual events unavailable.'end
 summaryRow(row,icon,title,note,observedCount(count),entry and 'timeline',kind)
end

local function paintReviewSummary(panel,summary)
 local rows=panel.rows
 if not summary then
  for _,row in ipairs(rows)do row:Hide()end
  return
 end
 local incoming,healing=summary.incoming,summary.healing
 local note='Damage taken breakdown unavailable.'
 local icon=L.icons.damage
 if incoming then
  local peak=incoming.peak
  if peak then
   local spell
   icon,spell=spellText(peak)
   note=('%s peak effective hit at %s  •  %s  •  %s'):format(
    L.FullNumber(peak.total),clockText(peak.elapsed),spell,momentSource(peak))
  else note=incoming.total>0 and 'Open the ability breakdown.'or 'No damage taken observed.'end
  if incoming.absorbed>0 then note=note..'  •  '..L.FullNumber(incoming.absorbed)..' absorbed'end
 end
 summaryRow(rows[1],icon,'Damage taken',note,incoming and L.FullNumber(incoming.total)or 'Unavailable',incoming and 'incoming')

 note='Healing effectiveness unavailable.'
 local status='Unavailable'
 if healing then
  if healing.events==0 then note,status='No group healing observed.','0 heals'
  elseif healing.unknown==healing.events then note=missingHealing(healing.unknown);status='Unknown'
  else
   local known=healing.effective+healing.overheal
   note=breakdownText(healing)
   if healing.unknown>0 then note=note..'  •  '..missingHealing(healing.unknown)end
   status=known>0 and ('%.0f%%%s'):format(100*healing.effective/known,
    healing.unknown>0 and ' of known'or ' effective')or 'Unknown'
  end
 end
 summaryRow(rows[2],L.icons.healing,'Healing',note,status,healing and 'healing')
 momentRow(rows[3],'interrupt',L.icons.interrupts,'Successful interrupts',summary.interruptCount,summary.interrupt)
 local title='Dispels & steals'
 if summary.stealCount and summary.stealCount>0 then
  title=title..('  (%d stolen)'):format(summary.stealCount)
 end
 momentRow(rows[4],'dispel',L.icons.healing,title,summary.dispelCount,summary.dispel)
 momentRow(rows[5],'defensive',L.icons.settings,'Tracked defensives',summary.defensiveCount,summary.defensive)

 local deaths=summary.deaths or noDeaths
 local count=summary.deathCount
 for i=1,2 do
  local death=deaths[i]
  local row=rows[i+5]
  if death then
   local at=death.elapsed and clockText(death.elapsed)or ''
   local events=death.events or noDeaths
   summaryRow(row,L.icons.recap,death.name,#events>0 and 'Open death recap'or 'Recap has no recent events',at,nil,nil,death)
  elseif i==1 then
   note=count==0 and 'No deaths observed.'or count and 'No individual recaps were retained.'or 'Death observations unavailable.'
   summaryRow(row,L.icons.recap,'Death recaps',note)
  else row:Hide()end
 end
 if #deaths>2 or count and count>#deaths and #deaths>0 then
  summaryRow(rows[8],L.icons.recap,'Browse death recaps',('%d retained from this pull'):format(#deaths),nil,'recap')
 else rows[8]:Hide()end
end

local function paintReviewClock(panel,summary,now)
 if not summary then
  panel.summary:SetText('No pull available yet.')
  return
 end
 local duration=summary.active and M.FightTime(now)or summary.duration
 local elapsed=duration and ((summary.active and 'Elapsed 'or 'Duration ')..clockText(duration))or 'Duration unavailable'
 local outcome=summary.active and 'In progress'or summary.result or 'Outcome unknown'
 local count=summary.deathCount
 local deaths=count and (count..(count==1 and ' observed death'or ' observed deaths'))or 'Death count unavailable'
 local caption=outcome..'  •  '..elapsed..'  •  '..deaths
 if panel.reviewClock~=caption then panel.reviewClock=caption;fit(panel.summary,caption,422)end
end

paintReview=function(now)
 local panel=M.review
 if not panel or not panel:IsShown()then return end
 local data=reviewData(panel)
 if data~=panel.data then panel.offset=0 end
 local analysis=data and data.analysis
 local incoming=analysis and analysis.incoming
 local healing=analysis and analysis.healing
 local timeline=analysis and analysis.timeline or noDeaths
 local timelineTab=panel.tab=='timeline'
 local healingTab=panel.tab=='healing'
 local summaryTab=panel.tab=='summary'
 local live=not not (data and data==M.pull and M.fighting)
 local dirty=data~=panel.data or panel.revision==nil or live and panel.revision~=M.revision or panel.live~=live
 if dirty then
  panel.data,panel.revision=data,M.revision
  panel.live=live
  panel.reviewSummary=summaryTab and M.GetPullReview(data,now)or nil
  panel.reviewClock=nil
  wipe(panel.items)
  if summaryTab then paintReviewSummary(panel,panel.reviewSummary)
  elseif healingTab and healing then
   for _,actor in pairs(data.actors)do
    if actor.healingReview then panel.items[#panel.items+1]=actor end
   end
   table.sort(panel.items,function(a,b)return a.name<b.name or a.name==b.name and a.guid<b.guid end)
  elseif not timelineTab and not healingTab and incoming then
   local entries=panel.tab=='players'and (incoming.players or noDeaths)or incoming.spells
   for _,entry in pairs(entries)do panel.items[#panel.items+1]=entry end
   table.sort(panel.items,incomingOrder)
  elseif timelineTab and analysis then
   for kind,ring in pairs(timeline)do
    if panel.filter=='all'or kind==panel.filter then
     for _,entry in ipairs(ring)do panel.items[#panel.items+1]=entry end
    end
   end
   table.sort(panel.items,timelineOrder)
  end
 elseif panel.paintedOffset==panel.offset then
  if summaryTab and panel.live then paintReviewClock(panel,panel.reviewSummary,now)end
  return
 end
 pageRows(panel)
 panel.paintedOffset=panel.offset
 tabState(panel.overview,summaryTab);tabState(panel.incoming,panel.tab=='incoming');tabState(panel.players,panel.tab=='players')
 tabState(panel.timeline,timelineTab);tabState(panel.healing,healingTab)
 if timelineTab then panel.filterButton:Show()else panel.filterButton:Hide()end
 panel.filterButton.text:SetText(filterLabel(filters,panel.filter))
 fit(panel.context,(data and encounterCaption(data)or 'Choose pull')..'  ▾',406)
 if incoming and data.deathCount and data.interrupts then panel.report:Enable()else panel.report:Disable()end
 if summaryTab then
  local summary=panel.reviewSummary
  paintReviewClock(panel,summary,now)
  local location=summary and summary.instance and summary.instance~=summary.name and '  •  '..summary.instance or ''
  fit(panel.hint,summary and 'Local combat log  •  Observations may be incomplete'..location or '',422)
  return
 end
 if healingTab then
  fit(panel.summary,not healing and 'Healing breakdown unavailable for this pull.'or healing.events==0
   and 'No group healing observed.'or breakdownText(healing),422)
  panel.hint:SetText(healing and (healing.unknown>0 and 'Local log  •  '..missingHealing(healing.unknown)
   or 'Local log  •  Some healing may be unobserved')or '')
 elseif timelineTab then
  panel.summary:SetText('Observed events')
  local omitted=0
  for kind,ring in pairs(timeline)do
   if panel.filter=='all'or kind==panel.filter then omitted=omitted+(ring.count or #ring)-#ring end
  end
  local hint=omitted>0 and ('%d older events omitted'):format(omitted)or 'Local log  •  Observations may be incomplete'
  if not (analysis and analysis.timeline)then hint='Timeline data unavailable for this pull.'
  elseif panel.filter=='dispel'and not timeline.dispel then hint='Dispel and steal data unavailable for this pull.'
  elseif #panel.items==0 then hint='No matching events observed in the local log.'end
  fit(panel.hint,hint,285)
 elseif incoming then
  fit(panel.summary,('%s damage taken   •   %s deaths   •   %s interrupts'):format(
   L.FullNumber(incoming.total),data.deathCount or '—',data.interrupts or '—'),422)
  local hint=#panel.items==0 and 'No incoming damage or absorbs observed.'or L.FullNumber(incoming.absorbed)..' absorbed (known amounts)'
  if incoming.unknownAbsorbs>0 then hint=hint..('  •  %d absorbs without amounts'):format(incoming.unknownAbsorbs)end
  fit(panel.hint,hint,422)
 else
  panel.summary:SetText(data and data.encounter and 'This pull predates encounter review.'or 'Select Pull or a recent encounter in the meter.')
  panel.hint:SetText('')
 end
 for i,row in ipairs(panel.rows)do
  local entry=panel.items[i+panel.offset]
  if GameTooltip:IsOwned(row)then GameTooltip:Hide()end
  row.death,row.action,row.filter,row.fullTitle,row.fullNote=nil,nil,nil,nil,nil
  if entry then
   if timelineTab then paintTimeline(row,entry,data)
   elseif healingTab then paintHealing(row,entry)
   else paintIncoming(row,entry,panel.tab=='players')end
   row:EnableMouse(row.death~=nil)
   row:Show()
  else row:Hide()end
 end
end

openReview=function(pull,tab,filter)
 if not M.view or not M.view:IsShown()then return end
 local panel=M.review or createReview();M.review=panel
 showPanel(panel)
 panel.selection,panel.tab,panel.filter=pull,tab or 'summary',filter or 'all'
 panel.revision=nil
 paintReview(GetTime())
 return panel
end
function M.OpenPullReview(pull)return openReview(pull)end

local markerNames={'Star','Circle','Diamond','Triangle','Moon','Square','Cross','Skull'}
local markerShort={'★','●','♦','▲','☽','■','✕','Skull'}
local categories={group='Group',external='External',personal='Personal'}
local readyStatus={ready={'Ready',.57,.90,.69,3},notready={'Not ready',1,.57,.52,1},
 waiting={'Waiting',1,.82,.50,2},unanswered={'No reply',.77,.80,.84,2}}

local function createTools()
 local function repaint()M.PaintTools(GetTime());M.Wake()end
 local panel=listPanel('StormUICombatMeterTools','Raid tools',106,421,repaint)
 panel.tab,panel.filter='defensive','all'
 panel.page:ClearAllPoints();panel.page:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-359)
 panel.defensive=button(panel,'Defensives',88,function()choosePanelTab(panel,'defensive',repaint)end)
 panel.defensive:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-35)
 panel.readiness=button(panel,'Readiness',88,function()choosePanelTab(panel,'readiness',repaint)end)
 panel.readiness:SetPoint('LEFT',panel.defensive,'RIGHT',4,0)
 panel.interrupts=button(panel,'Interrupts',88,function()choosePanelTab(panel,'interrupts',repaint)end)
 panel.interrupts:SetPoint('LEFT',panel.readiness,'RIGHT',4,0)
 panel.filterButton=button(panel,'All observed',125,function(self)
  panelMenu(panel,self,defensiveFilters,panel.filter,function(choice)
   panel.filter=choice
   choosePanelTab(panel,'defensive',repaint)
  end)
 end)
 panel.filterButton:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-35)
 panel.readyButton=button(panel,'Start ready check',125,function()M.BeginReadyCheck();repaint()end)
 panel.readyButton:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-35)
 panel.target=label(panel,10);panel.target:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-376)
 panel.target:SetTextColor(.85,.90,.96)
 panel.markers={}
 for i=1,8 do
  local control=button(panel,markerShort[i],33,function()M.MarkTarget(panel.targetGUID,i)end)
  control:SetPoint('BOTTOMLEFT',panel,'BOTTOMLEFT',12+(i-1)*37,9)
  if SetRaidTargetIconTexture then
   local icon=control:CreateTexture(nil,'ARTWORK')
   icon:SetSize(15,15);icon:SetPoint('CENTER',control,'CENTER')
   icon:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
   SetRaidTargetIconTexture(icon,i)
   control.text:SetText('')
  end
  tip(control,panel,markerNames[i])
  panel.markers[i]=control
 end
 panel.clearMarker=button(panel,'Clear',58,function()M.MarkTarget(panel.targetGUID,0)end)
 panel.clearMarker:SetPoint('BOTTOMLEFT',panel,'BOTTOMLEFT',308,9)
 return panel
end

local function defensiveOrder(a,b)
 local personalA,personalB=a.category=='personal',b.category=='personal'
 if personalA~=personalB then return personalB end
 if a.at~=b.at then return a.at>b.at end
 if a.guid~=b.guid then return a.guid<b.guid end
 return a.id<b.id
end

local function readinessOrder(a,b)
 local rankA,rankB=readyStatus[a.status][5],readyStatus[b.status][5]
 return rankA<rankB or rankA==rankB and a.name<b.name
end

local function paintDefense(row,entry,now)
 local icon,name=spellText(entry)
 row.icon:SetTexture(icon)
 fit(row.name,name,285)
 local source=M.roster[entry.guid].name
 if entry.target and entry.category=='external'then source=source..' → '..entry.target end
 fit(row.note,source..'  •  '..categories[entry.category]..'  •  Base '..clockText(entry.base),383)
 local seconds=math.ceil(entry.expires-now)
 if seconds>0 then
  row.status:SetText('Est. '..clockText(seconds));row.status:SetTextColor(1,.81,.49)
  return true
 end
 row.status:SetText('Estimate elapsed');row.status:SetTextColor(.74,.82,.92)
end

local function paintReady(row,member,finished)
 local key=finished and member.status=='waiting'and 'unanswered'or member.status
 local status=readyStatus[key]
 row.icon:SetTexture(key=='ready'and [[Interface\RaidFrame\ReadyCheck-Ready]]
  or key=='notready'and [[Interface\RaidFrame\ReadyCheck-NotReady]]or [[Interface\RaidFrame\ReadyCheck-Waiting]])
 fit(row.name,member.name,300)
 row.note:SetText('')
 row.status:SetText(status[1]);row.status:SetTextColor(status[2],status[3],status[4])
end

local function interruptRows(items)
 for _,owner in pairs(M.roster)do
  local seen,found={},false
  local uses=owner.interruptUses or noDeaths
  for i=1,#uses do
   local use=uses[(uses.next-i-1)%#uses+1]
   local key=use.caster..':'..use.family
   if not seen[key]and M.Resolve(use.caster)==owner then
    items[#items+1]={owner=owner,use=use}
    seen[key],found=true,true
   end
  end
  if not found then items[#items+1]={owner=owner}end
 end
 table.sort(items,function(a,b)
  if (a.use~=nil)~=(b.use~=nil)then return a.use~=nil end
  if a.use and a.use.at~=b.use.at then return a.use.at>b.use.at end
  if a.owner.name~=b.owner.name then return a.owner.name<b.owner.name end
  if a.owner.guid~=b.owner.guid then return a.owner.guid<b.owner.guid end
  if not a.use then return false end
  if a.use.caster~=b.use.caster then return a.use.caster<b.use.caster end
  return a.use.family<b.use.family
 end)
end

local function paintInterrupt(row,entry,now)
 local use=entry.use
 local icon,name=UNKNOWN_ICON,entry.owner.name
 local note='No use observed'
 if use then
  icon,name=spellText(use)
  local source=entry.owner.name
  if use.caster~=entry.owner.guid then source=source..' ('..(use.pet or PET or 'Pet')..')'end
  local outcome=use.success and (use.cast and 'Use and interrupt observed'or 'Interrupt observed · Use unseen')
   or use.miss and ('Miss observed ('..use.miss:lower()..')')or 'Use observed · Outcome unknown'
  note=source..'  •  '..outcome
 end
 row.icon:SetTexture(icon)
 fit(row.name,name,275)
 fit(row.note,note,383)
 local seconds=use and use.expires and math.ceil(use.expires-now)
 local status=seconds and (seconds>0 and ('Est. %ds'):format(seconds)or 'Estimate elapsed')or 'Unknown'
 row.status:SetText(status)
 row.status:SetTextColor(.91,.83,.63)
 return seconds and seconds>0
end

local function paintMarkers(panel)
 local guid=UnitGUID('target')
 panel.targetGUID=guid
 local allowed=M.CanMarkTarget()
 local marker=guid and GetRaidTargetIndex and GetRaidTargetIndex('target')
 local name=guid and UnitName('target')
 fit(panel.target,not guid and 'Select a target to mark' or
  (name or 'Target')..(allowed and '  •  Target marker'or '  •  Marking unavailable'),422)
 for i,control in ipairs(panel.markers)do
  tabState(control,i==marker)
  if allowed then control:Enable()else control:Disable()end
  control:SetAlpha(allowed and 1 or .48)
 end
 local canClear=allowed and (marker or not GetRaidTargetIndex)
 if canClear then panel.clearMarker:Enable()else panel.clearMarker:Disable()end
 panel.clearMarker:SetAlpha(canClear and 1 or .48)
end

function M.ToolsDirty(panel)
 return panel.revision~=panel.tab or panel.raidRevision~=M.raidRevision
  or panel.tab=='defensive'and panel.defensiveRevision~=M.defensiveRevision
  or panel.tab=='interrupts'and panel.interruptRevision~=M.interruptRevision
end

function M.PaintTools(now)
 local panel=M.tools
 if not panel or not panel:IsShown()then return end
 local second=math.floor(now)
 local dirty=M.ToolsDirty(panel)
 if not dirty and (not panel.timed or panel.second==second)and panel.paintedOffset==panel.offset then return end
 local isDefensive=panel.tab=='defensive'
 local isInterrupt=panel.tab=='interrupts'
 local isReady=panel.tab=='readiness'
 panel.second=second
 panel.timed=nil
 local raid,party=L.GroupSize()
 local grouped=raid>0 or party>0
 local check=M.readyCheck
 if dirty then
  panel.revision,panel.raidRevision,panel.defensiveRevision=panel.tab,M.raidRevision,M.defensiveRevision
  panel.interruptRevision=M.interruptRevision
  wipe(panel.items)
  if isDefensive and grouped then
   for _,owner in pairs(M.roster)do
    if owner.defensives then
     for _,entry in pairs(owner.defensives)do
      local category=entry.category=='personal'and 'personal'or 'support'
      if panel.filter=='all'or panel.filter==category then panel.items[#panel.items+1]=entry end
     end
    end
   end
   table.sort(panel.items,defensiveOrder)
  elseif isInterrupt and M.interruptTracking then interruptRows(panel.items)
  elseif isReady and check then
   for _,member in pairs(check.members)do panel.items[#panel.items+1]=member end
   table.sort(panel.items,readinessOrder)
  end
  tabState(panel.defensive,isDefensive);tabState(panel.readiness,isReady);tabState(panel.interrupts,isInterrupt)
  if isDefensive then panel.filterButton:Show()else panel.filterButton:Hide()end
  if isReady then panel.readyButton:Show()else panel.readyButton:Hide()end
  panel.filterButton.text:SetText(filterLabel(defensiveFilters,panel.filter))
  paintMarkers(panel)
 end
 pageRows(panel)
 panel.paintedOffset=panel.offset
 if isDefensive then
  panel.summary:SetText(not grouped and 'Join a party or raid to track group defensives.'or #panel.items==0
   and 'No matching defensive uses observed.'or ('%d observed player–spell pairs'):format(#panel.items))
  panel.hint:SetText(grouped and 'Base cooldown estimates  •  Unseen spells and resets are unknown' or '')
 elseif isInterrupt then
  local eligible=raid==0 and party>0
  panel.summary:SetText(not eligible and 'Join a party to track interrupt uses.'or M.interruptTracking
   and 'Observed interrupt uses and outcomes'or 'Interrupt tracking is off.')
  panel.hint:SetText(not eligible and ''or M.interruptTracking and 'Local log  •  Unseen uses, talents and resets are unknown'
   or 'Enable observed interrupt uses in Combat Meter settings.')
 elseif check then
  local ready,declined,waiting=0,0,0
  for _,member in ipairs(panel.items)do
   if member.status=='ready'then ready=ready+1
   elseif member.status=='notready'then declined=declined+1
   else waiting=waiting+1 end
  end
  panel.summary:SetText(('%d ready   •   %d not ready   •   %d %s'):format(ready,declined,waiting,
   check.finished and 'no reply'or 'waiting'))
  panel.timed=not check.finished
  local state=check.finished and 'Check complete'or ('%ds left'):format(max(0,math.ceil(check.deadline-now)))
  fit(panel.hint,check.initiator and state..'  •  Started by '..check.initiator or state,422)
 else
  panel.summary:SetText(grouped and 'No ready check observed.'or 'Join a party or raid to see readiness.')
  panel.hint:SetText(grouped and 'The party leader or a raid leader or assistant can start a check.'or '')
 end
 panel.readyButton.text:SetText(M.readyRequestedUntil and 'Starting…'or 'Start ready check')
 if M.CanReadyCheck()then panel.readyButton:Enable()else panel.readyButton:Disable()end
 for i,row in ipairs(panel.rows)do
  local entry=panel.items[i+panel.offset]
  if entry then
   if isDefensive then panel.timed=paintDefense(row,entry,now)or panel.timed
   elseif isInterrupt then panel.timed=paintInterrupt(row,entry,now)or panel.timed
   else paintReady(row,entry,check.finished)end
   row:Show()
  else row:Hide()end
 end
end

openTools=function()
 local panel=M.tools or createTools();M.tools=panel
 showPanel(panel)
 panel.revision=nil
 M.PaintTools(GetTime())
 M.Wake()
end

function M.Paint(now,second)
 local frame,cfg=M.view,M.cfg
 local data=currentSegment()
 local seconds=segmentSeconds(data,now)
 local dirty=frame.revision~=M.revision
 local secondsChanged=math.floor(frame.seconds or -1)~=math.floor(seconds)
 local live=M.fighting and (data==M.pull or data==M.session or data==M.aggregate)
 local elapsedRate=secondsChanged and metric~='interrupts'and cfg.readout~=2
 frame.seconds=seconds
 frame.revision,frame.second=M.revision,second
 if dirty or secondsChanged or live~=frame.live then L.PaintHeader(frame,metric,scope,seconds,live)end
 frame.live=live
 paintDetails(now)
 paintRecap(data)
 paintReview(now)
 if cfg.collapsed or not (dirty or elapsedRate)then return end
 local _,_,limit=L.Geometry(cfg)
 local total=value(data,metric)
 local largest=frame.largest or 0
 local stable=frame.hoverRow and frame.data==data and frame.metric==metric and frame.offset==offset
 if dirty and stable then
  -- Keep the hovered row in place while scaling to the current leader.
  largest=0
  if data then
   for _,actor in pairs(data.actors)do largest=max(largest,value(actor,metric))end
  end
 elseif dirty then
  clearTooltip(frame)
  wipe(sorted);wipe(shown)
  if data then
   for _,actor in pairs(data.actors)do
    if value(actor,metric)>0 then sorted[#sorted+1]=actor end
   end
   table.sort(sorted,ranked)
  end
  largest=sorted[1]and sorted[1][metric]or 0
  frame.scrollLimit=max(0,#sorted-limit)
  offset=min(offset,frame.scrollLimit)
  local first,last=offset+1,min(#sorted,offset+limit)
  local pinnedBelow
  if cfg.pinSelf and M.playerGUID then
   for rank,actor in ipairs(sorted)do
    if actor.guid==M.playerGUID then
     if rank<first then
      shown[1]=actor
      first=first+1
     elseif rank>last then
      pinnedBelow=actor
      last=last-1
     end
     break
    end
   end
  end
  for i=first,last do shown[#shown+1]=sorted[i]end
  if pinnedBelow then shown[#shown+1]=pinnedBelow end
 end
 if dirty then frame.largest=largest end
 frame.data,frame.metric,frame.offset=data,metric,offset
 for i,row in ipairs(frame.rows)do
  local actor=i<=limit and shown[i]
  if actor then
   local current=not historySelection and M.roster[actor.guid]
   local role=actor.role
   if current then role=current.role end
   local specIcon=actor.specIcon
   if cfg.iconMode==4 and current then local _;_,specIcon=M.Specialization(actor,now)end
   L.PaintRow(row,cfg,actor,metric,seconds,total,largest,role,specIcon,M.playerGUID)
  else row.actor=nil;row:Hide()end
 end
 if #shown>0 then frame.empty:Hide()
 else
  frame.empty:SetText(data and 'No '..default[metric]:lower()..' recorded'or 'Waiting for combat')
  frame.empty:Show()
 end
 if frame.hoverRow then paintTooltip(frame.hoverRow,false)end
end

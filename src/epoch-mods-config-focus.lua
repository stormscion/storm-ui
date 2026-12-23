-- Section selection for schema pages. The existing rows still own every edit,
-- including visibility rules, protected actions, reset handlers and search.
do
local E=EpochModsStormscion
local U=E.ResourceConfigUI
local controls=E.UIControls
local white=[[Interface\Buttons\WHITE8X8]]
local icons=[[Interface\Icons\]]
local defaultIconCoords={.08,.92,.08,.92}
local WIDTH,ROW,DETAIL=216,26,230
local BADGE_WIDTH,BADGE_INSET=42,4
local shortTitles={['Equipment quality borders']='Quality borders',['Low resource and potion cooldown']='Low resource alert',
 ['Blizzard cast bar']='Blizzard cast bar styling'}
local prefixColors={['Global:']='|cffacd1ff',['Buff:']='|cff9cdda9',['Debuff:']='|cfff2a79c',
 ['Party:']='|cff9cdda9',['Raid:']='|cffe1bcfa',['Map:']='|cffacd1ff'}
local prefixOrder={'Global:','Buff:','Debuff:','Party:','Raid:','Map:',''}
local groupedTitles={
 auras={['Both aura rows']='Global: Aura appearance',Buffs='Buff: Layout',Debuffs='Debuff: Layout',
  ['Debuff backdrop']='Debuff: Backdrop',['Debuff type colors']='Debuff: Type colors',
  ['Debuff type priority']='Debuff: Type priority',['Blizzard aura frames']='Global: Blizzard auras'},
 auraTrackers={tracker_effects='Global: Effects and alerts',tracker_missing='Buff: Missing',
  tracker_procs='Buff: Proc Tracker',tracker_priorityDebuffs='Debuff: Priority'},
 nameplates={appearance='Global: Appearance',auraIcons='Global: Aura display',buffs='Buff: Icons',debuffs='Debuff: Icons'},
 groupFrames={group_layout='Global: Layout',group_tracking='Global: Tracking',group_badges='Global: Indicators',
  group_bindings='Global: Bindings',group_party_text='Party: Text',group_raid_text='Raid: Text',
  group_raid_tiles='Raid: Healing Tiles'},
 questing={quest_pins='Map: Pins',quest_map='Map: World',quest_minimap='Map: Minimap',quest_tracking='Map: Tracking'},
}
function E.ConfigSectionLabel(module,section)
 local grouped=groupedTitles[module]
 return grouped and grouped[section.id or section.title]or shortTitles[section.title]or section.title
end
local function groupSections(module,blocks)
 if not groupedTitles[module]and module~='cooldowns'then return blocks end
 local groups={}
 for _,block in ipairs(blocks)do
  local prefix=E.ConfigSectionLabel(module,block):match('^(%a+:) ')
  local key=prefixColors[prefix]and prefix or ''
  local group=groups[key]or {};groups[key]=group
  group[#group+1]=block
 end
 local ordered={}
 for _,key in ipairs(prefixOrder)do
  local group=groups[key]
  if group then for _,block in ipairs(group)do ordered[#ordered+1]=block end end
 end
 return ordered
end
local sectionSwitches={
 bags={unified='unified.enabled',search='search.enabled',['Equipment quality borders']='equipmentQualityBorders'},
 nameplates={debuffs='npDebuffs',buffs='npBuffs',auraIcons='npDots'},
 playerframe={['Blizzard cast bar']='castBarAdjust',['Five-second rule']='priestFiveSecond'},
 auras={Buffs='showCPABuffs',Debuffs='showCPADebuffs',['Debuff backdrop']='priestDebuffBackground'},
 auraTrackers={
  tracker_missing='trackers.missing.enabled',tracker_procs='trackers.procs.enabled',
  tracker_priorityDebuffs='trackers.priorityDebuffs.enabled',tracker_triggers='trackers.triggers.enabled',
  tracker_colors='enabled'},
 healing={['Unit frame healing']='nativeHealPrediction.enabled',['Resources healing']='healPrediction'},
 alerts={['Loss of Control']='loc.enabled',['Outgoing interrupts']='outgoing.enabled',['Low resource and potion cooldown']='low.enabled'},
 cooldowns={cooldown_numbers='text',cooldown_swipes='swipe'},
 displays={loot_progress='loot.enabled',scrolling_text='combat.enabled',text_ready='combat.ready'},
 actionBars={action_layout='actionLayout.enabled',action_cast='actionCast.enabled'},
 tooltips={tooltipStyle='tooltipStyle.enabled'},minimapControls={minimapLayout='minimapLayout.enabled'},
}
function E.CreateFocusChoice(parent,width,height,withIcon)
 local b=CreateFrame('Button',nil,parent);b:SetSize(width,height)
 b.selected=b:CreateTexture(nil,'BACKGROUND');b.selected:SetTexture(white);b.selected:SetAllPoints(b);b.selected:Hide()
 controls.ThemeColor(b.selected,'SetVertexColor',{.18,.28,.35,.77},{.12,.22,.31,1})
 b.edge=b:CreateTexture(nil,'ARTWORK')
 b.edge:SetTexture(white);b.edge:SetVertexColor(.64,.8,.94,1)
 b.edge:SetPoint('TOPLEFT',b,'TOPLEFT',0,-2);b.edge:SetPoint('BOTTOMLEFT',b,'BOTTOMLEFT',0,2);b.edge:SetWidth(2);b.edge:Hide()
 if withIcon then
  b.art=b:CreateTexture(nil,'ARTWORK');b.art:SetSize(14,14);b.art:SetTexCoord(.08,.92,.08,.92)
 end
 b.labelX=withIcon and 26 or 8
 b.title=U.Text(b,'',b.labelX,-2,10,width-b.labelX-5)
 b.title:SetHeight(height>27 and 19 or height);b.title:SetJustifyV('MIDDLE')
 if height<=27 then b.title:SetPoint('TOPLEFT',b,'TOPLEFT',b.labelX,0)end
 if b.art then b.art:SetPoint('RIGHT',b.title,'LEFT',-5,0)end
 if height>27 then b.summary=U.Text(b,'',b.labelX,-16,9,width-b.labelX-7);b.summary:SetHeight(13);controls.TextTone(b.summary,'muted',{.68,.71,.73})end
 if b.SetHighlightTexture and b.GetHighlightTexture then
  b:SetHighlightTexture(white);b:GetHighlightTexture():SetVertexColor(.7,.82,.96,.12)
 end
 return b
end
function E.SetFocusChoice(button,title,icon,detail,active,coords)
 button.title:SetText(title)
 if button.art then
  button.art:SetTexture(icon and (icon:find('^Interface\\')and icon or icons..icon)or nil)
  button.art:SetTexCoord(unpack(coords or defaultIconCoords))
 end
 if button.summary then button.summary:SetText(detail or'')end
 if active then button.selected:Show();button.edge:Show();controls.TextTone(button.title,'accent',{.95,.83,.56})
 else button.selected:Hide();button.edge:Hide();controls.TextTone(button.title,'ink',{.89,.9,.92})end
end
local function fieldValue(module,field)
 if not field.key then return end
 return U.FieldValue(field.module or module,field)
end
local function sectionSwitch(module,block)
 local keys=sectionSwitches[module]
 local key=keys and keys[block.id or block.title]
 local fields=block.fields or{}
 if not key and #fields==1 and fields[1].type=='toggle'then key=fields[1].key end
 if not key then return end
 for _,field in ipairs(fields)do
  if field.key==key and field.type=='toggle'and E.ConfigFieldVisible(field.module or module,field)then return field end
 end
end
local function summary(module,block)
 if module=='bags'then
  if block.id=='unified'then
   if not U.Get('bags','unified.enabled',false)then return 'Separate windows'end
   local columns=U.Get('bags','unified.columns',3)
   local scale=U.Get('bags','unified.scale',100)
   return (columns==3 and'Auto columns'or columns..' columns')..' / '..scale..'%'
  elseif block.id=='Sorting'then
   return U.Get('bags','qualityFirst',true)and'Higher quality first'or'Standard item order'
  elseif block.id=='Equipment quality borders'then
   if U.Get('bags','equipmentQualityBorders',true)and U.Get('bags','excludeBagBarQualityBorders',true)then return 'Bag buttons excluded'end
  end
 end
 for _,field in ipairs(block.fields or{})do
  if field.type=='select'and E.ConfigFieldVisible(field.module or module,field)then
   local label=(field.options or{})[fieldValue(module,field)]
   if type(label)=='string'then return label end
  end
 end
end
local function cooldownOverrides(block)
 local details
 for _,field in ipairs(block.fields or{})do
  if field.key and field.key:find('^surfaces%.')then
   local value=fieldValue('cooldowns',field)
   local current
   if field.type=='select' and value~=field.default then
    current=field.options[value]
   elseif field.type=='range' and E.ConfigFieldVisible('cooldowns',field)then
    current=E.ConfigValueText(value,nil,'%')
   end
   if current then
    local label=field.type=='range'and 'Swipe strength'or field.label
    local shared=E.ConfigOverrideValueText('cooldowns',field)
    local detail=label..'\n  Current  '..current
    if shared then detail=detail..'\n  Shared  '..shared end
    details=details and (details..'\n\n'..detail)or detail
   end
  end
 end
 return details
end
local function dismiss()
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if E.HideSpellSearch then E.HideSpellSearch()end
end
local function refresh(page)
 dismiss();page.refresh()
end
local function build(page)
 local f=CreateFrame('Frame',nil,page);f:SetWidth(704);f.rows={}
 page.focusRail=f
 if not page.hideFocusPreview and E.HasConfigSample and E.HasConfigSample(page.module)then
  f.sample=E.CreateConfigSample(f,704-DETAIL,117)
  f.sample.featureZoom=true
  f.sample:SetPoint('TOPLEFT',f,'TOPLEFT',DETAIL,0)
  if E.AttachConfigPreviewControls then f.preview=E.AttachConfigPreviewControls(f.sample)end
 end
 return f
end
function E.CreateFocusToggle(rail,row)
 local badge=CreateFrame('Button',nil,rail)
 badge:SetSize(BADGE_WIDTH,20);badge:SetPoint('RIGHT',row,'RIGHT',-BADGE_INSET,0)
 badge:SetFrameLevel(row:GetFrameLevel()+1)
 badge:EnableMouse(true)
 if badge.RegisterForClicks then badge:RegisterForClicks('LeftButtonUp')end
 controls.StyleField(badge)
 badge.label=U.Text(badge,'',0,0,10,BADGE_WIDTH);badge.label:SetAllPoints(badge);badge.label:SetJustifyH('CENTER')
 badge.label:SetJustifyV('MIDDLE');U.Font(badge.label,10,'OUTLINE')
 if badge.SetHighlightTexture and badge.GetHighlightTexture then
  badge:SetHighlightTexture(white);badge:GetHighlightTexture():SetVertexColor(.7,.82,.96,.16)
 end
 return badge
end
function E.SetFocusToggle(badge,on)
  controls.ThemeColor(badge,'SetBackdropColor',on and {.13,.25,.16,1}or{.15,.13,.13,1},
   on and {.04,.17,.08,1}or{.09,.06,.06,1})
  controls.ThemeColor(badge,'SetBackdropBorderColor',on and {.39,.67,.45,1}or{.51,.49,.48,1},
   on and {.68,.94,.71,1}or{.81,.76,.74,1})
  badge.label:SetText(on and'On'or'Off')
  controls.TextTone(badge.label,'ink',on and {.72,.97,.74,1}or{.92,.84,.82,1})
end
local function buildRow(page,rail,index)
 local row=E.CreateFocusChoice(rail,WIDTH,ROW-1,page.module=='automation')
 if row.title.SetWordWrap then row.title:SetWordWrap(false)end
 U.Divider(row,'BOTTOM',0,5,.33)
 row:SetScript('OnClick',function(self)
  if self.block~=rail.selected then rail.selected=self.block;refresh(page)end
 end)
 local badge=E.CreateFocusToggle(rail,row)
 badge:SetScript('OnClick',function(self)
  local field=self.field
  if not field then return end
  E.HideConfigTooltip(self)
  U.SetToggle(page.module,field,not fieldValue(page.module,field))
 end)
 U.Tip(badge,function(self)
  if not self.field then return end
  return fieldValue(page.module,self.field)and 'Click to turn off.'or 'Click to turn on.'
 end)
 if page.module=='cooldowns'then
  local dot=row:CreateTexture(nil,'ARTWORK')
  dot:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]])
  dot:SetSize(5,5);dot:SetVertexColor(.91,.76,.44,1)
  row.overrideDot=dot
 end
 row.badge=badge;rail.rows[index]=row;return row
end
local function hideRow(row)
 row.badge:Hide();row:Hide()
end
local function layoutRow(page,rail,index,block,offset,x)
 local row=rail.rows[index]or buildRow(page,rail,index)
 if row.offset~=offset or row.columnX~=x then row:ClearAllPoints();row:SetPoint('TOPLEFT',rail,'TOPLEFT',x,-offset);row.offset=offset;row.columnX=x end
 local field=sectionSwitch(page.module,block);row.block=block
 row.badge.field=field
 if row.SetHitRectInsets then row:SetHitRectInsets(0,field and BADGE_WIDTH+BADGE_INSET or 0,0,0)end
 local label=E.ConfigSectionLabel(page.module,block)
 local title=label
 local prefix,name=title:match('^(%a+:) (.+)$')
 local color=prefixColors[prefix]
 if color then title=color..prefix..'|r '..name end
 local overrides
 if page.module=='cooldowns'then
  overrides=cooldownOverrides(block)
  local dot=row.overrideDot
  if overrides then
   dot:SetPoint('RIGHT',row,'RIGHT',field and -52 or -9,0);dot:Show()
  else dot:Hide()end
 end
 E.SetFocusChoice(row,title,block.icon,nil,rail.selected==block,block.iconCoords)
 local rightPadding=field and 54 or 7
 if overrides then rightPadding=rightPadding+12 end
 row.title:SetWidth(WIDTH-row.labelX-rightPadding)
 if row.art then row.art:ClearAllPoints();row.art:SetPoint('RIGHT',row.title,'LEFT',-5,0)end
 local detail=overrides or summary(page.module,block)
 U.Tip(row,'Open '..label..' settings'..(detail and((overrides and '\n\n'or '\n')..detail)or''))
 if field then
  local on=fieldValue(page.module,field)
  E.SetFocusToggle(row.badge,on)
  row.badge:Show()
 else row.badge:Hide()end
 row:Show()
end
local function layoutSample(page,rail,x,y,width)
 local sample=rail.sample
 sample:ClearAllPoints();sample:SetPoint('TOPLEFT',rail,'TOPLEFT',x,y)
 if page.module=='groupFrames'then
  local id=rail.selected.id
  sample:SetHeight((id=='group_raid_tiles'or id=='group_raid_text')and 248 or 117)
 end
 sample:SetWidth(width);sample:Show()
 if rail.preview then E.DisplayConfigInspector(rail.preview,page.module,rail.selected)
 else E.RenderConfigSample(sample,page.module,rail.selected)end
 return sample:GetHeight()+(rail.preview and rail.preview:IsShown()and rail.preview:GetHeight()+3 or 0)
end
local function placeRail(rail,page,y,height)
 rail:SetHeight(height);rail:ClearAllPoints();rail:SetPoint('TOPLEFT',page,'TOPLEFT',8,y);rail:Show()
end
function E.LayoutConfigFocus(page,y,active)
 local module=page.module
 local visual=not page.hideFocusPreview and E.HasConfigSample and E.HasConfigSample(module)
 if not visual and not page.focusSections then return y end
 local f=page.focusRail
 if not active and not visual then
  if f then
   if f.preview then f.preview:Hide()end
   f:Hide()
  end
  return y
 end
 local blocks={}
 local firstVisual
 for _,block in ipairs(page.blocks)do
  if not block.searchOnly and not block.retired and(not block.visible or block.visible())then
   blocks[#blocks+1]=block
  end
 end
 blocks=groupSections(module,blocks)
 if visual then for _,block in ipairs(blocks)do if E.HasConfigSample(module,block)then firstVisual=block;break end end end
 if (not firstVisual and not page.focusSections)or #blocks==0 then
  if f then f:Hide()end;return y
 end
 if #blocks==1 and page.focusSections~='always'then
  if not firstVisual or active and firstVisual.inlineLayout then
   if f then f:Hide()end;return y
  end
  f=f or build(page)
  f.first,f.selected=firstVisual,firstVisual
  for _,row in ipairs(f.rows)do hideRow(row)end
  local height=layoutSample(page,f,0,0,704)
  placeRail(f,page,y,height)
  return y-height-8,firstVisual
 end
 f=f or build(page)
 f.first=blocks[1]
 local selectedAvailable
 for _,block in ipairs(blocks)do if f.selected==block then selectedAvailable=true;break end end
 if not selectedAvailable then f.selected=blocks[1] end
 local stacked=E.ConfigStacked and E.ConfigStacked()
 local columns=stacked and 3 or 1
 local rowStep=E.ConfigCompact and E.ConfigCompact() and ROW-1 or ROW
 local railHeight=math.ceil(#blocks/columns)*rowStep
 for i,block in ipairs(blocks)do
  layoutRow(page,f,i,block,math.floor((i-1)/columns)*rowStep,((i-1)%columns)*(WIDTH+10))
 end
 for i=#blocks+1,#f.rows do hideRow(f.rows[i])end
 -- The Resources editor provides the interactive sample while enabled.
 local sample=f.sample and (not active or not f.selected.inlineLayout)and E.HasConfigSample(module,f.selected)
 local sampleHeight=0
 if sample then
  sampleHeight=layoutSample(page,f,stacked and 0 or DETAIL,stacked and -railHeight-8 or 0,stacked and 704 or 704-DETAIL)
 elseif f.sample then
  if f.preview then f.preview:Hide()end
  f.sample:Hide()
 end
 local height=stacked and(railHeight+(sample and sampleHeight+8 or 0))or math.max(sampleHeight,railHeight)
 placeRail(f,page,y,height)
 if stacked or f.selected.inlineLayout then return y-height-8,f.selected end
 return y-sampleHeight-(sample and 8 or 0),f.selected,8+DETAIL,y-height
end
function E.RefreshTooltipConfigSample(page)
 local rail=page and page.module=='tooltips'and page:IsShown()and page.focusRail
 local section=rail and rail:IsShown()and rail.sample and rail.sample:IsShown()and rail.selected
 if section and section.id and section.id:find('^tooltip')then
  if rail.preview then E.DisplayConfigInspector(rail.preview,page.module,section)
  else E.RenderConfigSample(rail.sample,page.module,section)end
 end
end
function E.SelectConfigSection(module,id)
 if not E.configWindow or not E.SelectConfigPage(module)then return false end
 local window=E.configWindow
 local page=window.pages[window.selectedTab]
 if page.module~=module then return false end
 for _,block in ipairs(page.blocks or{})do
  if (block.id or block.title)==id and not block.retired and not block.searchOnly and (not block.visible or block.visible())then
   if page.focusRail and page.focusRail:IsShown()then page.focusRail.selected=block
   else block.collapsed=false end
   refresh(page)
   if window.ScrollTo then
    local _,_,_,_,y=block.header:GetPoint()
    local rail=page.focusRail
    window.ScrollTo(rail and rail:IsShown()and 0 or math.max(0,-(y or 0)-12))
   end
   return true
  end
 end
 return false
end

-- Account controls keep their original handlers and anchors. The General
-- switcher arranges the selected group beneath one compact row.
local function remember(page,group)
 local top=-math.huge
 for _,control in ipairs(group.controls)do
  if not group.focusAnchors[control]then
   local point,parent,relative,x,y=control:GetPoint()
   group.focusAnchors[control]={point=point,parent=parent,relative=relative,x=x,y=y,shown=control:IsShown()~=false}
  end
  local a=group.focusAnchors[control]
  if (a.parent==page or a.parent==nil)and type(a.y)=='number'then top=math.max(top,a.y)end
 end
 return top
end
local function putGeneral(page,group,delta,shown)
 for _,control in ipairs(group.controls)do
  local a=group.focusAnchors[control]
  if a.point and (a.parent==page or a.parent==nil)and a.y then
   control:ClearAllPoints();control:SetPoint(a.point,a.parent,a.relative,a.x,a.y+delta)
  end
  if shown and a.shown then control:Show()else control:Hide()end
 end
end
function E.LayoutGeneralFocus(page,searching)
 if not page.searchGroups then return end
 local rail=page.generalFocus
 if searching then
  if rail and not rail.searching then
   rail.searching=true;rail:Hide()
   for _,group in ipairs(page.searchGroups)do
    if group.focusAnchors then remember(page,group);putGeneral(page,group,0,true)end
   end
  end
  return
 end
 if not rail then
  rail=CreateFrame('Frame',nil,page);rail:SetSize(704,31);rail:SetPoint('TOPLEFT',page,'TOPLEFT',8,-5)
  U.Divider(rail,'BOTTOM',0,0,.66)
  rail.buttons={};rail.selected=1;page.generalFocus=rail
 end
 rail.searching=false;rail:Show()
 local count=#page.searchGroups
 local topInset=E.ConfigCompact and E.ConfigCompact() and 42 or 49
 local width=math.floor((704-(count-1)*5)/count)
 for i,group in ipairs(page.searchGroups)do
  local button=rail.buttons[i]
  if not button then
   button=E.CreateFocusChoice(rail,width,26);rail.buttons[i]=button
   button:SetScript('OnClick',function()
    rail.selected=i;dismiss();E.LayoutGeneralFocus(page,false)
   end)
  end
  button:SetWidth(width);button:ClearAllPoints();button:SetPoint('TOPLEFT',rail,'TOPLEFT',(i-1)*(width+5),0)
  button.title:SetWidth(width-button.labelX-5)
  E.SetFocusChoice(button,group.title,nil,nil,i==rail.selected)
  group.focusAnchors=group.focusAnchors or{}
  local top=remember(page,group)
  putGeneral(page,group,top==-math.huge and 0 or -topInset-top,i==rail.selected)
 end
end
end

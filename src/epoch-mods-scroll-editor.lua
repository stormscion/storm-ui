-- A single floating editor follows the selected scroll area.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local M,U,effects=E.CombatText,E.ResourceConfigUI,E.AlertEffects
if not U then return end
local id=M.id
local powerGainID='NOTIFICATION_POWER_GAIN'
local bounds=M.areaBounds
local editor,movers,selected,chosen,mode={}, {},nil,nil,'areas'
local spareMovers={}
local function shown(widget,value)if value then widget:Show()else widget:Hide()end end
local width,height=390,432
local appearanceWidth,appearanceHeight=640,576
local white=[[Interface\Buttons\WHITE8X8]]
local function areaTab(parent,title,width,open)
 local tab=CreateFrame('Button',nil,parent)
 tab:SetSize(width,24)
 C.SetPanelAppearance(tab,'control')
 tab.caption=U.Text(tab,title,0,0,11,width)
 tab.caption:SetAllPoints(tab);tab.caption:SetJustifyH('CENTER');tab.caption:SetJustifyV('MIDDLE')
 tab.GetText=function(self)return self.caption:GetText()end
 local underline=tab:CreateTexture(nil,'OVERLAY');tab.underline=underline
 underline:SetTexture(white);underline:SetHeight(2)
 underline:SetPoint('BOTTOMLEFT',tab,'BOTTOMLEFT',1,1)
 underline:SetPoint('BOTTOMRIGHT',tab,'BOTTOMRIGHT',-1,1)
 underline:SetVertexColor(1,.76,.32,1)
 tab:SetScript('OnClick',open)
 return tab
end
local function paintTab(tab,active)
 if active==tab.active then return end
 tab.active=active
 if active then
  E.UIControls.ThemeColor(tab,'SetBackdropColor',{.24,.17,.09,1},{.22,.14,.04,1})
  E.UIControls.ThemeColor(tab,'SetBackdropBorderColor',{1,.78,.32,1},{1,.94,.68,1})
  tab.caption:SetTextColor(1,.9,.65,1)
 else
  C.SetPanelAppearance(tab,'control')
  tab.caption:SetTextColor(.75,.79,.83,1)
 end
 shown(tab.underline,active)
end
local highlightedMover
local function highlightMover(frame)
 if highlightedMover and highlightedMover~=frame then
  local previous=highlightedMover
  previous.selectionGlow:Hide()
  E.PaintMover(previous,previous.label,id,previous.areaHidden)
 end
 highlightedMover=frame
 if not frame then return end
 local glow=frame.selectionGlow
 if not glow then
  glow=frame:CreateTexture(nil,'BACKGROUND')
  frame.selectionGlow=glow
  glow:SetTexture(C.media..'CastGlow.tga')
  glow:SetBlendMode('ADD')
  glow:SetVertexColor(1,.65,.22,.48)
  glow:SetPoint('LEFT',frame.label,'LEFT',-8,-1)
 end
 local label=frame.label
 local width=label.GetStringWidth and label:GetStringWidth()or #label:GetText()*6
 glow:SetSize(math.min(150,width)+16,23)
 glow:Show()
 label:SetTextColor(1,.91,.62,1)
 C.SetPanelBorderColor(frame,1,.80,.41,1)
end
local function refresh()
 if not editor.frame or not editor.frame:IsShown()then return end
 M.RefreshEditor()
end
local function apply()
 M.ApplySettings()
end
local function styleOptions(list)
 local result={};for _,label in ipairs(list)do result[label]=label end;return result
end
local areaFields={
 {'name','Area name','text',''}, {'hidden','Hide area','toggle',false},
 {'width','Width','range',160,bounds.minWidth,bounds.maxWidth,1},
 {'height','Height','range',138,bounds.minHeight,bounds.maxHeight,1},
 {'scale','Scale (%)','range',100,35,200,5},
}
local positionFields={
 {'x','Position X','range',0,-2000,2000,1},
 {'y','Position Y','range',0,-1200,1200,1},
}
local spacingFields={
 {'capacity','Maximum lines','range',12,1,32,1},
 {'spacing','Spacing','range',4,0,40,1},{'backdrop','Backdrop (%)','range',0,0,85,5},
}
local inheritFields={{'overrideAppearance','Override shared text','toggle',false}}
local sharedText={
 {'font','Shared font','text',''},
 {'outline','Outline','select',0,{'None','Outline','Thick outline'}},
}
local iconToggles={
 {'icons','Show icons','toggle',true},{'iconOnly','Icons only','toggle',false},{'damageIcons','Damage icons','toggle',true},
 {'healingIcons','Healing icons','toggle',true},{'otherIcons','Other event icons','toggle',true},
}
local iconSwitch={iconToggles[1]}
local iconFields={
 {'iconSide','Icon side','select','Left',{'Left','Right'}},
 {'iconScale','Icon size (%)','range',0,0,250,5},
}
local normalFields={
 {'style','Animation','select','Straight',M.styles},
 {'direction','Direction','select','Up',M.directions},
 {'duration','Duration (sec)','range',1.5,.25,8,.05},
}
local normalMotion={
 {'behavior','Behavior','select','Normal',M.behaviors},
 {'alignment','Text alignment','select','Center',M.alignments},
 {'fade','Fade starts at','range',.68,0,.98,.01},
}
local normalText={
 {'normalFont','Font override','text',''},
 {'normalSize','Size (0 inherits)','range',0,0,60,1},
 {'normalOpacity','Opacity (%)','range',0,0,100,1},
}
local criticalFields={
 {'stickyStyle','Animation','select','Pow',M.stickyStyles},
 {'stickyDirection','Direction','select','',M.directions},
 {'stickyDuration','Duration (sec)','range',2,.25,8,.05},
}
local criticalMotion={
 {'stickyBehavior','Behavior','select','',M.behaviors},
 {'stickyAlignment','Text alignment','select','Center',M.alignments},
 {'stickyFade','Fade starts at','range',.68,0,.98,.01},
}
local criticalText={
 {'criticalFont','Font override','text',''},
 {'criticalSize','Size (0 inherits)','range',0,0,75,1},
 {'criticalOpacity','Opacity (%)','range',0,0,100,1},
}
local eventFields={
 {'enabled','Enable event','toggle',true},
 {'color','Color','color',{1,1,1}},
 {'overrideAppearance','Override area defaults','toggle',false},
}
local eventIconOnly={{'iconOnly','Icon only','toggle',false}}
local abilityGainFields={
 {'powerManaAbilities','Mana','toggle',true,'Show mana restored by spells, talents, and items such as potions.'},
 {'powerEnergyAbilities','Energy','toggle',false,'Show energy restored by abilities and talents such as Furor.'},
 {'powerRageAbilities','Rage','toggle',false,'Show rage generated by abilities and talents such as Bloodrage or Furor.'},
}
local naturalGainFields={
 {'powerManaNatural','Mana','toggle',false,'Show mana regenerated between casts or outside combat, including in shapeshift forms.'},
 {'powerEnergyNatural','Energy','toggle',false,'Show ordinary energy ticks while using Energy.'},
 {'powerRageNatural','Rage','toggle',false,'Show rage generated through ordinary combat while using Rage.'},
}
local powerGainFields={
 {'powerColorByType','Color by resource','toggle',false,'Use blue for Mana, red for Rage, and yellow for Energy and combo points.'},
 {'powerOnlyActive','Only active resource','toggle',true,'Show gains for your current resource. In Cat Form this hides Mana gains.'},
}
local eventOverrides={
 {'message','Message (blank uses default)','text',''},
 {'font','Font override','text',''},{'size','Font size (0 inherits)','range',0,0,75,1},
 {'opacity','Opacity (0 inherits)','range',0,0,100,1},{'outline','Outline','select',0,{'None','Outline','Thick outline'}},
 {'iconScale','Icon size % (0 inherits)','range',0,0,250,5},{'hideIcon','Hide icon','toggle',false},
 {'sticky','Use sticky animation','toggle',false},{'sound','Sound name or path','text',''},
}
local textOnlyOverrides={}
for _,field in ipairs(eventOverrides)do
 if field[1]~='iconScale'and field[1]~='hideIcon'then textOnlyOverrides[#textOnlyOverrides+1]=field end
end
local filterFields={
 {'suppress','Suppress this spell','toggle',false},{'noMerge','Keep hits separate','toggle',false},
 {'skipReady','Skip Ready notice','toggle',false},{'throttle','Throttle (ms, 0 uses default)','range',0,0,15000,50},
 {'name','Display name override','text',''},
}
local triggerFields={
 {'disabled','Disable trigger','toggle',false},{'name','Name','text',''},
 {'rules','Rules','text',''},{'exceptions','Exceptions','text',''},{'classes','Classes (blank for all)','text',''},
 {'message','Message','text',''}, {'icon','Spell icon','text',''},
 {'sticky','Use sticky animation','toggle',false},{'color','Color','color',{1,.78,.45}},
 {'sound','Sound name or path','text',''}, {'suppressMatched','Suppress matching normal notice','toggle',false},
 {'interval','Repeat delay (sec)','range',.15,.05,30,.05},
}
local budgetFields={
 {'disabled','Disable this spell','toggle',false},
 {'threshold','Casts remaining','range',1,1,10,1},
 {'combatOnly','Only in combat','toggle',true},
 {'cost','Cost override (0 uses spell cost)','range',0,0,10000,1},
 {'sound','Sound name or path','text',''},
}
if UnitClass and select(2,UnitClass('player'))=='DRUID'then
 budgetFields[#budgetFields+1]={'catOnly','Only in Cat Form','toggle',false}
end
local heightSlider={
 toSlider=function(value)
  if value<=50 then return .65*(value-bounds.minHeight)/(50-bounds.minHeight)end
  return .65+.35*(value-50)/(bounds.maxHeight-50)
 end,
 fromSlider=function(value)
  if value<=.65 then return bounds.minHeight+(50-bounds.minHeight)*value/.65 end
  return 50+(bounds.maxHeight-50)*(value-.65)/.35
 end,
}
local function compactRow(row,width)
 if row.compactWidth==width then return end
 row.compactWidth=width
 local input,label=row.input,row.label
 row:SetSize(width,24)
 input:ClearAllPoints()
 if row.field.type=='toggle'then
  input:SetPoint('TOPLEFT',row,'TOPLEFT',4,-3)
  input.label:SetWidth(width-30)
  if input.SetHitRectInsets then input:SetHitRectInsets(0,-(width-25),0,0)end
  return
 end
 label:ClearAllPoints();label:SetPoint('TOPLEFT',row,'TOPLEFT',5,-2)
 label:SetSize(120,20);label:SetJustifyV('MIDDLE')
 if row.numeric then
  input:SetPoint('LEFT',row,'LEFT',131,0);input:SetSize(width-194-row.unitGutter,22)
  row.edit:ClearAllPoints();row.edit:SetPoint('RIGHT',row,'RIGHT',-5-row.unitGutter,0);row.edit:SetSize(52,20)
 else
  input:SetPoint('RIGHT',row,'RIGHT',-5,0);input:SetSize(width-136,20)
 end
end
local function placeRow(row,panel,x,y)
 if row.layoutX~=x or row.layoutY~=y then
  row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',x,y)
  row.layoutX,row.layoutY=x,y
 end
 row.layoutStamp=editor.layoutStamp
 if not row:IsShown()then row:Show()end
end
local defaultAppearance={}
local outlineNames={'None','Outline','Thick outline'}
local function inherited(label,value,options,unit)
 local valueText=E.ConfigValueText(value,options,unit)
 if valueText then return label..' · '..valueText end
end
local function fontName(font)
 if font and font~=''then return font end
 local ui=E.GetUIFont and E.GetUIFont()
 return ui and ui.label or 'Storm UI font'
end
local function eventBaseline(key)
 local def=M.byID[chosen]
 if not def then return end
 local cfg=M.Config()
 local setting=cfg.events[chosen]or{}
 local area=M.Area(cfg,M.Destination(cfg,setting.area,def.area))
 if not area then return end
 local crit=M.EventSticky(def,setting)
 if key=='message'then return inherited('Default message',def.message or 'Automatic message format')end
 if key=='color'then return inherited('Default event color',def.color)end
 if key=='sticky'then return inherited('Default animation',M.EventSticky(def)and area.stickyStyle or area.style)end
 if key=='sound'then return inherited('Default sound',def.sound or 'None')end
 if key=='hideIcon'then return inherited('Area icons',M.CanShowIcon(cfg,area,def,true))end
 if key=='iconOnly'then return inherited('Area icon-only mode',area.iconOnly==true)end
 if key=='iconScale'then return inherited('Area icon size',M.IconScale(cfg,area,defaultAppearance),nil,'%')end
 local size,opacity,font,outline=M.TextAppearance(cfg,area,crit,def)
 local sizeLabel=def.sizeScale and 'Default event size' or 'Area font size'
 if key=='font'then return inherited('Area font',fontName(font))end
 if key=='size'then return inherited(sizeLabel,size)end
 if key=='opacity'then return inherited('Area opacity',opacity,nil,'%')end
 if key=='outline'then return inherited('Area outline',outline,outlineNames)end
 if key=='overrideAppearance'then
  return inherited('Area font',fontName(font))..'\n'..inherited(sizeLabel,size)..'\n'..inherited('Area opacity',opacity,nil,'%')
 end
end
local function areaBaseline(key,section)
 local cfg=M.Config()
 local area=M.Area(cfg,selected)
 if not area then return end
 if key=='stickyDirection'then return inherited('Normal direction',area.direction)end
 if key=='stickyBehavior'then return inherited('Normal behavior',area.behavior)end
 if key=='stickyAlignment'then return inherited('Normal alignment',M.CenteredStyle(area.style)and'Center'or area.alignment)end
 if key=='iconScale'then return inherited('Shared icon size',cfg.iconScale,nil,'%')end
 if key=='overrideAppearance'then
  return inherited('Shared normal size',cfg.normalSize)..'\n'..inherited('Shared critical size',cfg.criticalSize)
   ..'\n'..inherited('Shared opacity',cfg.opacity,nil,'%')
 end
 local fallback=C.Copy(area);fallback[key]=nil
 local size,opacity,font,outline=M.TextAppearance(cfg,fallback,section=='criticalText',defaultAppearance)
 if key=='font'or key=='normalFont'or key=='criticalFont'then return inherited('Inherited font',fontName(font))end
 if key=='normalSize'or key=='criticalSize'then return inherited('Inherited font size',size)end
 if key=='normalOpacity'or key=='criticalOpacity'then return inherited('Inherited opacity',opacity,nil,'%')end
 if key=='outline'then return inherited('Inherited outline',outline,outlineNames)end
end
local eventSections={event=true,eventIconOnly=true,eventOverrides=true,textOnlyOverrides=true}
local areaSections={inherit=true,sharedText=true,normalText=true,criticalText=true,criticalMotion=true,iconStyle=true}
local function showFields(panel,which,defs,prefix,eventDefault,grid,startY)
 local section=panel.form[which]
 if not section then section={};panel.form[which]=section end
 local y=startY or -3
 for i,d in ipairs(defs)do
  local row=section[i]
  local key=prefix..d[1]
  local default=d[1]=='color'and eventDefault or d[4]
  if d[1]=='sticky' and eventSections[which] and M.byID[chosen] then default=M.byID[chosen].sticky or default end
  if not row then
   local f={key=key,label=d[2],type=d[3],default=default}
   if eventSections[which]and d[1]~='enabled'then f.override=function()return eventBaseline(d[1])end
   elseif areaSections[which]and (d[1]~='fade'and d[1]~='stickyFade'and d[1]~='iconSide')then
    f.override=function()return areaBaseline(d[1],which)end
   end
   if d[3]=='range'then f.min,f.max,f.step=d[5],d[6],d[7];f.stableDrag=true end
   if d[3]=='toggle'then f.tooltip=d[5]end
   if d[1]=='height'then
    f.sliderMap=heightSlider
    f.tooltip='Drag the slider for fine control from 12 to 50, or type an exact height.'
   end
   if d[3]=='select'then
    if d[4]==0 then f.options={[0]='Inherit','None','Outline','Thick outline'}
    else
     f.options=styleOptions(d[5])
     if d[4]==''or d[1]=='stickyAlignment'then f.options['']='Inherit'end
    end
   end
   if d[1]=='stickyAlignment'then
    f.tooltip='Critical messages default to the center. Inherit uses the Normal animation’s alignment. Quick Fade always uses the center.'
   elseif d[1]=='alignment'then
    f.tooltip='Aligns messages within the scroll area. Straight and Quick Fade always use the center.'
   end
   if d[1]=='damageIcons'then f.tooltip='Shows icons for damage hits, damage shields and periodic damage in this area.'
   elseif d[1]=='healingIcons'then f.tooltip='Shows icons for direct heals and heals over time in this area.'
   elseif d[1]=='otherIcons'then f.tooltip='Shows icons for buffs, cooldowns, interrupts and other events. Missed-hit outcomes such as dodge and parry use text.'
   elseif d[1]=='iconOnly'then
    f.tooltip=which=='eventIconOnly'and'Hide this event’s text. Its icon follows the icon settings for its scroll area. A configured sound still plays.'
     or'Hide text for every event in this area. Only eligible icons appear. Configured sounds still play.'
   elseif d[1]=='icons'then f.tooltip='Enables icons for this area. Shared appearance and individual event settings also control which icons appear.'
   elseif d[1]=='size'then f.tooltip='Sets the size for this event’s text. At 0, it uses Normal size or Critical size for sticky events. Icon-only events hide the text.'
   elseif grid and (d[1]=='iconScale'or d[1]=='normalOpacity'or d[1]=='criticalOpacity')then
    f.tooltip='Use 0 to inherit the shared setting.'
   end
   if d[1]=='icon'then f.spellIcon=true end
   if which=='budgets'and d[1]=='cost'then
    f.tooltip='Enter the cost shown by your client if automatic detection is inaccurate. The alert uses the spell’s resource type, or mana if the client cannot report it.'
   elseif which=='budgets'and d[1]=='threshold'then
    f.tooltip='Alerts once at this count. Recover enough resource for another cast to rearm it.'
   end
   if which=='event'and d[1]=='color'then
    f.tooltip='Base color of this combat message. School, class, and extra-label colors can tint parts of it.'
   elseif which=='trailers'and d[1]=='text'then
    f.tooltip='%a inserts the amount or hit count. %c inserts the number of critical hits in a merged message.'
   end
   if d[1]=='name'then f.maxLetters=55;f.validate=function(value)
    local name=value:match('^%s*(.-)%s*$')
    if name==''then return nil,'Enter a name.'end
    return name
   end end
   if d[1]=='rules'or d[1]=='exceptions'then
    f.maxLetters=2048
    f.tooltip=d[1]=='rules'and'SPELL_AURA_APPLIED {skillID eq 10060; recipientAffiliation eq player}. Separate alternative events with braces.'
     or'Use field operator value. Separate exceptions with a semicolon. An exception suppresses the notification.'
    f.validate=function(value)
     local tr=M.Config().triggers[chosen]
     local trial=C.Copy(tr);trial[d[1]]=value
     local parsed,message=M.ParseTrigger(trial)
     if not parsed then return nil,message end
     return value
    end
   end
   row=U.Field(panel,id,f);section[i]=row
   if d[1]=='sound'and effects then
    row.input:SetWidth(216)
    row.soundPicker=U.Button(row,'Choose sound',104,function(anchor)
     local key=row.field.key
     local sound=U.Get(id,key,'')
     E.ResourceChoiceMenu(anchor,effects.SoundChoices,effects.SoundIDs[sound],function(index)
      U.Set(id,key,effects.SoundKeys[index]);row.refresh();effects.PlaySound(index)
     end)
    end)
    row.soundPicker:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-20)
    U.Tip(row.soundPicker,'Choose and preview a built-in sound. You can also enter a shared media name or file path.')
   end
  else row.field.key=key;row.field.default=default end
  if grid then
   local n=i-1
   compactRow(row,grid.width)
   placeRow(row,panel,grid.x+n%grid.columns*(grid.width+grid.gap),grid.y-math.floor(n/grid.columns)*24)
  else placeRow(row,panel,3,y)end
  row.refresh();y=y-row.layoutHeight
 end
 return grid and grid.y-math.ceil(#defs/grid.columns)*24 or -y+4
end
local headings={}
local function areaHeading(key,title,x,y)
 local label=headings[key]
 if not label then
  label=U.Text(editor.body,title,x,y,12,250);label:SetHeight(16)
  label:SetTextColor(.94,.80,.47,1);headings[key]=label
 end
 placeRow(label,editor.body,x,y)
end
local function showPowerGainFields(size)
 local y=-size-4
 local left,right=4,178
 areaHeading('abilityGains','From abilities',left,y)
 areaHeading('naturalGains','Natural gains',right,y)
 showFields(editor.body,'abilityGains',abilityGainFields,'',nil,{x=left,y=y-19,columns=1,width=160,gap=0})
 local bottom=showFields(editor.body,'naturalGains',naturalGainFields,'',nil,{x=right,y=y-19,columns=1,width=160,gap=0})
 bottom=showFields(editor.body,'powerGainOptions',powerGainFields,'',nil,{x=left,y=bottom-5,columns=2,width=160,gap=14})
 return -bottom+4
end
local function showAreaFields(area)
 local prefix='areas.'..selected..'.'
 local left,right=4,318
 local function fields(key,defs,x,y,columns,width,gap)
  return showFields(editor.body,key,defs,prefix,nil,{x=x,y=y,columns=columns,width=width,gap=gap})
 end
 areaHeading('area','Area settings',left,-3)
 local y=fields('area',areaFields,left,-22,2,300,14)-4
 areaHeading('icons','Icons',left,y)
 local toggles=area.icons and iconToggles or iconSwitch
 y=fields('iconToggles',toggles,left,y-18,4,144,13)-4
 areaHeading('normal','Normal',left,y)
 areaHeading('critical','Critical',right,y)
 fields('normal',normalFields,left,y-18,1,300,0)
 y=fields('critical',criticalFields,right,y-18,1,300,0)-4
 placeRow(editor.advanced,editor.body,left,y)
 editor.advanced:SetText(editor.showAdvanced and 'Advanced layout  −'or'Advanced layout  +')
 y=fields('inherit',inheritFields,right,y,1,300,0)-5
 if editor.showAdvanced then
  areaHeading('position','Position',left,y)
  areaHeading('spacing','Spacing and backdrop',right,y)
  fields('position',positionFields,left,y-18,1,300,0)
  y=fields('spacing',spacingFields,right,y-18,1,300,0)-4
  if area.icons then y=fields('iconStyle',iconFields,left,y,2,300,14)-4 end
  areaHeading('normalMotion','Normal animation details',left,y)
  areaHeading('criticalMotion','Critical animation details',right,y)
  fields('normalMotion',normalMotion,left,y-18,1,300,0)
  y=fields('criticalMotion',criticalMotion,right,y-18,1,300,0)-4
 end
 if area.overrideAppearance then
  areaHeading('sharedText','Area text overrides',left,y)
  y=fields('sharedText',sharedText,left,y-18,2,300,14)-4
  areaHeading('normalText','Normal text',left,y)
  areaHeading('criticalText','Critical text',right,y)
  fields('normalText',normalText,left,y-18,1,300,0)
  y=fields('criticalText',criticalText,right,y-18,1,300,0)
 end
 return -y+3
end
local function hideStale(rows)
 for _,row in pairs(rows)do
  if row.layoutStamp~=editor.layoutStamp and row:IsShown()then row:Hide()end
 end
end
local function menu(anchor,values,current,callback)
 if E.ResourceChoiceMenu then E.ResourceChoiceMenu(anchor,values,current,callback)end
end
local function areaOptions(cfg)
 local result={}
 for _,key in ipairs(cfg.order)do result[#result+1]={label=cfg.areas[key].name,value=key}end
 return result
end
local function selectArea(key)
 selected=key;chosen=nil;mode='areas'
 M.OpenEditor('areas',key)
end
local function confirm(title,callback)
 if not StaticPopupDialogs or not StaticPopup_Show then return false end
 local key='STORM_UI_COMBAT_TEXT_CONFIRM'
 StaticPopupDialogs[key]={text='%s',button1=YES or'Yes',button2=NO or'No',timeout=0,whileDead=true,hideOnEscape=true,
  OnAccept=callback}
 StaticPopup_Show(key,title);return true
end
local function addNew()
 local cfg=M.Config()
 local key=M.AddArea('Scroll area '..((cfg.sequence or 0)+1))
 selectArea(key);apply()
end
local function duplicate()
 if not selected then return end
 local a=M.Area(M.Config(),selected)
 if a then local id=M.AddArea(a.name..' copy',selected);selectArea(id);apply()end
end
local function remove()
 local cfg=M.Config()
 local key=selected
 if not key or #cfg.order<2 then return end
 confirm('Delete '..cfg.areas[key].name..'?',function()
  if M.DeleteArea(key)then selectArea(M.Config().order[1]);apply()end
 end)
end
local function scrollHeight(size)
 local height=math.max(1,size)
 if editor.body:GetHeight()~=height then editor.body:SetHeight(height)end
 local max=math.max(0,size-editor.scroll:GetHeight())
 if editor.scroll:GetVerticalScroll()>max then editor.scroll:SetVerticalScroll(max)end
end
local function eventDestination(cfg,row)
 local override=cfg.events[row.id]
 return M.Destination(cfg,override and override.area,row.area)
end
local function matches(query,label,key)
 local lower=label:lower()
 return query==''or lower:find(query,1,true)or key:lower():find(query,1,true)
end
local function eventList(cfg)
 local query=(editor.search:GetText()or''):lower()
 local results=editor.results;wipe(results)
 for _,row in ipairs(M.catalog)do
  local dest=eventDestination(cfg,row)
  if (editor.allEvents or dest==selected)and matches(query,row.label,row.id)then results[#results+1]=row end
 end
 local limit=11
 local first=math.max(0,math.min(editor.eventOffset or 0,#results-limit))
 editor.eventOffset=first
 local count=math.min(limit,#results-first)
 for n=1,count do
   local row=results[first+n]
   local dest=eventDestination(cfg,row)
   local widget=editor.entries[n]
   if not widget then
    local f=CreateFrame('Frame',nil,editor.body);f:SetSize(340,25)
    f.check=U.Check(f);f.check:SetPoint('LEFT')
    f.label=U.Text(f,'',23,-5,10,248);f.label:SetHeight(18)
    f.edit=U.IconButton(f,'Edit event','settings',function()
     chosen=f.event.id;mode='event';editor.scroll:SetVerticalScroll(0);refresh()
    end)
    f.edit:SetPoint('RIGHT')
    local swatch=CreateFrame('Button',nil,f);f.color=swatch
    swatch:SetSize(22,20);swatch:SetPoint('RIGHT',f.edit,'LEFT',-5,0)
    swatch:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1})
    swatch:SetBackdropBorderColor(.75,.69,.57,1)
    swatch:RegisterForClicks('LeftButtonUp','RightButtonUp')
    swatch:SetScript('OnClick',function(_,button)
     local event=f.event
     local key='events.'..event.id..'.color'
     if button=='RightButton'then U.Set(id,key,nil);refresh();return end
     U.OpenColor(id,{key=key,default=event.color,getDefault=function()return event.color end,rgbOnly=true},refresh)
    end)
    U.Tip(swatch,'Choose this event’s text color. Right-click restores its default.')
    f.check:SetScript('OnClick',function(self)
     local prefs=M.Config();local v=prefs.events[f.event.id]or {};prefs.events[f.event.id]=v
     v.enabled=not not self:GetChecked()
     if v.enabled then v.area=selected end
     apply()
    end)
    widget=f;editor.entries[n]=f
   end
   widget.event=row
   local setting=cfg.events[row.id]
   local isOn=setting and setting.enabled
   if isOn==nil then isOn=row.enabled end
   widget.check:SetChecked(isOn and dest==selected)
   widget.label:SetText(row.label)
   widget.color:SetBackdropColor(C.Color(setting and setting.color or row.color))
   placeRow(widget,editor.body,5,-2-(n-1)*25)
 end
 if count==0 then editor.empty:SetText('No matching events. Choose All areas to route another event here.');editor.empty:Show()end
 editor.eventCount:SetText(count>0 and ('%d–%d of %d'):format(first+1,first+count,#results)or'')
 return 280
end
local function dataOptions(tableData)
 local result={}
 for k,record in pairs(tableData)do
  local label=record.name or k
  if tonumber(k)then label=(GetSpellInfo and GetSpellInfo(tonumber(k))or k)..'  '..k end
  result[#result+1]={label=label,value=k}
 end
 table.sort(result,function(a,b)return a.label<b.label end)
 return result
end
local function selectFilter(key)chosen=key;editor.scroll:SetVerticalScroll(0);refresh()end
local function picker(anchor)
 if not E.ShowSpellSearch then return end
 E.ShowSpellSearch(anchor,function(spell)
  local k=tostring(spell);local s=M.Config();s.spells[k]=s.spells[k]or{};selectFilter(k)
 end)
end
local function budgetOptions(cfg)
 local list={}
 for key,entry in pairs(cfg.castBudgets)do
  local spell=tonumber(entry.spell)
  local rank=spell and GetSpellInfo and select(2,GetSpellInfo(spell))
  local label=M.CastBudgetName(entry)
  if rank and rank~=''then label=label..' ('..rank..')'end
  list[#list+1]={label=label,value=key}
 end
 table.sort(list,function(a,b)if a.label==b.label then return a.value<b.value end;return a.label<b.label end)
 return list
end
local function budgetPicker(anchor)
 if not E.ShowSpellSearch then return end
 E.ShowSpellSearch(anchor,function(spell)
  local cfg=M.Config()
  for key,entry in pairs(cfg.castBudgets)do
   if tonumber(entry.spell)==spell then selectFilter(key);return end
  end
  local index=1
  while cfg.castBudgets['cast'..index]do index=index+1 end
  chosen='cast'..index
  cfg.castBudgets[chosen]={spell=tostring(spell)}
  if not cfg.events[M.castBudgetID]then cfg.events[M.castBudgetID]={enabled=true}end
  editor.scroll:SetVerticalScroll(0)
  apply()
 end)
end
local function newTrigger(name,rules,spell)
 local cfg=M.Config();local i=1
 while cfg.triggers['custom'..i]do i=i+1 end
 chosen='custom'..i
 cfg.triggers[chosen]={name=name or 'Trigger '..i,area=selected,rules=rules,icon=spell and tostring(spell),
  message=spell and'%s'or name,sticky=true,disabled=true}
 apply()
end
local triggerTemplates={{label='Aura gained',value='aura'},{label='Cooldown ready',value='ready'},
 {label='Low health',value='health'},{label='Low mana',value='mana'}}
local function chooseTrigger(anchor)
 menu(anchor,triggerTemplates,nil,function(kind)
  if (kind=='aura'or kind=='ready')and E.ShowSpellSearch then
   E.ShowSpellSearch(anchor,function(spell)
    local name=GetSpellInfo(spell)
    local event=kind=='aura'and 'SPELL_AURA_APPLIED'or 'SKILL_COOLDOWN'
    local test=kind=='aura'and 'skillID eq '..spell..'; recipientAffiliation eq player'or 'skillName eq '..(name or tostring(spell))
    newTrigger(name,event..' {'..test..'}',spell)
   end)
  elseif kind=='health'then newTrigger('Low health','UNIT_HEALTH {unitID eq player; threshold lt 20}')
  else newTrigger('Low mana','UNIT_MANA {unitID eq player; threshold lt 15}')end
 end)
end
local function sizeEditor(contentHeight)
 local w=editor.frame
 local wide=mode=='areas'
 local wSize,hSize=width,height
 if wide then
  if contentHeight then editor.areaHeight=math.max(390,math.min(appearanceHeight,contentHeight+119))end
  wSize,hSize=appearanceWidth,editor.areaHeight or 410
 end
 local requested=E.GetConfigScale and E.GetConfigScale()or 1
 local scale=math.min(requested,UIParent:GetWidth()/(wSize+16),UIParent:GetHeight()/(hSize+16))
 if editor.scale~=scale then w:SetScale(scale);editor.scale=scale end
 if w:GetWidth()~=wSize or w:GetHeight()~=hSize then w:SetSize(wSize,hSize)end
 if editor.wide==wide then return end
 editor.wide=wide
 editor.body:SetWidth(wide and 619 or 350)
 editor.scroll:ClearAllPoints()
 editor.scroll:SetPoint('TOPLEFT',w,'TOPLEFT',9,wide and -74 or -101)
 editor.scroll:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',-12,43)
end
function M.RefreshEditor()
 local w=editor.frame
 if not w or not w:IsShown()then return end
 sizeEditor()
 local cfg=M.Config()
 selected=cfg.areas[selected or'']and selected or cfg.order[1]
 local a=M.Area(cfg,selected)
 if not a then return end
 local context=mode=='areas'or mode=='events'or mode=='event'
 highlightMover(context and M.unlocked and movers[selected]or nil)
 local title=context and a.name or mode=='filters'and'Spell filters'or mode=='triggers'and'Custom triggers'
  or mode=='budgets'and'Casts remaining'or 'Colors and messages'
 editor.title:SetText(title)
 E.PaintMover(w,editor.title,id)
 local isEvents=mode=='events'
 shown(editor.area,context)
 shown(editor.appearance,context)
 shown(editor.events,context)
 paintTab(editor.appearance,mode=='areas')
 paintTab(editor.events,isEvents or mode=='event')
 shown(editor.search,isEvents);shown(editor.all,isEvents)
 shown(editor.eventCount,isEvents)
 local editBudget=mode=='event'and chosen==M.castBudgetID
 shown(editor.add,mode=='areas'or mode=='triggers'or mode=='filters'or mode=='budgets'or editBudget)
 editor.add:SetText(mode=='filters'and'Search spells'or mode=='budgets'and'Add spell'or editBudget and'Edit spells'or'Add')
 shown(editor.copy,mode=='areas')
 shown(editor.remove,mode=='areas'or mode=='triggers'or mode=='filters'or (mode=='budgets'and chosen~=nil))
 shown(editor.sample,context or (mode=='budgets'and chosen~=nil))
 shown(editor.choose,not context)
 shown(editor.back,mode=='event')
 shown(editor.route,mode=='event'or mode=='triggers')
 shown(editor.formatHelp,mode=='format')
 shown(editor.advanced,mode=='areas')
 editor.empty:Hide()
 editor.layoutStamp=(editor.layoutStamp or 0)+1
 local size
 if mode=='areas'then
  size=showAreaFields(a)
 elseif mode=='events'then size=eventList(cfg)
 elseif mode=='event'and chosen and M.byID[chosen]then
  local row=M.byID[chosen]
  editor.title:SetText(row.label)
  local prefix='events.'..chosen..'.'
  size=showFields(editor.body,'event',eventFields,prefix,row.color)
  local toggle=editor.body.form.event[1];toggle.field.default=row.enabled;toggle.refresh()
  local custom=M.EventOverridesEnabled(cfg.events[chosen])
  local override=editor.body.form.event[3];override.field.default=custom;override.refresh()
  if not row.hideIcon then size=showFields(editor.body,'eventIconOnly',eventIconOnly,prefix,nil,nil,-size+2)end
  if chosen==powerGainID then size=showPowerGainFields(size)end
  if custom then
   local group=row.hideIcon and 'textOnlyOverrides'or'eventOverrides'
   local fields=row.hideIcon and textOnlyOverrides or eventOverrides
   size=showFields(editor.body,group,fields,prefix,nil,nil,-size+2)
  end
  editor.route:SetText(cfg.areas[eventDestination(cfg,row)].name)
 elseif mode=='filters'and chosen and cfg.spells[chosen]then
  size=showFields(editor.body,'filters',filterFields,'spells.'..chosen..'.')
 elseif mode=='triggers'and chosen and cfg.triggers[chosen]then
  local tr=cfg.triggers[chosen]
  size=showFields(editor.body,'triggers',triggerFields,'triggers.'..chosen..'.')
  local route=M.Destination(cfg,tr.area,'ready');editor.route:SetText(cfg.areas[route].name)
 elseif mode=='budgets'and chosen and cfg.castBudgets[chosen]then
  size=showFields(editor.body,'budgets',budgetFields,'castBudgets.'..chosen..'.')
 elseif mode=='format'then
  local p=editor.formatKey or'overheal'
  local help
  if M.trailerDefaults[p]then
   size=showFields(editor.body,'trailers',{{'text','Label','text',M.trailerDefaults[p]},{'color','Text color','color',{.8,.8,.8}}},'trailers.'..p..'.')
   local setting=p=='overheal'and'Show overheal'or p=='overkill'and'Show overkill'
    or p=='merge'and'Show merged normal and critical hit counts'or'Show partial effects'
   help='Colors the extra label when “'..setting..'” is enabled and the effect occurs.'
  else
   local group,key=p:match('^(%a+):(.+)$')
   local base=group=='school'and M.schools[tonumber(key)]
   base=base and base[3] or RAID_CLASS_COLORS and RAID_CLASS_COLORS[key]or{1,1,1}
   size=showFields(editor.body,'colors',{{key,'Text color','color',base}},group..'.')
   help=group=='school'and'Colors the damage number when “Color damage by school” is enabled.'
    or'Colors the player name when it is shown and “Color player names by class” is enabled.'
  end
  editor.formatHelp:ClearAllPoints();editor.formatHelp:SetPoint('TOPLEFT',editor.body,'TOPLEFT',9,-size-5)
  editor.formatHelp:SetText(help);size=size+37
  editor.choose:SetText(editor.formatLabel or'Overheal')
 else
  editor.empty:SetText(mode=='triggers'and'Add or select a trigger.'
   or mode=='budgets'and'Add a spell to set its alert.'or'Select a spell to adjust its filters.')
  editor.empty:Show();size=36
 end
 editor.area:SetText(a.name)
 if mode=='budgets'then
  local entry=chosen and cfg.castBudgets[chosen]
  editor.choose:SetText(entry and M.CastBudgetName(entry)or'Select a spell')
 elseif mode~='format'then editor.choose:SetText(chosen or(mode=='filters'and'Select a spell'or'Select a trigger'))end
 hideStale(editor.entries);hideStale(editor.body.controls);hideStale(headings)
 sizeEditor(size)
 scrollHeight(size or 36)
end
local function build()
 local w=CreateFrame('Frame','StormUICombatTextEditor',UIParent)
 editor.frame=w;editor.entries={};editor.results={};w.uiPopupBounds=true
 w:SetSize(width,height);w:SetFrameStrata('FULLSCREEN_DIALOG');w:SetFrameLevel(65)
 C.SetPanelAppearance(w,'window')
 editor.title=U.Text(w,'',12,-10,16,243);editor.title:SetHeight(23)
 if E.ConfigReturnButton then
  w.openSettings=E.ConfigReturnButton(w,function()
   local section=mode=='format'and'combat_messages'or(mode=='filters'or mode=='triggers')and'combat_filters'
    or (mode=='event'and chosen==powerGainID)and'combat_notifications'or'combat_appearance'
   return 'combatText',section
  end)
  w.openSettings:SetPoint('TOPRIGHT',w,'TOPRIGHT',-28,-7)
 end
 w:SetScript('OnHide',function(self)
  highlightMover(nil)
  editor.search:ClearFocus()
 end)
 local function change(view)
  if view==mode then return end
  mode=view;chosen=nil;editor.scroll:SetVerticalScroll(0);refresh()
 end
 editor.appearance=areaTab(w,'Appearance',102,function()change('areas')end)
 editor.appearance:SetPoint('TOPLEFT',w,'TOPLEFT',10,-39)
 editor.events=areaTab(w,'Events',67,function()change('events')end)
 editor.events:SetPoint('LEFT',editor.appearance,'RIGHT',4,0)
 editor.area=U.Dropdown(w,'',168,function(btn)menu(btn,areaOptions(M.Config()),selected,selectArea)end)
 editor.area:SetPoint('LEFT',editor.events,'RIGHT',12,0)
 editor.back=U.Button(w,'Back to events',112,function()change('events')end);editor.back:SetPoint('TOPLEFT',w,'TOPLEFT',10,-68)
 editor.search=U.EditBox(w,218,23);editor.search:SetPoint('TOPLEFT',w,'TOPLEFT',10,-68)
 U.Tip(editor.search,'Search combat events by name.')
 editor.search:SetScript('OnTextChanged',function()if mode=='events'then editor.eventOffset=0;refresh()end end)
 editor.search:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 editor.all=U.Button(w,'All areas',96,function(self)
  editor.allEvents=not editor.allEvents;self:SetText(editor.allEvents and'This area'or'All areas');refresh()
 end);editor.all:SetPoint('LEFT',editor.search,'RIGHT',5,0)
 editor.choose=U.Dropdown(w,'',210,function(btn)
  local cfg=M.Config();local list
  if mode=='format'then
   list={}
   for _,v in ipairs(M.trailerEntries)do list[#list+1]={value=v[1],label=v[2]}end
   for _,v in ipairs(M.schoolEntries)do list[#list+1]={value='school:'..v[1],label=v[2]}end
   for class in pairs(RAID_CLASS_COLORS or{})do list[#list+1]={value='classes:'..class,label=class}end
   menu(btn,list,editor.formatKey,function(key)
    editor.formatKey=key
    for _,v in ipairs(list)do if v.value==key then editor.formatLabel=v.label;break end end
    refresh()
   end);return
  end
  if mode=='budgets'then list=budgetOptions(cfg)
  else list=dataOptions(mode=='filters'and cfg.spells or cfg.triggers)end
  menu(btn,list,chosen,selectFilter)
 end)
 editor.choose:SetPoint('TOPLEFT',w,'TOPLEFT',10,-39)
 editor.route=U.Dropdown(w,'',150,function(btn)
  local cfg=M.Config()
  menu(btn,areaOptions(cfg),nil,function(key)
   if mode=='triggers'then cfg.triggers[chosen].area=key
   else cfg.events[chosen]=cfg.events[chosen]or{};cfg.events[chosen].area=key end
   apply()
  end)
 end);editor.route:SetPoint('TOPRIGHT',w,'TOPRIGHT',-12,-68)
 editor.add=U.Button(w,'Add',100,function(self)
  if mode=='filters'then picker(self)
  elseif mode=='triggers'then chooseTrigger(self)
  elseif mode=='budgets'then budgetPicker(self)
  elseif mode=='event'and chosen==M.castBudgetID then M.EditCastBudgets()
  else addNew()end
 end);editor.add:SetPoint('BOTTOMLEFT',w,'BOTTOMLEFT',10,9)
 editor.copy=U.Button(w,'Duplicate',82,duplicate);editor.copy:SetPoint('LEFT',editor.add,'RIGHT',4,0)
 editor.remove=U.Button(w,'Delete',72,function()
  if mode=='areas'then remove()
  elseif chosen then
   local key,group=chosen,mode=='filters'and'spells'or mode=='budgets'and'castBudgets'or'triggers'
   confirm('Delete this setting?',function()
    local cfg=M.Config()
    cfg[group][key]=nil;chosen=nil
    if group=='castBudgets'then local first=budgetOptions(cfg)[1];chosen=first and first.value end
    apply()
   end)
  end
 end);editor.remove:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',-10,9)
 editor.sample=U.Button(w,'Sample',70,function()
  local ok
  if mode=='budgets'then ok=M.PreviewEvent(M.castBudgetID,nil,false,M.Config().castBudgets[chosen])
  else ok=M.SampleArea(selected,mode=='event'and chosen or nil)end
  if not ok then
   E.Print('No visible sample. Check the icon settings for this scroll area.')
  end
 end);editor.sample:SetPoint('RIGHT',editor.remove,'LEFT',-4,0)
 editor.eventCount=U.Text(w,'',10,0,9,165)
 editor.eventCount:ClearAllPoints();editor.eventCount:SetPoint('BOTTOMLEFT',w,'BOTTOMLEFT',12,11)
 editor.scroll=CreateFrame('ScrollFrame',nil,w)
 editor.scroll:SetPoint('TOPLEFT',w,'TOPLEFT',9,-101);editor.scroll:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',-12,43)
 editor.scroll:EnableMouseWheel(true)
 editor.scroll:SetScript('OnMouseWheel',function(self,delta)
  if mode=='events'then editor.eventOffset=(editor.eventOffset or 0)-delta*3;refresh();return end
  self:SetVerticalScroll(math.max(0,math.min(editor.body:GetHeight()-self:GetHeight(),self:GetVerticalScroll()-delta*48)))
 end)
 local body=CreateFrame('Frame',nil,editor.scroll);body:SetSize(350,1);body.controls={};body.form={}
 editor.body=body;editor.scroll:SetScrollChild(body)
 editor.advanced=U.Button(body,'Advanced layout  +',140,function()
  editor.showAdvanced=not editor.showAdvanced;refresh()
 end)
 editor.empty=U.Text(body,'',8,-6,10,328);editor.empty:SetHeight(46)
 editor.formatHelp=U.Text(body,'',9,-6,10,328);editor.formatHelp:SetHeight(32)
 C.ConfigureArrangementPanel(w)
 return w
end
function M.OpenEditor(which,key,anchor)
 if InCombatLockdown()then return false,'Edit scroll areas outside combat.'end
 if not M.Config().enabled then return false,'Enable Combat Text first.'end
 mode=which or'areas';if key then selected=key end
 local w=editor.frame or build()
 sizeEditor()
 if E.configWindow then w:SetFrameLevel(math.max(65,E.configWindow:GetFrameLevel()+35))end
 if not w.userPlaced then
  w:ClearAllPoints()
  local left,right,top
  if anchor and E.FrameRectInUI then
   local _
   left,right,_,top=E.FrameRectInUI(anchor)
  end
  if left and right and top then
   local scale=editor.scale
   local screenLeft=UIParent.GetLeft and UIParent:GetLeft()or 0
   local screenBottom=UIParent.GetBottom and UIParent:GetBottom()or 0
   local screenRight=screenLeft+UIParent:GetWidth()
   local screenTop=screenBottom+UIParent:GetHeight()
   local panelWidth,panelHeight=w:GetWidth()*scale,w:GetHeight()*scale
   local x=right+12
   if x+panelWidth>screenRight and left-screenLeft>screenRight-right then x=left-12-panelWidth end
   x=math.max(screenLeft,math.min(screenRight-panelWidth,x))
   local y=math.max(screenBottom+panelHeight,math.min(screenTop,top))
   w:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',(x-screenLeft)/scale,(y-screenBottom)/scale)
  else w:SetPoint('CENTER',UIParent,'CENTER',220,0)end
 end
 C.ShowArrangementPanel(w,anchor or (M.unlocked and selected and movers[selected]))
 editor.scroll:SetVerticalScroll(0);refresh()
 return true
end
function M.EditFilters()chosen=nil;return M.OpenEditor('filters')end
function M.EditTriggers()chosen=nil;return M.OpenEditor('triggers')end
function M.EditPowerGain()
 local cfg=M.Config()
 chosen=powerGainID
 return M.OpenEditor('event',eventDestination(cfg,M.byID[chosen]))
end
function M.EditCastBudgets()
 local first=budgetOptions(M.Config())[1]
 chosen=first and first.value
 return M.OpenEditor('budgets')
end
function M.EditFormat()return M.OpenEditor('format')end
local samples={incoming='INCOMING_HEAL',outgoing='OUTGOING_SPELL_DAMAGE',notices='NOTIFICATION_BUFF',ready='NOTIFICATION_COOLDOWN'}
function M.SampleArea(key,event)
 local cfg=M.Config()
 local eventDef=event and M.byID[event]
 if eventDef then key=eventDestination(cfg,eventDef)end
 local area=cfg.areas[key]
 if not area or InCombatLockdown()then return false end
 M.ClearRows(true,key)
 if event then return M.PreviewEvent(event,key)end
 for _,row in ipairs(M.catalog)do
  if not row.crit and eventDestination(cfg,row)==key and M.EventIsEnabled(row.id)and M.CanSampleEvent(row.id,area)then
   return M.PreviewEvent(row.id,key,true)
  end
 end
 return M.PreviewEvent(samples[key]or'NOTIFICATION_BUFF',key,true)
end
function M.Preview(value)
 if value and (InCombatLockdown()or not M.Config().enabled)then return false end
 M.preview=not not value;M.previewNext=0
 M.ClearRows(true)
 if value then M.Wake()end
 return true
end
function M.PulsePreview(now)
 if not M.preview then return false end
 if now>=M.previewNext then
  M.previewNext=now+2.6
  local cfg=M.Config()
  for _,key in ipairs(cfg.order)do
   local area=cfg.areas[key]
   if area and not area.disabled and not area.hidden and not M.HasSample(key)then M.SampleArea(key)end
  end
 end
 return true
end
local function placeMover(f,a)
 local scale=a.scale/100
 f:SetScale(scale);f:SetSize(a.width,a.height);f:ClearAllPoints()
 f:SetPoint('CENTER',UIParent,'CENTER',a.x/scale,a.y/scale)
 f.areaHidden=a.disabled or a.hidden
 f.label:SetText(a.name..(f.areaHidden and'  (hidden)'or''))
 E.PaintMover(f,f.label,id,f.areaHidden)
end
local function mover(key)
 local reused=table.remove(spareMovers)
 if reused then reused.areaID=key;movers[key]=reused;return reused end
 local frame=CreateFrame('Button',nil,UIParent)
 frame.areaID=key
 frame:SetFrameStrata('HIGH');frame:SetClampedToScreen(true);frame:SetMovable(true)
 frame:EnableMouse(true);frame:RegisterForDrag('LeftButton');frame:RegisterForClicks('LeftButtonUp','RightButtonUp')
 frame:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1});frame:SetBackdropColor(.16,.10,.12,.18)
 frame.label=U.Text(frame,'',0,0,12,150);frame.label:ClearAllPoints();frame.label:SetPoint('BOTTOM',frame,'TOP',0,3)
 local resize=CreateFrame('Button',nil,frame);resize:SetSize(14,14);resize:SetPoint('BOTTOMRIGHT')
 frame.gridGrip=resize
 resize:SetNormalTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]]);resize:RegisterForDrag('LeftButton')
 local function resizeAtCursor()
  local drag=frame.resizeDrag
  local x,y=GetCursorPosition()
  local w=math.floor(drag.width+(x-drag.cursorX)/drag.scale+.5)
  local h=math.floor(drag.height+(drag.cursorY-y)/drag.scale+.5)
  w=math.max(bounds.minWidth,math.min(bounds.maxWidth,w))
  h=math.max(bounds.minHeight,math.min(bounds.maxHeight,h))
  if w~=frame:GetWidth()or h~=frame:GetHeight()then frame:SetSize(w,h)end
  return w,h
 end
 resize:SetScript('OnDragStart',function()
  local a=M.Area(M.Config(),frame.areaID)
  if not a or InCombatLockdown()then return end
  if E.SelectLayoutMover then E.SelectLayoutMover(frame)end
  local cursorX,cursorY=GetCursorPosition()
  local scale=frame:GetEffectiveScale()
  local factor=scale/UIParent:GetEffectiveScale()
  local width,height=frame:GetWidth(),frame:GetHeight()
  local x,y=a.x,a.y
  local cx,cy=frame:GetCenter()
  local px,py=UIParent:GetCenter()
  if cx and px then x,y=cx*factor-px,cy*factor-py end
  frame.resizeDrag={cursorX=cursorX,cursorY=cursorY,scale=scale,factor=factor,width=width,height=height,x=x,y=y}
  frame.dragging='resize'
  frame:ClearAllPoints()
  frame:SetPoint('TOPLEFT',UIParent,'CENTER',x/factor-width/2,y/factor+height/2)
  frame:SetScript('OnUpdate',resizeAtCursor)
 end)
 resize:SetScript('OnDragStop',function()
  local drag=frame.resizeDrag
  if not drag then return end
  frame:SetScript('OnUpdate',nil)
  local w,h=resizeAtCursor()
  frame.dragging=nil;frame.resizeDrag=nil
  local key=frame.areaID
  local a=M.Area(M.Config(),key)
  if not a or InCombatLockdown()then return end
  a.width,a.height=w,h
  a.x=math.floor(drag.x+(w-drag.width)*drag.factor/2+.5)
  a.y=math.floor(drag.y+(drag.height-h)*drag.factor/2+.5)
  M.OpenEditor('areas',key,frame);apply()
  if M.preview then M.Preview(true)end
 end)
 frame:SetScript('OnDragStart',function()
  if InCombatLockdown()then return end
  if E.SelectLayoutMover then E.SelectLayoutMover(frame)end
  frame:StartMoving();frame.dragging='move'
 end)
 local function stop()
  if frame.dragging~='move'then return end
  frame.dragging=nil;frame:StopMovingOrSizing()
  local key=frame.areaID
  local a=key and M.Area(M.Config(),key)
  if not a or InCombatLockdown()then return end
  local cx,cy=frame:GetCenter();local px,py=UIParent:GetCenter()
  if cx then
   local factor=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
   a.x=math.floor(cx*factor-px+.5);a.y=math.floor(cy*factor-py+.5)
  end
  M.OpenEditor('areas',key,frame);apply()
 end
 frame:SetScript('OnDragStop',stop)
 frame:SetScript('OnHide',function()
  if frame.dragging=='move'then frame:StopMovingOrSizing()end
  frame.dragging=nil;frame.resizeDrag=nil;frame:SetScript('OnUpdate',nil)
 end)
 function frame:nudge(dx,dy)
  if not M.unlocked or self.dragging or not self.areaID or not self:IsVisible()or InCombatLockdown()then return end
  local area=M.Area(M.Config(),self.areaID)
  if not area then return end
  local scale=UIParent:GetEffectiveScale()
  area.x,area.y=area.x+dx/scale,area.y+dy/scale
  apply()
  if E.QueueLayoutMoverOrder then E.QueueLayoutMoverOrder()end
 end
 frame:SetScript('OnClick',function(_,button)
  local key=frame.areaID;if not key or InCombatLockdown()then return end
  if E.SelectLayoutMover then E.SelectLayoutMover(frame)end
  if button=='RightButton'then
   local area=M.Area(M.Config(),key)
   if not area then return end
   area.hidden=not area.hidden
   apply()
   if not area.hidden and M.preview then M.SampleArea(key)end
  else M.OpenEditor('areas',key,frame);M.SampleArea(key)end
 end)
 if E.TrackLayoutMover then E.TrackLayoutMover(frame,frame.label,id)end
 movers[key]=frame;return frame
end
function M.SyncEditor()
 local cfg=M.Config()
 for key,f in pairs(movers)do
  if not M.unlocked or not cfg.areas[key]then f:Hide()end
  if not cfg.areas[key]then movers[key]=nil;f.areaID=nil;spareMovers[#spareMovers+1]=f end
 end
 for _,key in ipairs(cfg.order)do
  if M.unlocked then
   local f=movers[key]or mover(key)
   if not f.dragging then placeMover(f,cfg.areas[key])end
   if not f:IsShown()then f:Show()end
  end
 end
 refresh()
end
function M.SetUnlocked(value,animate)
 if value and (InCombatLockdown()or not M.Config().enabled)then return false,'Unlock Combat Text outside combat.'end
 local wasUnlocked=M.unlocked
 M.unlocked=not not value
 if value then
  M.SyncEditor()
  if animate==false then
   if M.preview then M.Preview(false)end
  elseif not M.preview then M.Preview(true)end
 else
  for _,f in pairs(movers)do f:Hide()end
  if editor.frame then editor.frame:Hide()end
  if wasUnlocked then M.Preview(false)end
 end
 return true
end
end

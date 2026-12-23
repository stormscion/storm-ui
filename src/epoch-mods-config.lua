-- Lazy, original-3.3.5 configuration window for the modular companion.
local E = EpochModsStormscion
if not E then return end
local controls = E.UIControls
local function registerEscape(frame, name)
    if E.CPA and E.CPA.RegisterEscapeWindow then
        E.CPA.RegisterEscapeWindow(frame)
    else
        local menus=UIMenus or UISpecialFrames or {}
        if not UIMenus then UISpecialFrames=menus end
        menus[#menus+1]=name
    end
end
local FONT = [[Interface\AddOns\Iosevka\IosevkaTerm-SemiBold.ttf]]
local HELP_TEXT={.89,.92,.95,1}
local TOGGLE_ICON = [[Interface\Buttons\UI-CheckBox-Check]]
local WHITE = [[Interface\Buttons\WHITE8X8]]
local HELP_BACKDROP={bgFile=WHITE,edgeFile=WHITE,edgeSize=1,
    insets={left=1,right=1,top=1,bottom=1}}
local function setHelpBackdrop(frame)
    if E.CPA and E.CPA.SetPanelAppearance then
        E.CPA.SetPanelAppearance(frame,'popup',1)
        return
    end
    frame:SetBackdrop(HELP_BACKDROP)
    controls.ThemeBackdrop(frame,{.045,.055,.075,1},{.46,.57,.65,1})
end
local function themePanel(frame)
    if frame.stormTrim and not frame.stormTrim.hidden then return end
    if frame.GetBackdropColor and frame.GetBackdropBorderColor then
        controls.ThemeBackdrop(frame,{frame:GetBackdropColor()},{frame:GetBackdropBorderColor()})
    end
end
local WINDOW_WIDTH=935
local ACTION_WIDTH,ACTION_HEIGHT,ACTION_GAP=28,24,5
local SCALE_MIN,SCALE_MAX,SCALE_DEFAULT=50,100,67
local function clampScalePercent(value)
    return math.max(SCALE_MIN,math.min(SCALE_MAX,math.floor(value+.5)))
end
local function validScale(value)
    return value and value==value and math.abs(value)~=math.huge
end
local function compactView()return E.ConfigCompact and E.ConfigCompact()end
function E.ConfigStacked()
    local window=E.configWindow
    if not window or not window.scroll then return false end
    local scale=window.GetScale and window:GetScale() or E.GetConfigScale()
    return window.scroll:GetWidth()*scale<430
end
function E.GetConfigScalePercent()
    local value=tonumber(EpochModsStormscionDB and EpochModsStormscionDB.configScalePercent)
    return validScale(value) and clampScalePercent(value) or SCALE_DEFAULT
end
function E.GetConfigScale()
    -- 100% preserves the old screen-fit scale; the preference affects only
    -- our config frames, never UIParent, FontStrings, or gameplay meters.
    local fit=1
    if UIParent.GetWidth and UIParent.GetHeight then
        fit=math.min(1,math.max(.1,(UIParent:GetWidth()-28)/WINDOW_WIDTH),math.max(.1,(UIParent:GetHeight()-28)/690))
    end
    return fit*E.GetConfigScalePercent()/100
end
function E.ApplyConfigScale()
    local window=E.configWindow
    if window then
        if window.movingConfig then window.pendingScale=true
        else window:SetScale(E.GetConfigScale())end
        if window.RefreshScaleControls then window.RefreshScaleControls()end
        local stacked=E.ConfigStacked()
        local page=window.pages and window.pages[window.selectedTab]
        if window.stacked~=stacked then
            window.stacked=stacked
            if page and page.refresh then page.refresh()end
        end
    end
    if E.ApplyResourceConfigScale then E.ApplyResourceConfigScale()end
    if E.Interface and E.Interface.ApplyActionBarEditorScale then E.Interface.ApplyActionBarEditorScale()end
    local rack=E.GearRack or E.ItemRackIntegration
    if rack and rack.ScaleTrinketEditor then rack.ScaleTrinketEditor()end
    if E.ApplyChoiceMenuScale then E.ApplyChoiceMenuScale()end
    if E.Diagnostics and E.Diagnostics.window then E.Diagnostics.window:SetScale(E.GetConfigScale())end
end
function E.SetConfigScalePercent(value)
    value=tonumber(value);if not validScale(value) then return false end
    EpochModsStormscionDB=EpochModsStormscionDB or{}
    EpochModsStormscionDB.configScalePercent=clampScalePercent(value)
    E.ApplyConfigScale();return true
end
local fontTargets=setmetatable({},{__mode='k'})
local autoButtons=setmetatable({},{__mode='k'})
local function selectedFont()
    if E.GetConfigFont then return E.GetConfigFont().path end
    return E.GetUIFontPath and E.GetUIFontPath()or FONT
end
local function fontSize(size)return E.ConfigFontSize and E.ConfigFontSize(size)or size end
local function labelWidth(region,label)
    local width=region and region.GetStringWidth and region:GetStringWidth()
    return math.ceil(width and width>0 and width or #(label or'')*6)
end
local function fitButton(button)
    button:SetWidth(math.max(54,labelWidth(button:GetFontString(),button:GetText())+26))
end
local function font(region,size,flags,fixedSize)
    if not region then return end
    size,flags=size or 12,flags or''
    local spec=fontTargets[region]
    if not spec then spec={};fontTargets[region]=spec end
    spec.size,spec.flags,spec.fixedSize=size,flags,fixedSize
    region:SetFont(selectedFont(),fixedSize and size or fontSize(size),flags)
end
local function relayoutReadability()
    local f=E.configWindow
    if not f then return end
    local page=f.pages[f.selectedTab]
    if page and page.blocks and #page.blocks>0 then E.ResourceConfigUI.LayoutPage(page)end
    if E.ConfigSearch then E.ConfigSearch.RefreshResults()end
end
function E.RefreshConfigFonts()
    local path=selectedFont()
    for region,spec in pairs(fontTargets)do
        region:SetFont(path,spec.fixedSize and spec.size or fontSize(spec.size),spec.flags)
    end
    for button in pairs(autoButtons)do fitButton(button)end
    local f=E.configWindow
    if f and f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
    if f and f.moduleHint then f.moduleHint:Hide()end
    if E.HideConfigTooltip then E.HideConfigTooltip()end
    relayoutReadability()
    E.RefreshConfigFooter()
end
function E.RefreshConfigContrast()
    controls.RefreshContrast()
    if E.HideConfigTooltip then E.HideConfigTooltip()end
    local f=E.configWindow
    if f and f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
end
function E.RefreshConfigDensity()
    local f=E.configWindow
    if not f then return end
    if f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
    if f.RefreshSidebar then f.RefreshSidebar()end
    if E.LayoutGeneralFocus then E.LayoutGeneralFocus(f.pages[1],f.searchResults and f.searchResults:IsShown())end
    relayoutReadability()
end
function E.RefreshConfigMotion()
    local f=E.configWindow
    if f and f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
    if E.RefreshConfigPreviewMotion then E.RefreshConfigPreviewMotion()end
end
local function trackSearch(parent,widget,label)
    if label then widget.uiLabel=label end
    if not parent.searchGroups then return widget end
    local group=parent.searchCapture
    if not group then
        group=parent.searchOther
        if not group then group={title='Other settings',controls={}};parent.searchOther=group;parent.searchGroups[#parent.searchGroups+1]=group end
    end
    group.controls[#group.controls+1]=widget;return widget
end
local function searchGroup(page,title)
    page.searchGroups=page.searchGroups or{}
    local group={title=title,controls={}};page.searchGroups[#page.searchGroups+1]=group;page.searchCapture=group
end
local function text(parent, value, x, y, size, width)
    local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    t:SetWidth(width or 340)
    t:SetJustifyH("LEFT")
    t:SetJustifyV("TOP")
    font(t, size)
    controls.TextTone(t,'ink')
    t:SetText(value)
    return trackSearch(parent,t,value)
end
local function heading(parent,label,icon,x,y,size)
    local title=text(parent,label,x+(icon and 18 or 0),y,size or 12,686)
    title:SetHeight(18);title:SetJustifyV('MIDDLE');controls.TextTone(title,'accent')
    if icon then
        local art=parent:CreateTexture(nil,'ARTWORK');art:SetSize(13,13)
        art:SetPoint('RIGHT',title,'LEFT',-4,0)
        art:SetTexture('Interface\\Icons\\'..icon);art:SetTexCoord(.08,.92,.08,.92)
        trackSearch(parent,art)
    end
    return title
end
local function divider(parent,anchor,y,inset,alpha)
    local left=parent:CreateTexture(nil,'ARTWORK')
    local right=parent:CreateTexture(nil,'ARTWORK')
    left:SetTexture(WHITE);left:SetHeight(1.5)
    right:SetTexture(WHITE);right:SetHeight(1.5)
    left:SetPoint('LEFT',parent,anchor..'LEFT',inset,y);left:SetPoint('RIGHT',parent,anchor,0,y)
    right:SetPoint('LEFT',parent,anchor,0,y);right:SetPoint('RIGHT',parent,anchor..'RIGHT',-inset,y)
    local r,g,b=.86,.66,.33
    if left.SetGradientAlpha then
        left:SetGradientAlpha('HORIZONTAL',r,g,b,0,r,g,b,alpha)
        right:SetGradientAlpha('HORIZONTAL',r,g,b,alpha,r,g,b,0)
    else
        left:SetVertexColor(r,g,b,alpha*.55);right:SetVertexColor(r,g,b,alpha*.55)
    end
    return left,right
end
local function styleCheckmark(mark)
    mark:SetTexture(TOGGLE_ICON);mark:SetTexCoord(.09,.91,.09,.91)
    mark:SetVertexColor(1,.93,.57,1)
end
local function button(parent, label, width, handler)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetText(label)
    font(b:GetFontString(), 11)
    b:SetHeight(ACTION_HEIGHT)
    if width then b:SetWidth(width)else autoButtons[b]=true;fitButton(b)end
    b:SetScript("OnClick", handler)
    b.uiRole='action'
    return trackSearch(parent,b,label)
end
local actionIcons={
    settings={[[Interface\Icons\INV_Misc_Gear_01]],.06},
    reset={[[Interface\Buttons\UI-RotationLeft-Button-Up]]},
    transfer={[[Interface\Buttons\UI-RotationRight-Button-Up]]},
    left={[[Interface\Buttons\UI-SpellbookIcon-PrevPage-Up]]},
    right={[[Interface\Buttons\UI-SpellbookIcon-NextPage-Up]]},
    up={[[Interface\ChatFrame\UI-ChatIcon-ScrollUp-Up]]},
    down={[[Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up]]},
    remove={[[Interface\Buttons\UI-Panel-MinimizeButton-Up]],.12},
}
local function refreshIconButton(control)
    local disabled=control.iconDisabled
    local shade=disabled and .6 or 1
    control.actionIcon:SetVertexColor(shade,shade,shade,1)
    controls.ThemeColor(control,'SetBackdropBorderColor',{.56,.66,.71,disabled and .55 or 1},
        {.86,.93,.99,disabled and .65 or 1})
end
local function iconButton(parent,label,icon,handler,width,height)
    width,height=width or ACTION_WIDTH,height or ACTION_HEIGHT
    local control=CreateFrame('Button',nil,parent)
    control:SetSize(width,height);controls.StyleField(control)
    local art=control:CreateTexture(nil,'OVERLAY');control.actionIcon=art
    local artSize=math.min(width,height)-6
    local spec=actionIcons[icon]
    local crop=spec[2]or 0
    art:SetTexture(spec[1]);art:SetTexCoord(crop,1-crop,crop,1-crop);art:SetSize(artSize,artSize)
    art:SetPoint('CENTER',control,'CENTER',0,0)
    if art.SetDrawLayer then art:SetDrawLayer('OVERLAY')end
    if control.SetHighlightTexture then
        local hover=control:CreateTexture(nil,'ARTWORK')
        hover:SetTexture(WHITE);hover:SetVertexColor(1,.81,.48,.18)
        hover:SetPoint('TOPLEFT',control,'TOPLEFT',2,-2);hover:SetPoint('BOTTOMRIGHT',control,'BOTTOMRIGHT',-2,2)
        control:SetHighlightTexture(hover)
    end
    local enable,disable=control.Enable,control.Disable
    control.Enable=function(self)enable(self);self.iconDisabled=false;refreshIconButton(self)end
    control.Disable=function(self)disable(self);self.iconDisabled=true;refreshIconButton(self)end
    control:SetScript('OnClick',handler);control.uiRole='action'
    refreshIconButton(control)
    E.ConfigWidgets.tip(control,label)
    return trackSearch(parent,control,label)
end
local function resetButton(parent,label,handler)
    return iconButton(parent,label,'reset',handler)
end
local function typeGlyph(parent,kind,color)
 local g=CreateFrame('Frame',nil,parent);g:SetSize(16,16);g.parts={}
 for i=1,3 do local t=g:CreateTexture(nil,'ARTWORK');g.parts[i]=t end
 g.SetKind=function(self,value,tint)
  self.kind=value
  for i,t in ipairs(self.parts)do
   t:ClearAllPoints();t:SetPoint('CENTER',self,'CENTER',0,value=='segment'and(2-i)*5 or 0)
   t:SetTexture(value=='segment'and[[Interface\AddOns\EpochModsStormscion\Media\Shield\Segment.tga]]or[[Interface\Buttons\WHITE8X8]])
   t:SetSize(value=='segment'and 14 or 16,value=='segment'and 3 or 2)
   t:SetVertexColor(tint and tint[1]or 1,tint and tint[2]or 1,tint and tint[3]or 1,1)
   if value=='segment'or i==1 then t:Show()else t:Hide()end
  end
 end
 g:SetKind(kind,color);return g
end
local function dropdown(parent,label,width,handler)
    local b=CreateFrame('Button',nil,parent);b:SetSize(width,24);b.uiRole='dropdown'
    controls.StyleField(b)
    local hover=b:CreateTexture(nil,'BORDER')
    hover:SetTexture(WHITE);hover:SetVertexColor(.62,.86,1,.13)
    hover:SetPoint('TOPLEFT',b,'TOPLEFT',2,-2);hover:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,2)
    b:SetHighlightTexture(hover)
    local caption=text(b,label or'',8,0,10,width-32);caption:ClearAllPoints()
    caption:SetPoint('TOPLEFT',b,'TOPLEFT',8,0);caption:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-28,0);caption:SetJustifyV('MIDDLE')
    if caption.SetWordWrap then caption:SetWordWrap(false)end
    local arrow=b:CreateTexture(nil,'ARTWORK');arrow:SetTexture('Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up')
    arrow:SetSize(16,16);arrow:SetPoint('RIGHT',b,'RIGHT',-5,0);b.arrow=arrow
    b.GetFontString=function()return caption end
    b.SetText=function(_,value)caption:SetText(value)end
    b.GetText=function()return caption:GetText()end
    b.SetLeadingGlyph=function(self,kind,color)
        if not self.leadingGlyph then self.leadingGlyph=typeGlyph(self,kind,color);self.leadingGlyph:SetPoint('LEFT',self,'LEFT',7,0)end
        self.leadingGlyph:SetKind(kind,color);caption:ClearAllPoints();caption:SetPoint('TOPLEFT',self,'TOPLEFT',28,0);caption:SetPoint('BOTTOMRIGHT',self,'BOTTOMRIGHT',-28,0)
    end
    local enable,disable=b.Enable,b.Disable
    b.Enable=function(self)enable(self);controls.TextTone(caption,'ink');arrow:SetVertexColor(1,1,1,1)end
    b.Disable=function(self)disable(self);controls.TextTone(caption,'muted');arrow:SetVertexColor(1,1,1,.55)end
    b:SetScript('OnClick',handler);return trackSearch(parent,b,label)
end
local choices,choiceCatcher
local popupAnchors=setmetatable({},{__mode='k'})
function E.SetConfigPopupCatcher(popup,dismiss)
 if not popup then
  if choiceCatcher then
   choiceCatcher.popup=nil;choiceCatcher:SetScript('OnMouseDown',nil);choiceCatcher:Hide()
  end
  return
 end
 if not choiceCatcher then
  choiceCatcher=CreateFrame('Frame',nil,UIParent);choiceCatcher:SetAllPoints(UIParent);choiceCatcher:SetFrameStrata('TOOLTIP');choiceCatcher:EnableMouse(true)
 end
 choiceCatcher.popup=popup
 local anchor=popup.anchor
 if anchor and anchor.HookScript and not popupAnchors[anchor]then
  popupAnchors[anchor]=true
  anchor:HookScript('OnHide',function(self)
   local openPopup=choiceCatcher.popup
   if openPopup and openPopup.anchor==self then openPopup:Hide()end
  end)
 end
 if popup.GetFrameLevel and choiceCatcher.SetFrameLevel then choiceCatcher:SetFrameLevel(math.max(0,popup:GetFrameLevel()-1))end
 choiceCatcher:SetScript('OnMouseDown',dismiss);choiceCatcher:Show()
end
local function choiceRow(parent,width)
    local b=CreateFrame('Button',nil,parent);b:SetSize(width,22);b.uiRole='choice'
    local caption=text(b,'',24,0,10,width-30);caption:ClearAllPoints();caption:SetPoint('TOPLEFT',b,'TOPLEFT',24,0);caption:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-6,0);caption:SetJustifyV('MIDDLE')
    if caption.SetWordWrap then caption:SetWordWrap(false)end
    b.GetFontString=function()return caption end
    b.SetText=function(_,value)caption:SetText(value)end
    b.GetText=function()return caption:GetText()end
    b.SetOptionIcon=function(self,option,compact)
        if self.icon then self.icon:Hide()end;if self.glyph then self.glyph:Hide()end
        if option.glyph then
            if not self.glyph then self.glyph=typeGlyph(self,option.glyph,option.color);self.glyph:SetPoint('LEFT',self,'LEFT',24,0)end
            self.glyph:SetKind(option.glyph,option.color);self.glyph:Show()
        elseif option.icon then
            if not self.icon then self.icon=self:CreateTexture(nil,'ARTWORK');self.icon:SetSize(16,16);self.icon:SetPoint('LEFT',self,'LEFT',24,0)end
            self.icon:SetTexture(option.icon);self.icon:SetTexCoord(.08,.92,.08,.92);self.icon:Show()
        end
        local inset=(option.icon or option.glyph)and 46 or (compact and not option.checkbox and not option.checked and 10 or 24)
        caption:ClearAllPoints();caption:SetPoint('TOPLEFT',self,'TOPLEFT',inset,0);caption:SetPoint('BOTTOMRIGHT',self,'BOTTOMRIGHT',-6,0)
    end
    b.mark=b:CreateTexture(nil,'ARTWORK');styleCheckmark(b.mark)
    b.mark:SetSize(14,14);b.mark:SetPoint('LEFT',b,'LEFT',4,0)
    if b.SetHighlightTexture and b.GetHighlightTexture then
        b:SetHighlightTexture('Interface\\Buttons\\WHITE8X8');b:GetHighlightTexture():SetVertexColor(.7,.8,.9,.12)
    end
    return trackSearch(parent,b)
end
local function bounds(frame)
 if not frame.GetLeft or not frame.GetEffectiveScale then return end
 local l,r,t,b=frame:GetLeft(),frame:GetRight(),frame:GetTop(),frame:GetBottom()
 if not l or not r or not t or not b then return end
 local scale=frame:GetEffectiveScale();return l*scale,r*scale,t*scale,b*scale
end
local function popupOwner(anchor)
 local owner=anchor.GetParent and anchor:GetParent()
 while owner do
  if owner.uiPopupBounds then return owner end
  owner=owner.GetParent and owner:GetParent()
 end
 return UIParent
end
function E.PlaceConfigPopup(frame,anchor,width,height)
 local l,r,t,b=bounds(popupOwner(anchor))
 local x,_,at,ab=bounds(anchor)
 frame:ClearAllPoints()
 if not l or not x or not frame.GetEffectiveScale then frame:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',0,-2);return end
 local scale=frame:GetEffectiveScale();local w,h=width*scale,height*scale
 x=math.max(l,math.min(x,r-w));local y=ab-2*scale
 if y-h<b and at+h+2*scale<=t then y=at+h+2*scale end
 y=math.max(b+h,math.min(t,y))
 local sl,_,_,sb=bounds(UIParent)
 frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',(x-(sl or 0))/scale,(y-(sb or 0))/scale)
end
function E.ApplyChoiceMenuScale()E.HideChoiceMenu()end
function E.HideChoiceMenu()
    if choices then choices:Hide();choices.anchor=nil end
    if choiceCatcher and choiceCatcher.popup==choices then E.SetConfigPopupCatcher()end
end
local function trackChoiceHover(menu,elapsed)
    local anchor=menu.anchor
    if not anchor or not anchor:IsVisible()or InCombatLockdown()then E.HideChoiceMenu();return end
    if MouseIsOver(anchor)or MouseIsOver(menu)then menu.outside=0
    else
        menu.outside=menu.outside+elapsed
        if menu.outside>.25 then E.HideChoiceMenu()end
    end
end
function E.ResourceChoiceMenu(anchor,options,current,choose,shortcuts)
    local storm=type(shortcuts)=='table' and shortcuts.stormbar==true
    local minimap=type(shortcuts)=='table'and shortcuts.minimap==true
    local hover=minimap and shortcuts.hover==true
    if choices and choices:IsShown()and choices.anchor==anchor and not(choices.hoverMenu and not hover)then
        E.HideChoiceMenu();return choices
    end
    if E.HideSpellSearch then E.HideSpellSearch()end
    if not choices then
        choices=CreateFrame('Frame','EpochModsResourceChoices',UIParent);choices.buttons={};choices.uiRole='menu'
        choices:SetFrameStrata('TOOLTIP');choices:SetClampedToScreen(true);choices:EnableMouse(true);choices:EnableMouseWheel(true)
        choices:SetScript('OnHide',function(self)
            if self.filter then self.filter:ClearFocus();self.filter:Hide();self.filterChanged=nil end
            self:SetScript('OnUpdate',nil);self.anchor=nil;self.hoverMenu=nil;E.SetConfigPopupCatcher()
        end)
        registerEscape(choices,'EpochModsResourceChoices')
        choices:SetScript('OnMouseWheel',function(_,delta)
            choices.offset=math.max(0,math.min(math.max(0,#choices.options-choices.count),choices.offset-delta*(choices.columns or 1)));choices.refresh()
        end)
        choices.continued=text(choices,'',8,0,9,160);choices.continued:ClearAllPoints();choices.continued:SetPoint('BOTTOMLEFT',choices,'BOTTOMLEFT',8,4)
    end
    if choices.minimapStyle~=minimap or choices.stormStyle~=storm then
        choices.stormStyle=storm
        choices.minimapStyle=minimap
        if minimap and E.CPA and E.CPA.SetBagInsetAppearance then E.CPA.SetBagInsetAppearance(choices)
        elseif E.CPA and E.CPA.SetPanelAppearance then E.CPA.SetPanelAppearance(choices,'popup')
        else
            choices:SetBackdrop({bgFile=WHITE,edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
            choices:SetBackdropColor(.035,.045,.055,1);choices:SetBackdropBorderColor(.65,.65,.65,1)
        end
        themePanel(choices)
        if storm then controls.ThemeBackdrop(choices,{.032,.043,.062,.93},{.92,.74,.43,.92})end
    end
    local filter=storm and options.filter
    local query=options.query or ''
    if choices.filter then choices.filter:ClearFocus();choices.filter:Hide();choices.filterChanged=nil end
    if filter then options=filter(query)end
    choices.options=options;choices.current=current;choices.choose=choose;choices.offset=0;choices.anchor=anchor
    choices:SetScale(E.GetConfigScale())
    local fontSize,padding=minimap and 12 or 11,minimap and 6 or 4
    if storm then fontSize,padding=12,7 end
    local width=storm and 170 or math.max(120,anchor:GetWidth());for _,option in ipairs(options)do width=math.max(width,#option.label*((minimap or storm) and 7 or 6)+54)end
    local columns=1
    if storm and shortcuts.columns==2 and #options>6 and UIParent:GetWidth()/E.GetConfigScale()>480 then columns=2 end
    choices.columns=columns
    width=math.min(360,width)
    if storm then
        width=math.min(UIParent:GetWidth()/E.GetConfigScale()-20,columns*math.max(filter and 324 or 204,width))
    end
    local inset=filter and 30 or 0
    local limit=storm and math.max(3,math.min(14,math.floor((UIParent:GetHeight()/E.GetConfigScale()-70-inset)/26))) or 10
    local count=math.min(limit*columns,#options);choices.count=count
    if #options==0 then E.HideChoiceMenu();return choices end
    local rowHeight=minimap and 30 or (shortcuts and 26 or 22)
    if shortcuts then width=math.max(minimap and 190 or 180,width)end
    local extra=#options>count and 16 or 0
    for index,option in ipairs(options)do if option.value==current and index>count then choices.offset=math.min(index-1,#options-count);break end end
    local rows=math.ceil(count/columns)
    local height=rows*rowHeight+padding*2+extra+inset
    local cell=(width-padding*2)/columns
    if columns>1 then
        if not choices.split then
            choices.split=choices:CreateTexture(nil,'BORDER')
            choices.split:SetTexture(WHITE);choices.split:SetVertexColor(.72,.59,.36,.32)
        end
        choices.split:ClearAllPoints();choices.split:SetPoint('TOP',choices,'TOP',0,-padding-inset)
        choices.split:SetSize(1,rows*rowHeight);choices.split:Show()
    elseif choices.split then choices.split:Hide() end
    choices:SetSize(width,height);E.PlaceConfigPopup(choices,anchor,width,height)
    if choices.SetFrameLevel and E.configWindow and E.configWindow.GetFrameLevel then choices:SetFrameLevel(E.configWindow:GetFrameLevel()+50)end
    choices.refresh=function()
        if filter then
            count=math.min(limit*columns,#choices.options);choices.count=count
            rows=math.ceil(count/columns);extra=#choices.options>count and 16 or 0
            choices:SetHeight(rows*rowHeight+padding*2+extra+inset)
            if columns>1 then choices.split:SetHeight(rows*rowHeight)end
        end
        if extra>0 then choices.continued:SetText(('%d-%d of %d  •  Scroll'):format(choices.offset+1,choices.offset+count,#choices.options));choices.continued:Show()else choices.continued:Hide()end
        for i=1,count do
            local b=choices.buttons[i];if not b then b=choiceRow(choices,320);choices.buttons[i]=b end
            b:SetSize(cell,rowHeight);b:ClearAllPoints();b:SetPoint('TOPLEFT',choices,'TOPLEFT',padding+((i-1)%columns)*cell,-padding-inset-math.floor((i-1)/columns)*rowHeight)
            local caption=b:GetFontString();if fontTargets[caption]~=fontSize then font(caption,fontSize)end
            local option=choices.options[i+choices.offset];b:SetText(option.label);b:SetOptionIcon(option,minimap and option.value~=choices.current)
            if filter or option.hint or b.configTooltipBound then E.ConfigWidgets.tip(b,function()
                if option.hint then return option.hint end
                if filter then return option.label end
            end)end
            if option.selected and not b.selection then
                local selection=b:CreateTexture(nil,'BACKGROUND');b.selection=selection
                selection:SetTexture(WHITE);selection:SetAllPoints(b);selection:SetVertexColor(1,.75,.32,.22)
            end
            if b.selection then if option.selected then b.selection:Show()else b.selection:Hide()end end
            if option.checkbox and not b.checkbox then
                local box=b:CreateTexture(nil,'BACKGROUND');b.checkbox=box
                box:SetTexture([[Interface\Buttons\UI-CheckBox-Up]]);box:SetTexCoord(.125,.875,.125,.875)
                box:SetSize(18,18);box:SetPoint('LEFT',b,'LEFT',2,0)
            end
            if b.checkbox then if option.checkbox then b.checkbox:Show()else b.checkbox:Hide()end end
            if not option.heading and (option.checked or option.value==choices.current)then b.mark:Show()else b.mark:Hide()end
            if option.separator and not b.separator then
                local line=b:CreateTexture(nil,'ARTWORK');b.separator=line
                line:SetTexture(WHITE);line:SetHeight(1);line:SetVertexColor(.59,.47,.29,.9)
                line:SetPoint('TOPLEFT',b,'TOPLEFT',5,0);line:SetPoint('TOPRIGHT',b,'TOPRIGHT',-5,0)
            end
            if b.separator then if option.separator then b.separator:Show()else b.separator:Hide()end end
            local disabled=option.disabled==true or type(option.disabled)=='function'and option.disabled()
            if option.heading then b:Disable();controls.TextTone(caption,'accent')
            elseif disabled then b:Disable();controls.TextTone(caption,'muted')
            else b:Enable();controls.TextTone(caption,'ink')end
            b:SetScript('OnClick',not option.heading and function()E.HideChoiceMenu();choices.choose(option.value)end or nil);b:Show()
        end
        for i=count+1,#choices.buttons do choices.buttons[i]:Hide()end
    end
    if filter then
        if not choices.filter then
            local box=E.ResourceConfigUI.EditBox(choices,200,24);choices.filter=box
            box:SetPoint('TOPLEFT',choices,'TOPLEFT',7,-6);box:SetMaxLetters(60);box:SetTextInsets(6,22,0,0)
            E.UISearch.Attach(box,{placeholder='Filter widgets',onChange=function(value)
                if choices.filterChanged then choices.filterChanged(value)end
            end,onSubmit=function()
                for _,option in ipairs(choices.options)do
                    if not option.disabled and not option.heading and not option.back then
                        E.HideChoiceMenu();choices.choose(option.value);return
                    end
                end
            end})
            box:SetScript('OnEscapePressed',E.HideChoiceMenu)
        end
        choices.filter:SetWidth(width-14);choices.filter:SetText(query);choices.filter:Show()
        choices.filterChanged=function(value)
            choices.options=filter(value);choices.offset=0;choices.refresh()
        end
    end
    choices.refresh()
    choices.hoverMenu=hover;choices.outside=0
    choices:SetScript('OnUpdate',hover and trackChoiceHover or nil)
    if hover then E.SetConfigPopupCatcher();choices.catcher=nil
    else E.SetConfigPopupCatcher(choices,E.HideChoiceMenu);choices.catcher=choiceCatcher end
    choices:Show()
    if filter then choices.filter:SetFocus();choices.filter:HighlightText()end
    return choices
end
local footerHints={
    [3]='Enemy buffs and debuffs have separate filters, positions, and icon controls.',
    [4]='Preview compact and expanded unit frames, including healing and absorbs.',
    [5]='Set separate rules for aura rows, missing buffs, and active buffs and procs.',
    [6]='Click a preview element or its gear to edit it in the Resources layout.',
    [7]='In One Bag, hover a bag icon to find its slots or hover the coins for session money.',
    [8]='Set camera and weather here. Quest and dialogue shortcuts are in Automation.',
    [9]='Control chat appearance, shortcuts, and history across reloads.',
    [10]='In Arrange frames, click a bar to edit it.',
    [11]='Set incoming healing and shield appearance for unit frames and Resources.',
    [12]='Choose which control effects, casts, and low-resource events to announce.',
    [13]='Set shared timer styles and override them for individual displays.',
    [14]='Preview loot, currency, professions, and skill gains.',
    [15]='Manage consumable macros here. Hold Shift at a merchant to skip vendor automation.',
    [16]='Click a scroll area in Arrange frames to edit its appearance and events.',
    [19]='Trinket Mode shows equipped trinkets. Manage equipment sets, swaps and queues here.',
    [20]='Open Market on the auction house Browse tab. Use the Auctions tab to post and cancel listings.',
    [21]='Assign a key and add actions in the ring editor. Saved layouts can be copied to other characters.',
}
function E.RefreshConfigFooter()
    local f=E.configWindow
    if not f or not f.footerHint then return end
    local page=f.selectedTab
    local hint=footerHints[page]
    local tab=f.pages[page]
    if tab and tab.hasMaster and not E.ModuleEnabled(tab.module)then
        hint=nil
    elseif E.Setup and E.Setup.active then
        hint='Setup draft. Finish saves your changes.'
    elseif page==1 and EpochModsStormscionDB.pendingUIFont then
        hint='Restart WoW to apply this font in game.'
    elseif page and f.footerQueuedPage==page and InCombatLockdown()then
        hint='Changes on this page apply after combat.'
    elseif page==23 and E.GroupFramesLoader then
        hint=E.GroupFramesLoader.Status()
    end
    f.footerHint:SetText(hint or '')
end
function E.RefreshConfigFooterAfterEdit()
    local f=E.configWindow
    if not f then return end
    if InCombatLockdown()then f.footerQueuedPage=f.selectedTab end
    E.RefreshConfigFooter()
end
local function checkButton(parent)
    local b=CreateFrame('CheckButton',nil,parent);b:SetSize(16,16);b.uiRole='checkbox'
    if b.SetHitRectInsets then b:SetHitRectInsets(-3,-3,-3,-3)end
    local up=b:CreateTexture(nil,'BACKGROUND');b.normalArt=up;up:SetTexture([[Interface\Buttons\UI-CheckBox-Up]]);up:SetAllPoints(b);up:SetTexCoord(.125,.875,.125,.875)
    if b.SetNormalTexture then b:SetNormalTexture(up)end
    if b.SetPushedTexture then
        b:SetPushedTexture([[Interface\Buttons\UI-CheckBox-Down]])
        if b.GetPushedTexture then b:GetPushedTexture():SetTexCoord(.125,.875,.125,.875)end
    end
    if b.SetHighlightTexture then
        b:SetHighlightTexture([[Interface\Buttons\UI-CheckBox-Highlight]])
        if b.GetHighlightTexture then b:GetHighlightTexture():SetTexCoord(.125,.875,.125,.875)end
    end
    local face=b:CreateTexture(nil,'BORDER');face:SetTexture(WHITE)
    face:SetPoint('TOPLEFT',b,'TOPLEFT',2,-2);face:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,2)
    face:SetVertexColor(.77,.47,.12,.24);face:Hide()
    -- Keep the native check art, with more of its visible area inside the box.
    local mark=b:CreateTexture(nil,'ARTWORK');styleCheckmark(mark)
    mark:SetAllPoints(b);mark:Hide()
    local nativeSet,nativeGet=b.SetChecked,b.GetChecked
    local function sync(self)
        local value=not not nativeGet(self)
        if value then face:Show();mark:Show()else face:Hide();mark:Hide()end
        return value
    end
    b.SetChecked=function(self,value)nativeSet(self,value);sync(self)end
    b.GetChecked=sync;b.GetCheckedTexture=function()return mark end
    return trackSearch(parent,b)
end
local function editBox(parent,width,height)
    local edit=CreateFrame('EditBox',nil,parent)
    edit:SetSize(width,height);edit:SetAutoFocus(false);font(edit,11)
    controls.StyleEditBox(edit)
    return trackSearch(parent,edit)
end
local sliderThumb=controls.SliderThumb
local function checkbox(parent, label, y, checked, callback)
    local b = checkButton(parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 5, y)
    b.label = text(parent, label, 27, y - 3, 12, 307)
    if b.SetHitRectInsets then b:SetHitRectInsets(-3,-math.min(270,labelWidth(b.label,label)+8),-3,-3)end
    b:SetChecked(checked)
    b:SetScript("OnClick", function(self)
        callback(not not self:GetChecked())
    end)
    if E.ConfigTooltip and E.ConfigWidgets.tip then E.ConfigWidgets.tip(b,E.ConfigTooltip('general',{label=label}))end
    return b
end
E.ConfigWidgets={text=text,heading=heading,divider=divider,button=button,iconButton=iconButton,resetButton=resetButton,dropdown=dropdown,checkbox=checkbox,editBox=editBox,font=font,checkButton=checkButton,sliderThumb=sliderThumb}
local function updateReload()
    local f = E.configWindow
    if not f then return end
    local combat = InCombatLockdown and InCombatLockdown()
    if combat then f.reload:Disable();if f.arrange then f.arrange:Disable()end
    else f.reload:Enable();if f.arrange then f.arrange:Enable()end end
end
local function savePosition(f)
    local point, _, relativePoint, x, y = f:GetPoint(1)
    EpochModsStormscionDB.window = {point=point, relativePoint=relativePoint, x=x, y=y}
end
local function selectTab(index)
    local f = E.configWindow
    if index==2 then index=14 end
    if not f.pages[index]then return end
    E.HideChoiceMenu()
    if E.HideSpellSearch then E.HideSpellSearch()end
    local old=f.pages[f.selectedTab]
    if old and not(f.searchResults and f.searchResults:IsShown())then old.scrollPosition=f.scrollOffset end
    f.selectedTab = index
    if f.RefreshSidebar then f.RefreshSidebar(index)end
    if index>2 and not f.pages[index].built and E.BuildCPAPage then E.BuildCPAPage(f.pages[index],index)end
    for i, page in ipairs(f.pages) do
        local tab=f.tabs[i]
        if i == index then page:Show();tab.selected:Show()
        else page:Hide();if tab then tab:Enable();tab.selected:Hide()end end
    end
    f.content:SetHeight(f.pages[index].contentHeight)
    f.UpdateScrollRange()
    f.ScrollTo(f.pages[index].scrollPosition or 0)
    f.scroll:SetHorizontalScroll(0)
    if f.pages[index].refresh then f.pages[index].refresh()end
    if E.OnConfigTabSelected then E.OnConfigTabSelected(index,f.pages[index])end
    E.RefreshConfigFooter()
end
E.SelectConfigTab=selectTab
-- Numeric indices remain as compatibility anchors for saved routes and old callers.
local sidebarGroups={
    {'Setup & Profiles',{{1,'general','General','Set up Storm UI and manage profiles.'}}},
    {'Combat & HUD',{
        {25,'actionBars','Action Bars','Arrange action bars and set their behavior.','action bar key bindings'},
        {5,'auras','Player Auras','Customize your buff, debuff, and enchant rows.','buffs debuffs'},
        {13,'cooldowns','CD Tracking','Set countdown text, swipes, and expiry cues.','cooldowns timers & icons cooldown timer'},
        {18,'auraTrackers','Spell Tracking','Configure spell icons, bar colors, and health triggers.','spell effects aura trackers buff debuff procs tints execute'},
        {6,'resources','Resources','Build a HUD for health, power, shields, and timers.'},
        {17,'horizontalBars','Cast & Swing','Choose where cast bars and swing timers appear.','cast bars swing timers'},
        {21,'rings','Radial Rings','Open spells, items, and gear sets in radial menus.'},
        {12,'alerts','Alerts','Show urgent alerts and announce important casts.'},
        {16,'combatText','Combat Text','Show damage, healing, and combat events as floating text.'},
        {28,'combatMeter','Combat Meter','Compare damage and healing across pulls and sessions.','damage meter dps hps healing encounters instances sessions'},
    }},
    {'Maps & Quests',{
        {29,'nearby','Nearby','Spot hostile players, rares and specific quest targets nearby.','spy stealth watch list enemies rare alerts'},
        {22,'questing','Questing','Find quest starters, objectives, and turn-ins on the map.'},
        {26,'minimapControls','Minimap','Arrange minimap buttons and customize map markers.'},
        {24,'dungeonLoot','Dungeon Loot','Browse and search boss drops from the dungeon map.'},
    }},
    {'Frames & Healing',{
        {4,'playerframe','Unit Frames','Style the player, target, focus, and related frames.'},
        {23,'groupFrames','Group Frames','Arrange party and raid frames and their indicators.','party raid frames'},
        {3,'nameplates','Nameplates','Style unit plates and control their aura icons.'},
        {11,'healing','Healing & Absorbs','Show incoming heals and shields on frames and the HUD.'},
    }},
    {'Inventory & Gear',{
        {7,'bags','Bags','Customize inventory windows, search, and item markers.'},
        {19,'itemrack','Gear Rack','Manage equipment sets and show equipped trinkets.'},
        {20,'auctions','Auction House','Customize the auction window and its controls.'},
        {14,'displays','Loot & Progress','Show loot, experience, and progress notifications.'},
    }},
    {'Interface & Tools',{
        {10,'interface','Interface','Customize Blizzard windows, widgets, and interface details.'},
        {30,'stormbar','StormBar','Dock information and shortcuts on the edges of your screen.','titan panel data bar gold fps latency widgets'},
        {8,'gameplay','Gameplay','Set quest, NPC, camera, and other gameplay conveniences.'},
        {15,'automation','Automation','Set up repairs, junk selling, sorting, and restocking.'},
        {9,'chat','Chat','Customize chat colors, history, input, and layout.'},
        {27,'tooltips','Tooltips','Choose where tooltips appear and what they show.'},
    }},
}
local routes,byID,ordered,routeCount={},{},{},0
for _,group in ipairs(sidebarGroups)do
    for _,route in ipairs(group[2])do
        local index,id,title,description,aliases=unpack(route)
        local entry={index=index,module=id,title=title,category=group[1],description=description,aliases=aliases}
        routes[index]=entry;byID[id]=entry;ordered[#ordered+1]=entry
        routeCount=math.max(routeCount,index)
    end
end
E.ConfigNavigation=routes
E.ConfigNavigationOrder=ordered
function E.GetConfigDestination(id)return byID[id]end
function E.SelectConfigPage(id)
    local route=byID[id]
    if not route or not E.configWindow then return false end
    selectTab(route.index)
    return true
end
local function destinationSchema(module)
    return E.CPA and E.CPA.schemas and E.CPA.schemas[module]
end
local function hasModuleMaster(schema)
    return schema and not (schema.noMaster or schema.planned)
end
function E.ConfigHasModuleToggle(module)
    return not not hasModuleMaster(destinationSchema(module))
end
function E.ConfigModuleStatus(module)
    if module=='general'then return end
    local schema=destinationSchema(module)
    if not schema or schema.planned then return 'Unavailable' end
    if not hasModuleMaster(schema)then return end
    return E.Settings(module) and E.ModuleEnabled(module)and'Enabled'or'Off'
end
local moduleIcon=[[Interface\Icons\INV_Misc_Gear_01]]
function E.PaintConfigModuleIcon(icon,status)
    if status~='Enabled'and status~='Off'then icon:Hide();return end
    icon:SetTexture(moduleIcon)
    icon:SetTexCoord(.08,.92,.08,.92)
    local on=status=='Enabled'
    if icon.SetDesaturated then icon:SetDesaturated(not on)end
    icon:SetVertexColor(on and 1 or .66,on and .95 or .67,on and .80 or .68,1)
    icon:Show()
end
local setAllModulesEnabled
local function showModuleHint(window,tab,description)
    local hint=window.moduleHint
    if not hint then
        hint=CreateFrame('Frame',nil,window);window.moduleHint=hint
        hint:SetFrameStrata('TOOLTIP');hint:SetClampedToScreen(true);hint:SetWidth(246)
        setHelpBackdrop(hint)
        local label=hint:CreateFontString(nil,'ARTWORK');hint.label=label
        label:SetPoint('TOPLEFT',hint,'TOPLEFT',10,-7);label:SetWidth(226);label:SetJustifyH('LEFT')
        font(label,11)
        controls.TextTone(label,'ink',HELP_TEXT)
    end
    if E.HideConfigTooltip then E.HideConfigTooltip()end
    hint.owner=tab;hint.label:SetText(description)
    local height=hint.label.GetStringHeight and hint.label:GetStringHeight()or 22
    hint:SetHeight(math.max(28,height+14))
    hint:ClearAllPoints();hint:SetPoint('LEFT',tab,'RIGHT',6,0);hint:Show()
end
local function hideModuleHint(window,tab)
    local hint=window.moduleHint
    if hint and (not tab or hint.owner==tab)then hint.owner=nil;hint:Hide()end
end
local function build()
    local f = CreateFrame("Frame", "EpochModsStormscionConfig", UIParent)
    E.configWindow = f
    f:SetSize(WINDOW_WIDTH, 690);f.uiPopupBounds=true
    f:SetScale(E.GetConfigScale())
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if E.CPA and E.CPA.SetPanelAppearance then E.CPA.SetPanelAppearance(f,'window',1);themePanel(f)
    else controls.StyleField(f)end
    local w = EpochModsStormscionDB.window or {}
    local valid = {CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,
        TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
    f:SetPoint(valid[w.point] and w.point or "CENTER", UIParent,
        valid[w.relativePoint] and w.relativePoint or "CENTER",
        tonumber(w.x) or 0, tonumber(w.y) or 0)
    local function stopMoving(self)
        if not self.movingConfig then return end
        self:StopMovingOrSizing();self.movingConfig=nil
        savePosition(self)
        if self.pendingScale then self.pendingScale=nil;E.ApplyConfigScale()end
    end
    f:SetScript('OnDragStart',function(self)self.movingConfig=true;self:StartMoving()end)
    f:SetScript('OnDragStop',stopMoving)
    f:SetScript('OnHide',function(self)
        if self.UnregisterEvent then self:UnregisterEvent('MODIFIER_STATE_CHANGED')end
        stopMoving(self);hideModuleHint(self);E.HideChoiceMenu();if E.HideSpellSearch then E.HideSpellSearch()end
    end)
    text(f, "Storm UI", 18, -13, 18, 170)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -3)
    close:SetScript("OnClick", function() f:Hide() end)
    f.close = close
    f.tabs, f.pages = {}, {}
    local nav=CreateFrame('ScrollFrame',nil,f);f.sidebar=nav;nav:SetPoint('TOPLEFT',f,'TOPLEFT',15,-49);nav:SetSize(145,590)
    local menu=CreateFrame('Frame',nil,nav);menu:SetSize(145,590);nav:SetScrollChild(menu)
    local enableAll=button(f,'Enable all',67,function()setAllModulesEnabled(true)end)
    local disableAll=button(f,'Disable all',72,function()setAllModulesEnabled(false)end)
    enableAll:SetPoint('TOPLEFT',nav,'BOTTOMLEFT',2,-7)
    disableAll:SetPoint('LEFT',enableAll,'RIGHT',3,0)
    font(enableAll:GetFontString(),10);font(disableAll:GetFontString(),10)
    E.ConfigWidgets.tip(enableAll,'Enable every module with a master switch in this profile.')
    E.ConfigWidgets.tip(disableAll,'Disable every module with a master switch in this profile.')
    local function sectionHeader(title)
        local header=CreateFrame('Frame',nil,menu);header:SetSize(145,23)
        heading(header,title,nil,7,-3,10):SetWidth(130)
        divider(header,'TOP',-18,4,.64)
        return header
    end
    local headers={}
    for groupIndex,group in ipairs(sidebarGroups)do
        headers[groupIndex]=sectionHeader(group[1])
        for _,spec in ipairs(group[2])do
            local index=spec[1]
            local route=routes[index]
            local tab=CreateFrame('Button',nil,menu)
            tab:SetSize(132,27)
            tab:SetScript('OnClick',function()
                local search=E.ConfigSearch
                if f.selectedTab~=index or search and search.query~='' then
                    selectTab(index)
                    if search then search.VisitModule(route)end
                end
            end)
            tab.background=tab:CreateTexture(nil,'BACKGROUND')
            tab.background:SetAllPoints(tab);tab.background:SetTexture(WHITE)
            local label=text(tab,route.title,23,0,11,104)
            label:SetHeight(27);label:SetJustifyV('MIDDLE')
            if label.SetWordWrap then label:SetWordWrap(false)end
            if tab.SetFontString then tab:SetFontString(label)end
            tab:SetText(route.title);tab.label=label
            if tab.SetHighlightTexture and tab.GetHighlightTexture then
                tab:SetHighlightTexture(WHITE);tab:GetHighlightTexture():SetVertexColor(.70,.82,.96,.12)
            end
            local selected=tab:CreateTexture(nil,'OVERLAY');selected:SetPoint('TOPLEFT',tab,'TOPLEFT',3,-3);selected:SetSize(2,21)
            selected:SetTexture(WHITE);selected:SetVertexColor(.94,.78,.43,1);selected:Hide();tab.selected=selected
            tab.statusMark=tab:CreateTexture(nil,'OVERLAY');tab.statusMark:SetPoint('LEFT',tab,'LEFT',8,0)
            tab.statusMark:SetSize(11,11);tab.statusMark:Hide()
            tab:SetScript('OnEnter',function(self)showModuleHint(f,self,route.description)end)
            tab:SetScript('OnLeave',function(self)hideModuleHint(f,self)end)
            tab:SetScript('OnHide',function(self)hideModuleHint(f,self)end)
            f.tabs[index]=tab
        end
    end
    local disabledHeader=sectionHeader('Disabled')
    local function layoutSidebar()
        hideModuleHint(f)
        local compact=compactView()
        local tabHeight,groupGap=compact and 24 or 29,compact and 3 or 6
        local y=0
        local function place(widget,x,height)
            widget:ClearAllPoints()
            widget:SetPoint('TOPLEFT',menu,'TOPLEFT',x,y)
            y=y-height
        end
        local function placeTab(tab)
            tab:SetHeight(tabHeight-2);tab.label:SetHeight(tabHeight-2);tab.selected:SetHeight(tabHeight-8)
            place(tab,3,tabHeight)
        end
        for i,group in ipairs(sidebarGroups)do
            local header,hasRows=headers[i],false
            for _,spec in ipairs(group[2])do
                local tab=f.tabs[spec[1]]
                if tab.destinationStatus~='Off'then
                    if not hasRows then place(header,0,23);hasRows=true end
                    placeTab(tab)
                end
            end
            if hasRows then header:Show();y=y-groupGap else header:Hide()end
        end
        local hasDisabled=false
        for _,route in ipairs(ordered)do
            local tab=f.tabs[route.index]
            if tab.destinationStatus=='Off'then
                if not hasDisabled then place(disabledHeader,0,23);hasDisabled=true end
                placeTab(tab)
            end
        end
        if hasDisabled then disabledHeader:Show();y=y-groupGap else disabledHeader:Hide()end
        menu:SetHeight(math.max(-y,nav:GetHeight()))
    end
    local function scrollSidebar(offset)
        hideModuleHint(f)
        nav:SetVerticalScroll(math.max(0,math.min(menu:GetHeight()-nav:GetHeight(),offset)))
    end
    local laidOut,lastCompact
    function f.RefreshSidebar(index)
        local current=index or f.selectedTab
        local compact=compactView()
        local layoutChanged=not laidOut or lastCompact~=compact
        local hasEnabled,hasDisabled=false,false
        if E.ConditionalColors then
            hasEnabled=E.ModuleEnabled('conditionalColors')
            hasDisabled=not hasEnabled
        end
        for tabIndex,tab in pairs(f.tabs)do
            local status=E.ConfigModuleStatus(routes[tabIndex].module)
            local selected=tabIndex==current
            if status=='Off'then hasDisabled=true elseif status=='Enabled'then hasEnabled=true end
            if (status=='Off')~=(tab.destinationStatus=='Off')then layoutChanged=true end
            if status~=tab.destinationStatus or selected~=tab.isSelected then
                tab.destinationStatus,tab.isSelected=status,selected
                E.PaintConfigModuleIcon(tab.statusMark,status)
                if selected then
                    controls.ThemeColor(tab.background,'SetVertexColor',{.38,.29,.13,.94},{.27,.20,.07,1})
                    controls.TextTone(tab.label,'accent',{1,.90,.64})
                elseif status=='Off' then
                    controls.ThemeColor(tab.background,'SetVertexColor',{.23,.23,.24,.72},{.09,.10,.12,1})
                    controls.TextTone(tab.label,'muted')
                else
                    controls.ThemeColor(tab.background,'SetVertexColor',{.10,.14,.17,.72},{.025,.04,.06,1})
                    controls.TextTone(tab.label,'ink')
                end
            end
        end
        if layoutChanged then layoutSidebar();laidOut=true;lastCompact=compact end
        if hasDisabled then enableAll:Enable()else enableAll:Disable()end
        if hasEnabled then disableAll:Enable()else disableAll:Disable()end
        local tab=f.tabs[index or layoutChanged and current]
        if nav.GetVerticalScroll and (tab or layoutChanged)then
            local scroll=nav:GetVerticalScroll()or 0
            if tab then
                local _,_,_,_,offset=tab:GetPoint()
                local top=math.max(0,-(offset or 0))
                local bottom=top+tab:GetHeight()
                if top<scroll then scroll=top
                elseif bottom>scroll+nav:GetHeight()then scroll=bottom-nav:GetHeight()end
            end
            scrollSidebar(scroll)
        end
    end
    nav:EnableMouseWheel(true);nav:SetScript('OnMouseWheel',function(_,delta)
        scrollSidebar((nav:GetVerticalScroll()or 0)-30*delta)
    end)
    f.scroll = CreateFrame("ScrollFrame", "EpochModsStormscionConfigScroll", f)
    f.scroll:ClearAllPoints()
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 174, -50)
    -- Original-client scroll templates can retain inherited constraints. Give
    -- the viewport real dimensions matching its child, not deferred anchors.
    f.scroll:SetSize(720,590)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(720, 526)
    f.scroll:SetScrollChild(f.content)
    f.scrollBar=CreateFrame('Slider',nil,f);controls.Scrollbar(f.scrollBar,14,562)
    f.scrollBar:SetPoint('TOPLEFT',f.scroll,'TOPRIGHT',8,-14)
    f.scrollBar:SetMinMaxValues(0,0);f.scrollBar:SetValueStep(20)
    local syncing=false
    local function scrollTo(value)
        value=math.max(0,math.min(f.scrollRange or 0,tonumber(value)or 0))
        f.scrollOffset=value;f.scroll:SetVerticalScroll(value);f.scroll:SetHorizontalScroll(0)
        if f.searchResults and f.searchResults.items then E.ConfigSearch.PaintVisible(value)end
        if not syncing then syncing=true;f.scrollBar:SetValue(value);syncing=false end
    end
    f.ScrollTo=scrollTo
    f.UpdateScrollRange=function()
        f.scrollRange=math.max(0,f.content:GetHeight()-f.scroll:GetHeight())
        syncing=true;f.scrollBar:SetMinMaxValues(0,f.scrollRange);syncing=false
        scrollTo(f.scrollOffset or 0)
        if f.scrollRange>0 then f.scrollBar:Show()else f.scrollBar:Hide()end
    end
    f.scrollBar:SetScript('OnValueChanged',function(_,value)if not syncing then scrollTo(value)end end)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript('OnMouseWheel',function(_,delta)E.HideChoiceMenu();if E.HideSpellSearch then E.HideSpellSearch()end;scrollTo((f.scrollOffset or 0)-delta*40)end)
    f.scroll:SetScript('OnScrollRangeChanged',function()f.UpdateScrollRange()end)

    for index=1,routeCount do
        local p = CreateFrame("Frame", nil, f.content)
        p:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)
        p:SetWidth(720)
        p.contentHeight = 526
        p:SetHeight(p.contentHeight)
        f.pages[index] = p
    end
    local general = f.pages[1]
    local function generalSample(y)
        if not E.CreateConfigSample then return end
        local group=general.searchCapture.title
        local sample=E.CreateConfigSample(general,704,84)
        sample:SetPoint('TOPLEFT',general,'TOPLEFT',8,y)
        general.generalSamples=general.generalSamples or{}
        general.generalSamples[group]=sample
        trackSearch(general,sample)
        E.RefreshGeneralSample(general,group)
    end
    searchGroup(general,'Profiles')
    if E.BuildProfileControls then E.BuildProfileControls(general)
    else text(general, 'Interface and module settings', 0, -4, 13)end
    generalSample(-136)
    searchGroup(general,'Window and minimap')
    local center = button(general, "Center window", nil, function()
        f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 0); savePosition(f)
    end)
    center:SetPoint("TOPLEFT", general, "TOPLEFT", 290, -230)
    general.center = center
    general.minimap = checkbox(general, 'Show minimap button', -234,
        not (EpochModsStormscionDB.minimap and EpochModsStormscionDB.minimap.hide), function(value)
            if E.SetMinimapShown then E.SetMinimapShown(value)
            else
                EpochModsStormscionDB.minimap=EpochModsStormscionDB.minimap or {}
                EpochModsStormscionDB.minimap.hide=not value
            end
        end)
    general.minimap:ClearAllPoints();general.minimap:SetPoint('TOPLEFT',general,'TOPLEFT',8,-234)
    general.minimap.label:ClearAllPoints();general.minimap.label:SetPoint('TOPLEFT',general,'TOPLEFT',32,-234)
    general.minimap.label:SetSize(250,16);general.minimap.label:SetJustifyV('MIDDLE')
    local shortcut=text(general,'Type /sui to open Storm UI settings.',8,-263,11,420)
    controls.TextTone(shortcut,'muted')
    searchGroup(general,'Readability')
    general.searchCapture.searchText='Accessibility typography interface font configuration panel window scale text size'
    general.searchCapture.previousFavorites={'general/General/Interface font','general/General/Configuration scale'}
    if E.fontChoices then
        text(general,'Interface font',8,-298,11,112)
        local options={};for _,choice in ipairs(E.fontChoices)do options[#options+1]={value=choice.id,label=choice.label}end
        general.fontChoice=dropdown(general,'',340,function(self)
            E.ResourceChoiceMenu(self,options,E.GetConfigFont().id,E.SetUIFont)
        end)
        general.fontChoice.options=options;general.fontChoice:SetPoint('TOPLEFT',general,'TOPLEFT',124,-292)
        E.ConfigWidgets.tip(general.fontChoice,'The font changes in settings now and in the rest of the game after you restart WoW.')
        general.fontStatus=text(general,'',478,-289,11,224);general.fontStatus:SetHeight(32);general.fontStatus:SetJustifyV('MIDDLE')
        controls.TextTone(general.fontStatus,'muted')
    end
    if E.configTextScaleChoices then
        text(general,'Text size',8,-334,11,112)
        general.textScale=dropdown(general,'',118,function(self)
            E.ResourceChoiceMenu(self,E.configTextScaleChoices,E.GetConfigTextScalePercent(),E.SetConfigTextScalePercent)
        end)
        general.textScale:SetPoint('TOPLEFT',general,'TOPLEFT',124,-328)
        E.ConfigWidgets.tip(general.textScale,'Change the text size in Storm UI settings.')
        local function readabilityCheck(caption,x,get,set,help)
            local box=checkbox(general,caption,-366,get(),set)
            box:ClearAllPoints();box:SetPoint('TOPLEFT',general,'TOPLEFT',x,-366)
            box.label:ClearAllPoints();box.label:SetPoint('TOPLEFT',general,'TOPLEFT',x+24,-366)
            box.label:SetSize(190,18);box.label:SetJustifyV('MIDDLE')
            if box.SetHitRectInsets then box:SetHitRectInsets(-3,-198,-4,-4)end
            E.ConfigWidgets.tip(box,help)
            return box
        end
        general.higherContrast=readabilityCheck('Higher contrast',8,E.HigherContrast,E.SetHigherContrast,
            'Brighten settings text and control outlines against darker backgrounds.')
        general.reducedMotion=readabilityCheck('Reduced motion',228,E.ReducedMotion,E.SetReducedMotion,
            'Reduce animations in Storm UI, including animated settings previews.')
        general.compactView=readabilityCheck('Compact view',448,E.ConfigCompact,E.SetConfigCompact,
            'Tighten spacing in settings and keep all available controls and values visible.')
    end
    f.RefreshReadabilityControls=function()
        if general.fontChoice then
            local current,selected=E.GetUIFont(),E.GetConfigFont()
            general.fontChoice:SetText(selected.label)
            general.fontStatus:SetText(selected~=current and ('In game until restart: '..current.label) or '')
        end
        if general.textScale then
            general.textScale:SetText(E.GetConfigTextScalePercent()..'%')
            general.higherContrast:SetChecked(E.HigherContrast())
            general.reducedMotion:SetChecked(E.ReducedMotion())
            general.compactView:SetChecked(E.ConfigCompact())
        end
        if E.RefreshGeneralSample then E.RefreshGeneralSample(general,'Readability')end
    end
    heading(general,'Panel scale (%)',nil,8,-397)
    local scaleSlider=controls.Slider(general,nil,10,20);general.configScale=scaleSlider
    scaleSlider:SetSize(298,20);scaleSlider:SetPoint('TOPLEFT',general,'TOPLEFT',8,-421)
    scaleSlider:SetMinMaxValues(SCALE_MIN,SCALE_MAX);scaleSlider:SetValueStep(1)
    trackSearch(general,scaleSlider,'Config UI scale (%)')
    local scaleEdit=editBox(general,64,26);general.configScaleEdit=scaleEdit;scaleEdit:SetPoint('TOPLEFT',general,'TOPLEFT',318,-418)
    E.ConfigWidgets.tip(scaleSlider,'Drag from 50% to 100%, then release to resize Storm UI configuration windows.')
    E.ConfigWidgets.tip(scaleEdit,'Enter a configuration-window scale from 50% to 100%, then press Enter.')
    local trackingScale
    local function showScale(value)
        scaleEdit:SetText(tostring(value))
        controls.ClearNumericError(scaleEdit)
    end
    local function refreshScale()
        if trackingScale then return end
        local value=E.GetConfigScalePercent();scaleSlider:SetValue(value);showScale(value)
    end
    f.RefreshScaleControls=refreshScale
    -- Resizing the slider while WoW is tracking the cursor changes the value under it.
    scaleSlider:SetScript('OnValueChanged',function(_,value)showScale(clampScalePercent(value))end)
    controls.BindSliderRelease(scaleSlider,function()trackingScale=true end,function(slider,apply)
        trackingScale=nil
        if apply then E.SetConfigScalePercent(slider:GetValue())else refreshScale()end
    end)
    controls.BindNumber(scaleEdit,function(value)
        if not E.SetConfigScalePercent(value)then refreshScale()end
    end,refreshScale)
    local resetScale=resetButton(general,'Reset the configuration window scale to 67%.',function()E.SetConfigScalePercent(SCALE_DEFAULT)end)
    resetScale:SetPoint('LEFT',scaleEdit,'RIGHT',6,0)
    refreshScale()
    generalSample(-455)
    f.RefreshReadabilityControls()
    searchGroup(general,'Diagnostics')
    general.searchCapture.searchText='Performance CPU memory sampling simulator test tools'
    general.diagnostics=button(general,'Open diagnostics',nil,function()if E.OpenDiagnostics then E.OpenDiagnostics()end end)
    general.diagnostics:SetPoint('TOPLEFT',general,'TOPLEFT',8,-552)
    E.ConfigWidgets.tip(general.diagnostics,'Opens preview simulators, test controls and optional performance sampling. Diagnostics remain off until explicitly enabled.')
    local help=text(general,'Test previews and measure memory and CPU usage. Closing Diagnostics stops all tests.',8,-588,11,680)
    controls.TextTone(help,'muted')
    general.searchCapture=nil
    f.footerHint=text(f,'',0,0,11,f.scroll:GetWidth()-130)
    f.footerHint:ClearAllPoints();f.footerHint:SetPoint('BOTTOMLEFT',f.scroll,'BOTTOMLEFT',6,-35)
    f.footerHint:SetHeight(17);f.footerHint:SetJustifyV('MIDDLE');controls.TextTone(f.footerHint,'muted')
    f.footerVersion=text(f,E.version and('v'..E.version)or'',0,0,10,140)
    f.footerVersion:ClearAllPoints();f.footerVersion:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-18,15)
    f.footerVersion:SetHeight(15);f.footerVersion:SetJustifyH('RIGHT');f.footerVersion:SetJustifyV('MIDDLE')
    controls.TextTone(f.footerVersion,'muted')
    f.reload = button(f, "Reload UI", nil, function()
        if E.Profiles and E.Profiles.draft then E.Print('Finish or cancel setup before reloading.');return end
        -- Always check at the actual click as well as updating the disabled UI.
        if InCombatLockdown and InCombatLockdown() then
            E.Print("Reload UI is available after combat."); return
        end
        ReloadUI()
    end)
    f.reload:SetPoint("TOPRIGHT", f, "TOPRIGHT", -48, -12)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent('UI_SCALE_CHANGED');f:RegisterEvent('DISPLAY_SIZE_CHANGED')
    f:SetScript("OnEvent", function(_,event)
        if event=='MODIFIER_STATE_CHANGED'then
            if E.RefreshTooltipConfigSample then E.RefreshTooltipConfigSample(f.pages[f.selectedTab])end
            return
        end
        updateReload()
        if event=='PLAYER_REGEN_ENABLED'then f.footerQueuedPage=nil end
        E.RefreshConfigFooter()
        if event=='DISPLAY_SIZE_CHANGED'or event=='UI_SCALE_CHANGED'then
            E.ApplyConfigScale()
            local page=f.pages[f.selectedTab];if page and page.refresh then page.refresh()end
        end
    end)
    f:SetScript("OnShow", function()f:RegisterEvent('MODIFIER_STATE_CHANGED');updateReload();E.ApplyConfigScale()end)
    f.SelectTab=selectTab
    registerEscape(f,'EpochModsStormscionConfig')
    selectTab(1)
    updateReload()
    return f
end
function E.OpenConfig()
    EpochModsStormscionDB = EpochModsStormscionDB or {}
    local f = E.configWindow or build()
    f:Show()
    f.RefreshSidebar(f.selectedTab)
    updateReload()
    local page=f.pages[f.selectedTab];if page and page.refresh then page.refresh()end
    E.RefreshConfigFooter()
end

-- Schema-driven CPA pages, built only when their tab is first opened.
local C=E.CPA or {}
local exports={nameplates='Nameplates',playerframe='PlayerFrame',auras='PlayerAuras',resources='Resources',bags='Bags',interface='Interface',healing='NativeHealPrediction',alerts='Alerts',cooldowns='Cooldowns',displays='TextDisplays'}
local fieldSerial=0
local function object(module)return(C.modules and C.modules[module])or E[exports[module]]end
local localPreviews={}
function E.IsModulePreviewActive(module)
    local previews=E.Diagnostics and E.Diagnostics.previews or localPreviews
    return previews[module]~=nil and previews[module]~=false
end
function E.SetModulePreview(module,value)
    local owner=object(module);if not owner or not owner.Preview then return false,'Preview is unavailable.'end
    if value and InCombatLockdown()then return false,'Start previews outside combat.'end
    if value and module~='healing'and not E.ModuleEnabled(module)then return false,'Enable the module to preview it.'end
    if E.Diagnostics then return E.Diagnostics.Preview(module,not not value)end
    local ok,result
    if not value and owner.StopPreview then ok,result=pcall(owner.StopPreview)
    else ok,result=pcall(owner.Preview,not not value)end
    if not ok then return false,tostring(result)end
    if value and result==false then return false,'Enable the module to preview it.'end
    localPreviews[module]=value and true or nil
    return true
end
function E.RefreshModulePreviewControls()
    local f=E.configWindow;if not f then return end
    for _,page in ipairs(f.pages)do if page.preview and page.preview.refresh then page.preview.refresh()end end
end
local function previewAction(a)
    local method=a.method or a.action
    return method=='Preview'or method=='PreviewNativeHealPrediction'or(a.type=='action'and type(a.label)=='string'and a.label:lower():find('preview',1,true)==1)
end
local function get(module,key,fallback)
    local rack=E.GearRack or E.ItemRackIntegration
    if module=='itemrack'and rack then
        local value=rack.GetOption(key);if value~=nil then return value end
    end
    if module=='resources'and E.Resources and E.Resources.Get then
        local v=E.Resources.Get(key);if v~=nil then return v end
    end
    if C.Get then return C.Get(module,key,fallback)end
    return fallback
end
local function refreshEditedConfig()
    local f=E.configWindow
    if not f then return end
    if f.RefreshSidebar then f.RefreshSidebar(f.selectedTab)end
    E.RefreshConfigFooterAfterEdit()
    local page=f.pages[f.selectedTab];if page and page.refresh then page.refresh()end
end
local function changed(module,key,value,bulk)
    local owner=module=='interface' and E.Interface and E.Interface.SettingsOwner and E.Interface.SettingsOwner(key)or module
    local rack=E.GearRack or E.ItemRackIntegration
    if owner=='actionBars'and E.Interface and E.Interface.EnableActionBarForEdit then E.Interface.EnableActionBarForEdit(key)end
    if module=='resources'and E.Resources and E.Resources.Set then E.Resources.Set(key,value,true)
    elseif module=='alerts'and E.Alerts and E.Alerts.Set then E.Alerts.Set(key,value)
    elseif module=='itemrack'and rack and (key=='trinketScale'or key=='swapScale'or key:find('^native%.'))then
        local ok,message=rack.SetOption(key,value);if not ok and message then E.Print(message)end
    elseif C.Set then C.Set(module,key,value)else E.Settings(module)[key]=value end
    local meter=owner=='combatMeter'and E.CombatMeterLoader
    local visuals=C.modules and C.modules[owner]
    if meter and key=='enabled'and value==false then C.ApplyNow(owner)
    elseif C.RequestApply and not(visuals and visuals.ApplyVisualSetting and visuals.ApplyVisualSetting(key))then C.RequestApply(owner)end
    if not bulk then refreshEditedConfig()end
    if owner=='actionBars'and E.Interface and E.Interface.RefreshActionBarEditor then E.Interface.RefreshActionBarEditor()end
    if not bulk and module=='resources'and E.RefreshResourceDetails then E.RefreshResourceDetails()end
end
local function setToggle(module,field,value)
    if field.beforeChange then field.beforeChange()end
    changed(field.module or module,field.key,value)
end
setAllModulesEnabled=function(enabled)
    local prior=enabled and 'Off'or 'Enabled'
    for _,route in ipairs(ordered)do
        if E.ConfigModuleStatus(route.module)==prior then changed(route.module,'enabled',enabled,true)end
    end
    if E.ConditionalColors and E.ModuleEnabled('conditionalColors')~=enabled then
        changed('conditionalColors','enabled',enabled,true)
    end
    refreshEditedConfig()
    if E.ConfigSearch and E.ConfigSearch.RefreshResults then E.ConfigSearch.RefreshResults()end
end
local configTooltip,tooltipOwner
function E.HideConfigTooltip(frame)
    if not tooltipOwner then return end
    local owner=tooltipOwner
    while owner and frame and owner~=frame do owner=owner:GetParent()end
    if not frame or owner then
        tooltipOwner=nil;configTooltip:Hide()
    end
end
local function showConfigTooltip(owner)
    local label,spellID=owner.tooltipText
    if owner.configTooltipContent then label,spellID=owner.configTooltipContent(owner)end
    if owner.uiNumericError then label,spellID=owner.uiNumericError,nil end
    if not label and not spellID then return end
    if not configTooltip then
        configTooltip=CreateFrame('GameTooltip','StormUIConfigTooltip',UIParent,'GameTooltipTemplate')
        configTooltip:SetFrameStrata('TOOLTIP');configTooltip:SetClampedToScreen(true)
        if configTooltip.GetBackdrop then configTooltip.nativeBackdrop=configTooltip:GetBackdrop()end
        if configTooltip.GetBackdropColor then configTooltip.nativeBackground={configTooltip:GetBackdropColor()}end
        if configTooltip.GetBackdropBorderColor then configTooltip.nativeBorder={configTooltip:GetBackdropBorderColor()}end
        configTooltip:Hide()
    end
    local tooltip=configTooltip
    tooltip:Hide()
    -- Use the native map tooltip anchor before SetText or SetHyperlink can show it.
    tooltip:SetOwner(owner,'ANCHOR_CURSOR_RIGHT',5,2)
    tooltip:SetFrameLevel(owner:GetFrameLevel()+5)
    tooltipOwner=owner
    local line=StormUIConfigTooltipTextLeft1
    if line and line.GetFont and not tooltip.nativeHelpFont then
        local path,size,flags=line:GetFont()
        if path and size then tooltip.nativeHelpFont={path,size,flags}end
    end
    if spellID and tooltip.helpStyled then
        if E.CPA and E.CPA.HideGradientBorder then E.CPA.HideGradientBorder(tooltip)
        else controls.ClearTheme(tooltip)end
        if line and tooltip.nativeHelpFont then line:SetFont(unpack(tooltip.nativeHelpFont))end
        tooltip:SetBackdrop(tooltip.nativeBackdrop)
        if tooltip.nativeBackground then tooltip:SetBackdropColor(unpack(tooltip.nativeBackground))end
        if tooltip.nativeBorder then tooltip:SetBackdropBorderColor(unpack(tooltip.nativeBorder))end
        tooltip.helpStyled=nil
    end
    local ok=spellID and pcall(tooltip.SetHyperlink,tooltip,'spell:'..spellID)
    if not ok then
        if line then line:SetFont(selectedFont(),fontSize(11),'')end
        local color=E.HigherContrast and E.HigherContrast() and {1,1,1} or HELP_TEXT
        tooltip:SetText(label or'No spell selected.',color[1],color[2],color[3],1,true)
        setHelpBackdrop(tooltip)
        tooltip.helpStyled=true
    end
    tooltip:Show()
end
local function tip(frame,label)
    if not label then return end
    frame.tooltipText=type(label)=='string'and label or nil
    frame.configTooltipContent=type(label)=='function'and label or nil
    if frame.configTooltipBound then return end
    frame.configTooltipBound=true
    frame:SetScript('OnEnter',showConfigTooltip)
    frame:SetScript('OnLeave',E.HideConfigTooltip)
    if frame.HookScript then frame:HookScript('OnHide',E.HideConfigTooltip)end
end
E.ConfigWidgets.tip=tip
function E.ConfigReturnButton(panel,destination,width)
    local control=button(panel,'Open settings',width or 96,function()
        local module,section=destination()
        if not module then return end
        local setup=E.Setup
        if setup and setup.globalLayout then
            local ok,message=setup.Finish()
            if not ok then if message then E.Print(message)end;return end
        elseif setup and setup.layoutEditing then
            if InCombatLockdown()then E.Print('Open settings after combat.');return end
            setup.ClosePreviews()
        end
        panel:Hide()
        E.OpenConfig()
        if not(section and E.SelectConfigSection and E.SelectConfigSection(module,section))then E.SelectConfigPage(module)end
    end)
    tip(control,function()
        local module,section=destination()
        local route=byID[module]
        local name=route and route.title
        local schema=C.schemas and C.schemas[module]
        for _,entry in ipairs(schema and schema.sections or{})do
            if (entry.id or entry.title)==section then return 'Open '..name..' / '..entry.title..'.'end
        end
        return name and 'Open '..name..' settings.' or 'Open Storm UI settings.'
    end)
    return control
end
local moduleHelp={
 general='Enables the selected general utilities. Each feature below keeps its own switch.',
 nameplates='Customize the size, name, health text and aura icons on enemy nameplates.',
 playerframe='Customize the player, target and focus frames.',
 auras='Show player buffs and debuffs and track missing buffs, active buffs, and procs.',
 resources='Show health, power, shield and timer bars around the character.',
 bags='Customize carried bags and bank sorting.',
 gameplay='Enable the selected camera, weather and NPC settings.',
 chat='Customize chat colors, history and shortcuts.',
 interface='Customize experience, character and profession windows, quest log tools, and game notices.',
 alerts='Show loss-of-control effects and send the announcements you choose.',
 cooldowns='Customize cooldown numbers and swipes on actions, gear and nameplates.',
}
local help={
 general={
  ['Show minimap button']='Left-click for settings. Right-click to arrange or lock frames. Hover for equipment sets and quick actions.',
  ['Use shared profile']='Uses an account-wide module profile for this character instead of its personal profile. Other characters change only if assigned to Shared. Font and config-window preferences remain account-wide.',
 },
 interface={
  ['minimapLayout.enabled']='Customize your minimap with a saved position, scale, mouse-wheel zoom and an attached clock. Button hiding and ping names have separate controls.',
  ['minimapButtons.zoom']='Hides the minimap plus/minus buttons while the enhanced layout is enabled; mouse-wheel zoom remains available. Uncheck to show the buttons.',
  ['minimapButtons.map']='Hides the small world-map button on the enhanced minimap. Uncheck to show it; the map keybinding continues to work.',
  ['minimapPing.enabled']='Briefly displays who pinged the minimap, using their class color. Uncheck to leave only the normal ping marker.',
  ['tooltipStyle.enabled']='Applies the configured tooltip scale, position, health-bar and detail choices. Disable to release this tooltip styling; item-ID information from other addons remains separate.',
  ['tooltipStyle.hideHealth']='Hides the unit-health bar attached to styled tooltips. Uncheck to keep that health bar visible.',
  ['tooltipDetails.target']='Adds the hovered unit\'s current target to its tooltip while tooltip enhancements are active.',
  ['tooltipDetails.ownRank']='Adds your own guild rank to the styled player tooltip when available.',
  ['tooltipDetails.otherRank']='Adds other players\' guild ranks to styled tooltips when available.',
  ['tooltipCombat.hide']='Hides tooltips during combat. Turn off to allow normal combat tooltips; the Shift override below can temporarily reveal them.',
  ['tooltipCombat.shift']='Allows holding Shift to reveal a tooltip while combat hiding is enabled.',
  ['actionLabels.hotkeys']='Hides keybinding text on action buttons. Uncheck to restore the normal keybinding labels.',
  ['actionLabels.macros']='Hides macro-name text on action buttons. Uncheck to restore those names.',
  ['characterSheet.durability']='Adds durability information to equipment in the character sheet. Uncheck to remove the additional readout.',
  ['characterSheet.vanity']='Shows the available vanity controls on the character sheet. Uncheck to hide the extra controls.',
  ['dressup.enabled']='Enlarges and enhances the dressing-room preview. Disable to release the enhanced dressing-room layout.',
  ['dressup.hideStats']='Hides the extra dressing-room stat area while the enhanced preview is active.',
  ['professions.enabled']='Uses the wider two-pane profession window with its search and recipe layout. Disable to release that profession-window layout.',
  ['trainers.enabled']='Expands the trainer window. Turn on Train All separately to add that button.',
  ['trainers.trainAll']='Adds the Train All button to an enhanced trainer window. It performs an action only when clicked.',
  ['errorLayout.enabled']='Uses the chosen compact error-message area and faster fade. Disable to restore the captured normal error-area size and duration.',
  ['errorLayout.compact']='Reduces the red error-message area to a compact single-line height while the error layout is enabled.',
  ['errorLayout.quickFade']='Fades error notices after one second while the error layout is enabled. Uncheck to use their normal visible time.',
  worldMapCoords='Shows integer cursor coordinates on the world-map footer. Uncheck to hide this readout.',
 },
 bags={
  ['search.enabled']='Adds the bag search box and dims items that do not match. Open bank storage is included while the bank is open. Disable to remove the search and clear filtering.',
  ['vendorSell.enabled']='Automatically sells eligible junk when a merchant opens, respecting exclusions. Hold Shift to skip. Disable for manual selling.',
  ['vendorRepair.enabled']='Automatically repairs at repair merchants using personal gold. Hold Shift to skip. Disable for manual repairs.',
  ['fastLoot.enabled']='Speeds up taking loot from the loot window. Disable to leave loot timing to the normal interface.',
  groupSimilar='Groups matching item categories during organization. Bag eligibility, affinities and reserved positions still apply.',
  qualityFirst='Places higher-quality items before lower-quality items within their category, ahead of subcategory sorting. Bag restrictions and affinities remain respected.',
  sortByValue='Uses item value as a sorting preference when organizing matching groups. Disable to omit the value preference.',
  equipmentQualityBorders='Adds quality-colored borders to equippable items in supported inventory displays. Existing Blizzard quest-item borders are preserved.',
 },
 gameplay={
  ['quests.enabled']='Automatically accepts and turns in eligible quests using the choices below. Disable to keep quest interaction manual.',
  ['quests.accept']='Automatically accepts available quests while quest automation is enabled.',
  ['quests.turnIn']='Automatically completes eligible quests while quest automation is enabled.',
  ['quests.requireKey']='Requires the selected modifier for automated quest handling instead of running it unconditionally.',
  ['gossip.enabled']='Automatically advances supported gossip interactions. Disable to choose gossip options manually.',
  ['camera.enabled']='Extends the allowed camera zoom distance. It does not force the camera to zoom out immediately.',
  ['weather.enabled']='Applies the selected weather density. Disable to release this weather override.',
 },
 chat={
  ['colors.classNames']='Colors player names in chat by class. Uncheck to leave their normal chat colors.',
  ['colors.raid']='Uses a common group-chat color for the supported group channels. Uncheck to retain their normal channel colors.',
  ['history.extended']='Increases retained chat scrollback. Uncheck to return to the normal history limit.',
  ['history.restore']='Saves and restores supported chat messages across interface reloads and logins. Uncheck to stop chat-history restoration.',
  ['layout.buttons']='Hides the chat-frame buttons. Uncheck to restore their normal visibility.',
  ['layout.unclamp']='Allows chat windows closer to the screen edges. Uncheck to restore normal screen clamping.',
  ['layout.resize']='Drag the main chat tab to resize the chat window.',
  ['input.arrows']='Allows arrow-key editing in the chat input without requiring Alt. Uncheck for the normal input behavior.',
  ['input.invite']='Alt-click a player name in chat to invite them.',
 },
 nameplates={
  npNameHoverFull='Returns NPC name text to full size when hovering either the unit or its identified nameplate. Otherwise it uses the configured smaller name size.',
  npAlwaysHealth='Keeps abbreviated health centered inside enemy health bars. Uncheck to use the separate hover-health option instead.',
  npHoverHealth='Shows abbreviated health inside the health bar only while hovered, unless Always show HP is enabled.',
  npFitCollision='Uses the displayed plate size for nameplate spacing. Uncheck to retain the native collision dimensions; the client still places the plates.',
  npOpaque='Keeps displayed nameplates fully opaque instead of inheriting native fading. Uncheck to let the client control opacity.',
  npAggroGlow='Shows a red glow that fades upward from the nameplate when Blizzard indicates threat. The glow follows the nameplate scale.',
  npDots='Enables the custom buff and debuff icon rows. Their individual switches and filters below still apply.',
  npDebuffs='Shows harmful effects on identified enemies using the debuff row and its filters.',
  npOnlyMine='Limits the enemy debuff row to effects cast by your player. Enemy-buff filtering is unchanged.',
  npDebuffsListedOnly='Limits debuffs to the editable spell-ID list, including matching ranks. Uncheck to allow other debuffs that pass the remaining filters.',
  npBuffs='Shows beneficial effects on identified enemies using the separate buff row.',
  npMajorBuffsOnly='Limits enemy buffs to the editable major-buff spell list. Uncheck to show other buffs that pass the row settings.',
  npHoverIconGrow='Enlarges aura icons while hovering the unit or its identified nameplate. Their configured normal size is used otherwise.',
  npNameHoverColorEnabled='Uses the selected hover color for an enemy name while either its model or plate is hovered. Uncheck to retain normal name coloring.',
 },
 playerframe={
  expandedHealth='Uses the expanded health-bar style for player and target frames, keeping the target name above its frame. Disable to restore the regular frame style.',
  playerCombatGlow='Shows a fitted red combat glow on the player frame in either regular or expanded style. Uncheck to hide this added glow.',
  priestPlayerValues='Shows Storm UI health and power values on the player frame. Disable to release these added readouts.',
  priestTargetValues='Shows Storm UI health and power values on the target frame. Disable to release these added readouts.',
  priestPortrait='Replaces the player portrait with the highest-priority tracked buff icon while it is active. Disable to keep the normal portrait.',
  priestPortraitTimer='Shows the remaining duration on the active portrait-buff icon. Uncheck to keep the icon without its countdown.',
  priestAbsorbSchoolColor='Colors absorb indicators by spell school, such as yellow for Holy. Disable to use the configured static custom color.',
  ['nativeHealPrediction.enabled']='Shows incoming-heal overlays on the selected native unit frames. Direct heals and HoTs remain separately selectable below. Disable to hide this prediction overlay.',
  ['nativeHealPrediction.direct']='Adds pending direct heals to the prediction overlay. Uncheck to omit direct heals while keeping enabled HoT predictions.',
  ['nativeHealPrediction.hots']='Adds remaining heal-over-time predictions with their distinct green treatment. Uncheck to omit HoTs while keeping enabled direct-heal predictions.',
  priestRangeTint='Adds a red corner when the spell is out of range. With mouseover casting active, checks the valid mouseover unit first.',
  priestManaTint='Adds a small blue corner to action buttons when the spell lacks sufficient mana. It uses the shared corner size and opacity.',
  castBarHideEffects='Hides the native cast bar\'s finish effect while its customization is enabled.',
  castBarHideSpark='Hides the native cast bar\'s moving spark while its customization is enabled. The Resources comet is controlled separately.',
  castBarRoundedBorder='Uses stepped corner pieces for the customized native cast-bar border. Disable to use straight corners.',
  priestFiveSecond='Shows a white countdown and a fill in the player level circle during the five-second mana lockout.',
  priestFiveSecondAlways='Shows a repeating two-second fill while regenerating mana and syncs it to observed mana gains.',
  ['nativeAppearance.enabled']='Applies the selected native frame class colors and hit-indicator choices. Individual player and target color switches stay independent.',
  ['nativeAppearance.player']='Uses player-class coloring on your own frame. Disable to use its normal hostility-based coloring.',
  ['nativeAppearance.target']='Uses class coloring for player targets. NPCs continue using hostility colors.',
  ['nativeAppearance.hideHits']='Hides native damage/healing hit numbers over unit portraits while frame appearance enhancements are enabled.',
  ['nativeHealPrediction.enabled']='Displays incoming direct heals and tracked HoTs on the selected native unit frames. The chosen unit and heal-type switches still apply.',
  ['nativeHealPrediction.direct']='Shows predicted incoming direct heals. Uncheck to omit direct-heal prediction while keeping selected HoT indicators.',
  ['nativeHealPrediction.hots']='Shows tracked heal-over-time information on the selected native health bars.',
 },
 resources={
  ['health.enabled']='Shows the health segment meter. Its timers remain controlled by their own lane assignments.',
  ['mana.enabled']='Shows the active power segment: mana, energy or rage as appropriate. Druid form and extra-mana choices remain below.',
  ['shield.enabled']='Enables shield tracking and the selected separate or merged shield display. Its duration lanes are configured independently.',
  ['lanes.enabled']='Enables configurable timer and special lanes around the segments. Each lane keeps its own active sources and priority list.',
  ['common.animation']='Smoothly animates resources being gained or lost. Uncheck for immediate segment updates; values remain the same.',
  ['health.shieldFade']='Dims the health display while a tracked shield is active. Uncheck to use the normal health-display opacity.',
  ['health.lowHealthOpacity']='Keeps the health display fully opaque when health is at or below 25%, even when its usual visibility mode would dim it.',
  ['common.textEnabled']='Shows status values for the health, power and shield meters together. Uncheck to hide these readouts without hiding the bars.',
  ['common.abbreviated']='Uses compact values such as 3.5k instead of full numeric values for the resource readouts.',
  ['common.warnings']='Enables configured low-health and low-mana text warnings. Uncheck to keep the normal readout appearance.',
  statusTextInherit='Uses each segment\'s active color for its readout. Disable to use the separate text-color controls.',
  segmentTint='Colors the portion of a pill currently being gained or lost during its transition animation.',
  oocFade='Uses the selected out-of-combat opacity for resource displays that support it. Combat restores their normal opacity.',
  ['mana.spiritTapText']='Highlights the mana readout during Spirit Tap, using its mana-tick pulse and configured highlight color.',
  druidActivePower='Shows energy in Cat Form and rage in Bear Form in the main power segment. Disable to keep that segment displaying mana.',
  druidManaReadout='Adds remaining caster mana to the Cat/Bear power readout. Caster form keeps its normal mana value.',
  ['lanes.compact']='Uses the nearest free timer slot beside a segment when other lanes are inactive. Active lanes keep their assigned occupied slot.',
  ['lanes.timingGuides']='Adds the subtle end-of-cast and swing timing zones. This is a visual reference and does not change the client\'s spell queue.',
  ['lanes.flashEnabled']='Allows the selected spell entries to flash below their remaining-duration threshold. Entries without flashing enabled remain steady.',
  ['shield.flashExpiringShield']='Flashes the shield segments when less than five seconds remain. The shield readout itself stays steady.',
  ['shield.stackedReadout']='In merged mode, places shield above health with separate colors and units. Disable for the compact health/shield line.',
  healPrediction='Highlights the health segments expected to be restored by incoming healing. Disable to show only current health.',
 },
 auras={
  countdownDisplay='Choose where countdowns appear on both player aura rows and whether they show outside combat.',
  thickTextOutline='Uses a thick outline on aura stack and duration text to separate it from the icon artwork. Disable for the normal outline.',
  showWeaponEnchants='Places active temporary main-hand and off-hand weapon enhancements before ordinary buffs in the custom buff row.',
  priestDebuffBackground='Colors the backdrop behind visible debuffs using the configured debuff type priority.',
  ['trackers.sounds']='Allows only the sounds configured on individual missing-buff/proc entries. Uncheck to keep these trackers silent.',
  ['trackers.emotes']='Allows the emotes configured on tracker entries when their real start/end or cast conditions occur. Uncheck to disable these automatic emotes.',
  ['trackers.missing.enabled']='Shows reminders for learned, usable player buffs that are missing. The configured class filter and priority order apply; outside combat, icons can self-cast the highest learned rank.',
  ['trackers.procs.enabled']='Shows the configured active procs and major buffs affecting your player, in priority order.',
  ['trackers.procs.showDuration']='Adds remaining-duration text to active proc and major-buff icons. Uncheck to leave the icons without countdown text.',
 },
 cooldowns={
  text='Adds cooldown numbers to the supported icons selected below. Global-cooldown-only timers are excluded.',
  actions='Includes action-bar ability cooldowns in the number display.',
  equipment='Includes equipped-item and Gear Rack cooldowns in the number display.',
  nameplates='Includes timer numbers on supported nameplate aura icons.',
  fit='Shrinks cooldown text when needed to keep it inside its icon. The configured text size remains the upper limit.',
  decimals='Shows tenths of a second during the last three seconds of a cooldown.',
  swipe='Keeps the native radial cooldown swipe visible with the selected opacity. Uncheck to hide the swipe while retaining enabled numbers.',
  npSwipe='Shows radial duration swipes on nameplate aura icons.',
 },
 alerts={
  ['loc.enabled']='Shows the loss-of-control icon, effect name and remaining time when tracked crowd control affects your player.',
  ['loc.enableAnimations']='Plays the Loss of Control intro animation when an effect appears. Disable for a static arrival.',
  ['loc.enablePulse']='Pulses the Loss of Control display when tracked effects overlap.',
  ['loc.dynamicTextOn']='Allows the original Loss of Control renderer to adjust label placement for its active effect display.',
  ['loc.timerDecimal']='Includes decimal precision in the displayed Loss of Control timer.',
  ['loc.soundEnabled']='Plays the original alert sound when the loss-of-control display activates. Uncheck for a silent display.',
  ['announcements.timer']='Includes the remaining control-effect duration in announcements when the message template uses {timer}.',
  ['low.enabled']='Announces the configured low-resource message only when its threshold, combat/group conditions and potion requirements are met.',
  ['low.requirePotion']='Requires the listed potion items to be on cooldown before sending the low-resource alert.',
  ['low.combatOnly']='Allows the low-resource alert only during combat.',
 },
}
local function configHelp(module,field)
    if type(field.tooltip)=='function'then local ok,value=pcall(field.tooltip);if ok and type(value)=='string'then return value end
    elseif field.tooltip then return field.tooltip end
    local key=field.key or'';local label=field.label or key
    if key=='enabled'and moduleHelp[module]then return moduleHelp[module]end
    local found=help[module]and(help[module][key]or help[module][label]);if found then return found end
    if module=='playerframe'and(field.type==nil or field.type=='toggle')and key:find('^priestAbsorb')then return 'Shows the absorb amount for '..label:lower()..' using the shared shield fill and color settings. Full-health shields use the edge indicator. Disable to hide this unit\'s added absorb display.'end
    if module=='playerframe'and(field.type==nil or field.type=='toggle')and key:find('^nativeHealPrediction%.')then return 'Includes '..label:lower()..' in the shared incoming-heal and HoT display. Disable to leave this unit without the added prediction overlay.'end
    if module=='auras'then
        if key:find('^flash')then return 'Flashes icons in this aura row as their remaining duration enters the configured expiration window. Uncheck to keep the row steady.'end
        if key:find('^hideBlizzard')then return 'Hides the corresponding original Blizzard aura icons while the replacement row is enabled. Uncheck to keep the original icons visible as well.'end
        if key:find('^hide.+Stacks$')then return 'Hides stack-count text on this aura row. Uncheck to show stack counts when the effect has more than one stack.'end
        if key:find('^hide.+Timers$')then return 'Hides remaining-duration text on this aura row. Uncheck to show the configured duration readout.'end
        if key:find('^hide.+Swipe$')then return 'Hides the radial duration sweep on this aura row. Uncheck to show the sweep; timer text is controlled separately.'end
    end
    if module=='alerts'and key:find('^announcements%.types%.')then return 'Announces when this type of control effect affects your player, using the shared channel and message template. Uncheck to silence this effect type.'end
    local kind=field.type or'toggle'
    if kind=='toggle'then
        local rest=label:match('^Hide (.+)');if rest then return 'Hides '..rest..'. Uncheck to restore the normal display.'end
        rest=label:match('^Show (.+)');if rest then return 'Displays '..rest..' when this module is active. Uncheck to hide this added display.'end
        rest=label:match('^Flash (.+)');if rest then return 'Flashes '..rest..' while its warning condition is active. Uncheck to keep the display steady.'end
        rest=label:match('^Use (.+)');if rest then return 'Uses '..rest..' for this feature. Uncheck to retain its standard behavior.'end
        return label..'. Check to apply this option while the module is enabled; uncheck to leave its normal behavior.'
    elseif kind=='select'then return 'Choose '..label:lower()..' from the menu. The field shows the current selection.'
    elseif kind=='color'then return 'Changes '..label:lower()..'. The swatch previews the selected color'..(field.alpha and' and opacity'or'')..'; Cancel restores the previous value.'
    elseif kind=='range'or kind=='number'then return 'Adjusts '..label:lower()..'. Drag the slider or enter a value and press Enter.'
    elseif kind=='text'then return 'Enter '..label:lower()..' and press Enter to save. Escape restores the saved value.'end
    return label
end
function E.ConfigValueText(value,options,unit)
    if value==nil then return end
    local option=options and options[value]
    if type(option)=='string'then return option end
    local kind=type(value)
    if kind=='boolean'then return value and'On'or'Off'end
    if kind=='number'then return ('%g'):format(value)..(unit or '')end
    if kind=='string'then return value~=''and value or 'None'end
    if kind=='table'then
        local r,g,b=C.Color(value)
        local function byte(channel)return math.floor(math.max(0,math.min(1,channel))*255+.5)end
        return ('|cff%02x%02x%02x■|r #%02X%02X%02X'):format(byte(r),byte(g),byte(b),byte(r),byte(g),byte(b))
    end
end
function E.ConfigOverrideValueText(module,field)
    local override=field.override
    if type(override)=='function'then return end
    if not override and not field.inherit then return end
    local source=override or field
    local key=override and override.key or field.inherit
    local fallback=source.default
    if source.getDefault then fallback=source.getDefault()end
    local value=get(source.module or field.module or module,key,fallback)
    local unit=source.unit or (not override and field.label and field.label:find('(%)',1,true)and '%'or nil)
    return E.ConfigValueText(value,source.options,unit),override and override.label or field.inheritLabel or 'Shared value'
end
function E.ConfigOverrideText(module,field)
    if type(field.override)=='function'then return field.override(module,field)end
    local value,label=E.ConfigOverrideValueText(module,field)
    if value then return label..'\n  '..value end
end
function E.ConfigTooltip(module,field,helpOnly)
    local message=configHelp(module,field)
    local inherited=not helpOnly and E.ConfigOverrideText(module,field)
    if inherited then return message and (message..'\n\n'..inherited)or inherited end
    return message
end
local function rgba(v)
    v=type(v)=='table'and v or{1,1,1,1}
    return v.r or v[1]or 1,v.g or v[2]or 1,v.b or v[3]or 1,v.a or v[4]or 1
end
local function hexRGB(value)
    local hex=type(value)=='string'and value:gsub('^#','')
    if not hex or not hex:match('^%x%x%x%x%x%x$')then return 1,1,1 end
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255
end
local function fieldValue(module,field)
    local value=get(module,field.key)
    if value~=nil then return value end
    local fallback=field.getDefault and field.getDefault()
    if fallback==nil then fallback=field.default end
    if field.inherit then return get(module,field.inherit,fallback)end
    return fallback
end
local function openColor(module,field,refresh,context)
    local key=field.key
    local hadOverride=(context and context.get()or get(module,key))~=nil
    local old=(context and context.get()or fieldValue(module,field))or{1,1,1,1}
    local function set(value)
        if context then context.set(value)else changed(module,key,value)end
    end
    local original,r,g,b,a,alpha,hash
    if field.hexColor then
        original=old;r,g,b=hexRGB(old);a=1
    else
        original={};for k,v in pairs(old)do original[k]=v end
        hash=old.r~=nil or old.g~=nil
        alpha=not field.rgbOnly and(old.a~=nil or old[4]~=nil or field.alpha)
        r,g,b,a=rgba(old)
    end
    local initializing=true
    local function update()
        if initializing then return end
        local rr,gg,bb=ColorPickerFrame:GetColorRGB()
        if field.hexColor then
            local hex=string.format('%02X%02X%02X',math.floor(rr*255+.5),math.floor(gg*255+.5),math.floor(bb*255+.5))
            set(hex);refresh();return
        end
        local aa=alpha and OpacitySliderFrame and 1-OpacitySliderFrame:GetValue()or a
        local value={};for k,v in pairs(original)do value[k]=v end
        if hash then value.r=rr;value.g=gg;value.b=bb;if alpha then value.a=aa end
        else value[1]=rr;value[2]=gg;value[3]=bb;if alpha then value[4]=aa end end
        set(value);refresh()
    end
    ColorPickerFrame:Hide()
    ColorPickerFrame.stormColorOwner=context and context.owner or nil
    ColorPickerFrame.func=update;ColorPickerFrame.opacityFunc=update
    ColorPickerFrame.cancelFunc=function()
        if field.getDefault and not hadOverride then set(nil)
        else set(original)end
        refresh()
    end
    ColorPickerFrame.hasOpacity=not not alpha;ColorPickerFrame.opacity=1-a
    ColorPickerFrame.previousValues={r,g,b,1-a};ColorPickerFrame:SetColorRGB(r,g,b)
    if alpha and OpacitySliderFrame then OpacitySliderFrame:SetValue(1-a)end
    ColorPickerFrame:Show()
    initializing=false
    if ColorPickerFrame.Raise then ColorPickerFrame:Raise()end
end
local function runAction(page,module,field,anchor)
    if field.menu then
        E.ResourceChoiceMenu(anchor,field.menu(),nil,function(value)
            field.choose(value)
            if page.refresh then page.refresh()end
        end)
        return
    end
    local name=field.method or field.action
    if type(name)=='function'then
        local ok,message=name()
        if ok==false and message then E.Print(message)end
        if page.refresh then page.refresh()end
        return
    end
    if E.Setup and E.Setup.StartArrangement and field.arrange then
        local ok,message=E.Setup.StartArrangement(field.arrange)
        if not ok and message then E.Print(message)end
        return
    end
    local owner=object(field.module or module);local fn=owner and owner[name or'']
    if not fn then E.Print('This control is unavailable until its module loads.');return end
    if name=='SetUnlocked'or name=='Unlock'then
        local locked=owner.IsUnlocked and owner.IsUnlocked()or owner.unlocked
        local wanted=not locked
        if wanted and InCombatLockdown()then E.Print('Unlock positions after combat.');return end
        local ok,message=fn(wanted)
        if ok==false and message then E.Print(message)end
    else fn()end
    if page.refresh then page.refresh()end
end
local NUMERIC_UNIT_GUTTER=24
local function numericLayout(row,mode)
    local n=row.numeric;if not n or n.mode==mode then return end;n.mode=mode
    local label,slider,edit=n.label,row.input,row.edit
    label:ClearAllPoints();slider:ClearAllPoints();edit:ClearAllPoints()
    label:SetJustifyV('MIDDLE')
    row:SetWidth(340);label:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3);label:SetSize(142,24);label:SetText(n.caption)
    slider:SetPoint('TOPLEFT',row,'TOPLEFT',154,-6);slider:SetSize(100-row.unitGutter,18)
    edit:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6-row.unitGutter,-3);edit:SetSize(70,24)
end
local function pairAxis(row)
    if not row.numeric then return end
    local key=row.field.key or''
    local stem,axis=key:match('^(.-)([XYxy])$')
    if not stem then stem,axis=key:match('^(.-)([XYxy])Offset$');if stem then stem=stem..'Offset'end end
    return stem,axis and axis:upper()
end
local function pairControls(rows)
    for i=1,#rows-1 do
        local x,y=rows[i],rows[i+1]
        if not x.pairedWith and not x.pairedRow and not y.pairedWith then
            local a,axis=pairAxis(x);local b,other=pairAxis(y)
            if a and a==b and axis=='X'and other=='Y'and x.module==y.module then
                x.pairedRow=y;y.pairedWith=x
            end
        end
    end
end
local function layoutControlRows(rows,applicable,place,match,widePairs)
    pairControls(rows)
    local count=0
    for _,row in ipairs(rows)do if not row.pairedWith then
        local other=row.pairedRow
        local a=applicable(row);local b=other and applicable(other)
        local am=a and(not match or match(row));local bm=b and(not match or match(other))
        if a and b and(am or bm)then
            numericLayout(row,'normal');numericLayout(other,'normal');row:Show();other:Show()
            if widePairs==false then place(row,nil,30);place(other,nil,30)else place(row,other,30)end
            count=count+2
        else
            if am then numericLayout(row,'normal');row:Show();place(row,nil,row.layoutHeight);count=count+1 else row:Hide()end
            if other then if bm then numericLayout(other,'normal');other:Show();place(other,nil,other.layoutHeight);count=count+1 else other:Hide()end end
        end
    end end
    return count
end
local function placeSectionResets(rows,parent,right,y,applicable,match)
    local edge=right
    for _,row in ipairs(rows)do
        if row.sectionReset and applicable(row)and(not match or match(row))then
            local width=row.input:GetWidth()
            row:ClearAllPoints();row:SetPoint('TOPLEFT',parent,'TOPLEFT',edge-width,y)
            edge=edge-width-6
        end
    end
    return edge~=right and ACTION_HEIGHT+2 or 0
end
local function spellSearchButton(parent,open)
    local control=button(parent,'Search spells',98,open)
    tip(control,'Search by spell name or ID.')
    return control
end
local function colorSwatch(parent,width,height)
    width,height=width or 72,height or 24
    local picker=CreateFrame('Button',nil,parent);picker:SetSize(width,height)
    picker:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
    controls.ThemeBackdrop(picker,{.06,.08,.1,1},{.48,.6,.66,1})
    -- Neutral checkerboard makes the selected alpha visible, including zero.
    local tileWidth,tileHeight=(width-8)/2,(height-8)/2
    for i=0,3 do
        local square=picker:CreateTexture(nil,'ARTWORK');square:SetTexture(WHITE)
        local x,y=i%2,math.floor(i/2);local shade=(x+y)%2==0 and .3 or .65
        square:SetSize(tileWidth,tileHeight)
        square:SetPoint('TOPLEFT',picker,'TOPLEFT',4+x*tileWidth,-4-y*tileHeight)
        square:SetVertexColor(shade,shade,shade,1)
    end
    local swatch=picker:CreateTexture(nil,'OVERLAY');picker.swatch=swatch;swatch:SetTexture(WHITE)
    swatch:SetPoint('TOPLEFT',picker,'TOPLEFT',4,-4);swatch:SetPoint('BOTTOMRIGHT',picker,'BOTTOMRIGHT',-4,4)
    return picker
end
local numericUnits={ms='ms',milliseconds='ms',s='s',sec='s',seconds='s',min='min',minutes='min',
    px='px',pixels='px',yd='yd',yards='yd',['%']='%'}
local function makeControl(page,module,field)
    if field.type=='spelllist'and E.BuildResourceSpellPicker then return E.BuildResourceSpellPicker(page,field)end
    local row=CreateFrame('Frame',nil,page);row:SetWidth(340);row.field=field;row.module=module
    local kind=field.type or'toggle'
    local function value()return fieldValue(module,field)end
    page.controls[#page.controls+1]=row
    if kind=='separator'then
        row.layoutHeight=22
        local label=text(row,field.label or'',6,-4,10,328);controls.TextTone(label,'accent',{.85,.76,.45,1});label:SetHeight(15)
        divider(row,'BOTTOM',1,6,.66);row.refresh=function()end
    elseif kind=='toggle'then
        row.layoutHeight=26
        local b=checkButton(row);b:SetPoint('TOPLEFT',row,'TOPLEFT',6,-7)
        local labelX=30
        if field.itemID then
            local icon=row:CreateTexture(nil,'ARTWORK');icon:SetSize(16,16);icon:SetPoint('TOPLEFT',row,'TOPLEFT',30,-6)
            icon:SetTexture(GetItemIcon and GetItemIcon(field.itemID)or'Interface\\Icons\\INV_Misc_QuestionMark')
            labelX=51
        end
        b.label=text(row,field.label,labelX,-4,10,334-labelX);b.label:SetHeight(22);b.label:SetJustifyV('MIDDLE');b:SetChecked(value())
        if b.SetHitRectInsets then b:SetHitRectInsets(0,-312,-3,-3)end
        b:SetScript('OnClick',function(self) setToggle(module,field,not not self:GetChecked())end)
        row.input=b;row.refresh=function()
            b:SetChecked(value())
            if field.itemID and GetItemInfo then b.label:SetText(GetItemInfo(field.itemID)or field.label)end
        end
        row.toggleLabelX=labelX
        if field.replacement then
            local bar=E.StormBar
            row.layoutHeight=54
            local status=text(row,'',30,-25,10,302)
            local fix=button(row,'Customize',86,function()
                local state=bar.ReplacementState(field.key)
                if state.destination then bar.OpenDestination(state.destination)end
            end)
            fix:SetPoint('TOPLEFT',row,'TOPLEFT',246,-1)
            if b.SetHitRectInsets then b:SetHitRectInsets(0,-215,-3,-3)end
            row.refresh=function()
                local state=bar.ReplacementState(field.key)
                b:SetChecked(state.saved)
                if state.saved or state.eligible then b:Enable()else b:Disable()end
                status:SetText(state.status)
                if state.destination and not InCombatLockdown()then fix:Show()else fix:Hide()end
            end
            b:SetScript('OnClick',function(self)
                bar.SetReplacement(field.key,not not self:GetChecked())
                row.refresh()
            end)
            row.toggleLabelX=nil
            row.refresh()
        end
    elseif kind=='number'or kind=='range'or kind=='integer'then
        local integer=kind=='integer'
        local caption,unitName=field.label:match('^(.-)%s+%(([^()]+)%)$')
        local unit=not field.suffix and numericUnits[unitName]
        if not unit then caption=field.label end
        row.unitGutter=field.suffix and 0 or NUMERIC_UNIT_GUTTER
        row.layoutHeight=30;local label=text(row,caption,6,-3,10,142);label:SetHeight(24);row.label=label
        local edit=editBox(row,integer and 44 or 70,24);row.edit=edit
        if unit then
            local suffix=text(row,unit,0,0,10,30)
            local width=NUMERIC_UNIT_GUTTER
            suffix:ClearAllPoints();suffix:SetPoint('LEFT',edit,'RIGHT',4,0);suffix:SetSize(width,20)
            suffix:SetJustifyV('MIDDLE');controls.TextTone(suffix,'muted',{.74,.8,.84})
            if suffix.SetWordWrap then suffix:SetWordWrap(false)end
            row.unit=suffix
        end
        local slider
        local sliderMap=field.sliderMap
        local function maximum()return type(field.max)=='function'and field.max()or field.max or 100 end
        if integer then
            row.input=edit;row.compactNumber=true
            if field.suffix then
                edit:SetWidth(34)
                edit:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3)
                label:ClearAllPoints();label:SetPoint('LEFT',edit,'RIGHT',4,0)
                row.numberPadding=50
            else edit:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6-row.unitGutter,-3)end
            label:SetJustifyV('MIDDLE')
        else
            fieldSerial=fieldSerial+1;local name='EpochModsCPARange'..fieldSerial
            slider=controls.Slider(row,name);row.input=slider
            if sliderMap then slider:SetMinMaxValues(0,1);slider:SetValueStep(.005)
            else slider:SetMinMaxValues(field.min or 0,maximum());slider:SetValueStep(field.step or 1)end
            row.numeric={label=label,caption=caption};numericLayout(row,'normal')
        end
        local applyLive=field.applyMode=='live' or field.applyMode==nil and field.stableDrag
        local syncing,displayed,key=false
        local dragging,pending,gesture
        local function display(v,keepThumb)
            syncing=true
            if slider then
                if type(field.max)=='function'then
                    local high=maximum();slider:SetMinMaxValues(field.min or 0,high);v=math.min(v,high)
                end
                if not keepThumb then slider:SetValue(sliderMap and sliderMap.toSlider(v)or v)end
            end
            local formatted=string.format((field.step or 1)<1 and'%.2f'or'%.0f',v)
            if formatted=='-0'or formatted=='-0.00'then formatted=formatted:sub(2)end
            edit:SetText(formatted);controls.ClearNumericError(edit);syncing=false
            label:SetText(field.suffix or caption);controls.TextTone(label,'ink')
            if slider and field.valueLabels then local name=field.valueLabels[v];row.numeric.caption=caption..(name and(': '..name)or'');if row.numeric.mode=='normal'then label:SetText(row.numeric.caption)end end
            displayed,key=v,field.key
        end
        local function set(v,fromThumb)
            if syncing then return end
            local low,high,step=field.min or 0,maximum(),field.step or 1
            if v<high then v=low+math.floor((v-low)/step+.5)*step end
            v=math.max(low,math.min(high,v))
            if dragging and fromThumb and not applyLive then pending=v;display(v,true);return end
            local previous=tonumber(value())
            if previous~=v then
                local path=field.key
                changed(module,path,v,dragging and fromThumb)
                local leaf=path:lower()
                if E.SessionReview and previous and not field.onChange and
                    (leaf:match('scale$')or leaf:match('width$')or leaf:match('height$'))then
                    local schema=C.schemas and C.schemas[module]
                    local name=schema and schema.title or module
                    E.SessionReview.Edit(module..'.'..path,name..' · '..caption,previous,v,
                        function()return get(module,path)end,function(old)changed(module,path,old)end,gesture)
                end
            end
            display(v,fromThumb and applyLive)
            if field.onChange and previous~=v then field.onChange(v)end
        end
        if slider then
            slider:SetScript('OnValueChanged',function(_,v)set(sliderMap and sliderMap.fromSlider(v)or v,true)end)
            controls.BindSliderRelease(slider,function()dragging=true;gesture={}end,function(_,commit)
                local draft=pending
                dragging,pending=nil,nil
                if commit and draft then set(draft)
                elseif commit and applyLive then
                    refreshEditedConfig()
                    if module=='resources'and E.RefreshResourceDetails then E.RefreshResourceDetails()end
                elseif draft then display(tonumber(value())or field.min or 0)end
                gesture=nil
            end)
        end
        controls.BindNumber(edit,set,function()display(tonumber(value())or field.min or 0)end)
        row.refresh=function()
            if dragging then return end
            local v=tonumber(value())or field.min or 0
            if not applyLive or displayed~=v or key~=field.key then display(v)end
        end;row.refresh()
    elseif kind=='text'then
        row.layoutHeight=44;local label=text(row,field.label,6,-1,10,328);label:SetHeight(16)
        row.label=label
        local width=(field.spellIcon or field.hexColor) and 92 or (field.findSpell and 220 or 328)
        local edit=editBox(row,width,22);row.input=edit
        edit:SetPoint('TOPLEFT',row,'TOPLEFT',6,-20)
        if field.inlineLabel then
            row.layoutHeight=30
            edit:ClearAllPoints();edit:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3);edit:SetWidth(206)
            label:ClearAllPoints();label:SetPoint('LEFT',edit,'RIGHT',8,0)
            label:SetSize(114,24);label:SetJustifyV('MIDDLE')
        end
        if edit.SetMaxLetters then edit:SetMaxLetters(field.maxLetters or 512)end
        if field.spellIcon then
            local b=CreateFrame('Button',nil,row);row.spellIcon=b;b:SetSize(20,20);b:SetPoint('TOPLEFT',row,'TOPLEFT',108,-21)
            b.art=b:CreateTexture(nil,'ARTWORK');b.art:SetAllPoints(b);b.art:SetTexCoord(.08,.92,.08,.92)
            row.spellName=text(row,'',134,-21,9,93);row.spellName:SetHeight(20);row.spellName:SetJustifyV('MIDDLE')
            tip(b,function()
                local id=tonumber(value())
                if id and GetSpellInfo(id)then return nil,id end
                return 'No spell selected.'
            end)
        end
        local function save(result)
            local errorMessage
            if field.validate then result,errorMessage=field.validate(result)end
            if result==nil then label:SetText(errorMessage or'Invalid value');controls.TextTone(label,'error',{1,.46,.36,1});return end
            changed(module,field.key,result);row.refresh();edit:ClearFocus()
        end
        local function search(anchor)
            if not E.ShowSpellSearch then return end
            E.ShowSpellSearch(anchor,function(id)
                if field.findSpell=='append'then
                    local list=tostring(value()or'')
                    save(list==''and tostring(id) or list..', '..id)
                else save(tostring(id))end
            end)
        end
        if field.spellIcon or field.findSpell=='append'then
            row.searchSpell=spellSearchButton(row,search)
            row.searchSpell:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-20)
        end
        if field.hexColor then
            local picker=CreateFrame('Button',nil,row);row.hexPicker=picker
            picker:SetSize(38,22);picker:SetPoint('TOPLEFT',row,'TOPLEFT',106,-20)
            picker:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1})
            controls.ThemeColor(picker,'SetBackdropBorderColor',{.48,.60,.66,1},{.72,.82,.90,1})
            picker:SetScript('OnClick',function()openColor(module,field,row.refresh)end)
            tip(picker,'Choose a color or enter a hex value in the field. Cancel restores the previous color.')
        end
        row.refresh=function()
            label:SetText(field.label);controls.TextTone(label,'ink')
            edit:SetText(tostring(value()or''))
            if row.hexPicker then local r,g,b=hexRGB(value());row.hexPicker:SetBackdropColor(r,g,b,1)end
            if row.spellIcon then
                local id=tonumber(value());local name,_,icon
                if id then name,_,icon=GetSpellInfo(id)end
                row.spellIcon.art:SetTexture(icon or'Interface\\Icons\\INV_Misc_QuestionMark')
                row.spellName:SetText(name or'')
            end
        end
        edit:SetScript('OnEnterPressed',function(self)save(self:GetText())end)
        edit:SetScript('OnEscapePressed',function(self)row.refresh();self:ClearFocus()end);row.refresh()
    elseif kind=='select'then
        row.layoutHeight=30;local label=text(row,field.label,6,-3,10,142);label:SetHeight(24);label:SetJustifyV('MIDDLE')
        row.label=label
        local options={};for v,label in pairs(field.options or{})do options[#options+1]={value=v,label=tostring(label)}end
        table.sort(options,function(a,b)if type(a.value)==type(b.value)then return a.value<b.value end;return tostring(a.value)<tostring(b.value)end)
        row.input=dropdown(row,'',180,function()
            E.ResourceChoiceMenu(row.input,options,value(),function(v)changed(module,field.key,v);row.refresh()end)
        end);row.input:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-3);font(row.input:GetFontString(),10)
        row.refresh=function()local label='Choose';for _,v in ipairs(options)do if v.value==value()then label=v.label;break end end;row.input:SetText(label)end;row.refresh()
    elseif kind=='color'then
        row.layoutHeight=30;local label=text(row,field.label,6,-3,10,245);label:SetHeight(24);label:SetJustifyV('MIDDLE')
        local picker=colorSwatch(row);row.input=picker
        picker:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-3)
        picker:SetScript('OnClick',function()openColor(module,field,row.refresh)end)
        row.refresh=function()local r,g,b,a=rgba(value());picker.swatch:SetVertexColor(r,g,b,a)end;row.refresh()
    elseif kind=='readout'then
        local height=field.readoutHeight or 28
        row.layoutHeight=height+20
        local label=text(row,field.label,6,-2,10,328);label:SetHeight(16)
        row.readout=text(row,'',6,-20,9,328);row.readout:SetHeight(height)
        row.refresh=function()row.readout:SetText(field.readout and field.readout()or tostring(value()or''))end;row.refresh()
    elseif kind=='action'then
        local method=field.method or field.action
        local isLock=method=='SetUnlocked'or method=='Unlock'
        local function perform(self)runAction(page,module,field,self)end
        row.sectionReset=(type(method)=='string'and method:match('^Reset')~=nil)or(field.label and field.label:match('^Reset')~=nil)
        if row.sectionReset then
            row.input=resetButton(row,field.label,perform)
            row.layoutHeight=ACTION_HEIGHT;row:SetWidth(ACTION_WIDTH)
            row.input:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
        else
            row.layoutHeight=30;row.input=button(row,field.label,field.width,perform)
            row.input:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3)
        end
        row.action=true;row.refresh=function()end
        if isLock or field.caption then
            local b=row.input
            row.refresh=function()
                local owner=object(module)
                local unlocked=isLock and owner and(owner.IsUnlocked and owner.IsUnlocked()or owner.unlocked)
                local caption=field.caption and field.caption()or unlocked and'Lock layout'or field.label
                b:SetText(caption)
            end
        end
    else row.layoutHeight=26;text(row,field.label or'',2,-3,11);row.refresh=function()end end
    row:SetHeight(row.layoutHeight)
    local message
    if field.override or field.inherit then message=function()return E.ConfigTooltip(module,row.field)end
    else message=E.ConfigTooltip(module,field)end
    row:EnableMouse(true);tip(row,message)
    if row.input then tip(row.input,message)end
    if row.edit then
        tip(row.edit,function()
            local content=type(message)=='function'and message()or message
            if not row.numeric then return content end
            local live=field.applyMode=='live'or field.applyMode==nil and field.stableDrag
            local timing=live and'Drag to preview the change. Enter an exact value.'or'Drag and release to apply. Enter an exact value.'
            return content and (content..'\n\n'..timing)or timing
        end)
    end
    if kind=='action'then row.refresh()end
    return row
end
local function sectionHeader(page,title,width,collapsible,icon,coords)
    width=width or 704
    local h=CreateFrame(collapsible and'Button'or'Frame',nil,page);h:SetSize(width,22)
    h.labelX=coords and 22 or 4
    h.label=text(h,title,h.labelX,-3,12,width-h.labelX-(collapsible and 29 or 6));controls.TextTone(h.label,'accent');h.label:SetHeight(18)
    if coords then
        local art=h:CreateTexture(nil,'ARTWORK');art:SetSize(14,14);art:SetPoint('TOPLEFT',h,'TOPLEFT',4,-3)
        art:SetTexture(icon);art:SetTexCoord(unpack(coords));h.classIcon=art
    end
    if collapsible then
        h.indicator=text(h,'+',width-26,-3,12,20);controls.TextTone(h.indicator,'accent',{.88,.71,.43,1})
        h.indicator:ClearAllPoints();h.indicator:SetPoint('TOPRIGHT',h,'TOPRIGHT',-6,-3)
        tip(h,'Expand or collapse this section. The selected state is saved.')
    end
    h.rule,h.ruleRight=divider(h,'BOTTOM',1,0,.72)
    return h
end
local function sectionGrid(width,columns)
    if not columns then return end
    local count=type(columns)=='table'and #columns or columns
    local total=0
    for i=1,count do total=total+(type(columns)=='table'and columns[i]or 1)end
    local usable=width-12*(count-1)
    local grid,left={},0
    for i=1,count do
        local w=usable*(type(columns)=='table'and columns[i]or 1)/total
        grid[i]={left=left,right=left+w};left=left+w+12
    end
    return grid
end
local function rowMinWidth(row)
    if row.action then return row.input:GetWidth()+12 end
    if row.toggleLabelX then return math.min(340,row.toggleLabelX+labelWidth(row.input.label,row.field.label)+8)end
    if row.compactNumber then return labelWidth(row.label,row.field.suffix or row.field.label)+(row.numberPadding or 62)+row.unitGutter end
    return 340
end
local function setGridWidth(row,width)
    if row.toggleLabelX then
        row:SetWidth(width);row.input.label:SetWidth(width-row.toggleLabelX-6)
        if row.input.SetHitRectInsets then row.input:SetHitRectInsets(0,-math.max(0,width-28),-3,-3)end
    elseif row.compactNumber then
        row:SetWidth(width);row.label:SetWidth(width-(row.numberPadding or 62))
    elseif row.action then row:SetWidth(width)end
end
local function spanColumns(grid,first,width)
    local left=grid[first].left
    local last=first
    while last<#grid and grid[last].right-left<width do last=last+1 end
    return last,grid[last].right-left
end
local function addSchemaBlock(page,module,s,schema,hasPreview)
        local small=s.compact==true or #(s.fields or{})<=4
        local collapsible=s.collapsible==true or (((module=='resources'and schema.collapsibleSections~=false)or schema.collapsibleSections==true)and not small and s.collapsible~=false)
        local id=s.id or s.title
        local prefs=EpochModsStormscionDB.configSectionsV3
        local expanded=prefs and prefs[module]and prefs[module][id]==true
        local block={title=s.title,id=id,icon=s.icon,iconCoords=s.iconCoords,fields=s.fields,rows={},visible=s.visible,searchOnly=s.editorOnly,inlineLayout=s.inlineLayout,collapsed=collapsible and not expanded or false,compact=schema.sectionColumns==2 and small and not s.wide,
            buildContent=s.buildContent,searchText=s.searchText,detailColumns=s.detailColumns,showWhenDisabled=s.showWhenDisabled}
        local width=block.compact and 340 or schema.sectionHeaderWidth or 704
        block.header=sectionHeader(page,s.title,width,collapsible,s.icon,s.iconCoords)
        block.grid=sectionGrid(width,s.columns)
        -- Controls are built on first expansion and retained for later reuse.
        local built=false
        block.build=function()
            if built then return end;built=true
            for _,field in ipairs(block.fields or{})do
                if not field.toolbar and not(hasPreview and previewAction(field))then
                    block.rows[#block.rows+1]=makeControl(page,field.module or module,field)
                end
            end
        end
        if collapsible then
            block.header:SetScript('OnClick',function()
                if page.activeFocus then return end
                block.collapsed=not block.collapsed
                local db=EpochModsStormscionDB
                db.configSectionsV3=db.configSectionsV3 or{version=1}
                db.configSectionsV3[module]=db.configSectionsV3[module]or{}
                db.configSectionsV3[module][id]=not block.collapsed
                page.refresh()
            end)
        elseif not block.searchOnly then block.build()end
        page.blocks[#page.blocks+1]=block
    return block
end
local function fieldVisible(module,field)
    if not field then return true end
    if field.visible and not field.visible()then return false end
    local rule=field.visibleWhen
    if not rule then return true end
    local value=get(module,rule.key)
    if rule.notEquals~=nil then return value~=rule.notEquals end
    return value==rule.equals
end
E.ConfigFieldVisible=fieldVisible
local function layoutPage(page)
    local y=page.startY or-79
    local active=not page.hasMaster or E.ModuleEnabled(page.module)
    local focused,detailX,railBottom
    if E.LayoutConfigFocus then y,focused,detailX,railBottom=E.LayoutConfigFocus(page,y,active)end
    page.activeFocus=focused
    local right=page:GetWidth()-8
    for _,control in ipairs(page.headerActions or{})do
        local visible=not control.toolbarSection or not focused or control.toolbarSection==focused.id
        if active and visible and fieldVisible(control.module or page.module,control.field)then
            local left=right-control:GetWidth()
            control:ClearAllPoints()
            control:SetPoint('TOPLEFT',page,'TOPLEFT',left,-1)
            control:Show()
            right=left-ACTION_GAP
        else control:Hide()end
    end
    local editorAfterControls=page.resourceEditor and active and focused and focused.inlineLayout
    if page.resourceEditor and not editorAfterControls then
        if not active or focused then page.resourceEditor:Hide()
        else
            page.resourceEditor:Show();page.resourceEditor.Refresh()
            page.resourceEditor:ClearAllPoints();page.resourceEditor:SetPoint('TOPLEFT',page,'TOPLEFT',8,y);y=y-page.resourceEditor:GetHeight()-10
        end
    end
    local panelColumn,panelHeight=0,0
    local stacked=E.ConfigStacked()
    local compact=compactView()
    local sectionGap=compact and 2 or 6
    for _,block in ipairs(page.blocks)do
        local visible=(active or block.showWhenDisabled)and(not focused or focused==block)and not block.retired
            and not block.searchOnly and(not block.visible or block.visible())
        if not visible then
            block.header:Hide();for _,row in ipairs(block.rows)do row:Hide()end
            if block.content then block.content:Hide()end
        else
        local inline=block.inlineLayout and page.resourceEditor
        if inline then block.header:Hide()else block.header:Show()end
        local paired=not detailX and block.compact and not stacked
        if not paired and panelColumn>0 then y=y-panelHeight-sectionGap;panelColumn=0;panelHeight=0 end
        local top=y;local x=detailX or 8+(paired and panelColumn*364 or 0)
        local width=detailX and(712-detailX)or block.headerWidth or block.header:GetWidth()
        block.headerWidth=block.headerWidth or block.header:GetWidth()
        block.header:SetWidth(width)
        block.header:ClearAllPoints();block.header:SetPoint('TOPLEFT',page,'TOPLEFT',x,y)
        local rowY=inline and y or y-(compact and 22 or 24)
        if block.header.indicator then
            block.header.indicator:SetText(block.collapsed and'+'or'-')
            if focused then block.header.indicator:Hide()else block.header.indicator:Show()end
        end
        if (focused or not block.collapsed)and block.build then block.build()end
        local column,lineHeight=0,0
        local grid=detailX and sectionGrid(width,block.detailColumns)or not stacked and not detailX and block.grid
        local function applicable(row)
            return (focused or not block.collapsed)and fieldVisible(row.module,row.field)
        end
        rowY=rowY-placeSectionResets(block.rows,page,x+block.header:GetWidth()-2,top-block.header:GetHeight()-3,applicable)
        local function finishLine()
            rowY=rowY-lineHeight;column=0;lineHeight=0
        end
        layoutControlRows(block.rows,applicable,function(row,other,height)
            if row.sectionReset then return end
            if height==30 and row.field and row.field.type~='readout' then
                height=compact and 28 or 30
                row:SetHeight(height)
                if other then other:SetHeight(height)end
            end
            if detailX and not grid then
                row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',x,rowY)
                if row.toggleLabelX then setGridWidth(row,width)end
                rowY=rowY-height
                return
            end
            if grid then
                local minWidth=rowMinWidth(row)
                local last,width=spanColumns(grid,column+1,minWidth)
                if width+.01<minWidth and column>0 then finishLine();last,width=spanColumns(grid,1,minWidth)end
                row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',x+grid[column+1].left,rowY)
                setGridWidth(row,width)
                column=last;lineHeight=math.max(lineHeight,height)
                if column==#grid then finishLine()end
                return
            end
            if other and column>0 then finishLine()end
            local left=x+column*364
            if row.toggleLabelX then setGridWidth(row,340)end
            if other and other.toggleLabelX then setGridWidth(other,340)end
            row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',left,rowY)
            if other then other:ClearAllPoints();other:SetPoint('TOPLEFT',page,'TOPLEFT',left+364,rowY)end
            lineHeight=math.max(lineHeight,height);column=column+(other and 2 or 1)
            if column==((stacked or block.compact) and 1 or 2)then finishLine()end
        end,nil,not stacked and not detailX and not block.compact and not grid)
        local header=block.header
        if column>0 then rowY=rowY-lineHeight end
        if block.buildContent then
            if focused or not block.collapsed then
                block.content=block.content or block.buildContent(page)
                local content=block.content
                content:ClearAllPoints();content:SetPoint('TOPLEFT',page,'TOPLEFT',x,rowY)
                if content.Refresh then content.Refresh()end
                content:Show();rowY=rowY-content:GetHeight()
            elseif block.content then block.content:Hide()end
        end
        if inline and editorAfterControls then
            local editor=page.resourceEditor
            editor:ClearAllPoints();editor:SetPoint('TOPLEFT',page,'TOPLEFT',x,rowY-8)
            editor:Show();editor.Refresh();rowY=rowY-editor:GetHeight()-8
        end
        header.label:SetWidth(math.max(54,header:GetWidth()-header.labelX-(header.indicator and 29 or 2)-5))
        if paired then
            panelHeight=math.max(panelHeight,top-rowY);panelColumn=panelColumn+1
            if panelColumn==2 then y=top-panelHeight-sectionGap;panelColumn=0;panelHeight=0 end
        else y=rowY-sectionGap end
        end
    end
    if panelColumn>0 then y=y-panelHeight-sectionGap end
    if railBottom then y=math.min(y,railBottom)end
    page.contentHeight=math.max(526,-y+12);page:SetHeight(page.contentHeight)
    local f=E.configWindow;if f.pages[f.selectedTab]==page and not(f.searchResults and f.searchResults:IsShown())then
        if E.ConfigSearch then E.ConfigSearch.UpdateVisibility(page)end
        f.content:SetHeight(page.contentHeight);f.UpdateScrollRange()
    end
end
local sectionPriority={
    bags={'unified','Sorting','search','Equipment quality borders','Hearthstone position'},
    resources={'layout','segments','text','lane_appearance','shield'},
    nameplates={'appearance','debuffs','buffs','auraIcons'},
    playerframe={'Health and power bars','Health and power values','Portraits','healing_link','Visibility outside combat',
        'Five-second rule','power_tickers','Blizzard cast bar','Action button range and mana'},
    auras={'Buffs','Both aura rows','Debuffs','Debuff backdrop','Debuff type colors','Debuff type priority',
        'Blizzard aura frames'},
    auraTrackers={'tracker_spells_1','tracker_spells_2','tracker_combatTimers','tracker_triggers','tracker_colors','tracker_missing','tracker_procs','tracker_priorityDebuffs','tracker_cooldowns','tracker_effects'},
    alerts={'Loss of Control','control_categories','Incoming control announcements','Announce selected effects',
        'Outgoing interrupts','Low resource and potion cooldown','Announcement routing','Troubleshooting'},
    automation={'autoSort','fastloot','sell','repair','consumableMacros','restocking','quests','gossip'},
    chat={'layout','history','input','colors'},
    cooldowns={'cooldown_numbers','cooldown_swipes'},
}
local function orderSections(module,sections)
    local order=sectionPriority[module];if not order then return end
    local rank,original={},{}
    for i,key in ipairs(order)do rank[key]=i end
    if module=='automation'and UnitClass then
        local _,class=UnitClass('player')
        if class then rank['reagents'..class]=#order+1 end
    end
    for i,section in ipairs(sections)do original[section]=i end
    table.sort(sections,function(a,b)
        local x,y=rank[a.id or a.title]or math.huge,rank[b.id or b.title]or math.huge
        if x==y then return original[a]<original[b]end
        return x<y
    end)
end
function E.BuildCPAPage(page,index)
    local route=routes[index]
    local module=route and route.module
    local schema=C.schemas and C.schemas[module]or{}
    page.module=module;page.controls={};page.blocks={};page.built=true;page.focusSections=schema.focusSections
    page.hideFocusPreview=schema.hideFocusPreview
    local title=(route and route.title)or schema.title or 'Module'
    if not next(schema)then
        if not page.missingSchemaPanel then
            local panel=CreateFrame('Frame',nil,page);panel:SetAllPoints(page);page.missingSchemaPanel=panel
            text(panel,title,5,-7,12,704)
            text(panel,'Settings are unavailable because this module did not finish loading. Check the first addon error, then retry.',5,-34,10,704):SetHeight(45)
            local retry=button(panel,'Retry settings',nil,function()page.refresh()end);retry:SetPoint('TOPLEFT',panel,'TOPLEFT',5,-86)
        end
        page.missingSchemaPanel:Show()
        page.refresh=function()if C.schemas and C.schemas[module]and next(C.schemas[module])then E.BuildCPAPage(page,index)end end
        page.contentHeight=526;page:SetHeight(526);return
    end
    if page.missingSchemaPanel then page.missingSchemaPanel:Hide()end
    page.hasMaster=hasModuleMaster(schema);page.headerActions={}
    local master=checkButton(page);master:SetPoint('TOPLEFT',page,'TOPLEFT',5,-2)
    text(master,'Enable '..title,25,-2,11,550);if not schema.noMaster then master:SetChecked(E.ModuleEnabled(module))end
    if master.SetHitRectInsets then master:SetHitRectInsets(-3,-math.min(300,#title*7+52),-3,-3)end
    master:SetScript('OnClick',function(self)changed(module,'enabled',not not self:GetChecked())end);page.enabled=master
    if not page.hasMaster then master:Hide();text(page,title,5,-7,12,704)end
    local description=schema.description or schema.note
    page.description=description;page.startY=-38
    tip(master,description or E.ConfigTooltip(module,{key='enabled',label='Enable '..title}))
    local previewOwner=object(module);local hasPreview=previewOwner and type(previewOwner.Preview)=='function'
    local lockAction
    if not schema.hideActions then
        for _,action in ipairs(schema.actions or{})do
            local method=action.method or action.action
            if method=='SetUnlocked'or method=='Unlock'then lockAction=action;break end
        end
        if not lockAction and previewOwner and previewOwner.Unlock then
            lockAction={label='Unlock / lock positions',method='Unlock'}
        end
    end
    local actions={}
    if not schema.hideActions then
        for _,action in ipairs(schema.actions or{})do if action~=lockAction and not previewAction(action)then actions[#actions+1]=action end end
        if #actions==0 and previewOwner and previewOwner.ResetPositions then actions[1]={label='Reset positions',method='ResetPositions'}end
    end
    local function addHeaderRow(action,section)
        local row=makeControl(page,action.module or module,action)
        row.toolbarSection=section
        local width=row.input:GetWidth()
        row.layoutHeight=ACTION_HEIGHT;row:SetSize(width,row.layoutHeight)
        row.input:ClearAllPoints();row.input:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
        page.headerActions[#page.headerActions+1]=row
        return row.input
    end
    if #actions==1 and(actions[1].method or actions[1].action)=='ResetPositions'then
        local action=table.remove(actions,1)
        page.resetPosition=addHeaderRow({type='action',label=action.label,method='ResetPositions',visible=action.visible})
    end
    if lockAction then
        page.lock=addHeaderRow({type='action',label=lockAction.toolbarLabel or 'Arrange frames',width=108,method=lockAction.method or lockAction.action,
            arrange=not lockAction.ownArrange and E.Setup and module or nil,visible=lockAction.visible,
            tooltip=lockAction.tooltip or 'Move or resize the frames in this module. Lock the layout to save their positions.'})
    elseif E.Setup and (module=='playerframe' or module=='bags')then
        local bags=module=='bags'
        page.lock=addHeaderRow({type='action',label=bags and'Arrange backpack'or'Arrange unit frames',
            arrange=module,visible=bags and function()return get('bags','unified.enabled',false)end or nil,
            tooltip=bags and'Move or resize the unified backpack.'or'Move or resize the player, target and target-of-target frames.'})
    end
    if hasPreview and not schema.hidePreview then
        local row={};page.preview=row
        local control=button(page,'Preview',108,function()
            local wanted=not E.IsModulePreviewActive(module);local ok,message=E.SetModulePreview(module,wanted)
            if not ok and message then E.Print(message)end;row.refresh()
            if ok then page.previewOwned=wanted;layoutPage(page)end
        end)
        row.input=control
        page.headerActions[#page.headerActions+1]=control
        if previewOwner.CanPreview then control.field={visible=previewOwner.CanPreview}end
        row.refresh=function()
            local active=E.IsModulePreviewActive(module)
            control:SetText(active and'Stop preview'or'Preview')
            tip(control,active and('Hide '..title..' preview')or('Show '..title..' preview'))
            if not active then page.previewOwned=nil end
        end
        row.refresh()
    end
    if page.preview or module=='displays'then page:SetScript('OnHide',function()
        if page.previewOwned then
            page.previewOwned=false;E.SetModulePreview(module,false);page.preview.refresh()
        elseif module=='displays' and E.TextDisplays then E.TextDisplays.StopPreview()end
    end)end
    local sections={};for _,s in ipairs(schema.sections or{})do sections[#sections+1]=s end
    if module=='playerframe'and C.schemas and C.schemas.timers then for _,s in ipairs(C.schemas.timers.sections or{})do sections[#sections+1]=s end end
    if schema.colors then
        local s={title='Debuff type colors',fields={}};local keys={};for k in pairs(schema.colors.labels)do keys[#keys+1]=k end;table.sort(keys)
        for _,k in ipairs(keys)do s.fields[#s.fields+1]={key=schema.colors.key..'.'..k,label=schema.colors.labels[k],type='color',default=schema.colors.defaults and schema.colors.defaults[k]}end
        sections[#sections+1]=s
    end
    orderSections(module,sections)
    for _,section in ipairs(sections)do
        for _,field in ipairs(section.fields or{})do
            if field.toolbar then addHeaderRow(field,field.toolbar~='module'and(section.id or section.title)or nil)end
        end
    end
    EpochModsStormscionDB.sections=EpochModsStormscionDB.sections or{}
    for _,section in ipairs(sections)do addSchemaBlock(page,module,section,schema,hasPreview)end
    if schema.priority then
        local priority=schema.priority;local block={title='Debuff type priority',rows={}}
        block.header=sectionHeader(page,block.title)
        for slot=1,#priority.options do
            local position=slot;local row=CreateFrame('Frame',nil,page);row.layoutHeight=28;row:SetSize(340,28)
            row.label=text(row,'',2,-7,10,205);row.label:SetHeight(21)
            local function move(direction)
                local old=get(module,priority.key,priority.options);local owner=object(module)
                if owner and owner.MoveDebuffPriority then owner.MoveDebuffPriority(old[position],direction)
                else local values={};for i,v in ipairs(old)do values[i]=v end
                    local destination=math.max(1,math.min(#values,position+direction))
                    values[position],values[destination]=values[destination],values[position];changed(module,priority.key,values)
                end
                if C.RequestApply then C.RequestApply(module)end
                for _,r in ipairs(block.rows)do r.refresh()end
                local rail=page.focusRail
                if rail and rail.selected==block and rail.sample then E.RenderConfigSample(rail.sample,module,block)end
            end
            row.up=iconButton(row,'Move higher in priority','up',function()move(-1)end)
            row.down=iconButton(row,'Move lower in priority','down',function()move(1)end);row.down:SetPoint('TOPRIGHT',row,'TOPRIGHT',-2,-1)
            row.up:SetPoint('RIGHT',row.down,'LEFT',-ACTION_GAP,0)
            row.refresh=function()
                local values=get(module,priority.key,priority.options);row.label:SetText(position..': '..tostring(values[position]))
                if position==1 then row.up:Disable()else row.up:Enable()end
                if position==#values then row.down:Disable()else row.down:Enable()end
            end
            row.refresh();block.rows[#block.rows+1]=row
        end
        page.blocks[#page.blocks+1]=block;page.priority=block
        orderSections(module,page.blocks)
    end
    if #actions>0 then
        local block={title=module=='bags'and'Bag organization'or'Positioning',rows={},positioning=true}
        block.header=sectionHeader(page,block.title)
        for _,a in ipairs(actions)do block.rows[#block.rows+1]=makeControl(page,module,{type='action',label=a.label,method=a.method or a.action,visible=a.visible})end
        page.blocks[#page.blocks+1]=block
    end
    local ordered={}
    for _,block in ipairs(page.blocks)do if block.positioning then ordered[#ordered+1]=block end end
    for _,block in ipairs(page.blocks)do if not block.positioning then ordered[#ordered+1]=block end end
    page.blocks=ordered
    if module=='resources'and E.CreateResourceLayoutEditor then page.resourceEditor=E.CreateResourceLayoutEditor(page)end
    page.refresh=function()
        if page.preview then
            if not schema.noMaster and not E.ModuleEnabled(module)and E.IsModulePreviewActive(module)then E.SetModulePreview(module,false);page.previewOwned=false end
            page.preview.refresh()
        end
        local active=not page.hasMaster or E.ModuleEnabled(module)
        if page.hasMaster then master:SetChecked(active)end
        if active or module=='stormbar' then
            for _,row in ipairs(page.controls)do row.refresh()end
        elseif module=='resources'and E.RefreshResourceDetails then
            E.RefreshResourceDetails()
        end
        layoutPage(page)
        if active and page.pendingInspector and page:IsShown()then
            local open=page.pendingInspector;page.pendingInspector=nil
            if page.searchPrerequisite then page.searchPrerequisite:Hide()end
            open()
        end
    end
    layoutPage(page)
end
-- New independent bars can be created after the module page was built.
-- Register only their lazy search metadata; never rebuild existing controls.
function E.AddResourceSearchSection(section)
    local f=E.configWindow;local page=f and f.pages[6]
    if not page or not page.built or not page.blocks or not section then return end
    local id=section.id or section.title
    if E.ConfigSearch then E.ConfigSearch.Invalidate()end
    for _,block in ipairs(page.blocks)do if block.id==id then
        block.retired=nil;block.fields=section.fields
        return block
    end end
    local searchSection={};for k,v in pairs(section)do searchSection[k]=v end;searchSection.editorOnly=true
    local block=addSchemaBlock(page,'resources',searchSection,C.schemas.resources or{},page.preview~=nil)
    block.header:Hide()
    return block
end
function E.RemoveResourceSearchSection(id)
    local f=E.configWindow;local page=f and f.pages[6]
    if not page or not page.blocks then return end
    if E.ConfigSearch then E.ConfigSearch.Invalidate()end
    for _,block in ipairs(page.blocks)do if block.id==id then
        block.retired=true;block.header:Hide();for _,row in ipairs(block.rows)do row:Hide()end
        return block
    end end
end
-- Shared original-client widgets for the lazy Resources layout/details UI.
E.ResourceConfigUI={Text=text,Divider=divider,Button=button,IconButton=iconButton,ActionWidth=ACTION_WIDTH,ActionHeight=ACTION_HEIGHT,Dropdown=dropdown,Check=checkButton,TypeGlyph=typeGlyph,SpellSearchButton=spellSearchButton,Font=font,Field=makeControl,Get=get,Set=changed,Tip=tip,EditBox=editBox,OpenColor=openColor,ColorSwatch=colorSwatch,LayoutPage=layoutPage,PairControls=pairControls,LayoutControlRows=layoutControlRows,PlaceSectionResets=placeSectionResets}
E.ResourceConfigUI.FieldValue=fieldValue
E.ResourceConfigUI.SetToggle=setToggle

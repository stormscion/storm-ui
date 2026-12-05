-- Shared live picker for spell fields, spell lists and configurable actions.
do
local E=EpochModsStormscion
local U=E and E.ResourceConfigUI
if not U then return end
local COLUMNS, ROWS, LIMIT, BATCH = 3, 5, 96, 700
local PAGE_SIZE=COLUMNS*ROWS
local WIDTH,HEIGHT=704,278
local CELL_WIDTH=224
local QUESTION = [[Interface\Icons\INV_Misc_QuestionMark]]
local popup

local function repaint(frame, status)
    local pages=math.max(1,math.ceil(#frame.results/PAGE_SIZE))
    frame.page=math.min(frame.page,pages)
    local offset=(frame.page-1)*PAGE_SIZE
    for index,button in ipairs(frame.rows) do
        local result=frame.results[offset+index]
        if result~=button.result then E.HideConfigTooltip(button)end
        button.result=result
        if result then
            local id,name,detail,icon,value
            if type(result)=='table' then
                id,name,detail,icon,value=result.id,result.name,result.detail,result.icon,result.value
            else
                id,value=result,result
                name,detail,icon=GetSpellInfo(id)
            end
            button.id=id
            button.value=value
            button.name:SetText(name or tostring(id))
            button.detail:SetText(detail or '')
            button.number:SetText(id and tostring(id) or '')
            button.art:SetTexture(icon or QUESTION)
            button:Show()
        else
            button.id,button.value=nil,nil
            button:Hide()
        end
    end
    frame.status:SetText(status or ('Page '..frame.page..' of '..pages))
    if frame.page>1 then frame.back:Enable() else frame.back:Disable() end
    if frame.page<pages then frame.next:Enable() else frame.next:Disable() end
end

local function lookup(frame, id, name)
    if #frame.results>=LIMIT or frame.seen[id] then return end
    name=name or GetSpellInfo(id)
    if not name or not name:lower():find(frame.query,1,true) then return end
    frame.seen[id]=true
    frame.results[#frame.results+1]=id
end

local function searchSpellbook(frame)
    if not GetNumSpellTabs or not GetSpellTabInfo or not GetSpellLink then return end
    for index=1,GetNumSpellTabs() do
        local _,_,offset,count=GetSpellTabInfo(index)
        if offset and count then
            for slot=offset+1,offset+count do
                local link=GetSpellLink(slot,BOOKTYPE_SPELL or 'spell')
                local id=link and tonumber(link:match('spell:(%d+)'))
                if id then lookup(frame,id) end
            end
        end
    end
end

local function finish(frame, message)
    frame:SetScript('OnUpdate',nil)
    frame.statusMessage=message
    repaint(frame,message)
end

local function start(frame)
    frame.pending=nil
    if frame.find then
        if frame.query=='' then finish(frame,frame.findPrompt or 'Type to search spells, macros and items');return end
        local results=frame.find(frame.query)
        for i=1,math.min(#results,LIMIT) do frame.results[i]=results[i] end
        finish(frame,#frame.results==0 and (frame.findEmpty or 'No matching actions') or nil)
        return
    end
    local id=tonumber(frame.query:match('^%d+$'))
    if id then
        if GetSpellInfo(id) then frame.results[1]=id end
        finish(frame,not frame.results[1] and 'Spell ID not found on this client' or nil)
        return
    end
    searchSpellbook(frame)
    if #frame.query<2 then
        finish(frame,'Type at least two letters to search spells')
        return
    end
    if not E.SpellSearchRanges then
        finish(frame,#frame.results==0 and 'No matching spellbook entries. You can also search by spell ID.' or nil)
        return
    end
    frame.ranges=E.SpellSearchRanges:gmatch('(%d+) (%d+)')
    frame.scanID=nil
end

local function advance(frame,elapsed)
    if frame.pending then
        frame.pending=frame.pending-elapsed
        if frame.pending>0 then return end
        start(frame)
        if not frame.ranges then return end
    end
    local before=#frame.results
    local clock=debugprofilestop
    local deadline=clock and clock()+1.5
    for index=1,BATCH do
        if #frame.results==LIMIT then
            frame.ranges=nil
            finish(frame,'96 matches. Type more of the spell name to narrow the list.')
            return
        end
        if not frame.scanID or frame.scanID>frame.rangeEnd then
            local first,last=frame.ranges()
            if not first then
                frame.ranges=nil
                finish(frame,#frame.results==0 and 'No matching client spells' or nil)
                return
            end
            frame.scanID,frame.rangeEnd=tonumber(first),tonumber(last)
        end
        lookup(frame,frame.scanID)
        frame.scanID=frame.scanID+1
        if deadline and index%32==0 and clock()>=deadline then break end
    end
    if #frame.results~=before or not frame.scanning then
        frame.scanning=true
        repaint(frame,'Searching client spells…')
    end
end

local function restart(frame)
    frame.query=(frame.input:GetText() or ''):lower():match('^%s*(.-)%s*$')
    frame.pending=.12
    frame.ranges=nil
    frame.scanning=nil
    frame.statusMessage=nil
    for index=#frame.results,1,-1 do frame.results[index]=nil end
    for id in pairs(frame.seen) do frame.seen[id]=nil end
    frame.page=1
    repaint(frame,'Searching…')
    frame:SetScript('OnUpdate',advance)
end

local function selectResult(frame,value)
    if not value or not frame.choose then return end
    local choose=frame.choose
    frame:Hide()
    choose(value)
end

local function build()
    local frame=CreateFrame('Frame','StormUISpellSearch',UIParent)
    frame.rows,frame.results,frame.seen={},{},{}
    frame:SetSize(WIDTH,HEIGHT)
    frame:SetFrameStrata('TOOLTIP')
    frame:SetFrameLevel(120)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],
        edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=8,
        insets={left=2,right=2,top=2,bottom=2}})
    frame:SetBackdropColor(.035,.045,.055,1)
    frame:SetBackdropBorderColor(.65,.65,.65,1)
    frame:Hide()
    local label=U.Text(frame,'Find a spell by name or ID',10,-7,10,296)
    label:SetHeight(16)
    frame.title=label
    local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT',frame,'TOPRIGHT',0,0)
    close:SetScript('OnClick',function()frame:Hide()end)
    frame.input=U.EditBox(frame,WIDTH-20,24)
    frame.input:SetPoint('TOPLEFT',frame,'TOPLEFT',10,-26)
    if frame.input.SetMaxLetters then frame.input:SetMaxLetters(80) end
    frame.input:SetScript('OnTextChanged',function()if frame:IsShown()then restart(frame)end end)
    frame.input:SetScript('OnEscapePressed',function()frame:Hide()end)
    frame.input:SetScript('OnEnterPressed',function()
        local row=frame.rows[1]
        selectResult(frame,row.value)
    end)
    for index=1,PAGE_SIZE do
        local row=CreateFrame('Button',nil,frame)
        local column=(index-1)%COLUMNS
        local line=math.floor((index-1)/COLUMNS)
        row:SetSize(CELL_WIDTH,34)
        row:SetPoint('TOPLEFT',frame,'TOPLEFT',10+column*(CELL_WIDTH+6),-55-line*38)
        row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
        row.art=row:CreateTexture(nil,'ARTWORK')
        row.art:SetSize(24,24)
        row.art:SetPoint('LEFT',row,'LEFT',3,0)
        row.art:SetTexCoord(.08,.92,.08,.92)
        row.name=U.Text(row,'',34,-3,10,184)
        row.name:SetHeight(16)
        row.detail=U.Text(row,'',34,-18,9,115)
        row.detail:SetHeight(14)
        row.detail:SetTextColor(.72,.76,.82,1)
        row.number=U.Text(row,'',151,-18,9,67)
        row.number:SetHeight(14)
        row.number:SetJustifyH('RIGHT')
        row:SetScript('OnClick',function(self)selectResult(frame,self.value)end)
        U.Tip(row,function(self)
            if self.value then return self.name:GetText(),self.id end
        end)
        frame.rows[index]=row
    end
    local function turn(offset)
        frame.page=math.max(1,math.min(math.ceil(#frame.results/PAGE_SIZE),frame.page+offset))
        repaint(frame,frame.ranges and 'Searching client spells…' or frame.statusMessage)
    end
    frame.status=U.Text(frame,'',10,-252,9,266)
    frame.status:SetHeight(20)
    frame.back=U.Button(frame,'<',U.ActionWidth,function()turn(-1)end)
    frame.next=U.Button(frame,'>',U.ActionWidth,function()turn(1)end)
    frame.back:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-48,6)
    frame.next:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-10,6)
    frame:EnableMouseWheel(true)
    frame:SetScript('OnMouseWheel',function(_,delta)turn(-delta)end)
    frame:SetScript('OnHide',function(self)
        if self.anchor and E.SetConfigPopupCatcher then E.SetConfigPopupCatcher()end
        self.input:ClearFocus()
        E.HideConfigTooltip(self)
        self:SetScript('OnUpdate',nil)
        self.choose,self.anchor,self.ranges,self.pending,self.find=nil,nil,nil,nil,nil
    end)
    UISpecialFrames=UISpecialFrames or{}
    UISpecialFrames[#UISpecialFrames+1]=frame:GetName()
    return frame
end

function E.HideSpellSearch()
    if popup then popup:Hide() end
end

function E.ShowSpellSearch(anchor,choose,options)
    popup=popup or build()
    if popup:IsShown()and popup.anchor==anchor then popup:Hide();return end
    if E.HideChoiceMenu then E.HideChoiceMenu() end
    popup:Hide()
    popup.anchor,popup.choose=anchor,choose
    popup.find=options and options.find
    popup.findPrompt,popup.findEmpty=options and options.prompt,options and options.empty
    popup.title:SetText(options and options.title or 'Find a spell by name or ID')
    if E.GetConfigScale then popup:SetScale(E.GetConfigScale()) end
    if E.PlaceConfigPopup then E.PlaceConfigPopup(popup,anchor,WIDTH,HEIGHT)
    else popup:ClearAllPoints();popup:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',0,-4)end
    popup.input:SetText('')
    popup:Show()
    if E.SetConfigPopupCatcher then E.SetConfigPopupCatcher(popup,E.HideSpellSearch)end
    restart(popup)
    popup.input:SetFocus()
end
end

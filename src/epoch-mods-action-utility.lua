local E = EpochModsStormscion
local I = E.Interface
if not I then return end
local WHITE = [[Interface\Buttons\WHITE8X8]]
local BORDER = [[Interface\Tooltips\UI-Tooltip-Border]]
local FADE, CLOSE_DELAY = .12, .22

function I.CreateUtilityTray(host)
    local trigger = CreateFrame('Button', nil, host)
    local body = CreateFrame('Frame', 'StormUIUtilityTray', host)
    local tray = {body=body,trigger=trigger}
    local active, editing, pinned, closeAt, target = false, false, false, nil, 0
    local from, changedAt, progress = 0, 0, 0

    body:SetFrameStrata('DIALOG')
    body:SetClampedToScreen(true)
    body:EnableMouse(true)
    body:SetBackdrop({bgFile=[[Interface\RaidFrame\UI-RaidFrame-GroupBg]],edgeFile=BORDER,edgeSize=12,
        insets={left=3,right=3,top=3,bottom=3}})
    body:SetBackdropColor(.36,.34,.34,.98)
    body:SetBackdropBorderColor(.77,.64,.41,.95)
    body:SetAlpha(0)
    body:Hide()
    UISpecialFrames = UISpecialFrames or {}
    UISpecialFrames[#UISpecialFrames+1] = body:GetName()

    trigger:SetFrameStrata('MEDIUM')
    trigger:RegisterForClicks('LeftButtonUp','RightButtonUp')
    trigger:SetAllPoints(host)
    trigger:SetBackdrop({bgFile=WHITE,edgeFile=BORDER,edgeSize=11,insets={left=2,right=2,top=2,bottom=2}})
    trigger:SetBackdropColor(.09,.09,.095,1)
    trigger:SetBackdropBorderColor(.73,.62,.44,1)
    local icon = trigger:CreateTexture(nil,'ARTWORK')
    icon:SetPoint('TOPLEFT',trigger,'TOPLEFT',5,-5)
    icon:SetPoint('BOTTOMRIGHT',trigger,'BOTTOMRIGHT',-5,5)
    icon:SetTexture([[Interface\Icons\INV_Misc_Gear_01]])
    icon:SetTexCoord(.08,.92,.08,.92)
    local arrow = trigger:CreateTexture(nil,'OVERLAY')
    arrow:SetPoint('BOTTOMRIGHT',trigger,'BOTTOMRIGHT',-2,2)
    arrow:SetSize(10,10)
    arrow:SetTexture([[Interface\Buttons\UI-SpellbookIcon-NextPage-Up]])
    trigger:SetHighlightTexture(WHITE,'ADD')
    trigger:GetHighlightTexture():SetVertexColor(.69,.54,.29,.2)
    trigger:Hide()

    local function setTarget(value,now)
        if value==target then return end
        from,changedAt,target=progress,now,value
        if value==1 then body:Show()end
    end
    local function tick()
        local now=GetTime()
        if editing or pinned or trigger:IsMouseOver() or (body:IsShown() and body:IsMouseOver())then
            closeAt=nil
            setTarget(1,now)
        elseif target==1 then
            closeAt=closeAt or now+CLOSE_DELAY
            if now>=closeAt then setTarget(0,now)end
        end
        if progress~=target then
            local p=math.min(1,(now-changedAt)/FADE)
            progress=from+(target-from)*p*p*(3-2*p)
            body:SetAlpha(progress)
        end
        if progress==0 and target==0 then body:Hide()
        elseif progress==1 and (editing or pinned)then trigger:SetScript('OnUpdate',nil)end
    end
    local function wake()
        trigger:SetScript('OnUpdate',tick)
    end
    trigger:SetScript('OnEnter',function(self)
        if not active then return end
        setTarget(1,GetTime());wake()
        if GameTooltip then
            GameTooltip:SetOwner(self,'ANCHOR_CURSOR_RIGHT',5,2)
            GameTooltip:SetText('Utility menu')
            GameTooltip:AddLine(pinned and 'Click to unpin' or 'Click to pin open',1,1,1)
            GameTooltip:AddLine('Right-click for Storm UI shortcuts.',1,1,1)
            GameTooltip:Show()
        end
    end)
    trigger:SetScript('OnLeave',function(self)
        if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end
    end)
    trigger:SetScript('OnClick',function(self,button)
        if not active then return end
        if button=='RightButton'then if E.OpenQuickMenu then E.OpenQuickMenu(self)end;return end
        pinned=not pinned;setTarget(1,GetTime());wake()
    end)
    body:SetScript('OnHide',function()
        pinned,closeAt,target,progress=false,nil,0,0
        body:SetAlpha(0)
        trigger:SetScript('OnUpdate',nil)
    end)

    function tray:Arrange(width,height,size,direction,opacity,edit)
        active,editing=true,edit
        trigger:SetAlpha(opacity)
        trigger:Show()
        body:SetSize(width,height)
        local x,y=host:GetCenter()
        local room
        local vertical=direction>=3
        if x and y then room=vertical and {y,UIParent:GetHeight()-y} or {UIParent:GetWidth()-x,x} end
        local side=direction%2==1 and 1 or 2
        if room and room[side]<(vertical and height or width)+size/2 and room[3-side]>room[side]then side=3-side end
        body:ClearAllPoints()
        if vertical then
            local edge=side==1 and 'TOP' or 'BOTTOM'
            body:SetPoint(edge,host,edge=='TOP'and 'BOTTOM'or 'TOP',0,0)
            if side==1 then arrow:SetTexCoord(1,0,0,0,1,1,0,1)
            else arrow:SetTexCoord(0,1,1,1,0,0,1,0)end
        else
            local edge=side==1 and 'LEFT'or 'RIGHT'
            body:SetPoint(edge,host,edge=='LEFT'and 'RIGHT'or 'LEFT',0,0)
            arrow:SetTexCoord(side==1 and 0 or 1,side==1 and 1 or 0,0,1)
        end
        if editing then
            target,progress=1,1
            body:SetAlpha(1);body:Show()
            trigger:SetScript('OnUpdate',nil)
        elseif body:IsShown()then wake()end
    end

    function tray:Deactivate()
        if not active then return end
        active,editing=false,false
        body:Hide();trigger:Hide()
        trigger:SetScript('OnUpdate',nil)
    end

    return tray
end

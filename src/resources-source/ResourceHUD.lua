-- CPA resource HUD. Independent frames and settings; never alters unit frames.
-- Segment artwork: Matt Underation / Priest Shield Visualizer.
local _, ns = ...
local HUD = {}
ns.ResourceHUD = HUD
local MEDIA = [[Interface\AddOns\CompactPlayerAuras\Media\ResourceHUD\]]
local FONT = [[Interface\AddOns\CompactPlayerAuras\Media\Clean.ttf]]
local fontLabels={'Match shield font','CPA font','Friz Quadrata','Arial Narrow','Morpheus','Skurri'}
local fontFiles={false,FONT,[[Fonts\FRIZQT__.TTF]],[[Fonts\ARIALN.TTF]],[[Fonts\MORPHEUS.TTF]],[[Fonts\SKURRI.TTF]]}
local parallelKeys={scale=true,spacing=true,curvature=true,horizontal=true,mirror=true,x=true,y=true}
local BASE_COUNT,COUNT = 20,20
local ABBREVIATIONS={breakpointData={{breakpoint=1000,abbreviation='k',
    significandDivisor=100,fractionDivisor=10,abbreviationIsGlobal=false}}}
local meters, db, refreshOptions = {}, nil, nil
local events
local resourceEvents={'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD',
    'UNIT_HEALTH','UNIT_MAXHEALTH','UNIT_POWER_UPDATE','UNIT_MAXPOWER','UNIT_DISPLAYPOWER','UNIT_AURA','UNIT_SPELLCAST_SUCCEEDED',
    'UNIT_SPELLCAST_START','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_FAILED',
    'UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_CHANNEL_STOP'}
local eventsEnabled
local InitTimers, LayoutTimers, RefreshTimers, StopTimers, StartFiveSecond
local RefreshCast, LayoutCast
local castFlash,castFlashSerial=nil,0
local castResetDuration
local castPending=false
local castScheduleSerial=0
local ScheduleCastCompletion
local ApplyHealthOpacity
local fiveSecondExpires=0
local preview, unlocked = false, false
local styles = {'Rectangles','Soft chevrons','Curved rectangles'}
local files = {'Segment','SegmentChevron','SegmentCurved'}
local defaults = {
    enabled=true, x=-110, y=-100, scale=1, width=28, height=11.25,
    spacing=9, curvature=1, mirror=false, horizontal=false, reverse=false,
    style=1, color={0.15,0.85,0.25,1}, background={0.12,0.12,0.12,0.45},
    textColor={1,1,1,1}, textMode=3, fontSize=14, outline=2,
    textX=0, textY=0, visibility=1, textFont=1,textScale=80,textInherit=true,textEnabled=true,
    renewLine=true,spiritTapLine=true,fiveSecondLine=true,shieldFade=true,lowHealthOpacity=true,
    lowAlert=true,lowFlash=true,flashMinimum=65,lowColor={1,0.15,0.15,0.95},
}
local function clone(value)
    if type(value)~='table' then return value end
    local result={}; for k,v in pairs(value) do result[k]=clone(v) end
    return result
end
local function Init()
    if db then return end
    CompactPlayerAurasDB=CompactPlayerAurasDB or {}
    local saved=CompactPlayerAurasDB.resourceHUD
    if type(saved)~='table' then saved={};CompactPlayerAurasDB.resourceHUD=saved end
    db=saved
    if db.enabled==nil then db.enabled=true end
    if db.moveTogether==nil then db.moveTogether=true end
    for _,kind in ipairs({'health','mana'}) do
        local d=clone(defaults)
        if kind=='mana' then d.x=110;d.mirror=true;d.color={0.1,0.45,1,1};d.lowColor={1,1,1,0.95} end
        if type(db[kind])~='table' then db[kind]={} end
        for k,v in pairs(d) do if db[kind][k]==nil then db[kind][k]=v end end
        if db[kind].textColorMode==nil then db[kind].textColorMode=db[kind].textInherit and 1 or 2 end
    end
    local pairDefaults={layoutStyle=2,parallelSwapped=false,parallelDirection=2,parallelOpposite=true,sharedScale=1,
        oocFade=true,oocOpacity=50,timerLines=true,
        castEnabled=true,castLocation=2,castColor={0.15,0.85,0.25,1},castSpark=true,
        castSparkSize=8,castSparkOpacity=90,castBackgroundOpacity=70,
        castEndMarker=true,castEndOpacity=95,castWidth=6,castResultFlash=true,
        manaTimerSide=1,castSide=2,manaSpiritOpacity=65,manaRuleOpacity=60,
        parallelDistance=34,parallelCurvature=1,parallelScale=1,parallelSpacing=9,
        parallelHorizontal=false,parallelX=(db.health.x+db.mana.x)/2,
        parallelY=(db.health.y+db.mana.y)/2,segmentCount=20}
    for key,value in pairs(pairDefaults) do if db[key]==nil then db[key]=value end end
    -- Restore below-full OOC dimming without ever hiding the full mana meter.
    if not db.manaOocFadeV2 then db.mana.visibility=4;db.manaOocFadeV2=true end
    if not db.opacityRulesV3 then
        db.health.visibility=3;db.mana.visibility=4
        db.oocFade=true;db.oocOpacity=50
        db.health.shieldFade=true;db.health.lowHealthOpacity=true
        db.opacityRulesV3=true
    end
    if not db.manaLanesV2 then db.castLocation=2;db.manaLanesV2=true end
    if not db.manaLanesV3 then
        db.manaTimerSide=1;db.castSide=2;db.castLocation=2;db.manaLanesV3=true
    end
    if not db.castAppearanceV2 then db.castEndOpacity=95;db.castAppearanceV2=true end
    if not db.castSparkV2 then db.castSparkSize=8;db.castSparkOpacity=90;db.castSparkV2=true end
    if not db.readoutStyleV2 then
        local shield=PriestShieldVisualDB or {}
        local outlines={none=1,outline=2,thick=3}
        for _,kind in ipairs({'health','mana'}) do
            local s=db[kind]
            if s.textY==-112 then s.textY=0
            elseif s.textY~=0 then s.textY=s.textY+(COUNT-1)*s.spacing/2+s.height/2+10 end
            s.outline=outlines[shield.textOutline] or 3
            s.fontSize=tonumber(shield.textFontSize) or 14
        end
        db.readoutStyleV2=true
    end
    if not db.readoutStackV3 then
        for _,kind in ipairs({'health','mana'}) do
            if db[kind].textMode>=3 then db[kind].textMode=5 end
        end
        db.readoutStackV3=true
    end
end
local function SharedValue(key)
    if db.parallel then return db[key] end
    if key=='parallelScale' then return db.sharedScale end
    if key=='parallelCurvature' then return db.health.curvature end
    if key=='parallelSpacing' then return db.health.spacing end
    if key=='parallelHorizontal' then return db.health.horizontal and db.mana.horizontal end
    if key=='parallelX' then return (db.health.x+db.mana.x)/2 end
    if key=='parallelY' then return (db.health.y+db.mana.y)/2 end
    if key=='parallelDistance' then
        local axis=db.health.horizontal and db.mana.horizontal and 'y' or 'x'
        return math.abs(db.health[axis]-db.mana[axis])
    end
    return db[key]
end
local function SetShared(key,value)
    if not db.parallel then
        if key=='parallelScale' then db.sharedScale=value;return end
        local perMeter={parallelCurvature='curvature',parallelSpacing='spacing',parallelHorizontal='horizontal'}
        if perMeter[key] then
            db.health[perMeter[key]]=value;db.mana[perMeter[key]]=value;return
        end
        if key=='parallelX' or key=='parallelY' then
            local axis=key=='parallelX' and 'x' or 'y'
            local delta=value-(db.health[axis]+db.mana[axis])/2
            db.health[axis]=db.health[axis]+delta;db.mana[axis]=db.mana[axis]+delta;return
        end
        if key=='parallelDistance' then
            local axis=db.health.horizontal and db.mana.horizontal and 'y' or 'x'
            local center=(db.health[axis]+db.mana[axis])/2
            local order=db.health[axis]<=db.mana[axis] and -1 or 1
            db.health[axis]=center+order*value/2;db.mana[axis]=center-order*value/2;return
        end
        if key=='parallelDirection' then
            db.health.mirror=value==1;db.mana.mirror=value==1
        end
    end
    db[key]=value
end
local function ReadoutFont(s)
    if s.textFont~=1 then return fontFiles[s.textFont] or FONT end
    local shield=PriestShieldVisualDB or {}
    local standard={friz=fontFiles[3],arial=fontFiles[4],morpheus=fontFiles[5],skurri=fontFiles[6]}
    if standard[shield.textFont] then return standard[shield.textFont] end
    if type(shield.textFont)=='string' and shield.textFont:sub(1,5)=='game:' then return shield.textFont:sub(6) end
    return GameFontNormal:GetFont()
end
function HUD.SwapSides()
    Init()
    if db.parallel then db.parallelSwapped=not db.parallelSwapped
    else
        db.health.x,db.mana.x=db.mana.x,db.health.x
        db.health.y,db.mana.y=db.mana.y,db.health.y
        db.health.mirror,db.mana.mirror=db.mana.mirror,db.health.mirror
    end
    HUD.Apply()
    if refreshOptions then refreshOptions() end
end
local function Percent(kind, curve)
    if kind=='health' then return UnitHealthPercent('player',true,curve) end
    return UnitPowerPercent('player',0,false,curve)
end
local function Current(kind)
    if kind=='health' then return UnitHealth('player') end
    return UnitPower('player',0)
end
local RENEW_IDS={[139]=true,[6074]=true,[6075]=true,[6076]=true,[6077]=true,
    [6078]=true,[10927]=true,[10928]=true,[10929]=true,[25315]=true,[27606]=true}
local SHIELD_IDS={[17]=true,[592]=true,[600]=true,[3747]=true,[6065]=true,[6066]=true,
    [10898]=true,[10899]=true,[10900]=true,[10901]=true,[25217]=true,[25218]=true,
    [48065]=true,[48066]=true}
local LINE_STEPS=96
local function CurvePoint(m,t,extra)
    local g=m.geometry
    local slope=math.cos(math.pi*t)*16*g.curvature*g.mirror*math.pi/((COUNT-1)*g.spacing)
    local normal=1/math.sqrt(1+slope*slope)
    local offset=g.offset+(extra or 0)
    local x=math.sin(math.pi*t)*16*g.curvature*g.mirror+offset*normal
    local y=(t-0.5)*(COUNT-1)*g.spacing-offset*slope*normal
    if g.horizontal then return y,-x end
    return x,y
end
local function GeometryFor(kind)
    local s=db[kind]
    local density=(BASE_COUNT-1)/(COUNT-1)
    local spacing=(db.parallel and db.parallelSpacing or s.spacing)*density
    local curvature=db.parallel and db.parallelCurvature or s.curvature
    local horizontal=db.parallel and db.parallelHorizontal or s.horizontal
    local mirror=s.mirror and -1 or 1
    local posX,posY=s.x,s.y
    if db.parallel then
        mirror=db.parallelDirection==1 and -1 or 1
        if db.parallelOpposite and kind=='mana' then mirror=-mirror end
        posX,posY=db.parallelX,db.parallelY
    end
    local offset=0
    if db.parallel then
        local side=kind=='health' and -1 or 1
        if db.parallelSwapped then side=-side end
        offset=side*db.parallelDistance/2
    end
    return {spacing=spacing,curvature=curvature,mirror=mirror,horizontal=horizontal,
        offset=offset,outside=db.parallel and (mirror==1 and 1 or -1) or (posX<0 and -1 or 1)}
end
local function RibbonGate(m,parent,color)
    local gate=CreateFrame('StatusBar',nil,parent)
    gate:SetMinMaxValues(0,1);gate:SetValue(0)
    gate:SetStatusBarTexture([[Interface\Buttons\WHITE8X8]])
    gate:GetStatusBarTexture():SetAlpha(0)
    local clip=CreateFrame('Frame',nil,gate)
    clip:SetAllPoints(gate:GetStatusBarTexture());clip:SetClipsChildren(true)
    clip:SetFrameLevel(m.visual:GetFrameLevel()+3)
    local stroke={gate=gate,clip=clip,textures={}}
    for i=1,LINE_STEPS do
        local texture=clip:CreateTexture(nil,'OVERLAY')
        texture:SetTexture(MEDIA..'TimerLine.tga','CLAMP','CLAMP','LINEAR')
        texture:SetVertexColor(color[1],color[2],color[3],1)
        texture:SetSnapToPixelGrid(false);texture:SetTexelSnappingBias(0)
        stroke.textures[i]=texture
    end
    return stroke
end
local function LayoutRibbon(m,stroke,side)
    if not m.geometry then return end
    local extra=side*(db[m.kind].width/2+6+(stroke.extraOffset or 0))
    local minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
    for i,texture in ipairs(stroke.textures) do
        local x1,y1=CurvePoint(m,(i-1)/LINE_STEPS,extra)
        local x2,y2=CurvePoint(m,i/LINE_STEPS,extra)
        local dx,dy=x2-x1,y2-y1
        local length=math.max(0.001,math.sqrt(dx*dx+dy*dy))
        local half=(stroke.width or 4)/2
        local nx,ny=dy/length*half,-dx/length*half
        local left,right=math.min(x1,x2)-half,math.max(x1,x2)+half
        local bottom,top=math.min(y1,y2)-half,math.max(y1,y2)+half
        local w,h=right-left,top-bottom
        texture:ClearAllPoints();texture:SetPoint('BOTTOMLEFT',m.root,'CENTER',left,bottom)
        texture:SetSize(w,h)
        -- A feathered strip mapped onto a quad along the curve's tangent.
        texture:SetVertexOffset(1,x2-nx-left,y2-ny-top)
        texture:SetVertexOffset(2,x1-nx-left,y1-ny-bottom)
        texture:SetVertexOffset(3,x2+nx-right,y2+ny-top)
        texture:SetVertexOffset(4,x1+nx-right,y1+ny-bottom)
        minX=math.min(minX,left);maxX=math.max(maxX,right)
        minY=math.min(minY,bottom);maxY=math.max(maxY,top)
    end
    local gate=stroke.gate
    gate:ClearAllPoints();gate:SetPoint('CENTER',m.root,'CENTER',(minX+maxX)/2,(minY+maxY)/2)
    gate:SetSize(maxX-minX,maxY-minY)
    gate:SetOrientation(m.geometry.horizontal and 'HORIZONTAL' or 'VERTICAL')
    gate:SetReverseFill(db[m.kind].reverse)
end
local function LayoutTimerStroke(m,timer,stroke)
    local side=timer.side*m.geometry.outside
    if m.kind=='mana' then
        side=(db.manaTimerSide==1 and -1 or 1)*m.geometry.outside
        if timer.key=='spiritTapLine' then
            stroke.width=4;stroke.clip:SetAlpha(db.manaSpiritOpacity/100)
        elseif timer.key=='fiveSecondLine' then
            stroke.width=2;stroke.extraOffset=-2
            stroke.clip:SetAlpha(db.manaRuleOpacity/100)
        end
    end
    LayoutRibbon(m,stroke,side)
end
local function AuraTimer(m,key,ids,color,side)
    local timer={key=key,side=side}
    timer.preview=RibbonGate(m,m.visual,color);timer.preview.gate:Hide()
    local container=CreateFrame('AuraContainer',nil,m.visual,'CustomAuraContainerTemplate')
    container:SetAllPoints(m.root)
    container:AddAuraSlot(key,'HELPFUL',{
        candidateFilters={includeSpellIDs=ids},
        initializeFrame=function(button)
            button:EnableMouse(false)
            timer.button=button
            timer.live=RibbonGate(m,button,color)
            LayoutTimerStroke(m,timer,timer.live)
            -- Binding protects the bar and descendant textures; their curve
            -- layout is complete before this call.
            button:SetDurationBar(timer.live.gate,{direction=1})
            timer.bound=true
        end,
    })
    container:SetUnit('player');container:SetEnabled(false)
    timer.container=container
    return timer
end
InitTimers=function(m,kind)
    m.kind=kind;m.timers={}
    if kind=='health' then
        m.timers.renew=AuraTimer(m,'renewLine',RENEW_IDS,{0.3,1,0.4},1)
    else
        m.timers.spirit=AuraTimer(m,'spiritTapLine',{[15271]=true},{0.65,0.45,1},1)
        local fsr={key='fiveSecondLine',side=1}
        fsr.live=RibbonGate(m,m.visual,{1,0.35,0.75});fsr.live.gate:Hide()
        -- A narrow overlay straddles Spirit Tap's inner edge. It remains
        -- independently visible even when Spirit Tap is active underneath.
        fsr.live.width=2;fsr.live.extraOffset=-2
        fsr.live.clip:SetFrameLevel(m.visual:GetFrameLevel()+8)
        m.timers.fsr=fsr
    end
    m.cast=RibbonGate(m,m.castLayer,db.castColor)
    m.cast.gate:Hide()
    m.cast.track=RibbonGate(m,m.castLayer,db.castColor)
    m.cast.track.clip:SetFrameLevel(m.visual:GetFrameLevel()+2)
    m.cast.track.gate:Hide()
    local endMarker=CreateFrame('Frame',nil,m.castLayer)
    endMarker:SetAllPoints(m.root);endMarker:SetFrameLevel(m.visual:GetFrameLevel()+4)
    m.cast.endMarker=endMarker
    m.cast.endCap=endMarker:CreateTexture(nil,'OVERLAY')
    m.cast.endCap:SetColorTexture(0.8,1,0.85,1)
    m.cast.endCap:SetSnapToPixelGrid(false);m.cast.endCap:SetTexelSnappingBias(0)
    endMarker:Hide()
    -- Clip a second, brighter ribbon to a small slice at the native fill edge.
    -- The engine moves that slice, even when cast timing values are secret.
    local sparkClip=CreateFrame('Frame',nil,m.castLayer)
    sparkClip:SetClipsChildren(true);sparkClip:SetFrameLevel(m.visual:GetFrameLevel()+4)
    m.cast.sparkClip=sparkClip
    m.cast.sparkStroke={gate=m.cast.gate,textures={}}
    for i=1,LINE_STEPS do
        local texture=sparkClip:CreateTexture(nil,'OVERLAY')
        texture:SetTexture(MEDIA..'TimerLine.tga','CLAMP','CLAMP','LINEAR')
        texture:SetVertexColor(0.95,1,0.95,1)
        texture:SetSnapToPixelGrid(false);texture:SetTexelSnappingBias(0)
        m.cast.sparkStroke.textures[i]=texture
    end
    sparkClip:Hide()
end
LayoutTimers=function(m)
    for _,timer in pairs(m.timers) do
        if timer.preview then LayoutTimerStroke(m,timer,timer.preview) end
        if timer.live then
            if not timer.button then
                LayoutTimerStroke(m,timer,timer.live)
            end
        end
    end
    LayoutCast(m)
end
LayoutCast=function(m)
    local cast=m.cast
    cast.extraOffset=0;cast.sparkStroke.extraOffset=0
    cast.width=db.castWidth;cast.sparkStroke.width=db.castWidth;cast.track.width=db.castWidth
    local side=(db.castSide==1 and -1 or 1)*m.geometry.outside
    LayoutRibbon(m,cast,side);LayoutRibbon(m,cast.sparkStroke,side)
    LayoutRibbon(m,cast.track,side)
    cast.track.gate:SetReverseFill(false)
    cast.track.gate:SetMinMaxValues(0,1);cast.track.gate:SetValue(1)
    for _,texture in ipairs(cast.track.textures) do
        texture:SetVertexColor(db.castColor[1]*0.55,db.castColor[2]*0.55,db.castColor[3]*0.55,db.castBackgroundOpacity/100)
    end
    local x,y=CurvePoint(m,1,side*(db[m.kind].width/2+6))
    local g=m.geometry
    local slope=-16*g.curvature*g.mirror*math.pi/((COUNT-1)*g.spacing)
    cast.endCap:ClearAllPoints();cast.endCap:SetPoint('CENTER',m.root,'CENTER',x,y)
    cast.endCap:SetSize(10,3)
    cast.endCap:SetRotation(-math.atan(slope)-(g.horizontal and math.pi/2 or 0))
    cast.endMarker:SetAlpha(db.castEndOpacity/100)
    -- Cast progress always grows bottom-to-top (left-to-right when horizontal).
    cast.gate:SetReverseFill(false)
    for _,texture in ipairs(cast.textures) do texture:SetVertexColor(unpack(db.castColor)) end
    local clip=cast.sparkClip;local fill=cast.gate:GetStatusBarTexture()
    local size=db.castSparkSize
    clip:ClearAllPoints()
    if m.geometry.horizontal then
        clip:SetPoint('TOPLEFT',fill,'TOPRIGHT',-size/2,0)
        clip:SetPoint('BOTTOMLEFT',fill,'BOTTOMRIGHT',-size/2,0)
        clip:SetWidth(size)
    else
        clip:SetPoint('BOTTOMLEFT',fill,'TOPLEFT',0,-size/2)
        clip:SetPoint('BOTTOMRIGHT',fill,'TOPRIGHT',0,-size/2)
        clip:SetHeight(size)
    end
    clip:SetAlpha(db.castSparkOpacity/100)
end
local function RefreshFiveSecond(m)
    local timer=m.timers.fsr
    if not timer then return end
    local enabled=db.enabled and db.timerLines and db.mana.enabled and db.mana.fiveSecondLine
    local editing=preview or unlocked
    local remaining=math.max(0,fiveSecondExpires-GetTime())
    timer.live.gate:SetMinMaxValues(0,5)
    timer.live.gate:SetValue(editing and 3.25 or remaining)
    timer.live.gate:SetShown(enabled and (editing or remaining>0))
end
RefreshTimers=function(m)
    local active=db.enabled and db.timerLines and db[m.kind].enabled
    local editing=preview or unlocked
    for _,timer in pairs(m.timers) do
        local enabled=active and db[m.kind][timer.key]
        if timer.container then
            local boundEnabled=enabled and not editing
            if timer.boundEnabled~=boundEnabled then
                timer.container:SetEnabled(boundEnabled)
                timer.container:SetShown(boundEnabled)
                timer.boundEnabled=boundEnabled
            end
            timer.preview.gate:SetShown(enabled and editing)
            if enabled and editing then timer.preview.gate:SetValue(0.65) end
        elseif timer.live then
            RefreshFiveSecond(m)
        end
    end
end
StopTimers=function()
    fiveSecondExpires=0
    if events then events:SetScript('OnUpdate',nil) end
    for _,m in pairs(meters) do
        RefreshTimers(m)
        if m.kind=='health' then ApplyHealthOpacity(m) end
    end
    if RefreshCast then RefreshCast(true) end
end
local function Public(value) return not issecretvalue or not issecretvalue(value) end
RefreshCast=function(forceStop)
    if not db then return end
    local enabled=db.enabled and db.castEnabled and not forceStop
    local editing=preview or unlocked
    local duration,hasDuration
    local flashing=enabled and castFlash~=nil and not editing
    local resetting=flashing and castResetDuration~=nil
    if enabled and not editing then
        if type(UnitCastingDuration)=='function' then
            local ok,result=pcall(UnitCastingDuration,'player')
            if ok and (not Public(result) or result~=nil) then duration=result;hasDuration=true end
        end
        if not hasDuration and type(UnitChannelDuration)=='function' then
            local ok,result=pcall(UnitChannelDuration,'player')
            if ok and (not Public(result) or result~=nil) then duration=result;hasDuration=true end
        end
    end
    for kind,m in pairs(meters) do
        local target=db.castLocation==1 and 'health' or 'mana'
        local shown=enabled and kind==target and db[kind].enabled and (editing or hasDuration or flashing)
        local color=flashing and castFlash or db.castColor
        if resetting then
            -- Fade the white completion trail spatially: it starts strongest
            -- at the top of the bar and reaches zero after the first third
            -- of its top-to-bottom travel. Ribbon textures are laid out from
            -- bottom (1) to top (LINE_STEPS), regardless of curve direction.
            for i,texture in ipairs(m.cast.textures) do
                local position=(i-0.5)/LINE_STEPS
                local alpha=math.max(0,math.min(1,(position-(2/3))/(1/3)))
                texture:SetVertexColor(1,1,1,alpha)
            end
        else
            for _,texture in ipairs(m.cast.textures) do texture:SetVertexColor(unpack(color)) end
        end
        for i,texture in ipairs(m.cast.sparkStroke.textures) do
            if resetting then
                local position=(i-0.5)/LINE_STEPS
                local alpha=math.max(0,math.min(1,(position-(2/3))/(1/3)))
                texture:SetVertexColor(1,1,1,alpha)
            else
                texture:SetVertexColor(0.95,1,0.95,1)
            end
        end
        m.cast.endCap:SetColorTexture(unpack(flashing and castFlash or {0.8,1,0.85,1}))
        if shown then
            if resetting then
                -- A public 200ms remaining-time duration rewinds the native
                -- fill from top to bottom, including its curve-following spark.
                local ok=pcall(m.cast.gate.SetTimerDuration,m.cast.gate,castResetDuration,0,1)
                shown=ok
            elseif editing or flashing then
                m.cast.gate:SetMinMaxValues(0,1);m.cast.gate:SetValue(flashing and 1 or 0.6)
            else
                -- Immediate interpolation, elapsed-time direction: no arithmetic
                -- or method inspection of protected casting duration objects.
                local ok=pcall(m.cast.gate.SetTimerDuration,m.cast.gate,duration,0,0)
                shown=ok
            end
        end
        m.cast.active=shown and hasDuration and not flashing and not editing and true or false
        if not shown then m.cast.gate:SetValue(0) end
        m.cast.gate:SetShown(shown and true or false)
        m.cast.sparkClip:SetShown(shown and (resetting or (db.castSpark and not flashing)) and true or false)
        m.cast.track.gate:SetShown(shown and db.castBackgroundOpacity>0 and true or false)
        -- The fixed top spark belongs to the completion reset; keep it hidden
        -- during ordinary casting and show it with the rewinding trail.
        m.cast.endMarker:SetShown(shown and db.castEndMarker and (m.cast.active or resetting) and true or false)
    end
end
local function ClearCastFlash()
    castFlashSerial=castFlashSerial+1;castFlash=nil;castResetDuration=nil
end
local function FlashCastResult(interrupted)
    if not db or not db.enabled or not db.castEnabled or not db.castResultFlash then return end
    local active=castPending
    for _,m in pairs(meters) do if m.cast.active then active=true end end
    if not active then return end
    castFlashSerial=castFlashSerial+1
    local serial=castFlashSerial
    castFlash=interrupted and {1,0.12,0.12,1} or {1,1,1,1}
    castResetDuration=nil
    if not interrupted then
        castResetDuration=C_DurationUtil.CreateDuration()
        castResetDuration:SetTimeFromStart(GetTime(),0.1)
    end
    RefreshCast()
    C_Timer.After(interrupted and 0.35 or 0.1,function()
        if serial~=castFlashSerial then return end
        castFlash=nil;castResetDuration=nil;RefreshCast()
    end)
end
ScheduleCastCompletion=function()
    castScheduleSerial=castScheduleSerial+1
    local serial=castScheduleSerial
    if not castPending then return end
    local duration
    for _,name in ipairs({'UnitCastingDuration','UnitChannelDuration'}) do
        local getter=_G[name]
        if type(getter)=='function' then
            local ok,result=pcall(getter,'player')
            if ok and result~=nil and (not issecretvalue or not issecretvalue(result)) then
                duration=result;break
            end
        end
    end
    if not duration then return end
    local okSecret,hasSecrets=pcall(function() return duration:HasSecretValues() end)
    if not okSecret or hasSecrets~=false then return end
    local okEnd,endTime=pcall(function() return duration:GetEndTime() end)
    if not okEnd or (issecretvalue and issecretvalue(endTime)) or type(endTime)~='number' then return end
    local delay=endTime-GetTime()-0.1
    if delay<0 then return end
    C_Timer.After(delay,function()
        if serial~=castScheduleSerial or not castPending then return end
        if not castResetDuration then FlashCastResult(false) end
    end)
end
local function CostsMana(spellID)
    if not Public(spellID) or type(spellID)~='number' then return false end
    local ok,costs=pcall(C_Spell.GetSpellPowerCost,spellID)
    if not ok or not Public(costs) or type(costs)~='table' then return false end
    for _,cost in ipairs(costs) do
        if Public(cost.type) and cost.type==0 and Public(cost.cost)
            and type(cost.cost)=='number' and cost.cost>0 then return true end
    end
    return false
end
StartFiveSecond=function(spellID)
    if not db or not db.enabled or not db.timerLines or not db.mana.enabled
        or not db.mana.fiveSecondLine or not CostsMana(spellID) then return end
    fiveSecondExpires=GetTime()+5
    if meters.mana then RefreshFiveSecond(meters.mana) end
    local elapsed=0
    events:SetScript('OnUpdate',function(_,delta)
        elapsed=elapsed+delta;if elapsed<0.03 then return end;elapsed=0
        if meters.mana then RefreshFiveSecond(meters.mana) end
        if GetTime()>=fiveSecondExpires then events:SetScript('OnUpdate',nil) end
    end)
end
local lowHealthCurves={}
local function LowHealthAlpha(baseline)
    if not db.health.lowHealthOpacity then return baseline end
    local curve=lowHealthCurves[baseline]
    if not curve then
        curve=C_CurveUtil.CreateCurve();curve:SetType(Enum.LuaCurveType.Step)
        -- Include exactly 25%, with a small margin for native float precision.
        curve:AddPoint(0,1);curve:AddPoint(0.2500001,baseline);curve:AddPoint(1,baseline)
        lowHealthCurves[baseline]=curve
    end
    -- Native evaluation keeps protected health percentages out of Lua logic.
    return UnitHealthPercent('player',false,curve)
end
ApplyHealthOpacity=function(m)
    local baseline=(InCombatLockdown() or not db.oocFade) and 1 or db.oocOpacity/100
    local normal=LowHealthAlpha(baseline)
    local enabled=db.enabled and db.health.enabled and db.health.shieldFade
    if m.shieldEnabled~=enabled then
        m.shieldEnabled=enabled
        m.shieldContainer:SetEnabled(enabled)
        m.shieldContainer:SetShown(enabled)
    end
    if enabled and m.shieldIndicator then
        -- Read only our registered display region, never the forbidden aura
        -- button. Restricted regions must not prevent either meter loading.
        local ok,shown=pcall(m.shieldIndicator.IsShown,m.shieldIndicator)
        if not ok then m.root:SetAlpha(normal);return end
        local faded=LowHealthAlpha(math.min(0.5,baseline))
        if m.root.SetAlphaFromBoolean then m.root:SetAlphaFromBoolean(shown,faded,normal)
        elseif C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean then
            m.root:SetAlpha(C_CurveUtil.EvaluateColorValueFromBoolean(shown,faded,normal))
        elseif Public(shown) then m.root:SetAlpha(shown and faded or normal)
        else m.root:SetAlpha(normal) end
    else m.root:SetAlpha(normal) end
end
local function CreateMeter(kind)
    local m={};meters[kind]=m
    m.kind=kind;m.geometry=GeometryFor(kind)
    local root=CreateFrame('Frame',nil,UIParent)
    m.root=root;root:SetSize(160,240);root:SetMovable(true);root:SetClampedToScreen(true)
    local castLayer=CreateFrame('Frame',nil,UIParent)
    castLayer:SetPoint('CENTER',root,'CENTER');castLayer:SetSize(160,240)
    castLayer:SetFrameStrata(root:GetFrameStrata());castLayer:SetFrameLevel(root:GetFrameLevel()+10)
    m.castLayer=castLayer
    -- Separate alpha host lets visibility use a native secret value while
    -- each segment retains its independently configured opacity.
    m.visual=CreateFrame('Frame',nil,root);m.visual:SetAllPoints(root)
    m.segments={}
    for i=1,COUNT do
        local back=m.visual:CreateTexture(nil,'BACKGROUND')
        local bar=CreateFrame('StatusBar',nil,m.visual)
        bar:SetMinMaxValues((i-1)*5,i*5)
        bar:SetValue(0)
        m.segments[i]={bar=bar,back=back}
    end
    local textLayer=CreateFrame('Frame',nil,m.visual)
    textLayer:SetAllPoints(root);textLayer:SetFrameLevel(m.visual:GetFrameLevel()+5)
    m.text=textLayer:CreateFontString(nil,'OVERLAY','GameFontNormal')
    m.alertGate=CreateFrame('Frame',nil,textLayer);m.alertGate:SetAllPoints(root)
    m.alertPulse=CreateFrame('Frame',nil,m.alertGate);m.alertPulse:SetAllPoints(root)
    m.alertText=m.alertPulse:CreateFontString(nil,'OVERLAY','GameFontNormal')
    m.alertAnimation=m.alertPulse:CreateAnimationGroup()
    m.alertAnimation:SetLooping('BOUNCE')
    m.alertAlpha=m.alertAnimation:CreateAnimation('Alpha')
    m.alertAlpha:SetFromAlpha(1);m.alertAlpha:SetToAlpha(0.65)
    m.alertAlpha:SetDuration(0.7);m.alertAlpha:SetSmoothing('IN_OUT')
    local handle=CreateFrame('Button',nil,root,'BackdropTemplate');m.handle=handle
    handle:SetAllPoints(root);handle:SetFrameLevel(root:GetFrameLevel()+10)
    handle:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1})
    handle:SetBackdropColor(0.05,0.08,0.12,0.2);handle:SetBackdropBorderColor(0.6,0.8,1,0.7)
    handle:RegisterForDrag('LeftButton')
    local label=handle:CreateFontString(nil,'OVERLAY','GameFontNormal')
    label:SetPoint('TOP',0,16);label:SetText(kind=='health' and 'CPA Health - drag' or 'CPA Mana - drag')
    handle:SetScript('OnDragStart',function()
        if not unlocked or InCombatLockdown() then return end
        m.dragX,m.dragY=root:GetCenter()
        root:StartMoving()
    end)
    handle:SetScript('OnDragStop',function()
        root:StopMovingOrSizing()
        if not m.dragX then return end
        local x,y=root:GetCenter();local cx,cy=UIParent:GetCenter()
        -- GetCenter coordinates are in the root's scaled coordinate space.
        local scale=root:GetScale()
        local dx,dy=(x-m.dragX)*scale,(y-m.dragY)*scale
        if db.parallel then
            db.parallelX=x*scale-cx;db.parallelY=y*scale-cy
        else
            db[kind].x=x*scale-cx;db[kind].y=y*scale-cy
        end
        if not db.parallel and db.moveTogether then
            local other=kind=='health' and 'mana' or 'health'
            db[other].x=db[other].x+dx;db[other].y=db[other].y+dy
        end
        m.dragX=nil;HUD.Apply()
        if refreshOptions then refreshOptions() end
    end)
    handle:Hide()
    InitTimers(m,kind)
    if kind=='health' then
        m.shieldContainer=CreateFrame('AuraContainer',nil,root,'CustomAuraContainerTemplate')
        m.shieldContainer:SetAllPoints(root)
        m.shieldContainer:AddAuraSlot('shield-fade','HELPFUL',{
            candidateFilters={includeSpellIDs=SHIELD_IDS},
            initializeFrame=function(button)
                m.shieldButton=button
                button:EnableMouse(false);button:SetAlpha(0)
                local indicator=button:CreateTexture(nil,'ARTWORK')
                indicator:SetSize(1,1);indicator:SetPoint('CENTER')
                indicator:SetColorTexture(1,1,1,0)
                m.shieldIndicator=indicator
                button:AddDispelTypeTexture(indicator,{showAlways=true})
                C_Timer.After(0,function() if db.enabled then ApplyHealthOpacity(m) end end)
            end,
        })
        m.shieldContainer:SetUnit('player');m.shieldContainer:SetEnabled(false)
    end
end
local function EnsureSegments(m)
    local step=100/COUNT
    for i=#m.segments+1,COUNT do
        local back=m.visual:CreateTexture(nil,'BACKGROUND')
        local bar=CreateFrame('StatusBar',nil,m.visual)
        bar:SetMinMaxValues((i-1)*step,i*step);bar:SetValue(0)
        m.segments[i]={bar=bar,back=back}
    end
    for i,seg in ipairs(m.segments) do
        seg.bar:SetShown(i<=COUNT);seg.back:SetShown(i<=COUNT)
    end
end
local warningCurves={}
local function WarningAlpha(kind,lowValue,normalValue)
    local threshold=kind=='health' and 0.25 or 0.10
    local key=kind..':'..lowValue..':'..normalValue
    local curve=warningCurves[key]
    if not curve then
        curve=C_CurveUtil.CreateCurve();curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0,lowValue);curve:AddPoint(threshold,normalValue);curve:AddPoint(1,normalValue)
        warningCurves[key]=curve
    end
    if kind=='health' then return UnitHealthPercent('player',false,curve) end
    return Percent(kind,curve)
end
local function UpdateWarning(m,kind)
    local s=db[kind]
    local enabled=db.enabled and s.enabled and s.textEnabled and s.textMode~=1 and s.lowAlert
    if enabled then
        m.text:SetAlpha(WarningAlpha(kind,0,1))
        m.alertGate:SetAlpha(WarningAlpha(kind,1,0))
    else m.text:SetAlpha(1);m.alertGate:SetAlpha(0) end
    if enabled and s.lowFlash then
        if not m.alertAnimation:IsPlaying() then m.alertAnimation:Play() end
    else m.alertAnimation:Stop();m.alertPulse:SetAlpha(1) end
end
local belowFullCurve
local manaFadeCurves={}
local function ManaOocAlpha()
    if InCombatLockdown() or not db.oocFade then return 1 end
    local alpha=db.oocOpacity/100
    local curve=manaFadeCurves[alpha]
    if not curve then
        curve=C_CurveUtil.CreateCurve();curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0,alpha);curve:AddPoint(1,1)
        manaFadeCurves[alpha]=curve
    end
    return Percent('mana',curve)
end
local function BelowFullCurve()
    if not belowFullCurve then
        belowFullCurve=C_CurveUtil.CreateCurve()
        belowFullCurve:SetType(Enum.LuaCurveType.Step)
        belowFullCurve:AddPoint(0,1)
        belowFullCurve:AddPoint(1,0)
    end
    return belowFullCurve
end
local function Update(kind)
    local m=meters[kind];if not m then return end
    if not db.enabled then m.root:Hide();return end
    local s=db[kind]
    -- Power type is public. Hide mana for characters with no mana resource.
    local _,class=UnitClass('player')
    local hasMana=class~='WARRIOR' and class~='ROGUE' and class~='DEATHKNIGHT'
    m.root:SetShown(s.enabled and (kind=='health' or hasMana or preview or unlocked))
    m.castLayer:SetShown(s.enabled and (kind=='health' or hasMana or preview or unlocked))
    RefreshTimers(m)
    if kind=='health' then ApplyHealthOpacity(m)
    elseif s.visibility==4 then m.root:SetAlpha(ManaOocAlpha())
    else m.root:SetAlpha((InCombatLockdown() or not db.oocFade) and 1 or db.oocOpacity/100) end
    if not s.enabled then m.alertAnimation:Stop();return end
    local editing=preview or unlocked
    if editing or s.visibility==1 or InCombatLockdown() then
        m.visual:SetAlpha(1)
    elseif s.visibility==2 then
        if kind=='health' then m.visual:SetAlpha(LowHealthAlpha(0)) else m.visual:SetAlpha(0) end
    else
        if kind=='health' then m.visual:SetAlpha(UnitHealthPercent('player',false,BelowFullCurve()))
        else m.visual:SetAlpha(Percent(kind,BelowFullCurve())) end
    end
    local pct=editing and (kind=='health' and 72 or 58) or Percent(kind,CurveConstants.ScaleTo100)
    for i=1,COUNT do m.segments[i].bar:SetValue(pct) end
    UpdateWarning(m,kind)
    if not s.textEnabled or s.textMode==1 then m.text:SetText('');m.alertText:SetText('');return end
    local current=editing and (kind=='health' and 4320 or 3480) or Current(kind)
    for _,text in ipairs({m.text,m.alertText}) do
        if s.textMode==2 then text:SetFormattedText('%d',current)
        elseif s.textMode==3 then text:SetFormattedText('%d%%',pct)
        elseif s.textMode==4 then text:SetFormattedText('%d  (%d%%)',current,pct)
        else text:SetFormattedText('%s\n%d%%',AbbreviateNumbers(current,ABBREVIATIONS),pct) end
    end
end
function HUD.Apply()
    Init()
    COUNT=math.max(BASE_COUNT,math.min(1000,math.floor(tonumber(db.segmentCount) or BASE_COUNT)))
    db.segmentCount=COUNT
    db.parallel=db.layoutStyle==2
    if events and eventsEnabled~=db.enabled then
        eventsEnabled=db.enabled
        for _,event in ipairs(resourceEvents) do
            if not db.enabled then events:UnregisterEvent(event)
            elseif event:sub(1,5)=='UNIT_' then events:RegisterUnitEvent(event,'player')
            else events:RegisterEvent(event) end
        end
    end
    if not db.enabled then
        preview=false;unlocked=false
        StopTimers()
        for _,m in pairs(meters) do m.root:Hide();m.castLayer:Hide();m.handle:Hide();m.alertAnimation:Stop() end
        return
    end
    if not db.timerLines or not db.mana.enabled or not db.mana.fiveSecondLine then
        fiveSecondExpires=0;events:SetScript('OnUpdate',nil)
    end
    for _,kind in ipairs({'health','mana'}) do
        if not meters[kind] then CreateMeter(kind) end
        local m,s=meters[kind],db[kind]
        EnsureSegments(m)
        local root=m.root
        local scale=db.parallel and db.parallelScale or s.scale*db.sharedScale
        local density=(BASE_COUNT-1)/(COUNT-1)
        local spacing=(db.parallel and db.parallelSpacing or s.spacing)*density
        local curvature=db.parallel and db.parallelCurvature or s.curvature
        local horizontal=s.horizontal
        local mirror=s.mirror and -1 or 1
        local posX,posY=s.x,s.y
        if db.parallel then
            horizontal=db.parallelHorizontal
            mirror=db.parallelDirection==1 and -1 or 1
            if db.parallelOpposite and kind=='mana' then mirror=-mirror end
            posX,posY=db.parallelX,db.parallelY
        end
        root:SetScale(scale)
        root:ClearAllPoints()
        root:SetPoint('CENTER',UIParent,'CENTER',posX/scale,posY/scale)
        local length=(COUNT-1)*spacing+s.height
        local breadth=db.parallel and (150+db.parallelDistance) or 150
        root:SetSize(horizontal and length+25 or breadth,horizontal and breadth or length+25)
        m.castLayer:ClearAllPoints();m.castLayer:SetPoint('CENTER',root,'CENTER')
        m.castLayer:SetSize(horizontal and length+25 or breadth,horizontal and breadth or length+25)
        m.castLayer:SetScale(scale)
        m.castLayer:SetFrameStrata(root:GetFrameStrata());m.castLayer:SetFrameLevel(root:GetFrameLevel()+10)
        local file=MEDIA..files[s.style]..(horizontal and 'Horizontal' or '')..'.tga'
        local offset=0
        if db.parallel then
            local side=kind=='health' and -1 or 1
            if db.parallelSwapped then side=-side end
            offset=side*db.parallelDistance/2
        end
        m.geometry={spacing=spacing,curvature=curvature,mirror=mirror,horizontal=horizontal,
            offset=offset,outside=db.parallel and mirror or (posX<0 and -1 or 1)}
        for i=1,COUNT do
            local seg=m.segments[i]
            local t=(i-1)/(COUNT-1)
            local bend=math.sin(math.pi*t)*16*curvature*mirror
            local along=(t-0.5)*(COUNT-1)*spacing
            local slope=math.cos(math.pi*t)*16*curvature*mirror*math.pi/((COUNT-1)*spacing)
            local x,y=bend,along
            if db.parallel then
                -- Offset along the normal, rather than simply shifting X.
                -- Both curves keep a constant perpendicular separation.
                local side=kind=='health' and -1 or 1
                if db.parallelSwapped then side=-side end
                local offset=side*db.parallelDistance/2
                local normal=1/math.sqrt(1+slope*slope)
                x=x+offset*normal;y=y-offset*slope*normal
            end
            if horizontal then x,y=y,-x end
            local width,height=s.width,s.height*density
            if horizontal then width,height=height,width end
            local angle=0
            if s.style~=1 then
                angle=-math.atan(slope)*0.75
                angle=math.max(-math.pi/9,math.min(math.pi/9,angle))
            end
            seg.bar:ClearAllPoints();seg.bar:SetPoint('CENTER',root,'CENTER',x,y)
            seg.bar:SetSize(width,height)
            seg.bar:SetOrientation(horizontal and 'HORIZONTAL' or 'VERTICAL')
            seg.bar:SetReverseFill(s.reverse)
            -- Reverse segment order as well as the partial-segment fill.
            local index=s.reverse and COUNT-i or i-1
            seg.bar:SetMinMaxValues(index*100/COUNT,(index+1)*100/COUNT)
            seg.bar:SetStatusBarTexture(file)
            seg.bar:SetStatusBarColor(unpack(s.color))
            local tex=seg.bar:GetStatusBarTexture()
            tex:SetRotation(angle);tex:SetSnapToPixelGrid(false);tex:SetTexelSnappingBias(0)
            seg.back:ClearAllPoints();seg.back:SetPoint('CENTER',root,'CENTER',x,y)
            seg.back:SetSize(width,height);seg.back:SetTexture(file)
            seg.back:SetVertexColor(unpack(s.background));seg.back:SetRotation(angle)
            seg.back:SetSnapToPixelGrid(false);seg.back:SetTexelSnappingBias(0)
        end
        m.text:SetFont(ReadoutFont(s),s.fontSize*s.textScale/100,({'','OUTLINE','THICKOUTLINE'})[s.outline])
        m.text:SetJustifyH('CENTER')
        m.alertText:SetFont(ReadoutFont(s),s.fontSize*s.textScale/100,({'','OUTLINE','THICKOUTLINE'})[s.outline])
        m.alertText:SetJustifyH('CENTER');m.alertText:SetTextColor(unpack(s.lowColor))
        m.alertAlpha:SetToAlpha(s.flashMinimum/100)
        if s.textColorMode==3 then
            local color=PriestShieldVisualDB and PriestShieldVisualDB.textColor or s.color
            m.text:SetTextColor(color[1],color[2],color[3],s.textColor[4])
        elseif s.textInherit then m.text:SetTextColor(s.color[1],s.color[2],s.color[3],s.textColor[4])
        else m.text:SetTextColor(unpack(s.textColor)) end
        m.text:ClearAllPoints()
        if horizontal then
            m.text:SetPoint('RIGHT',m.segments[1].bar,'LEFT',-8+s.textX,s.textY)
        elseif s.textMode==5 then
            m.text:SetPoint('TOP',m.segments[1].bar,'BOTTOM',-2+s.textX,-2+s.textY)
        else
            m.text:SetPoint('CENTER',m.segments[1].bar,'BOTTOM',-2+s.textX,-10+s.textY)
        end
        m.alertText:ClearAllPoints();m.alertText:SetAllPoints(m.text)
        local pairHandle=not db.parallel or kind=='health' or not db.health.enabled
        m.handle:SetShown(unlocked and s.enabled and pairHandle)
        LayoutTimers(m)
        Update(kind)
    end
    RefreshCast()
end

-- Settings stay local to this module. The existing options window only hosts
-- the page; none of CPA's other controls or callbacks are replaced.
function HUD.BuildOptions(parent)
    Init()
    local scroll=CreateFrame('ScrollFrame',nil,parent,'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT',parent,'TOPLEFT',0,-36)
    scroll:SetPoint('BOTTOMRIGHT',parent,'BOTTOMRIGHT',-28,0)
    local body=CreateFrame('Frame',nil,scroll);body:SetSize(550,3800);scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    scroll:SetScript('OnMouseWheel',function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*40)))
    end)
    local buildingKind='health';local sync={};local refreshing=false
    local segmentEditSerial=0
    local function Changed() HUD.Apply() end
    local function Label(text,x,y,font)
        local t=body:CreateFontString(nil,'ARTWORK',font or 'GameFontNormal')
        t:SetPoint('TOPLEFT',x,y);t:SetText(text);return t
    end
    local function Button(text,x,y,width,action)
        local b=CreateFrame('Button',nil,body,'UIPanelButtonTemplate')
        b:SetPoint('TOPLEFT',x,y);b:SetSize(width,24);b:SetText(text);b:SetScript('OnClick',action);return b
    end
    local function Check(text,key,x,y,shared)
        local kind=buildingKind
        local function settings() return db[kind] end
        local b=CreateFrame('CheckButton',nil,body,'UICheckButtonTemplate');b:SetPoint('TOPLEFT',x,y)
        local t=Label(text,x+32,y-8)
        sync[#sync+1]=function()
            local value
            if shared then value=SharedValue(key) else value=settings()[key] end
            b:SetChecked(value)
        end
        sync[#sync+1]=function()
            b:SetEnabled((shared or not db.parallel or not parallelKeys[key])
                and (key~='moveTogether' or not db.parallel))
        end
        b:SetScript('OnClick',function(self)
            local value=self:GetChecked() and true or false
            if shared then SetShared(key,value) else settings()[key]=value end
            Changed();HUD.RefreshOptions()
        end)
    end
    local function Slider(text,key,low,high,step,x,y,shared)
        local kind=buildingKind
        local function settings() return shared and db or db[kind] end
        local title=Label(text,x,y)
        local slider=CreateFrame('Slider',nil,body,'OptionsSliderTemplate')
        slider:SetPoint('TOPLEFT',x,y-24);slider:SetSize(225,18)
        slider:SetMinMaxValues(low,high);slider:SetValueStep(step);slider:SetObeyStepOnDrag(true)
        local edit=CreateFrame('EditBox',nil,body,'InputBoxTemplate')
        edit:SetSize(65,20);edit:SetPoint('TOPLEFT',x+155,y+4);edit:SetAutoFocus(false)
        local function Display(v) edit:SetText(string.format(step<1 and '%.2f' or '%d',v)) end
        sync[#sync+1]=function()
            local value=shared and SharedValue(key) or settings()[key]
            slider:SetValue(value);Display(value)
        end
        sync[#sync+1]=function()
            local enabled=shared or not db.parallel or not parallelKeys[key]
            slider:SetEnabled(enabled);edit:SetEnabled(enabled)
        end
        local function Set(v)
            v=math.max(low,math.min(high,math.floor(v/step+0.5)*step))
            if shared then SetShared(key,v) else settings()[key]=v end
            Display(v)
            if shared and key=='segmentCount' then
                segmentEditSerial=segmentEditSerial+1
                local serial=segmentEditSerial
                C_Timer.After(0.2,function() if serial==segmentEditSerial then Changed();HUD.RefreshOptions() end end)
            else Changed();if shared then HUD.RefreshOptions() end end
        end
        slider:SetScript('OnValueChanged',function(_,v) if not refreshing then Set(v) end end)
        edit:SetScript('OnEnterPressed',function(self)
            local value=tonumber(self:GetText());if value then Set(value) end
            self:ClearFocus();HUD.RefreshOptions()
        end)
        edit:SetScript('OnEscapePressed',function(self) self:ClearFocus();HUD.RefreshOptions() end)
    end
    local function Choice(text,key,items,x,y,shared)
        local kind=buildingKind
        local function settings() return shared and db or db[kind] end
        Label(text,x,y)
        local b
        b=Button('',x,y-20,225,function()
            local value=shared and SharedValue(key) or settings()[key]
            if shared then SetShared(key,value%#items+1) else settings()[key]=value%#items+1 end
            Changed();HUD.RefreshOptions()
        end)
        sync[#sync+1]=function() b:SetText(items[shared and SharedValue(key) or settings()[key]]) end
    end
    local function Color(text,key,x,y,shared)
        local kind=buildingKind
        local function settings() return shared and db or db[kind] end
        local b=Button(text,x,y,225,function()
            local s=settings();local original=clone(s[key])
            local oldMode,oldInherit=s.textColorMode,s.textInherit
            local function ApplyColor(restore)
                if restore then
                    s[key]=clone(original)
                    if key=='textColor' then s.textColorMode=oldMode;s.textInherit=oldInherit end
                else
                    local r,g,b=ColorPickerFrame:GetColorRGB()
                    s[key]={r,g,b,ColorPickerFrame:GetColorAlpha()}
                    if key=='textColor' then s.textColorMode=2;s.textInherit=false end
                end
                Changed();HUD.RefreshOptions()
            end
            ColorPickerFrame:SetupColorPickerAndShow({r=original[1],g=original[2],b=original[3],
                opacity=original[4],hasOpacity=true,
                swatchFunc=function() ApplyColor(false) end,
                opacityFunc=function() ApplyColor(false) end,
                cancelFunc=function() ApplyColor(true) end})
        end)
        sync[#sync+1]=function() local c=settings()[key];b:GetFontString():SetTextColor(c[1],c[2],c[3]) end
    end
    local function Select(text,key,items,x,y,shared)
        local kind=buildingKind
        local function settings() return shared and db or db[kind] end
        Label(text,x,y)
        local dropdown=CreateFrame('Frame','CPAResourceHUD'..kind..key..'Dropdown',body,'UIDropDownMenuTemplate')
        dropdown:SetPoint('TOPLEFT',x-16,y-18)
        UIDropDownMenu_SetWidth(dropdown,195)
        UIDropDownMenu_Initialize(dropdown,function()
            for index,label in ipairs(items) do
                local value=index
                local info=UIDropDownMenu_CreateInfo()
                info.text=label;info.checked=settings()[key]==value
                info.func=function()
                    if shared then SetShared(key,value) else settings()[key]=value end
                    if key=='textColorMode' then db[kind].textInherit=value==1 end
                    Changed();HUD.RefreshOptions()
                end
                UIDropDownMenu_AddButton(info)
            end
        end)
        sync[#sync+1]=function() UIDropDownMenu_SetText(dropdown,items[settings()[key]]) end
    end
    function HUD.RefreshOptions()
        refreshing=true;for _,fn in ipairs(sync) do fn() end;refreshing=false
    end
    refreshOptions=HUD.RefreshOptions
    Label('Resource HUD',20,-16,'GameFontNormalLarge')
    Label('Matching segmented health and mana meters. Drag while unlocked.',20,-42,'GameFontHighlightSmall')
    local lockButton
    lockButton=Button('Unlock meters',20,-68,150,function()
        if not db.enabled then return end
        if InCombatLockdown() then print('CPA: unlock resource meters after combat.');return end
        unlocked=not unlocked;Changed();HUD.RefreshOptions()
    end)
    local previewButton=Button('Preview: off',180,-68,150,function()
        if not db.enabled then return end
        preview=not preview;Changed();HUD.RefreshOptions()
    end)
    Button('Reset layout',340,-68,150,function()
        db.layoutStyle=2;db.parallel=true;db.parallelSwapped=false;db.parallelOpposite=true
        db.parallelX=0;db.parallelY=-100;db.parallelDistance=34;db.parallelCurvature=1
        db.parallelScale=1;db.parallelSpacing=9;db.parallelDirection=2;db.parallelHorizontal=false
        db.sharedScale=1
        for _,kind in ipairs({'health','mana'}) do
            for _,key in ipairs({'x','y','scale','width','height','spacing','curvature','horizontal','reverse','textX','textY'}) do
                db[kind][key]=defaults[key]
            end
            db[kind].x=kind=='health' and -110 or 110;db[kind].mirror=kind=='mana'
        end
        Changed();HUD.RefreshOptions()
    end)
    sync[#sync+1]=function()
        lockButton:SetText(unlocked and 'Lock meters' or 'Unlock meters')
        previewButton:SetText(preview and 'Preview: on' or 'Preview: off')
        lockButton:SetEnabled(db.enabled);previewButton:SetEnabled(db.enabled)
    end
    Check('Enable Resource HUD','enabled',20,-103,true)
    Check('Move meters together','moveTogether',280,-103,true)
    Label('Disabling hides both meters and stops their resource event updates.',20,-145,'GameFontHighlightSmall')
    Button('Swap health / mana',20,-177,225,HUD.SwapSides)
    Choice('Layout style','layoutStyle',{'Style 1: separate','Style 2: parallel'},280,-169,true)
    Check('Face curves toward each other','parallelOpposite',20,-224,true)
    Choice('Primary curve direction','parallelDirection',{'Left / above','Right / below'},280,-224,true)
    Slider('Shared curvature','parallelCurvature',0,4,0.05,20,-304,true)
    Slider('Curve distance','parallelDistance',4,600,1,280,-304,true)
    Slider('Shared segment spacing','parallelSpacing',4,24,0.5,20,-384,true)
    Slider('Shared scale','parallelScale',0.4,2.5,0.05,280,-384,true)
    Check('Both meters horizontal','parallelHorizontal',280,-402,true)
    Slider('Pair X position','parallelX',-2000,2000,1,20,-464,true)
    Slider('Pair Y position','parallelY',-1200,1200,1,280,-464,true)
    Label('Shared controls work in both styles. Style 1 also allows individual shape adjustments.',20,-545,'GameFontHighlightSmall')
    Label('Distance is between curve centers. Individual colors, widths and text stay adjustable.',20,-566,'GameFontHighlightSmall')
    Check('Fade all elements OOC','oocFade',20,-610,true)
    Slider('OOC opacity (%)','oocOpacity',0,100,5,280,-610,true)
    Check('Enable all timer lines','timerLines',20,-690,true)
    buildingKind='health'
    Check('Renew: outside health','renewLine',20,-730)
    buildingKind='mana'
    Check('Spirit Tap line','spiritTapLine',280,-690)
    Check('Five-second rule: Spirit Tap edge','fiveSecondLine',280,-730)
    Label('Curved cast line',20,-780,'GameFontNormalLarge')
    Check('Enable cast line','castEnabled',20,-810,true)
    Select('Attach cast to','castLocation',{'Health curve','Mana curve'},280,-810,true)
    Color('Cast color / opacity','castColor',20,-862,true)
    Check('Flash cast result','castResultFlash',280,-862,true)
    Check('Show subtle spark','castSpark',20,-906,true)
    Slider('Spark size','castSparkSize',3,10,1,280,-900,true)
    Slider('Spark opacity (%)','castSparkOpacity',10,100,5,20,-958,true)
    Slider('Unfilled opacity (%)','castBackgroundOpacity',0,100,5,280,-958,true)
    Check('Show top endpoint marker','castEndMarker',20,-1020,true)
    Slider('Endpoint opacity (%)','castEndOpacity',10,100,5,280,-1020,true)
    Select('Mana timers side','manaTimerSide',{'Inside mana','Outside mana'},20,-1100,true)
    Select('Cast line side','castSide',{'Inside curve','Outside curve'},280,-1100,true)
    Button('Swap timers / cast sides',20,-1175,225,function()
        db.manaTimerSide=3-db.manaTimerSide;db.castSide=3-db.castSide
        Changed();HUD.RefreshOptions()
    end)
    Slider('Cast line width','castWidth',3,10,0.5,280,-1175,true)
    Slider('Spirit Tap opacity (%)','manaSpiritOpacity',10,100,5,20,-1255,true)
    Slider('Mana rule opacity (%)','manaRuleOpacity',10,100,5,280,-1255,true)
    Slider('Shared segments','segmentCount',20,1000,1,20,-1400,true)
    Label('Segment count applies to both HP and mana.',280,-1410,'GameFontHighlightSmall')
    Button('Health font / text settings',20,-1520,225,function()
        scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(),2622))
    end)
    Button('Mana font / text settings',280,-1520,225,function()
        scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(),2622))
    end)
    -- Keep the existing per-meter layout together below the shared controls.
    local meterBody=CreateFrame('Frame',nil,body)
    meterBody:SetPoint('TOPLEFT',body,'TOPLEFT',0,-980);meterBody:SetSize(550,2820)
    body=meterBody
    for index,kind in ipairs({'health','mana'}) do
        local presetKind=kind
        buildingKind=kind
        local x=index==1 and 20 or 280
        Label(kind=='health' and 'Health' or 'Mana',x,-630,'GameFontNormalLarge')
        Check(kind=='health' and 'Enable health' or 'Enable mana','enabled',x,-662)
        local visibilityOptions={'Always','In combat','In combat or below full'}
        if kind=='mana' then visibilityOptions[4]='Hide full / fade OOC' end
        Choice('Visibility','visibility',visibilityOptions,x,-708)
        Choice('Segment style','style',styles,x,-778)
        Color('Fill color / opacity','color',x,-852)
        Color('Empty color / opacity','background',x,-888)
        Check('Horizontal orientation','horizontal',x,-928)
        Check('Mirror curve','mirror',x,-964)
        Check('Reverse fill direction','reverse',x,-1000)
        Slider('Overall scale','scale',0.4,2.5,0.05,x,-1056)
        Slider('Curvature (0 = straight)','curvature',0,4,0.05,x,-1136)
        Slider('Segment width','width',8,60,1,x,-1216)
        Slider('Segment height','height',3,24,0.25,x,-1296)
        Slider('Segment spacing','spacing',4,24,0.5,x,-1376)
        Slider('X position','x',-2000,2000,1,x,-1456)
        Slider('Y position','y',-1200,1200,1,x,-1536)
        if kind=='health' then Check('Dim HP to 50% while shielded','shieldFade',x,-1580) end
        if kind=='health' then Check('Full opacity at/below 25% HP','lowHealthOpacity',x,-1614) end
        Label('Value text',x,-1662,'GameFontNormalLarge')
        Check('Show readouts','textEnabled',x,-1690)
        Button('Match shield font style',x,-1730,225,function()
            local s=db[presetKind];local shield=PriestShieldVisualDB or {}
            s.textFont=1;s.fontSize=tonumber(shield.textFontSize) or 14
            s.outline=({none=1,outline=2,thick=3})[shield.textOutline] or 3
            Changed();HUD.RefreshOptions()
        end)
        Select('Font','textFont',fontLabels,x,-1780)
        Select('Display','textMode',{'Hidden','Current value','Percentage','Value + percentage','Abbreviated value above %'},x,-1850)
        Select('Outline','outline',{'Disabled','Outline','Thick outline'},x,-1920)
        Select('Text color','textColorMode',{'Match bar color','Custom color','Match shield text color'},x,-1990)
        Color('Choose custom color / opacity','textColor',x,-2070)
        Slider('Font size','fontSize',8,32,1,x,-2120)
        Slider('Readout size (%)','textScale',40,160,5,x,-2200)
        Slider('Text X offset','textX',-300,300,1,x,-2280)
        Slider('Text Y offset','textY',-300,300,1,x,-2360)
        Check(kind=='health' and 'Warning below 25% HP' or 'Warning below 10% mana','lowAlert',x,-2420)
        Check('Flash warning text','lowFlash',x,-2456)
        Color('Warning color / opacity','lowColor',x,-2500)
        Slider('Flash minimum opacity (%)','flashMinimum',40,95,5,x,-2540)
    end
    Label('Readouts follow each curve base. Text offsets start from that base.',20,-2630,'GameFontHighlightSmall')
    Label('Lock meters when finished. Preview values are samples.',20,-2652,'GameFontHighlightSmall')
    scroll:HookScript('OnShow',HUD.RefreshOptions)
    HUD.RefreshOptions();scroll:Hide()
    return scroll
end

events=CreateFrame('Frame')
events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent',function(_,event,unit,castGUID,spellID)
    if event=='PLAYER_LOGIN' then HUD.Apply()
    elseif event=='UNIT_SPELLCAST_SUCCEEDED' then if not castResetDuration then FlashCastResult(false) end;castPending=false;castScheduleSerial=castScheduleSerial+1;StartFiveSecond(spellID);RefreshCast()
    elseif event=='UNIT_SPELLCAST_INTERRUPTED' then FlashCastResult(true);castPending=false;castScheduleSerial=castScheduleSerial+1;RefreshCast()
    elseif event=='UNIT_SPELLCAST_START' or event=='UNIT_SPELLCAST_CHANNEL_START' then castPending=true;ClearCastFlash();RefreshCast();ScheduleCastCompletion()
    elseif event=='UNIT_SPELLCAST_FAILED' then castPending=false;castScheduleSerial=castScheduleSerial+1;RefreshCast()
    elseif event=='UNIT_SPELLCAST_DELAYED' or event=='UNIT_SPELLCAST_CHANNEL_UPDATE' then RefreshCast();ScheduleCastCompletion()
    elseif event:sub(1,15)=='UNIT_SPELLCAST_' then RefreshCast()
    elseif event=='UNIT_AURA' then
        -- Let the native aura container update its registered display first.
        C_Timer.After(0,function() if db and db.enabled then Update('health') end end)
    elseif db then
        if event=='PLAYER_REGEN_DISABLED' and unlocked then
            unlocked=false;HUD.Apply();if refreshOptions then refreshOptions() end
        else Update('health');Update('mana')
            if event=='PLAYER_ENTERING_WORLD' then RefreshCast() end
        end
    end
end)

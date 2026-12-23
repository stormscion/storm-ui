from pathlib import Path
import re, json, hashlib, runpy
ROOT=Path(__file__).resolve().parent
SOURCE=ROOT/'resources-source/ResourceHUD.lua'
s=SOURCE.read_text(encoding='utf-8-sig')
s=s[:s.index('-- Settings stay local to this module.')]
s=s.replace('local _, ns = ...','')
s=s.replace('ns.ResourceHUD = HUD','E.Resources=HUD;E.modulesResources=HUD')
s=s.replace('textMode=3, fontSize=14, outline=2','textMode=3, fontSize=16, outline=2')
s=s.replace('textFont=1,textScale=80,','textFont=1,textScale=100,')
s=s.replace("root:SetPoint('CENTER',UIParent,'CENTER',posX/scale,posY/scale)","root:SetPoint('CENTER',UIParent,'CENTER',posX/scale,posY/scale)\n        m.readoutBankShift=0")
s=s.replace('Interface\\AddOns\\CompactPlayerAuras\\Media\\ResourceHUD\\','Interface\\AddOns\\EpochModsStormscion\\Media\\ResourceHUD\\')
s=s.replace('Interface\\AddOns\\CompactPlayerAuras\\Media\\Clean.ttf','Interface\\AddOns\\Iosevka\\IosevkaTerm-SemiBold.ttf')
s=s.replace("    CompactPlayerAurasDB=CompactPlayerAurasDB or {}\n    local saved=CompactPlayerAurasDB.resourceHUD\n    if type(saved)~='table' then saved={};CompactPlayerAurasDB.resourceHUD=saved end", "    local saved=E.Settings('resources')\n    if E.CPA.resourceSeed and not saved.cpaResourceSeeded then\n        for k,v in pairs(E.CPA.resourceSeed)do if saved[k]==nil then saved[k]=clone(v)end end\n        saved.cpaResourceSeeded=true\n    end")
start=s.index('local function ReadoutFont(s)')
end=s.index('function HUD.SwapSides()', start)
s=s[:start]+"local function ReadoutFont()return E.GetUIFontPath and E.GetUIFontPath()or FONT end\n"+s[end:]
start=s.index('local function RibbonGate(')
end=s.index('local function LayoutTimerStroke(',start)
ribbon=r'''local strokes={}
local function RibbonGate(m,parent,color,count,texture)
 local gate=CreateFrame('StatusBar',nil,parent)
 gate:SetMinMaxValues(0,1);gate:SetValue(0)
 local clip=CreateFrame('Frame',nil,gate);clip:SetAllPoints(m.root)
 clip:SetFrameLevel(m.visual:GetFrameLevel()+3)
 local stroke={gate=gate,clip=clip,textures={},root=m.root}
 gate.resourceStrokes=gate.resourceStrokes or {};gate.resourceStrokes[#gate.resourceStrokes+1]=stroke
 for i=1,count or LINE_STEPS do
  local t=clip:CreateTexture(nil,'OVERLAY')
  local loaded=t:SetTexture(MEDIA..(texture or'TimerLine.tga'))
  if texture and (loaded==false or not t:GetTexture())then t:SetTexture(MEDIA..'TimerLine.tga')end
  t:SetVertexColor(color[1],color[2],color[3],1);stroke.textures[i]=t
 end
 strokes[stroke]=true
 return stroke
end
local function LayoutRibbon(m,stroke,side)
 if not m.geometry then return end
 local extra=side*(db[m.kind].width/2+6+(stroke.extraOffset or 0))
 local function point(t)
  if stroke.meterOffset~=nil then
   local g=m.geometry;local span=(COUNT-1)*g.spacing
   local pad=m.continuousPadding or 0;local along=(t-.5)*(span+2*pad)
   local normalized=math.max(0,math.min(1,along/span+.5))
   local bend=math.sin(math.pi*normalized)*16*g.curvature*g.mirror+g.offset+stroke.meterOffset
   if g.horizontal then return along,-bend end
   return bend,along
  end
  if stroke.laneOffset~=nil and HUD.LanePoint then return HUD.LanePoint(m,t,stroke.laneOffset)end
  if not stroke.manaLane then return HUD.RibbonPoint(m,t,extra,stroke.width or 4)end
  -- One curve and longitudinal map; grow across it with fixed facing edges.
  local x,y=HUD.RibbonPoint(m,t,side*(db[m.kind].width/2+6),0)
  local shift=side*stroke.extraOffset
  if m.geometry.horizontal then return x,y-shift end
  return x+shift,y
 end
 local continuous=stroke.continuous and (stroke.laneOffset~=nil or stroke.meterOffset~=nil)
 local pixelScale,pixelOrigin,first,last
 local steps=#stroke.textures
 if continuous then
  pixelScale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
  pixelScale=math.max(.01,pixelScale)
  local cx,cy=m.root:GetCenter();pixelOrigin=(m.geometry.horizontal and cx or cy)or 0
  local ax,ay=point(0);local bx,by=point(1)
  first=m.geometry.horizontal and ax or ay;last=m.geometry.horizontal and bx or by
 end
 local function joinedPoint(index)
  local t=index/steps
  if continuous and index>0 and index<steps then
   local at=first+(last-first)*t
   local snapped=math.floor((at+pixelOrigin)*pixelScale+.5)/pixelScale-pixelOrigin
   if last>first then t=math.max(0,math.min(1,(snapped-first)/(last-first)))end
  end
  return point(t)
 end
 local minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
 for i,t in ipairs(stroke.textures)do
  local x1,y1=joinedPoint(i-1)
  local x2,y2=joinedPoint(i)
  local dx,dy=x2-x1,y2-y1
  local length=math.max(.001,math.sqrt(dx*dx+dy*dy));local half=(stroke.width or 4)/2
  local nx,ny=dy/length*half,-dx/length*half
  if stroke.manaLane or stroke.laneOffset~=nil then
   if m.geometry.horizontal then nx,ny=0,half else nx,ny=half,0 end
  end
  local q=t.resourceQuad or {}
  q.x1,q.y1,q.dx,q.dy,q.nx,q.ny,q.empty=x1,y1,dx,dy,nx,ny,(dx==0 and dy==0)or nil
  q.left,q.right,q.bottom,q.top=
   math.min(x1-nx,x1+nx,x2-nx,x2+nx),math.max(x1-nx,x1+nx,x2-nx,x2+nx),
   math.min(y1-ny,y1+ny,y2-ny,y2+ny),math.max(y1-ny,y1+ny,y2-ny,y2+ny)
  t.resourceQuad=q;t.resourceDrawQuad=nil
  minX=math.min(minX,q.left);maxX=math.max(maxX,q.right)
  minY=math.min(minY,q.bottom);maxY=math.max(maxY,q.top)
 end
 -- Source clipping uses its conservative half-width bounds, not quad extrema.
 if (not stroke.manaLane and stroke.laneOffset==nil and stroke.meterOffset==nil)or steps==0 then
 local half=(stroke.width or 4)/2
 minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
 for i=0,LINE_STEPS do
  local x,y
  if stroke.laneOffset~=nil then x,y=point(i/LINE_STEPS)else x,y=HUD.RibbonPoint(m,i/LINE_STEPS,extra,stroke.width or 4)end
  minX=math.min(minX,x-half);maxX=math.max(maxX,x+half)
  minY=math.min(minY,y-half);maxY=math.max(maxY,y+half)
 end
 end
 stroke.bounds={left=minX,right=maxX,bottom=minY,top=maxY,horizontal=m.geometry.horizontal}
 stroke.continuousJoins=continuous
 stroke.root=m.root
 if stroke==m.cast and m.cast.sparkStroke then
  m.cast.sparkStroke.root=m.root;m.cast.sparkStroke.spark=true;m.cast.sparkStroke.sparkSize=db.castSparkSize
 end
 local gate=stroke.gate
 gate:ClearAllPoints();gate:SetPoint('CENTER',m.root,'CENTER',(minX+maxX)/2,(minY+maxY)/2)
 gate:SetSize(maxX-minX,maxY-minY);gate:SetOrientation(m.geometry.horizontal and'HORIZONTAL'or'VERTICAL')
 gate:SetReverseFill(stroke.meterOffset~=nil and stroke.meterReverse or stroke.meterOffset==nil and db[m.kind].reverse)
 DrawRibbonStroke(stroke)
end
'''
s=s[:start]+ribbon+s[end:]
s=s.replace('if stroke.manaLane or stroke.laneOffset~=nil then','if stroke.manaLane or stroke.laneOffset~=nil or stroke.meterOffset~=nil then')
s=s.replace("    sparkClip:SetClipsChildren(true);sparkClip:SetFrameLevel(m.visual:GetFrameLevel()+4)","    sparkClip:SetFrameLevel(m.visual:GetFrameLevel()+4)")
s=s.replace("    m.cast.sparkStroke={gate=m.cast.gate,textures={}}", "    m.cast.sparkStroke={gate=m.cast.gate,textures={},root=m.root,spark=true,clip=sparkClip}\n    strokes[m.cast.sparkStroke]=true\n    m.cast.gate.resourceStrokes[#m.cast.gate.resourceStrokes+1]=m.cast.sparkStroke")
# Gate fill is purely numeric in this port, not a native protected texture.
start=s.index('    local clip=cast.sparkClip;local fill=cast.gate:GetStatusBarTexture()')
end=s.index('    clip:SetAlpha(db.castSparkOpacity/100)',start)
s=s[:start]+"    local clip=cast.sparkClip\n    clip:ClearAllPoints();clip:SetAllPoints(m.root)\n    cast.sparkStroke.sparkSize=db.castSparkSize\n"+s[end:]
start=s.index('    m.alertAnimation=m.alertPulse:CreateAnimationGroup()')
end=s.index("    local handle=CreateFrame('Button'",start)
s=s[:start]+"    m.alertAnimation=alphaAnimation(m.alertPulse)\n"+s[end:]
s=s.replace('if enabled and s.lowFlash then', 'if enabled and s.lowFlash and low==1 then', 1)
s=s.replace('m.alertAlpha:SetToAlpha(s.flashMinimum/100)', 'm.alertAnimation:SetMinimum(s.flashMinimum/100)', 1)
# These are modern raster snapping controls, not required for geometry.
s=re.sub(r';?[A-Za-z0-9_.]+:SetSnapToPixelGrid\(false\)','',s)
s=re.sub(r';?[A-Za-z0-9_.]+:SetTexelSnappingBias\(0\)','',s)
# Wrath owns the result animation, scheduler and spell cost lookup. Drop the
# original duration-object rewind and its two timers as one unit.
start=s.index('local function ClearCastFlash()')
end=s.index('StartFiveSecond=function(', start)
s=s[:start]+'local ClearCastFlash, FlashCastResult\n'+s[end:]
s=s.replace('local castFlash,castFlashSerial=nil,0\nlocal castResetDuration','local castFlash')
s=s.replace('    local resetting=flashing and castResetDuration~=nil\n','')
start=s.index('        if resetting then')
end=s.index('        m.cast.endCap:SetColorTexture',start)
s=s[:start]+'''        for _,texture in ipairs(m.cast.textures) do texture:SetVertexColor(unpack(color)) end
        for _,texture in ipairs(m.cast.sparkStroke.textures) do texture:SetVertexColor(0.95,1,0.95,1) end
'''+s[end:]
start=s.index('            if resetting then')
end=s.index('elseif editing or flashing then',start)
s=s[:start]+'            '+s[end+4:]
s=s.replace('(resetting or (db.castSpark and not flashing))','db.castSpark and not flashing')
start=s.index('        -- The fixed top spark')
end=s.index('        m.cast.endMarker:SetShown',start)
s=s[:start]+s[end:].replace('(m.cast.active or resetting)','m.cast.active')
s=s.replace('StartFiveSecond=function(spellID)', 'StartFiveSecond=function(spellName,rank,spellID)', 1)
s=s.replace("or not db.mana.fiveSecondLine or not CostsMana(spellID) then return end", "or (not db.mana.fiveSecondLine and not laneMode) or (spellName~=false and not CostsMana(spellName,rank,spellID)) then return end")
s=s.replace("'UNIT_POWER_UPDATE','UNIT_MAXPOWER'", "'UNIT_MANA','UNIT_MAXMANA'")
s=s.replace("'UNIT_DISPLAYPOWER'", "'UNIT_DISPLAYPOWER','UNIT_ENERGY','UNIT_MAXENERGY','UNIT_RAGE','UNIT_MAXRAGE','UNIT_FOCUS','UNIT_MAXFOCUS','UNIT_RUNIC_POWER','UNIT_MAXRUNIC_POWER','UPDATE_SHAPESHIFT_FORM'")
s=s.replace("local hasMana=class~='WARRIOR' and class~='ROGUE' and class~='DEATHKNIGHT'",'local hasMana=resourcePowerMax()>0')
s=s.replace("    local _,class=UnitClass('player')\n    local hasMana=resourcePowerMax()>0","    local hasMana=kind=='health'or resourcePowerMax()>0")
s=s.replace('seg.bar:SetStatusBarColor(unpack(s.color))','seg.bar:SetStatusBarColor(unpack(HUD.ResourceColor(kind,s)))')
s=s.replace("m.alertText:SetJustifyH('CENTER');m.alertText:SetTextColor(unpack(s.lowColor))", "m.alertText:SetJustifyH('CENTER')")
start=s.index('        if s.textColorMode==3 then',s.index('function HUD.Apply()'))
end=s.index('        m.text:ClearAllPoints()',start)
s=s[:start]+"        HUD.PaintMeterReadout(m,s)\n"+s[end:]
s=s.replace("    local m=meters[kind];if not m then return end\n    if not db.enabled", "    local m=meters[kind];if not m then return end\n    if kind=='mana'then HUD.ApplyPowerColor()end\n    if not db.enabled")
s=s.replace('not db.timerLines or not db.mana.enabled', '(not laneMode and (not db.timerLines or not db.mana.enabled))')
s=s.replace('    fiveSecondExpires=GetTime()+5', '    fiveSecondExpires=GetTime()+5\n    if laneMode then wakeRuntime();return end')
s=s[:s.index('local ABBREVIATIONS=')]+s[s.index('local meters, db, refreshOptions'):]
s=s.replace('if not timer.button then','if true then -- Legacy aura frames may be laid out while active.')
s=s.replace("label:SetPoint('TOP',0,16);label:SetText", "label:SetFont(E.GetUIFontPath and E.GetUIFontPath()or FONT,12,'');label:SetPoint('TOP',0,16);label:SetText")
# Avoid recreating modern source's option UI; the host owns all controls.
s=s.replace('    for i=1,COUNT do m.segments[i].bar:SetValue(pct) end','    HUD.UpdateSegments(m,pct,editing)')
s=s.replace("seg.bar:SetOrientation(horizontal and 'HORIZONTAL' or 'VERTICAL')", "seg.bar:SetOrientation('HORIZONTAL') -- pill crop is independent of stack direction")
s=s.replace("if not s.textEnabled or s.textMode==1 then", "if not s.textEnabled or HUD.ReadoutMode(s)==1 then")
s=s.replace('and s.textMode~=1 and s.lowAlert','and HUD.ReadoutMode(s)~=1 and s.lowAlert')
s=s.replace('    if enabled then\n        m.text:SetAlpha(WarningAlpha(kind,0,1))\n        m.alertGate:SetAlpha(WarningAlpha(kind,1,0))',
'''    local low=db.enabled and s.enabled and s.lowAlert and WarningAlpha(kind,1,0) or 0
    HUD.SetLowSegmentWarning(m,s.lowFlash and low==1 and not (preview or unlocked) and (kind=='health' or selectedPowerType==0))
    if enabled then
        m.text:SetAlpha(1-low)
        m.alertGate:SetAlpha(low)''')
s=s.replace('if not s.enabled then m.alertAnimation:Stop();return end','if not s.enabled then m.alertAnimation:Stop();HUD.SetLowSegmentWarning(m,false);return end')
start=s.index('        m.text:ClearAllPoints()',s.index('function HUD.Apply()'))
end=s.index('        m.alertText:ClearAllPoints()',start)
s=s[:start]+"        HUD.PlaceMeterReadout(m,s)\n"+s[end:]
s=s.replace('    local offset=g.offset+(extra or 0)', '    local baseOffset=g.fixedOffset and g.offset or 0\n    local offset=(g.fixedOffset and 0 or g.offset)+(extra or 0)')
s=s.replace('local x=math.sin(math.pi*t)*16*g.curvature*g.mirror+offset*normal','local x=math.sin(math.pi*t)*16*g.curvature*g.mirror+baseOffset+offset*normal')
s=s.replace('offset=offset,outside=', 'offset=offset,fixedOffset=db.parallel and db.parallelOpposite,outside=')
s=s.replace('                x=x+offset*normal;y=y-offset*slope*normal', '                if db.parallelOpposite then x=x+offset else x=x+offset*normal;y=y-offset*slope*normal end')
s=s.replace("        local file=MEDIA..files[s.style]..(horizontal and 'Horizontal' or '')..'.tga'", "        m.geometry=GeometryFor(kind)\n        local segmentWidth,segmentHeight,file,fallback=HUD.SegmentAppearance(m,s,spacing,density)")
s=s.replace('            seg.bar:SetStatusBarTexture(file)','            HUD.SetPillArtwork(seg,file,fallback)')
s=s.replace('seg.back:SetSize(width,height);seg.back:SetTexture(file)','seg.back:SetSize(width,height)')
s=s.replace('            local width,height=s.width,s.height*density','            local width,height=segmentWidth,segmentHeight')
s=runpy.run_path(str(ROOT/'cpa-resource-layout-transform.py'))['simplify'](s)
s=s.replace('COUNT=math.max(BASE_COUNT,math.min(1000,math.floor(tonumber(db.segmentCount) or BASE_COUNT)))\n    db.segmentCount=COUNT',
    'db.segmentCount=HUD.NormalizeSegmentCount(db.segmentCount)\n    COUNT=HUD.SegmentCount(db.segmentCount)')
s=s.replace('            seg.back:SetVertexColor(unpack(s.background));seg.back:SetRotation(angle)',
            '            seg.back:SetVertexColor(unpack(s.background));seg.back:SetRotation(angle)\n'
            '            if i==COUNT then HUD.LayoutEndGlimmer(m,seg.bar,s.style,angle)end')
s=s.replace("        m.text:SetFont(ReadoutFont(s)", "        HUD.LayoutContinuousMeter(m,s)\n        m.text:SetFont(ReadoutFont(s)")
# The host owns the font selector/options UI; these source-only UI tables and
# nil refresh callbacks have no remaining consumer in the composed HUD.
s=re.sub(r'^local font(?:Labels|Files)=.*\n','',s,flags=re.M)
s=s.replace('local meters, db, refreshOptions = {}, nil, nil','local meters, db = {}, nil')
s=re.sub(r'^\s*if refreshOptions then refreshOptions\(\)\s*end\n','\n',s,flags=re.M)
# Both live and preview timer strokes get independent appearance controls.
s=s.replace('stroke.width=4;stroke.clip:SetAlpha(db.manaSpiritOpacity/100)',
    'stroke.width=math.max(1,math.min(20,tonumber(db.manaSpiritWidth)or 4));stroke.clip:SetAlpha(db.manaSpiritOpacity/100)')
s=s.replace('stroke.width=2;stroke.extraOffset=-2',
    'stroke.width=math.max(1,math.min(20,tonumber(db.manaRuleWidth)or 2));stroke.extraOffset=-2')
timer_start=s.index('local function LayoutTimerStroke(')
timer_end=s.index('local function AuraTimer(',timer_start)
timer=s[timer_start:timer_end].replace('    LayoutRibbon(m,stroke,side)', '''    if m.kind=='mana' then
        stroke.manaLane=true
        -- Fixed facing edges at +/-1 leave a two-unit gap. Thickness grows
        -- away from that divider, never into the neighboring mana timer.
        stroke.extraOffset=(timer.key=='spiritTapLine'and 1 or -1)*(1+stroke.width/2)
        local color=timer.key=='spiritTapLine'and db.manaSpiritColor or db.manaRuleColor
        for _,texture in ipairs(stroke.textures)do texture:SetVertexColor(color[1],color[2],color[3],1)end
    end
    LayoutRibbon(m,stroke,side)''')
s=s[:timer_start]+timer+s[timer_end:]
# Format once for both readout layers without a fresh two-element table/event.
start=s.index('    for _,text in ipairs({m.text,m.alertText}) do')
end=s.index('\nend\nfunction HUD.Apply()',start)
s=s[:start]+'''    local value=HUD.FormatMeterValue(s,current,pct,kind)
    if m.readoutValue~=value then m.text:SetText(value);m.alertText:SetText(value);m.readoutValue=value end'''+s[end:]
s=s.replace("m.text:SetText('');m.alertText:SetText('');return end", "m.text:SetText('');m.alertText:SetText('');m.readoutValue=nil;return end")
s=s.replace('    if m.readoutValue~=value then', '    if HUD.FormatResourceReadout then value=HUD.FormatResourceReadout(kind,value)end\n    if m.readoutValue~=value then')
s=s.replace("m.alertText:SetText(value);m.readoutValue=value end", "m.alertText:SetText(value);m.readoutValue=value\n        if kind=='health' then HUD.PlaceStatusIcons(m,s)end\n    end")
s=s.replace('    if m.readoutValue~=value then', '    if HUD.FormatFormPowerReadout then value=HUD.FormatFormPowerReadout(kind,value)end\n    if m.readoutValue~=value then')
s=s.replace('m.root:SetAlpha(', 'HUD.SetRootOpacity(m,').replace('m.visual:SetAlpha(', 'HUD.SetMeterVisibility(m,')
s=s.replace("if kind=='health' then ApplyHealthOpacity(m)","if HUD.TargetPowerVisible(kind,s)then HUD.SetRootOpacity(m,1)\n    elseif kind=='health' then ApplyHealthOpacity(m)")
s=s.replace('if editing or s.visibility==1 or InCombatLockdown() then',"""local emptyRage=kind=='mana' and selectedPowerType==1 and not editing
        and not InCombatLockdown() and resourcePower()<=0
    if emptyRage then
        HUD.SetMeterVisibility(m,0)
    elseif editing or s.visibility==1 or InCombatLockdown() or HUD.TargetPowerVisible(kind,s)then""")
s=s.replace('local baseline=(InCombatLockdown() or not db.oocFade) and 1 or db.oocOpacity/100',"local baseline=HUD.OocAlpha('health')")
s=s.replace('if InCombatLockdown() or not db.oocFade then return 1 end\n    local alpha=db.oocOpacity/100',"local alpha=HUD.OocAlpha('mana')\n    if alpha==1 then return 1 end")
s=s.replace('(InCombatLockdown() or not db.oocFade) and 1 or db.oocOpacity/100',"HUD.OocAlpha(kind)")
s=s.replace('PriestShieldVisualDB','db.shield')
prefix=(ROOT/'cpa-resource-adapter.lua').read_text(encoding='utf-8')
needle="db[kind].enabled and (editing or hasDuration or flashing)"
assert s.count(needle)==1
s=s.replace(needle,"(db[kind].enabled or m.castIndependent) and (editing or hasDuration or flashing)")
needle='local enabled=db.enabled and db.castEnabled and not forceStop'
assert s.count(needle)==1
s=s.replace(needle,needle+' and not (HUD.HorizontalTimers and (HUD.HorizontalTimers.BlocksResources and HUD.HorizontalTimers.BlocksResources(2) or HUD.HorizontalTimers.Replaces(2)))')
needle="m.castLayer:SetShown(s.enabled and (kind=='health' or hasMana or preview or unlocked))"
assert s.count(needle)==1
s=s.replace(needle,"m.castLayer:SetShown(m.castIndependent or (s.enabled and (kind=='health' or hasMana or preview or unlocked)))")
for needle in ("local root=CreateFrame('Frame',nil,UIParent)", "local castLayer=CreateFrame('Frame',nil,UIParent)"):
    assert s.count(needle)==1
    s=s.replace(needle,needle.replace('UIParent','HUD.VisualParent()'))
needle="'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD',"
assert s.count(needle)==1
s=s.replace(needle,needle+"\n    'PLAYER_DEAD','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_TARGET_CHANGED','UNIT_FACTION','UNIT_FLAGS',")
needle="""    if events and eventsEnabled~=db.enabled then
        eventsEnabled=db.enabled
        for _,event in ipairs(resourceEvents) do
            if not db.enabled then events:UnregisterEvent(event)
            elseif event:sub(1,5)=='UNIT_' then events:RegisterUnitEvent(event,'player')
            else events:RegisterEvent(event) end
        end
    end"""
assert s.count(needle)==1
s=s.replace(needle,'    if HUD.IsLayoutSuspended() then return end')
needle='local active=db.enabled and db.timerLines and db[m.kind].enabled'
assert s.count(needle)==1
s=s.replace(needle,needle+' and not HUD.IsLayoutSuspended()')
needle='local color=flashing and castFlash or db.castColor'
assert s.count(needle)==1
s=s.replace(needle,'local color=flashing and castFlash or (not editing and hasDuration and HUD.EffectiveCastColor()) or HUD.CastBaseColor(editing)')
footer=(ROOT/'cpa-resource-footer.lua').read_text(encoding='utf-8')
effects=(ROOT/'cpa-resource-visibility.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-effects.lua').read_text(encoding='utf-8')
segments=(ROOT/'cpa-resource-continuous.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-segments.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-prediction.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-spirit-text.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-status-icons.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-power.lua').read_text(encoding='utf-8')+'\n'+(ROOT/'cpa-resource-aura-colors.lua').read_text(encoding='utf-8')
footer=re.sub(r'\b(or|and)(?=\d)',r'\1 ',footer)
compat=(ROOT/'epoch-mods-client-compat.lua').read_text(encoding='utf-8')
conditional=(ROOT/'epoch-mods-conditional-colors.lua').read_text(encoding='utf-8')
color_config=(ROOT/'epoch-mods-conditional-color-config.lua').read_text(encoding='utf-8')
compiled=compat+'\n'+conditional+'\n'+prefix+'\n'+s+'\n'+effects+'\n'+segments+'\n'+footer+'\n;(function()\n'+color_config+'\nend)()\n'
compiled=compiled.replace("ipairs({'health','mana'})",'ipairs(resourceKinds)')
(ROOT/'cpa-resource.lua').write_text(compiled,encoding='utf-8')
manifest={'source':SOURCE.relative_to(ROOT).as_posix(),'source_sha256':hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
 'settings_evidence':'Source saved backup predates ResourceHUD and has no resourceHUD key; latest HUD preferences unrecovered. Source stage defaults and original migrations preserved.',
 'output':'cpa-resource.lua','output_sha256':hashlib.sha256((ROOT/'cpa-resource.lua').read_bytes()).hexdigest()}
(ROOT/'cpa-resource-provenance.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8')
print('built cpa-resource.lua from recovered ResourceHUD source')

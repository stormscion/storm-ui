-- Pooled scroll rows. Only the active rows and pending combat batches are ticked.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local M,effects=E.CombatText,E.AlertEffects
local rows,pool,viewPool={},{},{}
local placedUp,placedDown={},{}
local nextSerial=0
local white=[[Interface\Buttons\WHITE8X8]]
local lib=LibStub and LibStub('LibSharedMedia-3.0',true)
local function nonzero(value)return value and value~=0 and value~=''and value or nil end
function M.TextAppearance(cfg,area,crit,appearance)
 local style=area.overrideAppearance and area or cfg
 local size=nonzero(appearance.size)
 if not size then
  size=nonzero(crit and style.criticalSize or style.normalSize)or(crit and cfg.criticalSize or cfg.normalSize)
  if appearance.sizeScale then size=math.max(1,math.floor(size*appearance.sizeScale+.5))end
 end
 local opacity=nonzero(appearance.opacity)or nonzero(crit and style.criticalOpacity or style.normalOpacity)or nonzero(style.opacity)or(crit and cfg.criticalOpacity or cfg.opacity)
 local font=nonzero(appearance.font)or nonzero(crit and style.criticalFont or style.normalFont)or nonzero(style.font)or(crit and cfg.criticalFont or cfg.font)
 local outline=nonzero(appearance.outline)or nonzero(crit and style.criticalOutline or style.normalOutline)or nonzero(style.outline)or(crit and cfg.criticalOutline or cfg.outline)
 return size,opacity,font,outline
end
function M.IconScale(cfg,area,appearance)
 return nonzero(appearance.iconScale)or nonzero(area.iconScale)or cfg.iconScale
end
local function media(kind,name)
 if not name or name==''then return end
 if lib then return lib:Fetch(kind,name,true)end
end
local function root(area,id)
 local view=M.areas[id]
 if not view then
  view=table.remove(viewPool)
  if not view then
   local frame=CreateFrame('Frame',nil,UIParent)
   frame:SetFrameStrata('LOW');frame:EnableMouse(false)
   view={frame=frame,count=0,busy={},live={}}
  end
  view.id=id
  M.areas[id]=view
 end
 if area~=view.settings or area.scale~=view.scale or area.x~=view.x or area.y~=view.y
  or area.width~=view.width or area.height~=view.height then
  local scale=area.scale/100
  local f=view.frame;f:SetScale(scale);f:SetSize(area.width,area.height)
  f:ClearAllPoints();f:SetPoint('CENTER',UIParent,'CENTER',area.x/scale,area.y/scale)
  view.settings,view.scale,view.x,view.y,view.width,view.height=area,area.scale,area.x,area.y,area.width,area.height
 end
 return view
end
local function buildRow()
 local f=CreateFrame('Frame',nil,UIParent);f:EnableMouse(false)
 local text=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 if text.SetWordWrap then text:SetWordWrap(false)end
 local icon=f:CreateTexture(nil,'ARTWORK')
 local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(f);bg:SetTexture(white)
 return {frame=f,text=text,icon=icon,bg=bg}
end
local function recycle(index)
 local row=rows[index];local view=row.view
 row.frame:Hide()
 if row.powTextSize and row.lastScale~=1 then row.text:SetTextHeight(row.powTextSize)end
 view.busy[row.slot]=nil;view.count=view.count-1
 for i=#view.live,1,-1 do if view.live[i]==row then table.remove(view.live,i);break end end
 if row.centerSlot then view.centerBusy[row.centerSlot]=nil;row.centerSlot=nil end
 row.view=nil;row.sample=nil
 pool[#pool+1]=row;rows[index]=rows[#rows];rows[#rows]=nil
end
function M.ClearCue(id)
 for i=#rows,1,-1 do if rows[i].cue==id then recycle(i)end end
end
function M.ClearRows(previewOnly,areaID)
 for i=#rows,1,-1 do
  local row=rows[i]
  if (not previewOnly or row.sample)and (not areaID or row.view.id==areaID)then recycle(i)end
 end
end
function M.HasSample(areaID)
 local view=M.areas[areaID]
 if view then
  for _,row in ipairs(view.live)do if row.sample then return true end end
 end
end
function M.UpdateAreas(cfg)
 for _,key in ipairs(cfg.order)do M.Area(cfg,key)end
 for i=#rows,1,-1 do
  local area=cfg.areas[rows[i].view.id]
  if not area or area.disabled or area.hidden then recycle(i)end
 end
 for key,view in pairs(M.areas)do
  if not cfg.areas[key]then
   M.areas[key]=nil
   view.id,view.settings=nil,nil
   viewPool[#viewPool+1]=view
  else root(cfg.areas[key],key)end
 end
end
-- Recheck the visible bounds and ease the row back to its path as space opens.
local function separate(row,x,y,count)
 local sign=row.separationDirection
 local width=row.lineWidth*row.lastScale*.5
 local extent=row.line*row.lastScale*.5+row.spacing
 local placed=sign>0 and placedUp or placedDown
 local shifted=y*sign
 for i=1,count do
  local other=placed[i]
  local near=sign>0 and other.collisionBottom or -other.collisionTop
  if shifted+.001<=near-extent then break end
  if math.abs(x-other.lastX)<width+other.collisionHalfWidth then
   local far=sign>0 and other.collisionTop or -other.collisionBottom
   if shifted+.001<far+extent then shifted=far+extent end
  end
 end
 return shifted*sign
end
local function trackRow(row,count)
 local halfHeight=row.line*row.lastScale*.5
 row.collisionBottom,row.collisionTop=row.lastY-halfHeight,row.lastY+halfHeight
 row.collisionHalfWidth=row.lineWidth*row.lastScale*.5
 local i=count
 while i>1 and placedUp[i-1].collisionBottom>row.collisionBottom do
  placedUp[i]=placedUp[i-1];i=i-1
 end
 placedUp[i]=row
 i=count
 while i>1 and placedDown[i-1].collisionTop<row.collisionTop do
  placedDown[i]=placedDown[i-1];i=i-1
 end
 placedDown[i]=row
end
local function placeRow(row,x,y,age,count)
 local previous=row.separation
 local shifted=separate(row,x,y,count)
 local offset=shifted-y
 if previous and math.abs(previous)>math.abs(offset)then
  local elapsed=math.max(0,age-row.lastAge)
  local remaining=previous*math.exp(-elapsed/.08)
  if math.abs(remaining)>math.abs(offset)+.25 then
   shifted=separate(row,x,y+remaining,count)
  end
 end
 row.separation=shifted~=y and shifted-y or nil
 row.lastAge=age
 return shifted
end
local function resizePow(row,scale)
 if not row.powNative then row.frame:SetScale(scale);return end
 -- Resize native glyphs and icons before using their bounds for collision.
 if row.powTextSize then row.text:SetTextHeight(row.powTextSize*scale)end
 if row.powIconSize then
  local size=row.powIconSize*scale
  row.icon:SetSize(size,size)
  if row.comboFill and row.comboFill:IsShown()then row.comboFill:SetSize(size*2/3,size)end
  local side=row.powIconSide
  if side then
   local offset=(row.powIconSize+4)*scale/2
   row.text:SetPoint('CENTER',row.frame,'CENTER',side=='Left'and offset or -offset,0)
  end
 end
 row.frame:SetSize(row.lineWidth*scale,row.line*scale)
end
local function drawRow(row,age,count)
   local p=age/row.duration
   local x,y=0,0
   local vert=row.direction=='Down'and-1 or 1
   local horizontal=(row.direction=='Left' or row.direction=='Alternate'and row.serial%2==0)and-1 or 1
   local travel=row.travel
   local lane=row.slot%3-1
   local pow=row.pow
   if row.stationary then
    if row.style=='Pow'then
     local settleTime=math.min(row.duration*.75,pow and pow.duration or .22)
     local progress=math.min(1,age/settleTime)
     if row.behavior=='Jiggle'and p<.24 then x=math.cos(p*90)*(1-p/.24)*5 end
     local remaining=1-progress*progress*(3-2*progress)
     local scale=1+(pow and pow.amplitude or .12)*remaining
     if row.lastScale~=scale then resizePow(row,scale);row.lastScale=scale end
    end
   elseif row.style=='Horizontal'or row.style=='Angled'then
    x=horizontal*row.width*.48*p
    if row.style=='Angled'then y=y+(row.behavior=='AngleDown'and-1 or 1)*travel*.5*p end
   else
    y=(p-.5)*travel*vert
    if row.style=='Parabola'then
     x=(row.behavior=='CurvedLeft'and-1 or 1)*row.width*.23*4*p*(1-p)
    elseif row.style=='Three Lanes'or row.style=='Three Lane Crit'then x=lane*row.width*.32 end
   end
   local fade=row.fade
   x=x+row.alignmentOffset
   local entryAlpha=pow and 1 or math.min(1,age/(row.style=='Pow'and .04 or .1))
   local alpha=row.opacity*math.min(entryAlpha,math.max(0,(1-p)/(1-fade)))
   if alpha>0 then
    local position=placeRow(row,x,y,age,count)
    if position~=y then
     -- Let bursts advance off the far edge instead of painting rows into
     -- adjacent HUD elements when the area cannot fit the whole burst.
     local edge=row.height*.5+row.line*1.5
     alpha=alpha*math.min(1,math.max(0,(edge-math.abs(position))/(row.line*.5)))
    end
    y=position
   end
   local scale=row.lastScale
   if x~=row.lastX or y~=row.lastY or scale~=row.anchorScale then
    -- SetPoint offsets are in the row's own scale. Collision bounds and
    -- motion use the shared scroll area's coordinates.
    local anchorScale=row.powNative and 1 or scale
    row.frame:SetPoint('CENTER',row.view.frame,'CENTER',x/anchorScale,y/anchorScale)
    row.lastX,row.lastY,row.anchorScale=x,y,scale
   end
   if alpha~=row.lastAlpha then row.frame:SetAlpha(alpha);row.lastAlpha=alpha end
   return alpha>0
end
function M.DrawPending(now)
 for index=#rows,1,-1 do
  local row=rows[index]
  if now-row.start>=row.duration then recycle(index)end
 end
 for _,view in pairs(M.areas)do
  local count=0
  -- The first stationary crit owns the center. Stack later ones using
  -- their current sizes, including the changing scale during Pow.
  for i=1,#view.live do
   local row=view.live[i]
   local age=now-row.start
   if row.stackInArrivalOrder and age>=0 and drawRow(row,age,count)then
    count=count+1;trackRow(row,count)
   end
  end
  for i=#view.live,1,-1 do
   local row=view.live[i]
   local age=now-row.start
   if not row.stackInArrivalOrder and age>=0 and drawRow(row,age,count)then
    count=count+1;trackRow(row,count)
   end
  end
  for i=count,1,-1 do placedUp[i],placedDown[i]=nil,nil end
 end
 return #rows>0
end
local function playSound(cfg,appearance,sample)
 local name=appearance.sound
 if cfg.sounds and not sample and name and name~=''and PlaySoundFile then
  local index=effects and effects.SoundIDs[name]
  if index then effects.PlaySound(index);return end
  local sound=media('sound',name)
  if sound then PlaySoundFile(sound)
  elseif name:find('[\\/]')then PlaySoundFile(name)end
 end
end
function M.Display(message,areaID,appearance,crit,icon,sample,sampleDelay)
 local cfg=M.settings or M.Config()
 local area=M.settings and cfg.areas[areaID]or M.Area(cfg,areaID)
 if not area or not sample and (area.disabled or area.hidden)then return false end
 local showIcon=icon and M.CanShowIcon(cfg,area,appearance,sample)
 local iconOnly=area.iconOnly==true or appearance.iconOnly==true
 if iconOnly then
  if not showIcon then playSound(cfg,appearance,sample);return false end
  message=''
 elseif not message or message==''then return false end
 local view=root(area,areaID)
 local cap=math.max(sample and 2 or 1,math.min(32,area.capacity))
 if view.count>=cap or #rows>=128 then
  local oldest,serial
  for i,row in ipairs(rows)do
   if (view.count<cap or row.view==view)and(not serial or row.serial<serial)then oldest,serial=i,row.serial end
  end
  if oldest then recycle(oldest)end
 end
 local row=table.remove(pool)or buildRow()
 row.cue=not sample and appearance.cue or nil
 local slot=1;while view.busy[slot]do slot=slot+1 end
 view.busy[slot]=true;view.count=view.count+1
 nextSerial=nextSerial+1
 row.serial,row.slot,row.view,row.sample=nextSerial,slot,view,sample
 local fontSize,opacity,font,outline=M.TextAppearance(cfg,area,crit,appearance)
 row.width,row.height=area.width,area.height
 row.style=(crit and area.stickyStyle or area.style)or'Straight'
 if E.ReducedMotion and E.ReducedMotion()then row.style='Static'end
 row.pow=row.style=='Pow'and appearance.pow or nil
 row.stationary=row.style=='Static'or row.style=='Pow'or row.style=='QuickFade'
 row.direction=(crit and nonzero(area.stickyDirection)or nil)or area.direction
 row.behavior=(crit and nonzero(area.stickyBehavior)or nil)or area.behavior
 local horizontalStyle=row.style=='Horizontal'or row.style=='Angled'
 row.separation=nil
 if row.stationary or horizontalStyle then
  row.separationDirection=(row.direction=='Down'or row.behavior=='GrowDown')and -1 or 1
 else row.separationDirection=row.direction=='Down'and -1 or 1 end
 row.opacity=math.max(0,math.min(100,opacity))/100
 row.duration=math.max(.2,crit and area.stickyDuration or area.duration)
 row.fade=math.max(0,math.min(.98,(crit and area.stickyFade or area.fade)or .68))
 row.lastX,row.lastY,row.lastAlpha,row.anchorScale=nil,nil,nil,nil
 row.lastScale=1
 local frame,text,rowIcon=row.frame,row.text,row.icon
 row.powNative=row.pow~=nil and (iconOnly or text.SetTextHeight~=nil)
 row.powTextSize=row.powNative and not iconOnly and fontSize or nil
 row.powIconSide=nil
 frame:SetParent(view.frame);frame:SetScale(1);frame:SetAlpha(0)
 local strata=sample and'DIALOG'or'LOW'
 if row.strata~=strata then frame:SetFrameStrata(strata);row.strata=strata end
 frame:ClearAllPoints();frame:SetPoint('CENTER',view.frame,'CENTER')
 local normalAlignment=M.CenteredStyle(area.style)and'Center'or area.alignment
 local aligned=(iconOnly or M.CenteredStyle(row.style))and'Center'or (crit and nonzero(area.stickyAlignment)or normalAlignment)
 local iconSize=fontSize*M.IconScale(cfg,area,appearance)/100
 local nativeComboPoint=showIcon and icon==M.comboPointIcon
 if nativeComboPoint then iconSize=math.min(iconSize,16/view.scale)end
 local lineWidth,lineHeight=iconSize,iconSize
 row.powIconSize=row.powNative and showIcon and iconSize or nil
 local side=area.iconSide
 text:ClearAllPoints()
 if iconOnly then
  text:SetText('')
  text:Hide()
 else
  local path=media('font',font)
  local flags=M.outlines[outline]or'OUTLINE'
  if not(path and C.ApplyFont(text,path,fontSize,flags))then C.Font(text,fontSize,flags)end
  if row.powTextSize then text:SetWidth(0)end
  text:SetText(message)
  if row.justify~=aligned then text:SetJustifyH(aligned:upper());row.justify=aligned end
  text:SetTextColor(C.Color(appearance.color))
  local naturalWidth=text.GetStringWidth and text:GetStringWidth()or #message*fontSize*.56
  local naturalHeight=text.GetStringHeight and text:GetStringHeight()or fontSize
  lineHeight=(naturalHeight>0 and naturalHeight or fontSize)+2
  local offset=showIcon and iconSize+4 or 0
  lineWidth=math.max(1,naturalWidth+offset+2)
  if row.powTextSize then
   -- A two-sided anchor turns the width into an ellipsis limit when the
   -- client resizes the glyphs. Let the single line size itself instead.
   if row.powIconSize then row.powIconSide=side end
   text:SetPoint('CENTER',frame,'CENTER',side=='Left'and offset/2 or -offset/2,0)
  else
   lineWidth=math.min(row.width,lineWidth)
   text:SetPoint('LEFT',frame,'LEFT',side=='Left'and offset or 0,0)
   text:SetPoint('RIGHT',frame,'RIGHT',side=='Right'and-offset or 0,0)
  end
  text:Show()
 end
 row.alignmentOffset=(aligned=='Left'and-1 or aligned=='Right'and 1 or 0)*(row.width-lineWidth)*.5
 rowIcon:ClearAllPoints()
 if showIcon then
  local point=iconOnly and'CENTER'or(side=='Right'and'RIGHT'or'LEFT')
  rowIcon:SetPoint(point,frame,point);rowIcon:SetSize(iconSize,iconSize);rowIcon:SetTexture(icon);rowIcon:Show()
 else rowIcon:Hide()end
 if nativeComboPoint then
  -- Match the target frame's rim and lit center, cropping the four blank rows.
  rowIcon:SetTexCoord(0,.375,0,.75)
  local fill=row.comboFill
  if not fill then
   fill=frame:CreateTexture(nil,'OVERLAY')
   fill:SetTexture(M.comboPointIcon)
   fill:SetTexCoord(.375,.5625,0,.75)
   fill:SetPoint('CENTER',rowIcon,'CENTER')
   row.comboFill=fill
  end
  fill:SetSize(iconSize*2/3,iconSize);fill:Show()
 elseif row.comboFill and row.comboFill:IsShown()then
  row.comboFill:Hide()
  rowIcon:SetTexCoord(0,1,0,1)
 end
 row.line=math.max(lineHeight,showIcon and iconSize or 0)+(area.backdrop>0 and 4 or 0)
 -- Short boxes still give the message a visible path when the line is taller than the box.
 row.travel=math.max(math.min(10,row.height),row.height-row.line)
 row.spacing=(row.stationary or horizontalStyle)and area.spacing or 0
 row.lineWidth=lineWidth
 frame:SetSize(lineWidth,row.line)
 row.bg:SetVertexColor(.035,.045,.06,area.backdrop/100)
 if crit and row.stationary then
  local busy=view.centerBusy or {};view.centerBusy=busy
  local position=1
  while busy[position]do position=position+1 end
  busy[position]=true;row.centerSlot=position
  if position%2==1 and position>1 then row.separationDirection=-row.separationDirection end
 end
 row.stackInArrivalOrder=row.centerSlot or horizontalStyle
 local now=GetTime()
 row.start=now+(sample and sampleDelay or 0)
 frame:Show();rows[#rows+1]=row;view.live[#view.live+1]=row
 playSound(cfg,appearance,sample)
 M.Wake()
 return true
end
function M.RenderStats()return #rows,#pool end
end

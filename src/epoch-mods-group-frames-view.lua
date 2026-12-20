do
local E=EpochModsStormscion
local C,S,L=E.CPA,E.SpellRules,E.GroupFramesLoader
local G={};E.GroupFrames=G
local defaultHealColor={.30,1,.43}
local healColor,healAlpha=defaultHealColor,.43
function G.RefreshHealStyle(cfg)
 if cfg.healSharedStyle and E.HealingStyle then
  healColor,healAlpha=E.HealingStyle.SharedColor('direct')
 else
  healColor=cfg.healColor or defaultHealColor
  healAlpha=math.max(0,math.min(100,tonumber(cfg.healOpacity)or 43))/100
 end
end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local STOCK=[[Interface\TargetingFrame\UI-StatusBar]]
local debuffColors={Magic={.18,.58,1},Curse={.65,.24,1},Disease={.85,.50,.19},Poison={.25,.8,.20},none={.86,.20,.18}}
local bands={'hot','defensive','debuff','prep'}
local badges={
 leader={[[Interface\GroupFrame\UI-Group-LeaderIcon]],0,1,0,1},
 loot={[[Interface\GroupFrame\UI-Group-MasterLooter]],0,1,0,1},
 tank={[[Interface\LFGFrame\UI-LFG-ICON-PORTRAITROLES]],0,19/64,22/64,41/64},
 healer={[[Interface\LFGFrame\UI-LFG-ICON-PORTRAITROLES]],20/64,39/64,1/64,20/64},
}
local badgeOrder={'role','leader','loot'}
local badgeSize,badgeGap=9,1
local powerGap=1
local defensiveSize,defensiveOffset=13,11
local hotSize,prepSize,debuffSize,iconGap=11,9,13,2
local tileEdges={'Off','TOP','LEFT','RIGHT','BOTTOM'}
local tileCorners={'TOPLEFT','TOPRIGHT','BOTTOMLEFT','BOTTOMRIGHT'}
local tileTextPoints={'TOP','CENTER','BOTTOM'}
local tileIconOrder={'debuff','hot','defensive','mark','prep','badge'}
local stockAuraSlots={
 hot={'BOTTOMLEFT',1,2,hotSize,1}, prep={'BOTTOMLEFT',1,2,prepSize,1},
 defensive={'TOPRIGHT',-2,-defensiveOffset,defensiveSize,-1},debuff={'BOTTOMRIGHT',-2,2,debuffSize,-1},
}
G.MaxPartyPowerHeight=10
function G.PartyGeometry(layout)
 local power=math.max(0,math.min(G.MaxPartyPowerHeight,tonumber(layout.powerHeight) or 0))
 return layout.height+(power>0 and power+powerGap or 0),power
end
local stateIcons={
 Dead={path=[[Interface\TargetingFrame\UI-TargetingFrame-Skull]],color={1,.77,.72},crop=0},
 Ghost={path=[[Interface\Icons\Spell_Holy_GuardianSpirit]],color={.86,.83,1},crop=.10},
}
local function show(f,wanted)
 if wanted and not f:IsShown()then f:Show()elseif not wanted and f:IsShown()then f:Hide()end
end
G.Show=show
local function texture(f,layer,path)
 local t=f:CreateTexture(nil,layer);t:SetTexture(path or WHITE);return t
end
local borderEdges={'TOP','BOTTOM','LEFT','RIGHT'}
local function placeBorder(result,f,width,outset)
 for i,edge in ipairs(borderEdges)do
  local t=result[i]
  t:ClearAllPoints()
  if i<3 then
   local y=i==1 and outset or -outset
   t:SetPoint(edge..'LEFT',f,edge..'LEFT',-outset,y);t:SetPoint(edge..'RIGHT',f,edge..'RIGHT',outset,y)
   t:SetHeight(width)
  else
   local x=i==3 and -outset or outset
   t:SetPoint('TOP'..edge,f,'TOP'..edge,x,outset-width);t:SetPoint('BOTTOM'..edge,f,'BOTTOM'..edge,x,width-outset)
   t:SetWidth(width)
  end
 end
end
local function border(f,width,r,g,b,a,outset)
 local result={}
 for i=1,#borderEdges do
  local t=texture(f,'OVERLAY');t:SetVertexColor(r,g,b,a);result[i]=t
 end
 placeBorder(result,f,width,outset or 0)
 return result
end
local function lines(list,wanted,color)
 for _,t in ipairs(list)do
  if wanted and color then t:SetVertexColor(color[1],color[2],color[3],.95)end
  show(t,wanted)
 end
end
local function iconForeground(icon)
 if not icon.foreground then
  local overlay=CreateFrame('Frame',nil,icon)
  overlay:SetAllPoints(icon)
  overlay:SetFrameLevel(icon.swipe:GetFrameLevel()+1)
  overlay:EnableMouse(false)
  icon.foreground=overlay
 end
 return icon.foreground
end
local function icons(f,count,corner,dx,dy,size,dir,anchor)
 local list={}
 for i=1,count do
  local s=CreateFrame('Frame',nil,f);s:SetSize(size,size);s:EnableMouse(false)
  s:SetPoint(corner,anchor or f,corner,dx+(i-1)*(size+iconGap)*dir,dy)
  s.image=texture(s,'ARTWORK');s.image:SetAllPoints(s);s.image:SetTexCoord(.07,.93,.07,.93)
  s.swipe=CreateFrame('Cooldown',nil,s,'CooldownFrameTemplate');s.swipe:SetAllPoints(s);s.swipe:EnableMouse(false)
  if s.swipe.SetDrawEdge then s.swipe:SetDrawEdge(false)end
  s.swipe.noCooldownCount=true
  if s.swipe.SetHideCountdownNumbers then s.swipe:SetHideCountdownNumbers(true)end
  s.stack=s:CreateFontString(nil,'OVERLAY');s.stack:SetPoint('BOTTOMRIGHT',s,'BOTTOMRIGHT',0,0);C.Font(s.stack,8,'OUTLINE')
  s:Hide();list[i]=s
 end
 return list
end
local danger={1,.19,.13}
local rising={1,.65,.20}
local defensiveBorder={.96,.75,.36}

function G.CreateThreatBar(parent,anchor,offset)
 local bar=CreateFrame('StatusBar',nil,parent)
 local edge=offset and 'BOTTOM' or 'TOP'
 local y=offset or -1
 bar:SetPoint(edge..'LEFT',anchor,edge..'LEFT',1,y)
 bar:SetPoint(edge..'RIGHT',anchor,edge..'RIGHT',-1,y)
 bar:SetHeight(3);bar:SetMinMaxValues(0,100);bar:SetStatusBarTexture(WHITE)
 local bg=texture(bar,'BACKGROUND');bg:SetPoint('TOPLEFT',-1,1);bg:SetPoint('BOTTOMRIGHT',1,-1)
 bg:SetVertexColor(.09,.044,.03,.95)
 bar:EnableMouse(false);bar:Hide()
 return bar
end

function G.PaintThreatBar(bar,value)
 show(bar,value~=nil)
 if value then
  local color=value>=95 and danger or rising
  if bar.warningColor~=color then
   bar:SetStatusBarColor(color[1],color[2],color[3]);bar.warningColor=color
  end
  bar:SetValue(math.min(value,100))
 end
end

function G.Tile(parent)
 local f=CreateFrame('Frame',nil,parent);f:SetAllPoints(parent);f:EnableMouse(false)
 local bg=texture(f,'BACKGROUND');bg:SetAllPoints(f);bg:SetVertexColor(.08,.08,.09,.92)
 f.health=CreateFrame('StatusBar',nil,f);f.health:SetPoint('TOPLEFT',f,'TOPLEFT',2,-2)
 f.health:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-2,2)
 f.health:SetMinMaxValues(0,1)
 f.health:EnableMouse(false)
 f.power=CreateFrame('StatusBar',nil,f);f.power:SetPoint('BOTTOMLEFT',2,2);f.power:SetPoint('BOTTOMRIGHT',-2,2);f.power:SetHeight(2)
 f.power:SetMinMaxValues(0,1)
 f.power:EnableMouse(false)
 f.heal=texture(f.health,'OVERLAY');f.absorb=texture(f.health,'OVERLAY');f.overflow=texture(f.health,'OVERLAY')
 f.heal:SetVertexColor(.30,1,.43,.43);f.absorb:SetVertexColor(.54,.8,1,.67);f.overflow:SetVertexColor(.54,.82,1,.86)
 f.overflow:SetPoint('TOPRIGHT',f.health,'TOPRIGHT');f.overflow:SetPoint('BOTTOMRIGHT',f.health,'BOTTOMRIGHT');f.overflow:SetWidth(2)
 f.art=CreateFrame('Frame',nil,f);f.art:SetAllPoints();f.art:SetFrameLevel(f.health:GetFrameLevel()+3);f.art:EnableMouse(false)
 f.dispel=border(f.art,1,.2,.6,1,1)
 f.aggro=border(f.art,2,1,.19,.13,.95,2)
 f.aggroGlow=border(f.art,1,1,.14,.08,.38,3)
 f.target=texture(f.art,'OVERLAY');f.target:SetPoint('TOPRIGHT',-2,-2);f.target:SetSize(3,3);f.target:SetVertexColor(1,.82,.34,1)
 f.name=f.art:CreateFontString(nil,'OVERLAY');f.name:SetJustifyH('LEFT');C.Font(f.name,9,'OUTLINE');f.name.textSize=9
 f.hp=f.art:CreateFontString(nil,'OVERLAY');f.hp:SetPoint('CENTER',f.health,'CENTER',0,0)
 f.hp:SetJustifyH('CENTER');f.hp:SetJustifyV('MIDDLE');C.Font(f.hp,10,'OUTLINE');f.hp.textSize=10
 f.stateIcon=texture(f.art,'OVERLAY');f.stateIcon:SetPoint('CENTER',f.health,'CENTER');f.stateIcon:SetSize(15,15);f.stateIcon:Hide()
 f.info=f.art:CreateFontString(nil,'OVERLAY');f.info:SetPoint('TOPRIGHT',-4,-4);C.Font(f.info,8,'OUTLINE')
 f.badges={}
 for _,slot in ipairs(badgeOrder)do
  local t=texture(f.art,'OVERLAY');t:SetSize(badgeSize,badgeSize);f.badges[slot]=t
 end
 f.mark=f.art:CreateTexture(nil,'OVERLAY',nil,1)
 f.mark:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
 f.mark:SetSize(12,12);f.mark:SetPoint('LEFT',f.health,'LEFT',-9,0)
 f.hot=CreateFrame('StatusBar',nil,f.art);f.hot:SetPoint('TOPLEFT',2,-1);f.hot:SetPoint('TOPRIGHT',-2,-1);f.hot:SetHeight(3)
 f.hot:SetMinMaxValues(0,1)
 f.hot:EnableMouse(false)
 f.threat=CreateFrame('StatusBar',nil,f.art);f.threat:SetPoint('BOTTOMLEFT',f.health,'BOTTOMLEFT',0,3)
 f.threat:SetPoint('BOTTOMRIGHT',f.health,'BOTTOMRIGHT',0,3);f.threat:SetHeight(2)
 f.threat:SetMinMaxValues(0,100)
 f.threat:EnableMouse(false)
 f.personalThreat=G.CreateThreatBar(f.art,f.health)
 f.groups={hot=icons(f.art,2,'BOTTOMLEFT',1,2,hotSize,1,f.health),
  defensive=icons(f.art,2,'TOPRIGHT',-2,-defensiveOffset,defensiveSize,-1,f.health),
  debuff=icons(f.art,2,'BOTTOMRIGHT',-2,2,debuffSize,-1,f.health),prep=icons(f.art,3,'BOTTOMLEFT',1,2,prepSize,1,f.health)}
 f.prepShift=0
 return f
end
function G.SetBarTextures(f,choice)
 local texture=E.PlayerFrame and E.PlayerFrame.BarTexture
 local selection=tonumber(choice)
 selection=selection and selection>1 and selection-1 or nil
 local path=texture and texture('health',selection)or STOCK
 local power=texture and texture('power',selection)or path
 if path~=f.path then
  f.path=path
  f.health:SetStatusBarTexture(path)
  f.heal:SetTexture(path);f.absorb:SetTexture(path)
  -- Apply fixed tints after the status bars have their fill textures.
  f.hot:SetStatusBarTexture(path);f.hot:SetStatusBarColor(.15,.93,.37)
  f.threat:SetStatusBarTexture(path);f.threat:SetStatusBarColor(1,.48,.19)
 end
 if power~=f.powerPath then
  f.powerPath=power
  f.power:SetStatusBarTexture(power)
 end
end
local function placeEdge(bar,f,edge,offset,thickness,insets)
 local vertical=edge=='LEFT' or edge=='RIGHT'
 bar:ClearAllPoints()
 bar:SetOrientation(vertical and 'VERTICAL' or 'HORIZONTAL')
 if vertical then
  local x=edge=='LEFT' and offset or -offset
  bar:SetPoint('TOP'..edge,f,'TOP'..edge,x,-insets.TOP)
  bar:SetPoint('BOTTOM'..edge,f,'BOTTOM'..edge,x,insets.BOTTOM)
  bar:SetWidth(thickness)
 elseif edge~='Off' then
  local y=edge=='TOP' and -offset or offset
  bar:SetPoint(edge..'LEFT',f,edge..'LEFT',insets.LEFT,y)
  bar:SetPoint(edge..'RIGHT',f,edge..'RIGHT',-insets.RIGHT,y)
  bar:SetHeight(thickness)
 end
end
local function raidEdge(f,bar,key,fallback,insets)
 local edge=tileEdges[f.raidTile[key]] or fallback
 bar.tileEdge,bar.tileOffset=edge,insets[edge]
 if edge~='Off' then insets[edge]=insets[edge]+3 end
end
local function styleRaidTile(f,layout)
 f.raidTile=layout.tile
 f.powerInset=0
 local insets={TOP=2,BOTTOM=2,LEFT=2,RIGHT=2}
 raidEdge(f,f.power,'powerEdge','LEFT',insets)
 raidEdge(f,f.hot,'hotEdge','TOP',insets)
 raidEdge(f,f.threat,'threatEdge','RIGHT',insets)
 f.personalThreat.tileEdge,f.personalThreat.tileOffset=f.threat.tileEdge,f.threat.tileOffset
 for _,bar in ipairs({f.power,f.hot,f.threat,f.personalThreat})do
  placeEdge(bar,f,bar.tileEdge,bar.tileOffset,2,insets)
 end
 f.health:ClearAllPoints()
 f.health:SetPoint('TOPLEFT',f,'TOPLEFT',insets.LEFT,-insets.TOP)
 f.health:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-insets.RIGHT,insets.BOTTOM)
 f.health:SetOrientation('VERTICAL')
 f.overflow:ClearAllPoints()
 f.overflow:SetPoint('TOPLEFT',f.health,'TOPLEFT')
 f.overflow:SetPoint('TOPRIGHT',f.health,'TOPRIGHT')
 f.overflow:SetHeight(2)
 placeBorder(f.aggro,f.art,1,-1)
 placeBorder(f.aggroGlow,f.art,1,-2)
 f.name:SetJustifyH('CENTER')
 for _,label in ipairs({f.name,f.hp,f.info})do
  if label.SetWordWrap then label:SetWordWrap(false)end
 end
 f.raidInsets=insets
end
local function restoreHorizontal(f)
 f.raidTile,f.raidInsets=nil,nil
 f.powerInset=-1
 f.health:SetOrientation('HORIZONTAL')
 f.overflow:ClearAllPoints()
 f.overflow:SetPoint('TOPRIGHT',f.health,'TOPRIGHT')
 f.overflow:SetPoint('BOTTOMRIGHT',f.health,'BOTTOMRIGHT')
 f.overflow:SetWidth(2)
 placeBorder(f.aggro,f.art,2,2)
 placeBorder(f.aggroGlow,f.art,1,3)
 for _,bar in ipairs({f.power,f.hot,f.threat,f.personalThreat})do
  bar.tileEdge,bar.tileOffset=nil,nil
  bar:ClearAllPoints();bar:SetOrientation('HORIZONTAL')
 end
 f.power:SetPoint('BOTTOMLEFT',2,2);f.power:SetPoint('BOTTOMRIGHT',-2,2)
 f.hot:SetPoint('TOPLEFT',2,-1);f.hot:SetPoint('TOPRIGHT',-2,-1);f.hot:SetHeight(3)
 f.threat:SetPoint('BOTTOMLEFT',f.health,'BOTTOMLEFT',0,3)
 f.threat:SetPoint('BOTTOMRIGHT',f.health,'BOTTOMRIGHT',0,3);f.threat:SetHeight(2)
 f.personalThreat:SetPoint('TOPLEFT',f.health,'TOPLEFT',1,-1)
 f.personalThreat:SetPoint('TOPRIGHT',f.health,'TOPRIGHT',-1,-1);f.personalThreat:SetHeight(3)
 f.hp:ClearAllPoints();f.hp:SetPoint('CENTER',f.health,'CENTER')
 f.info:ClearAllPoints();f.info:SetPoint('TOPRIGHT',-4,-4)
 f.stateIcon:ClearAllPoints();f.stateIcon:SetPoint('CENTER',f.health,'CENTER')
 f.stateIcon:SetSize(15,15)
 f.raidStateSize=nil
 f.name:SetJustifyH('LEFT')
 f.hp:SetWidth(0);f.info:SetWidth(0)
 for _,label in ipairs({f.name,f.hp,f.info,f.stateIcon})do
  label.raidPoint,label.raidTextWidth=nil,nil
  if label.SetWordWrap then label:SetWordWrap(label~=f.name)end
 end
 f.nameX=nil
 f.defensiveInset,f.prepShift=defensiveOffset,0
 f.mark:SetSize(12,12);f.mark:ClearAllPoints();f.mark:SetPoint('LEFT',f.health,'LEFT',-9,0)
 f.mark.raidCorner=nil
 for _,badge in pairs(f.badges)do badge:SetSize(badgeSize,badgeSize);badge.badgeX,badge.raidCorner=nil,nil end
 for band,icons in pairs(f.groups)do
  local point,x,y,size,direction=unpack(stockAuraSlots[band])
  for i,icon in ipairs(icons)do
   icon:SetSize(size,size);icon:ClearAllPoints();icon.raidCorner=nil
   icon:SetPoint(point,f.health,point,x+(i-1)*(size+iconGap)*direction,y)
  end
 end
end
function G.Style(f,width,pet,partyPowerHeight,textureChoice,raidLayout)
 G.SetBarTextures(f,textureChoice)
 f.partyPowerHeight=partyPowerHeight
 f.tileWidth=width;f.pet=pet
 if raidLayout and raidLayout.vertical then
  styleRaidTile(f,raidLayout)
  return
 end
 if f.raidTile then restoreHorizontal(f)end
 local extra=partyPowerHeight and partyPowerHeight>0 and partyPowerHeight+powerGap or 0
 if (f.powerInset or 0)~=extra then
  f.powerInset=extra
  f.health:ClearAllPoints()
  f.health:SetPoint('TOPLEFT',f,'TOPLEFT',2,-2)
  f.health:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-2,2+extra)
  f.power:SetHeight(extra>0 and partyPowerHeight or 2)
 end
 local defensiveInset=defensiveOffset
 if partyPowerHeight then
  local healthHeight=f:GetParent():GetHeight()-4-extra
  defensiveInset=math.min(defensiveInset,math.max(0,healthHeight-defensiveSize-1))
 end
 if (f.defensiveInset or defensiveOffset)~=defensiveInset then
  f.defensiveInset=defensiveInset
  for i,icon in ipairs(f.groups.defensive)do
   icon:ClearAllPoints()
   icon:SetPoint('TOPRIGHT',f.health,'TOPRIGHT',-2-(i-1)*(defensiveSize+2),-defensiveInset)
  end
 end
end
local function nameSpace(f,m,name,hasStatus)
 local x=4
 for _,slot in ipairs(badgeOrder)do
  local key=slot=='role' and m.role or m[slot] and slot
  local art=(f.raidTile or name~=nil and not hasStatus)and badges[key]
  local t=f.badges[slot]
  if art then
   if t.badgeKey~=key then t:SetTexture(art[1]);t:SetTexCoord(unpack(art,2));t.badgeKey=key end
   if not f.raidTile and t.badgeX~=x then t:ClearAllPoints();t:SetPoint('TOPLEFT',f.art,'TOPLEFT',x,-4);t.badgeX=x end
   x=x+badgeSize+badgeGap
  end
  show(t,art)
 end
 if f.raidTile then return f.hp.raidTextWidth end
 if x>4 then x=x+1 end
 if x~=f.nameX then
  f.name:ClearAllPoints();f.name:SetPoint('TOPLEFT',f.art,'TOPLEFT',x,-4);f.nameX=x
 end
 return math.max(1,f.tileWidth-x-(hasStatus and 40 or 4))
end
local function clip(t,bar,from,to,vertical)
 if to<=from then show(t,false);return end
 local length=vertical and bar:GetHeight()or bar:GetWidth()
 if from~=t.from or to~=t.to or length~=t.barLength or vertical~=t.vertical then
  t.from,t.to,t.barLength,t.vertical=from,to,length,vertical
  t:ClearAllPoints()
  if vertical then
   t:SetPoint('BOTTOMLEFT',bar,'BOTTOMLEFT',0,length*from)
   t:SetPoint('TOPRIGHT',bar,'BOTTOMRIGHT',0,length*to)
  else
   t:SetPoint('TOPLEFT',bar,'TOPLEFT',length*from,0)
   t:SetPoint('BOTTOMRIGHT',bar,'BOTTOMLEFT',length*to,0)
  end
 end
 show(t,true)
end
local function auraTimerPolicies(D)
 if D and D.Policy then return D.Policy('groupBuffs'),D.Policy('groupFrames')end
end
local function paintIconTimer(icon,a,D,policy,now)
 local duration,expires=a.duration,a.expires
 local timed=duration and duration>0 and expires and expires>now
 local alpha=timed and (policy and policy.alpha or 1)or 0
 if alpha>0 then
  if icon.expiry~=expires or icon.duration~=duration then
   icon.expiry,icon.duration=expires,duration
   icon.swipe:SetCooldown(expires-duration,duration)
  end
  if icon.swipeAlpha~=alpha then icon.swipe:SetAlpha(alpha);icon.swipeAlpha=alpha end
 end
 show(icon.swipe,alpha>0)
 if timed and policy and policy.text then
  if not icon.countdown then
   local overlay=iconForeground(icon)
   icon.countdown=overlay:CreateFontString(nil,'OVERLAY')
   icon.countdown:SetPoint('CENTER',overlay,'CENTER')
  end
  local remaining=expires-now
  local text=D.Format(remaining)
  if icon.countdownText~=text then icon.countdown:SetText(text);icon.countdownText=text end
  local size=D.cfg.textSize
  if D.cfg.fit then size=math.max(6,math.min(size,icon:GetHeight()*.7,icon:GetWidth()/math.max(1,#text*.62)))end
  C.Font(icon.countdown,math.floor(size+.5),'OUTLINE')
  if D.SetCountdownColor then D.SetCountdownColor(icon.countdown,remaining)end
  show(icon.countdown,true)
 elseif icon.countdown then show(icon.countdown,false)end
end
local function activeHot(a,now)
 return a.expires<=0 or a.expires>now
end
local function applyIcons(icons,list,limit,excluded,colorBorders,D,policy,now)
 local index=0
 for i,f in ipairs(icons)do
  local a
  if list and i<=limit then
   repeat
    index=index+1;a=list[index]
   until not a or (a~=excluded and (a.kind~='hot' or activeHot(a,now)))
  end
  if a then
   f.aura=a
   if f.path~=a.icon then f.image:SetTexture(a.icon);f.path=a.icon end
   if f.missing~=a.missing then f.image:SetDesaturated(a.missing==true);f.missing=a.missing end
   local color
   if colorBorders==true then color=debuffColors[a.debuffType] or debuffColors.none
   elseif colorBorders and a.kind=='defensive'then color=colorBorders end
   if f.borderColor~=color then
    -- Keep the four edges inside the icon and above the native swipe.
    if color and not f.border then f.border=border(iconForeground(f),1,1,1,1,1)end
    lines(f.border,color,color);f.borderColor=color
   end
   local stack=a.count and a.count>1 and a.count or ''
   if f.count~=stack then f.stack:SetText(stack);f.count=stack end
   paintIconTimer(f,a,D,policy,now)
   show(f,true)
  else f.aura=nil;show(f,false)end
 end
end
function G.HoverAura(f)
 if f and MouseIsOver then
  if f.hotAura and f.hot:IsShown() and MouseIsOver(f.hot)then return f.hotAura,'hotStrip' end
  for _,band in ipairs(bands)do
   for _,icon in ipairs(f.groups[band])do
    if icon.aura and icon:IsShown() and MouseIsOver(icon)then return icon.aura,band end
   end
  end
 end
end
function G.PaintHotStrip(f,strip,now)
 local visible=f.hot.tileEdge~='Off' and strip and strip.duration>0 and strip.expires>now
 f.hotAura=visible and strip or nil
 show(f.hot,visible)
 if visible then f.hot:SetValue(math.min(1,(strip.expires-now)/strip.duration))end
 return visible
end
local function chooseHot(m,hots,healer,now)
 local best,current,expiry
 local count=0
 if hots then
  for _,a in ipairs(hots)do
   if activeHot(a,now)then
    count=count+1
    if a.expires>now and (not expiry or a.expires<expiry)then expiry=a.expires end
    if healer and a.strip~=false and a.duration>0 and a.expires>now then
     if (a.key or a.id)==m.hotKey and a.caster==m.hotCaster then current=a end
     if not best or a.priority>best.priority or (a.priority==best.priority and
        (a.expires<best.expires or (a.expires==best.expires and (a.id or 0)<(best.id or 0))))then
      best=a
     end
    end
   end
  end
 end
 if current and current.priority>=best.priority then best=current end
 -- The aura records are recycled on each scan. Remember the spell and caster.
 m.hotKey,m.hotCaster=best and (best.key or best.id),best and best.caster
 m.hotExpiry=expiry
 return best,count
end
local offlineColor={.76,.77,.8}
local whiteText={1,1,1}
local emptyTextConfig={}
local textOutlines={'','OUTLINE','THICKOUTLINE'}
local function textStyle(region,size,color,outline)
 if region.textSize~=size or region.textOutline~=outline then
  C.Font(region,size,outline);region.textSize,region.textOutline=size,outline
 end
 local r,g,b=C.Color(color,whiteText)
 if region.textR~=r or region.textG~=g or region.textB~=b then
  region:SetTextColor(r,g,b);region.textR,region.textG,region.textB=r,g,b
 end
end
-- Measure the unrestricted string. A constrained FontString adds its own ellipsis.
local function paintName(f,m,name,hasStatus,cfg,size,color,outline)
 local width=nameSpace(f,m,name,hasStatus)
 local label=f.name
 local fit=cfg.fitNames==true
 local limit=fit and 0 or cfg.nameLimit or 0
 name=name or ''
 if label.sourceName==name and label.fitWidth==width and label.baseSize==size
  and label.textOutline==outline and label.fitNames==fit and label.nameLimit==limit then
  textStyle(label,label.textSize,color,outline)
  return
 end
 label.sourceName,label.fitWidth,label.baseSize=name,width,size
 label.fitNames,label.nameLimit=fit,limit
 if limit>0 and #name>limit then
  local count=0
  for pos in name:gmatch('()[^\128-\191]')do
   if count==limit then name=name:sub(1,pos-1);break end
   count=count+1
  end
 end
 textStyle(label,size,color,outline)
 label:SetText(name)
 if name=='' then return end
 while label:GetStringWidth()>width do
  if fit and size>6 then
   size=size-1
   textStyle(label,size,color,outline)
  else
   name=name:sub(1,(name:find('[^\128-\191][\128-\191]*$')or 1)-1)
   label:SetText(name)
   if name=='' then break end
  end
 end
end
local function formatHealth(amount)
 if amount>=1000 then return ('%.1fk'):format(amount/1000)end
 return tostring(amount)
end
local function raidTextPoint(region,health,point,y,width)
 if region.raidPoint~=point or region.raidY~=y then
  region:ClearAllPoints();region:SetPoint(point,health,point,0,y)
  region.raidPoint,region.raidY=point,y
 end
 if width and region.raidTextWidth~=width then
  region:SetWidth(width);region.raidTextWidth=width
 end
end
local function layoutRaidText(f,nameMode,nameSize,healthSize)
 local nameAt=f.raidTile.nameAnchor or 3
 local healthAt=f.raidTile.healthAnchor or 1
 if not tileTextPoints[nameAt]then nameAt=3 end
 if not tileTextPoints[healthAt]then healthAt=1 end
 local nameHeight=nameMode~=2 and nameSize+1 or 0
 local iconSize=math.min(12,healthSize)
 local healthHeight=math.max(healthSize,iconSize,8)+1
 local space=f.textSpace or {}
 f.textSpace=space
 space[1],space[2],space[3]=0,0,0
 space[nameAt]=nameHeight
 space[healthAt]=space[healthAt]+healthHeight
 local nameY,healthY
 if nameAt==2 then nameY=nameAt==healthAt and healthHeight/2 or 0
 else nameY=nameAt==1 and -1 or 1 end
 if healthAt==2 then healthY=nameAt==healthAt and -nameHeight/2 or 0
 else
  local offset=1+(nameAt==healthAt and nameHeight or 0)
  healthY=healthAt==1 and -offset or offset
 end
 local width=math.max(1,f.tileWidth-f.raidInsets.LEFT-f.raidInsets.RIGHT-4)
 raidTextPoint(f.name,f.health,tileTextPoints[nameAt],nameY)
 raidTextPoint(f.hp,f.health,tileTextPoints[healthAt],healthY,width)
 raidTextPoint(f.info,f.health,tileTextPoints[healthAt],healthY,width)
 raidTextPoint(f.stateIcon,f.health,tileTextPoints[healthAt],healthY)
 if f.raidStateSize~=iconSize then f.stateIcon:SetSize(iconSize,iconSize);f.raidStateSize=iconSize end
end
local function placeRaidIcon(f,icon,anchor,size,columns,room,centerRoom)
 if not icon:IsShown()then return end
 local used=f.raidIconSlots
 local index=used[anchor]
 local top=anchor<=2
 local other=used[top and anchor+2 or anchor-2]
 local step=size+1
 local row=math.floor(index/columns)
 local occupied=math.ceil(other/columns)*step
 if (row+1)*step>(centerRoom or room-occupied)then icon:Hide();return end
 used[anchor]=index+1
 local left=anchor%2==1
 local x=2+index%columns*step
 local y=2+f.textSpace[top and 1 or 3]+row*step
 local corner=tileCorners[anchor]
 x=left and x or -x
 y=top and -y or y
 if icon.raidCorner~=corner or icon.raidX~=x or icon.raidY~=y or icon.raidSize~=size then
  icon:SetSize(size,size)
  icon:ClearAllPoints();icon:SetPoint(corner,f.health,corner,x,y)
  icon.raidCorner,icon.raidX,icon.raidY,icon.raidSize=corner,x,y,size
 end
end
local raidIconAnchors={debuff=2,defensive=1,mark=4,hot=3,prep=3,badge=1}
local function paintRaidIcons(f,height)
 local used=f.raidIconSlots or {}
 f.raidIconSlots=used
 used[1],used[2],used[3],used[4]=0,0,0,0
 local width=f.tileWidth-f.raidInsets.LEFT-f.raidInsets.RIGHT
 local size=width<42 and 8 or 9
 local columns=math.max(1,math.floor((width/2-1)/(size+1)))
 local space=f.textSpace
 local room=height-space[1]-space[3]-4
 for _,band in ipairs(tileIconOrder)do
  local anchor=f.raidTile[band..'Anchor']
  if not tileCorners[anchor]then anchor=raidIconAnchors[band] end
  local centerRoom=space[2]>0 and (height-space[2])/2-space[anchor<=2 and 1 or 3]-2 or nil
  if band=='mark'then
   placeRaidIcon(f,f.mark,anchor,size,columns,room,centerRoom)
  elseif band=='badge'then
   for _,slot in ipairs(badgeOrder)do placeRaidIcon(f,f.badges[slot],anchor,size,columns,room,centerRoom)end
  else
   for _,icon in ipairs(f.groups[band])do placeRaidIcon(f,icon,anchor,size,columns,room,centerRoom)end
  end
 end
end
function G.Paint(f,m,cfg,layout,role,now,textLayout)
 local dead=m.dead or m.ghost or m.offline
 local alive=not dead and m.max>0
 local fraction=alive and math.min(1,m.hp/m.max)or 0
 f.health:SetValue(fraction)
 local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
 f.health:SetStatusBarColor(color and color.r or .32,color and color.g or .66,color and color.b or .45)
 local powerColor=PowerBarColor and PowerBarColor[m.powerType]
 local powerEnabled
 if f.partyPowerHeight then powerEnabled=f.partyPowerHeight>0
 else powerEnabled=cfg.power~=1 and (cfg.power==3 or m.powerType==0)end
 local hasPower=not dead and not f.pet and m.powerMax>0 and powerEnabled and f.power.tileEdge~='Off'
 show(f.power,hasPower)
 if hasPower then
  f.power:SetStatusBarColor(powerColor and powerColor.r or .24,powerColor and powerColor.g or .45,powerColor and powerColor.b or .96)
  f.power:SetValue(math.min(1,m.power/m.powerMax))
 end
 local incoming=alive and cfg.showHeals and (m.heal or 0)/m.max or 0
 if incoming>0 and (f.healRed~=healColor[1] or f.healGreen~=healColor[2] or f.healBlue~=healColor[3] or f.healAlpha~=healAlpha)then
  f.healRed,f.healGreen,f.healBlue,f.healAlpha=healColor[1],healColor[2],healColor[3],healAlpha
  f.heal:SetVertexColor(f.healRed,f.healGreen,f.healBlue,f.healAlpha)
 end
 local shield=alive and cfg.showShields and (m.shield or 0)/m.max or 0
 clip(f.heal,f.health,fraction,math.min(1,fraction+incoming),f.raidTile~=nil)
 clip(f.absorb,f.health,fraction,math.min(1,fraction+shield),f.raidTile~=nil)
 show(f.overflow,shield>0 and fraction+shield>1)
 local textConfig=textLayout or cfg[layout=='raid'and 'raid'or 'party']or emptyTextConfig
 local outline=textOutlines[cfg.textOutline]or 'OUTLINE'
 local deficit=m.max-m.hp
 local state=m.offline and 'Offline' or m.ghost and 'Ghost' or m.dead and 'Dead'
 local stateIcon=stateIcons[state]
 if f.healthState~=state then
  if stateIcon then
   local crop=stateIcon.crop
   f.stateIcon:SetTexture(stateIcon.path);f.stateIcon:SetVertexColor(unpack(stateIcon.color))
   f.stateIcon:SetTexCoord(crop,1-crop,crop,1-crop)
  end
  f.healthState=state
 end
 local healthText=''
 if not f.pet and not stateIcon then
  if state then healthText=state
  elseif textConfig.healthText==2 then healthText=formatHealth(m.hp)
  elseif textConfig.healthText~=3 and deficit>0 then healthText='-'..formatHealth(deficit)end
 end
 local nameMode=L.NameVisibility(textConfig,cfg)
 local name=not f.pet and (f.raidTile or not dead)and not(nameMode==3 and m.combat)and m.name or nil
 if name and nameMode==2 then name=''end
 local nameSize,hpSize=textConfig.nameSize or 9,textConfig.healthSize or 10
 local insets=f.raidInsets
 local raidHeight=insets and f:GetParent():GetHeight()-insets.TOP-insets.BOTTOM
 if raidHeight or name and name~='' and healthText~=''then
  local height=math.max(12,(raidHeight or f:GetParent():GetHeight()-(f.powerInset or 0))-6)
  if nameSize+hpSize>height then
   nameSize=math.max(6,math.min(height-6,math.floor(height*nameSize/(nameSize+hpSize))))
   hpSize=height-nameSize
  end
 end
 if not f.pet then
  textStyle(f.hp,hpSize,state=='Offline'and offlineColor or textConfig.healthColor,outline)
  textStyle(f.info,8,whiteText,outline)
 end
 local info=not f.pet and (m.info or '')or ''
 if f.raidTile then
  layoutRaidText(f,nameMode,nameSize,hpSize)
  if m.ready=='notready'then info='|cffff6e65No|r' end
 end
 show(f.stateIcon,not f.pet and stateIcon and (not f.raidTile or info==''))
 f.hp:SetText(f.raidTile and info~='' and '' or healthText)
 paintName(f,m,name,m.info and m.info~='',cfg,nameSize,textConfig.nameColor,outline)
 f.info:SetText(info)
 if m.mark and SetRaidTargetIconTexture then SetRaidTargetIconTexture(f.mark,m.mark)end
 show(f.mark,not f.pet and m.mark~=nil)
 local inRange=m.fadeInRange
 if inRange==nil then inRange=m.inRange end
 local alpha=cfg.fadeOutOfRange~=false and inRange==false and (cfg.rangeOpacity or 45)/100 or 1
 if alpha~=f.rangeAlpha then f:SetAlpha(alpha);f.rangeAlpha=alpha end
 show(f.target,m.target==true)
 local status=m.threatStatus or (m.aggro and 2 or 0)
 local relevant=not dead and cfg.showThreat and not ((role==3 or role==4) and m.expectedTank)
 local aggro=relevant and status>=2
 local approaching=relevant and role==4 and status==1
 lines(f.aggro,aggro or approaching,approaching and rising or danger)
 lines(f.aggroGlow,aggro)
 lines(f.dispel,not dead and cfg.showDispels and m.dispel~=nil,debuffColors[m.dispel])
 show(f.threat,not dead and role~=3 and cfg.threatBar and m.threat~=nil and f.threat.tileEdge~='Off')
 if m.threat and role~=3 then f.threat:SetValue(math.min(m.threat,100))end
 G.PaintThreatBar(f.personalThreat,not dead and role==3 and cfg.personalThreatWarning~=false and
  f.personalThreat.tileEdge~='Off' and m.threat or nil)
 local visible=not dead and not f.pet
 local hots=visible and cfg.showHots and m.hot
 local strip,hotCount=chooseHot(m,hots,role==2 and f.hot.tileEdge~='Off',now)
 G.PaintHotStrip(f,strip,now)
 local hotLimit,prepLimit=layout=='raid'and 1 or 2,layout=='raid'and 1 or 3
 local prep=visible and not m.combat and m.prep
 local shift=0
 if layout=='party'and prep and prep[1]and prep[1].missing then
  local hotStep,prepStep=hotSize+iconGap,prepSize+iconGap
  local debuffs=m.debuff and math.min(2,#m.debuff)or 0
  local room=(f.tileWidth or f.health:GetWidth())-5-debuffs*(debuffSize+iconGap)
  prepLimit=math.max(0,math.min(prepLimit,math.floor(room/prepStep)))
  hotLimit=math.max(0,math.min(hotLimit,math.floor((room-math.min(#prep,prepLimit)*prepStep)/hotStep)))
  shift=math.min(hotLimit,hotCount-(strip and 1 or 0))*hotStep
 elseif hotCount>0 then prep=nil end
 if shift~=f.prepShift then
  f.prepShift=shift
  for i,icon in ipairs(f.groups.prep)do
   icon:ClearAllPoints()
   icon:SetPoint('BOTTOMLEFT',f.health,'BOTTOMLEFT',1+shift+(i-1)*(prepSize+iconGap),2)
  end
 end
 local D=E.Cooldowns
 local buffPolicy,debuffPolicy=auraTimerPolicies(D)
 applyIcons(f.groups.hot,hots,hotLimit,strip,nil,D,buffPolicy,now)
 applyIcons(f.groups.defensive,visible and cfg.showDefensives and m.defensive,layout=='raid'and 1 or 2,nil,
  role==4 and defensiveBorder or nil,D,buffPolicy,now)
 applyIcons(f.groups.debuff,visible and m.debuff,layout=='raid'and 1 or 2,nil,cfg.colorDebuffIcons~=false,D,debuffPolicy,now)
 applyIcons(f.groups.prep,prep,prepLimit,nil,nil,D,buffPolicy,now)
 if raidHeight then paintRaidIcons(f,raidHeight)end
end
function G.PaintTimerPresentation(tile,now)
 local D=E.Cooldowns
 local buffPolicy,debuffPolicy=auraTimerPolicies(D)
 for _,band in ipairs(bands)do
  local policy=buffPolicy
  if band=='debuff'then policy=debuffPolicy end
  for _,icon in ipairs(tile.groups[band])do
   if icon.aura and icon:IsShown()then paintIconTimer(icon,icon.aura,D,policy,now)end
  end
 end
end
function G.ShowsMissing(cfg,layout)
 return cfg.showMissing and (layout=='party'or layout=='solo')
end
local function readName(ids)
 for _,id in ipairs(ids)do
  local name,_,icon=GetSpellInfo(id)
  if name then return name,icon,id end
 end
end
function G.RuleTitle(key,rule)
 local family=S.Family(key)
 local ids=family and family.ids or rule and rule.id and {rule.id}
 if not ids then return key end
 return readName(ids)or ('Spell '..ids[1])
end
local function compileRule(compiled,key,family,settings,known)
 local idList=family.ids
 local name,icon,id=readName(idList)
 local kind=settings and settings.kind or family.kind
 local tracked={key=key,kind=kind,name=name,icon=icon,id=id,priority=settings and settings.priority or family.priority or 50,
  mine=settings and settings.caster=='mine' or (not settings or not settings.caster) and kind=='hot',
  style=settings and settings.style, missing=kind=='prep' and S.Known(family.casts or idList,known),
  pvp=family.pvp and not settings}
 if kind=='prep'then compiled.prep[#compiled.prep+1]=tracked end
 for _,id in ipairs(idList)do
  compiled.ids[id]=tracked
  if kind=='prep' or kind=='hot' or family.names then
   local localized=GetSpellInfo(id)
   if localized then
    if kind=='prep'then compiled.prepNames[localized]=tracked
    else compiled.names[localized]=tracked end
   end
  end
 end
 if family.auraIds then for _,id in ipairs(family.auraIds)do compiled.ids[id]=tracked end end
end
function G.Compile(cfg)
 local provider=S.Active()
 local known=S.Spellbook()
 local class=select(2,UnitClass('player'))
 local compiled={ids={},names={},prepNames={},prep={},dispels=S.Dispels(class,known,provider)}
 local rules=cfg.rules or {}
 for key,family in pairs(S.EachFamily(provider))do
  local override=rules[key]
  if (not override or override.enabled~=false)and(not family.class or family.class==class or override)then
   if family.kind~='hot' or override or S.Known(family.casts or family.ids,known)then
    compileRule(compiled,key,family,override,known)
   end
  end
 end
 for key,rule in pairs(rules)do
  if rule.enabled~=false and rule.provider==provider and type(rule.id)=='number' then
   compileRule(compiled,key,{ids={rule.id},kind=rule.kind or 'utility'},rule,known)
  end
 end
 table.sort(compiled.prep,function(a,b)return a.key<b.key end)
 return compiled
end
local function insert(m,band,rule,index,id,icon,count,duration,expires,priority,missing,debuffType)
 local list=m[band]
 local limited=band~='hot'
 if limited and #list>=3 and priority<=list[3].priority then return end
 local pool=m.pool;local n=m.used+1;m.used=n
 local a=pool[n]or{};pool[n]=a
 a.index,a.id,a.icon,a.count,a.duration,a.expires=index,id,icon,count,duration or 0,expires or 0
 a.priority,a.missing,a.strip,a.debuffType=priority,missing,not rule or rule.style~='icon',debuffType
 a.kind=rule and rule.kind
 local i=#list+1
 if limited then
  i=math.min(i,3)
  while i>1 and list[i-1].priority<priority do list[i]=list[i-1];i=i-1 end
 end
 list[i]=a
 return a
end
local function hotOrder(a,b)
 if a.priority~=b.priority then return a.priority>b.priority end
 return a.index<b.index
end
function G.Scan(m,unit,compiled,cfg,layout)
 m.pool=m.pool or {};m.prepared=m.prepared or {};m.used=0;m.dispel=nil
 for _,key in ipairs(bands)do
  local list=m[key]or {};m[key]=list
  for i=#list,1,-1 do list[i]=nil end
 end
 for key in pairs(m.prepared)do m.prepared[key]=nil end
 if m.dead or m.ghost or m.offline or m.pet then return end
 local best=0
 for filter=1,2 do
  local aura=filter==1 and UnitBuff or UnitDebuff
  for i=1,80 do
   local name,_,icon,count,dtype,duration,expires,caster,_,_,id=aura(unit,i)
   if not name then break end
   local rule=compiled.ids[id] or (filter==1 and compiled.prepNames[name]) or ((not id or id==0) and compiled.names[name])
   local canDispel=filter==2 and cfg.showDispels and compiled.dispels[dtype]
   if rule and rule.pvp and not m.pvp then rule=nil end
   if rule and rule.mine and not S.IsMine(caster)then rule=nil end
   local kind=rule and rule.kind
   if filter==2 then
    local priority=kind=='debuff'and rule.priority+100 or canDispel and 70 or 0
    if priority>0 then insert(m,'debuff',rule,i,id,icon,count,duration,expires,priority,nil,dtype)end
    if canDispel and priority>best then m.dispel=dtype;best=priority end
   elseif kind=='hot' and cfg.showHots then
    local hot=insert(m,'hot',rule,i,id,icon,count,duration,expires,rule.priority)
    hot.key,hot.name,hot.caster=rule.key,name,caster and (UnitGUID(caster)or caster)
   elseif (kind=='defensive'or kind=='utility')and cfg.showDefensives then
    insert(m,'defensive',rule,i,id,icon,count,duration,expires,rule.priority)
   elseif kind=='prep' and not m.prepared[rule.key] then
    m.prepared[rule.key]=true
    if cfg.showPreparation then insert(m,'prep',rule,i,id,icon,count,duration,expires,rule.priority)end
   end
  end
 end
 if #m.hot>1 then table.sort(m.hot,hotOrder)end
 if G.ShowsMissing(cfg,layout) and not m.combat and m.inRange~=false then
  for _,rule in ipairs(compiled.prep)do
   if rule.missing and rule.icon and not m.prepared[rule.key] then
    insert(m,'prep',rule,nil,rule.id,rule.icon,0,0,0,rule.priority+100,true)
   end
  end
 end
end
end

-- Account-wide interface font. Read SavedVariables at use time, after load.
do
local E=EpochModsStormscion
-- IsLoggedIn is already true when addons load during /reload. Keep the
-- previous font in that case; activate a pending choice on a fresh login.
local acceptPending=not (IsLoggedIn and IsLoggedIn())
local prefix=[[Interface\AddOns\EpochModsStormscion\Fonts\]]
E.fontChoices={
 {id='semibold',label='Iosevka Term SemiBold',path=prefix..'IosevkaTerm-SemiBold.ttf'},
 {id='friz',label='Friz Quadrata',path=[[Fonts\FRIZQT__.TTF]]},
 {id='arial',label='Arial Narrow',path=[[Fonts\ARIALN.TTF]]},
}
local function fontChoice(id)
 for _,choice in ipairs(E.fontChoices)do if choice.id==id then return choice end end
end
local function initialFont(db)
 -- Unconfigured accounts start with the standard Blizzard face. Older
 -- profiles without an explicit font keep their previous Iosevka default.
 for _,profile in pairs(db and db.characters or{})do
  if type(profile)=='table'and next(profile)and(not profile._stormSetup or profile._stormSetup.complete)then return'semibold'end
 end
 if db and db.defaultProfileSource then return'semibold'end
 return'friz'
end
function E.GetUIFont()
 local db=EpochModsStormscionDB
 if db and db.pendingUIFont then
  local pending=fontChoice(db.pendingUIFont)
  if not pending or acceptPending then
   if pending then db.uiFont=pending.id end
   db.pendingUIFont=nil
  end
 end
 local id=EpochModsStormscionDB and EpochModsStormscionDB.uiFont
 if id==nil then
  id=initialFont(db)
  -- Pin only after the actual SavedVariables have replaced load-time tables.
  -- Finishing setup must not turn a new account into a legacy-font profile.
  if db and E.setupSavedVariablesReady then db.uiFont=id end
 end
 return fontChoice(id)or E.fontChoices[1]
end
function E.GetUIFontPath()return E.GetUIFont().path end
function E.GetConfigFont()
 local active=E.GetUIFont()
 local db=EpochModsStormscionDB
 return db and db.pendingUIFont and fontChoice(db.pendingUIFont)or active
end
local nameMeasure,measurePath,measureSize,measureFlags
local fittedNames=setmetatable({},{__mode='k'})
local function closingEscape(text,offset,suffix)
 while offset<=#text do
  local pipe=text:find('|',offset,true)
  if not pipe then return end
  local opcode=text:sub(pipe+1,pipe+1)
  if opcode==suffix then return pipe+1 end
  offset=pipe+2
 end
end
local function textBoundaries(text)
 local ends,colors={},{}
 local offset,depth=1,0
 while offset<=#text do
  local byte=text:byte(offset)
  local opcode=byte==124 and text:sub(offset+1,offset+1)
  local last,visible=offset,true
  if opcode=='c'and text:sub(offset+2,offset+9):match('^%x%x%x%x%x%x%x%x$')then
   last,visible,depth=offset+9,false,depth+1
  elseif opcode=='r'then
   last,visible,depth=offset+1,false,math.max(0,depth-1)
  elseif opcode=='|'then last=offset+1
  elseif opcode=='T'or opcode=='A'or opcode=='H'then
   local close=opcode=='T'and't'or opcode=='A'and'a'or'h'
   local ending=closingEscape(text,offset+2,close)
   if ending and opcode=='H'then ending=closingEscape(text,ending+1,close)end
   last=ending or offset
  elseif byte>=192 then
   while last<#text do
    local nextByte=text:byte(last+1)
    if nextByte<128 or nextByte>=192 then break end
    last=last+1
   end
  end
  if visible then
   ends[#ends+1]=last
   colors[#ends]=depth
  end
  offset=last+1
 end
 return ends,colors
end
function E.FitUnitName(label,name,width)
 if not name or name=='' then return name end
 if width<=0 then return '' end
 name=name:gsub('%s*%.%.%.$',''):gsub('%s*…$','')
 if not label.GetFont then return name end
 local path,size,flags=label:GetFont()
 if not path or not size then return name end
 flags=flags or''
 local cached=fittedNames[label]
 if cached and cached.name==name and cached.width==width and cached.path==path and cached.size==size and cached.flags==flags then
  return cached.value
 end
 if not nameMeasure then
  nameMeasure=UIParent:CreateFontString(nil,'OVERLAY')
  nameMeasure:Hide()
 end
 if not nameMeasure.GetStringWidth then return name end
 if measurePath~=path or measureSize~=size or measureFlags~=flags then
  local applied=nameMeasure:SetFont(path,size,flags)
  if applied==false or applied==0 then return name end
  measurePath,measureSize,measureFlags=path,size,flags
 end
 nameMeasure:SetText(name)
 local best=name
 if nameMeasure:GetStringWidth()>width then
  -- Break between visible glyphs or complete inline widgets and close any
  -- color spans that the cut leaves open.
  local ends,colors=textBoundaries(name)
  local low,high=1,#ends
  best=''
  while low<=high do
   local middle=math.floor((low+high)/2)
   local value=name:sub(1,ends[middle]):gsub('%s+$','')..string.rep('|r',colors[middle])
   nameMeasure:SetText(value)
   if nameMeasure:GetStringWidth()<=width then best=value;low=middle+1
   else high=middle-1 end
  end
 end
 cached=cached or {};fittedNames[label]=cached
 cached.name,cached.width,cached.path,cached.size,cached.flags,cached.value=name,width,path,size,flags,best
 return best
end
function E.SetUIFont(id)
 if not fontChoice(id)then return false end
 acceptPending=false
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 EpochModsStormscionDB.pendingUIFont=id~=E.GetUIFont().id and id or nil
 if E.RefreshConfigFonts then E.RefreshConfigFonts()end
 return true
end

-- These account preferences are read at use time, including before settings opens.
E.configTextScaleChoices={{value=100,label='100%'},{value=110,label='110%'},{value=120,label='120%'}}
local textScales={}
for _,choice in ipairs(E.configTextScaleChoices)do textScales[choice.value]=true end
function E.GetConfigTextScalePercent()
 local value=tonumber(EpochModsStormscionDB and EpochModsStormscionDB.configTextScalePercent)
 return value and textScales[value] and value or 100
end
function E.SetConfigTextScalePercent(value)
 value=tonumber(value)
 if not value or not textScales[value]then return false end
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 EpochModsStormscionDB.configTextScalePercent=value~=100 and value or nil
 if E.RefreshConfigFonts then E.RefreshConfigFonts()end
 return true
end
function E.ConfigFontSize(size)
 return math.floor(size*E.GetConfigTextScalePercent()/100+.5)
end
function E.HigherContrast()
 return EpochModsStormscionDB~=nil and EpochModsStormscionDB.higherContrast==true
end
function E.ReducedMotion()
 return EpochModsStormscionDB~=nil and EpochModsStormscionDB.reducedMotion==true
end
function E.ConfigCompact()
 return EpochModsStormscionDB~=nil and EpochModsStormscionDB.configCompact==true
end
local function setPreference(key,value,refresh)
 if type(value)~='boolean'then return false end
 EpochModsStormscionDB=EpochModsStormscionDB or{}
 EpochModsStormscionDB[key]=value or nil
 if refresh then refresh()end
 return true
end
function E.SetHigherContrast(value)
 return setPreference('higherContrast',value,E.RefreshConfigContrast)
end
function E.SetReducedMotion(value)
 if not setPreference('reducedMotion',value)then return false end
 local player=E.PlayerFrame
 if player and player.RefreshPresentationMotion then player.RefreshPresentationMotion()end
 if player and player.PreviewUI and player.PreviewUI.RefreshMotion then player.PreviewUI.RefreshMotion()end
 if E.Bags and E.Bags.RefreshLootMotion then E.Bags.RefreshLootMotion()end
 if E.RefreshConfigMotion then E.RefreshConfigMotion()end
 return true
end
function E.SetConfigCompact(value)
 return setPreference('configCompact',value,E.RefreshConfigDensity)
end
end

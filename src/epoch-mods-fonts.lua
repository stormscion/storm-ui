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
local nameMeasure
function E.FitUnitName(label,name,width)
 if not name or name=='' then return name end
 if width<=0 then return '' end
 name=name:gsub('%s*%.%.%.$',''):gsub('%s*…$','')
 if not label.GetFont then return name end
 local path,size,flags=label:GetFont()
 if not path or not size then return name end
 if not nameMeasure then
  nameMeasure=UIParent:CreateFontString(nil,'OVERLAY')
  nameMeasure:Hide()
 end
 if not nameMeasure.GetStringWidth then return name end
 nameMeasure:SetFont(path,size,flags or'')
 nameMeasure:SetText(name)
 if nameMeasure:GetStringWidth()<=width then return name end

 -- The byte positions let us fit a prefix without splitting a UTF-8 letter.
 local starts={}
 local offset=1
 while offset<=#name do
  local byte=name:byte(offset)
  local opcode=byte==124 and name:sub(offset+1,offset+1)
  local skip
  if opcode=='c'and name:sub(offset+2,offset+9):match('^%x%x%x%x%x%x%x%x$')then skip=offset+10
  elseif opcode=='r'then skip=offset+2
  elseif opcode=='T'or opcode=='A'then
   local _,last=name:find(opcode=='T'and'|t'or'|a',offset+2,true)
   if last then skip=last+1 end
  end
  if byte<128 or byte>=192 then starts[#starts+1]=offset end
  offset=skip or offset+1
 end
 local resetColor=name:find('|c',1,true)and'|r'or''
 local low,high,best=2,#starts,''
 while low<=high do
  local middle=math.floor((low+high)/2)
  local prefix=name:sub(1,starts[middle]-1):gsub('%s+$','')
  local value=prefix..resetColor
  nameMeasure:SetText(value)
  if nameMeasure:GetStringWidth()<=width then best=value;low=middle+1
  else high=middle-1 end
 end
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
 return setPreference('reducedMotion',value,E.RefreshConfigMotion)
end
function E.SetConfigCompact(value)
 return setPreference('configCompact',value,E.RefreshConfigDensity)
end
end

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
  local valid=false
  for _,choice in ipairs(E.fontChoices)do if choice.id==db.pendingUIFont then valid=true;break end end
  if not valid then db.pendingUIFont=nil end
 end
 if acceptPending and db and db.pendingUIFont then
  for _,choice in ipairs(E.fontChoices)do if choice.id==db.pendingUIFont then
   db.uiFont=choice.id;db.pendingUIFont=nil;break
  end end
 end
 local id=EpochModsStormscionDB and EpochModsStormscionDB.uiFont
 if id==nil then
  id=initialFont(db)
  -- Pin only after the actual SavedVariables have replaced load-time tables.
  -- Finishing setup must not turn a new account into a legacy-font profile.
  if db and E.setupSavedVariablesReady then db.uiFont=id end
 end
 for _,choice in ipairs(E.fontChoices)do if choice.id==id then return choice end end
 return E.fontChoices[1]
end
function E.GetUIFontPath()return E.GetUIFont().path end
local ellipsis='…'
local nameMeasure
function E.FitUnitName(label,name,width)
 if not name or name=='' or not label.GetFont then return name end
 local path,size,flags=label:GetFont()
 if not path or not size or width<=0 then return name end
 name=name:gsub('%s*%.%.%.$',ellipsis)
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
 nameMeasure:SetText(ellipsis)
 if nameMeasure:GetStringWidth()>width then return '' end
 local low,high,best=1,#starts,ellipsis
 while low<=high do
  local middle=math.floor((low+high)/2)
  local prefix=name:sub(1,starts[middle]-1):gsub('%s+$','')
  local value=prefix..ellipsis..resetColor
  nameMeasure:SetText(value)
  if nameMeasure:GetStringWidth()<=width then best=value;low=middle+1
  else high=middle-1 end
 end
 return best
end
function E.SetUIFont(id)
 for _,choice in ipairs(E.fontChoices)do if choice.id==id then
  acceptPending=false
  EpochModsStormscionDB=EpochModsStormscionDB or{}
  EpochModsStormscionDB.pendingUIFont=id~=E.GetUIFont().id and id or nil
  if E.RefreshConfigFonts then E.RefreshConfigFonts()end
  return true
 end end
 return false
end
end

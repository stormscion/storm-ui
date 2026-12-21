-- Shared search over configuration descriptors.
-- no timers, saved filter state, profile writes or permanent section expansion.
do
local E=EpochModsStormscion;local U=E.ResourceConfigUI
if not U then return end
local controls=E.UIControls
local S={query=''};E.ConfigSearch=S
local function normalize(value)
 return tostring(value or''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):lower():gsub('[^%w]+',' '):gsub('^%s+',''):gsub('%s+$','')
end
local function oneEdit(a,b)
 local na,nb=#a,#b;if math.abs(na-nb)>1 then return false end
 local i,j,used=1,1,false
 while i<=na and j<=nb do
  if a:byte(i)==b:byte(j)then i=i+1;j=j+1
  else
   if used then return false end;used=true
   if na==nb and a:byte(i)==b:byte(j+1)and a:byte(i+1)==b:byte(j)then i=i+2;j=j+2
   elseif na>nb then i=i+1 elseif nb>na then j=j+1 else i=i+1;j=j+1 end
  end
 end
 return not used or(i>na and j>nb)
end
local function subsequence(query,word)
 if #word<#query or #word-#query>math.floor(#query*.65)then return false end
 local at=1
 for i=1,#word do if word:byte(i)==query:byte(at)then at=at+1;if at>#query then return true end end end
 return false
end
local function favoriteID(group,entry)
 return entry.settingID or table.concat({group.module or group.title,entry.detail or '',entry.label},'/')
end
local function favorite(group,entry)
 local db=EpochModsStormscionDB
 local saved=db and db.favoriteSettings
 if not saved then return end
 if saved[favoriteID(group,entry)]then return true end
 if entry.previousFavorites then
  for _,id in ipairs(entry.previousFavorites)do if saved[id]then return true end end
 end
end
function S.ToggleFavorite(group,entry)
 local db=EpochModsStormscionDB
 if not db or not entry then return end
 db.favoriteSettings=db.favoriteSettings or {}
 db.favoriteSettings[favoriteID(group,entry)]=not favorite(group,entry)or nil
 if entry.previousFavorites then
  for _,id in ipairs(entry.previousFavorites)do db.favoriteSettings[id]=nil end
 end
 S.RefreshResults()
end
local aliases={dots={'debuffs'},aggro={'threat'},oom={'mana'},ah={'auction'},hp={'health'},mp={'mana'},fsr={'five','second'},pws={'shield'},sweep={'swipe'},shading={'swipe'}}
local function tokens(query)
 local words={}
 for word in query:gmatch('%S+')do words[#words+1]=word end
 return words
end
-- Settings repeat the same module names and help text. Cache both hits and
-- misses for this render only, so previous queries never accumulate.
local function fuzzy(token,text,cache)
 if #token<3 then return false end
 local results=cache and cache[token]
 if cache and not results then results={};cache[token]=results end
 for word in text:gmatch('%S+')do
  local found=results and results[word]
  if found==nil then
   found=subsequence(token,word)or(#token>=4 and oneEdit(token,word))
   if results then results[word]=found end
  end
  if found then return true end
 end
 return false
end
local function match(words,entry,cache)
 local text=entry.search
 for _,token in ipairs(words)do
  local found=text:find(token,1,true)
  if not found and aliases[token]then
   if not match(aliases[token],entry,cache)then return false end
  elseif not found then
   entry.compact=entry.compact or text:gsub(' ','')
   if not entry.compact:find(token,1,true)and not fuzzy(token,text,cache)then return false end
  end
 end
 return true
end
function S.Match(query,text)return match(tokens(normalize(query)),{search=normalize(text)})end
function S.Invalidate()S.index=nil end
local function fieldText(module,field,title)
 local help=E.ConfigTooltip and E.ConfigTooltip(module,field,true)or field.tooltip
 if type(help)=='function'then
  local ok,value=pcall(help)
  help=ok and value
 end
 local text=(title or'')..' '..(field.label or'')..' '..(field.key or'')..' '..(type(help)=='string'and help or'')
 for _,label in pairs(field.options or{})do if type(label)=='string'then text=text..' '..label end end
 return text
end
function S.UpdateVisibility()
 local f=E.configWindow
 if f and f.search then f.search:Show()end
end
local function addFields(group,module,section,fields)
 local title=E.ConfigSectionLabel and E.ConfigSectionLabel(module,section)or section.title
 local searchTitle=title==section.title and title or title..' '..section.title
 if section.searchText then
  group.entries[#group.entries+1]={section=section.id or section.title,detail=group.title,label=title,
   sectionVisible=section.visible,search=normalize(group.category..' '..group.title..' '..searchTitle..' '..section.searchText)}
 end
 for _,field in ipairs(fields or{})do
  if field.label and field.type~='readout'and field.type~='separator'then
   local owner=field.module or module
   local aliases=type(field.aliases)=='table'and table.concat(field.aliases,' ')or field.aliases or''
   local key=field.settingID or field.key and owner..':'..field.key
   group.entries[#group.entries+1]={section=section.id or section.title,detail=title,label=field.label,
    editor=section.editorOnly or section.searchOnly or section.toolbar,owner=owner,key=field.key,settingID=key,
    aliases=normalize(aliases),field=field,sectionVisible=section.visible,
    search=normalize(group.category..' '..group.title..' '..fieldText(owner,field,searchTitle)..' '..aliases)}
  end
 end
end
local function buildIndex(f)
 local groups={}
 for _,route in ipairs(E.ConfigNavigationOrder)do
  local group={module=route.module,title=route.title,category=route.category,context=normalize(route.category),entries={}}
  local schema=E.CPA and E.CPA.schemas and E.CPA.schemas[route.module]
  local master=E.ConfigHasModuleToggle(route.module)
  if route.module=='general'or schema and not schema.planned then
   local aliases=normalize(route.aliases)
   group.entries[1]={
    destination=true,label=route.title,aliases=aliases,category=group.context,master=master,
    search=normalize(table.concat({route.title,route.category,aliases,route.description or '',master and 'module modules'or ''},' ')),
   }
   if route.module=='general'then
    for _,section in ipairs(f.pages[1].searchGroups or{})do
     local words={group.category,'General',section.title,section.searchText or ''}
     for _,control in ipairs(section.controls or{})do
      local label=control.uiLabel or (control.GetText and control:GetText())
      if type(label)=='string'then words[#words+1]=label end
      if type(control.tooltipText)=='string'then words[#words+1]=control.tooltipText end
     end
     group.entries[#group.entries+1]={label=section.title,detail='General',section=section.title,
      previousFavorites=section.previousFavorites,search=normalize(table.concat(words,' '))}
    end
   else
    local indexed={}
    for _,block in ipairs(f.pages[route.index].blocks or{})do
     indexed[block.id or block.title]=true
     if not block.retired then addFields(group,route.module,block,block.fields)end
    end
    for _,section in ipairs(schema.sections or{})do
     if not indexed[section.id or section.title]then addFields(group,route.module,section,section.fields)end
    end
   end
   groups[#groups+1]=group
  end
 end
 return groups
end
local function highlight(f,page,key,owner,details)
 if not key then return end
 if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
 for _,row in ipairs(page.controls or{})do
  if row.field and row.field.key==key and (not owner or not row.module or row.module==owner)and row:IsShown()then
   if not row.searchGlow then
    row.searchGlow=row:CreateTexture(nil,'BACKGROUND')
    row.searchGlow:SetAllPoints(row);row.searchGlow:SetTexture([[Interface\Buttons\WHITE8X8]])
    row.searchGlow:SetVertexColor(.95,.75,.37,.17)
   end
   f.searchGlow=row.searchGlow;row.searchGlow:Show()
   local _,_,_,_,y=row:GetPoint()
   if details and details.dock then
    local _,_,_,_,dockY=details.dock:GetPoint()
    local _,_,_,_,detailY=details:GetPoint()
    f.ScrollTo(math.max(0,-(dockY or 0)-(detailY or 0)-(y or 0)+15))
   elseif details then details.SetScroll(math.max(0,-(y or 0)-10))
   elseif y then f.ScrollTo(math.max(0,-y-55))end
   return
  end
 end
end
local pendingInspectorPage
local function clearPendingInspector()
 if not pendingInspectorPage then return end
 pendingInspectorPage.pendingInspector=nil
 pendingInspectorPage.searchPrerequisite:Hide()
 pendingInspectorPage=nil
end
local function activate(group,entry)
 local f=E.configWindow
 clearPendingInspector()
 f.search:SetText('');S.SetQuery('');f.search:ClearFocus()
 if group.module=='general'then
  E.SelectConfigPage('general')
  local page=f.pages[1]
  for i,section in ipairs(page.searchGroups or{})do
   if section.title==entry.section and page.generalFocus then
    page.generalFocus.selected=i
    E.LayoutGeneralFocus(page,false)
    break
   end
  end
 elseif group.module=='resources'and entry.editor and E.OpenResourceDetails then
  E.SelectConfigPage('resources')
  local lane=entry.section:match('^lane_(.+)')
  local page=f.pages[f.selectedTab]
  local function openInspector()
   pendingInspectorPage=nil
   local details=E.OpenResourceDetails(lane and'lane'or'meter',lane or entry.section)
   if details then highlight(f,details.current,entry.key,entry.owner,details)end
  end
  if E.ModuleEnabled('resources')then openInspector()
  else
   page.pendingInspector=openInspector
   if not page.searchPrerequisite then
    page.searchPrerequisite=U.Text(page,'',8,-24,9,690)
    controls.TextTone(page.searchPrerequisite,'accent',{.86,.72,.45})
   end
   pendingInspectorPage=page
   page.searchPrerequisite:SetText('Enable Resources to open '..(entry.detail or entry.label)..'.');page.searchPrerequisite:Show()
  end
  return
 elseif not(entry.section and E.SelectConfigSection and E.SelectConfigSection(group.module,entry.section))then
  E.SelectConfigPage(group.module)
 end
 highlight(f,f.pages[f.selectedTab],entry.key,entry.owner)
end
local function score(entry,words,query,cache)
 local label=entry.normalLabel or normalize(entry.label)
 entry.normalLabel=label
 if entry.destination and (label==query or entry.category==query
     or (' '..entry.aliases..' '):find(' '..query..' ',1,true)
     or entry.master and (query=='module'or query=='modules'))then return 6 end
 if label==query then return 5 end
 local position=label:find(query,1,true)
 if position==1 then return 4 end
 if entry.aliases and entry.aliases:find(query,1,true)then return 3 end
 if position or match(words,{search=label},cache)then return 2 end
 if match(words,entry,cache)then return 1 end
end
local function resultRow(panel)
 local row=CreateFrame('Button',nil,panel)
 local width,height=panel:GetWidth()-24,26
 local labelX,contextX=32,math.floor(width*.46)
 local white=[[Interface\Buttons\WHITE8X8]]
 row:SetSize(width,height)
 local background=row:CreateTexture(nil,'BACKGROUND')
 background:SetAllPoints(row);background:SetTexture(white)
 controls.ThemeColor(background,'SetVertexColor',{.12,.17,.21,.52},{.06,.10,.14,1})
 if row.SetHighlightTexture then
  local hover=row:CreateTexture(nil,'HIGHLIGHT')
  hover:SetAllPoints(row);hover:SetTexture(white)
  hover:SetVertexColor(.70,.82,.96,.14);row:SetHighlightTexture(hover)
 end
 row.moduleMark=row:CreateTexture(nil,'ARTWORK')
 row.moduleMark:SetSize(12,12);row.moduleMark:SetPoint('LEFT',row,'LEFT',11,0)
 row.label=U.Text(row,'',labelX,0,11,contextX-labelX-14)
 row.section=U.Text(row,'',contextX,0,10,width-contextX-10)
 for _,label in ipairs({row.label,row.section})do
  label:SetHeight(height);label:SetJustifyV('MIDDLE')
  if label.SetWordWrap then label:SetWordWrap(false)end
 end
 row:RegisterForClicks('LeftButtonUp','RightButtonUp')
 row:SetScript('OnClick',function(self,button)
  if button=='RightButton'then S.ToggleFavorite(self.group,self.entry)else activate(self.group,self.entry)end
 end)
 return row
end
local function render(f)
 local panel=f.searchResults
 if not panel then
  panel=CreateFrame('Frame',nil,f.content);panel:SetPoint('TOPLEFT',f.content,'TOPLEFT');panel:SetWidth(f.scroll:GetWidth())
  panel.rows={}
  panel.empty=U.Text(panel,'No matching settings.',12,-12,12,690)
  panel.more=U.Text(panel,'More settings match. Use a more specific search.',12,0,11,690)
  controls.TextTone(panel.more,'accent',{1,.83,.5})
  f.searchResults=panel
 end
 local words=tokens(S.query)
 local matches,bestBySetting,cache={},{},{}
 local starred=S.query=='favorites'or S.query=='favourites'or S.query=='starred'
 local modulesOnly=S.query=='module'or S.query=='modules'
 local contextOnly=false
 for _,group in ipairs(S.index)do
  if group.context==S.query then contextOnly=true;break end
 end
 for _,group in ipairs(S.index)do
  local status=E.ConfigModuleStatus(group.module)
  for _,entry in ipairs(group.entries)do
   local include=not modulesOnly and not contextOnly
     or entry.destination and (modulesOnly and entry.master or contextOnly and group.context==S.query)
   local weight
   if starred then weight=favorite(group,entry)and 1
   elseif include then weight=score(entry,words,S.query,cache)end
   if weight and (not entry.sectionVisible or entry.sectionVisible())
     and E.ConfigFieldVisible(entry.owner or group.module,entry.field)then
    local result={group=group,entry=entry,score=weight,status=status,order=#matches+1}
    matches[#matches+1]=result
    local id=entry.settingID
    if id then
     local previous=bestBySetting[id]
     if not previous or weight>previous.score or weight==previous.score
       and group.module==entry.owner and previous.group.module~=entry.owner then bestBySetting[id]=result end
    end
   end
  end
 end
 table.sort(matches,function(a,b)
  if a.score~=b.score then return a.score>b.score end
  return a.order<b.order
 end)
 local step=E.ConfigCompact and E.ConfigCompact() and 26 or 28
 local y=-6;local count=0;local truncated=false
 for _,result in ipairs(matches)do
  local group,entry=result.group,result.entry
  local id=entry.settingID
  if not id or bestBySetting[id]==result then
   if count==120 then truncated=true;break end
   count=count+1
   local row=panel.rows[count]
   if not row then
    row=resultRow(panel)
    panel.rows[count]=row
   end
   local breadcrumb=group.category
   if not entry.destination then
    breadcrumb=breadcrumb..' / '..group.title
    if entry.detail and entry.detail~=group.title then breadcrumb=breadcrumb..' / '..entry.detail end
   end
   local status,off=result.status,result.status=='Off'
   local state=(entry.destination or off)and status
   row.group,row.entry=group,entry
   row.label:SetText((favorite(group,entry)and '|cffffcc44*|r 'or '')..entry.label)
   if entry.destination then controls.TextTone(row.label,'accent',{.95,.86,.66})
   else controls.TextTone(row.label,'ink',{.90,.91,.92})end
   E.PaintConfigModuleIcon(row.moduleMark,entry.destination and status)
   row.section:SetText(breadcrumb..(state and ' · '..state or ''))
   controls.TextTone(row.section,off and 'accent'or'muted',off and {.80,.68,.51}or{.66,.72,.79})
   local help=entry.label..'\n'..breadcrumb
   if state then help=help..' · '..state end
   U.Tip(row,help..'\nRight-click to '..(favorite(group,entry)and 'remove from'or 'add to')..' favorites.')
   row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',12,y);row:Show()
   y=y-step
  end
 end
 for i=count+1,#panel.rows do local row=panel.rows[i];row.entry=nil;row.group=nil;row:Hide()end
 if count==0 then
  panel.empty:SetText(starred and 'No favorites yet. Search for a setting and right-click its result to save it.'
   or 'No matching settings. Try a shorter search such as bags, aggro or mana.')
  panel.empty:Show();y=-36
 else panel.empty:Hide()end
 if truncated then panel.more:ClearAllPoints();panel.more:SetPoint('TOPLEFT',panel,'TOPLEFT',12,y-3);panel.more:Show();y=y-22
 else panel.more:Hide()end
 local height=math.max(f.scroll:GetHeight(),-y+8)
 f.pages[f.selectedTab]:Hide()
 panel:SetHeight(height);panel:Show();f.content:SetHeight(height);f.UpdateScrollRange();f.ScrollTo(0)
end
function S.RefreshResults()
 local f=E.configWindow
 if not f or S.query==''then return end
 local offset=f.scrollOffset
 S.index=S.index or buildIndex(f);render(f);f.ScrollTo(offset)
end
function S.SetQuery(query)
 local f=E.configWindow
 local value=normalize(tostring(query or''):sub(1,80))
 if not f or value==S.query then return end
 local page=f.pages[f.selectedTab]
 if S.query==''then page.scrollPosition=f.scrollOffset end
 S.query=value
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if value~=''then
  if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
  S.index=S.index or buildIndex(f);render(f)
 else
  if f.searchResults then f.searchResults:Hide()end
  S.index=nil
  page:Show();f.content:SetHeight(page.contentHeight);f.UpdateScrollRange();f.ScrollTo(page.scrollPosition or 0)
  if E.RefreshTooltipConfigSample then E.RefreshTooltipConfigSample(page)end
 end
end
local function attach()
 local f=E.configWindow;if not f or f.search then return end
 if E.LayoutGeneralFocus then E.LayoutGeneralFocus(f.pages[1],false)end
 local edit=U.EditBox(f,190,24);f.search=edit;edit.uiRole='search';edit:SetPoint('TOP',f,'TOP',0,-12)
 edit:SetTextInsets(6,24,0,0);if edit.SetMaxLetters then edit:SetMaxLetters(80)end
 local placeholder=U.Text(edit,'',6,0,10,158)
 placeholder:ClearAllPoints();placeholder:SetPoint('LEFT',edit,'LEFT',6,0);placeholder:SetHeight(20);placeholder:SetJustifyV('MIDDLE')
 controls.TextTone(placeholder,'muted')
 local clear=CreateFrame('Button',nil,edit);clear:SetSize(20,20);clear:SetPoint('RIGHT',edit,'RIGHT',-2,0)
 local label=clear:CreateFontString(nil,'ARTWORK');U.Font(label,11);label:SetPoint('CENTER');label:SetText('x')
 edit.clear=clear
 U.Tip(edit,'Use /sui find followed by a setting. Right-click a result to save it for /sui favorites. Enter opens the first match. Escape clears search.')
 E.UISearch.Attach(edit,{placeholder='Search all settings',hint=placeholder,clear=clear,onChange=S.SetQuery,
  onClear=S.SetQuery,onSubmit=function()
   local first=f.searchResults and f.searchResults:IsShown() and f.searchResults.rows[1]
   if first and first.entry then activate(first.group,first.entry)end
  end})
 local hide=f:GetScript('OnHide')
 f:SetScript('OnHide',function(self,...)
  edit:SetText('');S.SetQuery('')
  clearPendingInspector()
  if hide then hide(self,...)end
 end)
end
local tab=E.OnConfigTabSelected
E.OnConfigTabSelected=function(index,page)
 if tab then tab(index,page)end
 if pendingInspectorPage and pendingInspectorPage~=page then clearPendingInspector()end
 local f=E.configWindow
 if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
 if f.search then
  if S.query~=''then f.search:SetText('');S.SetQuery('')end
  f.search:ClearFocus()
 end
end
local open=E.OpenConfig
E.OpenConfig=function(...)local a,b=open(...);attach();return a,b end
function S.Open(query)
 E.OpenConfig()
 local edit=E.configWindow and E.configWindow.search
 if not edit then return end
 edit:SetText(query or '')
 edit:SetFocus()
 edit:HighlightText()
end
end

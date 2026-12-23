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
 if not entry.searchID then
  entry.searchID=entry.settingID or table.concat({group.module or group.title,entry.detail or '',entry.label},'/')
 end
 return entry.searchID
end
-- Store destination IDs only. History lasts for this login, outside saved profiles.
local recent,back={}
local function visit(group,entry)
 local id=favoriteID(group,entry)
 for i=1,#recent do if recent[i]==id then table.remove(recent,i);break end end
 table.insert(recent,1,id)
 recent[13]=nil
end
function S.VisitModule(route)visit(route,{label=route.title})end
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
function S.OpenDestination(module,section,key,owner)
 local f=E.configWindow
 if not(section and E.SelectConfigSection and E.SelectConfigSection(module,section))then
  E.SelectConfigPage(module)
 end
 highlight(f,f.pages[f.selectedTab],key,owner)
end
local function activate(group,entry)
 local f=E.configWindow
 if not entry then return end
 back={query=f.search:GetText(),offset=f.scrollOffset,id=favoriteID(group,entry)}
 visit(group,entry)
 clearPendingInspector()
 f.search:SetText('');S.SetQuery('');f.search:ClearFocus()
 if group.module=='stormbar'and entry.field and entry.field.destination then
  E.StormBar.OpenDestination(entry.field.destination)
  return
 elseif group.module=='general'then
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
 else
  return S.OpenDestination(group.module,entry.section,entry.key,entry.owner)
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
 if position then return 2 end
 entry.labelIndex=entry.labelIndex or {search=label}
 if match(words,entry.labelIndex,cache)then return 2 end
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
 row.cursor=row:CreateTexture(nil,'ARTWORK')
 row.cursor:SetTexture(white);row.cursor:SetSize(3,height-4);row.cursor:SetPoint('LEFT',row,'LEFT',2,0)
 controls.ThemeColor(row.cursor,'SetVertexColor',{1,.78,.32,1},{1,.94,.62,1})
 row.cursor:Hide()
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
  f.searchResults=panel
 end
 local words=tokens(S.query)
 local matches,bestBySetting,cache={},{},{}
 local starred=S.query=='favorites'or S.query=='favourites'or S.query=='starred'
 local recency
 if S.query=='recent'then
  recency={}
  for i,id in ipairs(recent)do recency[id]=13-i end
 end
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
   if recency then weight=recency[favoriteID(group,entry)]
   elseif starred then weight=favorite(group,entry)and 1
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
 local items={}
 for _,result in ipairs(matches)do
  local id=result.entry.settingID
  if not id or bestBySetting[id]==result then items[#items+1]=result end
 end
 panel.items,panel.step,panel.selected=items,step,1
 panel.first=nil
 if #items==0 then
  panel.empty:SetText(starred and 'No favorites yet. Right-click a search result to save it here.'
   or recency and 'Open a module or a search result to find it here during this session.'
   or 'No matching settings. Try a shorter search such as bags, aggro or mana.')
  panel.empty:Show()
 else panel.empty:Hide()end
 local height=math.max(f.scroll:GetHeight(),#items*step+12)
 f.pages[f.selectedTab]:Hide()
 panel:SetHeight(height);panel:Show();f.content:SetHeight(height);f.UpdateScrollRange();f.ScrollTo(0)
 S.PaintVisible(0)
end
-- Only allocate and bind the visible part of a long result set.
function S.PaintVisible(offset,force)
 local f=E.configWindow
 local panel=f.searchResults
 local items,step=panel.items,panel.step
 if not items then return end
 -- A 26-unit row can be completely clipped while its trailing gap is
 -- still on screen. Enter must never activate that hidden row.
 local first=math.max(1,math.floor((offset-6-26)/step)+2)
 if #items>0 then
  local top=6+(panel.selected-1)*step
  if top+26<=offset or top>=offset+f.scroll:GetHeight() then
   panel.selected=math.min(#items,first)
   force=true
  end
 end
 if not force and panel.first==first then return end
 if E.HideConfigTooltip then E.HideConfigTooltip()end
 panel.first=first
 local count=0
 for i=first,math.min(#items,first+math.ceil(f.scroll:GetHeight()/step)+1)do
   local result=items[i]
   local group,entry=result.group,result.entry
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
   if entry.field and entry.field.replacement then
    state=E.StormBar.ReplacementState(entry.key).status
    row.replacementStatus=state
   else row.replacementStatus=nil end
   row.group,row.entry=group,entry
   local saved=favorite(group,entry)
   row.label:SetText((saved and '|cffffcc44*|r 'or '')..entry.label)
   if row.cursor then
    if i==panel.selected then row.cursor:Show()else row.cursor:Hide()end
   end
   if entry.destination then controls.TextTone(row.label,'accent',{.95,.86,.66})
   else controls.TextTone(row.label,'ink',{.90,.91,.92})end
   E.PaintConfigModuleIcon(row.moduleMark,entry.destination and status)
   row.section:SetText(breadcrumb..(state and ' · '..state or ''))
   controls.TextTone(row.section,off and 'accent'or'muted',off and {.80,.68,.51}or{.66,.72,.79})
   local help=entry.label..'\n'..breadcrumb
   if state then help=help..' · '..state end
   U.Tip(row,help..'\nRight-click to '..(saved and 'remove from'or 'add to')..' favorites.')
   row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-6-(i-1)*step);row:Show()
 end
 for i=count+1,#panel.rows do local row=panel.rows[i];row.entry=nil;row.group=nil;row:Hide()end
end
local function moveSelection(direction)
 local f=E.configWindow
 local panel=f.searchResults
 if not panel or not panel.items or #panel.items==0 then return end
 panel.selected=(panel.selected-1+direction)%#panel.items+1
 local top=6+(panel.selected-1)*panel.step
 local offset=f.scrollOffset or 0
 local height=f.scroll:GetHeight()
 if top<offset then offset=math.max(0,top-6)
 elseif top+26>offset+height then offset=top+32-height end
 f.ScrollTo(offset)
 S.PaintVisible(offset,true)
end
local function restoreSelection(f,id,offset)
 local panel=f.searchResults
 if not panel or not panel.items then return end
 if id then
  for i,result in ipairs(panel.items)do
   if favoriteID(result.group,result.entry)==id then panel.selected=i;break end
  end
 end
 f.ScrollTo(offset or 0)
 S.PaintVisible(f.scrollOffset or 0,true)
end
local function restoreResults()
 if not back then return end
 local saved=back
 back=nil
 local f=E.configWindow
 f.search:SetText(saved.query)
 restoreSelection(f,saved.id,saved.offset)
 f.search:SetFocus();f.search:HighlightText()
end
function S.RefreshResults()
 local f=E.configWindow
 if not f or S.query==''then return end
 local offset=f.scrollOffset
 local panel=f.searchResults
 local selected=panel and panel.items and panel.items[panel.selected]
 local id=selected and favoriteID(selected.group,selected.entry)
 S.index=S.index or buildIndex(f);render(f)
 restoreSelection(f,id,offset)
end
function S.RefreshReplacements()
 local f=E.configWindow
 if S.query=='' or not f or not f.searchResults then return end
 for _,row in ipairs(f.searchResults.rows)do
  if row.entry and row.replacementStatus and row.replacementStatus~=E.StormBar.ReplacementState(row.entry.key).status then
   S.RefreshResults();return
  end
 end
end
function S.SetQuery(query)
 local f=E.configWindow
 local value=normalize(tostring(query or''):sub(1,80))
 if not f or value==S.query then return end
 local page=f.pages[f.selectedTab]
 if S.query==''then page.scrollPosition=f.scrollOffset end
 S.query=value
 if f.searchBack then
  if back and value==''then f.searchBack:Show()else f.searchBack:Hide()end
 end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if value~=''then
  if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
  S.index=S.index or buildIndex(f);render(f)
 else
  local panel=f.searchResults
  if panel then
   panel.items=nil;panel:Hide()
   for _,row in ipairs(panel.rows)do row.entry=nil;row.group=nil end
  end
  S.index=nil
  page:Show();f.content:SetHeight(page.contentHeight);f.UpdateScrollRange();f.ScrollTo(page.scrollPosition or 0)
  if E.RefreshTooltipConfigSample then E.RefreshTooltipConfigSample(page)end
 end
end
local function attach()
 local f=E.configWindow;if not f or f.search then return end
 if E.LayoutGeneralFocus then E.LayoutGeneralFocus(f.pages[1],false)end
 local edit=U.EditBox(f,174,24);f.search=edit;edit.uiRole='search';edit:SetPoint('TOPLEFT',f,'TOPLEFT',315,-12)
 edit:SetTextInsets(6,24,0,0);if edit.SetMaxLetters then edit:SetMaxLetters(80)end
 local placeholder=U.Text(edit,'',6,0,10,144)
 placeholder:ClearAllPoints();placeholder:SetPoint('LEFT',edit,'LEFT',6,0);placeholder:SetHeight(20);placeholder:SetJustifyV('MIDDLE')
 controls.TextTone(placeholder,'muted')
 local clear=CreateFrame('Button',nil,edit);clear:SetSize(20,20);clear:SetPoint('RIGHT',edit,'RIGHT',-2,0)
 local label=clear:CreateFontString(nil,'ARTWORK');U.Font(label,11);label:SetPoint('CENTER');label:SetText('x')
 edit.clear=clear
 U.Tip(edit,'Tab or Shift+Tab selects a result. Enter opens it. Escape clears the search.\nRight-click a result to save it in Favorites.')
 local function shortcut(label,query,width,x,hint)
  local b=U.Button(f,label,width,function()
   if S.query==query then edit:SetText('');edit:ClearFocus()
   else edit:SetText(query);edit:SetFocus();edit:HighlightText()end
  end)
  b:SetPoint('LEFT',edit,'RIGHT',x,0)
  U.Tip(b,hint)
  return b
 end
 f.searchFavorites=shortcut('Favorites','favorites',76,6,'Show saved settings. Right-click a result to add or remove it.')
 f.searchRecent=shortcut('Recent','recent',62,86,'Show the last 12 modules and search results opened this session.')
 if U.IconButton then
  f.searchBack=U.IconButton(f,'Return to the previous search results','left',restoreResults,24,24)
  f.searchBack:SetPoint('RIGHT',edit,'LEFT',-6,0);f.searchBack:Hide()
 end
 edit:SetScript('OnTabPressed',function()moveSelection(IsShiftKeyDown and IsShiftKeyDown()and -1 or 1)end)
 E.UISearch.Attach(edit,{placeholder='Search all settings',hint=placeholder,clear=clear,onChange=S.SetQuery,
  onClear=S.SetQuery,onSubmit=function()
   local panel=f.searchResults
   local result=panel and panel.items and panel.items[panel.selected]
   if result then activate(result.group,result.entry)end
  end})
 local hide=f:GetScript('OnHide')
 f:SetScript('OnHide',function(self,...)
  back=nil
  if f.searchBack then f.searchBack:Hide()end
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

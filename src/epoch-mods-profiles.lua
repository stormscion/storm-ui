-- Materialized character settings retain their table identities for modules
-- which cache settings. The active named profile aliases that live table;
-- before switching it is detached as a snapshot. No polling or external WTF.
do
local E=EpochModsStormscion
local P={defaults={}};E.Profiles=P
local root,key,live,state,assignment
local customBaseline
local layoutContext={}
local modules={'nameplates','playerframe','auras','resources','bags','gameplay','chat','interface','alerts','cooldowns','displays','automation','combatText','combatMeter','nearby','itemrack','auctions','rings','questing','groupFrames','spellRules','actionBars','minimapControls','tooltips','dungeonLoot','conditionalColors','stormbar'}
local accountKeys={'configScalePercent','uiFont','pendingUIFont','window','minimap'}
local MAX_SETUP_BACKUPS=10
local function clone(v)
 if type(v)~='table'then return v end
 local r={};for k,x in pairs(v)do r[k]=clone(x)end;return r
end
local function replace(t,s)
 for k in pairs(t)do if s[k]==nil then t[k]=nil end end
 for k,v in pairs(s)do
  if type(v)=='table'then if type(t[k])~='table'then t[k]={}end;replace(t[k],v)
  else t[k]=v end
 end
end
local function equal(a,b)
 if a==b then return true end
 if type(a)~='table'or type(b)~='table'then return false end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function backupOwner(backup)
 if backup.character then return backup.character end
 if state.characters[backup.name]then return backup.name end
 -- Older shared or renamed profiles cannot always be attributed to one character.
 local owner
 for who,a in pairs(state.characters)do
  if a.personal==backup.name then if owner then return end;owner=who end
 end
 return owner
end
local function saveResetBackup(before)
 local backups=state.resetBackups or{};state.resetBackups=backups
 local latest
 for i=#backups,1,-1 do
  if backupOwner(backups[i])==key then latest=backups[i];break end
 end
 local stamp
 if not latest or not equal(latest.data,before.data)then
  stamp=(date or os.date)('%Y-%m-%d %H:%M:%S')
  backups[#backups+1]={name=before.name,character=key,stamp=stamp,data=before.data}
 end
 local count=0
 for i=#backups,1,-1 do
  local backup=backups[i]
  if backupOwner(backup)==key then
   backup.character=key;count=count+1
   if count>MAX_SETUP_BACKUPS then table.remove(backups,i)end
  end
 end
 return stamp
end
local function nameValid(name)
 if type(name)~='string'then return end
 name=name:match('^%s*(.-)%s*$')
 if name==''or#name>80 or name:find('[%c|]')then return end
 return name
end
local function unique(profiles,name)
 local value=name;local i=2
 while profiles[value]do value=name..' '..i;i=i+1 end
 return value
end
function P.RegisterDefaults(module,values)
 local function merge(t,s)
  for k,v in pairs(s)do if t[k]==nil then t[k]=clone(v)elseif type(t[k])=='table'and type(v)=='table'then merge(t[k],v)end end
 end
 P.defaults[module]=P.defaults[module]or{};merge(P.defaults[module],values)
end
function E.ResolveProfileSettings(db,who,current)
 if db==root and who==key and current==live then return current end
 if who:sub(1,1)=='?'or who:find(' - ?',1,true)then return current end
 local s=db.profileState
 if type(s)~='table'then
  s={version=1,profiles={},characters={}}
  -- Keep a one-time recovery copy before introducing any profile selection.
  db.profileMigrationBackup=clone(db.characters)
  db.profileState=s
 end
 s.profiles=s.profiles or{};s.characters=s.characters or{}
 local recovery=s.setupRecovery
 if recovery then
  s.profiles[recovery.name]=clone(recovery.data)
  s.characters[recovery.character]=clone(recovery.assignment);s.sharedProfile=recovery.sharedProfile
  db.characters[recovery.character]=db.characters[recovery.character]or{}
  replace(db.characters[recovery.character],recovery.data)
  for _,field in ipairs(accountKeys)do db[field]=clone(recovery.account[field])end
  s.setupRecovery=nil
 end
 for character,c in pairs(db.characters)do if not s.characters[character]then
  local personal=unique(s.profiles,character)
  s.profiles[personal]=clone(c);s.characters[character]={personal=personal,shared=false}
 end end
 local a=s.characters[who]
 local selected=a.shared and s.sharedProfile or a.personal
 if not selected or type(s.profiles[selected])~='table'then
  selected=unique(s.profiles,who);s.profiles[selected]=clone(current);a.personal=selected;a.shared=false
 end
 replace(current,s.profiles[selected]);s.profiles[selected]=current
 root,key,live,state,assignment=db,who,current,s,a
 layoutContext={}
 P.activeName=selected
 return current
end
local function ready()
 E.Settings('interface') -- resolves the actual post-SavedVariables account table
 return state and live
end
local function changed()
 if E.RefreshProfileControls then E.RefreshProfileControls()end
end
local function saveCustom(previous)
 if equal(previous,live)then return false end
 state.custom=state.custom or{}
 local old=state.custom[key]
 if old and equal(old.data,live)then return false end
 state.custom[key]={revision=(old and old.revision or 0)+1,stamp=(date or os.date)('%Y-%m-%d %H:%M'),data=clone(live)}
 return true
end
function P.BeginCustomEdit()
 if not customBaseline and ready()and not P.draft then customBaseline=clone(live)end
end
function P.EndCustomEdit()
 local previous=customBaseline;customBaseline=nil
 if previous and not P.draft then return saveCustom(previous)end
end
function P.SaveCustom()
 if P.draft then return false,'Finish or cancel setup before saving.'end
 if P.pending then return false,'Wait for the pending profile change before saving.'end
 if not ready()then return false,'Waiting for character settings.'end
 local saved=saveCustom()
 if customBaseline then customBaseline=clone(live)end
 return true,saved and'Setup saved to Custom.'or'Your current setup is already saved.'
end
function P.LastCustom()
 local entry=ready()and state.custom and state.custom[key]
 if entry then return entry.stamp,entry.revision end
end
function P.Info()
 if not ready()then return end
 return P.activeName,assignment.shared,key
end
function P.List()
 if not ready()then return{}end
 local list={};for name in pairs(state.profiles)do list[#list+1]=name end;table.sort(list);return list
end
function P.CharacterProfiles()
 if not ready()then return{}end
 local list={};for who,a in pairs(state.characters)do list[#list+1]={character=who,profile=a.personal}end
 table.sort(list,function(a,b)return a.character<b.character end);return list
end
local function prepare(data)
 local C=E.CPA
 E.UpgradeCombatTextSettings(data.combatText)
 for _,module in ipairs(modules)do
  data[module]=data[module]or{}
  if C and C.MergeMissing then
   C.MergeMissing(data[module],E.ProfileDefaults and E.ProfileDefaults(data,module)or E.DefaultProfile(module));C.MergeMissing(data[module],C.defaults and C.defaults[module])
   C.MergeMissing(data[module],P.defaults[module])
  else
   local base=(E.ProfileDefaults and E.ProfileDefaults(data,module)or E.DefaultProfile(module))or{}
   for k,v in pairs(base)do if data[module][k]==nil then data[module][k]=clone(v)end end
  end
 end
 if E.MigrateInterfaceModule then
  for _,module in ipairs(modules)do E.MigrateInterfaceModule(module,data[module],data.interface)end
 end
 return data
end
local function apply(profileReplaced)
 if profileReplaced and E.Resources and E.Resources.RebindProfile then E.Resources.RebindProfile()end
 if profileReplaced and E.CombatText then E.CombatText.RebindProfile()end
 local C=E.CPA
 if not C then return end
 for _,module in ipairs(modules)do C.ApplyNow(module)end
 if E.OnProfileApplied then E.OnProfileApplied()end
 if E.RefreshResourceDetails then E.RefreshResourceDetails()end
 if E.RefreshResourceEditor then E.RefreshResourceEditor()end
end
local function install(name,data)
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 if E.Diagnostics then E.Diagnostics.StopAll()end
 state.profiles[P.activeName]=clone(live)
 replace(live,prepare(clone(data)));state.profiles[name]=live;P.activeName=name
 layoutContext={}
 if customBaseline then customBaseline=clone(live)end
 apply(true);changed()
 return true
end
local function transact(kind,argument)
 if P.draft then return false,'Finish or cancel setup before changing profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 if(kind=='reset'or kind=='restoreReset'or kind=='restoreCustom')and
   (argument.name~=P.activeName or argument.shared~=assignment.shared or argument.character~=key)then
  return false,'The active profile changed. Choose the operation again.'
 end
 if InCombatLockdown and InCombatLockdown()then
  P.pending={kind,argument};changed();return true,'Profile change queued until combat ends.'
 end
 P.pending=nil
 if customBaseline and kind~='restoreCustom'then saveCustom(customBaseline);customBaseline=clone(live)end
 local before={name=P.activeName,data=clone(live),assignment=clone(assignment),sharedProfile=state.sharedProfile}
 if kind=='select'then
  if not state.profiles[argument]then return false,'Profile not found.'end
  if argument==P.activeName then return true end
  if assignment.shared then state.sharedProfile=argument else assignment.personal=argument end
  state.undo=before;return install(argument,state.profiles[argument])
 elseif kind=='shared'then
  if not not assignment.shared==not not argument then return true end
  local target
  if argument then target=state.sharedProfile else target=assignment.personal end
  if argument and not target then target=unique(state.profiles,'Shared');state.sharedProfile=target;state.profiles[target]=clone(live)end
  assignment.shared=not not argument;state.undo=before;return install(target,state.profiles[target])
 elseif kind=='copy'then
  local source=state.profiles[argument];if not source then return false,'Profile not found.'end
  state.undo=before;return install(P.activeName,source)
 elseif kind=='reset'then
  local defaults=E.ConservativeProfile and E.ConservativeProfile()or{}
  if not E.ConservativeProfile then for _,module in ipairs(modules)do defaults[module]=E.DefaultProfile(module)or{}end end
  defaults._stormSetup={version=2,pending=true,conservative=true}
  local stamp=saveResetBackup(before)
  state.undo=before;local ok,message=install(P.activeName,defaults)
  if ok and E.Setup and E.Setup.QueueWelcome then E.Setup.QueueWelcome()end
  return ok,message or(stamp and('Reset backup saved at '..stamp..'.')or'Existing setup backup matches these settings.')
 elseif kind=='restoreReset'then
  local backup=state.resetBackups and state.resetBackups[argument.index]
  local owner=backup and backupOwner(backup)
  if not backup or owner and owner~=key then return false,'Reset backup unavailable for this character.'end
  state.undo=before;return install(P.activeName,backup.data)
 elseif kind=='restoreCustom'then
  local entry=state.custom and state.custom[key]
  if not entry or entry.revision~=argument.index then return false,'The last saved setup changed. Select Custom again.'end
  state.undo=before;return install(P.activeName,entry.data)
 elseif kind=='import'then
  if type(argument)~='table'then return false,'Invalid profile settings.'end
  state.undo=before;return install(P.activeName,argument)
 elseif kind=='undo'then
  local old=state.undo;if not old then return false,'No profile change to undo.'end
  replace(assignment,old.assignment);state.sharedProfile=old.sharedProfile
  state.undo=before;return install(old.name,old.data)
 end
 return false,'Unknown profile operation.'
end
P.Select=function(name)return transact('select',name)end
P.UseShared=function(value)return transact('shared',not not value)end
P.CopyFrom=function(name)return transact('copy',name)end
local function resetOperation(kind,index)
 local name,shared,character=P.Info()
 return transact(kind,{name=name,shared=shared,character=character,index=index})
end
P.Reset=function()return resetOperation('reset')end
P.RestoreCustom=function(revision)return resetOperation('restoreCustom',revision)end
P.RestoreResetBackup=function(index)return resetOperation('restoreReset',index)end
function P.ResetBackups()
 local list={}
 if ready() and state.resetBackups then
  for i=#state.resetBackups,1,-1 do
   local backup=state.resetBackups[i]
   local owner=backupOwner(backup)
   if not owner or owner==key then list[#list+1]={value=i,label=backup.stamp..'  '..backup.name}end
  end
 end
 return list
end
P.ImportValues=function(values)return transact('import',values)end
P.Undo=function()return transact('undo')end
function P.CanUndo()return ready()and state.undo~=nil end
function P.New(name)
 if P.draft then return false,'Finish or cancel setup before creating profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 name=nameValid(name);if not name then return false,'Use 1 to 80 characters without control codes.'end
 if state.profiles[name]then return false,'A profile with that name already exists.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Create profiles after combat.'end
 state.profiles[name]=clone(live);return P.Select(name)
end
function P.Rename(name)
 if P.draft then return false,'Finish or cancel setup before renaming profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 name=nameValid(name);if not name then return false,'Use 1 to 80 characters without control codes.'end
 if name==P.activeName then return true end
 if state.profiles[name]then return false,'A profile with that name already exists.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Rename profiles after combat.'end
 local old=P.activeName;state.profiles[name]=state.profiles[old];state.profiles[old]=nil
 for _,a in pairs(state.characters)do if a.personal==old then a.personal=name end end
 if state.sharedProfile==old then state.sharedProfile=name end
 if state.undo then if state.undo.name==old then state.undo.name=name end;if state.undo.assignment.personal==old then state.undo.assignment.personal=name end;if state.undo.sharedProfile==old then state.undo.sharedProfile=name end end
 P.activeName=name;changed();return true
end
function P.CanDelete(name)
 if P.draft then return false,'Finish or cancel setup before deleting profiles.'end
 if not ready()then return false,'Waiting for character settings.'end
 if not state.profiles[name]then return false,'Profile not found.'end
 if name==P.activeName or state.sharedProfile==name then return false,'Choose another profile before deleting this one.'end
 for _,a in pairs(state.characters)do if a.personal==name then return false,'This profile is assigned to a character.'end end
 if state.undo and state.undo.name==name then return false,'This profile is retained for Undo.'end
 return true
end
function P.Delete(name)
 local ok,message=P.CanDelete(name);if not ok then return false,message end
 state.profiles[name]=nil;changed();return true
end
-- A setup draft materializes into the existing live tables so cached module
-- references remain valid. Persist the rollback record before exposing edits.
function P.BeginSetup()
 if not ready()then return false,'Waiting for character settings.'end
 if P.draft then return true end
 if P.pending or(InCombatLockdown and InCombatLockdown())then return false,'Open setup outside combat after pending profile changes.'end
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 if E.Diagnostics then E.Diagnostics.StopAll()end
 P.EndCustomEdit()
 local account={};for _,field in ipairs(accountKeys)do account[field]=clone(root[field])end
 local d={name=P.activeName,data=clone(live),character=key,assignment=clone(assignment),sharedProfile=state.sharedProfile,account=account}
 P.draft=d;state.setupRecovery=clone(d)
 return true
end
function P.SetupValues()if ready()then return live end end
function P.SetupRequired()
 if not ready()then return false end
 local m=live._stormSetup;return m and m.pending and not m.deferred or false
end
function P.ApplySetup(profileReplaced)
 if not P.draft then return false,'No setup draft.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Edit setup outside combat.'end
 apply(profileReplaced);changed();return true
end
-- Presets declare only the settings they own. Lists are replaced atomically
-- so neither order nor a deliberately empty saved list is lost on merge.
local function list(t)
 if type(t)~='table' then return false end
 for k in pairs(t)do if type(k)=='number'then return true end end
 return false
end
local function pushPath(path,key)
 local copy={}
 for i,value in ipairs(path)do copy[i]=value end
 copy[#copy+1]=key
 return copy
end
local function comparePreset(section,path,current,desired,reference,preserve)
 if equal(current,desired)then return end
 if type(desired)=='table' and next(desired) and (current==nil or type(current)=='table')
  and not (list(desired)or list(current)or list(reference))then
  for key,value in pairs(desired)do
   local baseline
   if type(reference)=='table'then baseline=reference[key]end
   comparePreset(section,pushPath(path,key),current and current[key],value,baseline,preserve)
  end
 elseif preserve and current~=nil and not equal(current,reference)then
  section.preserved=section.preserved+1
 else section.changes[#section.changes+1]={path=path,before=clone(current),value=clone(desired)}end
end
local function compareConditionalColors(section,current,desired,reference,preserve)
 current,reference=current or {},reference or {}
 for _,key in ipairs({'enabled','importedV1'})do
  comparePreset(section,{'conditionalColors',key},current[key],desired[key],reference[key],preserve)
 end
 local rules,order=current.rules or {},current.order or {}
 if equal(rules,desired.rules)and equal(order,desired.order)then return end
 if preserve and not(equal(rules,reference.rules or {})and equal(order,reference.order or {}))then
  section.preserved=section.preserved+1
  return
 end
 -- The rule keys and their priority order must be replaced together.
 for _,key in ipairs({'rules','order'})do
  section.changes[#section.changes+1]={path={'conditionalColors',key},before=clone(current[key]),value=clone(desired[key])}
 end
end
function P.PlanSetupPreset(preset,reference,groups,preserve)
 if not P.draft then return end
 local plan={}
 for _,group in ipairs(groups)do
  local section={id=group.id,label=group.label,changes={},preserved=0}
  for _,module in ipairs(group.modules)do
   if module=='conditionalColors'and preset[module]then
    compareConditionalColors(section,live[module],preset[module],reference[module],preserve)
   elseif preset[module]then
    comparePreset(section,{module},live[module],preset[module],reference[module],preserve)
   end
  end
  plan[#plan+1]=section
 end
 return plan
end
local function editPath(path,value)
 local parent=live
 for i=1,#path-1 do
  local key=path[i]
  if type(parent[key])~='table'then
   if value==nil then return end
   parent[key]={}
  end
  parent=parent[key]
 end
 local key=path[#path]
 if type(value)=='table'and type(parent[key])=='table'then replace(parent[key],value)
 else parent[key]=clone(value) end
end
local function readPath(path)
 local value=live
 for _,key in ipairs(path)do
  if type(value)~='table'then return end
  value=value[key]
 end
 return value
end
function P.LayoutContext()
 if ready()then return layoutContext,live end
end
function P.LayoutEditStatus(context)
 if not ready()then return false,'Waiting for character settings.'end
 if context~=layoutContext then return false,'The active profile changed. Preview the code again.'end
 if P.draft or E.Setup and E.Setup.active then return false,'Finish or cancel setup first.'end
 if P.pending then return false,'Wait for the pending profile change.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Apply or undo layouts after combat.'end
 return true
end
-- Sharing supplies validated leaf edits. Keep cached module tables and the
-- profile undo record intact, and refresh only affected owners.
function P.ApplyLayoutEdits(context,edits)
 local ok,message=P.LayoutEditStatus(context)
 if not ok then return false,message end
 if #edits==0 then return false,'No layout changes to apply.'end
 local owners={}
 for _,edit in ipairs(edits)do
  local parent=live
  for i=1,#edit.path-1 do
   parent=parent[edit.path[i]]
   if parent==nil then break end
   if type(parent)~='table'then return false,'A saved layout section has an invalid structure.'end
  end
  if not equal(readPath(edit.path),edit.before)then return false,'Layout settings changed. Preview the code again.'end
  owners[edit.path[1]]=true
  if edit.path[1]=='interface'then
   local field=edit.path[2]
   if field:match('^action')then owners.actionBars=true
   elseif field:match('^minimap')then owners.minimapControls=true
   elseif field:match('^tooltip')then owners.tooltips=true end
  end
  if edit.path[1]=='displays'and edit.path[2]=='banners'then owners.questing=true end
 end
 local function write(path,value)
  editPath(path,value)
  if value~=nil then return end
  local parents={live}
  for i=1,#path-1 do
   local child=parents[i][path[i]]
   if type(child)~='table'then return end
   parents[i+1]=child
  end
  for i=#path-1,2,-1 do
   if next(parents[i+1])then break end
   parents[i][path[i]]=nil
  end
 end
 local function refresh()
  local success=true
  local C=E.CPA
  if owners.resources and E.Resources and E.Resources.RebindProfile then E.Resources.RebindProfile()end
  if owners.combatText and E.CombatText then E.CombatText.RebindProfile()end
  if C then
   for _,module in ipairs(modules)do
    if owners[module] or owners.healing and (module=='playerframe'or module=='groupFrames'or module=='resources')then
     if C.ApplyNow(module)==false then success=false end
    end
   end
   if owners.resources then
    if E.RefreshResourceDetails then E.RefreshResourceDetails()end
    if E.RefreshResourceEditor then E.RefreshResourceEditor()end
   end
  end
  if E.OnProfileApplied then E.OnProfileApplied()end
  changed()
  return success
 end
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 for _,edit in ipairs(edits)do write(edit.path,edit.value)end
 local ran,applied=pcall(refresh)
 if not ran or not applied then
  for i=#edits,1,-1 do local edit=edits[i];write(edit.path,edit.before)end
  local restored,refreshed=pcall(refresh)
  if not restored or not refreshed then return false,'Layout settings were restored. Reload to refresh the display.'end
  return false,'A module could not apply the layout. Your previous settings were restored.'
 end
 return true
end
function P.ApplySetupPreset(plan,selection,mode,specialization)
 local d=P.draft
 if not d then return false,'No setup draft.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Edit setup outside combat.'end
 local edits={}
 for _,section in ipairs(plan)do
  if not selection or selection[section.id]then
   for _,change in ipairs(section.changes)do edits[#edits+1]=change end
  end
 end
 if #edits==0 then return false,'No changes selected.'end
 local function metadata(key,value)
  local path={'_stormSetup',key}
  edits[#edits+1]={path=path,before=readPath(path),value=value}
 end
 metadata('preset',mode);metadata('classSpec',specialization)
 for _,edit in ipairs(edits)do editPath(edit.path,edit.value)end
 d.presetUndo=edits
 return P.ApplySetup(true)
end
function P.UndoSetupPreset()
 local d=P.draft
 if not d or not d.presetUndo then return false,'No preset change to undo.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Edit setup outside combat.'end
 for i=#d.presetUndo,1,-1 do
  local edit=d.presetUndo[i]
  if equal(readPath(edit.path),edit.value)then editPath(edit.path,edit.before)end
 end
 d.presetUndo=nil
 return P.ApplySetup(true)
end
function P.CancelSetup(postpone)
 local d=P.draft;if not d then return true end
 if E.BeforeProfileChange then E.BeforeProfileChange()end
 if E.Diagnostics then E.Diagnostics.StopAll()end
 replace(live,d.data);replace(assignment,d.assignment);state.sharedProfile=d.sharedProfile
 P.activeName=d.name;state.profiles[d.name]=live
 for _,field in ipairs(accountKeys)do
  if type(root[field])=='table'and type(d.account[field])=='table'then replace(root[field],d.account[field])else root[field]=clone(d.account[field])end
 end
 if postpone and live._stormSetup and live._stormSetup.pending then live._stormSetup.deferred=true;live._stormSetup.deferReason='explicit';live._stormSetup.version=2 end
 P.draft=nil;state.setupRecovery=nil
 apply(true);changed()
 if E.ApplyConfigScale then E.ApplyConfigScale()end
 if E.SetMinimapShown then E.SetMinimapShown(not(root.minimap and root.minimap.hide))end
 return true
end
function P.CommitSetup(shared,layoutOnly)
 local d=P.draft;if not d then return false,'No setup draft.'end
 if InCombatLockdown and InCombatLockdown()then return false,'Finish setup outside combat.'end
 local data=clone(live)
 local setup=live._stormSetup or{}
 if not layoutOnly then data._stormSetup={version=2,complete=true,conservative=setup.conservative,preset=setup.preset,classSpec=setup.classSpec}end
 -- Preserve the source profile until Finish. Switching scope creates a new
 -- destination rather than replacing an unrelated personal/shared profile.
 local destination=d.name
 if not not shared~=not not d.assignment.shared then
  destination=unique(state.profiles,shared and'Shared'or(key..' setup'))
 end
 state.profiles[d.name]=clone(d.data)
 if shared then state.sharedProfile=destination else assignment.personal=destination end
 assignment.shared=not not shared;P.draft=nil;state.setupRecovery=nil
 state.undo=d
 replace(live,prepare(data));state.profiles[destination]=live;P.activeName=destination
 layoutContext={}
 saveCustom(d.data)
 apply(true);changed();return true
end
local driver=CreateFrame('Frame');P.driver=driver
driver:RegisterEvent('PLAYER_LOGIN');driver:RegisterEvent('PLAYER_REGEN_ENABLED');driver:RegisterEvent('PLAYER_LOGOUT')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN'then ready()
 elseif event=='PLAYER_LOGOUT'then P.EndCustomEdit()
 elseif P.pending then local request=P.pending;P.pending=nil;local ok,message=transact(request[1],request[2]);if not ok then E.Print(message)end end
end)
end

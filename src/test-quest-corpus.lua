-- Run with run-lua51.py test-quest-corpus.lua [report.tsv]. Use real pack decoding
-- and the live snapshot path, never a second implementation of pin selection.
local output=arg[1]and arg[1]:match('%.tsv$')and assert(io.open(arg[1],'w'))
if output then output:write('provider\tquest\ttarget\tname\tsymbol\tprogress\tlabel\tsummary\treview\n')end
-- Independent warning signals. An NPC mentioned in a hand-in is not
-- necessarily the kill target, so a warning alone must never rewrite a pin.
local function review(ref,symbol,status,text)
 if status~='ok'then return status end
 if symbol~='kill'then return '' end
 local label=(ref.objectiveText or ''):lower()
 local summary=text:lower()
 if label:find('slain')or label:find(' killed')or label:find(' defeated')then return '' end
 for _,verb in ipairs({'talk','ask','interrogate','speak','listen','use','apply','give','scout','inspect','rescue','persuade','activate','assist','tame','heal','emote','explore','observe','visit'})do
  if summary:find('%f[%a]'..verb..'%f[%A]')then return 'check '..verb end
 end
 if summary==''then return 'no summary' end
 if ref.name:lower():find('credit')or ref.name:lower():find('invis')then return 'proxy' end
 return ''
end
-- Keep independently reviewed examples from each family in the release gate.
local expected={
 [27422]='talk',[26704]='talk',[26963]='talk',[27160]='talk',[27932]='talk',[31013]='talk',
 [27161]='interact',[27042]='interact',[26774]='interact',[26943]='interact',
 [11590]='interact',[10857]='interact',[12273]='interact',[10233]='interact',
 [26561]='observe',[27137]='observe',[26282]='kill',[26892]='kill',[27427]='kill',
}
local id,q,lines,finished
function InCombatLockdown()return false end
function UnitLevel()return 40 end
function GetNumQuestLogEntries()return 1,1 end
function GetQuestLogTitle()return q.title,40,nil,nil,false,false,false,false,id end
function GetNumQuestLeaderBoards()return #lines end
function GetQuestLogLeaderBoard(index)
 local l=lines[index]
 return l.text..(finished==index and ': 1/1'or ': 0/1'),l.kind,finished==index
end
local kinds={U='monster',O='object',T='event',I='item',R='object'}
local function noop()end
local function audit(provider,root)
 EpochModsStormscion={}
 dofile('epoch-mods-quest-data.lua')
 dofile('epoch-mods-quest-model.lua')
 local M,D=EpochModsStormscion.QuestModel,EpochModsStormscion.QuestData
 local prefix=root..'/StormUIQuestData'..provider
 dofile(prefix..'/Directory.lua')
 dofile(prefix..'Offers/Data.lua')
 D.selected=D.directories[provider];D.provider=provider
 local ids,loaded,verified={},{},{}
 for key,addon in pairs(D.selected.index)do
  if not loaded[addon]then dofile(root..'/'..addon..'/Data.lua');loaded[addon]=true end
  ids[#ids+1]=key
 end
 table.sort(ids)
 local checked,unresolved,creatures,ambiguous,warnings=0,0,0,0,0
 local function visible()
  M.Snapshot(noop)
  local found={}
  for _,detail in ipairs(M.active[id].draw)do
   if detail.ref.role=='A'then found[detail.ref]=M.Symbol(detail)end
  end
  return found
 end
 for _,key in ipairs(ids)do
  id=key;q=assert(D.Quest(id));lines={};finished=nil
  local counts={}
  for _,ref in ipairs(q.refs)do
   if ref.role=='A'then
    local text=ref.objectiveText or ref.name or ''
    counts[text]=(counts[text]or 0)+1
    lines[#lines+1]={text=text,kind=kinds[ref.kind],ref=ref}
    if provider=='Epoch'and ref.kind=='I'then
     for unit in ref.units:gmatch('%d+')do
      local rate,found=D.DropRate(ref,tonumber(unit))
      assert(found,('Quest %d item %d is missing NPC %s from the source lookup'):format(id,ref.id,unit))
      assert((M.DropChance(rate)~=nil)==(rate~=nil and rate>=5 and rate<100))
     end
    end
   end
  end
  if #lines>0 then
   local shown=visible()
   for i,line in ipairs(lines)do
    local ref=line.ref
    if provider=='Epoch'and ref.kind=='U'and expected[id]then
     assert(shown[ref]==expected[id],id..' '..ref.name..' expected '..expected[id]..', got '..tostring(shown[ref]))
     verified[id]=true
    end
    local status='ambiguous'
    if ref.kind=='U'then creatures=creatures+1 end
    if line.text~=''and counts[line.text]==1 then
     assert(shown[ref],provider..' '..id..' missing before completion')
     finished=i
     local left=visible()
     status=left[ref]and 'stale'or 'ok'
     for other in pairs(shown)do
      if other~=ref and not left[other]then status='sibling' end
     end
     checked=checked+1
     if status~='ok'then
      print(provider,id,ref.id,status,line.text)
      unresolved=unresolved+1
     end
    else
     ambiguous=ambiguous+1
    end
    local summary=D.offers[provider][id]or ''
    local reason=review(ref,shown[ref],status,summary)
    if status=='ok'and reason~=''then warnings=warnings+1 end
    if output then
     output:write(table.concat({provider,id,ref.id,ref.name,shown[ref]or '-',status,ref.objectiveText or '',summary:gsub('[\r\n\t]',' '),reason},'\t'),'\n')
    end
   end
  end
 end
 if provider=='Epoch'then
  for key in pairs(expected)do assert(verified[key],'Missing audited quest '..key)end
 end
 print(provider,#ids,'quests',creatures,'creatures',checked,'individual completions',unresolved,'mismatches',ambiguous,'unnamed or repeated',warnings,'review signals')
 assert(unresolved==0,'per-objective pin regression')
end
audit('Epoch','quest-data-local')
local standard=io.open('quest-data-packs/StormUIQuestDataStandard/Directory.lua')
if standard then standard:close();audit('Standard','quest-data-packs')end
if output then output:close()end

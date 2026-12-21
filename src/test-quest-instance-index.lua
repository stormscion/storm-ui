EpochModsStormscion={}
dofile('epoch-mods-quest-data.lua')
local D=EpochModsStormscion.QuestData
local base='quest-data-local/StormUIQuestDataEpoch'
dofile(base..'/Directory.lua')
D.selected=D.directories.Epoch
D.provider='Epoch'
dofile(base..'Eastern/Data.lua')
dofile(base..'Kalimdor/Data.lua')
local function ids(name)
 local found={}
 for _,id in ipairs(D.InstanceQuestIDs(name,function()end))do
  assert(not found[id]);found[id]=true
 end
 return found
end
local mines=ids('Glittermurk Mines')
for _,side in ipairs({'Alliance','Horde'})do
 local count=0
 for id in pairs(mines)do
  local q=D.Quest(id)
  for _,ref in ipairs(q.refs)do
   if ref.role=='S'and D.GiverAllowed(ref.kind,ref.id,side)then count=count+1;break end
  end
 end
 assert(count==8,side..' '..count)
end
assert(mines[26284]and D.Quest(26284).prior=='+26283'and not mines[26283])
assert(mines[26291]and D.Quest(26291).prior=='+26290'and not mines[26290])
assert(mines[26285]and mines[26287]and mines[26288])
assert(ids('Tol Barad')[9015]and ids('Blackrock Depths')[9015])
assert(not ids('Scarlet Monastery')[26310]and not ids('Stratholme')[13149])
assert(not ids('Wailing Caverns')[28034]and not ids('Blackrock Spire')[6601])
print('PASS: Epoch dungeon membership, split objectives and faction starters')

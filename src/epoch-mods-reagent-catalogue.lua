-- Item and spell IDs checked against the installed Epoch patch-C Spell.dbc.
-- Entries are {item ID, fallback name, learned spell IDs}.
EpochModsStormscion.ReagentCatalogue={
 {'DRUID','Druid',{
  {17021,'Wild Berries',21849},{17026,'Wild Thornroot',21850,87865},
  {22148,'Wild Quillvine',26991},{44605,'Wild Spineleaf',48470},
  {17034,'Maple Seed',20484},{17035,'Stranglethorn Seed',20739},
  {17036,'Ashwood Seed',20742},{17037,'Hornbeam Seed',20747},
  {17038,'Ironwood Seed',20748},{22147,'Flintweed Seed',26994},
  {44614,'Starleaf Seed',48477},
 }},
 {'MAGE','Mage',{
  {17020,'Arcane Powder',23028,27127,43002,43987,58659,61316,87869},
  {17031,'Rune of Teleportation',3561,3562,3563,3565,3566,3567,32271,32272,33690,35715,49358,49359,53140},
  {17032,'Rune of Portals',10059,11416,11417,11418,11419,11420,32266,32267,33691,35717,49360,49361,53142},
  {17056,'Light Feather',130},
 }},
 {'PALADIN','Paladin',{
  {21177,'Symbol of Kings',25782,25890,25894,25898,25899,25916,25918,27141,27143,27145,27169,48933,48934,48937,48938,87867},
  {17033,'Symbol of Divinity',19752},
 }},
 {'PRIEST','Priest',{
  {17028,'Holy Candle',21562},{17029,'Sacred Candle',21564,25392,27681,27683,32999,39374,87866},
  {44615,'Devout Candle',48074,48162,48170},{17056,'Light Feather',1706,84748},
  {159,'Refreshing Spring Water',84593,84595,84597,84599,84601},
 }},
 {'ROGUE','Rogue',{{5140,'Flash Powder',1856,1857,26889},{5530,'Blinding Powder',2094}}},
 {'SHAMAN','Shaman',{{17030,'Ankh',20608},{17057,'Shiny Fish Scales',131},{17058,'Fish Oil',546,84750,85040}}},
 {'WARLOCK','Warlock',{{16583,'Demonic Figurine',18540},{5565,'Infernal Stone',1122}}},
 {'DEATHKNIGHT','Death Knight',{{37201,'Corpse Dust',46584}}},
}

-- Keep bag placement stable across spell ranks and restocking preferences.
-- Index once so inventory scans never need to inspect the spellbook.
local playerClass=UnitClass and select(2,UnitClass('player'))
local reagents={}
for _,entry in ipairs(EpochModsStormscion.ReagentCatalogue)do
 if entry[1]==playerClass then
  for _,item in ipairs(entry[3])do reagents[item[1]]=true end
  break
 end
end
EpochModsStormscion.ClassReagentIDs=reagents

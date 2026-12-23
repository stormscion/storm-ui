-- One ordered list per lane: native timers and individual aura spells.
local E=EpochModsStormscion
local R=E and E.Resources
local L=R and R.TimerLanes
if not L then return end
local API=R.LaneAPI
local keys=L.keys
local timers={
 [2]={name='Cast / channel',icon=[[Interface\Icons\Spell_Holy_Magic]]},
 [3]={name='Mana / 5',icon=[[Interface\Icons\Spell_Frost_Stun]]},
 [4]={name='Spirit Tap',id=15271,tag='buff'},
 [5]={name='Shield duration',id=17,tag='shield'},
 [6]={name='Weakened Soul',id=6788,tag='debuff'},
 [9]={name='Player swing',icon=[[Interface\Icons\Ability_MeleeDamage]]},
 [10]={name='Target swing',icon=[[Interface\Icons\Ability_Warrior_Riposte]]},
 [11]={name='Combo points',icon=[[Interface\Icons\Ability_Rogue_Eviscerate]]},
 [12]={name='Energy ticker',icon=[[Interface\Icons\Spell_Lightning_LightningBolt01]]},
 [13]={name='Mana ticker',icon=[[Interface\Icons\Spell_Nature_ManaRegenTotem]]},
}
L.BuiltinTimers=timers
L.BuiltinTimerOrder={2,3,4,5,6,9,10,11,12,13}
local function valid(key)
 if L.IsReadout and L.IsReadout(key)then return true end
 for _,k in ipairs(keys)do if k==key then return true end end
end
function L.ItemName(item)
 if item.type=='timer'then return timers[item.source]and timers[item.source].name or'Timer'end
 return item.name or GetSpellInfo(item.id)or('Spell '..tostring(item.id))
end
local function decorate(item)
 local id=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
 local name,_,icon;if id then name,_,icon=GetSpellInfo(id)end
 return{type=item.type,id=item.id,source=item.source,tag=item.tag,flash=item.flash,color=item.color and{item.color[1],item.color[2],item.color[3]},name=name,icon=icon or(item.type=='timer'and timers[item.source].icon)or[[Interface\Icons\INV_Misc_QuestionMark]]}
end
function L.HasListCast(items)
 for _,item in ipairs(items or{})do if item.type=='timer'and item.source==2 then return true end end
 return false
end
function L.HasListSwing(items)
 for _,item in ipairs(items or{})do if item.type=='timer'and(item.source==9 or item.source==10)then return true end end
 return false
end
function L.HasListCombo(items)
 for _,item in ipairs(items or{})do if item.type=='timer'and item.source==11 then return true end end
 return false
end
function L.ListNeedsFill(items)
 for _,item in ipairs(items or{})do if item.type~='timer'or item.source~=2 then return true end end
 return false
end
function L.GetItems(key)
 if not valid(key)then return nil,'Unknown timer bar.'end
 local c=L.GetSettings();local source=c[key..'Source'];local items={}
 if source==1 then source=c[key..'DisabledSource']or 7 end
 if source==8 then
  for _,item in ipairs(c[key..'Items']or{})do items[#items+1]=decorate(item)end
 elseif timers[source]then items[1]=decorate({type='timer',source=source})
 else
  local entries,message=L.Parse(c[key..'Ids']);if not entries then return nil,message end
  for _,entry in ipairs(entries)do items[#items+1]=decorate({type='spell',id=entry.id,tag=entry.tag})end
 end
 if c[key..'Custom']then
  local col=c[key..'Color'];for _,item in ipairs(items)do if not item.color then item.color={col[1],col[2],col[3]}end end
 end
 return items
end
local get=R.Get
R.Get=function(path)
 local key=path:match('^lanes%.(%a+)Items$')
 if key and valid(key)then return L.GetItems(key)end
 return get(path)
end
function L.ItemFlashEnabled(item)
 if item.flash~=nil then return item.flash end
 if item.type=='timer'and(item.source==2 or item.source==3 or item.source>=9)then return false end
 local id=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
 local name=id and GetSpellInfo(id)
 local c=L.GetSettings()
 for _,entry in ipairs(L.ParseFlash(c.flashIds)or{})do if id==entry.id or(name and entry.name==name)then return true end end
 return false
end
local function store(items)
 local result={}
 for _,item in ipairs(items)do result[#result+1]={type=item.type,id=item.id,source=item.source,tag=item.tag,flash=item.flash,color=item.color and{item.color[1],item.color[2],item.color[3]}}end
 return result
end
local function save(key,items,activate,defer)
 local c=L.GetSettings();local wasOff=c[key..'Source']==1
 if wasOff and activate and L.CanActivate then local ok,message=L.CanActivate(key);if not ok then return ok,message end end
 c[key..'Items']=store(items);c[key..'Source']=(wasOff and not activate)and 1 or 8
 c[key..'Custom']=false -- legacy bar-wide color is preserved in each row above
 if c[key..'Source']==1 then c[key..'DisabledSource']=8 end
 if L.HasListCast(items)and(not wasOff or activate)then
  for _,other in ipairs(keys)do if other~=key then
   local source=c[other..'Source'];local existing=c[other..'Items']
   if existing then for i=#existing,1,-1 do if existing[i].type=='timer'and existing[i].source==2 then table.remove(existing,i)end end
   elseif source==2 or(source==1 and c[other..'DisabledSource']==2)then
    c[other..'Source']=1;c[other..'DisabledSource']=8;c[other..'Items']={}
   end
  end end
 end
 for _,item in ipairs(items)do if item.type=='timer'and item.source==3 then R.GetSettings().mana.fiveSecondLine=true end end
 if defer then return true end
 return R.ApplySettings()
end
function L.AddSpell(key,id,tag)
 id=tonumber(id)
 if not id or id~=math.floor(id)or id<1 or id>2147483647 then return false,'Enter a positive spell ID.'end
 local name=GetSpellInfo(id);if not name then return false,'Spell ID not found in this client.'end
 local items,message=L.GetItems(key);if not items then return false,message end
 if #items>=40 then return false,'Use at most40 entries per bar.'end
 for _,item in ipairs(items)do
  local existing=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
  if existing and(existing==id or GetSpellInfo(existing)==name)then return false,'That spell or another rank is already listed.'end
 end
 if tag~='debuff'then
  tag=nil
  for _,spell in ipairs({139,774,8936,33763,48438,61295,51945,27813,28880,55503,746})do
   if id==spell or GetSpellInfo(spell)==name then tag='hot';break end
  end
 end
 items[#items+1]={type='spell',id=id,tag=tag};return save(key,items,true)
end
function L.AddTimer(key,source)
 if not timers[source]then return false,'Unknown built-in timer.'end
 if L.IsReadout and L.IsReadout(key)and (source==2 or source==9 or source==10 or source==11)then return false,'Use a timer bar for this source.'end
 local items,message=L.GetItems(key);if not items then return false,message end
 if #items>=40 then return false,'Use at most40 entries per bar.'end
 for _,item in ipairs(items)do
  local id=timers[source].id;local existing=item.type=='spell'and item.id or(timers[item.source]and timers[item.source].id)
  if(item.type=='timer'and item.source==source)or(id and existing and(id==existing or GetSpellInfo(id)==GetSpellInfo(existing)))then return false,'That timer or spell is already listed.'end
 end
 items[#items+1]={type='timer',source=source};return save(key,items,true)
end
function L.MoveItem(key,index,step)
 local items,message=L.GetItems(key);if not items then return false,message end
 if(step~=1 and step~=-1)or not items[index]or not items[index+step]then return false,'Cannot move this entry further.'end
 items[index],items[index+step]=items[index+step],items[index];return save(key,items)
end
function L.RemoveItem(key,index)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]then return false,'Entry no longer exists.'end
 table.remove(items,index);return save(key,items)
end
function L.SetItemFlash(key,index,wanted)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]then return false,'Entry no longer exists.'end
 if items[index].type=='timer'and(items[index].source==2 or items[index].source==9 or items[index].source==10 or items[index].source==11)then return false,'Cast and swing timers use their timing guides.'end
 items[index].flash=not not wanted;return save(key,items)
end
function L.SetItemTag(key,index,tag)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]or items[index].type~='spell'or(tag~=nil and tag~='hot'and tag~='buff'and tag~='debuff')then return false,'Choose automatic, HoT, buff or debuff.'end
 items[index].tag=tag;return save(key,items)
end
function L.ItemColor(item)
 if item.color then return item.color end
 local c,db=L.GetSettings();local source=item.type=='timer'and item.source
 if source==9 or source==10 then return c.swingColor end
 if source==12 or source==13 then return L.PowerTickerColor(source)end
 if source==2 then return c.castColor elseif source==3 then return c.fiveSecondColor elseif source==5 then return db.shield.meterColor elseif source==6 or item.tag=='debuff'then return c.debuffColor elseif item.tag=='hot'then return c.hotColor end
 return c.powerColor
end
function L.SetItemColor(key,index,color,defer)
 local items,message=L.GetItems(key);if not items then return false,message end
 if not items[index]then return false,'Entry no longer exists.'end
 if color then for i=1,3 do if type(color[i])~='number'or color[i]~=color[i]or color[i]<0 or color[i]>1 then return false,'Invalid color.'end end end
 items[index].color=color and{color[1],color[2],color[3]}or nil;return save(key,items,nil,defer)
end
function L.ScanListAura(slot,aura,id,harmful)
 for i,item in ipairs(slot.items or{})do
  local builtin=item.type=='timer'and timers[item.source]
  local spell=item.type=='spell'and item.id or(builtin and builtin.id)
  local name=item.name
  if spell and(id==spell or(name and name==aura.name))and(not builtin or(builtin.tag=='debuff')==harmful)then
   local current=slot.candidates[i]
   if not current or(aura.own and not current.own)then
    slot.candidatePool=slot.candidatePool or{}
    local target=slot.candidatePool[i]or{};slot.candidatePool[i]=target
    slot.candidates[i]=L.FillAuraRecord(target,aura,id,builtin and builtin.tag or(item.tag or(harmful and'debuff'or'buff')),i)
   end
  end
 end
end
local function allowsItem(slot,source,item,aura,preview)
 if slot.bottom==true then return true end
 if L.BarAllowed then return L.BarAllowed(source,item,aura,slot.key,preview)end
 local horizontal=R.HorizontalTimers
 return not (horizontal and (horizontal.BlocksResources and horizontal.BlocksResources(source)or horizontal.Replaces(source)))
end
function L.SelectListItem(slot,now,preview)
 local fallback,readyItem,readySwing
 for i,item in ipairs(slot.items or{})do
  local source=item.type=='timer'and item.source or 7
  if source==2 then
   if allowsItem(slot,source,item,nil,preview)then
    fallback=fallback or item
    if preview or API.CastRunning()then return item end
   end
  elseif source==9 or source==10 then
   if allowsItem(slot,source,item,nil,preview)then
    if preview then slot.swingPreview=slot.swingPreview or{duration=0,expires=0,tag='swing'};return item,slot.swingPreview end
    local swing=R.Swings and R.Swings.Get(item.source==9 and'player'or'target',now)
    if swing then
     if not swing.ready then return item,swing end
     if not readyItem then readyItem,readySwing=item,swing end
    end
   end
  elseif source==3 then
   if allowsItem(slot,source,item,nil,preview)then
    local expiry=API.FiveSecondExpiry()
    if preview or expiry>now then
     slot.fsrState=slot.fsrState or{duration=5,tag='fiveSecond'};slot.fsrState.expires=expiry;return item,slot.fsrState
    end
   end
  elseif source==11 then
   if allowsItem(slot,source,item,nil,preview)then
    local combo=R.ComboPoints and R.ComboPoints.Get(now,preview)
    if combo then return item,combo end
   end
  elseif source==12 or source==13 then
   if allowsItem(slot,source,item,nil,preview)then
    local ticker=L.GetPowerTicker(source,now,preview)
    if ticker then return item,ticker end
   end
  else
   local a=slot.candidates and slot.candidates[i]
   local allowed=slot.bottom==true or (source~=5 or(R.Shield.IsActive()and L.db.shield.shieldDurationVisual))
    and(source~=6 or(R.Shield.IsActive()and L.db.shield.weakenedSoulVisual))
   allowed=allowed and allowsItem(slot,source,item,a,preview)
   if allowed and preview then slot.previewState=slot.previewState or{duration=0,expires=0};slot.previewState.tag=item.tag or(source==5 and'shield'or(source==6 and'debuff'or'buff'));return item,slot.previewState end
   if allowed and a and(a.duration<=0 or a.expires>now)then return item,a end
  end
 end
 if readyItem then return readyItem,readySwing end
 return fallback
end
function L.RouteListCast(slot)
 if not L.routeDirty and L.routedSlot==slot then return end
 L.routeDirty=false;L.routedSlot=slot
 local c,db=L.config,L.db
 for _,m in pairs(R.meters)do m.castIndependent=false;m.cast.laneOffset=nil;m.cast.track.laneOffset=nil;m.cast.sparkStroke.laneOffset=nil end
 db.castEnabled=slot~=nil
 if slot then
  local m=slot.meter;db.castLocation=m.kind=='health'and 1 or 2
  m.castIndependent=db[m.kind].enabled==false
  if m.castIndependent then m.castLayer:Show()end
  local col=slot.currentItem and slot.currentItem.color or(c[slot.key..'Custom']and c[slot.key..'Color']or c.castColor)
  local back,opacity=L.Backdrop(slot.key)
  db.castColor={col[1],col[2],col[3],L.FillOpacity(slot.key)};db.castWidth=c.castWidth;db.castBackgroundOpacity=opacity*100
  local offset=L.ContentOffset(slot,c.castWidth)
  for _,stroke in ipairs({m.cast,m.cast.track,m.cast.sparkStroke})do
   stroke.timerKey=slot.key
   stroke.laneOffset=offset;stroke.width=c.castWidth;API.Layout(m,stroke,1);stroke.gate:SetReverseFill(false);stroke.laneColorR=nil
  end
  for _,t in ipairs(m.cast.track.textures)do t:SetVertexColor(back[1],back[2],back[3],opacity)end
 end
 API.RefreshCast()
end

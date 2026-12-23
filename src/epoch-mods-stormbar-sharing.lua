-- Bounded, data-only layout records. No functions, paths or arbitrary keys from chat.
local B=EpochModsStormscion.StormBar
local barFields={'edge','size','enabled','dual','theme','art','opacity','gap','combat','hover','reserve','display','intensity'}
local tileFields={
 ['1']={'id','anchor','display','value','secondary','label','icon','width','bagTray'},
 ['2']={'id','anchor','display','value','secondary','label','icon','width','bagTray','hidden','lowOnly'},
 ['3']={'id','anchor','display','value','secondary','label','icon','width','bagTray','hidden','lowOnly','track'},
}
local function allowed(s)
 local t={}
 for v in s:gmatch('%S+')do t[v]=true end
 return t
end
local enums={edge=allowed('TOP BOTTOM LEFT RIGHT'),size=allowed('compact normal full'),theme=allowed('storm native glass clear laurel atlas rock parchment marble tooltip'),
 art=allowed('none gryphon stone steel wood silver dwarf lion'),display=allowed('icon iconValue iconText value text label'),
 track=allowed('line fill barLine barFill'),anchor=allowed('left center right')}
local numbers={opacity=1,intensity=1,gap=128,width=128}
local function encode(t,fields)
 local parts={}
 for i,k in ipairs(fields)do
  local v=t[k]
  if v==nil then parts[i]=''
  elseif type(v)=='boolean'then parts[i]=v and '1'or'0'
  else parts[i]=tostring(v):gsub('[^%w_%-%.]',function(c)return ('%%%02X'):format(c:byte())end)end
 end
 return table.concat(parts,',')
end
function B.ExportBars(bars)
 local version='2'
 for _,bar in ipairs(bars)do
  for _,row in ipairs(bar.rows)do
   for _,w in ipairs(row)do if w.track then version='3';break end end
  end
 end
 local out={version}
 for _,bar in ipairs(bars)do
  out[#out+1]='b'..encode(bar,barFields)
  for ri=1,2 do
   for _,w in ipairs(bar.rows[ri]or{})do out[#out+1]=ri..encode(w,tileFields[version])end
  end
 end
 return table.concat(out,':')
end
local function includes(options,key)
 for _,opt in ipairs(options or{})do if opt[1]==key then return true end end
end
local function decode(body,fields)
 local t,i={},0
 for s in (body..','):gmatch('(.-),')do
  i=i+1
  local k=fields[i]
  if not k or #s>384 then return end
  if s~=''then
   local v=s:gsub('%%(%x%x)',function(x)return string.char(tonumber(x,16))end)
   if enums[k]then
    if not enums[k][v]then return end
   elseif numbers[k]then
    v=tonumber(v)
    if not v or not(v>=0 and v<=numbers[k])then return end
   elseif k=='id'then
    if not B.widgets[v]and v~='space'and v~='divider'then return end
   elseif k=='label'then
    if #v>128 or v:find('[%c|]')then return end
   elseif k=='icon'or k=='secondary'or k=='value'then
    local entry=B.widgets[t.id]
    if not entry or not (k=='secondary'and v=='none'or includes(k=='icon'and entry.icons or entry.values,v))then return end
   else
    if v=='1'or v=='0'then v=v=='1'
    elseif k~='combat'or v~='dim'then return end
   end
   t[k]=v
  end
 end
 if i==#fields then return t end
end
function B.ImportBars(token)
 if type(token)~='string'or #token>65536 then return end
 local fields=tileFields[token:sub(1,1)]
 if not fields then return end
 if #token==1 then return {}end
 if token:sub(2,2)~=':'or token:find('::',1,true)or token:sub(-1)==':'then return end
 local bars,bar,wide={},nil,nil
 for item in token:sub(3):gmatch('[^:]+')do
  local first=item:sub(1,1)
  if first=='b'then
   bar=decode(item:sub(2),barFields)
   if not bar or not bar.edge or not bar.size or #bars>=32 then return end
   if not B.CanPlace(bar,bar.edge,bar.size,nil,bars)then return end
   wide=nil;bar.rows={{},{}};bars[#bars+1]=bar
  elseif bar and (first=='1'or first=='2')then
   local row=bar.rows[tonumber(first)]
   local w=decode(item:sub(2),fields)
   if not w or not w.id or not w.anchor or #row>=64 then return end
   if w.track then
    if not B.widgets[w.id]or not B.widgets[w.id].progress then return end
    if B.BarTrack(w.track)then if wide then return end;wide=true end
   end
   row[#row+1]=w
  else return end
 end
 return B.NormalizeBars(bars)
end

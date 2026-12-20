-- Shared by combat timers and radial menus, even when rings are disabled.
local E=EpochModsStormscion
local schoolColors={[1]={.9,.72,.48},[2]={1,.85,.29},[4]={1,.32,.16},[8]={.37,.91,.48},
 [16]={.36,.78,1},[32]={.69,.4,.94},[64]={.93,.5,.91},[128]={.94,.7,.44}}
function E.SpellStyle(id)
 local data=E.RadialSpellSchools
 if not data or type(id)~='number'or id<1 then return 0 end
 local chunk=data.chunks[math.floor(id/data.size)]
 if not chunk then return 0 end
 local offset=id%data.size+1
 local symbol=chunk:sub(offset,offset)
 local slot=symbol~=''and data.symbols:find(symbol,1,true)
 return slot and data.masks[slot]or 0,slot and data.gcdFrom and slot>=data.gcdFrom
end
function E.SpellSchoolTint(mask)
 if not mask or mask<=0 or mask>128 then return end
 if schoolColors[mask]then return schoolColors[mask]end
 local r,g,b,count=0,0,0,0
 for bit=0,6 do
  local component=2^bit
  if math.floor(mask/component)%2==1 then
   local color=schoolColors[component]
   r,g,b,count=r+color[1],g+color[2],b+color[3],count+1
  end
 end
 if count>0 then
  schoolColors[mask]={r/count,g/count,b/count}
  return schoolColors[mask]
 end
end

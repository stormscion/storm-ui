do
local E=EpochModsStormscion
local chatTypeIndexToName={}
for kind in pairs(ChatTypeInfo)do
 local index=GetChatTypeIndex(kind)
 if index then chatTypeIndexToName[index]=kind end
end
-- Source history format: colour-coded strings with textures/atlases removed.
-- Flatten colour transitions once; never append another base colour at each |r.
local function CanonicalChatLine(msg,lineID)
 if type(msg)~='string'then return end
 local info=ChatTypeInfo[chatTypeIndexToName[lineID]]
 local function hex(n)return math.max(0,math.min(255,math.floor((tonumber(n)or 1)*255)))end
 local base=info and string.format('|cff%02x%02x%02x',hex(info.r),hex(info.g),hex(info.b))or(msg:match('^(|c%x%x%x%x%x%x%x%x)')or'|cffffffff'):lower()
 local pending,paint=base,nil;local out={};local pos,length=1,#msg
 local function emit(chunk)
  if chunk~=''then if pending~=paint then out[#out+1]=pending;paint=pending end;out[#out+1]=chunk end
 end
 while pos<=length do
  local pipe=msg:find('|',pos,true)
  if not pipe then emit(msg:sub(pos));break end
  if pipe>pos then emit(msg:sub(pos,pipe-1))end
  local kind=msg:sub(pipe+1,pipe+1)
  if kind=='|'then emit('||');pos=pipe+2
  elseif kind=='c'and msg:sub(pipe+2,pipe+9):match('^%x%x%x%x%x%x%x%x$')then pending=msg:sub(pipe,pipe+9):lower();pos=pipe+10
  elseif kind=='r'then pending=base;pos=pipe+2
  elseif kind=='T'or kind=='A'then
   local finish=msg:find(kind=='T'and'|t'or'|a',pipe+2,true)
   if finish then pos=finish+2 else emit('|');pos=pipe+1 end
  elseif kind=='H'then
   local finish=msg:find('|h',pipe+2,true)
   if finish then emit(msg:sub(pipe,finish+1));pos=finish+2 else emit('|');pos=pipe+1 end
  else emit('|');pos=pipe+1 end
 end
 if not paint then out[#out+1]=base end
 out[#out+1]='|r'
 return table.concat(out)
end

E.CanonicalChatLine=CanonicalChatLine
end

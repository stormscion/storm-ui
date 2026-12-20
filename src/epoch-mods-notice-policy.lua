-- Only use this for duplicate UI notifications, never for combat totals or loot.
do
local E=EpochModsStormscion
local slots,expires,cursor,last={},{},0,0
function E.ResetNotices()
 slots,expires,cursor,last={},{},0,0
end
function E.ClaimNotice(channel,key,window)
 local now=GetTime()
 if now<last then E.ResetNotices()end
 last=now
 local id=channel..'\031'..key
 local untilTime=expires[id]
 if untilTime and now<untilTime then return false end
 cursor=cursor%128+1
 local slot=slots[cursor]
 if not slot then slot={};slots[cursor]=slot
 elseif expires[slot.id]==slot.untilTime then expires[slot.id]=nil end
 slot.id,slot.untilTime=id,now+window
 expires[id]=slot.untilTime
 return true
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('PLAYER_ENTERING_WORLD')
driver:SetScript('OnEvent',E.ResetNotices)
end

-- The same non-interactive mark is shared by container buttons, reward rows
-- and dungeon loot. It never participates in equipment or disposal decisions.
do
local E=EpochModsStormscion
local function stroke(button,anchor,w,h,r,g,b,alpha)
 local t=button:CreateTexture(nil,'OVERLAY')
 t:SetTexture([[Interface\Buttons\WHITE8X8]])
 t:SetVertexColor(r,g,b,alpha)
 t:SetSize(w,h);t:SetPoint('CENTER',anchor,'TOPLEFT',7,-7)
 return t
end
function E.PaintGearUpgrade(button,link,icon)
 local rack=E.GearRack
 local show=link and rack and rack.ItemComparisonStatus and rack.ItemComparisonStatus(link)=='clear_upgrade'
 local mark=button.stormGearUpgrade
 if show and not mark then
  local anchor=icon or button
  mark={stroke(button,anchor,11,11,.015,.055,.04,.93),
   stroke(button,anchor,8,2,.44,1,.63,1),stroke(button,anchor,2,8,.44,1,.63,1)}
  button.stormGearUpgrade=mark
 end
 if mark then
  for i=1,3 do if show then mark[i]:Show()else mark[i]:Hide()end end
 end
end
local function rewards()
 if not QuestInfoFrame then return end
 local lookup=GetQuestItemLink
 if QuestInfoFrame.questLog then lookup=GetQuestLogItemLink end
 local rack=E.GearRack
 local enabled=rack and rack.config and rack.config.enabled and rack.config.comparisonEnabled
 for i=1,MAX_NUM_ITEMS or 10 do
  local button=_G['QuestInfoItem'..i]
  if not button then break end
  local link
  if enabled and lookup and button:IsShown() and button.rewardType~='spell'
     and (button.type=='reward'or button.type=='choice')then
   link=lookup(button.type,button:GetID())
  end
  E.PaintGearUpgrade(button,link,_G['QuestInfoItem'..i..'IconTexture'])
 end
end
if hooksecurefunc and QuestInfo_Display then hooksecurefunc('QuestInfo_Display',rewards)end
function E.RefreshGearAdvice()
 if QuestInfoRewardsFrame and QuestInfoRewardsFrame:IsVisible()then rewards()end
 if E.DungeonLoot and E.DungeonLoot.RefreshGearAdvice then E.DungeonLoot.RefreshGearAdvice()end
 if E.QuestChains and E.QuestChains.RefreshGearAdvice then E.QuestChains.RefreshGearAdvice()end
end
end

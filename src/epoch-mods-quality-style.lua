-- Shared native, softly rounded quality rim.
do
local E=EpochModsStormscion
function E.HideItemBorder(texture)
 texture.epochLootBorderActive=false
 if texture.epochLootBorder then for _,edge in ipairs(texture.epochLootBorder)do edge:SetAlpha(0)end end
end
function E.SetItemBorderAlpha(texture,alpha)
 if texture.epochLootBorder then
  for _,edge in ipairs(texture.epochLootBorder)do edge:SetAlpha(texture.epochLootBorderActive and alpha*(edge.epochLootOpacity or 1)or 0)end
 end
end
function E.PaintItemBorder(texture,parent,quality,quest,geometry)
 -- Equipment owns a stable item button. Its normal slot art can cover an
 -- ARTWORK rim; keep the decoration above that art without raising strata.
 -- Transient loot icons retain their independent parent/layer behaviour.
 parent=geometry and geometry.anchor or(texture.GetParent and texture:GetParent()or parent)
 local layer=geometry and'OVERLAY'or(texture.GetDrawLayer and texture:GetDrawLayer()or'ARTWORK')
 texture.epochLootBorderActive=true
 local color=ITEM_QUALITY_COLORS[quality or 1]or ITEM_QUALITY_COLORS[1]
 local r,g,b=color.r,color.g,color.b
 if quest then r,g,b=1,.82,.1 end
 -- Blizzard's native action-button rim has shaded, softly rounded edges.
 -- Keep the original rim/halo geometry. Split the 1.125 additive rim
 -- into .9 + .225 so native alpha clamping cannot lose the 25% boost.
 local strong=quest or(quality or 1)>=3
 local width=geometry and geometry.drawWidth or texture:GetWidth()
 local height=geometry and geometry.drawHeight or texture:GetHeight()
 local padding=math.max(width,height)*(strong and .45 or .40)
 local edges=texture.epochLootBorder
 if not edges then
  edges={};texture.epochLootBorder=edges
  for i=1,3 do
   edges[i]=parent:CreateTexture(nil,layer)
   edges[i]:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
   edges[i]:SetBlendMode('ADD');edges[i].epochQualityDecoration=true
  end
 end
 for i,edge in ipairs(edges)do
  if edge.GetParent and edge:GetParent()~=parent then edge:SetParent(parent)end
  local inset=padding*(i==2 and 1.18 or 1)
  edge.epochLootOpacity=i==1 and(geometry and 1 or .9)or(i==3 and .225 or(strong and .22 or .12)*1.25)
  -- This native glow has opaque BLACK center/padding, not alpha cutouts.
  -- All layers must be additive, including the foreground equipment core;
  -- BLEND would cover icons and adjacent slots with solid black rectangles.
  edge:SetBlendMode('ADD')
  edge:ClearAllPoints();edge:SetDrawLayer(layer);edge:SetVertexColor(r,g,b);edge:SetAlpha(0)
  if geometry then
   -- Equipment icons may be resized/rebound during container updates. Anchor
   -- the decoration to the stable button, never to another icon/border region.
   edge:SetPoint('CENTER',geometry.anchor,'CENTER',geometry.offsetX,geometry.offsetY)
   edge:SetWidth(width+2*inset);edge:SetHeight(height+2*inset)
  else
   edge:SetPoint('TOPLEFT',texture,'TOPLEFT',-inset,inset)
   edge:SetPoint('BOTTOMRIGHT',texture,'BOTTOMRIGHT',inset,-inset)
  end
 end
end
end

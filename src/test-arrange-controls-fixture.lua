local E=EpochModsStormscion
local Frame=getmetatable(UIParent).__index

function Frame:GetScale()return self.scale or 1 end
function Frame:GetEffectiveScale()
 return self:GetScale()*(self.parent and self.parent:GetEffectiveScale()or 1)
end
function Frame:GetNumPoints()return self.point and 1 or 0 end
function Frame:GetPoint()if self.point then return unpack(self.point)end end
function Frame:GetStringHeight()return #self:GetText()*7>self:GetWidth()and 28 or 14 end
function Frame:GetTop()return self:GetHeight()end
function Frame:SetJustifyV()end
function Frame:SetFrameStrata(strata)self.strata=strata end
function Frame:GetFrameStrata()return self.strata or 'MEDIUM' end

local function widget(parent,text,width,click)
 local frame=CreateFrame('Frame',nil,parent)
 frame:SetSize(width or 80,22);frame:SetText(text);frame:SetScript('OnClick',click)
 return frame
end
E.ConfigWidgets={button=widget,dropdown=widget,resetButton=function(parent,text,click)
 return widget(parent,text,22,click)
end,text=function(parent,text)return widget(parent,text)end,editBox=function(parent,width)
 return widget(parent,'',width)
end,checkbox=function(parent,caption,_,_,click)
 local frame=widget(parent,'',22,click)
 frame.label=widget(frame,caption)
 return frame
end}
E.ConfigReturnButton=function(parent,destination)return widget(parent,'Settings',132,destination)end

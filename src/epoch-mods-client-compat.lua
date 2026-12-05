-- Client adapters used by Storm UI. No additions to the game's globals or widget methods.
do
local E=EpochModsStormscion
if not E then return end
local C={}
E.ClientCompat=C

function C.SetShown(region,shown)
 if shown then
  if not region:IsShown()then region:Show()end
 elseif region:IsShown()then region:Hide()end
end

function C.DisableTextureSnapping(texture)
 if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false)end
 if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0)end
end

function C.PixelToUIUnitFactor()
 local index=GetCurrentResolution and GetCurrentResolution()
 local height
 if index and index>0 and GetScreenResolutions then
  local resolution=select(index,GetScreenResolutions())
  height=resolution and tonumber(resolution:match('%d+%D+(%d+)'))
 end
 if not height and GetPhysicalScreenSize then
  local _,physicalHeight=GetPhysicalScreenSize()
  height=physicalHeight
 end
 return height and height>0 and 768/height or 1
end

-- The client advances the animation. Lua runs only on completion.
function C.NewTimer(owner)
 local group,animation,callback
 local timer={}
 function timer.Clear()
  if not callback then return end
  callback=nil
  group:Stop()
 end
 function timer.Schedule(delay,fn)
  if not animation then
   group=owner:CreateAnimationGroup()
   animation=group:CreateAnimation()
   animation:SetScript('OnFinished',function()
    local run=callback
    callback=nil
    if run then run()end
   end)
  else
   timer.Clear()
  end
  callback=fn
  animation:SetDuration(delay)
  animation:Play()
 end
 return timer
end
end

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
 if type(texture.SetSnapToPixelGrid)=='function'then texture:SetSnapToPixelGrid(false)end
 if type(texture.SetTexelSnappingBias)=='function'then texture:SetTexelSnappingBias(0)end
end

function C.PixelToUIUnitFactor()
 if type(GetCurrentResolution)=='function'and type(GetScreenResolutions)=='function'then
  local index=GetCurrentResolution()
  if type(index)=='number'and index>=1 then
   local resolution=select(index,GetScreenResolutions())
   local height=type(resolution)=='string'and tonumber(resolution:match('%d+%D+(%d+)'))
   if height and height>0 then return 768/height end
  end
 end
 if type(GetPhysicalScreenSize)=='function'then
  local _,height=GetPhysicalScreenSize()
  if type(height)=='number'and height>0 then return 768/height end
 end
 return 1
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

local E = {}
local env = setmetatable({ EpochModsStormscion = E }, { __index = _G })
setfenv(assert(loadfile('epoch-mods-client-compat.lua')), env)()
local C = E.ClientCompat

assert(C.PixelToUIUnitFactor() == 1)
env.GetPhysicalScreenSize = function() return 2560, 1440 end
assert(C.PixelToUIUnitFactor() == 768 / 1440)
env.GetCurrentResolution = function() return 2 end
env.GetScreenResolutions = function() return '1024x768', '1920x1080' end
assert(C.PixelToUIUnitFactor() == 768 / 1080)
env.GetScreenResolutions = function() return '1024x768', '1920x0' end
assert(C.PixelToUIUnitFactor() == 768 / 1440)
env.GetScreenResolutions = function() return '1024x768' end
assert(C.PixelToUIUnitFactor() == 768 / 1440)
env.GetPhysicalScreenSize = function() return 0, 0 end
assert(C.PixelToUIUnitFactor() == 1)

local texture = {
    SetSnapToPixelGrid = function(self, value) self.snap = value end,
    SetTexelSnappingBias = function(self, value) self.bias = value end,
}
C.DisableTextureSnapping(texture)
assert(texture.snap == false and texture.bias == 0)
C.DisableTextureSnapping({})
local partial = { SetTexelSnappingBias = texture.SetTexelSnappingBias }
C.DisableTextureSnapping(partial)
assert(partial.bias == 0)
print('PASS: legacy and physical screen size fallbacks and optional texture methods')

-- Migration destinations. Unported LTP features retain their original owner.
do
local E=EpochModsStormscion
local C=E and E.CPA;local M=E and E.LTPMigration
if not C or not M then return end
local I={};E.Interface=I;C.modules.interface=I
local surfaceApplies={}
function I.RegisterSurfaceApply(module,apply)
 local handlers=surfaceApplies[module]or{}
 surfaceApplies[module]=handlers
 handlers[#handlers+1]=apply
end
function I.ApplySurface(module)
 local handlers=surfaceApplies[module]
 if handlers then for _,apply in ipairs(handlers)do apply()end end
end
M.Register('interface','errorLayout',function(s)return{enabled=M.On(s,'FasterLooting'),compact=M.On(s,'SmallerErrorFrame',true),quickFade=M.On(s,'FasterErrorFrame',true)}end)
local originalHeight,originalTime
function I.ApplySettings()
 local s=M.Group('interface','errorLayout')
 local f=UIErrorsFrame;if not f then return end
 if not originalHeight then originalHeight=f:GetHeight();originalTime=f.GetTimeVisible and f:GetTimeVisible()or 5 end
 local enabled=E.ModuleEnabled('interface')and M.CanOwn()and s.enabled
 f:SetHeight(enabled and s.compact and 20 or originalHeight)
 if f.SetTimeVisible then f:SetTimeVisible(enabled and s.quickFade and 1 or originalTime)end
end
function I.ResetErrorLayout()return M.Reset('interface','errorLayout')end
C.schemas.interface={title='Interface',collapsibleSections=true,description='Experience, character and profession windows, quest log tools, and game notices.',sections={{id='errors',title='Error notice layout',fields={
 {key='errorLayout.enabled',label='Compact error notices',type='toggle'},
 {key='errorLayout.compact',label='One-line error area',type='toggle',visibleWhen={key='errorLayout.enabled',equals=true}},
 {key='errorLayout.quickFade',label='Fade after one second',type='toggle',visibleWhen={key='errorLayout.enabled',equals=true}},
 {type='action',label='Reset defaults',method='ResetErrorLayout'},
}}}}
local f=CreateFrame('Frame');f:RegisterEvent('PLAYER_LOGIN');f:SetScript('OnEvent',I.ApplySettings)
end

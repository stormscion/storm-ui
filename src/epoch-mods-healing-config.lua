-- One configuration home; existing module settings and apply paths stay intact.
do
local E=EpochModsStormscion;local C,N=E and E.CPA,E and E.NativeHealPrediction
if not C or not N then return end
C.modules=C.modules or{}
local H=E.HealingStyle
C.modules.healing=setmetatable({ApplySettings=function()
 local ok,message=N.ApplySettings()
 if H and E.Settings('resources').healPredictionSharedStyle and E.Resources then E.Resources.UpdateHealPrediction()end
 local group=E.GroupFramesLoader
 if group and E.Settings('groupFrames').healSharedStyle then group.ApplySettings()end
 return ok,message
end},{__index=N})
local sections={}
local function section(title,fields)
 sections[#sections+1]={id=title,title=title,fields=fields,collapsible=false}
end
local function native(key,label,kind,default)
 return{module='playerframe',key='nativeHealPrediction.'..key,label=label,type=kind or'toggle',default=default~=false}
end
section('Shared healing appearance',{
 {module='healing',key='directColor',label='Direct-heal color',type='color',rgbOnly=true,default={.1,1,.2}},
 {module='healing',key='hotColor',label='Healing-over-time color',type='color',rgbOnly=true,default={.3,1,.4}},
 {module='healing',key='opacity',label='Healing opacity (%)',type='range',min=0,max=100,step=1,default=35},
})
local healingOpacity={module='healing',key='opacity',label='Shared healing opacity',default=35,unit='%'}
local directColor={module='healing',key='directColor',label='Shared direct-heal color',default={.1,1,.2}}
local hotColor={module='healing',key='hotColor',label='Shared HoT color',default={.3,1,.4}}
local function sharedStyle()
 return E.ConfigOverrideText('healing',{override=directColor})..'\n'..E.ConfigOverrideText('healing',{override=hotColor})
  ..'\n'..E.ConfigOverrideText('healing',{override=healingOpacity})
end
local function sharedStyleToggle(module,key)
 return {module=module,key=key,label='Use shared healing appearance',type='toggle',default=false,override=sharedStyle}
end
local function ownUnitColor()return not C.Get('playerframe','nativeHealPrediction.sharedStyle',false)end
local incoming=native('enabled','Show incoming healing')
incoming.tooltip='Uses client or HealComm prediction when available. Otherwise estimates observed heals and shares targeted cast estimates with Storm UI party and raid members.'
section('Unit frame healing',{
 incoming,native('direct','Direct heals'),native('hots','Healing over time'),
 native('player','Player'),native('target','Target'),native('targettarget','Target of target'),native('focus','Focus'),
 sharedStyleToggle('playerframe','nativeHealPrediction.sharedStyle'),
 {module='playerframe',visible=ownUnitColor,key='nativeHealPrediction.matchResources',label='Match Resources healing colors',type='toggle',default=false,
  tooltip='Uses the Resources health color for direct heals, the healing-over-time bar color for periodic heals, and Resources opacity for both.'},
 {module='playerframe',visible=ownUnitColor,key='nativeHealPrediction.opacity',label='Healing opacity (%)',type='range',min=0,max=100,step=1,default=30,override=healingOpacity,visibleWhen={key='nativeHealPrediction.matchResources',notEquals=true}},
 {module='playerframe',visible=ownUnitColor,key='nativeHealPrediction.directColor',label='Direct-heal color',type='color',rgbOnly=true,default={.1,1,.2},override=directColor,visibleWhen={key='nativeHealPrediction.matchResources',notEquals=true}},
 {module='playerframe',visible=ownUnitColor,key='nativeHealPrediction.hotColor',label='Healing-over-time color',type='color',rgbOnly=true,default={.1,1,.2},override=hotColor,visibleWhen={key='nativeHealPrediction.matchResources',notEquals=true}},
 {module='healing',type='action',label='Reset unit frame healing',method='ResetNativeSettings'},
})
-- Move schema fields, not data. Unit Frames and Resources keep ownership and
-- their existing masters; no migration, preference reset or extra renderer.
local player=C.schemas.playerframe
if player then
 for i=#player.sections,1,-1 do
  local old=player.sections[i]
  if old.title=='Absorb buffer'then
   table.remove(player.sections,i)
   for _,field in ipairs(old.fields)do
    field.module='playerframe'
   end
   section('Unit frame shields',old.fields)
  end
 end
 local link={type='action',label='Healing / absorb settings',method='OpenHealingSettings'}
 if player.sections[1]then table.insert(player.sections[1].fields,link)
 else player.sections[1]={id='healing_link',title='Healing / Absorbs',fields={link}}end
end
local resource=C.schemas.resources
if resource then
 local fields={}
 for i=#resource.sections,1,-1 do
  local old=resource.sections[i]
  for j=#old.fields,1,-1 do local field=old.fields[j]
   if field.key=='healPrediction'or field.key=='healPredictionOpacity'then
    table.remove(old.fields,j);field.module='resources';table.insert(fields,1,field)
    if field.key=='healPrediction'then field.tooltip=incoming.tooltip end
   end
  end
  if old.id=='prediction'and #old.fields==0 then table.remove(resource.sections,i)end
 end
 if #fields>0 then
  for _,field in ipairs(fields)do
   if field.key=='healPredictionOpacity'then field.visibleWhen={key='healPredictionSharedStyle',notEquals=true};field.override=healingOpacity end
  end
  fields[#fields+1]=sharedStyleToggle('resources','healPredictionSharedStyle')
  section('Resources healing',fields)
 end
end
local group={
 {module='groupFrames',key='showHeals',label='Show incoming healing',type='toggle',default=true,tooltip=incoming.tooltip},
 {module='groupFrames',key='showShields',label='Show tracked absorbs',type='toggle',default=true},
 sharedStyleToggle('groupFrames','healSharedStyle'),
 {module='groupFrames',key='healColor',label='Group heal color',type='color',rgbOnly=true,default={.30,1,.43},
  override=directColor,visibleWhen={key='healSharedStyle',notEquals=true}},
 {module='groupFrames',key='healOpacity',label='Group heal opacity (%)',type='range',min=0,max=100,step=1,default=43,
  override=healingOpacity,visibleWhen={key='healSharedStyle',notEquals=true}},
}
section('Group frame healing',group)
C.schemas.healing={title='Healing / Absorbs',noMaster=true,hideActions=true,sections=sections,
 description='Incoming healing and shields for Unit Frames, Resources and Group Frames.'}
end

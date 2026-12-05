-- Shared forecast appearance and the Resources health-color relationship.
do
local E=EpochModsStormscion
local H={};E.HealingStyle=H
local health={.1,1,.2};local hot={.3,1,.4}
local defaults={directColor=health,hotColor=hot,opacity=35}
if E.Profiles then E.Profiles.RegisterDefaults('healing',defaults)end
function H.SharedColor(kind)
 local s=E.Settings('healing')
 local color=kind=='hot'and(s.hotColor or hot)or(s.directColor or health)
 return color,math.max(0,math.min(100,tonumber(s.opacity)or defaults.opacity))/100
end
function H.Open()
 if E.OpenConfig then
  E.OpenConfig()
  if E.SelectConfigPage then E.SelectConfigPage('healing')else E.SelectConfigTab(11)end
 end
end
function H.ResourceColor(kind)
 local s=E.Settings('resources')
 local color=kind=='hot'and(s.lanes and s.lanes.hotColor or hot)or(s.health and s.health.color or health)
 if kind~='hot'and E.Resources and E.Resources.AuraColors then color=E.Resources.AuraColors.Color('health',color)end
 local alpha=math.max(0,math.min(100,tonumber(s.healPredictionOpacity)or 35))/100
 alpha=alpha*(s.health and s.health.color and(s.health.color[4]or 1)or 1)
 return color,alpha
end
local P=E.PlayerFrame
if P then
 P.OpenHealingSettings=H.Open
end
end

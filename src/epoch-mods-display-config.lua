-- Native compact settings for the two independent display providers.
do
local E=EpochModsStormscion
local M=E.TextDisplays
local function field(group,key,label,tooltip,kind,min,max,step)
 local f={key=group..'.'..key,label=label,tooltip=tooltip,type=kind or'toggle',
  min=min,max=max,step=step,default=M.defaults[group][key]}
 return f
end
local function loot(...)return field('loot',...)end
local function combat(...)return field('combat',...)end
local function validSpells(value)
 if value:find('[^0-9,%s]')then return nil,'Use spell IDs separated by commas or spaces.'end
 local ids,seen={},{}
 for token in value:gmatch('%d+')do
  local id=tonumber(token)
  if id<1 or id>2147483647 or not GetSpellInfo(id)then return nil,'Unknown spell ID '..token..'.'end
  if not seen[id]then ids[#ids+1]=id;seen[id]=true end
 end
 if #ids>20 then return nil,'Choose up to 20 Ready spells.'end
 return table.concat(ids,', ')
end
local spellIDs=combat('readySpells','Ready spell IDs','Select the spells whose completed cooldowns should appear. Enter saves typed IDs.','text')
spellIDs.findSpell='append';spellIDs.validate=validSpells;spellIDs.maxLetters=240
spellIDs.visibleWhen={key='combat.ready',equals=true}
E.CPA.schemas.displays={title='Loot & Text',noMaster=true,hideActions=true,sections={
 {id='loot_progress',title='Loot & Progress',fields={
  loot('enabled','Show Loot & Progress','Shows loot and skill gains in a fading stack.'),
  {type='action',label='Arrange frames',method='ArrangePositions',arrange='displays',toolbar='module',
   visible=function()
    return E.CPA.Get('displays','loot.enabled',false)or not E.CombatTextLoader and E.CPA.Get('displays','combat.enabled',false)
   end,tooltip='Move the enabled loot and progress displays. Lock layout to save their positions.'},
  loot('items','Items and equipment','Show self-looted items, including equipment, in their quality color.'),
  loot('rolls','Track group loot rolls','Hover the roll item for choices. Open Loot rolls from the Storm UI minimap menu or use /suirolls.'),
  {type='action',label='Recent loot rolls',action=function()M.Rolls.Toggle()end,tooltip='Review the last 12 group rolls from this session, including votes and winners.'},
  loot('money','Money and currency','Show colored coin amounts and icons for other currencies gained.'),
  loot('history','Keep recent loot this session','Keep the last 30 loot and progress notices until logout or reload. Turning this off clears them.'),
  {type='action',label='Recent loot and progress',action=function()E.SessionReview.Open('loot')end,
   visibleWhen={key='loot.history',equals=true},
   tooltip='Review recent pickups, currency and skill gains. Enable session history to start recording.'},
  loot('quests','Quest items','Show quest-class loot with a gold icon rim.'),
  loot('professions','Profession gains','Show the profession icon and the new rank.'),
  loot('skills','Other skill gains','Show weapon, defense and other skill gains with their new rank.'),
  loot('minValue','Minimum vendor value (copper)','Uses the vendor value of the whole stack. Set to zero to show all pickups. Quest items and skill gains always appear when enabled.','range',0,100000,1),
 }},
 {id='scrolling_text',title='Scrolling combat text',fields={
  combat('enabled','Show scrolling combat text','Enable Storm UI combat text. Configure which events appear below.'),
  combat('incoming','Incoming damage and healing','Show compact signed amounts for the player, including periodic and self-healing events.'),
  combat('outgoing','Outgoing damage and healing','Shows your outgoing damage and healing in a separate area.'),
  combat('outcomes','Miss and absorb outcomes','Show localized outcomes such as miss, dodge, immune and absorb.'),
  combat('icons','Include incoming icons','Use the spell or attack icon beside incoming amounts. Outgoing spell icons are always shown.'),
  combat('extras','Include overheal and overkill','Append the excess amount when the combat log supplies it.'),
  combat('scale','Combat scale (%)','Scale both combat areas and Ready.','range',50,175,5),
 }},
 {id='text_ready',title='Ready notices',fields={
  combat('ready','Show Ready notices','Show selected spells when their own cooldown finishes. Ordinary global cooldowns do not trigger a notice.'),
  spellIDs,
 }},
}}
if E.CombatTextLoader then
 local schema=E.CPA.schemas.displays
 schema.title='Loot & Progress';schema.sections[2],schema.sections[3]=nil,nil
end
table.insert(E.CPA.schemas.displays.sections,{id='progress_banners',title='Progress banners',fields={
 {key='banners.reputation',label='Reputation rank gains',type='toggle',default=M.defaults.banners.reputation,
  tooltip='Show a centered banner when your standing with a faction advances.'},
 {key='banners.flightPaths',label='New flight paths',type='toggle',default=M.defaults.banners.flightPaths,
  tooltip='Show a centered banner when you unlock a flight path.'},
}})
end


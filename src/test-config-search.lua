local function noop()end
local widget={Hide=noop,Show=noop,SetText=function(self,text)self.text=text end,SetHeight=noop,GetHeight=function()return 200 end}
local rows={}
for i=1,5 do
 local label={SetText=noop,SetTextColor=noop}
 rows[i]={label=label,section=label,ClearAllPoints=noop,SetPoint=noop,Show=noop,Hide=noop}
end
local panel={rows=rows,empty=widget,more=widget,SetHeight=noop,Show=noop,Hide=noop}
EpochModsStormscion={
 OpenConfig=noop,
 ResourceConfigUI={Tip=noop},ConfigModuleStatus=function()return 'On'end,
 ConfigFieldVisible=function()return true end,PaintConfigModuleIcon=noop,
 configWindow={pages={widget},selectedTab=1,searchResults=panel,content=widget,
  scroll=widget,UpdateScrollRange=noop,ScrollTo=noop},
}
dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-config-search.lua')
local S=EpochModsStormscion.ConfigSearch
assert(S.Match('fsr','Five-second rule'))
assert(S.Match('pws','|cff00ff00Shield|r'))
assert(S.Match('healbar','Heal bar'))
assert(S.Match('helath','Health'))
assert(S.Match('hlth','Health'))
assert(not S.Match('hp mana','Health only'))
local entries={}
for i,label in ipairs({'Off','Healing','Health','Health bar','Mana'})do
 entries[i]={label=label,search=label:lower()..' settings'}
end
S.index={{title='Player',category='General',entries=entries}}
S.SetQuery('health')
assert(rows[1].entry==entries[3] and rows[2].entry==entries[4])
S.SetQuery('helath')
assert(rows[1].entry==entries[3] and rows[2].entry==entries[4] and not rows[3].entry)
S.SetQuery('mp')
assert(rows[1].entry==entries[5] and not rows[2].entry)
S.SetQuery('unrelated')
assert(not rows[1].entry)
print('Settings search passed aliases, ranking, fuzzy matches and query changes')

EpochModsStormscionDB={}
assert(S.Match('aggro','Threat') and S.Match('ah','Auction'))
S.ToggleFavorite(S.index[1],entries[3])
S.SetQuery('favorites')
assert(rows[1].entry==entries[3] and not rows[2].entry)
S.ToggleFavorite(rows[1].group,rows[1].entry)
assert(not rows[1].entry and not next(EpochModsStormscionDB.favoriteSettings))
assert(widget.text:find('No favorites'))
local edit={SetText=function(_,text)S.SetQuery(text)end,SetFocus=function(self)self.focus=true end,
 HighlightText=function(self)self.highlight=true end}
EpochModsStormscion.configWindow.search=edit
S.Open('health')
assert(edit.focus and edit.highlight and rows[1].entry==entries[3])
S.Open('favorites')
assert(not rows[1].entry and widget.text:find('No favorites'))

-- Saved destinations are independent of the current label, edge and reason.
local state='Needs a Menu widget.'
EpochModsStormscion.StormBar={ReplacementState=function(key)
 assert(key=='hideMenu')
 return {status=state}
end}
local group={title='StormBar',module='stormbar',category='Interface',entries={
 {label='Replace game menu shortcut',settingID='stormbar:hideMenu',key='hideMenu',
  field={replacement=true},search='replace game menu shortcut'},
}}
S.index={group}
S.ToggleFavorite(group,group.entries[1])
assert(rows[1].replacementStatus==state and EpochModsStormscionDB.favoriteSettings['stormbar:hideMenu'])
group.entries[1].label='Menu shortcut'
state='Applies after combat.'
S.RefreshReplacements()
assert(rows[1].entry.label=='Menu shortcut'and rows[1].replacementStatus==state)
S.ToggleFavorite(group,group.entries[1])
assert(not rows[1].entry and not next(EpochModsStormscionDB.favoriteSettings))

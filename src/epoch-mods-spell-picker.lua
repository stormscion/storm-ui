-- Native, pooled priority-list editor shared by every configurable timer lane.
local E=EpochModsStormscion
local U=E and E.ResourceConfigUI
if not U then return end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local function button(parent,label,callback)
 local b=U.Button(parent,label,U.ActionWidth,callback);U.Font(b:GetFontString(),9);return b
end
local function tipIcon(item,l)
 if not item then return end
 local id=item.type=='spell'and item.id or(l.BuiltinTimers[item.source]and l.BuiltinTimers[item.source].id)
 return l.ItemName(item)..(id and('\nSpell ID: '..id)or'\nBuilt-in resource timer'),id
end
function E.BuildResourceSpellPicker(page,field)
 local row=CreateFrame('Frame',nil,page);row:SetWidth(340);row.field=field;row.module=field.module or'resources';row.rows={}
 page.controls[#page.controls+1]=row
 local key=field.laneKey
 local function lane()return field.listAPI and field.listAPI()or E.Resources.TimerLanes end
 local header=U.Text(row,field.listHeader or'Priority: first active wins',6,-2,10,170);header:SetHeight(18)
 U.Text(row,'Color',176,-3,8,30):SetHeight(16)
 U.Text(row,'Flash',207,-3,8,32):SetHeight(16)
 local function refresh()if field.listAPI then if page.refresh then page.refresh()end elseif E.RefreshResourceEditor then E.RefreshResourceEditor()elseif E.RefreshResourceDetails then E.RefreshResourceDetails()end end
 local function finish(ok,message,deferred)
  row.message=ok==false and message or nil
  if deferred and ok~=false then if E.CPA and E.CPA.RequestApply then E.CPA.RequestApply(row.module)else E.Resources.ApplySettings()end end
  refresh()
 end
 local function setColor(item,clear)
  local l=lane();local original=item.color and{item.color[1],item.color[2],item.color[3]}
  local function index()
   for i,current in ipairs(l.GetItems(key)or{})do if current.type==item.type and((item.type=='spell'and current.id==item.id)or(item.type=='timer'and current.source==item.source))then return i end end
  end
  local function apply(color)
   local i=index();if not i then return end
   local ok,msg=l.SetItemColor(key,i,color,true);finish(ok,msg,true)
  end
  if clear then apply(nil);return end
  local col=l.ItemColor(item)
  local initializing=true
  ColorPickerFrame:Hide();ColorPickerFrame.hasOpacity=false
  ColorPickerFrame.func=function()if initializing then return end;local r,g,b=ColorPickerFrame:GetColorRGB();apply({r,g,b})end
  ColorPickerFrame.opacityFunc=nil
  ColorPickerFrame.cancelFunc=function()apply(original)end
  ColorPickerFrame.previousValues={col[1],col[2],col[3]}
  ColorPickerFrame:SetColorRGB(col[1],col[2],col[3]);ColorPickerFrame:Show()
  if ColorPickerFrame.Raise then ColorPickerFrame:Raise()end
  initializing=false
 end
 local function make(i)
  local r=CreateFrame('Frame',nil,row);r:SetSize(328,26);row.rows[i]=r
  r.icon=CreateFrame('Button',nil,r);r.icon:SetSize(20,20);r.icon:SetPoint('TOPLEFT',r,'TOPLEFT',0,-3)
  r.art=r.icon:CreateTexture(nil,'ARTWORK');r.art:SetAllPoints(r.icon)
  r.name=U.Text(r,'',26,-5,9,114);r.name:SetHeight(20)
  if field.editItem then
   r.tag=U.IconButton(r,'Entry settings','settings',function()field.editItem(key,r.index)end,U.ActionWidth,U.ActionHeight)
  else
   r.tag=button(r,'',function()
    local tag
    if r.item.tag==nil then tag='hot'elseif r.item.tag=='hot'then tag='buff'elseif r.item.tag=='buff'then tag='debuff'end
    finish(lane().SetItemTag(key,r.index,tag))
   end)
  end
  r.tag:SetPoint('TOPLEFT',r,'TOPLEFT',144,-1);U.Tip(r.tag,field.editItem and(field.noFlash and'Entry visibility.'or'Entry visibility, sounds and emotes.')or'Color role: A = automatic, H = healing over time, B = buff, D = debuff. Click to change.')
  r.color=CreateFrame('Button',nil,r);r.color:SetSize(U.ActionWidth,U.ActionHeight);r.color:SetPoint('TOPLEFT',r,'TOPLEFT',176,-1)
  r.color:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1});r.color:SetBackdropColor(.06,.08,.1,1)
  r.swatch=r.color:CreateTexture(nil,'ARTWORK');r.swatch:SetTexture(WHITE);r.swatch:SetPoint('TOPLEFT',r.color,'TOPLEFT',3,-3);r.swatch:SetPoint('BOTTOMRIGHT',r.color,'BOTTOMRIGHT',-3,3)
  if r.color.RegisterForClicks then r.color:RegisterForClicks('LeftButtonUp','RightButtonUp')end
  r.color:SetScript('OnClick',function(_,mouse)setColor(r.item,mouse=='RightButton'or(IsShiftKeyDown and IsShiftKeyDown()))end)
  U.Tip(r.color,function()
   local tip='Choose a color override. Right-click or Shift-click to inherit the global palette again.'
   if not r.item or not E.ConfigValueText then return tip end
   local inherited={}
   for k,v in pairs(r.item)do if k~='color'then inherited[k]=v end end
   local color=E.ConfigValueText(lane().ItemColor(inherited))
   return color and (tip..'\n\nShared color · '..color)or tip
  end)
  r.flash=U.Check(r);r.flash:SetSize(18,18);r.flash:SetPoint('TOPLEFT',r,'TOPLEFT',209,-4)
  r.flash:SetScript('OnClick',function(self)finish(lane().SetItemFlash(key,r.index,not not self:GetChecked()))end)
  U.Tip(r.flash,field.listAPI and'Apply the selected tracker icon effect to this entry.'or'Flash this entry near expiry using the shared remaining-time threshold. Cast entries keep the original cast effects.')
  r.up=button(r,'^',function()finish(lane().MoveItem(key,r.index,-1))end);r.up:SetPoint('TOPLEFT',r,'TOPLEFT',234,-1)
  r.down=button(r,'v',function()finish(lane().MoveItem(key,r.index,1))end);r.down:SetPoint('TOPLEFT',r,'TOPLEFT',264,-1)
  r.remove=button(r,'x',function()finish(lane().RemoveItem(key,r.index))end);r.remove:SetPoint('TOPLEFT',r,'TOPLEFT',294,-1);r.remove:GetFontString():SetTextColor(1,.4,.35,1)
  U.Tip(r.up,'Move up in priority.');U.Tip(r.down,'Move down in priority.');U.Tip(r.remove,'Remove this spell or timer from this bar.')
  U.Tip(r.icon,function()return tipIcon(r.item,lane())end)
  return r
 end
 row.addID=U.EditBox(row,132,24)
 if row.addID.SetNumeric then row.addID:SetNumeric(true)end
 if row.addID.SetMaxLetters then row.addID:SetMaxLetters(10)end
 row.placeholder=U.Text(row,'Spell ID (Enter)',12,0,9,116);row.placeholder:SetHeight(18)
 local function add(id)
  local ok,msg=lane().AddSpell(key,id);if ok~=false then row.addID:SetText('')end;finish(ok,msg)
 end
 row.addID:SetScript('OnEnterPressed',function(self)add(self:GetText())end)
 row.addID:SetScript('OnTextChanged',function(self)if(self:GetText()or'')==''then row.placeholder:Show()else row.placeholder:Hide()end end)
 row.searchSpell=U.SpellSearchButton(row,function(self)
  if E.ShowSpellSearch then E.ShowSpellSearch(self,add)end
 end)
 if field.presetOptions and field.applyPreset then
  row.presets=U.Button(row,'Spec presets',88,function(self)
   E.ResourceChoiceMenu(self,field.presetOptions(),nil,function(option)finish(field.applyPreset(option))end)
  end)
  U.Tip(row.presets,'Add spells from a specialization preset to this list.')
 elseif not field.listAPI and lane().TimerChoices then
  local function timers(self,all)
   local l=lane()
   E.ResourceChoiceMenu(self,l.TimerChoices(l.IsReadout(key),all,true),nil,function(source)
    if source=='more'then timers(self,not all)else finish(l.AddTimer(key,source))end
   end)
  end
  row.presets=U.Button(row,'+ Timer',88,function(self)timers(self,false)end)
  U.Tip(row.presets,'Add a class timer to this priority list. Choose Show all for other classes.')
 end
 row.note=U.Text(row,'',6,0,9,328);row.note:SetHeight(30)
 row.refresh=function()
  local l=lane();local items,message=l.GetItems(key);items=items or{}
  for i,item in ipairs(items)do
   local r=row.rows[i]or make(i);r.index=i;r.item=item;r:ClearAllPoints();r:SetPoint('TOPLEFT',row,'TOPLEFT',6,-24-(i-1)*26)
   r.art:SetTexture(item.icon);if field.listAPI then r.art:SetAlpha(item.enabled==false and .35 or 1)end;r.name:SetText(l.ItemName(item));r.flash:SetChecked(l.ItemFlashEnabled(item))
   if field.noFlash or item.type=='timer'and(item.source==2 or item.source==9 or item.source==10 or item.source==11)then r.flash:Hide()else r.flash:Show();r.flash:Enable()end
   if field.editItem then r.tag:Show()
   elseif item.type=='spell'then r.tag:SetText(item.tag=='hot'and'H'or(item.tag=='debuff'and'D'or(item.tag=='buff'and'B'or'A')));r.tag:Show()else r.tag:Hide()end
   local col=l.ItemColor(item);r.swatch:SetVertexColor(col[1],col[2],col[3],1)
   r.color:SetBackdropBorderColor(item.color and .35 or .45,item.color and .9 or .55,item.color and 1 or .6,1)
   if i==1 then r.up:Disable()else r.up:Enable()end
   if i==#items then r.down:Disable()else r.down:Enable()end;r:Show()
  end
  for i=#items+1,#row.rows do row.rows[i]:Hide()end
  local y=-24-#items*26
  local casting=not field.listAPI and l.HasListCast and l.HasListCast(items)
  header:SetText(casting and #items==1 and 'Cast / channel' or field.listHeader or'Priority: first active wins')
  row.addID:ClearAllPoints();row.addID:SetPoint('TOPLEFT',row,'TOPLEFT',6,y)
  row.placeholder:ClearAllPoints();row.placeholder:SetPoint('TOPLEFT',row,'TOPLEFT',12,y-5)
  row.searchSpell:ClearAllPoints();row.searchSpell:SetPoint('TOPLEFT',row,'TOPLEFT',236,y)
  if row.presets then
   row.presets:ClearAllPoints();row.presets:SetPoint('TOPLEFT',row,'TOPLEFT',143,y)
   if not field.presetOptions or #field.presetOptions()>0 then row.presets:Show()else row.presets:Hide()end
  end
  if casting then row.addID:Hide();row.placeholder:Hide();row.searchSpell:Hide()
  else
   row.addID:Show();row.searchSpell:Show()
   if(row.addID:GetText()or'')==''then row.placeholder:Show()else row.placeholder:Hide()end
  end
  row.note:ClearAllPoints();row.note:SetPoint('TOPLEFT',row,'TOPLEFT',6,y-(casting and 0 or 29))
  local config=l.GetSettings()
  local help=casting and'Right-click the bar color to inherit. Add other timers with Add bar in the layout.'
   or config.flashEnabled==false and'Flashing is globally off. Right-click a color to inherit.'
   or'Right-click a color to inherit. Flash uses the shared expiry threshold.'
  row.note:SetText(row.message or message or field.help or help)
  row.note:SetTextColor(row.message and 1 or .7,row.message and .4 or .8,row.message and .3 or .85,1)
  row.layoutHeight=(casting and 54 or 88)+#items*26;row:SetHeight(row.layoutHeight)
 end
 row.refresh();return row
end

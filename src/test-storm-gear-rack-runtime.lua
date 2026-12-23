local T=dofile('test-storm-gear-rack-fixture.lua')
local stage=arg[1]
ItemRackUser={Sets={Raid={equip={[13]='1400:0:0'},key='CTRL-R'}},Queues={[13]={'1400:0:0'}},
 QueuesEnabled={[13]=1},EnableQueues='ON',Events={Set={Mounted='Raid'},Enabled={Mounted=1}},MenuScale=1.2}
ItemRackSettings={EquipToggle='ON',AllowEmpty='ON'}
ItemRackEvents={Unsafe={Script='error("This imported event must never run")'}}
T.items={[1100]={'Ring A','INVTYPE_FINGER'},[1200]={'Ring B','INVTYPE_FINGER'},
 [1300]={'Trinket A','INVTYPE_TRINKET'},[1400]={'Trinket B','INVTYPE_TRINKET'},
 [1500]={'Wooden staff','INVTYPE_WEAPON'},[1600]={'Iron staff','INVTYPE_WEAPON'}}
T.inventory[13]=T.link(1300)
T.bags[0][1]=T.link(1400)
local S={enabled=false,showText=true}
local actionVisibility={}
T.E.Settings=function(module)return module=='interface'and actionVisibility or S end
local schemas={interface={sections={}}}
T.E.CPA.schemas=schemas
T.E.CPA.RegisterModule=function(id,_,schema)schemas[id]=schema end
local loads={}
function LoadAddOn(name)
 loads[#loads+1]=name
 assert(name=='StormUIGearRack')
 T.loadGearRack('Runtime',stage);T.loadGearRack('Flyout',stage)
 return true
end
dofile('epoch-mods-gear-rack.lua')
local host=T.E.GearRack
assert(host.ApplySettings()and #loads==0 and not T.E.GearRackRuntime)
S.enabled=true
assert(host.ApplySettings()and #loads==1)
local R=T.E.GearRackRuntime
local saved=R.Data()
assert(saved.sets.Raid.equip[13]==R.ItemID(1400)and saved.options.MenuScale==1.2 and saved.options.EquipToggle)
assert(saved.queues[13].items[1]==R.ItemID(1400)and saved.rules.mounted.set=='Raid')
assert(saved.legacyScripts.Unsafe==ItemRackEvents.Unsafe.Script)
assert(T.bindings['CTRL-R'] and R.driver.events.PLAYER_EQUIPMENT_CHANGED)
T.tick(3)
assert(not R.driver:GetScript('OnUpdate'))

do
 local originalBag=T.bags[0]
 T.bags[0]={T.link(1400),T.link(1300,2),T.link(1300,2),T.link(1400,2)}
 T.inventory[14]=T.link(1400)
 T.locked='0:1'
 local link,freeSlots=GetContainerItemLink,GetContainerNumFreeSlots
 local lockedReads,familyReads=0,0
 GetContainerItemLink=function(bag,index)
  if bag==0 and index==1 then lockedReads=lockedReads+1 end
  return link(bag,index)
 end
 GetContainerNumFreeSlots=function(bag)familyReads=familyReads+1;return freeSlots(bag)end
 local priorItem,priorLocation,hideTradables=C_Item,ItemLocation,saved.options.HideTradables
 C_Item={IsBound=function(index)return index~=2 end}
 ItemLocation={CreateFromBagAndSlot=function(_,_,index)return index end}
 saved.options.HideTradables=true
 local choices=R.Choices(13,false,false)
 assert(#choices==3 and choices[1].bag==0 and choices[1].index==3,
  'an eligible copy remains selectable after a tradable copy of the same variant')
 assert(choices[2].slot==14 and choices[3].index==4,'paired equipment and distinct carried variants stay available')
 assert(lockedReads==0 and familyReads==0,'choices skip locked links and do not query bag families')
 T.locked=nil
 choices=R.Choices(13,false,false)
 assert(choices[2].index==1 and lockedReads==1,'newly unlocked carried item replaces its paired duplicate')
 saved.options.HideTradables=hideTradables
 C_Item,ItemLocation=priorItem,priorLocation
 GetContainerItemLink,GetContainerNumFreeSlots=link,freeSlots
 T.bags[0],T.inventory[14]=originalBag,nil
end

do
 S.trinkets=true
 host.ApplySettings()
 local equipped,empty=unpack(host.live.buttons)
 local rim=equipped.border.texture
 assert(rim==[[Interface\Buttons\UI-Quickslot2]] and empty.border.texture==rim,
  'the empty and equipped trinket slots use the same visible rim')
 assert(equipped.icon.texture=='icon'and type(empty.icon.texture)=='number','the empty rim has a dark center')
 T.inventory[14]=T.link(1400);host.Refresh(true)
 assert(empty.icon.texture=='icon'and empty.border.texture==rim)
 T.inventory[14]=nil;host.Refresh(true)
 assert(type(empty.icon.texture)=='number'and empty.border.texture==rim)
 local size,scale,vertical=S.size,S.scale,S.vertical
 S.size,S.scale,S.vertical=54,1.25,true
 host.ApplySettings()
 assert(equipped:GetWidth()==empty:GetWidth() and equipped.border:GetWidth()==empty.border:GetWidth()
  and equipped.border:GetHeight()==empty.border:GetHeight()
  and equipped.border.point[5]==empty.border.point[5] and equipped.border.texture==empty.border.texture,
  'slot sizes and rim alignment match in vertical and scaled layouts')
 T.spells={[T.inventory[13]]='Trinket use'}
 host.Refresh(true)
 assert(equipped.text:GetText()==''and equipped.glow:IsShown(),'a ready trinket glows without a Ready label even for an existing showText profile')
 local getCooldown=GetInventoryItemCooldown
 GetInventoryItemCooldown=function(_,slot)if slot==13 then return T.clock,34,1 end;return 0,0,1 end
 host.Refresh()
 assert(equipped.text:GetText()=='34'and not equipped.glow:IsShown(),'active trinket cooldowns still display the countdown')
 GetInventoryItemCooldown=getCooldown

 local frame=host.live
 local driver
 for _,f in ipairs(T.frames)do if f.events.ACTIONBAR_UPDATE_COOLDOWN then driver=f end end
 assert(driver and S.trinketOocOpacity==100 and frame:GetAlpha()==1 and not driver.events.PLAYER_REGEN_DISABLED)
 local function near(value,expected)return math.abs(value-expected)<.0001 end
 S.fadeOutOfCombat=true;host.ApplySettings()
 assert(S.trinketOocOpacity==35 and S.fadeOutOfCombat==nil,'previously enabled fade keeps the shared value once')
 assert(driver.events.PLAYER_REGEN_DISABLED and driver.events.PLAYER_REGEN_ENABLED)
 T.advanceFrames(.045)
 local alpha=frame:GetAlpha()
 assert(near(alpha,1+(.35-1)*.15625),'the shared fade follows the action-bar easing')
 empty:Fire('OnEnter')
 assert(frame:GetAlpha()==alpha,'interrupting the shared fade keeps the current opacity')
 T.advanceFrames(.2)
 assert(frame:GetAlpha()==1 and empty:IsVisible()and equipped:IsVisible(),'hovering the empty slot reveals both slots')
 empty:Fire('OnLeave');T.advanceFrames(.2)
 assert(frame:GetAlpha()==.35 and not driver:GetScript('OnUpdate'),'settled trinkets stop updating')

 actionVisibility.actionBarsFadeOpacity=50
 T.E.ReducedMotion=function()return true end
 host.Refresh()
 assert(frame:GetAlpha()==.35,'action-bar changes do not overwrite trinket opacity')
 S.trinketOocOpacity=10;host.ApplySettings()
 assert(frame:GetAlpha()==.1,'reduced motion applies a 10% setting immediately')
 local registered={}
 function RegisterStateDriver(button,state,condition)
  assert(not T.combat and state=='visibility'and condition=='[combat] show; hide')
  registered[button]=true;button:Hide()
 end
 function UnregisterStateDriver(button,state)
  assert(not T.combat and state=='visibility'and registered[button]);registered[button]=nil
 end
 S.trinketOocOpacity=0;host.ApplySettings()
 assert(frame:GetAlpha()==0 and registered[empty]and registered[equipped]and not empty:IsShown()and not equipped:IsShown())
 T.combat=true
 for button in pairs(registered)do button:Show()end
 driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
 assert(frame:GetAlpha()==1 and empty:IsVisible()and equipped:IsVisible())
 T.combat=false
 for button in pairs(registered)do button:Hide()end
 driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
 assert(frame:GetAlpha()==0)
 S.trinketOocOpacity=50;host.ApplySettings()
 assert(not next(registered)and equipped:IsVisible()and empty:IsVisible()and frame:GetAlpha()==.5)
 RegisterStateDriver,UnregisterStateDriver=nil,nil
 equipped:Fire('OnEnter')
 assert(frame:GetAlpha()==1)
 equipped:Fire('PostClick','RightButton')
 local flyout=assert(StormUIGearFlyout)
 equipped:Fire('OnLeave')
 assert(flyout:IsShown()and frame:GetAlpha()==1,'an open trinket flyout keeps both slots revealed')
 local other=CreateFrame('Button',nil,UIParent)
 assert(R.ShowFlyout(other,13)and frame:GetAlpha()==.5,'reanchoring the flyout releases the trinket reveal')
 equipped:Fire('PostClick','RightButton')
 assert(frame:GetAlpha()==1)
 flyout:Hide()
 assert(frame:GetAlpha()==.5,'hiding the flyout resumes fading without a hover event')
 equipped:Fire('PostClick','RightButton')
 T.combat=true;driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
 assert(not flyout:IsShown()and frame:GetAlpha()==1,'combat closes the trinket flyout and reveals the trinkets')
 empty:Fire('PostClick','RightButton')
 assert(not flyout:IsShown())
 T.combat=false;driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
 assert(frame:GetAlpha()==.5)

 assert(host.Preview(true)and not frame:IsShown())
 assert(host.sample:IsShown()and host.sample:GetAlpha()==1 and host.sample.buttons[2]:GetAlpha()==1)
 assert(host.Preview(false)and frame:IsShown()and frame:GetAlpha()==.5)
 equipped:Fire('OnEnter')
 host.SetTrinketsHidden(true);host.ApplySettings()
 assert(not frame:IsShown()and frame:GetAlpha()==1 and not driver.events.PLAYER_REGEN_DISABLED)
 host.SetTrinketsHidden(false);host.ApplySettings()
 assert(frame:IsShown()and frame:GetAlpha()==.5,'showing the slots again does not inherit stale hover')

 local started=T.clock
 GetInventoryItemCooldown=function(_,slot)if slot==13 then return started,34,1 end;return 0,0,1 end
 S.fadeNearReady=true;host.Refresh();T.advanceFrames(.2)
 assert(frame:GetAlpha()==.5 and near(equipped:GetAlpha(),.22)and empty:GetAlpha()==1,
  'the shared fade composes with the cooling trinket’s individual readiness fade')
 S.fadeNearReady=false;GetInventoryItemCooldown=getCooldown
 host.Refresh();T.advanceFrames(.2)
 T.E.ReducedMotion=nil;actionVisibility.actionBarsFadeOpacity=nil
 S.trinketOocOpacity=35
 host.Refresh();T.advanceFrames(.2)

 local focus,savedBindingSet
 local handle=CreateFrame('Frame',nil,equipped)
 function GetMouseFocus()return focus end
 function GetCurrentBindingSet()return 2 end
 function SetBinding(key,command)
  T.nativeBindings=T.nativeBindings or {}
  T.nativeBindings[key]=command
  return true
 end
 function SaveBindings(set)savedBindingSet=set end
 local handlers={}
 local I={RegisterSurfaceApply=function(surface,handler)
  assert(surface=='actionBars')
  handlers[#handlers+1]=handler
 end}
 T.E.Interface=I;T.E.ModuleEnabled=function(module)return module=='itemrack'end
 dofile('epoch-mods-ui-search.lua')
 dofile('epoch-mods-action-bindings.lua')
 assert(#handlers==2,'binding and search handlers register independently')
 local originalHook=hooksecurefunc
 function hooksecurefunc(object,method,post)
  local original=object[method]
  object[method]=function(...)
   local result=original(...)
   post(...)
   return result
  end
 end
 host.Refresh()
 local bind
 for _,field in ipairs(schemas.itemrack.sections[1].fields)do
  if field.label=='Bind Mode'then bind=field end
  assert(field.label~='Show Ready label')
 end
 assert(bind and bind.visible()and bind.action(),'Trinket Mode opens Bind Mode with action bars disabled')
 local binder=assert(StormUIQuickBinding)
 assert(frame:GetAlpha()==1,'starting Bind Mode immediately reveals both trinkets')
 focus=handle;T.shift=true
 binder:Fire('OnUpdate',.05);binder:Fire('OnKeyDown','Q')
 assert(binder.keyboard and T.nativeBindings['SHIFT-Q']=='CLICK StormUITrinket13:LeftButton'and savedBindingSet==2)
 assert(equipped.template=='SecureActionButtonTemplate'and equipped.attributes.type1=='item'and equipped.attributes.slot==13)
 focus=empty;T.shift=false
 binder:Fire('OnUpdate',.05);binder:Fire('OnKeyDown','R')
 assert(T.nativeBindings.R=='CLICK StormUITrinket14:LeftButton','an empty slot can be bound before equipping a trinket')
 T.nativeBindings.F='ASSISTTARGET'
 binder:Fire('OnKeyDown','F');binder:Fire('OnKeyDown','F')
 assert(T.nativeBindings.F=='ASSISTTARGET'and binder.message.text:find('ASSISTTARGET'))
 binder:Fire('OnKeyDown','ENTER')
 assert(T.nativeBindings.F==T.nativeBindings.R)
 T.nativeBindings.G='JUMP';binder:Fire('OnKeyDown','G')
 T.nativeBindings.G='SITSTAND';binder:Fire('OnKeyDown','ENTER')
 assert(T.nativeBindings.G=='SITSTAND','a stale confirmation cannot replace a changed binding')
 local halo
 for _,f in ipairs(T.frames)do if f:GetScript('OnMouseWheel')and f:IsShown()then halo=f end end
 T.nativeBindings['CTRL-MOUSEWHEELUP']='CAMERAZOOMIN'
 T.control=true;halo:Fire('OnMouseWheel',1);T.control=nil
 assert(T.nativeBindings['CTRL-MOUSEWHEELUP']=='CAMERAZOOMIN')
 binder:Fire('OnKeyDown','ENTER')
 assert(T.nativeBindings['CTRL-MOUSEWHEELUP']==T.nativeBindings.R)
 T.nativeBindings.ENTER='OPENCHAT'
 binder:Fire('OnKeyDown','ENTER')
 assert(T.nativeBindings.ENTER=='OPENCHAT')
 binder:Fire('OnKeyDown','SPACE');assert(T.nativeBindings.ENTER==T.nativeBindings.R)
 T.combat=true;binder:Fire('OnEvent','PLAYER_REGEN_DISABLED');T.combat=false
 assert(not binder:IsShown()and not binder.keyboard)
 assert(I.StartQuickBind()and frame:GetAlpha()==1)
 I.CancelQuickBind();T.advanceFrames(.2)
 assert(frame:GetAlpha()==.35,'ending Bind Mode resumes fading even without a trinket hover event')
 T.combat=true;driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
 S.trinketOocOpacity,S.size=100,48
 host.ApplySettings()
 assert(frame:GetAlpha()==1 and equipped:GetWidth()==54 and driver.events.PLAYER_REGEN_ENABLED,
  'turning fading off in combat restores alpha without applying protected layout changes')
 T.combat=false;driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
 assert(equipped:GetWidth()==48 and not driver.events.PLAYER_REGEN_DISABLED and not driver.events.PLAYER_REGEN_ENABLED)
 hooksecurefunc=originalHook
 T.E.Interface,T.E.ModuleEnabled,T.spells,T.nativeBindings=nil,nil,nil,nil
 S.trinkets,S.size,S.scale,S.vertical=false,size,scale,vertical
 host.ApplySettings()
end

-- A protected-only set sleeps until the runtime receives the regen event.
T.combat=true
assert(host.EquipMinimapSet('Raid')and host.queuedSet and T.inventory[13]==T.link(1300))
local notices=#T.messages
assert(R.EquipSet('Raid')and #T.messages==notices and not T.moves)
T.combat=false
host.ApplySettings();T.tick(3)
assert(host.queuedSet and not T.moves)
R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
T.tick(4)
assert(T.inventory[13]==T.link(1400)and T.bags[0][1]==T.link(1300))
assert(host.GetEquippedSet()=='Raid'and not host.queuedSet and not R.transaction and not T.held)
assert(ItemRackUser.Sets.Raid.equip[13]=='1400:0:0','legacy saved tables are read only')
assert(R.EquipSet('Raid'));T.tick(4)
assert(T.inventory[13]==T.link(1300),'selecting the worn set again restores the prior item')

-- Exact enchanted variants win even when the base ID is already equipped.
T.inventory[11]=T.link(1100,1)
T.inventory[12]=T.link(1200)
T.bags[0][2]=T.link(1100,2)
assert(R.SaveSet('Exact',{[11]=R.ItemID(T.link(1100,2))}))
assert(not R.IsSetEquipped('Exact')and R.EquipSet('Exact'))
T.tick(4)
assert(T.inventory[11]==T.link(1100,2)and R.IsSetEquipped('Exact'))
assert(R.SaveSet('Direct',{[11]=R.ItemID(1200),[12]=R.ItemID(T.link(1100,2))}))
T.bags[0][3]=T.link(1400);T.bags[0][4]=T.link(1400)
assert(R.EquipSet('Direct'));T.tick(4)
assert(T.inventory[11]==T.link(1200)and T.inventory[12]==T.link(1100,2),'ring swaps work with full bags')
local moves=T.moves
assert(not R.Equip({[12]=0})and T.moves==moves,'no empty bag space means no partial moves')
assert(not R.Equip({[11]=R.ItemID(1100),[13]=R.ItemID(9999)})and T.moves==moves,'missing set items fail preflight before any move')
T.externalCursor='spell'
assert(not R.Equip({[11]=R.ItemID(1100)})and T.moves==moves)
T.externalCursor=nil

-- An automatic rule is evaluated from native state and respects PvP exclusions.
saved.sets.Raid.noPvP=true
T.instance='arena';T.mounted=true
R.driver:Fire('OnEvent','PLAYER_MOUNT_DISPLAY_CHANGED')
T.tick(4);assert(T.inventory[13]==T.link(1300))
T.instance=nil;T.mounted=false
R.driver:Fire('OnEvent','PLAYER_MOUNT_DISPLAY_CHANGED');T.tick(3)
T.mounted=true
R.driver:Fire('OnEvent','PLAYER_MOUNT_DISPLAY_CHANGED');T.tick(4)
assert(T.inventory[13]==T.link(1400))

-- Slots use native click actions, with no native or addon key overridden.
T.nativeBindings={['ALT-Q']='ACTIONBUTTON1'}
T.otherBindings={['ALT-X']='CLICK ExternalButton:LeftButton'}
assert(not R.BindSlot(16,'ALT-Q')and not R.BindSlot(16,'ALT-X'))
assert(not R.BindSlot(16,'CTRL-R'))
assert(R.BindSlot(16,' alt-h ')and T.bindings['ALT-H']=='StormUIGearSlotBinding16')
assert(StormUIGearSlotBinding16.template=='SecureActionButtonTemplate')
assert(StormUIGearSlotBinding16.attributes.type=='item'and StormUIGearSlotBinding16.attributes.slot==16)
assert(R.BindSlot(13,'SHIFT-T')and StormUIGearSlotBinding13.attributes.slot==13)
assert(not R.BindSlot(17,'ALT-H')and not R.BindSet('Exact','ALT-H'))
T.nativeBindings['ALT-H']='ACTIONBUTTON2'
R.driver:Fire('OnEvent','UPDATE_BINDINGS')
assert(not T.bindings['ALT-H']and saved.slotKeys[16]=='ALT-H')
T.nativeBindings['ALT-H']=nil
R.driver:Fire('OnEvent','UPDATE_BINDINGS');T.tick(3)
assert(T.bindings['ALT-H'])

-- A floating slot uses the equipped item and opens the normal swap menu.
T.inventory[16]=T.link(1500)
T.bags[0][4]=T.link(1600)
assert(R.SetSlotButton(16,true)and not R.SetSlotButton(13,true))
local slot=assert(StormUIGearSlot16)
assert(slot:IsShown()and slot.attributes.type1=='item'and slot.attributes['shift-type1']=='')
slot:Fire('PostClick','RightButton')
assert(StormUIGearFlyout:IsShown())
T.shift=true
slot:Fire('OnDragStart')
assert(slot.nativeMoving and not StormUIGearFlyout:IsShown())
slot.centerX,slot.centerY=231,117
slot:Fire('OnDragStop')
assert(not slot.nativeMoving and saved.floatingSlots[16].x==131 and saved.floatingSlots[16].y==17)
assert(R.SetSlotButton(16,false)and not slot:IsShown())
assert(R.SetSlotButton(16,true)and slot.point[4]==131 and slot.point[5]==17)
T.shift=false

-- Custom typed rules fire on matching native transitions outside combat.
assert(R.SaveSet('Travel',{[16]=R.ItemID(1600)}))
assert(not R.SetCustomRule(nil,'lua','error("run")','Travel',true))
assert(not R.SetCustomRule(nil,'instance','invalid','Travel',true))
local savedRule,index=R.SetCustomRule(nil,'zone',' Dalaran ','Travel',true)
assert(savedRule and saved.customRules[index].value=='Dalaran')
T.combat=true;T.zone='Dalaran'
R.driver:Fire('OnEvent','ZONE_CHANGED_NEW_AREA');T.tick(3)
assert(T.inventory[16]==T.link(1500))
assert(not R.SetSlotButton(16,false)and not R.BindSlot(16,''))
T.combat=false;R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(4)
assert(T.inventory[16]==T.link(1600))
assert(R.Equip({[16]=R.ItemID(1500)}));T.tick(4)
R.driver:Fire('OnEvent','ZONE_CHANGED');T.tick(4)
assert(T.inventory[16]==T.link(1500),'an unchanged condition does not undo a manual swap')
T.zone='Elwynn Forest';R.driver:Fire('OnEvent','ZONE_CHANGED_NEW_AREA');T.tick(3)
T.zone='Dalaran';R.driver:Fire('OnEvent','ZONE_CHANGED_NEW_AREA');T.tick(4)
assert(T.inventory[16]==T.link(1600))
R.DeleteSet('Travel');assert(not saved.customRules[index])

-- Reset and disabling leave no frame updates, input bindings or events.
assert(R.BindSet('Direct','ALT-D')and T.bindings['ALT-D'])
assert(not R.BindSet('Exact','ALT-D'))
R.DeleteSet('Direct');assert(not T.bindings['ALT-D'])
S.enabled=false
assert(host.ApplySettings()and not R.active and not next(T.bindings))
assert(not slot:IsShown()and not next(R.driver.events)and not R.driver:GetScript('OnUpdate'))
assert(#loads==1)

-- A fresh runtime loads saved placement and keys without replaying migration.
local fresh=dofile('test-storm-gear-rack-fixture.lua')
StormUIGearRackDB=saved
ItemRackEvents={Different={Script='this is original addon data'}}
fresh.loadGearRack('Runtime',stage);fresh.loadGearRack('Flyout',stage)
local reload=fresh.E.GearRackRuntime
assert(reload.SetActive(true))
assert(fresh.bindings['ALT-H']=='StormUIGearSlotBinding16')
assert(StormUIGearSlot16:IsShown()and StormUIGearSlot16.point[4]==131)
assert(not reload.Data().legacyScripts.Different)
assert(reload.BindSlot(16,'')and not fresh.bindings['ALT-H'])

do
 local T=dofile('test-storm-gear-rack-fixture.lua')
 local settings={enabled=true}
 T.E.Settings=function()return settings end
 T.E.CPA.RegisterModule=function()end
 T.E.ResourceChoiceMenu=function(_,entries,_,choose)T.menu={entries=entries,choose=choose}end
 dofile('epoch-mods-gear-rack.lua')
 dofile('epoch-mods-minimap.lua')
 T.loadGearRack('Runtime',stage);T.loadGearRack('Flyout',stage)
 local host,R=T.E.GearRack,T.E.GearRackRuntime
 host.ApplySettings()
 T.items={
  [2100]={'Sword','INVTYPE_WEAPON'},[2101]={'Axe','INVTYPE_WEAPON'},
  [2102]={'Shield','INVTYPE_SHIELD'},[2103]={'Buckler','INVTYPE_SHIELD'},
  [2104]={'Bow','INVTYPE_RANGED'},[2105]={'Gun','INVTYPE_RANGEDRIGHT'},
  [2106]={'Arrows','INVTYPE_AMMO'},[2107]={'Bullets','INVTYPE_AMMO'},
  [2108]={'Hat','INVTYPE_HEAD'},[2109]={'Helm','INVTYPE_HEAD'},
 }
 T.slotCount=6
 T.inventory[16],T.inventory[17],T.inventory[18]=T.link(2100),T.link(2102),T.link(2104)
 T.inventory[0],T.inventory[1]=T.link(2106),T.link(2108)
 T.bags[0]={T.link(2101,2),T.link(2103),T.link(2105),T.link(2107),T.link(2109),T.link(2106)}
 T.enforceWeaponRecovery=true
 local function regen()
  T.combat=false
  R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
  T.tick(10)
 end
 local function selectMenu(value)
  T.E.OpenQuickMenu(UIParent,true)
  for _,item in ipairs(T.menu.entries)do
   if item.value==value then T.menu.choose(item.value);return item.label end
  end
 end
 local function bind(key)
  assert(T.bindings[key])
  _G[T.bindings[key]]:Fire('PreClick')
 end
 local loadout={[0]=2107,[1]=2109,[16]=T.link(2101,2),[17]=2103,[18]=2105}
 assert(R.SaveSet('Raid',loadout)and R.BindSet('Raid','ALT-R'))
 assert(R.SaveSet('Travel',{[1]=2108,[16]=2100}))
 assert(R.SaveSet('Only helm',{[1]=2109})and R.BindSet('Only helm','ALT-H'))
 assert(R.SaveSet('Ammo clear',{[0]=0}))
 assert(R.SaveSet('Invalid source',{[16]=2108}))
 local data=R.Data()
 data.options.EquipToggle=true
 data.rules.mounted={set='Travel',enabled=true}

 T.combat=true
 assert(selectMenu('gear:Raid')=='Raid' and host.queuedSet.name=='Raid')
 assert(T.inventory[16]==T.link(2101,2)and T.inventory[1]==T.link(2108))
 local messages=#T.messages
 local firstMoves=T.moves
 bind('ALT-R')
 assert(selectMenu('gear:Raid')=='Raid (queued)'and #T.messages==messages and T.moves==firstMoves)
 assert(T.messages[messages]=='Raid queued until combat ends.')
 T.tick(85)
 assert(T.inventory[17]==T.link(2103)and T.inventory[18]==T.link(2105))
 assert(T.inventory[0]==T.link(2107)and T.bags[0][4]==T.link(2107)and T.bags[0][6]==T.link(2106))
 assert(T.inventory[1]==T.link(2108)and not R.current and not R.transaction and not R.driver:GetScript('OnUpdate'))
 T.mounted=true
 R.driver:Fire('OnEvent','PLAYER_MOUNT_DISPLAY_CHANGED');T.tick(4)
 assert(not R.EquipSet('Travel',true)and T.inventory[16]==T.link(2101,2))
 regen()
 R.driver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED',1);T.tick(5)
 assert(T.inventory[1]==T.link(2109)and R.current=='Raid'and not host.queuedSet and not T.held)
 assert(T.inventory[16]==T.link(2101,2),'a rule that became true during combat yields to the manual set')
 bind('ALT-R');T.tick(12)
 assert(T.inventory[1]==T.link(2108)and T.inventory[16]==T.link(2100)and T.inventory[17]==T.link(2102)
  and T.inventory[18]==T.link(2104)and T.inventory[0]==T.link(2106),'toggle restores gear from before both phases')
 T.tick(35)

 -- Replace an in-flight mixed set with a protected-only set using another entry point.
 assert(R.SaveSet('Other',{[1]=2108,[16]=T.link(2101,2),[18]=2105}))
 T.combat=true
 T.weaponRecoveryUntil=0
 selectMenu('gear:Other')
 assert(T.inventory[16]==T.link(2101,2))
 bind('ALT-H')
 T.tick(60)
 assert(host.queuedSet.name=='Only helm'and T.inventory[18]==T.link(2104))
 regen()
 assert(T.inventory[1]==T.link(2109)and R.current=='Only helm'and not host.queuedSet)
 local moves=T.moves
 regen()
 assert(T.moves==moves)

 -- Ammo can be cleared in a full inventory without changing either carried stack.
 T.combat=true
 selectMenu('gear:Ammo clear');T.tick(5)
 assert(not T.inventory[0]and T.bags[0][6]==T.link(2106)and not host.queuedSet and not T.held)
 T.inventory[1],T.bags[0][5]=T.bags[0][5],T.inventory[1]
 assert(R.EquipSet('Invalid source'));T.tick(5)
 assert(T.inventory[16]==T.link(2101,2)and not T.held)
 selectMenu('gearCancel')
 regen()
 assert(T.inventory[1]==T.link(2108)and not host.queuedSet)

 -- A stale, canceled, or blocked request never moves protected slots later.
 T.combat=true
 bind('ALT-H')
 R.DeleteSet('Only helm')
 assert(not host.queuedSet)
 assert(R.SaveSet('Only helm',{[1]=2109})and R.EquipSet('Only helm'))
 assert(R.SaveSet('Only helm',{[1]=2108})and not host.queuedSet)
 assert(R.SaveSet('Only helm',{[1]=2109})and R.EquipSet('Only helm'))
 settings={enabled=true}
 regen()
 assert(T.inventory[1]==T.link(2108)and not host.queuedSet)
 T.E.Profiles={activeName='First'}
 T.combat=true
 assert(R.EquipSet('Only helm'))
 T.E.Profiles.activeName='Second'
 regen()
 assert(T.inventory[1]==T.link(2108)and not host.queuedSet,'a named profile change can reuse the settings table')
 T.combat,T.externalCursor=true,'spell'
 local before=T.moves
 assert(R.EquipSet('Only helm'))
 regen()
 assert(T.moves==before and T.externalCursor=='spell'and host.queuedSet)
 assert(T.messages[#T.messages]=='Clear the cursor before swapping equipment. Only helm is still queued.')
 T.externalCursor=nil
 R.driver:Fire('OnEvent','CURSOR_UPDATE');T.tick(5)
 assert(T.inventory[1]==T.link(2109)and not host.queuedSet)
 assert(R.EquipSet('Only helm'));T.tick(5)
 assert(T.inventory[1]==T.link(2108))
 T.combat,T.dead=true,true
 assert(R.EquipSet('Only helm'))
 before=T.moves
 regen()
 assert(T.moves==before and host.queuedSet and T.messages[#T.messages]=='You cannot swap equipment while dead. Only helm is still queued.')
 T.dead=false
 R.driver:Fire('OnEvent','PLAYER_ALIVE');T.tick(5)
 assert(T.inventory[1]==T.link(2109)and not host.queuedSet)
 assert(R.EquipSet('Only helm'));T.tick(5)
 assert(T.inventory[1]==T.link(2108))

 -- Entering combat mid-swap pauses the original manual request before its next slot.
 T.inventory[2],T.bags[0][1]=T.link(2112),T.link(2113)
 T.items[2112],T.items[2113]={'Necklace','INVTYPE_NECK'},{'Pendant','INVTYPE_NECK'}
 assert(R.SaveSet('Armor',{[1]=2109,[2]=2113}))
 assert(R.EquipSet('Armor')and T.inventory[1]==T.link(2109))
 T.combat=true
 R.driver:Fire('OnEvent','PLAYER_REGEN_DISABLED');T.tick(5)
 assert(T.inventory[2]==T.link(2112)and host.queuedSet.name=='Armor')
 regen()
 assert(T.inventory[2]==T.link(2113)and not host.queuedSet)
 assert(R.EquipSet('Armor'));T.tick(7)
 assert(T.inventory[1]==T.link(2108)and T.inventory[2]==T.link(2112))

 -- Missing ammo defers that selection without blocking a valid two-handed swap.
 T.slotCount=8
 T.items[2114]={'Staff','INVTYPE_2HWEAPON'}
 T.bags[0][7]=T.link(2114)
 assert(R.SaveSet('Two hands',{[0]=9999,[1]=2109,[16]=2114,[17]=0}))
 T.combat=true
 assert(R.EquipSet('Two hands'));T.tick(10)
 assert(T.inventory[16]==T.link(2114)and not T.inventory[17]and T.bags[0][8]==T.link(2102))
 assert(T.inventory[1]==T.link(2108)and host.queuedSet.name=='Two hands')
 regen()
 assert(T.inventory[1]==T.link(2108)and not host.queuedSet and T.messages[#T.messages]=='A saved item is missing or locked.')
end
do
 local T=dofile('test-storm-gear-rack-fixture.lua')
 local settings={enabled=true}
 T.E.Settings=function()return settings end
 T.E.CPA.RegisterModule=function()end
 local icon,name
 T.E.SetGearRackMinimapIcon=function(set,texture)name,icon=set,texture end
 dofile('epoch-mods-gear-rack.lua')
 T.loadGearRack('Runtime',stage)
 local host,R=T.E.GearRack,T.E.GearRackRuntime
 host.ApplySettings()
 T.items={
  [2200]={'Old hat','INVTYPE_HEAD'},[2201]={'New hat','INVTYPE_HEAD'},
  [2202]={'Old necklace','INVTYPE_NECK'},[2203]={'New necklace','INVTYPE_NECK'},
 }
 T.inventory[1],T.inventory[2]=T.link(2200),T.link(2202)
 T.bags[0]={T.link(2201),T.link(2203)}
 assert(R.SaveSet('Old gear',{[1]=2200,[2]=2202},'old icon'))
 assert(R.SaveSet('New gear',{[1]=2201,[2]=2203},'new icon')and name=='Old gear')
 R.Data().options.EquipToggle=true
 T.combat=true
 assert(R.EquipSet('New gear')and host.queuedSet and name=='Old gear')
 T.combat=false
 R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
 local pickup=PickupInventoryItem
 PickupInventoryItem=function(slot)
  pickup(slot)
  if slot==2 and T.inventory[2]==T.link(2203)then
   T.inventory[2]=(T.inventory[2]:gsub(':0:80|h',':42:80|h'))
  end
 end
 T.tick(1)
 assert(T.inventory[1]==T.link(2201)and R.transaction)
 -- An inventory update can move a source after the initial plan was built.
 T.bags[0][2],T.bags[0][3]=nil,T.bags[0][2]
 assert(R.EquipSet('New gear')and R.EquipSet('New gear')and #T.messages==1)
 T.tick(8)
 assert(R.BaseID(R.GetID(2))==2203 and R.GetID(2)~=R.ItemID(T.link(2203)),
  'fixture reports the equipped item with a different link')
 assert(name=='New gear'and icon=='new icon'and R.current=='New gear'and not host.queuedSet and not R.transaction
  and not T.held and #T.messages==1,'settled live equipment commits the queued set and updates the icon')
 assert(R.EquipSet('New gear'));T.tick(8)
 assert(T.inventory[1]==T.link(2200)and T.inventory[2]==T.link(2202)and name=='Old gear',
  'the corrected confirmation retains both original items for undo')
end
do
 local T=dofile('test-storm-gear-rack-fixture.lua')
 T.loadGearRack('Runtime',stage)
 local R=T.E.GearRackRuntime
 T.items={
  [2300]={'Sword','INVTYPE_WEAPON'},[2301]={'Dagger','INVTYPE_WEAPONOFFHAND'},
  [2302]={'Greatsword','INVTYPE_2HWEAPON'},[2303]={'Shield','INVTYPE_SHIELD'},
  [2304]={'Tome','INVTYPE_HOLDABLE'},[2305]={'Class shield','INVTYPE_SHIELD'},
  [2306]={'Main-hand sword','INVTYPE_WEAPONMAINHAND'},[2307]={'Spare shield','INVTYPE_SHIELD'},
 }
 T.bags[0]={T.link(2300),T.link(2301),T.link(2302),T.link(2303),T.link(2304),
  T.link(2305,2),T.link(2303),T.link(2306),T.link(2307)}
 T.slotCount=9
 local level=39
 function UnitClass()return 'Paladin','PALADIN'end
 function UnitLevel()return level end
 local itemInfo=GetItemInfo
 GetItemInfo=function(item)
  if type(item)=='string'and item:match('^item:2304:')then return end
  local name,link,quality,_,_,_,_,_,where,icon=itemInfo(item)
  return name,link,quality,nil,item==2304 and 40 or 0,nil,nil,nil,where,icon
 end
 C_PlayerInfo={CanUseItem=function(id)
  assert(T.items[id],'class eligibility receives the base item ID')
  return id==2305 and 0 or 1
 end}
 local function choices(slot)
  local byID={}
  for _,entry in ipairs(R.Choices(slot,false,false))do byID[R.BaseID(entry.id)]=entry end
  return byID
 end
 local offhand=choices(17)
 assert(offhand[2303]and not offhand[2300]and not offhand[2301]and not offhand[2305],
  'class fallback keeps shields and excludes unusable off-hand items')
 assert(not offhand[2304],'level requirements survive the base-item metadata fallback')
 local mainHand=choices(16)
 assert(mainHand[2300]and mainHand[2302]and mainHand[2306]and not mainHand[2301],
  'main-hand eligibility is independent of dual wielding')
 function CanDualWield()return 1 end
 offhand=choices(17)
 assert(offhand[2300]and offhand[2301]and not offhand[2302],'dual wield allows one-handed weapons')
 function IsSpellKnown(id)return id==46917 end
 assert(choices(17)[2302],'Titan Grip falls back to its learned spell')
 function CanTitanGrip()return 0 end
 level=40
 offhand=choices(17)
 assert(offhand[2304]and not offhand[2302],'exact required level is eligible and the native Titan Grip result takes priority')

 local locations={
  [10]={1,0,1,7,0},[20]={1,0,1,4,0},[30]={1,1,1,9,0},[40]={0,0,1,9,0},
  [50]={1,0,0,9,0},[60]={1,0,1,9,5},[70]={1,0,1,2,0},[80]={1,0,1,6,0},
 }
 function GetInventoryItemsForSlot(slot,items)
  assert(slot==17)
  for key in pairs(locations)do items[key]=true end
  items[-1],items.metadata=true,true
 end
 assert(choices(17)[2307],'one missing native API leaves the carried-bag scan available')
 function EquipmentManager_UnpackLocation(location)return unpack(assert(locations[location]))end
 function GetContainerNumSlots()error('native eligibility does not scan all carried slots')end
 T.locked='0:2'
 offhand=choices(17)
 assert(offhand[2303].index==7 and not offhand[2301]and not offhand[2305]and not offhand[2307],
  'native choices keep the first eligible carried location and exclude locked, bank, non-player, and unusable items')
end
do
 local T=dofile('test-storm-gear-rack-fixture.lua')
 local settings={enabled=true}
 T.E.Settings=function()return settings end
 T.E.CPA.RegisterModule=function()end
 local hooks={}
 ContainerFrame_Update=function()end
 ContainerFrame_OnShow=function()end
 function hooksecurefunc(owner,key,fn)
  if type(owner)=='string'then hooks[owner]=key;return end
  local before=owner[key]
  owner[key]=function(...)local ok=before(...);fn(...);return ok end
 end
 local bag=CreateFrame('Frame','ContainerFrame1',UIParent)
 bag:SetID(0);bag.size=1
 local button=CreateFrame('Button','ContainerFrame1Item1',bag)
 button:SetID(1)
 local tooltip=CreateFrame('GameTooltip','GameTooltip',UIParent)
 function tooltip:GetOwner()return button end
 function tooltip:SetBagItem()
  self.lines={}
  self:Fire('OnTooltipCleared')
 end
 function tooltip:AddLine(text)self.lines[#self.lines+1]=text end
 dofile('epoch-mods-gear-rack.lua')
 T.loadGearRack('Runtime',stage)
 local host,R=T.E.GearRack,T.E.GearRackRuntime
 local oldPortrait=SetPortraitToTexture
 function SetPortraitToTexture(icon,art)icon:SetTexture(art);icon.round=true end
 local gear={
  [3000]={50,'INVTYPE_FINGER'},[3001]={42,'INVTYPE_FINGER'},[3002]={50,'INVTYPE_FINGER'},
  [3003]={60,'INVTYPE_FINGER'},[3004]={39,'INVTYPE_FINGER'},[3100]={48,'INVTYPE_WEAPONMAINHAND'},
  [3101]={23,'INVTYPE_WEAPON'},[3102]={25,'INVTYPE_WEAPONOFFHAND'},
  [3103]={10,'INVTYPE_2HWEAPON',subclass='Stäbe'},[3104]={10,'INVTYPE_2HWEAPON'},
  [3105]={10,'INVTYPE_2HWEAPON',classID=2,subclassID=20},
  [3106]={10,'INVTYPE_2HWEAPON',classID=2,subclassID=10},
  [3200]={50,'INVTYPE_HAND'},[3201]={32,'INVTYPE_HAND'},[3202]={40,'INVTYPE_HAND',price=0},
  [3203]={40,'INVTYPE_HAND',quality=7},[3204]={31,'INVTYPE_HAND'},[3205]={20,'INVTYPE_HAND'},
  [3300]={40,'INVTYPE_HEAD'},[3301]={12,'INVTYPE_HEAD'},[3302]={15,'INVTYPE_HAND',baseOnly=true},
  [6256]={1,'INVTYPE_2HWEAPON',subclass='Angelruten'},[7005]={4,'INVTYPE_WEAPON'},
  [9527]={46,'INVTYPE_2HWEAPON',name='Spellshifter Rod',subclass='Staves',quality=2,price=21613},
  [12225]={15,'INVTYPE_2HWEAPON',subclass='Angelruten'},[40893]={4,'INVTYPE_WEAPON'},
 }
 local uncached={[3205]=true,[3300]=true}
 function GetItemInfo(link)
  local id=R.BaseID(link)
  local info=gear[id]
  if not info or uncached[id]or (info.baseOnly and type(link)~='number')then return end
  return info.name or 'Gear','item:'..id,info.quality or 3,info[1],nil,nil,info.subclass,nil,info[2],nil,
   info.price or 100,info.classID,info.subclassID
 end
 T.bags[0][1]=T.link(3004)
 host.ApplySettings()
 local markerDriver
 for _,frame in ipairs(T.frames)do if frame.events.GET_ITEM_INFO_RECEIVED then markerDriver=frame end end
 assert(markerDriver and markerDriver.events.BAG_UPDATE)
 local function badgeShown()
  for _,f in ipairs(T.frames)do
   if f.parent and f.parent.parent==button and type(f.texture)=='string'and f.texture:find('Coin_01',1,true)then
    assert(f.round and f.parent.point[1]=='TOPRIGHT'and f.parent.point[4]==-2)
    return f.parent:IsShown()
   end
  end
  return false
 end
 local function marked(id)
  T.bags[0][1]=id and T.link(id,2)
  hooks.ContainerFrame_Update(bag)
  return badgeShown()
 end
 local function reason(text)
  tooltip:SetBagItem(0,1)
  assert(#tooltip.lines==1 and tooltip.lines[1]:find(text,1,true),tooltip.lines[1])
 end
 T.E.Bags={QoL={}}
 dofile('epoch-mods-bag-runtime.lua')
 local function spare()
  return T.E.Bags.QoL.StorageFilter('#spare')(0,1)
 end
 assert(not marked(3004))
 R.SaveSet('Raid',{[11]=3000})
 assert(marked(3004)and marked(3002)and marked(3003),'all levels outside sets should be marked')
 assert(spare());reason('Outside saved sets')
 R.SaveSet('Hidden',{[11]=3004})
 R.Data().sets.Hidden.hidden=true
 assert(not marked(3004),'an enchant must not make saved gear a sale candidate')
 assert(not spare());reason('Used by Hidden')
 uncached[6256]=true
 assert(marked(9527),'a known staff subclass and vendor value suffice without cached fishing-pole data')
 assert(spare());reason('Outside saved sets')
 GetContainerItemQuestInfo=function()return true end
 assert(not marked(9527)and not spare());reason('Protected quest item')
 GetContainerItemQuestInfo=nil
 uncached[6256]=nil
 R.SaveSet('Feral',{[7]=9624})
 T.bags[0][1]='item:9624:123:0:0:0:0:0:782:46'
 hooks.ContainerFrame_Update(bag)
 assert(not badgeShown())
 assert(not spare());reason('Used by Feral')
 local saved,key=host.BagSetIndex()
 assert(saved[key(T.bags[0][1])]=='Feral'and not saved[key('item:9624:0:0:0:0:0:-14:782')])
 T.bags[0][1]=T.link(3004)
 hooks.ContainerFrame_Update(bag)
 assert(not badgeShown(),'hidden sets protect exact items')
 reason('Used by Hidden')
 R.DeleteSet('Hidden')
 assert(badgeShown()and spare(),'delete refreshes the existing slot without reopening bags')
 local ring='item:3004:0:0:0:0:0:0:811:46'
 R.SaveSet('Feral',{[11]=ring,[12]=0})
 R.SaveSet('Tank',{[11]=ring})
 T.bags[0][1]=ring
 hooks.ContainerFrame_Update(bag)
 assert(not badgeShown()and not spare()and host.BagSetName(ring)=='Feral')
 reason('Used by Feral and Tank')
 local duplicate='item:3004:0:0:0:0:0:0:812:46'
 T.bags[0][1]=duplicate
 T.bags[0][2]=ring
 hooks.ContainerFrame_Update(bag)
 assert(badgeShown()and spare(),'a duplicate ring is spare when the saved instance is in another slot')
 reason('Outside saved sets')
 local setFilter=T.E.Bags.QoL.StorageFilter('#set')
 assert(not setFilter(0,1)and setFilter(0,2),'set search agrees with the exact copy used by the two outfits')
 assert(host.BagSetName(duplicate,0,1)==nil and host.BagSetName(ring,0,2)=='Feral')
 T.combat=true
 assert(R.EquipSet('Tank')and R.queuedSet.name=='Tank')
 assert(spare()and badgeShown(),'queuing a swap does not reserve another copy')
 reason('Outside saved sets')
 R.CancelQueuedSet();T.combat=false
 T.bags[0][1],T.bags[0][2],T.bags[0][3]=T.link(3004),T.link(3004),T.link(3004)
 R.SaveSet('Feral',{[11]=3004});R.SaveSet('Tank',{[11]=3004})
 assert(setFilter(0,1)and not setFilter(0,2)and not setFilter(0,3),'two sets can share the same physical ring')
 reason('Set copy for Feral and Tank')
 R.SaveSet('Tank',{[11]=3004,[12]=3004})
 assert(setFilter(0,1)and setFilter(0,2)and not setFilter(0,3),'two ring slots reserve two copies')
 T.inventory[11]=T.link(3004)
 markerDriver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED',11)
 assert(setFilter(0,1)and not setFilter(0,2),'a matching worn ring satisfies one slot in each set')
 T.inventory[11]=nil
 T.bags[0][2]=T.link(3004,82)
 R.SaveSet('Feral',{[11]=T.link(3004,82)})
 R.SaveSet('Tank',{[11]=3004,[12]=T.link(3004,82)})
 assert(host.BagSetName(T.bags[0][1],0,1)=='Tank'and host.BagSetName(T.bags[0][2],0,2)=='Feral'and not setFilter(0,3))
 T.bags[0][3]=nil
 T.bags[-1]={ring}
 R.SaveSet('Feral',{[11]=ring});R.DeleteSet('Tank')
 assert(host.BagSetName(ring,-1,1)=='Feral'and not setFilter(0,1)and not setFilter(0,2),'an exact bank copy beats a carried fallback')
 T.bags[-1]=nil;markerDriver:Fire('OnEvent','BANKFRAME_CLOSED')
 assert(setFilter(0,1)and not setFilter(0,2),'unavailable bank contents do not leave stale set assignments')
 T.bags[0][2]=nil
 R.DeleteSet('Tank');R.DeleteSet('Feral')
 assert(marked(3004)and not marked(nil),'clear the marker on slot reuse')
 GetContainerItemQuestInfo=function()return true end
 assert(not marked(3004))
 GetContainerItemQuestInfo=nil
 R.SaveSet('Weapons',{[16]=3100})
 assert(marked(3101)and not marked(7005)and not marked(3100))
 assert(not marked(40893)and not spare());reason('Protected profession tool')
 assert(not marked(12225));reason('Protected profession tool')
 uncached[6256]=true
 R.SaveSet('Weapons',{[16]=3100})
 assert(not badgeShown(),'an uncached localized fishing subclass cannot expose a pole to the badge')
 assert(not spare());reason('Checking equipment')
 assert(not marked(3104),'missing two-handed subclass data cannot produce a badge')
 assert(not marked(3105));reason('Protected profession tool')
 assert(marked(3106)and spare());reason('Outside saved sets')
 GetItemSubClassInfo=function(classID,subclassID)
  assert(classID==2 and subclassID==20)
  return 'Angelruten'
 end
 assert(not marked(12225));reason('Protected profession tool')
 assert(marked(3103));reason('Outside saved sets')
 GetItemSubClassInfo=nil
 assert(not marked(3103),'unknown localized subclasses stay unbadged until the reference loads')
 uncached[6256]=nil
 markerDriver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',6256,true)
 T.advanceFrames(.1)
 assert(badgeShown(),'loading the localized subclass reference repaints the existing slot')
 reason('Outside saved sets')
 assert(not marked(12225));reason('Protected profession tool')
 R.SaveSet('Uncached helmet',{[1]=3300})
 assert(marked(3301),'unrelated uncached items do not suppress badges')
 T.inventory[10]=T.link(3200)
 markerDriver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED',10)
 assert(marked(3201)and marked(3200),'equipped gear is not a saved set')
 assert(not marked(3202)and not spare());reason('no vendor value')
 assert(not marked(3203));reason('High-rarity gear')
 assert(marked(3302),'bag links can fall back to base-item metadata')
 R.SaveSet('Gloves',{[10]=T.link(3302,2)})
 assert(not badgeShown()and not spare(),'save immediately removes the badge and spare result')
 assert(tooltip.lines[1]:find('Used by Gloves',1,true),'saving also refreshes an open tooltip')
 R.DeleteSet('Gloves')
 assert(badgeShown(),'deleting the set restores it')
 assert(not marked(3205)and not spare());reason('Checking equipment')
 uncached[3205]=nil
 markerDriver:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',3205,true)
 T.advanceFrames(.1)
 assert(badgeShown(),'loading the candidate repaints the existing button')
 T.bags[0][1]=T.link(3202)
 markerDriver:Fire('OnEvent','BAG_UPDATE',0)
 assert(not badgeShown(),'bag changes clear badges without a native update hook')
 T.bags[0][1]=T.link(3201)
 hooks.ContainerFrame_OnShow(bag)
 assert(badgeShown(),'opening the bag paints the current slot')
 T.inventory[10]=T.link(3204)
 markerDriver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED',10)
 assert(badgeShown(),'changing worn items leaves saved sets unchanged')
 assert(not T.moves,'badges never move or sell items')
 SetPortraitToTexture=oldPortrait
 settings.bagDowngrades=false;host.ApplySettings()
 assert(not marked(3004)and spare(),'the badge setting only hides the badge')
 assert(markerDriver.events.BAG_UPDATE and not markerDriver.events.GET_ITEM_INFO_RECEIVED,
  'slot-aware set searches stay current even with gold badges off')
 settings.enabled=false;host.ApplySettings()
 assert(not markerDriver.events.BAG_UPDATE and not markerDriver.events.BANKFRAME_OPENED)
end
print('Storm UI Gear Rack migration, swaps, bindings, layout, eligibility, and bag badges passed')

local T={frames={},inventory={},bags={[0]={}},items={},messages={},bindings={},clock=10,slotCount=4}
local F={}
function F:GetName()return self.name end
function F:SetID(id)self.id=id end
function F:GetID()return self.id end
function F:SetParent(parent)self.parent=parent end
function F:GetParent()return self.parent end
function F:SetSize(w,h)self.width,self.height=w,h end
function F:SetWidth(w)self.width=w end
function F:SetHeight(h)self.height=h end
function F:GetWidth()return self.width or 1280 end
function F:GetHeight()return self.height or 720 end
function F:SetScale(v)self.scale=v end
function F:GetEffectiveScale()return self.scale or 1 end
function F:SetAlpha(v)self.alpha=v end
function F:GetAlpha()return self.alpha or 1 end
function F:SetPoint(...)self.point={...}end
function F:ClearAllPoints()self.point=nil end
function F:SetText(text)self.text=text end
function F:GetText()return self.text or''end
function F:SetFont()return true end
function F:GetFontString()self.caption=self.caption or self:CreateFontString();return self.caption end
function F:SetChecked(value)self.checked=value end
function F:GetChecked()return self.checked end
function F:SetAttribute(key,value)self.attributes[key]=value end
function F:SetTexture(texture)self.texture=texture end
function F:SetDrawLayer(layer)self.layer=layer end
function F:SetVertexColor(...)self.color={...}end
function F:SetGradientAlpha(...)self.gradient={...}end
function F:SetBlendMode(mode)self.blend=mode end
function F:SetBackdrop(config)self.backdrop=config end
function F:SetBackdropBorderColor(...)self.borderColor={...}end
function F:EnableKeyboard(enabled)self.keyboard=enabled end
function F:GetNormalTexture()return self.normalTexture end
function F:SetNormalTexture(texture)self.normalTexture=self.normalTexture or self:CreateTexture();self.normalTexture:SetTexture(texture)end
function F:GetFrameLevel()return 2 end
function F:GetFrameStrata()return 'MEDIUM'end
function F:GetCenter()return self.centerX or 100,self.centerY or 100 end
function F:StartMoving()self.nativeMoving=true end
function F:StopMovingOrSizing()self.nativeMoving=nil end
function F:IsShown()return self.shown end
function F:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function F:IsMouseOver()return not not self.hovered end
function F:RegisterEvent(event)self.events[event]=true end
function F:UnregisterEvent(event)self.events[event]=nil end
function F:UnregisterAllEvents()self.events={}end
function F:GetScript(event)return self.scripts[event]end
function F:SetScript(event,callback)self.scripts[event]=callback end
function F:HookScript(event,callback)
 local old=self:GetScript(event)
 self:SetScript(event,function(...)if old then old(...)end;callback(...)end)
end
function F:Fire(event,...)if self.scripts[event]then return self.scripts[event](self,...)end end
function F:Show()if not self.shown then self.shown=true;self:Fire('OnShow')end end
function F:Hide()if self.shown then self.shown=false;self:Fire('OnHide')end end
function F:Enable()self.enabled=true end
function F:Disable()self.enabled=false end
for _,key in ipairs({'SetAllPoints','SetJustifyH','RegisterForClicks','RegisterForDrag','SetBackdropColor',
 'EnableMouse','EnableMouseWheel','SetClampedToScreen','SetFrameStrata','SetHighlightTexture','SetTexCoord','SetTextColor',
 'SetMaxLetters','SetMovable','SetFrameLevel','SetPushedTexture','SetDesaturated','LockHighlight',
 'UnlockHighlight','ClearFocus'})do F[key]=function()end end
function CreateFrame(kind,name,parent,template)
 local frame=setmetatable({kind=kind,name=name,parent=parent,template=template,shown=true,events={},scripts={},attributes={}},{__index=F})
 if name then _G[name]=frame end
 T.frames[#T.frames+1]=frame
 return frame
end
function F:CreateTexture()return CreateFrame('Texture',nil,self)end
function F:CreateFontString()return CreateFrame('FontString',nil,self)end
UIParent=CreateFrame('Frame','UIParent')
NUM_BAG_SLOTS=4
ItemRackUser=nil
ItemRackSettings=nil
ItemRackEvents=nil
StormUIGearRackDB=nil
EpochModsStormscion={
 Print=function(text)T.messages[#T.messages+1]=text end,
}
UIMenus=nil;UISpecialFrames={}
dofile('cpa-common.lua')
T.E=EpochModsStormscion
function GetTime()return T.clock end
function GetContainerNumSlots(bag)return T.bags[bag]and T.slotCount or 0 end
function GetContainerNumFreeSlots(bag)return T.slotCount,T.specialBag==bag and 2 or 0 end
function GetContainerItemLink(bag,index)return T.bags[bag][index]end
function GetContainerItemInfo(bag,index)return nil,T.bags[bag][index]and 1 or 0,T.locked==bag..':'..index end
function GetInventoryItemLink(_,slot)return T.inventory[slot]end
function GetInventoryItemTexture(_,slot)return T.inventory[slot]and'icon' end
function GetInventoryItemCooldown()return 0,0,1 end
function CooldownFrame_SetTimer()end
function InCombatLockdown()return not not T.combat end
function IsAltKeyDown()return T.alt end
function IsControlKeyDown()return T.control end
function IsShiftKeyDown()return T.shift end
function IsMounted()return T.mounted end
function IsInInstance()return T.instance~=nil,T.instance end
function GetZoneText()return T.zone end
function GetSubZoneText()return T.subzone end
function GetActiveTalentGroup()return T.talentGroup end
function GetShapeshiftForm()return T.form end
function UnitAura(_,name)return T.buff==name and name or nil end
function UnitIsDeadOrGhost()return T.dead end
function UnitAffectingCombat()return T.combat end
function SpellIsTargeting()return T.targeting end
function GetSpellInfo(id)return T.spellNames and T.spellNames[id]end
function GetBindingAction(key,checkOverride)
 if checkOverride then
  if T.bindings[key]then return 'CLICK '..T.bindings[key]..':LeftButton'end
  if T.otherBindings and T.otherBindings[key]then return T.otherBindings[key]end
 end
 return T.nativeBindings and T.nativeBindings[key]or ''
end
function SetOverrideBindingClick(_,_,key,name)T.bindings[key]=name end
function ClearOverrideBindings()T.bindings={}end
function GetCursorInfo()return T.held and'item'or T.externalCursor end
function ClearCursor()
 if T.held and T.ammoOrigin then
  local origin=T.ammoOrigin
  T.bags[origin.bag][origin.slot]=T.held
 end
 T.held,T.ammoOrigin=nil,nil
end
function IsInventoryItemLocked(slot)return T.locked==slot end
function PickupInventoryItem(slot)
 assert(not T.combat or slot==0 or slot==16 or slot==17 or slot==18,'protected equipment slot touched in combat')
 T.moves=(T.moves or 0)+1
 if slot==0 then T.inventory[0]=T.held;return end
 if T.combat and T.held and T.enforceWeaponRecovery then
  assert(T.clock>=(T.weaponRecoveryUntil or 0),'weapon equipped during native weapon recovery')
  T.weaponRecoveryUntil=T.clock+1.5
 end
 T.held,T.inventory[slot]=T.inventory[slot],T.held
end
function PickupContainerItem(bag,slot)
 T.moves=(T.moves or 0)+1
 local item=T.bags[bag][slot]
 local info=item and T.items[tonumber(item:match('item:(%d+)'))]
 if info and info[2]=='INVTYPE_AMMO'then T.ammoOrigin={bag=bag,slot=slot}end
 T.held,T.bags[bag][slot]=T.bags[bag][slot],T.held
end
function GetItemInfo(item)
 local id=tonumber(tostring(item):match('%d+'))
 local data=T.items[id]
 if data then return data[1],'item:'..tostring(id),data[3]or 2,nil,nil,nil,nil,nil,data[2],'icon'..id end
end
function GetItemSpell(id)return T.spells and T.spells[id]end
function GetItemCooldown(id)if T.cooling==id then return 5,50,1 end;return 0,0,1 end
function CooldownFrame_SetTimer()end
function T.link(id,enchant)
 return ('|cff00ff00|Hitem:%d:%d:0:0:0:0:0:0:80|h[item]|h|r'):format(id,enchant or 0)
end
function T.tick(n)
 local root=T.E.GearRackRuntime.driver
 for _=1,n or 1 do T.clock=T.clock+.05;root:Fire('OnUpdate',.05)end
end
function T.advanceFrames(elapsed)
 T.clock=T.clock+elapsed
 for _,frame in ipairs(T.frames)do frame:Fire('OnUpdate',elapsed)end
end
function T.loadGearRack(file,stage)
 local sources={Runtime='gear-rack-owned-runtime.lua',Flyout='gear-rack-owned-flyout.lua',Editor='gear-rack-owned-editor.lua'}
 local package=file=='Editor'and 'StormUIGearRackOptions' or 'StormUIGearRack'
 return dofile(stage and stage..'/'..package..'/'..file..'.lua' or sources[file])
end
return T

-- Physical inventory organizer for the original 3.3.5 container API.
local E = EpochModsStormscion
if not E then return end
local B = {}
E.Bags = B
local categories = {'quest', 'consumables', 'profession', 'equipment', 'misc'}
local labels = {quest='Quest items', consumables='Consumables', profession='Profession supplies',
    equipment='Equipment', misc='Miscellaneous'}
local defaults = {[0]={misc=true}, [1]={quest=true}, [2]={consumables=true},
    [3]={profession=true}, [4]={equipment=true}}
local inventoryBags={0,1,2,3,4}
local bankBags={-1,5,6,7,8,9,10,11}
local bankOpen=false
local function isBankBag(bag) return bag>=5 and bag<=11 end
local function unifiedEnabled(s)
    return s.unified and s.unified.enabled==true or false
end
function B.BagInventoryID(id)
    if isBankBag(id) and BankButtonIDToInvSlotID then return BankButtonIDToInvSlotID(id,1) end
    return ContainerIDToInventoryID(id)
end
function B.UnifiedBagOrder(settings,bank)
    local first,last=1,NUM_BAG_SLOTS or 4
    local order,seen={0},{}
    local saved=settings and settings.bagOrder
    if bank then
        local purchased=GetNumBankSlots and GetNumBankSlots() or NUM_BANKBAGSLOTS or 7
        first,last=5,4+math.min(7,math.floor(purchased))
        order[1]=-1
        saved=settings and settings.bankBagOrder
    end
    if type(saved)=='table' then
        for _,id in ipairs(saved) do
            if type(id)=='number' and id>=first and id<=last and id==math.floor(id) and not seen[id] then
                order[#order+1]=id;seen[id]=true
            end
        end
    end
    for id=first,last do if not seen[id] then order[#order+1]=id end end
    return order
end
local function showAffinities()
    return not unifiedEnabled(E.Settings('bags'))
end
local function settings()
    local s = E.Settings('bags')
    if s.enabled == nil then s.enabled = true end
    if s.groupSimilar == nil then s.groupSimilar = true end
    if s.sortByValue == nil then s.sortByValue = true end
    if s.qualityFirst == nil then s.qualityFirst = true end
    if s.autoSort == nil then s.autoSort = true end
    if s.hearthstoneCorner == nil then
        -- Existing profiles get the user's requested bottom-left preference.
        -- Fresh profiles use the general top-left default. Never replace a choice.
        s.hearthstoneCorner = s.affinities and next(s.affinities) and 'bottomleft' or 'topleft'
    end
    s.affinities = s.affinities or {}
    s.overflow = s.overflow or {}
    s.overrides = s.overrides or {}
    for _,bag in ipairs(inventoryBags) do
        local key = tostring(bag)
        if not s.affinities[key] then
            s.affinities[key] = {}
            for category in pairs(defaults[bag]) do s.affinities[key][category] = true end
        end
        if s.overflow[key] == nil then s.overflow[key] = bag == 0 end
    end
    return s
end
local function affinityCount(s, bag)
    local n = 0
    for _, category in ipairs(categories) do
        if s.affinities[tostring(bag)][category] then n=n+1 end
    end
    return n
end
local function active(s, bag)
    if bag==-1 or bag>4 then return true end
    return affinityCount(s, bag)>0 or s.overflow[tostring(bag)]
end
local function bagName(bag)
    if bag==-1 then return 'Main bank' end
    if bag>4 then return 'Bank bag '..(bag-4) end
    return bag==0 and 'Backpack' or ('Bag '..bag)
end
local function frameBag(frame) return frame==BankFrame and -1 or frame:GetID() end

local bagBackgrounds={'BackgroundTop','BackgroundMiddle1','BackgroundMiddle2','BackgroundBottom','Background1Slot'}
local nativeBackgroundAlpha=setmetatable({},{__mode='k'})
function B.BackgroundOpacity()
    if not E.ModuleEnabled('bags') then return 1 end
    return math.max(0,math.min(100,tonumber(E.Settings('bags').backgroundOpacity)or 100))/100
end
local function paintNativeBackground(frame,texture,opacity)
    if not texture then return end
    local state=nativeBackgroundAlpha[texture]
    if opacity==1 and not state then return end
    local mask=B.Unified and B.Unified.NativeBackgroundMask
        and B.Unified.NativeBackgroundMask(frame,texture)
    local current=mask and mask.alpha or texture:GetAlpha()
    local original=state and current==state.applied and state.original or current
    local alpha=original*opacity
    if alpha~=current then
        if mask then mask.alpha=alpha
        else
            texture:SetAlpha(alpha)
            alpha=texture:GetAlpha()
        end
    end
    if opacity==1 then
        nativeBackgroundAlpha[texture]=nil
    else
        if not state then state={};nativeBackgroundAlpha[texture]=state end
        state.original,state.applied=original,alpha
    end
end
local function applyBagBackground(frame,opacity)
    if not frame then return end
    if frame==BankFrame then
        if not frame.GetRegions then return end
        for _,region in ipairs({frame:GetRegions()})do
            local file=region.GetTexture and region:GetTexture()
            if type(file)=='string'and file:lower():gsub('%.blp$','')==[[interface\bankframe\ui-bankframe]] then
                paintNativeBackground(frame,region,opacity)
            end
        end
    else
        local name=frame:GetName()
        for _,suffix in ipairs(bagBackgrounds)do
            paintNativeBackground(frame,_G[name..suffix],opacity)
        end
    end
end
function B.ApplyVisualSetting(key)
    if key=='newLootGlow' then B.ApplyLootGlow();return true end
    if key~='backgroundOpacity'then return false end
    local opacity=B.BackgroundOpacity()
    for i=1,NUM_CONTAINER_FRAMES or 13 do applyBagBackground(_G['ContainerFrame'..i],opacity)end
    applyBagBackground(BankFrame,opacity)
    if B.Unified and B.Unified.ApplyBackgroundOpacity then B.Unified.ApplyBackgroundOpacity(opacity)end
    if B.DestroyItems and B.DestroyItems.ApplyBackgroundOpacity then B.DestroyItems.ApplyBackgroundOpacity(opacity)end
    return true
end

local driver = CreateFrame('Frame')
do
local glowDriver=CreateFrame('Frame')
local buttons=setmetatable({},{__mode='k'})
local fading={}
local moving,nextStep,update={},0
local slots,loot,qualityPending={},{},{}
local enabled,ready,scanAt,waitingForCursor
local formats
local keyring=KEYRING_CONTAINER or -2
local settleTime,lootWindow,fadeTime=.12,1,.28
local events={'BAG_UPDATE','CHAT_MSG_LOOT','CURSOR_UPDATE','GET_ITEM_INFO_RECEIVED','PLAYER_ENTERING_WORLD'}
local lootFormats={'LOOT_ITEM_SELF_MULTIPLE','LOOT_ITEM_SELF','LOOT_ITEM_PUSHED_SELF_MULTIPLE','LOOT_ITEM_PUSHED_SELF'}

local function itemID(link)
    return link and tonumber(link:match('item:(%d+)'))
end
local function carried(bag)
    return bag==keyring or type(bag)=='number' and bag>=0 and bag<=(NUM_BAG_SLOTS or 4)
end
local function slotKey(bag,slot) return bag*1000+slot end
local function snapshot()
    local result,ordered={},{}
    local function scan(bag)
        for slot=1,GetContainerNumSlots(bag) or 0 do
            local icon,count,_,quality,_,_,link=GetContainerItemInfo(bag,slot)
            if icon and count and count>0 then
                link=link or GetContainerItemLink(bag,slot)
                local id=itemID(link)
                if id then
                    local key=slotKey(bag,slot)
                    local entry={id=id,link=link,count=count,key=key,fresh=0,
                        quality=type(quality)=='number' and quality>=0 and quality or nil}
                    result[key]=entry
                    ordered[#ordered+1]=entry
                end
            end
        end
    end
    for bag=0,NUM_BAG_SLOTS or 4 do scan(bag) end
    if KEYRING_CONTAINER or GetKeyRingSize then scan(keyring) end
    return result,ordered
end

-- A slot increase can be a move or split. Account for losses of the same
-- item across all carried bags before assigning any confirmed loot to gains.
local function reconcile(now)
    local current,ordered=snapshot()
    local moved={}
    for key,old in pairs(slots) do
        local entry=current[key]
        local retained=entry and entry.link==old.link and math.min(entry.count,old.count) or 0
        local fresh=math.min(retained,old.fresh)
        if retained>0 then
            entry.fresh,entry.retained=fresh,retained
            entry.quality=entry.quality or old.quality
        end
        if retained<old.count then
            local change=moved[old.id] or {count=0,fresh=0}
            moved[old.id]=change
            change.count=change.count+old.count-retained
            change.fresh=change.fresh+old.fresh-fresh
        end
    end
    qualityPending={}
    for _,entry in ipairs(ordered) do
        local increase=entry.count-(entry.retained or 0)
        local change=moved[entry.id]
        if change and increase>0 then
            local transfer=math.min(increase,change.count)
            local fresh=math.min(transfer,change.fresh)
            entry.fresh=entry.fresh+fresh
            change.count,change.fresh=change.count-transfer,change.fresh-fresh
            increase=increase-transfer
        end
        local acquired=loot[entry.id]
        if acquired and acquired.expires>=now and increase>0 then
            local fresh=math.min(increase,acquired.count)
            entry.fresh=entry.fresh+fresh
            acquired.count=acquired.count-fresh
        end
        if entry.fresh>0 and not entry.quality then
            local quality=GetItemInfo and select(3,GetItemInfo(entry.link))
            if type(quality)=='number' and quality>=0 then entry.quality=quality
            else qualityPending[entry.id]=true end
        end
    end
    for id,acquired in pairs(loot) do
        if acquired.count==0 or acquired.expires<now then loot[id]=nil end
    end
    slots=current
end

local function buttonSlot(button,state)
    local bag=state.bag or button:GetParent():GetID()
    local slot=button:GetID()
    if carried(bag) and type(slot)=='number' and slot>0 then return bag,slot end
end
local function stopShine(button,state)
    if not moving[button] then return end
    moving[button]=nil
    state.spark:Hide()
    state.trail:Hide()
end
local function clearGlow(button,state)
    fading[button]=nil
    stopShine(button,state)
    if state.glow then state.glow:Hide() end
end
local function anchorGlow(texture,icon)
    texture:ClearAllPoints()
    texture:SetAllPoints(icon)
end
local function newSpark(button,icon)
    local t=button:CreateTexture(nil,'OVERLAY')
    t:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\PortraitSpark.tga]],false)
    t:SetBlendMode('ADD')
    t.epochQualityDecoration=true
    t:SetAllPoints(icon)
    t:Hide()
    return t
end
-- Keep the drawing rectangle on the icon as One Bag moves or scales the slot.
-- UVs outside [0,1] clamp to the non-tiled spark's transparent outer texels.
local function drawSpark(t,phase,span,alpha)
    local x,y
    if phase<1 then x,y=phase,0
    elseif phase<2 then x,y=1,phase-1
    elseif phase<3 then x,y=3-phase,1
    else x,y=0,4-phase end
    local scale=1/span
    local left,top=.5-(.065+.87*x)*scale,.5-(.065+.87*y)*scale
    t:SetTexCoord(left,left+scale,top,top+scale)
    t:SetAlpha(alpha)
end
local function moveShine(state,now,alpha)
    local phase=(now/1.2+state.offset)%4
    drawSpark(state.trail,(phase-.115)%4,.48,alpha*.58)
    drawSpark(state.spark,phase,.64,alpha)
end
local function startShine(button,state,key,r,g,b)
    if (button.IsVisible and not button:IsVisible()) or (E.ReducedMotion and E.ReducedMotion()) then
        stopShine(button,state)
        return
    end
    if not state.spark then
        state.trail=newSpark(button,state.anchor);state.spark=newSpark(button,state.anchor)
    end
    state.trail:SetVertexColor(r,g,b)
    state.spark:SetVertexColor(.62+.38*r,.62+.38*g,.62+.38*b)
    -- Stagger adjacent drops, keeping each phase stable through refreshes.
    state.offset=(key*1.527864)%4
    if not next(moving) then glowDriver:SetScript('OnUpdate',update) end
    moving[button]=state
    moveShine(state,GetTime(),1)
    state.trail:Show();state.spark:Show()
end
local function paint(button,state)
    local bag,slot=buttonSlot(button,state)
    local key=bag and slotKey(bag,slot)
    local entry=key and slots[key]
    local fade=fading[button]
    if enabled and entry and (entry.fresh>0 or fade)
        and entry.link==GetContainerItemLink(bag,slot) then
        local name=button:GetName()
        local icon=(name and (_G[name..'IconTexture'] or _G[name..'Icon'])) or button.art or button.icon or button.Icon
        if not icon or icon.epochQualityDecoration or not icon.SetTexCoord or icon.IsShown and not icon:IsShown() then
            clearGlow(button,state);return
        end
        if not state.glow then
            local glow=button:CreateTexture(nil,'OVERLAY')
            glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
            glow:SetBlendMode('ADD')
            glow.epochQualityDecoration=true
            -- Crop the native glow's transparent margins and outer bloom.
            glow:SetTexCoord(.17,.83,.17,.83)
            state.glow=glow
        end
        if state.anchor~=icon then
            anchorGlow(state.glow,icon)
            if state.spark then
                anchorGlow(state.trail,icon);anchorGlow(state.spark,icon)
            end
            state.anchor=icon
        end
        if entry.fresh>0 then
            fading[button]=nil
            local color=entry.quality and entry.quality>=2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[entry.quality]
            local r,g,b=1,.75,.22
            if color then r,g,b=color.r,color.g,color.b end
            state.glow:SetVertexColor(r,g,b)
            state.glow:SetAlpha(1);state.glow:Show()
            startShine(button,state,key,r,g,b)
            return
        elseif fade.key==key and fade.link==entry.link then return end
    end
    clearGlow(button,state)
end

update=function()
    local now=GetTime()
    if scanAt and now>=scanAt then
        scanAt=nil
        if GetCursorInfo and GetCursorInfo()=='item' then
            waitingForCursor=true
        else
            reconcile(now)
            for button,state in pairs(buttons) do paint(button,state) end
        end
    end
    for button,fade in pairs(fading) do
        local left=1-(now-fade.started)/fadeTime
        if left<=0 then clearGlow(button,buttons[button])
        else buttons[button].glow:SetAlpha(left) end
    end
    if next(moving) and now>=nextStep then
        nextStep=now+1/30
        local reduced=E.ReducedMotion and E.ReducedMotion()
        for button,state in pairs(moving) do
            if reduced then stopShine(button,state)
            else
                local fade=fading[button]
                moveShine(state,now,fade and 1-(now-fade.started)/fadeTime or 1)
            end
        end
    end
    if not scanAt and not next(fading) and not next(moving) then glowDriver:SetScript('OnUpdate',nil) end
end
function B.RefreshLootMotion()
    if not enabled then return end
    for button,state in pairs(buttons) do
        if state.glow and state.glow:IsShown() then paint(button,state) end
    end
end
local function queueScan()
    if waitingForCursor or scanAt then return end
    scanAt=GetTime()+settleTime
    glowDriver:SetScript('OnUpdate',update)
end

function B.AttachLootGlow(button,bag)
    if not button or not button.HookScript then return end
    local state=buttons[button]
    if not state then
        state={bag=bag}
        buttons[button]=state
        button:HookScript('OnShow',function(self) paint(self,state) end)
        button:HookScript('OnHide',function(self) clearGlow(self,state) end)
        button:HookScript('OnEnter',function(self)
            paint(self,state)
            local id,slot=buttonSlot(self,state)
            local entry=id and slots[slotKey(id,slot)]
            if enabled and entry and entry.fresh>0 and state.glow and state.glow:IsShown() then
                entry.fresh=0
                fading[self]={key=entry.key,link=entry.link,started=GetTime()}
                for other,otherState in pairs(buttons) do
                    if other~=self then paint(other,otherState) end
                end
                glowDriver:SetScript('OnUpdate',update)
            end
        end)
    end
    paint(button,state)
end
local function paintFrame(frame)
    if not frame then return end
    local prefix=frame:GetName()..'Item'
    for index=1,frame.size or 0 do
        local button=_G[prefix..index]
        if carried(frame:GetID()) then B.AttachLootGlow(button)
        elseif buttons[button] then clearGlow(button,buttons[button]) end
    end
end

function B.ApplyLootGlow()
    local wanted=E.ModuleEnabled('bags') and E.Settings('bags').newLootGlow~=false
    if not ready or wanted==enabled then return end
    enabled=wanted
    for _,event in ipairs(events) do
        if event=='GET_ITEM_INFO_RECEIVED' then
            pcall(enabled and glowDriver.RegisterEvent or glowDriver.UnregisterEvent,glowDriver,event)
        elseif enabled then glowDriver:RegisterEvent(event) else glowDriver:UnregisterEvent(event) end
    end
    if enabled then
        slots=snapshot()
        for i=1,NUM_CONTAINER_FRAMES or 13 do paintFrame(_G['ContainerFrame'..i]) end
    else
        slots,loot,qualityPending={},{},{}
        scanAt,waitingForCursor=nil,nil
        for button,state in pairs(buttons) do clearGlow(button,state) end
        glowDriver:SetScript('OnUpdate',nil)
    end
end
glowDriver:RegisterEvent('PLAYER_LOGIN')
glowDriver:SetScript('OnEvent',function(self,event,value)
    if event=='PLAYER_LOGIN' then
        ready=true
        self:UnregisterEvent(event)
        for _,name in ipairs({'ContainerFrame_GenerateFrame','ContainerFrame_Update'}) do
            if type(_G[name])=='function' then
                hooksecurefunc(name,function(frame) if enabled then paintFrame(frame) end end)
            end
        end
        B.ApplyLootGlow()
    elseif event=='CHAT_MSG_LOOT' and enabled and type(value)=='string' then
        if not formats then
            formats={}
            local compile=E.TextDisplays and E.TextDisplays.CompileLootFormat
            if compile then
                for _,name in ipairs(lootFormats) do
                    local pattern=compile(_G[name],true)
                    if pattern then formats[#formats+1]=pattern end
                end
            end
        end
        for _,format in ipairs(formats) do
            local link,count=value:match(format.pattern)
            if format.swap then link,count=count,link end
            local id=itemID(link)
            if id then
                local now=GetTime()
                local previous=loot[id]
                local amount=previous and previous.expires>=now and previous.count or 0
                loot[id]={count=amount+(tonumber(count) or 1),expires=now+lootWindow}
                queueScan()
                break
            end
        end
    elseif event=='GET_ITEM_INFO_RECEIVED' then
        if loot[value] or qualityPending[value] then queueScan() end
    elseif event=='CURSOR_UPDATE' then
        if waitingForCursor and GetCursorInfo()~='item' then
            waitingForCursor=nil
            queueScan()
        end
    elseif event~='BAG_UPDATE' or carried(value) then queueScan() end
end)
end

-- Reference items supply localized class names on old clients lacking class IDs.
local classGroups = {Consumable='consumables', Reagent='profession', ['Trade Goods']='profession',
    Recipe='profession', Gem='profession', Weapon='equipment', Armor='equipment',
    Projectile='equipment', Quiver='equipment', Quest='quest'}
local references = {[117]='consumables', [17031]='profession', [2770]='profession',
    [2881]='profession', [774]='profession', [25]='equipment', [38]='equipment',
    [2512]='equipment', [2101]='equipment', [2794]='quest'}
local consumableSubgroups={Potion='potion',Elixir='elixir',Flask='flask',Bandage='bandage'}
local consumableReferences={[118]='potion',[5996]='elixir',[13510]='flask',[1251]='bandage'}
-- Character sheet: left column, right column, then the bottom weapon slots.
local equipmentOrder={
    INVTYPE_HEAD=1,INVTYPE_NECK=2,INVTYPE_SHOULDER=3,INVTYPE_CLOAK=4,INVTYPE_CHEST=5,INVTYPE_ROBE=5,
    INVTYPE_BODY=6,INVTYPE_TABARD=7,INVTYPE_WRIST=8,
    INVTYPE_HAND=9,INVTYPE_WAIST=10,INVTYPE_LEGS=11,INVTYPE_FEET=12,INVTYPE_FINGER=13,INVTYPE_TRINKET=14,
    INVTYPE_WEAPONMAINHAND=15,INVTYPE_WEAPON=15,INVTYPE_2HWEAPON=15,
    INVTYPE_WEAPONOFFHAND=16,INVTYPE_SHIELD=16,INVTYPE_HOLDABLE=16,
    INVTYPE_RANGED=17,INVTYPE_RANGEDRIGHT=17,INVTYPE_THROWN=17,INVTYPE_RELIC=17,
    INVTYPE_AMMO=18,INVTYPE_QUIVER=19}
local function refreshClasses()
    for id, category in pairs(references) do
        local _, _, _, _, _, class = GetItemInfo(id)
        if class then classGroups[class] = category end
    end
    for id,group in pairs(consumableReferences)do
        local _,_,_,_,_,_,subclass=GetItemInfo(id)
        if subclass then consumableSubgroups[subclass]=group;consumableReferences[id]=nil end
    end
end
B.RefreshItemClasses=refreshClasses
function B.Classify(id, class, isQuest, s, equipLoc, quality)
    local override = s.overrides and s.overrides[tostring(id)]
    if labels[override] then return override end
    -- Epoch trinkets can have custom classes/quest flags; their slot is definitive.
    if equipLoc=='INVTYPE_TRINKET' then return 'equipment' end
    if isQuest then return 'quest' end
    if quality==0 then return 'misc' end -- gray equipment is vendor junk
    if equipmentOrder[equipLoc] then return 'equipment' end
    if E.ClassReagentIDs and E.ClassReagentIDs[id] and classGroups[class]~='quest' then return 'consumables' end
    return classGroups[class] or 'misc'
end
function B.Rank(s, item, bag)
    if bag==-1 or bag>4 then return 0 end
    if item._rankSettings==s and item._ranks then return item._ranks[bag] end
    if s.affinities[tostring(bag)][item.category] then
        -- A specialized affinity wins over a broad/all-category bag.
        return (affinityCount(s, bag)-1)*10 + (bag==-1 and 0 or bag>4 and bag-4 or bag)
    end
    if s.overflow[tostring(bag)] then return 100+(bag==-1 and 0 or bag>4 and bag-4 or bag) end
    return 1000
end
local function canHold(slot, item)
    return slot.family == 0 or (item.family ~= 0 and bit.band(slot.family, item.family) ~= 0)
end
local function sameItem(a, b) return a and b and a.link == b.link end
function B.HearthstoneSlot(s)
    local corner=s.hearthstoneCorner or 'topleft'
    local size=GetContainerNumSlots(0)
    if corner=='off' or size<1 then return nil end
    local columns=NUM_CONTAINER_COLUMNS or 4
    if corner=='bottomleft' then return math.floor((size-1)/columns)*columns+1 end
    if corner=='bottomright' then return size end
    if corner=='topright' then return math.min(size,columns) end
    return 1
end

local categoryOrder={quest=1,consumables=2,profession=3,equipment=4,misc=5}
function B.Subgroup(item)
    if item._subgroup then return item._subgroup end
    local sub=(item.subclass or ''):lower()
    local name=(item.name or ''):lower()
    if item.category=='equipment' then
        return string.format('%02d',equipmentOrder[item.equipLoc] or 99)
    elseif item.category=='consumables' then
        local group=consumableSubgroups[item.subclass]or sub
        if group=='potion' or name:find('potion',1,true) then
            if name:find('healing',1,true) or name:find('health',1,true) then return '01potion01health' end
            if name:find('mana',1,true) then return '01potion02mana' end
            return '01potion03other'
        end
        if group=='elixir'or name:find('elixir',1,true)then return '02elixir'end
        if group=='flask'or name:find('flask',1,true)then return '02flask'end
        if group=='bandage'or name:find('bandage',1,true)then return '03bandage'end
        return '04'..sub
    elseif item.category=='profession' then
        if item.family and bit.band(item.family,32)~=0 then return '01herbs' end
        return '02'..sub
    elseif item.category=='misc' then
        if item.quality==0 or (item.quality==1 and (item.sellPrice or 0)>0) then return '01vendor' end
        return '02'..sub
    end
    return sub
end
local function itemLess(a,b,s,aPosition,bPosition)
    local ac,bc=categoryOrder[a.category] or 9,categoryOrder[b.category] or 9
    if ac~=bc then return ac<bc end
    local ag,bg=B.Subgroup(a),B.Subgroup(b)
    if a.category=='equipment' and ag~=bg then return ag<bg end
    local aq,bq=a.quality or 1,b.quality or 1
    if (not s or s.qualityFirst~=false) and aq~=bq then return aq>bq end
    if ag~=bg then return ag<bg end
    -- Preserve the previous vendor-junk ordering when quality-first is off.
    if ag=='01vendor' and aq~=bq then return aq<bq end
    if not s or s.sortByValue~=false then
        -- Unit value, not stack value: different stack sizes must not shuffle tiers.
        local av,bv=a.sellPrice or 0,b.sellPrice or 0
        if av~=bv then return av>bv end
        local al,bl=a.itemLevel or 0,b.itemLevel or 0
        if al~=bl then return al>bl end
        local ar,br=a.requiredLevel or 0,b.requiredLevel or 0
        if ar~=br then return ar>br end
    end
    local an,bn=a._sortName or (a.name or ''):lower(),b._sortName or (b.name or ''):lower()
    if an~=bn then return an<bn end
    if a.id~=b.id then return a.id<b.id end
    if a.link~=b.link then return a.link<b.link end
    if a.count~=b.count then return a.count>b.count end
    return aPosition~=nil and aPosition<bPosition
end
function B.ItemLess(a,b,s)
    return itemLess(a,b,s,a.position,b.position)
end

local function groupAcrossBags(slots,s,placementOnly,checkpoint)
    -- Affinity placement has already stabilized. Same-category swaps preserve its
    -- total score while applying the item order across eligible bags.
    local priority=s.qualityFirst~=false
    for _,source in ipairs(slots) do
        if checkpoint then checkpoint() end
        local a=source.item
        if a then
            local oldRank=B.Rank(s,a,source.bag)
            local gear=priority and a.category=='equipment'
            for _,target in ipairs(slots) do
                local b=target.item
                local same=b and a.category==b.category
                local equipment=b and gear and b.category=='misc'
                if b and source.bag~=target.bag and ((same and not placementOnly)or equipment)and not sameItem(a,b) then
                    local newRank=B.Rank(s,a,target.bag)
                    if oldRank>newRank and newRank<1000 and canHold(target,a) and canHold(source,b) then
                        if same and itemLess(a,b,s) then return {source=source,target=target}end
                        if equipment then
                            local oldOther,newOther=B.Rank(s,b,target.bag),B.Rank(s,b,source.bag)
                            -- Resolve equal affinity totals in favor of equipment;
                            -- never sacrifice eligibility or the primary affinity score.
                            if newOther<1000 and oldRank+oldOther==newRank+newOther then
                                return {source=source,target=target}
                            end
                        end
                    end
                end
            end
        end
    end
end
local function groupWithinBags(slots,s)
    for _,bag in ipairs(inventoryBags) do
        local positions,occupied={},{}
        for _,entry in ipairs(slots) do
            if entry.bag==bag then
                positions[#positions+1]=entry
                if entry.item then occupied[#occupied+1]=entry end
            end
        end
        table.sort(positions,function(a,b)return a.slot<b.slot end)
        table.sort(occupied,function(a,b)
            return itemLess(a.item,b.item,s,a.slot,b.slot)
        end)
        for i,wanted in ipairs(occupied) do
            local target=positions[i]
            if target~=wanted then return {source=wanted,target=target} end
        end
    end
end

local function hearthstonePositions(slots,s)
    local pinnedSlot=B.HearthstoneSlot(s)
    local hearthstone,destination
    if pinnedSlot then
        for _,entry in ipairs(slots) do
            if entry.bag==0 and entry.slot==pinnedSlot then destination=entry end
            if entry.item and entry.item.id==6948 then
                -- Prefer an already pinned Hearthstone if duplicates exist.
                if not hearthstone or (entry.bag==0 and entry.slot==pinnedSlot) then hearthstone=entry end
            end
        end
    end
    return hearthstone,destination
end

-- Pure layout solver. It runs on a virtual inventory, never on live items.
function B.LayoutStep(slots, s, checkpoint)
    local hearthstone,destination=hearthstonePositions(slots,s)
    if hearthstone and destination and hearthstone~=destination then
        if canHold(destination,hearthstone.item) and (not destination.item or canHold(hearthstone,destination.item)) then
            return {source=hearthstone,target=destination}
        end
    end
    local usable={}
    for _,entry in ipairs(slots) do
        -- The explicit Hearthstone pin is the only exception to a frozen bag.
        if not entry.frozen and not (hearthstone and destination and entry==destination) then
            usable[#usable+1]=entry
        end
    end
    slots=usable
    -- Stack first. Filling the larger/better-placed stack prevents partial-stack loops.
    for _, source in ipairs(slots) do
        if checkpoint then checkpoint() end
        local a = source.item
        if a and a.maxStack>1 then
            for _, target in ipairs(slots) do
                local b = target.item
                if source ~= target and sameItem(a,b) and b.count<b.maxStack and canHold(target,a) then
                    local sr,tr = B.Rank(s,a,source.bag),B.Rank(s,a,target.bag)
                    if tr<=sr and (tr<sr or b.count>=a.count) then
                        return {source=source, target=target}
                    end
                end
            end
        end
    end
    local best, gain = nil, 0
    for i, source in ipairs(slots) do
        if checkpoint then checkpoint() end
        local a = source.item
        if a then
            local oldSource=B.Rank(s,a,source.bag)
            for j, target in ipairs(slots) do
                local b = target.item
                if i~=j and not sameItem(a,b) and canHold(target,a) and (not b or canHold(source,b)) then
                    local old = oldSource
                    local new = B.Rank(s,a,target.bag)
                    local destinationRank=new
                    if b then old=old+B.Rank(s,b,target.bag);new=new+B.Rank(s,b,source.bag) end
                    if destinationRank<1000 and old-new>gain then
                        gain=old-new;best={source=source,target=target}
                    end
                end
            end
        end
    end
    if best then return best end
    local grouping=s.groupSimilar~=false
    if grouping or s.qualityFirst~=false then
        local action=groupAcrossBags(slots,s,not grouping,checkpoint)
        if action then return action end
        if grouping then return groupWithinBags(slots,s)end
    end
end

local function copyItem(item)
    if not item then return nil end
    local result={};for key,value in pairs(item) do result[key]=value end;return result
end
local function copySlots(slots)
    local result={}
    for i,entry in ipairs(slots) do
        result[i]={bag=entry.bag,slot=entry.slot,family=entry.family,frozen=entry.frozen,item=copyItem(entry.item)}
    end
    return result
end
local function slotKey(entry) return entry.bag..':'..entry.slot end
local function newInventoryKeys()
    return {tokens={}, parts={}, bagLayout={}, nextToken=0}
end
local emptyToken=string.char(0,0,0)
local function itemToken(keys,link,count)
    if not link then return emptyToken end
    local counts=keys.tokens[link]
    if not counts then counts={};keys.tokens[link]=counts end
    local token=counts[count]
    if not token then
        local id=keys.nextToken+1
        -- Tokens are exact within one bounded job. Never wrap or hash identities.
        assert(id<16777216,'Inventory token limit exceeded')
        keys.nextToken=id
        token=string.char(id%256,math.floor(id/256)%256,math.floor(id/65536))
        counts[count]=token
    end
    return token
end
function B.InventoryKey(slots,keys)
    if keys then
        local parts=keys.parts
        for index,entry in ipairs(slots) do
            local item=entry.item
            parts[index]=item and itemToken(keys,item.link,item.count) or emptyToken
        end
        -- Slot identity/order is fixed by the separately verified bag layout.
        return table.concat(parts,'',1,#slots)
    end
    local result={}
    for _,entry in ipairs(slots) do
        result[#result+1]=slotKey(entry)..':'..(entry.item and (entry.item.link..':'..entry.item.count) or '-')
    end
    return table.concat(result,'|')
end
local function matches(a,b)
    return (not a and not b) or (a and b and a.link==b.link and a.count==b.count) or false
end
local function resultOfMove(source,target)
    local a,b=source.item,target.item
    if not a or not canHold(target,a) then return nil end
    if sameItem(a,b) then
        local amount=math.min(a.count,b.maxStack-b.count)
        if amount<=0 then return nil end
        if a.count==b.maxStack and a.maxStack==b.maxStack then return {source=b,target=a} end
        local at,bt=copyItem(a),copyItem(b)
        at.count=at.count-amount;bt.count=bt.count+amount
        return {source=at.count>0 and at or nil,target=bt}
    end
    if b and not canHold(source,b) then return nil end
    -- Whole-stack moves can share the immutable item record. Merges above
    -- create new count records, leaving all previous action states intact.
    return {source=b,target=a}
end
local function appendMove(actions,slots,source,target,outcome,before,keys)
    local action={source={bag=source.bag,slot=source.slot,item=source.item},
        target={bag=target.bag,slot=target.slot,item=target.item},before=before}
    source.item=outcome.source;target.item=outcome.target
    if keys and source.keyIndex and target.keyIndex then
        -- Each planned move touches two slots. Keep the exact signature
        -- without encoding the unchanged slots again.
        local a,b=outcome.source,outcome.target
        keys.parts[source.keyIndex]=a and itemToken(keys,a.link,a.count) or emptyToken
        keys.parts[target.keyIndex]=b and itemToken(keys,b.link,b.count) or emptyToken
        action.after=table.concat(keys.parts,'',1,#slots)
    else
        action.after=B.InventoryKey(slots,keys)
    end
    actions[#actions+1]=action
    return action.after
end
local function distance(actual,wanted)
    if matches(actual,wanted) then return 0 end
    if not wanted then return actual and actual.count or 0 end
    if sameItem(actual,wanted) then return math.abs(actual.count-wanted.count) end
    return wanted.count+(actual and actual.count or 0)
end

function B.Plan(slots,s,keys,checkpoint)
    -- First solve the complete final layout, including stack counts, affinity,
    -- subgroups, value ordering, frozen bags and the reserved Hearthstone slot.
    local ranks={}
    local function planningCopy()
        local result=copySlots(slots)
        for _,entry in ipairs(result) do
            local item=entry.item
            if item then
                if not ranks[item.category] then
                    local values={};for _,bag in ipairs(inventoryBags) do values[bag]=B.Rank(s,item,bag) end
                    ranks[item.category]=values
                end
                item._ranks=ranks[item.category];item._rankSettings=s
                item._subgroup=B.Subgroup(item);item._sortName=(item.name or ''):lower()
            end
        end
        return result
    end
    local desired=planningCopy()
    local baseline,visited={},{}
    local desiredKey=B.InventoryKey(desired,keys)
    for step=1,2001 do
        if visited[desiredKey] then return nil,'The layout solver detected a repeated state.' end
        visited[desiredKey]=true
        if checkpoint then checkpoint() end
        local action=B.LayoutStep(desired,s,checkpoint)
        if not action then break end
        if step>2000 then return nil,'The layout solver reached its planning limit.' end
        local outcome=resultOfMove(action.source,action.target)
        if not outcome then return nil,'The layout solver proposed an invalid move.' end
        desiredKey=appendMove(baseline,desired,action.source,action.target,outcome,desiredKey,keys)
    end
    local final={}
    for _,entry in ipairs(desired) do final[slotKey(entry)]=entry.item or false end

    -- Compile direct moves against that fixed layout. Consolidating a stack can
    -- free a slot first; otherwise favor swaps that finish two slots at once.
    local current,actions=planningCopy(),{}
    local seen={}
    local currentKey=B.InventoryKey(current,keys)
    local function wanted(entry) return final[slotKey(entry)] or nil end
    local function allowed(entry)
        return not entry.frozen or not matches(entry.item,wanted(entry))
    end
    local fallback=false
    for step=1,2001 do
        local done=true
        for _,entry in ipairs(current) do if not matches(entry.item,wanted(entry)) then done=false;break end end
        if done then break end
        if seen[currentKey] or step>2000 then fallback=true;break end
        seen[currentKey]=true
        local best,bestScore
        local function consider(source,target)
            if source==target or not source.item or not allowed(source) or not allowed(target) then return end
            if matches(source.item,wanted(source)) then return end
            local result=resultOfMove(source,target)
            if not result then return end
            local before=(matches(source.item,wanted(source)) and 1 or 0)+(matches(target.item,wanted(target)) and 1 or 0)
            local after=(matches(result.source,wanted(source)) and 1 or 0)+(matches(result.target,wanted(target)) and 1 or 0)
            local freed=(source.item and 1 or 0)+(target.item and 1 or 0)-(result.source and 1 or 0)-(result.target and 1 or 0)
            local reduction=distance(source.item,wanted(source))+distance(target.item,wanted(target))
                -distance(result.source,wanted(source))-distance(result.target,wanted(target))
            if after<before or (after==before and reduction<=0) then return end
            local score=freed*1000000+(after-before)*10000+reduction
            if not bestScore or score>bestScore then
                bestScore=score;best={source=source,target=target,result=result}
            end
        end
        for _,target in ipairs(current) do
            if checkpoint then checkpoint() end
            local targetItem=wanted(target)
            if not matches(target.item,targetItem) then
                for _,source in ipairs(current) do
                    if source.item and ((targetItem and sameItem(source.item,targetItem)) or sameItem(source.item,target.item)) then
                        consider(source,target)
                    end
                end
            end
        end
        if not best then
            -- A specialty-bag cycle can require a compatible empty buffer. Use
            -- one only when no direct final-placement/stack operation can run.
            for _,target in ipairs(current) do
                if checkpoint then checkpoint() end
                if target.item and allowed(target) and not matches(target.item,wanted(target)) then
                    for _,empty in ipairs(current) do
                        if not empty.item and not empty.frozen and canHold(empty,target.item) then
                            local result=resultOfMove(target,empty)
                            if result then best={source=target,target=empty,result=result};break end
                        end
                    end
                end
                if best then break end
            end
        end
        if not best then fallback=true;break end
        currentKey=appendMove(actions,current,best.source,best.target,best.result,currentKey,keys)
    end
    -- Complex constraints retain the fully checked solver plan if a shorter
    -- compilation cannot be completed. Never execute a partially solved plan.
    if fallback or #actions>#baseline then actions=baseline;fallback=true end
    return {actions=actions,baselineMoves=#baseline,plannedMoves=#actions,fallback=fallback,target=desiredKey}
end
function B.NextAction(slots,s)
    local plan=B.Plan(slots,s)
    return plan and plan.actions[1] or nil
end
local function specialtyBuffer(source,unrestricted)
    for _,slot in ipairs(unrestricted) do
        if not slot.item or (canHold(source,slot.item) and not sameItem(source.item,slot.item)) then return slot end
    end
end
local function placeSpecialty(positions,unrestricted,count,s,move,checkpoint)
    for i=1,count do
        local target=positions[i]
        local best=target.item and target or nil
        local via
        for j=i+1,#positions do
            if checkpoint then checkpoint() end
            local source=positions[j]
            local item=source.item
            if item and canHold(target,item) and (not best or itemLess(item,best.item,s)) then
                if not target.item or canHold(source,target.item) then best,via=source,nil
                else
                    local buffer=specialtyBuffer(source,unrestricted)
                    if buffer then best,via=source,buffer end
                end
            end
        end
        if via then
            if via.item then move(best,via);move(via,target)
            else move(target,via);move(best,target) end
        elseif best and best~=target then move(best,target) end
    end
end
local function placeGeneral(slots,s,move,checkpoint)
    local items,position,rank={},{},{}
    for index,slot in ipairs(slots) do
        local item=slot.item
        if item then items[#items+1]=item;position[item]=slot;rank[item]=index end
    end
    table.sort(items,function(a,b)
        return itemLess(a,b,s,rank[a],rank[b])
    end)
    for i,item in ipairs(items) do rank[item]=i end
    -- Reserve every stack already in a valid destination before choosing sources.
    -- Otherwise the first misplaced slot can pull from the middle of a sorted run.
    for i,wanted in ipairs(items) do
        if checkpoint then checkpoint() end
        local placed=slots[i].item
        if placed~=wanted and matches(placed,wanted) then
            local other=rank[placed]
            items[i],items[other]=placed,wanted
            rank[placed],rank[wanted]=i,other
        end
    end
    for i,target in ipairs(slots) do
        if checkpoint then checkpoint() end
        local wanted=items[i]
        if not wanted then break end
        local former=target.item
        if former~=wanted then
            if matches(former,wanted)then
                local later=rank[former]
                items[later],rank[wanted]=wanted,later
            else
                local source=position[wanted]
                local result=resultOfMove(source,target)
                if not result or not matches(result.target,wanted)or not matches(result.source,former)then
                    return false
                end
                -- After compaction, a full-stack transfer into a smaller stack
                -- has the same observable result as exchanging their counts.
                result.source,result.target=former,wanted
                move(source,target,result)
                position[wanted]=target
                if former then position[former]=source end
            end
        end
    end
    return true
end

-- Compact stacks, fill specialty slots, then sort and place general slots.
local function planContainer(slots,s,keys,unified,checkpoint,bagOrder)
    local current=copySlots(slots)
    local actions,partials={},{}
    local currentKey=B.InventoryKey(current,keys)
    if keys then
        for index,slot in ipairs(current) do slot.keyIndex=index end
    end
    local function move(source,target,outcome)
        outcome=outcome or resultOfMove(source,target)
        if outcome then currentKey=appendMove(actions,current,source,target,outcome,currentKey,keys) end
    end
    -- Category mode owns the visual order. Only the partial-stack pass
    -- may touch physical slots, including in the bank.
    local mergeOnly=unifiedEnabled(s) and s.unified.categories
    local pinned
    if unified and not mergeOnly then
        local hearthstone,destination=hearthstonePositions(current,s)
        if hearthstone and destination and hearthstone~=destination then
            move(hearthstone,destination)
        end
        if destination and destination.item and destination.item.id==6948 then pinned=destination end
    end
    local groupItems=not mergeOnly and (not unified or s.groupSimilar~=false)
    local displayOrder=current
    if unified and not mergeOnly and s.unified and type(s.unified.bagOrder)=='table' then
        bagOrder=B.UnifiedBagOrder(s.unified)
    end
    if bagOrder then
        local bagRanks={}
        for i,id in ipairs(bagOrder) do bagRanks[id]=i end
        displayOrder={}
        for i,entry in ipairs(current) do displayOrder[i]=entry end
        table.sort(displayOrder,function(a,b)
            if a.bag~=b.bag then
                return (bagRanks[a.bag] or #bagOrder+a.bag)<(bagRanks[b.bag] or #bagOrder+b.bag)
            end
            return a.slot<b.slot
        end)
    end
    local special,general={},{}
    for _,entry in ipairs(displayOrder) do
        if checkpoint then checkpoint() end
        if entry~=pinned then
            if groupItems then
                local positions=entry.family==0 and general or special
                positions[#positions+1]=entry
            end
            local item=entry.item
            if item and groupItems then
                item._subgroup=B.Subgroup(item)
                item._sortName=(item.name or ''):lower()
            end
            -- A full source only exchanges counts with a partial destination.
            -- Merge partials here and let placement put full stacks in order.
            if item and item.count<item.maxStack then
                local target=partials[item.link]
                if target then
                    move(entry,target)
                    if target.item.count>=target.item.maxStack then partials[item.link]=nil end
                end
                if entry.item and entry.item.count<entry.item.maxStack then partials[item.link]=entry end
            end
        end
    end
    local restrictedCount=#special
    if restrictedCount>0 then
        for _,slot in ipairs(general) do special[#special+1]=slot end
        placeSpecialty(special,general,restrictedCount,s,move,checkpoint)
    end
    if groupItems and not placeGeneral(general,s,move,checkpoint)then return nil,'Could not place the compacted stacks safely.' end
    return {actions=actions,baselineMoves=#actions,plannedMoves=#actions,fallback=false,target=currentKey}
end
function B.PlanBank(slots,s,keys,checkpoint,manual)
    local order
    if manual and unifiedEnabled(s) and type(s.unified.bankBagOrder)=='table' then
        order=B.UnifiedBagOrder(s.unified,true)
    end
    return planContainer(slots,s,keys,false,checkpoint,order)
end
function B.PlanUnified(slots,s,keys,checkpoint)
    return planContainer(slots,s,keys,true,checkpoint)
end
function B.PlanEmptyBag(slots,bag,keys)
    local current=copySlots(slots)
    local actions,sources,targets={},{},{}
    local bank=isBankBag(bag)
    for _,slot in ipairs(current) do
        if slot.bag==bag then
            if slot.item then sources[#sources+1]=slot end
        elseif (bank and (slot.bag==-1 or isBankBag(slot.bag))) or (not bank and slot.bag>=0 and slot.bag<=4) then
            targets[#targets+1]=slot
        end
    end
    local key=B.InventoryKey(current,keys)
    local function move(source,target)
        local outcome=resultOfMove(source,target)
        if outcome then key=appendMove(actions,current,source,target,outcome,key) end
    end
    for _,source in ipairs(sources) do
        for _,target in ipairs(targets) do
            if not source.item then break end
            if sameItem(source.item,target.item) then move(source,target) end
        end
    end
    -- Fill legal specialty slots before consuming general space.
    for _,specialty in ipairs({true,false}) do
        for _,target in ipairs(targets) do
            if not target.item and (target.family~=0)==specialty then
                for _,source in ipairs(sources) do
                    if source.item and canHold(target,source.item) then move(source,target);break end
                end
            end
        end
    end
    local remaining=0
    for _,source in ipairs(sources) do if source.item then remaining=remaining+1 end end
    local destination
    for _,slot in ipairs(targets) do
        if not slot.item and slot.family==0 then destination=slot;break end
    end
    return {actions=actions,target=key,remaining=remaining,plannedMoves=#actions,baselineMoves=#actions,bagDestination=destination}
end

local function snapshot(s,bank,keys,verifyOnly,unified)
    keys=keys or newInventoryKeys()
    local slots=not verifyOnly and {}
    local parts,layout=keys.parts,keys.bagLayout
    local order=bank and bankBags or inventoryBags
    local position=0
    local hearthstone=not bank and not unified and B.HearthstoneSlot(s)
    if slots then refreshClasses() end
    for i,bag in ipairs(order) do
        local size = GetContainerNumSlots(bag)
        local _, family = GetContainerNumFreeSlots(bag)
        family=family or 0
        local enabled=unified or active(s,bag)
        layout[i]=size..':'..family..':'..(enabled and '1' or '0')..':'..tostring(bag>0 and GetInventoryItemLink('player',B.BagInventoryID(bag)) or '-')
        if enabled or hearthstone then
            for slot=1,size do
                local texture,count,locked = GetContainerItemInfo(bag,slot)
                if locked and locked~=0 then return nil, 'locked' end
                local link
                if texture then
                    link = GetContainerItemLink(bag,slot)
                    if not link then return nil,'uncached' end
                end
                position=position+1
                parts[position]=itemToken(keys,link,count or 1)
                if slots then
                    local entry = {bag=bag,slot=slot,family=family,frozen=not enabled}
                    if link then
                        local id = tonumber(link:match('item:(%d+)'))
                        local name,_,quality,itemLevel,requiredLevel,class,subclass,maxStack,equipLoc,_,sellPrice = GetItemInfo(link)
                        if not name or not id then return nil,'uncached',nil,link end
                        local isQuest,questID
                        if GetContainerItemQuestInfo then isQuest,questID=GetContainerItemQuestInfo(bag,slot) end
                        entry.item={id=id,link=link,count=count or 1,maxStack=maxStack or 1,name=name,
                            quality=quality,subclass=subclass,equipLoc=equipLoc,sellPrice=sellPrice,itemLevel=itemLevel,requiredLevel=requiredLevel,
                            family=GetItemFamily(link) or 0,category=B.Classify(id,class,isQuest or questID,s,equipLoc,quality)}
                    end
                    slots[position]=entry
                end
            end
        end
    end
    return slots or true,table.concat(parts,'',1,position),table.concat(layout,'|',1,#order)
end

function B.Report()
    local s=settings()
    if B.lastPlan then
        E.Print('Last plan: '..B.lastPlan.plannedMoves..' moves; previous method '..B.lastPlan.baselineMoves..'; rebuilt '..B.lastPlan.replans..' time(s).')
    end
    local unified=unifiedEnabled(s)
    local slots,reason=snapshot(s,false,nil,false,unified)
    if not slots then E.Print('Wait for inventory to unlock/load, then run /epochbags report again ('..reason..').');return end
    for _,bag in ipairs(inventoryBags) do
        local selected,used={},0
        if not unified then
            for _,c in ipairs(categories) do if s.affinities[tostring(bag)][c] then selected[#selected+1]=labels[c] end end
            if s.overflow[tostring(bag)] then selected[#selected+1]='Overflow' end
        end
        for slot=1,GetContainerNumSlots(bag) do if GetContainerItemInfo(bag,slot) then used=used+1 end end
        local rule=unified and 'slots in the unified inventory' or 'slots; '..(#selected>0 and table.concat(selected,', ') or 'None')
        E.Print(bagName(bag)..': '..used..'/'..GetContainerNumSlots(bag)..' '..rule..'.')
        for _,entry in ipairs(slots) do
            if entry.bag==bag and entry.item and B.Subgroup(entry.item):find('^01potion') then
                local item=entry.item
                E.Print('  '..item.name..' ['..item.id..'] x'..item.count..'; '..B.Subgroup(item)..'; value '..(item.sellPrice or 0)..' copper/item.')
            end
        end
    end
end

driver:Hide() -- Hidden event frames still receive events; idle sorting has no ticks.
local job
function B.IsOrganizing()return job~=nil,job and job.bank end
function B.MerchantActionsPending()
    local vendor,restock=B.QoL,E.Automation
    return (vendor and vendor.IsMerchantBusy and vendor.IsMerchantBusy())
        or (restock and restock.IsRestocking and restock.IsRestocking())
end
local refreshFrames
local function stop(message,success,important)
    local previous=job
    job=nil
    driver:Hide()
    if refreshFrames then refreshFrames() end
    if message and(not previous or not previous.automatic or important)then E.Print(message)end
    if previous and B.AutoSort then B.AutoSort.Finished(previous.bank,success)end
end
function B.InterruptAutomaticSort()
    if job and job.automatic then stop()end
end
local function manualSlotInput(button)
    if job then stop()end
    if B.AutoSort then
        local parent=button:GetParent()
        B.AutoSort.ManualInput(parent==BankFrame or parent:GetID()>4)
    end
end
local function invalidatePlan()
    job.replans=(job.replans or 0)+1
    if not job.emptyBag and job.replans>3 then
        stop('Inventory keeps changing. Click Organize again after finishing other bag actions.')
        return false
    end
    job.plan,job.planning,job.planSignature=nil,nil,nil
    return true
end
local function retryEmptyBag(signature)
    if not job.emptyBag then return false end
    if job.retrySignature~=signature then job.retrySignature=signature;job.retries=0 end
    if job.retries>=3 then return false end
    job.retries=job.retries+1
    job.previous,job.expected,job.observed=nil,nil,nil
    job.wait=0
    invalidatePlan()
    return true
end
local function pickup(slot) PickupContainerItem(slot.bag,slot.slot) end
local function execute(action)
    -- These calls are synchronous cursor transactions; server locks are awaited later.
    local ok,err=pcall(function()
        pickup(action.source)
        local kind, id = GetCursorInfo()
        if kind~='item' or id~=action.source.item.id then error('Could not pick up the expected item.') end
        pickup(action.target)
        if GetCursorInfo() then pickup(action.source) end -- swapped item / partial-stack remainder
    end)
    if GetCursorInfo() then
        -- Return only to the original source, never clear/drop/delete cursor contents.
        pcall(pickup,action.source)
    end
    local holding=GetCursorInfo()
    -- An unconfirmed pickup can be retried from an unlocked snapshot as
    -- long as the item has already returned to the source and the cursor is free.
    if not ok and not holding and job.emptyBag then return false end
    if not ok or holding then
        stop('Bag sorting stopped. '..(ok and 'Place the held item in a free slot.' or tostring(err)),false,true)
        return false
    end
    return true
end
local function emptyBagOpen(bank)
    local unified=B.Unified
    if not unified then return false end
    if bank then return unified.BankOpen and unified.BankOpen() end
    return unified.open
end
function B.Organize(bank,automatic,emptyBag,remove)
    bank=bank==true
    if automatic and(not B.AutoSort or not B.AutoSort.CanRun(bank))then return false,'busy'end
    if not automatic and B.MerchantActionsPending()then E.Print('Wait for merchant actions to finish before organizing.');return false,'busy'end
    if bank and not bankOpen then E.Print('Open your bank before organizing it.');return end
    if not E.ModuleEnabled('bags') then E.Print('Enable Bags in /sui first.');return end
    if job then return end
    if InCombatLockdown() then E.Print('Organize bags after combat.');return end
    if GetCursorInfo() then E.Print('Put down the item on your cursor first.');return end
    if UnitIsDeadOrGhost('player') then E.Print('Organize bags while alive.');return end
    local s=settings()
    local keys=newInventoryKeys()
    local unified=not bank and unifiedEnabled(s)
    local bagLink
    if emptyBag then
        if emptyBag<1 or emptyBag>11 or isBankBag(emptyBag)~=bank then return end
        if not unifiedEnabled(s) or not emptyBagOpen(bank) or GetContainerNumSlots(emptyBag)<1 then return end
        if bank or remove then
            bagLink=GetInventoryItemLink('player',B.BagInventoryID(emptyBag))
            if not bagLink or (remove and not B.Unified.RemoveEmptyBag) then return end
        end
    end
    local slots,signature,layout,missing=snapshot(s,bank,keys,not automatic,unified)
    if automatic and not slots then return false,signature,missing end
    job={elapsed=0,wait=0,steps=0,layout=layout,bank=bank,unified=unified,automatic=automatic==true,keys=keys,emptyBag=emptyBag,
        bagLink=bagLink,removeBag=remove,
        mergeOnly=unifiedEnabled(s) and s.unified.categories==true}
    if automatic then job.initialSlots=slots;job.initialSignature=signature end
    if B.AutoSort then B.AutoSort.Started(bank,automatic)end
    driver:Show()
    if refreshFrames then refreshFrames() end
    return true
end
function B.OrganizeBank() B.Organize(true) end
function B.EmptyBag(bag,remove)
    if type(bag)=='number' and bag==math.floor(bag) and B.Organize(isBankBag(bag),false,bag,remove) then
        return true
    end
end

local function beginPlan(slots,s,signature)
    local planner=job.unified and B.PlanUnified or B.Plan
    local keys,emptyBag=job.keys,job.emptyBag
    local task={signature=signature}
    -- The virtual solver yields without touching the live inventory.
    local function checkpoint()
        task.steps=task.steps+1
        if task.steps>=384 or task.deadline and debugprofilestop()>=task.deadline then coroutine.yield() end
    end
    task.thread=coroutine.create(function()
        if emptyBag then return B.PlanEmptyBag(slots,emptyBag,keys) end
        if job.bank then return B.PlanBank(slots,s,keys,checkpoint,not job.automatic) end
        return planner(slots,s,keys,checkpoint)
    end)
    job.planning=task
end
local function advancePlan()
    local task=job.planning
    task.steps=0
    task.deadline=debugprofilestop and debugprofilestop()+3
    local ok,plan,reason=coroutine.resume(task.thread)
    if ok and coroutine.status(task.thread)~='dead' then return false end
    job.planning=nil
    if not ok or not plan then
        stop('Bag sorting stopped: '..tostring(ok and reason or plan))
        return false
    end
    if job.removeBag and (plan.remaining>0 or not plan.bagDestination)then
        local storage=job.bank and 'the bank' or 'the other bags'
        stop('Make room in '..storage..' for the contents and the bag itself.');return false
    end
    job.plan,job.index,job.planSignature=plan,1,task.signature
    return true
end

driver:SetScript('OnUpdate',function(_,dt)
    if not job then return end
    if job.bank and not bankOpen then stop('Bank sorting stopped: bank closed.');return end
    if job.emptyBag and not emptyBagOpen(job.bank) then
        stop(job.bank and 'Bag emptying stopped because One Bank closed.' or 'Bag emptying stopped because the bags closed.',true);return
    end
    if job.automatic and B.AutoSort and not B.AutoSort.CanRun(job.bank)then stop();return end
    job.elapsed=job.elapsed+dt;job.wait=job.wait+dt
    if not E.ModuleEnabled('bags') or InCombatLockdown() or UnitIsDeadOrGhost('player') then stop('Bag sorting stopped.');return end
    if GetCursorInfo() then stop('Bag sorting stopped: the cursor is occupied.');return end
    if job.elapsed>120 or job.steps>1000 then stop('Bag sorting stopped at its safety limit.');return end
    if job.wait<.03 then return end
    if job.bagLink and GetInventoryItemLink('player',B.BagInventoryID(job.emptyBag))~=job.bagLink then
        stop('Bag emptying stopped because the equipped bag changed.');return
    end
    if job.planning then
        if not advancePlan() then return end
        -- Verify the inventory again before applying the first planned move.
        job.wait=.03
    end
    local s=settings()
    if not job.emptyBag and job.mergeOnly~=(unifiedEnabled(s) and s.unified.categories==true)then stop();return end
    local available,sig,layout=snapshot(s,job.bank,job.keys,true,job.unified)
    if not available then
        if job.wait>(job.emptyBag and 10 or 5)then stop('Bag sorting stopped: items are locked or still loading. Try again.');end
        return
    end
    if job.layout and layout~=job.layout then stop('Bags changed. Click Organize again.');return end
    job.layout=layout
    if job.previous then
        if sig==job.previous then
            if job.wait>3 and not retryEmptyBag(sig)then
                stop(job.emptyBag and 'Bag emptying stopped after several unconfirmed moves.' or 'The last bag move was not confirmed. Click Organize to retry.')
            end
            return
        end
        -- Require a stable, unlocked inventory before issuing another transaction.
        if job.observed~=sig then job.observed=sig;job.stableAt=job.elapsed;return end
        if job.elapsed-job.stableAt<.02 then return end
    end
    if job.previous then
        if sig~=job.expected and not invalidatePlan() then return end
        job.previous=nil;job.expected=nil
        job.retrySignature,job.retries=nil,nil
    end
    if not job.plan then
        local slots
        if job.initialSignature==sig then slots=job.initialSlots end
        job.initialSlots=nil;job.initialSignature=nil
        if not slots then
            local verified
            slots,verified=snapshot(s,job.bank,job.keys,false,job.unified)
            if not slots then
                if job.wait>5 then stop('Bag sorting stopped: items are locked or still loading. Try again.') end
                return
            end
            if verified~=sig then return end
        end
        beginPlan(slots,s,sig)
        if not advancePlan() then return end
    end
    if job.planSignature then
        if job.planSignature~=sig then invalidatePlan();return end
        job.planSignature=nil
        local plan=job.plan
        B.lastPlan={plannedMoves=plan.plannedMoves,baselineMoves=plan.baselineMoves,fallback=plan.fallback,replans=job.replans or 0}
    end
    local action=job.plan.actions[job.index]
    local expected=action and action.before or job.plan.target
    if expected~=sig then invalidatePlan();return end
    if not action then
        -- Only the affinity path needs item categories for its final status.
        local slots,finalSignature,finalLayout=snapshot(s,job.bank,job.keys,job.unified,job.unified)
        if not slots then
            if job.wait>5 then stop('Bag sorting stopped: items are locked or still loading. Try again.') end
            return
        end
        if finalLayout~=layout then stop('Bags changed. Click Organize again.');return end
        if finalSignature~=sig then invalidatePlan();return end
        if job.emptyBag then
            if job.removeBag then
                local bag,link,dest=job.emptyBag,job.bagLink,job.plan.bagDestination
                stop(nil,true)
                B.Unified.RemoveEmptyBag(bag,link,dest.bag,dest.slot)
                return
            end
            local left=job.plan.remaining
            local storage=job.bank and 'the rest of the bank' or 'the other carried bags'
            stop(left==0 and 'Bag is empty.' or (left..' stack(s) remain. No compatible space in '..storage..'.'),true)
            return
        end
        if job.mergeOnly then stop('Stacks combined.',true);return end
        if job.unified then stop('Bags organized.',true);return end
        local overflow,unplaced=0,0
        for _,slot in ipairs(slots) do
            if slot.item and not slot.frozen and not (slot.item.id==6948 and slot.bag==0 and slot.slot==B.HearthstoneSlot(s)) then
                local rank=B.Rank(s,slot.item,slot.bag)
                if rank>=1000 then unplaced=unplaced+1 elseif rank>=100 then overflow=overflow+1 end
            end
        end
        stop((job.bank and 'Bank organized.' or 'Bags organized.')..((overflow+unplaced)>0 and (' '..overflow..' stack(s) in overflow; '..unplaced..' could not reach an assigned bag.') or ''),true)
        return
    end
    job.index=job.index+1
    job.previous=sig;job.expected=action.after;job.observed=nil;job.wait=0;job.steps=job.steps+1
    execute(action)
end)

local menu
local function changeBag(bag, category, value)
    if job then stop('Bag rules changed. Click Organize to apply them.');end
    local s=settings();local key=tostring(bag)
    if category=='none' or category=='all' then
        for _,c in ipairs(categories) do s.affinities[key][c]=category=='all' end
        if category=='none' then s.overflow[key]=false end
    elseif category=='overflow' then s.overflow[key]=value
    else s.affinities[key][category]=value end
end
function B.OpenAffinityMenu(bag, anchor)
    if not bag or bag<0 or bag>4 or not showAffinities() then return end
    if not menu then
        menu=CreateFrame('Frame','EpochModsBagAffinityMenu',UIParent,'UIDropDownMenuTemplate')
        UIDropDownMenu_Initialize(menu,function(_,level)
            if menu.bag==nil then return end
            local id=menu.bag;local key=tostring(id);local s=settings()
            local title=UIDropDownMenu_CreateInfo();title.text=bagName(id)..' affinities';title.isTitle=true;title.notCheckable=true
            UIDropDownMenu_AddButton(title,level)
            local function add(category,label,checked)
                local info=UIDropDownMenu_CreateInfo()
                info.text=label;info.checked=checked;info.isNotRadio=true;info.keepShownOnClick=true
                info.func=function()
                    local current=settings()
                    local selected=category=='overflow' and current.overflow[key] or current.affinities[key][category]
                    changeBag(id,category,not selected)
                    -- Rebuild so None/All and all individual checkmarks stay in sync.
                    CloseDropDownMenus()
                    ToggleDropDownMenu(1,nil,menu,menu.anchor,0,0)
                end
                UIDropDownMenu_AddButton(info,level)
            end
            add('none','None (leave this bag untouched)',not active(s,id))
            add('all','All categories',affinityCount(s,id)==#categories)
            for _,c in ipairs(categories) do add(c,labels[c],s.affinities[key][c]) end
            add('overflow','Accept overflow',s.overflow[key])
        end,'MENU')
    end
    menu.bag=bag;menu.anchor=anchor or UIParent
    ToggleDropDownMenu(1,nil,menu,menu.anchor,0,0)
end
function B.OpenSettings()
    if E.OpenConfig then E.OpenConfig() end
    if E.SelectConfigTab then E.SelectConfigTab(7) end
end
function B.ResetAffinities()
    if job then stop('Bag rules reset.');end
    local s=settings();s.affinities=nil;s.overflow=nil;settings()
    E.Print('Default bag affinities restored.')
end
function B.ApplySettings()
    settings()
    B.ApplyVisualSetting('backgroundOpacity')
    B.ApplyLootGlow()
    if job then stop('Bag settings changed. Click Organize again.');end
    if menu and not showAffinities() then CloseDropDownMenus() end
    if refreshFrames then refreshFrames() end
    if E.EquipmentBorders then E.EquipmentBorders.Refresh()end
end
local function tooltip(self, heading, detail)
    GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(heading)
    GameTooltip:AddLine(detail,1,1,1,true);GameTooltip:Show()
end
local function setShown(frame,shown) if shown then frame:Show() else frame:Hide() end end
local function attach(frame)
    if frame.epochBagAffinity then return end
    local portrait=frame==BankFrame and frame or _G[frame:GetName()..'Portrait']
    if not portrait then return end
    if B.Unified and B.Unified.BindTitle then
        local title=frame==BankFrame and (BankFrameTitleText or BankFrameTitle)or _G[frame:GetName()..'Name']
        B.Unified.BindTitle(frame,title)
    end
    local icon=CreateFrame('Button',nil,frame)
    icon:SetAllPoints(portrait);icon:SetFrameLevel(frame:GetFrameLevel()+3)
    icon:SetScript('OnClick',function(self)B.OpenAffinityMenu(frameBag(self:GetParent()),self)end)
    icon:SetScript('OnEnter',function(self)
        local bag=frameBag(self:GetParent());local s=settings();local selected={}
        if frame~=BankFrame then
            local glow=self.portraitGlow
            if not glow then
                glow=self:CreateTexture(nil,'HIGHLIGHT');glow:SetAllPoints(portrait)
                glow:SetBlendMode('ADD');glow:SetAlpha(.42);self.portraitGlow=glow
            end
            local asset=portrait.GetTexture and portrait:GetTexture()
            if asset and SetPortraitToTexture then SetPortraitToTexture(glow,asset)
            elseif SetBagPortraitTexture then SetBagPortraitTexture(glow,bag)end
            glow:Show()
        end
        for _,c in ipairs(categories) do if s.affinities[tostring(bag)][c] then selected[#selected+1]=labels[c] end end
        if s.overflow[tostring(bag)] then selected[#selected+1]='Overflow' end
        tooltip(self,bagName(bag)..' affinities',(#selected>0 and table.concat(selected,', ') or 'None: left untouched')..'\nClick to select categories.')
    end)
    icon:SetScript('OnLeave',function(self)
        if self and self.portraitGlow then self.portraitGlow:Hide()end
        GameTooltip:Hide()
    end)
    icon:SetScript('OnHide',function(self)if self.portraitGlow then self.portraitGlow:Hide()end end)
    local organize=E.CreateToolbarButton(frame,'sort')
    -- The original 3.3.5 bank uses BankCloseButton, unlike bag frames.
    local close=(frame==BankFrame and BankCloseButton) or _G[frame:GetName()..'CloseButton']
    -- Native BankFrame title is centered 23px below its top (335 XML).
    -- Anchor to that header band, independently of the oversized close button.
    if frame==BankFrame then organize:SetPoint('RIGHT',frame,'TOPRIGHT',-62,-23)
    elseif close then organize:SetPoint('RIGHT',close,'LEFT',-2,0)
    else organize:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-33,-8) end
    organize:SetFrameLevel(frame:GetFrameLevel()+3)
    organize:RegisterForClicks('LeftButtonUp','RightButtonUp')
    organize:SetScript('OnClick',function(_,mouse)if mouse=='RightButton' then B.OpenSettings() else B.Organize(frameBag(frame)==-1 or frameBag(frame)>4) end end)
    organize:SetScript('OnEnter',function(self)
        local bank=frameBag(frame)==-1
        local detail='Left-click: organize this storage only.\nRight-click: bag and bank settings.'
        if not bank and showAffinities() then detail=detail..'\nClick each portrait to choose affinities.' end
        tooltip(self,job and 'Organizing...' or (bank and 'Organize bank' or 'Organize bags'),detail)
    end)
    organize:SetScript('OnLeave',function()GameTooltip:Hide()end)
    organize:SetScript('OnHide',function(self)if GameTooltip:GetOwner()==self then GameTooltip:Hide()end end)
    frame.epochBagAffinity=icon;frame.epochBagOrganize=organize
    frame:HookScript('OnHide',function()
        if menu and menu.anchor==icon then CloseDropDownMenus() end
    end)
end
refreshFrames=function()
    local affinities=showAffinities()
    for i=0,(NUM_CONTAINER_FRAMES or 13) do
        local frame=i==0 and BankFrame or _G['ContainerFrame'..i]
        if frame then
            attach(frame)
            local id=frameBag(frame)
            local show=E.ModuleEnabled('bags') and (id>=0 and id<=4 or bankOpen and (id==-1 or id>=5 and id<=11))
            if show then
                local count=frame==BankFrame and NUM_BANKGENERIC_SLOTS or frame.size
                local prefix=frame:GetName()..'Item'
                for slot=1,count or 0 do
                    local button=_G[prefix..slot]
                    if button and not button.epochSortInput then
                        -- Give native drag and click handling ownership before the next sort move.
                        button:HookScript('OnMouseDown',manualSlotInput)
                        button.epochSortInput=true
                    end
                end
            end
            if B.DestroyItems and frame~=BankFrame then
                B.DestroyItems.UpdateBackpackButton(frame,show and affinities and id==0 and frame:IsShown())
            end
            if frame.epochBagAffinity then
                setShown(frame.epochBagAffinity,show and affinities and id>=0 and id<=4)
                setShown(frame.epochBagOrganize,show and (id==0 or id==-1 and not (B.Unified and B.Unified.Categorized())))
                if job or InCombatLockdown() then frame.epochBagOrganize:Disable() else frame.epochBagOrganize:Enable() end
            end
        end
    end
end
B.RefreshBagControls=refreshFrames
driver:RegisterEvent('PLAYER_LOGIN');driver:RegisterEvent('PLAYER_REGEN_DISABLED');driver:RegisterEvent('PLAYER_REGEN_ENABLED')
driver:RegisterEvent('BANKFRAME_OPENED');driver:RegisterEvent('BANKFRAME_CLOSED')
driver:SetScript('OnEvent',function(_,event)
    if event=='BANKFRAME_OPENED' then bankOpen=true end
    if event=='BANKFRAME_CLOSED' then
        bankOpen=false
        if job and job.bank then stop('Bank sorting stopped: bank closed.') end
        if menu then CloseDropDownMenus() end
    end
    if event=='PLAYER_LOGIN' then
        settings()
        B.ApplyVisualSetting('backgroundOpacity')
        hooksecurefunc('ContainerFrame_GenerateFrame',function(frame)
            applyBagBackground(frame,B.BackgroundOpacity())
            refreshFrames()
        end)
    end
    if event=='BANKFRAME_OPENED'then applyBagBackground(BankFrame,B.BackgroundOpacity())end
    if event=='PLAYER_REGEN_DISABLED' and job then stop('Bag sorting stopped for combat.');end
    refreshFrames()
end)

local schema={title='Bag organizer',description='Organize carried bags and bank storage independently. The unified bag window and bank each sort as one container. With separate bags, click a bag portrait to choose affinities. None leaves that bag untouched.',sections={},
    actions={{label='Restore default affinities',method='ResetAffinities',visible=showAffinities}}}
schema.sections[1]={title='Hearthstone position',fields={{key='hearthstoneCorner',label='Backpack corner',type='select',default='topleft',
    options={topleft='Top left (default)',topright='Top right',bottomleft='Bottom left',bottomright='Bottom right',off='Do not pin'},
    tooltip='Organize keeps the Hearthstone in this backpack corner, even when that bag is set to None. Other bag affinities stay unchanged.'}}}
schema.sections[2]={title='Sorting',fields={{key='autoSort',label='Automatically organize bags and bank',type='toggle',default=true,
    tooltip='Opening a bag, bank, or merchant requests one automatic sort, at most once every 30 seconds per inventory. Merchants wait for repairs and junk sales to finish. Loot never starts a sort by itself. Manual Organize remains available.'},
    {key='groupSimilar',label='Group similar items',type='toggle',default=true,
    tooltip='Group carried items by category and keep equipment for the same character-sheet slot together. The unified window groups across the entire inventory. Separate bags follow bag affinities and overflow rules.'},
    {key='qualityFirst',label='Higher quality first',type='toggle',default=true,
    tooltip='Within each equipment slot, sort higher rarity first. For other categories, rarity comes before subtype. Equipment wins affinity ties against Miscellaneous in shared preferred bags, even with grouping off.'},
    {key='sortByValue',label='Sort by value within each group',type='toggle',default=true,
    tooltip='Within equal-quality subgroups when quality sorting is enabled: highest vendor value per item first, then item level and required level, then name. Stack size does not change an item tier. This does not use auction-house prices.'}}}
schema.sections[3]={title='Equipment quality borders',fields={{key='equipmentQualityBorders',label='Equipment quality borders',type='toggle',default=true,
    tooltip='Adds equipment quality borders in bags, the bank, the character sheet, and the native equipment flyout.'},
    {key='excludeBagBarQualityBorders',label='Skip equipped bag buttons',type='toggle',default=true,
    tooltip='Hide Storm UI quality borders on the equipped bag buttons beside the action bars and on bank bag-slot buttons. Items inside bags and bank storage keep their quality borders. Uncheck to decorate equipped bag buttons too.'}}}
schema.sections[4]={id='newLootGlow',title='New loot',fields={{key='newLootGlow',label='Glow on newly looted items',type='toggle',default=true,
    tooltip='A glint travels around each new stack until you hover over it. Reduced motion keeps the glow still.'}}}
for _,bag in ipairs(inventoryBags) do
    local fields={}
    for _,c in ipairs(categories) do
        fields[#fields+1]={key='affinities.'..bag..'.'..c,label=labels[c],type='toggle',default=not not defaults[bag][c]}
    end
    fields[#fields+1]={key='overflow.'..bag,label='Accept overflow',type='toggle',default=bag==0}
    schema.sections[#schema.sections+1]={title=bagName(bag)..' affinities',fields=fields,visible=showAffinities}
end
if E.CPA and E.CPA.RegisterModule then E.CPA.RegisterModule('bags',B,schema) end
SLASH_EPOCHBAGS1='/epochbags'
SlashCmdList.EPOCHBAGS=function(message)
    local id,category=message:match('^item%s+(%d+)%s+(%a+)%s*$')
    if id then
        if category=='auto' then settings().overrides[id]=nil
        elseif labels[category] then settings().overrides[id]=category
        else E.Print('Categories: quest, consumables, profession, equipment, misc, auto.');return end
        if job then stop('Item rule changed. Click Organize again.');end
        E.Print('Item '..id..' category: '..category..'.')
    elseif message=='sort' then B.Organize()
    elseif message=='bank' then B.OrganizeBank()
    elseif message=='report' then B.Report()
    else B.OpenSettings() end
end

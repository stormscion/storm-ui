local E = EpochModsStormscion
local B = E.StormBar
local widgets, order = B.widgets, B.order

local function icon(name) return [[Interface\Icons\]]..name end
local function flag(value) return value==true or value==1 end
local function nonempty(value) return value and value~='' and value or nil end
local function combat() return InCombatLockdown and flag(InCombatLockdown()) end
local function now() return GetTime and GetTime() or 0 end
local function percent(value, maximum)
    return ('%d%%'):format(math.min(100,math.floor(value*100/maximum)))
end
local function fraction(value, maximum) return value..'/'..maximum end
local function join(a,b)
    if a and b and a~=b then return a..' · '..b end
    return a or b
end
local function describe(label,value)
    if label and value then return label..' '..value end
    return label or value
end

local function widget(id,name,texture,value,secondary,choices)
    local entry = {
        name=name, icon=texture, values=choices or {}, defaultValue=value,
        defaultSecondary=secondary,
    }
    widgets[id] = entry
    order[#order+1] = id
    return entry
end

local function coins(amount, exact, plus)
    local n=math.abs(amount)
    local gold=math.floor(n/10000)
    local silver=math.floor(n/100)%100
    local copper=n%100
    local sign=amount<0 and '-' or plus and amount>0 and '+' or ''
    if gold>=1000 and not exact then return sign..('%.1fkg'):format(n/10000000) end
    local parts={}
    if gold>0 then parts[#parts+1]=gold..'g' end
    if silver>0 then parts[#parts+1]=silver..'s' end
    if copper>0 and (exact or #parts==0) then parts[#parts+1]=copper..'c' end
    return sign..(#parts>0 and table.concat(parts,' ') or '0c')
end

local function bagName(id)
    return GetBagName and nonempty(GetBagName(id)) or (id==0 and 'Backpack' or 'Bag '..id)
end
local backpack=[[Interface\Buttons\Button-Backpack-Up]]
local equippedBag=icon('INV_Misc_Bag_10')
local stormBag=icon('INV_Misc_Bag_08')
local function bagIcon(id)
    if id>0 and GetInventoryItemTexture and ContainerIDToInventoryID then
        return GetInventoryItemTexture('player',ContainerIDToInventoryID(id))
    end
    return id==0 and backpack or nil
end

local function bagCounts(tooltip)
    if not GetContainerNumSlots or not GetContainerNumFreeSlots then return end
    local free,total,specialFree,specialTotal=0,0,0,0
    for id=0,NUM_BAG_SLOTS or 4 do
        local size=GetContainerNumSlots(id)
        if size and size>0 then
            local slots,family=GetContainerNumFreeSlots(id)
            if type(slots)~='number' then return end
            if family and family~=0 then
                specialFree,specialTotal=specialFree+slots,specialTotal+size
            else
                free,total=free+slots,total+size
            end
            if tooltip then
                tooltip:AddDoubleLine(bagName(id),fraction(slots,size)..(family and family~=0 and ' specialty free' or ' free'))
            end
        end
    end
    if total>0 then return free,total,specialFree,specialTotal end
end

local function markedJunk()
    local bags=E.Bags
    if not bags or not (bags.IsMarkedVendorJunk or bags.IsMarkedDestroyJunk)
        or not GetContainerItemInfo or not GetContainerItemLink then return end
    local count,value,unknown=0,0,0
    for id=0,NUM_BAG_SLOTS or 4 do
        for slot=1,GetContainerNumSlots(id) or 0 do
            local link=GetContainerItemLink(id,slot)
            local item=link and tonumber(link:match('item:(%d+)'))
            local sale=item and bags.IsMarkedVendorJunk and bags.IsMarkedVendorJunk(item)
            if sale or item and bags.IsMarkedDestroyJunk and bags.IsMarkedDestroyJunk(item) then
                local _,quantity=GetContainerItemInfo(id,slot)
                if quantity then
                    count=count+quantity
                    if sale then
                        local price=GetItemInfo and select(11,GetItemInfo(link))
                        if price then value=value+price*quantity else unknown=unknown+quantity end
                    end
                end
            end
        end
    end
    return count,value,unknown
end

local bags=widget('bags','Bags',backpack,'free','usedTotal',{
    {'free','Free slots'},{'freeTotal','Free / total'},{'usedTotal','Used / total'},{'percent','Percent full'},
})
bags.icons={{backpack,'Backpack'},{equippedBag,'Equipped bag'},{stormBag,'Storm bag'}}
bags.resolveIcon=function(choice)
    if choice~=equippedBag then return choice end
    for id=1,NUM_BAG_SLOTS or 4 do
        local texture=bagIcon(id)
        if texture then return texture end
    end
    return backpack
end
bags.read=function(key,free,total)
    if not total then return end
    if key=='freeTotal' then return fraction(free,total),'Free slots' end
    if key=='usedTotal' then return fraction(total-free,total),'Used slots' end
    if key=='percent' then return percent(total-free,total),'Bags full' end
    return tostring(free),nil,free==1 and '1 slot free' or free..' slots free'
end
bags.data=bagCounts
bags.tooltip=function(tooltip)
    local free,total,specialFree,specialTotal=bagCounts(tooltip)
    if not total then tooltip:AddLine('Bag capacity unavailable'); return end
    tooltip:AddDoubleLine('Usable capacity',fraction(free,total)..' free')
    if specialTotal>0 then tooltip:AddDoubleLine('Specialty storage',fraction(specialFree,specialTotal)..' free') end
    local count,value,unknown=markedJunk()
    if count then
        tooltip:AddDoubleLine('Marked junk',tostring(count))
        if count>0 then tooltip:AddDoubleLine('Known vendor value',coins(value,true)) end
        if unknown>0 then tooltip:AddDoubleLine('Vendor price pending',tostring(unknown)) end
    end
end
bags.available=function() return OpenAllBags~=nil or ToggleBackpack~=nil end
bags.click=function()
    if IsOptionFrameOpen and flag(IsOptionFrameOpen()) then return end
    local unified=E.Bags and E.Bags.Unified
    if unified and unified.open and unified.Close then unified.Close()
    elseif OpenAllBags then OpenAllBags()
    elseif ToggleBackpack then ToggleBackpack() end
end

local function money()
    local session=E.MoneySession
    local amount,gained,spent
    if session then amount,gained,spent=session.Read() end
    if amount==nil and GetMoney then amount=GetMoney() end
    return amount,gained and spent and gained-spent
end
local gold=widget('gold','Gold',[[Interface\MoneyFrame\UI-GoldIcon]],'abbreviated','session',{
    {'exact','Exact coins'},{'abbreviated','Abbreviated'},{'gold','Gold only'},{'session','Session change'},
})
gold.data=money
gold.read=function(key,amount,net)
    if key=='session' then return net and coins(net,false,true),'Session change' end
    if amount==nil then return end
    if key=='gold' then return math.floor(amount/10000)..'g' end
    return coins(amount,key=='exact')
end
gold.tooltip=function(tooltip)
    if E.MoneySession and E.MoneySession.Tooltip(tooltip) then return end
    local amount=money()
    if amount then tooltip:AddDoubleLine('On hand',coins(amount,true))
    else tooltip:AddLine('Money unavailable') end
end
gold.pin=true

local gear=widget('gear','Gear Rack',icon('INV_Chest_Plate04'),'set','queued',{
    {'set','Equipped set'},{'queued','Queued set'},
})
local function rack() return E.GearRack or E.ItemRackIntegration end
local function wornSet()
    local host,runtime=rack(),E.GearRackRuntime
    if not host or not host.AppendMinimapSets or runtime and runtime.active==false then return end
    local pending=host.queuedSet or runtime and runtime.transaction and runtime.transaction.request
    local name=host.minimapSet
    if pending then name=pending.previousSet
    elseif not name and host.GetEquippedSet then name=host.GetEquippedSet() end
    local data=runtime and runtime.Data and runtime.Data()
    local set=name and data and data.sets[name]
    return name,pending and pending.name,set and set.icon
end
gear.data=wornSet
gear.read=function(key,name,pending)
    if key=='queued' then return pending and pending..' (queued)','Gear Rack' end
    if not gear.available() then return end
    return name or 'No set', 'Gear Rack'
end
gear.dynamicIcon=function(_,_,texture) return texture end
gear.icons={{gear.icon,'Gear Rack'}}
gear.available=function()
    local host=rack()
    return host and host.AppendMinimapSets and host.EquipMinimapSet and
        (not host.Available or host.Available()) and (not host.GetSwapProfile or host.GetSwapProfile()) and true
end
local function gearOptions()
    local entries={}
    if gear.available() then rack().AppendMinimapSets(entries) end
    return entries
end
local function gearAction(value)
    local host=rack()
    if not gear.available() then return end
    if value=='gearCancel' then return host.CancelMinimapSet and host.CancelMinimapSet() end
    return host.EquipMinimapSet(value:sub(6))
end
gear.tooltip=function(tooltip)
    local name,pending=wornSet()
    if not gear.available() then tooltip:AddLine('Gear Rack is unavailable'); return end
    tooltip:AddDoubleLine('Equipped set',name or 'No set')
    if pending then tooltip:AddDoubleLine('Queued set',pending) end
    for _,entry in ipairs(gearOptions()) do
        if not entry.heading and entry.value~='gearCancel' and not entry.selected then tooltip:AddLine(entry.label) end
    end
end
gear.click=function(anchor)
    if not anchor or not E.ResourceChoiceMenu then return end
    local options=gearOptions()
    if #options>0 then E.ResourceChoiceMenu(anchor,options,nil,gearAction,true) end
end

local function zones()
    local zone=GetRealZoneText and nonempty(GetRealZoneText()) or GetZoneText and nonempty(GetZoneText())
    local subzone=GetSubZoneText and nonempty(GetSubZoneText())
    if subzone~=zone then return subzone,zone end
    return nil,zone
end
local mapNames={}
local function position()
    if not GetPlayerMapPosition or not GetMapZones or not GetCurrentMapContinent or not GetCurrentMapZone then return end
    if (IsInInstance and flag(IsInInstance())) or
        (GetCurrentMapDungeonLevel and (GetCurrentMapDungeonLevel() or 0)>0) then return end
    local _,zone=zones()
    local continent,index=GetCurrentMapContinent(),GetCurrentMapZone()
    if not zone or not continent or continent<=0 or not index or index<=0 then return end
    -- The legacy coordinates are relative to the currently selected map.
    if not mapNames[continent] then mapNames[continent]={GetMapZones(continent)} end
    if mapNames[continent][index]~=zone then return end
    local x,y=GetPlayerMapPosition('player')
    if type(x)=='number' and type(y)=='number' and x>=0 and y>=0 and x<=1 and y<=1 and (x>0 or y>0) then
        return x*100,y*100,zone
    end
end
local function mapAvailable() return WorldMapFrame and ToggleFrame~=nil end
local function toggleMap() ToggleFrame(WorldMapFrame) end
local zone=widget('zone','Zone',icon('INV_Misc_Map_01'),'both','zone',{
    {'subzone','Subzone'},{'zone','Zone'},{'both','Subzone and zone'},
})
zone.data=zones
zone.read=function(key,subzone,area)
    if key=='zone' then return area end
    if key=='subzone' then return subzone or area end
    return join(subzone,area)
end
zone.available,zone.click=mapAvailable,toggleMap
zone.tooltip=function(tooltip)
    local subzone,area=zones()
    if area then tooltip:AddDoubleLine('Zone',area) end
    if subzone then tooltip:AddDoubleLine('Subzone',subzone) end
    local pvp,ffa,faction
    if GetZonePVPInfo then pvp,ffa,faction=GetZonePVPInfo() end
    if pvp then
        local names={friendly='Friendly',hostile='Hostile',contested='Contested',sanctuary='Sanctuary',arena='Arena',combat='Combat zone'}
        tooltip:AddDoubleLine('Territory',join(names[pvp] or pvp,nonempty(faction)))
    end
    local x,y=position()
    if x then tooltip:AddDoubleLine('Coordinates',('%.2f, %.2f'):format(x,y)) end
    if GetInstanceInfo then
        local name,kind,_,difficulty=GetInstanceInfo()
        if kind and kind~='none' then
            tooltip:AddDoubleLine('Instance',nonempty(name) or kind)
            if nonempty(difficulty) then tooltip:AddDoubleLine('Difficulty',difficulty) end
        end
    end
end

local perf={}
local function memory()
    if not (UpdateAddOnMemoryUsage and GetNumAddOns and GetAddOnInfo and GetAddOnMemoryUsage) then return end
    local time=now()
    if perf.memory and time-perf.memory.time<15 then return perf.memory end
    UpdateAddOnMemoryUsage()
    local total,addons,measured=0,{},false
    for i=1,GetNumAddOns() do
        if not IsAddOnLoaded or flag(IsAddOnLoaded(i)) then
            local name,title=GetAddOnInfo(i)
            local kb=GetAddOnMemoryUsage(i)
            if name and type(kb)=='number' then
                measured=true
                total=total+kb
                addons[#addons+1]={name=nonempty(title) or name,kb=kb}
            end
        end
    end
    table.sort(addons,function(a,b)
        if a.kb==b.kb then return a.name<b.name end
        return a.kb>b.kb
    end)
    perf.memory={total=measured and total or nil,addons=addons,time=time}
    perf.memoryRefresh=false
    return perf.memory
end
local function mib(kb) return ('%.1f MiB'):format(kb/1024) end
local function ms(value) return value and ('%d ms'):format(value) end
local performance=widget('performance','Performance',icon('INV_Gizmo_02'),'combined','latency',{
    {'fps','FPS'},{'latency','Latency'},{'memory','Addon memory'},{'combined','FPS and latency'},
})
performance.read=function(key)
    if key=='memory' then
        perf.memoryOnBar=true
        local sample=memory()
        return sample and sample.total and mib(sample.total),'Addon memory'
    end
    local fps=perf.fps and perf.fps..' FPS'
    local latency=ms(perf.world or perf.home)
    if key=='fps' then return fps,nil,fps and 'Frame rate '..fps end
    if key=='latency' then return latency,'Latency' end
    return join(fps,latency)
end
performance.pin=true
performance.pinAction={label='Diagnostics',icon=performance.icon,click=function()
    if E.OpenDiagnostics and not combat() then E.OpenDiagnostics() end
end}
performance.tooltip=function(tooltip)
    if perf.fps then tooltip:AddDoubleLine('Frame rate',perf.fps..' FPS') end
    if perf.home then tooltip:AddDoubleLine(perf.world and 'Home latency' or 'Latency',ms(perf.home)) end
    if perf.world then tooltip:AddDoubleLine('World latency',ms(perf.world)) end
    if perf.download then tooltip:AddDoubleLine('Download',('%.2f KB/s'):format(perf.download)) end
    if perf.upload then tooltip:AddDoubleLine('Upload',('%.2f KB/s'):format(perf.upload)) end
    if perf.netAt then tooltip:AddDoubleLine('Network sample',('%ds ago'):format(math.max(0,now()-perf.netAt))) end
    local sample=memory()
    if sample and sample.total then
        tooltip:AddDoubleLine('Addon memory',mib(sample.total))
        tooltip:AddDoubleLine('Memory sample',('%ds ago'):format(math.max(0,now()-sample.time)))
        for i=1,math.min(5,#sample.addons) do
            local addon=sample.addons[i]
            tooltip:AddDoubleLine(addon.name,mib(addon.kb))
        end
    else tooltip:AddLine('Addon memory unavailable') end
    if E.OpenDiagnostics then tooltip:AddLine('Diagnostics: /sui diagnostics') end
end

local clocks={}
local function readClocks()
    local localTime=date and date('%H:%M')
    local h,m
    if GetGameTime then h,m=GetGameTime() end
    return localTime,h and m and ('%02d:%02d'):format(h,m)
end
local clock=widget('clock','Clock',icon('INV_Misc_PocketWatch_01'),'local','source',{
    {'local','Local time'},{'realm','Realm time'},{'source','Time source'},
})
clock.read=function(key,_,_,_,_,_,primary)
    if key=='source' then
        if primary=='realm' and clocks.realm then return 'Realm' end
        return primary~='realm' and clocks.localTime and 'Local' or nil
    end
    if key=='realm' then return clocks.realm,'Realm time' end
    return clocks.localTime,'Local time'
end
clock.tooltip=function(tooltip)
    local localTime,realm=readClocks()
    if localTime then tooltip:AddDoubleLine('Local time',localTime) end
    if realm then tooltip:AddDoubleLine('Realm time',realm) end
    if date then tooltip:AddLine(date('%A, %d %B %Y')) end
    if not ToggleCalendar then tooltip:AddLine('Calendar unavailable') end
end
clock.click=function() if ToggleCalendar then ToggleCalendar() end end

local function native(id,name,texture,binding,button,action,argument)
    local launcher=widget(id,name,texture)
    launcher.binding=binding
    launcher.available=function()
        local micro=_G[button]
        return type(_G[action])=='function' and (not micro or not micro.IsEnabled or flag(micro:IsEnabled()))
    end
    launcher.click=function() _G[action](argument) end
    return launcher
end
local menu=widget('menu',MAINMENU_BUTTON or 'Menu',icon('INV_Misc_Gear_01'))
menu.binding='TOGGLEGAMEMENU'
menu.available=function() return GameMenuFrame and ShowUIPanel and HideUIPanel and true end
menu.click=function()
    -- ToggleGameMenu follows Escape and can invoke protected spell/target actions.
    local closing=GameMenuFrame:IsShown()
    if PlaySound then PlaySound(closing and 'igMainMenuQuit' or 'igMainMenuOpen') end
    if closing then HideUIPanel(GameMenuFrame) else ShowUIPanel(GameMenuFrame) end
    if UpdateMicroButtons then UpdateMicroButtons() end
end
local storm=widget('storm','Storm UI',icon('Trade_Engineering'))
storm.available=function() return E.OpenConfig~=nil end
storm.click=function() E.OpenConfig() end

local durability=widget('durability','Durability',icon('Trade_BlackSmithing'),'lowest','damaged',{
    {'lowest','Lowest equipped'},{'damaged','Damaged slots'},
})
local durabilitySlots={
    'INVTYPE_HEAD','INVTYPE_NECK','INVTYPE_SHOULDER','INVTYPE_BODY','INVTYPE_CHEST',
    'INVTYPE_WAIST','INVTYPE_LEGS','INVTYPE_FEET','INVTYPE_WRIST','INVTYPE_HAND',
    'INVTYPE_FINGER','INVTYPE_FINGER','INVTYPE_TRINKET','INVTYPE_TRINKET','INVTYPE_CLOAK',
    'INVTYPE_WEAPONMAINHAND','INVTYPE_WEAPONOFFHAND','INVTYPE_RANGED','INVTYPE_TABARD',
}
local function equippedDamage(tooltip)
    if not GetInventoryItemDurability then return end
    local lowest,damaged=nil,0
    for slot,label in ipairs(durabilitySlots) do
        local current,maximum=GetInventoryItemDurability(slot)
        if current and maximum and maximum>0 then
            lowest=math.min(lowest or 1,current/maximum)
            if current<maximum then
                damaged=damaged+1
                if tooltip then tooltip:AddDoubleLine(_G[label] or ('Slot '..slot),percent(current,maximum)) end
            end
        end
    end
    return lowest,damaged
end
durability.data=equippedDamage
durability.read=function(key,lowest,damaged)
    if not lowest then return end
    if key=='damaged' then return tostring(damaged),'Damaged slots' end
    return percent(lowest,1),'Lowest durability'
end
durability.available=function() return ToggleCharacter~=nil end
durability.click=function() ToggleCharacter('PaperDollFrame') end
durability.tooltip=function(tooltip)
    local lowest,damaged=equippedDamage(tooltip)
    if lowest then
        tooltip:AddDoubleLine('Lowest equipped',percent(lowest,1))
        tooltip:AddDoubleLine('Damaged slots',tostring(damaged))
    else tooltip:AddLine('No equipped durability data') end
    if MerchantFrame and MerchantFrame:IsShown() and CanMerchantRepair and flag(CanMerchantRepair()) and GetRepairAllCost then
        local cost=GetRepairAllCost()
        if type(cost)=='number' then tooltip:AddDoubleLine('Repair estimate',coins(cost,true)) end
    end
end

local function reputationData()
    if GetWatchedFactionInfo then return GetWatchedFactionInfo() end
end
local function standingText(standing)
    return standing and _G['FACTION_STANDING_LABEL'..standing]
end
local function reputationValue(key,name,standing,low,high,current)
    if not name then return end
    if key=='standing' then return standingText(standing),'Standing' end
    if key=='faction' then return name end
    if not (low and high and current) then return name end
    local maximum=high-low
    local progress
    if maximum>0 then progress=percent(math.max(0,current-low),maximum) end
    if key=='progress' then return progress or standingText(standing),'Reputation' end
    return join(name,progress or standingText(standing))
end
local function questDone(value) return value==true or type(value)=='number' and value>0 end
local function readyCount(completed,partial)
    if not completed or partial and completed==0 then return end
    return tostring(completed)..(partial and '+' or '')
end
local function questData(ready,tracked)
    if not (GetNumQuestLogEntries and GetQuestLogTitle) then return end
    local rows,count=GetNumQuestLogEntries()
    if not rows then return end
    local completed,observed=0,0
    for i=1,rows do
        local title,_,_,_,header,_,done=GetQuestLogTitle(i)
        if title and not flag(header) then
            observed=observed+1
            if questDone(done) then
                completed=completed+1
                if ready then ready[#ready+1]=title end
            end
        end
    end
    if tracked and GetNumQuestWatches and GetQuestIndexForWatch then
        for i=1,GetNumQuestWatches() do
            local index=GetQuestIndexForWatch(i)
            local title=index and index>0 and GetQuestLogTitle(index)
            if title then tracked[#tracked+1]=title end
        end
    end
    return count or observed,completed,count and observed<count
end

local xp=widget('xp','Experience',icon('Spell_Arcane_StarFire'),'combined','remaining',{
    {'combined','Level and progress'},{'level','Level'},{'progress','Progress'},{'remaining','Remaining XP'},
})
xp.defaultIconLabel='Character portrait'
xp.icons={{'lettering','XP lettering'},{'sparkle','Sparkle'}}
xp.iconStyle=function(choice)
    if choice=='lettering' or choice=='sparkle' then return choice end
    return 'portrait'
end
local xpSession={}
local function experience()
    local level=UnitLevel and UnitLevel('player')
    local current=UnitXP and UnitXP('player')
    local maximum=UnitXPMax and UnitXPMax('player')
    local cap=GetMaxPlayerLevel and GetMaxPlayerLevel() or MAX_PLAYER_LEVEL
    local capped=level and cap and cap>0 and level>=cap or maximum==0
    if level and current and maximum and maximum>0 and not capped then
        local s=xpSession
        if not s.started or level<s.level or level>s.level+1 then
            s.started,s.gained=now(),0
        elseif level>s.level then s.gained=s.gained+math.max(0,s.maximum-s.current)+current
        elseif current>s.current then s.gained=s.gained+current-s.current end
        s.level,s.current,s.maximum=level,current,maximum
    end
    return level,current,maximum,capped,not capped and GetXPExhaustion and GetXPExhaustion() or 0
end
xp.data=experience
xp.read=function(key,level,current,maximum,capped)
    if not level then return end
    local label='Level '..level
    if key=='level' then return label end
    if capped and key=='combined' then return reputationValue('combined',reputationData()) or label end
    if current==nil or not maximum or maximum<=0 or capped then return end
    if key=='remaining' then return math.max(0,maximum-current)..' XP','Remaining' end
    local progress=percent(current,maximum)
    if key=='progress' then return progress,'Experience' end
    return join(label,progress)
end
xp.pin=true
xp.tooltip=function(tooltip)
    local level,current,maximum,capped,rested=experience()
    if level then tooltip:AddDoubleLine('Level',tostring(level)) end
    if capped then
        tooltip:AddLine('Level cap reached')
        local watched=reputationValue('combined',reputationData())
        if watched then tooltip:AddDoubleLine('Watched reputation',watched) end
        if not watched then tooltip:AddLine('Choose a watched faction in the Reputation tab.') end
    elseif current and maximum and maximum>0 then
        tooltip:AddDoubleLine('Progress',fraction(current,maximum)..' XP')
        tooltip:AddDoubleLine('Remaining',math.max(0,maximum-current)..' XP')
        if GetXPExhaustion then tooltip:AddDoubleLine('Rested',rested..' XP') end
        local _,completed,partial=questData()
        local ready=readyCount(completed,partial)
        if ready then tooltip:AddDoubleLine('Quests ready to hand in',ready) end
        local elapsed=xpSession.started and now()-xpSession.started
        if elapsed and elapsed>=30 then
            tooltip:AddDoubleLine('Observed XP per hour',tostring(math.floor(xpSession.gained*3600/elapsed)))
        end
    end
end

local reputation=widget('reputation','Reputation',icon('INV_Misc_TabardPVP_01'),'combined','standing',{
    {'combined','Faction and progress'},{'faction','Faction'},{'progress','Progress'},{'standing','Standing'},
})
reputation.data,reputation.read=reputationData,reputationValue
reputation.available=durability.available
reputation.click=function() ToggleCharacter('ReputationFrame') end
reputation.tooltip=function(tooltip)
    local name,standing,low,high,current=reputationData()
    if not name then tooltip:AddLine('No watched faction'); return end
    tooltip:AddDoubleLine('Faction',name)
    local label=standingText(standing)
    if label then tooltip:AddDoubleLine('Standing',label) end
    if low and high and current and high>low then
        tooltip:AddDoubleLine('Progress',fraction(math.max(0,current-low),high-low))
        tooltip:AddDoubleLine('Points remaining',tostring(math.max(0,high-current)))
    end
end

local function socialData(guild,tooltip)
    if guild and IsInGuild and not flag(IsInGuild()) then return nil,nil,'No guild' end
    local getCount=guild and GetNumGuildMembers or not guild and GetNumFriends
    local getRow=guild and GetGuildRosterInfo or not guild and GetFriendInfo
    if not getCount then return end
    local count,online,third=getCount()
    if guild and type(third)=='number' then online=third end
    if type(count)~='number' then return end
    if guild and count==0 then return nil,nil,'Guild roster pending' end
    if type(online)=='number' and not tooltip then return online,count end
    if not getRow then return online,count end
    local seen,shown,available=0,0,0
    for i=1,count do
        local name,level,class,area,connected
        if guild then
            local rank,rankIndex,note,officer
            name,rank,rankIndex,level,class,area,note,officer,connected=getRow(i)
        else name,level,class,area,connected=getRow(i) end
        if name then available=available+1 end
        if name and flag(connected) then
            seen=seen+1
            if tooltip and shown<12 then
                local description=join(level and 'Level '..level,nonempty(class))
                tooltip:AddDoubleLine(name,join(description,nonempty(area)) or 'Online')
                shown=shown+1
            end
        end
    end
    if tooltip and seen>shown then tooltip:AddLine(('%d more online'):format(seen-shown)) end
    if type(online)~='number' then online=available==count and seen or nil end
    return online,count
end
local function socialWidget(id,name,texture,isGuild)
    local entry=widget(id,name,texture,'online','total',{{'online','Online'},{'total','Roster size'}})
    entry.data=function() return socialData(isGuild) end
    entry.read=function(key,online,total)
        if key=='total' then return total and tostring(total),'Roster size' end
        return online and tostring(online),name..' online'
    end
    entry.available=function()
        return (ToggleFriendsFrame or not isGuild and ToggleFriendsPanel) and
            (not isGuild or not IsInGuild or flag(IsInGuild())) and true
    end
    entry.click=function()
        if not isGuild and ToggleFriendsPanel then ToggleFriendsPanel()
        else ToggleFriendsFrame(isGuild and 3 or 1) end
    end
    entry.tooltip=function(tooltip)
        local online,total,status=socialData(isGuild,tooltip)
        if online then tooltip:AddDoubleLine('Online',fraction(online,total))
        else tooltip:AddLine(status or 'Roster unavailable') end
    end
end
socialWidget('friends','Friends',icon('INV_Misc_GroupLooking'),false)
socialWidget('guild','Guild',icon('INV_Misc_TabardPVP_04'),true)

local mail=widget('mail','Mail',icon('INV_Letter_15'),'unread',nil,{{'unread','Unread indicator'}})
mail.defaultDisplay='icon'
local emptyMail=icon('INV_Letter_09')
-- Headers only, in memory for this character's current session. No body
-- reads, retrieval requests, or saved mail. Keep both groups represented.
local mailCount,inbox,mailOpen,mailChanged
local maxMessages=8
local function mailText(value,limit,fallback)
    if type(value)~='string' then return fallback end
    value=value:gsub('[%c|]',' '):gsub('%s+',' '):match('^%s*(.-)%s*$')
    if value=='' then return fallback end
    local at=1
    for i=1,limit do
        if at>#value then return value end
        at=at+1
        while at<=#value and value:byte(at)>=128 and value:byte(at)<192 do at=at+1 end
    end
    return value:sub(1,at-1)
end
local function readHeaders(opening)
    if not GetInboxNumItems or not GetInboxHeaderInfo then return end
    local loaded,total=GetInboxNumItems()
    if type(loaded)~='number' or opening and loaded==0 then return end
    local snapshot={unread={},read={},loaded=loaded,total=math.max(loaded,tonumber(total)or 0)}
    local count=0
    for i=1,loaded do
        local _,_,sender,subject,money,cod,days,items,wasRead=GetInboxHeaderInfo(i)
        if not sender and not subject then return end
        local read=flag(wasRead)
        if not read then count=count+1 end
        local rows=read and snapshot.read or snapshot.unread
        if #rows<maxMessages then
            local name=mailText(sender,18,'Unknown sender')
            local title=mailText(subject,25,'No subject')
            local contents
            items=tonumber(items)or (items==true and 1 or 0)
            if items>0 then contents='|T'..equippedBag..':13:13|t '..items end
            if money and money>0 then contents=join(contents,'|cffffd568'..coins(money,true)..'|r') end
            if cod and cod>0 then contents=join(contents,'|cffff9977COD '..coins(cod,true)..'|r') end
            if days and days<1 then contents=join(contents,'|cffffaa77<1d|r') end
            rows[#rows+1]={name..'  |cffacb5c2'..title..'|r',contents or ''}
        end
    end
    snapshot.unreadCount=count
    inbox,mailChanged=snapshot,nil
    mailCount=nil
    if loaded>=snapshot.total then mailCount=count elseif count>0 then mailCount=count..'+' end
end
function B.MailChanged(event)
    if event=='MAIL_CLOSED' then mailOpen=false;return end
    if event=='MAIL_SHOW' then mailOpen=true;readHeaders(true);return end
    if event=='MAIL_INBOX_UPDATE' then
        if mailOpen~=false then readHeaders() end
        return
    end
    mailCount=nil
    mailChanged=true
    if not event then mailOpen=nil end
end
mail.data=function()
    if mailCount~=nil then return mailCount~=0,mailCount end
    if HasNewMail then
        if not flag(HasNewMail()) then return false end
        -- Pending mail only tells us that at least one message exists.
        return true,'1+'
    end
end
mail.dynamicIcon=function(unread) return unread and mail.icon or emptyMail end
mail.badge=function(unread,count) if unread then return tostring(count) end end
mail.read=function(_,unread)
    if unread~=nil then return unread and 'Unread' or 'No new mail',nil,unread and 'Unread mail' or 'No new mail' end
end
mail.pin=true
local function mailGroup(tooltip,rows,limit,label,count,unread)
    if limit==0 then return end
    local texture=unread and mail.icon or emptyMail
    tooltip:AddLine('|T'..texture..':13:13|t '..label..' · '..count,unread and 1 or .65,unread and .82 or .73,unread and .36 or .83)
    for i=1,limit do
        local row=rows[i]
        tooltip:AddDoubleLine(row[1],row[2],unread and 1 or .78,unread and .96 or .84,unread and .82 or .90,.87,.90,.95)
    end
end
mail.tooltip=function(tooltip)
    if mailOpen or MailFrame and MailFrame:IsVisible() then readHeaders(true) end
    local unread,count=mail.data()
    if inbox and inbox.loaded>0 then
        tooltip:AddDoubleLine(mailOpen and not mailChanged and 'Inbox' or 'Last mailbox visit',
            inbox.loaded<inbox.total and fraction(inbox.loaded,inbox.total)..' loaded' or tostring(inbox.total))
        local u=math.min(#inbox.unread,maxMessages-math.min(2,#inbox.read))
        local r=math.min(#inbox.read,maxMessages-u)
        mailGroup(tooltip,inbox.unread,u,'Unread',inbox.unreadCount,true)
        mailGroup(tooltip,inbox.read,r,'Read',inbox.loaded-inbox.unreadCount,false)
        if inbox.total>u+r then tooltip:AddLine((inbox.total-u-r)..' more at the mailbox',.68,.73,.80) end
        if not mailChanged then return end
    end
    if unread==nil then tooltip:AddLine('Mail status unavailable')
    elseif unread then
        tooltip:AddLine('Unread mail · '..count)
        if GetLatestThreeSenders then
            local seen,senders={},{GetLatestThreeSenders()}
            for i=1,3 do
                local name=senders[i]
                if nonempty(name) and not seen[name] then tooltip:AddLine(mailText(name,24,'Unknown sender'));seen[name]=true end
            end
        end
    else tooltip:AddLine('No new mail') end
    if not inbox or unread then tooltip:AddLine('Visit a mailbox for message details.',.70,.75,.82) end
end

local quests=widget('quests','Quests',icon('INV_Misc_Book_09'),'combined','ready',{
    {'combined','In log and ready'},{'count','In log'},{'ready','Ready to hand in'},
})
quests.data=questData
quests.read=function(key,count,completed,partial)
    if not count then return end
    if key=='count' then return tostring(count),'In quest log' end
    local ready=readyCount(completed,partial)
    if key=='ready' then return ready and ready..' ready','Quests' end
    return count..' in log'..(ready and ', '..ready..' ready' or '')
end
quests.available=function() return QuestLogFrame and ToggleFrame~=nil end
quests.click=function() ToggleFrame(QuestLogFrame) end
quests.tooltip=function(tooltip)
    local ready,tracked={},{}
    local count,completed,partial=questData(ready,tracked)
    if not count then tooltip:AddLine('Quest log unavailable'); return end
    tooltip:AddDoubleLine('In log',tostring(count))
    tooltip:AddDoubleLine('Ready to hand in',readyCount(completed,partial) or 'Unavailable')
    if partial then tooltip:AddLine('Expand quest groups for the full ready count.') end
    for _,title in ipairs(ready) do tooltip:AddLine(title) end
    if #tracked>0 then
        tooltip:AddLine('Tracked quests',1,.82,0)
        for _,title in ipairs(tracked) do tooltip:AddLine(title) end
    end
end

local coordinates={}
local coords=widget('coords','Coordinates',icon('INV_Misc_Spyglass_03'),'position','zone',{
    {'position','X, Y'},{'zone','Zone'},
})
coords.read=function(key)
    if key=='zone' then return select(2,zones()) end
    return coordinates.short
end
coords.available,coords.click=mapAvailable,toggleMap
coords.tooltip=function(tooltip)
    local x,y,area=position()
    local _,zoneName=zones()
    if area or zoneName then tooltip:AddDoubleLine('Zone',area or zoneName) end
    if x then tooltip:AddDoubleLine('Position',('%.2f, %.2f'):format(x,y))
    else tooltip:AddLine('Position unavailable for the selected map') end
end

local character=native('character',CHARACTER_BUTTON or 'Character',icon('INV_Misc_Head_Human_01'),'TOGGLECHARACTER0','CharacterMicroButton','ToggleCharacter','PaperDollFrame')
local spells=native('spellbook',SPELLBOOK_ABILITIES_BUTTON or 'Spellbook',icon('INV_Misc_Book_05'),'TOGGLESPELLBOOK','SpellbookMicroButton','ToggleSpellBook',BOOKTYPE_SPELL or 'spell')
local talents=native('talents',TALENTS or 'Talents',icon('Ability_Marksmanship'),'TOGGLETALENTS','TalentMicroButton','ToggleTalentFrame')
local achievements=native('achievements',ACHIEVEMENT_BUTTON or 'Achievements',icon('Achievement_General'),'TOGGLEACHIEVEMENT','AchievementMicroButton','ToggleAchievementFrame')
local questLog=widget('questlog',QUESTLOG_BUTTON or 'Quest Log',quests.icon)
questLog.binding,questLog.available,questLog.click='TOGGLEQUESTLOG',quests.available,quests.click
local social=native('social',SOCIAL_BUTTON or 'Social',widgets.friends.icon,'TOGGLESOCIAL','SocialsMicroButton','ToggleFriendsFrame')
local pvp=native('pvp',PLAYER_V_PLAYER or 'PvP',icon('Achievement_BG_winWSG'),'TOGGLECHARACTER4','PVPMicroButton','TogglePVPFrame')
local dungeon=native('dungeonfinder',DUNGEONS_BUTTON or 'Dungeon Finder',icon('INV_Helmet_08'),'TOGGLELFGPARENT','LFDMicroButton','ToggleLFDParentFrame')
do
    local nativeAvailable,nativeClick=dungeon.available,dungeon.click
    local function epochFinder()
        return type(LFG_Toggle)=='function' and leaveQueueButton and DungeonListScrollFrameChildren
    end
    dungeon.available=function()return not not epochFinder() or nativeAvailable()end
    dungeon.click=function()if epochFinder()then LFG_Toggle()else nativeClick()end end
    dungeon.values={{'both','Role and dungeon'},{'role','Role only'},{'dungeon','Dungeon only'},{'status','Queue status'}}
    dungeon.defaultValue='both'
    local queue={names={},at=-1}
    local function sample(t)
        if t-queue.at<1 then return end
        queue.at=t
        local list=epochFinder()
        local active=list and flag(leaveQueueButton:IsShown())
        local names=queue.names
        for i=#names,1,-1 do names[i]=nil end
        local role
        if active then
            -- The Epoch addon keeps its queue private. Read its selected rows
            -- only during an active search, even with the finder window closed.
            local roles={}
            local selected=type(LFG_ROLE)=='string' and LFG_ROLE or ''
            if selected:find('tank',1,true)then roles[#roles+1]='Tank'end
            if selected:find('healer',1,true)then roles[#roles+1]='Healer'end
            if selected:find('damage',1,true)then roles[#roles+1]='DPS'end
            role=nonempty(table.concat(roles,'/'))
            for _,row in ipairs({list:GetChildren()})do
                local key=row:GetName()
                local check=key and _G[key..'_CheckButton']
                local label=key and _G[key..'Text']
                if check and label and flag(check:GetChecked())then
                    local text=label:GetText()
                    if nonempty(text)then names[#names+1]=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')end
                end
            end
            table.sort(names)
        end
        local summary=names[1] and (names[1]..(#names>1 and ' +'..(#names-1)or ''))
        if queue.active~=active or queue.role~=role or queue.summary~=summary then
            queue.active,queue.role,queue.summary=active,role,summary
            return true
        end
    end
    dungeon.sample=sample
    dungeon.read=function(key)
        if not queue.active then return nil end
        if key=='role'then return queue.role or 'Queued'end
        if key=='dungeon'then return queue.summary or 'Queued'end
        if key=='status'then return 'Queued'end
        if queue.role and queue.summary then return queue.role..' · '..queue.summary end
        return queue.summary or queue.role or 'Queued'
    end
    dungeon.tooltip=function(tip)
        if sample(now()) and B.Dirty then B.Dirty('dungeonfinder')end
        if not queue.active then
            if epochFinder()then tip:AddLine('Not queued')end
            return
        end
        tip:AddDoubleLine('Queued',queue.role or '')
        for _,name in ipairs(queue.names)do tip:AddLine(name)end
    end
end
local help=native('help',HELP_BUTTON or 'Help',icon('INV_Misc_QuestionMark'),nil,'HelpMicroButton','ToggleHelpFrame')

local function canClick(entry)
    return entry.click and (not entry.available or entry.available()) and
        (not combat() or entry==bags or entry==gear)
end
local function run(entry,anchor)
    if canClick(entry) then entry.click(anchor) end
end
local function trayRow(label,texture,click)
    return {label=label,icon=texture,click=click}
end
local function actionRow(entry)
    return trayRow(entry.name,entry.icon,function() run(entry) end)
end
local settings=widget('settings',UIOPTIONS_MENU or 'Interface Options',icon('Trade_Engineering'))
settings.available=function() return InterfaceOptionsFrame_Show~=nil end
settings.click=function() InterfaceOptionsFrame_Show() end
local menuEntries={character,spells,talents,achievements,questLog,social,pvp,dungeon,help,settings}

menu.tray=function()
    local options={}
    for _,entry in ipairs(menuEntries) do
        if canClick(entry) then options[#options+1]=actionRow(entry) end
    end
    return options
end
gear.tray=function()
    local rows={}
    for _,entry in ipairs(gearOptions()) do
        local value=entry.value
        if value then
            local label=entry.label..(entry.selected and ' (worn)' or '')
            rows[#rows+1]=trayRow(label,entry.icon or gear.icon,function() gearAction(value) end)
        end
    end
    return rows
end
local function stormShortcut(rows,label,texture,action)
    if action and not combat() then
        rows[#rows+1]=trayRow(label,texture,function()
            if not combat() then action() end
        end)
    end
end
storm.tray=function()
    local rows={}
    stormShortcut(rows,'Arrange frames',coords.icon,E.ToggleMinimapArrangement)
    stormShortcut(rows,'Settings',storm.icon,E.OpenConfig)
    stormShortcut(rows,'Storm UI shortcuts',storm.icon,E.OpenQuickMenu and E.minimapButton and function()
        E.OpenQuickMenu(E.minimapButton,true)
    end)
    stormShortcut(rows,'Nearby targets',icon('Ability_Hunter_EagleEye'),E.Nearby and E.Nearby.ToggleMenu)
    local rolls=E.TextDisplays and E.TextDisplays.Rolls
    stormShortcut(rows,'Loot rolls',[[Interface\Buttons\UI-GroupLoot-Dice-Up]],rolls and rolls.enabled and rolls.Toggle)
    return rows
end
bags.binding='OPENALLBAGS'
quests.binding='TOGGLEQUESTLOG'
zone.binding,coords.binding='TOGGLEWORLDMAP','TOGGLEWORLDMAP'
durability.binding,reputation.binding='TOGGLECHARACTER0','TOGGLECHARACTER2'
widgets.friends.binding='TOGGLEFRIENDSTAB'
widgets.guild.binding='TOGGLEGUILDTAB'

local function isFull(bar) return bar and bar.size=='full' and not bar.dual end
local function horizontal(bar) return not bar or (bar.edge~='LEFT' and bar.edge~='RIGHT') end
local function owner(w)
    local db=B.DB and B.DB()
    for _,bar in ipairs(db and db.bars or {}) do
        for _,row in ipairs(bar.rows or {}) do
            for _,candidate in ipairs(row) do if candidate==w then return bar end end
        end
    end
end
bags.tray=function(w,bar)
    if w.bagTray==false then return end
    bar=bar or owner(w)
    if not bar or bar.size=='compact' or not ToggleBag or not GetContainerNumSlots then return end
    local rows={}
    for id=0,NUM_BAG_SLOTS or 4 do
        local size=GetContainerNumSlots(id)
        if size and size>0 then
            local bag=id
            local free=GetContainerNumFreeSlots and GetContainerNumFreeSlots(id)
            local label=join(bagName(id),free and fraction(free,size)..' free')
            rows[#rows+1]=trayRow(label,bagIcon(id) or backpack,function()
                ToggleBag(bag)
            end)
        end
    end
    local free,total,specialFree,specialTotal=bagCounts()
    if total then rows[#rows+1]=trayRow('Usable bags · '..fraction(free,total)..' free') end
    if specialTotal and specialTotal>0 then
        rows[#rows+1]=trayRow('Specialty bags · '..fraction(specialFree,specialTotal)..' free')
    end
    if total then
        local count,value,unknown=markedJunk()
        if count then
            rows[#rows+1]=trayRow('Marked junk · '..count)
            if count>0 then rows[#rows+1]=trayRow('Known value · '..coins(value,true)) end
            if unknown>0 then rows[#rows+1]=trayRow('Price pending · '..unknown) end
        end
    end
    return rows
end

local function valueKey(entry,key,fallback)
    if key then
        for _,value in ipairs(entry.values) do if value[1]==key then return key end end
    end
    return fallback
end
local function hasLine(value,second)
    if not value or not second then return end
    local lines=' · '..value..' · '
    return lines:find(' · '..second..' · ',1,true) or value:find(', '..second,1,true)
end
function B.ReadData(id,cache)
    local data=widgets[id].data
    if not data then return end
    local values=cache and cache[id]
    if not values then
        if E.CountSample then E.CountSample('barRead') end
        if not cache then return data() end
        values={data()}
        cache[id]=values
    end
    return unpack(values,1,5)
end
-- All meters use the widget snapshot already read for the label. No timers or
-- repeated inventory scans. The second fraction is the end of the rested band.
local function ratio(value,maximum)
    if type(value)=='number' and type(maximum)=='number' and maximum>0 then
        return math.min(1,math.max(0,value/maximum))
    end
end
reputation.progress=function(name,standing,low,high,current)
    if not name or not current or not low or not high then return end
    local amount=ratio(current-low,high-low)
    if standing==8 then amount=1 end
    return amount,nil,standing and standing<4 and 'hostile' or 'reputation'
end
xp.progress=function(_,current,maximum,capped,rested,cache)
    if capped then return reputation.progress(B.ReadData('reputation',cache)) end
    local amount=ratio(current,maximum)
    if not amount then return end
    return amount,rested and rested>0 and ratio(current+rested,maximum) or nil,'xp'
end
bags.progress=function(free,total)
    local amount=free and total and ratio(total-free,total)
    return amount,nil,amount and amount>=.9 and 'warning' or 'bags'
end
durability.progress=function(lowest)
    return ratio(lowest,1),nil,lowest and lowest<.2 and 'warning' or 'durability'
end
quests.progress=function(total,completed,partial)
    if not partial then return ratio(completed,total),nil,'quests' end
end
function B.ReadProgress(w,cache)
    local widget=widgets[w.id]
    if not widget or not widget.progress then return end
    local a,b,c,d,e=B.ReadData(w.id,cache)
    return widget.progress(a,b,c,d,e,cache)
end
function B.Read(w,bar,cache)
    local entry=widgets[w.id]
    if not entry then return end
    if w.id=='dungeonfinder' and not cache and dungeon.sample(now()) and B.Dirty then B.Dirty(w.id)end
    local full=isFull(bar)
    local key=valueKey(entry,w.value,entry.defaultValue)
    local a,b,c,d,e
    if entry.data then a,b,c,d,e=B.ReadData(w.id,cache)
    elseif entry.read and E.CountSample then E.CountSample('barRead') end
    local value,descriptor,description
    if entry.read then value,descriptor,description=entry.read(key,a,b,c,d,e,key) end
    local style=entry.iconStyle and entry.iconStyle(w.icon)
    local texture=not style and nonempty(w.icon)
    if texture and entry.resolveIcon then texture=entry.resolveIcon(texture) end
    if not texture and entry.dynamicIcon then texture=entry.dynamicIcon(a,b,c,d,e) end
    local label=nonempty(w.label)
    if label then description=describe(label,value)
    elseif not description then description=describe(descriptor,value) end
    local display=w.display or bar and bar.display
    if display=='label' then description=label or entry.name end
    local second
    if full and horizontal(bar) and entry.read and w.secondary~='none' then
        local secondary=valueKey(entry,w.secondary,entry.defaultSecondary)
        if secondary and secondary~=key then second=entry.read(secondary,a,b,c,d,e,key) end
        if hasLine(value,second) then second=nil end
    end
    return texture or entry.icon,value,second,description or label or entry.name,entry.badge and entry.badge(a,b),style
end

function B.Click(w,anchor)
    local entry=widgets[w.id]
    if not entry then return end
    if entry.pin then return false end
    run(entry,anchor)
    return true
end

function B.Tray(w,bar)
    local entry=widgets[w.id]
    local rows=entry and entry.tray and entry.tray(w,bar)
    if rows and #rows>0 then return rows end
end

function B.Tooltip(w,tooltip)
    local entry=widgets[w.id]
    if not entry then return end
    tooltip:SetText(entry.name)
    if entry.tooltip then entry.tooltip(tooltip) end
    if w.value and entry.read then
        local _,value=B.Read(w)
        if value then tooltip:AddDoubleLine('Selected value',value) end
    end
    local binding=entry.binding and GetBindingKey and GetBindingKey(entry.binding)
    if binding then
        tooltip:AddDoubleLine('Binding',GetBindingText and GetBindingText(binding,'KEY_') or binding)
    end
    if entry.click and entry.available and not entry.available() then tooltip:AddLine('Shortcut unavailable')
    elseif entry.click and combat() and not canClick(entry) then tooltip:AddLine('Available after combat') end
end

local samplers={dungeonfinder=dungeon.sample}
function samplers.performance(time)
    local changed=false
    if not perf.fpsAt or time-perf.fpsAt>=1 then
        local fps=GetFramerate and GetFramerate()
        fps=fps and math.floor(fps+.5)
        changed=fps~=perf.fps
        perf.fps,perf.fpsAt=fps,time
    end
    if GetNetStats and (not perf.netAt or time-perf.netAt>=5) then
        local download,upload,home,world=GetNetStats()
        changed=changed or home~=perf.home or world~=perf.world
        perf.download,perf.upload,perf.home,perf.world,perf.netAt=download,upload,home,world,time
    end
    if perf.memoryOnBar and perf.memory and not perf.memoryRefresh and time-perf.memory.time>=15 then
        perf.memoryRefresh,changed=true,true
    end
    return changed
end
function samplers.clock(time)
    if clocks.at and time-clocks.at<1 then return end
    local localTime,realm=readClocks()
    local changed=localTime~=clocks.localTime or realm~=clocks.realm
    clocks.localTime,clocks.realm,clocks.at=localTime,realm,time
    return changed
end
function samplers.coords(time)
    if coordinates.at and time-coordinates.at<.25 then return end
    local x,y,area=position()
    local short=x and ('%.1f, %.1f'):format(x,y)
    local changed=short~=coordinates.short or area~=coordinates.zone
    coordinates.short,coordinates.zone,coordinates.at=short,area,time
    return changed
end
function B.PrimeSample(id)
    local sample=samplers[id]
    if sample then sample(now())end
end
function B.Sample(activeIds,time)
    time=time or now()
    if not activeIds.performance then perf.memoryOnBar=false end
    for id,sample in pairs(samplers)do
        if activeIds[id] and sample(time) and B.Dirty then B.Dirty(id)end
    end
end

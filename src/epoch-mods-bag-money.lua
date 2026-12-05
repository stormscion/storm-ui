local E = EpochModsStormscion
local B, C = E.Bags, E.CPA
if not B or not C then return end
local driver = CreateFrame('Frame')
local started,last,gained,spent,looted
local hooked,buttons
local events={'PLAYER_MONEY','CHAT_MSG_MONEY'}
local function signedCoins(value)
    local amount=math.floor(math.abs(value)+.5)
    local text=GetCoinTextureString and GetCoinTextureString(amount,12)
    return (value<0 and '-' or '')..((text and text~='')and text or tostring(amount)..' c')
end
local function show(self)
    if not started or not GameTooltip then return end
    local seconds=math.max(1,GetTime()-started)
    GameTooltip:SetOwner(self,'ANCHOR_CURSOR_RIGHT',5,2)
    GameTooltip:SetText('Session money')
    GameTooltip:AddDoubleLine('On hand',signedCoins(last),1,1,1,1,1,1)
    GameTooltip:AddDoubleLine('Gained',signedCoins(gained))
    GameTooltip:AddDoubleLine('Spent',signedCoins(spent))
    GameTooltip:AddDoubleLine('Net change',signedCoins(gained-spent))
    GameTooltip:AddDoubleLine('Coin looted',signedCoins(looted))
    if seconds>=30 then
        GameTooltip:AddDoubleLine('Loot per hour',signedCoins(looted*3600/seconds))
        GameTooltip:AddDoubleLine('Net per hour',signedCoins((gained-spent)*3600/seconds))
    end
    GameTooltip:AddLine(('Session time %dh %02dm'):format(math.floor(seconds/3600),math.floor(seconds/60)%60),.67,.70,.73)
    GameTooltip:Show()
end
local function hide(self)
    if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end
end
local function attach(frame,id)
    if id~=0 or not started then return end
    local money=_G[frame:GetName()..'MoneyFrame']
    if not money or not money:GetName()then return end
    local name=money:GetName()
    for _,part in ipairs({'GoldButton','SilverButton','CopperButton'})do
        local button=_G[name..part]
        if button and not buttons[button]then
            buttons[button]=true
            button:HookScript('OnEnter',show);button:HookScript('OnLeave',hide);button:HookScript('OnHide',hide)
        end
    end
end
local function apply()
    local enabled=E.ModuleEnabled('bags')and C.Get('bags','moneyTooltip',true)==true and GetMoney
    if enabled and not started then
        started,last,gained,spent,looted=GetTime(),GetMoney(),0,0,0
        for _,event in ipairs(events)do driver:RegisterEvent(event)end
        if not hooked and type(ContainerFrame_GenerateFrame)=='function'then
            hooked=true;buttons=setmetatable({},{__mode='k'})
            hooksecurefunc('ContainerFrame_GenerateFrame',function(frame,_,id)attach(frame,id)end)
        end
        if buttons then
            for i=1,NUM_CONTAINER_FRAMES or 13 do
                local frame=_G['ContainerFrame'..i]
                if frame and frame:IsShown()then attach(frame,frame:GetID())end
            end
        end
    elseif not enabled and started then
        for _,event in ipairs(events)do driver:UnregisterEvent(event)end
        started=nil
    end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event,message)
    if event=='PLAYER_LOGIN'then self:UnregisterEvent(event);apply()
    elseif event=='PLAYER_MONEY'then
        local value=GetMoney()
        local change=value-last
        if change>=0 then gained=gained+change else spent=spent-change end
        last=value
    elseif E.TextDisplays and E.TextDisplays.ParseLootMoney then
        looted=looted+E.TextDisplays.ParseLootMoney(message)
    end
end)
local previous=B.ApplySettings
B.ApplySettings=function(...)local a,b=previous(...);apply();return a,b end
local sections=C.schemas and C.schemas.bags and C.schemas.bags.sections
for _,section in ipairs(sections or {})do
    if section.id=='search'then
        section.fields[#section.fields+1]={key='moneyTooltip',label='Show session money on hover',type='toggle',default=true,
            tooltip='Hover the backpack coins for session gains, spending, looted coins and hourly rates.'}
        section.title='Search and money'
        break
    end
end

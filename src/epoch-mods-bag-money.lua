local E = EpochModsStormscion
local B, C = E.Bags, E.CPA
local M = {}
E.MoneySession = M
local driver = CreateFrame('Frame')
local started,last,gained,spent,looted
local enabled,hooked
local buttons=setmetatable({},{__mode='k'})
local events={'PLAYER_MONEY','CHAT_MSG_MONEY'}
local function signedCoins(value)
    local amount=math.floor(math.abs(value)+.5)
    local text=GetCoinTextureString and GetCoinTextureString(amount,12)
    return (value<0 and '-' or '')..((text and text~='')and text or tostring(amount)..' c')
end
function M.Read()
    if started then return last,gained,spent,looted,math.max(1,GetTime()-started) end
end
function M.Tooltip(tooltip)
    local money,earned,cost,loot,seconds=M.Read()
    if not money then return end
    tooltip:SetText('Session money')
    tooltip:AddDoubleLine('On hand',signedCoins(money),1,1,1,1,1,1)
    tooltip:AddDoubleLine('Gained',signedCoins(earned))
    tooltip:AddDoubleLine('Spent',signedCoins(cost))
    tooltip:AddDoubleLine('Net change',signedCoins(earned-cost))
    tooltip:AddDoubleLine('Coin looted',signedCoins(loot))
    if seconds>=30 then
        tooltip:AddDoubleLine('Loot per hour',signedCoins(loot*3600/seconds))
        tooltip:AddDoubleLine('Net per hour',signedCoins((earned-cost)*3600/seconds))
    end
    tooltip:AddLine(('Session time %dh %02dm'):format(math.floor(seconds/3600),math.floor(seconds/60)%60),.67,.70,.73)
    return true
end
local function show(self)
    if not enabled or not started or not GameTooltip then return end
    GameTooltip:SetOwner(self,'ANCHOR_CURSOR_RIGHT',5,2)
    M.Tooltip(GameTooltip)
    GameTooltip:Show()
end
local function hide(self)
    if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end
end
local function attach(frame,id)
    if id~=0 or not enabled then return end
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
    enabled=B and C and E.ModuleEnabled('bags')and C.Get('bags','moneyTooltip',true)==true
    if not enabled then
        for button in pairs(buttons)do hide(button)end
        return
    end
    if not hooked and type(ContainerFrame_GenerateFrame)=='function'then
        hooked=true
        hooksecurefunc('ContainerFrame_GenerateFrame',function(frame,_,id)attach(frame,id)end)
    end
    for i=1,NUM_CONTAINER_FRAMES or 13 do
        local frame=_G['ContainerFrame'..i]
        if frame and frame:IsShown()then attach(frame,frame:GetID())end
    end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event,message)
    if event=='PLAYER_LOGIN'then
        self:UnregisterEvent(event)
        if GetMoney then
            started,last,gained,spent,looted=GetTime(),GetMoney(),0,0,0
            for _,name in ipairs(events)do self:RegisterEvent(name)end
        end
        apply()
    elseif event=='PLAYER_MONEY'then
        local value=GetMoney()
        local change=value-last
        if change>=0 then gained=gained+change else spent=spent-change end
        last=value
    elseif E.TextDisplays and E.TextDisplays.ParseLootMoney then
        looted=looted+E.TextDisplays.ParseLootMoney(message)
    end
end)
if not B or not C then return end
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

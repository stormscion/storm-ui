local frames={}
function CreateFrame()
 local frame={events={}}
 function frame:RegisterEvent(event) self.events[event]=true end
 function frame:SetScript(kind,callback) self[kind]=callback end
 frames[#frames+1]=frame
 return frame
end
local cfg={}
EpochModsStormscion={Settings=function()return cfg end,ModuleEnabled=function()return true end}
EpochModsStormscionDB={}
local now=100000
function time() return now end
local realm='Epoch'
function GetRealmName() return realm end
function UnitName(unit) return unit=='player' and 'Tester' or 'Merchant' end
function UnitFactionGroup() return 'Alliance' end
local link='|cffffffff|Hitem:2589:0:0:0:0:0:0:0:1|h[Linen Cloth]|h|r'
local suffix='|cffffffff|Hitem:15222:0:0:0:0:0:-69:29832:1|h[Club of the Eagle]|h|r'
function GetItemInfo(id) if id==2589 or id==link then return 'Linen Cloth',link end end
local function eq(expected,actual,label)
 assert(expected==actual,('%s expected %s, got %s'):format(label,tostring(expected),tostring(actual)))
end
dofile('epoch-mods-market-prices.lua')
local P=EpochModsStormscion.MarketPrices
eq('15222:-69',P.Key(suffix),'suffix key')
eq('2589',P.Key(link),'base key')
local function offer(owner,buyout,count,other)
 return {owner=owner,buyout=buyout,count=count or 1,link=other or link,name='Linen Cloth'}
end
local native={source='native'}
local observed=0
P.Subscribe({},function() observed=observed+1 end)
P.Observe({offer('Tester-Epoch',1),offer('Alice',200,20),offer('Alice',150,20),
 offer('Bob',246,20),offer('Charlie',800,20)},native)
local record=P.Get(2589)
eq(12.3,record.unitPrice,'second independent seller')
eq(7.5,record.lowest,'lowest fractional unit quote')
eq(150,record.lowestBuyout,'exact buyout')
eq(3,record.sellers,'seller count excludes player and duplicate sellers')
now=now+30
P.Observe({offer(nil,1),offer('Alice',2)},native)
eq(12.3,P.Get(link).unitPrice,'weak page retains corroborated price')
eq(1,P.Get(link).lowest,'weak page still updates the observed low')
eq(2,P.Get(link,10).unitPrice,'recent fallback when estimate is too old')
for _,f in ipairs(frames) do if f.OnUpdate then f:OnUpdate() end end
eq(1,observed,'price changes coalesce into one notification')
eq(nil,P.LastCompleteCheck('2589'),'a partial page does not suppress a full refresh')
P.Observe({offer('Drew',800,4)}, {source='scan',complete=true,fullItems=true})
eq(now,P.LastCompleteCheck('2589'),'complete scans count toward daily refresh')
eq(200,P.Get(link).unitPrice,'fully observed thin market supersedes an older sampled price')
eq(1,P.Get(link).sellers,'thin market exposes its seller count')
P.Observe({offer('Drew',800,4),offer('Eli',804,4),offer('Fern',820,4)}, {source='scan',complete=true,fullItems=true})
eq(201,P.Get(link).unitPrice,'complete corroborated results update market estimate')
eq(1,#P.Get(2589).history,'intraday history is compact')
now=now+1
P.MarkChecked('Linen Cloth','empty',{source='refresh'})
eq('empty',P.Get('Linen Cloth').status,'newer exact-name absence beats an old ID estimate')
eq(201,P.Get(link).unitPrice,'a name-only search does not overwrite an explicit variant')
now=now+1
P.Observe({offer('Drew',201,1)}, {source='scan',complete=true,fullItems=true})
eq(201,P.Get('Linen Cloth').unitPrice,'a subsequent observed seller restores the name lookup')
now=now+1
P.MarkChecked(2589,'empty',{source='refresh'})
eq(now,P.LastCompleteCheck('2589'),'empty check remembered')
eq('empty',P.Get(2589).status,'empty preserves an explicit state')
eq(nil,P.Get(2589).lowest,'empty clears live quote')
eq(201,P.Get(2589).history[1].price,'empty preserves history')
eq(nil,P.Get(2589).unitPrice,'empty suppresses the historical estimate')
P.MarkChecked(link,'pending')
P.MarkChecked(link,'partial')
P.Observe({offer(nil,1)},native)
eq('empty',P.Get(link).status,'failed refresh and unknown seller preserve the confirmed absence')
eq(nil,P.Get(link).unitPrice,'anonymous auction cannot provide an actionable estimate')
P.Observe({offer('Drew',313,1,suffix)},native)
eq(313,P.Get(suffix).unitPrice,'suffix price stored separately')
eq(nil,P.Get(15222),'suffix price does not leak to another variant')
eq('ambiguous',P.Get('Linen Cloth').status,'name lookup requires a unique observed variant')
local reliableTime=now
now=now+7300
local bar='item:2840'
P.Observe({offer('Alice',50,1,bar),offer('Bob',60,1,bar),offer('Charlie',70,1,bar)},native)
now=now+7300
P.Observe({offer('Alice',30,1,bar)},native)
eq(30,P.Get(bar).unitPrice,'fresh weak evidence supersedes an aging corroborated quote')
eq('partial',P.Get(bar).coverage,'recent fallback retains its coverage')
P.Observe({offer('Alice',0,1,bar)}, {source='native',complete=true,fullItems=true})
eq('no_buyout',P.Get(bar).status,'a fully observed bid-only market clears the prior buyout')
P.Observe({offer('Alice',40,1,bar)},native)
eq(40,P.Get(bar).unitPrice,'a known competing seller restores availability')
now=reliableTime
cfg.houseType=2
eq(nil,P.LastCompleteCheck('2589'),'daily checks are per market')
eq(nil,P.Get(2589),'neutral market isolated')
eq(.15,P.Cut(),'neutral fee estimate')
cfg.houseType=1
eq(.05,P.Cut(),'faction fee estimate')
cfg.auctionCut=8
eq(.08,P.Cut(),'fee override')
realm='Other realm'
eq(nil,P.Get(2589),'separate realm')
realm='Epoch'

function GetMerchantNumItems() return 2 end
function GetMerchantItemLink(index) return index==1 and link or 'item:123' end
function GetMerchantItemInfo(index) return 'Linen Cloth',nil,50,5,-1,true,index==2 end
frames[1]:OnEvent('MERCHANT_SHOW')
local vendor=P.GetVendor(2589)
eq(10,vendor.unitPrice,'bundle converted to unit')
eq(5,vendor.bundle,'bundle retained')
eq('Vendor',vendor.source,'vendor source')
eq(nil,P.GetVendor(123),'extended cost ignored')
eq(true,vendor.available,'open vendor quote carries live availability')
frames[1]:OnEvent('MERCHANT_CLOSED')
eq(nil,P.GetVendor(2589).available,'closing the merchant clears live availability')
function GetContainerNumSlots(bag) return bag==0 and 2 or 0 end
function GetContainerItemLink(_,slot) return slot==1 and suffix or 'item:15222:0:0:0:0:0:-68:0' end
function GetContainerItemInfo() return 'icon',2 end
eq(2,P.BagCount(suffix),'inventory counts only the matching random suffix')

local inbox={
 {kind='buyer',name='Linen Cloth',bid=100,link=link},
 {kind='buyer',name='Linen Cloth',bid=100,link=link},
 {kind='seller',name='Linen Cloth',bid=130,money=126,deposit=6,cut=10},
 {kind='seller_temp_invoice',name='Linen Cloth',bid=900},
 {name='Linen Cloth',subject='Auction expired: Linen Cloth',link=link},
}
AUCTION_EXPIRED_MAIL_SUBJECT='Auction expired: %s'
function GetInboxNumItems() return #inbox end
function GetInboxHeaderInfo(i)
 local row=inbox[i]
 return nil,'AuctionStationery','Auction House',row.subject or row.name,row.money or 0,0,(1000000-now)/86400,row.link and 1
end
function GetInboxInvoiceInfo(i)
 local row=inbox[i]
 return row.kind,row.name,'Customer',row.bid,row.bid,row.deposit,row.cut
end
function GetInboxItemLink(i) return inbox[i].link end
function GetInboxItem(i) return inbox[i].name,nil,5 end
dofile('epoch-mods-market-journal.lua')
local J=EpochModsStormscion.MarketJournal
J.ReadInbox()
eq(4,#J.Find('Linen'),'confirmed messages only; identical purchases both counted')
eq('Expired',J.Find('Linen')[1].kind,'auction expiration')
eq(120,J.Find('Linen')[2].net,'sale net excludes refunded deposit')
local function checkTotals()
 local _,s=J.Find('LiNeN')
 eq(2,s.bought,'purchase count is per invoice')
 eq(1,s.sold,'only completed sales count')
 eq(1,s.expired,'expired items are listed separately')
 eq(200,s.spent,'the stack total is not multiplied by the attachment quantity')
 eq(120,s.earned,'returned deposits are not income')
 eq(-80,s.net,'net auction cash flow')
 local _,missing=J.Find('Silk')
 eq(0,missing.net,'activity totals follow the filter')
end
checkTotals()
now=now+30
J.ReadInbox()
eq(4,#J.Find('Linen'),'stable expiry deduplicates repeated inbox updates')
table.remove(inbox,1)
J.ReadInbox()
eq(4,#J.Find('Linen'),'mail indices changing does not duplicate receipts')
checkTotals()
eq(201,P.Get(2589).history[1].price,'receipts never overwrite listing estimates')
eq(10,J.MailCount(2589),'counts still-attached bought and expired items only')
J.RememberPurchase({itemID=2589,count=5})
eq(15,J.MailCount(2589),'confirmed purchases count before delivery')
J.ReadInbox();eq(15,J.MailCount(2589),'a slow mail delivery stays pending')
table.insert(inbox,1,{kind='buyer',name='Linen Cloth',bid=124,link=link})
J.ReadInbox();J.ReadInbox()
eq(15,J.MailCount(2589),'receipt and item cannot be counted twice')
table.remove(inbox,1);J.ReadInbox()
eq(10,J.MailCount(2589),'collecting the purchased stack removes it from mail')
realm='Another';eq(0,J.MailCount(2589),'mail is not shared across realms');realm='Epoch'
function GetInboxNumItems()return 2 end
function GetInboxHeaderInfo(i)return nil,nil,'Friend','Package',0,i==1 and 0 or 100,2,2 end
function GetInboxInvoiceInfo()return nil end
function GetInboxItemLink(_,slot)if slot==2 then return suffix elseif slot==4 then return link end end
function GetInboxItem(_,slot)return 'Item',0,slot end
J.ReadInbox()
eq(4,J.MailCount(2589),'sparse attachments count, COD does not')
eq(2,J.MailCount(suffix),'random suffix matches only the exact item')
eq(0,J.MailCount(15222),'a different variant is not owned')
now=now+3*86400;eq(0,J.MailCount(2589),'expired mail no longer counts')
print('PASS: price observations, variants, bounded updates, vendor quotes and transaction receipts')

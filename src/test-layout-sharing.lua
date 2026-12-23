local methods={}
function methods:SetScript(event,handler)self.scripts[event]=handler end
function methods:Show()self.shown=true;if self.scripts.OnShow then self.scripts.OnShow(self)end end
function methods:Hide()self.shown=false;if self.scripts.OnHide then self.scripts.OnHide(self)end end
function methods:SetText(value)self.text=value;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self)end end
function methods:GetText()return self.text or ''end
function methods:GetStringHeight()return 15 end
function methods:Enable()self.enabled=true end
function methods:Disable()self.enabled=false end
function methods:SetFocus()self.focus=true end
function methods:ClearFocus()self.focus=false end
function methods:HighlightText()self.highlighted=true end
function methods:SetVerticalScroll(value)self.scroll=value end
function methods:GetVerticalScroll()return self.scroll or 0 end
local function noop()end
function CreateFrame(_,name)
 local frame=setmetatable({scripts={}},{__index=function(_,key)return methods[key]or noop end})
 if name then _G[name]=frame end
 return frame
end

local combat=false
local screenW,screenH=1600,1000
local name='PRIVATE_CHARACTER'
UIParent={GetWidth=function()return screenW end,GetHeight=function()return screenH end}
function InCombatLockdown()return combat end
function UnitName()return name end
function GetRealmName()return 'PRIVATE_REALM'end
SlashCmdList={}
dofile('epoch-mods-framework.lua')
dofile('epoch-mods-profiles.lua')
local E=EpochModsStormscion
local P=E.Profiles
local applied,fail={},nil
E.CPA={defaults={},ApplyNow=function(module)applied[module]=true;return module~=fail end}

local timerDefaults={mode=2,width=207,height=18,size=30,timelineWidth=320,scale=1,limit=6,x=160,y=-100,hidden=true,schoolColors=true}
local timers={keys={'dots','buffs','cooldowns'},labels={dots='Debuffs',buffs='Buffs',cooldowns='Cooldowns'},Apply=noop}
E.PlayerAuras={CombatTimers=timers}
function timers.Settings()return E.Settings('auras').combatTimers end
dofile('cpa-timer-sharing.lua')
dofile('epoch-mods-native-layout.lua')
dofile('epoch-mods-layout-sharing.lua')
local S=E.LayoutSharing
local source={
 playerframe={expandedHealth=true,priestValueFontSize=10,nativeHealPrediction={enabled=true}},
 groupFrames={enabled=true,raid={x=150,y=-200,tile={width=65},bindings={PRIVATE_BINDING=true}}},
 nameplates={npScalePercent=95,npNameHoverColor='a0b0c0',npSpellIds='PRIVATE_SPELLS'},
 auras={Buffs={x=640,y=800,point='TOPRIGHT',flowOrigin=true},
  combatTimers={dots={},buffs={},cooldowns={},keep=true},trackers={missing={x=80,y=200,size=28,items={PRIVATE_TRACKER=true}}}},
 resources={enabled=true,parallelX=-240,parallelY=120,lanes={castColor={.125,.5,1},castWidth=20,otherOutsideIds='PRIVATE_IDS',comboSpacing=8,comboStyle=3},
  horizontalTimers={layouts={cast={x=320,y=-200,scale=1.2}}}},
 interface={actionBarOutsideCombatOpacity={main=10,right=0},actionBarFadeHover={main=false},
  nativeLayout={PlayerFrame={x=-320,y=200,scale=1.1,attachment={target='TargetFrame',x=10,y=12},visibilityRule='combat'},
  TargetFrame={comboPoints={anchor='left',x=7.5,y=-13,hidden=true}},
  TargetFrameToT={parentOffsetX=70,parentOffsetY=-8}},
  actionLayout={enabled=true,main={custom=true,columns=8,position={x=160,y=-350},prowlPage=true},paging={enabled=true}},
  experience={mode=2,opacity=80},minimapLayout={enabled=true,x=-160,y=-100,point='TOPRIGHT',relative='TOPRIGHT'},
  tooltipStyle={scale=1.2},customBinding='PRIVATE_KEY'},
 bags={backgroundOpacity=60,unified={enabled=true,columns=12,position={x=-160,y=100}},vendorSell={enabled=true},overrides={PRIVATE_ITEMS=true}},
 itemrack={x=320,y=80,scale=1.2,trinkets=true,trinketOocOpacity=0,sets={PRIVATE_SET=true}},
 questing={iconScale=125,completionBannerLayout={x=160,y=-100,width=300},ignored={PRIVATE_QUEST=true}},
 displays={loot={x=200,y=100,scale=85},combat={readySpells='PRIVATE_READY'}},
 alerts={loc={frameScale=.6,framePoint='CENTER',frameRelative='CENTER',frameX=80,frameY=-100},announcements={message='PRIVATE_MESSAGE'}},
 nearby={showList=true,x=320,y=100,watch={PRIVATE_WATCH=true}},
 combatText={areas={incoming={name='PRIVATE_AREA',x=160,y=0,style='Three Lanes'},custom={name='PRIVATE_CUSTOM'}},order={'incoming','custom'},triggers={PRIVATE_TRIGGER=true}},
 combatMeter={rows=10,trackSolo=true,sessions={PRIVATE_METER=true}},
 cooldowns={textSize=20,surfaces={nameplates={text=4}}},chat={colors={classNames=true},history={restore=true,lines={'PRIVATE_CHAT'}}},
 healing={opacity=45},rings={scale=90,sets={'PRIVATE_RINGS'}},tooltips={enabled=true},
 automation={enabled=true,restock={enabled=true}},_stormSetup={private='PRIVATE_SETUP'},
}
for _,key in ipairs(timers.keys)do
 for field,value in pairs(timerDefaults)do source.auras.combatTimers[key][field]=value end
end
local target={
 nameplates={npScalePercent=80,npSpellIds='TARGET_SPELLS'},
 interface={nativeLayout={PlayerFrame={x=50,y=70,attachment={target='FocusFrame',x=4,y=6},visibilityRule='solo'},
  TargetFrame={comboPoints={anchor='above',x=3,y=5},visibilityRule='group'},
  FocusFrame={x=85,y=80,hidden=true},TargetFrameToT={parentOffsetX=13,parentOffsetY=-4}},
  actionLayout={main={position={x=24,y=30},prowlPage=false},paging={enabled=false}}},
 auras={combatTimers={dots={schoolColors=false,hidden=false,x=48,y=60},buffs={},cooldowns={},keep=false}},
 combatText={areas={incoming={name='Local name',style='Straight'},custom={name='Local custom area'}},order={'incoming','custom'}},
 automation={enabled=false},chat={history={restore=false,lines={'local chat'}}},
}
EpochModsStormscionDB={characters={[name..' - PRIVATE_REALM']=source,['Receiver - PRIVATE_REALM']=target},uiFont='PRIVATE_FONT'}
local originalSource=E.Settings('nameplates')
local legacy=timers.ExportLayout()
local code=assert(S.Export())
assert(#code<65536 and code:match('^SUIL3:all;')and S.Export()==code)
assert(not code:find('PRIVATE',1,true)and not code:find('attachment',1,true)and not code:find('visibilityRule',1,true))
local comboID='interface.nativeLayout.TargetFrame.comboPoints'
local legacyID='interface.nativeLayout.ComboFrame.'
local function comboCode(token)return 'SUIL2:playerframe;'..comboID..'='..token end
local unitCode=assert(S.Export('playerframe'))
assert(unitCode:match('^SUIL2:playerframe;')and unitCode:find(comboID..'=left,7.5,-13,1',1,true))
assert(not unitCode:find(legacyID,1,true))
for _,scope in ipairs({'groupFrames','nameplates','auras','resources','actionBars','experience','minimapControls',
 'questing','bags','itemrack','displays','alerts','nearby','combatText','combatMeter','cooldowns','chat','healing','rings','tooltips'})do
 local version=(scope=='itemrack'or scope=='actionBars')and 3 or 1
 assert(S.Export(scope):match('^SUIL'..version..':'..scope..';'),scope)
end
local platesCode=assert(S.Export('nameplates'))
assert(not platesCode:find('auras.',1,true))
assert(originalSource.npScalePercent==95)

name='Receiver'
local active,shared,character=P.Info()
local _,live=P.LayoutContext()
local plateSettings=E.Settings('nameplates')
local nativeSettings=live.interface.nativeLayout.PlayerFrame
local function near(actual,expected)
 assert(type(actual)=='number'and math.abs(actual-expected)<.00001,tostring(actual)..' expected '..expected)
end
screenW,screenH=1000,800
local plan=assert(S.Preview(code))
assert(plan.count>35 and #plan.groups>15 and not S.CanUndo())
assert(plateSettings.npScalePercent==80 and nativeSettings.x==50)
assert(S.Apply(plan))
assert(P.Info()==active and E.Settings('nameplates')==plateSettings and live.interface.nativeLayout.PlayerFrame==nativeSettings)
assert(not shared and character=='Receiver - PRIVATE_REALM'and not P.CanUndo())
assert(applied.actionBars and applied.minimapControls and applied.tooltips and applied.resources and applied.playerframe)
assert(plateSettings.npScalePercent==95 and plateSettings.npSpellIds=='TARGET_SPELLS'and plateSettings.npNameHoverColor=='A0B0C0')
near(nativeSettings.x,-200);near(nativeSettings.y,160)
assert(nativeSettings.attachment.target=='FocusFrame'and nativeSettings.visibilityRule=='solo')
assert(live.interface.nativeLayout.FocusFrame==nil)
near(live.interface.nativeLayout.TargetFrameToT.parentOffsetX,70)
local targetLayout=live.interface.nativeLayout.TargetFrame
assert(targetLayout.comboPoints.anchor=='left'and targetLayout.comboPoints.hidden and targetLayout.visibilityRule=='group')
near(targetLayout.comboPoints.x,7.5);near(targetLayout.comboPoints.y,-13)
near(live.auras.Buffs.x,400);near(live.auras.Buffs.y,640)
near(live.interface.actionLayout.main.position.x,100);near(live.interface.actionLayout.main.position.y,-280)
near(live.bags.unified.position.x,-100);near(live.bags.unified.position.y,80)
near(live.resources.parallelX,-150);near(live.resources.parallelY,96)
near(live.resources.horizontalTimers.layouts.cast.x,200);near(live.resources.horizontalTimers.layouts.cast.y,-160)
assert(live.resources.lanes.castColor[1]==.125)
assert(live.resources.lanes.comboSpacing==8)
assert(live.resources.lanes.comboStyle==3 and live.itemrack.trinketOocOpacity==0)
assert(live.interface.actionBarOutsideCombatOpacity.main==10 and live.interface.actionBarOutsideCombatOpacity.right==0)
assert(live.interface.actionBarFadeHover.main==false)
assert(live.auras.combatTimers.dots.hidden==false and live.auras.combatTimers.dots.schoolColors==false and live.auras.combatTimers.keep==false)
assert(live.interface.actionLayout.main.prowlPage==false and live.interface.actionLayout.paging.enabled==false)
assert(live.automation.enabled==false and live.chat.history.lines[1]=='local chat'and not live.chat.history.restore)
assert(live.combatMeter.sessions==nil and live.combatMeter.trackSolo==nil)
assert(live.combatText.areas.incoming.name=='Local name'and live.combatText.areas.incoming.style=='Three Lanes')
assert(live.combatText.areas.custom.name=='Local custom area'and live.combatText.order[2]=='custom')
assert(EpochModsStormscionDB.uiFont=='PRIVATE_FONT')
assert(assert(S.Preview(code)).count==0)

plateSettings.npScalePercent=112
nativeSettings.x=-150
assert(S.CanUndo()and S.Undo())
assert(plateSettings.npScalePercent==112 and plateSettings.npNameHoverColor==nil)
assert(nativeSettings.x==-150 and nativeSettings.y==160 and nativeSettings.scale==nil)
assert(live.interface.nativeLayout.FocusFrame.hidden==true and live.interface.nativeLayout.FocusFrame.x==85)
assert(live.interface.nativeLayout.TargetFrameToT.parentOffsetX==13)
assert(targetLayout.comboPoints.anchor=='above'and not targetLayout.comboPoints.hidden and targetLayout.visibilityRule=='group')
assert(not S.CanUndo()and not S.Undo())

local comboPlan=assert(S.Preview(comboCode('right,-5,18,0')))
assert(comboPlan.count==1 and comboPlan.groups[1].changes[1].after=='Right (-5, 18)')
assert(targetLayout.comboPoints.anchor=='above'and S.Apply(comboPlan))
assert(targetLayout.comboPoints.anchor=='right'and not targetLayout.comboPoints.hidden)
assert(S.Apply(assert(S.Preview(comboCode('~'))))and targetLayout.comboPoints==nil)
assert(targetLayout.visibilityRule=='group'and S.Undo()and targetLayout.comboPoints.anchor=='right')

local legacyNativeCode='SUIL1:playerframe;'..legacyID..'x=0.4,-0.3;'..legacyID..'scale=1.8;'
 ..legacyID..'alpha=0.1;'..legacyID..'targetOffsetX=16,-22;'..legacyID..'hidden=1'
assert(S.Apply(assert(S.Preview(legacyNativeCode))))
assert(targetLayout.comboPoints.anchor=='legacy'and targetLayout.comboPoints.hidden and live.interface.nativeLayout.ComboFrame==nil)
near(targetLayout.comboPoints.x,16);near(targetLayout.comboPoints.y,-22)
assert(targetLayout.scale==nil and targetLayout.alpha==nil)
assert(assert(S.Export('playerframe')):find(comboID..'=legacy,16,-22,1',1,true))
assert(S.Undo()and targetLayout.comboPoints.anchor=='right')
local obsoleteCode='SUIL1:playerframe;'..legacyID..'x=0.4,0.5;'..legacyID..'scale=2'
assert(assert(S.Preview(obsoleteCode)).count==0 and targetLayout.comboPoints.anchor=='right')
targetLayout.comboPoints=nil
local legacyLocal={parentOffsetX=-40,parentOffsetY=27,targetOffsetX=30,targetOffsetY=8,hidden=true}
live.interface.nativeLayout.ComboFrame=legacyLocal
assert(assert(S.Export('playerframe')):find(comboID..'=legacy,-40,27,1',1,true))
assert(targetLayout.comboPoints==nil and live.interface.nativeLayout.ComboFrame==legacyLocal)
comboPlan=assert(S.Preview(comboCode('below,8,-3,0')))
legacyLocal.parentOffsetY=30
assert(not S.Apply(comboPlan))
legacyLocal.parentOffsetY=27
assert(S.Apply(assert(S.Preview(comboCode('below,8,-3,0')))))
assert(live.interface.nativeLayout.ComboFrame==nil and targetLayout.comboPoints.anchor=='below')
assert(S.Undo()and live.interface.nativeLayout.ComboFrame.parentOffsetY==27 and targetLayout.comboPoints==nil)
live.interface.nativeLayout.ComboFrame=nil

for _,bad in ipairs({false,'','SUIL2:nameplates;nameplates.npScalePercent=91','SUIL1:unknown;nameplates.npScalePercent=91',
 'SUIL1:nameplates;nameplates.npScalePercent=nan','SUIL1:nameplates;nameplates.npScalePercent=1e309',
 'SUIL1:nameplates;nameplates.npScalePercent=151','SUIL1:nameplates;nameplates.enabled=true',
 'SUIL1:nameplates;nameplates.enabled=0;nameplates.enabled=1','SUIL1:nameplates;nameplates.enabled=1;',
 'SUIL1:nameplates;nameplates.enabled=1;;nameplates.npBuffs=1','SUIL1:nameplates;resources.enabled=1',
 'SUIL1:all;;nameplates.npScalePercent=91','SUIL1:nameplates;;','SUIL1:nameplates;',
 'SUIL1:all;automation.enabled=1','SUIL1:all;nameplates.npSpellIds=17','SUIL1:all;interface.nativeLayout.PlayerFrame.visibilityRule=solo',
 'SUIL1:all;interface.nativeLayout.PlayerFrame.attachment.target=TargetFrame',
 comboCode('target,0,0,0'),comboCode('above,51,0,0'),comboCode('legacy,2049,0,0'),comboCode('left,0,nan,0'),
 comboCode('left,0,0,2'),comboCode('~')..';'..legacyID..'hidden=1',comboCode('~'):gsub('SUIL2','SUIL1'),
 'SUIL2:nameplates;'..comboID..'=below,1,2,0',
 'SUIL1:all;interface.nativeLayout.ForeignFrame.x=0,0','SUIL1:resources;resources.parallelX=.9,0',
 'SUIL1:resources;resources.parallelX=0.9,0','SUIL1:resources;resources.parallelX=0,0,0',
 'SUIL1:resources;resources.lanes.castColor=1,2,0','SUIL1:resources;resources.lanes.castColor=1,0,0,0',
 'SUIL1:resources;resources.lanes.comboSpacing=21',
 'SUIL1:resources;resources.lanes.comboStyle=4',
 'SUIL1:itemrack;itemrack.trinketOocOpacity=50','SUIL2:playerframe;playerframe.unitFadeOpacity=0',
 'SUIL3:itemrack;itemrack.trinketOocOpacity=-1','SUIL3:actionBars;interface.actionBarOutsideCombatOpacity.main=101',
 'SUIL1:all;chat.colors.classNames=1;lua=EvilFunction()',string.rep(' ',65536),string.rep(' ',65537),'SUI1:1:2:3'})do
 assert(not S.Preview(bad),tostring(bad):sub(1,100))
end
assert(S.Preview(string.rep(' ',30000)..platesCode..string.rep('\t',30000)))
assert(plateSettings.npScalePercent==112 and live.automation.enabled==false)

local function newPlan()return assert(S.Preview(platesCode))end
plan=newPlan();plateSettings.npScalePercent=110
assert(not S.Apply(plan)and plateSettings.npScalePercent==110)
plan=newPlan();screenW=1024
assert(not S.Apply(plan));screenW=1000
plan=newPlan();combat=true
assert(not S.Apply(plan)and not P.pending)
combat=false;P.draft={}
assert(not S.Apply(plan));P.draft=nil
P.pending={'select','invalid'}
assert(not S.Apply(plan));P.pending=nil
fail='nameplates'
assert(not S.Apply(plan)and plateSettings.npScalePercent==110 and not S.CanUndo())
fail=nil
assert(S.Apply(plan)and S.CanUndo())
combat=true
assert(not S.Undo()and S.CanUndo())
combat=false
assert(P.Select('PRIVATE_CHARACTER - PRIVATE_REALM'))
assert(not S.Undo()and not S.Apply(plan))
assert(P.Select(active)and not S.CanUndo())

local timerBefore=timers.Settings().dots.x
local timerPlan=assert(S.Preview('  '..legacy..'\n'))
assert(timerPlan.scope=='timers'and timerPlan.count>0)
assert(S.Apply(timerPlan))
near(timers.Settings().dots.x,100);near(timers.Settings().dots.y,-80)
assert(timers.Settings().dots.hidden==false and timers.Settings().dots.schoolColors==false)
assert(S.Undo()and timers.Settings().dots.x==timerBefore)

local buttons,labels={},{}
E.ConfigWidgets={
 text=function(_,caption)local f=CreateFrame('FontString');f:SetText(caption);labels[#labels+1]=f;return f end,
 dropdown=function(_,caption,_,callback)local f=CreateFrame('Button');buttons[caption]=f;f.click=callback;return f end,
 button=function(_,caption,_,callback)local f=CreateFrame('Button');buttons[caption]=f;f.click=callback;return f end,
 editBox=function()local f=CreateFrame('EditBox');E.testLayoutEdit=f;return f end,
}
E.CPA.SetPanelAppearance=noop
E.CPA.RegisterEscapeWindow=noop
E.GetConfigScale=function()return 1 end
E.ResourceChoiceMenu=function(_,_,_,choose)choose('nameplates')end
assert(SLASH_STORMUILAYOUTSHARING1=='/suilayout')
assert(SLASH_EPOCHMODSSTORMSCION1=='/sui')
local window=assert(SlashCmdList.STORMUILAYOUTSHARING())
assert(window==E.OpenLayoutSharing()and window.shown)
assert(labels[2]:GetText():find('frame attachments and visibility rules stay local',1,true))
E.Settings('nameplates').npScalePercent=81
buttons['Full visual layout']:click()
buttons['Generate code']:click()
assert(E.testLayoutEdit:GetText():match('^SUIL1:nameplates;')and E.testLayoutEdit.highlighted)
buttons['Paste code']:click()
E.testLayoutEdit:SetText(platesCode)
assert(buttons['Apply changes'].enabled==false)
buttons['Preview changes']:click()
assert(buttons['Apply changes'].enabled==true)
buttons['Apply changes']:click()
assert(buttons['Undo import'].enabled==true)
buttons['Undo import']:click()
assert(buttons['Undo import'].enabled==false)
window:Hide()
assert(not E.testLayoutEdit.focus)

local areaCode='SUIL1:combatText;combatText.areas.outgoing.x=0.1,-0.2;combatText.areas.outgoing.style=Three_Lanes'
local missingArea=assert(S.Preview(areaCode))
assert(missingArea.count==0 and missingArea.skipped==2 and not S.Apply(missingArea))
assert(live.combatText.areas.outgoing==nil)
name='First use'
local fresh=E.Settings('combatText')
local freshArea=assert(S.Preview(areaCode))
assert(freshArea.count==2 and freshArea.skipped==0 and fresh.areas==nil)
fail='combatText'
assert(not S.Apply(freshArea)and fresh.areas==nil)
fail=nil
assert(S.Apply(freshArea)and fresh.areas.outgoing.name=='Outgoing'and fresh.areas.outgoing.style=='Three Lanes')
near(fresh.areas.outgoing.x,100);near(fresh.areas.outgoing.y,-160)
assert(S.Undo()and fresh.areas.outgoing.x==180 and fresh.areas.outgoing.style=='Parabola')
dofile('epoch-mods-stormbar-core.lua')
dofile('epoch-mods-stormbar-widgets.lua')
dofile('epoch-mods-stormbar-sharing.lua')
local bar=E.StormBar.DB().bars[1]
local settings=E.StormBar.DB()
settings.enabled=true;settings.hideBags=true;settings.ignore={Gold=true}
bar.intensity=.4;bar.rows[1][1].bagTray=false
bar.combat='dim';bar.rows[1][2].hidden=true
bar.rows[1][#bar.rows[1]+1]={id='durability',anchor='right',lowOnly=false}
local barCode=assert(S.Export('stormbar'))
assert(barCode:match('^SUIL2:stormbar;') and not barCode:find('PRIVATE'))
assert(barCode:match('stormbar%.bars=2:') and not barCode:find('hideBags') and not barCode:find('ignore'))
bar.size='normal'
bar.combat=true;bar.rows[1][2].hidden=nil;bar.rows[1][#bar.rows[1]].lowOnly=nil
local barPlan=assert(S.Preview(barCode))
assert(barPlan.count==1 and barPlan.groups[1].changes[1].notes[1]=='Top bar · Will be hidden · Gold')
assert(bar.size=='normal' and not S.CanUndo())
local invalid=barCode:gsub('stormbar%.bars=2:','stormbar.bars=3:',1)
assert(not S.Preview(invalid) and bar.size=='normal' and not S.CanUndo())
local legacyBar='SUIL2:stormbar;stormbar.bars=1:bTOP,compact,1,,storm,none,0.95,4,dim,0,1,iconValue,:1durability,left,,,,,,,:1gold,right,,,,,,,'
assert(S.Preview(legacyBar))
assert(not S.Preview(barCode:gsub('2:stormbar;','1:stormbar;',1)))
buttons['Paste code']:click();E.testLayoutEdit:SetText(barCode);buttons['Preview changes']:click()
local hiddenNote
for _,label in ipairs(labels)do
 if label:GetText():find('Top bar · Will be hidden · Gold',1,true)then hiddenNote=true end
end
assert(hiddenNote and buttons['Apply changes'].enabled)
assert(S.Apply(barPlan))
local imported=E.StormBar.DB().bars[1]
assert(imported.size=='compact' and imported.intensity==.4 and imported.rows[1][1].bagTray==false)
assert(imported.combat=='dim' and imported.rows[1][2].hidden==true and imported.rows[1][#imported.rows[1]].lowOnly==false,
 'layout sharing must preserve the two widget visibility flags')
assert(settings.enabled and settings.hideBags and settings.ignore.Gold)
assert(S.Undo() and E.StormBar.DB().bars[1].size=='normal')
local restored=E.StormBar.DB().bars[1]
assert(restored.combat==true and restored.rows[1][2].hidden==nil and restored.rows[1][#restored.rows[1]].lowOnly==nil)
print('Layout sharing passed private data isolation, scoped transfer, resolution scaling, malformed input, preview, undo, timer compatibility and window controls')

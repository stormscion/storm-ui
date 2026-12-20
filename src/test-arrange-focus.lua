local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
local function frame(strata)
 local f=CreateFrame('Frame')
 f.strata=strata;f.level=1
 function f:GetFrameStrata()return self.strata end
 function f:SetFrameStrata(s)self.strata=s end
 function f:SetFrameLevel(l)self.level=l end
 function f:GetFrameLevel()return self.level end
 function f:GetEffectiveScale()return 1 end
 f:SetSize(40,40)
 return f
end
dofile('epoch-mods-combat-movers.lua')
local bag,loot=frame('DIALOG'),frame('DIALOG')
local container=frame('DIALOG')
bag.target,bag.grip=frame('DIALOG'),frame('DIALOG')
loot.target=frame('MEDIUM')
E.Bags={Unified={frame=bag.target,bags={[0]=container}}}
E.TrackLayoutMover(bag,nil,'bags')
E.TrackLayoutMover(loot,nil,'displays')
bag:Fire('OnMouseDown','LeftButton')
assert(bag.strata=='FULLSCREEN'and container.strata=='FULLSCREEN'and bag.grip.strata=='FULLSCREEN')
assert(bag.target.strata=='FULLSCREEN'and loot.strata=='DIALOG')
loot:Fire('OnMouseDown','RightButton')
assert(bag.strata=='DIALOG'and container.strata=='DIALOG'and bag.target.strata=='DIALOG')
assert(loot.strata=='FULLSCREEN'and loot.target.strata=='FULLSCREEN')
loot:Hide()
assert(loot.strata=='DIALOG'and loot.target.strata=='MEDIUM')
print('PASS: arrange selection raises preview and independent container frames, restores on change and hide')

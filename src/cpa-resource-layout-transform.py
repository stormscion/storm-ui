"""Keep only linked opposite-facing resource geometry, preserving its arithmetic."""
def simplify(s):
    def section(start,end,replacement):
        nonlocal s
        a=s.index(start);b=s.index(end,a);s=s[:a]+replacement+s[b:]
    section('local function SharedValue(key)','local function ReadoutFont()',"local function SharedValue(key)return db[key]end\nlocal function SetShared(key,value)db[key]=value end\n")
    section('function HUD.SwapSides()','local function Percent(',"function HUD.SwapSides()\n    Init();db.parallelSwapped=not db.parallelSwapped;HUD.Apply()\n    if refreshOptions then refreshOptions()end\nend\n")
    section('local function GeometryFor(kind)','local function RibbonGate(',"""local function GeometryFor(kind)
    local density=(BASE_COUNT-1)/(COUNT-1)
    local mirror=db.parallelDirection==1 and -1 or 1
    if kind=='mana' then mirror=-mirror end
    local side=kind=='health' and -1 or 1
    if db.parallelSwapped then side=-side end
    return {spacing=db.parallelSpacing*density,curvature=db.parallelCurvature,mirror=mirror,
        horizontal=db.parallelHorizontal,offset=side*db.parallelDistance/2,fixedOffset=true,outside=mirror}
end
local strokes={}
""")
    section('        -- GetCenter coordinates are in the root', '        m.dragX=nil;HUD.Apply()',"""        -- Both meters share the same screen-space group anchor.
        local scale=root:GetScale()
        db.parallelX=x*scale-cx;db.parallelY=y*scale-cy
""")
    s=s.replace('    db.parallel=db.layoutStyle==2\n','')
    s=s.replace('db.parallel and db.parallelScale or s.scale*db.sharedScale','db.parallelScale')
    s=s.replace('(db.parallel and db.parallelSpacing or s.spacing)*density','db.parallelSpacing*density')
    s=s.replace('db.parallel and db.parallelCurvature or s.curvature','db.parallelCurvature')
    section('        local horizontal=s.horizontal','        root:SetScale(scale)',"""        local horizontal=db.parallelHorizontal
        local mirror=db.parallelDirection==1 and -1 or 1
        if kind=='mana' then mirror=-mirror end
        local posX,posY=db.parallelX,db.parallelY
""")
    s=s.replace('db.parallel and (150+db.parallelDistance) or 150','150+db.parallelDistance')
    section('        local offset=0','        for i=1,COUNT do',"""        local side=kind=='health' and -1 or 1
        if db.parallelSwapped then side=-side end
        local offset=side*db.parallelDistance/2
        m.geometry={spacing=spacing,curvature=curvature,mirror=mirror,horizontal=horizontal,
            offset=offset,fixedOffset=true,outside=mirror}
""")
    section('            if db.parallel then','            if horizontal then x,y=y,-x end','            x=x+offset\n')
    s=s.replace("not db.parallel or kind=='health' or not db.health.enabled", "kind=='health' or not db.health.enabled")
    s=s.replace('local baseOffset=g.fixedOffset and g.offset or 0','local baseOffset=g.offset')
    s=s.replace('local offset=(g.fixedOffset and 0 or g.offset)+(extra or 0)','local offset=extra or 0')
    s=s.replace('local parallelKeys={scale=true,spacing=true,curvature=true,horizontal=true,mirror=true,x=true,y=true}\n','')
    s=s.replace('    if db.moveTogether==nil then db.moveTogether=true end\n','')
    s=s.replace('enabled=true, x=-110, y=-100, scale=1, width=28, height=11.25,','enabled=true, width=28, height=11.25,')
    s=s.replace('    spacing=9, curvature=1, mirror=false, horizontal=false, reverse=false,','    reverse=false,')
    s=s.replace("d.x=110;d.mirror=true;d.color=",'d.color=')
    s=s.replace('layoutStyle=2,parallelSwapped=false,parallelDirection=2,parallelOpposite=true,sharedScale=1,','parallelSwapped=true,parallelDirection=2,')
    s=s.replace('parallelDistance=34,parallelCurvature=1,parallelScale=1,parallelSpacing=9,','parallelDistance=320,parallelCurvature=1.4,parallelScale=.55,parallelSpacing=9,')
    s=s.replace('parallelHorizontal=false,parallelX=(db.health.x+db.mana.x)/2,','parallelHorizontal=false,parallelX=0,')
    s=s.replace('parallelY=(db.health.y+db.mana.y)/2,segmentCount=20','parallelY=0,segmentCount=20')
    s=s.replace('(COUNT-1)*s.spacing/2+s.height/2+10','(COUNT-1)*db.parallelSpacing/2+s.height/2+10')
    # The pooled comet permanently replaces this hidden flat source spark.
    # Keep its lightweight metadata for legacy layout callers, not 192 unused textures.
    section('    for i=1,LINE_STEPS do\n        local texture=sparkClip:CreateTexture', '    sparkClip:Hide()', '')
    s=s.replace("local styles = {'Rectangles','Soft chevrons','Curved rectangles'}\n",'')
    s=s.replace("local files = {'Segment','SegmentChevron','SegmentCurved'}\n",'')
    import re
    assert not re.search(r'\bdb\.(parallel|parallelOpposite|layoutStyle|moveTogether|sharedScale)\b',s),'Legacy layout branch remains'
    assert not re.search(r'\bs\.(x|y|scale|spacing|curvature|horizontal|mirror)\b',s),'Unused separate geometry remains'
    return s

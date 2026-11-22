use(enable)
check(panel and panel.scan.count == 4 and scans == 1, "inclusive 50 tiles, living contacts only")
check(panel.scan.same.d2 == 4 and panel.scan.other.d2 == 2 and not panel.alertSince, "nearest same and cross-floor are independent")
local function step(list)
    zombies = list
    now = now + 300
    panel:update()
end
local function sub(ctx,key)
    local opt = ctx:getOptionFromName(PREFIX..key)
    return ctx.children[opt.subOption]
end
local function panelSettings()
    check(panel:onRightMouseDown() and panel:onRightMouseUp(), "right click consumed")
    return lastContext
end
local function displayToggle(ctx,profile,key)
    use(sub(ctx,profile):getOptionFromName(PREFIX..key))
end
local function switchMode()
    use(panelSettings():getOptionFromName(PREFIX..(panel.state.compact and "SwitchExpanded" or "SwitchCompact")))
end
local function selectRange(n)
    use(sub(panelSettings(),"ScanRange"):getOptionFromName(PREFIX.."Range|"..n))
end
local function switchFloor()
    use(sub(panelSettings(),"FloorFilter"):getOptionFromName(PREFIX..(panel.state.sameOnly and "AllFloors" or "OnlySame")))
end
do
    check(panel.state.compact and panel.display.plot and not panel.coordsText, "fresh compact view prioritizes the map")
    check(panel.width==208 and panel.height==224, "baseline dimensions for 14-pixel text")
    local _,_,inv=menu(watch)
    local settings=sub(inv,"DisplaySettings")
    check(#sub(settings,"ExpandedDisplay").options==9 and #sub(settings,"CompactDisplay").options==9,"independent watch settings")
    displayToggle(settings,"CompactDisplay","ShowCoords")
    check(panel.coordsText and panel.height==224+panel.line,"coordinates opt-in adds exactly one row")
    displayToggle(panelSettings(),"CompactDisplay","ShowCoords")
    for _,key in ipairs({"ShowCount","ShowNearest","ShowPlot","ShowRange","ShowAlert"}) do
        displayToggle(panelSettings(),"CompactDisplay",key)
    end
    panel.text={}; panel.drawnGrid=nil
    panel:render()
    check(#panel.text==1 and panel.text[1]==PREFIX.."Title" and not panel.drawnGrid,"all-hidden view is still accessible")
    switchMode()
    check(panel.coordsText and panel.display.plot and panel.display.alert,"expanded settings independent")
    for _,key in ipairs({"ShowCount","ShowNearest","ShowPlot","ShowRange","ShowAlert"}) do
        displayToggle(panelSettings(),"CompactDisplay",key)
    end
    displayToggle(panelSettings(),"ExpandedDisplay","ShowBearing")
    displayToggle(panelSettings(),"ExpandedDisplay","ShowFloor")
    check(panel.rows[1].text==PREFIX.."Nearest|2.0" and panel.rows[2].text=="X 10","distance-only readout")
    displayToggle(panelSettings(),"ExpandedDisplay","ShowBearing")
    displayToggle(panelSettings(),"ExpandedDisplay","ShowFloor")
    check(scans==1,"display changes reuse the scan")
    local legacyState = {range=25,watchId=71,panelX=32,compact=false,
        compactDisplay={plot=false,details=false,coords=false}, expandedDisplay={coords=true}}
    local actor = {getModData=function() return {SuQingWristRadar=legacyState} end}
    Memory.forPlayer(actor)
    check(legacyState.compact and Memory.displayFor(legacyState,true).plot and legacyState.watchId==71
        and legacyState.range==25 and legacyState.panelX==32,"untouched old profiles upgrade to map-first")
    legacyState.layoutVersion=nil
    legacyState.compact=false
    legacyState.compactDisplay={coords=true,plot=false}
    Memory.forPlayer(actor)
    check(not legacyState.compact and not legacyState.compactDisplay.plot and legacyState.compactDisplay.coords,"custom old display choices survive")
end
local function at(dx,dy,dz,target,dead)
    return zombie(player:getX()+dx, player:getY()+dy, player:getZ()+dz, dead, target)
end
local function crowd(n)
    local list = {}
    for i=1,n do
        local dx = (i % 39) - 19
        local dy = (math.floor(i/39) % 39) - 19
        list[i] = at(dx,dy,(i%3)-1)
    end
    return list
end
panel:update()
check(scans == 1, "no scan between refreshes")
step({ at(3,0,0,player) })
check(panel.alertSince == now and panel.scan.threat.d2 == 9, "same floor, targeting survivor, exactly three tiles")
panel:render()
local bright = panel.alertAlpha
displayToggle(panelSettings(),"ExpandedDisplay","ShowAlert")
panel.alertAlpha=nil
panel:render()
check(not panel.alertAlpha and panel.scan.threat.d2==9,"hidden warning does not erase threat data")
displayToggle(panelSettings(),"ExpandedDisplay","ShowAlert")
now=now+500
panel:render()
check(bright and bright>0.95 and panel.alertAlpha < 0.5, "edge actually pulses from bright to dim")
local began = panel.alertSince
step({ at(1,1,0,player) })
check(panel.alertSince == began, "continuous threat keeps flash phase")
for _,item in ipairs({at(0,0,0),at(1,0,0,{}),at(0,0,1,player),at(3.001,0,0,player),at(0,0,0,player,true)}) do
    step({item})
    check(not panel.alertSince, "unaware, other target, other floor, outside range or dead cannot trigger")
end
step({at(0,0,0,player)})
check(panel.scan.threat.d2 == 0 and panel.alertSince, "overlapping attacker retained")
switchMode()
check(state.compact and panel.alertSince and not panel.hint, "compact HUD retains alert")
switchMode()
selectRange(({[50]=10,[10]=25,[25]=50})[state.range])
check(state.range == 10 and panel.scan.count == 1, "range cycles from 50 to 10")
selectRange(({[50]=10,[10]=25,[25]=50})[state.range])
check(state.range == 25, "medium range")
selectRange(({[50]=10,[10]=25,[25]=50})[state.range])
step({at(3,-4,0),at(-1,0,2)})
check(panel.scan.same.d2 == 25 and panel.scan.other.d2 == 1, "five-tile diagonal readout")
panel.mx,panel.my = panel.width/2-94/50,panel.gridY
step(zombies)
check(panel.hovered and panel.hovered.dz == 2, "pointer resolves a different floor in sparse mode")
step(zombies)
step(zombies)
check(panel.hint and panel.hint.visible, "hover opens a separate tooltip without expanding the HUD")
panel.mx=nil
switchFloor()
check(state.sameOnly and panel.scan.count == 1 and not panel.scan.other.d2, "same floor filter changes count and candidates")
switchFloor()

local S = require("SuQingWristRadar/Scan")
for i,p in ipairs({{0,-1},{1,-1},{1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1}}) do
    local previous = player.getForwardDirection
    player.getForwardDirection = function() return {getX=function() return p[1] end,getY=function() return p[2] end} end
    local scanCount = scans
    panel:render()
    local len = math.sqrt(p[1]*p[1]+p[2]*p[2])
    check(math.abs(panel.tipX-panel.width/2-8.3*p[1]/len)<0.001 and
        math.abs(panel.tipY-panel.gridY-8.3*p[2]/len)<0.001 and scans==scanCount,"live arrow tip matches world direction")
    player.getForwardDirection = previous
    check(S.sector(p[1],p[2]) == i-1 and S.relative(p[1],p[2],0,-1)==i-1, "north-up and facing sectors")
end
do
    local previous = player.getForwardDirection
    player.getForwardDirection = function() return {getX=function() return 0 end,getY=function() return 0 end} end
    local x,y = panel.tipX,panel.tipY
    panel:render()
    check(panel.tipX==x and panel.tipY==y, "zero facing retains last valid heading")
    player.getForwardDirection = previous
end
check(S.relative(1,0,1,0)==0 and S.relative(0,-1,1,0)==6 and not S.sector(0,0), "relative bearing rotates with the survivor")
for _,range in ipairs({10,25,50}) do
    selectRange(range)
    for _,dz in ipairs({0,1,-1}) do
        for _,target in ipairs({false,player,{},false}) do
            step({at(3,-4,dz,target or nil)})
            panel.markCount=0
            panel:render()
            local mark=panel.lastMark
            check(panel.markCount==1 and mark.size==({[10]=7,[25]=5,[50]=3})[range] and mark.dz==dz,"one scaled glyph for each floor")
            check(math.abs(mark.x-panel.width/2-3*94/range)<0.001 and math.abs(mark.y-panel.gridY+4*94/range)<0.001,"glyph preserves world offset at each zoom")
            check(mark.yellow==(target==player) and not panel.alertSince,"yellow follows live targeting independently of close warning")
        end
    end
end
step({at(1,0,0,player),at(1,0,0),at(49,0,1,player),at(48,0,0,{})})
panel.markCount=0
panel:render()
check(panel.alertSince and #panel.scan.targeting==2 and panel.markCount==4 and panel.lastMark.yellow,"both trackers drawn last over ordinary contacts")
step({at(1,0,0,{})})
panel:render()
check(#panel.scan.targeting==0 and not panel.lastMark.yellow and not panel.alertSince,"switching target clears yellow and close warning")
for _,n in ipairs({8,32,40,128,512,2000,10000}) do
    local list = crowd(n)
    list[n] = at(0,0,0,player)
    panel.mx,panel.my = panel.width/2,panel.gridY
    step(list)
    check(panel.scan.count==n and #panel.scan.points==n,"all scanned contacts retained "..n)
    check(panel.scan.threat.d2==0 and panel.scan.same.d2==0 and panel.alertSince and panel.hovered,
        "overlapping last attacker is still tracked and hover remains available")
    for idx=1,n do
        local z,p=list[idx],panel.scan.points[idx]
        assert(p.x == z:getX()-player:getX() and p.y == z:getY()-player:getY() and p.dz == z:getZ()-player:getZ())
    end
    panel.markCount=0
    panel:render()
    check(panel.markCount==n,"one plotted glyph for each zombie, including exact overlaps "..n)
end
panel.mx=nil
step({})
check(#panel.scan.points==0 and not panel.alertSince and not panel.scan.same.d2 and not panel.scan.other.d2, "clear removes stale marks and threat")
panel.alertAlpha=nil
panel:render()
check(not panel.alertAlpha, "border returns to normal after last threat clears")
player.x = -2.25
step({})
check(panel.coordsText == PREFIX.."Coords|-3|20|2" and not state.entries, "live negative coordinates, no history")
player.x = 10
panel:setX(135)
panel:setY(184)
handlers.save()
selectRange(({[50]=10,[10]=25,[25]=50})[state.range])
switchFloor()
switchMode()
handlers.exit()
check(not panel and state.watchId==watch:getID(), "menu teardown preserves switch")
handlers.load()
check(panel and panel.watch==watch and panel.x==135 and panel.y==184 and state.compact and state.sameOnly and state.range==10,
    "restore panel, switch, filter, scale and mode")
local replacement=newItem("AlarmClockClothing", WATCH,"digital","rightWrist")
replacement.data=watch.data
inventory:Remove(watch)
bag:AddItem(replacement)
step({})
check(panel.watch==replacement,"wrist replacement continues in nested inventory")
bag:Remove(replacement)
ground:AddItem(replacement)
step({})
check(not panel and not state.watchId,"external storage stops radar")
ground:Remove(replacement)
inventory:AddItem(replacement)
use(menu(replacement))
use(menu(replacement))
handlers.exit()
handlers.load()
check(not panel and not state.watchId, "explicit off persists")
do
    local _,_,inventoryMenu = menu(replacement)
    displayToggle(sub(inventoryMenu,"DisplaySettings"),"CompactDisplay","ShowCoords")
    check(not panel and not state.watchId, "settings are editable while the watch is off")
    use(menu(replacement))
    check(panel.coordsText and panel.state.compact, "closed-watch preferences apply on opening")
    use(menu(replacement))
end
handlers.exit()
local oldEntries={{x=11}}
player.data={SuQingPortableVirusRadar={panelX=41,panelY=61,watchId=777,entries=oldEntries}}
local legacy=newItem("AlarmClockClothing",WATCH,"digital","leftWrist")
legacy.data={SuQingPortableVirusDetector=true,SuQingPortableRadarId=777}
inventory:AddItem(legacy)
handlers.load()
check(panel and panel.watch==legacy and panel.x==41 and panel.y==61 and not panel.state.entries,
    "old upgraded watch, position and switch restored without importing history")
RadarTestPreview = function(listSize, compact, range)
    -- Offline drawing fixture, used by the renderer to exercise the live panel.
    local list
    if listSize == 40 then
        list = {}
        for _, group in ipairs({{-13.6,0,1},{-6,-43,1},{-34,-29,8},{-19,-18,4},{-40,-2,3},
                {-24,-.5,6},{-15,10,4},{1,19,2},{-34,25,2},{18,36,3},{-1,41,6}}) do
            for j=1,group[3] do list[#list+1]=at(group[1]+((j-1)%3)*1.7,group[2]+math.floor((j-1)/3)*2.1,0) end
        end
        list[1]=at(-13.6,0,0,player)
    elseif listSize == 3 then list={at(-3,4,0,player),at(4,1,1),at(1,-6,-1)}
    elseif listSize > 8 then list=crowd(listSize); list[listSize]=at(2,0,0,player)
    else list={at(8,-6,0),at(-16,9,1),at(21,17,-1),at(-12,-20,0),at(16,21,0)} end
    if panel.state.compact ~= compact then panel.state.compact=compact; panel:layout() end
    panel.state.range=range or 50
    panel.state.sameOnly=false
    player.getForwardDirection=function() return {getX=function() return 1 end,getY=function() return -1 end} end
    step(list)
    return panel
end
local history = player.data.SuQingPortableVirusRadar
check(history.entries == oldEntries and #oldEntries==1, "old history left intact")
use(menu(legacy))
handlers.exit()
handlers.load()
check(not panel and not Memory.forPlayer(player).entries, "legacy switch imported only once")
use(menu(legacy))
player.dead=true
step({})
check(not panel, "death closes radar")
player.dead=false
use(menu(legacy))
-- Re-run entry in a deliberately conflicting mod set. New menu/start handlers must stay unregistered.
local oldFill, oldLoad = handlers.fill, handlers.load
handlers.fill, handlers.load = nil,nil
legacyActive = true
assert(loadstring(SOURCES.Menu,"Menu"))()
check(not handlers.fill and not handlers.load,"dual activation does not register two radar entry points")
legacyActive = false
network=true
assert(loadstring(SOURCES.Menu,"Menu"))()
check(not handlers.fill and not handlers.load,"multiplayer has no radar callbacks")
network=false
handlers.fill, handlers.load = oldFill,oldLoad
return "PASS " .. assertions .. " checks"

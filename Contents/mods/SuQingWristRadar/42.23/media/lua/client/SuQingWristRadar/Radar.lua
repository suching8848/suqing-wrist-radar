require "ISUI/ISPanel"
require "ISUI/ISToolTip"
require "ISUI/ISContextMenu"
local Core = require "SuQingWristRadar/Core"
local Memory = require "SuQingWristRadar/Memory"
local Scan = require "SuQingWristRadar/Scan"

local Radar = {}
local Panel = ISPanel:derive("SuQingWristRadarPanel")
local FONT = UIFont.NewSmall
local WIDTH, RADIUS, INTERVAL = 208, 94, 300
local GRID = "media/ui/SuQingWristRadar/RangeGrid.png"
local RANGES = {10, 25, 50}
local MARK_SIZE = {[10]=7, [25]=5, [50]=3}
local active, session
local function tr(key, ...)
    return getText("UI_SQWR_" .. key, ...)
end
local function floorName(dz)
    if dz == 0 then return tr("Same") end
    return tr(dz > 0 and "Up" or "Down", tostring(math.abs(dz)))
end
local function readout(label, p, show)
    local sector = Scan.sector(p.x, p.y)
    return tr(label, string.format("%.1f", math.sqrt(p.d2))),
        show.bearing and (sector and tr("Dir" .. sector) or tr("Here")) or nil,
        show.floor and floorName(p.dz) or nil
end

function Panel:hideHint()
    if self.hint then
        self.hint:removeFromUIManager()
        self.hint:setVisible(false)
        self.hint = nil
    end
    self.hintText, self.hintSince = nil, nil
end

function Radar.savePosition()
    if active then active.state.panelX, active.state.panelY = active:getX(), active:getY() end
end
local function detach()
    if active then
        active:hideHint()
        active:setVisible(false)
        active:removeFromUIManager()
        active = nil
    end
end
function Radar.close()
    if active then
        Radar.savePosition()
        active.state.watchId = nil
        detach()
    end
end
function Radar.isOpen(watch)
    return active ~= nil and active.watch == watch
end

-- Pack related values together, moving whole fields to a second line for large fonts.
local function addRow(panel, y, first, second, third, highlight)
    local rows = panel.rows
    local width, start = 0, #rows + 1
    local gap = 8
    if second or third then
        local measure = panel.tm
        local total = measure:MeasureStringX(FONT,first)
        if second then total = total + measure:MeasureStringX(FONT,second) end
        if third then total = total + measure:MeasureStringX(FONT,third) end
        gap = math.max(4,math.min(gap,math.floor((WIDTH-16-total)/(second and third and 2 or 1))))
    end
    local function field(text, gold)
        if not text then return end
        local w = panel.tm:MeasureStringX(FONT, text)
        local zoom = math.min(1, (WIDTH-16) / math.max(1,w))
        w = w * zoom
        if width > 0 and width + gap + w > WIDTH-16 then
            for i = start, #rows do rows[i].x = rows[i].x + (WIDTH-width)/2 end
            y, width, start = y + panel.line, 0, #rows+1
        end
        if width > 0 then width = width + gap end
        rows[#rows+1] = {text=text, x=width, y=y, gold=gold, zoom=zoom}
        width = width + w
    end
    field(first,highlight)
    field(second)
    field(third)
    for i = start,#rows do rows[i].x = rows[i].x + (WIDTH-width)/2 end
    return y + panel.line
end

function Panel:layout(show)
    local s, state = self.scan, self.state
    show = show or Memory.displayFor(state, state.compact)
    self.display = show
    local range = show.controls and tr("Range", tostring(state.range)) or nil
    local count = show.count and tr("Count", tostring(s.count)) or nil
    local primary = s.same.d2 and s.same or s.other
    local distance, bearing, floor
    local gold = show.nearest and primary.d2 ~= nil
    if show.nearest then
        if gold then distance,bearing,floor = readout("Nearest",primary,show) else distance = tr("Clear") end
    end
    local x = show.coords and s.x or nil
    local yCoord = x and s.y or nil
    local z = x and s.z or nil
    local coords = x and tr("Coords", tostring(x), tostring(yCoord), tostring(z)) or nil
    local header = range or count
    local title = not header and not show.plot and not distance and not coords and tr("Title") or nil
    local line = self.tm:getFontHeight(FONT) + 3
    local font = self.tm.getFontFromEnum and self.tm:getFontFromEnum(FONT)
    local last = self.layoutCache
    if last and last.line == line and last.font == font and last.plot == show.plot
        and self.rangeText == range and self.countText == count and self.primaryText == distance
        and last.gold == gold and last.bearing == bearing and last.floor == floor
        and self.coordsText == coords and last.x == x and last.y == yCoord and last.z == z
        and last.title == title then return end

    self.layoutCache = {line=line, font=font, plot=show.plot, gold=gold, bearing=bearing,
        floor=floor, x=x, y=yCoord, z=z, title=title}
    self.rangeText, self.countText = range, count
    self.primaryText, self.coordsText = distance, coords
    self.rows, self.line = {}, line
    local y = 4
    local left = self.rangeText and self.tm:MeasureStringX(FONT,self.rangeText) or 0
    local right = self.countText and self.tm:MeasureStringX(FONT,self.countText) or 0
    self.stackedHeader = left + right + 22 > WIDTH
    self.countY = self.stackedHeader and (4+self.line) or 4
    if header then
        if show.plot and not self.stackedHeader and math.max(left,right) < 76 and self.line <= 23 then
            y = math.max(11, math.ceil(self.line/2))
        else
            y = 4+self.line + (self.stackedHeader and self.line or 0)
        end
    end
    if show.plot then
        self.gridY = y + RADIUS
        y = y + 2*RADIUS + 3
    end
    self.ruleY = y-2
    if distance then y = addRow(self,y,distance,bearing,floor,gold) end
    local bottomPad = show.plot and show.nearest and math.max(0,224-y) or 5
    if coords then y = addRow(self,y,"X "..x,"Y "..yCoord,"Z "..z) end
    if title then y = addRow(self,y,title) end
    local height = y + bottomPad
    if height ~= self.height then
        self:setHeight(height)
        self:setY(self:getY())
    end
end

function Panel:update()
    if self ~= active then return end
    local now = getTimestampMs()
    if self.lastScan and now >= self.lastScan and now - self.lastScan < INTERVAL then return end
    local character = self.character
    if character:isDead() then Radar.close(); return end
    if not Core.isCarried(character, self.watch) or not Core.isInstalled(self.watch) then
        self.watch = Memory.findWatch(character, self.state)
        if not self.watch then Radar.close(); return end
    end
    local cell = getCell()
    local s, state = self.scan, self.state
    local show = Memory.displayFor(state, state.compact)
    Scan.update(s, character, cell and cell:getZombieList(), state.range, state.sameOnly, show.plot)
    if s.threat.d2 then
        if not self.alertSince or now < self.alertSince then self.alertSince = now end
    else self.alertSince = nil end
    self.lastScan = now
    self:layout(show)
    self:updateHint(now)
end

function Panel:updateHint(now)
    local s, show = self.scan, self.display
    self.hovered = nil
    if not show.details or self.moving or not self:isMouseOver() then self:hideHint(); return end
    local mx, my = self:getMouseX(), self:getMouseY()
    local hint
    if show.plot and my >= self.gridY-RADIUS and my <= self.gridY+RADIUS then
        local best, scale = 49, RADIUS / self.state.range
        for i = 1, #s.points do
            local p = s.points[i]
            local dx, dy = p.x*scale - (mx-WIDTH/2), p.y*scale - (my-self.gridY)
            local d2 = dx*dx + dy*dy
            if d2 < best or (d2 == best and self.hovered and p.targeting and not self.hovered.targeting) then
                self.hovered,best = p,d2
            end
        end
    end
    if self.hovered then
        local dist, bearing, floor = readout("Pointed",self.hovered,show)
        hint = dist .. (bearing and ("  "..bearing) or "") .. (floor and ("  "..floor) or "")
        local relative = Scan.relative(self.hovered.x,self.hovered.y,s.fx,s.fy)
        if bearing and relative then hint = hint .. "  " .. tr("Rel"..relative) end
    elseif my <= self.countY + self.line then
        hint = self.legend
    end
    if not hint then self:hideHint(); return end
    if self.hint and self.hintText ~= hint then self.hint.description = hint end
    if not self.hintSince then self.hintSince = now end
    self.hintText = hint
    if not self.hint and now - self.hintSince >= 450 then
        local tip = ISToolTip:new()
        tip:initialise()
        tip.owner, tip.description = self, hint
        tip:addToUIManager()
        tip:setVisible(true)
        self.hint = tip
    end
end

local function mark(panel, point, cx, cy, scale, size)
    local x, y = cx+point.x*scale, cy+point.y*scale
    local dz = point.dz
    local half = size / 2
    local r,g,b = 1,0.87,0.19
    if not point.targeting then
        if dz == 0 then r,g,b = 1,0.46,0.38
        elseif dz > 0 then r,g,b = 0.56,0.69,1
        else r,g,b = 0.25,1,1 end
    end
    if dz == 0 then
        panel:drawRect(x-half,y-half,size,size,1,r,g,b)
    else
        local tip = dz > 0 and -half or half
        panel:drawPolygon(nil, x,y+tip, x+half,y-tip, x-half,y-tip, x,y+tip,r,g,b,1)
    end
end
local function outline(panel, point, scale, size, r,g,b)
    if point and point.d2 then
        local x, y = panel.width/2 + point.x*scale, panel.gridY + point.y*scale
        panel:drawRectBorder(x-size, y-size, size*2+1, size*2+1, 1, r,g,b)
    end
end
local function arrow(panel, cx,cy,fx,fy, tip,tail,wing,notch, r,g,b)
    panel:drawPolygon(nil, cx+fx*tip,cy+fy*tip,
        cx-fx*tail-fy*wing,cy-fy*tail+fx*wing,
        cx-fx*notch,cy-fy*notch,
        cx-fx*tail+fy*wing,cy-fy*tail-fx*wing, r,g,b,1)
end
function Panel:plot()
    local cx, cy = self.width/2, self.gridY
    local s, range = self.scan, self.state.range
    local scale = RADIUS / range
    self:drawTextureScaled(self.grid, cx-RADIUS, cy-RADIUS, 2*RADIUS, 2*RADIUS, 1, 1,1,1)
    self:drawTextCentre("N", cx, cy-RADIUS+2, 0.76,0.87,0.84,1,FONT)
    local size = MARK_SIZE[range]
    for i=1,#s.points do
        local p = s.points[i]
        if not p.targeting then mark(self,p,cx,cy,scale,size) end
    end
    outline(self, self.hovered, scale, (size+11)/2, 0.60,0.94,1)

    -- Project the survivor's live world-space facing into the north-up plot.
    local facing = self.character:getForwardDirection()
    local fx, fy = facing:getX(), facing:getY()
    local length = math.sqrt(fx*fx + fy*fy)
    if length > 0.001 then self.fx, self.fy = fx/length, fy/length end
    fx, fy = self.fx, self.fy
    arrow(self,cx,cy,fx,fy,10.5,7.2,7.2,4.0, 0.03,0.07,0.07)
    arrow(self,cx,cy,fx,fy,8.3,4.9,5.2,2.6, 0.96,0.97,0.93)
    -- Keep tracking contacts visible when several projections overlap, including at the survivor.
    for i=1,#s.targeting do mark(self,s.targeting[i],cx,cy,scale,size) end
end

function Panel:render()
    if self.display.plot then self:plot() end
    if self.rangeText then self:drawText(self.rangeText,8,4,0.82,0.89,0.85,1,FONT) end
    if self.countText then self:drawTextRight(self.countText,WIDTH-8,self.countY,0.82,0.89,0.85,1,FONT) end
    if self.display.plot and #self.rows > 0 then self:drawRect(8,self.ruleY,WIDTH-16,1,1,0.20,0.28,0.25) end
    for _, row in ipairs(self.rows) do
        local r,g,b = 0.78,0.84,0.80
        if row.gold then r,g,b = 1,0.84,0.54 end
        if row.zoom < 1 then
            self:drawTextZoomed(row.text,row.x,row.y,row.zoom,r,g,b,1,FONT)
        else
            self:drawText(row.text,row.x,row.y,r,g,b,1,FONT)
        end
    end

    if self.display.alert and self.alertSince then
        local alpha = 0.72 + 0.28 * math.cos((getTimestampMs()-self.alertSince)*2*math.pi/1000)
        if self.display.plot then
            self:drawTextureScaled(self.ring,WIDTH/2-RADIUS,self.gridY-RADIUS,2*RADIUS,2*RADIUS,alpha,1,0.21,0.15)
        else
            self:drawRectBorder(0,0,self.width,self.height,alpha,1,0.21,0.15)
        end
    end
end

local function applyDisplay(character, compact)
    if active and active.character == character and active.state.compact == compact then
        local panel = active
        panel:hideHint()
        panel.hovered = nil
        local show = Memory.displayFor(panel.state, compact)
        if show.plot and not panel.scan.pointsReady then
            panel.lastScan = nil
            panel:update()
        else
            panel:layout(show)
        end
        Radar.savePosition()
    end
end

local function toggleDisplay(character, compact, key)
    local profile = Memory.displayFor(Memory.forPlayer(character), compact)
    profile[key] = not profile[key]
    applyDisplay(character, compact)
end

local function switchMode(character)
    local state = Memory.forPlayer(character)
    state.compact = not state.compact
    applyDisplay(character, state.compact)
end

local function setFilter(character, key, value)
    local state = Memory.forPlayer(character)
    state[key] = value
    if active and active.character == character then
        active.lastScan = nil
        active:update()
    end
end

function Radar.addDisplaySettings(context, character)
    local state = Memory.forPlayer(character)
    local current = state.compact == true
    local range = context:addOption(tr("ScanRange"))
    local choices = context:getNew(context)
    context:addSubMenu(range,choices)
    for _, n in ipairs(RANGES) do
        local option = choices:addOption(tr("Range",tostring(n)),character,setFilter,"range",n)
        choices:setOptionChecked(option,state.range == n)
    end
    local floor = context:addOption(tr("FloorFilter"))
    local floors = context:getNew(context)
    context:addSubMenu(floor,floors)
    for _, same in ipairs({false,true}) do
        local option = floors:addOption(tr(same and "OnlySame" or "AllFloors"),character,setFilter,"sameOnly",same)
        floors:setOptionChecked(option,state.sameOnly == same)
    end
    for _, compact in ipairs({current, not current}) do
        local header = context:addOption(tr(compact and "CompactDisplay" or "ExpandedDisplay"))
        local menu = context:getNew(context)
        context:addSubMenu(header, menu)
        local profile = Memory.displayFor(state, compact)
        for _, field in ipairs(Memory.displayOptions) do
            local option = menu:addOption(tr(field.label), character, toggleDisplay, compact, field.key)
            menu:setOptionChecked(option, profile[field.key])
        end
    end
    context:addOption(tr(state.compact and "SwitchExpanded" or "SwitchCompact"), character, switchMode)
end

function Panel:onRightMouseDown()
    return true
end

function Panel:onRightMouseUp()
    if self ~= active then return false end
    self:hideHint()
    local context = ISContextMenu.get(self.character:getPlayerNum(), getMouseX(), getMouseY())
    Radar.addDisplaySettings(context, self.character)
    return true
end

function Panel:onMouseUp(x,y)
    ISPanel.onMouseUp(self,x,y)
    Radar.savePosition()
end
function Panel:onMouseUpOutside(x,y)
    ISPanel.onMouseUpOutside(self,x,y)
    Radar.savePosition()
end

function Radar.open(character, watch)
    if not character or character:isDead() or not Core.isInstalled(watch) or not Core.isCarried(character,watch) then return false end
    if Radar.isOpen(watch) then return true end
    Radar.close()
    local state = Memory.forPlayer(character)
    if state.range ~= 10 and state.range ~= 25 then state.range = 50 end
    local panel = ISPanel.new(Panel,0,0,WIDTH,100)
    panel.character, panel.watch, panel.state = character, watch, state
    panel.tm = getTextManager()
    panel.scan, panel.fx, panel.fy = Scan.new(), 0, -1
    panel.grid = getTexture(GRID)
    panel.ring = getTexture("media/ui/SuQingWristRadar/AlertRing.png")
    panel.legend = tr("Legend")

    panel.moveWithMouse = true
    panel.backgroundColor = {r=0.035,g=0.067,b=0.075,a=0.94}
    panel.borderColor = {r=0.25,g=0.42,b=0.40,a=1}
    panel:initialise()
    panel:addToUIManager()
    panel:layout()

    panel:setX(state.panelX or 20)
    panel:setY(state.panelY or 58)
    Memory.selectWatch(state,watch)
    active = panel
    panel:update()
    return true
end

local function restore(player)
    if not player or player ~= getSpecificPlayer(0) or not player:getCurrentSquare() then return false end
    if session == player then return true end
    session = player
    local state = Memory.forPlayer(player)
    local watch = Memory.findWatch(player,state)
    if not watch or not Radar.open(player,watch) then state.watchId = nil end
    return true
end
local function pending(player)
    if restore(player) then Events.OnPlayerUpdate.Remove(pending) end
end
function Radar.onStart()
    if not restore(getSpecificPlayer(0)) then
        Events.OnPlayerUpdate.Remove(pending)
        Events.OnPlayerUpdate.Add(pending)
    end
end
function Radar.onLeave()
    Events.OnPlayerUpdate.Remove(pending)
    detach()
    session = nil
end
return Radar

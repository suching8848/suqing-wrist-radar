local PREFIX = "UI_SQWR_"
local DETECTOR = "SuQingWristRadar.RadarModule"
local WATCH = "Base.WristWatch_Left_DigitalBlack"
local assertions = 0
local nextID = 0

local function check(value, message)
    assert(value, message)
    assertions = assertions + 1
end

local function newItem(kind, fullType, tag, location)
    nextID = nextID + 1
    return {
        id = nextID,
        getID = function(self) return self.id end,
        kind = kind,
        tags = { [tag or "none"] = true },
        getFullType = function() return fullType end,
        getBodyLocation = function() return location end,
        getContainer = function(self) return self.container end,
        hasTag = function(self, key) return self.tags[key] == true end,
        isBroken = function(self) return self.broken == true end,
        hasModData = function(self)
            for _ in pairs(self.data or {}) do return true end
            return false
        end,
        getModData = function(self)
            self.data = self.data or {}
            return self.data
        end,
        setJobDelta = function(self, delta) self.jobDelta = delta end,
    }
end

local function newContainer()
    local items = {}
    return {
        contains = function(self, item, recurse)
            if items[item] then return true end
            return recurse and self.nested and self.nested:contains(item) or false
        end,
        AddItem = function(self, item) items[item] = true; item.container = self end,
        Remove = function(self, item)
            items[item] = nil
            item.container = nil
            if self.failAfterRemoving then error("debit interrupted") end
        end,
        getFirstTypeRecurse = function(self, fullType)
            for item in pairs(items) do
                if item:getFullType() == fullType then return item end
            end
            return self.nested and self.nested:getFirstTypeRecurse(fullType)
        end,
        getFirstEvalRecurse = function(self, predicate)
            for item in pairs(items) do if predicate(item) then return item end end
            return self.nested and self.nested:getFirstEvalRecurse(predicate)
        end,
        getFirstTagEvalRecurse = function(self, tag, predicate)
            for item in pairs(items) do
                if item:hasTag(tag) and predicate(item) then return item end
            end
            return self.nested and self.nested:getFirstTagEvalRecurse(tag, predicate)
        end,
        setDrawDirty = function(self, dirty) self.dirty = dirty end,
    }
end

local handlers = {}
local function event(name)
    return { Add = function(callback) handlers[name] = callback end,
        Remove = function(callback) if handlers[name] == callback then handlers[name] = nil end end }
end

Events = { OnFillInventoryObjectContextMenu = event("fill"),
    OnGameStart = event("load"), OnMainMenuEnter = event("exit"),
    OnPlayerUpdate = event("update"), OnSave = event("save") }
ItemTag = { DIGITAL = "digital", SCREWDRIVER = "screwdriver" }
ItemBodyLocation = { LEFT_WRIST = "leftWrist", RIGHT_WRIST = "rightWrist" }
ISInventoryPane = {}
assert(loadstring(SOURCES.Selection, "inventory selection"))()
ISToolTip = { new = function() return { initialise = function() end, addToUIManager=function() end,
    removeFromUIManager=function() end, setVisible=function(self,value) self.visible=value end } end }
UIFont = { NewSmall = "small" }
local panel, queued, scans, now, network = nil, nil, 0, 1000, false
local function derive(base)
    local class = { __index = nil }
    class.__index = class
    return setmetatable(class, { __index = base })
end
local function ignore() end
ISButton = { new = function(_, x, y, w, h, title, target, onclick)
    return { initialise = ignore, target = target, onclick = onclick, x=x, y=y, width=w, height=h,
        setVisible=function(self,v) self.visible=v end, setTitle=function(self,t) self.title=t end, setY=function(self,v) self.y=v end }
end }
local screenWidth, screenHeight = 1280, 720
function getTextManager() return {
    getFontHeight = function() return 14 end, MeasureStringX = function(_, _, text)
        local labels = string.gsub(text, PREFIX, "")
        return #labels * 7
    end
} end
ISPanel = {
    derive = derive,
    new = function(class, x, y, width, height)
        return setmetatable({ x = x, y = y, width = width, height = height, visible = true, text = {} }, class)
    end,
    initialise = ignore,
    setX = function(self, x) self.x = math.max(0, math.min(x, screenWidth - self.width)) end,
    setY = function(self, y) self.y = math.max(0, math.min(y, screenHeight - self.height)) end,
    getX = function(self) return self.x end, getY = function(self) return self.y end,
    isMouseOver = function(self) return self.mx ~= nil end,
    getMouseX = function(self) return self.mx end, getMouseY = function(self) return self.my end,
    onMouseUp = ignore, onMouseUpOutside = ignore, addChild = ignore,
    addToUIManager = function(self) panel = self end,
    removeFromUIManager = function(self) if panel == self then panel = nil end end,
    setVisible = function(self, visible) self.visible = visible end,
    setHeight = function(self,v) self.height=v end, drawTextZoomed=ignore,
    drawPolygon = function(self, _, x, y, right, base, left, _, _, _, r,g,b)
        local yellow = r==1 and g==0.87 and b==0.19
        if yellow or (b==1 and (r==0.56 or r==0.25)) then
            self.markCount=(self.markCount or 0)+1
            self.lastMark={x=(right+left)/2,y=(base+y)/2,size=right-left,dz=base>y and 1 or -1,yellow=yellow}
        else self.tipX,self.tipY = x,y end
    end,
    drawRect = function(self,x,y,w,h,a,r,g,b)
        local yellow = r==1 and g==0.87 and b==0.19
        if yellow or (r==1 and g==0.46 and b==0.38) then
            self.markCount=(self.markCount or 0)+1
            self.lastMark={x=x+w/2,y=y+h/2,size=w,dz=0,yellow=yellow}
        end
    end,
    drawTextureScaled = function(self, texture,x,y,w,h,a)
        if string.find(texture,"AlertRing",1,true) then self.alertAlpha=a else self.drawnGrid=texture end
    end,
    drawTextRight = function(self, text) self.text[#self.text + 1] = text end,
    drawRectBorder = function(self,x,y,w,h,a,r,g,b)
        if x==0 and y==0 and r==1 and g==0.21 and b==0.15 then self.alertAlpha=a end
    end,
    drawTextCentre = function(self, text) self.text[#self.text + 1] = text end,
    drawText = function(self, text) self.text[#self.text + 1] = text end,
}
ISBaseTimedAction = { derive = derive, stop = ignore,
    new = function(class, character) return setmetatable({ character = character }, class) end }
ISTimedActionQueue = { add = function(action) queued = action end }
function getText(key, ...)
    check(TRANSLATIONS[key], "missing translation " .. key)
    local args = {...}
    if #args > 0 then return key .. "|" .. table.concat(args, "|") end
    return key
end
function instanceof(item, name) return item.kind == name or (name == "InventoryItem" and item.kind ~= nil) end
local legacyActive = false
function getActivatedMods() return {contains = function() return legacyActive end} end
function isClient() return network end
function isServer() return false end
function getTimestampMs() return now end
function getTexture(path) return path end
function getTimestamp() return math.floor(now / 1000) end

local inventory = newContainer()
local bag, ground = newContainer(), newContainer()
inventory.nested = bag
local player = {
    data = {},
    getPlayerNum = function() return 0 end,
    getForwardDirection = function() return {getX = function() return 0 end,getY = function() return -1 end} end,
    getModData = function(self) return self.data end,
    getCurrentSquare = function(self) return not self.loading and {} or nil end,
    getInventory = function() return inventory end,
    getX = function(self) return self.x or 10 end,
    getY = function() return 20 end,
    getZ = function() return 2 end,
    isTimedActionInstant = function() return false end,
    isDead = function(self) return self.dead end,
    Say = function(self, line) self.line = line end,
}
local currentPlayer = player
function getSpecificPlayer() return currentPlayer end

local function zombie(x, y, z, dead, target)
    return { getX = function() return x end, getY = function() return y end,
        getZ = function() return z end, getTarget = function() return target end, isDead = function() return dead end }
end
local zombies = {
    zombie(40, 20, 3), zombie(10, 22, 2), zombie(11, 19, 1),
    zombie(60, 20, 2), zombie(14, 24, 2, true), zombie(50, 60, 2),
}
function getCell()
    return { getZombieList = function()
        scans = scans + 1
        return { size = function() return #zombies end, get = function(_, i) return zombies[i + 1] end }
    end }
end

local loaded = {}
function require(name)
    if loaded[name] then return loaded[name] end
    local source = SOURCES[name]
    if not source then return end
    loaded[name] = assert(loadstring(source, name))()
    return loaded[name]
end
local Core = require("SuQingWristRadar/Core")
local Memory = require("SuQingWristRadar/Memory")
assert(loadstring(SOURCES.Menu, "Menu"))()
player.loading = true
handlers.load()
check(handlers.update and not player.data.SuQingWristRadar, "restore waits for valid player")
player.loading = false
handlers.update(player)
local state = Memory.forPlayer(player)
check(not handlers.update and not state.entries and not state.watchId, "new character starts off without history")

ISContextMenu = {calcWidth = function() return 80 end, calcHeight = ignore, setWidth = ignore}
assert(loadstring(SOURCES.Context, "installed context menu methods"))()
table.wipe = table.wipe or function(t) for k in pairs(t) do t[k]=nil end end
function getCore() return {isTutorial=function() return false end} end
function getMouseX() return 48 end
function getMouseY() return 77 end
local lastContext
local function newContext()
    return setmetatable({numOptions=1, options={}, optionPool={}, children={}}, {__index=ISContextMenu})
end
function ISContextMenu.get(playerNum,x,y)
    check(playerNum==0 and x==48 and y==77,"panel context at cursor in player's UI")
    lastContext=newContext()
    return lastContext
end
function ISContextMenu:getNew(parent)
    check(self==parent,"submenu attached to its actual parent")
    local child = newContext()
    child.subOptionNums = #parent.children+1
    parent.children[child.subOptionNums] = child
    return child
end
local function menu(...)
    local ctx = newContext()
    handlers.fill(0, ctx, { ... })
    return ctx.options[1], #ctx.options, ctx
end
local function use(option)
    check(option and not option.notAvailable, "menu option is actionable")
    option.onSelect(option.target,option.param1,option.param2,option.param3,option.param4)
end

local watch = newItem("AlarmClockClothing", WATCH, "digital", "leftWrist")
local classic = newItem("AlarmClockClothing", "Base.WristWatch_Left_ClassicBlack", nil, "leftWrist")
local handheldClock = newItem("AlarmClock", "Base.AlarmClock2", "digital")
local tool = newItem("HandWeapon", "Base.Screwdriver", "screwdriver")
local basic = newItem("WeaponPart", "Base.MotionSensor")
local detector = newItem("WeaponPart", DETECTOR)
for _, item in ipairs({ watch, classic, handheldClock, tool, basic }) do inventory:AddItem(item) end
check(not menu(classic) and not menu(handheldClock), "analog watches and clocks have no option")
check(not menu(watch, classic), "multiple selected items have no option")
check(menu({ items = { watch, watch } }, watch) ~= nil, "dummy stack row is deduplicated")
check(not menu({ items = { watch, watch, classic } }), "multiple actual items in a stack have no option")
check(menu(watch).toolTip.description == PREFIX .. "NeedDetector", "basic sensor does not qualify")
ground:AddItem(detector)
check(not Core.canInstall(player, watch, detector, tool), "ground detector is not a supply")
ground:Remove(detector)
bag:AddItem(detector)
tool.broken = true
check(menu(watch).toolTip.description == PREFIX .. "NeedScrewdriver", "broken tool does not qualify")
tool.broken = false
local install = menu(watch)
check(install.name == PREFIX .. "Install", "install action on a digital watch")
use(install)
check(queued:isValid() and queued.maxTime == 60, "timed action validates nested supplies")
queued:stop()
check(bag:contains(detector) and not Core.isInstalled(watch), "cancel resets progress and keeps parts")
use(install)
inventory:Remove(tool)
check(not queued:complete() and bag:contains(detector), "lost tool blocks debit at completion")
inventory:AddItem(tool)
use(install)
bag.failAfterRemoving = true
check(not queued:complete() and bag:contains(detector) and not Core.isInstalled(watch),
    "failed debit restores the same detector and leaves watch unmodified")
bag.failAfterRemoving = false
use(install)
check(queued:complete() and Core.isInstalled(watch), "install marks the original watch")
check(not bag:contains(detector) and inventory:contains(tool) and inventory:contains(watch),
    "only the virus detector is consumed")
check(inventory.dirty and bag.dirty, "both changed UI containers refresh")
local secondDetector = newItem("WeaponPart", DETECTOR)
bag:AddItem(secondDetector)
check(not Core.install(player, watch, secondDetector, tool) and bag:contains(secondDetector),
    "repeat completion cannot debit another detector")
check(not panel and scans == 0, "installed watch starts with radar off")

local enable = menu(watch)
check(enable.name == PREFIX .. "RadarOn", "installed watch offers radar")


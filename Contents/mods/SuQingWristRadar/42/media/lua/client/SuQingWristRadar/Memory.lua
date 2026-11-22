local Core = require "SuQingWristRadar/Core"
local Memory = {}

Memory.displayOptions = {
    {key="coords",   label="ShowCoords",   compact=false},
    {key="count",    label="ShowCount",    compact=true},
    {key="nearest",  label="ShowNearest",  compact=true},
    {key="bearing",  label="ShowBearing",  compact=true},
    {key="floor",    label="ShowFloor",    compact=true},
    {key="plot",     label="ShowPlot",     compact=true},
    {key="details",  label="ShowDetails",  compact=true},
    {key="controls", label="ShowRange",    compact=true},
    {key="alert",    label="ShowAlert",    compact=true},
}

function Memory.displayFor(state, compact)
    local name = compact and "compactDisplay" or "expandedDisplay"
    local profile = state[name]
    if not profile then
        profile = {}
        state[name] = profile
    end
    for _, option in ipairs(Memory.displayOptions) do
        if profile[option.key] == nil then
            profile[option.key] = not compact or option.compact
        end
    end
    return profile
end

-- Version 0.2 wrote every checkbox, including untouched defaults, to player data.
local function customized(profile, compact)
    if not profile then return false end
    for _, field in ipairs(Memory.displayOptions) do
        local old = not compact or (field.key ~= "coords" and field.key ~= "plot" and field.key ~= "details")
        if profile[field.key] ~= nil and profile[field.key] ~= old then return true end
    end
    return false
end

function Memory.forPlayer(character)
    local data = character:getModData()
    local state = data.SuQingWristRadar
    if not state then
        local old = data.SuQingPortableVirusRadar or {}
        state = { range = 50, compact = true, sameOnly = false, layoutVersion = 3,
            watchId = old.watchId, panelX = old.panelX, panelY = old.panelY }
        data.SuQingWristRadar = state
    elseif not state.layoutVersion then
        local compactCustom = customized(state.compactDisplay, true)
        if not compactCustom and not customized(state.expandedDisplay, false) then state.compact = true end
        if not compactCustom then state.compactDisplay = nil end
        state.layoutVersion = 3
    end
    return state
end

local function watchId(watch)
    local data = watch:getModData()
    return data.SQWR_WatchId or data.SuQingPortableRadarId or watch:getID()
end

function Memory.selectWatch(state, watch)
    local id = watchId(watch)
    watch:getModData().SQWR_WatchId = id
    state.watchId = id
end

function Memory.findWatch(character, state)
    if state.watchId == nil then return nil end
    return character:getInventory():getFirstEvalRecurse(function(item)
        return Core.isInstalled(item) and watchId(item) == state.watchId
    end)
end

return Memory

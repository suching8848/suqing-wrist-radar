local Scan = {}
local EDGE = 0.41421356237

-- Eight clockwise compass sectors, starting at world north (-Y).
function Scan.sector(x, y)
    if x == 0 and y == 0 then return nil end
    local ax, ay = math.abs(x), math.abs(y)
    if ax <= ay * EDGE then return y < 0 and 0 or 4 end
    if ay <= ax * EDGE then return x > 0 and 2 or 6 end
    if y < 0 then return x > 0 and 1 or 7 end
    return x > 0 and 3 or 5
end

function Scan.relative(x, y, fx, fy)
    return Scan.sector(fx * y - fy * x, -(fx * x + fy * y))
end

local function put(point, x, y, dz, d2)
    point.x, point.y, point.dz, point.d2 = x, y, dz, d2
end

function Scan.new()
    return {count=0, points={}, targeting={}, same={}, other={}, threat={}}
end

-- Count every matching contact. Only the point plot needs per-contact coordinates.
function Scan.update(s, player, zombies, range, sameOnly, collectPoints)
    collectPoints = collectPoints ~= false
    local x, y, z = player:getX(), player:getY(), math.floor(player:getZ())
    s.x, s.y, s.z = math.floor(x), math.floor(y), z
    local facing = player:getForwardDirection()
    s.fx, s.fy = facing:getX(), facing:getY()
    s.same.d2, s.other.d2, s.threat.d2 = nil, nil, nil
    local count, trackingCount, limit = 0, 0, range * range
    for i = 0, (zombies and zombies:size() or 0) - 1 do
        local zombie = zombies:get(i)
        if zombie and not zombie:isDead() then
            local dx, dy = zombie:getX() - x, zombie:getY() - y
            local d2 = dx * dx + dy * dy
            if d2 <= limit then
                local dz = math.floor(zombie:getZ()) - z
                if dz == 0 or not sameOnly then
                    count = count + 1
                    local best = dz == 0 and s.same or s.other
                    if not best.d2 or d2 < best.d2 or (d2 == best.d2 and math.abs(dz) < math.abs(best.dz)) then
                        put(best, dx, dy, dz, d2)
                    end
                    local targeting = zombie:getTarget() == player
                    if targeting and dz == 0 and d2 <= 9 and (not s.threat.d2 or d2 < s.threat.d2) then
                        put(s.threat, dx, dy, dz, d2)
                    end
                    if collectPoints then
                        local point = s.points[count]
                        if not point then point = {}; s.points[count] = point end
                        put(point, dx, dy, dz, d2)
                        point.targeting = targeting
                        if targeting then
                            trackingCount = trackingCount + 1
                            s.targeting[trackingCount] = point
                        end
                    end
                end
            end
        end
    end
    local pointCount = collectPoints and count or 0
    for i=#s.points,pointCount+1,-1 do s.points[i] = nil end
    for i=#s.targeting,trackingCount+1,-1 do s.targeting[i] = nil end
    s.count, s.pointsReady = count, collectPoints
end

return Scan

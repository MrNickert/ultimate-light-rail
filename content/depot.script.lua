local power = require "mrnickert_ultimate_metro::/depot_power.lua"
local wire = require "mrnickert_ultimate_metro::/depot_wire.lua"
local yard = require "mrnickert_ultimate_metro::/depot_yard.lua"
local modulesutil = require "::/scripts/construction/modulesutil.lua"
local construction = require "::/scripts/construction/constructionutil.lua"
local lanes = require "::/scripts/construction/laneutil.lua"

local function translate(x, z)
    return {1,0,0,0, 0,1,0,0, 0,0,1,0, x,0,z,1}
end

-- Engine lane references are child-local.
local function addTram(result)
    local modes = {"TRAM", "ELECTRIC_TRAM"}
    construction.addEdges({{{7,-54,0},{7,-30,0}}}, result, "STREET", {
        type = "::/infrastructure/street/constructions/entrance_new.street_template",
        tramTrackType = "ELECTRIC",
    }, false, {0}, {0})
    -- The stock street has two lane centres at +/-2.5 m. Fold them onto
    -- one centreline before the single open door, preserving vertical tangents.
    local incoming = lanes.createLane({
        {{9.5,-30,0},{9.5,-21,0},{7,-12,0},{7,-3,0}},
    }, modes, 30, 30, true)
    local outgoing = lanes.createLane({
        {{7,-3,0},{7,-12,0},{4.5,-21,0},{4.5,-30,0}},
    }, modes, 30, 30, true)
    incoming.forwardOnly = true
    outgoing.forwardOnly = true
    -- A single physical track serves both directions beyond the points.
    local shared = lanes.createLane({{{7,-3,0},{7,59,0}}}, modes, 30, 30, true)
    shared.forwardOnly = false
    shared.needsReservation = true
    return {
        models = {{id = "mrnickert_ultimate_metro::/b2.mdl", transf = translate(0,0)}},
        laneLists = {incoming, outgoing, shared},
        depot = {
            capacity = 8, maintenancePool = 12, filterTags = {"default"},
            transportModes = modes, inNodes = {{2,1}}, outNodes = {{2,1}},
            catchmentArea = {radius = 400, position = {7,36,0}},
        },
    }
end

-- Opposite circular arcs joined on their common tangent. The same geometry
-- defines the initial slope of the outer siding at the fork.
local function addBend(edges, x, y, toX, toY, extra)
    local dx, dy = toX - x, toY - y
    local angle = 2 * math.atan(dx / dy)
    local radius = (dy * dy + dx * dx) / (4 * dx)
    local h = 4 * radius / 3 * math.tan(angle / 4)
    local mx, my = x + dx / 2, y + dy / 2
    local tx, ty = h * math.sin(angle), h * math.cos(angle)
    edges[#edges+1] = {{x,y,0},{x,y+h,0},{mx-tx,my-ty,0},{mx,my,0}}
    edges[#edges+1] = {{mx,my,0},{mx+tx,my+ty,0},{toX,toY-h,0},{toX,toY,0}}
    if extra then
        -- Carry the shared tangent into a single curve so no intermediate
        -- node sits between the diverging rails of the turnout.
        local ex, ey = toX + extra, 10
        local handle = (ey-my)/3
        edges[#edges+1] = {{mx,my,0},{mx+handle*tx/ty,my+handle,0},{ex,ey-handle,0},{ex,ey,0}}
        edges[#edges+1] = {{toX,toY,0},{toX,70,0}}
        edges[#edges+1] = {{ex,ey,0},{ex,70,0}}
    end
end

-- The street ends at the apron. Sidings here share only its visual rail line.
local function tramSidings(models, count)
    if count == 0 then return end
    local width = .7525 / .675 -- Match B2's 1.505 m rail-head centres.
    local function siding(x, y, toX, toY, z, startSlope)
        -- Shear the half-metre ribbons along each chord. Adjacent ends share
        -- the same transverse line, leaving no wedge at the outside of a bend.
        local count = math.ceil((toY-y) / .5)
        local px, py = x, y
        for i = 1, count do
            local u = i / count
            local nx = x + (toX-x) * u*u*(3-2*u) + startSlope*(toY-y)*u*(1-u)^2
            local ny = y + (toY-y) * u
            -- Compensate for shear so the perpendicular rail spacing stays constant.
            local slope = (nx-px)/(ny-py)
            local across = width * math.sqrt(1 + slope*slope)
            models[#models+1] = {
                id = "mrnickert_ultimate_metro::/tram_ribbon.mdl",
                transf = {2*(nx-px),2*(ny-py),0,0, -across,0,0,0, 0,0,1,0, px,py,z,1},
            }
            px, py = nx, ny
        end
        local sections = math.floor((70-toY)/16 + .5)
        local length = (70-toY)/sections
        for i = 1, sections do
            models[#models+1] = {
                id = "mrnickert_ultimate_metro::/ulr_rail_16m.mdl",
                transf = {0,length/16,0,0, -width,0,0,0, 0,0,1,0, toX,toY+(i-.5)*length,z-.524,1},
            }
        end
        models[#models+1] = {
            id = "::/infrastructure/track/standard/bumper_standard.mdl",
            transf = {0,1,0,0, -1,0,0,0, 0,0,1,0, toX,67.39,z-.400687,1},
        }
    end
    -- Stagger the layers where the ribbons meet each other and B2's +15 mm rails.
    siding(4.5,-30,-6,0,.011,0)
    -- Fork at u=.5 of the first smoothstep, using its exact derivative.
    if count == 2 then siding(-.75,-15,-11.2,7,.006,-.525) end
end

local function addRail(result, count, third)
    local a, b = 27, 19
    local modes = {"TRAM_TRACK", "ELECTRIC_TRAM_TRACK"}
    local trackModes = {"TRAM", "ELECTRIC_TRAM", "TRAM_TRACK", "ELECTRIC_TRAM_TRACK"}
    -- Snap 0 stays at the entrance. The first turnout feeds the yard,
    -- and the second feeds the inner door without crossing the yard tracks.
    local edges = {
        {{a,-54,0},{a,-49,0}},
        {{a,-37,0},{a,-49,0}},
        {{b,0,0},{b,56,0}},
        {{a,0,0},{a,-37,0}},
        {{a,41,0},{a,0,0}},
    }
    if count == 0 then
        -- Merge through the unused turnout rather than retain a 5 m stub.
        edges[1] = {{a,-54,0},{a,-37,0}}
        table.remove(edges,2)
    elseif count == 1 then
        addBend(edges, a,-49,37,-7)
        edges[#edges+1] = {{37,-7,0},{37,70,0}}
    else
        addBend(edges, a,-49,37,-7,5)
    end
    addBend(edges, a,-37,b,0)
    local inner, approach = edges[#edges-1], edges[#edges]
    construction.addEdges(edges, result, "TRACK", {
        type = third and "mrnickert_ultimate_metro::/depot_third.street_template"
            or "mrnickert_ultimate_metro::/depot_rail.street_template",
    }, false, {0}, nil)
    result.edgeLists[#result.edgeLists].maxNodeSnapAngle = 60
    local function lane(dx, startY, endY)
        local l = lanes.createLane({{{dx,startY,0},{dx,endY,0}}}, trackModes, 30, 30, true)
        -- Match Core ulr_rail_profile.lua lane height, not the stock rail mesh.
        l.transf = translate(0, .52999997)
        return l
    end
    local child = {
        models = {{id = "mrnickert_ultimate_metro::/b2_rail.mdl", transf = translate(0,0)}},
        laneLists = {lane(a,46,41), lane(b,66,56)},
        depot = {
            capacity = 5, maintenancePool = 6, filterTags = {"default"},
            transportModes = modes, inNodes = {{1,0}}, outNodes = {{0,0}},
            catchmentArea = {radius = 800, position = {23,36,0}},
        },
    }
    if third then power.append(child.models, count, inner, approach) end
    return child
end

local function pad(left, right, back)
    return {{left,-54,0},{right,-54,0},{right,back,0},{left,back,0}}
end

local function detail(child, name, count)
    if count and count < 2 then name = name .. "_" .. count end
    child.models[#child.models+1] = {
        id = "mrnickert_ultimate_metro::/" .. name .. ".mdl", transf = translate(0,0),
    }
end

local function sidings(index)
    local value = tonumber(index)
    if value == 1 then return 0 end
    if value == 2 then return 1 end
    return 2
end

function data()
    return {
        createTemplateFn = function() return {} end,
        updateFn = function(_, params)
            local mode = tonumber(params.ulrDepotMode)
            if mode ~= 2 and mode ~= 3 then mode = 1 end
            local tramCount = mode ~= 3 and sidings(params.ulrTramSidings) or 0
            local railCount = mode ~= 2 and sidings(params.ulrRailSidings) or 0
            local third = mode ~= 2 and tonumber(params.ulrRailPower) == 2
            local rearX = tonumber(params.ulrRearRoad) == 2 and ({17,2,23})[mode] or nil
            local result, children = {}, {}
            local tram, rail
            if mode ~= 3 then
                tram = addTram(result)
                children[#children+1] = tram
                if mode == 2 then
                    detail(tram, "tram_side")
                    detail(tram, "tram_lanes")
                end
                tramSidings(tram.models, tramCount)
                detail(tram, "rail_detail_tram", tramCount)
                wire.append(tram.models, tramCount)
            end
            if mode ~= 2 then
                rail = addRail(result, railCount, third)
                children[#children+1] = rail
                if mode == 3 then detail(rail, "rail_side") end
                detail(rail, mode == 3 and "rail_crossing" or "service_crossing", railCount)
                if mode == 3 then
                    detail(rail, "rail_lanes")
                else
                    detail(rail, "service_lanes")
                    detail(rail, "rear_lanes")
                    detail(rail, "yard_link")
                end
                detail(rail, "yard_edges", railCount)
                detail(rail, "rail_detail_track", railCount)
            end
            result.subconstructions = children
            local owner = children[1]
            local left, right = tram and -16 or 7, rail and 50 or 19
            if rearX then
                -- Native country entrance has no tram lanes. Only the outer node is free.
                construction.addEdges({{{rearX,100,0},{rearX,82,0}}}, result, "STREET", {
                    type = "::/infrastructure/street/constructions/entrance_new_country.street_template",
                }, false, {0}, {0})
            end
            yard.append(owner.models, mode, rearX)
            owner.terrainAlignmentLists = {{
                faces = {pad(left,right,96)}, optional = false,
                slopeHigh = 2.5, slopeLow = 0.75, triangles = {}, type = "EQUAL",
            }}
            local apron = {{right,-54,0},{left,-54,0},{left,96,0},{right,96,0}}
            modulesutil.addGroundFaces(
                "::/stations/shared/industry_floor_high_priority.gtex",
                {static = {curves = {ground_face = {apron}}}}, owner)
            result.maintenanceCost = (tram and 60000 or 0) + (rail and 100000 or 0)
            result.cost = 6 * result.maintenanceCost
            return result
        end,
    }
end

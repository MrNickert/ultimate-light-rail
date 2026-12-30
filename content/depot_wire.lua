-- Visual equipment only. The street and track graphs supply electrification.
local M = {}
local core = "mrnickert_ultimate_metro::/"
local contact = 4.82 -- Native tram depot end: 4.800..4.825 m.
local underside = contact + .35
local mastScale = underside / 5.174019336700439

local function wire(models, x, y, tx, ty)
    local dx, dy = tx-x, ty-y
    local length = math.sqrt(dx*dx+dy*dy)
    models[#models+1] = {
        id = core.."tram_wire.mdl",
        transf = {dx,dy,0,0, -2*dy/length,2*dx/length,0,0, 0,0,2,0, x,y,contact,1},
    }
end

local function isolator(models, x, y)
    models[#models+1] = {
        id = core.."tram_wire_isolator.mdl",
        transf = {1,0,0,0, 0,1,0,0, 0,0,1,0, x,y,contact,1},
    }
end

local function traverse(models, x, y, far, near)
    -- Core rotates the native twin arm to point along +X from its mast foot.
    local scale = (far-x)/5.9
    models[#models+1] = {
        id = core.."ulr_rail_tram_inner_pole.mdl",
        transf = {scale,0,0,0, 0,scale>0 and 1 or -1,0,0, 0,0,mastScale,0, x,y,0,1},
    }
    isolator(models,far,y)
    if near then isolator(models,near,y) end
end

local function approach(y, side)
    local u = (y+30)/27
    return 7 + side*2.5*(1-u*u*(3-2*u))
end

local function run(models, curve, y, toY, step)
    local x = curve(y)
    while y < toY do
        local ny = math.min(y+step,toY)
        local nx = curve(ny)
        wire(models,x,y,nx,ny)
        x,y = nx,ny
    end
end

function M.append(models, sidings)
    for _,side in ipairs({-1,1}) do
        run(models,function(y) return approach(y,side) end,-30,-3,1.5)
    end
    for _,y in ipairs({-24,-6}) do
        traverse(models,12.25,y,approach(y,-1),approach(y,1))
    end

    wire(models,7,-3,7,59)
    for _,y in ipairs({12,24,36,48,59}) do
        -- Tie into the measured roof ribs, or the roof skin at the end.
        local roof = y==59 and 8.42 or 8.25
        isolator(models,7,y)
        models[#models+1] = {
            id = core.."tram_wire.mdl",
            transf = {0,0,roof-underside,0, 0,2,0,0, -2,0,0,0, 7,y,underside,1},
        }
    end

    if sidings == 0 then return end
    -- Match the two siding polynomials, with one shared stem up to Y=-15.
    local function first(y)
        local u = (y+30)/30
        return 4.5-10.5*u*u*(3-2*u)
    end
    local function second(y)
        local u = (y+15)/22
        return -.75-10.45*u*u*(3-2*u)-.525*22*u*(1-u)^2
    end
    run(models,first,-30,0,1)
    if sidings == 2 then run(models,second,-15,7,1) end
    wire(models,-6,0,-6,67)
    if sidings == 2 then wire(models,-11.2,7,-11.2,67) end
    traverse(models,-.6,-24,first(-24))
    traverse(models,-4.75,-15,first(-15))
    traverse(models,sidings == 2 and -12.5 or -8.8,-6,first(-6),sidings == 2 and second(-6) or nil)
    for _,y in ipairs({7,27,47,67}) do
        traverse(models,sidings == 2 and -13.9 or -8.8,y,-6,sidings == 2 and -11.2 or nil)
    end
end

return M

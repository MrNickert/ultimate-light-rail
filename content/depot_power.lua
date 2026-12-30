-- Native Core strip, including its own support and .498 m ballast datum.
-- All spans are visual. The powered TRACK profile supplies the actual modes.
local M = {}
local function span(models, side, count, point)
    local x,y = point(0)
    for i = 1,count do
        local u,v = point(i/count)
        local dx,dy = u-x,v-y
        local length = math.sqrt(dx*dx+dy*dy)
        models[#models+1] = {
            id = "mrnickert_ultimate_metro::/station_power_strip.mdl",
            transf = {side*dx/3,side*dy/3,0,0, -side*dy/length,side*dx/length,0,0,
                      0,0,1,0, (x+u)/2,(y+v)/2,0,1},
        }
        x,y = u,v
    end
end

-- Offset both parts of the workshop S bend along the local normal. The
-- bracket projects away from this route on the selected side of the track.
local function bend(models, curve, side, count, first, last)
    local a,b,c,d = curve[1],curve[2],curve[3],curve[4]
    span(models,side,count,function(f)
        local t = first+(last-first)*f
        local s = 1-t
        local function sample(k)
            return s*s*s*a[k]+3*s*s*t*b[k]+3*s*t*t*c[k]+t*t*t*d[k],
                s*s*(b[k]-a[k])+2*s*t*(c[k]-b[k])+t*t*(d[k]-c[k])
        end
        local x,dx = sample(1)
        local y,dy = sample(2)
        local offset = side*1.62/math.sqrt(dx*dx+dy*dy)
        return x-offset*dy,y+offset*dx
    end)

end

function M.append(models, sidings, inner, approach)
    local function run(x, first, last, side)
        span(models,side,math.floor((last-first)/3+.5),function(t)
            return x,first+(last-first)*t
        end)
    end
    -- Change sides between the two turnouts, clear of the actual blades.
    run(25.38,-54,-40,1)
    run(28.62,-28,-19,-1)

    bend(models,inner,1,4,.38,.96)

    -- Keep both the crossing and the workshop floors free of live strips.
    bend(models,approach,-1,2,.565,.915)
    run(25.38,-8,-1.5,1)
    if sidings >= 1 then run(38.62,10,66,-1) end
    if sidings == 2 then run(40.38,10,66,1) end
end

return M

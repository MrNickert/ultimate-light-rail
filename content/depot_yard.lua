-- B2 static scenery. All coordinates are depot-local, in metres.
local M = {}
local ind = "::/assets/buildings/ind/"
local plant = "::/assets/industries/"

function M.append(models, mode, rearX)
    local tram, rail = mode ~= 3, mode ~= 2
    local west, east = tram and -15.5 or 7.5, rail and 49.5 or 18.5
    local function add(asset, x, y, angle, sx, sy, sz, z)
        local c, s = math.cos(angle or 0), math.sin(angle or 0)
        sx, sy = sx or 1, sy or 1
        models[#models + 1] = {
            id = asset .. ".mdl",
            transf = {c*sx,s*sx,0,0, -s*sy,c*sy,0,0, 0,0,sz or 1,0, x,y,z or 0,1},
        }
    end

    -- The built-in panel runs along local Y, with a buried base and 3.392 m above ground.
    local function fence(x, y, dx, dy)
        local length = math.abs(dx + dy)
        local count = math.ceil(length / 4)
        for i = 1, count do
            local t = (i - 0.5) / count
            add(ind.."fences/fence_metal_4m", x+dx*t, y+dy*t,
                dx == 0 and 0 or -math.pi/2, 1, length / (4*count), 2/3.392)
        end
    end
    fence(west, -53.5, 0, 149)
    fence(east, -53.5, 0, 149)
    if rearX then
        fence(west, 95.5, rearX-7.5-west, 0)
        fence(rearX+7.5, 95.5, east-rearX-7.5, 0)
    else
        fence(west, 95.5, east-west, 0)
    end
    if tram then fence(west, -53.5, 13.4, 0) end
    if tram and rail then
        fence(16.1, -53.5, 5.8, 0)
    elseif tram then
        fence(16.1, -53.5, east-16.1, 0)
    else
        fence(west, -53.5, 21.9-west, 0)
    end
    if rail then fence(32.1, -53.5, 17.4, 0) end

    -- The native luminaire's light volume extends well beyond its physical mast.
    for _, y in ipairs({-44, -8, 31, 69, 86}) do
        -- Leave the bend from the single rail hall to the rear car park clear.
        local westY = mode == 3 and y == -8 and -19 or y
        add(plant.."lights/ind_light_tall", tram and -14.6 or 8.5, westY, 0, 0.35, 0.35, 0.55)
        add(plant.."lights/ind_light_tall", rail and 47 or 17.5, y, math.pi, 0.35, 0.35, 0.55)
    end

    -- Seven staff bays on the west apron, four beside the rail-only stores.
    local parking, bays = tram and -13 or 10, tram and 7 or 4
    if rearX and mode == 2 then bays = 2 end
    if rearX and mode == 3 then parking, bays = 9, 2 end
    for i = 0, bays-1 do
        add(ind.."fences/fence_stone_2m", parking+1.5+3*i, 93, math.pi/2, 0.75, 1, 0.065)
    end
    for _, x in ipairs({parking+0.2, parking+3*bays-0.2}) do
        add(ind.."misc/c_ind_pole", x, 93, 0, 0.7, 0.7, 0.7)
    end

    if rail then
        -- Logistics strip. The rear circulation aisle and future central driveway stay clear.
        add(plant.."msc/ind_container_01", 37.5, 92.4)
        add(plant.."msc/ind_container_03", 37.5, 89.5, math.pi)
        add(ind.."vehicles/forklift_motorized", 36.5, 85.4, -0.15)
        add(ind.."boxes/plywood_box_long", 32.2, 85.3)
        add(ind.."boxes/wood_box_cubic_closed", 40.7, 86)
        add(ind.."boxes/box_metal", 42.2, 86)
        for i = 0, 3 do
            add(ind.."misc/pallet", 44.1, 85.8, 0, 1, 1, 1, i*0.145)
        end
        for i, color in ipairs({"blue", "green", "black"}) do
            add(ind.."garbage/container_plastic_"..color, 46, 88+i*1.9)
        end
    else
        for i, color in ipairs({"blue", "green", "black"}) do
            add(ind.."garbage/container_plastic_"..color, 10.1+i*1.9, 92, -math.pi/2)
        end
    end

    -- Markings use a stock unit mesh and solid game colours. Leave the drive faces open.
    local function paint(color, x, y, length, angle)
        add("mrnickert_ultimate_metro::/".."yard_"..color, x, y, angle, length, 0.125)
    end
    local turn = math.pi/2
    for i = 0, bays do paint("white", parking+3*i, 90.75, 5.5, turn) end
    paint("white", parking+1.5*bays, 93.57, 3*bays+0.12, 0)
    local function bay(left, right, front, rear)
        local width, depth = right-left, rear-front
        paint("yellow", left, (front+rear)/2, depth, turn)
        paint("yellow", right, (front+rear)/2, depth, turn)
        paint("yellow", (left+right)/2, rear+0.07, width+0.12, 0)
        for _, x in ipairs({left+0.6,right-0.6}) do
            paint("yellow", x, front-0.07, 1.32, 0)
        end
    end
    if tram then
        bay(-13.85, -6.2, -48.6, -27.6)
    end

    if rail then
        bay(39.2, 47.8, -42.7, -28.35)
        bay(31.1, 44.95, 83.3, 93.95)
    else
        bay(10.9, 16.9, 90.6, 93.95)
    end

    local function stack(x,y,n,angle)
        for i = 0, n-1 do
            add(ind.."misc/pallet",x,y,angle+i*0.015,1,1,1,i*0.145)
        end
    end
    local function crate(kind,x,y,a)
        add(ind.."boxes/"..kind,x,y,a)
    end

    if tram then
        -- Tram-side electrical stores with a truck waiting at the open end.
        add(plant.."msc/ind_container_02", -12.25,-34.6,turn+0.018)
        add(plant.."vehicles/trucks/gaz_3307_tipper_blue", -8.55,-44.3,-turn-0.12)
        crate("plywood_box_high",-9.5,-29.4,-0.09)
        crate("plywood_box_cubic",-7.48,-29.7,0.18)
        crate("wood_box_long",-9.35,-32.35,0.06)
        crate("box_metal",-7.48,-32.8,-0.19)
        stack(-7.52,-34.45,5,-0.11)
        add(ind.."vehicles/forklift_manual",-9.15,-36.1,-0.23)
        add(ind.."misc/cable_reel_wood",-12.63,-42.25,0.22)
        add(ind.."misc/cable_reel_wood",-12.5,-43.96,-0.09)
        add(ind.."misc/cable_reel_wood",-12.65,-45.45,0.12)
        for _, x in ipairs({-12.8,-11.65,-7.05}) do
            add(ind.."misc/traffic_cone",x,-48.05)
        end
    end

    if rail then
        -- Rail-side maintenance cabin and unloading pad.
        add(plant.."msc/w_barrack_flat",45.25,-33.1,-turn)
        add(plant.."msc/ind_container_03",40.91,-35.55,-turn+0.022)
        add(ind.."vehicles/forklift_motorized",44.77,-40.2,turn-0.13)
        crate("wood_box_cubic_closed",46.81,-38.37,0.07)
        crate("box_metal",46.87,-40.18,-0.13)
        stack(46.95,-41.84,4,0.07)
        crate("plywood_box_long",40.75,-45.34,0.22)
        crate("wood_box_cubic_closed",42.72,-45.1,-0.08)
        crate("wood_box_cubic_closed",43.02,-46.8,0.2)
        crate("box_metal",40.66,-47.54,-0.11)
        add(ind.."vehicles/cart_metal",45.93,-46.94,0.21)
        for i=0,3 do paint("yellow",43.95+i*0.45,-43.7,1.14,0.96) end

        -- Spare parts and an additional stack at the rear.
        add(plant.."msc/ind_container_02",37.56,92.4,0,1,1,1,2.591)
        crate("wood_box_cubic_closed",32.28,87.51,0.1)
        crate("plywood_box_high",42.1,84.19,0.03)
        stack(40.4,84.23,6,-0.14)
        -- Keep the road cap and its approach clear in the narrower rail yard.
        if not rearX or tram then
            add(plant.."vehicles/trucks/gaz_3307_tanker_beige",rearX and 27.3 or 25.7,90.23,-turn+0.15)
            add(ind.."garbage/dumpster_red_closed",rearX and 27.1 or 25.5,84.6,-0.025)
        end
    end

    -- Fixed, irregular tufts at the margins avoid re-rolling on every preview.
    local function tuft(x,y,kind,size,a)
        local key = "wld_grass_0"..kind
        add("::/assets/vegetation/plants/"..key.."/"..key,x,y,a,size,size,size)
    end
    for _, t in ipairs({
        {-14.6,-52.64,1,0.36,0.22},{-13.52,-52.91,2,0.31,1.1},
        {-14.91,-51.62,2,0.28,-0.3},{-14.84,-33.8,1,0.29,1.42},
        {-14.69,-32.6,2,0.42,0.15},{-14.76,-30.8,1,0.34,0.01},
        {48.72,-51.95,1,0.4,0.18},{47.31,-52.75,2,0.41,-0.38},
        {48.91,-37.32,2,0.32,0.4},{48.7,-36.14,1,0.34,-0.21},
        {-14.7,94.68,1,0.34,0.08},{-13.6,94.7,2,0.33,1.1},
        {32.21,94.63,2,0.38,0.7},{33.38,94.54,1,0.31,0.41},
        {43.1,94.7,1,0.32,0.36},{48.61,93.94,2,0.51,0.16},
        {48.88,92.53,1,0.29,0.36},{48.35,94.94,2,0.29,0.18},
    }) do
        if (tram and t[1]<0) or (rail and t[1]>0) then
            tuft(t[1],t[2],t[3],t[4],t[5])
        end
    end
    -- Low, broad clumps sit against the shoulders, with taller grass at the
    -- ends. The stock fern_03 has no climate category restriction.
    local function growth(key,x,y,a,w,h)
        add("::/assets/vegetation/plants/"..key.."/"..key,x,y,a,w,w,h)
    end
    local function patch(x,y,k,s,tail)
        growth("fern_03",x,y,1.52*s,0.42*k,0.29*k)
        growth("wld_grass_02",x+s*0.14,y-0.98*k,0.13*s,0.67*k,0.72*k)
        growth("wld_grass_01",x-s*0.09,y+1.06*k,-0.09*s,0.53*k,0.53*k)
        if tail then
            growth("wld_grass_02",x+0.18*s,y+2.32*k,0.41,0.49*k,0.45*k)
            growth("fern_03",x-0.17*s,y-2.28*k,-1.47,0.33*k,0.21*k)
        end
    end

    if tram then
        -- Tram-side approach, fence and the seam beside the workshop.
        patch(-13.95,-22.3,1.23,-1,true)
        patch(-9.45,-13.1,1.07,1,false)
        patch(-14.18,4.7,0.90,-1,false)
        patch(-14.31,13.7,1.08,-1,true)
        patch(-14.23,26.8,0.76,1,false)
        patch(-14.32,45.3,1.03,-1,true)
        patch(-14.14,50.4,0.81,1,false)
        patch(-14.19,64.3,1.04,-1,false)
    end

    if rail then
        -- Rail-side turnout, outside toe and fence corners.
        patch(23.05,-46.5,0.84,-1,true)
        patch(30.58,-50.5,0.76,1,false)
        patch(46.43,-3.6,1.05,1,false)
        patch(48.15,3.8,1.18,-1,true)
        patch(46.12,15.2,1.07,1,true)
        patch(46.48,19.5,0.81,-1,false)
        patch(48.11,21.8,0.95,-1,false)
        patch(45.98,39.6,0.97,1,false)
        patch(48.17,52.7,1.15,-1,true)
        patch(46.19,55.75,1.09,1,true)
        patch(46.27,65.6,0.79,-1,false)
        patch(48.26,-49.74,0.95,1,false)
        patch(48.3,90.34,0.86,-1,false)
    end
    if tram then patch(-14.42,90.7,0.83,1,false) end

    -- Connected drifts. Anchors follow the toes of the approach arcs
    -- and the sloped service apron. Long foliage follows each local tangent.
    local function verge(x,y,ex,ey,n,width,seed)
        local dx,dy = ex-x,ey-y
        local angle = math.atan(dy,dx)
        local c,s = math.cos(angle),math.sin(angle)
        for i=0,n-1 do
            local j = i + seed
            local t = i/(n-1)
            local offset = 0.10*math.sin(2.31*j)*width
            local px,py = x+dx*t-s*offset,y+dy*t+c*offset
            local spread = width*(0.95+0.08*math.cos(1.7*j))
            local height = 0.90+0.20*math.sin(2.23*j)
            local key,sx,sy,sz
            if j%5==1 then
                key,sx,sy,sz = "wld_grass_02",0.85,0.65,0.78
            elseif j%5==3 then
                key,sx,sy,sz = "wld_grass_01",0.72,0.54,0.52
            else
                key,sx,sy,sz = "fern_03",0.65,0.49,0.34
            end
            add("::/assets/vegetation/plants/"..key.."/"..key,px,py,
                angle+0.09*math.sin(j)+math.pi*(j%2),sx*spread,sy*spread,sz*height*math.min(width,1))
        end
    end

    if rail then
        -- The shared turnout is paved. Keep all roots beyond its flared toes,
        -- leaving the skewed ramp and the narrow eastern service approach open.
        verge(23.86,-51.7,23.81,-42.1,10,1,1)
        verge(23.67,-41.37,22.72,-37.4,5,0.94,1)
        verge(22.44,-37.12,20.88,-34.42,6,0.93,2)
        verge(20.91,-33.95,19.92,-30.41,5,0.90,6)
        verge(19.72,-29.95,17.43,-25.03,8,0.90,3)
        verge(30.06,-51.6,30.23,-45.0,8,0.94,1)
        verge(30.73,-44.3,32.89,-40.32,7,0.85,2)
        verge(20.93,-39.51,20.15,-36.74,5,0.82,3)
        verge(21.51,-35.27,19.06,-32.95,5,0.76,8)
        verge(18.44,-30.22,17.5,-28.11,4,0.61,2)
        verge(16.75,-24.39,14.18,-20.56,7,0.72,6)
        verge(15.05,-23.4,13.13,-20.24,5,0.82,5)

        -- Concrete shoulders and exposed eastern flank of the off-ramp.
        verge(12.0,-19.45,13.4,-20.22,5,0.88,3)
        verge(16.05,-26.44,15.41,-24.13,5,0.81,4)
        if mode ~= 3 then verge(11.45,-8.25,13.16,-7.95,4,0.83,6) end
        verge(33.83,27.15,33.96,29.3,3,0.79,4)
        verge(43.1,-7.86,44.84,-7.88,4,0.78,1)
        verge(45.55,-25.34,48.24,-21.15,6,0.79,5)
        verge(43.24,-7.04,45.02,0.32,8,0.86,2)

        -- Leave deliberate inspection gaps alongside the straight sidings.
        verge(45.08,1.56,45.02,13.8,13,1,4)
        verge(45.05,15.1,45.22,23.5,9,1.04,6)
        verge(45.33,30.1,45.04,43.5,14,1.02,2)
        verge(45.29,49.34,45.1,61.83,13,1.05,0)
        verge(45.04,64.68,45.13,68.62,5,0.92,1)
        verge(33.83,2.77,33.86,9.95,9,0.92,4)
        verge(33.89,30.75,33.83,34.83,5,0.87,4)
        verge(33.8,11.3,33.82,23.4,13,0.92,2)
        verge(33.92,37.18,33.85,45.24,10,0.92,3)
        verge(33.9,49.2,33.86,63.15,15,0.95,2)
    end
    -- Green the newly exposed fence without entering the service paths.
    if mode == 2 then
        verge(17.55,-51.8,17.42,-47.6,6,.72,2)
        verge(17.54,-40.7,17.32,-22.3,18,.76,9)
        verge(17.63,-3.6,17.35,12.4,17,.67,6)
        verge(17.44,25.6,17.41,28.2,4,.72,4)
        verge(17.55,35.8,17.37,58.3,22,.75,1)
        verge(17.49,71.9,17.56,77.4,7,.71,2)
    elseif mode == 3 then
        verge(8.42,-51.8,8.52,-47.6,6,.72,4)
        verge(8.37,-39.3,8.55,-21.5,18,.71,8)
        verge(8.49,-1.4,8.52,17.7,19,.74,2)
        verge(8.4,24.5,8.64,28.2,5,.65,9)
        verge(8.57,35.3,8.48,62.2,26,.76,5)
        verge(8.46,71.8,8.64,77.5,6,.72,3)
    end
end

return M

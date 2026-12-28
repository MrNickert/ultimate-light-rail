-- Visual pass called only by the bundled passenger construction. Keep the
-- classic and variable builders' original routes, terrain and snap frames.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local config=require "mrnickert_ultimate_metro::/station_variable_config.lua"
local network=require "mrnickert_ultimate_metro::/station_variable_network.lua"
local floor=.25
local apple="::/assets/vegetation/trees/apple_01/apple_01.mdl"
local plaza={
 [apple]=true,
 ["::/assets/streets/tree_bed_new.mdl"]=true,
 ["::/assets/buildings/res/flower_pots/raised_bed_c.mdl"]=true,
 ["::/assets/vegetation/trees/azalea_01/azalea_01.mdl"]=true,
}
local function add(ctx,kind,x,y,sy)
 G.add(ctx,"mrnickert_ultimate_metro::/".."ulr90_"..kind..".mdl",G.matrix(x,y,floor,1,sy or 1))
end

local function hall(ctx)
 local L,plan=ctx.L,ctx.plan
 local lo,hi=plan.minY,plan.maxY
 local width,mid=hi-lo,(lo+hi)/2
 add(ctx,"hall",L+2.5,mid,width/10)
 -- The street entrance remains at world Y=0 even when the deck is asymmetric.
 local function screens(x,a,b)
  if b-a<.1 then return end
  local n=math.ceil((b-a)/2.5)
  local span=(b-a)/n
  for i=1,n do add(ctx,"screen",x,a+(i-.5)*span,span/2)end
 end
 local doorLo=math.max(mid-.425*width,-1.6)
 local doorHi=math.min(mid+.425*width,1.6)
 screens(L+4.94,mid-.425*width,doorLo)
 screens(L+4.94,doorHi,mid+.425*width)
 add(ctx,"lintel",L+4.94,(doorLo+doorHi)/2,(doorHi-doorLo)/4.8)
 add(ctx,"sign",L+4.94,0,width<9 and .60 or 1)
 -- The existing transverse pedestrian route runs at L+1.5. Glaze the
 -- track ends only, leaving a clear opening onto each physical platform.
 local start=lo+.012*width
 for _,p in ipairs(plan.platforms)do
  screens(L+.06,start,p.y-2.4)
  add(ctx,"lintel",L+.06,p.y)
  add(ctx,"sign",L+.06,p.y)
  start=p.y+2.4
 end
 screens(L+.06,start,hi-.012*width)

 -- A pair of independently sized wings, separated by the public exit.
 -- Keep every fixture in the rear 2.2 m and outside the centre aisle.
 local function wing(side,extent,items)
  local y=1.8
  for _,kind in ipairs(items)do
   local size=({tickets=2.65,vending=1.5,bench=2.45,planter=2})[kind]
   if y+size<=extent-.35 then
    local centre=side*(y+size/2)
    if kind=="planter" then
     add(ctx,kind,L+3.65,centre)
     G.add(ctx,apple,G.matrix(L+3.65,centre,floor+.52,.54,.54,.54))
    else
     add(ctx,kind,L+4.1,centre)
    end
    y=y+size+.65
   end
  end
 end
 wing(-1,-lo,{"tickets","bench","planter","vending","bench","bench"})
 wing(1,hi,{"planter","bench","vending","tickets","bench","bench"})
end

local function canopy(ctx,underpass,spans,obstacles)
 local L,plan=ctx.L,ctx.plan
 -- Use the same outboard mast arrangement as covered creator stations.
 -- Keep the original isolators, longitudinal contact wires and approach arms.
 local left,right=plan.minY-.5,plan.maxY+.5
 for _,x in ipairs(spans)do
  for _,y in ipairs({left,right})do
   G.add(ctx,"::/assets/streets/tram_pole.mdl",G.matrix(x,y,floor))
   G.slab(ctx,x-.25,x+.25,y-.25,y+.25,floor,.35)
  end
  G.add(ctx,track.WIRE_MODEL,{0,right-left,0,0,-track.WIRE_THICKNESS,0,0,0,
   0,0,track.WIRE_THICKNESS,0,x,left,track.ARM_UNDERSIDE,1})
 end
 for _,p in ipairs(plan.platforms)do
  local function clear(x)
   if x<3 or x>L-3 or math.abs(x-L/2)<(underpass and 13 or 2)then return false end
   for _,o in ipairs(obstacles)do
    if math.abs(p.y-o.y)<1 and math.abs(x-o.x)<o.radius then return false end
   end
   return true
  end
  for x=5,L-5,10 do
   add(ctx,"canopy",x,p.y)
   -- One support per bay, except across the underpass opening. Keep gates,
   -- the at-grade crossings and the stair landings free of posts.
   for _,offset in ipairs({0,-2,2,-3.5,3.5})do
    if clear(x+offset)then
     add(ctx,"post",x+offset,p.y)
     obstacles[#obstacles+1]={x=x+offset,y=p.y,radius=.28}
     break
    end
   end
  end
 end
end

local guide="mrnickert_ultimate_metro::/ulr90_tactile.mdl"
local shrub="::/assets/vegetation/trees/azalea_01/azalea_01.mdl"
local function guidance(ctx,through,underpass,withHall)
 local L,plan=ctx.L,ctx.plan
 local low,high=0,0
 local function strip(a,b,y)
  G.add(ctx,guide,G.matrix((a+b)/2,y,floor,b-a))
 end
 -- Follow the track-facing side of each platform. Shared islands have
 -- two paths. The stair opening occupies the central 3.2m of a 5m deck.
 for _,p in ipairs(plan.platforms)do
  for _,i in ipairs(p.tracks)do
   local side=plan.tracks[i].y<p.y and -1 or 1
   local y=p.y+side*(underpass and 1.95 or 1.5)
   strip(1.5,withHall and L+1.275 or (through and L-1.5 or L),y)
   low,high=math.min(low,y),math.max(high,y)
  end
 end
 if withHall then
  -- Butt the three directions together without coplanar overlap.
  G.add(ctx,guide,{0,high-low+.45,0,0,-1,0,0,0,0,0,1,0,L+1.5,(low+high)/2,floor,1})
  strip(L+1.725,L+5,0)
 end
end

local function planting(ctx,obstacles,underpass,classic)
 local L=ctx.L
 for _,p in ipairs(ctx.plan.platforms)do
  local function clear(x)
   if x<3 or x>L-3 or math.abs(x-L/2)<(underpass and 14 or 2.5)then return false end
   -- The long classic through station has its side gates at 4m from the ends.
   if classic and underpass and L>40 and (x<6 or x>L-6)then return false end
   for _,o in ipairs(obstacles)do
    if math.abs(p.y-o.y)<1.1 and math.abs(x-o.x)<o.radius+.9 then return false end
   end
   return true
  end
  local function place(x)
   add(ctx,"trough",x,p.y)
   for _,dx in ipairs({-.48,0,.48})do
    G.add(ctx,shrub,G.matrix(x+dx,p.y,floor+.46,.29,.29,.29))
   end
   obstacles[#obstacles+1]={x=x,y=p.y,radius=10,fixtureRadius=1.05}
  end
  -- Search each band from its midpoint. Short stair platforms have only
  -- a narrow free patch between a gate, a support and the native furniture.
  local count=math.ceil(L/30)
  for i=1,count do
   local target=(i-.5)*L/count
   for step=0,math.ceil(2*L/count)do
    if clear(target+step*.25)then place(target+step*.25);break end
    if clear(target-step*.25)then place(target-step*.25);break end
   end
  end
 end
end

local standing="::/assets/stations/rail/b_lightpole.mdl"
local hanging="::/assets/stations/rail/era_b_rail_station_lamp_03.mdl"
local function lighting(ctx,covered,underpass,classic,obstacles)
 local L=ctx.L
 for _,p in ipairs(ctx.plan.platforms)do
  if covered then
   -- The cylindrical light in the roof covers the bays. Suspend small
   -- accents from the underside of the actual arch ribs at the gates.
   -- The native point source is 1.5 m along local +Y, so face it inward.
   local function pendant(x)
    G.add(ctx,hanging,G.matrix(x,p.y+1.125,floor+3.76,-1,-1,1))
   end
   pendant(2.03)
   pendant(L-2.03)
   if underpass then
    pendant(L/2-10.05)
    pendant(L/2+10.05)
   elseif #p.tracks==1 then pendant(L/2+.05)end
  else
   local positions={}
   local function clear(x)
    if x<3 or x>L-3 or math.abs(x-L/2)<(underpass and 10.75 or 1.5)then return false end
    if classic and underpass and L>40 and (x<5.5 or x>L-5.5)then return false end
    for _,other in ipairs(positions)do if math.abs(other-x)<7 then return false end end
    for _,o in ipairs(obstacles)do
     if math.abs(p.y-o.y)<1.1 and math.abs(x-o.x)<(o.fixtureRadius or o.radius)+.55 then return false end
    end
    return true
   end
   local function near(target)
    for i=0,24 do
     local x=target+i*.25
     if not clear(x)then x=target-i*.25 end
     if clear(x)then
      positions[#positions+1]=x
      G.add(ctx,standing,G.matrix(x,p.y,floor))
      return
     end
    end
   end
   -- Prioritise both stair landings or the centre gate, then the ends.
   -- Fill the remaining open lengths with the same warm 10 m spotlights.
   if underpass then near(L/2-13);near(L/2+13)
   else near(L/2+2)end
   near(4);near(L-4)
   for x=15,L-10,12 do near(x)end
  end
 end
end

return function(result,params,withHall,withCanopy,withLighting,thirdRail)
 local L=({40,60,80,100,120})[tonumber(params.platformLength)] or 80
 local through=tonumber(params.stationType)==1
 local spec={placement="surface",stationType=through and "through" or "terminus",
  platformLength=L,turnback=through and tonumber(params.turnback)==2}
 -- The classic two-track deck has the same centre lines and outer edges.
 local variable=config.read(params,spec)
 local options=variable or {tracks=2,connections=1,length=L,terminus=not through}
 local ctx={L=L,plan=network.plan(options),sub=result.subconstructions[1]}
 local spans,seen,obstacles,keep={},{},{},{}
 for _,model in ipairs(ctx.sub.models)do
  local id,t=model.id,model.transf
  local x,y=t[13],t[14]
  local remove=withHall and x>L and plaza[id]
  if x>=0 and x<=L then
   if withLighting and id=="::/assets/buildings/res/garden_lamp/garden_lamp_c_stand.mdl"
    and y>=ctx.plan.minY and y<=ctx.plan.maxY then
    -- The classic deck's old decorative bollards have no light sources.
    remove=true
   elseif id=="::/assets/streets/tram_pole_crossbar.mdl" then
    if withCanopy then
     -- Only overhead power needs the outboard mast pads and suspension spans.
     if not thirdRail and not seen[x]then spans[#spans+1]=x;seen[x]=true end
     remove=true
    else obstacles[#obstacles+1]={x=x,y=y,radius=.4}end
   elseif id=="::/stations/street/small_stops/small_new.mdl" then
    if withCanopy then remove=true
    else obstacles[#obstacles+1]={x=x,y=y,radius=4}end
   elseif id=="::/assets/buildings/res/grd_frn/bench_c_metal.mdl" then
    obstacles[#obstacles+1]={x=x,y=y,radius=1.5}
   elseif id=="::/assets/buildings/com/misc/trashcan_c_01.mdl" then
    obstacles[#obstacles+1]={x=x,y=y,radius=.65}
   end
  end
  if not remove then keep[#keep+1]=model end
 end
 ctx.sub.models=keep
 if withHall then hall(ctx)end
 local underpass=through and tonumber(params.ulrPlatformAccess)~=2
 if withCanopy then canopy(ctx,underpass,spans,obstacles)end
 if withHall or withCanopy then
  guidance(ctx,through,underpass,withHall)
  planting(ctx,obstacles,underpass,not variable)
 end
 if withLighting then lighting(ctx,withCanopy,underpass,not variable,obstacles)end
end

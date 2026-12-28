-- Work in the Surface station frame, from the platform towards the port.
-- The outermost tram route can change at an attachment or crossover.
local curves=require "mrnickert_ultimate_metro::/station_track_curves.lua"
local structure=require "mrnickert_ultimate_metro::/station_variable_structure.lua"

local function routes(ctx,sub,group,origin,dir)
 local paths,samples,lanes={},{},{}
 local deck={plan=ctx.plan,options=ctx.variable,L=ctx.length,sub=sub,vehicleCount=0}
 local low,high=ctx.plan.tracks[group.first].y,ctx.plan.tracks[group.last].y
 for i,lane in ipairs(sub.laneLists)do
  if lane.transportModes[1]=="TRAM" then
   deck.vehicleCount=i
   local nodes=lane.nodes
   local path={}
   -- Each generated branch reaches its own group's platform at one end.
   local member=not ctx.variable
   for _,node in ipairs(nodes)do
    local p=node[1]
    if p[1]==origin and p[2]>=low and p[2]<=high then member=true end
   end
   for j=1,#nodes,2 do
    local a,b=nodes[j],nodes[j+1]
    if dir*a[1][1]>dir*b[1][1]then a,b=b,a end
    local x0,x1=dir*(a[1][1]-origin),dir*(b[1][1]-origin)
    if x0>=0 and x1>x0 then
     local c={x0=x0,x1=x1,y0=a[1][2],y1=b[1][2],m0=dir*a[2][2]/a[2][1],m1=dir*b[2][2]/b[2][1]}
     if member then
      paths[#paths+1]=c;path[#path+1]=c
      if x0==0 then path.y=c.y0 end
      if x1>(path.length or 0)then path.length=x1;path.endY=c.y1 end
     end
     -- All groups obstruct the cover and inward-facing foot, including
     -- branches that are not candidates for this flank.
     local n=math.ceil((x1-x0)*4)
     for k=0,n do
      local x=x0+(x1-x0)*k/n
      samples[#samples+1]={x,curves.at(c,x)}
     end
    end
   end
   if path.y then lanes[#lanes+1]=path end
  end
 end
 return paths,samples,deck,lanes
end

local function clear(samples,a,b,radius)
 radius=radius or 1.35
 local dx,dy=b[1]-a[1],b[2]-a[2]
 local square=dx*dx+dy*dy
 -- At 25 cm sampling, 1.35 m to the centreline leaves over 1.25 m
 -- to the cover edge and 90 cm to the foot. Drop any pinched chord.
 for _,p in ipairs(samples)do
  local x,y=p[1]-a[1],p[2]-a[2]
  if x>=-radius and x<=dx+radius then
   local f=math.max(0,math.min(1,(x*dx+y*dy)/square))
   if (x-f*dx)^2+(y-f*dy)^2<radius^2 then return false end
  end
 end
 return true
end

return function(ctx,sub,group,dir,strip,deckZ)
 local origin=dir<0 and 0 or ctx.length
 local paths,samples,deck,lanes=routes(ctx,sub,group,origin,dir)
 local sides,window,crossover={-1,1},nil,nil
 local islands=ctx.variable and ctx.variable.island and #ctx.plan.tracks==5
  and group.last==5 and (not ctx.through or ctx.turnback)
 local split=islands and group.count==1
 local triple=islands and group.count==3
 if group.count>=2 then
  local pockets=require "mrnickert_ultimate_metro::/station_power_pockets.lua"
  local fan=#ctx.plan.groups==1 and (not ctx.through or ctx.turnback)
  if fan and ctx.variable and ctx.variable.island and group.count~=5 then
   for _,path in ipairs(lanes)do
    if path.y==ctx.plan.tracks[group.first].y and path.length<ctx.plan.approach then crossover=path end
   end
  end
  pockets(ctx,group,lanes,samples,clear,origin,dir,strip,deckZ,fan,crossover,triple)
  if not triple and (not fan or group.count<3 or group.count>5)then return end
  -- Continue the exposed +Y island rail. The fifth side track instead
  -- needs two outside bays alongside the otherwise pinched crossover.
  if not ctx.variable.island then
   if group.count~=5 then return end
   for _,path in ipairs(lanes)do
    if path.y==ctx.plan.tracks[group.rootPair.last].y and path.length<ctx.plan.approach then
     window=path.length
    end
   end
   if not window then return end
  end
  sides=triple and {-1} or crossover and {1,-1} or {1}
 end
 local length=ctx.plan.approach
 for _,side in ipairs(sides)do
  local track=ctx.plan.tracks[side<0 and group.first or group.last]
  local outer=side<0 and group.first==1 or side>0 and group.last==#ctx.plan.tracks
  -- Keep clear of the platform lip unless continuing its existing rail.
  local start=track.side==side and 0 or 1
  local steps=math.ceil(length/1.5)
  local finish=steps
  if split then
   -- Leave room before the median port rails. The platform side
   -- starts later, after the two routes have begun to separate.
   if side>0 then start=math.floor(steps/4+.5)end
   finish=math.floor(steps*(side>0 and .75 or .85)+.5)
  elseif triple then
   finish=math.floor(steps/2)
  elseif side<0 and crossover then
   -- End the short outside island strip at the first fence vertex
   -- past the crossover, before the double port.
   finish=math.ceil(crossover.length*steps/length)
  elseif window then
   local centre=math.floor(window*steps/length+.5)
   start,finish=centre-2,centre+2
  end
  local points={}
  for i=start,finish do
   local x=length*i/steps
   local axis,slope=-math.huge,0
   for _,c in ipairs(paths)do
    if x>=c.x0 and x<=c.x1 then
     local y,m=curves.at(c,x)
     if side*y>axis then axis,slope=side*y,m end
    end
   end
   local y=axis+1.62*math.sqrt(1+slope*slope)
   local limit=math.huge
   if ctx.variable and outer then
    -- Preserve the same shoulder clearance even with fences hidden.
    local lo,hi=structure.outerBounds(deck,origin+dir*x)
    limit=side<0 and -lo or hi
    y=math.min(y,limit-.14)
   end
   points[i]={x,side*y,limit}
  end
  -- Prefer 3 m spans. Keep a fence vertex on tighter curves when
  -- skipping it cuts across a lane or the intermediate fence panel.
  local run={points[start]}
  local function flush()
   local n=#run-1
   if run[#run][1]-run[1][1]<4 then return end
   strip(ctx,-dir*side,n,function(f)
    local p=run[1+math.floor(n*f+.5)]
    return origin+dir*p[1],p[2],deckZ
   end)
  end
  local i=start
  while i<finish do
   local a,b,c=points[i],points[i+1],points[i+2]
   if c and side*(a[2]+c[2])/2<=b[3]-.12 and clear(samples,a,c)then
    run[#run+1]=c;i=i+2
   else
    if clear(samples,a,b)then run[#run+1]=b else flush();run={b}end
    i=i+1
   end
  end
  flush()
 end
end

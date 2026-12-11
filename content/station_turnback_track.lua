-- Shared tram reservation and crossover geometry for reversing stations.
local track={}
track.modes={"TRAM","ELECTRIC_TRAM","TRAM_TRACK","ELECTRIC_TRAM_TRACK"}
local STATION_SPEED=80
local CROSSOVER_SPEED=40
function track.lane(points,modes,vehicle,linkable,overrides)
 local nodes={}
 for i=1,#points-1 do
  local a,b=points[i],points[i+1]
  local t={b[1]-a[1],b[2]-a[2],b[3]-a[3]}
  local custom=overrides and overrides[i]
  nodes[#nodes+1]={a,custom and custom[1] or t,2}
  nodes[#nodes+1]={b,custom and custom[2] or t,2}
 end
 return {nodes=nodes,transportModes=modes,speedLimit=vehicle and STATION_SPEED or 2,
  forwardOnly=false,needsReservation=vehicle,linkable=linkable}
end
local function position(a,b,t)
 local t2,t3=t*t,t*t*t
 local p={}
 for k=1,3 do
  p[k]=(2*t3-3*t2+1)*a[1][k]+(t3-2*t2+t)*a[2][k]
       +(-2*t3+3*t2)*b[1][k]+(t3-t2)*b[2][k]
 end
 return p
end
function track.addRailVisuals(models,vehicleLane)
 -- Bare shared rail mesh (4m long), embedded almost flush in the paved surface.
 -- Two rails per path, no sleepers, ballast segments or railway buffer blocks.
 local halfGauge=1.435/2
 for i=1,#vehicleLane.nodes,2 do
  local a,b=vehicleLane.nodes[i],vehicleLane.nodes[i+1]
  local dx,dy=b[1][1]-a[1][1],b[1][2]-a[1][2]
  local count=math.max(1,math.ceil(math.sqrt(dx*dx+dy*dy)))
  local first=position(a,b,0)
  for step=1,count do
   local last=position(a,b,step/count)
   local x,y=last[1]-first[1],last[2]-first[2]
   local length=math.sqrt(x*x+y*y)
   local nx,ny=-y/length,x/length
   for _,side in ipairs({-1,1}) do
    models[#models+1]={id="::/infrastructure/track/shared/single_rail.mdl",
     transf={x/4,y/4,0,0, nx,ny,0,0, 0,0,1,0,
       (first[1]+last[1])/2+side*halfGauge*nx,
       (first[2]+last[2])/2+side*halfGauge*ny,-0.52,1}}
   end
   first=last
  end
 end
end
function track.addCrossover(lanes,x,modes)
 for _,side in ipairs({-1,1}) do
  -- Horizontal tangents at the switches and exact halves of a 30m S-curve.
  local y=side*2.5
  local slope=-side*3.75
  local crossover=track.lane({{x,y,0},{x+15,0,0},{x+30,-y,0}},modes,true,false,
   {{{15,0,0},{15,slope,0}},{{15,slope,0},{15,0,0}}})
  crossover.speedLimit=CROSSOVER_SPEED
  lanes[#lanes+1]=crossover
 end
end

local function forwardLane(points)
 local lane=track.lane(points,{"TRAM","ELECTRIC_TRAM"},true,false)
 lane.forwardOnly=true
 lane.needsReservation=false
 return lane
end

function track.through(length,turnback)
 local approach=turnback and 30 or 10
 local first,last=-approach,length+approach
 local left={{first,-2.5,0},{0,-2.5,0},{length/2,-2.5,0},{length,-2.5,0},{last,-2.5,0}}
 local lanes
 if turnback then
  lanes={track.lane(left,track.modes,true,false),
   track.lane({{first,2.5,0},{0,2.5,0},{length/2,2.5,0},{length,2.5,0},{last,2.5,0}},track.modes,true,false)}
  track.addCrossover(lanes,first,track.modes)
  track.addCrossover(lanes,length,track.modes)
 else
  lanes={forwardLane(left),
   forwardLane({{last,2.5,0},{length,2.5,0},{length/2,2.5,0},{0,2.5,0},{first,2.5,0}})}
 end
 local template="mrnickert_ultimate_metro::/lightrail_fenced.street_template"
 local edges={
  {type="STREET",params={type=template,tramTrackType="ELECTRIC"},
   edges={{{first-10,0,0},{10,0,0}},{{first,0,0},{10,0,0}}},snapNodes={0},freeNodes={0}},
  {type="STREET",params={type=template,tramTrackType="ELECTRIC"},
   edges={{{last,0,0},{10,0,0}},{{last+10,0,0},{10,0,0}}},snapNodes={1},freeNodes={1}},
 }
 return lanes,edges,approach
end

function track.terminus(length,crossover)
 local lanes={
  track.lane({{-30,-2.5,0},{0,-2.5,0},{length/2,-2.5,0},{length,-2.5,0}},track.modes,true,false),
  track.lane({{-30,2.5,0},{0,2.5,0},{length/2,2.5,0},{length,2.5,0}},track.modes,true,false),
 }
 if crossover then track.addCrossover(lanes,-30,track.modes) end
 return lanes,{{type="STREET",
  params={type="mrnickert_ultimate_metro::/lightrail_double.street_template",tramTrackType="ELECTRIC"},
  edges={{{-40,0,0},{10,0,0}},{{-30,0,0},{10,0,0}}},snapNodes={0},freeNodes={0}}}
end

function track.placeApproaches(edges,height,template,edgeType,resource)
 for _,edge in ipairs(edges) do
  for _,node in ipairs(edge.edges) do node[1][3]=height end
  edge.params.type=template or edge.params.type
  edge.edgeType=edgeType
  edge.edgeTypeName=resource
  edge.params.edgeType=edgeType
  edge.params.edgeTypeName=resource
 end
end
local function tramSurface(models,lane,layer)
 -- Native tram-track texture follows the existing lane; no new network edges.
 for i=1,#lane.nodes,2 do
  local a,b=lane.nodes[i],lane.nodes[i+1]
  local dx,dy=b[1][1]-a[1][1],b[1][2]-a[1][2]
  local steps=math.ceil(math.sqrt(dx*dx+dy*dy)/0.5)
  local previous=position(a,b,0)
  for step=1,steps do
   local current=position(a,b,step/steps)
   local x,y=current[1]-previous[1],current[2]-previous[2]
   local length=math.sqrt(x*x+y*y)
   -- Native streets render both paving and rail texture. The missing paving
   -- left the station's gravel ground exposed despite the matching rail image.
   local paving={x/0.5,y/0.5,0,0,-y/length,x/length,0,0,0,0,1,0,
    previous[1],previous[2],0.008+(layer-1)*0.0002,1}
   models[#models+1]={id="mrnickert_ultimate_metro::/tram_paving.mdl",transf=paving}
   local rails={};for k,value in ipairs(paving) do rails[k]=value end
   rails[15]=0.015+(layer-1)*0.001
   models[#models+1]={id="mrnickert_ultimate_metro::/tram_ribbon.mdl",transf=rails}
   previous=current
  end
 end
end
local function wires(models,lane,curved)
 -- The existing bare rail mesh becomes a thin decorative metal contact wire.
 -- This is visual only; electrical availability still comes from the lanes.
 for i=1,#lane.nodes,2 do
  local a,b=lane.nodes[i],lane.nodes[i+1]
  local steps=curved and 6 or 1
  local previous=position(a,b,0)
  for step=1,steps do
   local current=position(a,b,step/steps)
   local dx,dy=current[1]-previous[1],current[2]-previous[2]
   local length=math.sqrt(dx*dx+dy*dy)
   models[#models+1]={id="::/infrastructure/track/shared/single_rail.mdl",
    transf={dx/4,dy/4,0,0,-dy/length*0.15,dx/length*0.15,0,0,0,0,0.15,0,
     (previous[1]+current[1])/2,(previous[2]+current[2])/2,5.5-0.53*0.15,1}}
   previous=current
  end
 end
end
function track.addSurfaceVisuals(models,lane,index)
 tramSurface(models,lane,index)
 wires(models,lane,index>2)
end
return track

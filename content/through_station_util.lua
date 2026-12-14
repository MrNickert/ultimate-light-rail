local waitingDirection=require "mrnickert_ultimate_metro::/passenger_waiting_util.lua"
-- First member of the through-station layout family. Future configuration
-- can select length/platform layout through adapters while retaining save IDs.
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local decorate=require "mrnickert_ultimate_metro::/surface_station_util.lua"
local underpass=require "mrnickert_ultimate_metro::/passenger_underpass_util.lua"
local atGradeCrossings=require "mrnickert_ultimate_metro::/passenger_crossing_util.lua"
local function transform(x,y,z,reverse)
 local a=reverse and -1 or 1
 return {a,0,0,0,0,a,0,0,0,0,1,0,x,y,z,1}
end
local function rectangle(x0,x1,y0,y1)return{{x0,y0,0},{x1,y0,0},{x1,y1,0},{x0,y1,0}}end
return function(_capture,_params,options)
 local L=(options or {}).length or 80
 local turnback=options and options.turnback
 local platformCrossing=options and options.platformCrossing
 local crossing=platformCrossing and atGradeCrossings(L) or underpass(L)
 local lanes,edges,approach=track.through(L,turnback)
 local vehicleCount=#lanes
 for _,lane in ipairs(crossing.lanes)do lanes[#lanes+1]=lane end
 local modes={"TRAM","ELECTRIC_TRAM"}
 local terminals={}
 for i,waiting in ipairs(crossing.waiting)do
  local personLane=vehicleCount+i-1 -- zero-based, after the vehicle lanes
  local edges,nodes={},{}
  for _,index in ipairs(waiting.edges)do edges[#edges+1]={personLane,index}end
  for _,index in ipairs(waiting.nodes)do nodes[#nodes+1]={personLane,index}end
  terminals[#terminals+1]={vehicleNode={i-1,3},transportModes=modes,personEdges=edges,personNodes=nodes,
   passengers=true,cargo=false,capacity=L/20*35}
 end
 local models={
  {id="::/stations/street/small_stops/small_new.mdl",transf=transform(10,-7.5,crossing.floor,true)},
  {id="::/stations/street/small_stops/small_new.mdl",transf=transform(10,7.5,crossing.floor)},
 }
 for _,model in ipairs(crossing.models)do models[#models+1]=model end
 local faces={
  {face=rectangle(-approach,L+approach,-5.5,5.5),modes={{type="FILL",key="::/infrastructure/street/shared/street_fill.gtex"}}},
  {face=rectangle(0,L,-9,-4),modes={{type="FILL",key="::/stations/shared/industry_floor_high_priority.gtex"}}},
  {face=rectangle(0,L,4,9),modes={{type="FILL",key="::/stations/shared/industry_floor_high_priority.gtex"}}},
 }
 for _,hole in ipairs(crossing.holes)do faces[#faces+1]=hole end
 local result={
  -- Each disconnected approach gets its own native decoration list.
  -- Geometry, tangents and externally snappable endpoints stay unchanged.
  edgeLists=edges,
  snapPoint={transf={0,-1,0,0,1,0,0,0,0,0,1,0,-approach-10,0,0,1},snapToBaseEdgeTypes={"STREET"},
   transportModes=modes,allowSnapToBaseEdgeEnds=true},
  subconstructions={{models=models,laneLists=lanes,
   station={tag=1,pool={edges={},capacity=0},terminals=terminals,
    catchmentAreas={{position={L/2,0,0},radius=160}}},groundFaces=faces,
   terrainAlignmentLists={{type="EQUAL",faces={rectangle(-approach-10,L+approach+10,-12,12)},slopeLow=0.3,slopeHigh=0.6}}}},
  cost=180000,maintenanceCost=20000,
 }
 local poles={turnback and -15 or -6}
 for _,x in ipairs({8,L/2-12,L/2+12,L-8,L+(turnback and 15 or 6)}) do
  if x~=poles[#poles] then poles[#poles+1]=x end
 end
 waitingDirection.orient(result.subconstructions[1])
 return decorate(result,{length=L,through=true,platformHeight=crossing.floor,platformScale=crossing.floor/1.1,
  poles=poles,approach=approach,platformCrossing=platformCrossing})
end

return function()
 local api=require "mrnickert_ultimate_metro::/station_api_v2.lua"
 local old=require "mrnickert_ultimate_metro::/station_api_v1.lua"
 local function same(a,b)
  assert(type(a)==type(b))
  if type(a)~="table" then assert(a==b,tostring(a).." differs from "..tostring(b));return end
  for key,value in pairs(a) do same(value,b[key]) end
  for key in pairs(b) do assert(a[key]~=nil) end
 end
 local function copy(v)
  if type(v)~="table" then return v end
  local r={};for k,x in pairs(v) do r[k]=copy(x) end;return r
 end
 local function invalid(spec,edit,message)
  local duplicate=copy(spec)
  edit(duplicate)
  local ok,err=pcall(api.buildFixedStation,duplicate)
  assert(not ok and err:find(message,1,true),tostring(err))
 end
 local function key(p)
  return string.format("%.8f,%.8f,%.8f",p[1]+0,p[2]+0,p[3]+0)
 end
 local function checkStation(spec)
  local before=copy(spec)
  local result=api.buildFixedStation(spec,{ignored=true},{ulrPlatformAccess=1,stationType=2})
  same(result,api.buildFixedStation(spec))
  same(spec,before)
  local descriptions=api.describeLayout(spec.layers)
  assert(#result.subconstructions==1)
  local sub=result.subconstructions[1]
  assert(#sub.station.terminals==2*#descriptions)
  local graph={}
  for _,lane in ipairs(sub.laneLists) do
   if lane.transportModes[1]=="PERSON" then
    for i=1,#lane.nodes,2 do
     local a,b=key(lane.nodes[i][1]),key(lane.nodes[i+1][1])
     assert(a~=b)
     graph[a]=graph[a] or {}
     graph[b]=graph[b] or {}
     graph[a][b]=true;graph[b][a]=true
    end
   end
  end
  local reached={}
  local queue={key(sub.station.catchmentAreas[1].position)}
  reached[queue[1]]=true
  local i=1
  while i<=#queue do
   for target in pairs(graph[queue[i]]) do
    if not reached[target] then queue[#queue+1]=target;reached[target]=true end
   end
   i=i+1
  end
  for _,entry in ipairs(sub.station.catchmentAreas) do assert(reached[key(entry.position)]) end
  local approachIndex=1
  for j,layer in ipairs(descriptions) do
   local turnback=layer.operation=="throughTurnback"
   local terminus=layer.operation=="terminus"
   local crossings=turnback and 2 or terminus and 1 or 0
   assert(#layer.switchZones==crossings)
   assert(#layer.approaches==(terminus and 1 or 2))
   for _,zone in ipairs(layer.switchZones) do
    local dx,dy=zone.start[1]-zone.finish[1],zone.start[2]-zone.finish[2]
    assert(math.abs(math.sqrt(dx*dx+dy*dy)-30)<1e-8)
   end
   for _,port in ipairs(layer.approaches) do
    local edge=result.edgeLists[approachIndex]
    local index=edge.snapNodes[1]+1
    same(edge.freeNodes,edge.snapNodes)
    assert(edge.params.type=="mrnickert_ultimate_metro::/"..(terminus and "lightrail_double" or "station_v2_double")..".street_template")
    assert(edge.maxNodeSnapAngle==0 and edge.params.tramTrackType=="ELECTRIC")
    assert(edge.edgeType==(layer.level<0 and "TUNNEL" or layer.level==1 and "BRIDGE" or nil))
    assert(key(edge.edges[index][1])==key(port.position))
    assert(key(edge.edges[3-index][1])==key(port.join))
    local dx,dy=port.position[1]-port.join[1],port.position[2]-port.join[2]
    assert(math.abs(dx-10*port.outward[1])<1e-8 and math.abs(dy-10*port.outward[2])<1e-8)
    approachIndex=approachIndex+1
   end
   for trackIndex=1,2 do
    local terminal=sub.station.terminals[2*(j-1)+trackIndex]
    local v=terminal.vehicleNode
    local lane=sub.laneLists[v[1]+1]
    assert(lane.forwardOnly==(not (turnback or terminus)) and lane.needsReservation==(turnback or terminus))
    assert(key(lane.nodes[v[2]+1][1])==key(layer.tracks[trackIndex].stop))
    local stop=lane.nodes[v[2]+1]
    local a,b=lane.nodes[1][1],lane.nodes[#lane.nodes][1]
    local ref=terminal.personNodes[1]
    local platform=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
    assert((b[1]-a[1])*(platform[2]-stop[1][2])-(b[2]-a[2])*(platform[1]-stop[1][1])<0,
     "rotated/graded fixed API boarding platform must be on the vehicle lane's right")
    assert(terminal.capacity==layer.platformLength/20*35)
    for _,person in ipairs(terminal.personNodes) do
     local node=sub.laneLists[person[1]+1].nodes[person[2]+1][1]
     assert(node[3]==layer.platformZ and reached[key(node)],"terminal cannot be reached from the entrance")
    end
    for _,person in ipairs(terminal.personEdges) do
     local nodes=sub.laneLists[person[1]+1].nodes
     assert(nodes[person[2]*2+1] and nodes[person[2]*2+2])
    end
   end
  end
  assert(approachIndex==#result.edgeLists+1)
  local authored=0
  for _,model in ipairs(sub.models) do
   if model.id=="fixture::/hall.mdl" then
    authored=authored+1
    same(model.transf,{0,1,0,0,-1,0,0,0,0,0,1,0,3,4,0,1})
   else
    assert(model.id=="mrnickert_ultimate_metro::/tram_paving.mdl"
     or model.id=="mrnickert_ultimate_metro::/tram_ribbon.mdl"
     or model.id=="::/infrastructure/track/shared/single_rail.mdl"
     or model.id=="mrnickert_ultimate_metro::/tram_wire.mdl",
     "unexpected built-in station architecture: "..model.id)
   end
  end
  assert(authored==1)
  return result
 end

 local single={
  apiVersion=2,models={{id="fixture::/hall.mdl",position={3,4,0},yaw=90}},
  layers={{level=0,center={0,0},yaw=0,operation="terminus",platformLength=80,platformWalkY={-5.5,5.5}}},
  access={
   nodes={street={46,0,0},plaza={44,0,0.25},southHead={44,-5.5,0.25},northHead={44,5.5,0.25}},
   landings={south={level=0,track=1,along=35},north={level=0,track=2,along=35}},
   paths={{kind="walk",via={"street","plaza","southHead","south"}},{kind="walk",via={"plaza","northHead","north"}}},
   entrances={{node="street",streetYaw=90,snap=true}},
  },
 }
 local one=checkStation(single)
 same(one.snapPoint.transf,{0,1,0,0,-1,0,0,0,0,0,1,0,47,0,0,1})
 local term=api.describeLayout(single.layers)[1]
 same(term.approaches[1].position,{-80,0,0})
 same(term.approaches[1].join,{-70,0,0})
 same(term.switchZones[1],{start={-70,0,0},finish={-40,0,0}})
 local multipleLandings=copy(single)
 multipleLandings.layers[1].level=0.0
 multipleLandings.access.landings.south2={level=0.0,track=1.0,along=-35}
 local shared=checkStation(multipleLandings)
 multipleLandings.access.paths[3]={kind="walk",via={"south","south2"}}
 same(shared,checkStation(multipleLandings))
 local alternate=copy(single)
 alternate.layers[1].yaw=45
 alternate.access.nodes.northHead={0,44,0.25}
 checkStation(alternate)

 local mixed=copy(single)
 mixed.layers={
  {level=-1,center={0,30},yaw=90,operation="terminus",platformLength=60,platformWalkY={-5,5}},
  {level=1,center={0,30},yaw=90,operation="throughTurnback",platformLength=100,platformWalkY={-5.5,5.5}},
  {level=0,center={0,0},yaw=0,operation="through",platformLength=80,platformWalkY={-5.5,5.5}},
 }
 mixed.access={
  nodes={street={-25,-20,0},south={-25,-12,0.25},north={-25,12,0.25},westSouth={-70,-12,0.25},
   westNorth={-70,12,0.25},west={-30,30,0.25},east={30,30,0.25},northStreet={-25,55,0}},
  landings={southP={level=0,track=1,along=-25},northP={level=0,track=2,along=-25},
   upperEast={level=1,track=1,along=0},upperWest={level=1,track=2,along=0},
   lowerEast={level=-1,track=1,along=0},lowerWest={level=-1,track=2,along=0}},
  paths={
   {kind="walk",via={"street","south","southP"}},
   {kind="walk",via={"south","westSouth","westNorth","north","northP"}},
   {kind="walk",via={"northStreet","north","west","east"}},
   {kind="stairs",via={"west","upperWest"}},{kind="stairs",via={"east","upperEast"}},
   {kind="stairs",via={"west","lowerWest"}},{kind="stairs",via={"east","lowerEast"}},
  },
  entrances={{node="street",streetYaw=0,snap=true},{node="northStreet",streetYaw=180}},
 }
 mixed.site={pads={{min={-28,-22},max={-22,-18}}},
  openings={{min={-33,27},max={-27,33}}},
  blockers={{min={-35,25,-2},max={-34,26,7}}}}
 local three=checkStation(mixed)
 local site=three.subconstructions[1]
 assert(#site.colliders==1 and #site.groundFaces==1 and #site.terrainAlignmentLists==2)
 same(site.colliders[1].params.halfExtents,{0.5,0.5,4.5})
 assert(site.groundFaces[1].modes[1].key=="::/infrastructure/shared/hole.gtex")
 local nativeMaterial="::/stations/shared/industry_floor_high_priority.gtex"
 local customMaterial="fixture::/terrain/concourse.gtex"
 local painted=copy(mixed)
 painted.site.pads[1].material=nativeMaterial
 painted.site.pads[2]={min={-35,25},max={-25,35},material=customMaterial}
 -- A pad inside an opening still grades exactly as before and adds no paint.
 painted.site.pads[3]={min={-32,28},max={-28,32},material=customMaterial}
 local unpainted=copy(painted)
 for _,pad in ipairs(unpainted.site.pads) do pad.material=nil end
 local expected=api.buildFixedStation(unpainted)
 local result=api.buildFixedStation(painted)
 local faces=result.subconstructions[1].groundFaces
 local oldFaces=expected.subconstructions[1].groundFaces
 local function fill(x0,x1,y0,y1,key)
  return {face={{x0,y0,0},{x1,y0,0},{x1,y1,0},{x0,y1,0}},modes={{type="FILL",key=key}}}
 end
 same(faces,{oldFaces[1],fill(-28,-22,-22,-18,nativeMaterial),
  fill(-35,-33,25,35,customMaterial),fill(-27,-25,25,35,customMaterial),
  fill(-33,-27,25,27,customMaterial),fill(-33,-27,33,35,customMaterial)})
 result.subconstructions[1].groundFaces=oldFaces
 same(result,expected)
 local sorted=api.describeLayout(mixed.layers)
 assert(sorted[1].trackZ==0 and sorted[2].trackZ==12 and sorted[3].trackZ==-18)
 assert(sorted[1].platformZ==0.25 and sorted[2].platformZ==12.25 and sorted[3].platformZ==-17.65)
 mixed.layers[1],mixed.layers[3]=mixed.layers[3],mixed.layers[1]
 same(three,api.buildFixedStation(mixed))
 local approaches=api.describeLayout(mixed.layers)
 same(approaches[1].approaches[1].position,{-60,0,0})
 same(approaches[2].approaches[2].position,{0,120,12})
 assert(#old.buildInterchange({apiVersion=1,layers={{level=-1},{level=0},{level=1}}}).subconstructions[1].station.terminals==6)
 for level,z in pairs({[-4]=-72,[-3]=-54,[-2]=-36,[-1]=-18,[0]=0,[1]=12}) do
  for _,operation in ipairs({"through","throughTurnback","terminus"}) do
   local spec=copy(single)
   spec.layers[1].level=level
   spec.layers[1].operation=operation
   for _,landing in pairs(spec.access.landings) do landing.level=level end
   local result=checkStation(spec)
   for _,edge in ipairs(result.edgeLists) do
    for _,node in ipairs(edge.edges) do
     assert(node[1][3]==z and node[2][3]==0)
    end
   end
  end
  for length=40,120,20 do
   local layer=copy(single.layers[1])
   layer.level=level
   layer.platformLength=length
   local description=api.describeLayout({layer})[1]
   assert(description.trackZ==z and description.platformZ==z+(level<0 and 0.35 or 0.25))
   same(description.tracks[1].start,{-length/2,-2.5,z})
   same(description.tracks[2].finish,{length/2,2.5,z})
  end
 end
 for _,bad in ipairs({true,false,1,"1",{0},{3},{1,1},{1.5},{"1"},{-1},{[2]=1},{track=1},{math.huge}}) do
  invalid(single,function(s)s.layers[1].cargoTracks=bad end,"layers[1].cargoTracks")
  local layer=copy(single.layers[1])
  layer.cargoTracks=bad
  assert(not pcall(api.describeLayout,{layer}))
 end
 invalid(single,function(s)s.apiVersion=1 end,"apiVersion must be 2")
 invalid(single,function(s)s.models[1].id="hall.mdl" end,"mod-qualified")
 invalid(single,function(s)s.layers[1].platformLength=50 end,"platformLength")
 invalid(single,function(s)s.layers[1].platformWalkY={-2.5,5.5} end,"platformWalkY")
 invalid(single,function(s)s.layers[2]=copy(s.layers[1]) end,"duplicate level")
 invalid(single,function(s)s.access.landings.north.along=41 end,"must be on the platform")
 invalid(single,function(s)s.access.paths[2]=nil end,"unreachable landing north")
 invalid(single,function(s)s.access.paths[2].via[3]="unknown" end,"unknown node")
 invalid(single,function(s)s.access.paths[2].via={"plaza","street"} end,"repeats a connection")
 invalid(single,function(s)s.access.nodes.plaza={46,0,0.25} end,"vertical or zero-length")
 invalid(single,function(s)s.access.nodes.plaza={46,0,0} end,"coincident access nodes")
 invalid(single,function(s)s.access.entrances[1].snap=false end,"exactly one entrance")
 invalid(mixed,function(s)s.access.entrances[2].snap=true end,"exactly one entrance")
 invalid(mixed,function(s)s.site.pads[1].max={-30,-18} end,"increasing bounds")
 for _,material in ipairs({false,"concourse.gtex","fixture::/concourse.tmat","fixture::/../concourse.gtex",
  "::/infrastructure/shared/hole.gtex"}) do
  invalid(mixed,function(s)s.site.pads[1].material=material end,"site.pads[1].material")
 end
 invalid(mixed,function(s)s.site.openings[1].material=customMaterial end,"unknown field material")
 invalid(mixed,function(s)s.site.blockers[1].material=customMaterial end,"unknown field material")
 print("PASS: Station API v2 fixed architecture, three track operations, exact ports, six reachable terminals, and invalid specifications.")
end

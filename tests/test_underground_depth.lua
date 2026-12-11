return function(resource)
 local con=resource("light_rail_station.con.lua")
 local menu=resource("station_menu.script.lua")
 local update=resource("light_rail_station.script.lua").updateFn
 local api=require "mrnickert_ultimate_metro::/station_api_v1.lua"
 local depth=con.params[6]
 assert(depth.key=="depth" and depth.defaultIndex==1)
 assert(depth.checkEnabledScript.fileName=="mrnickert_ultimate_metro::/station_menu.script@checkDepthFn")
 assert(menu.checkDepthFn({}, {placement=1})=="Enabled")
 assert(menu.checkDepthFn({}, {placement=2})=="Hidden")
 assert(menu.checkDepthFn({}, {placement=3})=="Hidden")
 assert(menu.checkDepthFn({}, {})=="Hidden")
 local function key(p)
  return ("%.0f,%.0f,%.0f"):format(math.floor(p[1]*1000+0.5),
   math.floor(p[2]*1000+0.5),math.floor(p[3]*1000+0.5))
 end
 local function check(result,z,length,vehicleCount,isTerminus,c,s)
  c,s=c or 1,s or 0
  local sub=result.subconstructions[1]
  assert(result.snapPoint.transf[15]==0 and sub.station.catchmentAreas[1].position[3]==0)
  assert(#result.edgeLists==(isTerminus and 1 or 2))
  for _,edge in ipairs(result.edgeLists) do
   assert(edge.edgeType=="TUNNEL" and #edge.snapNodes==1 and #edge.freeNodes==1)
   for _,node in ipairs(edge.edges) do assert(node[1][3]==z) end
  end
  local graph,street,count={},nil,0
  for _,lane in ipairs(sub.laneLists) do
   if lane.transportModes[1]=="PERSON" then
    if lane.linkable then
     assert(not street and lane.nodes[1][1][3]==0)
     street=key(lane.nodes[1][1])
    end
    for i=1,#lane.nodes,2 do
     local a,b=key(lane.nodes[i][1]),key(lane.nodes[i+1][1])
     assert(a~=b,"pedestrian lanes must have nonzero length")
     graph[a],graph[b]=graph[a] or {},graph[b] or {}
     graph[a][b]=true
     if not lane.forwardOnly then graph[b][a]=true end
    end
   else
    count=count+1
    assert(lane.forwardOnly==(vehicleCount==2) and lane.needsReservation==(vehicleCount~=2))
    assert(lane.speedLimit==(count<=2 and 80 or 40))
    for _,node in ipairs(lane.nodes) do assert(node[1][3]==z) end
   end
  end
  assert(street and count==vehicleCount)
  local queue,seen={street},{[street]=true}
  local head=1
  while queue[head] do
   for nextNode in pairs(graph[queue[head]]) do
    if not seen[nextNode] then seen[nextNode]=true;queue[#queue+1]=nextNode end
   end
   head=head+1
  end
  assert(#sub.station.terminals==2)
  for _,terminal in ipairs(sub.station.terminals) do
   local ref=terminal.vehicleNode
   local stop=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
   local centre=length-20
   assert(math.abs(centre+c*(stop[1]-centre)+s*stop[2]-length/2)<1e-8 and stop[3]==z)
   assert(terminal.capacity==length/20*35)
   for _,node in ipairs(terminal.personNodes) do
    local lane=sub.laneLists[node[1]+1]
    local p=lane.nodes[node[2]+1][1]
    assert(lane.transportModes[1]=="PERSON" and math.abs(p[3]-(z+0.35))<1e-8)
    assert(seen[key(p)],"both perrons must be reachable from the street")
   end
  end
  for _,alignment in ipairs(sub.terrainAlignmentLists) do
   for _,triangle in ipairs(alignment.triangles) do
    for _,p in ipairs(triangle) do assert(p[3]==0) end
   end
  end
  local entrance,deepCollider=false,false
  for _,model in ipairs(sub.models) do
   if model.id:find("underground_station_surface.mdl",1,true) then
    assert(not entrance and model.transf[15]==0)
    entrance=true
   end
  end
  for _,collider in ipairs(sub.colliders) do
   for _,p in ipairs(collider.params.points) do
    if p[3]==z-2 then deepCollider=true end
   end
  end
  assert(entrance and deepCollider)
 end
 local function getEntrance(sub)
  for _,model in ipairs(sub.models) do
   if model.id:find("underground_station_surface.mdl",1,true) then return model.transf end
  end
 end
 local function checkAlignment(perpendicular,angled,length,c,s)
  local sub1,sub2=perpendicular.subconstructions[1],angled.subconstructions[1]
  local centre=length-20
  for i,value in ipairs(perpendicular.snapPoint.transf) do
   assert(value==angled.snapPoint.transf[i],"alignment must preserve the road snap frame")
  end
  for i,value in ipairs(getEntrance(sub1)) do
   assert(value==getEntrance(sub2)[i],"alignment must preserve the street entrance transform")
  end
  for i,edge in ipairs(perpendicular.edgeLists) do
   for j,node in ipairs(edge.edges) do
    local rotated=angled.edgeLists[i].edges[j]
    local p,t=node[1],node[2]
    assert(key(rotated[1])==key({centre+c*(p[1]-centre)-s*p[2],s*(p[1]-centre)+c*p[2],p[3]}),"track end must rotate with the hall")
    assert(key(rotated[2])==key({c*t[1]-s*t[2],s*t[1]+c*t[2],t[3]}),"track end tangent must rotate with the hall")
   end
  end
 end
 local d=math.sqrt(0.5)
 local rotations={{0,1},{d,-d},{1,0},{d,d}}
 for index=1,4 do
  local z=-18*index
  assert(depth.values[index]==z.." m")
  for lengthIndex,length in ipairs({40,60,80,100,120}) do
   for _,variant in ipairs({{1,1,2},{1,2,6},{2,1,4}}) do
    local params={placement=1,depth=index,platformLength=lengthIndex,seed=42,
     stationType=variant[1],turnback=variant[2]}
    local perpendicular=update({},params)
    check(perpendicular,z,length,variant[3],variant[1]==2)
    for angle,rotation in ipairs(rotations) do
     params.ulrUndergroundAngle=angle
     local angled=update({},params)
     local c,s=rotation[1],rotation[2]
     check(angled,z,length,variant[3],variant[1]==2,c,s)
     checkAlignment(perpendicular,angled,length,c,s)
    end
    params.ulrUndergroundAngle=nil
    params.ulrUndergroundAlignment=1
    checkAlignment(perpendicular,update({},params),length,0,1)
   end
  end
 end
 local spec={apiVersion=1,placement="underground",stationType="through",platformLength=80,turnback=true}
 check(api.buildStation(spec,{}, {seed=42,depth=4}),-18,80,6,false)
 spec.undergroundLevel=-4
 check(api.buildStation(spec,{}, {seed=42}),-72,80,6,false)
 for _,invalid in ipairs({-5,0,-1.5,"-2",true}) do
  spec.undergroundLevel=invalid
  local ok,err=pcall(api.buildStation,spec,{}, {seed=42})
  assert(not ok and tostring(err):find("undergroundLevel",1,true))
 end
 check(update({}, {placement=1,depth=99,stationType=1,seed=42}),-18,80,2,false)
 for placement=2,3 do
  local result=update({}, {placement=placement,depth=4,seed=42})
  assert(result.edgeLists[1].edges[1][1][3]==(placement==2 and 0 or 12))
 end
 print("PASS: 240 underground depth/length/layout/angle combinations; tracks, capacity, colliders, surface access and pedestrian paths.")
end

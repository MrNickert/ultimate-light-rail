-- Cross-check the rendered entrance dimensions against the generated station and lane graph.
return function(resource)
 local build=resource("underground_interchange.script.lua").updateFn
 local ids={"entrance_compact","entrance_plaza","entrance_hall"}
 local function key(p)
  return ("%d,%d,%d"):format(math.floor(p[1]*1000+.5),math.floor(p[2]*1000+.5),math.floor(p[3]*1000+.5))
 end
 local function same(a,b)
  assert(type(a)==type(b))
  if type(a)~="table" then assert(a==b);return end
  for k,v in pairs(a)do same(v,b[k])end
  for k in pairs(b)do assert(a[k]~=nil)end
 end
 -- Native underground_station_surface uses local X length and Y width.
 local cuts={{{0,0,4,10}},{{0,-7,10,4},{0,6,10,4}},
  {{0,-12,8,4},{0,12,8,4},{-12,0,4,8},{12,0,4,8}}}
 for kind,id in ipairs(ids) do
  local model=resource(id..".mdl")
  local lights,night={},0
  for _,lamp in ipairs(model.metadata.lightSourceList.lights)do
   if lamp.mode=="DISCARD" then lights[#lights+1]=lamp
   else
    assert(lamp.mode=="LIGHT" and lamp.fromTime==20 and lamp.toTime==6)
    assert(lamp.strength>0 and lamp.radius>0 and lamp.type=="POINT")
    night=night+1
   end
  end
  assert(night>=#cuts[kind],"missing entrance night lighting")
  assert(#lights==#cuts[kind])
  local ranges=({{0,150,1500},{0,180,1500},{0,230,1500}})[kind]
  assert(#model.lods==#ranges-1)
  for index,lod in ipairs(model.lods)do
   assert(lod.visibleFrom==ranges[index] and lod.visibleTo==ranges[index+1])
   assert(#lod.node.children==1)
   local child=lod.node.children[1]
   local prefix="mrnickert_ultimate_metro::/"
   local suffix=index==1 and ".msh" or "_lod1.msh"
   assert(child.name==id and child.mesh==prefix..id..suffix)
   same(child.materials,{prefix.."entrance_solid.mtl",prefix.."entrance_glass.mtl",index==1 and prefix.."entrance_light.mtl" or nil})
   for _,node in ipairs({lod.node,child})do
    same(node.transf,{1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1})
   end
   for _,cut in ipairs(cuts[kind])do
    local matched=false
    for _,light in ipairs(lights)do
     if light.transf[13]==cut[1] and light.transf[14]==cut[2] then
      assert(light.meshId==child.name and light.mode=="DISCARD" and light.type=="PARALLEL")
      assert(light.mask==1 and light.invertMask==false and light.backFaceLit==true)
      assert(light.fromTime==0 and light.toTime==24 and light.visibleFrom==-1 and light.visibleTo==-1)
      same(light.transf,{1,0,0,0,0,1,0,0,0,0,1,0,cut[1],cut[2],0,1})
      assert(math.abs(light.length-cut[3]-.1)<1e-5 and math.abs(light.width-cut[4]-.1)<1e-5)
      matched=true
     end
    end
    assert(matched,"missing street opening in "..id)
   end
  end
 end
 local function verify(params,ref)
  local kind=params.entranceType
  local size=16*kind
  local center=8+size/2
  local result=build({},params)
  local sub=result.subconstructions[1]
  local old=ref.subconstructions[1]
  same(result.edgeLists,ref.edgeLists)
  same(result.snapPoint,ref.snapPoint)
  same(sub.station.terminals,old.station.terminals)
  same(sub.station.pool,old.station.pool)
  assert(result.cost==ref.cost and result.maintenanceCost==ref.maintenanceCost)
  local found=0
  for _,model in ipairs(sub.models)do
   assert(model.id~="::/stations/street/underground_station/models/underground_station_surface.mdl","old entrance overlaps custom asset")
   if model.id=="mrnickert_ultimate_metro::/"..ids[kind]..".mdl" then
    same(model.transf,{1,0,0,0,0,1,0,0,0,0,1,0,0,center,0,1})
    found=found+1
   end
  end
  assert(found==1,"one fixed entrance per station")
  local function pad(front,z)
   local d=size/2
   return {{-d,front,z},{d,front,z},{d,center+d,z},{-d,center+d,z}}
  end
  assert(#sub.groundFaces==1)
  same(sub.groundFaces[1].modes,{
   {type="FILL",key="::/stations/shared/industry_floor_high_priority.gtex"},
   {type="STROKE_OUTER",key="::/infrastructure/street/shared/town_street_border.gtex"}
  })
  same(sub.groundFaces[1].face,pad(8,0))
  assert(#sub.terrainAlignmentLists==1 and sub.terrainAlignmentLists[1].type=="EQUAL")
  same(sub.terrainAlignmentLists[1].faces[1],pad(9,-.08))
  local site=sub.colliders[#sub.colliders]
  assert(site.type=="BOX" and site.transf[14]-site.params.halfExtents[2]==9)
  assert(site.transf[14]+site.params.halfExtents[2]==8+size)
  local graph,marked,links,surface,segments={},{},{},{},{}
  local coordinates={}
  local function surfaceNode(point)
   local id=key(point)
   if coordinates[id] then same(coordinates[id],point) end
   coordinates[id]=point
   surface[id]=true
  end
  local function marker(x,y,dx,dy)
   marked[key({x,y,0})]=key({x+dx,y+dy,0})
  end
  if kind==1 then marker(0,9,0,1)
  elseif kind==2 then
   for _,x in ipairs({-10.5,10.5})do
    marker(x,9,0,1);marker(x,39,0,-1)
   end
  else
   for _,sign in ipairs({-1,1})do
    marker(sign*13.5,9,0,1);marker(sign*13.5,55,0,-1)
    marker(sign*23,18.5,-sign,0);marker(sign*23,45.5,-sign,0)
   end
  end
  local function internal(p,a,b)
   local x,y=b[1]-a[1],b[2]-a[2]
   local u,v=p[1]-a[1],p[2]-a[2]
   local dot=x*u+y*v
   return math.abs(x*v-y*u)<1e-6 and dot>0 and dot<x*x+y*y
  end
  local function oppositeSides(a,b,p,q)
   local function side(point)
    return (b[1]-a[1])*(point[2]-a[2])-(b[2]-a[2])*(point[1]-a[1])
   end
   return side(p)*side(q)<0
  end
  local function connect(a,b)
   graph[a]=graph[a] or {}
   graph[a][b]=true
  end
  for index,lane in ipairs(sub.laneLists)do
   if lane.transportModes[1]=="PERSON" then
    if lane.linkable then
     assert(#lane.nodes==2 and lane.linkable==true)
     local start=key(lane.nodes[1][1])
     assert(not links[start],"duplicate public entrance")
     links[start]=key(lane.nodes[2][1])
    end
    for i=1,#lane.nodes,2 do
     local a,b=key(lane.nodes[i][1]),key(lane.nodes[i+1][1])
     assert(a~=b,"degenerate pedestrian segment")
     local p,q=lane.nodes[i][1],lane.nodes[i+1][1]
     if p[3]==0 then surfaceNode(p) end
     if q[3]==0 then surfaceNode(q) end
     if p[3]==0 and q[3]==0 then
      assert(not lane.forwardOnly and not (graph[a] and graph[a][b]),"duplicate or one-way surface segment")
      -- Curved tangents would invalidate the mesh clearance checks.
      for j=i,i+1 do
       same(lane.nodes[j][2],{q[1]-p[1],q[2]-p[2],0})
       assert(lane.nodes[j][3]==2)
      end
      -- A stairhead may continue downhill in this lane. Every other
      -- surface junction must be a lane endpoint in its own right.
      if kind>1 then
       assert(i==1 and (#lane.nodes==2 or lane.nodes[i+3][1][3]<0),"implicit surface junction "..a.." to "..b)
      end
      for _,edge in ipairs(segments)do
       local u,v=edge[1],edge[2]
       assert(not (oppositeSides(p,q,u,v) and oppositeSides(u,v,p,q)),"crossing without junction at "..a.." to "..b)
       assert(not (internal(p,u,v) or internal(q,u,v) or internal(u,p,q) or internal(v,p,q)),
        "overlap or unsplit surface junction at "..a.." to "..b)
      end
      segments[#segments+1]={p,q}
     end
     connect(a,b)
     if not lane.forwardOnly then connect(b,a)end
    end
   else same(lane,old.laneLists[index]) end
  end
  -- Check native vegetation placements separately from the baked meshes.
  if kind>1 then
   for _,model in ipairs(sub.models)do
    if model.id:find("::/assets/vegetation/",1,true)==1 then
     for _,segment in ipairs(segments)do
      local a,b=segment[1],segment[2]
      local u,v=model.transf[13]-a[1],model.transf[14]-a[2]
      local dx,dy=b[1]-a[1],b[2]-a[2]
      local t=math.max(0,math.min(1,(u*dx+v*dy)/(dx*dx+dy*dy)))
      assert((u-t*dx)^2+(v-t*dy)^2>=1,"vegetation origin in walking lane")
     end
    end
   end
  end
  same(links,marked)
  -- Check every at-grade segment independently of the underground graph.
  -- No shortcuts through the centre, stairs or street furniture.
  local expected=0
  local function path(points)
   for i=2,#points do
    local a,b=key(points[i-1]),key(points[i])
    assert(graph[a] and graph[a][b] and graph[b][a],"missing two-way walk "..a.." to "..b)
    expected=expected+1
   end
  end
  if kind==2 then
   for _,s in ipairs({-1,1})do
    local x=10.5*s
    path({{x,9,0},{x,10,0},{x,s<0 and 17 or 23.5,0},{x,s<0 and 23.5 or 30,0},{x,38,0},{x,39,0}})
   end
   path({{-10.5,17,0},{-5,17,0}})
   path({{10.5,30,0},{5,30,0}})
   path({{-10.5,23.5,0},{10.5,23.5,0}})
  elseif kind==3 then
   for turn=0,3 do
    local function point(x,y)
     for i=1,turn do x,y=-y,x end
     return {x,center+y,0}
    end
    local corner=point(13.5,-13.5)
    local fork=point(12,-12)
    path({point(13.5,-23),point(13.5,-22),corner,point(22,-13.5),point(23,-13.5)})
    path({corner,fork,point(4,-12)})
    path({fork,point(8.5,-8.5),point(-8.5,-8.5)})
   end
  end
  if kind>1 then assert(#segments==expected,"unexpected surface shortcut") end
  local areas={}
  for _,area in ipairs(sub.station.catchmentAreas)do
   local start=key(area.position)
   assert(area.radius==200 and links[start] and not areas[start],"invalid public catchment")
   areas[start]=links[start]
  end
  same(areas,links)
  -- All public links and stairheads must connect at grade, so one street
  -- serves every flight without walking underground to reach another door.
  local entry=next(marked)
  local open,reached={entry},{[entry]=true}
  for _,node in ipairs(open)do
   for b in pairs(graph[node] or {})do
    if surface[b] and not reached[b]then reached[b]=true;open[#open+1]=b end
   end
  end
  same(surface,reached)
  local queue,seen={entry},{[entry]=true}
  local index=1
  while queue[index]do
   for b in pairs(graph[queue[index]] or {})do
    if not seen[b]then seen[b]=true;queue[#queue+1]=b end
   end
   index=index+1
  end
  for node in pairs(graph)do assert(seen[node],"unreachable pedestrian segment "..node)end
  for _,x in ipairs({-8.5,8.5})do assert(seen[key({x,0,-12})],"concourse ring disconnected")end
  for _,terminal in ipairs(sub.station.terminals)do
   for _,refNode in ipairs(terminal.personNodes)do
    local lane=sub.laneLists[refNode[1]+1]
    assert(lane.transportModes[1]=="PERSON" and seen[key(lane.nodes[refNode[2]+1][1])])
   end
  end
  local function flight(x,y,z,dx,dy,length,rise)
   local a=key({x,y+center,z})
   local b=key({x+dx*length,y+center+dy*length,z-rise})
   local c=key({x+dx*(length+1),y+center+dy*(length+1),z-rise})
   assert(graph[a] and graph[a][b] and graph[b] and graph[b][c],"flight/landing missing at "..a)
  end
  if kind==1 then flight(0,-5,0,0,1,9,3.75)
  elseif kind==2 then
   flight(-5,-7,0,1,0,9,3.75);flight(5,6,0,-1,0,9,3.75)
  else
   local x,y,dx,dy=4,-12,-1,0
   for i=1,4 do
    flight(x,y,0,dx,dy,7,2.85)
    x,y,dx,dy=-y,x,-dy,dx
   end
   flight(-3,-4,-2.85,0,1,7,2.85);flight(3,4,-2.85,0,-1,7,2.85)
  end
 end
 local count=0
 for levels=1,4 do for angle=1,4 do for length=1,5 do
  local p={seed=123,levelCount=levels}
  for i=1,levels do
   p["levelAngle"..i]=(angle+i-2)%4+1
   p["levelLength"..i]=(length+i-2)%5+1
  end
  local ref=build({},p)
  for kind=1,3 do p.entranceType=kind;verify(p,ref);count=count+1 end
 end end end
 print("PASS: "..count.." layouts, 1/4/8 street links, straight Plaza paths and Hall ring, connected surface and stair graph, concourse, platform access and unchanged service")
end

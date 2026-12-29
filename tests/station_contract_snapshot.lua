-- Stable full-result serialization: all fields, model order and numeric precision.
return function(resource,directory,mode)
 local raw=mode=="raw"
 assert(mode==nil or raw,"Unknown station snapshot mode")
 local streetAccess=raw and assert(loadfile("tests/station_street_access.lua"))()

 -- Underground stations and the original twin terminus have one entrance.
 -- Follow the actual directed pedestrian graph to every boarding position.
 local function singleEntrance(sub)
  local function key(node)
   local p=node[1]
   return ("%.6f:%.6f:%.6f"):format(p[1]+0,p[2]+0,p[3]+0)
  end
  local graph,start={}
  for _,lane in ipairs(sub.laneLists)do
   if lane.transportModes[1]=="PERSON" then
    if lane.linkable then
     assert(not start,"Unexpected second public entrance")
     start=key(lane.nodes[1])
    end
    for i=1,#lane.nodes,2 do
     local a,b=key(lane.nodes[i]),key(lane.nodes[i+1])
     graph[a]=graph[a] or {}
     graph[b]=graph[b] or {}
     graph[a][b]=true
     if not lane.forwardOnly then graph[b][a]=true end
    end
   end
  end
  assert(start,"Missing public entrance")
  local seen,queue={[start]=true},{start}
  while #queue>0 do
   for point in pairs(graph[table.remove(queue)])do
    if not seen[point]then seen[point]=true;queue[#queue+1]=point end
   end
  end
  for _,terminal in ipairs(sub.station.terminals)do
   for _,ref in ipairs(terminal.personNodes)do
    assert(seen[key(sub.laneLists[ref[1]+1].nodes[ref[2]+1])],"Boarding point unreachable from public entrance")
   end
  end
 end

 local function check(name,r,p)
  local twin=name:match("^twin_terminus")
  local underground=p.placement==1 or name:match("^underground_terminus")
  local elevated=p.placement==3
  local through=p.stationType==1 or name:match("^through_station")
  local length=({40,60,80,100,120})[p.platformLength] or 80
  local sub=r.subconstructions[1]
  assert(r.cost==(underground and 900000 or elevated and (through and 216000 or 144000)
   or (through and 180000 or 120000)),"Construction cost")
  assert(r.maintenanceCost==(underground and 30000 or elevated and 24000 or 20000),"Maintenance cost")
  if not underground then
   local grade=sub.terrainAlignmentLists[1]
   assert(grade.slopeHigh==.6 and grade.slopeLow==.3,"Terrain slopes")
  end
  assert(#r.edgeLists==(through and 2 or 1),"Wrong number of station approaches")
  assert(#sub.station.terminals==2,"Expected two terminals")
  local tracks={}
  for _,t in ipairs(sub.station.terminals)do
   assert(t.passengers and not t.cargo and t.capacity==length/20*35,"Passenger terminal capacity")
   local lane,index=table.unpack(t.vehicleNode)
   local rail=sub.laneLists[lane+1]
   assert(not tracks[lane] and rail.transportModes[1]=="TRAM" and rail.nodes[index+1],"Invalid or shared tram stop")
   tracks[lane]=true
   assert(#t.personNodes>0 and #t.personEdges>0,"Missing boarding nodes or waiting edges")
   for _,ref in ipairs(t.personNodes)do
    local walk=sub.laneLists[ref[1]+1]
    assert(walk.transportModes[1]=="PERSON" and walk.nodes[ref[2]+1],"Invalid boarding node")
   end
   for _,ref in ipairs(t.personEdges)do
    local walk=sub.laneLists[ref[1]+1]
    assert(walk.transportModes[1]=="PERSON" and walk.nodes[2*ref[2]+2],"Invalid waiting edge")
   end
  end
  if underground or twin then singleEntrance(sub)
  else streetAccess(sub,2,false,length,elevated,not through,false,true)end
 end
 local function validate(name,fn,...)
  local ok,err=pcall(fn,...)
  if not ok then
   local file=assert(io.open(directory.."/"..name..".error","wb"))
   file:write(tostring(err));file:close()
  end
 end
 local function writeValue(file,value)
  local kind=type(value)
  if kind=="table" then
   local keys={};for k in pairs(value) do keys[#keys+1]=k end
   table.sort(keys,function(a,b)
    if type(a)~=type(b) then return type(a)<type(b) end
    return a<b
   end)
   file:write("{")
   for _,k in ipairs(keys) do writeValue(file,k);file:write(":");writeValue(file,value[k]);file:write(",") end
   file:write("}")
  elseif kind=="number" then file:write(string.format("%.17g",value))
  elseif kind=="string" then file:write(string.format("%q",value))
  elseif kind=="boolean" then file:write(tostring(value))
  else error("Unsupported snapshot value: "..kind) end
 end
 local function generate(name,build,params)
  local result=build({},params)
  local file=assert(io.open(directory.."/"..name..".txt","wb"))
  writeValue(file,result);file:close()
  if raw then validate(name,check,name,result,params)end
  -- Functional output excludes presentation models only.
  for _,sub in ipairs(result.subconstructions or {}) do sub.models=nil end
  file=assert(io.open(directory.."/"..name..".functional","wb"))
  writeValue(file,result);file:close()
 end
 local function snapshot(name,build,params)
  -- A failing constructor should not hide differences in the other cases.
  if raw then validate(name,generate,name,build,params)
  else generate(name,build,params)end
 end
 -- Only the legacy two-argument parity tools use historical snap/terrain
 -- normalization. Raw contract checks include both fields verbatim.
 local buildStandard=require "mrnickert_ultimate_metro::/station_config_util.lua"
 local rawThrough=require "mrnickert_ultimate_metro::/through_station_util.lua"
 local rawTerminus=require "mrnickert_ultimate_metro::/terminus_util.lua"
 local function standard(capture,params)
  if raw then return buildStandard(capture,params)end
  local result=buildStandard(capture,params)
  if params.placement~=1 then
   for _,edge in ipairs(result.edgeLists) do edge.maxNodeSnapAngle=nil end
   if params.placement~=3 then
    local raw=params.stationType==1 and rawThrough or rawTerminus
    result.snapPoint=raw(capture,params).snapPoint
   end
  end
  if params.placement==3 then
   -- The approved plaza grade extends past its paving and trims the adjacent
   -- pier pads. Restore those historical faces only for the snapshot comparison.
   local sub=result.subconstructions[1]
   local faces=sub.terrainAlignmentLists[1].faces
   local left,right=faces[1][1][1],faces[1][2][1]
   local apron=sub.groundFaces[1].face
   faces[1]=apron
   for i=2,#faces do
    local pad=faces[i]
    if pad[2][1]==left then pad[2][1]=apron[1][1]+0.9;pad[3][1]=pad[2][1] end
    if pad[1][1]==right then pad[1][1]=apron[2][1]-0.9;pad[4][1]=pad[1][1] end
   end
  end
  return result
 end
 for placement=1,3 do for kind=1,2 do for length=1,5 do for fence=1,2 do
  snapshot(table.concat({placement,kind,length,fence},"-"),standard,
   {placement=({2,1,3})[placement],stationType=kind,platformLength=length,fence=fence,seed=42})
 end end end end
 for i,params in ipairs({{}, {seed=42}, {placement=3,seed=42},
  {placement=1,stationType=1,seed=42},
  {placement=2,stationType=2,crossover=1,seed=42},
  {placement=2,stationType=1,platformLength=99,seed=42}}) do snapshot("defaults-"..i,standard,params) end
 for _,name in ipairs({"twin_terminus","through_station","underground_terminus"}) do
  for option=1,2 do snapshot(name.."-"..option,resource(name..".script.lua").updateFn,{crossover=option,seed=42}) end
 end
 if raw then validate("waiting-orientation",assert(loadfile("tests/test_passenger_waiting.lua"))(),resource)end
end

local streetAccess=assert(loadfile('tests/station_street_access.lua'))()
-- Run via scripts/test_cargo_config.py. Use real descriptors, checkEnabled
-- callbacks and builders with the same game boundary as the passenger tests.
local function main()
dofile("tests/test_station_api_profiles.lua")
local function resource(path)
 local env=setmetatable({_ = function(k)return k end},{__index=_G})
 assert(loadfile("content/"..path,"t",env))()
 return env.data()
end
local function callback(ref)
 local file,fn=ref.fileName:match("^mrnickert_ultimate_metro::/(.-%.script)@(.+)$")
 local run=assert(resource(file..".lua")[fn],ref.fileName)
 return function(p)return run(ref.params or {},p)end
end
local function same(a,b,path)
 path=path or "result"
 assert(type(a)==type(b),path.." types "..type(a).." and "..type(b))
 if type(a)~="table" then assert(a==b,path.." "..tostring(a).." vs "..tostring(b));return end
 for k,v in pairs(a)do same(v,b[k],path.."."..tostring(k))end
 for k in pairs(b)do assert(a[k]~=nil,path.." missing "..tostring(k))end
end
local function has(list,v)
 for _,x in ipairs(list)do if x==v then return true end end
 return false
end
local function near(a,b)assert(math.abs(a-b)<1e-5,tostring(a).." != "..tostring(b))end
local function distance(a,b)return math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2)end
local function cargo(sub,t,L,stop,floor,used,bound)
 assert(t.cargo and not t.passengers and t.capacity==L)
 local speed=t.cargoTransferSpeeds[1]
 same(speed.cargoTypeSet.cargoClassesIncluded,{"UNIVERSAL"})
 assert(speed.length==L and speed.loadSpeedModifier==1)
 local vehicle=sub.laneLists[t.vehicleNode[1]+1]
 local covered,edges=0,{}
 for _,ref in ipairs(t.vehicleEdges)do
  assert(ref[1]==t.vehicleNode[1] and not edges[ref[2]])
  edges[ref[2]]=true
  local a,b=vehicle.nodes[2*ref[2]+1][1],vehicle.nodes[2*ref[2]+2][1]
  assert(distance(a,stop)<=L/2+.00001 and distance(b,stop)<=L/2+.00001)
  covered=covered+distance(a,b)
 end
 near(covered,L)
 local nodes,starts={},{}
 assert(#t.personEdges==L/10 and #t.personNodes==L/5)
 for _,ref in ipairs(t.personEdges)do
  local lane=sub.laneLists[ref[1]+1]
  same(lane.transportModes,{"CARGO"})
  assert(not lane.linkable and lane.speedLimit==20)
  local j=2*ref[2]+1
  local a,b=lane.nodes[j][1],lane.nodes[j+1][1]
  near(a[3],floor);near(b[3],floor);near(distance(a,b),10)
  local dx,dy=(b[1]-a[1])/10,(b[2]-a[2])/10
  local side=(stop[2]-a[2])*dx-(stop[1]-a[1])*dy
  assert(side>=1.49 and side<=6.51,"storage outside platform or facing away from rail")
  local offset=(a[1]-stop[1])*dx+(a[2]-stop[2])*dy+L/2
  local k=math.floor(offset/10+.5)
  near(k*10,offset);assert(k>=0 and k<L/10 and not starts[k])
  starts[k]=true
  local width=lane.nodes[j][3]
  assert(width>0 and width<=5)
  assert(side-width/2>=1.5-1e-5,"storage intrudes on rail")
  assert(side+width/2<=bound+1e-5,"storage exceeds deck or intersects stair access")
  local mid={(a[1]+b[1])/2,(a[2]+b[2])/2}
  for _,other in ipairs(used)do
   assert(distance(mid,other.mid)+.00001>=(width+other.width)/2,"overlapping cargo rows")
  end
  used[#used+1]={mid=mid,width=width}
  nodes[lane.nodes[j]]=true;nodes[lane.nodes[j+1]]=true
 end
 for _,ref in ipairs(t.personNodes)do
  local node=sub.laneLists[ref[1]+1].nodes[ref[2]+1]
  assert(nodes[node]);nodes[node]=nil
 end
 assert(next(nodes)==nil)
end
local base=callback(resource("configurable_light_rail_station.con.lua").updateScript)
local baseline
if arg[2] then
 -- Load P2's selector alongside its builder. The live require cache must not
 -- silently substitute the corrected selector into the historical reference.
 local configPath=arg[2]:gsub("cargo_station%.lua$","cargo_station_config.lua")
 local historical=assert(loadfile(configPath))()
 local env=setmetatable({require=function(name)
  if name=="mrnickert_ultimate_metro::/cargo_station_config.lua" then return historical end
  return require(name)
 end},{__index=_G})
 baseline=assert(loadfile(arg[2],"t",env))()
end
local function selected(row,index)
 assert(row.values[index],row.key)
 if row.numbers then return assert(row.numbers[index],row.key) end
 return index
end
local cargoModel="mrnickert_ultimate_metro::/cargo_platform.mdl"
local furniture={}
for _,name in ipairs({"small_new","bench_c_metal","trashcan_c_01","tickets_era_c_1",
 "elevated_platform_roof","platform_roof20","era_c_perron_holder","era_c_perron_pillar"})do
 furniture[name..".mdl"]=true
end
-- Recover platform sides from the unmodified station's waiting paths, so the
-- check does not depend on the freight builder's choice of model transforms.
local checkFurniture=dofile("tests/test_cargo_visuals_furniture.lua")
local function visuals(sub,original,L,params)
 local faces={}
 for i,t in ipairs(original.station.terminals)do
  local rail=original.laneLists[t.vehicleNode[1]+1].nodes
  local stop=rail[t.vehicleNode[2]+1][1]
  local ref=t.personEdges[1]
  local wait=original.laneLists[ref[1]+1].nodes[2*ref[2]+1][1]
  local a,b=rail[1][1],rail[#rail][1]
  local ux,uy=(b[1]-a[1])/distance(a,b),(b[2]-a[2])/distance(a,b)
  local nx,ny=-uy,ux
  if (wait[1]-stop[1])*nx+(wait[2]-stop[2])*ny<0 then nx,ny=-nx,-ny end
  local face={cargo=sub.station.terminals[i].cargo,x=stop[1]+4*nx,y=stop[2]+4*ny,
   nx=nx,ny=ny,ux=ux,uy=uy,z=wait[3],covered={}}
  for _,other in ipairs(faces)do
   if math.abs(other.x-face.x)<1e-5 and math.abs(other.y-face.y)<1e-5 then
    face.shared=true;other.shared=true
   end
  end
  faces[i]=face
 end
 local function furnitureSet(models,passengerOnly)
  local found={}
  for _,m in ipairs(models)do
   if furniture[m.id:match("[^/]+$")] then
    local v=m.transf
    for _,face in ipairs(faces)do
     local lateral=(v[13]-face.x)*face.nx+(v[14]-face.y)*face.ny
     if math.abs(lateral)<=2.51 and v[15]>=face.z-1.11 and v[15]<=face.z+4 and
       (not passengerOnly or not face.cargo) then
      found[m.id..table.concat(v,",")]=true
     end
    end
   end
  end
  return found
 end
 same(furnitureSet(sub.models,false),furnitureSet(original.models,true))
 if params.placement~=1 and (#faces~=2 or params.ulrIsland==2) then
  checkFurniture(original,faces,L,params)
  checkFurniture(sub,faces,L,params,true)
 end
 for _,m in ipairs(sub.models)do
  if m.id==cargoModel then
   local v=m.transf
   local matched=false
   for _,f in ipairs(faces)do
    local y=(v[13]-f.x)*f.nx+(v[14]-f.y)*f.ny
    local x=(v[13]-f.x)*f.ux+(v[14]-f.y)*f.uy
    local halfWidth=5*(math.abs(v[1]*f.nx+v[2]*f.ny)+math.abs(v[5]*f.nx+v[6]*f.ny))
    local halfLength=5*(math.abs(v[1]*f.ux+v[2]*f.uy)+math.abs(v[5]*f.ux+v[6]*f.uy))
    if f.cargo and y-halfWidth>=-2.501 and y+halfWidth<=(f.shared and .001 or 2.501) then
     assert(halfWidth>0 and halfLength>0 and v[11]>0)
     assert(math.abs(v[15]+v[11]*.364728-f.z)<.05,"cargo deck height")
     matched=true
     for j=5,L-5,10 do
      if math.abs(x-(j-L/2))<=halfLength+.001 then f.covered[j]=true end
     end
    end
   end
   assert(matched,"cargo model outside its freight side")
  end
 end
 for i,f in ipairs(faces)do
  if f.cargo then
   for j=5,L-5,10 do assert(f.covered[j],"missing cargo deck at track "..i.." metre "..j) end
  end
 end
end
local count=0
local function check(mixed)
 local desc=resource((mixed and "combi" or "cargo").."_light_rail_station.con.lua")
 local icon="mrnickert_ultimate_metro::/ui/"..(mixed and "combi" or "cargo").."_light_rail_station"
 assert(desc.description.icon==icon..".tga" and desc.description.previewIcon==icon.."_preview.tga")
 local category=desc.menuCategory.categories[1]
 assert(category.category=="ulr_stations" and has(category.filterCategories,"cargo"))
 assert(has(category.filterCategories,"passenger")==mixed)
 assert(desc.configureHudIconsScript.params.cargo)
 local classes=desc.description.cargoTypeSet.cargoClassesIncluded
 assert(has(classes,"UNIVERSAL") and has(classes,"PASSENGERS")==mixed)
 local update=callback(desc.updateScript)
 local rows,defaults,checks={},{},{}
 for _,row in ipairs(desc.params)do
  assert(not rows[row.key] and row.values[row.defaultIndex])
  rows[row.key]=row;defaults[row.key]=selected(row,row.defaultIndex)
  if row.checkEnabledScript then checks[row.key]=callback(row.checkEnabledScript)end
 end
 local track=mixed and "ulrCombiTracks" or "ulrTrackCount"
 assert(rows[track].postConstructionModifiable and rows.placement.postConstructionModifiable)
 assert(defaults[track]==2)
 for n=mixed and 2 or 1,6 do
  local index=mixed and n-1 or n
  near(tonumber(rows[track].values[index]),n)
  assert(selected(rows[track],index)==n)
 end
 local function run(p,n,c)
  local orig={};for k,v in pairs(p)do orig[k]=v end
  local r=update(p)
  same(p,orig)
  if baseline then
   -- P2 interpreted the selected total as a synthetic button index.
   -- Compare the same physical station with only that historical input changed.
   local prior={};for k,v in pairs(p)do prior[k]=v end
   if arg[3]~="same-selector" and mixed and p.ulrCombiTracks~=nil then prior.ulrCombiTracks=n-1 end
   local previous=baseline(arg[3]=="same-selector" and desc.updateScript.params or {},prior,mixed)
   local sub=r.subconstructions[1]
   local models=sub.models
   if arg[3]~="same-selector" then sub.models=previous.subconstructions[1].models end
   same(r,previous)
   sub.models=models
  end
  orig.ulrTrackCount=n
  if mixed and p.stationType==1 then orig.turnback=2 end
  local other=base(orig)
  if orig.placement==2 and orig.stationType==1 and orig.ulrIsland==2 and n>1 and orig.ulrPlatformAccess~=2 then
   -- Freight retains the original entrance and walk graph. Passenger now uses Compact.
   local native=require("mrnickert_ultimate_metro::/station_config_util.lua")({},orig)
   same(other.edgeLists,native.edgeLists)
   same(other.snapPoint,native.snapPoint)
   local entry=0
   for _,m in ipairs(r.subconstructions[1].models)do
    assert(m.id~="mrnickert_ultimate_metro::/entrance_compact.mdl")
    if m.id=="::/stations/street/underground_station/models/underground_station_surface.mdl" then entry=entry+1 end
   end
   assert(entry==1,"cargo must keep native entrance")
   other=native
  end
  local sub,expected=r.subconstructions[1],other.subconstructions[1]
  visuals(sub,expected,20*(p.platformLength or 3)+20,p)
  assert(#r.subconstructions==1 and #sub.station.terminals==n)
  same(r.edgeLists,other.edgeLists)
  if p.placement~=1 then
   local elevated=p.placement==3
   local island=n>1 and p.ulrIsland==2
   streetAccess(sub,n,island,20*(p.platformLength or 3)+20,elevated,p.stationType~=1,
    (elevated and p.ulrStreetAlignment or p.ulrPlatformAccess)==2,n==2 and not island)
  end
  same(sub.station.catchmentAreas,expected.station.catchmentAreas)
  assert(sub.station.catchmentAreas[1].radius>0)
  for j,lane in ipairs(expected.laneLists)do same(sub.laneLists[j],lane)end
  local used={}
  for i,t in ipairs(sub.station.terminals)do
   local old=expected.station.terminals[i]
   assert(old.passengers and not old.cargo)
   same(t.vehicleNode,old.vehicleNode);same(t.tag,old.tag)
   assert(has(t.transportModes,"TRAM") and has(t.transportModes,"ELECTRIC_TRAM"))
   local lane=sub.laneLists[t.vehicleNode[1]+1]
   if mixed then assert(not lane.forwardOnly,"mixed track is one-way")end
   local stop=lane.nodes[t.vehicleNode[2]+1][1]
   near(stop[3],p.placement==1 and -18*(p.depth or 1) or p.placement==3 and 12 or 0)
   if i<=n-c then same(t,old)
   else
    local ref=old.personEdges[1]
    local floor=expected.laneLists[ref[1]+1].nodes[2*ref[2]+1][1][3]
    assert(floor>=stop[3] and floor<=stop[3]+.36)
    local outer=6.5
    if p.placement==3 then outer=2.75
    elseif (p.placement or 2)==2 and p.stationType==1 and p.ulrPlatformAccess~=2 then outer=2.4 end
    cargo(sub,t,20*(p.platformLength or 3)+20,stop,floor,used,outer)
   end
  end
  count=count+1
 end
 run({},2,mixed and 1 or 2)
 run(defaults,2,mixed and 1 or 2)
 local function scenario(placement,n,c,island,op,depth,angle)
  local p={seed=42,placement=placement,depth=depth,ulrUndergroundAngle=angle,
   ulrIsland=island,platformLength=1+count%5,turnback=op==3 and 2 or 1,
   stationType=op==1 and 2 or 1,ulrConnectionsFour=1+count%2,ulrConnectionsSix=1+count%3,
   ulrPlatformAccess=1+count%2,ulrStreetAlignment=1+count%2}
  local total=placement==1 and 6 or n
  p[track]=selected(rows[track],mixed and total-1 or total)
  if mixed then
   for j=2,6 do
    local key="ulrCargoTracks"..j
    p[key]=selected(rows[key],j==n and c or j-1)
   end
  end
  local function visible(id)return checks[id](p)~="Hidden" end
  assert(visible(track)==(placement~=1))
  assert(visible("ulrIsland")== (placement~=1 and n>1))
  assert(visible("ulrConnectionsFour")== (placement~=1 and n==4))
  assert(visible("ulrConnectionsSix")== (placement~=1 and n>=5))
  if mixed then
   assert(checks.turnback(p)==(op==1 and "Hidden" or "Disabled") and defaults.turnback==2)
   for j=2,6 do
    local key="ulrCargoTracks"..j
    assert(visible(key)==(j==n) and #rows[key].values==j-1)
    if j==n then assert(checks[key](p)==(n==2 and "Disabled" or "Enabled")) end
    if j>2 then assert(rows[key].postConstructionModifiable)end
   end
  end
  local ok,err=xpcall(function()run(p,n,c)end,debug.traceback)
  assert(ok,("mixed=%s placement=%d tracks=%d cargo=%d island=%d operation=%d depth=%s angle=%s L=%d\n%s")
   :format(tostring(mixed),placement,n,c,island,op,tostring(depth),tostring(angle),p.platformLength*20+20,tostring(err)))
 end
 for op=1,3 do
  for depth=1,4 do for angle=1,4 do scenario(1,2,mixed and 1 or 2,2,op,depth,angle)end end
  for placement=2,3 do
   for n=mixed and 2 or 1,6 do for c=mixed and 1 or n,mixed and n-1 or n do
    for island=1,2 do scenario(placement,n,c,island,op)end
   end end
  end
 end
 run({[track]=99,ulrCargoTracks2=42},2,mixed and 1 or 2)
 if mixed then
  run({ulrCombiTracks=5,ulrCargoTracks5=99},5,4)
  run({ulrCombiTracks=1},2,1)
  run({ulrCombiTracks=2.5},2,1)
  run({ulrCombiTracks=2,ulrCargoTracks2=1,ulrCargoTracks3=2},2,1)
  run({ulrCombiTracks=6,ulrCargoTracks6=5},6,5)
 end
end
check(false);check(true)
print("PASS: "..count.." cargo/combi profiles including rotated underground, stale controls and passenger equivalence")
end
local ok,err=xpcall(main,debug.traceback)
if not ok then io.stderr:write(tostring(err),"\n");os.exit(1)end

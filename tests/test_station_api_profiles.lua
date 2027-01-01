local streetAccess=assert(loadfile('tests/station_street_access.lua'))()
local function main()
-- Same engine boundary as test_variable_station_layouts.lua. Station operations
-- come from the public APIs and the installed game supplies construction helpers.
local nativeMatrix={}
local function identity() return setmetatable({1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1},nativeMatrix) end
local mat={}
function mat.transl(v) local m=identity();m[13]=v.x;m[14]=v.y;m[15]=v.z;return m end
function mat.rotZ(a) local m=identity();m[1]=math.cos(a);m[2]=math.sin(a);m[5]=-m[2];m[6]=m[1];return m end
function mat.mul(a,b)
 assert(getmetatable(a)==nativeMatrix or getmetatable(b)==nativeMatrix,"native mat4.mul requires a native matrix operand")
 local m=identity()
 for c=0,3 do for r=0,3 do local v=0;for k=0,3 do v=v+a[k*4+r+1]*b[c*4+k+1] end;m[c*4+r+1]=v end end
 return m
end
function mat.gemv(m,v)
 return {x=m[1]*v.x+m[5]*v.y+m[9]*v.z+m[13],y=m[2]*v.x+m[6]*v.y+m[10]*v.z+m[14],z=m[3]*v.x+m[7]*v.y+m[11]*v.z+m[15]}
end
local vec={new=function(x,y,z)return{x=x,y=y,z=z}end,fromArray=function(v)return{x=v[1],y=v[2],z=v[3]}end}
function vec.toArray(v)return{v.x,v.y,v.z}end
function orderedPairs(values)
 local keys={};for k in pairs(values) do keys[#keys+1]=k end
 table.sort(keys,function(a,b) if type(a)~=type(b) then return type(a)<type(b) end;return a<b end)
 local i=0
 return function() i=i+1;local k=keys[i];if k~=nil then return k,values[k] end end
end
local cache={}
function require(name)
 local own=name:match('^mrnickert_ultimate_metro::/(.+)$')
 if cache[name] then return cache[name] end
 local result
 if own then result=assert(loadfile('content/'..own))()
 elseif name:find('mat4.tl',1,true) then result=mat
 elseif name:find('vec3.tl',1,true) then result=vec
 elseif name:find('collider_util_serialized.tl',1,true) then
  result={createPointCloud=function(points)local p={};for _,v in ipairs(points)do p[#p+1]=vec.toArray(v)end;return{params={points=p}}end}
 elseif name:find('street_util_serialized.tl',1,true) or name:find('asset_util.tl',1,true) or name:find('mathutil.lua',1,true) then result={}
 else
  local file=name:match('/([^/]+)%.lua$');assert(file,'unexpected native import: '..name)
  result=assert(loadfile(arg[1]..'/'..file..'.lua'))()
 end
 cache[name]=result;return result
end
local function resource(path)
 local env=setmetatable({_ = function(k)return k end},{__index=_G})
 assert(loadfile('content/'..path,'t',env))();return env.data()
end

assert(loadfile("tests/test_station_api.lua"))()(resource)
assert(loadfile("tests/test_interchange_api.lua"))()(resource)
assert(loadfile("tests/test_station_api_v2.lua"))()()

local v1=require "mrnickert_ultimate_metro::/station_api_v1.lua"
local v2=require "mrnickert_ultimate_metro::/station_api_v2.lua"
local menu=require "mrnickert_ultimate_metro::/station_menu.lua"
local function copy(t)
 if type(t)~="table" then return t end
 local r={};for k,v in pairs(t) do r[k]=copy(v) end;return r
end
local function same(a,b)
 assert(type(a)==type(b))
 if type(a)~="table" then assert(a==b);return end
 for k,v in pairs(a) do same(v,b[k]) end
 for k in pairs(b) do assert(a[k]~=nil) end
end
local function reject(fn,...)
 local ok,err=pcall(fn,...)
 local msg=tostring(err)
 assert(not ok and (msg:find("Ultimate Light Rail API",1,true) or msg:find("Ultimate Light Rail layout:",1,true)),
  "expected public validation error, got "..msg)
end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a).." != "..tostring(b))end
local function point(a,b)for i=1,3 do near(a[i],b[i]) end end
local function key(p)return string.format("%.6f/%.6f/%.6f",p[1]+0,p[2]+0,p[3]+0)end

-- Traverse actual lane endpoints, independent of the access specification.
local function reachable(sub)
 local graph,queue,seen={},{},{}
 for _,lane in ipairs(sub.laneLists) do
  if lane.transportModes[1]=="PERSON" then
   if lane.linkable then queue[#queue+1]=key(lane.nodes[1][1]) end
   for i=1,#lane.nodes,2 do
    local a,b=key(lane.nodes[i][1]),key(lane.nodes[i+1][1])
    graph[a]=graph[a] or {};graph[b]=graph[b] or {}
    graph[a][b]=true;graph[b][a]=true
   end
  end
 end
 assert(#queue>0)
 while #queue>0 do
  local current=table.remove(queue)
  if not seen[current] then
   seen[current]=true
   for nextPoint in pairs(graph[current]) do queue[#queue+1]=nextPoint end
  end
 end
 return seen
end
local function inspect(r,n,level,length,connections,operation)
 local sub=r.subconstructions[1]
 local seen=reachable(sub)
 assert(#sub.station.terminals==n and #r.edgeLists==connections*(operation=="terminus" and 1 or 2))
 for _,edge in ipairs(r.edgeLists) do
  assert(edge.params.tramTrackType=="ELECTRIC" and edge.maxNodeSnapAngle==0)
  assert(edge.edgeType==(level==1 and "BRIDGE" or nil))
  assert(#edge.freeNodes==1 and edge.freeNodes[1]==edge.snapNodes[1])
 end
 local stops={}
 for i,t in ipairs(sub.station.terminals) do
  assert(t.capacity==35*length/20 and #t.personNodes>0 and #t.personEdges>0)
  local lane=sub.laneLists[t.vehicleNode[1]+1]
  local stop=lane.nodes[t.vehicleNode[2]+1][1]
  assert(lane.transportModes[1]~="PERSON" and stop[3]==12*level)
  stops[i]=stop
  for _,ref in ipairs(t.personNodes) do
   local path=sub.laneLists[ref[1]+1]
   local p=path.nodes[ref[2]+1][1]
   assert(seen[key(p)] and p[3]==12*level+0.25,"unreachable or misplaced platform")
   if not lane.forwardOnly then
    local a,b=lane.nodes[1][1],lane.nodes[#lane.nodes][1]
    assert((b[1]-a[1])*(p[2]-stop[2])-(b[2]-a[2])*(p[1]-stop[1])<0,"incorrect boarding side")
   end
  end
 end
 return stops
end

-- Independent reference profiles. Geometry is measured relative to track center.
local function ys(n,island)
 local y={0}
 for i=2,n do y[i]=y[i-1]+(((i%2==0)==island) and 8 or 5) end
 local half=y[n]/2
 for i=1,n do y[i]=y[i]-half end
 return y
end
local function fixed(layer,...)
 local layers={layer,...}
 local access={nodes={door={88,88,0}},landings={},paths={},entrances={{node="door",streetYaw=45,snap=true}}}
 for _,entry in ipairs(layers) do
  for i=1,entry.layout and entry.layout.tracks or 2 do
   local name="p"..(#access.paths+1)
   access.landings[name]={level=entry.level,track=i,along=10}
   access.paths[#access.paths+1]={kind="stairs",via={"door",name}}
  end
 end
 return {apiVersion=2,layers=layers,models={{id="fixture::/hall.mdl",position={0,0,0},yaw=0}},access=access}
end
local function checkFixed(layer,expected)
 local spec=fixed(layer)
 local before=copy(spec)
 local description=v2.describeLayout(spec.layers)[1]
 local r=v2.buildFixedStation(spec,{},{ulrTrackCount=2,ulrPlacement=1})
 same(spec,before)
 local doors=0
 for _,lane in ipairs(r.subconstructions[1].laneLists) do
  if lane.linkable and lane.transportModes[1]=="PERSON" then doors=doors+1 end
 end
 assert(doors==1,"v2 must expose only the authored entrance")
 local layout=layer.layout
 local n=layout.tracks
 local template=layer.operation=="terminus" and "lightrail_double" or
    n==1 and layer.operation=="through" and "lightrail_single_station" or "station_v2_double"
 for _,edge in ipairs(r.edgeLists) do
  assert(edge.params.type=="mrnickert_ultimate_metro::/"..template..".street_template",edge.params.type)
 end
 local stops=inspect(r,n,layer.level,layer.platformLength,layout.connections or 1,layer.operation)
 assert(#description.tracks==n and #description.approaches==#r.edgeLists)
 assert(#description.platforms==math.floor((n+(layout.platforms=="island" and 1 or 2))/2))
 assert(#description.footprint==4 and description.wireZ>description.platformZ)
 local c,s=math.cos(math.rad(layer.yaw)),math.sin(math.rad(layer.yaw))
 local owners={}
 for idx,p in ipairs(description.platforms) do
  near(p.maxY-p.minY,5)
  assert(#p.corners==4 and (#p.tracks==1 or #p.tracks==2))
  for _,i in ipairs(p.tracks) do
   assert(not owners[i] and description.tracks[i].platform==idx)
   owners[i]=true
  end
 end
 for i,t in ipairs(description.tracks) do
  assert(owners[i])
  local platform=description.platforms[t.platform]
  local y=expected[i]
  near(t.y,y);near(math.abs(platform.y-y),4)
  assert(t.walkY>platform.minY and t.walkY<platform.maxY)
  point(t.stop,{layer.center[1]-s*y,layer.center[2]+c*y,12*layer.level})
  point(t.stop,stops[i])
  local sub=r.subconstructions[1]
  local ref=sub.station.terminals[i].personNodes[1]
  local walk=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
  near((walk[2]-layer.center[2])*c-(walk[1]-layer.center[1])*s,t.walkY)
 end
 for i,port in ipairs(description.approaches) do
  local edge=r.edgeLists[i]
  local snap=edge.snapNodes[1]+1
  point(edge.edges[snap][1],port.position)
  point(edge.edges[3-snap][1],port.join)
  for j=1,2 do near(port.position[j]-port.join[j],port.outward[j]*10) end
 end
end

local function modular(level,n,island,connections,operation,lengthIndex,components)
 local spec={apiVersion=1,design={apiVersion=1,id="fixture",components=components or {}}}
 local params={ulrPlacement=1+level,ulrTrackCount=n,ulrIsland=island and 2 or 1,
  stationType=operation=="terminus" and 2 or 1,turnback=operation=="throughTurnback" and 2 or 1,
  platformLength=lengthIndex,ulrConnectionsFour=connections,ulrConnectionsSix=connections,seed=12}
 local source,settings=copy(spec),copy(params)
 local r=v1.buildConfigurableStation(spec,{},params)
 same(spec,source);same(params,settings)
 return r
end

local layer={level=0,center={7,-9},yaw=90,operation="through",platformLength=80,layout={tracks=4}}
local function invalid()
 for _,layout in ipairs({{},false,{tracks=0},{tracks=7},{tracks=2.5},{tracks="2"},{tracks=1,platforms="island"},
   {tracks=3,connections=2},{tracks=4,connections=3},{tracks=6,connections=4},{tracks=4,platforms="custom"},
   {tracks=4,spacing=7},{tracks=4,connections=0}}) do
  local bad=copy(layer);bad.layout=layout
  reject(v2.describeLayout,{bad})
 end
 for level=-4,-1 do
  local underground=copy(layer);underground.level=level
  underground.layout={tracks=2};underground.platformWalkY={-6,6}
  reject(v2.describeLayout,{underground})
  reject(v2.describeLayout,{layer,underground})
  reject(v2.buildFixedStation,fixed(underground))
  reject(v2.buildFixedStation,fixed(layer,underground))
 end
 local upper=copy(layer);upper.level=1
 reject(v2.describeLayout,{layer,upper,copy(upper)})
 -- A valid second layer still needs its own landings.
 local mixed=fixed(layer);mixed.layers[2]=upper
 reject(v2.buildFixedStation,mixed)
 local broken=fixed(layer,upper)
 broken.access.paths[8]=nil
 reject(v2.buildFixedStation,broken)
 broken=fixed(layer,upper);broken.access.landings.p8.track=5
 reject(v2.buildFixedStation,broken)
 for _,walk in ipairs({{-5,5},{0,0,0,0},{-100,-100,100,100}}) do
  local bad=copy(layer);bad.platformWalkY=walk
  reject(v2.describeLayout,{bad})
 end
 local bad=fixed(layer);bad.access.paths[4]=nil
 reject(v2.buildFixedStation,bad)
 bad=fixed(layer);bad.access.landings.p4.track=5
 reject(v2.buildFixedStation,bad)
 reject(v1.buildConfigurableStation,{apiVersion=1,level=-1},{},{})
 reject(v1.buildConfigurableStation,{apiVersion=1,layers={}},{},{})
 reject(v1.buildConfigurableStation,{apiVersion=1},{},{ulrPlacement=3})
 reject(v1.getConfigurableStationParams,{maxTracks=7})
 reject(v1.getConfigurableStationParams,{islandPlatforms=1})
 reject(v1.getConfigurableStationParams,{multipleConnections="false"})
end

-- Compare each assembled level to its standalone output, including every
-- vehicle curve, waiting lane and terminal reference after index relocation.
local function combined(layers)
 local spec=fixed(table.unpack(layers))
 local original=copy(spec)
 local desc=v2.describeLayout(layers)
 local result=v2.buildFixedStation(spec,{},{ulrTrackCount=1,ulrPlacement=2})
 same(spec,original)
 local sub=result.subconstructions[1]
 local seen=reachable(sub)
 local n,edges,offset,cost,upkeep=0,0,0,0,0
 local order={[0]=1,[1]=2,[-1]=3,[-2]=4,[-3]=5,[-4]=6}
 local sorted=copy(layers)
 table.sort(sorted,function(a,b)return order[a.level]<order[b.level] end)
 same(desc,v2.describeLayout(sorted))
 local canonical=copy(spec);canonical.layers=sorted
 same(result,v2.buildFixedStation(canonical,{},{}))
 for j,l in ipairs(sorted) do
  local d=desc[j]
  same(d,v2.describeLayout({l})[1])
  local single=v2.buildFixedStation(fixed(l),{},{})
  local part=single.subconstructions[1]
  local count=l.layout and l.layout.tracks or 2
  local z=l.level*(l.level<0 and 18 or 12)
  local c,s=math.cos(math.rad(l.yaw)),math.sin(math.rad(l.yaw))
  local positions=ys(count,l.layout~=nil and l.layout.platforms=="island")
  assert(#d.tracks==count and d.trackZ==z and d.platformZ==z+(l.level<0 and .35 or .25))
  assert(#d.approaches==(l.layout and l.layout.connections or 1)*(l.operation=="terminus" and 1 or 2))
  for i,p in ipairs(d.approaches) do
   edges=edges+1
   local edge=result.edgeLists[edges]
   same(edge,single.edgeLists[i])
   assert(edge.edgeType==(l.level==1 and "BRIDGE" or l.level<0 and "TUNNEL" or nil))
   point(edge.edges[edge.snapNodes[1]+1][1],p.position)
   point(edge.edges[2-edge.snapNodes[1]][1],p.join)
  end
  -- The fixture has one external path per track and one linkable entrance.
  local lanes=#part.laneLists-count-1
  for i=1,lanes do same(sub.laneLists[offset+i],part.laneLists[i]) end
  for i=1,count do
   n=n+1
   local t=sub.station.terminals[n]
   local expected=part.station.terminals[i]
   expected.vehicleNode[1]=expected.vehicleNode[1]+offset
   for _,refs in ipairs({expected.personEdges,expected.personNodes}) do
    for _,ref in ipairs(refs) do ref[1]=ref[1]+offset end
   end
   same(t,expected)
   assert(t.capacity==35*l.platformLength/20 and #t.personNodes>0 and #t.personEdges>0)
   local stop=sub.laneLists[t.vehicleNode[1]+1].nodes[t.vehicleNode[2]+1][1]
   point(stop,d.tracks[i].stop)
   point(stop,{l.center[1]-s*positions[i],l.center[2]+c*positions[i],z})
   for _,ref in ipairs(t.personNodes) do
    local lane=sub.laneLists[ref[1]+1]
    local walk=lane.nodes[ref[2]+1][1]
    assert(lane.transportModes[1]=="PERSON" and seen[key(walk)] and walk[3]==d.platformZ)
    near((walk[2]-l.center[2])*c-(walk[1]-l.center[1])*s,d.tracks[i].walkY or l.platformWalkY[i])
   end
  end
  offset=offset+lanes
  cost,upkeep=cost+single.cost,upkeep+single.maintenanceCost
 end
 assert(n==#sub.station.terminals and edges==#result.edgeLists and offset+n+1==#sub.laneLists)
 near(cost,result.cost);near(upkeep,result.maintenanceCost)
end
local function stacked()
 -- Counts are underground, ground, elevated. A two-track entry here is classic.
 for _,counts in ipairs({{2,4,2},{2,4,4},{0,2,4},{0,4,4},{2,6,6}}) do
  local layers={}
  for _,level in ipairs({-1,1,0}) do
   local n=counts[level+2]
   if n>0 then
    local l={level=level,center={7+level*5,-9+level*2},yaw=level*45,
     operation=({"through","terminus","throughTurnback"})[level+2],platformLength=80+20*level}
    if n==2 then l.platformWalkY={-6,6}
    else l.layout={tracks=n,connections=n/2,platforms=level==1 and "island" or "standard"} end
    layers[#layers+1]=l
   end
  end
  combined(layers)
 end
 local all={copy(layer)}
 all[1].platformWalkY={-12,-1,1,12}
 for level=-4,-1 do
  all[#all+1]={level=level,center={3,7},yaw=90,operation="through",platformLength=40,platformWalkY={-6,6}}
 end
 all[#all+1]={level=1,center={3,7},yaw=-35,operation="through",platformLength=120,layout={tracks=1}}
 combined(all)
 print("PASS: v2 mixed levels, canonical terminals, lane offsets, reachable platforms, geometry, capacity and costs")
end

local function controls()
 _G._=function(k)return k end
 local caps={maxTracks=4,islandPlatforms=false,multipleConnections=false}
 local settings=menu.getConfigurableStationParams(caps)
 same(settings,v1.getConfigurableStationParams(caps))
 local byKey={}
 for _,row in ipairs(settings) do
  assert(not byKey[row.key]);byKey[row.key]=row
 end
 assert(#byKey.ulrPlacement.values==2 and #byKey.ulrTrackCount.values==4)
 assert(not byKey.depth and not byKey.ulrIsland and not byKey.ulrConnectionsFour and not byKey.ulrConnectionsSix)
 byKey.ulrTrackCount.values[1]="changed"
 for _,row in ipairs(menu.getConfigurableStationParams(caps)) do
  if row.key=="ulrTrackCount" then assert(row.values[1]=="1") end
 end
 local restricted={apiVersion=1,capabilities=caps}
 reject(v1.buildConfigurableStation,restricted,{},{ulrTrackCount=5})
 reject(v1.buildConfigurableStation,restricted,{},{ulrTrackCount=4,ulrIsland=2})
 reject(v1.buildConfigurableStation,restricted,{},{ulrTrackCount=4,ulrConnectionsFour=2})
 local callback=resource("station_variable_menu.script.lua")
 for n=1,6 do
  local p={ulrTrackCount=n,ulrPlacement=1,stationType=1}
  assert(callback.checkAccessFn({},p)=="Enabled" and callback.checkAlignmentFn({},p)=="Hidden")
  p.ulrPlacement=2
  assert(callback.checkAccessFn({},p)=="Hidden" and callback.checkAlignmentFn({},p)=="Enabled")
  assert(callback.checkIslandFn({},p)==(n==1 and "Hidden" or "Enabled"))
  assert(callback.checkFourFn({},p)==(n==4 and "Enabled" or "Hidden"))
  assert(callback.checkSixFn({},p)==(n>=5 and "Enabled" or "Hidden"))
 end
 local one=v1.buildConfigurableStation({apiVersion=1,capabilities={maxTracks=1}},{},{})
 assert(#one.subconstructions[1].station.terminals==1)
end
local function customKit()
 local function module(name)
  return {model="fixture::/"..name..".mdl",moduleLength=20,scaleLength=true}
 end
 local kit={platform=module("side"),islandPlatform=module("shared"),
  canopy=module("outerroof"),islandCanopy=module("innerroof"),
  shelter={model="fixture::/outerstop.mdl"},islandShelter={model="fixture::/innerstop.mdl"}}
 kit.platform.scaleWidth=true;kit.islandPlatform.scaleWidth=true
 for level=0,1 do
  for _,length in ipairs({40,60,80,100,120}) do
   local r=modular(level,4,false,2,"through",length/20-1,kit)
   inspect(r,4,level,length,2,"through")
   local area,roofs,shelters={},{},{}
   local underpasses={}
   for _,m in ipairs(r.subconstructions[1].models) do
    local id=m.id:match("^fixture::/(.-)%.mdl$")
    local t=m.transf
    local x,y=t[13],t[14]
    local center=math.abs(y)<3 and 0 or y<0 and -13 or 13
    local function clear(a,b,low,high)
     local mid=length/2
     if level==1 then return b<=mid-9 or a>=mid+9 or low>=1.2-1e-6 or high<=-1.2+1e-6 end
     return b<=mid-6.25 or a>=mid+6.25 or (a>=mid-3 and b<=mid+3) or low>=1 or high<=-1
    end
    assert(m.id~="mrnickert_ultimate_metro::/surface_underpass_stairs.mdl" and
     m.id~="mrnickert_ultimate_metro::/surface_underpass_infill.mdl","unexpected underpass insert")
    if m.id=="mrnickert_ultimate_metro::/surface_underpass.mdl" then
     assert(level==0 and y==center and not underpasses[y],"one complete underpass per platform")
     same(t,{1,0,0,0,0,1,0,0,0,0,1,0,length/2-20,y,0.25-1.1,1})
     underpasses[y]=true
    elseif id=="side" or id=="shared" then
     assert((id=="shared")==(center==0))
     local a,b=x,x+20*t[1]
     local low,high=y-center-2.5*t[6],y-center+2.5*t[6]
     assert(a>=0 and b<=length and low>=-2.500001 and high<=2.500001)
     assert(clear(a,b,low,high),"creator deck covers a stair mouth")
     assert(level==1 or b<=length/2-20+1e-6 or a>=length/2+20-1e-6,"creator floor overlays the native deck")
     area[center]=(area[center] or 0)+(b-a)*(high-low)
    elseif id=="outerroof" or id=="innerroof" then
     assert((id=="innerroof")==(center==0) and y==center)
     roofs[center]=(roofs[center] or 0)+1
    elseif id=="outerstop" or id=="innerstop" then
     assert((id=="innerstop")==(center==0) and y==center)
     shelters[center]=(shelters[center] or 0)+1
    elseif m.id=="::/assets/stations/rail/era_c_perron_pillar.mdl" then
     assert(clear(x,x,y-center,y-center),"roof pillar inside a stair opening")
    end
   end
   for _,y in ipairs({-13,0,13}) do
    assert((underpasses[y]==true)==(level==0),"check side and island underpasses")
    near(area[y] or 0,length*5-(level==1 and 18*2.4 or 40*5))
    assert(roofs[y]==length/20 and shelters[y]==1)
   end
  end
 end
 local terminus=modular(0,6,false,3,"terminus",3,kit)
 local cursor=-22
 for _,m in ipairs(terminus.subconstructions[1].models) do
  local t=m.transf
  if m.id=="fixture::/side.mdl" and t[1]==0 then
   near(t[13],82.5);near(t[14],cursor)
   assert(t[2]>0 and t[2]<=1,"oversized head module")
   cursor=cursor+20*t[2]
  end
 end
 near(cursor,22)
 local fallback=modular(0,2,true,1,"through",3,{platform=kit.platform,canopy=kit.canopy,shelter=kit.shelter})
 for _,m in ipairs(fallback.subconstructions[1].models) do
  assert(not m.id:match("^fixture::/"),"side-only model placed on island")
 end
 local bad={apiVersion=1,design={apiVersion=1,id="fixture",components={islandPlatform=false}}}
 reject(v1.buildConfigurableStation,bad,{},{})
end
local function mixedExample(prefix,model,counts)
 local desc=resource(prefix..".con.lua")
 local script=resource(prefix..".script.lua")
 local shell=resource(model)
 assert(#desc.params==0 and desc.menuCategory.categories[1].category=="ulr_stations")
 assert(#shell.lods[1].node.children>0)
 local result=script.updateFn({},{})
 same(result,script.updateFn({},{ulrTrackCount=1,ulrPlacement=2}))
 assert(result.cost==desc.description.attributes.cost[1])
 assert(result.maintenanceCost==desc.description.attributes.maintenanceCost[1])
 local sub=result.subconstructions[1]
 local seen=reachable(sub)
 local index,ports=0,0
 for _,level in ipairs({0,1,-1}) do
  local n=counts[level+2]
  local z=level<0 and -18 or level*12
  ports=ports+n/2
  for i,y in ipairs(n>0 and ys(n,n==4) or {}) do
   index=index+1
   local t=sub.station.terminals[index]
   assert(t.capacity==140 and #t.personNodes>0 and #t.personEdges>0)
   local lane=sub.laneLists[t.vehicleNode[1]+1]
   point(lane.nodes[t.vehicleNode[2]+1][1],{0,y,z})
   for _,ref in ipairs(t.personNodes) do
    local walk=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
    assert(seen[key(walk)],"example platform disconnected from entrance")
    near(walk[3],z+(level<0 and .35 or .25))
   end
  end
 end
 assert(index==#sub.station.terminals and ports==#result.edgeLists)
 assert(#sub.station.catchmentAreas==1)
 print("PASS: fixed mixed example, "..index.." reachable terminals and "..ports.." approach ports")
end
local function examples()
 mixedExample("../examples/mixed_tracks/station","../examples/mixed_tracks/structure.mdl",{2,4,4})
 for _,kind in ipairs({"modular_tracks","fixed_tracks"}) do
  local desc=resource("../examples/"..kind.."/station.con.lua")
  local script=resource("../examples/"..kind.."/station.script.lua")
  assert(desc.menuCategory.categories[1].category=="ulr_stations")
  if kind=="fixed_tracks" then
   assert(#desc.params==0)
   local result=script.updateFn({},{ulrTrackCount=6})
   inspect(result,4,0,80,2,"terminus")
   local paving=result.subconstructions[1].groundFaces
   assert(#paving==2)
   for _,pad in ipairs(paving) do
    assert(pad.modes[1].type=="FILL" and pad.modes[1].key=="::/infrastructure/street/shared/street_fill.gtex")
   end
   local geometry=v2.describeLayout({{level=0,center={0,0},yaw=0,operation="terminus",platformLength=80,
    layout={tracks=4,platforms="island",connections=2}}})[1]
   same(paving[1].face,geometry.footprint)
   point(paving[2].face[1],{40,-10,0})
   point(paving[2].face[3],{46,10,0})
  else
   assert(#desc.params>0)
   inspect(script.updateFn({},{ulrTrackCount=6,ulrPlacement=2,ulrIsland=2,ulrConnectionsSix=3}),6,1,80,3,"terminus")
   -- The standard four-track layout combines two side platforms and an
   -- island. With three tracks in island mode the last platform is a side.
   for level=0,1 do
    for _,profile in ipairs({{4,1,{-13,0,13}},{3,2,{-2.5,10.5}},{2,1,{-6.5,6.5}}}) do
     local result=script.updateFn({},{ulrTrackCount=profile[1],ulrPlacement=level+1,ulrIsland=profile[2],stationType=1})
     inspect(result,profile[1],level,80,1,"through")
     local expected={}
     for _,y in ipairs(profile[3]) do
      for x=0,60,20 do expected[key({x,y,level*12+0.25})]=true end
     end
     for _,model in ipairs(result.subconstructions[1].models) do
      if model.id=="mrnickert_ultimate_metro::/platform_roof20.mdl" then
       local t=model.transf
       local roof=key({t[13],t[14],t[15]})
       assert(expected[roof],"unexpected or duplicate example canopy at "..roof)
       expected[roof]=nil
      end
     end
     assert(not next(expected),"missing example canopy at "..tostring(next(expected)))
    end
   end
  end
 end
end
controls()
invalid()
stacked()
customKit()
examples()
checkFixed(layer,ys(4,false))
local explicit=copy(layer);explicit.platformWalkY={-12,-1,1,12}
checkFixed(explicit,ys(4,false))
explicit.platformWalkY={-12,1,-1,12}
reject(v2.describeLayout,{explicit})
-- Exercise the exported final lane references after merges and rotation.
local function cargoProfile(...)
 local spec=fixed(...)
 local passenger=v2.buildFixedStation(spec)
 for _,layer in ipairs(spec.layers) do layer.cargoTracks={} end
 same(passenger,v2.buildFixedStation(spec))
 local function selectTracks(all)
  local expected={}
  for _,layer in ipairs(spec.layers) do
   local tracks=layer.layout and layer.layout.tracks or 2
   layer.cargoTracks={}
   for i=tracks,1,-1 do
    if all or i%2==1 then table.insert(layer.cargoTracks,i) end
   end
   expected[layer.level]=layer
  end
  local original=copy(spec)
  local result=v2.buildFixedStation(spec)
  same(spec,original)
  same(result.edgeLists,passenger.edgeLists)
  same(result.snapPoint,passenger.snapPoint)
  local sub=result.subconstructions[1]
  local base=passenger.subconstructions[1]
  same(sub.models,base.models)
  local n,index=0,0
  for _,level in ipairs({0,1,-1,-2,-3,-4}) do
   local layer=expected[level]
   if layer then
    local len=layer.platformLength
    local tracks=layer.layout and layer.layout.tracks or 2
    for i=1,tracks do
     n=n+1
     local t=sub.station.terminals[n]
     local old=base.station.terminals[n]
     same(t.vehicleNode,old.vehicleNode)
     if all or i%2==1 then
      index=index+1
      assert(t.cargo and not t.passengers and t.capacity==len)
      assert(#t.personEdges==len/10 and #t.personNodes==len/5)
      local rail=sub.laneLists[t.vehicleNode[1]+1]
      local stop=rail.nodes[t.vehicleNode[2]+1][1]
      local storage=sub.laneLists[t.personEdges[1][1]+1]
      same(storage.transportModes,{"CARGO"})
      assert(not storage.linkable and #storage.nodes==len/5)
      local side=layer.layout and layer.layout.platforms=="island"
      local shared=layer.layout and ((side and (i<tracks or i%2==0)) or (not side and i>1 and (i<tracks or i%2==1)))
      local offset=shared and 2.5 or 4
      for j,r in ipairs(t.personNodes) do
       assert(r[1]==t.personEdges[1][1] and r[2]==j-1)
       local node=storage.nodes[j]
       local p=node[1]
       local a=math.rad(layer.yaw)
       local y=(p[2]-stop[2])*math.cos(a)-(p[1]-stop[1])*math.sin(a)
       assert(math.abs(math.abs(y)-offset)<1e-5 and math.abs(node[3]-(shared and 1.9 or 4))<1e-6,
        tracks.." "..i.." "..tostring(side).." "..y.." "..node[3])
       assert(math.abs(p[3]-stop[3]-(level<0 and .35 or .25))<1e-6)
      end
      for j,r in ipairs(t.personEdges) do assert(r[1]==t.personEdges[1][1] and r[2]==j-1) end
      local span=0
      for _,r in ipairs(t.vehicleEdges) do
       assert(r[1]==t.vehicleNode[1])
       local u,v=rail.nodes[2*r[2]+1][1],rail.nodes[2*r[2]+2][1]
       span=span+math.sqrt((u[1]-v[1])^2+(u[2]-v[2])^2)
      end
      assert(math.abs(span-len)<1e-5,span)
      same(t.cargoTransferSpeeds,{{cargoTypeSet={cargoClassesIncluded={"UNIVERSAL"}},loadSpeedModifier=1,length=len}})
     else same(t,old) end
    end
   end
  end
  assert(#sub.laneLists==#base.laneLists+index)
  for _,layer in ipairs(spec.layers) do table.sort(layer.cargoTracks) end
  same(result,v2.buildFixedStation(spec))
 end
 selectTracks(false)
 selectTracks(true)
end
cargoProfile({level=-3,center={0,42},yaw=33,operation="through",platformLength=80,platformWalkY={-4.01,8.99}},
 {level=1,center={15,7},yaw=90,operation="throughTurnback",platformLength=100,layout={tracks=4,platforms="island",connections=2}},
 {level=0,center={0,0},yaw=180,operation="terminus",platformLength=120,layout={tracks=3,platforms="standard",connections=1}})
local cases=0
for level=0,1 do
 for n=1,6 do
  for style=1,(n==1 and 1 or 2) do
   local island=style==2
   local expected=ys(n,island)
   for connections=1,(n<4 and 1 or n==4 and 2 or 3) do
    for _,operation in ipairs({"through","terminus","throughTurnback"}) do
     local index=cases%5+1
     local length=20*(index+1)
     local spec={level=level,center={7,-9},yaw=({0,90,35,-90})[cases%4+1],operation=operation,platformLength=length,
      layout={tracks=n,connections=connections,platforms=island and "island" or "standard"}}
     checkFixed(spec,expected)
     cargoProfile(copy(spec))
     local r=modular(level,n,island,connections,operation,index)
     for _,edge in ipairs(r.edgeLists) do
      assert(edge.params.type~="mrnickert_ultimate_metro::/station_v2_double.street_template")
     end
     streetAccess(r.subconstructions[1],n,island,length,level==1,operation=="terminus",false,false)
     local stops=inspect(r,n,level,length,connections,operation)
     for i,y in ipairs(expected) do point(stops[i],{length/2,y,level*12}) end
     cases=cases+1
    end
   end
  end
 end
end
print("PASS: "..cases.." profiles per API, native terminals, reachable landings, exact rotated ports, menu and invalid layouts")
end
local ok,err=xpcall(main,debug.traceback)
if not ok then io.stderr:write(tostring(err),"\n");os.exit(1)end

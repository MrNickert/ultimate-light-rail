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

local api=require "mrnickert_ultimate_metro::/station_api_v2.lua"
local profile=require "mrnickert_ultimate_metro::/station_profile.lua"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local out=assert(io.open(arg[1].."/profiles.jsonl","w"))
local function encode(values)
 if type(values)=="number" then return string.format("%.6f",values):gsub("0+$",""):gsub("%.$","") end
 local cells={}
 for i,row in ipairs(values) do cells[i]=encode(row) end
 return "["..table.concat(cells,",").."]"
end
local function export(layer)
 local layout=layer.layout
 local d=api.describeLayout({layer})[1]
 -- Minimal authored shell. Only retain Core's vehicle lanes, never these
 -- artificial walking routes, native code, models or other engine resources.
 local access={nodes={door={88,88,0}},landings={},paths={},entrances={{node="door",streetYaw=45,snap=true}}}
 for i=1,#d.tracks do
  local id="p"..i
  access.landings[id]={level=layer.level,track=i,along=10}
  access.paths[i]={kind="stairs",via={"door",id}}
 end
 local spec={apiVersion=2,layers={layer},models={{id="fixture::/hall.mdl",position={0,0,0},yaw=0}},access=access}
 local built=api.buildFixedStation(spec,{},{})
 local lanes,tracks,platforms,ports,zones={},{},{},{},{}
 for _,lane in ipairs(built.subconstructions[1].laneLists) do
  if lane.transportModes[1]~="PERSON" then
   -- Keep Hermite endpoints and tangents, in station coordinates.
   for i=1,#lane.nodes,2 do
    local a,b=lane.nodes[i],lane.nodes[i+1]
    assert(a[1][3]==d.trackZ and b[1][3]==d.trackZ)
    lanes[#lanes+1]={a[1][1],a[1][2],a[2][1],a[2][2],b[1][1],b[1][2],b[2][1],b[2][2]}
   end
  end
 end
 local bounds
 if layout then
  for i,t in ipairs(d.tracks) do tracks[i]={t.y,t.walkY,t.platform,t.group,t.direction,t.stop[1]} end
  for i,p in ipairs(d.platforms) do platforms[i]={p.minY,p.maxY} end
  local f=d.footprint
  bounds={f[1][1],f[1][2],f[3][1],f[3][2]}
 else
  -- The original two-track contract exposes XYZ points rather than layout
  -- metadata. Its documented outer platform bands define the drawing width.
  assert(layer.level==-1 and #d.tracks==2)
  platforms={{-9,-4},{4,9}}
  local first,last=d.tracks[1].start[1],d.tracks[1].finish[1]
  for i,t in ipairs(d.tracks) do
   local lane=built.subconstructions[1].laneLists[i]
   local direction=lane.forwardOnly and (lane.nodes[1][1][1]<lane.nodes[#lane.nodes][1][1] and 1 or -1) or 0
   tracks[i]={t.stop[2],t.platformStart[2],i,1,direction,t.stop[1]}
  end
  for _,p in ipairs(d.approaches) do
   first,last=math.min(first,p.position[1]),math.max(last,p.position[1])
  end
  bounds={first,platforms[1][1],last,platforms[2][2]}
 end
 for i,p in ipairs(d.approaches) do ports[i]={p.position[1],p.position[2],p.join[1],p.group or 1} end
 for i,z in ipairs(d.switchZones) do
  local a,b=z.start[1],z.finish[1]
  -- Store the approach join first on both sides.
  if math.abs(a)<math.abs(b) then a,b=b,a end
  zones[i]={a,b,z.group or 1}
 end
 local key=table.concat({layer.level,#d.tracks,layout and layout.platforms or "standard",
  layout and layout.connections or 1,layer.operation,layer.platformLength},"/")
 out:write('{"key":"',key,'","z":',encode({d.trackZ,d.platformZ,d.wireZ or d.trackZ+track.WIRE_HEIGHT}),
  ',"bounds":',encode(bounds),
  ',"tracks":',encode(tracks),',"platforms":',encode(platforms),
  ',"ports":',encode(ports),',"zones":',encode(zones),',"lanes":',encode(lanes),'}',"\n")
end
for level=0,1 do
 for tracks=1,6 do
  for _,platforms in ipairs(tracks==1 and {"standard"} or {"standard","island"}) do
   for connections=1,profile.maxConnections(tracks) do
    for _,operation in ipairs({"through","terminus","throughTurnback"}) do
     for length=40,120,20 do
      export({level=level,center={0,0},yaw=0,operation=operation,platformLength=length,
       layout={tracks=tracks,platforms=platforms,connections=connections}})
     end
    end
   end
  end
 end
end
for _,operation in ipairs({"through","terminus","throughTurnback"}) do
 for length=40,120,20 do
  export({level=-1,center={0,0},yaw=0,operation=operation,platformLength=length,platformWalkY={-6.5,6.5}})
 end
end
out:close()
end
local ok,err=xpcall(main,debug.traceback)
if not ok then io.stderr:write(tostring(err),"\n");os.exit(1)end

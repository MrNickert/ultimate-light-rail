local function main()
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

local script=resource("light_rail_station.script.lua")
local variable=require "mrnickert_ultimate_metro::/station_variable_config.lua"
local network=require "mrnickert_ultimate_metro::/station_variable_network.lua"
local menu=resource("station_variable_menu.script.lua")
local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~="table"then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function key(p)return string.format("%.6f:%.6f:%.6f",p[1]+0,p[2]+0,p[3]+0)end
local function graph(lanes,person)
 local g={}
 local function add(a,b)local k=key(a);g[k]=g[k]or {};g[k][key(b)]=true end
 for _,lane in ipairs(lanes)do if (lane.transportModes[1]=="PERSON")==person then
  for i=1,#lane.nodes,2 do
   local a,b=lane.nodes[i][1],lane.nodes[i+1][1]
   add(a,b);if not lane.forwardOnly then add(b,a)end
  end
 end end
 return g
end
local function visited(g,start)
 local seen,queue={},{key(start)}
 while #queue>0 do local p=table.remove(queue);if not seen[p]then seen[p]=true;for q in pairs(g[p]or {})do queue[#queue+1]=q end end end
 return seen
end

local stairs=resource('surface_underpass_stairs.mdl')
for _,lod in ipairs(stairs.lods)do
 local treads=0;local landing=false
 for _,child in ipairs(lod.node.children)do
  if child.name:match('^left_tread_')or child.name:match('^right_tread_')then treads=treads+1 end
  if child.name=='landing'then landing=true end
 end
 assert(treads==38 and landing,'stair geometry disappears in a distant LOD')
end
local function mul(a,b)
 local t={};for col=0,3 do for row=0,3 do local v=0;for k=0,3 do v=v+a[k*4+row+1]*b[col*4+k+1]end;t[col*4+row+1]=v end end;return t
end
-- Export actual composed floor instances for triangle-level ray checks.
local f=assert(io.open(arg[2],'w'))
local p={placement=2,stationType=1,platformLength=3,ulrTrackCount=4,ulrConnectionsFour=1,ulrIsland=1,ulrPlatformAccess=1}
local spec={placement='surface',stationType='through',platformLength=80}
local plan=network.plan(variable.read(p,spec));local r=script.updateFn({},p)
local function emit(kind,t)f:write(kind..'|'..table.concat(t,',')..'\n')end
for _,m in ipairs(r.subconstructions[1].models)do
 if m.id=='mrnickert_ultimate_metro::/platform20.mdl'then
  emit('floor',mul(m.transf,resource('platform20.mdl').lods[1].node.transf))
 elseif m.id=='mrnickert_ultimate_metro::/surface_underpass_infill.mdl'then
  for _,child in ipairs(resource('surface_underpass_infill.mdl').lods[1].node.children)do emit('floor',mul(m.transf,child.transf))end
 elseif m.id=='mrnickert_ultimate_metro::/surface_underpass.mdl'then
  local native=resource('surface_underpass.mdl')
  for lodIndex,lod in ipairs(native.lods)do for _,child in ipairs(lod.node.children)do
   local glass=false;for _,material in ipairs(child.materials or {})do if material:find('transparent',1,true)then glass=true end end
   if child.mesh and not glass then emit('native'..lodIndex..':'..child.mesh,mul(mul(m.transf,lod.node.transf),child.transf))end
  end end
 elseif m.id=='mrnickert_ultimate_metro::/surface_underpass_stairs.mdl'then
  for lodIndex,lod in ipairs(stairs.lods)do for _,child in ipairs(lod.node.children)do
   if child.name:match('tread_')then emit('tread'..lodIndex,mul(m.transf,child.transf))end
  end end
 end
end
for _,platform in ipairs(plan.platforms)do
 for _,x in ipairs({35.125,44.875})do f:write('ray|'..x..','..platform.y..'\n')end
end
f:close()
local count=0
for n=1,6 do for island=1,2 do for _,length in ipairs({1,3,5})do
 local max=n<=3 and 1 or(n==4 and 2 or 3)
 for connections=1,max do
  local p={placement=2,stationType=1,platformLength=length,ulrTrackCount=n,ulrIsland=island,ulrPlatformAccess=2,ulrConnectionsFour=connections,ulrConnectionsSix=connections}
  local L=({40,60,80,100,120})[length];local spec={placement='surface',stationType='through',platformLength=L}
  local opts=variable.read(p,spec)
  if opts then
   local plan=network.plan(opts);local r=script.updateFn({},p)
   local paving=0
   for _,m in ipairs(r.subconstructions[1].models)do if m.id=='mrnickert_ultimate_metro::/elevated_paving.mdl'then
    local t=m.transf;local x0,x1,y0,y1=t[13],t[13]+3*t[1],t[14],t[14]+3*t[6]
    assert(y0>=plan.minY-1e-8 and y1<=plan.maxY+1e-8,'crossing model extends into the snapped street')
    assert(y0>r.snapPoint.transf[14],'crossing lies beyond the road snap plane')
    for _,platform in ipairs(plan.platforms)do assert(math.min(y1,platform.y+2.5)-math.max(y0,platform.y-2.5)<1e-7,'coplanar crossing floor duplicates platform slab')end
    assert(x0>=0 and x1<=L);paving=paving+1
   end end
   assert(paving>0)
   count=count+1
  end
 end
end end end
print('PASS: '..count..' Crossing layouts: actual paving footprints stop at the station boundary and never duplicate platform floors. Complete native underpass meshes exported at every detail level for actual triangle checks; floor-free legacy stair LODs remain validated.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end

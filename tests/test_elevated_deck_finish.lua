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

local finish=resource('elevated_deck_finish.mdl')
local material=resource('elevated_deck_finish.mtl')
assert(finish.collider.params.halfExtents[1]==0 and finish.collider.params.halfExtents[2]==0 and finish.collider.params.halfExtents[3]==0)
assert(material.type=='PHYSICAL_NRML_MAP_OP')
local op=material.params.operation_1.fragmentProperties[1]
assert(op.mode=='WORLD_XY'and op.scale[1]==0.25 and op.scale[2]==0.25)
local previous
if arg[2]then
 local old=assert(loadfile(arg[2]))()
 previous=assert(loadfile('content/station_variable_builder.lua','t',setmetatable({require=function(name)
  if name=='mrnickert_ultimate_metro::/station_variable_structure.lua'then return old end
  return require(name)
 end},{__index=_G})))()
end
local count=0
for _,placement in ipairs({2,3})do for station=1,2 do for tracks=1,6 do for island=1,2 do
 local max=tracks<=3 and 1 or(tracks==4 and 2 or 3)
 for connections=1,max do
  local p={placement=placement,stationType=station,platformLength=3,ulrTrackCount=tracks,ulrIsland=island,ulrConnectionsFour=connections,ulrConnectionsSix=connections}
  local spec={placement=placement==3 and 'elevated'or 'surface',stationType=station==1 and 'through'or 'terminus',platformLength=80,fence=true}
  local opts=variable.read(p,spec)
  if opts then
   local r=script.updateFn({},p);local sub=r.subconstructions[1]
   local bedArea,finishArea,finishes=0,0,0
   local unmodified={}
   for _,m in ipairs(sub.models)do local t=m.transf
    if m.id=='mrnickert_ultimate_metro::/elevated_deck_finish.mdl'then
     assert(placement==3,'Ground must not acquire a deck finish')
     assert(math.abs(t[15]-11.985)<1e-8,'finish must be between structural concrete and tram overlays')
     assert(t[2]==0 and t[5]==0 and t[3]==0 and t[7]==0)
     finishArea=finishArea+6*t[1]*4*t[6];finishes=finishes+1
    else
     unmodified[#unmodified+1]=m
     if m.id=='mrnickert_ultimate_metro::/elevated_concrete.mdl'and math.abs(t[15]-11.96)<1e-8 then bedArea=bedArea+6*t[1]*4*t[6]end
    end
   end
   if placement==3 then assert(finishes>0 and math.abs(bedArea-finishArea)<1e-5,'finish must cover the whole track bed and both switch approaches')else assert(finishes==0)end
   if previous then
    sub.models=unmodified
    assert(equal(r,previous.build(spec,p,opts)),'geometry, lanes, fences, ports, terrain or colliders changed')
   end
   count=count+1
  end
 end
end end end end
print('PASS: '..count..' variable layouts: same world-space material/scale on station and switch decks, exact surface coverage, no Ground changes; removing only finish models restores every original construction field.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end

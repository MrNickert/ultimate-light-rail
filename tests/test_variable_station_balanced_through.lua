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

local cases=0
for _,placement in ipairs({2,3})do for island=1,2 do for length=1,5 do for turnback=1,2 do
 local params={placement=placement,stationType=1,platformLength=length,ulrTrackCount=6,ulrConnectionsSix=2,ulrIsland=island,turnback=turnback}
 local spec={placement=placement==2 and 'surface'or 'elevated',stationType='through',platformLength=({40,60,80,100,120})[length],turnback=turnback==2}
 local opts=variable.read(params,spec);local plan=network.plan(opts)
 assert(#plan.groups==2 and plan.groups[1].first==1 and plan.groups[1].last==3 and plan.groups[2].first==4 and plan.groups[2].last==6,'six-track Through must split 1..3 / 4..6')
 local r=script.updateFn({},params);local sub=r.subconstructions[1];local H=placement==2 and 0 or 12;local L=spec.platformLength
 assert(#r.edgeLists==4 and #sub.station.terminals==6)
 local g=graph(sub.laneLists,false)
 for i,t in ipairs(sub.station.terminals)do
  local group=i<=3 and 1 or 2
  local left=r.edgeLists[2*group-1].edges[2][1];local right=r.edgeLists[2*group].edges[1][1]
  local stop=sub.laneLists[t.vehicleNode[1]+1].nodes[t.vehicleNode[2]+1][1]
  local positive=i==1 or i==4;local both=turnback==2 or i==3 or i==6
  if both or positive then
   assert(visited(g,{left[1],left[2]-2.5,H})[key(stop)],'left inbound cannot reach allocated platform')
   assert(visited(g,stop)[key({right[1],right[2]-2.5,H})],'platform cannot leave on allocated right outbound')
  end
  if both or not positive then
   assert(visited(g,{right[1],right[2]+2.5,H})[key(stop)],'right inbound cannot reach allocated platform')
   assert(visited(g,stop)[key({left[1],left[2]+2.5,H})],'platform cannot leave on allocated left outbound')
  end
  local other=r.edgeLists[group==1 and 3 or 1].edges[2][1]
  assert(not visited(g,{other[1],other[2]-2.5,H})[key(stop)],'three-track groups must not merge through the throat')
 end
 if placement==3 then
  local counts={};for i=1,6 do counts[i]={paving=0,rail=0}end
  for _,m in ipairs(sub.models)do local t=m.transf
   local kind=m.id=='mrnickert_ultimate_metro::/tram_paving.mdl'and 'paving'or(m.id=='mrnickert_ultimate_metro::/tram_ribbon.mdl'and 'rail')
   if kind and t[13]>0.75 and t[13]<L-0.75 then
    assert(t[1]>0 and math.abs(t[2])<1e-8 and math.abs(t[5])<1e-8 and t[6]==1,'all straight-track textures must use the same local axes')
    assert(math.abs(t[15]-(H+(kind=='paving'and 0.0084 or 0.017)))<1e-8,'same layer height on all six platform tracks')
    local owner
    for i,track in ipairs(plan.tracks)do if math.abs(track.y-t[14])<1e-7 then owner=i end end
    assert(owner,'unexpected body rail texture outside a track');counts[owner][kind]=counts[owner][kind]+1
   end
  end
  for i=1,6 do assert(counts[i].paving>0 and counts[i].rail>0);assert(counts[i].paving==counts[1].paving and counts[i].rail==counts[1].rail,'same coverage on each track')end
 end
 cases=cases+1
end end end end
print('PASS: '..cases..' Through layouts: balanced 3+3, both directions, separate connections, Turnback, Surface/Elevated, both platform styles, all lengths; identical Elevated track-surface axes/heights/coverage.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end

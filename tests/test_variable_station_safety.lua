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
local function key(p)return string.format("%.6f:%.6f:%.6f",p[1]+0,p[2]+0,p[3]+0)end
local function duplicateEdges(result)
 local seen,found={},{ }
 for i,lane in ipairs(result.subconstructions[1].laneLists)do for j=1,#lane.nodes,2 do
  local a,b=lane.nodes[j],lane.nodes[j+1]
  local pa,pb,ta,tb=key(a[1]),key(b[1]),key(a[2]),key(b[2])
  if not lane.forwardOnly and pa>pb then pa,pb=pb,pa;ta,tb=key({-b[2][1],-b[2][2],-b[2][3]}),key({-a[2][1],-a[2][2],-a[2][3]})end
  local id=table.concat(lane.transportModes,',')..'|'..pa..'|'..pb..'|'..ta..'|'..tb
  if seen[id]then found[#found+1]={list=i,node=j,prior=seen[id],mode=lane.transportModes[1]}end
  seen[id]=i..':'..j
 end end
 return found
end
local oldAccess=assert(loadfile(arg[2]..'/station_variable_access.lua'))()
local oldStructure=assert(loadfile(arg[2]..'/station_variable_structure.lua'))()
local old=assert(loadfile('content/station_variable_builder.lua','t',setmetatable({require=function(name)
 if name=="mrnickert_ultimate_metro::/station_variable_access.lua"then return oldAccess end
 if name=="mrnickert_ultimate_metro::/station_variable_structure.lua"then return oldStructure end
 return require(name)
end},{__index=_G})))()
for island=1,2 do
 local params={placement=3,stationType=2,platformLength=3,ulrTrackCount=6,ulrConnectionsSix=3,ulrIsland=island}
 local spec={placement='elevated',stationType='terminus',platformLength=80,fence=true}
 local duplicates=duplicateEdges(old.build(spec,params,variable.read(params,spec)))
 assert(#duplicates==(island==1 and 2 or 3),'reproduce the old duplicate landing count')
 if island==1 then assert(duplicates[1].list==32 and duplicates[2].list==34,'match the actual crash log')end
end
local count=0
for _,placement in ipairs({2,3})do for station=1,2 do for tracks=1,6 do for island=1,2 do
 for _,length in ipairs({1,3,5})do
  local max=tracks<=3 and 1 or(tracks==4 and 2 or 3)
  for connection=1,max do
   local params={placement=placement,stationType=station,platformLength=length,ulrTrackCount=tracks,ulrIsland=island,ulrConnectionsFour=connection,ulrConnectionsSix=connection}
   local r=script.updateFn({},params)
   local duplicates=duplicateEdges(r)
   assert(#duplicates==0,'duplicate transport curve: placement='..placement..' type='..station..' tracks='..tracks..' island='..island..' conn='..connection)
   if placement==2 and station==2 and not(tracks==2 and island==1)then
    local L=({40,60,80,100,120})[length]
    assert(r.snapPoint.transf[13]==L+6 and r.subconstructions[1].station.catchmentAreas[1].position[1]==L+5)
    local greatest=-math.huge
    for _,face in ipairs(r.subconstructions[1].terrainAlignmentLists[1].faces)do for _,p in ipairs(face)do greatest=math.max(greatest,p[1])end end
    assert(greatest==L+7,'original terrain setback')
    for _,m in ipairs(r.subconstructions[1].models)do
     if m.id=='mrnickert_ultimate_metro::/elevated_paving.mdl'and m.transf[13]>=L then assert(m.transf[13]+3*m.transf[1]<=L+5+1e-8,'head paving crosses the old street setback')end
    end
   end
   count=count+1
  end
 end
end end end end
print('PASS: crash reproduced at lists 32/34; corrected '..count..' Surface/Elevated layouts have no duplicate transport curves; original five-metre head-plaza and road setback restored.')
end
local ok,message=xpcall(main,debug.traceback)
if not ok then print(message);os.exit(1)end

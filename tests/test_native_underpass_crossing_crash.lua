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

local helper=require 'mrnickert_ultimate_metro::/passenger_underpass_util.lua'
local function personMinimum(result)
 local shortest=math.huge
 for _,lane in ipairs(result.subconstructions[1].laneLists)do if lane.transportModes[1]=='PERSON'then for i=1,#lane.nodes,2 do
  local a,b=lane.nodes[i][1],lane.nodes[i+1][1]
  local d=math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2);shortest=math.min(shortest,d)
 end end end
 return shortest
end
if arg[2]then
 local before=assert(loadfile(arg[2]))()
 local old=assert(loadfile('content/station_variable_builder.lua','t',setmetatable({require=function(name)
  if name=='mrnickert_ultimate_metro::/station_variable_access.lua'then return before end;return require(name)
 end},{__index=_G})))()
 local p={placement=2,stationType=1,platformLength=3,ulrTrackCount=3,ulrIsland=1,ulrPlatformAccess=2}
 local spec={placement='surface',stationType='through',platformLength=80,fence=true}
 local min=personMinimum(old.build(spec,p,variable.read(p,spec)))
 assert(math.abs(min-.05)<1e-8,'reproduce old 5cm pedestrian edge')
end
local count=0
for tracks=1,6 do for island=1,2 do for length=1,5 do for access=1,2 do
 local max=tracks<=3 and 1 or(tracks==4 and 2 or 3)
 for connections=1,max do
  local p={placement=2,stationType=1,platformLength=length,ulrTrackCount=tracks,ulrIsland=island,ulrPlatformAccess=access,ulrConnectionsFour=connections,ulrConnectionsSix=connections}
  local L=({40,60,80,100,120})[length];local spec={placement='surface',stationType='through',platformLength=L}
  local opts=variable.read(p,spec)
  if opts then
   local r=script.updateFn({},p);local sub=r.subconstructions[1];local plan=network.plan(opts)
   if access==2 then
    assert(personMinimum(r)>=.5-1e-8,'crossing contains a connection that may collapse after node merging')
    for _,angle in ipairs({0,math.pi/5,math.pi/2,2.1})do
     local c,s=math.cos(angle),math.sin(angle)
     local function quant(p)return string.format('%d:%d:%d',math.floor((12738.6+c*p[1]-s*p[2])*10+.5),math.floor((-8517.2+s*p[1]+c*p[2])*10+.5),math.floor(p[3]*10+.5))end
     for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]=='PERSON'then for i=1,#lane.nodes,2 do
      assert(quant(lane.nodes[i][1])~=quant(lane.nodes[i+1][1]),'pedestrian edge collapses in conservative 0.1m quantisation under rotation')
     end end end
    end
   else
    local native=helper(L).models[1];local modules=0
    for _,m in ipairs(sub.models)do
     assert(m.id~='mrnickert_ultimate_metro::/surface_underpass_stairs.mdl'and m.id~='mrnickert_ultimate_metro::/surface_underpass_infill.mdl','variable station still uses reconstructed stairs')
     if m.id==native.id then
      modules=modules+1
      for k=1,16 do if k~=14 then
       local expected=native.transf[k]
       assert(m.transf[k]==expected,'native platform underpass transform differs')
      end end
      local x0,x1,y0,y1=m.transf[13],m.transf[13]+40*m.transf[1],m.transf[14]-2.5,m.transf[14]+2.5
      for _,floor in ipairs(sub.models)do if floor.id=='mrnickert_ultimate_metro::/platform20.mdl'then local t=floor.transf
       assert(math.min(x1,t[13]+20*t[1])-math.max(x0,t[13])<1e-7 or math.min(y1,t[14]+2.5*t[6])-math.max(y0,t[14]-2.5*t[6])<1e-7,'extra platform floor covers complete native underpass')
      end end
     end
    end
    local countPlatforms=#plan.platforms
    assert(modules==countPlatforms,'missing complete native module')
    local metros=0
    for _,m in ipairs(sub.models)do
     assert(m.id~='::/stations/street/underground_station/models/underground_station_surface.mdl','Old entrance overlaps Compact')
     if m.id=='mrnickert_ultimate_metro::/entrance_compact.mdl'then
      metros=metros+1;assert(m.transf[1]==1 and m.transf[6]==1 and m.transf[11]==1,'Compact must retain authored scale')
      local y=plan.minY-24.5
      assert(m.transf[13]==L/2 and m.transf[14]==y+16 and m.transf[15]==0,'Compact misplaced')
      assert(r.snapPoint.transf[13]==L/2 and r.snapPoint.transf[14]==y+8,'Snap frontage moved')
      local seen=visited(graph(sub.laneLists,true),{L/2,y+9,0})
      for _,point in ipairs({{L/2,y+11,0},{L/2,y+20,-3.75},{L/2-8.5,y,-12},{L/2+8.5,y,-12}})do
       assert(seen[key(point)],'Compact opening/connection missing')
      end
     end
    end
    assert(metros==(plan.platforms[1].y>plan.tracks[1].y and 1 or 0),'missing or unwanted metro entrance')
   end
   count=count+1
  end
 end
end end end end
print('PASS: '..count..' Ground layouts: unchanged native platform underpasses, Compact frontage and underground exits, clear crossings; conservative pedestrian connection checks retained.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end

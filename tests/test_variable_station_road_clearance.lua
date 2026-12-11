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

local env={};assert(loadfile(arg[2],'t',env))();local box=env.data().collider
local function envelope(m)
 local t,c,h=m.transf,box.transf,box.params.halfExtents
 local x0,x1,y0,y1=math.huge,-math.huge,math.huge,-math.huge
 for _,x in ipairs({-h[1],h[1]})do for _,y in ipairs({-h[2],h[2]})do for _,z in ipairs({-h[3],h[3]})do
  local a=c[1]*x+c[5]*y+c[9]*z+c[13];local b=c[2]*x+c[6]*y+c[10]*z+c[14];local d=c[3]*x+c[7]*y+c[11]*z+c[15]
  local wx=t[1]*a+t[5]*b+t[9]*d+t[13];local wy=t[2]*a+t[6]*b+t[10]*d+t[14]
  x0=math.min(x0,wx);x1=math.max(x1,wx);y0=math.min(y0,wy);y1=math.max(y1,wy)
 end end end
 return x0,x1,y0,y1
end
-- Prove the previous station-wide mast box crossed the actual snap plane.
local old={transf={1,0,0,0,0,44.8/3.13368,0,0,0,0,1,0,4,-22.8,0.25,1}}
local _,_,oldMin=envelope(old);assert(oldMin < -23,'old six-track mast must reproduce road-plane intrusion')
local count=0
for tracks=1,6 do for island=1,2 do for station=1,2 do for length=1,5 do
 local max=tracks<=3 and 1 or(tracks==4 and 2 or 3)
 for connections=1,max do
  local params={placement=2,stationType=station,platformLength=length,ulrTrackCount=tracks,ulrIsland=island,ulrConnectionsFour=connections,ulrConnectionsSix=connections}
  local spec={placement='surface',stationType=station==1 and 'through'or 'terminus',platformLength=({40,60,80,100,120})[length]}
  if variable.read(params,spec)then
   local r=script.updateFn({},params);local L=spec.platformLength
   for _,m in ipairs(r.subconstructions[1].models)do if m.id=='::/assets/streets/tram_pole_crossbar.mdl'then
    local x0,x1,y0=envelope(m)
    assert(m.transf[11]==1 and math.abs(m.transf[6])<=4/3.13368+1e-8,'native height; bounded four-metre arms')
    if station==1 then
     assert(y0>=r.snapPoint.transf[14]+1-1e-8,'mast collider must remain behind the platform edge')
     assert(x1<=L/2-10 or x0>=L/2+10,'mast footing must not stand in a stair opening')
    else assert(x1<=L and r.snapPoint.transf[13]==L+6,'mast and original head-road clearance')end
   end end
   if station==2 then
    local head=false
    for _,f in ipairs(r.subconstructions[1].groundFaces)do
     local max=-math.huge;for _,p in ipairs(f.face)do max=math.max(max,p[1])end
     if f.modes[1].key=='::/infrastructure/street/shared/street_fill.gtex'then assert(max<=L,'street-fill bed must stop at platform end')
     elseif max==L+7 then head=true end
    end
    assert(head,'same head-apron material and footprint as the legacy station')
   end
   count=count+1
  end
 end
end end end end
print('PASS: '..count..' new Ground layouts: native mast collider stays behind the street-facing edge; Terminus retains the legacy head apron and snap frame.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then error(message,0)end

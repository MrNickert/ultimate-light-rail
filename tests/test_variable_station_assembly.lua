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

local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function beds(sub,H)
 local result={}
 for _,m in ipairs(sub.models)do local t=m.transf
  if m.id=='mrnickert_ultimate_metro::/elevated_concrete.mdl'and math.abs(t[15]-(H-0.04))<1e-8 then
   assert(t[2]==0 and t[5]==0 and t[3]==0,'foundation must be fused, not intersecting curved ribbons')
   result[#result+1]={t[13],t[13]+6*t[1],t[14],t[14]+4*t[6]}
  end
 end
 return result
end
local function contains(rect,x,y)
 return x>=rect[1]-1e-7 and x<=rect[2]+1e-7 and y>=rect[3]-1e-7 and y<=rect[4]+1e-7
end
local function covered(rs,x,y)
 for _,r in ipairs(rs)do if contains(r,x,y)then return true end end;return false
end
local function platformAt(plan,y)
 for _,p in ipairs(plan.platforms)do if y>p.y-2.5-1e-6 and y<p.y+2.5+1e-6 then return true end end
 return false
end
local function inspect(r,plan,L)
 local sub=r.subconstructions[1];local rs=beds(sub,12)
 -- No two top faces at the rail-bed level may cover the same area.
 for i,a in ipairs(rs)do for j=i+1,#rs do local b=rs[j]
  assert(math.min(a[2],b[2])-math.max(a[1],b[1])<1e-7 or math.min(a[4],b[4])-math.max(a[3],b[3])<1e-7,'coplanar bed faces overlap')
 end end
 for x=0.25,L,3 do for y=plan.minY+0.125,plan.maxY,0.25 do
  if not platformAt(plan,y)then assert(covered(rs,x,y),'open gap between the station tracks')end
 end end
 -- Sample actual operational curves and both rail centres in the throat.
 for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]~='PERSON'then
  for i=1,#lane.nodes,2 do local a,b=lane.nodes[i],lane.nodes[i+1]
   for step=1,7 do
    local t=step/8;local t2,t3=t*t,t*t*t;local p={}
    for k=1,2 do p[k]=(2*t3-3*t2+1)*a[1][k]+(t3-2*t2+t)*a[2][k]+(-2*t3+3*t2)*b[1][k]+(t3-t2)*b[2][k]end
    if p[1]<-1e-6 or p[1]>L+1e-6 then
     for _,dy in ipairs({-0.72,0,0.72})do assert(covered(rs,p[1],p[2]+dy),'tram rail has no bridge deck below it')end
    end
   end
  end
 end end
 local poleCount=0
 for _,m in ipairs(sub.models)do
  local t=m.transf
  assert(m.id~='::/assets/streets/tram_pole_crossbar.mdl','do not stretch combined mast geometry across the station')
  if m.id=='::/assets/streets/tram_pole.mdl'then
   assert(t[1]==1 and t[6]==1 and t[11]==1,'native pole thickness and height')
   assert(t[14]<plan.minY or t[14]>plan.maxY,'mast shaft stays outside platform roofs')
   poleCount=poleCount+1
  end
  if m.id=='mrnickert_ultimate_metro::/elevated_concrete.mdl'and math.abs(t[11]-(12-1.6)/2.4)<1e-8 then
   local x,y=t[13]+0.75,t[14]+0.75
   assert(x>-plan.approach and x<(plan.config.terminus and L or L+plan.approach),'piers belong to the internal deck, not native bridge ports')
   if x<0 or x>L then assert(covered(rs,x,y),'approach pier stands outside its deck')end
  end
 end
 assert(poleCount==2*math.ceil((L-5)/20),'two slim masts at each catenary row')
 -- Foundation must not close a real stair shaft; evaluate the exact hole centre.
 for _,p in ipairs(plan.platforms)do assert(not covered(rs,L/2,p.y),'deck closes the stair shaft')end
end
-- The preserved original fixture reproduces the bad concrete ribbons and fat poles.
local originalStructure=assert(loadfile('tests/fixtures/variable-station-before-safety/station_variable_structure.lua'))()
local previous=assert(loadfile('content/station_variable_builder.lua','t',setmetatable({require=function(name)
 if name=='mrnickert_ultimate_metro::/station_variable_structure.lua'then return originalStructure end
 return require(name)
end},{__index=_G})))()
local params={placement=3,stationType=2,platformLength=3,ulrTrackCount=6,ulrConnectionsSix=3,ulrIsland=1}
local spec={placement='elevated',stationType='terminus',platformLength=80,fence=true}
local options=variable.read(params,spec);local plan=network.plan(options)
assert(not pcall(inspect,previous.build(spec,params,options),plan,80),'old visual layout must fail')
local count=0
for n=1,6 do for island=1,2 do for station=1,2 do for length=1,5 do
 local max=n<=3 and 1 or(n==4 and 2 or 3)
 for connections=1,max do
  local params={placement=3,stationType=station,platformLength=length,ulrTrackCount=n,ulrIsland=island,ulrConnectionsFour=connections,ulrConnectionsSix=connections}
  local spec={placement='elevated',stationType=station==1 and 'through'or 'terminus',platformLength=({40,60,80,100,120})[length],fence=true}
  local options=variable.read(params,spec)
  if options then
   local r=script.updateFn({},params);local plan=network.plan(options)
   inspect(r,plan,spec.platformLength)
   local before=previous.build(spec,params,options)
   assert(equal(r.edgeLists,before.edgeLists),'tram ports changed')
   assert(equal(r.subconstructions[1].laneLists,before.subconstructions[1].laneLists),'operational/passenger geometry changed')
   assert(equal(r.subconstructions[1].station,before.subconstructions[1].station),'terminal references changed')
   assert(equal(r.snapPoint,before.snapPoint),'elevated snap frame changed')
   count=count+1
  end
 end
end end end end
local ground=0
for n=1,6 do for island=1,2 do
 local p={placement=2,stationType=2,platformLength=3,ulrTrackCount=n,ulrIsland=island}
 local spec={placement='surface',stationType='terminus',platformLength=80}
 if variable.read(p,spec)then
  local r=script.updateFn({},p);local sub=r.subconstructions[1]
  local head,public=false,false
  for _,m in ipairs(sub.models)do if m.id=='mrnickert_ultimate_metro::/surface_platform.mdl'then
   local t=m.transf;assert(t[13]==82.5 and t[5]==-1 and t[1]==0 and math.abs(t[11]-0.25/1.1)<1e-8,'same native physical head model')
   head=true
  end end
  for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]=='PERSON'and lane.linkable and lane.nodes[#lane.nodes][1][1]==85 then
   assert(lane.nodes[1][1][1]==81.5 and lane.nodes[#lane.nodes][1][1]==85,'same native inside-to-public-end head lane')
   public=true
  end end
  assert(head and public);ground=ground+1
 end
end end
print('PASS: '..count..' Elevated assemblies: continuous non-overlapping bed, gauge coverage, open stairs, native-size masts and supported piers; exact routes/terminals/ports/snapping preserved. '..ground..' Ground Terminus heads use native physical geometry and public-end convention.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end

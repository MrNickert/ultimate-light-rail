local streetAccess=assert(loadfile('tests/station_street_access.lua'))()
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
local function check(params)
 local original={};for k,v in pairs(params)do original[k]=v end
 local r=script.updateFn({},params)
 assert(equal(params,original),'caller settings must never be mutated')
 local L=({40,60,80,100,120})[params.platformLength or 3]
 local spec={placement=params.placement==3 and "elevated"or "surface",stationType=params.stationType==1 and "through"or "terminus",platformLength=L,
  turnback=params.stationType==1 and params.turnback==2,fence=params.fence~=1}
 local options=variable.read(params,spec)
 local plan=options and network.plan(options)
 local sub=r.subconstructions[1]
 local n=params.ulrTrackCount or 2
 assert(#sub.station.terminals==n)
 local connections=options and options.connections or 1
 assert(#r.edgeLists==connections*(params.stationType==1 and 2 or 1))
 local H=params.placement==3 and 12 or 0
 local factor=H>0 and 1.2 or 1
 assert(r.cost==(params.stationType==1 and 180000 or 120000)*n/2*factor,'variable construction cost follows existing core rates')
 assert(r.maintenanceCost==20000*n/2*factor,'variable upkeep follows existing core rates')
 for _,edge in ipairs(r.edgeLists)do
  assert(edge.maxNodeSnapAngle==0 and #edge.freeNodes==1 and #edge.snapNodes==1)
  for _,node in ipairs(edge.edges)do assert(node[1][3]==H)end
  if H>0 then assert(edge.edgeType=="BRIDGE"and edge.edgeTypeName=="::/infrastructure/bridge/concrete.bridge")end
 end
 if H==0 and params.stationType==2 then
  assert(r.snapPoint.transf[1]==0 and r.snapPoint.transf[2]==1 and r.snapPoint.transf[13]==L+6 and r.snapPoint.transf[14]==0)
 elseif H==0 then assert(r.snapPoint.transf[1]==1 and r.snapPoint.transf[13]==L/2)
 elseif params.ulrStreetAlignment==2 then
  assert(r.snapPoint.transf[1]==0 and r.snapPoint.transf[2]==-1 and r.snapPoint.transf[13]==L/2-11.5)
 else assert(r.snapPoint.transf[1]==1 and r.snapPoint.transf[13]==L/2)end
 assert(not r.snapPoint.transportModes and r.snapPoint.snapToBaseEdgeTypes[1]=="STREET")
 streetAccess(sub,n,params.ulrIsland==2,L,H>0,params.stationType==2,(H>0 and params.ulrStreetAlignment or params.ulrPlatformAccess)==2,not options,true)
 local walking=graph(sub.laneLists,true)
 local entries={}
 for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]=="PERSON"and lane.linkable then entries[#entries+1]=visited(walking,lane.nodes[1][1])end end
 assert(#entries>0)
 local drive=plan and graph(sub.laneLists,false)
 local decks,roofs=0,0
 for i,terminal in ipairs(sub.station.terminals)do
  assert(terminal.capacity==L/20*35)
  local rail=sub.laneLists[terminal.vehicleNode[1]+1]
  local stop=rail.nodes[terminal.vehicleNode[2]+1][1]
  assert(stop[1]==L/2 and stop[3]==H)
  if not rail.forwardOnly then
   local a,b=rail.nodes[1][1],rail.nodes[#rail.nodes][1]
   local tangent={b[1]-a[1],b[2]-a[2]}
   local ref=terminal.personNodes[1]
   local platform=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
   assert(tangent[1]*(platform[2]-stop[2])-tangent[2]*(platform[1]-stop[1])<0,
    "bidirectional boarding lane must follow its assigned platform side, including islands and odd tracks")
  end
  for _,ref in ipairs(terminal.personNodes)do
   local p=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
   assert(math.abs(p[3]-H-0.25)<1e-6)
   for _,seen in ipairs(entries)do assert(seen[key(p)],"street entry cannot reach boarding node")end
  end
  if plan then
   assert(rail.speedLimit==80)
   local t=plan.tracks[i]
   local g=plan.groups[t.group]
   if options.oneWay then assert(visited(drive,{0,0,H})[key(stop)]and visited(drive,stop)[key({L,0,H})])
   else
    local leftIn,leftOut={-plan.approach,g.y-2.5,H},{-plan.approach,g.y+2.5,H}
    if options.terminus then
     assert(visited(drive,leftIn)[key(stop)]and visited(drive,stop)[key(leftOut)],"Terminus terminal must have an inbound and return route")
    else
     local rightIn,rightOut={L+plan.approach,g.y+2.5,H},{L+plan.approach,g.y-2.5,H}
     if t.direction>=0 then assert(visited(drive,leftIn)[key(stop)]and visited(drive,stop)[key(rightOut)])end
     if t.direction<=0 then assert(visited(drive,rightIn)[key(stop)]and visited(drive,stop)[key(leftOut)])end
    end
   end
   for _,ref in ipairs(terminal.personEdges)do
    local lane=sub.laneLists[ref[1]+1]
    local a,b=lane.nodes[ref[2]*2+1][1],lane.nodes[ref[2]*2+2][1]
    assert((b[1]-a[1])*(stop[2]-(a[2]+b[2])/2)>0,"waiting faces the correct track")
   end
  end
 end
 for _,model in ipairs(sub.models)do
  for _,v in ipairs(model.transf)do assert(v==v and math.abs(v)<math.huge)end
  if plan and model.id=="mrnickert_ultimate_metro::/platform20.mdl"then
   decks=decks+1
   local t=model.transf
   local x0,x1,y0,y1=t[13],t[13]+20*t[1],t[14]-2.5*t[6],t[14]+2.5*t[6]
   assert(x0>=-1e-8 and x1<=L+1e-8)
   if H>0 or(params.stationType==1 and params.ulrPlatformAccess~=2)then
    local half=H>0 and 9 or 10
    local width=H>0 and 1.2 or 1.6
    for _,p in ipairs(plan.platforms)do
     assert(not(x0<L/2+half-1e-8 and x1>L/2-half+1e-8 and y0<p.y+width-1e-8 and y1>p.y-width+1e-8),"platform model must not cover a stair opening")
    end
   end
  elseif plan and model.id=="mrnickert_ultimate_metro::/surface_underpass.mdl"then
   -- The complete native module owns a full 40m platform floor, including
   -- stairs. A 40m station legitimately has no separate platform20 pieces.
   decks=decks+1
  elseif plan and model.id=="mrnickert_ultimate_metro::/platform_roof20.mdl"then roofs=roofs+1
  elseif plan and model.id=="::/assets/streets/tram_pole_crossbar.mdl"then
   -- Native arm centre independently measured from the installed mesh.
   local underside=5.174019336700439
   assert(math.abs(model.transf[15]+underside*model.transf[11]-(H+4.82+.35))<1e-6,"mast underside must touch native hanger top")
  end
 end
 if plan then
  assert(decks>0)
  if H>0 then assert(roofs==#plan.platforms*L/20)end
 end
 cases=cases+1
end
for _,placement in ipairs({2,3})do for _,stationType in ipairs({1,2})do
 for n=1,6 do for island=1,2 do for length=1,5 do
  local max=n<=3 and 1 or(n==4 and 2 or 3)
  for connection=1,max do check({placement=placement,stationType=stationType,platformLength=length,
   ulrTrackCount=n,ulrIsland=island,ulrConnectionsFour=connection,ulrConnectionsSix=connection,seed=13})end
 end end end
end end
for _,placement in ipairs({2,3})do for n=1,6 do for island=1,2 do
 for _,mode in ipairs({1,2})do
  check({placement=placement,stationType=1,platformLength=3,ulrTrackCount=n,ulrIsland=island,ulrConnectionsFour=2,ulrConnectionsSix=3,
   turnback=2,ulrPlatformAccess=mode,ulrStreetAlignment=mode,fence=1})
 end
end end end
local upgraded=resource("configurable_light_rail_station.con.lua")
local legacy=resource("light_rail_station.con.lua")
assert(#legacy.params==9 and #upgraded.params==17)
assert(loadfile('tests/station_split_terrain.lua'))()(resource,equal)
assert(loadfile('tests/station_third_rail.lua'))()(resource,equal)
assert(loadfile('tests/station_glass_hall.lua'))()(resource,network,equal)
for placement=1,3 do for n=1,6 do
 local params={placement=placement,ulrTrackCount=n}
 local visible=0
 for _,param in ipairs(upgraded.params)do if param.key:match("^ulrTrack")or param.key:match("^ulrConnection")or param.key=="ulrIsland"then
  local fn=assert(param.checkEnabledScript.fileName:match('@(.+)$'))
  local state=menu[fn]({},params)
  if state~="Hidden"then visible=visible+1 end
 end end
 assert(visible==(placement==1 and 0 or(n==1 and 2 or 3)),"only the three intended layout controls may be visible")
end end
_=function(key)return key end
local catalog=assert(loadfile('content/gui/catalog.lua'))()
local old={resName="mrnickert_ultimate_metro::/light_rail_station.con",params=legacy.params}
local new={resName="mrnickert_ultimate_metro::/configurable_light_rail_station.con",params=upgraded.params}
local external={resName="author::/station.con",params=upgraded.params}
local menus={LIGHT_RAIL={{{category="ulr_stations"},{old,new,external}}}}
local injected=catalog.inject(menus)
local list=injected.LIGHT_RAIL[1][2]
assert(#list==2 and list[1].resName==new.resName and list[2].resName==external.resName)
assert(#old.params==9 and new.params==upgraded.params)
local function checkDefaults(entries)
 assert(#entries==2 and entries[1].params~=upgraded.params and entries[2].params==upgraded.params)
 assert(#entries[1].params==#upgraded.params)
 for i,row in ipairs(upgraded.params)do
  local copy=entries[1].params[i]
  if row.key=="ulrHall" or row.key=="ulrCanopy"then
   assert(copy~=row and copy.defaultIndex==2 and row.defaultIndex==1)
   for k,v in pairs(row)do assert(k=="defaultIndex" or copy[k]==v)end
  else assert(copy==row)end
 end
end
checkDefaults(list)
checkDefaults(catalog.inject(injected).LIGHT_RAIL[1][2])
for _,placement in ipairs({1,2,3})do
 local original={placement=placement,stationType=1,platformLength=3}
 local selected={placement=placement,stationType=1,platformLength=3,ulrTrackCount=2,ulrIsland=1,ulrConnectionFixed=1}
 assert(equal(script.updateFn({},original),script.updateFn({},selected)),"explicit default matches existing saved configurations")
 if placement==1 then
  selected.ulrTrackCount=6;selected.ulrIsland=2;selected.ulrConnectionsSix=3
  assert(equal(script.updateFn({},original),script.updateFn({},selected)),"surface/elevated layout settings must not affect underground")
 end
end
print("PASS: "..cases.." surface/elevated layouts: lengths, connections, Turnback, access/orientation, head/side snapping, native bridge ports, reachable terminals, facing, real stair holes, canopy coverage, mast clearance, defaults and original parameter tables.")
print("PASS: exactly three new visible layout controls, hidden underground settings, legacy resource preserved, new catalogue preference/idempotence, external stations retained.")
end
local ok,message=xpcall(main,debug.traceback)
if not ok then print(message);os.exit(1)end

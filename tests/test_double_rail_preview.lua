_=function(key)return key end
local core="mrnickert_ultimate_metro::/"
local cache={}
local original=require
require=function(name)
 if name:sub(1,#core)~=core then return original(name)end
 if not cache[name]then cache[name]=assert(loadfile("content/"..name:sub(#core+1)))()end
 return cache[name]
end
local function resource(path)assert(loadfile("content/"..path))()return data()end
local function equal(a,b,path)
 path=path or "result"
 assert(type(a)==type(b),path.." type")
 if type(a)~="table"then assert(a==b,path.." value")return end
 for k,v in pairs(a)do equal(v,b[k],path.."."..tostring(k))end
 for k in pairs(b)do assert(a[k]~=nil,path.." unexpected field")end
end
-- Accepted single-track output remains exact after extracting shared factories.
local baseline=assert(arg[1])
for _,name in ipairs({"ulr_light_rail.street_template.lua","ulr_light_rail.street.lua"})do
 assert(loadfile(baseline.."/content/"..name))()
 local before=data()
 equal(resource(name),before,"accepted "..name)
end
local profile=resource("ulr_double_rail_test.street_template.lua")
assert(profile.roadType=="TRACK"and #profile.laneConfigs==1 and profile.trackDistance==6)
equal(profile.laneConfigs,resource("ulr_light_rail.street_template.lua").laneConfigs)
assert(#profile.defaultEdgeDecorations==0 and #profile.menuCategory.categories==0)
local style=resource("ulr_double_rail_test.street.lua")
assert(style.catenary.catenaryBase==5.2)
for _,key in ipairs({"catenaryPoleModel","catenaryMultiPoleModel","catenaryMultiInnerPoleModel","catenaryMultiGirderModel"})do
 assert(style.catenary[key]==core.."ulr_rail_empty.mdl")
end
local descriptor=resource("ulr_double_rail_test.con.lua")
assert(#descriptor.params==2 and descriptor.params[1].defaultIndex==2)
assert(descriptor.params[2].key=="ulrDoubleConnection" and descriptor.params[2].defaultIndex==1)
assert(descriptor.menuCategory.categories[1].category=="ulr_stations")
assert(descriptor.updateScript.fileName==core.."ulr_double_rail_test.script@updateFn")
local build=require(core.."ulr_double_rail_test.lua")
for _,L in ipairs({40,80,120,160,240})do
 local params={ulrDoubleLength=L}
 local r=build(params)
 assert(params.ulrDoubleLength==L and #r.edgeLists==2 and #r.subconstructions==1)
 local sub=r.subconstructions[1]
 assert(not sub.station and not sub.laneLists)
 for i,e in ipairs(r.edgeLists)do
  assert(e.type=="TRACK" and e.params.type==core.."ulr_double_rail_test.street_template")
  equal(e.freeNodes,{0,1});equal(e.snapNodes,{0,1})
  assert(#e.edges==2 and e.edges[1][1][1]==-L/2 and e.edges[2][1][1]==L/2)
  assert(e.edges[1][1][2]==(i==1 and -3 or 3))
  equal(e.edges[1][2],{L,0,0});equal(e.edges[2][2],{L,0,0})
 end
 local panels,outerPoles,spans=0,0,0
 for _,m in ipairs(sub.models)do
  local t=m.transf;assert(#t==16)
  if m.id==core.."lightrail_fence.mdl"then
   assert(math.abs(t[14])==6.15,"no interior fence panels")
   panels=panels+1
  elseif m.id=="::/assets/streets/tram_pole_crossbar.mdl"then
   assert(math.abs(t[14])==6 and t[11]==1 and t[15]==0)
   local armEnd=t[14]+t[6]*3.13368
   assert(math.abs(math.abs(armEnd)-3)<.14)
   outerPoles=outerPoles+1
  elseif m.id=="::/infrastructure/track/shared/single_rail.mdl"then
   assert(t[6]==0 and t[2]*4==12 and math.abs(t[15]+.53*t[11]-5.2)<1e-8)
   spans=spans+1
  else error("Unexpected decoration "..m.id)end
 end
 assert(panels==2*math.ceil(L/1.6))
 assert(spans==math.ceil(L/24)+1 and outerPoles==spans*2)
 equal(build(params),r,"stable combined preview")
end
equal(build({ulrDoubleLength=-1}),build({ulrDoubleLength=80}),"invalid length fallback")
for _,L in ipairs({40,80,120,160,240})do
 local r=build({ulrDoubleLength=L,ulrDoubleConnection=2})
 assert(#r.edgeLists==4)
 local a,b,left,right=table.unpack(r.edgeLists)
 for _,e in ipairs({a,b})do
  assert(e.type=="TRACK"and #e.edges==6 and #e.snapNodes==0)
  equal(e.freeNodes,{0,1,2,3,4,5})
 end
 -- Exactly one shared coordinate per end; the engine must resolve the mixed
 -- STREET/TRACK base-node junction and its lane mapping in the in-game test.
 equal(a.edges[1][1],b.edges[1][1]);equal(a.edges[6][1],b.edges[6][1])
 equal(a.edges[1][1],left.edges[2][1]);equal(a.edges[6][1],right.edges[1][1])
 for _,e in ipairs({left,right})do
  assert(e.type=="STREET"and e.params.tramTrackType=="ELECTRIC")
  assert(e.params.type==core.."lightrail_fenced.street_template")
  equal(e.freeNodes,{0,1})
 end
 equal(left.snapNodes,{0});equal(right.snapNodes,{1})
 assert(a.edges[1][2][2]~=b.edges[1][2][2])
 -- Body visuals are unchanged; only the network and approach terrain differ.
 equal(r.subconstructions[1].models,build({ulrDoubleLength=L}).subconstructions[1].models)
end
local catalog=assert(loadfile("content/gui/catalog.lua"))()
local function def(name,action)return {resName=core..name,action=action}end
local a=def("lightrail_fenced.street_template","ACTION_STREET_BUILDER_UPGRADER")
local b=def("ulr_light_rail.street_template","ACTION_TRACK_BUILDER_UPGRADER")
local c=def("ulr_double_rail_test.con","ACTION_CONSTRUCTION_BUILDER")
local menus={ROAD={{{category="ulr_all"},{c,a,b}}}}
catalog.inject(menus);catalog.inject(menus)
local items=menus.LIGHT_RAIL[1][2]
assert(#items==3 and items[1].resName==a.resName and items[2].resName==b.resName and items[3].resName==c.resName)
assert(items[3].action==c.action)
print("PASS: accepted single rail unchanged; 5 combined straight double-track previews; independent free/snappable native edges; outside-only fences; shared supports at 5.20m; stable output and catalogue")

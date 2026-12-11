-- Engine-shaped API mock: meaningful planner/lifecycle tests, not C++ validation.
_=function(k)return k end
local core="mrnickert_ultimate_metro::/"
local modules={};local oldRequire=require
require=function(name)
 if name:sub(1,#core)~=core then return oldRequire(name)end
 if not modules[name]then modules[name]=assert(loadfile("content/"..name:sub(#core+1)))()end
 return modules[name]
end
local function deep(t)if type(t)~="table"then return t end;local o={};for k,v in pairs(t)do o[k]=deep(v)end;return o end
local function equal(a,b,path)
 path=path or"root";assert(type(a)==type(b),path.." type")
 if type(a)~="table"then assert(a==b,path.." value");return end
 for k,v in pairs(a)do equal(v,b[k],path.."."..tostring(k))end
 for k in pairs(b)do assert(a[k]~=nil,path.." extra key")end
end
local function struct()
 local values={comp={laneConnections={}}}
 return setmetatable({},{__index=values,__newindex=function(_,k,v)values[k]=k=="comp"and deep(v)or v end})
end
local world={};local calls={};local obstacle=false;local deferred
local function vec(x,y,z)return{x=x,y=y,z=z or 0}end
local template={streetStyle=core.."ulr_light_rail.street",trackDistance=6,laneConfigs={{forward=true,width=6,height=.014,offset=0,speed=100/3.6,transportModes={"TRAIN","ELECTRIC_TRAIN","TRAM_TRACK","ELECTRIC_TRAM_TRACK"}}},defaultEdgeDecorations={{core.."lightrail_fence.edge",false},{core.."lightrail_fence.edge",true}}}
local subscriptions={};local guiEvents={}
api={type={enum={RoadType={TRACK=1,STREET=0},ScriptParamType={Button=1,Slider=2},ScriptParamLocation={Toolbar=1}},ComponentType={BASE_NODE="node",BASE_EDGE="edge"},
 Vec3f={new=vec},Vec2f={new=vec},SegmentAndEntity={new=struct},NodeAndEntity={new=struct},BaseNodeLaneConnectionAndEntity={new=struct},
 SimpleProposal={new=function()return{streetProposal={edgesToAdd={},nodesToAdd={}}}end},Context={new=function()return{}end}},
 res={streetTemplateRep={find=function(n)return n end,get=function()return template end},edgeDecorationRep={find=function(n)return n end}},
 engine={getComponent=function(id,kind)return world[id]and world[id][kind]end,system={streetSystem={getNodeSegments=function(id)return world[id]and world[id].segments or{}end}},util={getPlayer=function()return 1 end,
 octree={findEntitiesInCircle=function(p,r,kind)local out={};for id,t in pairs(world)do if t[kind]then local q=t[kind].position;if q and(q.x-p.x)^2+(q.y-p.y)^2<=r*r then out[#out+1]=id end end end;return out end},
 proposal={makeProposalData=function(p,ctx)
  calls[#calls+1]={proposal=p,context=ctx}
  return{errorState={critical=obstacle,messages=obstacle and{"Collision"}or{}},collisionInfo={collisionEntities=obstacle and{{entity=99}}or{}}}
 end}}},
 gui={fireGuiScriptEvent=function(id,name,p)guiEvents[#guiEvents+1]={id=id,name=name,param=p}end},
 cmd={makeWorldBuildProposalCmd=function(p,c)return{kind="build",proposal=p,context=c}end,
 makeScriptingSendEventCmd=function(...)return{kind="notification",args={...}}end,
 sendCommand=function(c,fn)calls[#calls+1]=c;if c.kind=="build"then deferred=fn end end}}
local P=require(core.."gui/ulr_builder/planner.lua")
local G=require(core.."gui/ulr_builder/geometry.lua")
local function raw(curves)
 local r={addedNodes={},addedSegments={},removedSegments={},removedNodes={},nodeConfigsToAdd={},nodeConfigsToRemove={}}
 for i,e in ipairs(curves)do
  local a,b=-100-i,-101-i
  if i==1 then r.addedNodes[#r.addedNodes+1]={entity=a,comp={position=e.p0}}end
  r.addedNodes[#r.addedNodes+1]={entity=b,comp={position=e.p1}}
  r.addedSegments[#r.addedSegments+1]={entity=-i,comp={roadType=1,roadTemplate=P.RAIL,node0=a,node1=b,position0=e.p0,position1=e.p1,tangent0=e.t0,tangent1=e.t1,type=0,typeIndex=0}}
 end
 return r
end
local straight={p0=vec(0,0),p1=vec(100,0),t0=vec(100,0),t1=vec(100,0)}
local input=raw({straight});local saved=deep(input)
local s=P.snapshot(input);local plan=P.plan(s);equal(input,saved,"live proposal never modified")
assert(#plan.edges==1 and plan.edges[1].e.p0.y==-6 and plan.edges[1].e.p1.y==-6)
local good,_,both=P.validate(plan,true);assert(good and #both.streetProposal.edgesToAdd==2)
local extra=P.proposal(plan,false);assert(#extra.streetProposal.edgesToAdd==1)
local ids={};for _,n in ipairs(both.streetProposal.nodesToAdd)do assert(n.entity<0 and not ids[n.entity]);ids[n.entity]=true end
for _,e in ipairs(both.streetProposal.edgesToAdd)do assert(e.entity<0 and not ids[e.entity]);ids[e.entity]=true;assert(#e.comp.laneConfigs==1 and e.comp.distance==6)end
obstacle=true;assert(not P.validate(plan,true));obstacle=false
local k=4*math.tan(math.pi/8)*100
local arc={p0=vec(0,0),p1=vec(100,100),t0=vec(0,k),t1=vec(k,0)}
local curved=P.plan(P.snapshot(raw({arc})))
assert(#curved.edges>0)
for _,e in ipairs(curved.edges)do assert(G.minRadiusAlong(e.e)>40)end
assert(math.abs(curved.edges[1].e.p0.x-6)<1e-8)
local a,b=G.split(arc,.5)
local chain=P.plan(P.snapshot(raw({a,b})))
for i=2,#chain.edges do equal(chain.edges[i-1].e.p1,chain.edges[i].e.p0,"continuous offset chain")end
for _,bad in ipairs({{p0=vec(0,0),p1=vec(0,0),t0=vec(1,0),t1=vec(1,0)},
 {p0=vec(0,0),p1=vec(100,0),t0=vec(0,0),t1=vec(100,0)},
 {p0=vec(0/0,0),p1=vec(100,0),t0=vec(100,0),t1=vec(100,0)},
 {p0=vec(0,0),p1=vec(100,0),t0=vec(100,0),t1=vec(-100,0)}})do assert(not P.validCurve(bad))end
-- Snap only to one compatible, open, oppositely directed endpoint.
world[50]={node={position=vec(0,-6)},segments={60}}
world[60]={edge={node0=49,node1=50,position0=vec(-50,-6),position1=vec(0,-6),tangent0=vec(50,0),tangent1=vec(50,0),roadType=1,roadTemplate=P.RAIL}}
local snapped=P.plan(s);assert(snapped.edges[1].a==50)
world[51]={node={position=vec(.1,-6)},segments={61}};world[61]={edge=deep(world[60].edge)};world[61].edge.node1=51
assert(not pcall(P.plan,s));world[51]=nil;world[61]=nil
local refs=P.proposal(snapped,false);assert(refs.streetProposal.edgesToAdd[1].comp.node0==50)
world[50]=nil;assert(not pcall(P.proposal,snapped,false));world={}
-- Lifecycle: refuse invalid primary; wait for its insertion; only build the extra.
assert(loadfile("content/gui/ulr_builder/runtime.script.lua"))();local runtime=data();local state={subscribeToEvent=function(_,n)subscriptions[n]=true end}
runtime.update(nil,state);assert(subscriptions['builder.proposalCreate']and subscriptions['builder.proposalApply'])
local function event(id,name,p)return runtime.guiHandleEvent(nil,nil,nil,nil,id,name,p)end
local clean={errorState={critical=false,messages={}},collisionInfo={collisionEntities={}}}
event("ulrNativeRailBuilder","ulrNativeRailBuilder",{active=true})
local beforeEmpty=#calls
assert(event("trackBuilder","builder.proposalCreate",{{proposal=raw({})},clean})==nil)
assert(#calls==beforeEmpty,"empty native selection must not ask engine to validate a plan")
obstacle=true;local refused=event("trackBuilder","builder.proposalCreate",{{proposal=input},clean});assert(refused and next(refused.errorMessages));obstacle=false
event("trackBuilder","builder.proposalApply",{{proposal=input},clean})
runtime.guiUpdate();assert(not deferred,"second rail must wait for primary insertion")
world[1001]={node={position=vec(0,0)},segments={1003}};world[1002]={node={position=vec(100,0)},segments={1003}}
world[1003]={edge={node0=1001,node1=1002,position0=vec(0,0),position1=vec(100,0),tangent0=vec(100,0),tangent1=vec(100,0),roadType=1,roadTemplate=P.RAIL}}
runtime.guiUpdate();assert(deferred)
local builds=0;for _,c in ipairs(calls)do if c.kind=="build"then builds=builds+1;assert(#c.proposal.streetProposal.edgesToAdd==1)end end
assert(builds==1);deferred({},false);deferred=nil
event("trackBuilder","builder.proposalApply",{{proposal=input},clean});runtime.guiUpdate();assert(not deferred,"duplicate apply may not duplicate the parallel")
event("ulrNativeRailBuilder","ulrNativeRailBuilder",{active=false})
assert(event("trackBuilder","builder.proposalCreate",{{proposal=input},clean})==nil)
-- Native toolbar, network switching and scoped preview injection.
world={}
local nativeCalls={};local definitionReads=0;local railDef={resName=P.RAIL,action="ACTION_TRACK_BUILDER_UPGRADER",params={{key="height"},{key="parallelTracksEnabled"}}}
local tramDef={resName=core.."lightrail_fenced.street_template",action="ACTION_STREET_BUILDER_UPGRADER",params={{key="tramParam"}}}
local foreign={resName="other::/track",action="ACTION_TRACK_BUILDER_UPGRADER",params={}}
local nativeClear=function()end
local util={getTrackDefinitions=function()definitionReads=definitionReads+1;return{deep(railDef),foreign}end,getStreetDefinitions=function()return{deep(tramDef)}end,
 getActionParams=function(def,p)
  nativeCalls[#nativeCalls+1]={def=def,params=p}
  local a={getProposalStringsFn=function()return{}end}
  a[def.action=="ACTION_TRACK_BUILDER_UPGRADER"and"trackEdgeBuilder"or"streetEdgeBuilder"]={onClearFn=nativeClear}
  local result={constructionActionParams=a};nativeCalls[#nativeCalls].result=result
  return result
 end}
local builtin={ProposalViewer=function(p)return{viewer=p}end,ActionDescriptor=function(p)return p end}
ug_require=function(name)if name:find('construction_react_util',1,true)then return util else return builtin end end
local probe=require(core.."gui/ulr_builder/selection_probe.lua")
probe.stage=os.getenv("ULR_SELECTION_STAGE")or"full"
local probeMessages={};log={message=function(s)probeMessages[#probeMessages+1]=s end}
local menu=require(core.."gui/ulr_builder/menu.lua");assert(menu.install()and menu.install())
local defs=util.getTrackDefinitions();local own=defs[1];assert(defs[2]==foreign)
if probe.stage~="full"then
 local p={ulrRailNetwork=1,ulrRailTracks=1};local events=#guiEvents
 local result=util.getActionParams(own,p)
 local called=nativeCalls[#nativeCalls]
 assert(called.def==own and result==called.result,"diagnostic delegation must retain native definition/result")
 assert(result.constructionActionParams.trackEdgeBuilder.onClearFn==nativeClear)
 if probe.stage=="native"then
  equal(own,railDef,"native definition unchanged")
  assert(called.params==p,"native parameter reference unchanged")
 else
  assert(called.params~=p and called.params.parallelTracksEnabled==1)
 end
 local before=#calls
 result.constructionActionParams.getProposalStringsFn({proposal=raw({})},clean)
 assert(#calls==before,"selection diagnostic must not validate empty geometry")
 local child={};local children={child};local desc={tool="construction-menu-light_rail",children=children}
 assert(builtin.ActionDescriptor(desc)==desc and desc.children==children and #children==1 and children[1]==child)
 assert(#guiEvents==events,"diagnostic stages must not activate runtime parallel builds")
 local messages=table.concat(probeMessages,"\n")
 assert(messages:find("stage="..probe.stage,1,true)and messages:find("awaiting native tree processing",1,true),"selection phase logging absent")
 print("PASS: selection isolation "..probe.stage..", native references/children preserved, no parallel runtime activation")
 return
end
local paramsByKey={};for _,p in ipairs(own.params)do paramsByKey[p.key]=p end
-- Native construction.tl:getNewParamIndices compares both dates numerically.
local function checkToolbarDates(def)
 for _,p in ipairs(def.params)do
  if p.key:find("^ulrRail")then
   assert(type(p.yearFrom)=="number" and type(p.yearTo)=="number",p.key..": missing native availability dates")
   for _,year in ipairs({1925,1950,2000})do
    assert((p.yearFrom==0 or p.yearFrom<=year)and(p.yearTo==0 or p.yearTo>year))
   end
   assert(type(p.name)=="string"and type(p.values)=="table",p.key..": incomplete toolbar definition")
  end
 end
end
checkToolbarDates(own);checkToolbarDates(util.getStreetDefinitions()[1])
assert(paramsByKey.ulrRailRedraw.uiType==api.type.enum.ScriptParamType.Button)
assert(paramsByKey.ulrRailNetwork.defaultIndex==1 and paramsByKey.ulrRailTracks.defaultIndex==1)
assert(not paramsByKey.parallelTracksEnabled)
local ref={hasExpired=function()return false end,get=function()return{getIdentity=function()return 1 end,getApi=function()return{getParamByKey=function()return{index=1,value=0}end,changeParam=function()end}end}end}
local params={ulrRailNetwork=1,ulrRailTracks=1,parallelTracksEnabled=2}
local reads=definitionReads
local result=util.getActionParams(own,params,nil,false,ref,nil,nil,ref)
assert(definitionReads==reads and nativeCalls[#nativeCalls].def==own,"selection must delegate the existing native definition")
assert(result.constructionActionParams.trackEdgeBuilder.onClearFn==nativeClear)
local beforePreview=#calls
result.constructionActionParams.getProposalStringsFn({proposal=raw({})},clean)
assert(#calls==beforePreview,"idle native preview must not call engine validation")
assert(nativeCalls[#nativeCalls].params.parallelTracksEnabled==1 and params.parallelTracksEnabled==2)
result.constructionActionParams.getProposalStringsFn({proposal=input},clean)
local desc=builtin.ActionDescriptor{tool="construction-menu-light_rail",children={}}
assert(#desc.children==1 and desc.children[1].viewer)
local viewerCount=0
for _,n in ipairs(desc.children)do if n.viewer then viewerCount=viewerCount+1 end end
assert(viewerCount==1)
local single=util.getActionParams(own,{ulrRailNetwork=1,ulrRailTracks=2},nil,false,ref,nil,nil,ref)
assert(single.constructionActionParams.trackEdgeBuilder)
assert(#builtin.ActionDescriptor{tool="construction-menu-light_rail",children={}}.children==0)
util.getActionParams(own,{ulrRailNetwork=2,ulrRailTracks=1},nil,false,ref,nil,nil,ref)
assert(nativeCalls[#nativeCalls].def.resName==tramDef.resName)
assert(paramsByKey.ulrRailTracks.checkEnabledFn({ulrRailNetwork=2})=="Hidden")
local selected,networkValue,changes=nil,1,0
local paramApi
paramApi={getCategory=function()return 1 end,setActiveDefinition=function(d)selected=d;checkToolbarDates(d);networkValue=1 end,
 getParamByKey=function()return{index=1,value=networkValue}end,
 changeParam=function(_,value)
  changes=changes+1;assert(changes<3,"recursive network callback")
  networkValue=value
  -- Native changeParam calls onChangeFn even on programmatic updates.
  for _,p in ipairs(selected.params)do if p.key=="ulrRailNetwork"then p.onChangeFn(value,paramApi)end end
 end,updateVisibility=function()end}
paramsByKey.ulrRailNetwork.onChangeFn(2,paramApi)
assert(selected==own)
local back;local hasTram=false
for _,p in ipairs(own.params)do if p.key=="tramParam"then hasTram=true end;if p.key=="ulrRailNetwork"then back=p end end
assert(hasTram and back.defaultIndex==1,"fresh Light Rail selection must still default to Light Rail")
assert(changes==1 and networkValue==2)
back.onChangeFn(1,paramApi)
local hasHeight=false
for _,p in ipairs(own.params)do if p.key=="height"then hasHeight=true end end
assert(selected==own and hasHeight)
assert(networkValue==1 and changes==1)
local untouched={mode=1,parallelTracksEnabled=2}
util.getActionParams(foreign,untouched);assert(nativeCalls[#nativeCalls].params==untouched)
print("PASS: native builder planner curves/offsets/guards, collision refusal, open-end snapping, stale refs, deferred second placement, failure notification, duplicate protection, Double defaults, native Tram routing and scoped preview")

-- Engine-shaped API mock: meaningful planner/lifecycle tests, not C++ validation.
_=function(k)return k end
log={message=function()end}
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
local S=require(core.."gui/ulr_builder/shared.lua")
local P=require(core.."gui/ulr_builder/planner.lua")
local G=require(core.."gui/ulr_builder/geometry.lua")

template.trackDistance=5;template.roadType=1;template.minCurveRadiusBuild=55;template.minCurveRadius=40
local straight={p0=vec(0,0),p1=vec(100,0),t0=vec(100,0),t1=vec(100,0)}
local comp={roadType=1,roadTemplate=S.RAIL,roadStyle=template.streetStyle,node0=-101,node1=-102,position0=straight.p0,position1=straight.p1,tangent0=straight.t0,tangent1=straight.t1,type=0,typeIndex=0,distance=5,laneConfigs=template.laneConfigs,edgeDecorations={{'outer-fence',false},{'outer-fence',true}}}
local source={entity=101,type=0,comp=comp}
local raw={addedNodes={{entity=-101,comp={position=straight.p0}},{entity=-102,comp={position=straight.p1}}},addedSegments={source},removedSegments={},removedNodes={},nodeConfigsToAdd={},nodeConfigsToRemove={}}
local saved=deep(raw)
local drawn=P.collectDrawnSegments(raw,1);assert(#drawn==1)
assert(S.maxCount('trackBuilder')==2 and P.parallelDistance(S.RAIL,S.GAP)==5)
local offsets=G.offsets(2,S.SIDE_LEFT,5);assert(#offsets==1 and offsets[1]==-5)
local proposal,stats=P.makeProposal(drawn,offsets,nil,false,{step=5})
assert(#stats.problems==0 and stats.edges>0)
assert(#proposal.streetProposal.edgesToAdd==1)
local extra=proposal.streetProposal.edgesToAdd[1].comp
assert(extra.position0.y==5 and extra.roadTemplate==S.RAIL)
equal(extra.laneConfigs,template.laneConfigs,'ULR lanes retained')
equal(extra.edgeDecorations,comp.edgeDecorations,'ULR fences retained')
assert(extra.distance==5 and extra.roadStyle==comp.roadStyle)
local combined=P.joinWithBuilder(raw,proposal,S.RAIL)
assert(#combined.streetProposal.edgesToAdd==2)
equal(raw,saved,'live proposal immutable')
-- Imported toolbar/preview hook: use native definitions and parameter references.
local nativeCalls={};local clearCount=0
local nativeClear=function()clearCount=clearCount+1 end
local rail={resName=S.RAIL,action='ACTION_TRACK_BUILDER_UPGRADER',params={{key='height'}}}
local tram={resName=S.TRAM,action='ACTION_STREET_BUILDER_UPGRADER',params={{key='tramParam'}}}
local other={resName='other::/track',action='ACTION_TRACK_BUILDER_UPGRADER',params={{key='mode'}}}
local util={getTrackDefinitions=function()return{rail,other}end,getStreetDefinitions=function()return{tram}end,
 getActionParams=function(def,p)
  local result={constructionActionParams={getProposalStringsFn=function()return{}end,trackEdgeBuilder={onClearFn=nativeClear}}}
  nativeCalls[#nativeCalls+1]={def=def,params=p,result=result};return result
 end}
local foreignExtra
local builtin={ProposalViewer=function(p)return{viewer=p}end,EdgeRenderable=function(p)return{edges=p}end,
 ActionDescriptor=function(p)
  if foreignExtra then p.children[#p.children+1]=foreignExtra end
  return p
 end}
ug_require=function(name)if name:find('construction_react_util',1,true)then return util else return builtin end end
local menu=require(core..'gui/ulr_builder/menu.lua');assert(menu.install()and menu.install())
local defs=util.getTrackDefinitions();util.getStreetDefinitions();assert(defs[1]==rail and defs[2]==other and #other.params==1)
local paramsByKey={};for _,p in ipairs(rail.params)do paramsByKey[p.key]=p end
assert(paramsByKey.ulrRailTracks.numbers[1]==2 and paramsByKey.ulrRailTracks.numbers[2]==1)
for _,p in ipairs(rail.params)do if p.key:find('^ulrRail')then assert(p.yearFrom==0 and p.yearTo==0)end end
local refs={hasExpired=function()return false end,get=function()return{getIdentity=function()return 1 end,getApi=function()return{getParamByKey=function()return{index=1,value=0}end,changeParam=function()end}end}end}
local params={mode=1,ulrRailTracks=2}
rail.params[#rail.params+1]={key='parallelTracksEnabled'};rail.params[#rail.params+1]={key='parallelismSpacing'}
local result=util.getActionParams(rail,params,nil,false,refs,nil,nil,refs)
for _,p in ipairs(rail.params)do if p.key:find('^parallel')then assert(p.checkEnabledFn({})=='Hidden'and p.onChangeFn==nil)end end
assert(nativeCalls[#nativeCalls].def==rail and nativeCalls[#nativeCalls].params==params and nativeCalls[#nativeCalls].result==result)
local clean={errorState={critical=false,messages={},warnings={}},collisionInfo={collisionEntities={}}}
local idle={addedNodes={},addedSegments={},removedSegments={},removedNodes={},nodeConfigsToAdd={},nodeConfigsToRemove={}}
local before=#calls;result.constructionActionParams.getProposalStringsFn({proposal=idle},clean);assert(#calls==before)
result.constructionActionParams.getProposalStringsFn({proposal=raw},clean)
local desc=builtin.ActionDescriptor{tool='construction-menu-light_rail',children={}}
assert(#desc.children==1 and desc.children[1].viewer,'supplemental native viewer missing')
local left=false
for _,e in ipairs(desc.children[1].viewer.simpleProposal.streetProposal.edgesToAdd)do if e.comp.position0.y==5 then left=true end end
assert(left,'live preview must put the extra track left of the drawn rail')
local callback=desc.children[1].viewer.onCreateProposalData
callback({errorState={critical=true,messages={'Collision'}},collisionInfo={collisionEntities={}},costs=0})
assert(guiEvents[#guiEvents].name==S.EVENT_PREVIEW_VERDICT and guiEvents[#guiEvents].param.critical)
result.constructionActionParams.trackEdgeBuilder.onClearFn();assert(clearCount==1)
-- Constructor registry plus table guard: an inner wrapper cannot add a second viewer.
util.getActionParams(rail,params,nil,false,refs,nil,nil,refs)
local v1=builtin.ProposalViewer{};local v2=builtin.ProposalViewer{};foreignExtra=v2
local guarded=builtin.ActionDescriptor{tool='construction-menu-light_rail',children={v1}}
assert(#guarded.children==1 and guarded.children[1]==v1 and getmetatable(guarded.children)==nil)
foreignExtra=nil
local e1=builtin.EdgeRenderable{};local e2=builtin.EdgeRenderable{};foreignExtra=e2
assert(#builtin.ActionDescriptor{tool='other',children={e1}}.children==1);foreignExtra=nil
util.getActionParams(rail,{mode=1,ulrRailTracks=1},nil,false,refs,nil,nil,refs)
assert(guiEvents[#guiEvents].param.count==1)
assert(#builtin.ActionDescriptor{tool='construction-menu-light_rail',children={}}.children==0)
util.getActionParams(other,params);assert(guiEvents[#guiEvents].param.count==1)
assert(nativeCalls[#nativeCalls].params==params and #other.params==1)
assert(not paramsByKey.ulrRailNetwork and #tram.params==1)
-- Lifecycle uses the imported insertion wait and separate build, scoped and capped.
local applied=false;local plannedOffsets;local runtimeBuilds=0
P.collectDrawnSegments=function()return drawn end
P.isApplied=function()return applied end
P.getEdgeComp=function()return comp end
P.makeProposal=function(_,o)plannedOffsets=o;return proposal,stats end
assert(loadfile('content/gui/ulr_builder/runtime.script.lua'))();local runtime=data()
local function event(id,name,p)return runtime.guiHandleEvent(nil,nil,nil,nil,id,name,p)end
runtime.update(nil,{subscribeToEvent=function(_,name)subscriptions[name]=true end})
assert(subscriptions['builder.proposalCreate']and subscriptions['builder.proposalApply']and subscriptions[S.EVENT_SET_PARAMS])
event(S.EVENT_ID,S.EVENT_SET_PARAMS,{resName=S.RAIL,builder='trackBuilder',count=99,side=1,spacing=100})
local verdict
for _,e in ipairs(guiEvents)do if e.name==S.EVENT_PREVIEW_VERDICT then verdict=e.param end end
event(S.EVENT_ID,S.EVENT_PREVIEW_VERDICT,verdict)
local refusal=event('trackBuilder','builder.proposalCreate',{{proposal=raw},clean})
assert(refusal and next(refusal.errorMessages),'preview collision must block primary placement')
verdict.critical=false;verdict.message=nil;event(S.EVENT_ID,S.EVENT_PREVIEW_VERDICT,verdict)
event('trackBuilder','builder.proposalApply',{{proposal=raw},clean});runtime.guiUpdate();assert(not deferred)
applied=true;runtime.guiUpdate();assert(deferred and #plannedOffsets==1 and plannedOffsets[1]==-5)
for _,c in ipairs(calls)do if c.kind=='build'then runtimeBuilds=runtimeBuilds+1;assert(#c.proposal.streetProposal.edgesToAdd==1)end end
assert(runtimeBuilds==1);deferred({},true);deferred=nil
runtime.guiUpdate();assert(not deferred,'no duplicate second build')
event(S.EVENT_ID,S.EVENT_SET_PARAMS,{resName='other::/track',builder='trackBuilder',count=99})
event('trackBuilder','builder.proposalApply',{{proposal=raw},clean});runtime.guiUpdate();assert(not deferred)
print('PASS: imported planner at 5m, preserved ULR appearance, native references, preview guards, count cap, insertion wait and ULR-only separate build')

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
local template=require(core.."ulr_rail_profile.lua")(false)
assert(template.laneConfigs[1].width==4 and template.trackDistance==5)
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
assert(loadfile("tests/test_tram_endpoints.lua"))()(P,S,world,comp,deep,equal)
-- Cache identity must distinguish proposals whose native build result differs,
-- even when their horizontal curve and ULR toolbar choices are unchanged.
local function signature(list)return P.signatureOf(list,2,S.SIDE_LEFT,nil,false,S.RAIL)end
local originalSignature=signature(drawn)
local function distinctSignature(label,change)
 local changed=deep(drawn);change(changed[1])
 assert(signature(changed)~=originalSignature,'stale proposal cache: '..label)
end
distinctSignature('height',function(d)d.edge.p0.z=12;d.edge.p1.z=12;d.comp.position0.z=12;d.comp.position1.z=12 end)
distinctSignature('vertical tangent',function(d)d.edge.t1.z=8;d.comp.tangent1.z=8 end)
distinctSignature('native style',function(d)d.comp.roadStyle='other::/rail.street' end)
distinctSignature('template',function(d)d.comp.roadTemplate='other::/rail.street_template' end)
distinctSignature('electrification',function(d)d.comp.laneConfigs[1].transportModes={'TRAIN','TRAM_TRACK'} end)
distinctSignature('bridge type',function(d)d.comp.type=1 end)
distinctSignature('bridge type index',function(d)d.comp.typeIndex=7 end)
distinctSignature('parallel strip distance',function(d)d.comp.distance=6 end)
distinctSignature('legacy lane width',function(d)d.comp.laneConfigs[1].width=6 end)
distinctSignature('missing parallel strip distance',function(d)d.comp.distance=nil end)
assert(signature(deep(drawn))==originalSignature,'equivalent proposal copies must share a cache identity')
local nativeModes=deep(drawn)
nativeModes[1].comp.laneConfigs[1].transportModes={TRAIN=true,ELECTRIC_TRAIN=true}
local reorderedModes=deep(nativeModes)
reorderedModes[1].comp.laneConfigs[1].transportModes={ELECTRIC_TRAIN=true,TRAIN=true}
assert(signature(nativeModes)==signature(reorderedModes),'native mode map iteration order must not invalidate equal proposals')
local originalProposalSignature=P.proposalSignatureOf(raw,2,S.SIDE_LEFT,nil,false,S.RAIL)
local movedNode=deep(raw);movedNode.addedNodes[1].comp.position.z=12
assert(P.proposalSignatureOf(movedNode,2,S.SIDE_LEFT,nil,false,S.RAIL)~=originalProposalSignature,
 'preview identity must include native node changes beyond the drawn edge')
local connected=deep(raw)
connected.nodeConfigsToAdd={{entity=-101,comp={laneConnections={{segment0=101,lane0=0,segment1=102,lane1=0,withTram=true}}}}}
assert(P.proposalSignatureOf(connected,2,S.SIDE_LEFT,nil,false,S.RAIL)~=originalProposalSignature,
 'preview identity must include native lane connections')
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
local foreignExtra,descriptorError
local builtin={ProposalViewer=function(p)return{viewer=p}end,EdgeRenderable=function(p)return{edges=p}end,
 ActionDescriptor=function(p)
  if foreignExtra then p.children[#p.children+1]=foreignExtra end
  if descriptorError then error(descriptorError)end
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
local foreignMeta={__index=function(_,key)if key=='foreignProperty'then return 'retained' end end}
local foreignChildren=setmetatable({},foreignMeta)
builtin.ActionDescriptor{tool='other',children=foreignChildren}
assert(getmetatable(foreignChildren)==foreignMeta and foreignChildren.foreignProperty=='retained',
 'ULR must not strip an unrelated action children metatable')
local foreignViewer=builtin.ProposalViewer{};local foreignSecond=builtin.ProposalViewer{}
local foreignViewerChildren=setmetatable({foreignViewer},foreignMeta)
foreignExtra=foreignSecond
builtin.ActionDescriptor{tool='other',children=foreignViewerChildren}
foreignExtra=nil
assert(#foreignViewerChildren==1 and foreignViewerChildren[1]==foreignViewer,
 'a foreign metatable must not bypass the single-viewer safeguard')
assert(getmetatable(foreignViewerChildren)==foreignMeta,'single-viewer safeguard must preserve foreign behavior')
local foreignRenderable=builtin.EdgeRenderable{};local foreignSecondRenderable=builtin.EdgeRenderable{}
local foreignRenderableChildren=setmetatable({foreignRenderable},foreignMeta)
foreignExtra=foreignSecondRenderable
builtin.ActionDescriptor{tool='other',children=foreignRenderableChildren}
foreignExtra=nil
assert(#foreignRenderableChildren==1 and foreignRenderableChildren[1]==foreignRenderable
 and getmetatable(foreignRenderableChildren)==foreignMeta,
 'the single-renderable safeguard must compose with foreign metatables too')
local ordinaryChild={ordinary=true};local foreignWrites=0
local writeMeta={__newindex=function(t,k,v)foreignWrites=foreignWrites+1;rawset(t,k,v)end}
local writeChildren=setmetatable({},writeMeta)
foreignExtra=ordinaryChild
builtin.ActionDescriptor{tool='other',children=writeChildren}
assert(foreignWrites==1 and writeChildren[1]==ordinaryChild and getmetatable(writeChildren)==writeMeta,
 'permitted writes must retain a foreign __newindex function')
local redirected={};local redirectMeta={__newindex=redirected};local redirectChildren=setmetatable({},redirectMeta)
builtin.ActionDescriptor{tool='other',children=redirectChildren}
assert(redirected[1]==ordinaryChild and #redirectChildren==0 and getmetatable(redirectChildren)==redirectMeta,
 'permitted writes must retain a foreign __newindex table')
foreignExtra=nil
local throwChildren={};descriptorError='QA injected native constructor error'
local constructorOk=pcall(builtin.ActionDescriptor,{tool='other',children=throwChildren})
descriptorError=nil
assert(not constructorOk and getmetatable(throwChildren)==nil,'constructor failure must not leak ULR guard state')
descriptorError='QA injected native constructor error'
constructorOk=pcall(builtin.ActionDescriptor,{tool='other',children=writeChildren})
descriptorError=nil
assert(not constructorOk and getmetatable(writeChildren)==writeMeta,'constructor failure must restore foreign metatable')
-- Protected metadata cannot be replaced. Omit only ULR's optional viewer,
-- preserve the native action, and expose an explicit interoperability diagnostic.
local protectedLogs={};local oldLog=log.message
log.message=function(message)protectedLogs[#protectedLogs+1]=message end
for _,token in ipairs({'opaque protection',{privateToken=true}})do
 local existingChild={nativeChild=true}
 local protectedChildren=setmetatable({existingChild},{__metatable=token})
 local protectedAction=util.getActionParams(rail,params,nil,false,refs,nil,nil,refs)
 protectedAction.constructionActionParams.getProposalStringsFn({proposal=raw},clean)
 builtin.ActionDescriptor{tool='construction-menu-light_rail',children=protectedChildren}
 assert(#protectedChildren==1 and protectedChildren[1]==existingChild and getmetatable(protectedChildren)==token,
  'protected action must retain native children/protection without an unguarded ULR viewer')
 util.getActionParams(other,params)
 builtin.ActionDescriptor{tool='other',children=protectedChildren}
 assert(#protectedChildren==1 and getmetatable(protectedChildren)==token,'unrelated protected action must remain untouched')
end
log.message=oldLog
local protectedDiagnostic=false
for _,message in ipairs(protectedLogs)do
 protectedDiagnostic=protectedDiagnostic or(message:find('protected',1,true)and message:find('omitted',1,true))
end
assert(protectedDiagnostic,'unsupported protected preview needs an explicit diagnostic')
util.getActionParams(rail,{mode=1,ulrRailTracks=1},nil,false,refs,nil,nil,refs)
assert(guiEvents[#guiEvents].param.count==1)
assert(#builtin.ActionDescriptor{tool='construction-menu-light_rail',children={}}.children==0)
util.getActionParams(other,params);assert(guiEvents[#guiEvents].param.count==1)
assert(nativeCalls[#nativeCalls].params==params and #other.params==1)
assert(not paramsByKey.ulrRailNetwork and #tram.params==1)
-- A plain straight parallel may collide without a crossing or anchored endpoint.
-- Its create check must not depend on the asynchronous viewer callback arriving.
local realCollect=P.collectDrawnSegments
local realPlan=P.makeProposal
local realJudge=api.engine.util.proposal.makeProposalData
local function freshRuntime()
 assert(loadfile('content/gui/ulr_builder/runtime.script.lua'))()
 local r=data()
 r.guiHandleEvent(nil,nil,nil,nil,S.EVENT_ID,S.EVENT_SET_PARAMS,
  {resName=S.RAIL,builder=S.TRACK_BUILDER,count=2,side=S.SIDE_LEFT,spacing=S.GAP})
 return r
end
local function create(r,p)return r.guiHandleEvent(nil,nil,nil,nil,S.TRACK_BUILDER,'builder.proposalCreate',{{proposal=p or raw},clean})end
local function refused(r,message)assert(r and r.errorMessages and next(r.errorMessages),message)end
local function judgeCallsSince(first)
 local n=0
 for i=first+1,#calls do if calls[i].proposal and not calls[i].kind then n=n+1 end end
 return n
end
local function joinedJudgementSince(first)
 for i=first+1,#calls do
  local call=calls[i]
  if call.proposal and not call.kind then
   local edges=call.proposal.streetProposal.edgesToAdd
   if #edges==2 then
    local primary,parallel=false,false
    for _,edge in ipairs(edges)do
     primary=primary or edge.comp.position0.y==0
     parallel=parallel or edge.comp.position0.y==5
    end
    if primary and parallel then return true end
   end
  end
 end
 return false
end
assert(stats.crossings==0 and stats.anchored==0,'collision case must remain a simple new straight')
local safetyRuntime=freshRuntime();obstacle=true;local beforeJudge=#calls
refused(create(safetyRuntime),'a missing preview verdict must not let an extra-only collision through')
assert(judgeCallsSince(beforeJudge)>0,'simple Double needs a current engine judgement before accepting it')
assert(joinedJudgementSince(beforeJudge),'collision validation must include both primary and extra rail')
local stalePositiveRuntime=freshRuntime()
stalePositiveRuntime.guiHandleEvent(nil,nil,nil,nil,S.EVENT_ID,S.EVENT_PREVIEW_VERDICT,
 {signature=originalSignature,critical=false})
beforeJudge=#calls
refused(create(stalePositiveRuntime),'a cached clean verdict must not authorize a newly obstructed world')
assert(judgeCallsSince(beforeJudge)>0,'cached success must not bypass current validation')
obstacle=false
local clearRuntime=freshRuntime();beforeJudge=#calls
clearRuntime.guiHandleEvent(nil,nil,nil,nil,S.EVENT_ID,S.EVENT_PREVIEW_VERDICT,
 {signature=originalSignature,critical=true,message='Collision'})
local clearResult=create(clearRuntime)
assert(not clearResult or not clearResult.errorMessages or not next(clearResult.errorMessages),
 'current clean engine judgement must supersede a stale preview refusal')
assert(judgeCallsSince(beforeJudge)>0,'safe plain Double also needs engine validation')
assert(joinedJudgementSince(beforeJudge),'safe build judgement must contain the complete two-track result')
-- World changes can invalidate a result without changing the drawn curve at all.
obstacle=true;beforeJudge=#calls
refused(create(clearRuntime),'a repeated curve must be rechecked after the world becomes obstructed')
assert(judgeCallsSince(beforeJudge)>0,'same-curve success cannot be cached across world changes')
obstacle=false;beforeJudge=#calls
local clearedResult=create(clearRuntime)
assert(not clearedResult or not clearedResult.errorMessages or not next(clearedResult.errorMessages),
 'clearing a world obstacle must also clear the old refusal')
assert(judgeCallsSince(beforeJudge)>0,'same-curve refusal cannot be cached after obstacle removal')
-- A delayed verdict about a different curve cannot authorize the present drag.
local oldDrawn=deep(drawn);oldDrawn[1].edge.p1.x=120
local oldSignature=signature(oldDrawn)
local delayedRuntime=freshRuntime()
delayedRuntime.guiHandleEvent(nil,nil,nil,nil,S.EVENT_ID,S.EVENT_PREVIEW_VERDICT,
 {signature=oldSignature,critical=false})
obstacle=true;beforeJudge=#calls
refused(create(delayedRuntime),'a clean delayed verdict for another drag must not mask a collision')
assert(judgeCallsSince(beforeJudge)>0,'outdated verdict must not bypass current validation')
obstacle=false
-- Failures are not permission to build only the primary track.
local planErrorRuntime=freshRuntime()
P.makeProposal=function()error('QA injected planner failure')end
refused(create(planErrorRuntime),'planner exception must fail closed')
P.makeProposal=realPlan
local engineErrorRuntime=freshRuntime()
api.engine.util.proposal.makeProposalData=function()error('QA injected engine judgement failure')end
refused(create(engineErrorRuntime),'engine judgement exception must fail closed')
api.engine.util.proposal.makeProposalData=realJudge
for label,judge in pairs({
 missing=function()return nil end,
 incomplete=function()return{errorState={messages={}},collisionInfo={collisionEntities={}}}end,
})do
 local malformedRuntime=freshRuntime()
 api.engine.util.proposal.makeProposalData=judge
 refused(create(malformedRuntime),'missing or incomplete engine verdict must fail closed: '..label)
end
api.engine.util.proposal.makeProposalData=realJudge
P.collectDrawnSegments=realCollect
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
obstacle=true
local refusal=event('trackBuilder','builder.proposalCreate',{{proposal=raw},clean})
assert(refusal and next(refusal.errorMessages),'engine-confirmed collision must block primary placement')
obstacle=false
verdict.critical=false;verdict.message=nil;event(S.EVENT_ID,S.EVENT_PREVIEW_VERDICT,verdict)
event('trackBuilder','builder.proposalApply',{{proposal=raw},clean});runtime.guiUpdate();assert(not deferred)
applied=true;runtime.guiUpdate();assert(deferred and #plannedOffsets==1 and plannedOffsets[1]==-5)
for _,c in ipairs(calls)do if c.kind=='build'then runtimeBuilds=runtimeBuilds+1;assert(#c.proposal.streetProposal.edgesToAdd==1)end end
assert(runtimeBuilds==1)
refused(event('trackBuilder','builder.proposalCreate',{{proposal=raw},clean}),'pending secondary still blocks another own build')
local callback=deferred;callback({},true);callback({},true);deferred=nil
runtime.guiUpdate();assert(not deferred,'no duplicate second build')
event('trackBuilder','builder.proposalApply',{{proposal=raw},clean});runtime.guiUpdate()
assert(not deferred,'duplicate apply notification must not send another secondary')
event(S.EVENT_ID,S.EVENT_SET_PARAMS,{resName='other::/track',builder='trackBuilder',count=99})
event('trackBuilder','builder.proposalApply',{{proposal=raw},clean});runtime.guiUpdate();assert(not deferred)
-- Single is native only, including repeated applies: no delayed rail/fence jobs.
event(S.EVENT_ID,S.EVENT_SET_PARAMS,{resName=S.RAIL,builder='trackBuilder',count=1})
local previous=#calls
for i=1,3 do event('trackBuilder','builder.proposalApply',{{proposal=raw},clean});runtime.guiUpdate()end
for i=previous+1,#calls do assert(calls[i].kind~='build','Single must not issue postbuild world commands')end
assert(not deferred)
-- Failed and timed-out native secondary commands never schedule another build.
local function numberOfBuilds()
 local n=0;for _,call in ipairs(calls)do if call.kind=='build'then n=n+1 end end;return n
end
for _,kind in ipairs({'failure','timeout'})do
 local r=freshRuntime();deferred=nil
 r.guiHandleEvent(nil,nil,nil,nil,'trackBuilder','builder.proposalApply',{{proposal=raw},clean});r.guiUpdate()
 assert(deferred,'Double must send its one secondary')
 local done=deferred;local sent=numberOfBuilds()
 if kind=='failure'then done({},false)
 else for _=1,301 do r.guiUpdate()end end
 done({},true);r.guiUpdate()
 assert(numberOfBuilds()==sent,'failed/late callbacks must not issue follow-up commands')
 local after=create(r)
 assert(not after or not after.errorMessages or not next(after.errorMessages),'finished/timeout command must release own busy state')
end
-- Add a second rail across an existing road, with the first rail already
-- splitting the road. No ownership/style API for the 6m exception is available.
local function roadCrossing(angle,side,width)
 world={}
 local track=deep(template)
 track.laneConfigs[1].width=width
 local road={roadType=0,streetStyle='::/road.street',laneConfigs={{forward=true,width=8,offset=0,transportModes={'CAR'}}}}
 local roadName='::/road.street_template'
 api.res.streetTemplateRep.get=function(name)return name==roadName and road or track end
 api.engine.util.octree.findEntitiesInCircle=function(p,r,kind)
  local out={}
  for id,item in pairs(world)do
   local c=item[kind]
   if c then
    local a,b=c.position or c.position0,c.position or c.position1
    if math.min(a.x,b.x)<=p.x+r and math.max(a.x,b.x)>=p.x-r and
       math.min(a.y,b.y)<=p.y+r and math.max(a.y,b.y)>=p.y-r then out[#out+1]=id end
   end
  end
  return out
 end
 local function node(id,x,y)world[id]={node={position=vec(x,y)},segments={}}end
 local function edge(id,n0,n1,name)
  local a,b=world[n0].node.position,world[n1].node.position
  local t=api.res.streetTemplateRep.get(name)
  local tangent=vec(b.x-a.x,b.y-a.y)
  local c={roadType=t.roadType,roadTemplate=name,roadStyle=t.streetStyle,node0=n0,node1=n1,position0=a,position1=b,
   tangent0=tangent,tangent1=tangent,type=0,typeIndex=0,distance=5,laneConfigs=t.laneConfigs,edgeDecorations={},objects={}}
  world[id]={edge=c}
  table.insert(world[n0].segments,id)
  table.insert(world[n1].segments,id)
  return {entity=id,comp=c}
 end
 local dx,dy=100*math.cos(math.rad(angle)),100*math.sin(math.rad(angle))
 node(11,0,0);node(12,100,0);node(13,200,0)
 node(14,100-dx,-dy);node(15,100+dx,dy)
 local primary={edge(101,11,12,S.RAIL),edge(102,12,13,S.RAIL)}
 edge(201,14,12,roadName);edge(202,12,15,roadName)
 -- Each simulated loaded profile needs its own native template cache.
 local planner=assert(loadfile("content/gui/ulr_builder/planner.lua"))()
 local segments=planner.collectDrawnSegments({addedSegments=primary,addedNodes={},removedSegments={},removedNodes={}},1)
 local plan,status=planner.makeProposal(segments,G.offsets(2,side,5),nil,false,{step=5})
 if width==6 then
  assert(status.shortPiece,'legacy 6m profile must still require the guarded crossing exception')
  return
 end
 assert(#status.problems==0,table.concat(status.problems,'; '))
 local midpoint=false
 for _,entry in ipairs(plan.streetProposal.edgesToAdd)do
  local c=entry.comp
  if c.roadType==0 then
   local a,b=c.position0,c.position1
   local length=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
   if math.abs(length-5/math.sin(math.rad(angle)))<.001 then midpoint=true end
  end
 end
 assert(midpoint,'expected a real road interval between the two track crossings')
end
for _,angle in ipairs({90,60})do
 for _,side in ipairs({S.SIDE_LEFT,S.SIDE_RIGHT})do
  roadCrossing(angle,side,4)
  roadCrossing(angle,side,6)
 end
end
print('PASS: imported planner at 5m, preserved ULR appearance, native references, preview guards, count cap, insertion wait and ULR-only separate build')

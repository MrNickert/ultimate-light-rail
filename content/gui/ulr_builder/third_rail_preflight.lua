-- R18b: native feasibility check only. No builder state, preview or world writes.
local core="mrnickert_ultimate_metro::/"
local geometry=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local planner=require "mrnickert_ultimate_metro::/gui/ulr_builder/planner.lua"
local windows=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_windows.lua"
local M={}
local gap=core.."ulr_third_rail_gap.street"
local profiles={
 [core.."ulr_light_rail.street"]="overhead",
 [core.."ulr_third_rail.street"]="ordinary",
 [core.."ulr_third_rail_single.street"]="ordinary",
 [core.."ulr_third_rail_mirror.street"]="mirror",
 [gap]="gap",
}
local function short(s)
 return (tostring(s):sub(1,180):gsub("[%s=]","_"))
end
local function component(id,kind)
 if api.engine.entityExists then assert(api.engine.entityExists(id),"stale entity "..id) end
 return api.engine.getComponent(id,api.type.ComponentType[kind])
end
local function vec(p)return api.type.Vec3f.new(p.x,p.y,p.z)end
local function near(a,b,tol)
 return a and b and math.abs(a.x-b.x)<=tol and math.abs(a.y-b.y)<=tol and math.abs(a.z-b.z)<=tol
end
local function read(id)
 local c=assert(component(id,"BASE_EDGE"),"missing edge "..id)
 local profile=profiles[c.roadStyle]
 if not profile or c.roadTemplate~=c.roadStyle.."_template" or c.type~=api.type.enum.BaseEdgeType.NORMAL
  or c.roadType~=api.type.enum.RoadType.TRACK then return end
 return {id=id,profile=profile,node0=c.node0,node1=c.node1,p0=geometry.copy(c.position0),
  p1=geometry.copy(c.position1),t0=geometry.copy(c.tangent0),t1=geometry.copy(c.tangent1)}
end
local function same(a,b)
 return b and a.node0==b.node0 and a.node1==b.node1 and a.profile==b.profile
  and near(a.p0,b.p0,0) and near(a.p1,b.p1,0) and near(a.t0,b.t0,0) and near(a.t1,b.t1,0)
end
local function detached(id)
 return id==nil or (type(id)=="number" and id<0)
end
local function electric(c)
 local m=api.type.enum.TransportMode
 local lanes=c.laneConfigs
 local lane=lanes[1]
 return #lanes==1 and math.abs(lane.speed-110/3.6)<.001 and math.abs(lane.width-6)<.001
  and lane.transportModes[m.ELECTRIC_TRAIN] and lane.transportModes[m.ELECTRIC_TRAM_TRACK]
end

local function checkEndpoint(id,p,degree,byId)
 local node=assert(component(id,"BASE_NODE"),"missing endpoint "..id)
 assert(near(node.position,p,.1),"node position "..id)
 local system=api.engine.system
 assert(detached(system.streetConnectorSystem.getConstructionEntityForNode(id)),"frozen node "..id)
 local cfg=component(id,"BASE_NODE_CONFIG")
 assert(not cfg or (not cfg.doubleSlipSwitch and not cfg.userModifiedLaneConnections),"custom junction "..id)
 local list=system.streetSystem.getNodeSegments(id)
 assert(#list==degree and #list<=4,"changed degree "..id)
 local seen={}
 for _,arm in ipairs(list)do
  local edge=byId[arm]
  assert(not seen[arm] and edge and (edge.node0==id or edge.node1==id) and same(edge,read(arm)),
   "incomplete/stale arm "..arm)
  seen[arm]=true
 end
 return seen
end

-- Use the same typed field assignments as the parallel track planner.
-- Never edit a borrowed BaseEdge, its decorations or its nested lane data.
local function segment(entity,n0,n1,part,c,owner,isGap,style)
 local seg=api.type.SegmentAndEntity.new()
 seg.entity=entity
 seg.type=1
 local copy=seg.comp
 copy.node0=n0
 copy.node1=n1
 copy.position0=vec(part.p0)
 copy.position1=vec(part.p1)
 copy.tangent0=vec(part.t0)
 copy.tangent1=vec(part.t1)
 copy.type=c.type
 copy.typeIndex=c.typeIndex
 copy.roadType=c.roadType
 style=isGap and gap or style or c.roadStyle
 copy.roadTemplate=style.."_template"
 copy.roadStyle=style
 copy.roadDevelopmentLocked=c.roadDevelopmentLocked
 copy.distance=c.distance -- native track spacing, not piece length
 copy.laneConfigs=c.laneConfigs
 copy.edgeDecorations=c.edgeDecorations
 seg.playerOwned=owner
 local out=seg.comp
 assert(seg.playerOwned.player==owner.player and out.node0==n0 and out.node1==n1
  and out.type==c.type and out.typeIndex==c.typeIndex and out.roadType==c.roadType
  and out.distance==c.distance and out.roadDevelopmentLocked==c.roadDevelopmentLocked
  and out.roadStyle==style and out.roadTemplate==out.roadStyle.."_template"
  and electric(out),"typed copy mismatch")
 assert(near(out.position0,part.p0,.01) and near(out.position1,part.p1,.01)
  and near(out.tangent0,part.t0,.001) and near(out.tangent1,part.t1,.001),"piece geometry mismatch")
 local src,dst=c.edgeDecorations,out.edgeDecorations
 assert(#src==#dst,"lost decorations")
 for i,d in ipairs(src)do
  assert(type(d[1])=="number" and type(d[2])=="boolean" and d[1]==dst[i][1] and d[2]==dst[i][2],
   "decoration mismatch")
 end
 return seg
end

local function proposalFor(plan,byId,degrees,player,trace,variant)
 local added,nodes,remove,pointRefs={},{},{},{}
 local entity=0
 local function allocate()
  entity=entity-1
  return entity
 end
 assert(api.res.streetTemplateRep.find(gap.."_template")>=0 and api.res.streetStyleRep.find(gap)>=0,"gap unavailable")
 local used={}
 for _,item in ipairs(plan.edges)do
  local id=item.id
  local original=byId[id]
  assert(not used[id] and original and original.profile==item.profile
   and (item.profile=="ordinary" or item.profile=="mirror"),"invalid target "..id)
  used[id]=true
  assert(checkEndpoint(original.node0,original.p0,degrees[original.node0],byId)[id]
   and checkEndpoint(original.node1,original.p1,degrees[original.node1],byId)[id],"endpoint membership "..id)
  local owner=component(id,"PLAYER_OWNED")
  assert(owner and owner.player==player,"not player owned "..id)
  assert(detached(api.engine.system.streetConnectorSystem.getConstructionEntityForEdge(id)),"construction "..id)
  local c=component(id,"BASE_EDGE")
  assert(c and c.objects and #c.objects==0,"attached objects "..id)
  assert(c.edgeDecorations and #c.edgeDecorations<=16,"decorations unavailable "..id)
  for _,decoration in ipairs(c.edgeDecorations)do
   assert(type(decoration[1])=="number" and type(decoration[2])=="boolean","invalid decoration "..id)
  end
  assert(electric(c),"electric lane mismatch "..id)
  assert(type(c.distance)=="number" and math.abs(c.distance-5)<.001,"unexpected spacing "..id)
  local u,previous=0,0
  local expected={}
  for _,cut in ipairs(item.cuts)do
   assert(cut.u0>=u and cut.u1<=1 and cut.u0<cut.u1 and cut.start>=previous
    and cut.finish-cut.start>=4.99999 and (cut.start==0 or cut.start-previous>=4.99999),"unsafe window "..id)
   if cut.u0>0 then expected[#expected+1]=cut.u0 end
   if cut.u1<1 then expected[#expected+1]=cut.u1 end
   previous,u=cut.finish,cut.u1
  end
  assert((variant=="A" or #item.cuts>0) and (u==1 or item.length-previous>=4.99999)
   and #expected==#item.splits,"unsafe tail "..id)
  for i,t in ipairs(item.splits)do
   assert(t==expected[i] and t>0 and t<1 and (i==1 or t>item.splits[i-1]),"invalid split "..id)
  end
  local pieces=geometry.splitMany(original,item.splits)
  local from=original.node0
  local intervals={}
  for i,part in ipairs(pieces)do
   local to=original.node1
   if i<#pieces then
    local node=api.type.NodeAndEntity.new()
    to=allocate()
    node.entity=to
    node.comp.position=vec(part.p1)
    assert(near(node.comp.position,part.p1,.01),"node readback")
    nodes[#nodes+1]=node
    pointRefs[to]=0
   end
   local lo,hi=item.splits[i-1] or 0,item.splits[i] or 1
   local isGap=false
   for _,cut in ipairs(item.cuts)do
    if cut.u0==lo and cut.u1==hi then isGap=variant~="B" end
   end
   local function norm(p)return math.sqrt(p.x*p.x+p.y*p.y+p.z*p.z)end
   assert(norm(part.t0)>.01 and norm(part.t1)>.01 and geometry.horizontalDistance(part.p0,part.p1)>1,
    "degenerate geometry "..id)
   local seg=segment(allocate(),from,to,part,c,owner,isGap)
   added[#added+1]=seg
   intervals[i]=string.format("%s:%.5f-%.5f:%s",seg.entity,lo,hi,isGap and "gap" or item.profile)
   if from<0 then pointRefs[from]=pointRefs[from]+1 end
   if to<0 then pointRefs[to]=pointRefs[to]+1 end
   from=to
  end
  trace("pieces","edge="..id.." decorations="..#c.edgeDecorations.." requested="..table.concat(intervals,","))
  remove[#remove+1]=id
 end
 for _,count in pairs(pointRefs)do assert(count==2,"split node degree") end
 assert(#nodes==plan.splits and #added==#remove+#nodes and #added<=32,"split count mismatch")
 local problem=planner.proposalProblem(nodes,added,remove,{},{})
 assert(not problem,problem)
 local proposal=api.type.SimpleProposal.new()
 local street=proposal.streetProposal
 street.nodesToAdd=nodes
 street.edgesToAdd=added
 street.edgesToRemove=remove
 assert(#street.nodesToAdd==#nodes and #street.edgesToAdd==#added and #street.edgesToRemove==#remove,"proposal copy")
 return proposal,added
end

-- ProposalData exposes transport networks, not the final rendered rail.
-- Report only networks explicitly keyed by our temporary entity IDs.
local function transport(data,added)
 local networks=data.entity2tn
 if not networks then return "?" end
 local modes=api.type.enum.TransportMode
 local matched,electricCount=0,0
 for _,seg in ipairs(added)do
  local network=networks[seg.entity]
  if network then
   matched=matched+1
   for i,e in ipairs(network.edges)do
    if i>32 then break end
    if e.transportModes[modes.ELECTRIC_TRAIN] and e.transportModes[modes.ELECTRIC_TRAM_TRACK] then
     electricCount=electricCount+1;break
    end
   end
  end
 end
 return electricCount.."/"..matched
end
local function messages(list)
 if not list then return "?" end
 local parts={}
 for i,v in ipairs(list)do if i>3 then break end;parts[i]=short(v) end
 return #list..":"..table.concat(parts,",")
end
local function collisionDetails(data)
 local info=data.collisionInfo
 local notes,warning={},false
 for i,key in ipairs({"autoRemovalEntity2models","collisionEntities","removableModules","buildingEntities"})do
  local entries=info and info[key]
  local present="?"
  if entries then
   present="false"
   for _ in pairs(entries)do present="true";warning=true;break end
  end
  notes[i]=key.."="..present
 end
 return table.concat(notes," "),warning
end
-- Prefer a real split with the largest shortest piece, independent of discovery order.
local function controlEdge(edges)
 local best,score=nil,0
 for _,item in ipairs(edges)do
  if #item.splits>0 then
   local minimum,last=item.length,0
   for _,cut in ipairs(item.cuts)do
    if cut.u0>0 then minimum=math.min(minimum,cut.start-last) end
    minimum=math.min(minimum,cut.finish-cut.start)
    last=cut.finish
   end
   if item.cuts[#item.cuts].u1<1 then minimum=math.min(minimum,item.length-last) end
   if not best or minimum>score or (minimum==score and item.id<best.id) then
    best,score=item,minimum
   end
  end
 end
 assert(best,"no split candidate")
 return best,score
end

local function verdict(proposal,context,added,trace)
 local data=api.engine.util.proposal.makeProposalData(proposal,context)
 local state=assert(data.errorState,"missing error state")
 assert(type(state.critical)=="boolean" and state.messages,"unknown verdict")
 local ok,tn=pcall(transport,data,added)
 local readable,details,collision=pcall(collisionDetails,data)
 local status=(state.critical or #state.messages>0) and "rejected" or
  (not readable or collision or (state.warnings and #state.warnings>0)) and "warning" or "accepted"
 trace(status,"critical="..tostring(state.critical).." messages="..messages(state.messages)
  .." warnings="..messages(state.warnings).." costs="..tostring(data.costs or "?")
  .." "..(readable and details or "collisionInfo=unreadable")
  .." electricNetworks="..(ok and tn or "?").." geometry=unavailable sent=false")
end
function M.new(log)
 local seen,attempts={},0
 return function(serial,selected,ids,degrees,incomplete)
  local function trace(status,msg)
   log("[ULR R18b] sample="..serial.." status="..status.." "..msg)
  end
  local function check()
   assert(not incomplete and #ids<=48 and #selected>0 and #selected<=16,"incomplete graph")
   local edges,byId={},{}
   for _,id in ipairs(ids)do
    local edge=read(id)
    if edge then edges[#edges+1]=edge;byId[id]=edge end
   end
   local reachable={}
   for _,id in ipairs(selected)do
    local e=assert(byId[id],"foreign selection "..id)
    reachable[e.node0],reachable[e.node1]=true,true
   end
   -- Include only the selected ULR components, not unrelated parallel tracks.
   for _=1,#edges do
    local changed=false
    for _,e in ipairs(edges)do
     if reachable[e.node0]~=reachable[e.node1] then
      reachable[e.node0],reachable[e.node1]=true,true
      changed=true
     end
    end
    if not changed then break end
   end
   local group={}
   for _,e in ipairs(edges)do if reachable[e.node0] then group[#group+1]=e end end
   local plan,reason=windows.plan(group,degrees)
   assert(plan,reason)
   if #plan.edges==0 then trace("clear","selected="..table.concat(selected,",").." partial="..plan.partial);return end
   assert(#plan.edges<=8 and plan.splits<=24,"proposal limit")
   local changes,cuts={},{}
   for i,item in ipairs(plan.edges)do
    changes[i]=item.id
    for _,cut in ipairs(item.cuts)do
     cuts[#cuts+1]=string.format("%s:%.3f-%.3f",item.id,cut.start,cut.finish)
    end
   end
   table.sort(changes)
   local key=table.concat(changes,",")
   if seen[key] then trace("duplicate","ids="..key);return end
   assert(attempts<2,"preflight budget")
   local service=api.engine.util.proposal
   assert(service and service.makeProposalData,"preflight unavailable")
   local edge,minimum=controlEdge(plan.edges)
   trace("plan","selected="..table.concat(selected,",").." ids="..key.." cuts="..table.concat(cuts,",")
    .." splits="..plan.splits.." partial="..plan.partial.." metres="..string.format("%.3f",plan.cutLength)
    .." control="..edge.id.." minimum="..string.format("%.3f",minimum))
   -- Validate all four independent proposals before making any native call.
   local unchanged={id=edge.id,profile=edge.profile,length=edge.length,cuts={},splits={}}
   local single={edges={edge},splits=#edge.splits}
   local variants={A={edges={unchanged},splits=0},B=single,C=single,D=plan}
   local cases={}
   for _,label in ipairs({"A","B","C","D"})do
    local variant=variants[label]
    local function report(status,msg) trace(status,"case="..label.." "..msg) end
    local context=api.type.Context.new()
    context.player=api.engine.util.getPlayer()
    assert(context.player>=0,"unknown player")
    local proposal,added=proposalFor(variant,byId,degrees,context.player,report,label)
    cases[#cases+1]={proposal=proposal,context=context,added=added,report=report,
     ids=label=="D" and key or edge.id,splits=variant.splits}
   end
   seen[key]=true
   attempts=attempts+1
   for _,case in ipairs(cases)do
    case.report("request","ids="..case.ids.." additions="..#case.added.." splits="..case.splits.." sent=false")
    local ok,why=pcall(verdict,case.proposal,case.context,case.added,case.report)
    if not ok then case.report("error","reason="..short(why).." sent=false") end
   end
  end
  local ok,why=pcall(check)
  if not ok then trace("guard","selected="..table.concat(selected,",").." reason="..short(why)) end
 end
end

-- R31b. Build each control independently, including both endpoint configs.
-- Temporary IDs are local to the proposal. No live records survive a hover.
local smooth={core.."ulr_third_rail.street",core.."ulr_third_rail_mirror.street"}
local single=core.."ulr_third_rail_single.street"
local function smoothStyle(side,live)
 if side==1 and live==single then return single end
 return smooth[side]
end
local hybrid=core.."ulr_third_rail_hybrid.street"
local function count(list,limit,where)
 local n=#list
 assert(n<=limit,"large-"..where)
 if type(list)=="table" then
  for i in pairs(list)do
   assert(type(i)=="number" and i%1==0 and i>=1 and i<=n,"sparse-"..where)
  end
 end
 for i=1,n do assert(list[i]~=nil,"missing-"..where) end
 return n
end

local function endpoint(node,pos,changes,required,terminal)
 local system=api.engine.system
 local position=component(node,"BASE_NODE").position
 if terminal then
  -- Only a verified tram mate can keep a lane endpoint offset from the
  -- shared centre. Never move a node or remap a peer in this case.
  assert(terminal.node==node and near(terminal.pos,position,.01) and near(terminal.own.p,pos,.01)
   and changes[terminal.own.id] and required=="tram","tram-position")
 else
  assert(near(position,pos,.1),"node-position-"..node)
 end
 assert(detached(system.streetConnectorSystem.getConstructionEntityForNode(node)),"construction-node-"..node)
 local cfg=component(node,"BASE_NODE_CONFIG")
 if cfg==nil and not required then return end
 if cfg then assert(cfg.doubleSlipSwitch==false and not cfg.userModifiedLaneConnections and not cfg.userModifiedTrafficLightStates,
  "custom-junction-"..node) end
 local adjacent=system.streetSystem.getNodeSegments(node)
 local mapped={}
 for i=1,count(adjacent,4,"incident")do
  local arm=adjacent[i]
  assert(not mapped[arm] and arm>=0 and arm%1==0,"bad-incident-"..node)
  local c=component(arm,"BASE_EDGE")
  assert(c.node0==node or c.node1==node,"foreign-arm-"..arm)
  mapped[arm]=changes[arm] or arm
 end
 for old in pairs(changes)do assert(mapped[old],"missing-source-"..node) end
 if terminal then
  assert(#adjacent==3 and mapped[terminal.peer.id]==terminal.peer.id
   and mapped[terminal.street.id]==terminal.street.id,"tram-membership")
 end
 if not cfg then
  assert(required=="support" and #adjacent==1,"missing-junction-config")
  return
 end
 local refs=0
 local function remap(edge)
  if changes[edge] then refs=refs+1 end
  return assert(mapped[edge],"unmapped-"..short(edge).."-node-"..node)
 end
 local out=api.type.BaseNodeLaneConnectionAndEntity.new()
 out.entity=node
 local dest=out.comp
 local before=cfg.laneConnections
 local lanes,walks={},{}
 local n=count(before,256,"lanes")
 if n>0 then
  -- Some TF3 builds lack LaneConnection.new. In those builds ask a new
  -- component for typed copies. Never edit records read from the world.
  local made,initial=pcall(function()return api.type.LaneConnection.new()end)
  local copies
  if not made or not initial then
   dest.laneConnections=before
   copies=dest.laneConnections
   assert(copies~=before and #copies==n,"no-detached-lane-vector")
  end
  for i=1,n do
   local a=before[i]
   local b=copies and copies[i] or (i==1 and initial or api.type.LaneConnection.new())
   assert(b and b~=a,"no-detached-lane-"..i)
   b.segment0,b.segment1=remap(a.segment0),remap(a.segment1)
   b.lane0,b.lane1=a.lane0,a.lane1
   b.withRoad,b.withTram=a.withRoad,a.withTram
   lanes[i]=b
  end
 end
 for i=1,count(cfg.crosswalks,256,"crosswalks")do walks[i]=remap(cfg.crosswalks[i]) end
 dest.laneConnections=lanes
 dest.crosswalks=walks
 dest.trafficLightPreference=cfg.trafficLightPreference
 dest.trafficLightConfig=cfg.trafficLightConfig
 dest.doubleSlipSwitch=cfg.doubleSlipSwitch
 if cfg.userModifiedLaneConnections~=nil then dest.userModifiedLaneConnections=cfg.userModifiedLaneConnections end
 dest.userModifiedTrafficLightStates=cfg.userModifiedTrafficLightStates
 out.comp=dest
 return out,refs
end

-- Locate the cut by 3D arc length. Horizontal distance alone shifts the
-- boundary on a gradient. Piece order always follows the original edge.
local function cutAt(edge,distance,length)
 local prev,total,u=edge.p0,0
 for i=1,128 do
  local p=geometry.hermite(edge.p0,edge.p1,edge.t0,edge.t1,i/128)
  local x,y,z=p.x-prev.x,p.y-prev.y,p.z-prev.z
  local step=math.sqrt(x*x+y*y+z*z)
  if not u and total+step>=distance then u=(i-1+(distance-total)/step)/128 end
  total,prev=total+step,p
 end
 assert(math.abs(total-length)<.05 and distance>=5 and total-distance>=4.999 and u and u>0 and u<1,
  "unsafe-distance")
 return u
end

local function verifyPiece(seg,entity,a,b,part,style,c,player)
 local out=seg.comp
 assert(seg.entity==entity and seg.type==1 and seg.playerOwned.player==player,"piece-owner")
 assert(out.node0==a and out.node1==b and out.roadTemplate==style.."_template" and out.roadStyle==style,
  "piece-profile")
 assert(out.type==c.type and out.typeIndex==c.typeIndex and out.roadType==c.roadType and out.distance==c.distance
  and out.roadDevelopmentLocked==c.roadDevelopmentLocked and #out.objects==0,"piece-fields")
 assert(near(out.position0,part.p0,.01) and near(out.position1,part.p1,.01)
  and near(out.tangent0,part.t0,.001) and near(out.tangent1,part.t1,.001),"piece-geometry")
 assert(electric(out),"piece-electric")
 local originals,lanes=c.laneConfigs,out.laneConfigs
 local original,lane=originals[1],lanes[1]
 for _,k in ipairs({"forward","offset","height","width","speed"})do
  assert(original[k]==lane[k],"piece-lane-"..k)
 end
 for k,v in pairs(original.transportModes)do assert(lane.transportModes[k]==v,"lost-mode") end
 for k,v in pairs(lane.transportModes)do assert(original.transportModes[k]==v,"added-mode") end
 local src,dst=c.edgeDecorations,out.edgeDecorations
 assert(count(dst,16,"decorations")==#src,"piece-fences")
 for i,d in ipairs(src)do assert(d[1]==dst[i][1] and d[2]==dst[i][2],"piece-fence-"..i) end
end

local function control(test,stage,distance,trace)
 local id,c,plan=test.id,test.live,test.plan
 local nodes,edges,styles,configs,removed={},{},{},{},{}
 local first=plan.node==c.node0
 local runs=test.runs or {{id=id,live=c,owner=test.owner}}
 local removals={}
 -- Allocate every split node before any segment, including both ends
 -- of a track shared by two crossings. Curve parameters follow node0.
 for _,run in ipairs(runs)do
  local aux=run.live
  local edge={p0=aux.position0,p1=aux.position1,t0=aux.tangent0,t1=aux.tangent1}
  local cuts={}
  if stage=="crossing" then
   local p=run.item.plan
   local a,b=p.ends[aux.node0],p.ends[aux.node1]
   if a then cuts[1]=cutAt(edge,a.distance,p.length) end
   if b then cuts[#cuts+1]=cutAt(edge,p.length-b.distance,p.length) end
   assert((p.whole and #cuts==0) or #cuts==1 or (#cuts==2 and cuts[2]>cuts[1]),"crossing-order")
  elseif distance then
   cuts[1]=cutAt(edge,first and distance or plan.length-distance,plan.length)
  end
  run.pieces=#cuts>0 and geometry.splitMany(edge,cuts) or {edge}
  run.indices={aux.node0}
  for i=1,#cuts do
   local node=api.type.NodeAndEntity.new()
   node.entity=-#nodes-1
   node.comp.position=vec(run.pieces[i].p1)
   nodes[#nodes+1],run.indices[i+1]=node,node.entity
  end
  run.indices[#run.pieces+1]=aux.node1
 end
 for _,run in ipairs(runs)do
  local aux,indices=run.live,run.indices
  run.start=#edges
  removals[#removals+1]=run.id
  for i,part in ipairs(run.pieces)do
   local style=aux.roadStyle
   if stage=="crossing" then
    local ends=run.item.plan.ends
    if (i==1 and ends[aux.node0]) or (i==#run.pieces and ends[aux.node1]) then style=gap
    else style=run.style end
   elseif stage=="profile" then
    if (i==1)==first then style=gap
    else style=assert(smoothStyle(plan.side,c.roadStyle),"unknown-side") end
   elseif stage=="combined" or stage=="approach" or stage=="branch" then
    if (i==1)==first then style=gap elseif test.singleRemainder then style=single end
   elseif stage=="support" then style=single
   elseif stage=="connector" then style=gap
   elseif stage=="orientation" then style=assert(smoothStyle(plan.side,c.roadStyle),"unknown-side") end
   if stage=="profile" or test.active then
    assert(api.res.streetTemplateRep.find(style.."_template")>=0 and api.res.streetStyleRep.find(style)>=0,
     "profile-unavailable-"..style)
   end
   local index=run.start+i
   styles[index]=style
   edges[index]=segment(-#nodes-index,indices[i],indices[i+1],part,aux,run.owner,false,style)
  end
 end
 local link=test.link
 local linkEdge,linkEnd
 if link then
  local aux=link.live
  linkEdge={p0=aux.position0,p1=aux.position1,t0=aux.tangent0,t1=aux.tangent1}
  linkEnd=aux.node0==plan.node and aux.node1 or aux.node0
  assert((aux.node0==plan.node or aux.node1==plan.node) and linkEnd~=c.node0 and linkEnd~=c.node1,
   "ambiguous-shared-node")
  removals[2]=link.id
  styles[3]=gap
  edges[3]=segment(-4,aux.node0,aux.node1,linkEdge,aux,link.owner,true)
 end
 local extras=test.extras or {}
 for _,extra in ipairs(extras)do
  local aux=extra.live
  local i=#edges+1
  extra.index=i
  extra.part={p0=aux.position0,p1=aux.position1,t0=aux.tangent0,t1=aux.tangent1}
  removals[#removals+1]=extra.id
  styles[i]=extra.style or single
  edges[i]=segment(-#nodes-i,aux.node0,aux.node1,extra.part,aux,extra.owner,false,styles[i])
 end
 -- Rebuild each affected node once. All of its old edge references must
 -- map to the incident output pieces, including shared support edits.
 local refs,mapping,checks=0,{},{}
 local byNode,order={},{}
 local function register(node,pos,old,new,required,terminal)
  local entry=byNode[node]
  if not entry then
   entry={pos=pos,changes={},ids={}}
   byNode[node]=entry
   order[#order+1]=node
  end
  assert(not entry.terminal and not entry.changes[old] and near(entry.pos,pos,.1),"ambiguous-endpoint")
  if terminal and terminal.node==node then
   assert(#entry.ids==0 and terminal.own.id==old and required=="support","shared-tram-edit")
   required,entry.terminal="tram",terminal
  end
  entry.changes[old]=new
  entry.ids[#entry.ids+1]=new
  if entry.required~="split" then entry.required=required or entry.required end
 end
 local required=test.active and distance and "split" or (stage=="support" or test.pairedEdit) and "support" or nil
 for _,run in ipairs(runs)do
  local aux=run.live
  register(aux.node0,aux.position0,run.id,edges[run.start+1].entity,required,test.streetEnd)
  register(aux.node1,aux.position1,run.id,edges[run.start+#run.pieces].entity,required,test.streetEnd)
 end
 if link then
  register(link.live.node0,linkEdge.p0,link.id,-4,"split")
  register(link.live.node1,linkEdge.p1,link.id,-4,"split")
 end
 for _,extra in ipairs(extras)do
  local aux,new=extra.live,edges[extra.index].entity
  register(aux.node0,aux.position0,extra.id,new,"support",extra.item.streetEnd)
  register(aux.node1,aux.position1,extra.id,new,"support",extra.item.streetEnd)
 end
 for _,node in ipairs(order)do
  local entry=byNode[node]
  local cfg,n=endpoint(node,entry.pos,entry.changes,entry.required,entry.terminal)
  if cfg then
   configs[#configs+1],removed[#removed+1]=cfg,node
   checks[#checks+1]=entry.changes
   refs=refs+n
   mapping[#mapping+1]=node..":"..table.concat(entry.ids,"/")
  end
 end
 if stage=="unmapped" then
  assert(refs==0 and #configs>0,"unsafe-omission")
  configs,removed,mapping={},{},{}
 end
 local problem=planner.proposalProblem(nodes,edges,removals,{},configs)
 assert(not problem,problem)
 local proposal=api.type.SimpleProposal.new()
 local street=proposal.streetProposal
 street.nodesToAdd=nodes
 street.edgesToAdd=edges
 street.edgesToRemove=removals
 street.nodeConfigsToAdd=configs
 street.nodeConfigsToRemove=removed
 street=proposal.streetProposal
 local function clean(obj,keys)
  for _,k in ipairs(keys)do for _ in pairs(obj[k])do error("collateral-"..k) end end
 end
 clean(proposal,{"old2new","constructionsToAdd","constructionsToRemove"})
 clean(street,{"nodesToRemove","node2rcType","edgeObjectsToAdd","edgeObjectsToRemove"})
 -- Pin vector owners as well as their records through native validation.
 local typedNodes,typedEdges,typedConfigs=street.nodesToAdd,street.edgesToAdd,street.nodeConfigsToAdd
 assert(count(typedNodes,32,"nodes")==#nodes and count(typedEdges,48,"edges")==#edges
  and count(street.edgesToRemove,16,"remove")==#removals,"proposal-count")
 for i,old in ipairs(removals)do assert(street.edgesToRemove[i]==old,"remove-id") end
 for _,run in ipairs(runs)do
  for i,part in ipairs(run.pieces)do
   local index=run.start+i
   local a,b=run.indices[i],run.indices[i+1]
   if i<#run.pieces then
    local node=typedNodes[-b]
    assert(node.entity==b and near(node.comp.position,part.p1,.01),"split-node")
   end
   verifyPiece(typedEdges[index],-#nodes-index,a,b,part,styles[index],run.live,test.player)
  end
 end
 if link then verifyPiece(typedEdges[3],-4,link.live.node0,link.live.node1,linkEdge,gap,link.live,test.player) end
 for _,extra in ipairs(extras)do
  local aux,i=extra.live,extra.index
  verifyPiece(typedEdges[i],-#nodes-i,aux.node0,aux.node1,extra.part,styles[i],aux,test.player)
 end
 assert(count(typedConfigs,32,"configs")==#configs and count(street.nodeConfigsToRemove,32,"removals")==#configs,
  "config-count")
 for i,node in ipairs(removed)do
  local out=typedConfigs[i]
  assert(street.nodeConfigsToRemove[i]==node and out.entity==node,"config-node")
  test.verify(component(node,"BASE_NODE_CONFIG"),out.comp,checks[i])
 end
 local ctx=api.type.Context.new()
 ctx.player=test.player
 assert(ctx.player==test.player,"player-copy")
 trace(stage,"request","distance="..tostring(distance or 0).." styles="..table.concat(styles,",")
  .." configs="..#configs.." refs="..refs.." map="..table.concat(mapping,",")
  .." readback=true electric=true fences="..#c.edgeDecorations)
 local data=api.engine.util.proposal.makeProposalData(proposal,ctx)
 local state=assert(data.errorState,"missing-error-state")
 local ok,tn=pcall(transport,data,edges)
 local readable,details,collision=pcall(collisionDetails,data)
 local unknown=type(state.critical)~="boolean" or not state.messages or not state.warnings
  or not readable or details:find("?",1,true) or type(data.costs)~="number" or data.costs%1~=0
 local status=(state.critical or (state.messages and #state.messages>0)) and "rejected"
  or unknown and "unknown" or (collision or #state.warnings>0) and "warning" or "accepted"
 trace(stage,status,"distance="..tostring(distance or 0).." critical="..short(state.critical)
  .." messages="..messages(state.messages).." warnings="..messages(state.warnings).." quote="..short(data.costs)
  .." "..(readable and details or "collisionInfo=unreadable").." electricNetworks="..(ok and tn or "?"))
 if test.active then
  if stage=="crossing" and status=="rejected" and not unknown and not collision
   and #state.warnings==0 and data.costs>=0 and data.costs<math.huge then
   -- Only an explicit native rejection permits another local clearance
   -- measurement. A Lua failure or ambiguous verdict cannot trigger it.
   error({crossingRejected=true},0)
  end
  assert(status=="accepted","verdict-"..status)
  assert(data.costs>=0 and data.costs<math.huge,"invalid-quote")
  assert(ok and tn==#edges.."/"..#edges,"unverified-electric-networks")
  -- Keep typed input vectors alive through synchronous dispatch. The
  -- asynchronous observer receives only a detached copy of the geometry.
  local expected
  for index,run in ipairs(runs)do
   local output={}
   for i,part in ipairs(run.pieces)do
    output[i]={node0=run.indices[i],node1=run.indices[i+1],p0=geometry.copy(part.p0),p1=geometry.copy(part.p1),
     t0=geometry.copy(part.t0),t1=geometry.copy(part.t1),template=styles[run.start+i].."_template"}
   end
   if index==1 then expected=output else run.item.expected=output end
  end
  if link then
   link.item.expected={{node0=link.live.node0,node1=link.live.node1,p0=geometry.copy(linkEdge.p0),
    p1=geometry.copy(linkEdge.p1),t0=geometry.copy(linkEdge.t0),t1=geometry.copy(linkEdge.t1),template=gap.."_template"}}
  end
  for _,extra in ipairs(extras)do
   local aux,part=extra.live,extra.part
   extra.item.expected={{node0=aux.node0,node1=aux.node1,p0=geometry.copy(part.p0),p1=geometry.copy(part.p1),
    t0=geometry.copy(part.t0),t1=geometry.copy(part.t1),template=styles[extra.index].."_template"}}
  end
  return proposal,ctx,{nodes,edges,configs,removed,street,typedNodes,typedEdges,typedConfigs,removals,link,extras,runs},data.costs,expected
 end
 return status=="accepted",refs==0 and #configs>0
end

-- R32 calls only after a matched native Apply and a fresh world check.
-- Validate the exact final command once. Never send a control or retry.
local function eligible(item,c)
 local id=item.live
 local player=api.engine.util.getPlayer()
 local owner=component(id,"PLAYER_OWNED")
 assert(type(player)=="number" and player>=0 and player%1==0 and owner and owner.player==player,"owner")
 assert(detached(api.engine.system.streetConnectorSystem.getConstructionEntityForEdge(id)),"construction")
 assert(count(c.objects,0,"objects")==0 and count(c.edgeDecorations,16,"fences")<=16,"attachments")
 item.player=player
 return owner,player
end

-- Both the single R45 path and a multi-action proposal validate the
-- original turnout plan, never an inferred cut at the other endpoint.
local function fixedStyle(item,c,plan)
 assert(plan.node==c.node0 or plan.node==c.node1,"invalid-boundary")
 assert(plan.distance>=5 and plan.length-plan.distance>=5,"invalid-room")
 if item.action=="combined" or item.action=="approach" then
  assert(plan.degree==4 and plan.length<=256 and plan.distance==math.min(7,plan.length-5)
   and smoothStyle(plan.side,c.roadStyle)==c.roadStyle,"invalid-approach")
  if item.action=="combined" then
   assert(item.link.live==plan.link and plan.link~=item.live and item.link.action=="connector","invalid-link")
  else
   assert(component(plan.link,"BASE_EDGE").roadTemplate==gap.."_template","lost-connector-gap")
  end
 elseif item.action=="branch" then
  local minimum=math.max(5,math.ceil(plan.hit))
  assert(plan.degree==3 and item.branch and plan.node==item.branch.node and plan.length<=256
   and smoothStyle(plan.side,c.roadStyle)==c.roadStyle and plan.hit>0 and plan.length-minimum>=5
   and plan.distance==math.min(minimum+3,plan.length-5),"invalid-branch")
 else
  assert(item.action=="split" and (plan.degree==3 or plan.degree==4) and plan.side==item.desired,
   "invalid-boundary")
 end
 return assert(smoothStyle(plan.side,c.roadStyle),"unknown-side")
end

function M.prepare(item,c,plan,verify,trace)
 local id=item.live
 local owner,player=eligible(item,c)
 local approach=item.action=="combined" or item.action=="approach"
 local split=item.action=="split" or approach or item.action=="branch" or item.action=="crossing"
 assert(split or item.action=="support" or item.action=="connector" or item.action=="orientation","unknown-action")
 local link,runs
 if item.action=="crossing" then
  local batch=item.crossing
  assert(not item.link and not item.singleRemainder and (batch.merged or (not item.orientations and not item.extras))
   and batch and batch.arms[1]==item and #batch.arms<=16,"mixed-crossing")
  runs={}
  local seen={}
  for i,other in ipairs(batch.arms)do
   local p=other.plan
   local aux=component(other.live,"BASE_EDGE")
   local holder,secondPlayer=eligible(other,aux)
   assert(not seen[other.live] and secondPlayer==player and plan.margin==p.margin,"crossing-identity")
   seen[other.live]=true
   assert(other.action=="crossing"
    and (p.margin==1 or p.margin==2 or p.margin==3 or p.margin==4 or p.margin==5 or p.margin==19)
    and (aux.roadStyle==smooth[1] or aux.roadStyle==smooth[2] or aux.roadStyle==single)
    and ((batch.road and not batch.merged and not other.fixed and not p.side and not p.whole
     and aux.roadTemplate==other.roadTarget and aux.roadStyle.."_template"==other.roadTarget)
     or (not batch.road and aux.roadStyle==c.roadStyle)),"invalid-crossing")
   local style=aux.roadStyle
   local fixed=other.fixed
   if fixed then
    assert(fixed.live==other.live and not fixed.supportBlock and batch.merged,"invalid-fixed")
    if p.whole then
     assert(fixed.action=="connector" and fixed.connector and not next(p.ends),"invalid-connector")
     style=gap
    else
     local q=fixed.plan
     assert(p.ends[q.node].fixed==q.distance and math.abs(q.length-p.length)<.05,"invalid-cut")
     style=fixedStyle(fixed,aux,q)
     if fixed.action=="combined" then
      assert(batch.byLive[q.link].fixed==fixed.link,"missing-link")
     end
     if other.survivor then
      assert((fixed.action=="combined" or fixed.action=="approach" or fixed.action=="branch")
       and style==smooth[1] and other.source.template==core.."ulr_light_rail.street_template","invalid-survivor")
      style=single
     end
    end
   elseif p.side then
    assert(other.paired==p.side and other.desired==p.side and smooth[p.side],"crossing-orientation")
    style=smoothStyle(p.side,style)
   end
   if not p.whole then
    assert(p.length>=10 and p.length<=256 and p.ends[p.node],"invalid-run")
    local used=0
    for node,cut in pairs(p.ends)do
     assert(node==aux.node0 or node==aux.node1,"invalid-end")
     if cut.fixed then
      assert(fixed and node==fixed.plan.node and cut.distance==fixed.plan.distance,"invalid-fixed-end")
     else
      local snap=batch.byNode[node]
      assert((batch.road and other.source.template==other.roadTarget or other.source.template==core.."ulr_light_rail.street_template")
       and snap.confirmed and snap.tracks[other.live].reach==cut.reach
       and cut.distance==math.max(5,cut.reach+p.margin),"invalid-crossing-end")
     end
     used=used+cut.distance
    end
    assert(p.length-used>=5,"crossing-room")
   end
   runs[i]={id=other.live,live=aux,owner=holder,item=other,style=style}
  end
 elseif split then
  fixedStyle(item,c,plan)
  if item.action=="combined" then
   local other=item.link
   local aux=component(other.live,"BASE_EDGE")
   local holder,secondPlayer=eligible(other,aux)
   assert(secondPlayer==player,"link-player")
   link={id=other.live,live=aux,owner=holder,item=other}
  end
 end
 local extras,seen={},{[id]=true}
 for _,run in ipairs(runs or {})do seen[run.id]=true end
 if link then seen[link.id]=true end
 if item.singleRemainder or item.action=="support" or item.extras then
  assert(api.res.streetTemplateRep.find(single.."_template")>=0 and api.res.streetStyleRep.find(single)>=0,
   "single-unavailable")
  local function checkSingle(other,aux)
   assert(other.supportEligible and other.source.template==core.."ulr_light_rail.street_template"
    and aux.roadStyle==smooth[1] and aux.roadTemplate==smooth[1].."_template","unsafe-single")
  end
  if item.singleRemainder or item.action=="support" then
   assert(approach or item.action=="branch" or item.action=="support","unsupported-primary")
   checkSingle(item,c)
  end
  for i,other in ipairs(item.extras or {})do
   assert(i<=(link and 14 or 15) and not seen[other.live] and not other.action,"unsafe-extra")
   seen[other.live]=true
   local aux=component(other.live,"BASE_EDGE")
   checkSingle(other,aux)
   local holder,secondPlayer=eligible(other,aux)
   assert(secondPlayer==player,"support-player")
   extras[i]={id=other.live,live=aux,owner=holder,item=other}
  end
 end
 local function orientation(other,aux)
  if other.requiresSplit then
   local retained=item
   if runs then
    retained=nil
    for _,run in ipairs(runs)do
     if run.id==other.requiresSplit then retained=run.item.fixed end
    end
   end
   assert(retained and retained.live==other.requiresSplit and retained.action=="split"
    and retained.plan.degree==3,"orientation-missing-split")
  end
  local side=other.plan.side
  local style=assert(smooth[side],"orientation-side")
  assert(other.action=="orientation" and other.pairedEdit and other.paired==side and other.desired==side
   and other.source.template==core.."ulr_light_rail.street_template"
   and aux.roadStyle==smooth[3-side] and aux.roadTemplate==aux.roadStyle.."_template","orientation-profile")
  assert(api.res.streetTemplateRep.find(style.."_template")>=0 and api.res.streetStyleRep.find(style)>=0,
   "orientation-unavailable")
  return style
 end
 if item.pairedEdit then orientation(item,c) end
 for _,other in ipairs(item.orientations or {})do
  assert(#extras<(link and 14 or 15) and not seen[other.live],"duplicate-orientation")
  seen[other.live]=true
  local aux=component(other.live,"BASE_EDGE")
  local style=orientation(other,aux)
  local holder,secondPlayer=eligible(other,aux)
  assert(secondPlayer==player,"orientation-player")
  extras[#extras+1]={id=other.live,live=aux,owner=holder,item=other,style=style}
 end
 local test={id=id,live=c,owner=owner,player=player,plan=plan,verify=verify,active=true,link=link,
  extras=extras,singleRemainder=item.singleRemainder,streetEnd=item.streetEnd,pairedEdit=item.pairedEdit,runs=runs}
 return control(test,item.action=="split" and "profile" or item.action,split and plan.distance or nil,function(stage,status,msg)
  trace(status=="request" and "request" or "verdict","edge="..id.." case="..stage.." status="..status.." "..msg)
 end)
end

function M.newR31(log)
 local trial=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_trial.lua"
 local verify=require("mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_split.lua").checkEndpointConfig
 local seen,attempts,reads={},0,0
 return function(serial,selected)
  if #selected<1 or #selected>16 then return end
  for _,id in ipairs(selected)do
   if reads>=64 or attempts>=12 then return end
   if not seen[id] then
    reads=reads+1
    seen[id]=true
    local function trace(stage,status,msg)
     log("[ULR R31b] sample="..serial.." edge="..short(id).." stage="..stage.." status="..status.." "..msg.." sent=false")
    end
    local function run()
     assert(type(id)=="number" and id>=0 and id%1==0,"invalid-id")
     local c=component(id,"BASE_EDGE")
     assert(c and (c.roadStyle==smooth[1] or c.roadStyle==smooth[2] or c.roadStyle==single or c.roadStyle==hybrid)
      and c.roadTemplate==c.roadStyle.."_template","unsupported-profile")
     assert(c.type==api.type.enum.BaseEdgeType.NORMAL and c.roadType==api.type.enum.RoadType.TRACK
      and math.abs(c.distance-5)<.001 and electric(c),"unsupported-track")
     assert(count(c.objects,0,"objects")==0 and count(c.edgeDecorations,16,"fences")<=16,"attachments")
     local player=api.engine.util.getPlayer()
     local owner=component(id,"PLAYER_OWNED")
     assert(player>=0 and owner and owner.player==player,"owner")
     assert(detached(api.engine.system.streetConnectorSystem.getConstructionEntityForEdge(id)),"construction")
     local plan,reason,projection=trial.plan(id,c,selected)
     if projection and projection.live then
      trace("projection","measured","live="..projection.live.." ordinary="..short(projection.ordinary)
       .." mirror="..short(projection.mirror))
     end
     assert(plan,reason)
     assert(plan.node==c.node0 or plan.node==c.node1,"junction-node")
     assert(plan.degree==2 or plan.degree==3 or plan.degree==4,"junction-degree")
     assert(plan.distance>=5 and plan.length-plan.distance>=5,"boundary")
     attempts=attempts+1
     trace("plan","ready","degree="..plan.degree.." junction="..plan.node.." length="..plan.length
      .." distance="..plan.distance.." inside="..short(plan.inside).." side="..short(plan.side))
     local test={id=id,live=c,owner=owner,player=player,plan=plan,verify=verify}
     local function probe(stage,distance)
      local ok,accepted,omit=pcall(control,test,stage,distance,trace)
      if not ok then trace(stage,"error","reason="..short(accepted));return false end
      return accepted,omit
     end
     if not probe("baseline") then return end
     local outer,omit=probe("outer",plan.distance)
     if plan.degree==3 and plan.inside and plan.inside>=5 and plan.inside<plan.distance then
      probe("inside",plan.inside)
     end
     if plan.degree~=2 then
      if omit then probe("unmapped",plan.distance)
      else trace("unmapped","skip","reason=unsafe-or-identical") end
      if outer then probe("profile",plan.distance)
      else trace("profile","skip","reason=outer-not-accepted") end
     end
    end
    local ok,why=pcall(run)
    if not ok then trace("plan","skip","reason="..short(why)) end
   end
  end
 end
end
return M

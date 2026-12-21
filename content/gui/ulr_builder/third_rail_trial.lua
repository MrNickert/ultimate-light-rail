-- R31b validation only. Select one existing edge, never a neighbouring edit.
-- A junction trial requires a direct connector from a turnout to a crossing.
local core="mrnickert_ultimate_metro::/"
local geometry=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local windows=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_windows.lua"
local M={}
local profiles={
 [core.."ulr_light_rail.street"]="overhead",
 [core.."ulr_third_rail.street"]="ordinary",
 [core.."ulr_third_rail_single.street"]="ordinary",
 [core.."ulr_third_rail_mirror.street"]="mirror",
 [core.."ulr_third_rail_gap.street"]="gap",
 [core.."ulr_third_rail_hybrid.street"]="hybrid",
}

local function valid(id)
 return type(id)=="number" and id>=0 and id<2^53 and id%1==0
end
local function detached(id)return id==nil or (type(id)=="number" and id<0)end
local function dist(p,q)
 return math.sqrt((p.x-q.x)^2+(p.y-q.y)^2+(p.z-q.z)^2)
end
local function unit(t)
 local h=math.sqrt(t.x*t.x+t.y*t.y)
 assert(h>1e-6 and h<1e6 and math.abs(t.z)<1e6,"tangent")
 return {x=t.x/h,y=t.y/h,z=t.z/h}
end
local function dot(a,b)return a.x*b.x+a.y*b.y end
local function aligned(a,b,sign)
 return sign*dot(a,b)>=.9995 and math.abs(a.z-sign*b.z)<=.04
end
local function straight(e)
 local v=unit({x=e.p1.x-e.p0.x,y=e.p1.y-e.p0.y,z=e.p1.z-e.p0.z})
 return dot(unit(e.t0),v)>=.9995 and dot(unit(e.t1),v)>=.9995
end
local function length3d(e)
 local prev,length=e.p0,0
 for i=1,256 do
  local p=geometry.hermite(e.p0,e.p1,e.t0,e.t1,i/256)
  local t=geometry.hermiteDerivative(e.p0,e.p1,e.t0,e.t1,i/256)
  assert(dot(unit(t),unit(e.t0))>.95,"curved-through")
  length,prev=length+dist(prev,p),p
 end
 assert(length>=10 and length<=256,"length")
 return length
end

local function neighbourhood(id,live,road)
 local engine,ct,enum=api.engine,api.type.ComponentType,api.type.enum
 local sys=engine.system
 local player=engine.util.getPlayer()
 assert(valid(player),"player")
 local edges,groups={},{}
 local function read(k)
  if edges[k] then return edges[k] end
  assert(valid(k) and (not engine.entityExists or engine.entityExists(k)),"stale-arm")
  local c=k==id and live or engine.getComponent(k,ct.BASE_EDGE)
  assert(c and profiles[c.roadStyle] and c.roadTemplate==c.roadStyle.."_template"
   and c.type==enum.BaseEdgeType.NORMAL and c.roadType==enum.RoadType.TRACK,"unsupported-arm")
  assert(valid(c.node0) and valid(c.node1) and c.node0~=c.node1,"arm-nodes")
  assert(detached(sys.streetConnectorSystem.getConstructionEntityForEdge(k)),"construction-arm")
  -- Only the edited edge must be clear of signals. Other arms are evidence.
  if k==id then
   local owner=engine.getComponent(k,ct.PLAYER_OWNED)
   local lane=c.laneConfigs[1]
   assert(owner and owner.player==player and #c.objects==0,"owner-or-objects")
   assert(#c.laneConfigs==1 and math.abs(lane.speed-110/3.6)<.001
    and lane.transportModes[enum.TransportMode.ELECTRIC_TRAIN]
    and lane.transportModes[enum.TransportMode.ELECTRIC_TRAM_TRACK],"electric-lane")
  end
  local e={id=k,node0=c.node0,node1=c.node1,p0=geometry.copy(c.position0),p1=geometry.copy(c.position1),
   t0=geometry.copy(c.tangent0),t1=geometry.copy(c.tangent1),profile="gap"}
  edges[k]=e
  return e
 end
 local function group(node,allowEnd)
  if groups[node] then return groups[node] end
  assert(not engine.entityExists or engine.entityExists(node),"stale-node")
  local n=assert(engine.getComponent(node,ct.BASE_NODE),"missing-node")
  local cfg=engine.getComponent(node,ct.BASE_NODE_CONFIG)
  assert(not cfg or (cfg.doubleSlipSwitch==false and not cfg.userModifiedLaneConnections
   and not cfg.userModifiedTrafficLightStates),"custom-junction")
  assert(detached(sys.streetConnectorSystem.getConstructionEntityForNode(node)),"construction-node")
  local list=sys.streetSystem.getNodeSegments(node)
  assert(#list>=(allowEnd and 1 or 2) and #list<=4,"degree")
  -- Only a pre/post confirmed road crossing has a two-track axis
  -- opposite a turnout. Retain the native degree everywhere else.
  if road and road.node==node then
   assert(road.confirmed and #list==4 and road.tracks[id],"road-membership")
   local tracks,seen={},{}
   for i=1,4 do
    local k=list[i]
    assert(not seen[k] and (road.tracks[k] or road.roads[k]),"road-arm")
    seen[k]=true
    if road.tracks[k] then tracks[#tracks+1]=k end
   end
   assert(#tracks==2,"road-track")
   list=tracks
  end
  local arms,seen={},{}
  for i=1,#list do
   local e=read(list[i])
   assert(e.node0==node or e.node1==node,"foreign-arm")
   local out=e.node0==node and e or geometry.reverse(e)
   local far=e.node0==node and e.node1 or e.node0
   assert(not seen[far] and dist(out.p0,n.position)<=.1,"arm-position")
   seen[far]=true
   arms[i]={edge=e,far=far,t=unit(out.t0)}
  end
  groups[node]=arms
  return arms
 end
 return read(id),group
end

local function separate(arms,e)
 local host,others=nil,{}
 for _,a in ipairs(arms)do
  if a.edge==e then host=a else others[#others+1]=a end
 end
 return assert(host,"missing-membership"),others
end

-- Each end of the diagonal must have exactly one pair aligned with the
-- through track. Reject fans, a stem selected as the base, and the crossing
-- arm facing away from the connector.
local function turnout(arms,link)
 local branch,base=separate(arms,link)
 assert(#base==2 and aligned(base[1].t,base[2].t,-1),"turnout-axis")
 if dot(base[1].t,branch.t)<0 then base[1],base[2]=base[2],base[1] end
 assert(aligned(base[1].t,branch.t,1) and straight(base[1].edge),"turnout-leg")
 return base[1]
end
local function crossing(arms,link)
 local diagonal,other=separate(arms,link)
 local reverse,base=nil,{}
 for _,a in ipairs(other)do
  if aligned(diagonal.t,a.t,-1) then
   assert(not reverse,"ambiguous-axis")
   reverse=a
  else base[#base+1]=a end
 end
 assert(reverse and #base==2 and aligned(base[1].t,base[2].t,-1),"crossing-axis")
 if dot(base[1].t,diagonal.t)<0 then base[1],base[2]=base[2],base[1] end
 local cosine=dot(base[1].t,diagonal.t)
 assert(cosine>=.80 and cosine<.9982,"crossing-angle")
 return base[1],math.acos(cosine),reverse
end
local function clearance(joint,e,group)
 local target,others=separate(joint,e)
 local connector
 for _,arm in ipairs(others)do
  if dot(arm.t,target.t)>.79 then
   assert(not connector,"ambiguous-connector")
   connector=arm
  end
 end
 assert(connector,"no-connector")
 local link=connector.edge
 local remote=group(connector.far)
 local base=turnout(#joint==3 and joint or remote,link)
 local through,angle=crossing(#joint==4 and joint or remote,link)
 assert((#joint==3 and base or through).edge==e and dot(base.t,through.t)<=-.9995,"wrong-axis")
 -- Match planner.switchZone and planner.junctionRoom for native track.
 if #joint==3 then
  local radius=geometry.radius(link.p0,link.p1,link.t0,link.t1)
  assert(radius>0 and radius<math.huge,"branch-radius")
  return math.max(5,math.min(150,math.sqrt(2*radius*5))),connector.far
 end
 return math.max(5,1.5/math.tan(angle)),connector.far
end

local function plan(id,live,projection,road)
 local profile=profiles[live.roadStyle]
 assert(profile=="ordinary" or profile=="mirror" or profile=="hybrid","unsupported-profile")
 local e,group=neighbourhood(id,live,road)
 local node,far=e.node0,e.node1
 local joint,endArms=group(node),group(far)
 if #joint==2 then joint,endArms,node,far=endArms,joint,far,node end
 assert(#endArms==2,"two-junctions")
 local last,other=separate(endArms,e)
 assert(aligned(last.t,other[1].t,-1) and straight(e),"not-through")
 local length=length3d(e)
 if #joint==2 then
  local first,nextArms=separate(joint,e)
  assert(aligned(first.t,nextArms[1].t,-1),"not-through")
  return {node=e.node0,length=length,degree=2,distance=length/2}
 end
 local room,otherNode=clearance(joint,e,group)
 -- Only the target conductor is projected. Neutral neighbours still supply
 -- their running paths. Never infer a missing arm from a truncated snapshot.
 local edges,degrees={},{}
 for _,arms in ipairs({joint,endArms})do
  for _,arm in ipairs(arms)do
   if arm.edge~=e then edges[#edges+1]=arm.edge end
   local n=#api.engine.system.streetSystem.getNodeSegments(arm.far)
   assert(n>=1 and n<=4,"remote-degree")
   degrees[arm.far]=n
  end
 end
 degrees[node],degrees[far]=#joint,#endArms
 edges[#edges+1]=e
 -- A smooth conductor can already be on the wrong side. Evaluate both
 -- projections independently on the detached edge before accepting either.
 projection.live=profile
 local function project(name)
  e.profile=name
  local result,why=windows.plan(edges,degrees)
  assert(result,why)
  if #result.edges==0 then return "clear" end
  local item=result.edges[1]
  if #result.edges~=1 or item.id~=id or #item.cuts~=1 then return "ambiguous-hit" end
  local cut=item.cuts[1]
  return "hit",node==e.node0 and cut.finish or item.length-cut.start
 end
 local chosen,finish,invalid
 for side,name in ipairs({"ordinary","mirror"})do
  local ok,status,boundary=pcall(project,name)
  projection[name]=ok and status or "unknown"
  if not ok then invalid=tostring(status)
  elseif status=="ambiguous-hit" or (chosen and status=="hit") then invalid="ambiguous-hit"
  elseif status=="hit" then chosen,finish=side,boundary end
 end
 assert(not invalid,invalid)
 assert(chosen,"no-hit-"..profile)
 local distance=math.ceil(math.max(room,finish))
 assert(distance>=5 and length-distance>=5,"no-room")
 return {degree=#joint,node=node,otherNode=otherNode,side=chosen,length=length,distance=distance,
  inside=#joint==3 and finish>=5 and finish<room and finish or nil}
end

-- The approach is the continuation of the diagonal, not either through
-- rail. Its curvature is intentional. Measure the same 3D curve as cutAt.
local function approach(id,live,connectorId,road)
 local profile=profiles[live.roadStyle]
 assert(profile=="ordinary" or profile=="mirror","approach-profile")
 local e,group=neighbourhood(id,live,road)
 local node,far=e.node0,e.node1
 local joint,endArms=group(node),group(far)
 if #joint==2 then joint,endArms,node,far=endArms,joint,far,node end
 assert(#joint==4 and #endArms==2,"approach-degree")
 local last,other=separate(endArms,e)
 assert(aligned(last.t,other[1].t,-1),"approach-end")
 local connector
 for _,arm in ipairs(joint)do
  if arm.edge.id==connectorId then connector=arm end
 end
 assert(connector,"approach-link")
 local through,_,reverse=crossing(joint,connector.edge)
 local base=turnout(group(connector.far),connector.edge)
 assert(reverse.edge==e and dot(base.t,through.t)<=-.9995,"approach-axis")
 local prev,length=e.p0,0
 for i=1,128 do
  local p=geometry.hermite(e.p0,e.p1,e.t0,e.t1,i/128)
  unit(geometry.hermiteDerivative(e.p0,e.p1,e.t0,e.t1,i/128))
  length,prev=length+dist(prev,p),p
 end
 assert(length>=10 and length<=256,"approach-length")
 return {degree=4,node=node,side=profile=="ordinary" and 1 or 2,length=length,distance=math.min(7,length-5),link=connectorId,otherNode=connector.far}
end

function M.approach(id,live,connectorId,road)
 local ok,result=pcall(approach,id,live,connectorId,road)
 if not ok then return nil,tostring(result):match("([^:]+)$") or "invalid" end
 return result
end

-- Measure only the actual hood against the other running paths. The
-- original switch window already includes the half-metre safety margin.
local function branch(id,live,road)
 local profile=profiles[live.roadStyle]
 assert(profile=="ordinary" or profile=="mirror","branch-profile")
 local e,group=neighbourhood(id,live,road)
 local node,far=e.node0,e.node1
 local joint,endArms=group(node,true),group(far,true)
 if #joint~=3 then joint,endArms,node,far=endArms,joint,far,node end
 assert(#joint==3 and #endArms<=2,"branch-degree")
 local base=turnout(joint,e)
 local last,other=separate(endArms,e)
 if #other==1 then assert(aligned(last.t,other[1].t,-1),"branch-end") end
 local edges,degrees={},{[node]=3,[far]=#endArms}
 local stem
 for _,arms in ipairs({joint,endArms})do
  for _,arm in ipairs(arms)do
   if arm.edge~=e then
    if arms==joint and arm~=base then stem=arm.far end
    local n=#api.engine.system.streetSystem.getNodeSegments(arm.far)
    assert(n>=1 and n<=4,"branch-remote")
    degrees[arm.far]=n
    edges[#edges+1]=arm.edge
   end
  end
 end
 e.profile=profile
 edges[#edges+1]=e
 local result,why=windows.plan(edges,degrees)
 assert(result,why)
 assert(#result.edges>0,"branch-clear")
 local item=result.edges[1]
 assert(#result.edges==1 and item.id==id and #item.cuts==1,"branch-ambiguous")
 local cut=item.cuts[1]
 local hit=node==e.node0 and cut.finish or item.length-cut.start
 local minimum=math.max(5,math.ceil(hit))
 assert(item.length<=256 and item.length-minimum>=5,"branch-no-room")
 -- Add clearance only when the original cut fits. Keep the final five metres smooth.
 local distance=math.min(minimum+3,item.length-5)
 return {degree=3,node=node,far=far,base=base.far,stem=stem,side=profile=="ordinary" and 1 or 2,
  length=item.length,hit=hit,distance=distance}
end

function M.branch(id,live,road)
 local ok,result=pcall(branch,id,live,road)
 if not ok then return nil,tostring(result):match("([^:]+)$") or "invalid" end
 return result
end

function M.plan(id,live,selected,road)
 local projection={}
 local ok,result=pcall(plan,id,live,projection,road)
 if not ok then return nil,tostring(result):match("([^:]+)$") or "invalid",projection end
 return result,nil,projection
end
return M

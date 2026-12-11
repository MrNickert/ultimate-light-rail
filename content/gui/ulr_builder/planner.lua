-- ULR-only planner. Parallelism's MIT geometry is used; roads, arbitrary counts,
-- junction replacement and automatic bulldozing are deliberately not imported.
local G=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local M={RAIL="mrnickert_ultimate_metro::/ulr_light_rail.street_template",DISTANCE=6}
local function xyz(p)return{x=p.x,y=p.y,z=p.z}end
local function len(v)return math.sqrt(v.x*v.x+v.y*v.y+v.z*v.z)end
local function distance(a,b)return len{x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}end
local function finite(n)return type(n)=="number"and n==n and math.abs(n)<1e10 end
local function vector(v)return v and finite(v.x)and finite(v.y)and finite(v.z)end
local function curve(c)return{p0=xyz(c.position0),p1=xyz(c.position1),t0=xyz(c.tangent0),t1=xyz(c.tangent1)}end
local function real(id)return id<0 and(-id-1)or id end
local function component(id,kind)
 if type(id)~="number"or id<0 then return nil end
 return api.engine.getComponent(id,api.type.ComponentType[kind])
end
local function point(e,u)return G.hermite(e.p0,e.p1,e.t0,e.t1,u)end
local function along(a,b)
 -- Only discard replacement remnants that stay near the removed source curve.
 for _,u in ipairs({0,.25,.5,.75,1})do
  local p=point(a,u);local best=math.huge
  local previous=point(b,0)
  for i=1,64 do
   local q=point(b,i/64);local dx,dy,dz=q.x-previous.x,q.y-previous.y,q.z-previous.z
   local length2=dx*dx+dy*dy+dz*dz
   local u=length2>0 and math.max(0,math.min(1,((p.x-previous.x)*dx+(p.y-previous.y)*dy+(p.z-previous.z)*dz)/length2))or 0
   best=math.min(best,distance(p,{x=previous.x+u*dx,y=previous.y+u*dy,z=previous.z+u*dz}));previous=q
  end
  if best>.25 then return false end
 end
 return true
end
-- Parallelism documents native vector element references becoming invalid when
-- the containing userdata is collected. Pin containers, elements and components
-- while converting the live proposal to independent values.
local function pinned(container,pins)
 pins[#pins+1]=container
 local list={}
 for _,v in ipairs(container or{})do list[#list+1]=v;pins[#pins+1]=v end
 return list
end
function M.hasDrawnGeometry(native)
 if not native then return false end
 local segments=native.addedSegments
 if not segments or #segments==0 then return false end
 for _,r in ipairs(segments)do
  local c=r.comp
  if c and c.position0 and c.position1 and distance(xyz(c.position0),xyz(c.position1))>=.25 then return true end
 end
 return false
end
function M.snapshot(native)
 assert(native and native.addedSegments,"No native rail proposal")
 local s={edges={},drawn={},nodes={},removedEdges={},removedNodes={},configs={},removedConfigs={}}
 local old={};local pins={native}
 for _,r in ipairs(pinned(native.removedSegments,pins))do
  local c=r.comp;pins[#pins+1]=c
  old[#old+1]=curve(c);s.removedEdges[#s.removedEdges+1]=real(r.entity)
 end
 for _,r in ipairs(pinned(native.removedNodes,pins))do s.removedNodes[#s.removedNodes+1]=real(r.entity)end
 for _,r in ipairs(pinned(native.addedNodes,pins))do
  if r.entity<0 then s.nodes[#s.nodes+1]={id=r.entity,p=xyz(r.comp.position)}
  else
   local n=component(r.entity,"BASE_NODE")
   assert(n and distance(xyz(n.position),xyz(r.comp.position))<.02,"Moving an existing junction requires Single Track mode")
  end
 end
 for _,r in ipairs(pinned(native.addedSegments,pins))do
  local c=r.comp;pins[#pins+1]=c
  local name=c.roadTemplate
  if name==nil or name==""then name=M.RAIL end
  assert(c.roadType==api.type.enum.RoadType.TRACK,"Mixed network proposal is not safe for automatic duplication")
  local e={id=r.entity,a=c.node0,b=c.node1,e=curve(c),kind=c.type,index=c.typeIndex,template=name}
  s.edges[#s.edges+1]=e
  local remnant=false
  for _,o in ipairs(old)do if along(e.e,o)then remnant=true;break end end
  if not remnant then
   assert(name==M.RAIL,"Only ULR Light Rail may be duplicated")
   s.drawn[#s.drawn+1]=e
  end
 end
 -- Copy native configs into independent typed values. Never retain references
 -- into a live Proposal after its owner has expired.
 for _,r in ipairs(pinned(native.nodeConfigsToAdd,pins))do
  local c=api.type.BaseNodeLaneConnectionAndEntity.new();c.entity=r.entity;c.comp=r.comp
  s.configs[#s.configs+1]=c
 end
 for _,id in ipairs(pinned(native.nodeConfigsToRemove,pins))do s.removedConfigs[#s.removedConfigs+1]=real(id)end
 assert(#s.drawn>0 and #s.drawn<=256,"No safe ULR chain in native proposal")
 return s
end
function M.signature(s)
 local out={}
 for _,d in ipairs(s.edges)do
  out[#out+1]=tostring(d.id)..":"..tostring(d.a)..":"..tostring(d.b)..":"..tostring(d.kind)..":"..tostring(d.index)
  for _,v in ipairs({d.e.p0,d.e.p1,d.e.t0,d.e.t1})do out[#out+1]=string.format("%.6f,%.6f,%.6f",v.x,v.y,v.z)end
 end
 for _,id in ipairs(s.removedEdges)do out[#out+1]="remove:"..id end
 return table.concat(out,"|")
end
function M.validCurve(e)
 if not(vector(e.p0)and vector(e.p1)and vector(e.t0)and vector(e.t1))then return false,"Invalid rail geometry"end
 if distance(e.p0,e.p1)<.25 or len(e.t0)<.1 or len(e.t1)<.1 then return false,"Rail segment is too short"end
 for i=0,32 do
  local d=G.hermiteDerivative(e.p0,e.p1,e.t0,e.t1,i/32)
  if len(d)<.1 or d.x*(e.p1.x-e.p0.x)+d.y*(e.p1.y-e.p0.y)<-.001 then return false,"Rail curve reverses or collapses"end
 end
 if G.minRadiusAlong(e)<40-.01 then return false,"Parallel rail curve is too tight"end
 return true
end
local function ordered(drawn)
 local byNode={}
 for i,d in ipairs(drawn)do
  for _,n in ipairs({d.a,d.b})do byNode[n]=byNode[n]or{};table.insert(byNode[n],i)end
 end
 local start
 for n,at in pairs(byNode)do
  assert(#at<=2,"Branching native proposals require manual Single Track mode")
  if #at==1 then start=start or n end
 end
 assert(start,"Closed-loop drags require separate segments")
 -- Prefer the first supplied edge's direction for a consistent right-hand offset.
 if #byNode[drawn[1].a]==1 then start=drawn[1].a end
 local out,used={},{};local n=start
 while true do
  local k
  for _,i in ipairs(byNode[n])do if not used[i]then k=i;break end end
  if not k then break end
  used[k]=true;local d=drawn[k]
  if d.a==n then out[#out+1]=d;n=d.b
  else
   out[#out+1]={a=d.b,b=d.a,id=d.id,kind=d.kind,index=d.index,template=d.template,
    e={p0=d.e.p1,p1=d.e.p0,t0={x=-d.e.t1.x,y=-d.e.t1.y,z=-d.e.t1.z},t1={x=-d.e.t0.x,y=-d.e.t0.y,z=-d.e.t0.z}}};n=d.a
  end
 end
 assert(#out==#drawn,"Disconnected native proposal cannot be duplicated safely")
 return out
end
local function offset(e,depth,out)
 local q0=assert(G.offsetPoint(e.p0,e.t0,M.DISTANCE));local q1=assert(G.offsetPoint(e.p1,e.t1,M.DISTANCE))
 local t0,t1=G.offsetTangents(e.p0,e.p1,e.t0,e.t1,q0,q1)
 local q={p0=q0,p1=q1,t0=t0,t1=t1}
 local error=0
 for _,u in ipairs({.25,.5,.75})do
  local expected=assert(G.offsetPoint(point(e,u),G.hermiteDerivative(e.p0,e.p1,e.t0,e.t1,u),M.DISTANCE))
  error=math.max(error,distance(point(q,u),expected))
 end
 if error>.04 then
  assert(depth<8,"Parallel offset cannot be fitted safely")
  local a,b=G.split(e,.5);offset(a,depth+1,out);offset(b,depth+1,out)
 else
  local ok,why=M.validCurve(q);assert(ok,why);out[#out+1]=q
 end
end
local function nodeSegments(id)return api.engine.system.streetSystem.getNodeSegments(id)end
local function openEnd(p,dir,exclude)
 local matches={};local occupied=false
 local nearby=api.engine.util.octree.findEntitiesInCircle(api.type.Vec2f.new(p.x,p.y),.5,api.type.ComponentType.BASE_NODE)
 for _,id in ipairs(nearby or{})do
  local n=component(id,"BASE_NODE")
  if n and not exclude[id]and distance(xyz(n.position),p)<.35 then
   if distance(xyz(n.position),p)<.05 then occupied=true end
   local edges=nodeSegments(id)
   if #edges==1 then
    local c=component(edges[1],"BASE_EDGE")
    if c and c.roadType==api.type.enum.RoadType.TRACK then
     local t=xyz(c.node0==id and c.tangent0 or c.tangent1)
     if c.node1==id then t={x=-t.x,y=-t.y,z=-t.z}end
     local dot=(t.x*dir.x+t.y*dir.y)/(math.sqrt(t.x*t.x+t.y*t.y)*math.sqrt(dir.x*dir.x+dir.y*dir.y))
     if dot<-.98 then matches[#matches+1]={id=id,p=xyz(n.position)}end
    end
   end
  end
 end
 assert(#matches<=1,"Ambiguous parallel rail endpoint")
 assert(#matches>0 or not occupied,"Parallel rail endpoint is already occupied")
 return matches[1]
end
function M.plan(s)
 local chain=ordered(s.drawn);local pieces={};local exclude={}
 for _,e in ipairs(s.edges)do exclude[e.a]=true;exclude[e.b]=true end
 for _,d in ipairs(chain)do
  local ok,why=M.validCurve(d.e);assert(ok,why)
  local chunk={};offset(d.e,0,chunk)
  for _,e in ipairs(chunk)do pieces[#pieces+1]={e=e,kind=d.kind,index=d.index,template=M.RAIL}end
 end
 assert(#pieces<=512,"Parallel plan is too large")
 local nodes={};local key=0
 local function newNode(p)
  key=key+1;local id="extra:"..key;nodes[#nodes+1]={id=id,p=p};return id
 end
 local previous
 for i,d in ipairs(pieces)do
  if previous then
   assert(distance(previous.e.p1,d.e.p0)<.02,"Discontinuous parallel offset")
   d.e.p0=previous.e.p1;d.a=previous.b
  else d.a=newNode(d.e.p0)end
  d.b=newNode(d.e.p1);d.id="parallel:"..i;previous=d
 end
 local first,last=pieces[1],pieces[#pieces]
 for _,entry in ipairs({{first,true},{last,false}})do
  local d,atStart=entry[1],entry[2];local dir=atStart and d.e.t0 or{x=-d.e.t1.x,y=-d.e.t1.y,z=-d.e.t1.z}
  local found=openEnd(atStart and d.e.p0 or d.e.p1,dir,exclude)
  if found then
   local old=atStart and d.a or d.b
   for i=#nodes,1,-1 do if nodes[i].id==old then table.remove(nodes,i)end end
   if atStart then d.a=found.id;d.e.p0=found.p else d.b=found.id;d.e.p1=found.p end
  end
 end
 -- Every extra edge uses the exact accepted ULR template; no migration or custom lanes.
 return{edges=pieces,nodes=nodes,removedEdges={},removedNodes={},configs={},removedConfigs={},source=s,signature=M.signature(s)}
end
local function typed(s,extra,combined)
 local edges,nodes={},{}
 if combined then for _,d in ipairs(s.edges)do edges[#edges+1]=d end;for _,n in ipairs(s.nodes)do nodes[#nodes+1]=n end end
 for _,d in ipairs(extra.edges)do edges[#edges+1]=d end
 for _,n in ipairs(extra.nodes)do nodes[#nodes+1]=n end
 local ids,used,primaryEdgeIds={},{},{}
 for i,d in ipairs(edges)do ids[d.id]=-i;if combined and i<=#s.edges then primaryEdgeIds[d.id]=-i end end
 local seen={}
 for i,n in ipairs(nodes)do
  assert(not seen[n.id],"Duplicate proposed node");seen[n.id]=true
  ids[n.id]=-(#edges+i)
 end
 local function nodeId(id,position)
  if seen[id]then return ids[id]end
  assert(type(id)=="number"and id>=0 and component(id,"BASE_NODE"),"Missing referenced rail node")
  if position then assert(distance(xyz(component(id,"BASE_NODE").position),position)<.025,"Referenced rail node has moved")end
  return id
 end
 local p=api.type.SimpleProposal.new();local ns,es={},{}
 for _,d in ipairs(edges)do
  local ok,why=M.validCurve(d.e);assert(ok,why)
  local a,b=nodeId(d.a,d.e.p0),nodeId(d.b,d.e.p1);assert(a~=b,"Self-loop rail segment")
  used[d.a],used[d.b]=true,true
  local key=math.min(a,b)..":"..math.max(a,b);assert(not seen["edge:"..key],"Duplicate rail edge");seen["edge:"..key]=true
  local x=api.type.SegmentAndEntity.new();x.entity=ids[d.id];x.type=1
  local c=x.comp;c.node0=a;c.node1=b
  c.position0=api.type.Vec3f.new(d.e.p0.x,d.e.p0.y,d.e.p0.z);c.position1=api.type.Vec3f.new(d.e.p1.x,d.e.p1.y,d.e.p1.z)
  c.tangent0=api.type.Vec3f.new(d.e.t0.x,d.e.t0.y,d.e.t0.z);c.tangent1=api.type.Vec3f.new(d.e.t1.x,d.e.t1.y,d.e.t1.z)
  c.type=d.kind;c.typeIndex=d.index;c.roadType=api.type.enum.RoadType.TRACK
  local template=api.res.streetTemplateRep.get(api.res.streetTemplateRep.find(d.template))
  assert(template and #template.laneConfigs==1,"Native rail must have exactly one lane")
  c.roadTemplate=d.template;c.roadStyle=template.streetStyle;c.laneConfigs=template.laneConfigs;c.distance=template.trackDistance
  -- Decorations use the template defaults, matching the native builder.
  local decor={}
  for _,v in ipairs(template.defaultEdgeDecorations or{})do decor[#decor+1]={api.res.edgeDecorationRep.find(v[1]),v[2]}end
  c.edgeDecorations=decor;es[#es+1]=x
 end
 for _,n in ipairs(nodes)do
  assert(used[n.id],"Orphan proposed node")
  local x=api.type.NodeAndEntity.new();x.entity=ids[n.id];x.comp.position=api.type.Vec3f.new(n.p.x,n.p.y,n.p.z);ns[#ns+1]=x
 end
 local street=p.streetProposal
 street.edgesToAdd=es;street.nodesToAdd=ns
 if combined then
  for _,id in ipairs(s.removedEdges)do assert(component(id,"BASE_EDGE"),"Stale removed rail")end
  for _,id in ipairs(s.removedNodes)do
   local removed={};for _,e in ipairs(s.removedEdges)do removed[e]=true end
   for _,e in ipairs(nodeSegments(id))do assert(removed[e],"Removed node still has existing rails")end
  end
  street.edgesToRemove=s.removedEdges;street.nodesToRemove=s.removedNodes
  local configs={}
  for _,n in ipairs(s.configs)do
   local c=api.type.BaseNodeLaneConnectionAndEntity.new();c.entity=nodeId(n.entity);c.comp=n.comp
   local lanes={}
   for _,v in ipairs(c.comp.laneConnections or{})do
    v.segment0=primaryEdgeIds[v.segment0]or v.segment0;v.segment1=primaryEdgeIds[v.segment1]or v.segment1;lanes[#lanes+1]=v
   end
   c.comp.laneConnections=lanes;configs[#configs+1]=c
  end
  street.nodeConfigsToAdd=configs;street.nodeConfigsToRemove=s.removedConfigs
 end
 -- Read back actual API objects, not just the source Lua template. The engine
 -- can fatally assert on missing lane configurations or nodes.
 local actualEdges=street.edgesToAdd
 assert(#actualEdges==#es,"Native proposal edge list changed")
 for _,r in ipairs(actualEdges)do local c=r.comp;assert(#c.laneConfigs==1,"Native TRACK edge has invalid lane count")end
 return p
end
function M.proposal(plan,combined)return typed(plan.source,plan,combined)end
function M.context()
 local c=api.type.Context.new();c.player=api.engine.util.getPlayer();c.cleanupStreetGraph=true;c.checkTerrainAlignment=true;return c
end
function M.verdict(data)
 local messages={};for _,v in ipairs(data.errorState.messages or{})do messages[#messages+1]=tostring(v)end
 local collision=data.collisionInfo and data.collisionInfo.collisionEntities
 local blocked=data.errorState.critical or #messages>0 or(collision and #collision>0)
 return not blocked,table.concat(messages,"; ")
end
function M.validate(plan,combined)
 local p=M.proposal(plan,combined)
 local data=api.engine.util.proposal.makeProposalData(p,M.context())
 local good,message=M.verdict(data)
 return good,message,p
end
function M.refsValid(plan)
 if M.applied(plan.source)then return false end
 local ok=pcall(function()M.proposal(plan,true)end);return ok
end
function M.applied(s)
 -- Native events can arrive before world insertion; match geometry as well as IDs.
 for _,d in ipairs(s.drawn)do
  local matches={}
  local near=api.engine.util.octree.findEntitiesInCircle(api.type.Vec2f.new(d.e.p0.x,d.e.p0.y),.3,api.type.ComponentType.BASE_NODE)
  for _,n in ipairs(near or{})do for _,id in ipairs(nodeSegments(n))do matches[id]=true end end
  local direct=component(d.id,"BASE_EDGE");if direct then matches[d.id]=true end
  local found=false
  for id in pairs(matches)do
   local c=component(id,"BASE_EDGE")
   if c and c.roadTemplate==M.RAIL then
    local e=curve(c)
    if(distance(e.p0,d.e.p0)<.02 and distance(e.p1,d.e.p1)<.02)or(distance(e.p0,d.e.p1)<.02 and distance(e.p1,d.e.p0)<.02)then found=true;break end
   end
  end
  if not found then return false end
 end
 return true
end
return M

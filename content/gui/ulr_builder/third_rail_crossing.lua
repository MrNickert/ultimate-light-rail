-- R51. A native road crossing must be proven independently of any
-- visual parallel-strip vote. All observations here are detached values.
local geometry=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local planner=require "mrnickert_ultimate_metro::/gui/ulr_builder/planner.lua"
local shared=require "mrnickert_ultimate_metro::/gui/ulr_builder/shared.lua"
local core="mrnickert_ultimate_metro::/"
local gap=core.."ulr_third_rail_gap.street_template"
local M={}

local function valid(n)return type(n)=="number" and math.abs(n)<1e9 end
local function entity(id)return valid(id) and id>=0 and id%1==0 end
local function vector(v)return v and valid(v.x) and valid(v.y) and valid(v.z)end
local function near(a,b,tol)
 return geometry.horizontalDistance(a,b)<=tol and math.abs(a.z-b.z)<=tol
end
local function component(id,kind)
 return assert(api.engine.getComponent(id,api.type.ComponentType[kind]),"missing-"..kind)
end
local function lookup(fn,id)
 if fn==nil then return "-" end
 local ok,v=pcall(fn,id)
 if not ok then return "error" end
 if v==nil or v==-1 then return "-" end
 if not entity(v) then return "invalid" end
 return v
end
local function arm(id,node,pos)
 local c=component(id,"BASE_EDGE")
 local enum=api.type.enum
 assert(c.type==enum.BaseEdgeType.NORMAL and entity(c.node0) and entity(c.node1)
  and c.node0~=c.node1 and (node==c.node0 or node==c.node1),"arm-type")
 assert(vector(c.position0) and vector(c.position1) and vector(c.tangent0) and vector(c.tangent1)
  and geometry.horizontalDistance(c.position0,c.position1)>.1 and geometry.right(c.tangent0)
  and geometry.right(c.tangent1),"arm-geometry")
 local e={p0=geometry.copy(c.position0),p1=geometry.copy(c.position1),
  t0=geometry.copy(c.tangent0),t1=geometry.copy(c.tangent1)}
 if node==c.node1 then e=geometry.reverse(e) end
 assert(near(e.p0,pos,.1),"arm-position")
 e.id,e.far=id,node==c.node0 and c.node1 or c.node0
 e.template,e.style=c.roadTemplate,c.roadStyle
 assert(type(e.template)=="string" and e.template~="" and type(e.style)=="string" and e.style~="","arm-profile")
 e.r=geometry.right(e.t0)
 e.grade=e.t0.z/math.sqrt(e.t0.x^2+e.t0.y^2)
 if c.roadType~=nil and c.roadType==enum.RoadType.STREET then
  e.width=planner.roadWidth(e.template)
  assert(valid(e.width) and e.width>0,"road-width")
 else
  assert(c.roadType==enum.RoadType.TRACK and e.style.."_template"==e.template,"track-profile")
 end
 return e
end

local function through(a,b)
 return a.r.x*b.r.x+a.r.y*b.r.y<-.995 and math.abs(a.grade+b.grade)<.04
end

local function inspect(info,system)
 local node=info.node
 local list=api.engine.system.streetSystem.getNodeSegments(node)
 local ref=lookup(system.getRailroadCrossingForNode,node)
 info.lookup="nodeRef="..tostring(ref).." degree="..#list
 info.found=entity(ref)
 if #list~=4 then return end
 local crossing=entity(ref) and ref or nil
 local roadCount=0
 local pos=component(node,"BASE_NODE").position
 assert(vector(pos),"node-position")
 local roads,tracks,seen={},{},{}
 for _,id in ipairs(list)do
  assert(entity(id) and not seen[id],"membership")
  seen[id]=true
  local c=component(id,"BASE_EDGE")
  if c.roadType~=nil and c.roadType==api.type.enum.RoadType.STREET then roadCount=roadCount+1 end
 end
 info.lookup=info.lookup.." roads="..roadCount
 if roadCount~=2 then return end
 info.road=true
 assert(ref~="error" and ref~="invalid","node-lookup")
 local far={}
 for _,id in ipairs(list)do
  local e=arm(id,node,pos)
  assert(not far[e.far],"duplicate-arm")
  far[e.far]=true
  if e.width then roads[#roads+1]=e
  else
   tracks[#tracks+1]=e
   local hit=lookup(system.getRailroadCrossingForEdge,id)
   info.lookup=info.lookup.." edgeRef="..id..":"..tostring(hit)
   assert(hit~="error" and hit~="invalid","edge-lookup")
   if entity(hit) then
    assert(not crossing or crossing==hit,"lookup-conflict")
    crossing=hit
   end
  end
 end
 assert(#roads==2 and #tracks==2 and through(roads[1],roads[2]) and through(tracks[1],tracks[2]),"not-through")
 assert(crossing,"no-native-reference")
 local data=component(crossing,"RAILROAD_CROSSING")
 local members=data.nodes
 info.typeIndex=data.typeIndex
 info.lookup=info.lookup.." typeIndex="..tostring(info.typeIndex)
 assert(info.typeIndex==nil or entity(info.typeIndex),"barrier-index")
 assert(#members>0 and #members<=64,"crossing-members")
 if type(members)=="table" then
  for k in pairs(members)do assert(entity(k) and k>=1 and k<=#members,"member-index") end
 end
 local found={}
 for i=1,#members do
  local n=members[i]
  assert(entity(n) and not found[n],"crossing-nodes")
  found[n]=true
 end
 assert(found[node],"not-member")
 info.roads,info.tracks,info.pos,info.ref={},{},geometry.copy(pos),crossing
 for _,road in ipairs(roads)do info.roads[road.id]=road end
 for _,track in ipairs(tracks)do
  for _,road in ipairs(roads)do
   local sine=math.abs(track.r.x*road.r.y-track.r.y*road.r.x)
   local cosine=math.abs(track.r.x*road.r.x+track.r.y*road.r.y)
   assert(sine>.05,"shallow")
   local reach=(road.width/2+1.71*cosine)/sine
   if not track.reach or reach>track.reach then
    track.reach,track.width,track.angle=reach,road.width,math.deg(math.asin(math.min(1,sine)))
   end
  end
  info.tracks[track.id]=track
 end
 info.confirmed=true
end

local function observe(node)
 local info={node=node}
 local ok,err=pcall(inspect,info,api.engine.system.railRoadCrossingSystem or {})
 if not ok then info.reason=tostring(err):match("([^:]+)$") end
 return info
end

-- Projecting next to a cut can hit the clamped end of one piece and
-- the beginning of its continuation. Prove a single unbranched axis at
-- that exact joint while this snapshot is live, not after native Apply.
local function joinedSample(hits)
 local a,b=hits[1].edge,hits[2].edge
 local joint
 for _,n in ipairs({a.node0,a.node1})do
  if n==b.node0 or n==b.node1 then
   if joint then return "overlap" end
   joint=n
  end
 end
 if not joint then return "separate" end
 hits.node=joint
 local function outward(edge)
  return edge.node0==joint and edge or geometry.reverse(edge)
 end
 local x,y=outward(a),outward(b)
 if not near(x.p0,y.p0,.01) then return "displaced" end
 local pos=component(joint,"BASE_NODE").position
 if not vector(pos) or not near(x.p0,pos,.1) or not near(y.p0,pos,.1) then return "node-position" end
 hits.pos=geometry.copy(pos)
 for _,hit in ipairs(hits)do
  if not near(hit.projection,x.p0,.36) then return "projection" end
 end
 local function axis(t)
  return {r=geometry.right(t),grade=t.z/math.sqrt(t.x^2+t.y^2)}
 end
 if not through(axis(x.t0),axis(y.t0)) then return "tangent" end
 local list=api.engine.system.streetSystem.getNodeSegments(joint)
 hits.degree=#list
 if #list~=2 then return "degree" end
 if type(list)=="table" then
  for k in pairs(list)do if k~=1 and k~=2 then return "membership" end end
 end
 if not ((list[1]==a.id and list[2]==b.id) or (list[1]==b.id and list[2]==a.id)) then return "membership" end
 return "joined"
end

function M.capture(items)
 local result={}
 for _,item in ipairs(items or {})do
  for _,node in ipairs({item.source.node0,item.source.node1})do
   if not result[node] then result[node]=observe(node) end
  end
  for _,hits in ipairs(item.pairSamples or {})do
   if #hits==2 then
    table.sort(hits,function(a,b)return a.edge.id<b.edge.id end)
    local ok,reason=pcall(joinedSample,hits)
    hits.reason=ok and reason or "unreadable"
   end
  end
 end
 return result
end

local function same(a,b,profile,far)
 return b and (far or a.far)==b.far and near(a.p0,b.p0,.01) and near(a.p1,b.p1,.01)
  and near(a.t0,b.t0,.01) and near(a.t1,b.t1,.01) and a.width==b.width
  and (not profile or (a.template==b.template and a.style==b.style))
end
local function stableRoads(a,b,mapping,remappedFar)
 if not b.confirmed or a.typeIndex~=b.typeIndex or not near(a.pos,b.pos,.01) then return false end
 for id,road in pairs(a.roads)do
  if not same(road,b.roads[mapping and mapping[id] or id],true,remappedFar and remappedFar[id]) then return false end
 end
 return true
end

-- A relay can change the native ID of a road arm. Accept a bijection
-- only in the matching rail crossing, never at an unrelated junction.
function M.checkStreets(job,current)
 local now=M.capture(current)
 local seen={}
 for node,old in pairs(job.crossings)do
  if old.confirmed then
   for id in pairs(old.roads)do
    if job.streetMap[id] then
     if not now[node] or not stableRoads(old,now[node],job.streetMap,job.streetFar) then
      return false,"street-crossing-"..id.."-node-"..node
     end
     seen[id]=true
    end
   end
  end
 end
 for id in pairs(job.streetMap)do if not seen[id] then return false,"street-unmatched-"..id end end
 return true
end

local function arc(e)
 local total,p=0,e.p0
 for i=1,128 do
  local q=geometry.hermite(e.p0,e.p1,e.t0,e.t1,i/128)
  local t=geometry.hermiteDerivative(e.p0,e.p1,e.t0,e.t1,i/128)
  assert(vector(q) and vector(t) and geometry.right(t),"curve")
  total,p=total+math.sqrt((q.x-p.x)^2+(q.y-p.y)^2+(q.z-p.z)^2),q
 end
 assert(total>=10 and total<=256,"length")
 return total
end

-- Each arm is measured outwards from its road node. A side override
-- requires reciprocal direct pairing at that end in both native snapshots.
local function facing(item,node,peer,other)
 if not item.pairEnds or item.pairEnds[node]~=peer.id or not item.paired
  or item.paired~=item.desired then return false end
 local e=item.source
 local r=geometry.right(e.node0==node and e.t0 or e.t1)
 local p=e.node0==node and e.p0 or e.p1
 local x,y=other.x-p.x,other.y-p.y
 if not r or math.abs(r.x*y-r.y*x)>.35 or math.abs(math.sqrt(x*x+y*y)-5)>.45 then return false end
 return item.paired==((r.x*x+r.y*y)*item.sign<0 and 2 or 1)
end

local function mutual(a,b,node,other)
 local x,y=node.tracks[a.id],other.tracks[b.id]
 return node.ref==other.ref and node.node~=other.node and x and y
  and x.r.x*y.r.x+x.r.y*y.r.y>.99 and math.abs(x.grade-y.grade)<.04
  and facing(a,node.node,b,y.p0) and facing(b,other.node,a,x.p0)
end

-- A skew road can cut a parallel pair at different stations. When the
-- other track is outside the selection, compare the two selected arms'
-- inward normals instead of matching the peer endpoints to this node.
local function inward(a,node)
 local e=a.source
 local r=geometry.right(e.node0==node and e.t0 or e.t1)
 local factor=a.sign*(a.paired==1 and 1 or -1)
 return {x=factor*r.x,y=factor*r.y}
end

local function samePeer(x,y,selected,live)
 if selected[x.id] or live[y.id] then return "selected-peer" end
 if x.id~=y.id then return "stale-peer" end
 if x.template~=y.template or x.style~=y.style or x.kind~=y.kind or x.roadType~=y.roadType
  or x.node0~=y.node0 or x.node1~=y.node1 or not near(x.p0,y.p0,.01) or not near(x.p1,y.p1,.01)
  or not near(x.t0,y.t0,.01) or not near(x.t1,y.t1,.01) then return "peer-shape" end
end

local function sameJoin(x,y,selected,live)
 if #x>2 or #y>2 then return "extra-hit" end
 if #x~=2 or #y~=2 then return "hit-count" end
 if x.reason~="joined" then return "before-"..tostring(x.reason) end
 if y.reason~="joined" then return "live-"..tostring(y.reason) end
 if x.node~=y.node or x.degree~=y.degree or not near(x.pos,y.pos,.01) then return "changed-joint" end
 for i=1,2 do
  local why=samePeer(x[i].edge,y[i].edge,selected,live)
  if why then return why end
  if not near(x[i].projection,y[i].projection,.01) then return "changed-projection" end
 end
 return "joined"
end

local function sampleIds(hits)
 local ids={}
 for i=1,math.min(3,#hits)do ids[i]=hits[i].edge.id end
 return table.concat(ids,",")
end

local function terminalSample(a,b,i,j,x,y,selected,live)
 if not a.probe then return "before-"..(a.probeReason or "missing") end
 if not b.probe then return "live-"..(b.probeReason or "missing") end
 local p,q=a.probe,b.probe
 if #x~=2 or #y~=2 or x.reason~="degree" or y.reason~="degree" or x.degree~=3 or y.degree~=3
  or i~=p.index or j~=q.index or p.node~=q.node or p.node~=x.node or q.node~=y.node
  or not near(x.pos,y.pos,.01) or not near(p.p,q.p,.01) or not near(p.q,q.q,.01) then return "changed-turnout" end
 local why=samePeer(p.branch,q.branch,selected,live)
 if why then return "branch-"..why end
 for k=1,2 do
  why=samePeer(x[k].edge,y[k].edge,selected,live)
  if why then return why end
  if not near(x[k].projection,y[k].projection,.01) then return "changed-projection" end
 end
 return "interior"
end

local function stablePeer(a,b,selected,live,trace,seam)
 if not a.paired or not b.paired then return a.directBasis~="paired" and a.directBasis or b.directBasis or "no-pair" end
 if a.paired~=b.paired or a.paired~=a.desired or b.paired~=b.desired then return "side-conflict" end
 if not a.pairSamples or not b.pairSamples then return "unverified-samples" end
 for i=1,5 do
  local j=a.sign==1 and i or 6-i
  local x,y=a.pairSamples[i],b.pairSamples[j]
  if seam and a.orientation and b.orientation and a.orientation.seam and b.orientation.seam
   and (a.source.node0==a.orientation.terminal.node and i==1 or a.source.node1==a.orientation.terminal.node and i==5)
   and (x.degree==3 or y.degree==3) then
   local reason=terminalSample(a.orientation,b.orientation,i,j,x,y,selected,live)
   trace("terminal-sample","edge="..a.live.." sample="..i.." liveSample="..j.." peer="..a.orientation.seam
    .." distance=3 before="..sampleIds(x).." live="..sampleIds(y).." node="..tostring(x.node)
    .." branch="..tostring(a.orientation.probe and a.orientation.probe.branch.id or "-").." reason="..reason)
   if reason~="interior" then return "terminal-sample-"..reason end
  elseif #x==1 and #y==1 then
   local why=samePeer(x[1].edge,y[1].edge,selected,live)
   if why then return why end
  else
   local reason=sameJoin(x,y,selected,live)
   trace("crossing-join","edge="..a.live.." sample="..i.." liveSample="..j.." before="..sampleIds(x)
    .." live="..sampleIds(y).." node="..tostring(x.node or y.node or "-")
    .." degree="..tostring(x.degree or "-").."/"..tostring(y.degree or "-").." reason="..reason)
   if reason~="joined" then return "duplicate-hit" end
  end
 end
end

-- The pre-Apply joins are detached by capture. Inspect only the live
-- sample here and use exactly the same peer rules as a road crossing.
function M.orientationPeer(a,b,selected,live,trace,seam)
 for _,hits in ipairs(b.pairSamples or {})do
  if #hits==2 then
   table.sort(hits,function(x,y)return x.edge.id<y.edge.id end)
   local ok,reason=pcall(joinedSample,hits)
   hits.reason=ok and reason or "unreadable"
  end
 end
 return stablePeer(a,b,selected,live,trace,seam)
end

local function pairedThrough(info,batch,selected,now,trace)
 local arms={}
 for id in pairs(info.tracks)do
  local a=batch.byLive[id]
  if not a then return "one-through-arm" end
  arms[#arms+1]=a
 end
 table.sort(arms,function(a,b)return a.id<b.id end)
 local a,b=arms[1],arms[2]
 local whyA=stablePeer(a,now[a.live],selected,now,trace)
 local whyB=stablePeer(b,now[b.live],selected,now,trace)
 if whyA or whyB then return whyA or whyB end
 local function aligned(x,y)
  local r,s=inward(x,info.node),inward(y,info.node)
  return r.x*s.x+r.y*s.y>.995
 end
 if not aligned(a,b) or not aligned(now[a.live],now[b.live]) then return "wrong-axis" end
 return "through-paired"
end

local function pairSides(batch,job,now,trace)
 local proven={}
 for _,a in ipairs(batch.arms)do
  local live=now[a.live]
  if a.paired and live.paired==a.paired then
   for node in pairs(a.plan.ends)do
    local peer=batch.byLive[live.pairEnds and live.pairEnds[node]]
    if peer and peer~=a and peer.paired and peer.paired==now[peer.live].paired then
     for other in pairs(peer.plan.ends)do
      if mutual(a,peer,job.crossings[node],job.crossings[other])
       and mutual(live,now[peer.live],batch.byNode[node],batch.byNode[other]) then
       proven[a],proven[peer]=true,true
      end
     end
    end
   end
  end
 end
 local selected,reasons={},{}
 for _,a in ipairs(job.items)do selected[a.id]=true end
 for _,info in ipairs(batch.nodes)do
  reasons[info.node]=job.target==core.."ulr_third_rail_single.street_template" and "single-target"
   or pairedThrough(info,batch,selected,now,trace)
 end
 for _,a in ipairs(batch.arms)do
  local reason="mutual"
  if not proven[a] then
   reason="through-paired"
   for _,node in ipairs({a.source.node0,a.source.node1})do
    if a.plan.ends[node] and reasons[node]~="through-paired" then reason=reasons[node];break end
   end
  end
  if proven[a] or reason=="through-paired" then a.plan.side=a.paired end
  trace("crossing-side","edge="..a.live.." side="..tostring(a.plan.side or "native").." reason="..reason)
 end
end

local function addArm(batch,item,node,track,trace)
 local length=arc(track)
 if not batch.byLive[item.live] then
  batch.byLive[item.live]=item
  batch.arms[#batch.arms+1]=item
  item.action,item.plan="crossing",{node=node,length=length,ends={}}
 end
 local p=item.plan
 assert(not p.ends[node] and math.abs(p.length-length)<.001,"duplicate-arm")
 p.ends[node]={reach=track.reach}
 trace("crossing",string.format("edge=%d node=%d width=%.3f angle=%.3f distance=%.3f length=%.3f",
  item.live,node,track.width,track.angle,math.max(5,track.reach+1),length).." reach="..track.reach)
end

-- The street builder supplied actual entity IDs at Apply. Do not infer
-- lineage from nearby tracks or adopt adjacent pre-existing crossings.
function M.fromRoad(evidence,trace)
 local batch={nodes={},arms={},byLive={},byNode={},road=true}
 local seen={}
 for _,node in ipairs(evidence.nodes)do
  local info=observe(node)
  if not info.confirmed then return nil,"node-"..node.."-"..(info.reason or info.lookup or "not-ready") end
  batch.nodes[#batch.nodes+1],batch.byNode[node]=info,info
  for _,set in ipairs({info.roads,info.tracks})do
   for id,e in pairs(set)do
    local expected=(set==info.roads and evidence.roads or evidence.tracks)[id]
    if not expected or (expected.node0~=node and expected.node1~=node) then return nil,"unexpected-arm-"..id end
    local reverse=expected.node1==node
    local out=reverse and geometry.reverse(expected) or expected
    if e.far~=(reverse and expected.node0 or expected.node1)
     or e.template~=expected.template or e.style~=expected.style
     or not near(e.p0,out.p0,.01) or not near(e.p1,out.p1,.01)
     or not near(e.t0,out.t0,.01) or not near(e.t1,out.t1,.01) then return nil,"changed-arm-"..id end
    local c=component(id,"BASE_EDGE")
    if c.node0~=expected.node0 or c.node1~=expected.node1 then return nil,"reversed-arm-"..id end
    seen[id]=true
    if set==info.tracks then
     assert(expected.style.."_template"==expected.template,"road-style")
    end
   end
  end
 end
 for _,set in ipairs({evidence.tracks,evidence.roads})do
  for id in pairs(set)do if not seen[id] then return nil,"missing-arm-"..id end end
 end
 -- Emit geometry only once all the affected nodes have loaded.
 for _,info in ipairs(batch.nodes)do
  trace("road-live","node="..info.node.." "..info.lookup)
  for id,e in pairs(info.tracks)do
   local src=evidence.tracks[id]
   local item=batch.byLive[id] or {id=id,live=id,sign=1,source=src,roadTarget=src.template}
   addArm(batch,item,info.node,e,trace)
  end
 end
 assert(#batch.arms>=2 and #batch.arms<=16,"road-arm-count")
 table.sort(batch.arms,function(a,b)return a.id<b.id end)
 local primary=batch.arms[1]
 primary.crossing=batch
 trace("choose","action=road arms="..#batch.arms.." nodes="..#batch.nodes)
 return primary
end

local function group(job,current,nodes,live,trace)
 local batch={nodes={},arms={},byLive={},byNode={}}
 local selected,now={},{}
 for i,item in ipairs(job.items)do
  assert(not now[item.live] and current[i].id==item.live and current[i].sign==1,"live-order")
  selected[item.id],now[item.live]=item,current[i]
 end
 for _,node in ipairs(nodes)do
  local before,after=job.crossings[node],live[node]
  assert(before.confirmed and stableRoads(before,after,job.streetMap,job.streetFar),"unstable-crossing")
  batch.nodes[#batch.nodes+1],batch.byNode[node]=after,after
  local count=0
  for old,e in pairs(before.tracks)do
   local item=selected[old]
   local track=after.tracks[item and item.live or old]
   assert(same(e,track,not item),"changed-track")
   if item then
    count=count+1
    assert(e.template==shared.RAIL and track.template==job.target,"source-profile")
    assert(not item.supportBlock,item.supportBlock)
    assert(not item.connector and not item.branch and not item.approach,"other-junction")
    addArm(batch,item,node,track,trace)
   end
  end
  assert(count>=1 and count<=2,"arm-count")
 end
 assert(#batch.arms>=1 and #batch.arms<=16,"crossing-cap")
 table.sort(batch.arms,function(a,b)return a.id<b.id end)
 pairSides(batch,job,now,trace)
 local primary=batch.arms[1]
 primary.crossing=batch
 trace("choose","action=crossing edge="..primary.live.." junction="..primary.plan.node
  .." arms="..#batch.arms.." nodes="..#nodes)
 return primary
end

-- A recognized but unsafe crossing cannot become a support-only edit.
function M.choose(job,current,trace)
 local live=M.capture(current)
 local chosen={}
 for node,a in pairs(job.crossings or {})do
  local b=live[node]
  if b and (a.road or b.road) then
   trace("crossing-lookup","node="..node.." before="..(a.lookup or "-").." after="..(b.lookup or "-")
    .." status="..(a.reason or b.reason or "matched"))
   chosen[#chosen+1]=node
  elseif b and (a.found or b.found) then
   trace("crossing-skip","node="..node.." before="..(a.lookup or "-").." after="..(b.lookup or "-").." reason=not-2x2")
  end
 end
 if #chosen==0 then return nil,false end
 table.sort(chosen)
 local ok,result=pcall(group,job,current,chosen,live,trace)
 if not ok then trace("crossing-skip","nodes="..table.concat(chosen,",").." reason="..tostring(result));return nil,true end
 return result,true
end

function M.verify(item,trace)
 local batch=item.crossing
 for _,old in ipairs(batch.nodes)do
  local live=observe(old.node)
  trace("crossing-result","node="..old.node.." "..(live.lookup or "unavailable"))
  if not stableRoads(old,live) then return false,live.reason or "crossing-changed" end
  for id,track in pairs(old.tracks)do
   local edit=batch.byLive[id]
   if edit then
    local cut=edit.verifiedEnds[old.node]
    local new=cut and live.tracks[cut.id]
    if not new or new.template~=gap or new.far~=cut.mid then return false,"crossing-gap" end
   elseif not same(track,live.tracks[id],true) then return false,"crossing-peer" end
  end
 end
 return true
end
return M

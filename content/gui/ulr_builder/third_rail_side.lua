-- Read-only geometry probe for the native Third Rail modifier. 1 = original
-- (-Y, right); 2 = mirrored (+Y, left) in the replacement edge's direction.
local geometry = require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local shared = require "mrnickert_ultimate_metro::/gui/ulr_builder/shared.lua"
local M = {}
local core = "mrnickert_ultimate_metro::/"
local single=core.."ulr_third_rail_single.street_template"
local allowed = {
 [single]="ordinary",
 [core.."ulr_light_rail.street_template"]="overhead",
 [core.."ulr_third_rail.street_template"]="ordinary",
 [core.."ulr_third_rail_mirror.street_template"]="mirror",
 [core.."ulr_third_rail_gap.street_template"]="gap",
 [core.."ulr_third_rail_hybrid.street_template"]="hybrid",
}

-- Each probe caches only plain values for this proposal. Nothing carries over
-- to a later hover, including a previous choice on a disconnected track.
local function readEdge(ctx,id)
 if ctx.edges[id]~=nil then return ctx.edges[id] end
 if ctx.reads>=ctx.limit then error("edge sample limit") end
 ctx.reads=ctx.reads+1
 local c=api.engine.getComponent(id,api.type.ComponentType.BASE_EDGE)
 if not c or not allowed[c.roadTemplate] then
  ctx.edges[id]=false
  if c and c.roadTemplate and c.roadTemplate~="" then ctx.foreign[id]=true end
  return nil
 end
 -- Do not retain native component or vector references.
 local edge={id=id,node0=c.node0,node1=c.node1,template=c.roadTemplate,
         style=c.roadStyle,roadType=c.roadType,kind=c.type,
         p0=geometry.copy(c.position0),p1=geometry.copy(c.position1),
         t0=geometry.copy(c.tangent0),t1=geometry.copy(c.tangent1)}
 ctx.edges[id]=edge
 return edge
end

-- Absence of a hit counts only if all inspected geometry was usable.
-- These extra checks qualify supports, never a side vote or junction cut.
local function finite(n)
 return type(n)=="number" and math.abs(n)<1e9
end
local function vector(v)
 return v and finite(v.x) and finite(v.y) and finite(v.z)
end
local function tangent(v)
 return vector(v) and v.x*v.x+v.y*v.y>=1e-12
end
local function entity(id)
 return type(id)=="number" and id>=0 and id%1==0
end
local function validTrack(edge)
 local enums=api.type.enum
 local kinds=enums and enums.BaseEdgeType
 return kinds and enums.RoadType and edge.roadType~=nil and edge.roadType==enums.RoadType.TRACK
  and edge.kind~=nil and (edge.kind==kinds.NORMAL or edge.kind==kinds.BRIDGE or edge.kind==kinds.TUNNEL)
  and type(edge.style)=="string" and edge.style.."_template"==edge.template
  and entity(edge.id) and entity(edge.node0) and entity(edge.node1) and edge.node0~=edge.node1
  and vector(edge.p0) and vector(edge.p1) and geometry.horizontalDistance(edge.p0,edge.p1)>.1
  and tangent(edge.t0) and tangent(edge.t1)
end
local function dense(list)
 if type(list)=="table" then
  local n=#list
  for i in pairs(list)do if not entity(i) or i<1 or i>n then return false end end
  for i=1,n do if list[i]==nil then return false end end
 end
 return true
end

local function neighbors(ctx,id)
 local strips=api.engine.system.baseParallelStripSystem.getStrips(id)
 if not strips or #strips>8 then return nil end
 local candidates,seen,foreign={},{[id]=true},false
 local reliable=dense(strips)
 for _,stripId in ipairs(strips)do
  local strip=api.engine.getComponent(stripId,api.type.ComponentType.BASE_PARALLEL_STRIP)
  local groups=strip.rangeGroups
  if #groups>8 then return nil end
  reliable=reliable and entity(stripId) and dense(groups) and #groups>0
  for _,group in ipairs(groups)do
   if #group>32 then return nil end
   reliable=reliable and dense(group) and #group>0
   for _,range in ipairs(group)do
    local other=range.edge
    if not seen[other]then
     seen[other]=true
     local edge=readEdge(ctx,other)
     if edge then
      if #candidates>=12 then return nil end
      candidates[#candidates+1]=edge
     elseif ctx.preview and ctx.foreign[other] then
      foreign=true
     else return nil end
    end
   end
  end
 end
 if foreign and #candidates==0 then return nil end
 return candidates,reliable and not foreign
end

local function sampleSide(p,t,edge)
 local u,d=geometry.closestParameter(p,edge)
 if not finite(u) or u<0 or u>1 or not finite(d) or d<0 then return nil,false end
 local q=geometry.hermite(edge.p0,edge.p1,edge.t0,edge.t1,u)
 local s=geometry.hermiteDerivative(edge.p0,edge.p1,edge.t0,edge.t1,u)
 if not vector(q) or not tangent(s) or math.abs(geometry.horizontalDistance(p,q)-d)>.001 then return nil,false end
 if d<4.55 or d>5.45 or math.abs(p.z-q.z)>0.75 then return nil end
 local a,b=geometry.right(t),geometry.right(s)
 if not a or not b or math.abs(a.x*b.x+a.y*b.y)<0.99 then return nil end
 -- Test lateral separation as well as distance. A clamped closest point
 -- beyond a segment end must not bridge an actual gap.
 local x,y=q.x-p.x,q.y-p.y
 if math.abs(a.x*y-a.y*x)>0.35 then return nil end
 return a.x*x+a.y*y<0 and 2 or 1,nil,q
end

local function sampleEdge(ctx,source)
 local candidates,reliable=neighbors(ctx,source.id)
 if not candidates then return nil,"unresolved" end
 reliable=reliable and validTrack(source)
 for _,edge in ipairs(candidates)do reliable=reliable and validTrack(edge) end
 local selected,atEnd
 local ends,peers={},{}
 local hits=0
 for i,u in ipairs({0.07,0.25,0.5,0.75,0.93})do
  local p=geometry.hermite(source.p0,source.p1,source.t0,source.t1,u)
  local t=geometry.hermiteDerivative(source.p0,source.p1,source.t0,source.t1,u)
  reliable=reliable and vector(p) and tangent(t)
  local atSample
  for _,edge in ipairs(candidates)do
   local side,valid,projection=sampleSide(p,t,edge)
   if valid==false then reliable=false end
   if side then
    if selected and selected~=side then return nil,"ambiguous" end
    -- Keep projections for the road and orientation proofs. Duplicate
    -- samples never provide endpoint evidence to a toolbar or mutual vote.
    local hits=peers[i] or {}
    hits[#hits+1]={edge=edge,projection=projection}
    peers[i]=hits
    selected,atSample=side,side
    if i==1 or i==5 then
     local node=i==1 and source.node0 or source.node1
     if node then ends[node]=ends[node] and -1 or edge.id end
    end
   end
  end
  if atSample then
   hits=hits+1
   if i==1 or i==5 then atEnd=true end
  end
 end
 if hits==5 then return selected,"paired",nil,reliable and ends or nil,reliable and peers or nil end
 if atEnd then return selected,"partial" end
 if hits>0 then return nil,"middle-only" end
 if not reliable then return nil,"no-pair","invalid" end
 return nil,"no-pair",#candidates==0 and "isolated" or "zero-of-five"
end

local function evidence(ctx,edge)
 local result=ctx.samples[edge.id]
 if not result then
  result={sampleEdge(ctx,edge)}
  ctx.samples[edge.id]=result
 end
 return result[1],result[2],result[3],result[4],result[5]
end

local function connections(ctx,node)
 local list=ctx.nodes[node]
 if not list then
  list={}
  for i,id in ipairs(api.engine.system.streetSystem.getNodeSegments(node))do
   list[i]=id
   -- Five is a sentinel. Only exact degree three and four are recognized.
   if i==5 then break end
  end
  ctx.nodes[node]=list
 end
 return list
end

local function dot(a,b)
 return a.x*b.x+a.y*b.y
end

local function stationAt(edge,distance)
 local u=geometry.parameterAtLength(edge,distance)
 local p=geometry.hermite(edge.p0,edge.p1,edge.t0,edge.t1,u)
 local t=geometry.hermiteDerivative(edge.p0,edge.p1,edge.t0,edge.t1,u)
 return p,geometry.right(t)
end

-- Both curves start at the turnout. Compare equal distances along them,
-- not equal Hermite parameters, because the two legs can differ in length.
local function diverging(a,b)
 local length=math.min(12,geometry.arcLength(a),geometry.arcLength(b))
 if length<3 then return nil,"short" end
 local chosen,hits,previous=nil,0,0
 for i=1,3 do
  local p,r=stationAt(a,length*i/3)
  local q,s=stationAt(b,length*i/3)
  if not r or not s or dot(r,s)<0.80 then return nil,"alignment" end
  if math.abs(p.z-q.z)>0.30 then return nil,"elevation" end
  local x,y=q.x-p.x,q.y-p.y
  -- The sign detects a crossing between siblings. It never picks a rail side.
  local offset=(x*(r.x+s.x)+y*(r.y+s.y))*0.5
  local separation=math.abs(offset)
  if separation+0.02<previous then return nil,"converging" end
  if separation>0.02 then
   local sign=offset>0 and 1 or -1
   if chosen and chosen~=sign then return nil,"crossing" end
   chosen,hits=sign,hits+1
  end
  previous=separation
 end
 if hits>=2 then return true end
 return nil,"divergence"
end

-- Only an exact three-arm ULR joint with one opposing stem qualifies.
-- Classify the stem and legs solely for topology and connector detection.
local function outgoingArms(ctx,node,list)
 local arms,farNodes={},{}
 for i,id in ipairs(list)do
  local edge=readEdge(ctx,id)
  if not edge then return nil,"non-ULR-or-missing" end
  if edge.node0==edge.node1 or (node~=edge.node0 and node~=edge.node1)then return nil,"topology" end
  local reverse=node==edge.node1
  local far=edge.node1
  if reverse then far=edge.node0 end
  if not far or far<0 or farNodes[far]then return nil,"topology" end
  farNodes[far]=true
  local out=reverse and geometry.reverse(edge) or edge
  local r=geometry.right(out.t0)
  if not r then return nil,"tangent" end
  if i>1 then
   local origin=arms[1].out.p0
   if geometry.horizontalDistance(out.p0,origin)>0.1 then return nil,"position" end
   if math.abs(out.p0.z-origin.z)>0.1 then return nil,"elevation" end
  end
  arms[i]={id=id,out=out,r=r,reverse=reverse}
 end
 return arms
end

local function classifyTurnout(ctx,node,list)
 if #list~=3 then return nil,#list==4 and "degree4" or "degree5+" end
 local arms,invalid=outgoingArms(ctx,node,list)
 if not arms then return nil,invalid end
 for i,stem in ipairs(arms)do
  local a,b=arms[i%3+1],arms[(i+1)%3+1]
  if dot(a.r,b.r)>=0.95 and dot(stem.r,a.r)<=-0.95 and dot(stem.r,b.r)<=-0.95 then
   local valid,why=diverging(a.out,b.out)
   if not valid then return nil,why end
   return {[a.id]="leg",[b.id]="leg",
    [stem.id]="stem",stem=stem,a=a,b=b,summary=node..":"..a.id.."+"..b.id.."/stem="..stem.id}
  end
 end
 return nil,"alignment"
end

local function unknownTurnout(ctx,source,node)
 if not node or node<0 then return nil end
 local list=connections(ctx,node)
 if #list<3 then return nil end
 local joint=ctx.turnouts[node]
 if joint==nil then
  local result,why=classifyTurnout(ctx,node,list)
  joint=result or false
  ctx.turnouts[node]=joint
  if #ctx.notes<6 then
   ctx.notes[#ctx.notes+1]=joint and joint.summary or node..":unknown-"..why.."/"..source.id
  end
 end
 return not joint or not joint[source.id]
end

local function installedSide(edge)
 local profile=allowed[edge.template]
 if profile=="ordinary" then return 1 end
 if profile=="mirror" then return 2 end
end

-- A native span can replace several edges in a different order or direction.
-- Match geometry, then require a single target for the entire modifier action.
local function orientation(source,added,used)
 if not added or #added==0 then return 1 end
 local matched,sign
 local function near(a,b)
  return geometry.horizontalDistance(a,b)<0.1 and math.abs(a.z-b.z)<0.1
 end
 for i,segment in ipairs(added)do
  local c=segment.comp
  if c and c.position0 and c.position1 then
   local forward=near(c.position0,source.p0) and near(c.position1,source.p1)
   local reverse=near(c.position0,source.p1) and near(c.position1,source.p0)
   if forward or reverse then
    if matched or used[i] or (forward and reverse)then return nil end
    matched,sign=i,forward and 1 or -1
   end
  elseif #added==1 then return 1 end
 end
 if matched then used[matched]=true end
 return sign,matched
end

-- Include grade when comparing lengths. Use a fixed sample count so a long
-- viaduct costs no more per edge than a short level approach.
local function length3d(edge)
 local prev,total=edge.p0,0
 for i=1,32 do
  local p=geometry.hermite(edge.p0,edge.p1,edge.t0,edge.t1,i/32)
  local x,y,z=p.x-prev.x,p.y-prev.y,p.z-prev.z
  total=total+math.sqrt(x*x+y*y+z*z)
  prev=p
 end
 return total
end

local function grade(t)
 return t.z/math.sqrt(t.x*t.x+t.y*t.y)
end

-- A real crossing must consist of two distinct through axes. Reject a
-- four-way fan or a coincident endpoint on another elevation.
local function crossing(ctx,terminal)
 local arms,why=outgoingArms(ctx,terminal.node,terminal.list)
 if not arms then return nil,why end
 local source,opposite,others=nil,nil,{}
 for _,arm in ipairs(arms)do if arm.id==terminal.edge.id then source=arm end end
 if not source then return nil,"topology" end
 for _,arm in ipairs(arms)do
  if arm~=source then
   if dot(source.r,arm.r)<=-0.9995 then
    if opposite then return nil,"axes" end
    opposite=arm
   else others[#others+1]=arm end
  end
 end
 if not opposite or dot(others[1].r,others[2].r)>-0.9995 then return nil,"axes" end
 for _,arm in ipairs(others)do
  if math.abs(source.r.x*arm.r.y-source.r.y*arm.r.x)<0.06 then return nil,"parallel" end
 end
 if math.abs(grade(source.out.t0)+grade(opposite.out.t0))>0.04
   or math.abs(grade(others[1].out.t0)+grade(others[2].out.t0))>0.04 then return nil,"grade" end
 return source,nil,opposite.id
end

-- Follow at most two short, tangent-continuous joints in total. The set
-- identifies this connector even if TF3 proposes only its middle segment.
local function terminal(ctx,chain,edge,node)
 while node and node>=0 do
  local list=connections(ctx,node)
  if #list~=2 then return {node=node,list=list,edge=edge} end
  if chain.steps>=2 then return nil,"depth" end
  local arms,why=outgoingArms(ctx,node,list)
  if not arms then return nil,why end
  local a,b=arms[1],arms[2]
  if dot(a.r,b.r)>-0.9995 or math.abs(grade(a.out.t0)+grade(b.out.t0))>0.04 then return nil,"joint" end
  if b.id==edge.id then a,b=b,a end
  if a.id~=edge.id or chain.ids[b.id] then return nil,"loop" end
  edge=ctx.edges[b.id]
  chain.ids[edge.id]=true
  chain.steps=chain.steps+1
  chain.length=chain.length+length3d(edge)
  if chain.length>35 then return nil,"long" end
  node=b.reverse and edge.node0 or edge.node1
 end
 return nil,"missing"
end

local function connector(ctx,source,chain)
 if chain.length>35 then return nil,"long" end
 local a,why=terminal(ctx,chain,source,source.node0)
 if not a then return nil,why end
 local b,other=terminal(ctx,chain,source,source.node1)
 if not b then return nil,other end
 if #b.list==3 then a,b=b,a end
 chain.degrees=#a.list.."-"..#b.list
 if #a.list~=3 or #b.list~=4 then return nil,"degree" end
 local joint,invalid=classifyTurnout(ctx,a.node,a.list)
 if not joint then return nil,invalid end
 if not joint[a.edge.id] or joint[a.edge.id]=="stem" then return nil,"stem" end
 local arm,rejected,opposite=crossing(ctx,b)
 if not arm then return nil,rejected end
 -- Compare the diagonal's direction at the crossing to the straight path
 -- from the stem. An equally curved fork gives no reliable branch choice.
 local sibling=joint.a.id==a.edge.id and joint.b.out or joint.a.out
 local p,r=stationAt(sibling,math.min(chain.length,geometry.arcLength(sibling)))
 if not r then return nil,"tangent" end
 local stem=joint.stem.r
 local deflection=math.abs(stem.x*arm.r.y-stem.y*arm.r.x)
 local siblingTurn=math.abs(stem.x*r.y-stem.y*r.x)
 if dot(stem,arm.r)<0.80 or deflection<0.055 or deflection<siblingTurn+0.035 then return nil,"mainline" end
 local start,finish=joint.stem.out.p0,arm.out.p0
 local offset=math.abs((finish.x-start.x)*stem.x+(finish.y-start.y)*stem.y)
 if offset<0.8 or geometry.horizontalDistance(p,finish)<0.8 then return nil,"offset" end
 return a.node.."-"..b.node,"eligible",a.node,b.node,opposite
end

-- Reuse the bounded connector walk for voting and gap selection. Cache only
-- within this preview, including negative results.
local function probeConnector(ctx,source)
 local found=ctx.probes[source.id]
 if not found then
  local chain={ids={[source.id]=true},steps=0,length=length3d(source)}
  local key,reason,node,cross,opposite=connector(ctx,source,chain)
  found={chain=chain,key=key,reason=reason,node=node,cross=cross,opposite=opposite}
  ctx.probes[source.id]=found
 end
 return found
end

-- Only verified 3-to-4 topology distinguishes the main axis from the
-- diagonal. Never infer a continuation along either half of the diagonal.
local function crossingExit(ctx,current,node,list)
 local _,_,opposite=crossing(ctx,{node=node,list=list,edge=current})
 if not opposite then return nil end
 local confirmed=false
 for _,id in ipairs(list)do
  local probe=probeConnector(ctx,ctx.edges[id])
  if probe.key and probe.cross==node then
   if id==current.id or id==opposite then return nil end
   confirmed=true
  end
 end
 if confirmed then return opposite end
end

-- Validate both endpoints, positions and tangents before carrying a side.
-- Crossing evidence is reserved for validating junction cuts.
local function step(ctx,current,node,allowCrossing)
 if not node or node<0 then return nil end
 local list=connections(ctx,node)
 local id,crossed
 if #list==2 then
  if list[1]==current.id then id=list[2] elseif list[2]==current.id then id=list[1] end
 elseif allowCrossing and #list==4 then
  id=crossingExit(ctx,current,node,list)
  crossed=true
 end
 if not id or id==current.id then return nil end
 local other=readEdge(ctx,id)
 if not other or other.node0==other.node1 or (other.node0~=node and other.node1~=node)then return nil end
 local a,b=current.node0==node,other.node0==node
 local p,q=a and current.p0 or current.p1,b and other.p0 or other.p1
 if geometry.horizontalDistance(p,q)>0.1 or math.abs(p.z-q.z)>0.1 then return nil end
 local t=geometry.right(a and current.t0 or current.t1)
 local s=geometry.right(b and other.t0 or other.t1)
 if not t or not s or dot(t,s)*(a==b and -1 or 1)<0.95 then return nil end
 return other,b and other.node1 or other.node0,a==b,crossed
end

local function walk(ctx,source,node)
 local current,flipped,crossed=source,false,false
 local seen={[source.id]=true}
 for _=1,6 do
  local other,far,reverse,axis=step(ctx,current,node,not crossed)
  if not other or seen[other.id] then return nil end
  seen[other.id]=true
  if reverse then flipped=not flipped end
  crossed=crossed or axis
  local side,why=evidence(ctx,other)
  if why=="ambiguous" or why=="unresolved" then return nil,"conflict" end
  local installed=installedSide(other)
  if side and installed and side~=installed then return nil,"conflict" end
  side=side or installed
  if side then return flipped and 3-side or side,nil,crossed end
  current,node=other,far
 end
end

local function edgeSide(ctx,source)
 local badFirst=unknownTurnout(ctx,source,source.node0)
 local badLast=unknownTurnout(ctx,source,source.node1)
 local side,reason=evidence(ctx,source)
 if reason=="paired" or reason=="ambiguous" or reason=="unresolved" then return side,reason end
 local installed=installedSide(source)
 -- Evaluate both ends independently. An unknown joint stops its own walk
 -- without discarding compatible evidence from the other end.
 local a,errA,axisA=walk(ctx,source,source.node0)
 local b,errB,axisB=walk(ctx,source,source.node1)
 if errA or errB or (a and b and a~=b) or (side and ((a and a~=side) or (b and b~=side)))then
  return nil,"conflict"
 end
 if side then return side,reason end
 if installed then
  if (a and a~=installed) or (b and b~=installed) then return nil,"conflict" end
  return installed,"installed"
 end
 if a or b then return a or b,(axisA or axisB) and "crossing" or "continuation" end
 return nil,(badFirst or badLast) and "turnout-unknown" or reason
end

-- Only a verified 3-to-4 connector can carry evidence through its stem.
-- Work in live edge coordinates until the native vote is cast.
local function throughVote(ctx,source)
 if probeConnector(ctx,source).key then return nil,"diagonal" end
 local inherited,confirmed
 for _,node in ipairs({source.node0,source.node1})do
  local joint=ctx.turnouts[node]
  if joint and joint[source.id] and joint[source.id]~="stem" then
   local sibling=joint.a.id==source.id and joint.b or joint.a
   if probeConnector(ctx,ctx.edges[sibling.id]).node==node then
    confirmed=true
    local direct,directWhy=evidence(ctx,source)
    if direct then return direct,"parallel" end
    if directWhy=="ambiguous" or directWhy=="unresolved" then return nil,"conflict" end
    local stem=ctx.edges[joint.stem.id]
    local side,why=evidence(ctx,stem)
    if why=="ambiguous" or why=="unresolved" then return nil,"conflict" end
    local installed=installedSide(stem)
    if side and installed and side~=installed then return nil,"conflict" end
    if not side and not installed then
     side,why=walk(ctx,stem,stem.node0==node and stem.node1 or stem.node0)
     if why then return nil,"conflict" end
    end
    side=side or installed
    if side then
     if (stem.node0==node)==(source.node0==node) then side=3-side end
     if inherited and inherited~=side then return nil,"conflict" end
     inherited=side
    end
   end
  end
 end
 if confirmed then return inherited,inherited and "stem" or "fallback" end
end

-- A support-only profile requires stronger evidence than the ordinary
-- fallback. Match the complete oriented shape without guessing from a
-- partial hit or a missing candidate scan. Never migrate an existing style.
local function singleShape(source,added,sign)
 local target=added.comp
 -- Native previews can omit style fields or refresh to a different ULR
 -- profile. Reject explicit inconsistencies without requiring those fields.
 local enums=api.type.enum
 if target.type~=nil and target.type~=source.kind then return false end
 if target.roadType~=nil and target.roadType~=enums.RoadType.TRACK then return false end
 if target.roadTemplate~=nil and not allowed[target.roadTemplate] then return false end
 if target.roadStyle~=nil then
  if type(target.roadStyle)~="string" then return false end
  local name=target.roadStyle.."_template"
  if not allowed[name] or (target.roadTemplate~=nil and name~=target.roadTemplate) then return false end
 end
 local p0,p1,t0,t1=target.position0,target.position1,target.tangent0,target.tangent1
 if not p0 or not p1 or not t0 or not t1 then return false end
 if sign<0 then p0,p1,t0,t1=p1,p0,t1,t0 end
 local function matches(a,b,k)
  return a and a.x==k*b.x and a.y==k*b.y and a.z==k*b.z
 end
 return matches(source.p0,p0,1) and matches(source.p1,p1,1)
  and matches(source.t0,t0,sign) and matches(source.t1,t1,sign)
end

-- Determine each edge independently, in replacement coordinates. A connector
-- never contributes a smooth-side preference to a larger native selection.
local function selection(street,preview)
 local removed,added=street.removedSegments,street.addedSegments
 local count=#removed
 local replacements=added and #added or 0
 local maxCount=preview and 48 or 16
 if count>maxCount or replacements>maxCount then return nil,"span-cap" end
 if count<1 or (count~=replacements and not (preview and count==1 and replacements==0))then
  return nil,"count-mismatch"
 end
 local ctx={edges={},nodes={},reads=0,limit=preview and 192 or 64,preview=preview,foreign={},samples={},turnouts={},notes={},probes={}}
 local used,items,seen={},{},{}
 for _,segment in ipairs(removed)do
  local id=segment.entity
  if id<0 then id=-id-1 end
  local source=readEdge(ctx,id)
  if seen[id] then return nil,"source" end
  seen[id]=true
  if not source then
   if not preview or not ctx.foreign[id] then return nil,"source" end
   ctx.mixed=true
  else
   -- The native tool can still choose sides on bridges and in tunnels.
   -- Automatic follow-ups require normal ULR track with matching style.
   if not preview and (source.kind~=api.type.enum.BaseEdgeType.NORMAL
    or source.roadType~=api.type.enum.RoadType.TRACK
    or not source.style or source.style.."_template"~=source.template) then return nil,"source" end
   local sign,index=orientation(source,added,used)
   if not sign or (not index and not (preview and count==1)) then return nil,"changed-shape" end
   local length=length3d(source)
   if not (length>0 and length<math.huge) then return nil,"invalid-length" end
   local item={id=id,sign=sign,index=index,source=source,length=length,gap=false,hybrid=false,reason="regular"}
   items[#items+1]=item
  end
 end
 if #items==0 then return nil,"source" end
 for _,item in ipairs(items)do
  local source,index,sign=item.source,item.index,item.sign
  -- Missing geometry can never select a gap or mirror.
  local connectorKey=index and probeConnector(ctx,source).key
  if connectorKey then
   item.reason,item.gap,item.connector="connector",true,connectorKey
  else
   -- Only all five direct samples on an oriented replacement can select
   -- a mirrored model or authorize a later paid orientation correction.
   local direct,basis,inspection,ends,peers=evidence(ctx,source)
   item.supportEvidence=inspection or basis
   item.supportClear=inspection=="isolated" or inspection=="zero-of-five"
   if index and basis=="paired" then item.paired=sign<0 and 3-direct or direct end
   if preview then
    item.basis=index and basis or "changed-shape"
    if item.supportClear and index and (allowed[source.template]=="overhead" or source.template==single)
     and singleShape(source,added[index],sign) then item.single=source.template end
   else
    -- Junction cuts retain the independent R33 continuity checks. These
    -- estimates never select a model in the native toolbar.
    item.directBasis=basis
    if ends and singleShape(source,added[index],sign) then item.pairEnds,item.pairSamples=ends,peers end
    local side,why=edgeSide(ctx,source)
    local override,rule=throughVote(ctx,source)
    if rule=="conflict" or (rule=="stem" and (why=="conflict" or (side and side~=override))) then
     side,why=nil,"conflict"
    elseif override then
     side,why=override,"through-"..rule
    end
    item.basis=why
    if side then item.desired=sign<0 and 3-side or side end
   end
  end
 end
 return items,nil,ctx
end

-- A separate bounded probe never casts a toolbar vote. Record only the
-- direct link opposite the selected arm, before and after the native edit.
local function approach(ctx,source)
 local node,far=source.node0,source.node1
 if #connections(ctx,node)==2 then node,far=far,node end
 local list=connections(ctx,node)
 if #list~=4 or #connections(ctx,far)~=2 then return nil end
 local _,_,opposite=crossing(ctx,{node=node,list=list,edge=source})
 if not opposite then return nil end
 local link=ctx.edges[opposite]
 local probe=probeConnector(ctx,link)
 if probe.key and probe.chain.steps==0 and probe.cross==node and probe.opposite==source.id then
  return {key=probe.key,link=opposite,node=node,gap=allowed[link.template]=="gap"}
 end
end

-- Only an exact single connected chain may share the native support
-- profile with a diagonal. The unselected far arms are outside that edit.
local function nativeChain(ctx,items,street)
 if ctx.mixed then return "foreign" end
 if #items<3 or #items>16 then return "chain-size" end
 local link,selected=nil,{}
 local function matchesNode(id,expected)
  -- A preview may omit a node or supply a temporary negative entity.
  return id==nil or (type(id)=="number" and id%1==0 and (id<0 or id==expected))
 end
 for _,item in ipairs(items)do
  local source=item.source
  if not item.index or not validTrack(source) or source.kind~=api.type.enum.BaseEdgeType.NORMAL
   or allowed[source.template]~="overhead" then return "source-profile" end
  local added=street.addedSegments[item.index]
  local c=added.comp
  local target=c.roadTemplate or (c.roadStyle and c.roadStyle.."_template")
  if target and target~=single and target~=source.template and target~=core.."ulr_third_rail.street_template" then
   return "target-profile"
  end
  if not singleShape(source,added,item.sign) then return "chain-shape" end
  local n0,n1=source.node0,source.node1
  if item.sign<0 then n0,n1=n1,n0 end
  if not matchesNode(c.node0,n0) or not matchesNode(c.node1,n1) then return "chain-nodes" end
  if item.connector then
   if link then return "multiple-connectors" end
   link=probeConnector(ctx,source)
  elseif not item.supportClear then return "support-"..(item.supportEvidence or "unknown") end
  selected[item.id]=item
 end
 if not link or link.chain.steps~=0 then return "not-direct" end
 local opposite=selected[link.opposite]
 if not opposite then return "missing-approach" end
 local match=approach(ctx,opposite.source)
 if not match or match.key~=link.key or match.node~=link.cross
  or not selected[match.link] or not selected[match.link].connector then return "approach" end
 local current=opposite.source
 local node=current.node0==link.cross and current.node1 or current.node0
 local visited={[link.node]=true,[link.cross]=true}
 selected[current.id],selected[match.link]=nil,nil
 for _=3,#items do
  if visited[node] or #connections(ctx,node)~=2 then return "chain-joint" end
  visited[node]=true
  local other,far=step(ctx,current,node,false)
  if not other or not selected[other.id] then return "disconnected" end
  selected[other.id]=nil
  current,node=other,far
 end
 local terminal=connections(ctx,node)
 if next(selected) or visited[node] or #terminal<1 or #terminal>3 then return "chain-end" end
 local seen={}
 for _,id in ipairs(terminal)do
  if not entity(id) or seen[id] then return "end-membership" end
  seen[id]=true
 end
 if not seen[current.id] then return "end-membership" end
 return "connector-chain"
end

local function chainReason(ctx,items,street)
 local ok,reason=pcall(nativeChain,ctx,items,street)
 return ok and reason or "chain-unreadable"
end

-- A connector may contain up to two intermediate joints. Even a failed
-- connector probe (length, missing arms, prior gap) cannot authorize a trim
-- across those joints. Only read an unbroken, unambiguous continuation.
local function plainExit(ctx,source,far)
 local edge,node=source,far
 local seen={[source.id]=true}
 for depth=0,2 do
  local list=connections(ctx,node)
  if #list==0 or #list>=4 then return false end
  if #list~=2 or depth==2 then
   for _,id in ipairs(list)do if id==edge.id then return true end end
   return false
  end
  local nextEdge,nextNode=step(ctx,edge,node,false)
  if not nextEdge or seen[nextEdge.id] or allowed[nextEdge.template]=="gap" then return false end
  seen[nextEdge.id]=true
  edge,node=nextEdge,nextNode
 end
end

-- Compare both legs at equal arc distances from the joint. Require the
-- sibling to stay on the stem axis while the selected leg bends away.
-- This evidence is separate from the visual choice and never casts a vote.
local function branch(ctx,source)
 local node,far=source.node0,source.node1
 if #connections(ctx,node)~=3 then node,far=far,node end
 local list=connections(ctx,node)
 if #list~=3 then return nil end
 local joint,why=classifyTurnout(ctx,node,list)
 if not joint then return nil,why end
 if joint[source.id]~="leg" then return nil,"not-leg" end
 if #connections(ctx,far)>2 or not plainExit(ctx,source,far) then return nil,"unsafe-exit" end
 local selected,base=joint.a,joint.b
 if selected.id~=source.id then selected,base=base,selected end
 local stem=joint.stem
 if dot(stem.r,base.r)>-.9995 or dot(selected.r,base.r)<.9995 then return nil,"initial-axis" end
 local length=math.min(30,geometry.arcLength(selected.out),geometry.arcLength(base.out))
 if length<5 then return nil,"short-comparison" end
 local function measure(arm,d)
  local p,r=stationAt(arm.out,d)
  if not r then error("missing-direction") end
  local x,y=p.x-arm.out.p0.x,p.y-arm.out.p0.y
  return math.abs(stem.r.x*r.y-stem.r.y*r.x),x*stem.r.x+y*stem.r.y
 end
 local bend,offset
 for i=1,4 do
  local d=length*i/4
  local angle,drift=measure(base,d)
  if angle>.03 or math.abs(drift)>.25 then return nil,"curving-sibling" end
  local turn,lateral=measure(selected,d)
  if offset and (lateral*offset<0 or math.abs(lateral)+.02<math.abs(offset)) then return nil,"returning-leg" end
  bend,offset=turn-angle,lateral
 end
 if bend<.055 or math.abs(offset)<.8 then return nil,"weak-divergence" end
 local function other(arm)
  local edge=ctx.edges[arm.id]
  return edge.node0==node and edge.node1 or edge.node0
 end
 return {node=node,far=far,stem=other(stem),base=other(base)}
end

-- Only plain segments can receive a whole support-only substitution.
-- A junction needs its own confirmed cut, never a fallback profile edit.
local function plainSupport(ctx,source)
 for _,node in ipairs({source.node0,source.node1})do
  local list=connections(ctx,node)
  if #list==1 then
   if list[1]~=source.id then return "terminal-membership" end
  elseif #list==2 then
   local other=step(ctx,source,node,false)
   if not other or other.roadType~=api.type.enum.RoadType.TRACK
    or not other.style or other.style.."_template"~=other.template then return "degree2-disconnected" end
  else return "degree-"..#list end
 end
 return "plain"
end

-- A whole support replacement at a three-arm boundary is narrower than
-- native profile selection. Snapshot every incident arm for comparison
-- after Apply. Never edit the adjacent non-ULR network or a ULR turnout.
local function boundary(ctx,source)
 local node,near=source.node0,source.node1
 if #connections(ctx,node)~=3 then node,near=near,node end
 local list=connections(ctx,node)
 if #list~=3 or #connections(ctx,near)~=2 then return nil,"boundary-degree" end
 local nextEdge=step(ctx,source,near,false)
 if not nextEdge then return nil,"boundary-join" end
 local ct=api.type.ComponentType
 local position=api.engine.getComponent(node,ct.BASE_NODE).position
 local arms,farNodes,foreign={},{},0
 for _,id in ipairs(list)do
  if not entity(id) or arms[id] then return nil,"boundary-duplicate" end
  local c=api.engine.getComponent(id,ct.BASE_EDGE)
  if not c or (c.node0~=node and c.node1~=node) or c.type~=api.type.enum.BaseEdgeType.NORMAL
   or type(c.roadTemplate)~="string" or c.roadTemplate=="" or type(c.roadStyle)~="string"
   or c.roadStyle=="" or c.roadType==nil then return nil,"boundary-arm" end
  local far=c.node0==node and c.node1 or c.node0
  local p=c.node0==node and c.position0 or c.position1
  if not entity(far) or far==node or farNodes[far] then return nil,"boundary-topology" end
  if not vector(position) or not vector(c.position0) or not vector(c.position1)
   or geometry.horizontalDistance(c.position0,c.position1)<=.1 or not tangent(c.tangent0) or not tangent(c.tangent1)
   or geometry.horizontalDistance(p,position)>.1 or math.abs(p.z-position.z)>.1 then return nil,"boundary-position" end
  if not allowed[c.roadTemplate] then foreign=foreign+1
  elseif not validTrack(readEdge(ctx,id)) then return nil,"boundary-profile" end
  farNodes[far]=true
  arms[id]={far=far,template=c.roadTemplate,style=c.roadStyle,roadType=c.roadType}
 end
 if not arms[source.id] or foreign~=1 then return nil,"boundary-network" end
 return {node=node,near=near,approach=nextEdge.id,arms=arms}
end

-- A native STREET can share its node with two parallel track endpoints.
-- Record this exceptional geometry separately. No turnout or cut consumes it.
local function sharedStreet(ctx,item,node,list)
 local source=item.source
 local ct,enum=api.type.ComponentType,api.type.enum
 local pos=geometry.copy(api.engine.getComponent(node,ct.BASE_NODE).position)
 local own,peer,street
 local function xyz(p)return string.format("%.2f,%.2f,%.2f",p.x,p.y,p.z)end
 local note="node="..node.." pos="..xyz(pos)
 item.terminalNote=note
 local seen,farNodes={},{}
 for _,id in ipairs(list)do
  local c=api.engine.getComponent(id,ct.BASE_EDGE)
  if not c or not entity(id) or seen[id] or (c.node0~=node and c.node1~=node) then return nil,"membership" end
  seen[id]=true
  local first=c.node0==node
  local far=first and c.node1 or c.node0
  local p=first and c.position0 or c.position1
  local t=first and c.tangent0 or c.tangent1
  if not first then t={x=-t.x,y=-t.y,z=-t.z} end
  note=note.." arm="..id..":"..tostring(c.roadType).."@"..xyz(p).." delta="
   ..xyz({x=p.x-pos.x,y=p.y-pos.y,z=p.z-pos.z}).." t="..xyz(t)
  item.terminalNote=note
  if not entity(far) or far==node or farNodes[far] or c.type~=enum.BaseEdgeType.NORMAL
   or not vector(c.position0) or not vector(c.position1) or not tangent(c.tangent0) or not tangent(c.tangent1)
   or geometry.horizontalDistance(c.position0,c.position1)<=.1 or type(c.roadTemplate)~="string" or c.roadTemplate==""
   or type(c.roadStyle)~="string" or c.roadStyle=="" then return nil,"arm-shape" end
  farNodes[far]=true
  local arm={id=id,far=far,p=geometry.copy(p),t=geometry.copy(t),r=geometry.right(t),
   template=c.roadTemplate,style=c.roadStyle}
  if c.roadType~=nil and c.roadType==enum.RoadType.STREET and not allowed[c.roadTemplate] then
   if street or c.roadTemplate~=shared.TRAM or not c.laneConfigs or #c.laneConfigs~=2 then return nil,"tram-profile" end
   street=arm
  elseif c.roadType==enum.RoadType.TRACK and validTrack(readEdge(ctx,id)) then
   if id==source.id then own=arm elseif not peer then peer=arm else return nil,"turnout" end
  else return nil,"arm-profile" end
 end
 if not own or not peer or not street or not vector(pos) then return nil,"arm-types" end
 if item.pairEnds[node]~=peer.id then return nil,"unmatched-peer" end
 local dx,dy=peer.p.x-own.p.x,peer.p.y-own.p.y
 local w=math.sqrt(dx*dx+dy*dy)
 if math.abs(w-5)>.1 or math.abs(dx*own.r.y-dy*own.r.x)>.1
  or math.abs(peer.p.z-own.p.z)>.1 then return nil,"spacing" end
 local aligned=math.cos(math.rad(2))
 if dot(own.r,peer.r)<aligned or dot(street.r,own.r)>-aligned or dot(street.r,peer.r)>-aligned
  or math.abs(grade(own.t)-grade(peer.t))>.04 or math.abs(grade(own.t)+grade(street.t))>.04
  or math.abs(grade(peer.t)+grade(street.t))>.04 then return nil,"heading" end
 -- Match planner.tramMate: the reflected mate shares the centre
 -- entity, while both track endpoints stay on their own lanes.
 local mate={x=2*pos.x-own.p.x,y=2*pos.y-own.p.y}
 if math.abs(geometry.horizontalDistance(own.p,pos)-shared.SPACING/2)>.05
  or math.abs(geometry.horizontalDistance(peer.p,pos)-shared.SPACING/2)>.05
  or geometry.horizontalDistance(mate,peer.p)>.05 or math.abs(pos.z-own.p.z)>.05
  or math.abs(pos.z-peer.p.z)>.05 or geometry.horizontalDistance(street.p,pos)>.05
  or math.abs(street.p.z-pos.z)>.05 then return nil,"node-offset" end
 return {node=node,pos=pos,own=own,peer=peer,street=street}
end

-- After a successful callback the parallel-strip index may lag behind
-- the live graph. Recheck the previously identified mate directly.
function M.readTerminal(id,terminal)
 local ctx={edges={},nodes={},reads=0,limit=3,foreign={}}
 local list=connections(ctx,terminal.node)
 if #list~=3 then return nil,"degree" end
 local item={source=readEdge(ctx,id),pairEnds={[terminal.node]=terminal.peer.id}}
 return sharedStreet(ctx,item,terminal.node,list)
end

-- An endpoint sample can land on the turnout at the far end of the
-- terminal mate. Recheck from the shared tram node, keeping these reads
-- independent of the classifier's budget and all five original votes.
local function terminalProbe(item,terminal)
 local ctx={edges={},nodes={},foreign={},reads=0,limit=16}
 local node=terminal.peer.far
 local list=api.engine.system.streetSystem.getNodeSegments(node)
 if #list~=3 or not dense(list) then return nil,"membership" end
 local seen={}
 for _,id in ipairs(list)do
  local e=readEdge(ctx,id)
  if seen[id] or not e or not validTrack(e) or e.kind~=api.type.enum.BaseEdgeType.NORMAL then return nil,"arm" end
  seen[id]=true
 end
 local joint,why=classifyTurnout(ctx,node,list)
 if not joint or joint.stem.id~=terminal.peer.id then return nil,why or "not-stem" end
 for _,leg in ipairs({joint.a,joint.b})do
  if dot(joint.stem.r,leg.r)>=-.995 or math.abs(grade(joint.stem.out.t0)+grade(leg.out.t0))>=.04 then
   return nil,"turnout-heading"
  end
 end
 local source=item.source
 local reverse=source.node1==terminal.node
 local index=reverse and 5 or 1
 local other
 for _,hit in ipairs(item.pairSamples[index])do
  if hit.edge.id~=terminal.peer.id then other=hit.edge.id end
 end
 if joint[other]~="leg" then return nil,"missing-leg" end
 local leg=ctx.edges[other]
 local axis=geometry.right({x=leg.p1.x-leg.p0.x,y=leg.p1.y-leg.p0.y})
 if not axis or dot(axis,geometry.right(leg.t0))<.9995 or dot(axis,geometry.right(leg.t1))<.9995 then
  return nil,"curved-leg"
 end
 local branch=ctx.edges[joint.a.id==other and joint.b.id or joint.a.id]
 local edge=reverse and geometry.reverse(source) or source
 local u=geometry.parameterAtLength(edge,3)
 if not finite(u) or u<=0 or u>=.07 then return nil,"short" end
 local p=geometry.hermite(edge.p0,edge.p1,edge.t0,edge.t1,u)
 local t=geometry.hermiteDerivative(edge.p0,edge.p1,edge.t0,edge.t1,u)
 if not vector(p) or not tangent(t) then return nil,"sample" end
 local expected=item.paired
 if reverse~=(item.sign<0) then expected=3-expected end
 local candidates,reliable=neighbors(ctx,item.id)
 if not candidates or not reliable then return nil,"unreadable-strip" end
 local projection
 for _,candidate in ipairs(candidates)do
  if not validTrack(candidate) then return nil,"invalid-peer" end
  local side,valid,q=sampleSide(p,t,candidate)
  if valid==false then return nil,"projection" end
  if side then
   if candidate.id~=terminal.peer.id or projection then return nil,"extra-hit-"..candidate.id end
   if side~=expected then return nil,"opposite" end
   if geometry.horizontalDistance(q,candidate.p0)<=.75 or geometry.horizontalDistance(q,candidate.p1)<=.75 then
    return nil,"endpoint"
   end
   projection=q
  end
 end
 if not projection then return nil,"missing-peer" end
 return {index=index,node=node,branch=branch,p=p,q=projection}
end

local function orientationInfo(ctx,item)
 local source=item.source
 local info={joins={}}
 for _,node in ipairs({source.node0,source.node1})do
  local list=connections(ctx,node)
  if #list==1 and list[1]==source.id then
   info.finish=node
  elseif #list==2 then
   local other=step(ctx,source,node,false)
   if not other or not validTrack(other) then return nil,"joint" end
   info.joins[node]=other.id
  elseif #list==3 and not info.terminal and not info.turnout then
   local terminal,why=sharedStreet(ctx,item,node,list)
   if why=="turnout" then
    local joint=classifyTurnout(ctx,node,list)
    if not joint or joint[source.id]~="stem" then return nil,why end
    local axis=geometry.right({x=source.p1.x-source.p0.x,y=source.p1.y-source.p0.y,z=source.p1.z-source.p0.z})
    if not axis or dot(axis,geometry.right(source.t0))<.9995 or dot(axis,geometry.right(source.t1))<.9995 then
     return nil,"curved-stem"
    end
    info.turnout={node=node,legs={[joint.a.id]=ctx.edges[joint.a.id],[joint.b.id]=ctx.edges[joint.b.id]}}
   elseif why=="unmatched-peer" and item.pairEnds[node]==-1 then
    -- Keep this witness separate until both snapshots prove a unique
    -- degree-two joint between the terminal mate and its continuation.
    local hits=item.pairSamples[node==source.node0 and 1 or 5]
    if #hits~=2 then return nil,why end
    for _,hit in ipairs(hits)do
     local peer=hit.edge
     if peer.node0==node or peer.node1==node then
      if info.seam then return nil,why end
      info.seam=peer.id
     end
    end
    if not info.seam then return nil,why end
    terminal,why=sharedStreet(ctx,{source=source,pairEnds={[node]=info.seam}},node,list)
    if terminal then
     local ok,probe,reason=pcall(terminalProbe,item,terminal)
     if ok then info.probe,info.probeReason=probe,reason else info.probeReason="unreadable" end
    end
   end
   if not terminal and not info.turnout then return nil,why end
   info.terminal=terminal
  else return nil,"degree-"..#list end
 end
 return info
end

-- Detached supplementary evidence for an arm with a native road at
-- one end. Never feed this filtered view into the toolbar or side vote.
function M.roadExit(item,road)
 local source=item.source
 assert(road.confirmed and road.tracks[item.id],"road-membership")
 local tracks={}
 for id in pairs(road.tracks)do tracks[#tracks+1]=id end
 assert(#tracks==2,"road-count")
 local ctx={edges={[item.id]=source},nodes={[road.node]=tracks},reads=0,limit=64,
  foreign={},samples={},turnouts={},notes={},probes={}}
 local far=source.node0==road.node and source.node1 or source.node0
 local degree=#connections(ctx,far)
 if degree==4 then return approach(ctx,source),nil end
 if degree==3 then return nil,branch(ctx,source) end
end

function M.classify(street,side)
 if side~=1 and side~=2 then return nil,"target" end
 local ok,items,why,ctx=pcall(selection,street,false)
 if not ok then return nil,"unavailable" end
 for _,item in ipairs(items or {})do
  if not item.connector then
   local checked,match=pcall(approach,ctx,item.source)
   if checked then item.approach=match end
   if checked and not match then
    local okBranch,leg,rejected=pcall(branch,ctx,item.source)
    if okBranch then item.branch,item.branchReason=leg,rejected
    else item.branchReason="unreadable" end
   end
  end
 end
 -- Probe after all priority decisions so extra reads cannot consume their budget.
 for _,item in ipairs(items or {})do
  if item.directBasis=="no-pair" and not item.branch and not item.approach then
   local okPlain,reason=pcall(plainSupport,ctx,item.source)
   item.supportTopology=okPlain and reason or "unreadable"
   if item.supportTopology=="degree-3" and item.branchReason=="non-ULR-or-missing" then
    local okJoint,joint,reject=pcall(boundary,ctx,item.source)
    if okJoint then item.boundary,item.boundaryReason=joint,reject
    else item.boundaryReason="boundary-unreadable" end
   end
  end
 end
 for _,item in ipairs(items or {})do
  if item.pairEnds and item.paired~=side and #items>1 then
   local sampled,info,reject=pcall(orientationInfo,ctx,item)
   if sampled then item.orientation,item.orientationReason=info,reject
   else item.orientationReason="unreadable" end
  end
 end
 return items,why,items and chainReason(ctx,items,street) or why
end

-- R10 visual policy: one native target, ordinary in the replacement's
-- direction unless every non-connector edge confirms the same pairing.
function M.choose(street)
 local ok,items,why,ctx=pcall(selection,street,true)
 if not ok then return 1,"unknown" end
 if not items then return 1,why end
 local selected,key,unresolved
 local isolated=not ctx.mixed and items[1].single
 for _,item in ipairs(items)do
  if item.single~=isolated then isolated=nil end
  if item.connector then
   key=item.connector
  elseif not item.paired then
   unresolved=unresolved or item.basis
  elseif selected and selected~=item.paired then
   unresolved="disagreement"
  else
   selected=item.paired
  end
 end
 if unresolved then
  local reason=key and chainReason(ctx,items,street) or nil
  return 1,unresolved,nil,nil,true,key~=nil,(isolated or reason=="connector-chain") and 5 or nil,reason
 end
 if selected then return selected,selected==2 and "left-paired" or "right-paired",nil,nil,false,key~=nil end
 if key and not ctx.mixed then return 3,"gap" end
 return 1,"mixed-foreign"
end
return M

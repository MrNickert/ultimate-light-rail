-- R51. Only detached, structurally proven street Apply evidence reaches
-- the shared third rail verifier. The R46 diagnostic path never schedules work.
local shared=require "mrnickert_ultimate_metro::/gui/ulr_builder/shared.lua"
local planner=require "mrnickert_ultimate_metro::/gui/ulr_builder/planner.lua"
local geometry=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local M={}
local profiles={
 ["mrnickert_ultimate_metro::/ulr_third_rail.street_template"]=true,
 ["mrnickert_ultimate_metro::/ulr_third_rail_single.street_template"]=true,
 ["mrnickert_ultimate_metro::/ulr_third_rail_mirror.street_template"]=true,
 ["mrnickert_ultimate_metro::/ulr_third_rail_gap.street_template"]=true,
 ["mrnickert_ultimate_metro::/ulr_third_rail_hybrid.street_template"]=true
}
local function conductor(name)
 return profiles[name]==true
end
local function entity(id)
 return type(id)=="number" and id>=0 and id<2147483647 and id%1==0
end
local function text(x)return tostring(x):sub(1,140):gsub("%s","_")end
local function field(obj,key)
 local ok,value=pcall(function()return obj[key]end)
 if ok then return value end
end
local function parts(param)
 local proposal=field(param,1) or param.proposal
 local street=proposal.proposal
 return street.removedSegments,street.addedSegments
end
local function counts(param)
 local removed,added=parts(param)
 return #removed.."/"..#added
end
local function vec(p)return string.format("%.3f,%.3f,%.3f",p.x,p.y,p.z)end
local function width(name)
 local ok,w=pcall(planner.roadWidth,name)
 return ok and w or "?"
end
local function inspect(job,param,log)
 local removed,added=parts(param)
 local data=field(param,2) or field(param,"data")
 local result=field(param,3) or field(param,"result")
 local critical=data and data.errorState and data.errorState.critical
 local lines,roads={},{}
 local total=#removed+#added
 if total>128 then log("unsupported","segments="..total);return end
 for k,list in ipairs({removed,added})do
  for i=1,#list do
   local s=list[i]
   local c=s.comp
   local rail=conductor(c.roadTemplate)
   local road=c.roadType==api.type.enum.RoadType.STREET
   if rail or road then
    local detail=(k==1 and "removed" or "added").." id="..text(s.entity)
     .." profile="..text(c.roadTemplate).." nodes="..text(c.node0)..","..text(c.node1)
     .." p="..vec(c.position0).."/"..vec(c.position1)
     .." t="..vec(c.tangent0).."/"..vec(c.tangent1)
    if rail then
     lines[#lines+1]=detail
     if k==2 then
      for _,k in ipairs({"0","1"})do
       local p=geometry.copy(c["position"..k])
       local n=c["node"..k]
       if type(n)=="number" then p.proposalNode=n end
       job.points[#job.points+1]=p
      end
     end
     for _,n in ipairs({c.node0,c.node1})do if entity(n) then job.seeds[n]=true end end
    else
     if k==2 then
      for _,n in ipairs({c.node0,c.node1})do if type(n)=="number" then job.roadEnds[n]=true end end
     end
     if #roads<12 then roads[#roads+1]={line=detail,name=c.roadTemplate} end
    end
   end
  end
 end
 if #lines==0 then return "ordinary" end
 local ids={}
 if result then
  for i=1,math.min(#result,32)do
   if entity(result[i]) then ids[#ids+1]=result[i] end
  end
 end
 log("apply","removed="..#removed.." added="..#added.." critical="..text(critical)
  .." preview="..job.preview.." resultCount="..(result and #result or "-")
  .." ids="..table.concat(ids,","))
 for i=1,math.min(#lines,32)do log("segment",lines[i]) end
 for _,r in ipairs(roads)do log("road",r.line.." width="..width(r.name)) end
 if critical==true or #lines>32 then log("unsupported","critical-or-size");return end
 job.ids=ids
 return "watch"
end

local function read(job,log)
 local engine,ct=api.engine,api.type.ComponentType
 local system=engine.system.railRoadCrossingSystem
 local function get(id,kind)
  if entity(id) and (not engine.entityExists or engine.entityExists(id)) then
   return engine.getComponent(id,kind)
  end
 end
 local candidates={}
 local function collect(id)
  local c=get(id,ct.BASE_EDGE)
  if c and conductor(c.roadTemplate) then
   if entity(c.node0) then candidates[c.node0]=true end
   if entity(c.node1) then candidates[c.node1]=true end
  end
 end
 for _,id in ipairs(job.ids)do
  if get(id,ct.BASE_NODE) then candidates[id]=true else collect(id) end
 end
 for n in pairs(job.seeds)do
  if get(n,ct.BASE_NODE) then
   local list=engine.system.streetSystem.getNodeSegments(n)
   for i=1,math.min(#list,12)do collect(list[i]) end
  end
 end
 -- New crossing nodes often have negative proposal IDs and no result
 -- mapping. Only query the world with real IDs returned by the index.
 local indexed=pcall(function()
  local octree=engine.util and engine.util.octree
  if octree and octree.findEntitiesInCircle and api.type.Vec2f then
  for i=1,math.min(#job.points,32)do
   local p=job.points[i]
   local hits=octree.findEntitiesInCircle(api.type.Vec2f.new(p.x,p.y),.15,ct.BASE_NODE)
   for j=1,math.min(#hits,8)do if entity(hits[j]) then candidates[hits[j]]=true end end
  end
  end
 end)
 if not indexed and job.age==2 then log("index","reason=unavailable") end
 local checked=0
 for n in pairs(candidates)do
  checked=checked+1
  if checked>96 then break end
  local node=get(n,ct.BASE_NODE)
  local match
  for _,p in ipairs(job.points)do
   if node and geometry.horizontalDistance(node.position,p)<.15 and math.abs(node.position.z-p.z)<.15 then match=p;break end
  end
  if match and not job.reported[n] then
   local ref=system.getRailroadCrossingForNode(n)
   local rc=get(ref,ct.RAILROAD_CROSSING)
   local member=false
   if rc then
    for i=1,math.min(#rc.nodes,64)do if rc.nodes[i]==n then member=true end end
   end
   if member then
    local list=engine.system.streetSystem.getNodeSegments(n)
    local rail,road,tracks,streets=nil,nil,{},{}
    for i=1,math.min(#list,12)do
     local c=get(list[i],ct.BASE_EDGE)
     if c and (c.node0==n or c.node1==n) then
      local tangent=c.node0==n and c.tangent0 or c.tangent1
      if conductor(c.roadTemplate) then
       rail=tangent
       tracks[#tracks+1]=list[i]..":"..text(c.roadTemplate)
      elseif c.roadType==api.type.enum.RoadType.STREET then
       road=tangent
       streets[#streets+1]=list[i]..":"..width(c.roadTemplate)
      end
     end
    end
    if rail and road then
     local a=geometry.angleBetween(rail,road)
     local key=match.proposalNode
     local hint=not key and "unknown" or (key<0 and "new" or "existing")
     log("crossing","frame="..job.age.." node="..n.." position="..vec(node.position)
      .." nodeHint="..hint.." proposalNode="..text(key).." roadEndpoint="..tostring(job.roadEnds[key]==true)
      .." nodeRef="..ref.." typeIndex="..text(rc.typeIndex).." tracks="..table.concat(tracks,",")
      .." streetWidths="..table.concat(streets,",").." angle="..string.format("%.3f",math.min(a,180-a)))
     job.reported[n]=true
    end
   end
  end
 end
end

local function count(list)
 local n=#list
 assert(n<=128,"list-size")
 if type(list)=="table" then
  for k in pairs(list)do assert(entity(k) and k>=1 and k<=n,"list-key") end
 end
 return n
end
local function copy(v)
 for _,k in ipairs({"x","y","z"})do
  assert(type(v[k])=="number" and math.abs(v[k])<1e8,"bad-vector")
 end
 return geometry.copy(v)
end
local function arm(id,c)
 assert(c.type==api.type.enum.BaseEdgeType.NORMAL and type(c.roadTemplate)=="string" and c.roadTemplate~=""
  and type(c.roadStyle)=="string" and c.roadStyle~="","arm-profile")
 return {id=id,node0=c.node0,node1=c.node1,p0=copy(c.position0),p1=copy(c.position1),
  t0=copy(c.tangent0),t1=copy(c.tangent1),template=c.roadTemplate,style=c.roadStyle}
end
local function near(a,b,t)
 return geometry.horizontalDistance(a,b)<=t and math.abs(a.z-b.z)<=t
end
local function at(e,n)return e.node0==n and e.p0 or e.p1 end
local function far(e,n)return e.node0==n and e.node1 or e.node0 end
local function append(index,n,e)
 local list=index[n] or {}
 list[#list+1]=e
 index[n]=list
end

-- A street can move an internal track node. Require an unbranched removed
-- rail path between the same two outer endpoints. A removed road junction
-- inside that path is evidence of a possible rebuilt or widened crossing.
local function lineage(old,roads,node,a,b)
 assert(a.template==b.template and a.style==b.style and a.style.."_template"==a.template,
  "mixed-rail")
 local start,finish=far(a,node),far(b,node)
 assert(start~=finish,"loop")
 local n,p,previous=start,at(a,start),nil
 local hit=false
 local point=at(a,node)
 for _=1,16 do
  local nextEdge
  for _,e in ipairs(old[n] or {})do
   if e~=previous then
    assert(not nextEdge and e.template==a.template and e.style==a.style,"ambiguous-lineage")
    nextEdge=e
   end
  end
  assert(nextEdge and near(p,at(nextEdge,n),.1),"missing-lineage")
  local u,d=geometry.closestParameter(point,nextEdge)
  if d<=.5 and near(point,geometry.hermite(nextEdge.p0,nextEdge.p1,nextEdge.t0,nextEdge.t1,u),.5) then hit=true end
  n=far(nextEdge,n)
  p,previous=at(nextEdge,n),nextEdge
  if n==finish then
   assert(#old[n]==1 and hit and near(p,at(b,n),.1),"changed-alignment")
   return
  end
  assert(not roads[n] and n~=start,"old-road-or-loop")
 end
 error("lineage-limit")
end

local function evidence(action,param)
 local removed,added=parts(param)
 local data=field(param,2) or field(param,"data")
 local state=data.errorState
 assert(state.critical==false and count(state.messages)==0 and count(state.warnings)==0,"native-error")
 local old,oldRoad,used,incident,seen={},{},{},{},{}
 local kinds=api.type.enum.RoadType
 for k,list in ipairs({removed,added})do
  for i=1,count(list)do
   local s=list[i]
   local c,id=s.comp,s.entity
   assert(entity(c.node0) and entity(c.node1) and c.node0~=c.node1,"segment-endpoints")
   if k==1 then
    assert(type(id)=="number" and entity(id<0 and -id-1 or id) and not seen[id],"removed-id")
    seen[id]=true
    used[c.node0],used[c.node1]=true,true
    if c.roadType==kinds.TRACK then
     local e=arm(id,c)
     append(old,c.node0,e);append(old,c.node1,e)
    elseif c.roadType==kinds.STREET then oldRoad[c.node0],oldRoad[c.node1]=true,true
    else error("removed-type") end
   else
    assert(entity(id) and not seen[id],"added-id")
    seen[id]=true
    append(incident,c.node0,s);append(incident,c.node1,s)
   end
  end
 end
 local out={nodes={},roads={},tracks={},action=action}
 local signature={}
 for n,list in pairs(incident)do
  if not used[n] then
   local rails,streets={},{}
   local affected=false
   for _,s in ipairs(list)do
    local c=s.comp
    if c.roadType==kinds.STREET then streets[#streets+1]=s
    elseif c.roadType==kinds.TRACK then
     rails[#rails+1]=s
     if conductor(c.roadTemplate) then affected=true end
    end
   end
   if affected and #streets>0 then
    assert(#list==4 and #rails==2 and #streets==2,"ambiguous-junction")
    local a,b=arm(rails[1].entity,rails[1].comp),arm(rails[2].entity,rails[2].comp)
    assert(a.template=="mrnickert_ultimate_metro::/ulr_third_rail.street_template"
     or a.template=="mrnickert_ultimate_metro::/ulr_third_rail_mirror.street_template"
     or a.template=="mrnickert_ultimate_metro::/ulr_third_rail_single.street_template","not-smooth")
    assert(near(at(a,n),at(b,n),.1),"offset-track")
    lineage(old,oldRoad,n,a,b)
    out.nodes[#out.nodes+1]=n
    out.tracks[a.id],out.tracks[b.id]=a,b
    for _,s in ipairs(streets)do
     local road=arm(s.entity,s.comp)
     assert(near(at(a,n),at(road,n),.1),"offset-road")
     out.roads[road.id]=road
    end
   end
  end
 end
 assert(#out.nodes>0 and #out.nodes<=8,"new-crossing-count")
 table.sort(out.nodes)
 for id in pairs(out.tracks)do signature[#signature+1]=id end
 table.sort(signature)
 return out,table.concat(out.nodes,",").."/"..table.concat(signature,",")
end

function M.new(write,submit)
 local queue,serial,budget,preview={},0,6,"none"
 local recent={}
 local function emit(job,stage,detail)
  write("[ULR R51 road] action="..job.id.." stage="..stage.." "..detail)
 end
 local function event(id,name,param)
  if id~=shared.STREET_BUILDER then return end
  if name=="builder.proposalCreate" then
   local ok,value=pcall(counts,param)
   preview=ok and value or "unsupported"
   return
  end
  if name~="builder.proposalApply" then return end
  serial=serial+1
  local job={id=serial,age=0,seeds={},points={},roadEnds={},reported={},preview=preview}
  preview="none"
  local ok,what=pcall(inspect,job,param,function(s,d)emit(job,s,d)end)
  if not ok or what=="ordinary" then
   if budget>0 then
    budget=budget-1
    emit(job,ok and "no-rail" or "unsupported","preview="..job.preview.." detail="..text(what))
   end
  elseif what=="watch" then
   if #queue==4 then emit(table.remove(queue,1),"unresolved","reason=queue-limit") end
   queue[#queue+1]=job
   if submit then
    local valid,proof,key=pcall(evidence,serial,param)
    if not valid then emit(job,"road-skip","reason="..text(proof));return end
    for _,old in ipairs(recent)do if key==old then emit(job,"road-skip","reason=duplicate");return end end
    recent[#recent+1]=key
    if #recent>32 then table.remove(recent,1) end
    emit(job,"road-candidate","nodes/tracks="..key)
    local okSubmit,accepted=pcall(submit,proof)
    if not okSubmit or not accepted then
     emit(job,"road-skip","reason="..(okSubmit and "verifier-declined" or text(accepted)))
    end
   end
  end
 end
 local function update()
  for i=#queue,1,-1 do
   local job=queue[i]
   job.age=job.age+1
   if job.age==2 or job.age==10 or job.age==30 then
    local ok,err=pcall(read,job,function(s,d)emit(job,s,d)end)
    if job.age==30 then
     table.remove(queue,i)
     if not ok or not next(job.reported) then emit(job,"unresolved","reason="..(ok and "no-matching-node" or text(err))) end
    end
   end
  end
 end
 return {event=event,update=update}
end
return M

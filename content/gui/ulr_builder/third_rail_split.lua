-- R51. Pair the latest proposalCreate with the matching native Apply. Never infer
-- success from a missing event or keep borrowed TF3 values between frames.
local core="mrnickert_ultimate_metro::/"
local side=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_side.lua"
local gap=core.."ulr_third_rail_gap.street_template"
local crossing=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_crossing.lua"
local trial=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_trial.lua"
local preflight=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_preflight.lua"
local ordinary=core.."ulr_third_rail.street_template"
local single=core.."ulr_third_rail_single.street_template"
local overhead=core.."ulr_light_rail.street_template"
local targets={[core.."ulr_third_rail.street_template"]=1,
 [core.."ulr_third_rail_single.street_template"]=1,
 [core.."ulr_third_rail_mirror.street_template"]=2}
local M={}

local function short(s)
 return (tostring(s):sub(1,180):gsub("[%s=]","_"))
end
local function decode(id)
 return id<0 and -id-1 or id
end
-- The native modifier can reorder both arrays and renumber new entities.
-- Preserve each old ID's own geometry and every proposed orientation.
local function vector(v)
 return string.format("%.17g,%.17g,%.17g",v.x,v.y,v.z)
end
local function shape(c)
 return table.concat({c.roadTemplate,c.node0,c.node1,vector(c.position0),vector(c.position1),
  vector(c.tangent0),vector(c.tangent1)},"/")
end
-- The modifier can relay street arms alongside a track replacement.
-- Keep these in the Apply fingerprint but never feed them to a rail tool.
local function streetModes(modes)
 -- LaneConfig.transportModes is a map, including explicit false values.
 -- TF3 exposes native maps through pairs; enumeration order is not stable.
 local entries={}
 for mode,enabled in pairs(modes)do
  assert(type(enabled)=="boolean" and #entries<64,"street-mode")
  entries[#entries+1]=type(mode)..":"..tostring(mode).."="..tostring(enabled)
 end
 table.sort(entries)
 return table.concat(entries,";")
end
local function streetProfile(c)
 assert(c.type==api.type.enum.BaseEdgeType.NORMAL and c.roadType==api.type.enum.RoadType.STREET
  and c.node0%1==0 and c.node1%1==0 and c.node0~=c.node1 and type(c.roadTemplate)=="string"
  and c.roadTemplate~="" and type(c.roadStyle)=="string" and c.roadStyle~="","street-profile")
 local fields={c.roadTemplate,c.roadStyle,tostring(c.roadType),tostring(c.type),tostring(c.typeIndex)}
 local lanes=c.laneConfigs
 assert(lanes and #lanes<=64,"street-lanes")
 for i=1,#lanes do
  local lane=lanes[i]
  fields[#fields+1]=table.concat({tostring(lane.width),tostring(lane.forward),tostring(lane.offset),
   tostring(lane.height),tostring(lane.speed),streetModes(lane.transportModes)},",")
 end
 return table.concat(fields,"|")
end
local function streetKey(c,n0,n1)
 return table.concat({streetProfile(c),n0 or c.node0,n1 or c.node1,vector(c.position0),vector(c.position1),
  vector(c.tangent0),vector(c.tangent1)},"/")
end
local function withinRelay(a,b)
 return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2<=.005^2
end
local function coincident(a,b)
 return a.x==b.x and a.y==b.y and a.z==b.z
end
-- One interior joint may receive a new ID when the modifier rebuilds a
-- through street. Outer node IDs and the orientation of each arm are fixed.
local function joint(a,b)
 local mid
 for _,id in ipairs({a.node0,a.node1})do
  if id==b.node0 or id==b.node1 then
   assert(not mid,"street-ambiguous-joint")
   mid=id
  end
 end
 assert(mid,"street-no-joint")
 local function inward(c)
  if c.node1==mid then return c.position1,c.tangent1,1 end
  return c.position0,c.tangent0,-1
 end
 local p,t,s=inward(a)
 local q,u,r=inward(b)
 local dot=(t.x*u.x+t.y*u.y+t.z*u.z)*s*r
 local scale=math.sqrt((t.x^2+t.y^2+t.z^2)*(u.x^2+u.y^2+u.z^2))
 assert(coincident(p,q) and scale>0 and dot<-.995*scale,"street-not-through")
 return mid
end
local function relay(roads,sources,extra,new,seen)
 local pair={}
 for _,pass in ipairs(roads)do if not pass.matched then pair[#pair+1]=pass end end
 assert(#pair==2 and #extra==2,"street-changed-count")
 local old=joint(sources[pair[1].id],sources[pair[2].id])
 local mid=joint(extra[1].comp,extra[2].comp)
 assert(old~=mid,"street-joint-unchanged")
 for _,pass in ipairs(roads)do
  assert(pass.node0~=mid and pass.node1~=mid,"street-reused-joint")
 end
 for _,pass in ipairs(pair)do
  local a=sources[pass.id]
  local n0,n1=a.node0==old and mid or a.node0,a.node1==old and mid or a.node1
  for _,edge in ipairs(extra)do
   local c=edge.comp
   if c.node0==n0 and c.node1==n1 then
    assert(not pass.matched,"street-ambiguous-relay")
    -- Create may reuse placeholder identities. Apply requires positive IDs.
    if edge.entity and edge.entity>0 then
     assert(not seen[edge.entity],"street-duplicate-relay")
     seen[edge.entity]=true
    end
    assert(streetProfile(a)==streetProfile(c),"street-changed-profile")
    local outer=a.node0==old and "position1" or "position0"
    assert(coincident(a[outer],c[outer]),"street-changed-position")
    assert(withinRelay(a.position0,c.position0) and withinRelay(a.position1,c.position1)
     and withinRelay(a.tangent0,c.tangent0) and withinRelay(a.tangent1,c.tangent1),"street-changed-geometry")
    pass.matched=true
    pass.added,pass.middle,pass.replacement=edge.entity,old,mid
    pass.liveKey,pass.live0,pass.live1=streetKey(c),n0,n1
    -- Placeholder IDs differ between Create and Apply. Preserve all coordinates.
    new[#new+1]="relay:"..pass.id..":"..streetKey(c,a.node0,a.node1)
   end
  end
  assert(pass.matched,"street-changed-outer")
 end
end
local function signature(street,target)
 local removed,added=street.removedSegments,street.addedSegments
 assert(#removed>=1 and #removed<=32 and #removed==#added,"count")
 local ids,old,new,seen={},{},{},{}
 local rails={removedSegments={},addedSegments={}}
 local roads,byShape,sources,extra,addedIds={},{},{},{},{}
 local enums=api.type.enum.RoadType
 for _,edge in ipairs(removed)do
  local c,id=edge.comp,decode(edge.entity)
  assert(not seen[id] and id>=0 and id%1==0,"duplicate-source")
  seen[id]=true
  if c.roadType~=nil and c.roadType==enums.STREET then
   assert(c.node0>=0 and c.node1>=0,"street-source-node")
   sources[id]=c
   local key=streetKey(c)
   assert(not byShape[key],"street-ambiguous-"..id)
   local road={id=id,node0=c.node0,node1=c.node1,key=key}
   byShape[key],roads[#roads+1]=road,road
   old[#old+1]="street:"..id..":"..key
  else
   assert(c.roadType==enums.TRACK,"non-track-source")
   ids[#ids+1]=id
   old[#old+1]=id..":"..shape(c)
   rails.removedSegments[#rails.removedSegments+1]=edge
  end
 end
 for _,edge in ipairs(added)do
  local c=edge.comp
  if c.roadType~=nil and c.roadType==enums.STREET then
   local key=streetKey(c)
   local road=byShape[key]
   if road then
    assert(not road.matched,"street-duplicate")
    road.matched=true
    if edge.entity and edge.entity>0 then road.added=edge.entity;addedIds[edge.entity]=true end
    new[#new+1]="street:"..key
   else extra[#extra+1]=edge end
  else
   assert(c.roadType==enums.TRACK and c.roadTemplate==target,"tool-target-mismatch")
   new[#new+1]=shape(c)
   rails.addedSegments[#rails.addedSegments+1]=edge
  end
 end
 assert(#ids>=1 and #ids<=16 and #roads<=16 and #rails.addedSegments==#ids,"track-count")
 if #extra>0 then relay(roads,sources,extra,new,addedIds) end
 table.sort(ids)
 table.sort(old)
 table.sort(new)
 return table.concat(ids,","),table.concat(old,";").."|"..table.concat(new,";"),rails,roads
end

local function roadDetails(param,trace)
 local street=param[1].proposal
 for _,kind in ipairs({"removedSegments","addedSegments"})do
  local list=street[kind]
  for i=1,math.min(32,#list)do
   local e=list[i]
   local c=e.comp
   if c.roadType==api.type.enum.RoadType.STREET then
    trace("street","kind="..kind.." id="..short(e.entity).." template="..short(c.roadTemplate)
     .." nodes="..short(c.node0)..","..short(c.node1).." p="..vector(c.position0).."/"..vector(c.position1)
     .." t="..vector(c.tangent0).."/"..vector(c.tangent1).." style="..short(c.roadStyle).." typeIndex="..short(c.typeIndex))
   end
  end
 end
end

-- Diagnostic only. The strict signature above is always checked first.
local function mismatchSummary(target,param)
 local street=param[1].proposal
 local removed,added=street.removedSegments,street.addedSegments
 local ids,names,seen={},{},{}
 for i=1,math.min(16,#added)do
  local edge=added[i]
  local name=edge and edge.comp and edge.comp.roadTemplate
  name=type(name)=="string" and name~="" and short(name) or "unknown"
  if not seen[name] then names[#names+1]=name;seen[name]=true end
  local old=removed[i]
  ids[i]=old and type(old.entity)=="number" and tostring(decode(old.entity)) or "?"
 end
 table.sort(ids)
 table.sort(names)
 return "target="..short(target).." actual="..table.concat(names,",")
  .." removed="..#removed.." added="..#added.." ids="..table.concat(ids,",")
end
local function near(a,b,sign)
 return math.abs(a.x-sign*b.x)<.01 and math.abs(a.y-sign*b.y)<.01 and math.abs(a.z-sign*b.z)<.01
end
local function matches(item,c)
 local source=item.source
 local flip=item.sign<0
 return c.node0==(flip and source.node1 or source.node0) and c.node1==(flip and source.node0 or source.node1)
  and near(c.position0,flip and source.p1 or source.p0,1) and near(c.position1,flip and source.p0 or source.p1,1)
  and near(c.tangent0,flip and source.t1 or source.t0,item.sign)
  and near(c.tangent1,flip and source.t0 or source.t1,item.sign)
end
-- A track modifier can omit result IDs. They are diagnostic only, never
-- authority to choose a replacement (even when TF3 supplies a full list).
local function describeResults(values)
 if values==nil then return "kind=absent count=? ids=-" end
 if type(values)~="table" and type(values)~="userdata" then return "kind=malformed count=? ids=-" end
 local n=#values
 local kind=n==0 and "empty" or n>64 and "large" or "normal"
 local ids,seen={},{}
 if type(values)=="table" and n==0 and next(values) then kind="malformed" end
 for i=1,math.min(64,n)do
  local id=values[i]
  if type(id)~="number" or id<0 or id%1~=0 or seen[id] then kind="malformed";break end
  seen[id]=true
  if i<=8 then ids[i]=id end
 end
 return "kind="..kind.." count="..n.." ids="..(#ids>0 and table.concat(ids,",") or "-")
end
local function resultLog(trace,stage,container,key)
 local ok,summary=pcall(function()return describeResults(container[key])end)
 trace(stage,ok and summary or "kind=malformed count=? ids=-")
end

local WORLD_FRAMES=30
-- Require the same edge at BOTH endpoints. Never search by proximity or
-- borrow an edge from a parallel track. Cache only for one world read.
local function incident(cache,node)
 if cache[node] then return cache[node] end
 local list=assert(api.engine.system.streetSystem.getNodeSegments(node),"node-unavailable")
 local n=#list
 assert(n<=16,"node-limit")
 if type(list)=="table" then
  for k in pairs(list)do
   assert(type(k)=="number" and k%1==0 and k>=1 and k<=n,"invalid-node-index")
  end
 end
 local ids,count={},0
 for i,id in ipairs(list)do
  count=count+1
  assert(i==count and count<=n,"invalid-node-order")
  assert(type(id)=="number" and id>=0 and id%1==0 and not ids[id],"invalid-node-list")
  ids[id]=true
 end
 assert(count==n,"incomplete-node-list")
 cache[node]=ids
 return ids
end
local function integer(v)
 return type(v)=="number" and v%1==0
end
local function finiteVector(v)
 local function valid(n)return type(n)=="number" and math.abs(n)<1e9 end
 return v and valid(v.x) and valid(v.y) and valid(v.z)
end
local function closePoint(p,q)
 return math.abs(p.x-q.x)<.1 and math.abs(p.y-q.y)<.1 and math.abs(p.z-q.z)<.1
end
-- Existence by itself says nothing about the identity now occupying an
-- old number. Only accept positive evidence that it is no longer our edge.
local function identifyOld(item,old,info)
 local engine,ct=api.engine,api.type.ComponentType
 local exists=engine.entityExists(old)
 info.exists=exists
 if exists==false then return true,"removed" end
 if exists~=true or ct.BASE_EDGE==nil then return false,"unknown-existence" end
 local c=engine.getComponent(old,ct.BASE_EDGE)
 if c==nil then return true,"non-edge" end
 local a,b=c.node0,c.node1
 info.details=" type="..short(c.type).." roadType="..short(c.roadType).." profile="..short(c.roadTemplate)
  .." nodes="..short(a)..","..short(b)
 local src=item.source
 if a==src.node0 or b==src.node0 or a==src.node1 or b==src.node1 then return false,"shared-node" end
 local types,roads=api.type.enum.BaseEdgeType,api.type.enum.RoadType
 if not integer(a) or not integer(b) or a<0 or b<0 or a==b
  or c.type==nil or (c.type~=types.NORMAL and c.type~=types.BRIDGE and c.type~=types.TUNNEL)
  or c.roadType==nil or (c.roadType~=roads.TRACK and c.roadType~=roads.STREET)
  or type(c.roadTemplate)~="string" or c.roadTemplate==""
  or type(c.roadStyle)~="string" or c.roadStyle=="" then return false,"invalid-edge" end
 local p,q,t,u=c.position0,c.position1,c.tangent0,c.tangent1
 if not finiteVector(p) or not finiteVector(q) or not finiteVector(t) or not finiteVector(u)
  or closePoint(p,q) or t.x*t.x+t.y*t.y<.0001 or u.x*u.x+u.y*u.y<.0001 then return false,"invalid-geometry" end
 if closePoint(p,src.p0) or closePoint(p,src.p1) or closePoint(q,src.p0) or closePoint(q,src.p1) then
  return false,"shared-position"
 end
 return true,"unrelated-edge"
end
local function worldEdge(item,target,cache,age,trace)
 local a,b=item.source.node0,item.source.node1
 local first,last=incident(cache,a),incident(cache,b)
 local found,reason,aligned=nil,"missing-common-edge",false
 for id in pairs(first)do
  if last[id] then
   local c=api.engine.getComponent(id,api.type.ComponentType.BASE_EDGE)
   if not c then reason="missing-component-"..id
   elseif not matches(item,c) then
    -- A reversed replacement cannot coexist with an unchanged original.
    -- Include coincident reverse geometry when checking uniqueness.
    if matches({source=item.source,sign=-item.sign},c) then
     assert(not aligned,"ambiguous-reverse-"..item.id)
     aligned=true
    end
    reason="geometry-"..id
   else
    assert(not aligned,"ambiguous-result-"..item.id)
    aligned=true
    if c.roadTemplate~=target or c.roadStyle.."_template"~=target then
     reason="template-"..id.."-"..short(c.roadTemplate)
    else found=id end
   end
  end
 end
 -- During callback readback the corrected native edge is the old source.
 -- Its disappearance from both endpoint lists can precede entity removal.
 local old=item.live or item.id
 if found and found~=old then
  assert(not first[old] and not last[old],"source-still-attached-"..old)
  local info={}
  local ok,clear,why=pcall(identifyOld,item,old,info)
  if not ok then why="unreadable-"..short(clear);clear=false end
  if item.lastOld~=old or age==1 or age==10 or age==WORLD_FRAMES or (clear and item.waited) then
   trace("identity","old="..old.." new="..found.." frame="..age.." exists="..short(info.exists)
    .." reason="..why..(info.details or ""))
  end
  item.lastOld,item.waited=old,not clear
  if not clear then return nil,"source="..old.." candidate="..found.." reason="..why end
 end
 if not found then return nil,"source="..item.id.." nodes="..a..","..b.." reason="..reason end
 return found
end
-- Report measured world geometry only. The replacement sign compares
-- the two edge orientations, not the mouse drag or rendered support side.
local profiles={[ordinary]="ordinary",[single]="single",[gap]="gap",
 [core.."ulr_third_rail_mirror.street_template"]="mirror"}
local function direction(trace,item,id,c,phase)
 local function xy(v)return string.format("%.2f,%.2f",v.x,v.y)end
 trace("direction","edge="..id.." source="..item.id.." sign="..item.sign
  .." nodes="..c.node0.."->"..c.node1.." xy="..xy(c.position0).."->"..xy(c.position1)
  .." tangent="..xy(c.tangent0).."->"..xy(c.tangent1)
  .." profile="..(profiles[c.roadTemplate] or "unknown").." phase="..phase
  .." sourceNodes="..item.source.node0.."->"..item.source.node1)
end

local function degreeTwo(cache,node,a,b)
 local ids=incident(cache,node)
 assert(a~=b and ids[a] and ids[b],"street-joint-arms")
 for id in pairs(ids)do assert(id==a or id==b,"street-joint-degree") end
end
local function replacements(job,trace,age)
 local mapped,used,cache={},{},{}
 for _,item in ipairs(job.items)do
  local id,reason=worldEdge(item,job.target,cache,age,trace)
  if not id then return nil,reason end
  assert(not used[id],"non-bijective-"..id)
  used[id]=true
  mapped[item.id]=id
 end
 if #job.passes>0 then
  local changes,claimed={},{}
  for _,road in ipairs(job.passes)do
   local n0,n1=road.live0 or road.node0,road.live1 or road.node1
   local left,right=incident(cache,n0),incident(cache,n1)
   local match
   for id in pairs(left)do
    if right[id] then
     local c=api.engine.getComponent(id,api.type.ComponentType.BASE_EDGE)
     if c and c.roadType==api.type.enum.RoadType.STREET and streetKey(c)==(road.liveKey or road.key) then
      assert(not match,"street-ambiguous-"..road.id)
      match=id
     end
    end
   end
   if not match then return nil,"street-missing-"..road.id end
   assert(not claimed[match] and not used[match] and (not road.added or road.added==match),"street-id-"..road.id)
   changes[road.id],claimed[match]=match,true
   if age==1 or age==10 then trace("street-match","source="..road.id.." live="..match.." nodes="..n0..","..n1) end
  end
  local relayInfo=job.relayInfo
  if relayInfo then
   local a,b=relayInfo.anchor,relayInfo.companion
   degreeTwo(cache,relayInfo.live,changes[a],changes[b])
   -- The second arm has no crossing of its own. Only expose the anchor
   -- to crossing validation after proving the whole live pair.
   changes[b]=nil
   job.streetFar={[a]=relayInfo.live}
   if not relayInfo.logged then
    trace("street-relay","anchor="..a.." companion="..b.." middle="..relayInfo.middle.." live="..relayInfo.live.." degree=2")
    relayInfo.logged=true
   end
  end
  job.streetMap=changes
 end
 local live={removedSegments={},addedSegments={}}
 for i,item in ipairs(job.items)do
  local id=mapped[item.id]
  item.live=id
  trace("live","source="..item.id.." replacement="..id.." desired="..short(item.desired))
  live.removedSegments[i]={entity=id}
  live.addedSegments[i]={comp=api.engine.getComponent(id,api.type.ComponentType.BASE_EDGE)}
  pcall(direction,trace,item,id,live.addedSegments[i].comp,"native")
 end
 local current,why=side.classify(live,targets[job.target])
 assert(current and #current==#job.items,why or "live-classification")
 if job.streetMap then
  local ok,reason=crossing.checkStreets(job,current)
  if not ok then return nil,reason end
 end
 return current
end

local function verifyTrack(item,c,target)
 local enums=api.type.enum
 assert(c and c.roadTemplate==target and c.roadStyle.."_template"==target,"track-style")
 assert(c.roadType==enums.RoadType.TRACK and c.type==enums.BaseEdgeType.NORMAL and matches(item,c),"track-shape")
 assert(math.abs(c.distance-5)<.001,"spacing-"..short(c.distance))
 assert(#c.objects==0,"attached-objects-"..#c.objects)
 local modes=enums.TransportMode
 local lane=c.laneConfigs[1]
 assert(#c.laneConfigs==1 and math.abs(lane.speed-110/3.6)<.001 and math.abs(lane.width-6)<.001
  and lane.transportModes[modes.ELECTRIC_TRAIN] and lane.transportModes[modes.ELECTRIC_TRAM_TRACK],"electric-lane")
end
local function verifyFences(item,c)
 assert(#item.fences==#c.edgeDecorations,"fence-count")
 for i,d in ipairs(c.edgeDecorations)do
  assert(item.fences[i][1]==d[1] and item.fences[i][2]==d[2],"fence-changed")
 end
end
local function size(list,field,limit)
 assert(type(list)=="table" or type(list)=="userdata","missing-"..field)
 local n=#list
 assert(n<=limit,"oversized-"..field)
 if type(list)=="table" then
  for k in pairs(list)do assert(integer(k) and k>=1 and k<=n,"invalid-index-"..field) end
 end
 return n
end

-- Compare every declared BaseNodeConfig field in order. Only the selected
-- incident edges may change identity. Never rewrite a borrowed configuration.
local function compareConfig(old,new,edge,replacement,diff,optional,second,secondReplacement)
 local function field(record,k)
  local ok,value=pcall(function()return record[k]end)
  if ok then return value end
  -- Unreadable must remain distinct from an explicitly absent optional flag.
  return "unreadable"
 end
 local function check(field,a,b,kind)
  if field=="userModifiedLaneConnections" and a==nil and b==nil then
   optional(field)
   return
  end
  local valid=(kind=="boolean" and type(a)=="boolean")
   or (kind=="duration" and type(a)=="number" and math.abs(a)<math.huge)
   or ((kind=="integer" or kind=="edge") and integer(a) and (kind~="edge" or a>=0))
  local expected=a
  if kind=="edge" and type(edge)=="table" then expected=edge[a] or a
  elseif kind=="edge" and a==edge then expected=replacement
  elseif kind=="edge" and second and a==second then expected=secondReplacement end
  if not valid or expected~=b then
   diff(field,a,b,expected)
  end
 end
 local function array(path,a,b,compare)
  local okA,n=pcall(size,a,path,256)
  local okB,m=pcall(size,b,path,256)
  if not okA or not okB then
   diff(path,okA and n or short(n),okB and m or short(m),"ordered-list")
   return
  end
  check(path..".count",n,m,"integer")
  for i=1,math.max(n,m)do
   local x,y=field(a,i),field(b,i)
   local key=path.."["..i.."]"
   if x==nil or y==nil then diff(key,x,y,"entry")
   else compare(key,x,y) end
  end
 end
 if not old or not new then diff("BASE_NODE_CONFIG",old,new,"config");return end
 for _,k in ipairs({"doubleSlipSwitch","userModifiedLaneConnections","userModifiedTrafficLightStates"})do
  check(k,field(old,k),field(new,k),"boolean")
 end
 check("trafficLightPreference",field(old,"trafficLightPreference"),field(new,"trafficLightPreference"),"integer")
 array("laneConnections",field(old,"laneConnections"),field(new,"laneConnections"),function(path,a,b)
  for _,k in ipairs({"segment0","segment1"})do check(path.."."..k,field(a,k),field(b,k),"edge") end
  for _,k in ipairs({"lane0","lane1"})do check(path.."."..k,field(a,k),field(b,k),"integer") end
  for _,k in ipairs({"withRoad","withTram"})do check(path.."."..k,field(a,k),field(b,k),"boolean") end
 end)
 array("crosswalks",field(old,"crosswalks"),field(new,"crosswalks"),function(path,a,b) check(path,a,b,"edge") end)
 local before,after=field(old,"trafficLightConfig"),field(new,"trafficLightConfig")
 if not before or not after then diff("trafficLightConfig",before,after,"config");return end
 check("trafficLightType",field(before,"trafficLightType"),field(after,"trafficLightType"),"integer")
 array("states",field(before,"states"),field(after,"states"),function(path,a,b)
  check(path..".duration",field(a,"duration"),field(b,"duration"),"duration")
  check(path..".minDuration",field(a,"minDuration"),field(b,"minDuration"),"duration")
  check(path..".canSkip",field(a,"canSkip"),field(b,"canSkip"),"boolean")
  array(path..".lockedLanes",field(a,"lockedLanes"),field(b,"lockedLanes"),function(k,x,y) check(k,x,y,"integer") end)
 end)
end

-- Also used by the detached R31 control, with the piece incident at this
-- endpoint. No live object or proposal is modified by this comparison.
function M.checkEndpointConfig(old,new,edge,replacement,second,secondReplacement)
 compareConfig(old,new,edge,replacement,function(path,a,b,expected)
  error("config-"..path.."-live-"..short(a).."-new-"..short(b).."-expected-"..short(expected))
 end,function()end,second,secondReplacement)
end

-- A correction may use only the selected replacement in its actual live
-- orientation. Never move a cut onto an unselected extension of a gap.
local function hasGapNeighbour(c,plan)
 local far=c.node0==plan.node and c.node1 or c.node0
 for id in pairs(incident({},far))do
  local edge=assert(api.engine.getComponent(id,api.type.ComponentType.BASE_EDGE),"lost-neighbour")
  if edge.roadTemplate==gap then return true end
 end
 return false
end

local function candidate(item,current,job,road)
 assert(current.id==item.live and current.sign==1,"wrong-live-orientation")
 if item.reason=="connector" then
  if current.reason=="connector" and current.connector==item.connector then return "connector",{} end
  return nil,"changed-connector"
 end
 if current.reason=="connector" or item.source.template==gap then return nil,"protected-gap" end
 local c=api.engine.getComponent(item.live,api.type.ComponentType.BASE_EDGE)
 local plan,why,projection=trial.plan(item.live,c,nil,road)
 if not item.desired or current.desired~=item.desired then return nil,"side-unconfirmed" end
 if plan and (plan.degree==3 or plan.degree==4) then
  if plan.side~=item.desired then return nil,"side-hit-mismatch" end
  if hasGapNeighbour(c,plan) then return nil,"adjacent-gap" end
  return "split",plan
 end
 -- Never use a simple flip as a fallback for an unsafe junction cut.
 if projection and projection.live then return nil,why or "unresolved-projection" end
 if #job.items>1 and item.desired~=targets[job.target]
  and item.paired==item.desired and current.paired==item.desired then
  local a,b=api.engine.system.streetSystem.getNodeSegments(c.node0),api.engine.system.streetSystem.getNodeSegments(c.node1)
  if #a>=1 and #a<=2 and #b>=1 and #b<=2 then return "orientation",{side=item.desired} end
 end
 return nil,why or "native-side"
end

-- The approach cut follows the actual native side. It is eligible only
-- opposite the same verified direct link on both sides of the native edit.
local function approachCandidate(item,now,job,current,trace,road)
 local before,after=item.approach,now.approach
 if not before or not after or before.key~=after.key or before.node~=after.node
  or item.source.template==gap then return nil,"changed-approach" end
 local link
 for i,other in ipairs(job.items)do
  if before.link==other.id or after.link==other.live then
   if link or before.link~=other.id or after.link~=other.live or other.connector~=before.key
    or current[i].connector~=after.key or other.reason~="connector" then return nil,"changed-link" end
   link=other
  end
 end
 if not link and not (before.gap and after.gap and before.link==after.link) then return nil,"connector-not-selected" end
 local c=api.engine.getComponent(item.live,api.type.ComponentType.BASE_EDGE)
 local plan,why=trial.approach(item.live,c,after.link,road)
 if not plan then return nil,why end
 if plan.node~=after.node or plan.side~=targets[job.target] then return nil,"approach-profile" end
 if hasGapNeighbour(c,plan) then return nil,"adjacent-gap" end
 trace("approach","edge="..item.live.." link="..after.link.." side="..plan.side.." distance="..plan.distance)
 item.link=link
 return link and "combined" or "approach",plan
end

-- Only the diverging arm is eligible. The far nodes provide a stable
-- identity even if TF3 replaced or reversed the stem and sibling too.
local function branchCandidate(item,now,job,trace,road)
 local before,after=item.branch,now.branch
 if not before or not after or item.source.template==gap
  or item.connector or now.connector then return nil,"changed-branch" end
 for _,field in ipairs({"node","far","stem","base"})do
  if before[field]~=after[field] then return nil,"changed-branch-"..field end
 end
 local c=api.engine.getComponent(item.live,api.type.ComponentType.BASE_EDGE)
 local plan,why=trial.branch(item.live,c,road)
 if not plan then return nil,why end
 if plan.side~=targets[job.target] or plan.node~=after.node or plan.far~=after.far
  or plan.stem~=after.stem or plan.base~=after.base then return nil,"branch-mismatch" end
 if hasGapNeighbour(c,plan) then return nil,"adjacent-gap" end
 trace("branch","edge="..item.live.." side="..plan.side.." hit="..plan.hit.." distance="..plan.distance)
 return "branch",plan
end

local ranks={combined=1,connector=2,approach=3,split=4,branch=5,orientation=6}
local function ranked(a,b)
 if a.action==b.action then return a.id<b.id end
 return ranks[a.action]<ranks[b.action]
end
local function choose(job,current,trace)
 local choices={}
 for i,item in ipairs(job.items)do
  local action,plan
  if item.approach or current[i].approach then
   local ok
   ok,action,plan=pcall(approachCandidate,item,current[i],job,current,trace)
   if not ok then action,plan=nil,short(action) end
  elseif item.branch or current[i].branch then
   local ok
   ok,action,plan=pcall(branchCandidate,item,current[i],job,trace)
   if not ok then action,plan=nil,short(action) end
  else
   action,plan=candidate(item,current[i],job)
   if not action and (item.branchReason or current[i].branchReason or item.basis=="turnout-unknown") then
    trace("branch","edge="..item.live.." skip="..short(item.branchReason or current[i].branchReason or "unconfirmed-turnout"))
   end
  end
  if action then
   item.action,item.plan=action,plan
   choices[#choices+1]=item
  else trace("skip","edge="..item.live.." reason="..short(plan)) end
 end
 table.sort(choices,ranked)
 local item=choices[1]
 if item then
  trace("choose","action="..item.action.." edge="..item.live.." distance="..short(item.plan.distance)
   .." junction="..short(item.plan.node).." side="..short(item.plan.side or item.desired))
 end
 return item,choices
end

-- Only the immediate continuation of the winning approach may touch a
-- mixed three-arm endpoint. Verify all arm identities in both snapshots.
local function boundaryDecision(job,item,now,primary)
 if not primary or (primary.action~="combined" and primary.action~="approach") then return "no-chosen-approach" end
 local a,b=item.boundary,now.boundary
 if not a or not b then return item.boundaryReason or now.boundaryReason or "boundary-changed" end
 if a.node~=b.node or a.near~=b.near or a.approach~=primary.id or b.approach~=primary.live
  or a.near==primary.plan.node then return "boundary-link" end
 local mapped,seen={},{}
 for _,other in ipairs(job.items)do mapped[other.id]=other.live end
 for id,arm in pairs(a.arms)do
  local live=mapped[id] or id
  local current=b.arms[live]
  if not current or seen[live] or current.far~=arm.far or current.roadType~=arm.roadType then
   return "boundary-membership"
  end
  if not mapped[id] and (current.template~=arm.template or current.style~=arm.style) then
   return "boundary-profile"
  end
  seen[live]=true
 end
 return "whole"
end

-- Support selection is independent of the inherited visual vote. A
-- confirmed cut can change only its survivor, never the gap or its side.
local function supportDecision(job,item,now,primary)
 if item.connector or now.connector then return "connector" end
 if job.target~=ordinary or item.source.template~=overhead or now.source.template~=ordinary then return "profile" end
 if item.directBasis~="no-pair" then return "before-"..short(item.directBasis) end
 if now.directBasis~="no-pair" then return "after-"..short(now.directBasis) end
 if not item.supportClear then return "before-invalid" end
 if not now.supportClear then return "after-invalid" end
 if item.supportBlock then return item.supportBlock end
 if item.action then
  if item~=primary then return "pending-"..item.action end
  if item.action=="combined" or item.action=="approach" or item.action=="branch" then return "remainder" end
  return "protected-"..item.action
 end
 if item.branch or now.branch or item.approach or now.approach then return "no-junction-cut" end
 if item.supportTopology=="degree-3" or now.supportTopology=="degree-3" then
  return boundaryDecision(job,item,now,primary)
 end
 if item.supportTopology~="plain" then return "before-"..short(item.supportTopology) end
 if now.supportTopology~="plain" then return "after-"..short(now.supportTopology) end
 if #job.items<2 then return "native-single" end
 return "whole"
end

local function withSupports(job,current,primary,trace)
 local extras={}
 for i,item in ipairs(job.items)do
  local now=current[i]
  local reason=supportDecision(job,item,now,primary)
  trace("support-check","edge="..item.live.." before="..short(item.directBasis)
   .." after="..short(now.directBasis).." reason="..reason
   .." evidence="..short(item.supportEvidence).."/"..short(now.supportEvidence))
  if reason=="remainder" then
   item.supportEligible,item.singleRemainder=true,true
  elseif reason=="whole" then
   item.supportEligible=true
   extras[#extras+1]=item
  end
 end
 local whole=#extras
 if whole==0 and not (primary and primary.singleRemainder) then return primary end
 table.sort(extras,function(a,b)return a.id<b.id end)
 if not primary then
  primary=table.remove(extras,1)
  primary.action,primary.plan="support",{}
  trace("choose","action=support edge="..primary.live)
 end
 if #extras>0 then primary.extras=extras end
 trace("support-plan","edge="..primary.live.." whole="..whole.." remainder="..tostring(primary.singleRemainder==true))
 return primary
end

-- R51. A support-only edit is never an anchor. Follow only selected
-- paired edges with matching geometry in both snapshots, starting at an
-- already correct 5/5 pair. A reverse joint flips the local side number.
local function sameTerminal(a,b)
 if not a or not b then return a==b end
 if a.node~=b.node or not near(a.pos,b.pos,1) then return false end
 for _,key in ipairs({"own","peer","street"})do
  local x,y=a[key],b[key]
  if x.far~=y.far or not near(x.p,y.p,1) or not near(x.t,y.t,1) then return false end
  if key~="own" and (x.id~=y.id or x.style~=y.style or x.template~=y.template) then return false end
 end
 return true
end

local function orientationDecision(item,now,job,byId)
 if item.source.template~=overhead or item.supportBlock then return item.supportBlock or "source-profile" end
 if not item.pairEnds or not now.pairEnds or now.paired~=item.paired
  or item.desired~=item.paired or now.desired~=item.paired then return "unconfirmed" end
 if item.paired==targets[job.target] then return "anchor" end
 if item.connector or item.approach or item.branch or now.connector or now.approach or now.branch
  or (item.action and item.action~="orientation") then return "priority" end
 local a,b=item.orientation,now.orientation
 if not a or not b then return item.orientationReason or now.orientationReason or "topology" end
 if a.finish~=b.finish or not sameTerminal(a.terminal,b.terminal) then return "changed-terminal" end
 if b.terminal and (byId[b.terminal.peer.id] or byId[b.terminal.street.id]) then return "selected-peer" end
 for node,id in pairs(a.joins)do
  if b.joins[node]~=(byId[id] and byId[id].live or id) then return "changed-joint" end
 end
 if a.turnout or b.turnout then return "stem-proof" end
 if a.seam or b.seam then return "seam-proof" end
 return "candidate"
end

local function alignedJoin(node,a,b)
 local startA,startB=a.source.node0==node,b.source.node0==node
 local sign=startA==startB and -1 or 1
 if (a.paired==b.paired)~=(sign==1) then return false end
 local x=startA and a.source.t0 or a.source.t1
 local y=startB and b.source.t0 or b.source.t1
 local u,v=math.sqrt(x.x*x.x+x.y*x.y),math.sqrt(y.x*y.x+y.y*y.y)
 return sign*(x.x*y.x+x.y*y.y)>=.995*u*v and math.abs(x.z/u-sign*y.z/v)<=.04
end

-- These two exceptions are attached to a retained through split only.
-- Neither may serve as a starting point for further orientation edits.
local function splitNeighbour(job,current,i,primary,byId,byLive,states,trace)
 if not primary or primary.action~="split" or primary.plan.degree~=3 then return nil,"missing-split" end
 local item,now=job.items[i],current[i]
 local a,b=item.orientation,now.orientation
 local node=primary.plan.node
 local k=byLive[primary.live]
 local why=crossing.orientationPeer(item,now,byId,byLive,trace,states[i]=="seam-proof")
 if why then return nil,why end
 local joint,id=next(b.joins)
 if not joint or next(b.joins,joint) then return nil,"regular-joint" end
 local j=byLive[id]
 if not j or not alignedJoin(joint,now,current[j]) then return nil,"joint-anchor" end
 if states[i]=="seam-proof" then
  if not a.seam or a.seam~=b.seam or b.terminal.peer.id~=b.seam then return nil,"changed-seam" end
  if j~=k or joint==node or primary.plan.side~=primary.paired then return nil,"split-anchor" end
  why=crossing.orientationPeer(primary,current[k],byId,byLive,trace)
  if why then return nil,why end
  return "terminal-seam"
 end
 if not a.turnout or not b.turnout or a.turnout.node~=node or b.turnout.node~=node then return nil,"changed-turnout" end
 local old,new=a.turnout.legs,b.turnout.legs
 if not old[primary.id] or not new[primary.live]
  or not alignedJoin(node,now,{source=current[k].source,paired=primary.plan.side}) then return nil,"split-axis" end
 for other,x in pairs(old)do
  if other~=primary.id then
   local y=new[other]
   if not y or byId[other] or byLive[other] or x.node0~=y.node0 or x.node1~=y.node1
    or (x.node0~=primary.plan.otherNode and x.node1~=primary.plan.otherNode)
    or x.template~=y.template or x.style~=y.style or x.roadType~=y.roadType or x.kind~=y.kind
    or not near(x.t0,y.t0,1) or not near(x.t1,y.t1,1) or not near(x.p0,y.p0,1)
    or not near(x.p1,y.p1,1) then return nil,"changed-diverging-leg" end
  end
 end
 if states[j]~="anchor" then return nil,"no-direct-anchor" end
 why=crossing.orientationPeer(job.items[j],current[j],byId,byLive,trace)
 if why then return nil,why end
 return "turnout-stem"
end

local function withOrientations(job,current,primary,trace)
 if #job.items<2 or (job.target~=ordinary and job.target~=core.."ulr_third_rail_mirror.street_template") then return primary end
 local byId,byLive,states,extra={},{},{},{}
 for i,item in ipairs(job.items)do byId[item.id],byLive[item.live]=item,i end
 for i,item in ipairs(job.items)do
  if item.paired then states[i]=orientationDecision(item,current[i],job,byId) end
 end
 for _=1,#job.items do
  local changed=false
  for i,now in ipairs(current)do
   if states[i]=="candidate" then
    for node,id in pairs(now.orientation.joins)do
     local j=byLive[id]
     if (states[j]=="anchor" or states[j]=="aligned") and alignedJoin(node,now,current[j]) then
      states[i],changed="aligned",true
      break
     end
    end
   end
  end
  if not changed then break end
 end
 for i,item in ipairs(job.items)do
  local now,reason=current[i],states[i]
  if reason and item.paired~=targets[job.target] then
   if reason=="candidate" then reason="no-anchor" end
   local detail
   if reason=="stem-proof" or reason=="seam-proof" then
    local ok,proof,why=pcall(splitNeighbour,job,current,i,primary,byId,byLive,states,trace)
    if ok and proof then
     reason,item.requiresSplit=proof,primary.live
    else
     reason=reason=="stem-proof" and "turnout" or "unmatched-peer"
     detail=ok and why or "unreadable"
    end
   end
   trace("orientation-check","edge="..item.live.." desired="..item.paired.." reason="..reason
    ..(detail and " detail="..detail or "")..(item.requiresSplit and " split="..item.requiresSplit or ""))
   if item.terminalNote and item.terminalNote~=now.terminalNote then
    trace("boundary","edge="..item.live.." phase=before "..item.terminalNote)
   end
   if now.terminalNote then trace("boundary","edge="..item.live.." phase=live "..now.terminalNote) end
   if (reason=="aligned" or item.requiresSplit) and item~=primary then
    item.action,item.plan="orientation",{side=item.paired}
    item.pairedEdit=true
    item.streetEnd=now.orientation.terminal
    extra[#extra+1]=item
   end
  end
 end
 if #extra==0 then return primary end
 table.sort(extra,function(a,b)return a.id<b.id end)
 if not primary then
  primary=table.remove(extra,1)
  trace("choose","action=orientation edge="..primary.live.." side="..primary.paired)
 end
 if #extra>0 then primary.orientations=extra end
 return primary
end

local function copyItem(item)
 local out={}
 for k,v in pairs(item)do out[k]=v end
 return out
end

-- This projection is permitted only after the native railway crossing
-- and all four arms were matched by crossing.choose in both snapshots.
local function oppositeCut(item,now,job,current,road,trace)
 local before=item.roadExit and item.roadExit[road.node]
 if not before then return nil,"missing-before" end
 local arm,after=copyItem(item),copyItem(now)
 arm.approach,arm.branch=before.approach,before.branch
 after.approach,after.branch=side.roadExit(now,road)
 local action,plan
 if arm.approach or after.approach then
  action,plan=approachCandidate(arm,after,job,current,trace,road)
 elseif arm.branch or after.branch then
  action,plan=branchCandidate(arm,after,job,trace,road)
 else
  action,plan=candidate(arm,after,job,road)
 end
 if not action or action=="orientation" or not plan.node or plan.node==road.node then return nil,plan end
 arm.action,arm.plan=action,plan
 return arm
end

-- Keep the highest ranked R45 choice within each turnout complex.
-- A connector already covered by an approach is not a second operation.
local function junctionNodes(a)
 if a.action=="connector" then
  local first,last=a.connector:match("^(%d+)%-(%d+)$")
  return assert(tonumber(first),"connector-key"),assert(tonumber(last),"connector-key")
 end
 return a.plan.node,a.plan.otherNode
end

local function merge(job,current,choices,level,primary,trace)
 local batch=level and level.crossing or {nodes={},byNode={},arms={},byLive={}}
 local byLive,candidates={},{}
 for i,item in ipairs(job.items)do byLive[item.live]=i end
 for _,choice in ipairs(choices)do
  if choice.action~="orientation" then candidates[#candidates+1]=choice end
 end
 for _,arm in ipairs(batch.arms)do
  local i=byLive[arm.live]
  local a,b=arm.source.node0,arm.source.node1
  if not (arm.plan.ends[a] and arm.plan.ends[b]) then
   local road=batch.byNode[arm.plan.node]
   local cut,why=oppositeCut(job.items[i],current[i],job,current,road,trace)
   if cut then candidates[#candidates+1]=cut
   else trace("batch-skip","edge="..arm.live.." reason="..short(why or "no-opposite")) end
  end
 end
 table.sort(candidates,ranked)
 local fixed,occupied={},{}
 for _,a in ipairs(candidates)do
  local x,y=junctionNodes(a)
  if occupied[x] or occupied[y] then
   trace("batch-skip","edge="..a.live.." reason=overlapping-turnout")
  else
   occupied[x]=true
   if y then occupied[y]=true end
   fixed[#fixed+1]=a
  end
 end
 if #fixed==0 then return level end
 if #fixed==1 and not level then return nil end
 local function attach(a)
  assert(not a.supportBlock,a.supportBlock)
  local p=a.plan
  local arm=batch.byLive[a.live]
  if not arm then
   arm=copyItem(a)
   arm.action,arm.link,arm.extras,arm.orientations,arm.singleRemainder="crossing",nil,nil,nil,nil
   arm.plan={node=p.node,length=p.length or a.length,ends={}}
   batch.byLive[a.live]=arm
   batch.arms[#batch.arms+1]=arm
  end
  assert(not arm.fixed,"duplicate-junction")
  arm.fixed=a
  if a.action=="connector" then
   assert(not next(arm.plan.ends),"connector-road")
   arm.plan.whole=true
  else
   assert(not arm.plan.ends[p.node] and math.abs(p.length-arm.plan.length)<.05,"incompatible-cuts")
   assert(not arm.plan.side or arm.plan.side==p.side,"junction-orientation")
   arm.plan.ends[p.node]={fixed=p.distance}
   arm.plan.side=p.side
   arm.survivor=supportDecision(job,a,current[byLive[a.live]],a)=="remainder"
  end
 end
 for _,a in ipairs(fixed)do
  attach(a)
  if a.link then attach(a.link) end
 end
 table.sort(batch.arms,function(a,b)return a.id<b.id end)
 local first=batch.arms[1]
 first.crossing=batch
 batch.merged=true
 if primary and primary.action~="orientation" then
  first.extras,first.orientations=primary.extras,primary.orientations
 end
 trace("choose","action=batch arms="..#batch.arms.." nodes="..#batch.nodes.." turnouts="..#fixed)
 return first
end

local function roadPlan(job,current,trace)
 -- Road planning must never overwrite a pending R45 fallback.
 local detached=copyItem(job)
 detached.items={}
 for i,a in ipairs(job.items)do detached.items[i]=copyItem(a) end
 return crossing.choose(detached,current,trace)
end

local function verifiedPiece(item,id,c,expected,trace)
 verifyTrack({source=expected,sign=1},c,expected.template)
 verifyFences(item,c)
 local owner=api.engine.getComponent(id,api.type.ComponentType.PLAYER_OWNED)
 assert(owner and owner.player==item.player,"readback-owner")
 -- Other pieces may still be pending. Log each verified piece once.
 if not expected.reported then
  pcall(direction,trace,item,id,c,"verified")
  expected.reported=true
 end
end

local function verifyOne(result,age,trace)
 local item=result.item
 local a,b=item.expected[1],item.expected[2]
 local cache,ct={},api.type.ComponentType
 if not b then
  local id,missing=worldEdge(item,a.template,cache,age,trace)
  if not id then return false,missing end
  result.id,result.target=id,a.template
  verifiedPiece(item,id,api.engine.getComponent(id,ct.BASE_EDGE),a,trace)
  if item.streetEnd then
   local current,why=side.readTerminal(id,item.streetEnd)
   if not sameTerminal(item.streetEnd,current) then return false,"terminal-"..short(why or "changed") end
  end
 else
  -- Match the complete pair from both original nodes, not a nearby piece
  -- or a callback result index. Midpoint orientation follows the proposal.
  local left,right=incident(cache,a.node0),incident(cache,b.node1)
  local first,last,mid
  for id in pairs(left)do
   local c=api.engine.getComponent(id,ct.BASE_EDGE)
   if c and c.node0==a.node0 and near(c.position1,a.p1,1) then
    assert(not first,"duplicate-first-piece")
    first,mid=id,c.node1
   end
  end
  if not first then return false,"first-piece" end
  assert(integer(mid) and mid>=0 and mid~=a.node0 and mid~=b.node1,"invalid-midpoint")
  for id in pairs(right)do
   local c=api.engine.getComponent(id,ct.BASE_EDGE)
   if c and c.node0==mid and c.node1==b.node1 then
    assert(not last,"duplicate-last-piece")
    last=id
   end
  end
  if not last then return false,"last-piece" end
  local middle=incident(cache,mid)
  if not middle[first] or not middle[last] then return false,"midpoint-links" end
  for id in pairs(middle)do assert(id==first or id==last,"midpoint-degree") end
  local node=api.engine.getComponent(mid,ct.BASE_NODE)
  if not node or not near(node.position,a.p1,1) then return false,"midpoint-position" end
  if item.live~=first and item.live~=last then
   if left[item.live] or right[item.live] then return false,"old-still-attached" end
   local clear,why=identifyOld(item,item.live,{})
   if not clear then return false,why end
  end
  a.node1,b.node0=mid,mid
  result.id,result.target=first..","..last,a.template..","..b.template
  verifiedPiece(item,first,api.engine.getComponent(first,ct.BASE_EDGE),a,trace)
  verifiedPiece(item,last,api.engine.getComponent(last,ct.BASE_EDGE),b,trace)
 end
 result.electric=true
 return true
end
-- Check all two/three-piece crossing runs from their fixed original
-- endpoints. Native IDs may be recycled anywhere in the same batch.
local function verifyCrossing(result,age,trace)
 local batch=result.item.crossing
 local cache,seen,ends,ids,styles={},{},{},{},{}
 local ct=api.type.ComponentType
 local singles,oriented=0,0
 for _,arm in ipairs(batch.arms)do
  local pieces=arm.expected
  ends[pieces[1].node0],ends[pieces[#pieces].node1]=true,true
 end
 for _,arm in ipairs(batch.arms)do
  local pieces=arm.expected
  local first,last=pieces[1].node0,pieces[#pieces].node1
  local node,previous=first,nil
  arm.verifiedEnds={}
  for i,piece in ipairs(pieces)do
   local list=incident(cache,node)
   local found,edge
   for id in pairs(list)do
    local c=api.engine.getComponent(id,ct.BASE_EDGE)
    if c and c.node0==node and near(c.position1,piece.p1,1) and near(c.position0,piece.p0,1) then
     assert(not found,"duplicate-crossing-piece")
     found,edge=id,c
    end
   end
   if not found then return false,"missing-crossing-piece" end
   assert(not seen[found],"shared-crossing-piece")
   seen[found]={node,edge.node1}
   if previous then
    if not list[previous] then return false,"midpoint-links" end
    for id in pairs(list)do assert(id==found or id==previous,"midpoint-degree") end
   end
   local nextNode=edge.node1
   if i<#pieces then
    assert(integer(nextNode) and nextNode>=0 and not ends[nextNode],"invalid-midpoint")
    ends[nextNode]=true
    local n=api.engine.getComponent(nextNode,ct.BASE_NODE)
    if not n or not near(n.position,piece.p1,1) then return false,"midpoint-position" end
   elseif nextNode~=last or not incident(cache,last)[found] then return false,"crossing-endpoint" end
   piece.node0,piece.node1=node,nextNode
   verifiedPiece(arm,found,edge,piece,trace)
   if i==1 then arm.verifiedEnds[first]={id=found,mid=nextNode} end
   if i==#pieces then arm.verifiedEnds[last]={id=found,mid=node} end
   ids[#ids+1],styles[#styles+1]=found,piece.template
   if piece.template==single then singles=singles+1 end
   previous,node=found,nextNode
  end
  if arm.plan.side and arm.plan.side~=targets[result.item.nativeProfile] then oriented=oriented+1 end
 end
 for _,arm in ipairs(batch.arms)do
  local reused=seen[arm.live]
  for _,node in ipairs({arm.source.node0,arm.source.node1})do
   if incident(cache,node)[arm.live] and not (reused and (reused[1]==node or reused[2]==node)) then
    return false,"old-still-attached"
   end
  end
  if not reused then
   local clear,why=identifyOld(arm,arm.live,{})
   if not clear then return false,why end
  end
 end
 for _,group in ipairs({result.item.extras or {},result.item.orientations or {}})do
  for _,extra in ipairs(group)do
   local output={item=extra}
   local ok,reason=verifyOne(output,age,trace)
   if not ok then return false,"extra-"..short(reason) end
   assert(not seen[output.id],"duplicate-extra")
   seen[output.id]=true
   ids[#ids+1],styles[#styles+1]=output.id,output.target
   if output.target==single then singles=singles+1 end
   if extra.pairedEdit then oriented=oriented+1 end
  end
 end
 local verified,why=crossing.verify(result.item,trace)
 if not verified then return false,why end
 result.id,result.target,result.electric=table.concat(ids,","),table.concat(styles,","),true
 result.total,result.singles,result.oriented=#ids,singles,oriented
 return true
end
local function verifyResult(result,age,trace)
 if result.item.crossing then return verifyCrossing(result,age,trace) end
 local primary={item=result.item}
 local verified,why=verifyOne(primary,age,trace)
 if not verified then return false,why end
 if result.item.link then
  local link={item=result.item.link}
  verified,why=verifyOne(link,age,trace)
  if not verified then return false,"connector-"..why end
  primary.id=primary.id..","..link.id
  primary.target=primary.target..","..link.target
 end
 for _,group in ipairs({result.item.extras or {},result.item.orientations or {}})do
  for _,item in ipairs(group)do
   local extra={item=item}
   verified,why=verifyOne(extra,age,trace)
   if not verified then return false,(item.pairedEdit and "orientation-" or "support-")..item.live.."-"..why end
   primary.id=primary.id..","..extra.id
   primary.target=primary.target..","..extra.target
  end
 end
 local singles,total=0,0
 for template in primary.target:gmatch("[^,]+")do
  if template==single then singles=singles+1 end
  total=total+1
 end
 result.singles,result.total=singles,total
 result.oriented=(result.item.action=="orientation" and 1 or 0)+#(result.item.orientations or {})
 result.id,result.target,result.electric=primary.id,primary.target,true
 return true
end

local function checkedTrack(item,target)
 local c=api.engine.getComponent(item.live,api.type.ComponentType.BASE_EDGE)
 verifyTrack(item,c,target)
 item.fences={}
 for i=1,size(c.edgeDecorations,"fences",16)do
  local d=c.edgeDecorations[i]
  assert(type(d[1])=="number" and type(d[2])=="boolean","decoration")
  item.fences[i]={d[1],d[2]}
 end
 return c
end

local function prepare(item,target,trace)
 local c=checkedTrack(item,item.roadTarget or target)
 if item.link then checkedTrack(item.link,target) end
 if item.crossing then
  item.nativeProfile=target
  for i,arm in ipairs(item.crossing.arms)do if i>1 then checkedTrack(arm,arm.roadTarget or target) end end
 end
 for _,other in ipairs(item.extras or {})do checkedTrack(other,target) end
 for _,other in ipairs(item.orientations or {})do checkedTrack(other,target) end
 return preflight.prepare(item,c,item.plan,M.checkEndpointConfig,trace)
end

-- Only widen after an explicit local rejection. Nothing has been sent.
local function prepareCrossing(item,target,trace)
 local arms=item.crossing.arms
 for _,margin in ipairs({1,2,3,4,5,19})do
  local cuts={}
  for _,arm in ipairs(arms)do
   local p=arm.plan
   local remaining=p.length
   for _,node in ipairs({arm.source.node0,arm.source.node1})do
    local cut=p.ends[node]
    if cut then
     cut.distance=cut.fixed or math.max(5,cut.reach+margin)
     remaining=remaining-cut.distance
     cuts[#cuts+1]=string.format("%d/%d:%.3f",arm.live,node,cut.distance)
    end
   end
   p.margin,p.distance=margin,p.whole and 0 or p.ends[p.node].distance
   assert(p.whole or remaining>=5,"crossing-no-room-"..margin)
  end
  local distances="margin="..margin.." distance="..item.plan.distance.." cuts="..table.concat(cuts,",")
  trace("crossing-preflight",distances)
  local ok,proposal,ctx,pins,quote,expected=pcall(prepare,item,target,trace)
  if ok then
   trace("crossing-accepted",distances)
   return proposal,ctx,pins,quote,expected
  end
  if type(proposal)~="table" or not proposal.crossingRejected then error(proposal,0) end
  if #item.crossing.nodes==0 then break end
 end
 error("crossing-rejected")
end

local function sourceGuard(item)
 local ct=api.type.ComponentType
 local c=api.engine.getComponent(item.id,ct.BASE_EDGE)
 if #c.objects~=0 then return "source-objects" end
 local owner=api.engine.getComponent(item.id,ct.PLAYER_OWNED)
 if not owner or owner.player~=api.engine.util.getPlayer() then return "source-owner" end
 local construction=api.engine.system.streetConnectorSystem.getConstructionEntityForEdge(item.id)
 if construction~=nil and not (type(construction)=="number" and construction<0) then return "source-construction" end
end

-- Only detached evidence from a successful street Apply enters this
-- queue. Shape, incidence and profile are rechecked in the live world.
local function roadEvidence(data)
 assert(integer(data.action) and data.action>0,"road-action")
 local out={action=data.action,nodes={},tracks={},roads={}}
 local nodes,ids={},{}
 assert(size(data.nodes,"road-nodes",16)>0,"road-empty")
 for i,node in ipairs(data.nodes)do
  assert(integer(node) and node>0 and not nodes[node],"road-node")
  nodes[node],out.nodes[i]=true,node
 end
 table.sort(out.nodes)
 local function arms(records,dest,limit)
  local count=0
  for id,src in pairs(records)do
   count=count+1
   assert(count<=limit and integer(id) and id>0 and id==src.id and not ids[id],"road-edge-id")
   assert(integer(src.node0) and integer(src.node1) and src.node0>=0 and src.node1>=0
    and src.node0~=src.node1 and (nodes[src.node0] or nodes[src.node1]),"road-incidence")
   assert(type(src.template)=="string" and src.template~="" and type(src.style)=="string" and src.style~="","road-profile")
   if dest==out.tracks then assert(targets[src.template] and src.style.."_template"==src.template,"road-track") end
   local copy={id=id,node0=src.node0,node1=src.node1,template=src.template,style=src.style}
   for _,key in ipairs({"p0","p1","t0","t1"})do
    local v=src[key]
    assert(finiteVector(v),"road-vector")
    copy[key]={x=v.x,y=v.y,z=v.z}
   end
   ids[id],dest[id]=true,copy
  end
  assert(count>=2,"road-arms")
 end
 arms(data.tracks,out.tracks,16)
 arms(data.roads,out.roads,32)
 for node in pairs(nodes)do
  for _,set in ipairs({out.tracks,out.roads})do
   local n=0
   for _,arm in pairs(set)do if arm.node0==node or arm.node1==node then n=n+1 end end
   assert(n==2,"road-node-arms")
  end
 end
 return out
end

function M.new(log,dispatch)
 local serial,frame,budget=0,0,500
 local pending,inflight,readback,disabled
 local preview,previewReason,previewBudget=nil,"missing-preview",32
 local mismatches={}
 local function trace(stage,msg)
  -- Bound verbose diagnostics, but never lose a dispatch or its outcome.
  if budget<=0 then
   if stage~="dispatch" and stage~="commands" and stage~="dispatch-return" and stage~="street-relay"
     and not stage:find("^crossing") and not stage:find("^batch") and not stage:find("^road") and stage~="street" and stage~="orientation-check" and stage~="boundary" and stage~="orientation-fallback"
     and stage~="terminal-sample" and stage~="chain" and stage~="direction" and stage~="support-check" and stage~="support-plan" and stage~="support-fallback"
     and stage~="choose" and stage~="verdict" and stage~="abort" and stage~="world-timeout"
     and stage~="callback" and stage~="callback-error" and stage~="cost-guard"
     and stage~="timeout" and stage~="late" and stage~="readback" and stage~="disabled" then return end
  else
   budget=budget-1
  end
  log("[ULR R51] click="..serial.." stage="..stage.." "..msg)
  return true
 end
 local function previewLog(msg)
  if previewBudget<=0 then return end
  previewBudget=previewBudget-1
  log("[ULR R51] frame="..frame.." stage=preview "..msg)
 end
 -- A toolbar or preview refresh may supersede an uncommitted hover, but
 -- cannot erase a previously confirmed, queued Apply.
 local function reset(reason)
  preview=nil
  previewReason=reason or "missing-preview"
 end
 local function fail(reason)
  trace("abort","reason="..short(reason).." sent=false")
 end
 local function interrupt()
  reset()
  if pending then pending=nil;fail("intervening-apply") end
 end
 local lastRoad=0
 local function roadApply(data)
  reset()
  if disabled or inflight or readback or pending then return false,disabled and "disabled" or "busy" end
  local ok,road=pcall(roadEvidence,data)
  if not ok then fail(road);return false end
  if road.action<=lastRoad then trace("skip","reason=duplicate-road");return false end
  serial,lastRoad=serial+1,road.action
  pending={road=road,key=table.concat(road.nodes,","),frame=frame}
  trace("road-apply","action="..road.action.." nodes="..pending.key)
  return true
 end
 local function capture(target,param)
  local street=param[1].proposal
  local state=param[2].errorState
  assert(state.critical==false and #state.messages==0,"native-preview-error")
  local key,stamp,rails,passes=signature(street,target)
  street=rails
  if preview and not preview.relayInfo and preview.stamp==stamp and preview.target==target and frame-preview.sampled<60 then
   preview.frame=frame
   return
  end
  local items,why,chain=side.classify(street,targets[target])
  if items then
   for i,item in ipairs(items)do
    local old=street.removedSegments[i].comp
    assert(old.roadTemplate==item.source.template and matches({source=item.source,sign=1},old),"stale-source")
    assert(matches(item,street.addedSegments[item.index].comp),"preview-geometry")
    if item.source.template==overhead then
     local ok,reason=pcall(sourceGuard,item)
     if not ok then reason="source-unreadable" end
     item.supportBlock=reason
    end
   end
  end
  local roads=crossing.capture(items)
  for _,item in ipairs(items or {})do
   for _,node in ipairs({item.source.node0,item.source.node1})do
    local road=roads[node]
    if road.confirmed then
     local ok,approach,branch=pcall(side.roadExit,item,road)
     if ok then
      item.roadExit=item.roadExit or {}
      item.roadExit[node]={approach=approach,branch=branch}
     end
    end
   end
  end
  local relayInfo
  for _,pass in ipairs(passes)do
   local old=api.engine.getComponent(pass.id,api.type.ComponentType.BASE_EDGE)
   assert(old and streetKey(old)==pass.key,"stale-street-"..pass.id)
   local a,b=roads[pass.node0],roads[pass.node1]
   local anchored=(a and a.confirmed and a.roads[pass.id]) or (b and b.confirmed and b.roads[pass.id])
   if pass.middle then
    relayInfo=relayInfo or {middle=pass.middle}
    local role=anchored and "anchor" or "companion"
    assert(not relayInfo[role],"street-relay-anchor")
    relayInfo[role]=pass.id
   else assert(anchored,"street-not-crossing-"..pass.id) end
  end
  if relayInfo then
   degreeTwo({},relayInfo.middle,relayInfo.anchor,relayInfo.companion)
  end
  preview={target=target,key=key,stamp=stamp,frame=frame,sampled=frame,items=items,reason=why,chain=chain,crossings=roads,relayInfo=relayInfo}
  previewLog("ids="..key.." side="..targets[target].." status="..short(why or "classified"))
 end
 local function apply(target,param,job)
  local street=param[1].proposal
  local key,stamp,rails,passes=signature(street,target)
  street=rails
  local state=param[2].errorState
  local priced,base=pcall(function()return param[2].costs end)
  trace("apply","ids="..key.." side="..targets[target].." preview="..(job and job.key or "-")
   .." critical="..short(state.critical).." nativeCosts="..(priced and short(base) or "unreadable"))
  resultLog(trace,"result",param,3)
  assert(state.critical==false and #state.messages==0,"native-error")
  assert(job,previewReason)
  assert(job.target==target and job.key==key,"unmatched-apply")
  assert(job.stamp==stamp,"changed-geometry")
  for _,pass in ipairs(passes)do
   if pass.middle then
    assert(job.relayInfo and pass.middle==job.relayInfo.middle and pass.replacement>0
     and integer(pass.added) and pass.added>0,"street-unresolved-apply")
    job.relayInfo.live=pass.replacement
   end
  end
  trace("chain","target="..(profiles[target] or "unknown").." reason="..short(job.chain or job.reason))
  assert(job.items and #job.items==#street.removedSegments,job.reason or "missing-selection")
  for _,item in ipairs(job.items)do
   trace("side","edge="..item.id.." reason="..short(item.reason).." basis="..short(item.basis)
    .." desired="..short(item.desired).." direction="..short(item.sign).." target="..targets[target])
   assert(item.source.template~=target,"already-target-"..item.id)
  end
  job.frame,job.passes=frame,passes
  pending=job
 end
 local function event(target,id,name,param)
  if disabled then return end
  if name~="builder.proposalCreate" and name~="builder.proposalApply" then return end
  if id~="streetTrackModifier" or not targets[target] then
   if name=="builder.proposalApply" then interrupt() else reset() end
   return
  end
  if name=="builder.proposalCreate" then
   if inflight or pending or readback then reset("busy");return end
   local ok,why=pcall(capture,target,param)
   if not ok then
    reset("invalid-preview-"..short(why))
    if previewBudget>0 and tostring(why):find("tool-target-mismatch",1,true) then
     local readable,details=pcall(mismatchSummary,target,param)
     if not readable then details="target="..short(target).." actual=unreadable" end
     if not mismatches[details] then
      mismatches[details]=true
      previewLog("reason=tool-target-mismatch "..details)
     end
    else
     previewLog("reason="..short(why))
    end
   end
   return
  end
  local job=preview
  if pending then
   local ok,key,stamp=pcall(function()return signature(param[1].proposal,target)end)
   if not ok or target~=pending.target or key~=pending.key or stamp~=pending.stamp then
    interrupt()
   else reset();trace("skip","reason=duplicate-apply") end
   return
  end
  if inflight or readback then reset();trace("skip","reason=busy");return end
  serial=serial+1
  pcall(roadDetails,param,trace)
  local ok,why=pcall(apply,target,param,job)
  reset()
  if not ok then fail(why) end
 end
 local function prepareModifier(job,changes)
   local item,choices=choose(job,changes,trace)
   local priority=item and item.action~="orientation"
   if priority then
    item=withSupports(job,changes,item,trace)
    item=withOrientations(job,changes,item,trace)
   end
   local level,detected=roadPlan(job,changes,trace)
   local okBatch,batch=pcall(merge,job,changes,choices,level,item,trace)
   if not okBatch then
    trace("batch-skip","reason="..short(batch))
    batch=nil
   end
   local ready,proposal,ctx,pins,quote,expected
   if batch then
    ready,proposal,ctx,pins,quote,expected=pcall(prepareCrossing,batch,job.target,trace)
    if ready then item=batch
    elseif batch.crossing.merged then
     trace("batch-fallback","reason="..short(proposal).." retained="..(priority and item.action or "crossing").." sent=false")
    else error(proposal,0) end
   end
   if not ready and not priority then
    if level then
     -- Re-observe the unmodified R45 road plan. A rejected merged
     -- proposal does not authorize an independent turnout at that end.
     item=assert(roadPlan(job,changes,trace),"crossing-fallback-unavailable")
     proposal,ctx,pins,quote,expected=prepareCrossing(item,job.target,trace)
     ready=true
    elseif detected then item=nil
    else
     item=withSupports(job,changes,item,trace)
     item=withOrientations(job,changes,item,trace)
    end
   end
   if not item then trace("native-only","ids="..job.key);return nil end
   if not ready then ready,proposal,ctx,pins,quote,expected=pcall(prepare,item,job.target,trace) end
   -- Discard an unsafe optional batch before degrading a priority repair.
   -- All retries are local preflight only. No fallback after dispatch.
   if not ready and item.orientations then
    trace("orientation-fallback","drop=orientations reason="..short(proposal).." sent=false")
    item.orientations=nil
    ready,proposal,ctx,pins,quote,expected=pcall(prepare,item,job.target,trace)
   end
   if not ready and item.extras and item.action~="support" then
    trace("support-fallback","drop=extras reason="..short(proposal).." sent=false")
    item.extras=nil
    ready,proposal,ctx,pins,quote,expected=pcall(prepare,item,job.target,trace)
   end
   if not ready and item.singleRemainder then
    trace("support-fallback","drop=remainder reason="..short(proposal).." sent=false")
    item.singleRemainder=nil
    ready,proposal,ctx,pins,quote,expected=pcall(prepare,item,job.target,trace)
   end
   if not ready and item.link then
    -- No command has been attempted. Rebuild and validate only the original
    -- connector using fresh typed records. Never retry a dispatched command.
    trace("approach-fallback","edge="..item.live.." reason="..short(proposal).." sent=false")
    item=item.link
    ready,proposal,ctx,pins,quote,expected=pcall(prepare,item,job.target,trace)
   end
   assert(ready,proposal)
   return item,proposal,ctx,pins,quote,expected
 end
 local function update()
  frame=frame+1
  if preview and frame-preview.frame>900 then reset("expired-preview") end
  if inflight and frame-inflight.frame>300 then
   disabled=true
   trace("timeout","dispatch=true retry=false disabled=true quote="..inflight.quote)
   inflight=nil
  end
  if readback then
   local result=readback
   readback=nil
   local ok,verified,reason=pcall(function()
    return verifyResult(result,frame-result.frame,trace)
   end)
   if ok and not verified and frame-result.frame<WORLD_FRAMES then
    if frame-result.frame==1 then trace("readback-wait",reason) end
    readback=result
   else
    trace("readback","edge="..short(result.id).." verified="..tostring(ok and verified)
     .." electric="..(result.electric and "true" or "unverified")
     .." fences="..(ok and verified and "preserved" or "unverified").." target="..short(result.target)
     .." quote="..result.quote.." costs="..result.costs
     .." verified-singles="..short(result.singles).." verified-pieces="..short(result.total).." verified-orientations="..short(result.oriented)
     .." detail="..short(ok and (reason or "-") or verified))
    if not ok or not verified then
     disabled=true
     trace("disabled","reason=unverified-readback retry=false")
    end
   end
  end
  if not pending then return end
  local job=pending
  pending=nil
  if disabled then
   trace("disabled","reason=session-guard sent=false")
   return
  end
  local ok,reason=pcall(function()
   local age=frame-job.frame
   if age==1 then trace("world","ids="..job.key.." endpoints=both limit="..WORLD_FRAMES) end
   local changes,missing
   if job.road then
    changes,missing=crossing.fromRoad(job.road,trace)
   else changes,missing=replacements(job,trace,age) end
   if not changes then
    if age>=WORLD_FRAMES then trace("world-timeout",missing.." sent=false")
    else
     if age==1 or age==10 then trace("wait","frames="..age.." "..missing) end
     pending=job
    end
    return
   end
   local item,proposal,ctx,pins,quote,expected
   if job.road then
    item=changes
    proposal,ctx,pins,quote,expected=prepareCrossing(item,nil,trace)
   else
    item,proposal,ctx,pins,quote,expected=prepareModifier(job,changes)
    if not item then return end
   end
   item.expected=expected
   assert(dispatch,"missing-dispatch")
   job.frame=frame
   job.quote=quote
   inflight=job
   trace("dispatch","edge="..item.live.." costs="..quote.." quote="..quote.." attempt=true action="..(job.road and "road" or item.crossing and item.crossing.merged and "batch" or item.action).." target="..expected[1].template)
   local sent,err=pcall(dispatch,proposal,ctx,function(res,success)
    local late=inflight~=job
    if late then trace("late","retry=false") else inflight=nil end
    local recorded,detail=pcall(function()
     local readable,costs=pcall(function()
      return res and res.resultProposalData and res.resultProposalData.costs
     end)
     local reported=readable and short(costs) or "unreadable"
     trace("callback","success="..tostring(success).." costs="..reported.." quote="..quote.." late="..tostring(late))
     if not readable or costs~=quote then
      disabled=true
      trace("cost-guard","reason="..((not readable or costs==nil) and "missing" or "mismatch")
       .." costs="..reported.." quote="..quote.." disabled=true")
     end
     if type(success)~="boolean" then error("unknown-command-result") end
     if not success then
      disabled=true
      trace("disabled","reason=command-failed retry=false")
      return
     end
     if late then return end
     resultLog(trace,"callback-result",res,"resultEntities")
     readback={frame=frame,item=item,quote=quote,costs=reported}
    end)
    if not recorded then
     disabled=true
     trace("callback-error","detail="..short(detail).." disabled=true")
    end
   end,trace)
   pins=nil
   if not sent then inflight=nil;disabled=true end
   trace("dispatch-return","ok="..tostring(sent).." detail="..short(err or "-")
    .." quote="..quote.." disabled="..tostring(disabled==true))
  end)
  if not ok then fail(reason) end
 end
 return {event=event,update=update,reset=reset,interrupt=interrupt,roadApply=roadApply}
end
return M

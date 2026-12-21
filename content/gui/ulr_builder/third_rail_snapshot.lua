-- R31b, R15 log format. Hover only, read only. The pending sample stores plain entity IDs.
local core="mrnickert_ultimate_metro::/"
local geometry=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local probe=require "mrnickert_ultimate_metro::/gui/ulr_builder/third_rail_probe.lua"
local overhead=core.."ulr_light_rail.street_template"
local profiles={[core.."ulr_third_rail.street_template"]=true,
 [core.."ulr_third_rail_mirror.street_template"]=true,[core.."ulr_third_rail_gap.street_template"]=true,
 [core.."ulr_third_rail_hybrid.street_template"]=true}
local M={}
local function value(x)
 if x==nil then return "?" end
 if type(x)=="number" then return string.format("%.10g",x) end
 return (tostring(x):gsub("[%s%%=]",function(c)return string.format("%%%02X",string.byte(c))end))
end
local function vec(p)
 if not p then return "?" end
 return value(p.x)..","..value(p.y)..","..value(p.z)
end
local function camera()
 local c=api.gui.camera.getCameraData()
 return c.z or c[3],c.w or c[4],c.q or c[5]
end
local function keyAtCamera(ids)
 local ok,d,a,p=pcall(camera)
 if not ok then d=nil end
 local zoom=type(d)=="number" and d>0 and math.floor(math.log(d)/math.log(1.25)) or "?"
 return table.concat(ids,",").."/"..zoom,d,a,p
end
local function coordinates(c)
 return {p0=geometry.copy(c.position0),p1=geometry.copy(c.position1),
  t0=geometry.copy(c.tangent0),t1=geometry.copy(c.tangent1)}
end
local function sample(job,frame,serial,log)
 local ct=api.type.ComponentType
 local sys=api.engine.system or {}
 local function get(id,kind)
  if not kind or (api.engine.entityExists and not api.engine.entityExists(id)) then return end
  return api.engine.getComponent(id,kind)
 end
 local function installed()
  for _,id in ipairs(job.ids)do
   local c=get(id,ct.BASE_EDGE)
   if c and profiles[c.roadTemplate] then return true end
  end
 end
 if not installed() then return false end
 local function emit(kind,line)
  log("[ULR R15] sample="..serial.." kind="..kind.." "..line)
 end
 emit("begin","frame="..frame.." selected="..table.concat(job.ids,",").." camera="..value(job.distance)
  .." angle="..value(job.angle).." pitch="..value(job.pitch).." build=third-rail-r91-r31b")
 local edges,nodes,ranges,shapes,models,errors=0,0,0,0,nil,0
 local truncated=job.capped
 local function guard(f,...)
  local success,result=pcall(f,...)
  if not success then
   errors=errors+1
   if errors<=3 then emit("error","message="..value(tostring(result):sub(1,128))) end
   return nil
  end
  return result
 end
 -- ShapeList exists as a Teal record, but the enum may be absent or throw.
 local shapeOK,shapeType=pcall(function()return ct.SHAPE_LIST end)
 if not shapeOK then shapeType=nil end
 local function shapeList(id)
  if not shapeType then return end
  local list=get(id,shapeType)
  if not list then return end
  for _,shape in ipairs(list.shapes)do
   if shapes>=24 then truncated=true;break end
   shapes=shapes+1
   emit("shape","entity="..id.." generator="..value(shape.generator).." subShapes="..value(shape.subShapes and #shape.subShapes))
  end
 end
 local order,source,visited,stripSeen,anchors={},{},{},{},{}
 local function add(id,role)
  if type(id)~="number" or id<0 or source[id] then return end
  if #order>=48 then truncated=true;return end
  order[#order+1]=id
  source[id]=role
 end
 local function node(id,expand)
  if not id or id<0 or visited[id] then return end
  if nodes>=96 then truncated=true;return end
  nodes=nodes+1
  local neighbors=sys.streetSystem and guard(sys.streetSystem.getNodeSegments,id)
  local connected={}
  if neighbors then
   for i,edge in ipairs(neighbors)do
    if i>12 then truncated=true;break end
    connected[#connected+1]=edge
    if expand=="all" or (expand=="junction" and #neighbors>=3) then add(edge,"arm") end
   end
  end
  local config,slip=nil,nil
  if ct.BASE_NODE_CONFIG then
   local read,c=pcall(get,id,ct.BASE_NODE_CONFIG)
   if read then
    config=c~=nil
    if c then slip=c.doubleSlipSwitch end
   else errors=errors+1 end
  end
  visited[id]=neighbors and #neighbors or -1
  emit("node","id="..id.." degree="..value(neighbors and #neighbors).." edges="..
   (not neighbors and "?" or #connected==0 and "-" or table.concat(connected,","))
   .." config="..value(config).." slip="..value(slip))
  guard(shapeList,id)
 end
 local function parallel(id)
  local strips=sys.baseParallelStripSystem.getStrips(id)
  for i,sid in ipairs(strips)do
   if i>8 then truncated=true;break end
   if not stripSeen[sid] then
    stripSeen[sid]=true
    local strip=assert(get(sid,ct.BASE_PARALLEL_STRIP),"strip unavailable")
    local groups=strip.rangeGroups
    for j,group in ipairs(groups)do
     if j>8 then truncated=true;break end
     for k,r in ipairs(group)do
      if k>24 or ranges>=96 then truncated=true;break end
      ranges=ranges+1
      add(r.edge,"parallel")
      emit("range","strip="..sid.." group="..j.." edge="..value(r.edge).." bounds="..
       value(r.bounds and r.bounds[1])..","..value(r.bounds and r.bounds[2]))
     end
    end
    guard(shapeList,sid)
   end
  end
 end
 local function edge(id,expand)
  local c=assert(get(id,ct.BASE_EDGE),"edge unavailable "..id)
  local role=source[id]
  local lane=c.laneConfigs and c.laneConfigs[1]
  local modes=lane and lane.transportModes
  local enum=api.type.enum and api.type.enum.TransportMode
  local length
  if c.position0 and c.position1 and c.tangent0 and c.tangent1 then length=geometry.arcLength(coordinates(c)) end
  edges=edges+1
  emit("edge","id="..id.." source="..role.." node0="..value(c.node0).." node1="..value(c.node1)
   .." p0="..vec(c.position0).." p1="..vec(c.position1).." t0="..vec(c.tangent0).." t1="..vec(c.tangent1)
   .." length="..value(length).." style="..value(c.roadStyle).." template="..value(c.roadTemplate).." type="..value(c.type)
   .." electricTrain="..value(modes and enum and modes[enum.ELECTRIC_TRAIN])
   .." electricTram="..value(modes and enum and modes[enum.ELECTRIC_TRAM_TRACK])
   .." speed="..value(lane and lane.speed).." objects="..value(c.objects and #c.objects)
   .." decorations="..value(c.edgeDecorations and #c.edgeDecorations))
  local n0,n1=c.node0,c.node1
  local p0,p1=c.position0 and geometry.copy(c.position0),c.position1 and geometry.copy(c.position1)
  guard(node,n0,expand)
  guard(node,n1,expand)
  guard(shapeList,id)
  if role=="selected" and p0 and p1 then
   anchors[#anchors+1]={id=id,n0=n0,n1=n1,p0=p0,p1=p1,score=math.min(4,visited[n0] or 0)+math.min(4,visited[n1] or 0)}
  end
 end
 local hasStrips=ct.BASE_PARALLEL_STRIP and sys.baseParallelStripSystem and sys.baseParallelStripSystem.getStrips
 local function collect()
  for _,id in ipairs(job.ids)do add(id,"selected") end
  -- Include the far junction when the selection stops one arm short of it.
  for _,id in ipairs(job.ids)do guard(edge,id,"all") end
  local armsEnd=#order
  for i=#job.ids+1,armsEnd do guard(edge,order[i],"junction") end
  if hasStrips then for i=1,#order do guard(parallel,order[i]) end end
  for i=armsEnd+1,#order do guard(edge,order[i]) end
  table.sort(anchors,function(a,b)return a.score>b.score or (a.score==b.score and a.id<b.id)end)
  local refs,points={},{}
  for i=1,math.min(3,#anchors)do
   local a=anchors[i]
   refs[i]=a
   points[#points+1]=a.p0
   points[#points+1]=a.p1
  end
  local limited,failures
  models,limited,failures=probe.scan({kind="hover",serial=serial,refs=refs,points=points,
   key="selected="..table.concat(job.ids,","),emit=emit,encode=value,capped=#anchors>3},log)
  truncated=truncated or limited or false
  errors=errors+(failures or 0)
 end
 guard(collect)
 emit("end","frame="..frame.." truncated="..value(truncated).." edges="..edges.." nodes="..nodes
  .." ranges="..value(hasStrips and ranges or nil).." models="..value(models)
  .." shapes="..value(shapeType and shapes or nil).." errors="..errors)
 return true
end

function M.new(log,trialHover)
 local frame,serial,count=0,0,0
 local active,pending,seen,previous=false,nil,{},nil
 local function selectTool(enabled)
  if not enabled then pending=nil end
  if enabled and not active then count,seen,previous=0,{},nil end
  active=enabled
 end
 local function event(target,name,param,builder)
  local old=pending
  pending=nil
  if not active or target~=overhead or name~="builder.proposalCreate" or count>=12 or serial>=48 then return end
  if builder and builder~="streetTrackModifier" and builder~="trackEdgeModifier" then return end
  local removed=param[1].proposal.removedSegments
  local ids,unique={},{}
  for i,seg in ipairs(removed)do
   if i>16 then break end
   local id=seg.entity
   if type(id)~="number" or id%1~=0 then return end
   if id<0 then id=-id-1 end
   if not unique[id] then ids[#ids+1]=id;unique[id]=true end
  end
  if #ids==0 then previous=nil;return end
  table.sort(ids)
  local key=keyAtCamera(ids)
  if seen[key] or key==previous then return end
  if old and old.key==key and old.capped==(#removed>16) then pending=old;return end
  pending={key=key,ids=ids,due=frame+4,capped=#removed>16}
 end
 local function update()
  frame=frame+1
  if not pending or pending.due>frame then return end
  local job=pending
  pending=nil
  job.key,job.distance,job.angle,job.pitch=keyAtCamera(job.ids)
  if seen[job.key] or job.key==previous then return end
  previous=job.key
  if sample(job,frame,serial+1,log) then
   serial,count=serial+1,count+1
   seen[job.key]=true
   -- The sample can hit its model/parallel scan cap independently of the
   -- actual selection. Only a truncated selection disqualifies this trial.
   if trialHover then
    if job.capped then
     log("[ULR R31b] sample="..serial.." skipped=selection-limit sent=false")
    else
     local ok,err=pcall(trialHover,serial,job.ids)
     if not ok then log("[ULR R31b] sample="..serial.." hover-error="..tostring(err):sub(1,160).." sent=false") end
    end
   end
   if serial==48 then log("[ULR R15] session limit reached, reload to measure again")
   elseif count==12 then log("[ULR R15] activation limit reached, switch tools and reselect Overhead Wires") end
  end
 end
 return {select=selectTool,event=event,update=update}
end
return M

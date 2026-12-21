-- R31b observation only. The deferred job contains numbers and strings, never
-- event payloads, native vectors, matrices, components or command references.
local M={}
local core="mrnickert_ultimate_metro::/"
local overhead=core.."ulr_light_rail.street_template"
local profiles={[core.."ulr_third_rail.street_template"]="ordinary",
 [core.."ulr_third_rail_mirror.street_template"]="mirror",
 [core.."ulr_third_rail_gap.street_template"]="gap",
 [core.."ulr_third_rail_hybrid.street_template"]="hybrid"}
local pole=core.."ulr_third_rail_pole.mdl"
local hybridPole=core.."ulr_third_rail_hybrid_pole.mdl"
local function xyz(p)
 if not p then return nil end
 return {x=p.x,y=p.y,z=p.z}
end
local function fmt(p)
 if not p then return "?" end
 return string.format("%.3f,%.3f,%.3f",p.x,p.y,p.z)
end
local function delta(p,points)
 local best,d,label
 for i,q in ipairs(points)do
  local x,y,z=p.x-q.x,p.y-q.y,p.z-q.z
  local r=x*x+y*y+z*z
  if not best or r<best then best,d,label=r,{x=x,y=y,z=z},i end
 end
 return " endpoint="..label.." delta="..fmt(d)
end
local function pose(instance,kind,job,isPole)
 local origin,axis,orientation
 if kind=="fat" then
  local m=instance.transf
  origin=xyz(m.getTransl and m:getTransl() or {x=m[13],y=m[14],z=m[15]})
  if m.transformDirection and api.type.Vec3f then
   axis=xyz(m:transformDirection(api.type.Vec3f.new(1,0,0)))
  elseif m.cols then axis=xyz(m:cols(1))
  elseif m[1] then axis={x=m[1],y=m[2],z=m[3]} end
 else
  origin=xyz(instance.pos)
  local r,s=instance.rot,instance.scale
  orientation=" rot="..tostring(r).." scale="..tostring(s)
  if r and s then axis={x=math.cos(r)*s,y=math.sin(r)*s,z=0} end
 end
 -- This is the child origin from ulr_third_rail_pole.mdl, not the
 -- centroid or the extent of the visible bracket.
 if not isPole then return "origin="..fmt(origin).." axisX="..fmt(axis)..(orientation or "") end
 local pivot=origin and axis and {x=origin.x-1.62*axis.x,y=origin.y-1.62*axis.y,z=origin.z-1.62*axis.z}
 return "origin="..fmt(origin).." axisX="..fmt(axis)..(orientation or "").." meshPivot="..fmt(pivot)
  ..(pivot and delta(pivot,job.points) or "")
end

local function scan(job,log)
 local ct=api.type and api.type.ComponentType
 local engine=api.engine
 local rep=api.res and api.res.modelRep
 local tag="[ULR Models R31b] "..job.kind.." sample="..job.serial.." "
 if not (ct and ct.MODEL_INSTANCE_LIST and engine and engine.getComponent and rep and rep.find) then
  log(tag.."status=missing-api "..job.key)
  return
 end
 local system=engine.system or {}
 local ids,owners,edges,points={},{},{},{}
 local capped,errors=job.capped,0
 local function add(id,owner)
  if type(id)~="number" or id<0 or owners[id] then return end
  if #ids>=96 then capped=true;return end
  ids[#ids+1]=id
  owners[id]=owner
  if owner=="edge" then edges[#edges+1]=id end
 end
 local function guard(f,...)
  local ok,value=pcall(f,...)
  if not ok then errors=errors+1;return nil end
  return value
 end
 local function node(n)
  if type(n)~="number" or n<0 or owners[n] then return end
  add(n,"node")
  if system.streetSystem then
   for i,id in ipairs(system.streetSystem.getNodeSegments(n))do
    if i>6 then capped=true;break end
    add(id,"edge")
   end
  end
 end
 for _,ref in ipairs(job.refs)do
  if job.kind=="hover" then add(ref.id,"edge") end
  guard(node,ref.n0)
  guard(node,ref.n1)
 end
 local function strips(edge)
  for i,id in ipairs(system.baseParallelStripSystem.getStrips(edge))do
   if i>4 then capped=true;break end
   add(id,"strip")
  end
 end
 if system.baseParallelStripSystem then
  for i,id in ipairs(edges)do
   if i>16 then capped=true;break end
   guard(strips,id)
  end
 end
 local octree=system.octreeSystem and system.octreeSystem.findIntersectingEntities
 -- Box3f is the Teal type, the constructor is exported as api.type.Box3.
 local oct=not system.octreeSystem and "missing-system"
  or not octree and "missing-function"
  or not (api.type.Box3 and api.type.Box3.new) and "missing-Box3"
  or not (api.type.Vec3f and api.type.Vec3f.new) and "missing-Vec3f"
  or "ok"
 local attempted,succeeded,hits,boxError=0,0,0,""
 local function box(p)
  local vec=api.type.Vec3f.new
  local bounds=api.type.Box3.new(vec(p.x-8,p.y-8,p.z-4),vec(p.x+8,p.y+8,p.z+6))
  -- No component calls while traversing the native index.
  octree(bounds,function(id)
   hits=hits+1
   add(id,"box")
  end)
 end
 local boxes={}
 for i,p in ipairs(job.points)do
  points[i]=fmt(p)
  if oct=="ok" and not boxes[points[i]] then
   boxes[points[i]]=true
   attempted=attempted+1
   local ok,err=pcall(box,p)
   if ok then
    succeeded=succeeded+1
   else
    oct="error"
    errors=errors+1
    boxError=" boxError="..tostring(err):sub(1,140):gsub("[%c]"," ")
   end
  end
 end
 local poleId=guard(rep.find,pole)
 local hybridId=guard(rep.find,hybridPole)
 local names,totals,positions,live={},{},{},{}
 if poleId and poleId>=0 then names[poleId]=pole end
 if hybridId and hybridId>=0 then names[hybridId]=hybridPole end
 local count={fat=0,thin=0,lists=0,poles=0,other=0}
 local function inspect(entry,kind,id)
  local model=entry.modelId
  if type(model)~="number" or model<0 then return end
  if names[model]==nil then names[model]=guard(rep.getName,model) or "?" end
  local name=names[model]
  totals[model]=(totals[model] or 0)+1
  local isPole=name==pole or name==hybridPole
  if isPole then
   count.poles=count.poles+1
   if #positions>=12 then capped=true;return end
  elseif name:find("ulr_rail",1,true) or name:find("ulr_third_rail",1,true) or name:find("fence",1,true) then
   if count.other>=24 then capped=true;return end
   count.other=count.other+1
  else return end
  local location=guard(pose,entry,kind,job,isPole) or "origin=? axisX=?"
  job.emit("model","entity="..id.." owner="..owners[id].." instance="..kind.." modelId="..model
    .." name="..job.encode(name).." "..location)
  if isPole then
   positions[#positions+1]=owners[id].."="..id.." "..kind.." modelId="..model.." "
    ..location
  end
 end
 local function inspectEntity(id)
  if ct.BASE_EDGE and #live<12 and (owners[id]=="edge" or owners[id]=="box") then
   local c=guard(engine.getComponent,id,ct.BASE_EDGE)
   local profile=c and (profiles[c.roadTemplate] or c.roadTemplate==overhead and "overhead")
   if profile then live[#live+1]=id..":"..profile end
  end
  local list=engine.getComponent(id,ct.MODEL_INSTANCE_LIST)
  if not list then return end
  count.lists=count.lists+1
  for _,kind in ipairs({"fat","thin"})do
   local native=list[kind.."Instances_native"]
   local arr=native or list[kind.."Instances"] or {}
   local size=native and native:size() or #arr
   for i=1,size do
    if count.fat+count.thin>=768 then capped=true;return end
    count[kind]=count[kind]+1
    guard(inspect,native and native:at(i) or arr[i],kind,id)
   end
  end
 end
 for _,id in ipairs(ids)do guard(inspectEntity,id) end
 local controls={}
 for id,n in pairs(totals)do
  local name=names[id]
  local rank=(name==pole or name==hybridPole) and "1" or name:find("signal",1,true) and "2" or
   name:find("rail",1,true) and "3" or "4"
  controls[#controls+1]=rank..":"..id.."="..name:sub(-70).."*"..n
 end
 table.sort(controls)
 local examples={}
 for i=1,math.min(10,#controls)do examples[i]=controls[i]:sub(3) end
 log(tag.."status="..(errors==0 and "ok" or "error").." "..job.key.." endpoints="..table.concat(points,";")
  .." live="..table.concat(live,",").." octree="..oct.." boxesAttempted="..attempted
  .." boxesOK="..succeeded.." hits="..hits..boxError.." entities="..#ids.." lists="..count.lists
  .." fat="..count.fat.." thin="..count.thin.." poleId="..tostring(poleId).." poles="..count.poles
  .." truncated="..tostring(capped or #controls>10).." errors="..errors.." hybridPoleId="..tostring(hybridId).." controls="..table.concat(examples,","))
 for _,line in ipairs(positions)do log(tag..line) end
 job.emit("scan","octree="..oct.." boxesAttempted="..attempted.." boxesOK="..succeeded.." hits="..hits
  .." entities="..#ids.." lists="..count.lists.." fat="..count.fat.." thin="..count.thin.." poleId="
  ..tostring(poleId or "?").." poles="..count.poles.." truncated="..tostring(capped).." errors="..errors)
 return #positions+count.other,capped,errors
end

M.scan=scan
return M

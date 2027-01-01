local waitingDirection=require "mrnickert_ultimate_metro::/passenger_waiting_util.lua"
-- Public fixed-station API. A specification and its models share one origin.
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local levels=require "mrnickert_ultimate_metro::/station_levels.lua"
local interchange=require "mrnickert_ultimate_metro::/interchange_util.lua"
local api={apiVersion=2}
local root="mrnickert_ultimate_metro::/"
local levelOrder={0,1,-1,-2,-3,-4}
local operations={through=true,terminus=true,throughTurnback=true}
local nativeTram="::/infrastructure/street/tram/tram_new.street_template"
local function check(ok,message)
 if not ok then error("Ultimate Light Rail API v2: "..message,3) end
end
local function fields(value,allowed,label)
 check(type(value)=="table",label.." must be a table")
 for key in pairs(value) do check(allowed[key],label..": unknown field "..tostring(key)) end
end
local function array(value,label)
 check(type(value)=="table",label.." must be an array")
 local length,count=#value,0
 for key in pairs(value) do
  check(type(key)=="number" and key%1==0 and key>=1 and key<=length,label.." must be an array")
  count=count+1
 end
 check(count==length,label.." must not contain holes")
 return length
end
local function finite(value)
 return type(value)=="number" and math.abs(value)<math.huge
end
local function coordinates(value,size,label)
 check(array(value,label)==size,label.." needs "..size.." coordinates")
 for _,number in ipairs(value) do check(finite(number),label.." needs finite numbers") end
 return {table.unpack(value)}
end
local function angle(value,label)
 check(finite(value),label.." must be a finite angle in degrees")
 local yaw=value%360
 local quadrant=yaw/90
 if quadrant%1==0 then
  local axis=({{1,0},{0,1},{-1,0},{0,-1}})[quadrant+1]
  return axis[1],axis[2]
 end
 local radians=math.rad(yaw)
 return math.cos(radians),math.sin(radians)
end
local function matrix(c,s,x,y,z)
 return {c,s,0,0,-s,c,0,0,0,0,1,0,x,y,z,1}
end
local function point(layer,x,y,z)
 local c,s=layer[1],layer[2]
 local half=layer.length/2
 local localX=x+half
 return {c*localX-s*y+(layer.x-half*c),s*localX+c*y+(layer.y-half*s),z}
end
local function resolveProfile(spec,label)
 local options=require("mrnickert_ultimate_metro::/station_profile.lua").options(
  spec.layout,spec.platformLength,spec.operation)
 local data=require("mrnickert_ultimate_metro::/station_variable_network.lua").build(options)
 local walkY={}
 if spec.platformWalkY~=nil then
  walkY=coordinates(spec.platformWalkY,options.tracks,label..".platformWalkY")
 end
 for i,t in ipairs(data.plan.tracks) do
  local platform=data.plan.platforms[t.platform]
  local side=t.y<platform.y and -1 or 1
  -- An island has two separate waiting lanes, each on its boarding half.
  local y=walkY[i] or platform.y+side*1.5
  check(math.abs(y-platform.y)<2.5 and (#platform.tracks==1 or (y-platform.y)*side>0),
   label..".platformWalkY["..i.."] must be inside the assigned platform on its boarding side")
  walkY[i]=y
 end
 return data,walkY
end
local function normalizeLayers(layers)
 check(array(layers,"layers")>0,"at least one layer is required")
 local byLevel={}
 for i,spec in ipairs(layers) do
  local label="layers["..i.."]"
  fields(spec,{level=true,center=true,yaw=true,operation=true,platformLength=true,platformWalkY=true,layout=true,cargoTracks=true},label)
  local level,length=spec.level,spec.platformLength
  check(finite(level) and levels.trackZ(level),label..".level must be -4, -3, -2, -1, 0 or 1")
  check(not byLevel[level],"duplicate level "..level)
  check(operations[spec.operation],label..".operation must be through, terminus or throughTurnback")
  check(finite(length) and length>=40 and length<=120 and length%20==0,
   label..".platformLength must be 40, 60, 80, 100 or 120 metres")
  local center=coordinates(spec.center,2,label..".center")
  local c,s=angle(spec.yaw,label..".yaw")
  local data,walkY
  if spec.layout~=nil then
   check(level==0 or level==1,label..".layout requires a ground or elevated level")
   data,walkY=resolveProfile(spec,label)
  else
   walkY=coordinates(spec.platformWalkY,2,label..".platformWalkY")
   check(walkY[1]>-9 and walkY[1]<-4 and walkY[2]>4 and walkY[2]<9,
    label..".platformWalkY must place track 1 within (-9,-4) and track 2 within (4,9)")
  end
  local cargo={}
  if spec.cargoTracks~=nil then
   array(spec.cargoTracks,label..".cargoTracks")
   for j,index in ipairs(spec.cargoTracks) do
    local field=label..".cargoTracks["..j.."]"
    check(finite(index) and index%1==0 and walkY[index],field.." needs a valid track on this level")
    check(not cargo[index],field.." duplicates a cargo track")
    cargo[index]=true
   end
  end
  local z=levels.trackZ(level)
  byLevel[level]={c,s,x=center[1],y=center[2],level=level,length=length,data=data,
   operation=spec.operation,trackZ=z,platformZ=z+(level<0 and 0.35 or 0.25),walkY=walkY,cargo=cargo}
 end
 local sorted={}
 for _,level in ipairs(levelOrder) do if byLevel[level] then sorted[#sorted+1]=byLevel[level] end end
 return sorted,byLevel
end

local function trackLayout(layer)
 if layer.data then return layer.data.laneLists,layer.data.edgeLists end
 if layer.operation=="terminus" then return track.terminus(layer.length,true) end
 return track.through(layer.length,layer.operation=="throughTurnback")
end
-- The operational envelope covers the platform bands, approach lanes and
-- native external STREET profiles. The creator owns the building footprint.
local function bounds(layer)
 local plan=layer.data.plan
 local low,high=plan.minY,plan.maxY
 local halfWidth=plan.config.oneWay and 2.75 or 5.5
 local first,last=0,layer.length
 for _,edge in ipairs(layer.data.edgeLists) do
  local p=edge.edges[edge.snapNodes[1]+1][1]
  low,high=math.min(low,p[2]-halfWidth),math.max(high,p[2]+halfWidth)
  first,last=math.min(first,p[1]),math.max(last,p[1])
 end
 return first,last,low,high
end
local function platformKey(level,side)
 return string.format("%d:%d",level,side)
end

function api.describeLayout(layers)
 local descriptions={}
 for _,layer in ipairs(normalizeLayers(layers)) do
  local lanes,edges=trackLayout(layer)
  local half=layer.length/2
  local function railPoint(x,y) return point(layer,x-half,y,layer.trackZ) end
  local description={level=layer.level,operation=layer.operation,platformLength=layer.length,
   trackZ=layer.trackZ,platformZ=layer.platformZ,tracks={},approaches={},switchZones={}}
  local plan=layer.data and layer.data.plan
  if plan then
   description.platforms={}
   description.wireZ=layer.trackZ+track.WIRE_HEIGHT
   local x0,x1,y0,y1=bounds(layer)
   description.footprint={railPoint(x0,y0),railPoint(x1,y0),railPoint(x1,y1),railPoint(x0,y1)}
   for i,p in ipairs(plan.platforms) do
    local low,high=p.y-2.5,p.y+2.5
    description.platforms[i]={y=p.y,minY=low,maxY=high,tracks={table.unpack(p.tracks)},corners={
     point(layer,-half,low,layer.platformZ),point(layer,half,low,layer.platformZ),
     point(layer,half,high,layer.platformZ),point(layer,-half,high,layer.platformZ)}}
   end
  end
  for i=1,#layer.walkY do
   local t=plan and plan.tracks[i]
   local stop=lanes[t and t.lane+1 or i].nodes[t and t.stopNode+1 or 4][1]
   description.tracks[i]={start=railPoint(0,stop[2]),finish=railPoint(layer.length,stop[2]),
    stop=railPoint(stop[1],stop[2]),platformStart=point(layer,-half,layer.walkY[i],layer.platformZ),
    platformEnd=point(layer,half,layer.walkY[i],layer.platformZ)}
   if t then
    local entry=description.tracks[i]
    entry.y,entry.walkY,entry.platform,entry.group,entry.direction=t.y,layer.walkY[i],t.platform,t.group,t.direction
   end
  end
  for i,edge in ipairs(edges) do
   local port=edge.snapNodes[1]+1
   local outer,inner=edge.edges[port][1],edge.edges[3-port][1]
   local sign=port==1 and -1 or 1
   description.approaches[#description.approaches+1]={side=port==1 and "start" or "end",
    position=railPoint(outer[1],outer[2]),join=railPoint(inner[1],inner[2]),
    outward={sign*layer[1],sign*layer[2],0}}
   if plan then
    local entry=description.approaches[i]
    entry.group=plan.config.terminus and i or math.ceil(i/2)
    if plan.approach>0 then
     -- Reserve the whole throat, including branches and merging tracks.
     local endpoint=port==1 and 0 or layer.length
     description.switchZones[#description.switchZones+1]={group=entry.group,side=entry.side,
      start=railPoint(inner[1],inner[2]),finish=railPoint(endpoint,inner[2])}
    end
   end
  end
  if not plan then
   for i=3,#lanes,2 do
    local nodes=lanes[i].nodes
    description.switchZones[#description.switchZones+1]={
     start=railPoint(nodes[1][1][1],0),finish=railPoint(nodes[#nodes][1][1],0)}
   end
  end
  descriptions[#descriptions+1]=description
 end
 return descriptions
end

local function accessLayout(spec,byLevel)
 fields(spec,{nodes=true,landings=true,paths=true,entrances=true},"access")
 check(type(spec.nodes)=="table","access.nodes must be a table")
 check(type(spec.landings)=="table","access.landings must be a table")
 local nodes,connections,waiting,positions,platformAt={},{},{},{},{}
 local function addNode(id,position)
  check(type(id)=="string" and id:match("^[%w_-]+$"),"invalid access node ID")
  check(not nodes[id],"duplicate access node "..id)
  local key=string.format("%.17g,%.17g,%.17g",position[1]+0,position[2]+0,position[3]+0)
  check(not positions[key],"coincident access nodes "..id.." and "..(positions[key] or ""))
  positions[key]=id
  nodes[id]=position
  connections[id]={}
 end
 for id,value in pairs(spec.nodes) do addNode(id,coordinates(value,3,"access.nodes."..tostring(id))) end
 for id,landing in pairs(spec.landings) do
  local label="access.landings."..tostring(id)
  fields(landing,{level=true,track=true,along=true},label)
  local layer=byLevel[landing.level]
  check(layer and layer.walkY[landing.track],label.." needs a valid level and track")
  local along=landing.along
  check(finite(along) and math.abs(along)<=layer.length/2,label..".along must be on the platform")
  local key=platformKey(layer.level,landing.track)
  local group=waiting[key] or {}
  for _,previous in ipairs(group) do check(previous.along~=along,label.." duplicates a platform landing") end
  addNode(id,point(layer,along,layer.walkY[landing.track],layer.platformZ))
  group[#group+1]={id=id,along=along}
  waiting[key]=group
  platformAt[id]=key
 end
 local paths={}
 array(spec.paths,"access.paths")
 for i,path in ipairs(spec.paths) do
  local label="access.paths["..i.."]"
  fields(path,{kind=true,via=true},label)
  check(path.kind=="walk" or path.kind=="stairs",label..".kind must be walk or stairs")
  check(array(path.via,label..".via")>=2,label.." needs at least two nodes")
  for j=1,#path.via-1 do
   local a,b=path.via[j],path.via[j+1]
   local first,last=nodes[a],nodes[b]
   check(first and last,label.." references an unknown node")
   check(first[1]~=last[1] or first[2]~=last[2],label.." contains a vertical or zero-length segment")
   check(not connections[a][b],label.." repeats a connection")
   connections[a][b]=true
   connections[b][a]=true
   -- A path between two landings on one platform already exists in the waiting lane.
   if not platformAt[a] or platformAt[a]~=platformAt[b] then
    paths[#paths+1]=track.lane({first,last},{"PERSON"},false,false)
   end
  end
 end
 for _,group in pairs(waiting) do
  table.sort(group,function(a,b) return a.along<b.along end)
  -- Landings on one continuous waiting lane can reach each other.
  for i=2,#group do
   local a,b=group[i-1].id,group[i].id
   connections[a][b]=true
   connections[b][a]=true
  end
 end
 check(array(spec.entrances,"access.entrances")>0,"at least one entrance is required")
 local entrances,snap,seen={},{},{}
 local hasSnap=false
 for i,entry in ipairs(spec.entrances) do
  local label="access.entrances["..i.."]"
  fields(entry,{node=true,streetYaw=true,snap=true},label)
  local pos=nodes[entry.node]
  check(spec.nodes[entry.node] and pos[3]==0,label.." must reference a node on street level")
  check(not seen[entry.node],label.." duplicates an entrance")
  seen[entry.node]=true
  check(entry.snap==nil or type(entry.snap)=="boolean",label..".snap must be a boolean")
  local c,s=angle(entry.streetYaw,label..".streetYaw")
  local outside={pos[1]+s,pos[2]-c,0}
  paths[#paths+1]=track.lane({outside,pos},{"PERSON"},false,true)
  entrances[#entrances+1]={position=outside,radius=200}
  if entry.snap then
   check(not hasSnap,"exactly one entrance must have snap=true")
   hasSnap=true
   snap={transf=matrix(c,s,outside[1],outside[2],0),snapToBaseEdgeTypes={"STREET"},allowSnapToBaseEdgeEnds=true}
  end
 end
 check(hasSnap,"exactly one entrance must have snap=true")
 -- One undirected walk component must contain every public entrance and landing.
 local queue={spec.entrances[1].node}
 local reached={[queue[1]]=true}
 local i=1
 while i<=#queue do
  for neighbor in pairs(connections[queue[i]]) do
   if not reached[neighbor] then reached[neighbor]=true;queue[#queue+1]=neighbor end
  end
  i=i+1
 end
 for _,entry in ipairs(spec.entrances) do check(reached[entry.node],"unreachable entrance "..entry.node) end
 for _,level in ipairs(levelOrder) do
  if byLevel[level] then
   for side=1,#byLevel[level].walkY do
    local key=platformKey(level,side)
    local group=waiting[key]
    check(group,"missing landing for level "..level.." track "..side)
    for _,landing in ipairs(group) do check(reached[landing.id],"unreachable landing "..landing.id) end
   end
  end
 end
 return waiting,paths,entrances,snap
end

local function rectangle(x0,x1,y0,y1)
 return {{x0,y0,0},{x1,y0,0},{x1,y1,0},{x0,y1,0}}
end
local function grade(sub,face)
 sub.terrainAlignmentLists[#sub.terrainAlignmentLists+1]={type="EQUAL",faces={face},slopeLow=0.3,slopeHigh=0.6}
end
local function prepareTracks(layer,lanes,edges)
 if layer.data then
  local builder=require "mrnickert_ultimate_metro::/station_variable_builder.lua"
  return builder.prepareTracks(layer.data,layer.data.plan.config,layer.trackZ)
 end
 local models={}
 local template=layer.operation~="terminus" and nativeTram or nil
 if layer.level<0 then
  track.placeApproaches(edges,layer.trackZ,template,"TUNNEL","::/infrastructure/tunnel/tunnel_b_car.tunnel")
 elseif layer.level==1 then
  track.placeApproaches(edges,layer.trackZ,template,"BRIDGE","::/infrastructure/bridge/concrete.bridge")
 else
  track.placeApproaches(edges,layer.trackZ,template)
 end
 for i,lane in ipairs(lanes) do
  track.addSurfaceVisuals(models,lane,i)
  for _,node in ipairs(lane.nodes) do node[1][3]=layer.trackZ end
 end
 for _,model in ipairs(models) do model.transf[15]=model.transf[15]+layer.trackZ end
 for _,edge in ipairs(edges) do edge.maxNodeSnapAngle=0 end
 return models
end
local function buildLevel(layer,waiting)
 local lanes,edges=trackLayout(layer)
 local vehicleCount=#lanes
 local models,terminals=prepareTracks(layer,lanes,edges),{}
 -- Give the native double tram approach a distinct resource ID so the
 -- parallel builder recognises a V2 port regardless of the creator's mod.
 -- Existing ULR profiles (including single lanes) keep their own IDs.
 for _,edge in ipairs(edges) do
  if edge.params.type==nativeTram then
   edge.params.type=root.."station_v2_double.street_template"
  end
 end
 for side=1,#layer.walkY do
  local group=waiting[platformKey(layer.level,side)]
  local along={[-layer.length/2]=true,[0]=true,[layer.length/2]=true}
  for _,landing in ipairs(group) do along[landing.along]=true end
  local positions={}
  for x in pairs(along) do positions[#positions+1]=x end
  table.sort(positions)
  local points,personEdges,personNodes={},{},{}
  local laneIndex=vehicleCount+side-1
  for i,x in ipairs(positions) do
   points[i]={x+layer.length/2,layer.walkY[side],layer.platformZ}
   if i>1 then personEdges[#personEdges+1]={laneIndex,i-2} end
   personNodes[i]={laneIndex,i==1 and 0 or 2*i-3}
  end
  lanes[#lanes+1]=track.lane(points,{"PERSON"},false,false)
  local t=layer.data and layer.data.plan.tracks[side]
  terminals[side]={vehicleNode=t and {t.lane,t.stopNode} or {side-1,3},transportModes={"TRAM","ELECTRIC_TRAM"},
   personEdges=personEdges,personNodes=personNodes,passengers=true,cargo=false,capacity=layer.length/20*35}
 end
 local sub={models=models,laneLists=lanes,colliders={},groundFaces={},terrainAlignmentLists={},
  station={tag=1,pool={edges={},capacity=0},terminals=terminals,catchmentAreas={}}}
 if layer.level==0 and layer.data then
  grade(sub,rectangle(bounds(layer)))
 elseif layer.level==0 then
  local last=edges[#edges].edges[#edges[#edges].edges][1][1]
  if layer.operation=="terminus" then last=layer.length end
  grade(sub,rectangle(edges[1].edges[1][1][1],last,-5.5,5.5))
 end
 local scale=#layer.walkY/2
 local base=(layer.operation=="terminus" and 120000 or 180000)*scale
 local result={edgeLists=edges,subconstructions={sub},snapPoint={transf=matrix(1,0,0,0,0)},
  cost=layer.level<0 and 900000 or base*(layer.level==1 and 1.2 or 1),
  maintenanceCost=layer.level<0 and 30000 or (layer.level==1 and 24000 or 20000)*scale}
 waitingDirection.orient(sub)
 interchange.placeLevel(result,layer.length,layer)
 return result
end

local terrainHole="::/infrastructure/shared/hole.gtex"

local function paintPad(groundFaces,pad,openings)
 local parts={pad}
 -- Ground textures have their own priority. Exclude openings even when
 -- the selected pad material would otherwise be rendered above the hole.
 for _,opening in ipairs(openings) do
  local remaining={}
  local function add(x0,x1,y0,y1)
   if x0<x1 and y0<y1 then remaining[#remaining+1]={x0,x1,y0,y1} end
  end
  for _,part in ipairs(parts) do
   local x0,x1,y0,y1=table.unpack(part)
   local left,right=math.max(x0,opening[1]),math.min(x1,opening[2])
   local near,far=math.max(y0,opening[3]),math.min(y1,opening[4])
   if left<right and near<far then
    add(x0,left,y0,y1)
    add(right,x1,y0,y1)
    add(left,right,y0,near)
    add(left,right,far,y1)
   else
    remaining[#remaining+1]=part
   end
  end
  parts=remaining
 end
 for _,part in ipairs(parts) do
  groundFaces[#groundFaces+1]={face=rectangle(table.unpack(part)),modes={{type="FILL",key=pad.material}}}
 end
end

local function addSite(sub,site)
 if site==nil then return end
 fields(site,{pads=true,openings=true,blockers=true},"site")
 local painted,openings={},{}
 for _,kind in ipairs({"pads","openings","blockers"}) do
  local entries=site[kind]
  if entries==nil then entries={} end
  array(entries,"site."..kind)
  for i,entry in ipairs(entries) do
   local label="site."..kind.."["..i.."]"
   fields(entry,{min=true,max=true,material=kind=="pads"},label)
   local size=kind=="blockers" and 3 or 2
   local low,high=coordinates(entry.min,size,label..".min"),coordinates(entry.max,size,label..".max")
   for axis=1,size do check(low[axis]<high[axis],label.." needs increasing bounds") end
   if kind=="blockers" then
    local half,center={},{}
    for axis=1,3 do
     half[axis]=(high[axis]-low[axis])/2
     center[axis]=low[axis]+half[axis]
    end
    sub.colliders[#sub.colliders+1]={type="BOX",params={halfExtents=half},
     transf=matrix(1,0,table.unpack(center))}
   else
    local face=rectangle(low[1],high[1],low[2],high[2])
    if kind=="pads" then
     grade(sub,face)
     local material=entry.material
     if material~=nil then
      check(type(material)=="string" and material:match("^[a-z0-9_-]*::/[a-z0-9_./-]+%.gtex$")
       and not material:find("..",1,true) and material~=terrainHole,
       label..".material must be a mod-qualified or native .gtex reference for terrain paint")
      painted[#painted+1]={low[1],high[1],low[2],high[2],material=material}
     end
    else
     openings[#openings+1]={low[1],high[1],low[2],high[2]}
     sub.groundFaces[#sub.groundFaces+1]={face=face,modes={{type="FILL",key=terrainHole}}}
    end
   end
  end
 end
 for _,pad in ipairs(painted) do paintPad(sub.groundFaces,pad,openings) end
end

function api.buildFixedStation(spec,capture,params)
 fields(spec,{apiVersion=true,layers=true,models=true,access=true,site=true},"station")
 check(spec.apiVersion==2,"apiVersion must be 2")
 check(capture==nil or type(capture)=="table","capture must be a table")
 check(params==nil or type(params)=="table","params must be a table")
 local layers,byLevel=normalizeLayers(spec.layers)
 local waiting,paths,entrances,snap=accessLayout(spec.access,byLevel)
 check(array(spec.models,"models")>0,"at least one external model is required")
 local authored={}
 for i,model in ipairs(spec.models) do
  local label="models["..i.."]"
  fields(model,{id=true,position=true,yaw=true},label)
  local id=model.id
  check(type(id)=="string" and id:match("^[a-z0-9_-]+::/[a-z0-9_./-]+%.mdl$")
   and not id:find("..",1,true),label.." needs a mod-qualified .mdl ID")
  local position=coordinates(model.position,3,label..".position")
  local c,s=angle(model.yaw,label..".yaw")
  authored[#authored+1]={id=id,transf=matrix(c,s,table.unpack(position))}
 end
 local result=buildLevel(layers[1],waiting)
 local sub=result.subconstructions[1]
 for i=2,#layers do
  local level=buildLevel(layers[i],waiting)
  interchange.appendLevel(result,level)
  interchange.append(sub.terrainAlignmentLists,level.subconstructions[1].terrainAlignmentLists)
 end
 -- Only now are lane indices final. Traverse in canonical order, independent
 -- of the order in which the creator selected cargo tracks.
 local terminalIndex=0
 for _,layer in ipairs(layers) do
  local plan=layer.data and layer.data.plan
  for i=1,#layer.walkY do
   terminalIndex=terminalIndex+1
   if layer.cargo[i] then
    local shared=plan and #plan.platforms[plan.tracks[i].platform].tracks==2
    local cargoTerminal=require "mrnickert_ultimate_metro::/cargo_terminal.lua"
    cargoTerminal(sub,sub.station.terminals[terminalIndex],layer.length,false,shared and 2.5 or 4)
   end
  end
 end
 interchange.append(sub.models,authored)
 interchange.append(sub.laneLists,paths)
 sub.station.catchmentAreas=entrances
 result.snapPoint=snap
 addSite(sub,spec.site)
 return result
end
return api
